package types_test

import (
	"math"
	"reflect"
	"testing"
	"time"

	"github.com/mia0x75/pgparser/postgres"
	"github.com/mia0x75/pgparser/types"
	"github.com/mia0x75/pgparser/types/json"
)

func TestTypesDatumValues(t *testing.T) {
	for _, tc := range []struct {
		name  string
		value any
		kind  byte
		want  string
	}{
		{"true", true, types.KindInt64, "1"}, {"false", false, types.KindInt64, "0"}, {"int", int(-12), types.KindInt64, "-12"},
		{"int64", int64(math.MinInt64), types.KindInt64, "-9223372036854775808"}, {"uint64", uint64(math.MaxUint64), types.KindUint64, "18446744073709551615"},
		{"float32", float32(1.25), types.KindFloat32, "1.25"}, {"float64", float64(-1.25), types.KindFloat64, "-1.25"}, {"string", "ÄBC", types.KindString, "ÄBC"}, {"bytes", []byte("abc"), types.KindBytes, "abc"},
		{"bit", types.BitLiteral{65}, types.KindBinaryLiteral, "A"}, {"hex", types.HexLiteral{66}, types.KindBinaryLiteral, "B"}, {"binary", types.BinaryLiteral{67}, types.KindBinaryLiteral, "C"},
		{"decimal", contractDecimal(t, "12.3400"), types.KindDecimal, "12.3400"}, {"duration", types.Duration{Duration: time.Hour + time.Second}, types.KindDuration, "01:00:01"},
		{"enum", types.Enum{Name: "Green", Value: 2}, types.KindEnum, "Green"}, {"set", types.Set{Name: "Red,Green", Value: 3}, types.KindSet, "Red,Green"},
		{"time", types.Time{Time: types.FromDate(2024, 2, 29, 12, 34, 56, 0), Type: postgres.TypeDate}, types.KindTime, "2024-02-29"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d := types.NewDatum(tc.value)
			got, err := d.ToString()
			if err != nil || got != tc.want || d.Kind() != tc.kind {
				t.Fatalf("datum = (%d,%q,%v), want (%d,%q,nil)", d.Kind(), got, err, tc.kind, tc.want)
			}
			if !reflect.DeepEqual(types.NewDatum(d.GetValue()), d) {
				t.Fatal("GetValue lost the stored value or kind")
			}
		})
	}
	var d types.Datum
	if !d.IsNull() || d.GetValue() != nil {
		t.Fatal("zero Datum is not NULL")
	}
	nested := types.NewDatum([]any{1, "x"})
	if !reflect.DeepEqual(nested.GetInterface(), types.MakeDatums(1, "x")) {
		t.Fatal("nested Datum conversion changed")
	}
	d.SetValue(struct{ N int }{7})
	if _, err := d.ToString(); err == nil {
		t.Fatal("opaque value unexpectedly formatted")
	}
	d.SetNull()
	if !d.IsNull() || d.GetValue() != nil {
		t.Fatal("SetNull retained visible value")
	}
	got, err := types.DatumsToString(types.MakeDatums(nil, 2, "x"), true)
	if err != nil || got != "(NULL, 2, x)" {
		t.Fatalf("row = %q, %v", got, err)
	}
	if _, err := types.DatumsToString(types.MakeDatums(nil), false); err == nil {
		t.Fatal("NULL formatted without special-value mode")
	}
}

func TestTypesDatumOwnership(t *testing.T) {
	b := []byte("abc")
	d := types.NewBytesDatum(b)
	d.SetFrac(2)
	c := d.Copy()
	c.GetBytes()[0] = 'x'
	if string(b) != "abc" || c.Frac() != 2 {
		t.Fatal("Copy retained bytes or lost fraction")
	}
	b[1] = 'y'
	if d.GetString() != "ayc" || c.GetString() != "xbc" {
		t.Fatal("borrowed bytes or independent copy changed")
	}
	dec := contractDecimal(t, "12.34")
	d.SetDecimal(dec)
	c = d.Copy()
	c.GetDecimal().FromInt(99)
	if dec.String() != "12.34" {
		t.Fatal("Copy retained decimal storage")
	}
	d.SetPgDecimal(dec)
	if d.GetDecimal() != dec || d.GetPgDecimal() != dec {
		t.Fatal("Decimal/PgDecimal compatibility changed")
	}
	opaque := &struct{ N int }{7}
	d.SetInterface(opaque)
	if d.Copy().GetInterface() != opaque {
		t.Fatal("opaque interface ownership changed")
	}
	j, err := json.ParseBinaryFromString(`{"a":1}`)
	if err != nil {
		t.Fatal(err)
	}
	d.SetPgJSON(j)
	c = d.Copy()
	if &d.GetPgJSON().Value[0] != &j.Value[0] || &c.GetPgJSON().Value[0] == &j.Value[0] {
		t.Fatal("JSON borrow/copy ownership changed")
	}
	d.SetPgEnum(types.Enum{Name: "Green", Value: 2})
	if d.GetPgEnum().Name != "Green" || d.Copy().GetPgEnum().Value != 2 {
		t.Fatal("enum storage changed")
	}
	d.SetPgSet(types.Set{Name: "Red,Green", Value: 3})
	if d.GetPgSet().Name != "Red,Green" || d.Copy().GetPgSet().Value != 3 {
		t.Fatal("set storage changed")
	}
}

func TestTypesComputePlus(t *testing.T) {
	for _, tc := range []struct {
		name string
		a, b any
		kind byte
		want string
		bad  bool
	}{
		{"signed", int64(-3), int64(5), types.KindInt64, "2", false}, {"mixed", uint64(5), int64(-3), types.KindUint64, "2", false}, {"mixed_reverse", int64(-3), uint64(5), types.KindUint64, "2", false}, {"unsigned", uint64(3), uint64(5), types.KindUint64, "8", false}, {"float", float64(1.25), float64(2.5), types.KindFloat64, "3.75", false}, {"overflow", int64(math.MaxInt64), int64(1), types.KindInt64, "0", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d, err := types.ComputePlus(types.NewDatum(tc.a), types.NewDatum(tc.b))
			s, e := d.ToString()
			if (err != nil) != tc.bad || (err != nil && !types.ErrOverflow.Equal(err)) || e != nil || s != tc.want || d.Kind() != tc.kind {
				t.Fatalf("plus = %d %q, %v / %v", d.Kind(), s, err, e)
			}
		})
	}
	a, b := types.NewDecimalDatum(contractDecimal(t, "1.20")), types.NewDecimalDatum(contractDecimal(t, "2.345"))
	a.SetFrac(2)
	b.SetFrac(3)
	d, err := types.ComputePlus(a, b)
	if err != nil || d.GetDecimal().String() != "3.545" || d.Frac() != 3 {
		t.Fatalf("decimal plus = %#v, %v", d, err)
	}
	if _, err := types.ComputePlus(types.NewDatum("1"), types.NewDatum(2)); err == nil {
		t.Fatal("unsupported operands accepted")
	}
}
