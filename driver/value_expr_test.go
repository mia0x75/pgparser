package driver

import (
	"bytes"
	"errors"
	"reflect"
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/pgparser/postgres"
	"github.com/mia0x75/pgparser/types"
	"github.com/mia0x75/pgparser/types/json"
)

func TestValueExprFormat(t *testing.T) {
	testCases := []struct {
		datum  types.Datum
		expect string
	}{
		{types.NewDatum(nil), "NULL"},
		{types.NewIntDatum(1), "1"},
		{types.NewIntDatum(-1), "-1"},
		{types.NewUintDatum(1), "1"},
		{types.NewFloat32Datum(1.1), "1.1e+00"},
		{types.NewFloat64Datum(1.1), "1.1e+00"},
		{types.NewStringDatum("abc"), `"abc"`},
		{types.NewDecimalDatum(types.NewDecFromInt(321)), "321"},
	}
	for i, testCase := range testCases {
		var sb strings.Builder
		(&ValueExpr{Datum: testCase.datum}).Format(&sb)
		if sb.String() != testCase.expect {
			t.Fatalf("case %d: Format got %q, want %q (Datum: %#v)", i, sb.String(), testCase.expect, testCase.datum)
		}
	}
}

func TestValueExprProjectionOffsetAndGetDatumString(t *testing.T) {
	v := &ValueExpr{Datum: types.NewStringDatum("abc")}
	v.SetProjectionOffset(7)
	if got := v.GetProjectionOffset(); got != 7 {
		t.Fatalf("GetProjectionOffset: got %d, want 7", got)
	}
	if got := v.GetDatumString(); got != "abc" {
		t.Fatalf("GetDatumString: got %#v, want %q", got, "abc")
	}
}

func TestValueExprIsNotANode(t *testing.T) {
	t.Parallel()
	typ := reflect.TypeFor[*ValueExpr]()
	if typ.Implements(reflect.TypeFor[pkast.Node]()) {
		t.Error("ValueExpr implements parserkit ast.Node; it must remain outside the AST boundary")
	}
	if typ.Implements(reflect.TypeFor[pkast.ExprNode]()) {
		t.Error("ValueExpr implements parserkit ast.ExprNode; it must remain outside the AST boundary")
	}
	if _, ok := typ.MethodByName("Accept"); ok {
		t.Error("ValueExpr exposes Accept; it must remain outside the AST boundary")
	}
}

func TestValueExprFormatSpecialKindsDoesNotPanic(t *testing.T) {
	js, err := json.ParseBinaryFromString(`{"a": 1}`)
	if err != nil {
		t.Fatal(err)
	}
	var bit types.Datum
	bit.SetPgBit(types.BinaryLiteral{5})
	for _, tc := range []struct {
		name  string
		datum types.Datum
	}{
		{"duration", types.NewDatum(types.Duration{Duration: 3723000000000, Fsp: 0})},
		{"enum", types.NewDatum(types.Enum{Name: "a"})},
		{"set", types.NewDatum(types.Set{Name: "a,b"})},
		{"time", types.NewDatum(types.Time{Time: types.FromDate(2020, 1, 2, 3, 4, 5, 0), Type: postgres.TypeDate})},
		{"bit", bit},
		{"interface", types.NewDatum(struct{ N int }{42})},
		{"json", types.NewDatum(js)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			(&ValueExpr{Datum: tc.datum}).Format(&out)
			if got := out.String(); got != "<unsupported>" {
				t.Fatalf("Format() = %q, want <unsupported>", got)
			}
		})
	}
}

