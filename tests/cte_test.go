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

func TestCTESharedCore(t *testing.T) {
	stmt := mustParseSelect(t, `WITH "Cte" ("Col") AS (SELECT 1) SELECT 1;`)
	if stmt.With == nil || len(stmt.With.WithClauseCore().CTEs) != 1 {
		t.Fatalf("with = %#v", stmt.With)
	}
	shared := stmt.With
	with, ok := stmt.With.(*ast.WithClause)
	if !ok || shared.WithClauseCore() != &with.BaseWithClause {
		t.Fatal("shared with core does not refer to the dialect node's data")
	}
	cte, ok := stmt.With.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
	if !ok {
		t.Fatalf("cte type = %T", stmt.With.WithClauseCore().CTEs[0])
	}
	var cteNode pkast.CTENode = cte
	if cteNode.CTECore() != &cte.BaseCommonTableExpression {
		t.Fatal("shared cte core does not refer to the dialect node's data")
	}
	if cte.Name.Name != "Cte" || cte.Name.Raw != `"Cte"` || cte.Name.Quote != lex.QuoteDouble {
		t.Fatalf("cte name = %#v", cte.Name)
	}
	if len(cte.Columns) != 1 || cte.Columns[0].Name != "Col" || cte.Columns[0].Quote != lex.QuoteDouble {
		t.Fatalf("cte columns = %#v", cte.Columns)
	}
	if reflect.TypeFor[ast.CTENode]() != reflect.TypeFor[pkast.CTENode]() || reflect.TypeFor[ast.WithClauseNode]() != reflect.TypeFor[pkast.WithClauseNode]() {
		t.Fatal("CTE interfaces are not shared aliases")
	}
}

func TestCTEPositions(t *testing.T) {
	const sql = `WITH "Cte" ("Col") AS (SELECT 1) SELECT 1;`
	stmt := mustParseSelect(t, sql)
	cte := stmt.With.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
	nameStart := strings.Index(sql, `"Cte"`)
	if cte.Name.Span != (loc.Span{Start: loc.ByteOffset(nameStart), End: loc.ByteOffset(nameStart + 5)}) {
		t.Fatalf("cte name span = %v", cte.Name.Span)
	}
	columnStart := strings.Index(sql, `"Col"`)
	if cte.Columns[0].Span != (loc.Span{Start: loc.ByteOffset(columnStart), End: loc.ByteOffset(columnStart + 5)}) {
		t.Fatalf("cte column span = %v", cte.Columns[0].Span)
	}
}

func TestCTERestore(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"plain", `WITH c AS (SELECT 1) SELECT 1;`, `WITH "c" AS (SELECT 1) SELECT 1`},
		{"materialized", `WITH c AS MATERIALIZED (SELECT 1) SELECT 1;`, `WITH "c" AS MATERIALIZED (SELECT 1) SELECT 1`},
		{"not materialized", `WITH c AS NOT MATERIALIZED (SELECT 1) SELECT 1;`, `WITH "c" AS NOT MATERIALIZED (SELECT 1) SELECT 1`},
		{"recursive", `WITH RECURSIVE c(n) AS (SELECT 1 UNION ALL SELECT n FROM c) SELECT 1;`, `WITH RECURSIVE "c" ("n") AS (SELECT 1 UNION ALL SELECT "n" FROM "c") SELECT 1`},
		{"search", `WITH RECURSIVE c(n) AS (SELECT 1) SEARCH DEPTH FIRST BY n SET seq SELECT 1;`, `WITH RECURSIVE "c" ("n") AS (SELECT 1) SEARCH DEPTH FIRST BY "n" SET "seq" SELECT 1`},
		{"cycle", `WITH RECURSIVE c(n) AS (SELECT 1) CYCLE n SET mark TO true DEFAULT false USING path SELECT 1;`, `WITH RECURSIVE "c" ("n") AS (SELECT 1) CYCLE "n" SET "mark" TO TRUE DEFAULT FALSE USING "path" SELECT 1`},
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

func TestCTEVisitor(t *testing.T) {
	stmt := mustParseSelect(t, `WITH c AS (SELECT 1) SELECT 1;`)
	visited := 0
	visitor := &projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) {
			visited++
			return n, false
		},
		leave: func(n ast.Node) (ast.Node, bool) { return n, true },
	}
	if _, ok := stmt.With.Accept(visitor); !ok || visited == 0 {
		t.Fatalf("visitor: ok=%v visited=%d", ok, visited)
	}
	replacement := &ast.CommonTableExpression{BaseCommonTableExpression: pkast.BaseCommonTableExpression{
		Name:  lex.Ident{Name: "other"},
		Query: &ast.SelectStmt{},
	}}
	visitor.enter = func(n ast.Node) (ast.Node, bool) { return n, false }
	visitor.leave = func(n ast.Node) (ast.Node, bool) {
		if _, ok := n.(*ast.CommonTableExpression); ok {
			return replacement, true
		}
		return n, true
	}
	if _, ok := stmt.With.Accept(visitor); !ok {
		t.Fatal("visitor failed")
	}
	if stmt.With.WithClauseCore().CTEs[0] != ast.CTENode(replacement) {
		t.Fatalf("cte = %#v", stmt.With.WithClauseCore().CTEs[0])
	}
}

func TestCTENamesOptionsAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, suffix string
		columns      bool
		order, limit bool
		lock         ast.SelectLockType
	}{
		{"plain", `SELECT * FROM "名"`, true, false, false, ast.SelectLockNone},
		{"order", `SELECT * FROM "名" ORDER BY 1`, true, true, false, ast.SelectLockNone},
		{"lock before limit", `SELECT * FROM "名" FOR UPDATE LIMIT $2`, true, false, true, ast.SelectLockForUpdate},
		{"limit before lock", `SELECT * FROM "名" LIMIT $2 FOR SHARE`, true, false, true, ast.SelectLockForShare},
		{"set operation", `SELECT * FROM "名" UNION SELECT * FROM "名"`, true, false, false, ast.SelectLockNone},
		{"values", `VALUES ($2)`, true, false, false, ast.SelectLockNone},
		{"table", `TABLE "名"`, true, false, false, ast.SelectLockNone},
		{"no columns", `SELECT * FROM "名"`, false, false, false, ast.SelectLockNone},
	} {
		t.Run(tc.name, func(t *testing.T) {
			cteSQL := `"名" AS (SELECT $1)`
			if tc.columns {
				cteSQL = `"名" ("列") AS (SELECT $1)`
			}
			sql := "WITH " + cteSQL + " " + tc.suffix
			p := parser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, stmt)
			if _, err := p.ParseOneStmt(`WITH "名" AS (SELECT $1) SELECT * FROM`); err == nil {
				t.Fatal("accepted incomplete WITH query")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			var with ast.WithClauseNode
			switch query := stmt.(type) {
			case *ast.SelectStmt:
				with = query.With
				if (query.OrderBy != nil) != tc.order || (query.Limit != nil) != tc.limit || query.LockTp != tc.lock {
					t.Fatalf("order=%v limit=%v lock=%v", query.OrderBy, query.Limit, query.LockTp)
				}
			case *ast.SetOprStmt:
				with = query.With
			case *ast.QueryTailStmt:
				with = query.With
			default:
				t.Fatalf("query type = %T", stmt)
			}
			if with == nil || len(with.WithClauseCore().CTEs) != 1 {
				t.Fatalf("with = %#v", with)
			}
			cte := with.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
			if raw, err := cte.Name.Span.Slice(sql); err != nil || raw != `"名"` || cte.Name.Raw != raw || cte.Name.Name != "名" {
				t.Fatalf("cte name=%#v raw=%q error=%v", cte.Name, raw, err)
			}
			if tc.columns {
				if len(cte.Columns) != 1 || cte.Columns[0].Name != "列" {
					t.Fatalf("cte columns = %#v", cte.Columns)
				}
				if raw, err := cte.Columns[0].Span.Slice(sql); err != nil || raw != `"列"` {
					t.Fatalf("column raw=%q error=%v", raw, err)
				}
			} else if cte.Columns != nil {
				t.Fatalf("absent columns = %#v", cte.Columns)
			}
			if raw, err := cte.Span().Slice(sql); err != nil || raw != cteSQL {
				t.Fatalf("cte span selects %q, want %q, error=%v", raw, cteSQL, err)
			}
			param := cte.Query.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr)
			if raw, err := param.Span().Slice(sql); err != nil || raw != "$1" || param.Index != 0 {
				t.Fatalf("body parameter=%#v raw=%q error=%v", param, raw, err)
			}
			if got := restoreString(t, stmt); got != before {
				t.Fatalf("retained WITH changed: %q, want %q", got, before)
			}
		})
	}
}

func TestCTESearchCycleDefaults(t *testing.T) {
	for _, tc := range []struct {
		name, order string
		breadth     bool
	}{
		{"depth", "DEPTH", false},
		{"breadth", "BREADTH", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			searchSQL := "SEARCH " + tc.order + ` FIRST BY "列" SET seq`
			const cycleSQL = `CYCLE "列" SET mark USING path`
			sql := `WITH RECURSIVE "名" ("列") AS (SELECT $1) ` + searchSQL + " " + cycleSQL + ` SELECT * FROM "名"`
			stmt := mustParseSelect(t, sql)
			cte := stmt.With.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
			if !stmt.With.WithClauseCore().IsRecursive || cte.Search == nil || cte.Cycle == nil {
				t.Fatalf("recursive cte = %#v", cte)
			}
			if cte.Search.SearchBreadthFirst != tc.breadth || cte.Search.SearchSeqColumn != "seq" || cte.Search.Location != -1 || cte.Cycle.Location != -1 {
				t.Fatalf("search=%#v cycle=%#v", cte.Search, cte.Cycle)
			}
			if raw, err := cte.Search.Span().Slice(sql); err != nil || raw != searchSQL {
				t.Fatalf("search span=%q error=%v", raw, err)
			}
			if raw, err := cte.Cycle.Span().Slice(sql); err != nil || raw != cycleSQL {
				t.Fatalf("cycle span=%q error=%v", raw, err)
			}
			for _, value := range []struct {
				expr ast.Node
				want string
			}{{cte.Cycle.CycleMarkValue, "true"}, {cte.Cycle.CycleMarkDefault, "false"}} {
				literal, ok := value.expr.(*ast.LiteralExpr)
				if !ok || literal.Value != value.want || literal.Span().Valid() {
					t.Fatalf("synthetic boolean=%#v, want %s", value.expr, value.want)
				}
			}
			if got := restoreString(t, stmt); !strings.Contains(got, "TO TRUE DEFAULT FALSE") {
				t.Fatalf("implicit cycle defaults lost: %s", got)
			}
		})
	}
}

func TestCTEInvalidRestore(t *testing.T) {
	tests := []struct {
		name string
		node ast.Node
	}{
		{"nil clause", (*ast.WithClause)(nil)},
		{"nil cte", &ast.WithClause{BaseWithClause: pkast.BaseWithClause{CTEs: []ast.CTENode{(*ast.CommonTableExpression)(nil)}}}},
		{"nil cte body", &ast.CommonTableExpression{}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var out strings.Builder
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, &out)
			if err := tt.node.Restore(ctx); err == nil {
				t.Fatal("invalid CTE restored without error")
			}
		})
	}
}
