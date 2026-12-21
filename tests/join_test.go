package parser_test

import (
	"reflect"
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func TestJoinConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from string
		kind       pkast.JoinType
		on, using  bool
		natural    bool
	}{
		{name: "cross", from: `"表" CROSS JOIN b`, kind: pkast.JoinTypeCross},
		{name: "inner on", from: `"表" JOIN b ON $2=$3`, kind: pkast.JoinTypeInner, on: true},
		{name: "inner using", from: `"表" INNER JOIN b USING ("列.点")`, kind: pkast.JoinTypeInner, using: true},
		{name: "left on", from: `"表" LEFT OUTER JOIN b ON $2=$3`, kind: pkast.JoinTypeLeft, on: true},
		{name: "right using", from: `"表" RIGHT JOIN b USING ("列.点")`, kind: pkast.JoinTypeRight, using: true},
		{name: "full on", from: `"表" FULL JOIN b ON $2=$3`, kind: pkast.JoinTypeFull, on: true},
		{name: "natural", from: `"表" NATURAL JOIN b`, kind: pkast.JoinTypeInner, natural: true},
		{name: "natural left", from: `"表" NATURAL LEFT JOIN b`, kind: pkast.JoinTypeLeft, natural: true},
		{name: "grouped right", from: `"表" JOIN (b LEFT JOIN c ON $2=$3) ON true`, kind: pkast.JoinTypeInner, on: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT $1 FROM " + tc.from
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT $1 FROM t JOIN"); err == nil {
				t.Fatal("accepted join without right operand")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			join := fromClause(t, node.(*ast.SelectStmt).From).Table.(*ast.Join)
			if join.Type != tc.kind || join.Natural != tc.natural || (join.On != nil) != tc.on || (len(join.Using) == 1) != tc.using {
				t.Fatalf("join=%#v", join)
			}
			if raw, err := join.Span().Slice(sql); err != nil || raw != tc.from {
				t.Fatalf("join raw=%q, want %q, error=%v", raw, tc.from, err)
			}
			if tc.using {
				id := join.Using[0].Parts[0]
				if len(join.Using[0].Parts) != 1 || id.Name != "列.点" || id.Raw != `"列.点"` || id.Quote != lex.QuoteDouble {
					t.Fatalf("using identifier=%#v", id)
				}
				if raw, err := id.Span.Slice(sql); err != nil || raw != `"列.点"` {
					t.Fatalf("using raw=%q error=%v", raw, err)
				}
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained join changed: %q, want %q", got, before)
			}
		})
	}
}

func TestJoinUsingAliasDiagnosticAndReuse(t *testing.T) {
	p := parser.New()
	const sql = `SELECT * FROM t JOIN u USING ("列.点") AS "合"`
	node, err := p.ParseOneStmt(sql)
	if err != nil {
		t.Fatal(err)
	}
	before := restoreString(t, node)
	if _, err := p.ParseOneStmt(`SELECT * FROM t JOIN u USING (id) AS m(x)`); err == nil || !strings.Contains(err.Error(), "USING alias cannot have column aliases") {
		t.Fatalf("invalid USING alias error=%v", err)
	}
	if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
		t.Fatal(err)
	}
	join := fromClause(t, node.(*ast.SelectStmt).From).Table.(*ast.Join)
	if join.UsingAlias.Name != "合" || join.UsingAlias.Raw != `"合"` || join.UsingAlias.Quote != lex.QuoteDouble {
		t.Fatalf("using alias=%#v", join.UsingAlias)
	}
	if raw, err := join.UsingAlias.Span.Slice(sql); err != nil || raw != `"合"` {
		t.Fatalf("alias raw=%q error=%v", raw, err)
	}
	if got := restoreString(t, node); got != before {
		t.Fatalf("retained USING alias changed: %q, want %q", got, before)
	}
}

func TestJoinSharedCore(t *testing.T) {
	for _, tc := range []struct {
		name       string
		sql        string
		joinType   pkast.JoinType
		on         bool
		using      int
		natural    bool
		leftAlias  string
		rightAlias string
	}{
		{name: "right on", sql: `SELECT * FROM t AS l RIGHT JOIN u AS r ON l.id = r.id`, joinType: pkast.JoinTypeRight, on: true, leftAlias: "l", rightAlias: "r"},
		{name: "left using", sql: `SELECT * FROM t AS l LEFT JOIN u AS r USING (id)`, joinType: pkast.JoinTypeLeft, using: 1, leftAlias: "l", rightAlias: "r"},
		{name: "natural", sql: `SELECT * FROM t NATURAL JOIN u`, joinType: pkast.JoinTypeInner, natural: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseSelect(t, tc.sql)
			if stmt.From == nil {
				t.Fatal("shared FROM clause is nil")
			}
			from := stmt.From.FromClauseCore()
			if from == nil {
				t.Fatal("shared FROM core is nil")
			}
			join, ok := from.Table.(pkast.JoinExprNode)
			if !ok || join.JoinExprCore() == nil {
				t.Fatalf("FROM = %T, want shared JoinExprNode", from.Table)
			}
			core := join.JoinExprCore()
			if core.Type != tc.joinType || core.Natural != tc.natural || (core.On != nil) != tc.on || len(core.Using) != tc.using {
				t.Fatalf("shared JOIN core = %#v", core)
			}
			for _, side := range []struct {
				name, alias string
				node        pkast.ResultSetNode
			}{{"left", tc.leftAlias, core.Left}, {"right", tc.rightAlias, core.Right}} {
				source, ok := side.node.(pkast.TableSourceNode)
				if !ok || source.TableSourceCore() == nil {
					t.Fatalf("%s source = %T, want shared TableSourceNode", side.name, side.node)
				}
				if got := source.TableSourceCore().Alias.Name; got != side.alias {
					t.Fatalf("%s alias = %q, want %q", side.name, got, side.alias)
				}
			}
		})
	}
	if reflect.TypeFor[ast.JoinExprNode]() != reflect.TypeFor[pkast.JoinExprNode]() || reflect.TypeFor[ast.JoinType]() != reflect.TypeFor[pkast.JoinType]() {
		t.Fatal("join interfaces are not shared aliases")
	}
}