func TestValueExprDiagnosticContract(t *testing.T) {
	for _, tc := range []struct {
		name    string
		value   any
		flags   uint
		charset string
		want    string
	}{
		{name: "null", want: "NULL"},
		{name: "true", value: true, want: "TRUE"},
		{name: "false", value: false, want: "FALSE"},
		{name: "positive_boolean", value: int64(2), flags: postgres.IsBooleanFlag, want: "TRUE"},
		{name: "negative_boolean", value: int64(-1), flags: postgres.IsBooleanFlag, want: "FALSE"},
		{name: "signed_min", value: int64(-9223372036854775808), want: "-9223372036854775808"},
		{name: "unsigned_max", value: ^uint64(0), want: "18446744073709551615"},
		{name: "float32", value: float32(1.1), want: "1.1e+00"},
		{name: "float64", value: float64(-2.5), want: "-2.5e+00"},
		{name: "string_escapes", value: "\"'\n\x00\\", want: `"\"'\n\x00\\"`},
		{name: "bytes_escapes", value: []byte{0, '\n', 255}, want: `"\x00\n\xff"`},
		{name: "empty_bits", value: types.BitLiteral{}, want: "b''"},
		{name: "bits", value: types.BitLiteral{0, 5}, want: "b'101'"},
		{name: "hex", value: types.HexLiteral{0, 255}, want: "x'00ff'"},
		{name: "binary", value: types.BinaryLiteral{0, 5}, want: "x'0005'"},
		{name: "charset_hex", value: types.HexLiteral{0, 255}, charset: "latin1", want: "x'00ff'"},
		{name: "charset_bits", value: types.BitLiteral{5}, charset: "binary", want: "b'101'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v := NewValueExpr(tc.value)
			v.Type.Flag |= tc.flags
			v.Type.Charset = tc.charset
			var out strings.Builder
			v.Format(&out)
			if got := out.String(); got != tc.want {
				t.Fatalf("Format() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestValueExprDecimalDiagnostics(t *testing.T) {
	for _, tc := range []struct {
		name  string
		input string
		want  string
	}{
		{"scale", "12.3400", "12.3400"},
		{"fraction_72", "." + strings.Repeat("1", 72), "0." + strings.Repeat("1", 72)},
		{"fraction_73", "." + strings.Repeat("1", 73), "0." + strings.Repeat("1", 73)},
		{"fraction_81", "." + strings.Repeat("1", 81), "0." + strings.Repeat("1", 81)},
		{"negative_fraction", "-." + strings.Repeat("1", 75), "-0." + strings.Repeat("1", 75)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			value, err := NewDecimal(tc.input)
			if err != nil {
				t.Fatal(err)
			}
			var out strings.Builder
			NewValueExpr(value).Format(&out)
			if got := out.String(); got != tc.want {
				t.Fatalf("Format(decimal) = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestNewValueExprRetainsRuntimeMetadata(t *testing.T) {
	v := NewValueExpr(int64(2))
	if v.GetProjectionOffset() != -1 || v.GetFlag() != 0 {
		t.Fatalf("new value defaults: offset=%d, flag=%d", v.GetProjectionOffset(), v.GetFlag())
	}
	v.SetProjectionOffset(7)
	v.SetFlag(^uint64(0))
	tp := types.FieldType{Tp: postgres.TypeLonglong, Flag: postgres.IsBooleanFlag}
	v.SetType(&tp)
	tp.Flag = 0
	if v.GetType().Flag != postgres.IsBooleanFlag {
		t.Fatal("SetType did not copy the supplied metadata")
	}
	var out strings.Builder
	v.Format(&out)
	if out.String() != "TRUE" {
		t.Fatalf("copied boolean metadata formatted as %q", out.String())
	}
	v.GetType().Flag = 0
	out.Reset()
	v.Format(&out)
	if out.String() != "2" {
		t.Fatalf("live metadata update formatted as %q", out.String())
	}
	if got := NewValueExpr(v); got != v || got.GetProjectionOffset() != 7 || got.GetFlag() != ^uint64(0) {
		t.Fatal("NewValueExpr did not retain the existing runtime value and metadata")
	}
	var typedNil *ValueExpr
	if NewValueExpr(typedNil) != nil {
		t.Fatal("NewValueExpr did not retain a typed-nil pointer")
	}
}

func TestLiteralConstructors(t *testing.T) {
	for _, tc := range []struct {
		name    string
		parse   func(string) (any, error)
		input   string
		want    any
		text    string
		wantErr string
	}{
		{"hex_bytes", NewHexLiteral, "x'00ff'", types.HexLiteral{0, 255}, "x'00ff'", ""},
		{"hex_odd_prefix", NewHexLiteral, "0xf", types.HexLiteral{15}, "x'0f'", ""},
		{"hex_empty", NewHexLiteral, "x''", types.HexLiteral{}, "x''", ""},
		{"hex_odd_quoted", NewHexLiteral, "x'f'", types.HexLiteral{}, "", "invalid hexadecimal format"},
		{"hex_invalid", NewHexLiteral, "x'gg'", types.HexLiteral{}, "", "invalid byte"},
		{"bit_bytes", NewBitLiteral, "b'000101'", types.BitLiteral{5}, "b'101'", ""},
		{"bit_prefix", NewBitLiteral, "0b101", types.BitLiteral{5}, "b'101'", ""},
		{"bit_empty", NewBitLiteral, "b''", types.BitLiteral{}, "b''", ""},
		{"bit_invalid_digit", NewBitLiteral, "b'2'", types.BitLiteral{}, "", "invalid syntax"},
		{"bit_invalid_format", NewBitLiteral, "invalid", types.BitLiteral{}, "", "invalid bit type format"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := tc.parse(tc.input)
			if reflect.TypeOf(got) != reflect.TypeOf(tc.want) {
				t.Fatalf("constructor type = %T, want %T", got, tc.want)
			}
			if tc.wantErr != "" {
				if err == nil || !strings.Contains(err.Error(), tc.wantErr) {
					t.Fatalf("constructor error = %v, want %q", err, tc.wantErr)
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			var actual, expected []byte
			switch value := got.(type) {
			case types.HexLiteral:
				actual, expected = value, tc.want.(types.HexLiteral)
			case types.BitLiteral:
				actual, expected = value, tc.want.(types.BitLiteral)
			}
			if !bytes.Equal(actual, expected) {
				t.Fatalf("constructor bytes = %x, want %x", actual, expected)
			}
			var out strings.Builder
			NewValueExpr(got).Format(&out)
			if out.String() != tc.text {
				t.Fatalf("constructed value formats as %q, want %q", out.String(), tc.text)
			}
		})
	}
}

func TestNewDecimalDiagnostics(t *testing.T) {
	for _, tc := range []struct {
		name    string
		input   string
		want    string
		wantErr error
	}{
		{"scale", "12.3400", "12.3400", nil},
		{"trailing_text", "12x", "0", types.ErrBadNumber},
		{"invalid", "invalid", "0", types.ErrBadNumber},
		{"fraction_truncation", "0." + strings.Repeat("1", 82), "0." + strings.Repeat("1", 72), types.ErrTruncated},
		{"positive_overflow", strings.Repeat("9", 82), strings.Repeat("9", 81), types.ErrOverflow},
		{"negative_overflow", " \t-" + strings.Repeat("9", 82), "-" + strings.Repeat("9", 81), types.ErrOverflow},
	} {
		t.Run(tc.name, func(t *testing.T) {
			value, err := NewDecimal(tc.input)
			dec, ok := value.(*types.Decimal)
			if !ok || dec == nil || dec.String() != tc.want {
				t.Fatalf("NewDecimal() = %v (%T), want %q", value, value, tc.want)
			}
			if !errors.Is(err, tc.wantErr) {
				t.Fatalf("NewDecimal() error = %v, want %v", err, tc.wantErr)
			}
		})
	}
}

type diagnosticErrorWriter struct {
	written     string
	stringCalls int
	err         error
}

func (w *diagnosticErrorWriter) Write(p []byte) (int, error) {
	w.written += string(p)
	return 0, w.err
}

func (w *diagnosticErrorWriter) WriteString(string) (int, error) {
	w.stringCalls++
	return 0, w.err
}

func TestValueExprFormatWriterFailure(t *testing.T) {
	for _, tc := range []struct {
		name string
		err  error
	}{
		{"failed", errors.New("diagnostic writer failed")},
		{"short", nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			w := &diagnosticErrorWriter{err: tc.err}
			NewValueExpr("text").Format(w)
			if w.written != `"text"` || w.stringCalls != 0 {
				t.Fatalf("Format writer dispatch: Write=%q, WriteString calls=%d", w.written, w.stringCalls)
			}
		})
	}
}
