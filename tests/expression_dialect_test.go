package parser_test

import (
	"testing"

	dialectast "github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/parser"
)

func TestParsePostgresUnknownTruthCompatibility(t *testing.T) {
	const sql = "SELECT a IS UNKNOWN, a IS NOT UNKNOWN"
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	for i, want := range []struct {
		not   bool
		truth int64
	}{{not: true}, {truth: 1}} {
		expr, ok := stmt.Fields.Items[i].Expr.(*dialectast.IsTruthExpr)
		if !ok || expr.Not != want.not || expr.True != want.truth {
			t.Fatalf("unknown predicate %d = %#v", i, stmt.Fields.Items[i].Expr)
		}
	}
}

func TestParsePostgresILikeCompatibility(t *testing.T) {
	const sql = "SELECT a NOT ILIKE 'x%' ESCAPE '!'"
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	expr, ok := stmt.Fields.Items[0].Expr.(*dialectast.PatternLikeExpr)
	if !ok || !expr.ILike || !expr.Not || expr.Escape == nil {
		t.Fatalf("ILIKE expression = %#v", stmt.Fields.Items[0].Expr)
	}
	span := expr.Span()
	if !span.Within(len(sql)) || sql[span.Start:span.End] != "a NOT ILIKE 'x%' ESCAPE '!'" {
		t.Fatalf("ILIKE expression has span %v", span)
	}
}

func TestParsePostgresSimilarToCompatibility(t *testing.T) {
	const similar = "a SIMILAR TO 'x%'"
	const notSimilarEscape = "a NOT SIMILAR TO 'y%' ESCAPE '!'"
	const sql = "SELECT " + similar + ", " + notSimilarEscape
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	for i, tc := range []struct {
		raw string
		not bool
	}{{raw: similar}, {raw: notSimilarEscape, not: true}} {
		expr, ok := stmt.Fields.Items[i].Expr.(*dialectast.PatternRegexpExpr)
		if !ok || expr.Not != tc.not {
			t.Fatalf("%s = %#v", tc.raw, stmt.Fields.Items[i].Expr)
		}
		span := expr.Span()
		if !span.Within(len(sql)) || sql[span.Start:span.End] != tc.raw {
			t.Fatalf("%s has span %v", tc.raw, span)
		}
	}
	if expr := stmt.Fields.Items[1].Expr.(*dialectast.PatternRegexpExpr); expr.Escape == nil {
		t.Fatal("SIMILAR TO ESCAPE expression was not preserved")
	}
}

func TestParsePostgresValuesRowCompatibility(t *testing.T) {
	const sql = "VALUES (1, 2), (3, 4)"
	stmt := mustParseOne(t, sql).(*dialectast.ValuesStmt)
	if len(stmt.Rows) != 2 {
		t.Fatalf("VALUES rows = %d, want 2", len(stmt.Rows))
	}
	for i, row := range stmt.Rows {
		if row == nil || row.RowCore() == nil || len(row.RowCore().Items) != 2 {
			t.Fatalf("VALUES row %d = %#v", i, row)
		}
	}
	if got := compactSQL(restoreNode(t, stmt)); got != sql {
		t.Fatalf("VALUES restore = %q, want %q", got, sql)
	}
	if _, err := parser.New().ParseOneStmt("VALUES ROW(1, 2)"); err == nil {
		t.Fatal("accepted MySQL-only ROW syntax in VALUES")
	}
}

func TestParsePostgresParameterIndirection(t *testing.T) {
	const sql = "SELECT $2[1]"
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	indirection := stmt.Fields.Items[0].Expr.(*dialectast.A_Indirection)
	param := indirection.Arg.(*dialectast.ParamMarkerExpr)
	span := param.Span()
	if param.Index != 1 || !span.Within(len(sql)) || sql[span.Start:span.End] != "$2" {
		t.Fatalf("subscripted parameter: index = %d, span = %v", param.Index, span)
	}
	if _, err := parser.New().ParseOneStmt("SELECT $0"); err == nil {
		t.Fatal("accepted a zero parameter number")
	}
}

func TestValuesParametersAndNamesAfterFailure(t *testing.T) {
	const sql = "/*é*/ VALUES ($2, \"名\"), ($1, \"名\")"
	p := parser.New()
	stmt, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	values := stmt.(*dialectast.ValuesStmt)
	if len(values.Rows) != 2 {
		t.Fatalf("VALUES rows=%d", len(values.Rows))
	}
	before := restoreNode(t, values)
	for _, bad := range []string{"VALUES ($1), (", "VALUES ROW($1)"} {
		if _, err := p.ParseOneStmt(bad); err == nil {
			t.Fatalf("accepted invalid VALUES %q", bad)
		}
	}
	if _, err := p.ParseOneStmt("VALUES ($1)"); err != nil {
		t.Fatal(err)
	}
	for i, row := range values.Rows {
		items := row.RowCore().Items
		if len(items) != 2 {
			t.Fatalf("row %d items=%d", i, len(items))
		}
		param := items[0].(*dialectast.ParamMarkerExpr)
		raw, err := param.Span().Slice(sql)
		want := []string{"$2", "$1"}[i]
		if err != nil || raw != want || param.Index != 1-i {
			t.Fatalf("row %d parameter index=%d raw=%q error=%v", i, param.Index, raw, err)
		}
		name := items[1].(*dialectast.ColumnNameExpr).Name.Parts[0]
		raw, err = name.Span.Slice(sql)
		if err != nil || raw != "\"名\"" || name.Raw != raw || name.Name != "名" {
			t.Fatalf("row %d name=%#v raw=%q error=%v", i, name, raw, err)
		}
	}
	rows, parameters := 0, 0
	_, ok := values.Accept(&projectionVisitor{
		enter: func(n dialectast.Node) (dialectast.Node, bool) {
			switch n.(type) {
			case *dialectast.RowExpr:
				rows++
			case *dialectast.ParamMarkerExpr:
				parameters++
			}
			return n, false
		},
		leave: func(n dialectast.Node) (dialectast.Node, bool) { return n, true },
	})
	if !ok || rows != 2 || parameters != 2 {
		t.Fatalf("VALUES visitor ok=%v rows=%d parameters=%d", ok, rows, parameters)
	}
	if got := restoreNode(t, values); got != before {
		t.Fatalf("retained VALUES changed after reuse: %q, want %q", got, before)
	}
}
