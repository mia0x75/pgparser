package parser_test

import (
	"reflect"
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func TestTableSourceConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from, kind string
		lateral, only    bool
		columns, defs    int
	}{
		{name: "plain", from: `"库"."表"`, kind: "table"},
		{name: "inherit star", from: `"库"."表" *`, kind: "table"},
		{name: "only", from: `ONLY "库"."表"`, kind: "table", only: true},
		{name: "only parentheses", from: `ONLY ("库"."表")`, kind: "table", only: true},
		{name: "alias columns", from: `"表" AS "别"("列")`, kind: "table", columns: 1},
		{name: "sample", from: `"表" AS "别" TABLESAMPLE app."Sampler"(2) REPEATABLE (3)`, kind: "table"},
		{name: "derived select", from: `(SELECT $2) AS "别"("列")`, kind: "select", columns: 1},
		{name: "lateral select", from: `LATERAL (SELECT $2) AS "别"`, kind: "select", lateral: true},
		{name: "grouped join", from: `(t JOIN u USING(id)) AS "别"`, kind: "join"},
		{name: "function", from: `f() WITH ORDINALITY AS "别"("列" int)`, kind: "function", defs: 1},
		{name: "lateral function", from: `LATERAL f($2) AS "别"`, kind: "function", lateral: true},
		{name: "rows from", from: `ROWS FROM(f() AS ("列" int), g()) WITH ORDINALITY AS "别"`, kind: "rows"},
		{name: "xml", from: `XMLTABLE('/r' PASSING '<r/>' COLUMNS c int) AS "别"`, kind: "xml"},
		{name: "lateral xml", from: `LATERAL XMLTABLE('/r' PASSING '<r/>' COLUMNS c int) AS "别"`, kind: "xml", lateral: true},
		{name: "json", from: `JSON_TABLE('{}', '$' COLUMNS(c int)) AS "别"`, kind: "json"},
		{name: "lateral json", from: `LATERAL JSON_TABLE('{}', '$' COLUMNS(c int)) AS "别"`, kind: "json", lateral: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT $1 FROM " + tc.from
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT $1 FROM"); err == nil {
				t.Fatal("accepted missing table source")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			source := fromClause(t, node.(*ast.SelectStmt).From).Table.(*ast.TableSource)
			if source.Lateral != tc.lateral || source.Only != tc.only || len(source.Columns) != tc.columns || len(source.ColDefs) != tc.defs {
				t.Fatalf("source=%#v", source)
			}
			if raw, err := source.Span().Slice(sql); err != nil || raw != tc.from {
				t.Fatalf("source raw=%q, want %q, error=%v", raw, tc.from, err)
			}
			kind := ""
			switch value := source.Source.(type) {
			case *ast.TableName:
				kind = "table"
				if tc.name == "plain" || tc.name == "inherit star" || tc.only {
					if raw, err := value.Name.Span.Slice(sql); err != nil || raw != `"库"."表"` {
						t.Fatalf("qualified name raw=%q error=%v", raw, err)
					}
				}
			case *ast.SelectStmt:
				kind = "select"
			case *ast.Join:
				kind = "join"
			case *ast.TableFunction:
				kind = "function"
				if value.Span().Valid() || value.WithOrdinality != (tc.name == "function") {
					t.Fatalf("function span=%v ordinality=%v", value.Span(), value.WithOrdinality)
				}
			case *ast.RowsFromExpr:
				kind = "rows"
				if value.Span().Valid() || !value.WithOrdinality || len(value.Functions) != 2 || len(value.Functions[0].ColDefs) != 1 || !value.Functions[0].Span().Valid() {
					t.Fatalf("rows from=%#v span=%v", value, value.Span())
				}
			case *ast.XMLTableExpr:
				kind = "xml"
			case *ast.JSONTableExpr:
				kind = "json"
			}
			if kind != tc.kind {
				t.Fatalf("source type=%T, want %s", source.Source, tc.kind)
			}
			if strings.Contains(tc.from, `"别"`) {
				if source.Alias.Name != "别" || source.Alias.Raw != `"别"` {
					t.Fatalf("alias=%#v", source.Alias)
				}
			} else if source.Alias.Present() || source.Alias.Span.Valid() {
				t.Fatalf("absent alias=%#v", source.Alias)
			}
			if tc.name == "sample" {
				sample := source.TableSample
				if sample == nil || sample.Method != "app.Sampler" || len(sample.MethodParts) != 2 || len(sample.Args) != 1 || sample.Repeatable == nil {
					t.Fatalf("sample=%#v", sample)
				}
				if raw, err := sample.Span().Slice(sql); err != nil || raw != `TABLESAMPLE app."Sampler"(2) REPEATABLE (3)` {
					t.Fatalf("sample raw=%q error=%v", raw, err)
				}
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained source changed: %q, want %q", got, before)
			}
		})
	}
}

func TestRelationAliasConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"update bare", `UPDATE "表" "别" SET c=1`},
		{"update as", `UPDATE "表" AS "别" SET c=1`},
		{"delete as", `DELETE FROM "表" AS "别" WHERE true`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			node, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT $1 FROM"); err == nil {
				t.Fatal("accepted missing table source")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			var source *ast.TableSource
			switch stmt := node.(type) {
			case *ast.UpdateStmt:
				source = stmt.Table.(*ast.TableSource)
			case *ast.DeleteStmt:
				source = stmt.Table.(*ast.TableSource)
			}
			if source == nil || source.Alias.Name != "别" || source.Alias.Raw != `"别"` {
				t.Fatalf("relation alias=%#v", source)
			}
			if raw, err := source.Alias.Span.Slice(tc.sql); err != nil || raw != `"别"` {
				t.Fatalf("alias raw=%q error=%v", raw, err)
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained relation changed: %q, want %q", got, before)
			}
		})
	}
}

func TestTableSourceSharedCore(t *testing.T) {
	const sql = `SELECT * FROM "S"."T" AS "Alias"("A", B);`
	stmt := mustParseSelect(t, sql)
	source, ok := fromClause(t, stmt.From).Table.(*ast.TableSource)
	if !ok {
		t.Fatalf("single FROM = %T, want *ast.TableSource", fromClause(t, stmt.From).Table)
	}
	var sharedSource pkast.TableSourceNode = source
	sharedFrom := stmt.From
	if sharedSource.TableSourceCore() != &source.BaseTableSource || sharedFrom.FromClauseCore() != &fromClause(t, stmt.From).BaseFromClause {
		t.Fatal("shared core does not refer to the dialect node's data")
	}
	checkIdent := func(got lex.Ident, name, raw string, quote lex.QuoteStyle) {
		t.Helper()
		start := strings.Index(sql, raw)
		want := lex.Ident{Name: name, Raw: raw, Quote: quote, Span: loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}}
		if got != want {
			t.Fatalf("identifier = %#v, want %#v", got, want)
		}
	}
	checkIdent(source.Alias, "Alias", `"Alias"`, lex.QuoteDouble)
	if len(source.Columns) != 2 {
		t.Fatalf("columns = %#v", source.Columns)
	}
	checkIdent(source.Columns[0], "A", `"A"`, lex.QuoteDouble)
	checkIdent(source.Columns[1], "b", "B", lex.QuoteUnquoted)
	table := source.Source.(*ast.TableName)
	if len(table.Name.Parts) != 2 {
		t.Fatalf("table name = %#v", table.Name)
	}
	checkIdent(table.Name.Parts[0], "S", `"S"`, lex.QuoteDouble)
	checkIdent(table.Name.Parts[1], "T", `"T"`, lex.QuoteDouble)
	if source.Span() != (loc.Span{Start: 14, End: loc.ByteOffset(len(sql) - 1)}) || stmt.From.Span().Start != 9 {
		t.Fatalf("source/from spans = %v/%v", source.Span(), stmt.From.Span())
	}
	if reflect.TypeFor[ast.TableSourceNode]() != reflect.TypeFor[pkast.TableSourceNode]() || reflect.TypeFor[ast.FromClauseNode]() != reflect.TypeFor[pkast.FromClauseNode]() {
		t.Fatal("source/from interfaces are not shared aliases")
	}
}

