package parser_test

import (
	"testing"

	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
	parser "github.com/mia0x75/pgparser/parser"
)

func TestParseRecoversAfterPostgresErrors(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
	}{
		{name: "syntax", sql: "SELECT 1; SELECT FROM;"},
		{name: "lexer", sql: "SELECT 1; SELECT 'unterminated"},
		{name: "prefetched token", sql: "CLOSE format /* gap */ SELECT 2"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			shared := parser.New()
			if _, err := shared.Parse("SELECT 1"); err != nil {
				t.Fatal(err)
			}
			if stmts, err := shared.Parse(tc.sql); err == nil || stmts != nil {
				t.Fatalf("failed Parse = %v, %v, want nil statements and an error", stmts, err)
			}
			const sql = "DELETE FROM t"
			stmts, err := shared.Parse(sql)
			if err != nil || len(stmts) != 1 {
				t.Fatalf("recovered Parse returned %d statements, error %v", len(stmts), err)
			}
			if _, ok := stmts[0].(*ast.DeleteStmt); !ok {
				t.Fatalf("recovered statement = %T, want *ast.DeleteStmt", stmts[0])
			}
			if got := stmts[0].Text(); got != sql {
				t.Fatalf("recovered statement text = %q, want %q", got, sql)
			}
			if got, want := stmts[0].Span(), (loc.Span{Start: 0, End: loc.ByteOffset(len(sql))}); got != want {
				t.Fatalf("recovered statement span = %v, want %v", got, want)
			}
		})
	}
}

func TestParseBatchPreservesParameterNumbers(t *testing.T) {
	shared := parser.New()
	if stmts, err := shared.Parse("SELECT $1, $2; SELECT FROM;"); err == nil || stmts != nil {
		t.Fatalf("failed Parse = %v, %v, want nil statements and an error", stmts, err)
	}
	if stmts, err := shared.Parse("SELECT $0"); err == nil || stmts != nil {
		t.Fatalf("zero parameter Parse = %v, %v, want nil statements and an error", stmts, err)
	}
	const sql = "SELECT $2, $1, $2;; SELECT $1, $2, $1;"
	stmts, err := shared.Parse(sql)
	if err != nil || len(stmts) != 2 {
		t.Fatalf("Parse returned %d statements, error %v", len(stmts), err)
	}
	for i, want := range [][]int{{1, 0, 1}, {0, 1, 0}} {
		stmt, ok := stmts[i].(*ast.SelectStmt)
		if !ok {
			t.Fatalf("statement %d = %T, want *ast.SelectStmt", i, stmts[i])
		}
		if len(stmt.Fields.Items) != len(want) {
			t.Fatalf("statement %d has %d fields, want %d", i, len(stmt.Fields.Items), len(want))
		}
		for j, index := range want {
			param, ok := stmt.Fields.Items[j].Expr.(*ast.ParamMarkerExpr)
			if !ok {
				t.Fatalf("statement %d field %d = %T, want *ast.ParamMarkerExpr", i, j, stmt.Fields.Items[j].Expr)
			}
			if param.Index != index {
				t.Errorf("statement %d parameter %d index = %d, want %d", i, j, param.Index, index)
			}
		}
	}
}