func TestJoinRestore(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"inner", `SELECT * FROM t JOIN u ON t.id = u.id;`, `SELECT * FROM "t" INNER JOIN "u" ON "t"."id"="u"."id"`},
		{"cross", `SELECT * FROM t CROSS JOIN u;`, `SELECT * FROM "t" CROSS JOIN "u"`},
		{"left outer", `SELECT * FROM t LEFT OUTER JOIN u USING (id);`, `SELECT * FROM "t" LEFT JOIN "u" USING ("id")`},
		{"full", `SELECT * FROM t FULL JOIN u ON true;`, `SELECT * FROM "t" FULL JOIN "u" ON TRUE`},
		{"natural", `SELECT * FROM t NATURAL JOIN u;`, `SELECT * FROM "t" NATURAL INNER JOIN "u"`},
		{"using alias", `SELECT * FROM t JOIN u USING (id, "Tenant") AS m;`, `SELECT * FROM "t" INNER JOIN "u" USING ("id", "Tenant") AS "m"`},
		{"nested", `SELECT * FROM (t JOIN u USING (id)) AS x JOIN v ON true;`, `SELECT * FROM ("t" INNER JOIN "u" USING ("id")) AS "x" INNER JOIN "v" ON TRUE`},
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

func TestJoinUsingAlias(t *testing.T) {
	stmt := mustParseSelect(t, `SELECT * FROM t JOIN u USING (id) AS "Merged";`)
	join, ok := fromClause(t, stmt.From).Table.(*ast.Join)
	if !ok {
		t.Fatalf("FROM = %T, want *ast.Join", fromClause(t, stmt.From).Table)
	}
	if len(join.Using) != 1 || join.Using[0].Parts[0].Name != "id" {
		t.Fatalf("using = %#v", join.Using)
	}
	if join.UsingAlias.Name != "Merged" || join.UsingAlias.Quote != lex.QuoteDouble {
		t.Fatalf("using alias = %#v", join.UsingAlias)
	}
}

func TestJoinVisitor(t *testing.T) {
	stmt := mustParseSelect(t, `SELECT * FROM t JOIN u ON t.id = u.id;`)
	join, ok := fromClause(t, stmt.From).Table.(*ast.Join)
	if !ok {
		t.Fatalf("FROM = %T, want *ast.Join", fromClause(t, stmt.From).Table)
	}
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
	if _, ok := join.Accept(visitor); !ok {
		t.Fatal("visitor failed")
	}
	left, ok := join.Left.(*ast.TableSource)
	if !ok {
		t.Fatalf("left = %T", join.Left)
	}
	if name, ok := left.Source.(*ast.TableName); !ok || name.Name.Parts[0].Name != "new" {
		t.Fatalf("left source = %#v", left.Source)
	}
	visited := 0
	visitor.enter = func(n ast.Node) (ast.Node, bool) {
		visited++
		return n, false
	}
	visitor.leave = func(n ast.Node) (ast.Node, bool) { return n, true }
	if _, ok := join.Accept(visitor); !ok || visited == 0 {
		t.Fatalf("visitor: ok=%v visited=%d", ok, visited)
	}
	stopped := 0
	visitor.enter = func(n ast.Node) (ast.Node, bool) {
		stopped++
		return n, false
	}
	visitor.leave = func(n ast.Node) (ast.Node, bool) {
		stopped++
		return n, false
	}
	if _, ok := join.Accept(visitor); ok {
		t.Fatal("visitor stop was ignored")
	}
}

func TestJoinInvalidRestore(t *testing.T) {
	tests := []struct {
		name string
		node ast.Node
	}{
		{"nil join", (*ast.Join)(nil)},
		{"missing left", &ast.Join{}},
		{"typed nil left", &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{Left: (*ast.TableSource)(nil)}}},
		{"typed nil right", &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{Left: &ast.TableSource{}, Right: (*ast.TableSource)(nil)}}},
		{"unknown type", &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{Left: &ast.TableSource{}, Right: &ast.TableSource{}}}},
		{"on and using", &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{
			Left:  &ast.TableSource{},
			Right: &ast.TableSource{},
			On:    &ast.ColumnNameExpr{},
			Using: []ast.QualifiedName{{Parts: []lex.Ident{{Name: "id"}}}},
		}}},
		{"using alias without columns", &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{
			Left:  &ast.TableSource{},
			Right: &ast.TableSource{},
		}, UsingAlias: lex.Ident{Name: "m"}}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var out strings.Builder
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, &out)
			if err := tt.node.Restore(ctx); err == nil {
				t.Fatal("invalid join restored without error")
			}
		})
	}
}
