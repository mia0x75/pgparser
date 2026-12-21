package parser_test

import (
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	dialectast "github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/opcode"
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

func TestRestorePostgresTruthPredicates(t *testing.T) {
	for _, predicate := range []string{"TRUE", "NOT TRUE", "FALSE", "NOT FALSE", "UNKNOWN", "NOT UNKNOWN"} {
		t.Run(predicate, func(t *testing.T) {
			stmt := mustParseOne(t, "SELECT $1 IS /* test */ "+strings.ToLower(predicate))
			if got, want := restoreString(t, stmt), "SELECT $1 IS "+predicate; got != want {
				t.Errorf("Restore = %q, want %q", got, want)
			}
			var out strings.Builder
			stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.IsTruthExpr).Format(&out)
			if !strings.HasSuffix(out.String(), " IS "+predicate) {
				t.Errorf("Format = %q, want IS %s", out.String(), predicate)
			}
		})
	}
	const sql = "SELECT ($1 IS UNKNOWN) IS NOT FALSE,$2 IS TRUE,$3 IS NOT UNKNOWN"
	if got := restoreString(t, mustParseOne(t, sql)); got != sql {
		t.Errorf("Restore = %q, want %q", got, sql)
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

func TestBinaryOperatorConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, token string
		op          opcode.Op
	}{
		{"add", "+", opcode.Plus}, {"subtract", "-", opcode.Minus},
		{"multiply", "*", opcode.Mul}, {"divide", "/", opcode.Div},
		{"modulo", "%", opcode.Mod}, {"power", "^", opcode.Power},
		{"less", "<", opcode.LT}, {"greater", ">", opcode.GT},
		{"equal", "=", opcode.EQ}, {"less equal", "<=", opcode.LE},
		{"greater equal", ">=", opcode.GE}, {"not equal", "<>", opcode.NE},
		{"logic and", "AND", opcode.LogicAnd}, {"logic or", "OR", opcode.LogicOr},
	} {
		for _, restricted := range []bool{false, true} {
			if restricted && (tc.op == opcode.LogicAnd || tc.op == opcode.LogicOr) {
				continue
			}
			label := "direct " + tc.name
			if restricted {
				label = "restricted " + tc.name
			}
			t.Run(label, func(t *testing.T) {
				const name = `"列"`
				raw := name + " " + tc.token + " $2"
				sql := "/*é*/ SELECT " + raw
				if restricted {
					sql = "/*é*/ SELECT x BETWEEN " + raw + " AND $1"
				}
				p := parser.New()
				n, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				operand := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
				if restricted {
					operand = operand.(*dialectast.BetweenExpr).Left
				}
				expr := operand.(*dialectast.BinaryOperationExpr)
				if expr.Op != pkast.Operator(tc.op) || expr.OpName != "" {
					t.Fatalf("operator=%v name=%q want=%v", expr.Op, expr.OpName, tc.op)
				}
				if got, err := expr.Span().Slice(sql); err != nil || got != raw {
					t.Fatalf("binary raw=%q want=%q error=%v", got, raw, err)
				}
				left := expr.Left.(*dialectast.ColumnNameExpr)
				right := expr.Right.(*dialectast.ParamMarkerExpr)
				if left.Name.Parts[0].Name != "列" || left.Name.Parts[0].Raw != name || right.Index != 1 {
					t.Fatal("quoted name or parameter index lost")
				}
				if got, err := left.Span().Slice(sql); err != nil || got != name {
					t.Fatalf("left raw=%q error=%v", got, err)
				}
				if got, err := right.Span().Slice(sql); err != nil || got != "$2" {
					t.Fatalf("right raw=%q error=%v", got, err)
				}
				var order strings.Builder
				_, ok := expr.Accept(&projectionVisitor{
					enter: func(node dialectast.Node) (dialectast.Node, bool) {
						if node == left {
							order.WriteByte('l')
						}
						if node == right {
							order.WriteByte('r')
						}
						return node, false
					},
					leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
				})
				if !ok || order.String() != "lr" {
					t.Fatalf("visitor ok=%v order=%q", ok, order.String())
				}
				before := restoreNode(t, n)
				if _, err := p.ParseOneStmt("SELECT 1 +"); err == nil {
					t.Fatal("accepted missing right operand")
				}
				recovered, err := p.ParseOneStmt("SELECT $1")
				if err != nil {
					t.Fatal(err)
				}
				if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
					t.Fatal("parameter index did not reset")
				}
				if expr.Left != left || expr.Right != right || restoreNode(t, n) != before || left.Name.Parts[0].Raw != name {
					t.Fatal("reuse changed retained operands or restore")
				}
			})
		}
	}
}

func TestQualifiedOperatorConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, operator string
		not, ilike                bool
	}{
		{"like", `"列" ~~ $2`, "like", "~~", false, false},
		{"not like", `"列" !~~ $2`, "like", "!~~", true, false},
		{"ilike", `"列" ~~* $2`, "like", "~~*", false, true},
		{"not ilike", `"列" !~~* $2`, "like", "!~~*", true, true},
		{"binary", `"列" ## $2`, "binary", "##", false, false},
		{"qualified binary", `"列" OPERATOR("模式".##) $2`, "binary", `OPERATOR("模式".##)`, false, false},
		{"qualified like", `"列" OPERATOR(pg_catalog.~~) $2`, "binary", `OPERATOR("pg_catalog".~~)`, false, false},
		{"unary", `## $2`, "unary", "##", false, false},
		{"qualified unary", `OPERATOR("模式".##) $2`, "unary", `OPERATOR("模式".##)`, false, false},
		{"not", `NOT $2`, "not", "", false, false},
	} {
		for _, restricted := range []bool{false, true} {
			if restricted && tc.kind == "not" {
				continue
			}
			label := "direct " + tc.name
			if restricted {
				label = "restricted " + tc.name
			}
			t.Run(label, func(t *testing.T) {
				sql := "/*é*/ SELECT " + tc.raw
				if restricted {
					sql = "/*é*/ SELECT x BETWEEN " + tc.raw + " AND $1"
				}
				p := parser.New()
				n, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
				if restricted {
					expr = expr.(*dialectast.BetweenExpr).Left
				}
				if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
					t.Fatalf("operator raw=%q want=%q error=%v", got, tc.raw, err)
				}
				switch tc.kind {
				case "unary", "not":
					unary := expr.(*dialectast.UnaryOperationExpr)
					if unary.OpName != tc.operator || tc.kind == "not" && unary.Op != pkast.OperatorNot || tc.kind == "unary" && unary.Op != 0 {
						t.Fatalf("unary operator fields=%#v", unary)
					}
				default:
					binary := expr.(*dialectast.BinaryOperationExpr)
					if binary.OpName != tc.operator || binary.Op != 0 {
						t.Fatalf("named binary fields=%#v", binary)
					}
				}
				var params []*dialectast.ParamMarkerExpr
				names := 0
				_, ok := expr.Accept(&projectionVisitor{
					enter: func(node dialectast.Node) (dialectast.Node, bool) {
						if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
							params = append(params, param)
						}
						if column, ok := node.(*dialectast.ColumnNameExpr); ok {
							names++
							if column.Name.Parts[0].Name != "列" || column.Name.Parts[0].Raw != `"列"` {
								t.Fatal("qualified operator operand name changed")
							}
						}
						return node, false
					},
					leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
				})
				if !ok || len(params) != 1 || params[0].Index != 1 {
					t.Fatal("custom operator visitor or parameter changed")
				}
				wantNames := 1
				if tc.kind == "unary" || tc.kind == "not" {
					wantNames = 0
				}
				if names != wantNames {
					t.Fatalf("visited names=%d want=%d", names, wantNames)
				}
				if got, err := params[0].Span().Slice(sql); err != nil || got != "$2" {
					t.Fatalf("parameter raw=%q error=%v", got, err)
				}
				before := restoreNode(t, n)
				if _, err := p.ParseOneStmt("SELECT a OPERATOR("); err == nil {
					t.Fatal("accepted incomplete qualified operator")
				}
				if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
					t.Fatal(err)
				}
				if restoreNode(t, n) != before || params[0].Index != 1 {
					t.Fatal("reuse changed retained custom operator")
				}
			})
		}
	}
}

func TestCorePredicateConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, operator string
		wrapper, query            string
		not, all, symmetric       bool
		restricted                bool
		truth                     int64
		op                        opcode.Op
	}{
		{name: "null", raw: "$1 IS NULL", kind: "null"},
		{name: "not null", raw: "$1 IS NOT NULL", kind: "null", not: true},
		{name: "isnull", raw: "$1 ISNULL", kind: "null"},
		{name: "notnull", raw: "$1 NOTNULL", kind: "null", not: true},
		{name: "true", raw: "$1 IS TRUE", kind: "truth", truth: 1},
		{name: "not true", raw: "$1 IS NOT TRUE", kind: "truth", not: true, truth: 1},
		{name: "false", raw: "$1 IS FALSE", kind: "truth"},
		{name: "not false", raw: "$1 IS NOT FALSE", kind: "truth", not: true},
		{name: "unknown", raw: "$1 IS UNKNOWN", kind: "truth", not: true},
		{name: "not unknown", raw: "$1 IS NOT UNKNOWN", kind: "truth", truth: 1},
		{name: "between", raw: "$1 BETWEEN $2 AND $3", kind: "between"},
		{name: "not between", raw: "$1 NOT BETWEEN $2 AND $3", kind: "between", not: true},
		{name: "asymmetric", raw: "$1 BETWEEN ASYMMETRIC $2 AND $3", kind: "between"},
		{name: "not asymmetric", raw: "$1 NOT BETWEEN ASYMMETRIC $2 AND $3", kind: "between", not: true},
		{name: "symmetric", raw: "$1 BETWEEN SYMMETRIC $2 AND $3", kind: "between", symmetric: true},
		{name: "not symmetric", raw: "$1 NOT BETWEEN SYMMETRIC $2 AND $3", kind: "between", not: true, symmetric: true},
		{name: "in list", raw: "$1 IN ($2,$3)", kind: "list"},
		{name: "not in list", raw: "$1 NOT IN ($2,$3)", kind: "list", not: true},
		{
			name: "in query", raw: "$1 IN (SELECT $2)", kind: "query",
			wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{
			name: "not in query", raw: "$1 NOT IN (SELECT $2)", kind: "query", not: true,
			wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{
			name: "any query", raw: "$1 = ANY (SELECT $2)", kind: "quant", operator: "=", op: opcode.EQ,
			wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{
			name: "all query", raw: "$1 = ALL (SELECT $2)", kind: "quant", operator: "=", op: opcode.EQ, all: true,
			wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{
			name: "some query", raw: "$1 = SOME (SELECT $2)", kind: "quant", operator: "=", op: opcode.EQ,
			wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{
			name: "all values query", raw: "$1 = ALL (VALUES (2),(3))", kind: "quant", operator: "=", op: opcode.EQ, all: true,
			wrapper: "(VALUES (2),(3))", query: "(VALUES (2),(3))",
		},
		{
			name: "qualified query", raw: `$1 OPERATOR("模式".##) ANY (SELECT $2)`, kind: "quant",
			operator: `OPERATOR("模式".##)`, wrapper: "(SELECT $2)", query: "SELECT $2",
		},
		{name: "any expression", raw: "$1 = ANY ($2)", kind: "named", operator: "= ANY"},
		{name: "all expression", raw: "$1 = ALL ($2)", kind: "named", operator: "= ALL"},
		{name: "some expression", raw: "$1 = SOME ($2)", kind: "named", operator: "= ANY"},
		{name: "distinct", raw: "$1 IS DISTINCT FROM $2", kind: "named", operator: "IS DISTINCT FROM"},
		{name: "not distinct", raw: "$1 IS NOT DISTINCT FROM $2", kind: "named", operator: "IS NOT DISTINCT FROM"},
		{name: "restricted distinct", raw: "$1 IS DISTINCT FROM $2", kind: "named", operator: "IS DISTINCT FROM", restricted: true},
		{name: "restricted not distinct", raw: "$1 IS NOT DISTINCT FROM $2", kind: "named", operator: "IS NOT DISTINCT FROM", restricted: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			if tc.restricted {
				sql = "/*é*/ SELECT x BETWEEN " + tc.raw + " AND $3"
			}
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if tc.restricted {
				expr = expr.(*dialectast.BetweenExpr).Left
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("predicate raw=%q want=%q error=%v", got, tc.raw, err)
			}
			switch tc.kind {
			case "null":
				if expr.(*dialectast.IsNullExpr).Not != tc.not {
					t.Fatal("NULL negation changed")
				}
			case "truth":
				truth := expr.(*dialectast.IsTruthExpr)
				if truth.Not != tc.not || truth.True != tc.truth {
					t.Fatalf("truth fields=%#v", truth)
				}
			case "between":
				between := expr.(*dialectast.BetweenExpr)
				if between.Not != tc.not || between.Symmetric != tc.symmetric || between.Left == nil || between.Right == nil {
					t.Fatalf("BETWEEN fields=%#v", between)
				}
			case "list", "query":
				in := expr.(*dialectast.PatternInExpr)
				if in.Not != tc.not || (in.Sel != nil) != (tc.kind == "query") {
					t.Fatalf("IN fields=%#v", in)
				}
				if tc.kind == "list" && len(in.List) != 2 || tc.kind == "query" && in.List != nil {
					t.Fatal("IN list/query slots crossed")
				}
				if tc.kind == "query" {
					subquery := in.Sel.(*dialectast.SubqueryExpr)
					if got, err := subquery.Span().Slice(sql); err != nil || got != tc.wrapper {
						t.Fatalf("IN subquery wrapper span = %q, want %q (%v)", got, tc.wrapper, err)
					}
					if got, err := subquery.Query.Span().Slice(sql); err != nil || got != tc.query {
						t.Fatalf("IN query span = %q, want %q (%v)", got, tc.query, err)
					}
				}
			case "quant":
				compare := expr.(*dialectast.CompareSubqueryExpr)
				if compare.All != tc.all || compare.Op != tc.op || compare.OpName != tc.operator {
					t.Fatalf("query comparison fields=%#v", compare)
				}
				subquery := compare.R.(*dialectast.SubqueryExpr)
				if got, err := subquery.Span().Slice(sql); err != nil || got != tc.wrapper {
					t.Fatalf("comparison subquery wrapper span = %q, want %q (%v)", got, tc.wrapper, err)
				}
				if got, err := subquery.Query.Span().Slice(sql); err != nil || got != tc.query {
					t.Fatalf("comparison query span = %q, want %q (%v)", got, tc.query, err)
				}
			case "named":
				binary := expr.(*dialectast.BinaryOperationExpr)
				if binary.Op != 0 || binary.OpName != tc.operator {
					t.Fatalf("named comparison fields=%#v", binary)
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
						params = append(params, param)
					}
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || len(params) != strings.Count(tc.raw, "$") {
				t.Fatal("predicate visitor lost parameters")
			}
			for i, param := range params {
				want := []string{"$1", "$2", "$3"}[i]
				if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q want=%q error=%v", i, param.Index, got, want, err)
				}
			}
			before := restoreNode(t, n)
			if _, err := p.ParseOneStmt("SELECT $1 IN ("); err == nil {
				t.Fatal("accepted incomplete predicate")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before {
				t.Fatal("reuse changed retained predicate")
			}
		})
	}
}

func TestPatternConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind string
		not, ilike      bool
		escape          bool
	}{
		{name: "like", raw: "$1 LIKE $2", kind: "like"},
		{name: "like escape", raw: "$1 LIKE $2 ESCAPE $3", kind: "like", escape: true},
		{name: "not like", raw: "$1 NOT LIKE $2", kind: "like", not: true},
		{name: "not like escape", raw: "$1 NOT LIKE $2 ESCAPE $3", kind: "like", not: true, escape: true},
		{name: "ilike", raw: "$1 ILIKE $2", kind: "like", ilike: true},
		{name: "ilike escape", raw: "$1 ILIKE $2 ESCAPE $3", kind: "like", ilike: true, escape: true},
		{name: "not ilike", raw: "$1 NOT ILIKE $2", kind: "like", not: true, ilike: true},
		{name: "not ilike escape", raw: "$1 NOT ILIKE $2 ESCAPE $3", kind: "like", not: true, ilike: true, escape: true},
		{name: "similar", raw: "$1 SIMILAR TO $2", kind: "regexp"},
		{name: "similar escape", raw: "$1 SIMILAR TO $2 ESCAPE $3", kind: "regexp", escape: true},
		{name: "not similar", raw: "$1 NOT SIMILAR TO $2", kind: "regexp", not: true},
		{name: "not similar escape", raw: "$1 NOT SIMILAR TO $2 ESCAPE $3", kind: "regexp", not: true, escape: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := expr.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("pattern raw=%q want=%q error=%v", got, tc.raw, err)
			}
			var left, right, escape dialectast.ExprNode
			if tc.kind == "like" {
				like := expr.(*dialectast.PatternLikeExpr)
				if like.Not != tc.not || like.ILike != tc.ilike {
					t.Fatalf("LIKE fields=%#v", like)
				}
				left, right, escape = like.Expr, like.Pattern, like.Escape
			} else {
				regexp := expr.(*dialectast.PatternRegexpExpr)
				if regexp.Not != tc.not {
					t.Fatal("SIMILAR TO negation changed")
				}
				left, right, escape = regexp.Expr, regexp.Pattern, regexp.Escape
			}
			if left.(*dialectast.ParamMarkerExpr).Index != 0 || right.(*dialectast.ParamMarkerExpr).Index != 1 || (escape != nil) != tc.escape {
				t.Fatal("pattern operands or escape presence changed")
			}
			if tc.escape {
				if got, err := escape.Span().Slice(sql); err != nil || got != "$3" || escape.(*dialectast.ParamMarkerExpr).Index != 2 {
					t.Fatalf("escape raw=%q error=%v", got, err)
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
						params = append(params, param)
					}
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || len(params) != strings.Count(tc.raw, "$") {
				t.Fatal("pattern visitor lost parameters")
			}
			for i, param := range params {
				want := []string{"$1", "$2", "$3"}[i]
				if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreNode(t, n)
			if _, err := p.ParseOneStmt("SELECT $1 LIKE $2 ESCAPE"); err == nil {
				t.Fatal("accepted missing escape expression")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before || left.(*dialectast.ParamMarkerExpr).Index != 0 || right.(*dialectast.ParamMarkerExpr).Index != 1 {
				t.Fatal("reuse changed retained pattern")
			}
		})
	}
}

func TestRowCaseArrayConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, span  string
		kind             string
		items            int
		value, otherwise bool
		whens            []string
	}{
		{name: "implicit row", raw: "($1,$2)", kind: "row", items: 2},
		{name: "explicit row", raw: "ROW($1,$2)", kind: "row", items: 2},
		{name: "overlaps", raw: "($1,$2) OVERLAPS ($3,$4)", kind: "overlaps"},
		{name: "searched", raw: "CASE WHEN $1 THEN $2 END", kind: "case", whens: []string{"WHEN $1 THEN $2"}},
		{name: "searched else", raw: "CASE WHEN $1 THEN $2 ELSE $3 END", kind: "case", otherwise: true, whens: []string{"WHEN $1 THEN $2"}},
		{name: "simple", raw: "CASE $1 WHEN $2 THEN $3 END", kind: "case", value: true, whens: []string{"WHEN $2 THEN $3"}},
		{name: "simple else", raw: "CASE $1 WHEN $2 THEN $3 WHEN $4 THEN $5 ELSE $6 END", kind: "case", value: true, otherwise: true, whens: []string{"WHEN $2 THEN $3", "WHEN $4 THEN $5"}},
		{name: "array", raw: "ARRAY[$1,$2]", span: "[$1,$2]", kind: "array", items: 2},
		{name: "empty array", raw: "ARRAY[]", span: "[]", kind: "array"},
		{name: "nested array", raw: "ARRAY[[$1,$2],[$3,$4]]", span: "[[$1,$2],[$3,$4]]", kind: "nested", items: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			expr := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			wantSpan := tc.raw
			if tc.span != "" {
				wantSpan = tc.span
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != wantSpan {
				t.Fatalf("row/CASE/array raw=%q want=%q error=%v", got, wantSpan, err)
			}
			switch tc.kind {
			case "row":
				if row := expr.(*dialectast.RowExpr); len(row.Items) != tc.items {
					t.Fatalf("row items=%d", len(row.Items))
				}
			case "overlaps":
				call := expr.(*dialectast.FuncCallExpr)
				if len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "overlaps" || len(call.Args) != 4 {
					t.Fatalf("OVERLAPS call=%#v", call)
				}
			case "case":
				caseExpr := expr.(*dialectast.CaseExpr)
				if (caseExpr.Value != nil) != tc.value || (caseExpr.ElseClause != nil) != tc.otherwise || len(caseExpr.WhenClauses) != len(tc.whens) {
					t.Fatalf("CASE fields=%#v", caseExpr)
				}
				for i, when := range caseExpr.WhenClauses {
					if got, err := when.Span().Slice(sql); err != nil || got != tc.whens[i] {
						t.Fatalf("WHEN %d raw=%q error=%v", i, got, err)
					}
				}
			case "array", "nested":
				array := expr.(*dialectast.ArrayExpr)
				if len(array.Elements) != tc.items || tc.items == 0 && array.Elements != nil {
					t.Fatalf("array elements=%#v", array.Elements)
				}
				if tc.kind == "nested" {
					for i, item := range array.Elements {
						child := item.(*dialectast.ArrayExpr)
						want := []string{"[$1,$2]", "[$3,$4]"}[i]
						if got, err := child.Span().Slice(sql); err != nil || got != want || len(child.Elements) != 2 {
							t.Fatalf("nested array %d raw=%q error=%v", i, got, err)
						}
					}
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := expr.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
						params = append(params, param)
					}
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || len(params) != strings.Count(tc.raw, "$") {
				t.Fatal("row/CASE/array visitor lost parameters")
			}
			for i, param := range params {
				want := []string{"$1", "$2", "$3", "$4", "$5", "$6"}[i]
				if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreNode(t, n)
			if _, err := p.ParseOneStmt("SELECT CASE WHEN $1 THEN"); err == nil {
				t.Fatal("accepted incomplete CASE")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before {
				t.Fatal("reuse changed retained row/CASE/array")
			}
		})
	}
}

func TestDocumentJSONNormalizationConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, span, kind, form string
		not, unique, restricted     bool
		jsonType                    dialectast.JsonValueType
	}{
		{name: "json", raw: "$1 IS JSON", kind: "json", jsonType: dialectast.JS_TYPE_ANY},
		{name: "not json", raw: "$1 IS NOT JSON", kind: "json", jsonType: dialectast.JS_TYPE_ANY, not: true},
		{name: "value unique", raw: "$1 IS JSON VALUE WITH UNIQUE", kind: "json", jsonType: dialectast.JS_TYPE_ANY, unique: true},
		{name: "not value without unique", raw: "$1 IS NOT JSON VALUE WITHOUT UNIQUE", kind: "json", jsonType: dialectast.JS_TYPE_ANY, not: true},
		{name: "array unique keys", raw: "$1 IS JSON ARRAY WITH UNIQUE KEYS", kind: "json", jsonType: dialectast.JS_TYPE_ARRAY, unique: true},
		{name: "not array without unique keys", raw: "$1 IS NOT JSON ARRAY WITHOUT UNIQUE KEYS", kind: "json", jsonType: dialectast.JS_TYPE_ARRAY, not: true},
		{name: "object", raw: "$1 IS JSON OBJECT", kind: "json", jsonType: dialectast.JS_TYPE_OBJECT},
		{name: "not object unique", raw: "$1 IS NOT JSON OBJECT WITH UNIQUE", kind: "json", jsonType: dialectast.JS_TYPE_OBJECT, not: true, unique: true},
		{name: "scalar without unique", raw: "$1 IS JSON SCALAR WITHOUT UNIQUE", kind: "json", jsonType: dialectast.JS_TYPE_SCALAR},
		{name: "not scalar unique keys", raw: "$1 IS NOT JSON SCALAR WITH UNIQUE KEYS", kind: "json", jsonType: dialectast.JS_TYPE_SCALAR, not: true, unique: true},
		{name: "document", raw: "$1 IS DOCUMENT", kind: "document"},
		{name: "not document", raw: "$1 IS NOT DOCUMENT", kind: "document", not: true},
		{name: "restricted document", raw: "$1 BETWEEN $2 IS DOCUMENT AND $3", span: "$2 IS DOCUMENT", kind: "document", restricted: true},
		{name: "restricted not document", raw: "$1 BETWEEN $2 IS NOT DOCUMENT AND $3", span: "$2 IS NOT DOCUMENT", kind: "document", restricted: true, not: true},
		{name: "normalized default", raw: "$1 IS NORMALIZED", kind: "normalize"},
		{name: "not normalized default", raw: "$1 IS NOT NORMALIZED", kind: "normalize", not: true},
		{name: "normalized nfc", raw: "$1 IS NFC NORMALIZED", kind: "normalize", form: "NFC"},
		{name: "not normalized nfc", raw: "$1 IS NOT NFC NORMALIZED", kind: "normalize", form: "NFC", not: true},
		{name: "normalized nfd", raw: "$1 IS NFD NORMALIZED", kind: "normalize", form: "NFD"},
		{name: "not normalized nfd", raw: "$1 IS NOT NFD NORMALIZED", kind: "normalize", form: "NFD", not: true},
		{name: "normalized nfkc", raw: "$1 IS NFKC NORMALIZED", kind: "normalize", form: "NFKC"},
		{name: "not normalized nfkc", raw: "$1 IS NOT NFKC NORMALIZED", kind: "normalize", form: "NFKC", not: true},
		{name: "normalized nfkd", raw: "$1 IS NFKD NORMALIZED", kind: "normalize", form: "NFKD"},
		{name: "not normalized nfkd", raw: "$1 IS NOT NFKD NORMALIZED", kind: "normalize", form: "NFKD", not: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := root.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("root raw=%q want=%q error=%v", got, tc.raw, err)
			}
			expr := root
			wantSpan := tc.raw
			if tc.restricted {
				expr = root.(*dialectast.BetweenExpr).Left
				wantSpan = tc.span
			}
			if got, err := expr.Span().Slice(sql); err != nil || got != wantSpan {
				t.Fatalf("predicate raw=%q want=%q error=%v", got, wantSpan, err)
			}
			if tc.not {
				unary := expr.(*dialectast.UnaryOperationExpr)
				if unary.Op != pkast.Operator(opcode.Not) || unary.OpName != "" || unary.Expr.Span().Valid() {
					t.Fatalf("negation or synthetic inner span changed: %#v", unary)
				}
				expr = unary.Expr
			}
			var operand dialectast.Node
			switch tc.kind {
			case "json":
				jsonExpr := expr.(*dialectast.JsonIsPredicate)
				if jsonExpr.ItemType != tc.jsonType || jsonExpr.UniqueKeys != tc.unique || jsonExpr.Location != -1 || jsonExpr.FormatClause != nil {
					t.Fatalf("JSON fields=%#v", jsonExpr)
				}
				operand = jsonExpr.Expr
			case "document":
				xml := expr.(*dialectast.XmlExpr)
				if xml.Op != dialectast.IS_DOCUMENT || xml.Location != -1 || xml.Args == nil || len(xml.Args.Items) != 1 || xml.Args.Span().Valid() {
					t.Fatalf("DOCUMENT fields=%#v", xml)
				}
				operand = xml.Args.Items[0]
			case "normalize":
				call := expr.(*dialectast.FuncCallExpr)
				arity := 1
				if tc.form != "" {
					arity++
				}
				if len(call.Name.Parts) != 2 || call.Name.Parts[0].Name != "pg_catalog" || call.Name.Parts[1].Name != "is_normalized" || len(call.Args) != arity {
					t.Fatalf("normalization call=%#v", call)
				}
				if tc.form != "" {
					if form := call.Args[1].(dialectast.ValueExpr); form.GetValue() != tc.form || form.Span().Valid() {
						t.Fatalf("synthetic form=%#v", form)
					}
				}
				operand = call.Args[0]
			}
			wantOperand := "$1"
			wantIndex := 0
			if tc.restricted {
				wantOperand, wantIndex = "$2", 1
			}
			if got, err := operand.Span().Slice(sql); err != nil || got != wantOperand || operand.(*dialectast.ParamMarkerExpr).Index != wantIndex {
				t.Fatalf("operand raw=%q want=%q error=%v", got, wantOperand, err)
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := root.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
						params = append(params, param)
					}
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || len(params) != strings.Count(tc.raw, "$") {
				t.Fatal("predicate visitor lost parameters")
			}
			for i, param := range params {
				want := []string{"$1", "$2", "$3"}[i]
				if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreNode(t, n)
			if err := restoreTestdataStatement(n); err != nil {
				t.Fatal(err)
			}
			if tc.kind == "document" && before != "SELECT "+tc.raw {
				t.Fatalf("document predicate restored as %q", before)
			}
			if _, err := p.ParseOneStmt("SELECT $1 IS JSON WITH"); err == nil {
				t.Fatal("accepted incomplete JSON uniqueness clause")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before {
				t.Fatal("reuse changed retained predicate")
			}
			if operand.(*dialectast.ParamMarkerExpr).Index != wantIndex {
				t.Fatal("reuse changed retained predicate operand")
			}
		})
	}
}

func TestNamesIndirectionConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw, arg, lower, upper string
		suffixes                     []string
		column, paren, slice         bool
		synthetic                    bool
	}{
		{name: "quoted column", raw: "\"名\"", column: true},
		{name: "parameter", raw: "$1"},
		{name: "parameter field", raw: "$1.field", arg: "$1", suffixes: []string{"field"}},
		{name: "parameter index", raw: "$1[$2]", arg: "$1", suffixes: []string{"[$2]"}, upper: "$2"},
		{name: "parameter slice", raw: "$1[$2:$3]", arg: "$1", suffixes: []string{"[$2:$3]"}, lower: "$2", upper: "$3", slice: true},
		{name: "parameter omitted lower", raw: "$1[:$2]", arg: "$1", suffixes: []string{"[:$2]"}, upper: "$2", slice: true},
		{name: "parameter omitted upper", raw: "$1[$2:]", arg: "$1", suffixes: []string{"[$2:]"}, lower: "$2", slice: true},
		{name: "parameter omitted bounds", raw: "$1[:]", arg: "$1", suffixes: []string{"[:]"}, slice: true},
		{name: "parentheses", raw: "($1)", paren: true},
		{name: "parentheses field", raw: "($1).field", arg: "($1)", suffixes: []string{"field"}, paren: true},
		{name: "parentheses index", raw: "($1)[$2]", arg: "($1)", suffixes: []string{"[$2]"}, upper: "$2", paren: true},
		{name: "parentheses slice", raw: "($1)[$2:$3]", arg: "($1)", suffixes: []string{"[$2:$3]"}, lower: "$2", upper: "$3", paren: true, slice: true},
		{name: "computed index", raw: "ARRAY[$1][$2]", arg: "[$1]", suffixes: []string{""}, upper: "$2", synthetic: true},
		{name: "computed slice", raw: "ARRAY[$1][$2:$3]", arg: "[$1]", suffixes: []string{""}, lower: "$2", upper: "$3", slice: true, synthetic: true},
		{name: "computed omitted bounds", raw: "ARRAY[$1][:]", arg: "[$1]", suffixes: []string{""}, slice: true, synthetic: true},
		{name: "ordered mixed suffix", raw: "$1[$2].field", arg: "$1", suffixes: []string{"[$2]", "field"}, upper: "$2"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := n.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if got, err := root.Span().Slice(sql); err != nil || got != tc.raw {
				t.Fatalf("name/indirection raw=%q want=%q error=%v", got, tc.raw, err)
			}
			base := root
			if tc.suffixes != nil {
				indirection := root.(*dialectast.A_Indirection)
				base = indirection.Arg.(dialectast.ExprNode)
				if got, err := base.Span().Slice(sql); err != nil || got != tc.arg || len(indirection.Indirection.Items) != len(tc.suffixes) {
					t.Fatalf("indirection argument raw=%q want=%q error=%v", got, tc.arg, err)
				}
				if indirection.Indirection.Span().Valid() != !tc.synthetic {
					t.Fatal("indirection list source/synthetic span changed")
				}
				for i, item := range indirection.Indirection.Items {
					if tc.suffixes[i] == "" {
						if item.Span().Valid() {
							t.Fatal("computed index acquired a synthetic source span")
						}
					} else if got, err := item.Span().Slice(sql); err != nil || got != tc.suffixes[i] {
						t.Fatalf("suffix %d raw=%q want=%q error=%v", i, got, tc.suffixes[i], err)
					}
					if field, ok := item.(*dialectast.String); ok {
						if field.Str != "field" {
							t.Fatalf("field=%#v", field)
						}
						continue
					}
					indices := item.(*dialectast.A_Indices)
					if indices.IsSlice != tc.slice || (indices.Lidx != nil) != (tc.lower != "") || (indices.Uidx != nil) != (tc.upper != "") {
						t.Fatalf("index/slice fields=%#v", indices)
					}
					for j, bound := range []dialectast.Node{indices.Lidx, indices.Uidx} {
						if bound == nil {
							continue
						}
						want := []string{tc.lower, tc.upper}[j]
						if got, err := bound.Span().Slice(sql); err != nil || got != want {
							t.Fatalf("bound raw=%q want=%q error=%v", got, want, err)
						}
					}
				}
			}
			switch {
			case tc.column:
				column := base.(*dialectast.ColumnNameExpr)
				if len(column.Name.Parts) != 1 || column.Name.Parts[0].Name != "名" || column.Name.Parts[0].Raw != "\"名\"" {
					t.Fatalf("column name=%#v", column.Name)
				}
			case tc.paren:
				paren := base.(*dialectast.ParenthesesExpr)
				if got, err := paren.Span().Slice(sql); err != nil || got != "($1)" || paren.Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
					t.Fatalf("parentheses raw=%q error=%v", got, err)
				}
			case !tc.synthetic:
				if base.(*dialectast.ParamMarkerExpr).Index != 0 {
					t.Fatal("parameter index changed")
				}
			}
			var params []*dialectast.ParamMarkerExpr
			_, ok := root.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					if param, ok := node.(*dialectast.ParamMarkerExpr); ok {
						params = append(params, param)
					}
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || len(params) != strings.Count(tc.raw, "$") {
				t.Fatal("indirection visitor lost parameters")
			}
			for i, param := range params {
				want := []string{"$1", "$2", "$3"}[i]
				if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != i {
					t.Fatalf("parameter %d index=%d raw=%q error=%v", i, param.Index, got, err)
				}
			}
			before := restoreNode(t, n)
			if _, err := p.ParseOneStmt("SELECT $1["); err == nil {
				t.Fatal("accepted incomplete subscript")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before {
				t.Fatal("reuse changed retained names/indirection")
			}
		})
	}
}

func TestNumericOnlyConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql, defname, raw, floatValue string
		integerValue                        int64
		wantFloat                           bool
	}{
		{name: "positive float", sql: "CREATE SEQUENCE s CACHE 2.5", defname: "cache", raw: "2.5", floatValue: "2.5", wantFloat: true},
		{name: "explicit plus float", sql: "CREATE SEQUENCE s CACHE +2.5", defname: "cache", raw: "+2.5", floatValue: "2.5", wantFloat: true},
		{name: "negative float", sql: "CREATE SEQUENCE s INCREMENT BY -2.5", defname: "increment", raw: "-2.5", floatValue: "-2.5", wantFloat: true},
		{name: "integer", sql: "CREATE SEQUENCE s CACHE 2", defname: "cache", raw: "2", integerValue: 2},
		{name: "negative integer", sql: "CREATE SEQUENCE s CACHE -2", defname: "cache", raw: "-2", integerValue: -2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			stmt := n.(*dialectast.CreateSequenceStmt)
			var argument dialectast.Node
			for _, item := range stmt.Options.Items {
				option := item.(*dialectast.DefElem)
				if option.Defname == tc.defname {
					argument = option.Arg
					break
				}
			}
			if argument == nil {
				t.Fatalf("sequence option %q missing: %#v", tc.defname, stmt.Options)
			}
			if tc.wantFloat {
				value, ok := argument.(*dialectast.Float)
				if !ok || value.Fval != tc.floatValue {
					t.Fatalf("numeric-only float = %#v", argument)
				}
			} else {
				value, ok := argument.(*dialectast.Integer)
				if !ok || value.Ival != tc.integerValue {
					t.Fatalf("numeric-only integer = %#v", argument)
				}
			}
			if got, err := argument.Span().Slice(tc.sql); err != nil || got != tc.raw {
				t.Fatalf("numeric-only span raw=%q want=%q error=%v", got, tc.raw, err)
			}
			visited := false
			_, ok := stmt.Accept(&projectionVisitor{
				enter: func(node dialectast.Node) (dialectast.Node, bool) {
					visited = visited || node == argument
					return node, false
				},
				leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
			})
			if !ok || !visited {
				t.Fatal("sequence visitor lost numeric-only argument")
			}
			before := restoreNode(t, n)
			if _, err := p.ParseOneStmt("CREATE SEQUENCE broken CACHE -"); err == nil {
				t.Fatal("accepted an incomplete sequence number")
			}
			if _, err := p.ParseOneStmt("SELECT 1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, n) != before {
				t.Fatal("parser reuse changed the retained sequence number")
			}
		})
	}
}

func TestSQLValueFunctionConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		op        dialectast.SVFOp
		precision int32
	}{
		{name: "current date", raw: "CURRENT_DATE", op: dialectast.SVFOP_CURRENT_DATE, precision: -1},
		{name: "current time", raw: "CURRENT_TIME", op: dialectast.SVFOP_CURRENT_TIME, precision: -1},
		{name: "current time precision", raw: "CURRENT_TIME(3)", op: dialectast.SVFOP_CURRENT_TIME_N, precision: 3},
		{name: "current timestamp", raw: "CURRENT_TIMESTAMP", op: dialectast.SVFOP_CURRENT_TIMESTAMP, precision: -1},
		{name: "current timestamp precision", raw: "CURRENT_TIMESTAMP(6)", op: dialectast.SVFOP_CURRENT_TIMESTAMP_N, precision: 6},
		{name: "local time", raw: "LOCALTIME", op: dialectast.SVFOP_LOCALTIME, precision: -1},
		{name: "local time precision", raw: "LOCALTIME(0)", op: dialectast.SVFOP_LOCALTIME_N, precision: 0},
		{name: "local timestamp", raw: "LOCALTIMESTAMP", op: dialectast.SVFOP_LOCALTIMESTAMP, precision: -1},
		{name: "local timestamp precision", raw: "LOCALTIMESTAMP(6)", op: dialectast.SVFOP_LOCALTIMESTAMP_N, precision: 6},
		{name: "current role", raw: "CURRENT_ROLE", op: dialectast.SVFOP_CURRENT_ROLE, precision: -1},
		{name: "current user", raw: "CURRENT_USER", op: dialectast.SVFOP_CURRENT_USER, precision: -1},
		{name: "session user", raw: "SESSION_USER", op: dialectast.SVFOP_SESSION_USER, precision: -1},
		{name: "user", raw: "USER", op: dialectast.SVFOP_USER, precision: -1},
		{name: "current catalog", raw: "CURRENT_CATALOG", op: dialectast.SVFOP_CURRENT_CATALOG, precision: -1},
		{name: "current schema", raw: "CURRENT_SCHEMA", op: dialectast.SVFOP_CURRENT_SCHEMA, precision: -1},
		{name: "current time max precision", raw: "CURRENT_TIME(2147483647)", op: dialectast.SVFOP_CURRENT_TIME_N, precision: 2147483647},
		{name: "current timestamp max precision", raw: "CURRENT_TIMESTAMP(2147483647)", op: dialectast.SVFOP_CURRENT_TIMESTAMP_N, precision: 2147483647},
		{name: "local time max precision", raw: "LOCALTIME(2147483647)", op: dialectast.SVFOP_LOCALTIME_N, precision: 2147483647},
		{name: "local timestamp max precision", raw: "LOCALTIMESTAMP(2147483647)", op: dialectast.SVFOP_LOCALTIMESTAMP_N, precision: 2147483647},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			value, ok := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.SQLValueFunction)
			if !ok || value.Op != tc.op || value.Typmod != tc.precision || value.Location != -1 {
				t.Fatalf("SQL value function = %#v", stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr)
			}
			if raw, err := value.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("SQL value span = %q, want %q (error %v)", raw, tc.raw, err)
			}
			before := restoreNode(t, stmt)
			if want := "SELECT " + tc.raw; before != want {
				t.Fatalf("Restore = %q, want %q", before, want)
			}
			if _, err := p.ParseOneStmt("SELECT CURRENT_TIME("); err == nil {
				t.Fatal("accepted missing precision")
			}
			if _, err := p.ParseOneStmt("SELECT CURRENT_DATE"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, stmt) != before || value.Op != tc.op || value.Typmod != tc.precision {
				t.Fatal("parser reuse changed retained SQL value function")
			}
		})
	}
	for _, name := range []string{"CURRENT_TIME", "CURRENT_TIMESTAMP", "LOCALTIME", "LOCALTIMESTAMP"} {
		t.Run(name+" precision overflow", func(t *testing.T) {
			p := parser.New()
			if _, err := p.ParseOneStmt("SELECT " + name + "(2147483648)"); err == nil || !strings.Contains(err.Error(), "time precision is out of range") {
				t.Fatalf("overflow error = %v", err)
			}
			if _, err := p.ParseOneStmt("SELECT " + name + "(0)"); err != nil {
				t.Fatalf("recovery after precision overflow: %v", err)
			}
		})
	}
}

func TestBuiltinConversionConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, function, restored, collation string
		args                                           []string
		form                                           int
		keyword, unsupported                           bool
	}{
		{name: "collation for", raw: "COLLATION FOR ($1)", kind: "legacy", function: "pg_catalog.pg_collation_for", args: []string{"$1"}, form: int(dialectast.COERCE_SQL_SYNTAX), restored: "SELECT COLLATION FOR ($1)"},
		{name: "system user", raw: "SYSTEM_USER", kind: "legacy", function: "pg_catalog.system_user", form: int(dialectast.COERCE_SQL_SYNTAX), unsupported: true},
		{name: "cast", raw: "CAST($1 AS integer)", kind: "cast", args: []string{"$1"}, restored: `SELECT CAST($1 AS INTEGER)`},
		{name: "nullif", raw: "NULLIF($1,$2)", function: "nullif", args: []string{"$1", "$2"}, restored: "SELECT NULLIF($1, $2)"},
		{name: "coalesce", raw: "COALESCE($1,$2)", function: "coalesce", args: []string{"$1", "$2"}, restored: "SELECT COALESCE($1, $2)"},
		{name: "greatest", raw: "GREATEST($1,$2)", function: "greatest", args: []string{"$1", "$2"}, restored: "SELECT GREATEST($1, $2)"},
		{name: "least", raw: "LEAST($1,$2)", function: "least", args: []string{"$1", "$2"}, restored: "SELECT LEAST($1, $2)"},
		{name: "extract", raw: "EXTRACT(YEAR FROM $1)", function: "extract", args: []string{"year", "$1"}, keyword: true, restored: "SELECT EXTRACT(YEAR FROM $1)"},
		{name: "normalize default", raw: "NORMALIZE($1)", kind: "legacy", function: "pg_catalog.normalize", args: []string{"$1"}, form: int(dialectast.COERCE_SQL_SYNTAX), restored: "SELECT NORMALIZE($1)"},
		{name: "normalize form", raw: "NORMALIZE($1,NFC)", kind: "legacy", function: "pg_catalog.normalize", args: []string{"$1", "NFC"}, form: int(dialectast.COERCE_SQL_SYNTAX), restored: "SELECT NORMALIZE($1, NFC)"},
		{name: "overlay keyword", raw: "OVERLAY($1 PLACING $2 FROM $3 FOR $4)", function: "pg_catalog.overlay", args: []string{"$1", "$2", "$3", "$4"}, restored: `SELECT OVERLAY($1 PLACING $2 FROM $3 FOR $4)`},
		{name: "overlay ordinary", raw: "OVERLAY($1,$2,$3)", function: "overlay", args: []string{"$1", "$2", "$3"}, restored: "SELECT OVERLAY($1, $2, $3)"},
		{name: "overlay empty", raw: "OVERLAY()", function: "overlay", restored: "SELECT OVERLAY()"},
		{name: "position", raw: "POSITION($1 IN $2)", function: "pg_catalog.position", args: []string{"$2", "$1"}, restored: `SELECT POSITION($1 IN $2)`},
		{name: "substring keyword", raw: "SUBSTRING($1 FROM $2 FOR $3)", function: "pg_catalog.substring", args: []string{"$1", "$2", "$3"}, restored: `SELECT SUBSTRING($1 FROM $2 FOR $3)`},
		{name: "substring ordinary", raw: "SUBSTRING($1,$2)", function: "substring", args: []string{"$1", "$2"}, restored: "SELECT SUBSTRING($1, $2)"},
		{name: "substring empty", raw: "SUBSTRING()", function: "substring", restored: "SELECT SUBSTRING()"},
		{name: "treat", raw: "TREAT($1 AS integer)", kind: "legacy", function: "pg_catalog.treat", args: []string{"$1"}, form: int(dialectast.COERCE_EXPLICIT_CALL), unsupported: true},
		{name: "trim both", raw: "TRIM(BOTH $1 FROM $2)", function: "pg_catalog.btrim", args: []string{"$2", "$1"}, restored: `SELECT TRIM($1 FROM $2)`},
		{name: "trim leading", raw: "TRIM(LEADING $1 FROM $2)", function: "pg_catalog.ltrim", args: []string{"$2", "$1"}, restored: `SELECT TRIM(LEADING $1 FROM $2)`},
		{name: "trim trailing", raw: "TRIM(TRAILING $1 FROM $2)", function: "pg_catalog.rtrim", args: []string{"$2", "$1"}, restored: `SELECT TRIM(TRAILING $1 FROM $2)`},
		{name: "trim default", raw: "TRIM($1 FROM $2)", function: "pg_catalog.btrim", args: []string{"$2", "$1"}, restored: `SELECT TRIM($1 FROM $2)`},
		{name: "grouping", raw: "GROUPING($1,$2)", kind: "grouping", args: []string{"$1", "$2"}, restored: "SELECT GROUPING($1, $2)"},
		{name: "merge action", raw: "MERGE_ACTION()", kind: "legacy", function: "merge_action", restored: `SELECT MERGE_ACTION()`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if raw, err := root.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("builtin span = %q, want %q (error %v)", raw, tc.raw, err)
			}
			var args []dialectast.ExprNode
			switch tc.kind {
			case "legacy":
				call, ok := root.(*dialectast.FuncCall)
				if !ok || call.Location != -1 || call.FuncFormat != tc.form || (call.Args == nil) != (tc.args == nil) {
					t.Fatalf("legacy builtin = %#v", root)
				}
				var names []string
				for _, part := range call.Funcname.Items {
					names = append(names, part.(*dialectast.String).Str)
					if part.Span().Valid() {
						t.Fatal("synthetic function name acquired span")
					}
				}
				if strings.Join(names, ".") != tc.function {
					t.Fatalf("legacy name = %q", names)
				}
				if call.Args != nil {
					for _, arg := range call.Args.Items {
						args = append(args, arg.(dialectast.ExprNode))
					}
				}
			case "cast":
				cast, ok := root.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastFunction || cast.Collate != tc.collation || cast.Tp == nil || cast.Tp.TypeCore() == nil {
					t.Fatalf("CAST = %#v", root)
				}
				args = []dialectast.ExprNode{cast.Expr}
			case "grouping":
				group, ok := root.(*dialectast.GroupingFunc)
				if !ok || group.Location != -1 || group.Args == nil {
					t.Fatalf("GROUPING = %#v", root)
				}
				for _, arg := range group.Args.Items {
					args = append(args, arg.(dialectast.ExprNode))
				}
			default:
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok || call.KeywordForm != tc.keyword || (call.Args == nil) != (tc.args == nil) {
					t.Fatalf("ordinary builtin = %#v", root)
				}
				var names []string
				for _, part := range call.Name.Parts {
					names = append(names, part.Name)
					if part.Raw != "" || part.Span.Start != 0 || part.Span.End != 0 {
						t.Fatalf("synthetic ordinary name = %#v", part)
					}
				}
				if strings.Join(names, ".") != tc.function {
					t.Fatalf("ordinary name = %q", names)
				}
				args = call.Args
			}
			if len(args) != len(tc.args) {
				t.Fatalf("arguments = %d, want %d", len(args), len(tc.args))
			}
			for i, want := range tc.args {
				if strings.HasPrefix(want, "$") {
					if raw, err := args[i].Span().Slice(sql); err != nil || raw != want {
						t.Fatalf("argument %d = %q, want %q (error %v)", i, raw, want, err)
					}
				} else if value, ok := args[i].(dialectast.ValueExpr); !ok || value.GetValue() != want || value.Span().Valid() {
					t.Fatalf("synthetic argument %d = %#v, want %q", i, args[i], want)
				}
			}
			before := tc.restored
			if tc.unsupported {
				err := restoreTestdataStatement(stmt)
				if err == nil || !strings.Contains(err.Error(), dialectast.ErrUnsupportedRestore.Error()) {
					t.Fatalf("unsupported Restore boundary: %v", err)
				}
				before = err.Error()
			} else if got := restoreNode(t, stmt); got != before {
				t.Fatalf("Restore = %q, want %q", got, before)
			}
			if _, err := p.ParseOneStmt("SELECT CAST($1 AS)"); err == nil {
				t.Fatal("accepted incomplete CAST")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if tc.unsupported {
				if err := restoreTestdataStatement(stmt); err == nil || err.Error() != before {
					t.Fatalf("reuse changed unsupported Restore: %v", err)
				}
			} else if restoreNode(t, stmt) != before {
				t.Fatal("parser reuse changed builtin")
			}
		})
	}
}

func TestXMLFormConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, element string
		op                       dialectast.XmlExprOp
		args                     []any
		attributes               []string
		attributeRaw             []string
		option                   dialectast.XmlOptionType
		indent                   bool
		restored                 string
	}{
		{name: "concat", raw: "XMLCONCAT($1,$2)", op: dialectast.IS_XMLCONCAT, args: []any{"$1", "$2"}, restored: "SELECT XMLCONCAT($1, $2)"},
		{name: "element name", raw: "XMLELEMENT(NAME item)", op: dialectast.IS_XMLELEMENT, element: "item", restored: `SELECT XMLELEMENT(NAME "item")`},
		{name: "element attributes", raw: "XMLELEMENT(NAME item, XMLATTRIBUTES($1 AS a,$2))", op: dialectast.IS_XMLELEMENT, element: "item", attributes: []string{"a", ""}, attributeRaw: []string{"$1 AS a", "$2"}, restored: `SELECT XMLELEMENT(NAME "item", XMLATTRIBUTES($1 AS "a", $2))`},
		{name: "element content", raw: "XMLELEMENT(NAME item,$1,$2)", op: dialectast.IS_XMLELEMENT, element: "item", args: []any{"$1", "$2"}, restored: `SELECT XMLELEMENT(NAME "item", $1, $2)`},
		{name: "element attributes and content", raw: "XMLELEMENT(NAME item, XMLATTRIBUTES($1 AS a),$2)", op: dialectast.IS_XMLELEMENT, element: "item", args: []any{"$2"}, attributes: []string{"a"}, attributeRaw: []string{"$1 AS a"}, restored: `SELECT XMLELEMENT(NAME "item", XMLATTRIBUTES($1 AS "a"), $2)`},
		{name: "exists", raw: "XMLEXISTS($1 PASSING $2)", kind: "exists", args: []any{"$1", "$2"}, restored: "SELECT XMLEXISTS($1 PASSING $2)"},
		{name: "exists reference", raw: "XMLEXISTS($1 PASSING BY REF $2 BY REF)", kind: "exists", args: []any{"$1", "$2"}, restored: "SELECT XMLEXISTS($1 PASSING $2)"},
		{name: "forest", raw: "XMLFOREST($1 AS a,$2)", op: dialectast.IS_XMLFOREST, attributes: []string{"a", ""}, attributeRaw: []string{"$1 AS a", "$2"}, restored: `SELECT XMLFOREST($1 AS "a", $2)`},
		{name: "parse document default", raw: "XMLPARSE(DOCUMENT $1)", op: dialectast.IS_XMLPARSE, args: []any{"$1", false}, restored: "SELECT XMLPARSE(DOCUMENT $1 STRIP WHITESPACE)"},
		{name: "parse content preserve", raw: "XMLPARSE(CONTENT $1 PRESERVE WHITESPACE)", op: dialectast.IS_XMLPARSE, option: dialectast.XMLOPTION_CONTENT, args: []any{"$1", true}, restored: "SELECT XMLPARSE(CONTENT $1 PRESERVE WHITESPACE)"},
		{name: "parse document strip", raw: "XMLPARSE(DOCUMENT $1 STRIP WHITESPACE)", op: dialectast.IS_XMLPARSE, args: []any{"$1", false}, restored: "SELECT XMLPARSE(DOCUMENT $1 STRIP WHITESPACE)"},
		{name: "pi name", raw: "XMLPI(NAME item)", op: dialectast.IS_XMLPI, element: "item", restored: `SELECT XMLPI(NAME "item")`},
		{name: "pi content", raw: "XMLPI(NAME item,$1)", op: dialectast.IS_XMLPI, element: "item", args: []any{"$1"}, restored: `SELECT XMLPI(NAME "item", $1)`},
		{name: "root omitted", raw: "XMLROOT($1, VERSION $2)", op: dialectast.IS_XMLROOT, args: []any{"$1", "$2", int64(dialectast.XML_STANDALONE_OMITTED)}},
		{name: "root yes", raw: "XMLROOT($1, VERSION NO VALUE, STANDALONE YES)", op: dialectast.IS_XMLROOT, args: []any{"$1", nil, int64(dialectast.XML_STANDALONE_YES)}},
		{name: "root no", raw: "XMLROOT($1, VERSION $2, STANDALONE NO)", op: dialectast.IS_XMLROOT, args: []any{"$1", "$2", int64(dialectast.XML_STANDALONE_NO)}},
		{name: "root no value", raw: "XMLROOT($1, VERSION $2, STANDALONE NO VALUE)", op: dialectast.IS_XMLROOT, args: []any{"$1", "$2", int64(dialectast.XML_STANDALONE_NO_VALUE)}},
		{name: "serialize default", raw: "XMLSERIALIZE(DOCUMENT $1 AS text)", kind: "serialize", args: []any{"$1"}, restored: `SELECT XMLSERIALIZE(DOCUMENT $1 AS "text")`},
		{name: "serialize indent", raw: "XMLSERIALIZE(CONTENT $1 AS text INDENT)", kind: "serialize", option: dialectast.XMLOPTION_CONTENT, indent: true, args: []any{"$1"}, restored: `SELECT XMLSERIALIZE(CONTENT $1 AS "text" INDENT)`},
		{name: "serialize no indent", raw: "XMLSERIALIZE(CONTENT $1 AS text NO INDENT)", kind: "serialize", option: dialectast.XMLOPTION_CONTENT, args: []any{"$1"}, restored: `SELECT XMLSERIALIZE(CONTENT $1 AS "text")`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if raw, err := root.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("XML root span = %q, want %q (error %v)", raw, tc.raw, err)
			}
			var args, attributes *dialectast.List
			switch tc.kind {
			case "exists":
				call, ok := root.(*dialectast.FuncCall)
				if !ok || call.Location != dialectast.ParseLoc(strings.Index(sql, "XMLEXISTS")) || call.FuncFormat != int(dialectast.COERCE_SQL_SYNTAX) || call.Funcname == nil || len(call.Funcname.Items) != 2 {
					t.Fatalf("XMLEXISTS = %#v", root)
				}
				if call.Funcname.Items[0].(*dialectast.String).Str != "pg_catalog" || call.Funcname.Items[1].(*dialectast.String).Str != "xmlexists" {
					t.Fatalf("XMLEXISTS function name = %#v", call.Funcname)
				}
				args = call.Args
			case "serialize":
				serialize, ok := root.(*dialectast.XmlSerialize)
				if !ok || serialize.Location != -1 || serialize.Xmloption != tc.option || serialize.Indent != tc.indent || serialize.TypeName == nil {
					t.Fatalf("XMLSERIALIZE = %#v", root)
				}
				core := serialize.TypeName.TypeCore()
				if raw, err := serialize.TypeName.Span().Slice(sql); err != nil || strings.TrimSpace(raw) != "text" || core == nil || len(core.Name.Parts) != 1 || core.Name.Parts[0].Name != "text" {
					t.Fatalf("XMLSERIALIZE simple type storage = %#v", serialize.TypeName)
				}
				args = &dialectast.List{Items: []dialectast.Node{serialize.Expr}}
			default:
				xml, ok := root.(*dialectast.XmlExpr)
				if !ok || xml.Op != tc.op || xml.Name != tc.element || xml.Location != -1 || xml.Xmloption != tc.option || xml.ArgNames != nil || xml.Type != 0 || xml.Typmod != 0 || xml.Indent {
					t.Fatalf("XML expression = %#v", root)
				}
				args, attributes = xml.Args, xml.NamedArgs
			}
			if (args == nil) != (tc.args == nil) || args != nil && len(args.Items) != len(tc.args) {
				t.Fatalf("XML argument slots = %#v, want %v", args, tc.args)
			}
			for i, want := range tc.args {
				arg := args.Items[i]
				if raw, parameter := want.(string); parameter {
					if got, err := arg.Span().Slice(sql); err != nil || got != raw {
						t.Fatalf("XML argument %d span = %q, want %q (%v)", i, got, raw, err)
					}
				} else if value, ok := arg.(dialectast.ValueExpr); !ok || value.GetValue() != want {
					t.Fatalf("XML synthetic argument %d = %#v, want %v", i, arg, want)
				}
			}
			if (attributes == nil) != (tc.attributes == nil) || attributes != nil && len(attributes.Items) != len(tc.attributes) {
				t.Fatalf("XML named argument slots = %#v", attributes)
			}
			for i, name := range tc.attributes {
				attribute := attributes.Items[i].(*dialectast.ResTarget)
				if attribute.Name != name || attribute.Location != -1 || attribute.Indirection != nil || attribute.Val == nil {
					t.Fatalf("XML attribute = %#v", attribute)
				}
				if raw, err := attribute.Span().Slice(sql); err != nil || raw != tc.attributeRaw[i] {
					t.Fatalf("XML attribute span = %q, want %q (%v)", raw, tc.attributeRaw[i], err)
				}
			}
			want := tc.restored
			if tc.op == dialectast.IS_XMLROOT {
				want = "SELECT " + tc.raw
			}
			before := restoreNode(t, stmt)
			if before != want {
				t.Fatalf("XML Restore = %q, want %q", before, want)
			}
			if err := restoreTestdataStatement(stmt); err != nil {
				t.Fatal(err)
			}
			if _, err := p.ParseOneStmt("SELECT XMLPARSE(DOCUMENT)"); err == nil {
				t.Fatal("accepted incomplete XMLPARSE")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, stmt) != before {
				t.Fatal("parser reuse changed XML expression")
			}
		})
	}
}

func TestJSONFormConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, restored string
		absent, unique            bool
		values, keys, outputs     []string
		passing, defaults         []string
		encodings                 []dialectast.JsonEncoding
		behaviors                 []dialectast.JsonBehaviorType
		op                        dialectast.JsonExprOp
		wrapper                   dialectast.JsonWrapper
		quotes                    dialectast.JsonQuotes
		onEmpty, onError, order   bool
	}{
		{name: "legacy object", raw: "JSON_OBJECT($1,$2)", kind: "legacy", restored: `SELECT "pg_catalog"."json_object"($1, $2)`},
		{name: "object value", raw: "JSON_OBJECT('k' VALUE $1)", kind: "object", keys: []string{"'k' "}, values: []string{"$1"}},
		{name: "object colon", raw: "JSON_OBJECT($1 : $2)", kind: "object", keys: []string{"$1"}, values: []string{"$2"}},
		{name: "object options", raw: "JSON_OBJECT('k' VALUE $1 ABSENT ON NULL WITH UNIQUE KEYS RETURNING jsonb FORMAT JSON)", kind: "object", absent: true, unique: true, keys: []string{"'k' "}, values: []string{"$1"}, outputs: []string{"jsonb"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_DEFAULT}},
		{name: "empty object", raw: "JSON_OBJECT()", kind: "object"},
		{name: "empty object output", raw: "JSON_OBJECT(RETURNING jsonb)", kind: "object", outputs: []string{"jsonb"}},
		{name: "array default absent", raw: "JSON_ARRAY($1,$2)", kind: "array", absent: true, values: []string{"$1", "$2"}},
		{name: "array null", raw: "JSON_ARRAY($1 NULL ON NULL)", kind: "array", values: []string{"$1"}},
		{name: "array input output encodings", raw: "JSON_ARRAY($1 FORMAT JSON ENCODING utf8 NULL ON NULL RETURNING jsonb FORMAT JSON ENCODING UTF16)", kind: "array", values: []string{"$1"}, outputs: []string{"jsonb"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_UTF8, dialectast.JS_ENC_UTF16}},
		{name: "array UTF32", raw: "JSON_ARRAY($1 FORMAT JSON ENCODING UTF32)", kind: "array", absent: true, values: []string{"$1"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_UTF32}},
		{name: "array query", raw: "JSON_ARRAY(SELECT $1 FORMAT JSON RETURNING jsonb)", kind: "query array", outputs: []string{"jsonb"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_DEFAULT}},
		{name: "empty array", raw: "JSON_ARRAY()", kind: "array"},
		{name: "empty array output", raw: "JSON_ARRAY(RETURNING jsonb)", kind: "array", outputs: []string{"jsonb"}},
		{name: "parse default", raw: "JSON($1)", kind: "parse", values: []string{"$1"}},
		{name: "parse unique", raw: "JSON($1 FORMAT JSON WITH UNIQUE KEYS)", kind: "parse", unique: true, values: []string{"$1"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_DEFAULT}},
		{name: "scalar", raw: "JSON_SCALAR($1)", kind: "scalar", restored: "SELECT JSON_SCALAR($1)"},
		{name: "serialize", raw: "JSON_SERIALIZE($1 RETURNING text)", kind: "serialize", values: []string{"$1"}, outputs: []string{"text"}},
		{name: "query default", raw: "JSON_QUERY($1,$2)", kind: "function", op: dialectast.JSON_QUERY_OP, values: []string{"$1"}},
		{name: "query options", raw: "JSON_QUERY($1 FORMAT JSON,$2 PASSING $3 AS v RETURNING jsonb WITH CONDITIONAL ARRAY WRAPPER OMIT QUOTES DEFAULT $4 ON EMPTY ERROR ON ERROR)", kind: "function", op: dialectast.JSON_QUERY_OP, values: []string{"$1", "$3"}, passing: []string{"v"}, outputs: []string{"jsonb"}, encodings: []dialectast.JsonEncoding{dialectast.JS_ENC_DEFAULT}, wrapper: dialectast.JSW_CONDITIONAL, quotes: dialectast.JS_QUOTES_OMIT, onEmpty: true, onError: true, behaviors: []dialectast.JsonBehaviorType{dialectast.JSON_BEHAVIOR_DEFAULT, dialectast.JSON_BEHAVIOR_ERROR}, defaults: []string{"$4"}},
		{name: "query explicit behaviors", raw: "JSON_QUERY($1,$2 WITHOUT WRAPPER KEEP QUOTES EMPTY ARRAY ON EMPTY NULL ON ERROR)", kind: "function", op: dialectast.JSON_QUERY_OP, values: []string{"$1"}, wrapper: dialectast.JSW_NONE, quotes: dialectast.JS_QUOTES_KEEP, onEmpty: true, onError: true, behaviors: []dialectast.JsonBehaviorType{dialectast.JSON_BEHAVIOR_EMPTY_ARRAY, dialectast.JSON_BEHAVIOR_NULL}},
		{name: "exists default", raw: "JSON_EXISTS($1,$2)", kind: "function", op: dialectast.JSON_EXISTS_OP, values: []string{"$1"}},
		{name: "exists passing", raw: "JSON_EXISTS($1,$2 PASSING $3 AS v TRUE ON ERROR)", kind: "function", op: dialectast.JSON_EXISTS_OP, values: []string{"$1", "$3"}, passing: []string{"v"}, onError: true, behaviors: []dialectast.JsonBehaviorType{dialectast.JSON_BEHAVIOR_TRUE}},
		{name: "value default", raw: "JSON_VALUE($1,$2)", kind: "function", op: dialectast.JSON_VALUE_OP, values: []string{"$1"}},
		{name: "value default on error", raw: "JSON_VALUE($1,$2 RETURNING text DEFAULT $3 ON ERROR)", kind: "function", op: dialectast.JSON_VALUE_OP, values: []string{"$1"}, outputs: []string{"text"}, onError: true, behaviors: []dialectast.JsonBehaviorType{dialectast.JSON_BEHAVIOR_DEFAULT}, defaults: []string{"$3"}},
		{name: "object aggregate", raw: "JSON_OBJECTAGG('k' VALUE $1)", kind: "object aggregate", keys: []string{"'k' "}, values: []string{"$1"}},
		{name: "object aggregate options", raw: "JSON_OBJECTAGG($1 : $2 ABSENT ON NULL WITH UNIQUE KEYS RETURNING jsonb)", kind: "object aggregate", absent: true, unique: true, keys: []string{"$1"}, values: []string{"$2"}, outputs: []string{"jsonb"}},
		{name: "array aggregate", raw: "JSON_ARRAYAGG($1)", kind: "array aggregate", absent: true, values: []string{"$1"}},
		{name: "array aggregate order", raw: "JSON_ARRAYAGG($1 ORDER BY $2 DESC NULL ON NULL RETURNING jsonb)", kind: "array aggregate", values: []string{"$1"}, outputs: []string{"jsonb"}, order: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if raw, err := root.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("JSON root span = %q, want %q (%v)", raw, tc.raw, err)
			}
			kind := ""
			switch n := root.(type) {
			case *dialectast.FuncCallExpr:
				kind = "legacy"
				if len(n.Name.Parts) != 2 || n.Name.Parts[0].Name != "pg_catalog" || n.Name.Parts[1].Name != "json_object" || len(n.Args) != 2 {
					t.Fatalf("legacy JSON_OBJECT = %#v", n)
				}
			case *dialectast.JsonObjectConstructor:
				kind = "object"
				if n.AbsentOnNull != tc.absent || n.UniqueKeys != tc.unique || n.Location != -1 || (n.Exprs == nil) != (len(tc.keys) == 0) {
					t.Fatalf("JSON object = %#v", n)
				}
			case *dialectast.JsonArrayConstructor:
				kind = "array"
				if n.AbsentOnNull != tc.absent || n.Location != -1 || (n.Exprs == nil) != (len(tc.values) == 0) {
					t.Fatalf("JSON array = %#v", n)
				}
			case *dialectast.JsonArrayQueryConstructor:
				kind = "query array"
				if n.Query == nil || n.AbsentOnNull || n.Location != -1 || n.FormatClause == nil {
					t.Fatalf("JSON query array = %#v", n)
				}
			case *dialectast.JsonParseExpr:
				kind = "parse"
				if n.Expr == nil || n.Output != nil || n.UniqueKeys != tc.unique || n.Location != -1 {
					t.Fatalf("JSON parse = %#v", n)
				}
			case *dialectast.JsonScalarExpr:
				kind = "scalar"
				if n.Expr == nil || n.Output != nil || n.Location != -1 {
					t.Fatalf("JSON scalar = %#v", n)
				}
			case *dialectast.JsonSerializeExpr:
				kind = "serialize"
				if n.Expr == nil || n.Location != -1 {
					t.Fatalf("JSON serialize = %#v", n)
				}
			case *dialectast.JsonFuncExpr:
				kind = "function"
				if n.Op != tc.op || n.ContextItem == nil || n.Pathspec == nil || n.ColumnName != "" || n.Location != -1 || n.Wrapper != tc.wrapper || n.Quotes != tc.quotes || (n.Passing == nil) != (tc.passing == nil) || (n.OnEmpty != nil) != tc.onEmpty || (n.OnError != nil) != tc.onError {
					t.Fatalf("JSON function = %#v", n)
				}
				if raw, err := n.Pathspec.Span().Slice(sql); err != nil || raw != "$2" {
					t.Fatalf("JSON path = %q (%v)", raw, err)
				}
			case *dialectast.JsonObjectAgg:
				kind = "object aggregate"
				if n.Constructor == nil || n.Arg == nil || n.AbsentOnNull != tc.absent || n.UniqueKeys != tc.unique {
					t.Fatalf("JSON object aggregate = %#v", n)
				}
			case *dialectast.JsonArrayAgg:
				kind = "array aggregate"
				if n.Constructor == nil || n.Arg == nil || n.AbsentOnNull != tc.absent {
					t.Fatalf("JSON array aggregate = %#v", n)
				}
			}
			if kind != tc.kind {
				t.Fatalf("JSON root type %T, want %s", root, tc.kind)
			}
			var values, keys, outputs, passing, defaults []string
			var encodings []dialectast.JsonEncoding
			var behaviors []dialectast.JsonBehaviorType
			_, ok := stmt.Accept(&projectionVisitor{enter: func(node dialectast.Node) (dialectast.Node, bool) {
				switch n := node.(type) {
				case *dialectast.JsonValueExpr:
					if n.RawExpr == nil || n.FormattedExpr != nil {
						t.Fatalf("JSON value = %#v", n)
					}
					raw, err := n.RawExpr.Span().Slice(sql)
					if err != nil {
						t.Fatal(err)
					}
					values = append(values, raw)
				case *dialectast.JsonKeyValue:
					if n.Key == nil || n.Value == nil {
						t.Fatalf("JSON key/value = %#v", n)
					}
					raw, err := n.Key.Span().Slice(sql)
					if err != nil {
						t.Fatal(err)
					}
					keys = append(keys, raw)
				case *dialectast.JsonArgument:
					if n.Val == nil {
						t.Fatal("JSON passing value missing")
					}
					passing = append(passing, n.Name)
				case *dialectast.JsonFormat:
					if n.FormatType != dialectast.JS_FORMAT_JSON || n.Location != -1 {
						t.Fatalf("JSON format = %#v", n)
					}
					encodings = append(encodings, n.Encoding)
				case *dialectast.JsonOutput:
					if n.TypeName == nil || n.TypeName.TypeCore() == nil || len(n.TypeName.TypeCore().Name.Parts) == 0 {
						t.Fatalf("JSON output type = %#v", n)
					}
					parts := n.TypeName.TypeCore().Name.Parts
					outputs = append(outputs, parts[len(parts)-1].Name)
					if raw, err := n.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, "RETURNING ") {
						t.Fatalf("JSON output span = %q (%v)", raw, err)
					}
				case *dialectast.JsonReturning:
					if n.FormatClause == nil || n.Typid != 0 || n.Typmod != 0 || n.Span().Valid() {
						t.Fatalf("synthetic JSON returning = %#v", n)
					}
				case *dialectast.JsonBehavior:
					if n.Location != -1 || n.Coerce != nil {
						t.Fatalf("JSON behavior = %#v", n)
					}
					behaviors = append(behaviors, n.Btype)
					if n.Btype == dialectast.JSON_BEHAVIOR_DEFAULT {
						if n.Expr == nil {
							t.Fatal("DEFAULT child missing")
						}
						raw, err := n.Expr.Span().Slice(sql)
						if err != nil {
							t.Fatal(err)
						}
						defaults = append(defaults, raw)
					} else if n.Expr != nil {
						t.Fatal("non-DEFAULT behavior acquired child")
					}
				case *dialectast.JsonAggConstructor:
					if n.Location != -1 || n.Span().Valid() || n.Agg_filter != nil || n.Over != nil || (n.Agg_order != nil) != tc.order {
						t.Fatalf("JSON aggregate constructor = %#v", n)
					}
				}
				return node, false
			}, leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true }})
			if !ok {
				t.Fatal("JSON visitor failed")
			}
			for _, pair := range []struct {
				name      string
				got, want []string
			}{{"values", values, tc.values}, {"keys", keys, tc.keys}, {"outputs", outputs, tc.outputs}, {"passing", passing, tc.passing}, {"defaults", defaults, tc.defaults}} {
				if strings.Join(pair.got, "|") != strings.Join(pair.want, "|") {
					t.Fatalf("JSON %s = %v, want %v", pair.name, pair.got, pair.want)
				}
			}
			if len(encodings) != len(tc.encodings) || len(behaviors) != len(tc.behaviors) {
				t.Fatalf("JSON encoding/behavior counts = %v/%v, want %v/%v", encodings, behaviors, tc.encodings, tc.behaviors)
			}
			for i, want := range tc.encodings {
				if encodings[i] != want {
					t.Fatalf("JSON encodings = %v, want %v", encodings, tc.encodings)
				}
			}
			for i, want := range tc.behaviors {
				if behaviors[i] != want {
					t.Fatalf("JSON behaviors = %v, want %v", behaviors, tc.behaviors)
				}
			}
			checkRestore := func() string {
				if tc.restored != "" {
					got := restoreNode(t, stmt)
					if got != tc.restored {
						t.Fatalf("JSON Restore = %q, want %q", got, tc.restored)
					}
					return got
				}
				if err := restoreTestdataStatement(stmt); err != nil {
					t.Fatal(err)
				}
				return restoreNode(t, stmt)
			}
			before := checkRestore()
			if _, err := p.ParseOneStmt("SELECT JSON_VALUE($1,)"); err == nil {
				t.Fatal("accepted incomplete JSON path")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if checkRestore() != before {
				t.Fatal("parser reuse changed JSON expression")
			}
		})
	}
	t.Run("unsupported encoding", func(t *testing.T) {
		p := parser.New()
		if _, err := p.ParseOneStmt("SELECT JSON_ARRAY($1 FORMAT JSON ENCODING latin1)"); err == nil || !strings.Contains(err.Error(), "unsupported JSON encoding") {
			t.Fatalf("unsupported encoding error = %v", err)
		}
		if _, err := p.ParseOneStmt("SELECT JSON_ARRAY($1 FORMAT JSON ENCODING UTF8)"); err != nil {
			t.Fatal(err)
		}
	})
}

func TestRemainingExpressionConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw, kind, function, restored string
		args                                []any
		typeRaw, literal, fields            string
		typeParts, modifiers                []string
	}{
		{name: "overlaps", raw: "($1,$2) OVERLAPS ($3,$4)", kind: "call", function: "overlaps", args: []any{"$1", "$2", "$3", "$4"}, restored: "SELECT ($1, $2) OVERLAPS ($3, $4)"},
		{name: "collate", raw: `$1 COLLATE app."C"`, kind: "collate", args: []any{"$1"}, restored: `SELECT $1 COLLATE "app.C"`},
		{name: "at time zone", raw: "$1 AT TIME ZONE $2", kind: "call", function: "pg_catalog.timezone", args: []any{"$2", "$1"}, restored: `SELECT $1 AT TIME ZONE $2`},
		{name: "at local", raw: "$1 AT LOCAL", kind: "call", function: "pg_catalog.timezone", args: []any{"$1"}, restored: `SELECT $1 AT LOCAL`},
		{name: "ordinary type cast", raw: "$1::integer", kind: "cast", args: []any{"$1"}, typeRaw: "integer", typeParts: []string{"int4"}, restored: `SELECT CAST($1 AS INTEGER)`},
		{name: "restricted type cast", raw: "POSITION($1::integer IN $2)", kind: "restricted", args: []any{"$1"}, typeRaw: "integer", typeParts: []string{"int4"}, restored: `SELECT POSITION(CAST($1 AS INTEGER) IN $2)`},
		{name: "named string type", raw: "app.custom 'x'", kind: "cast", literal: "x", typeRaw: "app.custom", typeParts: []string{"app", "custom"}, restored: `SELECT CAST('x' AS "app"."custom")`},
		{name: "quoted string type", raw: `"App"."Custom" 'x'`, kind: "cast", literal: "x", typeRaw: `"App"."Custom"`, typeParts: []string{"App", "Custom"}, restored: `SELECT CAST('x' AS "App"."Custom")`},
		{name: "modified string type", raw: "app.custom(2,3) 'x'", kind: "cast", literal: "x", typeRaw: "app.custom(2,3)", typeParts: []string{"app", "custom"}, modifiers: []string{"2", "3"}, restored: `SELECT CAST('x' AS "app"."custom"(2, 3))`},
		{name: "builtin string type", raw: "DATE '2026-12-05'", kind: "cast", literal: "2026-12-05", typeRaw: "DATE", typeParts: []string{"date"}, restored: `SELECT CAST('2026-12-05' AS "date")`},
		{name: "interval qualifier", raw: "INTERVAL '1' DAY TO SECOND(3)", kind: "cast", literal: "1", typeRaw: "INTERVAL", fields: "DAY TO SECOND", modifiers: []string{"3"}, restored: "SELECT CAST('1' AS INTERVAL DAY TO SECOND(3))"},
		{name: "interval precision", raw: "INTERVAL(3) '1'", kind: "cast", literal: "1", typeRaw: "INTERVAL", modifiers: []string{"3"}, restored: "SELECT CAST('1' AS INTERVAL(3))"},
		{name: "scalar subquery", raw: "(SELECT $1)", kind: "query", restored: "SELECT (SELECT $1)"},
		{name: "exists subquery", raw: "EXISTS(SELECT $1)", kind: "exists", restored: "SELECT EXISTS (SELECT $1)"},
		{name: "array subquery", raw: "ARRAY(SELECT $1)", kind: "array", restored: "SELECT ARRAY(SELECT $1)"},
		{name: "substring without start", raw: "SUBSTRING($1 FOR $2)", kind: "call", function: "pg_catalog.substring", args: []any{"$1", "$2"}, restored: `SELECT SUBSTRING($1 FOR $2)`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			if raw, err := root.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("expression span = %q, want %q (%v)", raw, tc.raw, err)
			}
			var args []dialectast.ExprNode
			var query *dialectast.SubqueryExpr
			switch tc.kind {
			case "call":
				call, ok := root.(*dialectast.FuncCallExpr)
				if !ok {
					t.Fatalf("function expression = %T", root)
				}
				var parts []string
				for _, part := range call.Name.Parts {
					parts = append(parts, part.Name)
					if part.Raw != "" || part.Span.Start != 0 || part.Span.End != 0 {
						t.Fatalf("synthetic name = %#v", part)
					}
				}
				if strings.Join(parts, ".") != tc.function {
					t.Fatalf("function name = %v", parts)
				}
				args = call.Args
			case "collate":
				collate, ok := root.(*dialectast.CollateExpr)
				if !ok || collate.Collation != "app.C" {
					t.Fatalf("COLLATE = %#v", root)
				}
				args = []dialectast.ExprNode{collate.Expr}
			case "cast", "restricted":
				expr := root
				if tc.kind == "restricted" {
					call := root.(*dialectast.FuncCallExpr)
					if len(call.Args) != 2 {
						t.Fatal("POSITION args missing")
					}
					expr = call.Args[1]
				}
				cast, ok := expr.(*dialectast.FuncCastExpr)
				if !ok || cast.FunctionType != dialectast.CastFunction || cast.Collate != "" || cast.Tp == nil {
					t.Fatalf("type cast = %#v", expr)
				}
				if raw, err := cast.Tp.Span().Slice(sql); err != nil || raw != tc.typeRaw {
					t.Fatalf("type span = %q, want %q (%v)", raw, tc.typeRaw, err)
				}
				tp := cast.Tp.(*dialectast.SyntaxTypeName)
				var parts []string
				for _, part := range tp.Name.Parts {
					parts = append(parts, part.Name)
				}
				if strings.Join(parts, ".") != strings.Join(tc.typeParts, ".") || tp.IntervalFields != tc.fields || len(tp.Modifiers) != len(tc.modifiers) {
					t.Fatalf("type storage = %#v", tp)
				}
				for i, want := range tc.modifiers {
					if got := restoreNode(t, tp.Modifiers[i]); got != want {
						t.Fatalf("modifier = %q, want %q", got, want)
					}
				}
				if tc.literal != "" {
					value, ok := cast.Expr.(dialectast.ValueExpr)
					if !ok || value.GetValue() != tc.literal {
						t.Fatalf("typed string operand = %#v", cast.Expr)
					}
				} else {
					args = []dialectast.ExprNode{cast.Expr}
				}
			case "exists":
				exists, ok := root.(*dialectast.ExistsSubqueryExpr)
				if !ok || exists.Not || exists.Sel == nil {
					t.Fatalf("EXISTS = %#v", root)
				}
				query = exists.Sel.(*dialectast.SubqueryExpr)
				if got, err := query.Span().Slice(sql); err != nil || got != "(SELECT $1)" {
					t.Fatalf("EXISTS subquery wrapper span = %q, want %q (%v)", got, "(SELECT $1)", err)
				}
				if got, err := query.Query.Span().Slice(sql); err != nil || got != "SELECT $1" {
					t.Fatalf("EXISTS query span = %q, want inner query without parentheses (%v)", got, err)
				}
			case "query", "array":
				var ok bool
				query, ok = root.(*dialectast.SubqueryExpr)
				if !ok || query.Array != (tc.kind == "array") {
					t.Fatalf("subquery = %#v", root)
				}
			}
			if query != nil {
				if query.Query == nil {
					t.Fatal("query body missing")
				}
				if got := restoreNode(t, query.Query); got != "SELECT $1" {
					t.Fatalf("query body = %q", got)
				}
			}
			if len(args) != len(tc.args) {
				t.Fatalf("arguments = %d, want %d", len(args), len(tc.args))
			}
			for i, want := range tc.args {
				if raw, parameter := want.(string); parameter {
					if got, err := args[i].Span().Slice(sql); err != nil || got != raw {
						t.Fatalf("argument %d = %q, want %q (%v)", i, got, raw, err)
					}
				} else if value, ok := args[i].(dialectast.ValueExpr); !ok || value.GetValue() != want || value.Span().Valid() {
					t.Fatalf("synthetic argument = %#v", args[i])
				}
			}
			if got := restoreNode(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
			if _, err := p.ParseOneStmt("SELECT INTERVAL("); err == nil {
				t.Fatal("accepted incomplete interval")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if restoreNode(t, stmt) != tc.restored {
				t.Fatal("reuse changed expression")
			}
		})
	}
	t.Run("typed literal rejects ordering", func(t *testing.T) {
		p := parser.New()
		if _, err := p.ParseOneStmt("SELECT app.custom(2 ORDER BY 3) 'x'"); err == nil || !strings.Contains(err.Error(), "type modifier cannot have ORDER BY") {
			t.Fatalf("type modifier error = %v", err)
		}
		if _, err := p.ParseOneStmt("SELECT app.custom(2) 'x'"); err != nil {
			t.Fatal(err)
		}
	})
}

