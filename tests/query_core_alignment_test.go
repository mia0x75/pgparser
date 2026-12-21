package parser_test

import (
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	dialectast "github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/parser"
)

func TestQueryHeadClausesAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, modifier string
		distinct       bool
		on             int
	}{
		{"plain", "", false, 0},
		{"all", "ALL ", false, 0},
		{"distinct", "DISTINCT ", true, 0},
		{"distinct on", "DISTINCT ON ($6) ", true, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT " + tc.modifier + `$1 FROM "名" WHERE $2 GROUP BY $3 HAVING $4 WINDOW "窗" AS (PARTITION BY $5)`
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT $1 FROM"); err == nil {
				t.Fatal("accepted incomplete FROM")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			stmt := node.(*dialectast.SelectStmt)
			if stmt.Distinct != tc.distinct || len(stmt.DistinctOn) != tc.on || stmt.SelectStmtOpts == nil || stmt.From == nil || stmt.Where == nil || stmt.GroupBy == nil || stmt.Having == nil || len(stmt.WindowSpecs) != 1 {
				t.Fatalf("select core=%#v", stmt)
			}
			if raw, err := stmt.Fields.Span().Slice(sql); err != nil || raw != "$1" {
				t.Fatalf("fields raw=%q error=%v", raw, err)
			}
			if raw, err := stmt.From.Span().Slice(sql); err != nil || raw != `FROM "名"` {
				t.Fatalf("from raw=%q error=%v", raw, err)
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained query changed: %q, want %q", got, before)
			}
		})
	}
}

func TestQueryIntoPersistenceAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, prefix string
		persistence  byte
	}{
		{"temporary", "TEMPORARY TABLE ", 't'},
		{"temp", "TEMP ", 't'},
		{"local temporary", "LOCAL TEMPORARY ", 't'},
		{"local temp", "LOCAL TEMP TABLE ", 't'},
		{"global temporary", "GLOBAL TEMPORARY ", 't'},
		{"global temp", "GLOBAL TEMP TABLE ", 't'},
		{"unlogged", "UNLOGGED TABLE ", 'u'},
		{"table", "TABLE ", 'p'},
		{"plain", "", 'p'},
	} {
		t.Run(tc.name, func(t *testing.T) {
			intoSQL := "INTO " + tc.prefix + `"名"`
			sql := "SELECT $1 " + intoSQL
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT $1 INTO"); err == nil {
				t.Fatal("accepted incomplete INTO")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			into := node.(*dialectast.SelectStmt).IntoTable
			if into.Rel.Relpersistence != tc.persistence || into.Rel.Name.Parts[0].Name != "名" || into.OnCommit != dialectast.ONCOMMIT_NOOP {
				t.Fatalf("into=%#v relation=%#v", into, into.Rel)
			}
			if raw, err := into.Span().Slice(sql); err != nil || raw != intoSQL {
				t.Fatalf("into raw=%q, want %q, error=%v", raw, intoSQL, err)
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained INTO changed: %q, want %q", got, before)
			}
		})
	}
}

func TestQueryHeadEmptyFieldsAndTable(t *testing.T) {
	t.Run("empty fields", func(t *testing.T) {
		stmt := mustParseOne(t, "SELECT").(*dialectast.SelectStmt)
		if stmt.Fields == nil || stmt.Fields.Items != nil || stmt.SelectStmtOpts == nil {
			t.Fatalf("empty select=%#v", stmt)
		}
	})
	t.Run("table", func(t *testing.T) {
		const sql = `TABLE "名"`
		stmt := mustParseOne(t, sql).(*dialectast.TableStmt)
		if stmt.Table.TableRefCore().Name.Parts[0].Name != "名" {
			t.Fatalf("table=%#v", stmt.Table)
		}
		if raw, err := stmt.Span().Slice(sql); err != nil || raw != sql {
			t.Fatalf("table raw=%q error=%v", raw, err)
		}
	})
}

