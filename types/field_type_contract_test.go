package types_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/postgres"
	"github.com/mia0x75/pgparser/types"
)

func TestTypesFieldTypeClone(t *testing.T) {
	ft := types.NewFieldType(postgres.TypeEnum)
	ft.Elems = []string{"Red", "Green"}
	ft.Flag = postgres.UnsignedFlag
	ft.PGName = []string{"mock_schema", "mock_type"}
	ft.PGModifiers = []string{"9", "2"}
	ft.PGArrayBounds = []int64{-1, 3}
	ft.PGSetOf = true
	ft.PGPercentType = true
	ft.PGInterval = "DAY TO SECOND"
	clone := ft.Clone()
	if clone == ft || !ft.Equal(clone) || clone.Flen != -1 || clone.Decimal != -1 {
		t.Fatal("Clone or unspecified defaults changed")
	}
	clone.Flen = 12
	if ft.Flen != -1 || ft.Equal(clone) {
		t.Fatal("scalar clone state or equality changed")
	}
	clone = ft.Clone()
	clone.Elems[0] = "Blue"
	clone.PGName[0] = "other"
	clone.PGModifiers[0] = "10"
	clone.PGArrayBounds[0] = 4
	if ft.Elems[0] != "Red" || ft.PGName[0] != "mock_schema" || ft.PGModifiers[0] != "9" || ft.PGArrayBounds[0] != -1 {
		t.Fatal("Clone retained metadata slices")
	}
	for _, tc := range []struct {
		name   string
		change func(*types.FieldType)
	}{
		{"name", func(f *types.FieldType) { f.PGName[0] = "other" }}, {"modifier", func(f *types.FieldType) { f.PGModifiers[0] = "10" }}, {"array", func(f *types.FieldType) { f.PGArrayBounds[0] = 1 }},
		{"setof", func(f *types.FieldType) { f.PGSetOf = false }}, {"percent", func(f *types.FieldType) { f.PGPercentType = false }}, {"interval", func(f *types.FieldType) { f.PGInterval = "YEAR" }},
	} {
		t.Run(tc.name, func(t *testing.T) {
			c := ft.Clone()
			tc.change(c)
			if ft.Equal(c) {
				t.Fatal("equality ignored PG metadata")
			}
		})
	}
	clone = ft.Clone()
	clone.Flag |= postgres.NotNullFlag
	if !ft.Equal(clone) {
		t.Fatal("equality compares irrelevant flags")
	}
	clone.Flag &^= postgres.UnsignedFlag
	if ft.Equal(clone) {
		t.Fatal("equality lost unsigned flag")
	}
	clone = ft.Clone()
	clone.Init(postgres.TypeLong)
	if clone.Flen != -1 || clone.Decimal != -1 || clone.PGName[0] != "mock_schema" || !clone.PGSetOf {
		t.Fatal("Init metadata retention changed")
	}
}

func TestTypesFieldTypeInference(t *testing.T) {
	for _, tc := range []struct {
		name          string
		value         any
		tp            byte
		length, scale int
		unsigned      bool
	}{
		{"null", nil, postgres.TypeNull, 0, 0, false}, {"boolean", true, postgres.TypeLonglong, 1, 0, false}, {"integer", int64(-12), postgres.TypeLonglong, 3, 0, false}, {"unsigned", uint64(123), postgres.TypeLonglong, 3, 0, true},
		{"utf8_bytes", "ÄBC", postgres.TypeVarString, 4, -1, false}, {"bytes", []byte("abc"), postgres.TypeBlob, 3, -1, false}, {"bit", types.BinaryLiteral{1, 2}, postgres.TypeBit, 16, 0, true}, {"hex", types.HexLiteral{1, 2}, postgres.TypeVarString, 2, 0, true}, {"decimal", contractDecimal(t, "-12.3400"), postgres.TypeNewDecimal, 8, 4, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var ft types.FieldType
			types.DefaultTypeForValue(tc.value, &ft)
			if ft.Tp != tc.tp || ft.Flen != tc.length || ft.Decimal != tc.scale || postgres.HasUnsignedFlag(ft.Flag) != tc.unsigned {
				t.Fatalf("inferred = %#v", ft)
			}
			if tc.name == "boolean" && ft.Flag&postgres.IsBooleanFlag == 0 {
				t.Fatal("boolean flag lost")
			}
			if tc.name == "bytes" && (ft.Charset != "binary" || ft.Collate != "binary" || !types.IsBinaryStr(&ft)) {
				t.Fatal("binary inference lost")
			}
		})
	}
	for _, tc := range []struct {
		name   string
		value  any
		tp     byte
		length int
	}{{"null", nil, postgres.TypeVarString, -1}, {"integer", int64(12), postgres.TypeLonglong, -1}, {"string", "abc", postgres.TypeVarString, -1}, {"unknown", struct{}{}, postgres.TypeVarString, -1}} {
		t.Run("param_"+tc.name, func(t *testing.T) {
			var ft types.FieldType
			types.DefaultParamTypeForValue(tc.value, &ft)
			if ft.Tp != tc.tp || ft.Flen != tc.length {
				t.Fatalf("parameter = %#v", ft)
			}
		})
	}
}