func TestTableSourceDialectRestore(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"only sample", `SELECT * FROM ONLY "S"."T" AS t TABLESAMPLE system (1) REPEATABLE (2);`, `SELECT * FROM ONLY "S"."T" AS "t" TABLESAMPLE SYSTEM(1) REPEATABLE (2)`},
		{"lateral values", `SELECT * FROM LATERAL (VALUES (1)) AS v(x);`, `SELECT * FROM LATERAL (VALUES (1)) AS "v"("x")`},
		{"joined source alias", `SELECT * FROM (t JOIN u USING (id)) AS j(a, b);`, `SELECT * FROM ("t" INNER JOIN "u" USING ("id")) AS "j"("a", "b")`},
		{"function definitions", `SELECT * FROM f() AS t(x int);`, `SELECT * FROM F() AS "t"("x" INTEGER)`},
		{"using alias", `SELECT * FROM t JOIN u USING (id) AS "Merged";`, `SELECT * FROM "t" INNER JOIN "u" USING ("id") AS "Merged"`},
		{"nested query joins", `SELECT * FROM t JOIN (SELECT * FROM u JOIN v USING (id)) AS s ON true;`, `SELECT * FROM "t" INNER JOIN (SELECT * FROM "u" INNER JOIN "v" USING ("id")) AS "s" ON TRUE`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			stmt := mustParseSelect(t, tt.sql)
			got := restoreString(t, stmt)
			if got != tt.want {
				t.Fatalf("restore = %q, want %q", got, tt.want)
			}
			if again := restoreString(t, mustParseOne(t, got)); again != got {
				t.Fatalf("second restore = %q, want %q", again, got)
			}
		})
	}
}

func TestTableSourceVisitor(t *testing.T) {
	source := &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: &ast.TableName{}}}
	clause := &ast.FromClause{BaseFromClause: pkast.BaseFromClause{Table: source}}
	replacement := &ast.TableName{BaseTableRef: pkast.BaseTableRef{Name: ast.QualifiedName{Parts: []lex.Ident{{Name: "new"}}}}}
	visitor := &projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) { return n, false },
		leave: func(n ast.Node) (ast.Node, bool) {
			if _, ok := n.(*ast.TableName); ok {
				return replacement, true
			}
			return n, true
		},
	}
	if updated, ok := clause.Accept(visitor); !ok || updated != clause || source.Source != replacement {
		t.Fatalf("visitor replacement: node=%T ok=%v source=%#v", updated, ok, source.Source)
	}
	visitor.leave = func(n ast.Node) (ast.Node, bool) {
		if _, ok := n.(*ast.TableName); ok {
			return &ast.WildcardExpr{}, true
		}
		return n, true
	}
	if _, ok := clause.Accept(visitor); ok {
		t.Fatal("incompatible source replacement was accepted")
	}
	visited := 0
	visitor.enter = func(n ast.Node) (ast.Node, bool) {
		visited++
		return n, true
	}
	visitor.leave = func(n ast.Node) (ast.Node, bool) { return n, true }
	if _, ok := clause.Accept(visitor); !ok || visited != 1 {
		t.Fatalf("skip: ok=%v visited=%d", ok, visited)
	}
	visitor.enter = func(n ast.Node) (ast.Node, bool) { return n, false }
	visitor.leave = func(n ast.Node) (ast.Node, bool) { return n, false }
	if _, ok := clause.Accept(visitor); ok {
		t.Fatal("visitor stop was ignored")
	}
}

func TestTableSourceInvalidRestore(t *testing.T) {
	tests := []struct {
		name string
		node ast.Node
	}{
		{"nil source", (*ast.TableSource)(nil)},
		{"missing source", &ast.TableSource{}},
		{"typed nil source", &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: (*ast.TableName)(nil)}}},
		{"missing from", &ast.FromClause{}},
		{"typed nil from", &ast.FromClause{BaseFromClause: pkast.BaseFromClause{Table: (*ast.TableSource)(nil)}}},
		{"columns without alias", &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: &ast.TableName{}, Columns: []lex.Ident{{Name: "x"}}}}},
		{"only query", &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: &ast.ValuesStmt{}}, Only: true}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var out strings.Builder
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, &out)
			if err := tt.node.Restore(ctx); err == nil {
				t.Fatal("invalid source restored without error")
			}
		})
	}
}