func TestParseSharedQueryCore(t *testing.T) {
	const query = `WITH q AS (SELECT id FROM source) SELECT t.id, q.id FROM target AS t JOIN q ON t.id = q.id WHERE t.id > 0 GROUP BY t.id, q.id HAVING COUNT(*) > 0 ORDER BY t.id LIMIT 3`
	node := mustParseOne(t, query)
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok {
		t.Fatalf("statement type = %T, want *dialectast.SelectStmt", node)
	}
	if stmt.Fields == nil || len(stmt.Fields.Items) != 2 || stmt.From == nil || stmt.Where == nil || stmt.GroupBy == nil || stmt.Having == nil || stmt.OrderBy == nil || stmt.Limit == nil {
		t.Fatalf("shared select core is incomplete: %#v", stmt.BaseSelectStmt)
	}
	groupBy := stmt.GroupBy.GroupByClauseCore()
	if groupBy == nil || len(groupBy.Items) != 2 {
		t.Fatalf("shared GROUP BY core = %#v", groupBy)
	}

	from := stmt.From.FromClauseCore()
	if from == nil {
		t.Fatal("shared FROM core is nil")
	}
	join, ok := from.Table.(pkast.JoinExprNode)
	if !ok || join.JoinExprCore() == nil {
		t.Fatalf("FROM relation = %T, want shared JoinExprNode", from.Table)
	}
	joinCore := join.JoinExprCore()
	if joinCore.Type != pkast.JoinTypeInner || joinCore.On == nil {
		t.Fatalf("shared JOIN core = %#v", joinCore)
	}

	if stmt.With == nil {
		t.Fatalf("shared WITH core = %#v", stmt.With)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 {
		t.Fatalf("shared WITH core = %#v", with)
	}
	cte := with.CTEs[0].CTECore()
	if cte == nil || cte.Name.Name != "q" || cte.Query == nil {
		t.Fatalf("shared CTE core = %#v", cte)
	}
}

func TestParseSharedColumnRefCore(t *testing.T) {
	for _, tc := range []struct {
		name string
		ref  string
		want []string
	}{
		{name: "single", ref: `"Simple"`, want: []string{"Simple"}},
		{name: "qualified", ref: `"db.dot"."T"."C"`, want: []string{"db.dot", "T", "C"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT " + tc.ref + " FROM t"
			stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
			expr := stmt.Fields.Items[0].Expr
			ref, ok := expr.(pkast.ColumnRefNode)
			if !ok {
				t.Fatalf("column expression = %T, want shared ColumnRefNode", expr)
			}
			name := ref.ColumnRefCore().Name
			if !name.Span.Within(len(sql)) || sql[name.Span.Start:name.Span.End] != tc.ref || expr.Span() != name.Span {
				t.Fatalf("column span = %#v, name span = %#v, want extent of %s", expr.Span(), name.Span, tc.ref)
			}
			if len(name.Parts) != len(tc.want) {
				t.Fatalf("name parts = %#v, want %v", name.Parts, tc.want)
			}
			for i, part := range name.Parts {
				raw := `"` + tc.want[i] + `"`
				if part.Name != tc.want[i] || part.Raw != raw || part.Quote != lex.QuoteDouble ||
					!part.Span.Within(len(sql)) || sql[part.Span.Start:part.Span.End] != raw {
					t.Fatalf("name part %d = %#v, want %s at its original span", i, part, raw)
				}
			}
		})
	}
	if _, err := parser.New().ParseOneStmt("SELECT t."); err == nil {
		t.Fatal("accepted a dangling column qualifier")
	}
}

func TestParseSharedSetOperationCore(t *testing.T) {
	for _, tc := range []struct {
		name               string
		sql                string
		operator           pkast.SetOperationType
		rightOperator      pkast.SetOperationType
		rightParenthesized bool
	}{
		{
			name:          "intersect precedence",
			sql:           "SELECT 1 UNION SELECT 2 INTERSECT SELECT 3",
			operator:      pkast.SetOperationUnion,
			rightOperator: pkast.SetOperationIntersect,
		},
		{
			name:               "parenthesized right operand",
			sql:                "SELECT 1 UNION (SELECT 2 INTERSECT SELECT 3)",
			operator:           pkast.SetOperationUnion,
			rightOperator:      pkast.SetOperationIntersect,
			rightParenthesized: true,
		},
		{
			name:     "values operands",
			sql:      "VALUES (1) UNION VALUES (2)",
			operator: pkast.SetOperationUnion,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			node := mustParseOne(t, tc.sql)
			setOperation, ok := node.(pkast.SetOperationNode)
			if !ok || setOperation.SetOperationCore() == nil {
				t.Fatalf("query = %T, want shared SetOperationNode", node)
			}
			core := setOperation.SetOperationCore()
			if core.Operator != tc.operator || core.Left == nil || core.Right == nil {
				t.Fatalf("shared set-operation core = %#v", core)
			}
			if tc.rightOperator == pkast.SetOperationUnknown {
				return
			}
			right := core.Right
			if tc.rightParenthesized {
				wrapper, ok := right.(pkast.QueryTailNode)
				if !ok || wrapper.QueryTailStmtCore() == nil || !wrapper.QueryTailStmtCore().Parenthesized {
					t.Fatalf("right operand = %T, want shared parenthesized query wrapper", right)
				}
				right = wrapper.QueryTailStmtCore().Query
			}
			nested, ok := right.(pkast.SetOperationNode)
			if !ok || nested.SetOperationCore() == nil || nested.SetOperationCore().Operator != tc.rightOperator {
				t.Fatalf("right operand = %T, want nested %s", right, tc.rightOperator)
			}
		})
	}
}

func TestParseSharedQueryTailCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "SELECT 1 ORDER BY 1 DESC LIMIT 3 OFFSET 2").(*dialectast.SelectStmt)
	if !ok {
		t.Fatal("expected *dialectast.SelectStmt")
	}
	assertSharedQueryTailCore(t, stmt.OrderBy, stmt.Limit)

	setOperation, ok := mustParseOne(t, "SELECT 1 UNION SELECT 2 ORDER BY 1 DESC LIMIT 3 OFFSET 2").(*dialectast.SetOprStmt)
	if !ok {
		t.Fatal("expected *dialectast.SetOprStmt")
	}
	assertSharedQueryTailCore(t, setOperation.Tail.OrderBy, setOperation.Tail.Limit)
}

func TestParseSharedRecursiveCTECore(t *testing.T) {
	node := mustParseOne(t, "WITH RECURSIVE c(n) AS (SELECT 1 UNION ALL SELECT n FROM c) SELECT n FROM c")
	stmt, ok := node.(*dialectast.SelectStmt)
	if !ok || stmt.With == nil {
		t.Fatalf("statement = %T, want SELECT with WITH clause", node)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || !with.IsRecursive || len(with.CTEs) != 1 {
		t.Fatalf("shared WITH core = %#v", with)
	}
	cte := with.CTEs[0].CTECore()
	if cte == nil || cte.Name.Name != "c" || len(cte.Columns) != 1 || cte.Columns[0].Name != "n" {
		t.Fatalf("shared CTE core = %#v", cte)
	}
	if _, ok := cte.Query.(pkast.SetOperationNode); !ok {
		t.Fatalf("recursive CTE query = %T, want shared set operation", cte.Query)
	}
}

func TestParseSharedCTEOnSetOperation(t *testing.T) {
	node := mustParseOne(t, "WITH c AS (SELECT 1) SELECT 1 UNION SELECT 2")
	stmt, ok := node.(*dialectast.SetOprStmt)
	if !ok || stmt.With == nil {
		t.Fatalf("statement = %T, want set operation with WITH clause", node)
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil {
		t.Fatalf("shared WITH core = %#v", with)
	}
	branch, ok := stmt.Left.(*dialectast.SelectStmt)
	if !ok {
		t.Fatalf("first set-operation branch = %T, want SELECT", stmt.Left)
	}
	if branch.With != nil {
		t.Fatal("WITH should belong to the set operation, not its first branch")
	}
}

func TestParseSharedWindowCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "SELECT 1 FROM t WINDOW w AS (PARTITION BY b ORDER BY c DESC ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)").(*dialectast.SelectStmt)
	if !ok {
		t.Fatal("expected *dialectast.SelectStmt")
	}
	if len(stmt.WindowSpecs) != 1 || stmt.WindowSpecs[0].WindowSpecCore() == nil {
		t.Fatalf("window specs = %#v, want one shared window spec", stmt.WindowSpecs)
	}
	spec, ok := stmt.WindowSpecs[0].(*dialectast.WindowSpec)
	if !ok {
		t.Fatalf("window spec = %T, want *dialectast.WindowSpec", stmt.WindowSpecs[0])
	}
	core := spec.WindowSpecCore()
	if core.Name.Name != "w" || core.PartitionBy == nil || core.OrderBy == nil || core.Frame == nil {
		t.Fatalf("shared window spec core = %#v", core)
	}
	partition := core.PartitionBy.WindowPartitionClauseCore()
	if partition == nil || len(partition.Items) != 1 || partition.Items[0] == nil {
		t.Fatalf("shared window partition core = %#v", partition)
	}
	partitionItem := partition.Items[0].WindowPartitionItemCore()
	if partitionItem == nil || partitionItem.Expr == nil || len(partition.Items) != 1 || partitionItem.Expr != partition.Items[0].WindowPartitionItemCore().Expr {
		t.Fatalf("shared window partition item = %#v", partitionItem)
	}
	order := core.OrderBy.OrderByClauseCore()
	if order == nil || len(order.Items) != 1 || order.Items[0] == nil {
		t.Fatalf("shared window order core = %#v", order)
	}
	orderItem := order.Items[0].OrderItemCore()
	if orderItem == nil || !orderItem.Desc {
		t.Fatalf("shared window order item = %#v", orderItem)
	}
	frame := core.Frame.WindowFrameClauseCore()
	if frame == nil || frame.Type != pkast.WindowFrameRows || frame.Extent.Start == nil || frame.Extent.End == nil {
		t.Fatalf("shared window frame core = %#v", frame)
	}
	start, end := frame.Extent.Start.WindowFrameBoundCore(), frame.Extent.End.WindowFrameBoundCore()
	if start == nil || end == nil || start.Type != pkast.WindowFramePreceding || start.Expr == nil || end.Type != pkast.WindowFrameCurrentRow {
		t.Fatalf("shared window frame core = %#v", frame)
	}
	replacementExpr := partition.Items[0].WindowPartitionItemCore().Expr
	replacement := &dialectast.PartitionByClause{BaseWindowPartitionClause: pkast.BaseWindowPartitionClause{
		Items: []pkast.WindowPartitionItemNode{&dialectast.PartitionItem{
			BaseWindowPartitionItem: pkast.BaseWindowPartitionItem{Expr: replacementExpr},
		}},
	}}
	updated, ok := spec.Accept(&projectionVisitor{
		enter: func(node dialectast.Node) (dialectast.Node, bool) {
			if _, ok := node.(*dialectast.PartitionByClause); ok {
				return replacement, true
			}
			return node, false
		},
		leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
	})
	if !ok {
		t.Fatal("visitor rejected shared window spec")
	}
	updatedCore := updated.(*dialectast.WindowSpec).WindowSpecCore().PartitionBy.WindowPartitionClauseCore()
	if len(updatedCore.Items) != 1 || updatedCore.Items[0].WindowPartitionItemCore().Expr != replacementExpr {
		t.Fatalf("visitor replacement was not reflected in shared window core: %#v", updatedCore)
	}
}

