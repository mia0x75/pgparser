package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
)

func TestExpressionSourceProvenance(t *testing.T) {
	t.Run("qualified function name", func(t *testing.T) {
		sql := "/*é*/ SELECT \"S\".\"F\"\"é\"($1)"
		stmt := mustParseSelect(t, sql)
		call := stmt.Fields.Items[0].Expr.(*ast.FuncCallExpr)
		if len(call.Name.Parts) != 2 {
			t.Fatalf("function name parts = %#v", call.Name.Parts)
		}
		want := []struct {
			name, raw string
			quote     lex.QuoteStyle
			span      loc.Span
		}{
			{"S", `"S"`, lex.QuoteDouble, loc.Span{Start: 14, End: 17}},
			{`F"é`, `"F""é"`, lex.QuoteDouble, loc.Span{Start: 18, End: 25}},
		}
		for i, part := range call.Name.Parts {
			got := part
			if got.Name != want[i].name || got.Raw != want[i].raw || got.Quote != want[i].quote || got.Span != want[i].span {
				t.Fatalf("function name part %d = %#v, want %#v", i, got, want[i])
			}
		}
		if got, err := call.Name.Span.Slice(sql); err != nil || got != `"S"."F""é"` {
			t.Fatalf("function name span = %q/%v", got, err)
		}
		if got, err := call.Args[0].Span().Slice(sql); err != nil || got != "$1" {
			t.Fatalf("argument span = %q/%v", got, err)
		}
	})

	t.Run("typed string keeps decoded value and gets source span", func(t *testing.T) {
		sql := "/*é*/ SELECT timestamp '2000-01-01'"
		stmt := mustParseSelect(t, sql)
		cast := stmt.Fields.Items[0].Expr.(*ast.FuncCastExpr)
		literal := cast.Expr.(*ast.LiteralExpr)
		if literal.GetValue() != "2000-01-01" || literal.Raw != "" {
			t.Fatalf("typed literal = %#v", literal)
		}
		start := loc.ByteOffset(strings.Index(sql, "'2000-01-01'"))
		want := loc.Span{Start: start, End: start + loc.ByteOffset(len("'2000-01-01'"))}
		if literal.Span() != want {
			t.Fatalf("typed literal span = %v, want %v", literal.Span(), want)
		}
	})
}