func TestTypesFieldTypeFormatting(t *testing.T) {
	ft := types.NewFieldType(postgres.TypeNewDecimal)
	ft.Flen = 9
	ft.Decimal = 2
	var b strings.Builder
	if err := ft.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &b)); err != nil || b.String() != "DECIMAL(9,2)" {
		t.Fatalf("restore = %q, %v", b.String(), err)
	}
	b.Reset()
	ft.FormatAsCastType(&b)
	if b.String() != "DECIMAL(9, 2)" || ft.CompactStr() != "decimal(9,2)" || ft.StorageLength() != 5 {
		t.Fatalf("decimal metadata = %q, %s, %d", b.String(), ft.CompactStr(), ft.StorageLength())
	}
	ft.Flag = postgres.UnsignedFlag | postgres.ZerofillFlag
	if ft.String() != "decimal(9,2) UNSIGNED ZEROFILL" || ft.InfoSchemaStr() != "decimal(9,2) unsigned" {
		t.Fatal("type flag formatting changed")
	}
	pg := types.NewFieldType(postgres.TypeNewDecimal)
	pg.PGName = []string{"mock_schema", "mock_type"}
	pg.PGModifiers = []string{"9", "2"}
	pg.PGArrayBounds = []int64{-1, 3}
	pg.PGSetOf = true
	b.Reset()
	if err := pg.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &b)); err != nil || b.String() != `SETOF "mock_schema"."mock_type"(9, 2)[][3]` {
		t.Fatalf("PG restore = %q, %v", b.String(), err)
	}
	for _, tc := range []struct {
		name                        string
		tp                          byte
		eval                        types.EvalType
		numeric, hybrid, hasCharset bool
	}{
		{"integer", postgres.TypeLonglong, types.ETInt, true, false, false}, {"real", postgres.TypeDouble, types.ETReal, true, false, false}, {"decimal", postgres.TypeNewDecimal, types.ETDecimal, true, false, false}, {"date", postgres.TypeDate, types.ETDatetime, false, false, false}, {"timestamp", postgres.TypeTimestamp, types.ETTimestamp, false, false, false}, {"duration", postgres.TypeDuration, types.ETDuration, false, false, false}, {"json", postgres.TypeJSON, types.ETJson, false, false, false}, {"enum", postgres.TypeEnum, types.ETString, false, true, true}, {"varchar", postgres.TypeVarchar, types.ETString, false, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := types.NewFieldType(tc.tp)
			if f.EvalType() != tc.eval || types.IsTypeNumeric(tc.tp) != tc.numeric || f.Hybrid() != tc.hybrid || types.HasCharset(f) != tc.hasCharset {
				t.Fatalf("classification = %#v", f)
			}
		})
	}
	if types.TypeToStr(postgres.TypeBlob, "binary") != "blob" || types.TypeToStr(postgres.TypeVarchar, "binary") != "varbinary" {
		t.Fatal("binary type names changed")
	}
	intFT, realFT := types.NewFieldType(postgres.TypeLonglong), types.NewFieldType(postgres.TypeDouble)
	if types.AggFieldType([]*types.FieldType{intFT, realFT}).Tp != postgres.TypeDouble {
		t.Fatal("merged real type lost")
	}
	unsigned := intFT.Clone()
	unsigned.Flag = postgres.UnsignedFlag
	flag := uint(postgres.NotNullFlag | postgres.UnsignedFlag)
	if types.AggregateEvalType([]*types.FieldType{intFT, unsigned}, &flag) != types.ETDecimal || flag&postgres.UnsignedFlag != 0 || flag&postgres.BinaryFlag == 0 || flag&postgres.NotNullFlag == 0 {
		t.Fatal("mixed-sign aggregation flags changed")
	}
	if types.ETInt.IsStringKind() || !types.ETDatetime.IsStringKind() || !types.ETJson.IsStringKind() {
		t.Fatal("evaluation string categories changed")
	}
}