func TestWindowCoreChangesSurviveVisitor(t *testing.T) {
	spec := &dialectast.WindowSpec{}
	order := &dialectast.OrderByClause{BaseOrderByClause: pkast.BaseOrderByClause{
		Items: []pkast.OrderItemNode{&dialectast.OrderItem{BaseOrderItem: pkast.BaseOrderItem{
			Expr: &dialectast.ColumnNameExpr{BaseColumnRef: pkast.BaseColumnRef{
				Name: pkast.QualifiedName{Parts: []pkast.Ident{{Name: "replacement"}}},
			}},
		}}},
	}}
	spec.WindowSpecCore().OrderBy = order
	updated, ok := spec.Accept(&projectionVisitor{
		enter: func(node dialectast.Node) (dialectast.Node, bool) { return node, false },
		leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
	})
	if !ok {
		t.Fatal("visitor rejected a window core update")
	}
	got := updated.(*dialectast.WindowSpec)
	if got.OrderBy != order || got.WindowSpecCore().OrderBy != order {
		t.Fatalf("window core update was lost: outer=%p shared=%p want=%p", got.OrderBy, got.WindowSpecCore().OrderBy, order)
	}

	replacement := &dialectast.OrderByClause{}
	updated, ok = spec.Accept(&projectionVisitor{
		enter: func(node dialectast.Node) (dialectast.Node, bool) {
			if window, ok := node.(*dialectast.WindowSpec); ok {
				window.OrderBy = replacement
			}
			return node, false
		},
		leave: func(node dialectast.Node) (dialectast.Node, bool) { return node, true },
	})
	if !ok {
		t.Fatal("visitor rejected an outer window update")
	}
	got = updated.(*dialectast.WindowSpec)
	if got.OrderBy != replacement || got.WindowSpecCore().OrderBy != replacement {
		t.Fatalf("outer window update was lost: outer=%p shared=%p want=%p", got.OrderBy, got.WindowSpecCore().OrderBy, replacement)
	}
}

func TestWindowCoreMutationControlsRestore(t *testing.T) {
	stmt := mustParseOne(t, "SELECT 1 FROM t WINDOW w AS (ORDER BY a)").(*dialectast.SelectStmt)
	spec := stmt.WindowSpecs[0].(*dialectast.WindowSpec)
	replacement := &dialectast.OrderByClause{BaseOrderByClause: pkast.BaseOrderByClause{
		Items: []pkast.OrderItemNode{&dialectast.OrderItem{BaseOrderItem: pkast.BaseOrderItem{
			Expr: &dialectast.ColumnNameExpr{BaseColumnRef: pkast.BaseColumnRef{
				Name: pkast.QualifiedName{Parts: []pkast.Ident{{Name: "b"}}},
			}},
		}}},
	}}
	spec.WindowSpecCore().OrderBy = replacement

	if got := restoreString(t, stmt); !strings.Contains(got, `ORDER BY "b"`) {
		t.Fatalf("shared window order mutation was not restored: %q", got)
	}
}