func TestFunctionApplicationConstruction(t *testing.T) {
	for _, tc := range []struct {
		name, raw, rootRaw, kind, function, restored  string
		args                                          []string
		order, within, filter, partition, windowOrder string
		alias                                         string
		distinct, star, frame                         bool
	}{
		{name: "qualified empty", raw: "app.f()", kind: "ordinary", function: "app.f", restored: `SELECT "app"."f"()`},
		{name: "quoted name", raw: `"App"."F"($1)`, kind: "ordinary", function: "App.F", args: []string{"$1"}, restored: `SELECT "App"."F"($1)`},
		{name: "ordinary ordering", raw: "f($1,$2 ORDER BY $3)", kind: "ordinary", function: "f", args: []string{"$1", "$2"}, order: "$3", restored: "SELECT F($1, $2 ORDER BY $3)"},
		{name: "variadic only", raw: "f(VARIADIC $1 ORDER BY $2)", kind: "ordinary", function: "f", args: []string{"$1"}, order: "$2", restored: "SELECT F(VARIADIC $1 ORDER BY $2)"},
		{name: "variadic tail", raw: "f($1,VARIADIC $2 ORDER BY $3)", kind: "ordinary", function: "f", args: []string{"$1", "$2"}, order: "$3", restored: "SELECT F($1, VARIADIC $2 ORDER BY $3)"},
		{name: "ordinary star", raw: "f(*)", kind: "ordinary", function: "f", star: true, restored: "SELECT F(*)"},
		{name: "distinct ordering", raw: "f(DISTINCT $1 ORDER BY $2)", kind: "ordinary", function: "f", args: []string{"$1"}, distinct: true, order: "$2", restored: "SELECT F(DISTINCT $1 ORDER BY $2)"},
		{name: "all ordering", raw: "f(ALL $1 ORDER BY $2)", kind: "ordinary", function: "f", args: []string{"$1"}, order: "$2", restored: "SELECT F($1 ORDER BY $2)"},
		{name: "aggregate name", raw: "sum($1)", kind: "aggregate", function: "sum", args: []string{"$1"}, restored: "SELECT SUM($1)"},
		{name: "aggregate filter", raw: "sum($1) FILTER(WHERE $2)", rootRaw: "sum($1)", kind: "aggregate", function: "sum", args: []string{"$1"}, filter: "$2", restored: "SELECT SUM($1) FILTER (WHERE $2)"},
		{name: "qualified aggregate stays ordinary", raw: "app.sum($1)", kind: "ordinary", function: "app.sum", args: []string{"$1"}, restored: `SELECT "app"."sum"($1)`},
		{name: "within group classifies aggregate", raw: "f($1) WITHIN GROUP(ORDER BY $2)", rootRaw: "f($1)", kind: "aggregate", function: "f", args: []string{"$1"}, within: "$2", restored: "SELECT F($1) WITHIN GROUP (ORDER BY $2)"},
		{name: "window copies all modifiers", raw: "f(DISTINCT $1 ORDER BY $2) FILTER(WHERE $3) OVER(PARTITION BY $4 ORDER BY $5)", rootRaw: "f(DISTINCT $1 ORDER BY $2)", kind: "window", function: "f", args: []string{"$1"}, distinct: true, order: "$2", filter: "$3", partition: "$4", windowOrder: "$5", restored: "SELECT F(DISTINCT $1 ORDER BY $2) FILTER (WHERE $3) OVER (PARTITION BY $4 ORDER BY $5)"},
		{name: "window alias and star", raw: "count(*) OVER w", rootRaw: "count(*)", kind: "window", function: "count", star: true, alias: "w", restored: `SELECT COUNT(*) OVER "w"`},
		{name: "window empty", raw: "f($1) OVER()", rootRaw: "f($1)", kind: "window", function: "f", args: []string{"$1"}, restored: "SELECT F($1) OVER ()"},
		{name: "window frame", raw: "f($1) OVER(ROWS BETWEEN 1 PRECEDING AND CURRENT ROW)", rootRaw: "f($1)", kind: "window", function: "f", args: []string{"$1"}, frame: true, restored: "SELECT F($1) OVER (ROWS BETWEEN 1 PRECEDING AND CURRENT ROW)"},
		{name: "named assignment", raw: "f(a := $1)", kind: "ordinary", function: "f", args: []string{"a := $1"}, restored: `SELECT F("a" => $1)`},
		{name: "named arrow", raw: "f(a => $1)", kind: "ordinary", function: "f", args: []string{"a => $1"}, restored: `SELECT F("a" => $1)`},
		{name: "json array filter", raw: "JSON_ARRAYAGG($1) FILTER(WHERE $2)", rootRaw: "JSON_ARRAYAGG($1)", kind: "json array", filter: "$2", restored: "SELECT JSON_ARRAYAGG($1) FILTER (WHERE $2)"},
		{name: "json object filter over compatibility", raw: "JSON_OBJECTAGG('k' VALUE $1) FILTER(WHERE $2) OVER(PARTITION BY $3)", rootRaw: "JSON_OBJECTAGG('k' VALUE $1)", kind: "json object", filter: "$2", restored: "SELECT JSON_OBJECTAGG('k' : $1) FILTER (WHERE $2) OVER (PARTITION BY $3)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			sql := "/*é*/ SELECT " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			root := stmt.(*dialectast.SelectStmt).Fields.Items[0].Expr
			wantRoot := tc.rootRaw
			if wantRoot == "" {
				wantRoot = tc.raw
			}
			if raw, err := root.Span().Slice(sql); err != nil || raw != wantRoot {
				t.Fatalf("call root span = %q, want %q (%v)", raw, wantRoot, err)
			}
			var core *pkast.BaseCallExpr
			var order, within *dialectast.OrderByClause
			var filter dialectast.Node
			var distinct, star bool
			kind := ""
			switch n := root.(type) {
			case *dialectast.FuncCallExpr:
				kind = "ordinary"
				core = &n.BaseCallExpr
				order, within, filter, distinct, star = n.OrderBy, n.WithinGroup, n.Filter, n.Distinct, n.Star
			case *dialectast.AggregateFuncExpr:
				kind = "aggregate"
				core = &n.BaseCallExpr
				order, within, filter, distinct, star = n.OrderBy, n.WithinGroup, n.Filter, n.Distinct, n.Star
			case *dialectast.WindowFuncExpr:
				kind = "window"
				core = &n.BaseCallExpr
				order, within, filter, distinct, star = n.OrderBy, n.WithinGroup, n.Filter, n.Distinct, n.Star
				if n.IgnoreNull || n.FromLast || n.Spec.Name.Name != tc.alias || n.Spec.OnlyAlias != (tc.alias != "") || (n.Spec.Frame != nil) != tc.frame || (n.Spec.PartitionBy != nil) != (tc.partition != "") || (n.Spec.OrderBy != nil) != (tc.windowOrder != "") {
					t.Fatalf("window spec = %#v", n.Spec)
				}
				if tc.partition != "" {
					items := n.Spec.PartitionBy.WindowPartitionClauseCore().Items
					if len(items) != 1 {
						t.Fatal("partition item missing")
					}
					raw, err := items[0].WindowPartitionItemCore().Expr.Span().Slice(sql)
					if err != nil || raw != tc.partition {
						t.Fatalf("partition = %q (%v)", raw, err)
					}
				}
				if tc.windowOrder != "" {
					items := n.Spec.OrderBy.OrderByClauseCore().Items
					if len(items) != 1 {
						t.Fatal("window order item missing")
					}
					raw, err := items[0].OrderItemCore().Expr.Span().Slice(sql)
					if err != nil || raw != tc.windowOrder {
						t.Fatalf("window order = %q (%v)", raw, err)
					}
				}
			case *dialectast.JsonArrayAgg:
				kind = "json array"
				if n.Constructor == nil || n.Constructor.Over != nil || !n.AbsentOnNull {
					t.Fatalf("JSON array aggregate = %#v", n)
				}
				filter = n.Constructor.Agg_filter
			case *dialectast.JsonObjectAgg:
				kind = "json object"
				if n.Constructor == nil || n.Constructor.Over != nil || n.Constructor.Window == nil {
					t.Fatalf("JSON object aggregate = %#v", n)
				}
				filter = n.Constructor.Agg_filter
			}
			if kind != tc.kind || distinct != tc.distinct || star != tc.star {
				t.Fatalf("call kind/flags = %q/%v/%v, want %q/%v/%v", kind, distinct, star, tc.kind, tc.distinct, tc.star)
			}
			if core != nil {
				var names []string
				for _, part := range core.Name.Parts {
					names = append(names, part.Name)
				}
				if strings.Join(names, ".") != tc.function || (core.Args == nil) != (tc.args == nil) || len(core.Args) != len(tc.args) {
					t.Fatalf("call core = %#v", core)
				}
				for i, want := range tc.args {
					arg := core.Args[i]
					raw, err := arg.Span().Slice(sql)
					if err != nil || raw != want {
						t.Fatalf("call argument %d = %q, want %q (%v)", i, raw, want, err)
					}
					if named, ok := arg.(*dialectast.NamedArgExpr); ok {
						if named.Name != "a" || named.Argnumber != -1 || named.Location != -1 || named.Arg == nil {
							t.Fatalf("named argument = %#v", named)
						}
						if raw, err := named.Arg.Span().Slice(sql); err != nil || raw != "$1" {
							t.Fatalf("named child = %q (%v)", raw, err)
						}
					}
				}
			}
			for _, pair := range []struct {
				clause *dialectast.OrderByClause
				want   string
			}{{order, tc.order}, {within, tc.within}} {
				if (pair.clause == nil) != (pair.want == "") {
					t.Fatalf("call ordering slot = %#v, want %q", pair.clause, pair.want)
				}
				if pair.clause != nil {
					if len(pair.clause.Items) != 1 {
						t.Fatal("call order item missing")
					}
					raw, err := pair.clause.Items[0].OrderItemCore().Expr.Span().Slice(sql)
					if err != nil || raw != pair.want {
						t.Fatalf("call ordering = %q, want %q (%v)", raw, pair.want, err)
					}
				}
			}
			if (filter == nil) != (tc.filter == "") {
				t.Fatalf("filter slot = %#v", filter)
			}
			if filter != nil {
				if raw, err := filter.Span().Slice(sql); err != nil || raw != tc.filter {
					t.Fatalf("filter = %q (%v)", raw, err)
				}
			}
			checkRestore := func() string {
				if tc.restored != "" {
					got := restoreNode(t, stmt)
					if got != tc.restored {
						t.Fatalf("call Restore = %q, want %q", got, tc.restored)
					}
					return got
				}
				err := restoreTestdataStatement(stmt)
				if err == nil || !strings.Contains(err.Error(), dialectast.ErrUnsupportedRestore.Error()) {
					t.Fatalf("call unsupported Restore = %v", err)
				}
				return err.Error()
			}
			before := checkRestore()
			if _, err := p.ParseOneStmt("SELECT f(VARIADIC)"); err == nil {
				t.Fatal("accepted missing variadic argument")
			}
			if _, err := p.ParseOneStmt("SELECT f()"); err != nil {
				t.Fatal(err)
			}
			if checkRestore() != before {
				t.Fatal("reuse changed retained call")
			}
		})
	}
}