func TestWindowFuncVisitorRejectsInvalidSpecReplacement(t *testing.T) {
	stmt := mustParseOne(t, "SELECT row_number() OVER ()").(*dialectast.SelectStmt)
	window := stmt.Fields.Items[0].Expr.(*dialectast.WindowFuncExpr)
	visitor := &projectionVisitor{
		enter: func(node dialectast.Node) (dialectast.Node, bool) {
			return node, false
		},
		leave: func(node dialectast.Node) (dialectast.Node, bool) {
			if _, ok := node.(*dialectast.WindowSpec); ok {
				return &dialectast.Limit{}, true
			}
			return node, true
		},
	}
	if _, ok := window.Accept(visitor); ok {
		t.Fatal("visitor accepted an invalid WindowSpec replacement")
	}
}

func TestWindowPartitionRejectsTypedNilExpressions(t *testing.T) {
	stmt := mustParseOne(t, "SELECT sum(v) OVER (PARTITION BY k)").(*dialectast.SelectStmt)
	window := stmt.Fields.Items[0].Expr.(*dialectast.WindowFuncExpr)
	partition := window.Spec.PartitionBy.WindowPartitionClauseCore().Items[0].WindowPartitionItemCore()
	original := partition.Expr
	visitor := &projectionVisitor{
		enter: func(node dialectast.Node) (dialectast.Node, bool) { return node, false },
		leave: func(node dialectast.Node) (dialectast.Node, bool) {
			if column, ok := node.(*dialectast.ColumnNameExpr); ok && column.Name.Parts[0].Name == "k" {
				return (*dialectast.ColumnNameExpr)(nil), true
			}
			return node, true
		},
	}
	if _, ok := stmt.Accept(visitor); ok {
		t.Fatal("window visitor accepted a typed-nil partition expression")
	}
	if partition.Expr != original {
		t.Fatal("failed traversal stored the invalid expression")
	}
	partition.Expr = (*dialectast.ColumnNameExpr)(nil)
	if _, ok := window.Spec.PartitionBy.Accept(visitor); ok {
		t.Fatal("partition visitor accepted an incoming typed-nil expression")
	}
}

func TestExplicitWindowBoundAndParenthesesSpans(t *testing.T) {
	const windowSQL = `SELECT sum(v) OVER (ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)`
	windowStmt := mustParseOne(t, windowSQL).(*dialectast.SelectStmt)
	windowFunc := windowStmt.Fields.Items[0].Expr.(*dialectast.WindowFuncExpr)
	frame := windowFunc.Spec.Frame.WindowFrameClauseCore()
	if frame == nil || frame.Extent.Start == nil || frame.Extent.End == nil {
		t.Fatalf("window frame = %#v", frame)
	}
	startSpan := frame.Extent.Start.Span()
	start := loc.ByteOffset(strings.Index(windowSQL, "2 PRECEDING"))
	wantStart := loc.Span{Start: start, End: start + loc.ByteOffset(len("2 PRECEDING"))}
	if startSpan != wantStart {
		t.Errorf("explicit frame bound span = %v, want %v", startSpan, wantStart)
	}
	endStart := loc.ByteOffset(strings.Index(windowSQL, "CURRENT ROW"))
	wantEnd := loc.Span{Start: endStart, End: endStart + loc.ByteOffset(len("CURRENT ROW"))}
	if frame.Extent.End.Span() != wantEnd {
		t.Errorf("explicit CURRENT ROW span = %v, want %v", frame.Extent.End.Span(), wantEnd)
	}

	const shorthandSQL = `SELECT sum(v) OVER (ROWS 2 PRECEDING)`
	shorthand := mustParseOne(t, shorthandSQL).(*dialectast.SelectStmt)
	shorthandFrame := shorthand.Fields.Items[0].Expr.(*dialectast.WindowFuncExpr).Spec.Frame.WindowFrameClauseCore()
	if shorthandFrame.Extent.End.Span().Valid() {
		t.Errorf("synthesized CURRENT ROW span = %v, want invalid", shorthandFrame.Extent.End.Span())
	}

	const exprSQL = `SELECT (ARRAY[1,2])[1]`
	exprStmt := mustParseOne(t, exprSQL).(*dialectast.SelectStmt)
	indirection, ok := exprStmt.Fields.Items[0].Expr.(*dialectast.A_Indirection)
	if !ok {
		t.Fatalf("expression = %T, want *A_Indirection", exprStmt.Fields.Items[0].Expr)
	}
	paren, ok := indirection.Arg.(*dialectast.ParenthesesExpr)
	if !ok {
		t.Fatalf("indirection argument = %T, want *ParenthesesExpr", indirection.Arg)
	}
	parenStart := loc.ByteOffset(strings.Index(exprSQL, "(ARRAY"))
	parenEnd := loc.ByteOffset(strings.Index(exprSQL, ")[1]")) + 1
	wantParen := loc.Span{Start: parenStart, End: parenEnd}
	if paren.Span() != wantParen {
		t.Errorf("parentheses span = %v, want %v", paren.Span(), wantParen)
	}
}

func TestWindowConstructionSpansAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, clause, start, end string
		kind                     pkast.WindowFrameType
		exclusion                pkast.WindowFrameExclusion
		parameters               int
	}{
		{"parameters", "ROWS BETWEEN $1 PRECEDING AND $2 FOLLOWING", "$1 PRECEDING", "$2 FOLLOWING", pkast.WindowFrameRows, pkast.WindowFrameExcludeNone, 2},
		{"unbounded", "RANGE BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING", "UNBOUNDED PRECEDING", "UNBOUNDED FOLLOWING", pkast.WindowFrameRange, pkast.WindowFrameExcludeNone, 0},
		{"groups", "GROUPS BETWEEN CURRENT ROW AND CURRENT ROW", "CURRENT ROW", "CURRENT ROW", pkast.WindowFrameGroups, pkast.WindowFrameExcludeNone, 0},
		{"shorthand", "ROWS 2 PRECEDING", "2 PRECEDING", "", pkast.WindowFrameRows, pkast.WindowFrameExcludeNone, 0},
		{"exclude current", "ROWS CURRENT ROW EXCLUDE CURRENT ROW", "CURRENT ROW", "", pkast.WindowFrameRows, pkast.WindowFrameExcludeCurrentRow, 0},
		{"exclude group", "ROWS CURRENT ROW EXCLUDE GROUP", "CURRENT ROW", "", pkast.WindowFrameRows, pkast.WindowFrameExcludeGroup, 0},
		{"exclude ties", "ROWS CURRENT ROW EXCLUDE TIES", "CURRENT ROW", "", pkast.WindowFrameRows, pkast.WindowFrameExcludeTies, 0},
		{"exclude none", "ROWS CURRENT ROW EXCLUDE NO OTHERS", "CURRENT ROW", "", pkast.WindowFrameRows, pkast.WindowFrameExcludeNoOthers, 0},
		{"numeric", "ROWS BETWEEN 2 PRECEDING AND 3 FOLLOWING", "2 PRECEDING", "3 FOLLOWING", pkast.WindowFrameRows, pkast.WindowFrameExcludeNone, 0},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := `SELECT sum("列") OVER (` + tc.clause + `) FROM "名"`
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreString(t, node)
			if _, err := p.ParseOneStmt("SELECT sum($1) OVER (ROWS BETWEEN $2 PRECEDING AND)"); err == nil {
				t.Fatal("accepted incomplete frame")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil {
				t.Fatal(err)
			}
			if recovered.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parameter state was not reset")
			}
			frame := node.(*dialectast.SelectStmt).Fields.Items[0].Expr.(*dialectast.WindowFuncExpr).Spec.Frame.WindowFrameClauseCore()
			if frame.Type != tc.kind || frame.Exclusion != tc.exclusion {
				t.Fatalf("frame = %#v", frame)
			}
			if raw, err := frame.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("frame raw=%q, want %q, error=%v", raw, tc.clause, err)
			}
			parameters := 0
			for i, raw := range []string{tc.start, tc.end} {
				bound := frame.Extent.Start
				if i == 1 {
					bound = frame.Extent.End
				}
				core := bound.WindowFrameBoundCore()
				if raw == "" {
					if core.Type != pkast.WindowFrameCurrentRow || bound.Span().Valid() {
						t.Fatalf("synthetic endpoint=%#v", core)
					}
					continue
				}
				if got, err := bound.Span().Slice(sql); err != nil || got != raw {
					t.Fatalf("bound raw=%q, want %q, error=%v", got, raw, err)
				}
				if core.Unbounded != strings.HasPrefix(raw, "UNBOUNDED") {
					t.Fatalf("bound metadata=%#v", core)
				}
				if param, ok := core.Expr.(*dialectast.ParamMarkerExpr); ok {
					want := "$1"
					if parameters == 1 {
						want = "$2"
					}
					if got, err := param.Span().Slice(sql); err != nil || got != want || param.Index != parameters {
						t.Fatalf("bound parameter=%#v raw=%q error=%v", param, got, err)
					}
					parameters++
				}
			}
			if parameters != tc.parameters {
				t.Fatalf("parameters=%d, want %d", parameters, tc.parameters)
			}
			if got := restoreString(t, node); got != before {
				t.Fatalf("retained frame changed: %q, want %q", got, before)
			}
		})
	}
}

func TestNamedWindowConstructionSpan(t *testing.T) {
	const sql = `SELECT sum("列") OVER "窗" FROM "名" WINDOW "窗" AS (ROWS 2 PRECEDING)`
	stmt := mustParseOne(t, sql).(*dialectast.SelectStmt)
	alias := &stmt.Fields.Items[0].Expr.(*dialectast.WindowFuncExpr).Spec
	definition := stmt.WindowSpecs[0].(*dialectast.WindowSpec)
	if !alias.OnlyAlias || alias.Name.Name != "窗" || definition.Name.Name != "窗" {
		t.Fatalf("alias=%#v definition=%#v", alias, definition)
	}
	if raw, err := definition.Span().Slice(sql); err != nil || raw != "(ROWS 2 PRECEDING)" {
		t.Fatalf("definition raw=%q error=%v", raw, err)
	}
	if raw, err := alias.Span().Slice(sql); err != nil || raw != `OVER "窗"` {
		t.Fatalf("alias raw=%q error=%v", raw, err)
	}
}

func TestParseSharedInsertCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "INSERT INTO t (a, b) VALUES (1, 2), (3, 4)").(*dialectast.InsertStmt)
	if !ok {
		t.Fatal("expected *dialectast.InsertStmt")
	}
	if stmt.Table == nil || stmt.Table.TableRefCore() == nil || len(stmt.Columns) != 2 || len(stmt.Values) != 2 || stmt.Query != nil {
		t.Fatalf("shared INSERT values core = %#v", stmt.BaseInsertStmt)
	}
	for i, column := range stmt.Columns {
		if column == nil {
			t.Fatalf("shared INSERT column %d is nil", i)
		}
	}
	for i, row := range stmt.Values {
		if len(row) != 2 || row[0] == nil || row[1] == nil {
			t.Fatalf("shared INSERT values row %d = %#v", i, row)
		}
	}

	query, ok := mustParseOne(t, "INSERT INTO t (a) SELECT 1").(*dialectast.InsertStmt)
	if !ok || query.Table == nil || query.Table.TableRefCore() == nil || len(query.Columns) != 1 || query.Values != nil || query.Query == nil {
		t.Fatalf("shared INSERT query core = %#v", query)
	}
	if _, ok := query.Query.(*dialectast.SelectStmt); !ok || query.Columns[0] == nil {
		t.Fatalf("shared INSERT query source/column = %T / %#v", query.Query, query.Columns)
	}
}

func TestParseSharedAssignmentCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "UPDATE t SET a = 1, b = a + 1").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	if len(stmt.Assignments) != 2 {
		t.Fatalf("statement = %T, assignments = %d, want UPDATE with two assignments", stmt, len(stmt.Assignments))
	}
	for i, assignment := range stmt.Assignments {
		shared := assignment
		if shared == nil || shared.Target == nil || shared.Expr == nil {
			t.Fatalf("shared assignment %d = %#v", i, shared)
		}
	}
}

func TestParseSharedReturningCore(t *testing.T) {
	insert, ok := mustParseOne(t, "INSERT INTO t (a, b) VALUES (1, 2) RETURNING a, b").(*dialectast.InsertStmt)
	if !ok {
		t.Fatal("expected *dialectast.InsertStmt")
	}
	assertSharedReturningCore(t, insert.Returning)

	update, ok := mustParseOne(t, "UPDATE t SET a = 1 WHERE b = 2 RETURNING a, b").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	assertSharedReturningCore(t, update.Returning)

	deleteStmt, ok := mustParseOne(t, "DELETE FROM t WHERE a = 1 RETURNING a, b").(*dialectast.DeleteStmt)
	if !ok {
		t.Fatal("expected *dialectast.DeleteStmt")
	}
	assertSharedReturningCore(t, deleteStmt.Returning)
}

func TestParseSharedUpdateCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH q AS (SELECT 1 AS id) UPDATE t SET a = (SELECT id FROM q) WHERE b = 2").(*dialectast.UpdateStmt)
	if !ok {
		t.Fatal("expected *dialectast.UpdateStmt")
	}
	if stmt.Table == nil || stmt.Where == nil || len(stmt.Assignments) != 1 {
		t.Fatalf("shared UPDATE core = %#v", stmt.BaseUpdateStmt)
	}
	table, ok := stmt.Table.(pkast.TableSourceNode)
	if !ok || table.TableSourceCore() == nil || table.TableSourceCore().Source == nil {
		t.Fatalf("shared UPDATE target = %T, want populated TableSourceNode", stmt.Table)
	}
	if assignment := stmt.Assignments[0]; assignment == nil || assignment.Target == nil || assignment.Expr == nil {
		t.Fatalf("shared UPDATE assignment = %#v", stmt.Assignments[0])
	}
	if stmt.With == nil {
		t.Fatal("shared UPDATE WITH clause is nil")
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil || with.CTEs[0].CTECore().Query == nil {
		t.Fatalf("shared UPDATE WITH core = %#v", with)
	}
}

func TestParseSharedDeleteCore(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH q AS (SELECT 1 AS id) DELETE FROM t WHERE id IN (SELECT id FROM q)").(*dialectast.DeleteStmt)
	if !ok {
		t.Fatal("expected *dialectast.DeleteStmt")
	}
	if stmt.Table == nil || stmt.Where == nil || stmt.Using != nil {
		t.Fatalf("shared DELETE core = %#v", stmt.BaseDeleteStmt)
	}
	table, ok := stmt.Table.(pkast.TableSourceNode)
	if !ok || table.TableSourceCore() == nil || table.TableSourceCore().Source == nil {
		t.Fatalf("shared DELETE target = %T, want populated TableSourceNode", stmt.Table)
	}
	if stmt.With == nil {
		t.Fatal("shared DELETE WITH clause is nil")
	}
	with := stmt.With.WithClauseCore()
	if with == nil || len(with.CTEs) != 1 || with.CTEs[0].CTECore() == nil || with.CTEs[0].CTECore().Query == nil {
		t.Fatalf("shared DELETE WITH core = %#v", with)
	}
}

func TestLimitCommaKeepsOffsetAndCountOrder(t *testing.T) {
	stmt := mustParseOne(t, "SELECT 1 LIMIT 2, 3")
	if got, want := restoreString(t, stmt), "SELECT 1 LIMIT 3 OFFSET 2"; got != want {
		t.Fatalf("restored LIMIT = %q, want %q", got, want)
	}
}

func assertSharedReturningCore(t *testing.T, fields *pkast.FieldList) {
	t.Helper()
	if fields == nil || len(fields.Items) != 2 {
		t.Fatalf("shared RETURNING fields = %#v, want two items", fields)
	}
	for i, item := range fields.Items {
		if item == nil || item.Expr == nil {
			t.Fatalf("shared RETURNING item %d = %#v", i, item)
		}
	}
}

func assertSharedQueryTailCore(t *testing.T, orderBy pkast.OrderByClauseNode, limit pkast.LimitNode) {
	t.Helper()
	if orderBy == nil || orderBy.OrderByClauseCore() == nil {
		t.Fatal("shared ORDER BY core is nil")
	}
	items := orderBy.OrderByClauseCore().Items
	if len(items) != 1 {
		t.Fatalf("shared ORDER BY item count = %d, want 1", len(items))
	}
	item := items[0].OrderItemCore()
	if item == nil || !item.Desc {
		t.Fatalf("shared ORDER BY item core = %#v", item)
	}
	if limit == nil || limit.LimitCore() == nil || limit.LimitCore().Count == nil || limit.LimitCore().Offset == nil {
		t.Fatalf("shared LIMIT core = %#v", limit)
	}
}

func TestParseCommonSelectSemanticFixture(t *testing.T) {
	stmt := mustParseSelect(t, "SELECT a FROM t WHERE a = 1 ORDER BY a LIMIT 2")
	if stmt.Fields == nil || len(stmt.Fields.Items) != 1 || stmt.From == nil || stmt.Where == nil || stmt.OrderBy == nil || stmt.Limit == nil {
		t.Fatalf("common SELECT clauses were not preserved: %#v", stmt.BaseSelectStmt)
	}
	restored := restoreString(t, stmt)
	reparsed := mustParseSelect(t, restored)
	if reparsed.Fields == nil || len(reparsed.Fields.Items) != 1 || reparsed.Where == nil || reparsed.OrderBy == nil || reparsed.Limit == nil {
		t.Fatalf("common SELECT semantics changed after Restore: %q", restored)
	}
}
