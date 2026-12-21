package parser_test

import (
	"errors"
	"reflect"
	"strings"
	"testing"
	"unicode/utf8"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
	_ "github.com/mia0x75/pgparser/driver"
	"github.com/mia0x75/pgparser/format"
	pgparser "github.com/mia0x75/pgparser/parser"
)

func TestRelationSourceInto(t *testing.T) {
	for _, tc := range []struct {
		name, prefix string
		persistence  byte
	}{
		{name: "temporary", prefix: "TEMPORARY TABLE ", persistence: 't'},
		{name: "temp", prefix: "TEMP ", persistence: 't'},
		{name: "local temporary", prefix: "LOCAL TEMPORARY ", persistence: 't'},
		{name: "local temp", prefix: "LOCAL TEMP TABLE ", persistence: 't'},
		{name: "global temporary", prefix: "GLOBAL TEMPORARY ", persistence: 't'},
		{name: "global temp", prefix: "GLOBAL TEMP TABLE ", persistence: 't'},
		{name: "unlogged", prefix: "UNLOGGED TABLE ", persistence: 'u'},
		{name: "table", prefix: "TABLE ", persistence: 'p'},
		{name: "plain", persistence: 'p'},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const name = `"猫" . /*é*/ "S""é" . MiXeD`
			sql := "/*é*/ SELECT $1 INTO " + tc.prefix + name
			p := pgparser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			stmt := node.(*ast.SelectStmt)
			into := stmt.IntoTable
			if into == nil || into.Rel == nil || into.OnCommit != ast.ONCOMMIT_NOOP || into.Rel.Relpersistence != tc.persistence {
				t.Fatalf("INTO shape=%#v", into)
			}
			if names := nameStringsForTest(into.Rel.Name); !reflect.DeepEqual(names, []string{"猫", `S"é`, "mixed"}) {
				t.Fatalf("INTO names=%q", names)
			}
			if raw, err := into.Span().Slice(sql); err != nil || raw != "INTO "+tc.prefix+name {
				t.Fatalf("INTO clause span=%q error=%v", raw, err)
			}
			checkWrittenRelation(t, sql, into.Rel, name, []string{`"猫"`, `"S""é"`, "MiXeD"}, strings.Index(sql, name))
			checkRelationSourceReuse(t, p, sql, node)
		})
	}
}

func TestRelationSourceLocking(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		names     [][]string
		rawNames  []string
		rawParts  [][]string
	}{
		{name: "single", sql: "SELECT $1 FOR UPDATE OF MiXeD", names: [][]string{{"mixed"}}, rawNames: []string{"MiXeD"}, rawParts: [][]string{{"MiXeD"}}},
		{name: "schema", sql: `SELECT $1 FOR SHARE OF "S""é" . MiXeD NOWAIT`, names: [][]string{{`S"é`, "mixed"}}, rawNames: []string{`"S""é" . MiXeD`}, rawParts: [][]string{{`"S""é"`, "MiXeD"}}},
		{name: "catalog", sql: `SELECT $1 FOR KEY SHARE OF "猫" . /*é*/ "S""é" . MiXeD SKIP LOCKED`, names: [][]string{{"猫", `S"é`, "mixed"}}, rawNames: []string{`"猫" . /*é*/ "S""é" . MiXeD`}, rawParts: [][]string{{`"猫"`, `"S""é"`, "MiXeD"}}},
		{name: "repeated", sql: `SELECT $1 FOR UPDATE OF "名",/*é*/"名"`, names: [][]string{{"名"}, {"名"}}, rawNames: []string{`"名"`, `"名"`}, rawParts: [][]string{{`"名"`}, {`"名"`}}},
		{name: "split", sql: "(SELECT $1 FOR UPDATE OF a) FOR SHARE OF b", names: [][]string{{"a"}, {"b"}}, rawNames: []string{"a", "b"}, rawParts: [][]string{{"a"}, {"b"}}},
		{name: "setop", sql: "(SELECT $1 UNION SELECT $2 FOR UPDATE OF a) FOR SHARE OF b", names: [][]string{{"a"}, {"b"}}, rawNames: []string{"a", "b"}, rawParts: [][]string{{"a"}, {"b"}}},
		{name: "nested", sql: "WITH q AS (SELECT $1 FOR UPDATE OF a) SELECT $2 FOR SHARE OF b", names: [][]string{{"b"}, {"a"}}, rawNames: []string{"b", "a"}, rawParts: [][]string{{"b"}, {"a"}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.sql
			p := pgparser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			relations := []*ast.RangeVar{}
			compatibility := []*ast.TableName{}
			if _, ok := node.Accept(pgRewriteVisitor{rewrite: func(n ast.Node) ast.Node {
				switch n := n.(type) {
				case *ast.RangeVar:
					relations = append(relations, n)
				case *ast.SelectStmt:
					compatibility = append(compatibility, n.LockedTables...)
				case *ast.LockingClause:
					if tc.name == "repeated" {
						raw, err := n.LockedRels.Span().Slice(sql)
						if err != nil || raw != `"名",/*é*/"名"` {
							t.Errorf("relation-source list raw=%q error=%v", raw, err)
						}
					}
				}
				return n
			}}); !ok || len(relations) != len(tc.names) {
				t.Fatalf("RangeVar traversal=%v count=%d want=%d", ok, len(relations), len(tc.names))
			}
			positions := map[string]int{}
			for i, relation := range relations {
				parts := []string{}
				for _, part := range []string{relation.Catalogname, relation.Schemaname, relation.Relname} {
					if part != "" {
						parts = append(parts, part)
					}
				}
				if !reflect.DeepEqual(parts, tc.names[i]) || !relation.Inh || relation.Relpersistence != 'p' || relation.Location != 0 || relation.Alias != nil {
					t.Fatalf("RangeVar[%d]=%#v names=%q want=%q", i, relation, parts, tc.names[i])
				}
				if i > 0 && relation == relations[i-1] {
					t.Fatal("repeated names share a RangeVar")
				}
				raw := tc.rawNames[i]
				start := positions[raw] + strings.Index(sql[positions[raw]:], raw)
				wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
				positions[raw] = start + len(raw)
				if relation.Span() != wantSpan {
					t.Errorf("relation-source RangeVar[%d]=%v want=%v", i, relation.Span(), wantSpan)
				}
				replacement := *relation
				got, ok := relation.Accept(pgRewriteVisitor{rewrite: func(n ast.Node) ast.Node {
					if n == relation {
						return &replacement
					}
					return n
				}})
				if !ok || got != &replacement || replacement.Alias != relation.Alias {
					t.Fatal("RangeVar replacement changed native ownership")
				}
			}
			wantCompatibility := tc.names
			if tc.name == "setop" {
				wantCompatibility = nil
			}
			if len(compatibility) != len(wantCompatibility) {
				t.Fatalf("LockedTables=%d want=%d", len(compatibility), len(wantCompatibility))
			}
			positions = map[string]int{}
			for i, table := range compatibility {
				want := wantCompatibility[i]
				if len(want) == 3 {
					want = want[1:]
				}
				if got := nameStringsForTest(table.Name); !reflect.DeepEqual(got, want) {
					t.Fatalf("compatibility[%d]=%q want=%q", i, got, want)
				}
				if i > 0 && table == compatibility[i-1] {
					t.Fatal("compatibility names share a TableName")
				}
				raw, parts := tc.rawNames[i], tc.rawParts[i]
				if len(parts) == 3 {
					offset := strings.Index(raw, parts[1])
					if offset < 0 {
						t.Fatal("fixture lacks schema source")
					}
					raw, parts = raw[offset:], parts[1:]
				}
				start := positions[raw] + strings.Index(sql[positions[raw]:], raw)
				positions[raw] = start + len(raw)
				checkWrittenRelation(t, sql, table, raw, parts, start)
			}
			checkRelationSourceReuse(t, p, sql, node)
		})
	}
}

func TestRelationSourceMultipleStatements(t *testing.T) {
	const sql = `/*é*/ SELECT $1 INTO "名"; SELECT $1 FOR UPDATE OF "名"`
	p := pgparser.New()
	nodes, err := p.Parse(sql)
	if err != nil || len(nodes) != 2 {
		t.Fatalf("multiple source statements=%d error=%v", len(nodes), err)
	}
	into := nodes[0].(*ast.SelectStmt).IntoTable.Rel
	locked := nodes[1].(*ast.SelectStmt).LockedTables[0]
	if into == locked || !reflect.DeepEqual(nameStringsForTest(into.Name), []string{"名"}) || !reflect.DeepEqual(nameStringsForTest(locked.Name), []string{"名"}) {
		t.Fatal("multiple statement name ownership changed")
	}
	checkWrittenRelation(t, sql, into, `"名"`, []string{`"名"`}, strings.Index(sql, `"名"`))
	checkWrittenRelation(t, sql, locked, `"名"`, []string{`"名"`}, strings.LastIndex(sql, `"名"`))
	for _, node := range nodes {
		var out strings.Builder
		if err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		t.Logf("relation-contract multiple %q", out.String())
	}
}

func TestRelationSourceConcurrent(t *testing.T) {
	p := pgparser.New()
	for _, name := range []string{"甲", "乙"} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			sql := `/*é*/ SELECT $1 FOR UPDATE OF "` + name + `"`
			for range 8 {
				node, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				table := node.(*ast.SelectStmt).LockedTables[0]
				if !reflect.DeepEqual(nameStringsForTest(table.Name), []string{name}) {
					t.Fatal("concurrent parse changed native names")
				}
				raw := `"` + name + `"`
				checkWrittenRelation(t, sql, table, raw, []string{raw}, strings.Index(sql, raw))
			}
		})
	}
}

func checkWrittenRelation(t *testing.T, sql string, table *ast.TableName, raw string, parts []string, start int) {
	t.Helper()
	span := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	if actual, err := span.Slice(sql); err != nil || actual != raw {
		t.Fatalf("bad relation source fixture %q error=%v", actual, err)
	}
	if table.Span() != span {
		t.Errorf("relation-source TableName=%v want=%v", table.Span(), span)
	}
	if table.Name.Span != span {
		t.Errorf("relation-source name=%v want=%v", table.Name.Span, span)
	}
	if len(table.Name.Parts) != len(parts) {
		t.Fatalf("relation part count=%d want=%d", len(table.Name.Parts), len(parts))
	}
	for i, part := range parts {
		offset := start + strings.Index(sql[start:], part)
		wantSpan := loc.Span{Start: loc.ByteOffset(offset), End: loc.ByteOffset(offset + len(part))}
		quote := lex.QuoteUnquoted
		if part[0] == '"' {
			quote = lex.QuoteDouble
		}
		got := table.Name.Parts[i]
		if got.Span != wantSpan || got.Raw != part || got.Quote != quote {
			t.Errorf("relation-source part[%d]=%#v wantRaw=%q span=%v quote=%v", i, got, part, wantSpan, quote)
		}
		start = offset + len(part)
	}
}

func nameStringsForTest(name ast.QualifiedName) []string {
	parts := make([]string, len(name.Parts))
	for i, part := range name.Parts {
		parts[i] = part.Name
	}
	return parts
}

func checkRelationSourceReuse(t *testing.T, p *pgparser.Parser, sql string, node ast.StmtNode) {
	t.Helper()
	var before strings.Builder
	restoreErr := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
	if restoreErr != nil && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
		t.Fatal(restoreErr)
	}
	t.Logf("relation-contract restore %q error=%v", before.String(), restoreErr)
	if _, err := p.ParseOneStmt(sql + " !"); err == nil {
		t.Fatal("accepted invalid relation suffix")
	} else {
		t.Logf("relation-contract error=%q", err.Error())
	}
	fresh, err := p.ParseOneStmt("SELECT $1")
	if err != nil || fresh.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
		t.Fatal("relation parser reuse failed")
	}
	var after strings.Builder
	afterErr := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
	if before.String() != after.String() || (restoreErr != nil) != (afterErr != nil) {
		t.Fatal("parser reuse changed retained relations")
	}
}

func TestGroupSourceContract(t *testing.T) {
	for _, tc := range []struct {
		name, sql                  string
		groups, groupItems         []string
		partitions, partitionItems []string
		onItems                    []string
		distinctGroup              bool
	}{
		{name: "ordinary", sql: "SELECT a,b FROM t GROUP BY a,b", groups: []string{"GROUP BY a,b"}, groupItems: []string{"a", "b"}},
		{name: "distinct repeated names", sql: `SELECT "列" FROM t GROUP BY DISTINCT "列",/*é*/"列"`, groups: []string{`GROUP BY DISTINCT "列",/*é*/"列"`}, groupItems: []string{`"列"`, `"列"`}, distinctGroup: true},
		{name: "all", sql: "SELECT a FROM t GROUP BY ALL a", groups: []string{"GROUP BY ALL a"}, groupItems: []string{"a"}},
		{name: "empty set", sql: "SELECT 1 GROUP BY ()", groups: []string{"GROUP BY ()"}, groupItems: []string{"()"}},
		{name: "grouping sets", sql: "SELECT a FROM t GROUP BY GROUPING SETS ((a),()), ROLLUP(b,c)", groups: []string{"GROUP BY GROUPING SETS ((a),()), ROLLUP(b,c)"}, groupItems: []string{"GROUPING SETS ((a),())", "ROLLUP(b,c)"}},
		{name: "distinct on", sql: "SELECT DISTINCT ON ((a),b+1) a FROM t GROUP BY a,b", groups: []string{"GROUP BY a,b"}, groupItems: []string{"a", "b"}, onItems: []string{"(a)", "b+1"}},
		{name: "inline window", sql: `SELECT sum(x) OVER (PARTITION BY "列",/*é*/"列" ORDER BY x ROWS UNBOUNDED PRECEDING) FROM t`, partitions: []string{`PARTITION BY "列",/*é*/"列"`}, partitionItems: []string{`"列"`, `"列"`}},
		{name: "named window", sql: "SELECT sum(x) OVER w FROM t WINDOW w AS (PARTITION BY a,b ORDER BY c)", partitions: []string{"PARTITION BY a,b"}, partitionItems: []string{"a", "b"}},
		{name: "window reference", sql: "SELECT sum(x) OVER (base PARTITION BY a,b ORDER BY c) FROM t WINDOW base AS ()", partitions: []string{"PARTITION BY a,b"}, partitionItems: []string{"a", "b"}},
		{name: "combined parameters", sql: `SELECT DISTINCT ON ($1,"列") sum(x) OVER (PARTITION BY $2,"列") FROM t GROUP BY DISTINCT $3,"列"`, groups: []string{`GROUP BY DISTINCT $3,"列"`}, groupItems: []string{"$3", `"列"`}, partitions: []string{`PARTITION BY $2,"列"`}, partitionItems: []string{"$2", `"列"`}, onItems: []string{"$1", `"列"`}, distinctGroup: true},
		{name: "absent clauses", sql: "SELECT DISTINCT x FROM t"},
		{name: "empty window", sql: "SELECT row_number() OVER () FROM t"},
		{name: "reference only", sql: "SELECT sum(x) OVER w FROM t WINDOW w AS ()"},
		{name: "nested groups", sql: "SELECT (SELECT 1 GROUP BY b) FROM t GROUP BY a", groups: []string{"GROUP BY b", "GROUP BY a"}, groupItems: []string{"b", "a"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.sql
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			groups := []*ast.GroupByClause{}
			partitions := []*ast.PartitionByClause{}
			onItems := []*ast.GroupItem{}
			var params []int
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				switch n := node.(type) {
				case *ast.SelectStmt:
					onItems = append(onItems, n.DistinctOn...)
					if len(n.DistinctOn) > 0 && !n.Distinct {
						t.Fatal("DISTINCT ON lost distinct flag")
					}
				case *ast.GroupByClause:
					groups = append(groups, n)
					if n.Distinct != tc.distinctGroup || n.WithRollup || n.WithCube || n.HasCheckOption {
						t.Fatalf("group flags=%#v", n)
					}
				case *ast.PartitionByClause:
					partitions = append(partitions, n)
				case *ast.ParamMarkerExpr:
					params = append(params, n.Index)
				}
				return node
			}}); !ok {
				t.Fatal("group traversal failed")
			}
			if len(groups) != len(tc.groups) || len(partitions) != len(tc.partitions) || len(onItems) != len(tc.onItems) {
				t.Fatalf("groups/partitions/on=%d/%d/%d want=%d/%d/%d", len(groups), len(partitions), len(onItems), len(tc.groups), len(tc.partitions), len(tc.onItems))
			}
			if tc.name == "combined parameters" && !reflect.DeepEqual(params, []int{0, 1, 2}) {
				t.Fatalf("parameter order=%v", params)
			}
			checkSource := func(node ast.Node, raw string, from int) int {
				t.Helper()
				start := strings.Index(sql[from:], raw)
				if start < 0 {
					t.Fatalf("fixture lacks %q after%d", raw, from)
				}
				start += from
				if actual, err := node.Span().Slice(sql); err != nil || actual != raw || int(node.Span().Start) != start {
					t.Errorf("group-source span %T=%v raw=%q want=%q at%d error=%v", node, node.Span(), actual, raw, start, err)
				}
				return start + len(raw)
			}
			wrappers := []ast.Node{}
			expressions := []ast.ExprNode{}
			for i, group := range groups {
				from := strings.Index(sql, tc.groups[i])
				checkSource(group, tc.groups[i], from)
				for _, core := range group.Items {
					item := core.(*ast.GroupItem)
					raw := tc.groupItems[len(wrappers)]
					from = checkSource(item, raw, from)
					if item.Expr != nil {
						checkSource(item.Expr, raw, from-len(raw))
					} else if item.GroupingSet == nil {
						t.Fatal("empty group item")
					}
					wrappers = append(wrappers, item)
					expressions = append(expressions, item.Expr)
				}
			}
			if len(wrappers) != len(tc.groupItems) {
				t.Fatalf("group items=%d want=%d", len(wrappers), len(tc.groupItems))
			}
			partitionCount := 0
			for i, partition := range partitions {
				from := strings.Index(sql, tc.partitions[i])
				checkSource(partition, tc.partitions[i], from)
				for _, core := range partition.Items {
					item := core.(*ast.PartitionItem)
					raw := tc.partitionItems[partitionCount]
					from = checkSource(item.Expr, raw, from)
					checkSource(item, raw, from-len(raw))
					partitionCount++
					wrappers = append(wrappers, item)
					expressions = append(expressions, item.Expr)
				}
			}
			if partitionCount != len(tc.partitionItems) {
				t.Fatalf("partition items=%d want=%d", partitionCount, len(tc.partitionItems))
			}
			from := strings.Index(sql, "ON (") + len("ON (")
			for i, item := range onItems {
				from = checkSource(item.Expr, tc.onItems[i], from)
				checkSource(item, tc.onItems[i], from-len(tc.onItems[i]))
				wrappers = append(wrappers, item)
				expressions = append(expressions, item.Expr)
			}
			for i, wrapper := range wrappers {
				var replacement ast.Node
				switch item := wrapper.(type) {
				case *ast.GroupItem:
					copy := *item
					replacement = &copy
				case *ast.PartitionItem:
					copy := *item
					replacement = &copy
				}
				got, ok := wrapper.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == wrapper {
						return replacement
					}
					return node
				}})
				if !ok || got != replacement {
					t.Fatal("group wrapper replacement failed")
				}
				switch item := replacement.(type) {
				case *ast.GroupItem:
					if item.Expr != expressions[i] {
						t.Fatal("group replacement changed expression identity")
					}
				case *ast.PartitionItem:
					if item.Expr != expressions[i] {
						t.Fatal("partition replacement changed expression identity")
					}
				}
			}
			var before strings.Builder
			restoreErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
			if restoreErr != nil && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
				t.Fatal(restoreErr)
			}
			t.Logf("group-contract restore %q error=%v", before.String(), restoreErr)
			if _, err := p.ParseOneStmt(tc.sql + " !"); err == nil {
				t.Fatal("accepted invalid group suffix")
			} else {
				t.Logf("group-contract error=%q", err.Error())
			}
			reused, err := p.ParseOneStmt("SELECT $1")
			if err != nil || reused.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("group parser reuse did not reset parameters")
			}
			var after strings.Builder
			afterErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
			if before.String() != after.String() || (restoreErr != nil) != (afterErr != nil) {
				t.Fatal("reuse changed retained grouping")
			}
		})
	}
}

func TestSourceListContract(t *testing.T) {
	for _, tc := range []struct {
		name, sql, kind, raw string
		items                []string
	}{
		{name: "locking", sql: "SELECT $1 FOR UPDATE FOR SHARE", kind: "locking", raw: "FOR UPDATE FOR SHARE", items: []string{"FOR UPDATE", "FOR SHARE"}},
		{name: "split locking", sql: "(SELECT $1 FOR UPDATE) FOR SHARE", kind: "locking", raw: "FOR UPDATE) FOR SHARE", items: []string{"FOR UPDATE", "FOR SHARE"}},
		{name: "split set locking", sql: "(SELECT $1 UNION SELECT $2 FOR UPDATE) FOR SHARE", kind: "locking", raw: "FOR UPDATE) FOR SHARE", items: []string{"FOR UPDATE", "FOR SHARE"}},
		{name: "locking comments", sql: "SELECT $1 FOR UPDATE /*中*/ FOR SHARE NOWAIT", kind: "locking", raw: "FOR UPDATE /*中*/ FOR SHARE NOWAIT", items: []string{"FOR UPDATE", "FOR SHARE NOWAIT"}},
		{name: "aggregate ordering", sql: "SELECT JSON_ARRAYAGG(x ORDER BY a, b)", kind: "order", raw: "a, b", items: []string{"a", "b"}},
		{name: "lock relations", sql: "LOCK TABLE ONLY a, a IN ACCESS SHARE MODE", kind: "relations", raw: "ONLY a, a", items: []string{"ONLY a", "a"}},
		{name: "import relations", sql: "IMPORT FOREIGN SCHEMA r LIMIT TO (a, b) FROM SERVER s INTO l", kind: "import", raw: "a, b", items: []string{"a", "b"}},
		{name: "search columns", sql: "WITH RECURSIVE q(a,b) AS (SELECT 1,2) SEARCH DEPTH FIRST BY a,b SET seq SELECT * FROM q", kind: "search", raw: "a,b", items: []string{"a", "b"}},
		{name: "cycle columns", sql: "WITH RECURSIVE q(a,b) AS (SELECT 1,2) CYCLE a,b SET mark USING path SELECT * FROM q", kind: "cycle", raw: "a,b", items: []string{"a", "b"}},
		{name: "quoted repeated columns", sql: `WITH RECURSIVE q(a) AS (SELECT 1) SEARCH BREADTH FIRST BY "列",/*é*/"列" SET seq SELECT * FROM q`, kind: "search", raw: `"列",/*é*/"列"`, items: []string{`"列"`, `"列"`}},
		{name: "singleton", sql: "SELECT $1 FOR UPDATE", kind: "locking", raw: "FOR UPDATE", items: []string{"FOR UPDATE"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.sql
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			lists := []*ast.List{}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				var list *ast.List
				switch n := node.(type) {
				case *ast.SelectStmt:
					if tc.kind == "locking" {
						list = n.Locking
					}
				case *ast.SetOprStmt:
					if tc.kind == "locking" {
						list = n.Locking
					}
				case *ast.JsonAggConstructor:
					if n.Span().Valid() {
						t.Fatal("synthetic aggregate constructor acquired source")
					}
					list = n.Agg_order
				case *ast.LockStmt:
					list = n.Relations
				case *ast.ImportForeignSchemaStmt:
					list = n.TableList
				case *ast.CTESearchClause:
					list = n.SearchColList
				case *ast.CTECycleClause:
					list = n.CycleColList
					if n.CycleMarkValue.Span().Valid() || n.CycleMarkDefault.Span().Valid() {
						t.Fatal("implicit cycle defaults acquired source")
					}
				}
				if list != nil {
					lists = append(lists, list)
				}
				return node
			}}); !ok || len(lists) != 1 {
				t.Fatalf("list traversal ok=%v lists=%d", ok, len(lists))
			}
			list := lists[0]
			if len(list.Items) != len(tc.items) {
				t.Fatalf("list items=%d want=%d", len(list.Items), len(tc.items))
			}
			searchFrom := strings.LastIndex(sql, tc.raw)
			if searchFrom < 0 {
				t.Fatal("fixture lacks list source")
			}
			if raw, err := list.Span().Slice(sql); err != nil || raw != tc.raw || int(list.Span().Start) != searchFrom {
				t.Errorf("source list hull span=%v raw=%q want=%q at%d error=%v", list.Span(), raw, tc.raw, searchFrom, err)
			}
			for i, item := range list.Items {
				start := strings.Index(sql[searchFrom:], tc.items[i]) + searchFrom
				if raw, err := item.Span().Slice(sql); err != nil || raw != tc.items[i] || int(item.Span().Start) != start {
					t.Fatalf("item[%d] span=%v raw=%q want=%q at%d error=%v", i, item.Span(), raw, tc.items[i], start, err)
				}
				searchFrom = start + len(tc.items[i])
				if i > 0 && item == list.Items[i-1] {
					t.Fatal("distinct list members share a node")
				}
			}
			children := append([]ast.Node(nil), list.Items...)
			replacement := *list
			got, ok := list.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == list {
					return &replacement
				}
				return node
			}})
			if !ok || got != &replacement {
				t.Fatal("list Visitor replacement failed")
			}
			for i := range children {
				if children[i] != replacement.Items[i] || children[i] != list.Items[i] {
					t.Fatal("list Visitor changed child identity")
				}
			}
			var before strings.Builder
			restoreErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
			if restoreErr != nil && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
				t.Fatal(restoreErr)
			}
			t.Logf("list-contract restore %q error=%v", before.String(), restoreErr)
			if _, err := p.ParseOneStmt(tc.sql + " !"); err == nil {
				t.Fatal("accepted invalid suffix")
			} else {
				t.Logf("list-contract error=%q", err.Error())
			}
			reused, err := p.ParseOneStmt("SELECT $1")
			if err != nil || reused.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatal("parser reuse did not reset parameters")
			}
			var after strings.Builder
			afterErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
			if (restoreErr != nil) != (afterErr != nil) || before.String() != after.String() {
				t.Fatal("parser reuse changed retained list")
			}
		})
	}
}

func TestSourceListLong(t *testing.T) {
	const count = 2048
	columns := strings.Repeat("a,", count-1) + "a"
	sql := "/*é*/ WITH RECURSIVE q(a) AS (SELECT 1) SEARCH DEPTH FIRST BY " + columns + " SET seq SELECT * FROM q"
	stmt := mustParseOne(t, sql).(*ast.SelectStmt)
	cte := stmt.With.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
	list := cte.Search.SearchColList
	if len(list.Items) != count {
		t.Fatalf("long list=%d want=%d", len(list.Items), count)
	}
	start := strings.Index(sql, columns)
	if raw, err := list.Span().Slice(sql); err != nil || raw != columns || int(list.Span().Start) != start {
		t.Errorf("source list hull long span=%v bytes=%d want=%d error=%v", list.Span(), len(raw), len(columns), err)
	}
	for i, item := range list.Items {
		if raw, err := item.Span().Slice(sql); err != nil || raw != "a" || int(item.Span().Start) != start+2*i {
			t.Fatalf("long list item[%d]=%q span=%v error=%v", i, raw, item.Span(), err)
		}
	}
}

func TestSourceListMaterialization(t *testing.T) {
	for _, tc := range []struct {
		name, sql, nodeType string
		count               int
	}{
		{name: "xml columns", sql: `SELECT * FROM XMLTABLE('/r' PASSING '<r/>' COLUMNS x int, y text) AS t`, nodeType: "*ast.XMLTableColumn", count: 2},
		{name: "xml options", sql: `SELECT * FROM XMLTABLE('/r' PASSING '<r/>' COLUMNS x int PATH '@x' DEFAULT 1 NOT NULL) AS t`, nodeType: "*ast.XMLTableColumn", count: 1},
		{name: "xml namespaces", sql: `SELECT * FROM XMLTABLE(XMLNAMESPACES('a' AS a, 'b' AS b), '/r' PASSING '<r/>' COLUMNS x int) AS t`, nodeType: "*ast.XMLTableNamespace", count: 2},
		{name: "json columns", sql: `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS(x int PATH '$.x', y int PATH '$.y')) AS t`, nodeType: "*ast.JSONTableColumn", count: 2},
		{name: "rows from", sql: "SELECT * FROM ROWS FROM(f(), g()) AS t", nodeType: "*ast.TableFunction", count: 2},
		{name: "grouping", sql: "SELECT a,b FROM t GROUP BY a,b", nodeType: "*ast.GroupItem", count: 2},
		{name: "ordering", sql: "SELECT a,b FROM t ORDER BY a,b", nodeType: "*ast.OrderItem", count: 2},
		{name: "windows", sql: "SELECT 1 WINDOW w AS (), z AS ()", nodeType: "*ast.WindowSpec", count: 2},
		{name: "truncate relations", sql: "TRUNCATE a,b", nodeType: "*ast.TableName", count: 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			if truncate, ok := stmt.(*ast.TruncateTableStmt); ok {
				if len(truncate.Tables) != 2 || truncate.Table != truncate.Tables[0] || truncate.Tables[0] == truncate.Tables[1] {
					t.Fatal("TRUNCATE table slice identity changed")
				}
				for i, table := range truncate.Tables {
					if raw, err := table.Span().Slice(tc.sql); err != nil || raw != []string{"a", "b"}[i] {
						t.Fatalf("TRUNCATE member[%d]=%q error=%v", i, raw, err)
					}
				}
			}
			nodes := []ast.Node{}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if reflect.TypeOf(node).String() == tc.nodeType {
					nodes = append(nodes, node)
				}
				return node
			}}); !ok || len(nodes) != tc.count {
				t.Fatalf("materialized %s count=%d want=%d traversal=%v", tc.nodeType, len(nodes), tc.count, ok)
			}
			if len(nodes) > 1 && nodes[0] == nodes[1] {
				t.Fatal("materialized members share a node")
			}
			var out strings.Builder
			err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
			if err != nil && !errors.Is(err, ast.ErrUnsupportedRestore) {
				t.Fatal(err)
			}
			t.Logf("list-contract materialized %q error=%v", out.String(), err)
		})
	}
}

func restoreString(t *testing.T, stmt ast.StmtNode) string {
	t.Helper()
	var out strings.Builder
	if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
		t.Fatalf("Restore error: %v", err)
	}
	reparsed := mustParseOne(t, out.String())
	if reflect.TypeOf(reparsed) != reflect.TypeOf(stmt) {
		t.Fatalf("restored statement changed type: %T to %T", stmt, reparsed)
	}
	var second strings.Builder
	if err := reparsed.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &second)); err != nil {
		t.Fatalf("second Restore error: %v", err)
	}
	if second.String() != out.String() {
		t.Fatalf("Restore is not stable: %q then %q", out.String(), second.String())
	}
	return out.String()
}

func TestValuesCollectionConstructionAndReuse(t *testing.T) {
	const valuesSQL = "VALUES (1, $2), (3, $1)"
	for _, tc := range []struct {
		name, sql string
		sets      int
	}{
		{"direct", valuesSQL, 1},
		{"CTE", "WITH q AS (" + valuesSQL + ") SELECT * FROM q", 1},
		{"subquery", "SELECT * FROM (" + valuesSQL + ") AS v(a,b)", 1},
		{"set operands", valuesSQL + " UNION ALL " + valuesSQL, 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			n, err := p.ParseOneStmt("/*é*/\n" + tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var sets []*ast.ValuesStmt
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if values, isValues := node.(*ast.ValuesStmt); isValues {
					sets = append(sets, values)
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || len(sets) != tc.sets {
				t.Fatalf("VALUES traversal ok=%v sets=%d, want %d", ok, len(sets), tc.sets)
			}
			var retained []pkast.RowNode
			for _, values := range sets {
				if len(values.Rows) != 2 {
					t.Fatalf("VALUES rows=%d", len(values.Rows))
				}
				for i, node := range values.Rows {
					row, ok := node.(*ast.RowExpr)
					if !ok || len(row.Items) != 2 || row.Items[0].(ast.ValueExpr).GetValue() != int64(1+2*i) || row.Items[1].(*ast.ParamMarkerExpr).Index != 1-i {
						t.Fatalf("row %d=%#v", i, node)
					}
					for _, old := range retained {
						if old == node || old.RowCore().Items[0] == row.Items[0] || old.RowCore().Items[1] == row.Items[1] {
							t.Fatal("VALUES occurrences share rows or expression children")
						}
					}
					retained = append(retained, node)
				}
			}
			before := restoreString(t, n)
			t.Logf("values-contract restore %q => %q", tc.sql, before)
			for _, bad := range []string{"VALUES (1), (", "VALUES (1),", "VALUES ()", "VALUES ROW(1)"} {
				stmt, parseErr := p.ParseOneStmt(bad)
				var syntaxErr *pgparser.ParseError
				if stmt != nil || !errors.As(parseErr, &syntaxErr) || len(pgparser.ParseDiagnostics(parseErr)) != 1 {
					t.Fatalf("%q diagnostic=%T/%v", bad, stmt, parseErr)
				}
				t.Logf("values-contract error %q => %v span=%v", bad, syntaxErr, syntaxErr.Span)
				fresh, reuseErr := p.ParseOneStmt("VALUES (9)")
				if reuseErr != nil || fresh == n || fresh.(*ast.ValuesStmt).Rows[0] == retained[0] {
					t.Fatalf("parser reuse=%T/%v", fresh, reuseErr)
				}
			}
			for j, values := range sets {
				for i, row := range values.Rows {
					if row != retained[j*2+i] {
						t.Fatal("parser reuse changed retained row ownership")
					}
				}
			}
			if after := restoreString(t, n); after != before {
				t.Fatalf("retained Restore=%q, want %q", after, before)
			}
		})
	}
	t.Run("long collection", func(t *testing.T) {
		const rows = 2048
		sql := "VALUES " + strings.Repeat("($1), ", rows-1) + "($1)"
		n := mustParseOne(t, sql).(*ast.ValuesStmt)
		if len(n.Rows) != rows || restoreString(t, n) != sql {
			t.Fatal("long VALUES changed row count or Restore")
		}
		for i, row := range n.Rows {
			if len(row.RowCore().Items) != 1 || row.RowCore().Items[0].(*ast.ParamMarkerExpr).Index != 0 || i > 0 && row == n.Rows[i-1] {
				t.Fatalf("long VALUES row %d=%#v", i, row)
			}
		}
	})
	t.Run("Visitor row writeback", func(t *testing.T) {
		n := mustParseOne(t, valuesSQL).(*ast.ValuesStmt)
		old := n.Rows[0]
		replacement := mustParseOne(t, "VALUES (9)").(*ast.ValuesStmt).Rows[0]
		if node, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || node != n || n.Rows[0] != replacement || old.RowCore().Items[0].(ast.ValueExpr).GetValue() != int64(1) || restoreString(t, n) != "VALUES (9), (3, $1)" {
			t.Fatal("VALUES Visitor lost native row replacement or changed retained row")
		}
	})
}

func TestValuesCollectionSourceSpans(t *testing.T) {
	const valuesSQL = "VALUES (1), (2)"
	const unicodeValues = `VALUES (/*é*/ "名", $2), ("名", $1)`
	for _, tc := range []struct {
		name, sql, values string
		rows              []string
		sets              int
	}{
		{"direct", "/*é*/\n" + valuesSQL, valuesSQL, []string{"(1)", "(2)"}, 1},
		{"CTE", "WITH q AS (" + valuesSQL + ") SELECT * FROM q", valuesSQL, []string{"(1)", "(2)"}, 1},
		{"subquery", "SELECT * FROM (" + valuesSQL + ") AS v", valuesSQL, []string{"(1)", "(2)"}, 1},
		{"set operands", valuesSQL + " UNION ALL " + valuesSQL, valuesSQL, []string{"(1)", "(2)"}, 2},
		{"quoted Unicode and comments", "/*é*/ SELECT * FROM (" + unicodeValues + ") AS v", unicodeValues, []string{`(/*é*/ "名", $2)`, `("名", $1)`}, 1},
		{"repeated tuples", "WITH q AS (VALUES ($1), ($1)) SELECT * FROM q", "VALUES ($1), ($1)", []string{"($1)", "($1)"}, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql)
			var sets []*ast.ValuesStmt
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if values, isValues := node.(*ast.ValuesStmt); isValues {
					sets = append(sets, values)
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || len(sets) != tc.sets {
				t.Fatalf("VALUES traversal ok=%v sets=%d", ok, len(sets))
			}
			cursor := 0
			for _, values := range sets {
				start := cursor + strings.Index(tc.sql[cursor:], tc.values)
				want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.values))}
				if values.Span() != want {
					t.Errorf("VALUES span=%v, want complete collection %v (%q)", values.Span(), want, tc.values)
				}
				if len(values.Rows) != len(tc.rows) {
					t.Fatalf("rows=%d, want %d", len(values.Rows), len(tc.rows))
				}
				cursor = start
				for i, raw := range tc.rows {
					row := values.Rows[i].(*ast.RowExpr)
					start = cursor + strings.Index(tc.sql[cursor:], raw)
					want = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
					if row.Span() != want {
						t.Errorf("row %d span=%v, want exact tuple %v (%q)", i, row.Span(), want, raw)
					}
					for _, expr := range row.Items {
						span := expr.Span()
						if !span.Valid() || span.Start < want.Start || span.End > want.End {
							t.Fatalf("row %d child %T span=%v outside %v", i, expr, span, want)
						}
					}
					cursor = start + len(raw)
				}
			}
		})
	}
	t.Run("long nested collection", func(t *testing.T) {
		const rows = 2048
		valuesSQL := "VALUES " + strings.Repeat("(1), ", rows-1) + "(1)"
		const prefix = "WITH q AS ("
		sql := prefix + valuesSQL + ") SELECT * FROM q"
		n := mustParseOne(t, sql)
		seen := 0
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			values, isValues := node.(*ast.ValuesStmt)
			if !isValues {
				return node, false
			}
			seen++
			want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(prefix) + len(valuesSQL))}
			if values.Span() != want || len(values.Rows) != rows {
				t.Errorf("long VALUES span=%v rows=%d, want %v/%d", values.Span(), len(values.Rows), want, rows)
			}
			for i, row := range values.Rows {
				start := len(prefix) + len("VALUES ") + 5*i
				want = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + 3)}
				if row.Span() != want {
					t.Fatalf("long VALUES row %d span=%v, want %v", i, row.Span(), want)
				}
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
			t.Fatalf("long VALUES traversal ok=%v sets=%d", ok, seen)
		}
	})
}

func TestQueryLimitOwnerConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		ties      bool
	}{
		{"SELECT", "SELECT 1 LIMIT 3 OFFSET 2", false},
		{"CTE", "WITH q AS (SELECT 1 LIMIT 3 OFFSET 2) SELECT * FROM q", false},
		{"subquery", "SELECT * FROM (SELECT 1 LIMIT 3 OFFSET 2) AS q", false},
		{"set", "SELECT 1 UNION SELECT 2 LIMIT 3 OFFSET 2", false},
		{"VALUES", "VALUES (1), (2) LIMIT 3 OFFSET 2", false},
		{"TABLE", "TABLE t LIMIT 3 OFFSET 2", false},
		{"split SELECT", "(SELECT 1 LIMIT 3) OFFSET 2", false},
		{"split set", "(SELECT 1 UNION SELECT 2 LIMIT 3) OFFSET 2", false},
		{"split VALUES", "(VALUES (1), (2) LIMIT 3) OFFSET 2", false},
		{"split TABLE", "(TABLE t OFFSET 2) LIMIT 3", false},
		{"Unicode comments", "/*é*/ SELECT 1 LIMIT /*界*/ 3 OFFSET 2", false},
		{"FETCH ties", "SELECT 1 ORDER BY 1 OFFSET 2 ROWS FETCH FIRST 3 ROWS WITH TIES", true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var limit *ast.Limit
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if child, isLimit := node.(*ast.Limit); isLimit {
					seen++
					limit = child
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 || limit == nil || limit.Count.(ast.ValueExpr).GetValue() != int64(3) || limit.Offset.(ast.ValueExpr).GetValue() != int64(2) || limit.WithTies != tc.ties {
				t.Fatalf("query Limit ok=%v seen=%d value=%#v", ok, seen, limit)
			}
			count, offset := limit.Count, limit.Offset
			before := restoreString(t, n)
			t.Logf("limit-contract restore %q => %q", tc.sql, before)
			for _, bad := range []string{"SELECT 1 LIMIT", "SELECT 1 OFFSET", "SELECT 1 FETCH FIRST ROWS WITH"} {
				stmt, parseErr := p.ParseOneStmt(bad)
				var syntaxErr *pgparser.ParseError
				if stmt != nil || !errors.As(parseErr, &syntaxErr) || len(pgparser.ParseDiagnostics(parseErr)) != 1 {
					t.Fatalf("%q diagnostic=%T/%v", bad, stmt, parseErr)
				}
				t.Logf("limit-contract error %q => %v span=%v", bad, syntaxErr, syntaxErr.Span)
				fresh, reuseErr := p.ParseOneStmt("SELECT $1")
				if reuseErr != nil || fresh.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || fresh.(*ast.SelectStmt).Limit != nil {
					t.Fatalf("parameter reuse=%T/%v", fresh, reuseErr)
				}
			}
			if limit.Count != count || limit.Offset != offset || limit.WithTies != tc.ties || restoreString(t, n) != before {
				t.Fatal("parser reuse changed retained Limit or Restore")
			}
		})
	}
	t.Run("Visitor count writeback", func(t *testing.T) {
		n := mustParseOne(t, "SELECT 1 LIMIT 3 OFFSET 2").(*ast.SelectStmt)
		limit := n.Limit.(*ast.Limit)
		old := limit.Count
		replacement := ast.NewValueExpr(int64(9))
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Limit != limit || limit.Count != replacement || old.(ast.ValueExpr).GetValue() != int64(3) || replacement.Span() != loc.InvalidSpan() || restoreString(t, n) != "SELECT 1 LIMIT 9 OFFSET 2" {
			t.Fatal("Limit Visitor lost child writeback or changed retained count")
		}
	})
}

func TestQueryLimitSourceSpans(t *testing.T) {
	for _, tc := range []struct {
		name, sql, raw, count, offset string
		implicit                      bool
	}{
		{"count", "SELECT 1 LIMIT $2", "LIMIT $2", "$2", "", false},
		{"comma", "SELECT 1 LIMIT $2,$3", "LIMIT $2,$3", "$3", "$2", false},
		{"fetch count", "SELECT 1 FETCH FIRST $2 ROWS ONLY", "FETCH FIRST $2 ROWS ONLY", "$2", "", false},
		{"fetch ties", "SELECT 1 FETCH NEXT $2 ROWS WITH TIES", "FETCH NEXT $2 ROWS WITH TIES", "$2", "", false},
		{"implicit count", "SELECT 1 FETCH FIRST ROW ONLY", "FETCH FIRST ROW ONLY", "", "", true},
		{"implicit ties", "SELECT 1 FETCH NEXT ROW WITH TIES", "FETCH NEXT ROW WITH TIES", "", "", true},
		{"offset", "SELECT 1 OFFSET $2", "OFFSET $2", "", "$2", false},
		{"all absent", "SELECT 1 LIMIT ALL", "", "", "", false},
		{"all with offset", "SELECT 1 LIMIT ALL OFFSET $2", "LIMIT ALL OFFSET $2", "", "$2", false},
		{"offset before count", "SELECT 1 OFFSET $2 LIMIT $3", "OFFSET $2 LIMIT $3", "$3", "$2", false},
		{"count before offset", "SELECT 1 LIMIT $2 OFFSET $3", "LIMIT $2 OFFSET $3", "$2", "$3", false},
		{"offset rows and fetch", "SELECT 1 OFFSET 2 ROWS FETCH FIRST ROW ONLY", "OFFSET 2 ROWS FETCH FIRST ROW ONLY", "", "2", true},
		{"explicit NULL", "SELECT 1 FETCH FIRST NULL ROWS ONLY", "FETCH FIRST NULL ROWS ONLY", "NULL", "", false},
		{"split SELECT", "(SELECT 1 LIMIT 3) OFFSET 2", "LIMIT 3) OFFSET 2", "3", "2", false},
		{"split reversed", "(SELECT 1 OFFSET 2) LIMIT 3", "OFFSET 2) LIMIT 3", "3", "2", false},
		{"split ALL no-op", "(SELECT 1 OFFSET 2) LIMIT ALL", "OFFSET 2", "", "2", false},
		{"CTE", "WITH q AS (SELECT 1 LIMIT 3 OFFSET 2) SELECT * FROM q", "LIMIT 3 OFFSET 2", "3", "2", false},
		{"subquery", "SELECT * FROM (SELECT 1 LIMIT 3 OFFSET 2) AS q", "LIMIT 3 OFFSET 2", "3", "2", false},
		{"set tail", "SELECT 1 UNION SELECT 2 LIMIT 3 OFFSET 2", "LIMIT 3 OFFSET 2", "3", "2", false},
		{"VALUES tail", "VALUES (1), (2) LIMIT 3 OFFSET 2", "LIMIT 3 OFFSET 2", "3", "2", false},
		{"TABLE tail", "TABLE t LIMIT 3 OFFSET 2", "LIMIT 3 OFFSET 2", "3", "2", false},
		{"split set", "(SELECT 1 UNION SELECT 2 LIMIT 3) OFFSET 2", "LIMIT 3) OFFSET 2", "3", "2", false},
		{"split VALUES", "(VALUES (1), (2) LIMIT 3) OFFSET 2", "LIMIT 3) OFFSET 2", "3", "2", false},
		{"split TABLE", "(TABLE t OFFSET 2) LIMIT 3", "OFFSET 2) LIMIT 3", "3", "2", false},
		{"Unicode comments", "/*é*/ SELECT 1 LIMIT /*界*/ 3 /*间*/ OFFSET 2", "LIMIT /*界*/ 3 /*间*/ OFFSET 2", "3", "2", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, tc.sql)
			var limits []*ast.Limit
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if limit, isLimit := node.(*ast.Limit); isLimit {
					limits = append(limits, limit)
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("Limit traversal failed")
			}
			if tc.raw == "" {
				if len(limits) != 0 {
					t.Fatal("LIMIT ALL materialized a node")
				}
				return
			}
			if len(limits) != 1 {
				t.Fatalf("Limits=%d, want one combined node", len(limits))
			}
			limit := limits[0]
			start := strings.Index(tc.sql, tc.raw)
			want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.raw))}
			if limit.Span() != want {
				t.Errorf("Limit span=%v, want complete written clauses %v (%q)", limit.Span(), want, tc.raw)
			}
			if tc.implicit && (limit.Count == nil || limit.Count.Span() != loc.InvalidSpan() || limit.Count.(ast.ValueExpr).GetValue() != int64(1)) {
				t.Fatalf("implicit FETCH count=%#v", limit.Count)
			}
			for _, child := range []struct {
				name, raw string
				expr      ast.ExprNode
			}{{"count", tc.count, limit.Count}, {"offset", tc.offset, limit.Offset}} {
				if child.raw == "" {
					if child.name != "count" || !tc.implicit {
						if child.expr != nil {
							t.Fatalf("unexpected %s=%T", child.name, child.expr)
						}
					}
					continue
				}
				if child.expr == nil {
					t.Fatalf("missing %s", child.name)
				}
				if raw, err := child.expr.Span().Slice(tc.sql); err != nil || raw != child.raw {
					t.Fatalf("%s span=%q/%v, want %q", child.name, raw, err, child.raw)
				}
			}
		})
	}
}

func TestDecoratedQueryOwnerContract(t *testing.T) {
	for _, tc := range []struct {
		name, query, kind, child string
		order, limit, lock, with int
	}{
		{"order", "SELECT $2 ORDER BY $1", "SELECT", "", 1, 0, 0, 0},
		{"lock only", "SELECT $2 FOR UPDATE", "SELECT", "", 0, 0, 1, 0},
		{"lock before limit", "SELECT $2 ORDER BY $1 FOR SHARE LIMIT 3", "SELECT", "", 1, 1, 1, 0},
		{"limit before lock", "SELECT $2 ORDER BY $1 LIMIT 3 FOR SHARE", "SELECT", "", 1, 1, 1, 0},
		{"WITH", "WITH x AS (SELECT $1) SELECT $2", "SELECT", "", 0, 0, 0, 1},
		{"WITH order", "WITH x AS (SELECT $1) SELECT $2 ORDER BY $2", "SELECT", "", 1, 0, 0, 1},
		{"WITH lock before limit", "WITH x AS (SELECT $1) SELECT $2 ORDER BY $2 FOR SHARE LIMIT 3", "SELECT", "", 1, 1, 1, 1},
		{"WITH limit before lock", "WITH x AS (SELECT $1) SELECT $2 ORDER BY $2 LIMIT 3 FOR SHARE", "SELECT", "", 1, 1, 1, 1},
		{"set", "SELECT $2 UNION SELECT $1 ORDER BY 1 LIMIT 3", "set", "", 1, 1, 0, 0},
		{"VALUES", "VALUES ($2), ($1) ORDER BY 1 LIMIT 3", "tail", "VALUES ($2), ($1)", 1, 1, 0, 0},
		{"TABLE", "TABLE t ORDER BY 1 LIMIT 3", "tail", "TABLE t", 1, 1, 0, 0},
		{"grouped SELECT", "((SELECT $2)) ORDER BY $1 LIMIT 3", "SELECT", "", 1, 1, 0, 0},
		{"grouped set", "((SELECT $2 UNION SELECT $1)) ORDER BY 1 LIMIT 3", "tail", "SELECT $2 UNION SELECT $1", 1, 1, 0, 0},
		{"grouped VALUES", "((VALUES ($2), ($1))) ORDER BY 1 LIMIT 3", "tail", "VALUES ($2), ($1)", 1, 1, 0, 0},
		{"grouped TABLE", "((TABLE t)) ORDER BY 1 LIMIT 3", "tail", "TABLE t", 1, 1, 0, 0},
		{"UTF8 comments", "WITH x AS (SELECT $1) SELECT $2 /*界*/ ORDER BY $2 LIMIT /*间*/ 3", "SELECT", "", 1, 1, 0, 1},
	} {
		for _, context := range []string{"CTE", "subquery"} {
			t.Run(tc.name+"/"+context, func(t *testing.T) {
				sql := "/*é*/\nWITH q AS (" + tc.query + ") SELECT * FROM q"
				if context == "subquery" {
					sql = "/*é*/\nSELECT * FROM (" + tc.query + ") AS q"
				}
				n := mustParseOne(t, sql)
				var owner ast.QueryNode
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if owner == nil && node != n {
						switch query := node.(type) {
						case *ast.SelectStmt:
							owner = query
						case *ast.SetOprStmt:
							owner = query
						case *ast.QueryTailStmt:
							owner = query
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || owner == nil {
					t.Fatalf("owner traversal ok=%v owner=%T", ok, owner)
				}
				if context == "subquery" && !strings.HasPrefix(tc.query, "(") {
					if group, ok := owner.(*ast.QueryTailStmt); ok && group.Parenthesized {
						if raw, err := group.Span().Slice(sql); err != nil || raw != "("+tc.query+")" {
							t.Fatalf("derived grouping span=%q/%v", raw, err)
						}
						owner = group.Query
					}
				}
				kind := ""
				switch query := owner.(type) {
				case *ast.SelectStmt:
					kind = "SELECT"
					if len(query.Fields.Items) != 1 || query.Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 1 {
						t.Fatal("SELECT projection or parameter index changed")
					}
				case *ast.SetOprStmt:
					kind = "set"
					for i, operand := range []ast.QueryNode{query.Left, query.Right} {
						want := []string{"SELECT $2", "SELECT $1"}[i]
						if raw, err := operand.Span().Slice(sql); err != nil || raw != want {
							t.Fatalf("set operand %d span=%q/%v, want %q", i, raw, err, want)
						}
					}
				case *ast.QueryTailStmt:
					kind = "tail"
					child := query.Query
					if inner, ok := child.(*ast.QueryTailStmt); ok {
						child = inner.Query
					}
					if raw, err := child.Span().Slice(sql); err != nil || raw != tc.child {
						t.Fatalf("grouped/core child span=%q/%v, want %q", raw, err, tc.child)
					}
				}
				if kind != tc.kind {
					t.Fatalf("owner kind=%s (%T), want %s", kind, owner, tc.kind)
				}
				start := strings.Index(sql, tc.query)
				want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.query))}
				if owner.Span() != want {
					t.Errorf("decorated owner span=%v, want complete query %v (%q)", owner.Span(), want, tc.query)
				}
				var order, limit, lock, with int
				if _, ok := owner.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					switch child := node.(type) {
					case *ast.OrderByClause:
						order++
					case *ast.Limit:
						limit++
						if child.Count.(ast.ValueExpr).GetValue() != int64(3) || child.Offset != nil || child.WithTies {
							t.Fatal("Limit values/nilness changed")
						}
					case *ast.LockingClause:
						lock++
					case *ast.WithClause:
						with++
					case *ast.ParamMarkerExpr:
						raw, err := child.Span().Slice(sql)
						if err != nil || raw != []string{"$1", "$2"}[child.Index] {
							t.Fatalf("parameter %d span=%q/%v", child.Index, raw, err)
						}
					case *ast.RowExpr:
						raw, err := child.Span().Slice(sql)
						if err != nil || raw != "($1)" && raw != "($2)" {
							t.Fatalf("VALUES row span=%q/%v", raw, err)
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("owner descendants rejected Visitor")
				}
				if order != tc.order || limit != tc.limit || lock != tc.lock || with != tc.with {
					t.Fatalf("clauses order/limit/lock/with=%d/%d/%d/%d, want %d/%d/%d/%d", order, limit, lock, with, tc.order, tc.limit, tc.lock, tc.with)
				}
				t.Logf("owner-contract restore %q => %q", sql, restoreString(t, n))
			})
		}
	}
	t.Run("failure reuse", func(t *testing.T) {
		p := pgparser.New()
		const sql = "WITH q AS (SELECT $2 ORDER BY $1 LIMIT 3) SELECT * FROM q"
		n, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		owner := n.(*ast.SelectStmt).With.WithClauseCore().CTEs[0].CTECore().Query
		span, before := owner.Span(), restoreString(t, n)
		for _, bad := range []string{"WITH q AS (SELECT 1 ORDER BY)", "SELECT * FROM (SELECT 1 FOR)", "WITH q AS (SELECT 1 LIMIT) SELECT * FROM q"} {
			stmt, parseErr := p.ParseOneStmt(bad)
			var syntaxErr *pgparser.ParseError
			if stmt != nil || !errors.As(parseErr, &syntaxErr) || len(pgparser.ParseDiagnostics(parseErr)) != 1 {
				t.Fatalf("%q diagnostic=%T/%v", bad, stmt, parseErr)
			}
			t.Logf("owner-contract error %q => %v span=%v", bad, syntaxErr, syntaxErr.Span)
			fresh, reuseErr := p.ParseOneStmt("SELECT $1")
			if reuseErr != nil || fresh.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || fresh == n {
				t.Fatalf("parser reuse=%T/%v", fresh, reuseErr)
			}
		}
		if n.(*ast.SelectStmt).With.WithClauseCore().CTEs[0].CTECore().Query != owner || owner.Span() != span || restoreString(t, n) != before {
			t.Fatal("parser reuse changed retained owner or Restore")
		}
	})
	t.Run("Visitor owner writeback", func(t *testing.T) {
		n := mustParseSelect(t, "WITH q AS (SELECT $2 ORDER BY $1 LIMIT 3) SELECT * FROM q")
		cte := n.With.WithClauseCore().CTEs[0].CTECore()
		old := cte.Query
		replacement := mustParseSelect(t, "SELECT 9")
		if node, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || node != n || cte.Query != replacement || old.(*ast.SelectStmt).Limit == nil || restoreString(t, n) != `WITH "q" AS (SELECT 9) SELECT * FROM "q"` {
			t.Fatal("Visitor lost owner writeback or changed retained owner")
		}
	})
}

func TestIsReadOnlyRejectsWritesAndLocks(t *testing.T) {
	cases := []struct {
		sql  string
		want bool
	}{
		{"SELECT 1", true},
		{"EXPLAIN SELECT 1", true},
		{"EXPLAIN ANALYZE SELECT 1", true},
		{"EXPLAIN ANALYZE DELETE FROM t", false},
		{"EXPLAIN (ANALYZE) DELETE FROM t", false},
		{"EXPLAIN SELECT * FROM t FOR SHARE", false},
		{"DO $$ BEGIN DELETE FROM t; END $$", false},
		{"SELECT 1 INTO newtab", false},
		{"SELECT * FROM t FOR UPDATE", false},
		{"SELECT * FROM t FOR SHARE", false},
		{"SELECT * FROM t FOR NO KEY UPDATE", false},
		{"SELECT * FROM t FOR KEY SHARE", false},
		{"SELECT * FROM (SELECT * FROM t FOR SHARE) AS q", false},
		{"SELECT (SELECT 1 INTO newtab)", false},
		{"SELECT 1 UNION SELECT 2", true},
		{"SELECT 1 UNION SELECT 2 FOR KEY SHARE", false},
		{"WITH d AS (DELETE FROM t RETURNING *) SELECT 1 UNION SELECT 2", false},
		{"WITH q AS (SELECT * FROM t FOR KEY SHARE) SELECT * FROM q", false},
		{"WITH d AS (DELETE FROM t RETURNING *) SELECT * FROM d", false},
		{"WITH d AS (UPDATE t SET a = 1 RETURNING *) SELECT * FROM d", false},
		{"WITH d AS (INSERT INTO t VALUES (1) RETURNING *) SELECT * FROM d", false},
		{"WITH d AS (MERGE INTO t USING s ON t.id = s.id WHEN MATCHED THEN DELETE RETURNING *) SELECT * FROM d", false},
	}
	for _, tc := range cases {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			if got := ast.IsReadOnly(stmt); got != tc.want {
				t.Errorf("IsReadOnly(%q) = %v, want %v", tc.sql, got, tc.want)
			}
		})
	}
}

func TestParseRejectsNUL(t *testing.T) {
	for _, sql := range []string{
		"SELECT 1\x00; DROP TABLE t;",
		"SELECT '\x00'",
		"SELECT \"a\x00\"",
		"SELECT $$a\x00$$",
		"SELECT 1 /* \x00 */",
		"SELECT 1 -- \x00\n; SELECT 2",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := pgparser.New().Parse(sql); err == nil {
				t.Fatal("expected an error for a NUL byte")
			}
		})
	}
}

func TestRestoreFunctionAndProcedure(t *testing.T) {
	cases := []struct{ sql, want string }{
		{`CREATE FUNCTION f() RETURNS int LANGUAGE sql AS $$ SELECT 1 $$`,
			`CREATE FUNCTION "f"() RETURNS INTEGER LANGUAGE "sql" AS ' SELECT 1 '`},
		{`CREATE OR REPLACE PROCEDURE p() LANGUAGE sql AS $$ SELECT 1 $$`,
			`CREATE OR REPLACE PROCEDURE "p"() LANGUAGE "sql" AS ' SELECT 1 '`},
		{`CREATE FUNCTION f() RETURNS int RETURN 1`,
			`CREATE FUNCTION "f"() RETURNS INTEGER RETURN 1`},
		{`CREATE FUNCTION f(int DEFAULT 1, VARIADIC xs text[]) RETURNS text RETURN 'ok'`,
			`CREATE FUNCTION "f"(INTEGER DEFAULT 1, VARIADIC "xs" "text"[]) RETURNS "text" RETURN 'ok'`},
		{`CREATE FUNCTION f() RETURNS TABLE (n int, s text) LANGUAGE sql BEGIN ATOMIC SELECT 1, 'x'; END`,
			`CREATE FUNCTION "f"() RETURNS TABLE ("n" INTEGER, "s" "text") LANGUAGE "sql" BEGIN ATOMIC SELECT 1,'x'; END`},
		{`ALTER FUNCTION public.f(int) IMMUTABLE STRICT`,
			`ALTER FUNCTION "public"."f"(INTEGER) IMMUTABLE STRICT`},
		{`ALTER PROCEDURE p(text) SECURITY INVOKER`,
			`ALTER PROCEDURE "p"("text") SECURITY INVOKER`},
		{`ALTER ROUTINE f() SET work_mem = '2MB' RESET ALL`,
			`ALTER ROUTINE "f"() SET "work_mem" TO '2MB' RESET ALL`},
		{`CREATE FUNCTION f(x app.t.c%TYPE) RETURNS SETOF app.t.c%TYPE LANGUAGE sql RETURN x`,
			`CREATE FUNCTION "f"("x" "app"."t"."c"%TYPE) RETURNS SETOF "app"."t"."c"%TYPE LANGUAGE "sql" RETURN "x"`},
		{`CREATE FUNCTION f(IN x numeric(10,2), INOUT y text, OUT z int) LANGUAGE sql RETURN x`,
			`CREATE FUNCTION "f"(IN "x" NUMERIC(10, 2), INOUT "y" "text", OUT "z" INTEGER) LANGUAGE "sql" RETURN "x"`},
		{`CREATE FUNCTION f() RETURNS int AS 'mock_object', 'mock_symbol' LANGUAGE c TRANSFORM FOR TYPE int, FOR TYPE app.kind WINDOW IMMUTABLE LEAKPROOF STRICT SECURITY DEFINER PARALLEL SAFE COST 1.5 ROWS 10 SUPPORT app.support_fn SET search_path TO app, public SET work_mem FROM CURRENT`,
			`CREATE FUNCTION "f"() RETURNS INTEGER AS 'mock_object', 'mock_symbol' LANGUAGE "c" TRANSFORM FOR TYPE INTEGER, FOR TYPE "app"."kind" WINDOW IMMUTABLE LEAKPROOF STRICT SECURITY DEFINER PARALLEL SAFE COST 1.5 ROWS 10 SUPPORT "app"."support_fn" SET "search_path" TO 'app', 'public' SET "work_mem" FROM CURRENT`},
		{`ALTER FUNCTION f(int) VOLATILE NOT LEAKPROOF CALLED ON NULL INPUT SECURITY INVOKER PARALLEL RESTRICTED COST 2 ROWS 3 SUPPORT support_fn RESET work_mem`,
			`ALTER FUNCTION "f"(INTEGER) VOLATILE NOT LEAKPROOF CALLED ON NULL INPUT SECURITY INVOKER PARALLEL RESTRICTED COST 2 ROWS 3 SUPPORT "support_fn" RESET "work_mem"`},
		{`CREATE PROCEDURE p(x int DEFAULT 1) LANGUAGE sql BEGIN ATOMIC SELECT x; SELECT 2; END`,
			`CREATE PROCEDURE "p"("x" INTEGER DEFAULT 1) LANGUAGE "sql" BEGIN ATOMIC SELECT "x"; SELECT 2; END`},
	}
	for _, tc := range cases {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreRoutinePrivileges(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`GRANT EXECUTE ON FUNCTION f(integer) TO reader`, `GRANT EXECUTE ON FUNCTION "f"(INTEGER) TO "reader"`},
		{`REVOKE EXECUTE ON PROCEDURE p(integer) FROM reader`, `REVOKE EXECUTE ON PROCEDURE "p"(INTEGER) FROM "reader" RESTRICT`},
		{`GRANT EXECUTE ON ROUTINE f(integer) TO reader`, `GRANT EXECUTE ON ROUTINE "f"(INTEGER) TO "reader"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreTrigger(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE TRIGGER tr BEFORE INSERT ON t EXECUTE FUNCTION f()`,
			`CREATE TRIGGER "tr" BEFORE INSERT ON "t" FOR EACH STATEMENT EXECUTE FUNCTION "f"()`},
		{`CREATE OR REPLACE TRIGGER tr AFTER UPDATE OF a, b OR DELETE ON app.t FOR EACH ROW WHEN (new.a > 1) EXECUTE PROCEDURE app.f('mock', 2)`,
			`CREATE OR REPLACE TRIGGER "tr" AFTER UPDATE OF "a", "b" OR DELETE ON "app"."t" FOR EACH ROW WHEN ("new"."a">1) EXECUTE FUNCTION "app"."f"('mock', '2')`},
		{`CREATE TRIGGER tr AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON t REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows FOR EACH STATEMENT EXECUTE FUNCTION f()`,
			`CREATE TRIGGER "tr" AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON "t" REFERENCING OLD TABLE AS "old_rows" NEW TABLE AS "new_rows" FOR EACH STATEMENT EXECUTE FUNCTION "f"()`},
		{`CREATE CONSTRAINT TRIGGER tr AFTER INSERT ON t FROM ref DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION f()`,
			`CREATE CONSTRAINT TRIGGER "tr" AFTER INSERT ON "t" FROM "ref" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION "f"()`},
		{`CREATE TRIGGER tr INSTEAD OF UPDATE ON v FOR EACH ROW EXECUTE FUNCTION f()`,
			`CREATE TRIGGER "tr" INSTEAD OF UPDATE ON "v" FOR EACH ROW EXECUTE FUNCTION "f"()`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreRoleIdentity(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"schema current role", `CREATE SCHEMA s AUTHORIZATION CURRENT_ROLE`,
			`CREATE SCHEMA "s" AUTHORIZATION CURRENT_ROLE`},
		{"schema quoted current role", `CREATE SCHEMA s AUTHORIZATION "current_role"`,
			`CREATE SCHEMA "s" AUTHORIZATION "current_role"`},
		{"schema current user", `CREATE SCHEMA s AUTHORIZATION CURRENT_USER`,
			`CREATE SCHEMA "s" AUTHORIZATION CURRENT_USER`},
		{"schema quoted current user", `CREATE SCHEMA s AUTHORIZATION "current_user"`,
			`CREATE SCHEMA "s" AUTHORIZATION "current_user"`},
		{"schema session user", `CREATE SCHEMA s AUTHORIZATION SESSION_USER`,
			`CREATE SCHEMA "s" AUTHORIZATION SESSION_USER`},
		{"schema quoted session user", `CREATE SCHEMA s AUTHORIZATION "session_user"`,
			`CREATE SCHEMA "s" AUTHORIZATION "session_user"`},
		{"unnamed schema", `CREATE SCHEMA IF NOT EXISTS AUTHORIZATION "current_user"`,
			`CREATE SCHEMA IF NOT EXISTS AUTHORIZATION "current_user"`},
		{"tablespace current role", `CREATE TABLESPACE ts OWNER CURRENT_ROLE LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER CURRENT_ROLE LOCATION 'mock_location'`},
		{"tablespace quoted current role", `CREATE TABLESPACE ts OWNER "current_role" LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER "current_role" LOCATION 'mock_location'`},
		{"tablespace current user", `CREATE TABLESPACE ts OWNER CURRENT_USER LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER CURRENT_USER LOCATION 'mock_location'`},
		{"tablespace quoted current user", `CREATE TABLESPACE ts OWNER "current_user" LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER "current_user" LOCATION 'mock_location'`},
		{"tablespace session user", `CREATE TABLESPACE ts OWNER SESSION_USER LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER SESSION_USER LOCATION 'mock_location'`},
		{"tablespace quoted session user", `CREATE TABLESPACE ts OWNER "session_user" LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER "session_user" LOCATION 'mock_location'`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreSetModes(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`SET LOCAL search_path TO app, public`, `SET LOCAL "search_path" TO 'app', 'public'`},
		{`SET SESSION work_mem TO DEFAULT`, `SET "work_mem" TO DEFAULT`},
		{`SET work_mem FROM CURRENT`, `SET "work_mem" FROM CURRENT`},
		{`SET ROLE app`, `SET "role" TO 'app'`},
		{`SET ROLE NONE`, `SET "role" TO 'none'`},
		{`SET LOCAL ROLE DEFAULT`, `SET LOCAL "role" TO DEFAULT`},
		{`SET SESSION AUTHORIZATION DEFAULT`, `SET "session_authorization" TO DEFAULT`},
		{`SET TIME ZONE DEFAULT`, `SET "timezone" TO DEFAULT`},
		{`SET TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ ONLY, NOT DEFERRABLE`,
			`SET TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ ONLY, NOT DEFERRABLE`},
		{`SET LOCAL TRANSACTION READ WRITE DEFERRABLE`, `SET LOCAL TRANSACTION READ WRITE, DEFERRABLE`},
		{`SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ WRITE`,
			`SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ WRITE`},
		{`SET TRANSACTION SNAPSHOT 'MOCK_SNAPSHOT'`, `SET TRANSACTION SNAPSHOT 'MOCK_SNAPSHOT'`},
		{`RESET ALL`, `RESET ALL`},
		{`RESET ROLE`, `RESET "role"`},
		{`RESET SESSION AUTHORIZATION`, `RESET "session_authorization"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			if _, ok := stmt.(*ast.VariableSetStmt); !ok {
				t.Fatalf("SET/RESET returned %T", stmt)
			}
			if got := restoreString(t, stmt); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreLocking(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`SELECT * FROM t, u FOR UPDATE OF t NOWAIT FOR KEY SHARE OF u SKIP LOCKED`,
			`SELECT * FROM "t", "u" FOR UPDATE OF "t" NOWAIT FOR KEY SHARE OF "u" SKIP LOCKED`},
		{`SELECT 1 UNION SELECT 2 FOR SHARE`, `SELECT 1 UNION SELECT 2 FOR SHARE`},
		{`(SELECT 1 UNION SELECT 2 FOR UPDATE) UNION SELECT 3`, `(SELECT 1 UNION SELECT 2 FOR UPDATE) UNION SELECT 3`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			if ast.IsReadOnly(stmt) {
				t.Fatal("locking query was classified read-only")
			}
			if got := restoreString(t, stmt); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestLockingClauseSpansAndReuse(t *testing.T) {
	for _, tc := range []struct {
		clause   string
		strength ast.LockClauseStrength
		wait     ast.LockWaitPolicy
	}{
		{`FOR UPDATE OF "名" NOWAIT`, ast.LCS_FORUPDATE, ast.LockWaitError},
		{`FOR NO KEY UPDATE OF "名"`, ast.LCS_FORNOKEYUPDATE, ast.LockWaitBlock},
		{`FOR SHARE OF "名" SKIP LOCKED`, ast.LCS_FORSHARE, ast.LockWaitSkip},
		{`FOR KEY SHARE OF "名" NOWAIT`, ast.LCS_FORKEYSHARE, ast.LockWaitError},
	} {
		t.Run(tc.clause, func(t *testing.T) {
			sql := `SELECT $1 FROM "名" ` + tc.clause
			p := pgparser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			stmt := node.(*ast.SelectStmt)
			before := restoreNode(t, stmt)
			if _, err := p.ParseOneStmt(`SELECT $1 FROM "名" FOR UPDATE OF`); err == nil {
				t.Fatal("accepted incomplete lock relation list")
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if stmt.Locking == nil || len(stmt.Locking.Items) != 1 {
				t.Fatalf("locking list=%#v", stmt.Locking)
			}
			lock := stmt.Locking.Items[0].(*ast.LockingClause)
			if lock.Strength != int(tc.strength) || lock.WaitPolicy != int(tc.wait) || lock.LockedRels == nil || len(lock.LockedRels.Items) != 1 {
				t.Fatalf("locking clause=%#v", lock)
			}
			if raw, err := lock.Span().Slice(sql); err != nil || raw != tc.clause {
				t.Fatalf("clause raw=%q, want %q, error=%v", raw, tc.clause, err)
			}
			if raw, err := lock.LockedRels.Span().Slice(sql); err != nil || raw != `"名"` {
				t.Fatalf("relation list raw=%q error=%v", raw, err)
			}
			param := stmt.Fields.Items[0].Expr.(*ast.ParamMarkerExpr)
			if raw, err := param.Span().Slice(sql); err != nil || raw != "$1" || param.Index != 0 {
				t.Fatalf("retained parameter=%#v raw=%q error=%v", param, raw, err)
			}
			if got := restoreNode(t, stmt); got != before {
				t.Fatalf("retained locking query changed: %q, want %q", got, before)
			}
		})
	}
}

func TestRestoreCopy(t *testing.T) {
	plain := mustParseOne(t, `COPY t (a, b) FROM STDIN WITH (FORMAT csv)`).(*ast.CopyStmt)
	if plain.Table == nil {
		t.Fatal("COPY table was not stored")
	}
	if got, want := restoreString(t, plain), `COPY "t" ("a", "b") FROM STDIN WITH (FORMAT 'csv')`; got != want {
		t.Errorf("plain COPY restore = %q, want %q", got, want)
	}

	query := mustParseOne(t, `COPY (SELECT 1) TO STDOUT`).(*ast.CopyStmt)
	if query.Query == nil {
		t.Fatal("COPY query was not stored")
	}
	if got, want := restoreString(t, query), `COPY (SELECT 1) TO STDOUT`; got != want {
		t.Errorf("query COPY restore = %q, want %q", got, want)
	}
	for _, tc := range []struct{ sql, want string }{
		{`COPY t FROM ''`, `COPY "t" FROM ''`},
		{`COPY t FROM 'input.csv' WITH (FORMAT csv, DELIMITER ';', HEADER true) WHERE a > 1`,
			`COPY "t" FROM 'input.csv' WITH (FORMAT 'csv', DELIMITER ';', HEADER TRUE) WHERE "a">1`},
		{`COPY (SELECT a FROM t) TO PROGRAM 'MOCK_COMMAND' CSV FORCE QUOTE a`,
			`COPY (SELECT "a" FROM "t") TO PROGRAM 'MOCK_COMMAND' WITH (FORMAT 'csv', FORCE_QUOTE ("a"))`},
		{`COPY t TO STDOUT WITH (FORMAT csv, FORCE_QUOTE *)`,
			`COPY "t" TO STDOUT WITH (FORMAT 'csv', FORCE_QUOTE *)`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
	if _, err := pgparser.New().ParseOneStmt(`COPY t FROM PROGRAM STDIN`); err == nil {
		t.Fatal("COPY PROGRAM without a file name was accepted")
	}
}

func TestRestoreAlterColumnSetDefault(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`ALTER TABLE t ALTER COLUMN c SET DEFAULT 1`, `ALTER TABLE "t" ALTER COLUMN "c" SET DEFAULT 1`},
		{`ALTER VIEW v ALTER COLUMN c SET DEFAULT 1`, `ALTER VIEW "v" ALTER COLUMN "c" SET DEFAULT 1`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreAlterCommands(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`ALTER INDEX IF EXISTS i SET (fillfactor = 70)`, `ALTER INDEX IF EXISTS "i" SET ("fillfactor" = 70)`},
		{`ALTER INDEX i ATTACH PARTITION p`, `ALTER INDEX "i" ATTACH PARTITION "p"`},
		{`ALTER SEQUENCE s SET UNLOGGED`, `ALTER SEQUENCE "s" SET UNLOGGED`},
		{`ALTER VIEW IF EXISTS v ALTER COLUMN c DROP DEFAULT`, `ALTER VIEW IF EXISTS "v" ALTER COLUMN "c" DROP DEFAULT`},
		{`ALTER MATERIALIZED VIEW v SET (fillfactor = 70)`, `ALTER MATERIALIZED VIEW "v" SET ("fillfactor" = 70)`},
		{`ALTER FOREIGN TABLE t OPTIONS (ADD schema_name 'app', SET table_name 'source', DROP old)`,
			`ALTER FOREIGN TABLE "t" OPTIONS (ADD "schema_name" 'app', SET "table_name" 'source', DROP "old")`},
		{`ALTER FOREIGN TABLE t ALTER COLUMN c OPTIONS (SET option_name 'value')`,
			`ALTER FOREIGN TABLE "t" ALTER COLUMN "c" OPTIONS (SET "option_name" 'value')`},
		{`ALTER TABLE t ALTER COLUMN c TYPE bigint USING c::bigint`,
			`ALTER TABLE "t" ALTER COLUMN "c" TYPE BIGINT USING CAST("c" AS BIGINT)`},
		{`ALTER TABLE t ALTER COLUMN c SET STATISTICS -1`, `ALTER TABLE "t" ALTER COLUMN "c" SET STATISTICS -1`},
		{`ALTER INDEX i ALTER COLUMN 2 SET STATISTICS 100000`, `ALTER INDEX "i" ALTER COLUMN 2 SET STATISTICS 100000`},
		{`ALTER TABLE t ALTER COLUMN c SET STORAGE DEFAULT`, `ALTER TABLE "t" ALTER COLUMN "c" SET STORAGE DEFAULT`},
		{`ALTER TABLE t ALTER COLUMN c SET (n_distinct = -0.5)`, `ALTER TABLE "t" ALTER COLUMN "c" SET ("n_distinct" = -0.5)`},
		{`ALTER TABLE t RESET (toast.autovacuum_enabled)`, `ALTER TABLE "t" RESET ("toast"."autovacuum_enabled")`},
		{`ALTER TABLE t ENABLE TRIGGER ALL`, `ALTER TABLE "t" ENABLE TRIGGER ALL`},
		{`ALTER TABLE t DISABLE TRIGGER USER`, `ALTER TABLE "t" DISABLE TRIGGER USER`},
		{`ALTER TABLE t ENABLE ALWAYS RULE r`, `ALTER TABLE "t" ENABLE ALWAYS RULE "r"`},
		{`ALTER TABLE t ENABLE REPLICA RULE r`, `ALTER TABLE "t" ENABLE REPLICA RULE "r"`},
		{`ALTER TABLE t DISABLE RULE r`, `ALTER TABLE "t" DISABLE RULE "r"`},
		{`ALTER TABLE t DETACH PARTITION p CONCURRENTLY`, `ALTER TABLE "t" DETACH PARTITION "p" CONCURRENTLY`},
		{`ALTER TABLE t DETACH PARTITION p FINALIZE`, `ALTER TABLE "t" DETACH PARTITION "p" FINALIZE`},
		{`ALTER TABLE t REPLICA IDENTITY DEFAULT`, `ALTER TABLE "t" REPLICA IDENTITY DEFAULT`},
		{`ALTER TABLE t REPLICA IDENTITY FULL`, `ALTER TABLE "t" REPLICA IDENTITY FULL`},
		{`ALTER TABLE t REPLICA IDENTITY NOTHING`, `ALTER TABLE "t" REPLICA IDENTITY NOTHING`},
		{`ALTER TABLE t REPLICA IDENTITY USING INDEX i`, `ALTER TABLE "t" REPLICA IDENTITY USING INDEX "i"`},
		{`ALTER TYPE app.row_type ADD ATTRIBUTE c int CASCADE`, `ALTER TYPE "app"."row_type" ADD ATTRIBUTE "c" INTEGER CASCADE`},
		{`ALTER TYPE row_type DROP ATTRIBUTE IF EXISTS c CASCADE`, `ALTER TYPE "row_type" DROP ATTRIBUTE IF EXISTS "c" CASCADE`},
		{`ALTER TYPE row_type ALTER ATTRIBUTE c TYPE bigint CASCADE`, `ALTER TYPE "row_type" ALTER ATTRIBUTE "c" TYPE BIGINT CASCADE`},
		{`ALTER TABLE ONLY t ALTER COLUMN c SET DEFAULT 1`, `ALTER TABLE ONLY "t" ALTER COLUMN "c" SET DEFAULT 1`},
		{`ALTER FOREIGN TABLE IF EXISTS ONLY t OWNER TO CURRENT_USER`, `ALTER FOREIGN TABLE IF EXISTS ONLY "t" OWNER TO CURRENT_USER`},
		{`ALTER TABLE t OWNER TO SESSION_USER`, `ALTER TABLE "t" OWNER TO SESSION_USER`},
		{`ALTER TABLE t OWNER TO CURRENT_ROLE`, `ALTER TABLE "t" OWNER TO CURRENT_ROLE`},
		{`ALTER TABLE t DROP CONSTRAINT c`, `ALTER TABLE "t" DROP CONSTRAINT "c"`},
		{`ALTER FOREIGN TABLE IF EXISTS ONLY t DROP CONSTRAINT IF EXISTS "C" CASCADE`,
			`ALTER FOREIGN TABLE IF EXISTS ONLY "t" DROP CONSTRAINT IF EXISTS "C" CASCADE`},
		{`ALTER TABLE t ALTER COLUMN c DROP EXPRESSION`, `ALTER TABLE "t" ALTER COLUMN "c" DROP EXPRESSION`},
		{`ALTER TABLE t ALTER c SET EXPRESSION AS (a * 3)`, `ALTER TABLE "t" ALTER COLUMN "c" SET EXPRESSION AS ("a"*3)`},
		{`ALTER TABLE t ALTER COLUMN c ADD GENERATED ALWAYS AS IDENTITY`, `ALTER TABLE "t" ALTER COLUMN "c" ADD GENERATED ALWAYS AS IDENTITY`},
		{`ALTER TABLE t ALTER c ADD GENERATED BY DEFAULT AS IDENTITY (START WITH 7 INCREMENT BY 2)`,
			`ALTER TABLE "t" ALTER COLUMN "c" ADD GENERATED BY DEFAULT AS IDENTITY (START 7 INCREMENT 2)`},
		{`ALTER TABLE t ALTER COLUMN c SET GENERATED BY DEFAULT SET INCREMENT BY 2 SET NO CYCLE RESTART WITH 9, ALTER COLUMN d DROP IDENTITY IF EXISTS`,
			`ALTER TABLE "t" ALTER COLUMN "c" SET GENERATED BY DEFAULT SET INCREMENT 2 SET NO CYCLE RESTART 9, ALTER COLUMN "d" DROP IDENTITY IF EXISTS`},
		{`ALTER MATERIALIZED VIEW v ALTER c SET COMPRESSION "Zip", SET ACCESS METHOD "default"`,
			`ALTER MATERIALIZED VIEW "v" ALTER COLUMN "c" SET COMPRESSION "Zip", SET ACCESS METHOD "default"`},
		{`ALTER TABLE t ALTER c SET COMPRESSION DEFAULT, SET ACCESS METHOD DEFAULT`,
			`ALTER TABLE "t" ALTER COLUMN "c" SET COMPRESSION DEFAULT, SET ACCESS METHOD DEFAULT`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

type pgRewriteVisitor struct {
	rewrite func(ast.Node) ast.Node
}

func (v pgRewriteVisitor) Enter(n ast.Node) (ast.Node, bool) { return v.rewrite(n), false }
func (pgRewriteVisitor) Leave(n ast.Node) (ast.Node, bool)   { return n, true }

func TestAlterVisitorWritesBackChildren(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`ALTER TABLE t ADD COLUMN c int`, `ALTER TABLE "t" ADD COLUMN "renamed" INTEGER`},
		{`ALTER TABLE t ALTER COLUMN c SET DEFAULT 1`, `ALTER TABLE "t" ALTER COLUMN "c" SET DEFAULT 2`},
		{`ALTER TABLE t ALTER COLUMN c TYPE bigint USING 1`, `ALTER TABLE "t" ALTER COLUMN "c" TYPE BIGINT USING 2`},
		{`ALTER TABLE t SET (fillfactor = 1)`, `ALTER TABLE "t" SET ("fillfactor" = 2)`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			visitor := pgRewriteVisitor{rewrite: func(n ast.Node) ast.Node {
				switch child := n.(type) {
				case *ast.ColumnDef:
					copy := *child
					copy.Name = pkast.QualifiedName{Parts: []pkast.Ident{{Name: "renamed"}}}
					return &copy
				case ast.ValueExpr:
					return ast.NewValueExpr(int64(2))
				case *ast.Integer:
					return &ast.Integer{Ival: 2}
				}
				return n
			}}
			if _, ok := stmt.Accept(visitor); !ok {
				t.Fatal("visitor failed")
			}
			if got := restoreString(t, stmt); got != tc.want {
				t.Errorf("rewritten = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreOptionalChildren(t *testing.T) {
	cases := []struct{ sql, want string }{
		{`CREATE TABLE fktable (id int REFERENCES pktable(id))`,
			`CREATE TABLE "fktable" ("id" INTEGER REFERENCES "pktable"("id"))`},
		{`CREATE TABLE fktable (id int REFERENCES pktable)`,
			`CREATE TABLE "fktable" ("id" INTEGER REFERENCES "pktable")`},
		{`CREATE TABLE fktable (id int REFERENCES pktable ON DELETE CASCADE ON UPDATE RESTRICT)`,
			`CREATE TABLE "fktable" ("id" INTEGER REFERENCES "pktable" ON DELETE CASCADE ON UPDATE RESTRICT)`},
		{`CREATE TABLE fktable (id int REFERENCES pktable MATCH FULL ON DELETE SET NULL (id) ON UPDATE NO ACTION)`,
			`CREATE TABLE "fktable" ("id" INTEGER REFERENCES "pktable" MATCH FULL ON DELETE SET NULL ("id") ON UPDATE NO ACTION)`},
		{`CREATE TABLE fktable (id int REFERENCES pktable MATCH PARTIAL ON DELETE SET DEFAULT)`,
			`CREATE TABLE "fktable" ("id" INTEGER REFERENCES "pktable" MATCH PARTIAL ON DELETE SET DEFAULT)`},
		{`CREATE INDEX i ON t (lower(a))`, `CREATE INDEX "i" ON "t" (LOWER("a"))`},
		{`INSERT INTO t VALUES (1) ON CONFLICT (lower(fruit)) DO NOTHING`,
			`INSERT INTO "t" VALUES (1) ON CONFLICT (LOWER("fruit")) DO NOTHING`},
		{`UPDATE aaa SET (b, a) = (SELECT 1, 2)`, `UPDATE "aaa" SET ("b", "a")=(SELECT 1,2)`},
		{`UPDATE aaa SET (b, a) = ROW(1, 2)`, `UPDATE "aaa" SET ("b", "a")=ROW(1,2)`},
	}
	for _, tc := range cases {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreGenericFunctionNames(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`SELECT convert(a, b)`, `SELECT CONVERT("a", "b")`},
		{`SELECT date_add(x, INTERVAL '1 day')`, `SELECT DATE_ADD("x", CAST('1 day' AS INTERVAL))`},
		{`SELECT date_sub(x, y), adddate(x, y), subdate(x, y)`,
			`SELECT DATE_SUB("x", "y"),ADDDATE("x", "y"),SUBDATE("x", "y")`},
		{`SELECT timestampdiff(day, a, b), timestampadd(day, a, b)`,
			`SELECT TIMESTAMPDIFF("day", "a", "b"),TIMESTAMPADD("day", "a", "b")`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Errorf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestIdentifierTruncationKeepsValidUTF8(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"ascii", `SELECT ` + strings.Repeat("a", 64), strings.Repeat("a", 63)},
		{"two-byte split", `SELECT ` + strings.Repeat("a", 62) + "é", strings.Repeat("a", 62)},
		{"two-byte fits", `SELECT ` + strings.Repeat("a", 61) + "é", strings.Repeat("a", 61) + "é"},
		{"three-byte split", `SELECT ` + strings.Repeat("a", 62) + "名", strings.Repeat("a", 62)},
		{"four-byte split", `SELECT ` + strings.Repeat("a", 61) + "😀", strings.Repeat("a", 61)},
		{"quoted", `SELECT "` + strings.Repeat("A", 62) + `é"`, strings.Repeat("A", 62)},
		{"unicode quoted", `SELECT U&"` + strings.Repeat("A", 62) + `\00E9"`, strings.Repeat("A", 62)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sel := mustParseOne(t, tc.sql).(*ast.SelectStmt)
			got := sel.Fields.Items[0].Expr.(*ast.ColumnNameExpr).Name.Parts[0].Name
			if !utf8.ValidString(got) || got != tc.want {
				t.Fatalf("identifier = %q, want %q", got, tc.want)
			}
			restoreString(t, sel)
		})
	}
}

func TestRejectsInvalidUnicodeEscapes(t *testing.T) {
	for _, sql := range []string{
		`SELECT U&'\+00D800'`,
		`SELECT U&'\D800'`,
		`SELECT U&'\+110000'`,
		`SELECT U&'\+FFFFFF'`,
		`SELECT U&'\DC00'`,
		`SELECT U&'\D800x\DC00'`,
		`SELECT U&'\+000000'`,
		`SELECT U&'\0000'`,
		`SELECT U&'\+0012'`,
		`SELECT U&'\+00+001'`,
		`SELECT E'\uD800'`,
		`SELECT E'\uDC00'`,
		`SELECT E'\uD800x\uDC00'`,
		`SELECT E'\uD800\u123'`,
		`SELECT E'\U00110000'`,
		`SELECT E'\u123'`,
		`SELECT E'\u+001'`,
		`SELECT E'\U000000GG'`,
		`SELECT E'\u0000'`,
		`SELECT E'\000'`,
		`SELECT E'\x00'`,
		`SELECT U&'' UESCAPE '0'`,
		`SELECT U&'' UESCAPE '+'`,
		`SELECT U&'' UESCAPE ' '`,
		`SELECT U&'' UESCAPE 'ab'`,
		`SELECT U&'' UESCAPE 'é'`,
		`SELECT U&'' UESCAPE '"'`,
		`SELECT U&'' UESCAPE ''''`,
		`SELECT U&""`,
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := pgparser.New().ParseOneStmt(sql); err == nil {
				t.Errorf("expected an error for %q", sql)
			}
		})
	}
	for _, tc := range []struct{ sql, want string }{
		{`SELECT E'\uD7FF'`, "\uD7FF"},
		{`SELECT E'\U0010FFFF'`, "\U0010FFFF"},
		{`SELECT E'\uD83D\uDE00'`, "😀"},
		{`SELECT E'\U0000D83D\uDE00'`, "😀"},
		{`SELECT U&'\D83D\DE00'`, "😀"},
		{`SELECT U&'\+00D83D\+00DE00'`, "😀"},
		{`SELECT U&'!!' UESCAPE '!'`, "!"},
		{`SELECT U&'!0061' /* outer /* nested */ */ UESCAPE /* nested /* comment */ */ '!'`, "a"},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			sel := mustParseOne(t, tc.sql).(*ast.SelectStmt)
			if got := sel.Fields.Items[0].Expr.(ast.ValueExpr).GetValue(); got != tc.want {
				t.Fatalf("decoded = %q, want %q", got, tc.want)
			}
			restoreString(t, sel)
		})
	}
}

func TestNestedComments(t *testing.T) {
	for _, sql := range []string{
		`SELECT 1 /* /* nested */ */`,
		`SELECT U&'\0061' /* /* nested */ */ AS a`,
		`SELECT U&"!0061" /* /* nested */ */ UESCAPE '!'`,
	} {
		if _, err := pgparser.New().ParseOneStmt(sql); err != nil {
			t.Errorf("nested comment rejected in %q: %v", sql, err)
		}
	}
	for _, sql := range []string{
		`SELECT 1 /* /* nested */`,
		`SELECT U&'\0061' /* /* nested */`,
		`SELECT U&'!0061' UESCAPE /* unclosed`,
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := pgparser.New().ParseOneStmt(sql); err == nil {
				t.Fatal("unterminated comment was accepted")
			}
		})
	}
}

func TestRestoreDatabaseOptions(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE DATABASE d LC_COLLATE 'C' LC_CTYPE 'C' LOCATION 'mock_location'`,
			`CREATE DATABASE "d" LC_COLLATE = 'C' LC_CTYPE = 'C' "location" = 'mock_location'`},
		{`CREATE DATABASE d OWNER DEFAULT TEMPLATE DEFAULT ENCODING DEFAULT CONNECTION LIMIT DEFAULT`,
			`CREATE DATABASE "d" OWNER = DEFAULT TEMPLATE = DEFAULT ENCODING = DEFAULT CONNECTION LIMIT = DEFAULT`},
		{`CREATE DATABASE d OWNER app TEMPLATE template0 ENCODING 'UTF8' CONNECTION LIMIT -1 "custom_option" 1.5`,
			`CREATE DATABASE "d" OWNER = "app" TEMPLATE = "template0" ENCODING = 'UTF8' CONNECTION LIMIT = -1 "custom_option" = '1.5'`},
		{`ALTER DATABASE d ALLOW_CONNECTIONS true CONNECTION LIMIT 5`,
			`ALTER DATABASE "d" "allow_connections" = 'true' CONNECTION LIMIT = 5`},
		{`ALTER DATABASE d SET TABLESPACE ts`, `ALTER DATABASE "d" SET TABLESPACE "ts"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreRelOptions(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE TABLE t (a int) WITH (fillfactor = 70, toast.autovacuum_enabled = false)`,
			`CREATE TABLE "t" ("a" INTEGER) WITH ("fillfactor" = 70, "toast"."autovacuum_enabled" = 'false')`},
		{`CREATE INDEX i ON t (a) WITH (fillfactor = 70)`,
			`CREATE INDEX "i" ON "t" ("a") WITH ("fillfactor" = 70)`},
		{`CREATE VIEW v WITH (security_barrier = true) AS SELECT 1`,
			`CREATE VIEW "v" WITH ("security_barrier" = 'true') AS SELECT 1`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreIndexNullTreatment(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"include before nulls", `CREATE UNIQUE INDEX i ON t (a) INCLUDE (b) NULLS NOT DISTINCT`,
			`CREATE UNIQUE INDEX "i" ON "t" ("a") INCLUDE ("b") NULLS NOT DISTINCT`},
		{"if not exists", `CREATE UNIQUE INDEX IF NOT EXISTS i ON t (a) INCLUDE (b) NULLS NOT DISTINCT`,
			`CREATE UNIQUE INDEX IF NOT EXISTS "i" ON "t" ("a") INCLUDE ("b") NULLS NOT DISTINCT`},
		{"without include", `CREATE UNIQUE INDEX i ON t (a) NULLS NOT DISTINCT`,
			`CREATE UNIQUE INDEX "i" ON "t" ("a") NULLS NOT DISTINCT`},
		{"explicit default", `CREATE UNIQUE INDEX i ON t (a) INCLUDE (b) NULLS DISTINCT`,
			`CREATE UNIQUE INDEX "i" ON "t" ("a") INCLUDE ("b")`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestTypeNameMetadataPreserved(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
		want []string
	}{
		{
			name: "drop cast",
			sql:  `DROP CAST (app.widget[] AS text)`,
			want: []string{`"app"."widget"[]`, `"text"`},
		},
		{
			name: "drop transform",
			sql:  `DROP TRANSFORM FOR app.widget LANGUAGE plpgsql`,
			want: []string{`"app"."widget"`, "plpgsql"},
		},
		{
			name: "comment cast",
			sql:  `COMMENT ON CAST (int AS text) IS 'mock_comment'`,
			want: []string{`"int4" AS "text"`},
		},
		{
			name: "comment transform",
			sql:  `COMMENT ON TRANSFORM FOR app.widget LANGUAGE plpgsql IS NULL`,
			want: []string{`"app"."widget"`, "plpgsql"},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var got []string
			switch stmt := mustParseOne(t, tc.sql).(type) {
			case *ast.DropStmt:
				for _, object := range stmt.Objects {
					got = append(got, object.Name.Parts[len(object.Name.Parts)-1].Name)
				}
			case *ast.CommentStmt:
				if stmt.Suffix != "" {
					got = append(got, stmt.Suffix)
				}
				got = append(got, stmt.ObjectName...)
				got = append(got, stmt.ExtraName...)
			default:
				t.Fatalf("unexpected statement type %T", stmt)
			}
			if !reflect.DeepEqual(got, tc.want) {
				t.Fatalf("type metadata = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreRejectsInvalidAST(t *testing.T) {
	table := &ast.TableName{BaseTableRef: pkast.BaseTableRef{Name: pkast.QualifiedName{Parts: []pkast.Ident{{Name: "t"}}}}}
	column := &ast.ColumnName{Name: "c"}
	for _, tc := range []struct {
		name string
		node ast.Node
	}{
		{"missing COPY target", &ast.CopyStmt{}},
		{"conflicting COPY targets", &ast.CopyStmt{Table: table, Query: mustParseOne(t, "SELECT 1")}},
		{"query COPY FROM", &ast.CopyStmt{Query: mustParseOne(t, "SELECT 1"), IsFrom: true}},
		{"query COPY columns", &ast.CopyStmt{Query: mustParseOne(t, "SELECT 1"), Columns: []*ast.ColumnName{column}}},
		{"COPY file and stream", &ast.CopyStmt{Table: table, Std: true, FileName: "mock_file"}},
		{"COPY nil column", &ast.CopyStmt{Table: table, Columns: []*ast.ColumnName{nil}}},
		{"COPY nil option", &ast.CopyStmt{Table: table, Options: []*ast.DefElem{nil}}},
		{"COPY option metadata", &ast.CopyStmt{Table: table, Options: []*ast.DefElem{{Defname: "format", Defnamespace: "app"}}}},
		{"missing reference", &ast.ReferenceDef{}},
		{"nil reference column", &ast.ReferenceDef{Table: table, Columns: []pkast.IndexKeyPartNode{nil}}},
		{"invalid FK action", &ast.OnDeleteOpt{ReferOpt: ast.ReferOptionType(100)}},
		{"invalid FK update", &ast.OnUpdateOpt{ReferOpt: ast.ReferOptionType(100)}},
		{"invalid FK action columns", &ast.OnDeleteOpt{ReferOpt: ast.ReferOptionCascade, Columns: []*ast.ColumnName{column}}},
		{"missing index target", &ast.IndexColName{}},
		{"conflicting index targets", &ast.IndexColName{BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: pkast.QualifiedName{Parts: []pkast.Ident{{Name: "c"}}}, Expr: ast.NewValueExpr(int64(1))}}},
		{"missing assignment value", &ast.UpdateStmt{Table: &ast.TableSource{}, Assignments: []*ast.Assignment{{Target: ast.NewColumnNameExpr("", "", "c")}}}},
		{"nil assignment target", &ast.UpdateStmt{Table: &ast.TableSource{}, Assignments: []*ast.Assignment{{Target: (*ast.ColumnNameExpr)(nil), Expr: ast.NewValueExpr(int64(1))}}}},
		{"nil database option", &ast.CreateDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{nil}}},
		{"missing database option name", &ast.CreateDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{{}}}},
		{"invalid connection limit", &ast.CreateDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{{Tp: ast.DatabaseOptionConnectionLimit, Value: "1; SELECT 1"}}}},
		{"conflicting database actions", &ast.AlterDatabaseStmt{Name: lex.Ident{Name: "d"}, RenameTo: lex.Ident{Name: "renamed"}, Tablespace: lex.Ident{Name: "ts"}}},
		{"missing routine name", &ast.CreateFunctionStmt{}},
		{"missing extension name", &ast.CreateExtensionStmt{}},
		{"invalid extension option", &ast.CreateExtensionStmt{Extname: "demo", Options: &ast.List{Items: []ast.Node{&ast.DefElem{Defname: "schema"}}}}},
		{"nil routine option", &ast.CreateFunctionStmt{Name: table, Options: []*ast.DefElem{nil}}},
		{"invalid routine WINDOW", &ast.CreateFunctionStmt{Name: table, Options: []*ast.DefElem{{Defname: "window", Arg: &ast.Integer{Ival: 0}}}}},
		{"missing trigger target", &ast.CreateTrigStmt{}},
		{"missing SET values", &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "work_mem"}},
		{"missing ALTER default", &ast.AlterTableSpec{Tp: ast.AlterTableModifyColumn, OldColumnName: column}},
		{"missing ALTER type", &ast.AlterTableSpec{Tp: ast.AlterTableAlterColumnType, OldColumnName: column}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			if err := tc.node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
				t.Fatalf("invalid AST restored without error: %q", out.String())
			}
		})
	}
}

func TestCreateExtensionRestoreRetainsOptions(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{
			name: "simple name",
			sql:  "CREATE EXTENSION demo",
			want: `CREATE EXTENSION "demo"`,
		},
		{
			name: "if not exists and all options",
			sql:  `CREATE EXTENSION IF NOT EXISTS "Pkg.Name" WITH SCHEMA public VERSION '1.2' CASCADE`,
			want: `CREATE EXTENSION IF NOT EXISTS "Pkg.Name" WITH SCHEMA "public" VERSION '1.2' CASCADE`,
		},
		{
			name: "version option only",
			sql:  "CREATE EXTENSION demo VERSION v1",
			want: `CREATE EXTENSION "demo" WITH VERSION 'v1'`,
		},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			parsed := mustParseOne(t, tc.sql)
			stmt, ok := parsed.(*ast.CreateExtensionStmt)
			if !ok {
				t.Fatalf("ParseOneStmt returned %T", parsed)
			}
			span := stmt.Span()
			if !span.Within(len(tc.sql)) || tc.sql[span.Start:span.End] != tc.sql {
				t.Fatalf("statement span = %v, want full input span", span)
			}
			if span != (loc.Span{Start: 0, End: loc.ByteOffset(len(tc.sql))}) {
				t.Fatalf("statement span = %v, want exact input bounds", span)
			}
			got := restoreString(t, stmt)
			if got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestAlterTableRestoresMultipleCommands(t *testing.T) {
	stmt := mustParseOne(t, "ALTER TABLE t ADD COLUMN a integer, ADD COLUMN b text")
	alter, ok := stmt.(*ast.AlterTableStmt)
	if !ok || len(alter.Specs) != 2 {
		t.Fatalf("parsed ALTER TABLE = %#v, want two commands", stmt)
	}
	if got, want := restoreString(t, alter), "ALTER TABLE \"t\" ADD COLUMN \"a\" INTEGER, ADD COLUMN \"b\" \"text\""; got != want {
		t.Fatalf("Restore = %q, want %q", got, want)
	}
}

func TestAlterTableRejectsUnknownCommand(t *testing.T) {
	var output strings.Builder
	err := (&ast.AlterTableSpec{Tp: ast.AlterTableType(999)}).Restore(
		format.NewRestoreCtx(format.DefaultRestoreFlags, &output),
	)
	if !errors.Is(err, ast.ErrUnsupportedRestore) {
		t.Fatalf("Restore error = %v, want ErrUnsupportedRestore", err)
	}
}

func TestRestoreRejectsNilReceivers(t *testing.T) {
	for _, tc := range []struct {
		name string
		node ast.Node
	}{
		{name: "generated node", node: (*ast.CreateExtensionStmt)(nil)},
		{name: "column definition", node: (*ast.ColumnDef)(nil)},
		{name: "select statement", node: (*ast.SelectStmt)(nil)},
		{name: "window specification", node: (*ast.WindowSpec)(nil)},
		{name: "raw list", node: (*ast.List)(nil)},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if err := tc.node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); err == nil {
				t.Fatal("Restore accepted a nil receiver")
			}
		})
	}
}

func TestVisitorWritesBackRestoredChildren(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE FUNCTION f(x int DEFAULT 1) RETURNS int LANGUAGE sql RETURN 1`,
			`CREATE FUNCTION "f"("x" INTEGER DEFAULT 2) RETURNS INTEGER LANGUAGE "sql" RETURN 2`},
		{`CREATE FUNCTION f() RETURNS TABLE (c int) LANGUAGE sql BEGIN ATOMIC SELECT 1; END`,
			`CREATE FUNCTION "f"() RETURNS TABLE ("renamed" INTEGER) LANGUAGE "sql" BEGIN ATOMIC SELECT 2; END`},
		{`ALTER FUNCTION f(int) COST 1 SET work_mem TO 1`,
			`ALTER FUNCTION "f"(INTEGER) COST 2 SET "work_mem" TO 2`},
		{`SET LOCAL work_mem TO 1`, `SET LOCAL "work_mem" TO 2`},
		{`COPY t (c) TO STDOUT WITH (reject_limit 1)`, `COPY "t" ("renamed") TO STDOUT WITH (REJECT_LIMIT 2)`},
		{`COPY (SELECT 1) TO STDOUT`, `COPY (SELECT 2) TO STDOUT`},
		{`SELECT 1 FROM t FOR UPDATE OF c FOR SHARE`, `SELECT 2 FROM "t" FOR UPDATE OF "renamed" FOR SHARE`},
		{`SELECT 1 UNION SELECT 1 FOR UPDATE OF c`, `SELECT 2 UNION SELECT 2 FOR UPDATE OF "renamed"`},
		{`SELECT 1 GROUP BY GROUPING SETS ((1), ())`, `SELECT 2 GROUP BY GROUPING SETS ((2), ())`},
		{`CREATE TABLE t (c int REFERENCES parent(c) ON DELETE SET NULL (c))`,
			`CREATE TABLE "t" ("renamed" INTEGER REFERENCES "parent"("renamed") ON DELETE SET NULL ("renamed"))`},
		{`UPDATE t SET (c, b) = ROW(1, 1)`, `UPDATE "t" SET ("renamed", "b")=ROW(2,2)`},
		{`CREATE INDEX i ON t (lower(c)) INCLUDE (c) WITH (fillfactor = 1) WHERE c = 1`,
			`CREATE INDEX "i" ON "t" (LOWER("renamed")) INCLUDE ("renamed") WITH ("fillfactor" = 2) WHERE "renamed"=2`},
		{`CREATE TABLE t (c int) WITH (fillfactor = 1)`, `CREATE TABLE "t" ("renamed" INTEGER) WITH ("fillfactor" = 2)`},
		{`CREATE VIEW v WITH (check_option = 1) AS SELECT 1`, `CREATE VIEW "v" WITH ("check_option" = 2) AS SELECT 2`},
		{`ALTER TABLE t OWNER TO app`, `ALTER TABLE "t" OWNER TO "rewritten_role"`},
		{`CREATE SCHEMA s AUTHORIZATION CURRENT_USER`, `CREATE SCHEMA "s" AUTHORIZATION "rewritten_role"`},
		{`CREATE TABLESPACE ts OWNER CURRENT_ROLE LOCATION 'mock_location'`,
			`CREATE TABLESPACE "ts" OWNER "rewritten_role" LOCATION 'mock_location'`},
		// The shared join core keeps USING columns as names, so a visitor cannot rewrite them.
		{`SELECT 1 FROM t INNER JOIN u USING (c) AS j`, `SELECT 2 FROM "t" INNER JOIN "u" USING ("c") AS "j"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			visitor := pgRewriteVisitor{rewrite: func(n ast.Node) ast.Node {
				switch child := n.(type) {
				case ast.ValueExpr:
					if child.GetValue() == int64(1) {
						return ast.NewValueExpr(int64(2))
					}
				case *ast.Integer:
					return &ast.Integer{Ival: 2}
				case *ast.ColumnName:
					if child.Name == "c" {
						return &ast.ColumnName{Name: "renamed"}
					}
				case *ast.ColumnDef:
					if len(child.Name.Parts) == 1 && child.Name.Parts[0].Name == "c" {
						copy := *child
						copy.Name = pkast.QualifiedName{Parts: []pkast.Ident{{Name: "renamed"}}}
						return &copy
					}
				case *ast.ColumnNameExpr:
					if len(child.Name.Parts) != 0 && child.Name.Parts[len(child.Name.Parts)-1].Name == "c" {
						copy := *child
						copy.Name.Parts = append([]lex.Ident(nil), child.Name.Parts...)
						copy.Name.Parts[len(copy.Name.Parts)-1].Name = "renamed"
						return &copy
					}
				case *ast.String:
					if child.Str == "c" {
						return &ast.String{Str: "renamed"}
					}
				case *ast.RangeVar:
					copy := *child
					copy.Relname = "renamed"
					return &copy
				case *ast.FunctionParameter:
					copy := *child
					if copy.Name == "c" {
						copy.Name = "renamed"
					}
					return &copy
				case *ast.RoleSpec:
					return &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CSTRING), Rolename: lex.Ident{Name: "rewritten_role"}}
				}
				return n
			}}
			if _, ok := stmt.Accept(visitor); !ok {
				t.Fatal("visitor failed")
			}
			if got := restoreString(t, stmt); got != tc.want {
				t.Fatalf("rewritten = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRestoreAdditionalPostgreSQLSyntax(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		parts     []string
	}{
		{"nested arrays", `SELECT ARRAY[[1, 2], [3, 4]], ARRAY[]`, []string{`ARRAY[ARRAY[1,2],ARRAY[3,4]]`, `ARRAY[]`}},
		{"inner join", `SELECT * FROM t JOIN u ON t.i = u.i`, []string{`INNER JOIN`, ` ON `}},
		{"natural join", `SELECT * FROM t NATURAL JOIN u`, []string{`NATURAL INNER JOIN`}},
		{"empty escape", `SELECT s LIKE p ESCAPE ''`, []string{`ESCAPE ''`}},
		{"unicode escape", `SELECT s ILIKE p ESCAPE 'é'`, []string{`ILIKE`, `ESCAPE 'é'`}},
		{"expression escape", `SELECT s NOT LIKE p ESCAPE escape_column`, []string{`NOT LIKE`, `ESCAPE "escape_column"`}},
		{"similar escape", `SELECT s NOT SIMILAR TO p ESCAPE escape_column`, []string{`NOT SIMILAR TO`, `ESCAPE "escape_column"`}},
		{"copy null", `COPY t TO STDOUT WITH (NULL 'missing')`, []string{`WITH (NULL 'missing')`}},
		{"groups exclusion", `SELECT sum(i) OVER (ORDER BY i GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW EXCLUDE TIES) FROM t`, []string{`GROUPS BETWEEN 1 PRECEDING AND CURRENT ROW EXCLUDE TIES`}},
		{"rows exclusion", `SELECT sum(i) OVER (ROWS UNBOUNDED PRECEDING EXCLUDE CURRENT ROW) FROM t`, []string{`EXCLUDE CURRENT ROW`}},
		{"range exclusion", `SELECT sum(i) OVER (RANGE UNBOUNDED PRECEDING EXCLUDE GROUP) FROM t`, []string{`EXCLUDE GROUP`}},
		{"no others exclusion", `SELECT sum(i) OVER (ROWS UNBOUNDED PRECEDING EXCLUDE NO OTHERS) FROM t`, []string{`EXCLUDE NO OTHERS`}},
		{"default insert", `INSERT INTO t DEFAULT VALUES RETURNING i`, []string{`DEFAULT VALUES RETURNING`}},
		{"index metadata", `CREATE INDEX i ON t ((a + 1) COLLATE "C" s.ops (distance = 2) DESC NULLS LAST)`, []string{`COLLATE "C" "s"."ops"`, `("distance" = 2) DESC NULLS LAST`}},
		{"empty table", `CREATE TABLE t ()`, []string{`CREATE TABLE "t" ()`}},
		{"unlogged table", `CREATE UNLOGGED TABLE t (i int) USING heap`, []string{`CREATE UNLOGGED TABLE`, `USING "heap"`}},
		{"table options order", `CREATE TEMP TABLE t (i int) WITH (fillfactor = 70) ON COMMIT DROP`, []string{`WITH ("fillfactor" = 70) ON COMMIT DROP`}},
		{"typed table", `CREATE TABLE t OF s.typ`, []string{`OF "s"."typ"`}},
		{"partition keys", `CREATE TABLE t (i int) PARTITION BY RANGE (i)`, []string{`PARTITION BY RANGE ("i")`}},
		{"hash bounds", `CREATE TABLE p PARTITION OF t FOR VALUES WITH (MODULUS 8, REMAINDER 3)`, []string{`PARTITION OF "t"`, `MODULUS 8, REMAINDER 3`}},
		{"default bounds", `CREATE TABLE p PARTITION OF t DEFAULT`, []string{`PARTITION OF "t" DEFAULT`}},
		{"deferred trigger", `CREATE CONSTRAINT TRIGGER tr AFTER INSERT ON t INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION f()`, []string{`DEFERRABLE INITIALLY DEFERRED`}},
		{"analyze columns", `ANALYZE VERBOSE s.t (a, b), u (c)`, []string{`ANALYZE (VERBOSE)`, `"s"."t" ("a", "b"), "u" ("c")`}},
		{"analyze options", `ANALYZE (VERBOSE false, BUFFER_USAGE_LIMIT '2MB') t`, []string{`VERBOSE FALSE`, `BUFFER_USAGE_LIMIT '2MB'`}},
		{"vacuum columns", `VACUUM (ANALYZE false, PARALLEL 2) s.t (a)`, []string{`ANALYZE FALSE`, `PARALLEL 2`, `"s"."t" ("a")`}},
		{"sequence options", `CREATE SEQUENCE s AS bigint OWNED BY t.c NO MINVALUE INCREMENT 2 CACHE 5`, []string{`AS BIGINT`, `OWNED BY "t"."c"`, `NO MINVALUE`, `INCREMENT 2`, `CACHE 5`}},
		{"alter sequence", `ALTER SEQUENCE s RESTART 100`, []string{`RESTART 100`}},
		{"deferrable unique column", `CREATE TABLE t (i int UNIQUE DEFERRABLE)`, []string{`UNIQUE DEFERRABLE`}},
		{"nulls not distinct", `CREATE TABLE t (i int UNIQUE NULLS NOT DISTINCT)`, []string{`UNIQUE NULLS NOT DISTINCT`}},
		{"any array", `SELECT a = ANY('{1,2}') FROM t`, []string{`= ANY('{1,2}')`}},
		{"show variable", `SHOW datestyle`, []string{`SHOW "datestyle"`}},
		{"drop trigger", `DROP TRIGGER tr ON t`, []string{`DROP TRIGGER "tr" ON "t"`}},
		{"create tablespace", `CREATE TABLESPACE ts LOCATION '/x' WITH (seq_page_cost = 2)`, []string{`LOCATION '/x'`, `("seq_page_cost" = 2)`}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got := restoreString(t, mustParseOne(t, tc.sql))
			for _, part := range tc.parts {
				if !strings.Contains(got, part) {
					t.Errorf("Restore omitted %q: %s", part, got)
				}
			}
		})
	}
}

func TestDatabaseRestoreValidationDoesNotWrite(t *testing.T) {
	for _, stmt := range []ast.StmtNode{
		&ast.CreateDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{{Tp: ast.DatabaseOptionOwner, Value: "app"}, nil}},
		&ast.CreateDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{{Tp: ast.DatabaseOptionConnectionLimit, Value: "invalid"}}},
		&ast.AlterDatabaseStmt{Name: lex.Ident{Name: "d"}, Options: []*ast.DatabaseOption{{}}},
		&ast.AlterDatabaseStmt{Name: lex.Ident{Name: "d"}, RenameTo: lex.Ident{Name: "other"}, Tablespace: lex.Ident{Name: "ts"}},
	} {
		var out strings.Builder
		if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil || out.Len() != 0 {
			t.Fatalf("invalid database AST wrote %q with error %v", out.String(), err)
		}
	}
}

func TestRoleConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql            string
		create, role, option bool
	}{
		{name: "create role empty", sql: `CREATE ROLE "É"`, create: true, role: true},
		{name: "create user empty", sql: `CREATE USER "É"`, create: true},
		{name: "create role with", sql: `CREATE ROLE "É" WITH LOGIN`, create: true, role: true, option: true},
		{name: "create user without with", sql: `CREATE USER "É" LOGIN`, create: true, option: true},
		{name: "alter role empty", sql: `ALTER ROLE "É"`, role: true},
		{name: "alter role with", sql: `ALTER ROLE "É" WITH LOGIN`, role: true, option: true},
		{name: "alter role without with", sql: `ALTER ROLE "É" LOGIN`, role: true, option: true},
		{name: "alter user with", sql: `ALTER USER "É" WITH LOGIN`, option: true},
		{name: "alter user without with", sql: `ALTER USER "É" LOGIN`, option: true},
		{name: "alter group with", sql: `ALTER GROUP "É" WITH LOGIN`, role: true, option: true},
		{name: "alter group without with", sql: `ALTER GROUP "É" LOGIN`, role: true, option: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var role *ast.RoleSpec
			var specs []*ast.UserSpec
			var options *ast.List
			if tc.create {
				n, ok := stmt.(*ast.CreateUserStmt)
				if !ok || n.IsCreateRole != tc.role || n.IfNotExists || n.TslOptions != nil || n.ResourceOptions != nil || n.PasswordOrLockOptions != nil {
					t.Fatalf("create role storage = %#v", stmt)
				}
				role, specs, options = n.Role, n.Specs, n.RoleOptions
			} else {
				n, ok := stmt.(*ast.AlterUserStmt)
				if !ok || n.IsAlterRole != tc.role || n.IfExists || n.CurrentAuth != nil {
					t.Fatalf("alter role storage = %#v", stmt)
				}
				role, specs, options = n.Role, n.Specs, n.RoleOptions
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("role root span = %q, want %q (%v)", raw, tc.sql, err)
			}
			if role == nil || role.Roletype != int(ast.ROLESPEC_CSTRING) || role.Rolename.Name != "É" || len(specs) != 1 || specs[0].User == nil || specs[0].User.Username != "É" || specs[0].IsRole != tc.role || specs[0].Role != nil || specs[0].AuthOpt != nil {
				t.Fatalf("role/spec storage = %#v/%#v", role, specs)
			}
			if raw, err := role.Rolename.Span.Slice(sql); err != nil || raw != `"É"` {
				t.Fatalf("role name span = %q (%v)", raw, err)
			}
			if (options != nil) != tc.option {
				t.Fatalf("role options nilness = %#v", options)
			}
			if tc.option {
				if len(options.Items) != 1 {
					t.Fatal("role option count changed")
				}
				d := options.Items[0].(*ast.DefElem)
				if d.Defname != "canlogin" || !reflect.DeepEqual(d.Arg, &ast.Boolean{Boolval: true}) || d.Location != -1 {
					t.Fatalf("LOGIN option = %#v", d)
				}
			}
			before := restoreString(t, stmt)
			if _, err := p.ParseOneStmt("ALTER ROLE r WITH PASSWORD"); err == nil {
				t.Fatal("accepted missing password")
			}
			if _, err := p.ParseOneStmt("CREATE USER later"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, stmt) != before {
				t.Fatal("parser reuse changed role statement")
			}
		})
	}
	for _, tc := range []struct {
		name, raw, key string
		arg            ast.Node
	}{
		{name: "password", raw: "PASSWORD 'x'", key: "password", arg: &ast.String{Str: "x"}},
		{name: "password null", raw: "PASSWORD NULL", key: "password"},
		{name: "encrypted password", raw: "ENCRYPTED PASSWORD 'x'", key: "password", arg: &ast.String{Str: "x"}},
		{name: "inherit", raw: "INHERIT", key: "inherit", arg: &ast.Boolean{Boolval: true}},
		{name: "connection limit", raw: "CONNECTION LIMIT -1", key: "connectionlimit", arg: &ast.Integer{Ival: -1}},
		{name: "valid until", raw: "VALID UNTIL 'infinity'", key: "validUntil", arg: &ast.String{Str: "infinity"}},
		{name: "superuser", raw: "SUPERUSER", key: "superuser", arg: &ast.Boolean{Boolval: true}},
		{name: "nosuperuser", raw: "NOSUPERUSER", key: "superuser", arg: &ast.Boolean{}},
		{name: "createrole", raw: "CREATEROLE", key: "createrole", arg: &ast.Boolean{Boolval: true}},
		{name: "nocreaterole", raw: "NOCREATEROLE", key: "createrole", arg: &ast.Boolean{}},
		{name: "replication", raw: "REPLICATION", key: "isreplication", arg: &ast.Boolean{Boolval: true}},
		{name: "noreplication", raw: "NOREPLICATION", key: "isreplication", arg: &ast.Boolean{}},
		{name: "createdb", raw: "CREATEDB", key: "createdb", arg: &ast.Boolean{Boolval: true}},
		{name: "nocreatedb", raw: "NOCREATEDB", key: "createdb", arg: &ast.Boolean{}},
		{name: "login", raw: "LOGIN", key: "canlogin", arg: &ast.Boolean{Boolval: true}},
		{name: "nologin", raw: "NOLOGIN", key: "canlogin", arg: &ast.Boolean{}},
		{name: "bypassrls", raw: "BYPASSRLS", key: "bypassrls", arg: &ast.Boolean{Boolval: true}},
		{name: "nobypassrls", raw: "NOBYPASSRLS", key: "bypassrls", arg: &ast.Boolean{}},
		{name: "noinherit", raw: "NOINHERIT", key: "inherit", arg: &ast.Boolean{}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ CREATE ROLE r WITH " + tc.raw
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			create := stmt.(*ast.CreateUserStmt)
			if create.RoleOptions == nil || len(create.RoleOptions.Items) != 1 {
				t.Fatalf("role options = %#v", create.RoleOptions)
			}
			def := create.RoleOptions.Items[0].(*ast.DefElem)
			if def.Defname != tc.key || def.Location != -1 || !reflect.DeepEqual(def.Arg, tc.arg) {
				t.Fatalf("role option = %#v/%#v, want %s/%#v", def, def.Arg, tc.key, tc.arg)
			}
			if raw, err := def.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Fatalf("role option span = %q, want %q (%v)", raw, tc.raw, err)
			}
			wantAuth := (*ast.AuthOption)(nil)
			if tc.key == "password" {
				value := ""
				if s, ok := tc.arg.(*ast.String); ok {
					value = s.Str
				}
				wantAuth = &ast.AuthOption{Password: true, ByAuthString: true, AuthString: value}
			}
			if !reflect.DeepEqual(create.Specs[0].AuthOpt, wantAuth) {
				t.Fatalf("auth projection = %#v, want %#v", create.Specs[0].AuthOpt, wantAuth)
			}
			before := restoreString(t, stmt)
			if _, err := p.ParseOneStmt("CREATE ROLE r WITH badoption"); err == nil {
				t.Fatal("accepted unknown role option")
			}
			if _, err := p.ParseOneStmt("SELECT 1"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, stmt) != before {
				t.Fatal("reuse changed role option")
			}
		})
	}
	t.Run("members order and first password", func(t *testing.T) {
		p := pgparser.New()
		stmt, err := p.ParseOneStmt("ALTER ROLE r WITH LOGIN PASSWORD 'first' PASSWORD 'second' USER a,b")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterUserStmt)
		if n.RoleOptions == nil || len(n.RoleOptions.Items) != 4 || n.CurrentAuth == nil || n.CurrentAuth.AuthString != "first" || n.Specs[0].AuthOpt != nil {
			t.Fatalf("ordered role options = %#v", n)
		}
		members := n.RoleOptions.Items[3].(*ast.DefElem)
		list, ok := members.Arg.(*ast.List)
		if !ok || members.Defname != "rolemembers" || members.Location != -1 || len(list.Items) != 2 || list.Items[0].(*ast.RoleSpec).Rolename.Name != "a" || list.Items[1].(*ast.RoleSpec).Rolename.Name != "b" {
			t.Fatalf("role members = %#v", members)
		}
		count := 0
		_, ok = stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if _, yes := node.(*ast.DefElem); yes {
				count++
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || count != 4 {
			t.Fatalf("role option visitor count = %d (%v)", count, ok)
		}
	})
	for _, tc := range []struct{ name, sql, message string }{
		{name: "unknown option", sql: "CREATE ROLE r WITH unknown_option", message: `unrecognized role option "unknown_option"`},
		{name: "quoted option spelling", sql: `CREATE ROLE r WITH "LOGIN"`, message: `unrecognized role option "LOGIN"`},
		{name: "unencrypted password", sql: "ALTER ROLE r UNENCRYPTED PASSWORD 'x'", message: "UNENCRYPTED PASSWORD is no longer supported"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil || !strings.Contains(err.Error(), tc.message) {
				t.Fatalf("role error = %v, want %s", err, tc.message)
			}
			if _, err := p.ParseOneStmt("CREATE ROLE valid_role"); err != nil {
				t.Fatal(err)
			}
		})
	}
	t.Run("current user role spec", func(t *testing.T) {
		stmt, err := pgparser.New().ParseOneStmt("ALTER ROLE CURRENT_USER WITH LOGIN")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterUserStmt)
		if n.Role == nil || n.Role.Roletype != int(ast.ROLESPEC_CURRENT_USER) || n.Role.Rolename.Name != "" || len(n.Specs) != 1 || n.Specs[0].User.Username != "" {
			t.Fatalf("current user role = %#v", n)
		}
	})
}

func TestViewConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, view, check                 string
		columns                                []string
		replace, recursive, temporary, options bool
		persistence                            byte
	}{
		{name: "plain", sql: "CREATE VIEW v AS SELECT 1", view: "v", persistence: 'p'},
		{name: "replace", sql: "CREATE OR REPLACE VIEW v AS SELECT 1", view: "v", replace: true, persistence: 'p'},
		{name: "quoted columns", sql: `CREATE VIEW "Σ"."View" ("A", "é") AS SELECT 1, 2`, view: "View", columns: []string{"A", "é"}, persistence: 'p'},
		{name: "options", sql: "CREATE VIEW v WITH (security_barrier = true) AS SELECT 1", view: "v", options: true, persistence: 'p'},
		{name: "local check", sql: "CREATE VIEW v AS SELECT 1 WITH LOCAL CHECK OPTION", view: "v", check: "LOCAL", persistence: 'p'},
		{name: "cascaded check", sql: "CREATE VIEW v AS SELECT 1 WITH CASCADED CHECK OPTION", view: "v", check: "CASCADED", persistence: 'p'},
		{name: "default check", sql: "CREATE VIEW v AS SELECT 1 WITH CHECK OPTION", view: "v", check: "CASCADED", persistence: 'p'},
		{name: "temporary", sql: "CREATE TEMP VIEW v AS SELECT 1", view: "v", temporary: true, persistence: 't'},
		{name: "unlogged", sql: "CREATE UNLOGGED VIEW v AS SELECT 1", view: "v", temporary: true, persistence: 'u'},
		{name: "recursive", sql: "CREATE RECURSIVE VIEW v (n) AS SELECT 1", view: "v", recursive: true, columns: []string{"n"}, persistence: 'p'},
		{name: "recursive replace", sql: "CREATE OR REPLACE RECURSIVE VIEW v (n) AS SELECT 1", view: "v", recursive: true, replace: true, columns: []string{"n"}, persistence: 'p'},
		{name: "recursive temporary qualified", sql: `CREATE OR REPLACE TEMPORARY RECURSIVE VIEW "Σ"."View" ("A", "é") WITH (security_barrier = true) AS SELECT 1, 2`, view: "View", recursive: true, replace: true, temporary: true, options: true, columns: []string{"A", "é"}, persistence: 't'},
		{name: "recursive unlogged", sql: "CREATE UNLOGGED RECURSIVE VIEW v (n) AS SELECT 1", view: "v", recursive: true, temporary: true, columns: []string{"n"}, persistence: 'u'},
		{name: "recursive union", sql: "CREATE RECURSIVE VIEW v (n) AS SELECT 1 UNION ALL SELECT n + 1 FROM v WHERE n < 2", view: "v", recursive: true, columns: []string{"n"}, persistence: 'p'},
		{name: "recursive check options", sql: "CREATE RECURSIVE VIEW v (n) WITH (security_barrier = true) AS SELECT 1 WITH LOCAL CHECK OPTION", view: "v", recursive: true, options: true, check: "LOCAL", columns: []string{"n"}, persistence: 'p'},
		{name: "parenthesized query", sql: "CREATE VIEW v AS (SELECT 1)", view: "v", persistence: 'p'},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n, ok := stmt.(*ast.CreateViewStmt)
			if !ok || n.ViewName == nil || n.Select == nil || n.OrReplace != tc.replace || n.Temporary != tc.temporary || n.Algorithm != 0 || n.Security != 0 {
				t.Fatalf("view construction = %#v", stmt)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("view root span = %q (%v)", raw, err)
			}
			parts := n.ViewName.Name.Parts
			if len(parts) == 0 || parts[len(parts)-1].Name != tc.view || n.ViewName.Relpersistence != tc.persistence {
				t.Fatalf("view name/persistence = %#v", n.ViewName)
			}
			for _, ident := range parts {
				if raw, err := ident.Span.Slice(sql); err != nil || raw == "" || raw != ident.Raw {
					t.Fatalf("view name source = %#v/%q (%v)", ident, raw, err)
				}
			}
			if strings.Contains(tc.sql, `"Σ"`) && (len(parts) != 2 || parts[0].Name != "Σ" || parts[0].Quote != lex.QuoteDouble || parts[1].Quote != lex.QuoteDouble) {
				t.Fatalf("qualified view spelling = %#v", parts)
			}
			if len(n.Cols) != len(tc.columns) || (n.Cols == nil) != (tc.columns == nil) {
				t.Fatalf("view columns = %#v, want %#v", n.Cols, tc.columns)
			}
			for i, name := range tc.columns {
				if n.Cols[i].Name != name {
					t.Fatalf("column %d = %#v", i, n.Cols[i])
				}
				if raw, err := n.Cols[i].Span.Slice(sql); err != nil || raw != n.Cols[i].Raw || raw == "" {
					t.Fatalf("column source = %q (%v)", raw, err)
				}
			}
			if (n.WithOptions != nil) != tc.options {
				t.Fatalf("view options nilness = %#v", n.WithOptions)
			}
			if tc.options {
				if len(n.WithOptions.Items) != 1 {
					t.Fatalf("view options = %#v", n.WithOptions)
				}
				d := n.WithOptions.Items[0].(*ast.DefElem)
				if d.Defname != "security_barrier" || d.Arg == nil {
					t.Fatalf("view option = %#v", d)
				}
			}
			wantCheck := tc.check
			if wantCheck == "" {
				wantCheck = "LOCAL"
			}
			if n.HasCheckOption != (tc.check != "") || n.CheckOption.String() != wantCheck {
				t.Fatalf("view check = %v/%s, want %s", n.HasCheckOption, n.CheckOption.String(), wantCheck)
			}
			if tc.recursive {
				query, ok := n.Select.(*ast.SelectStmt)
				if !ok || query.With == nil || query.With.WithClauseCore() == nil || len(query.With.WithClauseCore().CTEs) != 1 {
					t.Fatalf("recursive query = %#v", n.Select)
				}
				cte := query.With.WithClauseCore().CTEs[0].(*ast.CommonTableExpression)
				if !query.With.WithClauseCore().IsRecursive || !reflect.DeepEqual(cte.Name, parts[len(parts)-1]) || !reflect.DeepEqual(cte.Columns, n.Cols) || cte.Query == nil {
					t.Fatalf("recursive CTE = %#v", cte)
				}
				if raw, err := cte.Query.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, "SELECT ") {
					t.Fatalf("recursive body span = %q (%v)", raw, err)
				}
				expectedCTE := &ast.CommonTableExpression{}
				expectedCTE.Name, expectedCTE.Columns, expectedCTE.Query = parts[len(parts)-1], cte.Columns, cte.Query
				with := &ast.WithClause{}
				with.CTEs, with.IsRecursive = []ast.CTENode{expectedCTE}, true
				fields := &ast.FieldList{}
				for _, col := range cte.Columns {
					ref := &ast.ColumnNameExpr{}
					ref.Name = ast.QualifiedName{Parts: []lex.Ident{col}, Span: col.Span}
					ref.SetSpan(loc.InvalidSpan())
					item := &ast.SelectItem{Expr: ref, Alias: lex.Ident{Span: loc.InvalidSpan()}}
					item.SetSpan(loc.InvalidSpan())
					fields.Items = append(fields.Items, item)
				}
				source := &ast.TableName{}
				source.Name = ast.QualifiedName{Parts: []lex.Ident{cte.Name}, Span: cte.Name.Span}
				source.SetSpan(source.Name.Span)
				table := &ast.TableSource{}
				table.Source, table.Alias = source, lex.Ident{Span: loc.InvalidSpan()}
				table.SetSpan(loc.InvalidSpan())
				from := &ast.FromClause{}
				from.Table = table
				from.SetSpan(table.Span())
				expected := &ast.SelectStmt{SelectStmtOpts: &ast.SelectStmtOpts{}}
				expected.With, expected.From, expected.Fields = with, from, fields
				if !reflect.DeepEqual(query, expected) {
					t.Fatalf("recursive synthetic nodes/raw span storage changed: %#v", query)
				}
				actualSource := query.From.FromClauseCore().Table.(*ast.TableSource).Source.(*ast.TableName)
				if actualSource == n.ViewName || &actualSource.Name.Parts[0] == &n.ViewName.Name.Parts[0] || &cte.Columns[0] == &n.Cols[0] {
					t.Fatal("recursive view child or column ownership changed")
				}
			}
			count := 0
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if _, yes := node.(*ast.TableName); yes {
					count++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || count < 1 {
				t.Fatalf("view visitor = %d/%v", count, ok)
			}
			before := restoreString(t, stmt)
			if _, err := p.ParseOneStmt("CREATE RECURSIVE VIEW v AS SELECT 1"); err == nil {
				t.Fatal("accepted recursive view without columns")
			}
			if _, err := p.ParseOneStmt("CREATE VIEW later AS SELECT 9"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, stmt) != before {
				t.Fatal("parser reuse changed retained view")
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "missing recursive columns", sql: "CREATE RECURSIVE VIEW v AS SELECT 1"},
		{name: "empty recursive columns", sql: "CREATE RECURSIVE VIEW v () AS SELECT 1"},
		{name: "missing view query", sql: "CREATE OR REPLACE VIEW v AS"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("CREATE RECURSIVE VIEW valid (n) AS SELECT 1"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestDropConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		kind, targets, concrete string
		objectType              ast.ObjectType
		names                   [][]string
		sourced                 bool
	}{
		{kind: "TABLE", targets: `"Σ"."A", "é"`, concrete: "table", names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "SEQUENCE", targets: `"Σ"."A", "é"`, concrete: "sequence", names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "VIEW", targets: `"Σ"."A", "é"`, concrete: "view", names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "INDEX", targets: `"Σ"."A", "é"`, concrete: "index", names: [][]string{{"Σ", "A"}}, sourced: true},
		{kind: "MATERIALIZED VIEW", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_MATVIEW, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "FOREIGN TABLE", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_FOREIGN_TABLE, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "COLLATION", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_COLLATION, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "CONVERSION", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_CONVERSION, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "STATISTICS", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_STATISTIC_EXT, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "TEXT SEARCH PARSER", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_TSPARSER, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "TEXT SEARCH DICTIONARY", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_TSDICTIONARY, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "TEXT SEARCH TEMPLATE", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_TSTEMPLATE, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "TEXT SEARCH CONFIGURATION", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_TSCONFIGURATION, names: [][]string{{"Σ", "A"}, {"é"}}, sourced: true},
		{kind: "ACCESS METHOD", targets: `"A", "é"`, objectType: ast.OBJECT_ACCESS_METHOD, names: [][]string{{"A"}, {"é"}}, sourced: true},
		{kind: "TYPE", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_TYPE, names: [][]string{{"Σ", "A"}, {"é"}}},
		{kind: "DOMAIN", targets: `"Σ"."A", "é"`, objectType: ast.OBJECT_DOMAIN, names: [][]string{{"Σ", "A"}, {"é"}}},
		{kind: "SCHEMA", targets: `"A", "é"`, objectType: ast.OBJECT_SCHEMA, names: [][]string{{"A"}, {"é"}}},
		{kind: "EXTENSION", targets: `"A", "é"`, objectType: ast.OBJECT_EXTENSION, names: [][]string{{"A"}, {"é"}}},
		{kind: "PUBLICATION", targets: `"A", "é"`, objectType: ast.OBJECT_PUBLICATION, names: [][]string{{"A"}, {"é"}}},
		{kind: "FOREIGN DATA WRAPPER", targets: `"A", "é"`, objectType: ast.OBJECT_FDW, names: [][]string{{"A"}, {"é"}}},
		{kind: "LANGUAGE", targets: `"é"`, objectType: ast.OBJECT_LANGUAGE, names: [][]string{{"é"}}},
		{kind: "EVENT TRIGGER", targets: `"é"`, objectType: ast.OBJECT_EVENT_TRIGGER, names: [][]string{{"é"}}},
		{kind: "TRIGGER", targets: `"Trig" ON "Σ"."A"`, concrete: "trigger", names: [][]string{{"Trig"}, {"Σ", "A"}}},
		{kind: "POLICY", targets: `"Policy" ON "Σ"."A"`, objectType: ast.OBJECT_POLICY, names: [][]string{{"Σ", "A"}}},
		{kind: "RULE", targets: `"Rule" ON "Σ"."A"`, objectType: ast.OBJECT_RULE, names: [][]string{{"Σ", "A"}}},
	} {
		for _, missing := range []bool{false, true} {
			label, exists := tc.kind+" plain", ""
			if missing {
				label, exists = tc.kind+" exists", "IF EXISTS "
			}
			t.Run(label, func(t *testing.T) {
				p := pgparser.New()
				body := "DROP " + tc.kind + " " + exists + tc.targets + " CASCADE"
				sql := "/*é*/ " + body
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var objects []*ast.TableName
				switch tc.concrete {
				case "table", "view":
					n, ok := stmt.(*ast.DropTableStmt)
					if !ok || n.IfExists != missing || n.IsView != (tc.concrete == "view") {
						t.Fatalf("drop table/view = %#v", stmt)
					}
					objects = n.Tables
				case "sequence":
					n, ok := stmt.(*ast.DropSequenceStmt)
					if !ok || n.IfExists != missing {
						t.Fatalf("drop sequence = %#v", stmt)
					}
					objects = n.Names
				case "index":
					n, ok := stmt.(*ast.DropIndexStmt)
					if !ok || n.IfExists != missing || n.Concurrently || n.Table != nil {
						t.Fatalf("drop index = %#v", stmt)
					}
					objects = []*ast.TableName{{}}
					objects[0].Name = n.IndexName
				case "trigger":
					n, ok := stmt.(*ast.DropTriggerStmt)
					if !ok || n.IfExists != missing || n.Name == nil || n.Table == nil || n.Name == n.Table {
						t.Fatalf("drop trigger = %#v", stmt)
					}
					objects = []*ast.TableName{n.Name, n.Table}
				default:
					n, ok := stmt.(*ast.DropStmt)
					if !ok || n.RemoveType != int(tc.objectType) || n.Behavior != int(ast.DROP_CASCADE) || n.Missing_ok != missing || n.Concurrent {
						t.Fatalf("generic drop = %#v", stmt)
					}
					objects = n.Objects
				}
				if raw, err := stmt.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("drop span = %q (%v)", raw, err)
				}
				if len(objects) != len(tc.names) {
					t.Fatalf("drop targets = %#v, want %#v", objects, tc.names)
				}
				for i, object := range objects {
					if object == nil || len(object.Name.Parts) != len(tc.names[i]) {
						t.Fatalf("drop name = %#v", object)
					}
					for j, part := range object.Name.Parts {
						if part.Name != tc.names[i][j] {
							t.Fatalf("drop name order = %#v, want %#v", objects, tc.names)
						}
						if tc.sourced {
							if raw, err := part.Span.Slice(sql); err != nil || raw == "" || raw != part.Raw || part.Quote != lex.QuoteDouble {
								t.Fatalf("drop source name = %#v/%q (%v)", part, raw, err)
							}
						} else if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
							t.Fatalf("synthetic drop name storage = %#v", part)
						}
					}
					if i > 0 && object == objects[i-1] {
						t.Fatal("drop targets share node ownership")
					}
				}
				wantSeen := len(objects)
				if tc.concrete == "index" {
					wantSeen = 0
				}
				if tc.concrete == "trigger" {
					wantSeen = 1
				}
				seen := 0
				if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if _, yes := node.(*ast.TableName); yes {
						if tc.concrete == "trigger" && node != objects[0] {
							t.Fatal("drop trigger visitor changed its name-only traversal")
						}
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != wantSeen {
					t.Fatalf("drop visitor = %d/%v", seen, ok)
				}
				var first strings.Builder
				restoreErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &first))
				if restoreErr != nil || first.String() != body {
					t.Fatalf("drop Restore = %q/%v, want %q", first.String(), restoreErr, body)
				}
				if _, err := p.ParseOneStmt(first.String()); err != nil {
					t.Fatalf("restored drop: %v", err)
				}
				if _, err := p.ParseOneStmt("DROP TABLE"); err == nil {
					t.Fatal("accepted missing drop target")
				}
				if _, err := p.ParseOneStmt("DROP TABLE later"); err != nil {
					t.Fatal(err)
				}
				var after strings.Builder
				afterErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
				if after.String() != first.String() || (afterErr == nil) != (restoreErr == nil) {
					t.Fatal("parser reuse changed retained drop")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql            string
		specialized, missing bool
		behavior             int
		objects              int
	}{
		{name: "concurrent simple", sql: `DROP INDEX CONCURRENTLY "é"`, specialized: true},
		{name: "concurrent simple exists", sql: `DROP INDEX CONCURRENTLY IF EXISTS "é"`, specialized: true, missing: true},
		{name: "concurrent explicit restrict", sql: `DROP INDEX CONCURRENTLY "é" RESTRICT`, objects: 1},
		{name: "concurrent explicit cascade", sql: `DROP INDEX CONCURRENTLY IF EXISTS "é" CASCADE`, missing: true, behavior: 1, objects: 1},
		{name: "concurrent qualified", sql: `DROP INDEX CONCURRENTLY "Σ"."é"`, objects: 1},
		{name: "concurrent multiple", sql: `DROP INDEX CONCURRENTLY IF EXISTS "A", "é"`, missing: true, objects: 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			if tc.specialized {
				n, ok := stmt.(*ast.DropIndexStmt)
				if !ok || !n.Concurrently || n.IfExists != tc.missing || n.Table != nil || len(n.IndexName.Parts) != 1 || n.IndexName.Parts[0].Name != "é" || n.IndexName.Parts[0].Raw != `"é"` || n.IndexName.Parts[0].Quote != lex.QuoteDouble {
					t.Fatalf("concurrent specialized index = %#v", stmt)
				}
				if raw, err := n.IndexName.Parts[0].Span.Slice(tc.sql); err != nil || raw != `"é"` {
					t.Fatalf("concurrent index span = %q/%v", raw, err)
				}
				if got := restoreString(t, stmt); got != tc.sql {
					t.Fatalf("concurrent Restore = %q, want %q", got, tc.sql)
				}
			} else {
				n, ok := stmt.(*ast.DropStmt)
				if !ok || !n.Concurrent || n.Missing_ok != tc.missing || n.RemoveType != int(ast.OBJECT_INDEX) || n.Behavior != tc.behavior || len(n.Objects) != tc.objects {
					t.Fatalf("concurrent generic index = %#v", stmt)
				}
				for _, object := range n.Objects {
					for _, part := range object.Name.Parts {
						if part.Raw != "" || part.Span != (loc.Span{}) || part.Quote != lex.QuoteUnquoted {
							t.Fatalf("concurrent generic name metadata = %#v", part)
						}
					}
				}
				if got, want := restoreString(t, n), tc.sql; got != want {
					t.Fatalf("concurrent generic Restore = %q, want %q", got, want)
				}
			}
			if raw, err := stmt.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("concurrent root = %q/%v", raw, err)
			}
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid missing target", sql: "DROP TABLE"},
		{name: "invalid incomplete exists", sql: "DROP VIEW IF EXISTS"},
		{name: "invalid missing trigger table", sql: "DROP TRIGGER t ON"},
		{name: "invalid concurrent target", sql: "DROP INDEX CONCURRENTLY IF EXISTS"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("DROP INDEX CONCURRENTLY valid"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestVacuumConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		sql   string
		names []string
	}{
		{sql: "VACUUM"},
		{sql: "VACUUM FULL", names: []string{"full"}},
		{sql: "VACUUM FREEZE", names: []string{"freeze"}},
		{sql: "VACUUM VERBOSE", names: []string{"verbose"}},
		{sql: "VACUUM ANALYZE", names: []string{"analyze"}},
		{sql: "VACUUM FULL FREEZE", names: []string{"full", "freeze"}},
		{sql: "VACUUM FULL VERBOSE", names: []string{"full", "verbose"}},
		{sql: "VACUUM FULL ANALYZE", names: []string{"full", "analyze"}},
		{sql: "VACUUM FREEZE VERBOSE", names: []string{"freeze", "verbose"}},
		{sql: "VACUUM FREEZE ANALYZE", names: []string{"freeze", "analyze"}},
		{sql: "VACUUM VERBOSE ANALYZE", names: []string{"verbose", "analyze"}},
		{sql: "VACUUM FULL FREEZE VERBOSE", names: []string{"full", "freeze", "verbose"}},
		{sql: "VACUUM FULL FREEZE ANALYZE", names: []string{"full", "freeze", "analyze"}},
		{sql: "VACUUM FULL VERBOSE ANALYZE", names: []string{"full", "verbose", "analyze"}},
		{sql: "VACUUM FREEZE VERBOSE ANALYZE", names: []string{"freeze", "verbose", "analyze"}},
		{sql: "VACUUM FULL FREEZE VERBOSE ANALYZE", names: []string{"full", "freeze", "verbose", "analyze"}},
		{sql: "ANALYZE"},
		{sql: "ANALYZE VERBOSE", names: []string{"verbose"}},
		{sql: "ANALYSE"},
		{sql: "ANALYSE VERBOSE", names: []string{"verbose"}},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var options, relations *ast.List
			if strings.HasPrefix(tc.sql, "VACUUM") {
				n, ok := stmt.(*ast.VacuumStmt)
				if !ok {
					t.Fatalf("VACUUM = %T", stmt)
				}
				options, relations = n.Options, n.Relations
			} else {
				n, ok := stmt.(*ast.AnalyzeTableStmt)
				if !ok {
					t.Fatalf("ANALYZE = %T", stmt)
				}
				options, relations = n.Options, n.Relations
			}
			var expected *ast.List
			if tc.names != nil {
				expected = &ast.List{}
				for _, name := range tc.names {
					expected.Items = append(expected.Items, &ast.DefElem{Defname: name, Location: -1})
				}
			}
			if relations != nil || !reflect.DeepEqual(options, expected) {
				t.Fatalf("legacy option order/nilness/raw node storage = %#v, want %#v", options, expected)
			}
			if raw, err := stmt.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("legacy root span = %q/%v", raw, err)
			}
			seen := 0
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if _, yes := node.(*ast.DefElem); yes {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != len(tc.names) {
				t.Fatalf("legacy options Visitor = %d/%v", seen, ok)
			}
			before := restoreString(t, stmt)
			if _, err := p.ParseOneStmt("VACUUM ("); err == nil {
				t.Fatal("accepted incomplete VACUUM")
			}
			if _, err := p.ParseOneStmt("ANALYZE later"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, stmt) != before || !reflect.DeepEqual(options, expected) {
				t.Fatal("parser reuse changed retained legacy options")
			}
		})
	}
	for _, tc := range []struct {
		name, sql, option, arg, kind string
		analyze                      bool
	}{
		{name: "vacuum explicit absent arg", sql: "VACUUM (VERBOSE)", option: "verbose"},
		{name: "vacuum explicit true", sql: "VACUUM (ANALYZE true)", option: "analyze", arg: "true", kind: "string"},
		{name: "vacuum explicit false", sql: "VACUUM (VERBOSE false)", option: "verbose", arg: "false", kind: "string"},
		{name: "vacuum explicit on", sql: "VACUUM (VERBOSE on)", option: "verbose", arg: "on", kind: "string"},
		{name: "vacuum explicit quoted", sql: "VACUUM (FORMAT 'é')", option: "format", arg: "é", kind: "string"},
		{name: "vacuum explicit default", sql: "VACUUM (FORMAT DEFAULT)", option: "format", arg: "default", kind: "string"},
		{name: "vacuum explicit integer", sql: "VACUUM (PARALLEL -2)", option: "parallel", arg: "-2", kind: "integer"},
		{name: "vacuum explicit float", sql: "VACUUM (cost 1.25)", option: "cost", arg: "1.25", kind: "float"},
		{name: "vacuum explicit star", sql: "VACUUM (x *)", option: "x", kind: "star"},
		{name: "vacuum explicit list", sql: "VACUUM (x ('a', 'é'))", option: "x", kind: "list"},
		{name: "analyze explicit verbose", sql: "ANALYZE (VERBOSE false)", option: "verbose", arg: "false", kind: "string", analyze: true},
		{name: "analyse explicit default", sql: "ANALYSE (FORMAT DEFAULT)", option: "format", arg: "default", kind: "string", analyze: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var options *ast.List
			if tc.analyze {
				n, ok := stmt.(*ast.AnalyzeTableStmt)
				if !ok || n.Relations != nil {
					t.Fatalf("explicit ANALYZE = %#v", stmt)
				}
				options = n.Options
			} else {
				n, ok := stmt.(*ast.VacuumStmt)
				if !ok || n.Relations != nil {
					t.Fatalf("explicit VACUUM = %#v", stmt)
				}
				options = n.Options
			}
			if options == nil || len(options.Items) != 1 {
				t.Fatalf("explicit utility options = %#v", options)
			}
			d := options.Items[0].(*ast.DefElem)
			if d.Defname != tc.option || d.Location != 0 || d.Defnamespace != "" || d.Defaction != 0 {
				t.Fatalf("explicit option fields = %#v", d)
			}
			if raw, err := d.Span().Slice(tc.sql); err != nil || raw == "" || !strings.HasPrefix(strings.ToLower(raw), tc.option) {
				t.Fatalf("explicit option span = %q/%v", raw, err)
			}
			switch tc.kind {
			case "":
				if d.Arg != nil {
					t.Fatalf("absent utility arg = %#v", d.Arg)
				}
			case "string":
				v, ok := d.Arg.(*ast.String)
				if !ok || v.Str != tc.arg {
					t.Fatalf("string utility arg = %#v", d.Arg)
				}
			case "integer":
				v, ok := d.Arg.(*ast.Integer)
				if !ok || v.Ival != -2 {
					t.Fatalf("integer utility arg = %#v", d.Arg)
				}
			case "float":
				v, ok := d.Arg.(*ast.Float)
				if !ok || v.Fval != tc.arg {
					t.Fatalf("float utility arg = %#v", d.Arg)
				}
			case "star":
				if _, ok := d.Arg.(*ast.A_Star); !ok {
					t.Fatalf("star utility arg = %#v", d.Arg)
				}
			case "list":
				v, ok := d.Arg.(*ast.List)
				if !ok || len(v.Items) != 2 || v.Items[0].(*ast.String).Str != "a" || v.Items[1].(*ast.String).Str != "é" {
					t.Fatalf("list utility arg = %#v", d.Arg)
				}
			}
			if d.Arg != nil && tc.kind != "list" {
				if raw, err := d.Arg.Span().Slice(tc.sql); err != nil || raw == "" {
					t.Fatalf("utility arg source = %q/%v", raw, err)
				}
			}
			_ = restoreString(t, stmt)
		})
	}
	for _, tc := range []struct {
		name, sql string
		analyze   bool
	}{
		{name: "vacuum relations columns", sql: `VACUUM FULL "Σ"."A" ("é", n), b`},
		{name: "analyze relations columns", sql: `ANALYZE VERBOSE "Σ"."A" ("é", n), b`, analyze: true},
		{name: "vacuum explicit duplicate options", sql: `VACUUM (VERBOSE false, VERBOSE true) "Σ"."A" ("é", n), b`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var relations, options *ast.List
			if tc.analyze {
				n := stmt.(*ast.AnalyzeTableStmt)
				relations, options = n.Relations, n.Options
			} else {
				n := stmt.(*ast.VacuumStmt)
				relations, options = n.Relations, n.Options
			}
			if relations == nil || len(relations.Items) != 2 {
				t.Fatalf("maintenance relations = %#v", relations)
			}
			first, second := relations.Items[0].(*ast.VacuumRelation), relations.Items[1].(*ast.VacuumRelation)
			if first == second || first.Relation == second.Relation || first.Oid != 0 || second.Oid != 0 || first.VaCols == nil || second.VaCols != nil || len(first.VaCols.Items) != 2 {
				t.Fatalf("maintenance relation fields = %#v/%#v", first, second)
			}
			if len(first.Relation.Name.Parts) != 2 || first.Relation.Name.Parts[0].Name != "Σ" || first.Relation.Name.Parts[1].Name != "A" || second.Relation.Name.Parts[0].Name != "b" {
				t.Fatalf("maintenance names = %#v/%#v", first.Relation, second.Relation)
			}
			for _, relation := range []*ast.VacuumRelation{first, second} {
				for _, part := range relation.Relation.Name.Parts {
					if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("maintenance synthetic name = %#v", part)
					}
				}
				if raw, err := relation.Span().Slice(tc.sql); err != nil || raw == "" {
					t.Fatalf("maintenance relation span = %q/%v", raw, err)
				}
			}
			for i, name := range []string{"é", "n"} {
				col := first.VaCols.Items[i].(*ast.String)
				if col.Str != name {
					t.Fatalf("maintenance column order = %#v", first.VaCols)
				}
				if raw, err := col.Span().Slice(tc.sql); err != nil || raw == "" {
					t.Fatalf("maintenance column span = %q/%v", raw, err)
				}
			}
			if strings.Contains(tc.sql, "false,") {
				if len(options.Items) != 2 || options.Items[0].(*ast.DefElem).Arg.(*ast.String).Str != "false" || options.Items[1].(*ast.DefElem).Arg.(*ast.String).Str != "true" {
					t.Fatalf("duplicate option order = %#v", options)
				}
			}
			seen := 0
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if _, yes := node.(*ast.VacuumRelation); yes {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
				t.Fatalf("relation Visitor = %d/%v", seen, ok)
			}
			_ = restoreString(t, stmt)
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "shared explain options", sql: "EXPLAIN (ANALYZE false, FORMAT DEFAULT) SELECT 1"},
		{name: "shared copy options", sql: "COPY t TO STDOUT WITH (FORMAT 'csv')"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			_ = restoreString(t, stmt)
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid option order", sql: "VACUUM VERBOSE FULL"},
		{name: "invalid option list", sql: "VACUUM (VERBOSE,)"},
		{name: "invalid analyze query", sql: "ANALYZE ("},
		{name: "invalid columns", sql: "VACUUM t ()"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("VACUUM FULL FREEZE VERBOSE ANALYZE valid"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestConstraintConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, def, space    string
		kind                ast.ColumnOptionType
		nulls, stored, expr bool
		generated           byte
		sequence            bool
	}{
		{name: "column not null", def: "NOT NULL", kind: ast.ColumnOptionNotNull},
		{name: "column null", def: "NULL", kind: ast.ColumnOptionNull},
		{name: "column unique", def: "UNIQUE", kind: ast.ColumnOptionUniqKey},
		{name: "column unique nulls", def: "UNIQUE NULLS NOT DISTINCT", kind: ast.ColumnOptionUniqKey, nulls: true},
		{name: "column unique options", def: `UNIQUE WITH (fillfactor=70) USING INDEX TABLESPACE "Space"`, space: "Space", kind: ast.ColumnOptionUniqKey},
		{name: "column primary", def: "PRIMARY KEY", kind: ast.ColumnOptionPrimaryKey},
		{name: "column primary options", def: `PRIMARY KEY WITH (fillfactor=70) USING INDEX TABLESPACE "Space"`, space: "Space", kind: ast.ColumnOptionPrimaryKey},
		{name: "column check", def: "CHECK (a > 0)", kind: ast.ColumnOptionCheck, expr: true},
		{name: "column no inherit", def: "CHECK (a > 0) NO INHERIT", kind: ast.ColumnOptionCheck, expr: true},
		{name: "column default", def: "DEFAULT 7", kind: ast.ColumnOptionDefaultValue, expr: true},
		{name: "column identity always", def: "GENERATED ALWAYS AS IDENTITY", kind: ast.ColumnOptionIdentity, generated: 'a'},
		{name: "column identity default", def: "GENERATED BY DEFAULT AS IDENTITY", kind: ast.ColumnOptionIdentity, generated: 'd'},
		{name: "column identity options", def: "GENERATED ALWAYS AS IDENTITY (START WITH 5 INCREMENT BY 2)", kind: ast.ColumnOptionIdentity, generated: 'a', sequence: true},
		{name: "column generated always", def: "GENERATED ALWAYS AS (a + 1) STORED", kind: ast.ColumnOptionGenerated, stored: true, expr: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "CREATE TABLE t (a int " + tc.def + ")"
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			column := stmt.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
			if len(column.Options) != 1 {
				t.Fatalf("column options = %#v", column.Options)
			}
			o := column.Options[0]
			if o.Tp != tc.kind || o.NullsNotDistinct != tc.nulls || o.Stored != tc.stored || (o.Expr != nil) != tc.expr || o.GeneratedWhen != tc.generated || (o.SequenceOptions != nil) != tc.sequence || o.Refer != nil || o.Options != nil || o.StrValue != tc.space {
				t.Fatalf("column projection = %#v", o)
			}
			if raw, err := o.Span().Slice(sql); err != nil || raw != tc.def {
				t.Fatalf("column option span = %q/%v", raw, err)
			}
			if tc.sequence {
				if len(o.SequenceOptions.Items) != 2 || o.SequenceOptions.Items[0].(*ast.DefElem).Defname != "start" || o.SequenceOptions.Items[1].(*ast.DefElem).Defname != "increment" {
					t.Fatalf("identity option order = %#v", o.SequenceOptions)
				}
			}
			seenExpr, seenSequence := false, 0
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == o.Expr {
					seenExpr = true
				}
				if _, yes := node.(*ast.DefElem); yes {
					seenSequence++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seenExpr != tc.expr || seenSequence != 0 {
				t.Fatalf("column Visitor = %v/%d/%v", seenExpr, seenSequence, ok)
			}
			before := restoreString(t, stmt)
			if strings.Contains(before, "fillfactor") || strings.Contains(before, `USING INDEX TABLESPACE "Space"`) != (tc.space != "") || strings.Contains(before, "NO INHERIT") != strings.Contains(tc.def, "NO INHERIT") {
				t.Fatalf("column options: %s", before)
			}
			if _, err := p.ParseOneStmt("CREATE TABLE broken (a int DEFAULT)"); err == nil {
				t.Fatal("accepted missing default")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE later (a int)"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, stmt) != before {
				t.Fatal("parser reuse changed retained column")
			}
		})
	}
	for _, tc := range []struct {
		name, def                             string
		kind                                  ast.ConstraintType
		keys                                  int
		nulls, expr, index, include, excluded bool
	}{
		{name: "unique", def: `UNIQUE NULLS NOT DISTINCT (a, b) INCLUDE ("é") WITH (fillfactor=70) USING INDEX TABLESPACE "Space"`, kind: ast.ConstraintUniq, keys: 2, nulls: true, include: true},
		{name: "unique existing", def: `UNIQUE USING INDEX "Idx"`, kind: ast.ConstraintUniq, index: true},
		{name: "primary", def: `PRIMARY KEY (a, b) INCLUDE ("é") WITH (fillfactor=70) USING INDEX TABLESPACE "Space"`, kind: ast.ConstraintPrimaryKey, keys: 2, include: true},
		{name: "primary existing", def: `PRIMARY KEY USING INDEX "Idx"`, kind: ast.ConstraintPrimaryKey, index: true},
		{name: "check", def: "CHECK (a > 0)", kind: ast.ConstraintCheck, expr: true},
		{name: "foreign", def: "FOREIGN KEY (a, b) REFERENCES parent (x, y)", kind: ast.ConstraintForeignKey, keys: 2},
		{name: "exclude", def: `EXCLUDE USING gist (a WITH =) INCLUDE ("é") WITH (fillfactor=70) USING INDEX TABLESPACE "Space" WHERE (a > 0)`, kind: ast.ConstraintExclude, keys: 1, include: true, excluded: true},
	} {
		for _, attr := range []struct {
			name, sql                            string
			deferable, deferred, skip, noInherit bool
		}{
			{name: "default"},
			{name: "deferrable", sql: " DEFERRABLE", deferable: true},
			{name: "not deferrable", sql: " NOT DEFERRABLE"},
			{name: "initially deferred", sql: " INITIALLY DEFERRED", deferable: true, deferred: true},
			{name: "initially immediate", sql: " INITIALLY IMMEDIATE"},
			{name: "not valid", sql: " NOT VALID", skip: true},
			{name: "no inherit", sql: " NO INHERIT", noInherit: true},
			{name: "conflicting flags", sql: " DEFERRABLE INITIALLY DEFERRED NOT VALID NO INHERIT", deferable: true, deferred: true, skip: true, noInherit: true},
		} {
			t.Run(tc.name+" "+attr.name, func(t *testing.T) {
				p := pgparser.New()
				body := `CONSTRAINT "C" ` + tc.def + attr.sql
				sql := `/*é*/ CREATE TABLE "T" (a int, b int, ` + body + ")"
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				table := stmt.(*ast.CreateTableStmt)
				if len(table.Constraints) != 1 {
					t.Fatalf("table constraints = %#v", table.Constraints)
				}
				c := table.Constraints[0].(*ast.Constraint)
				if c.Tp != tc.kind || len(c.Keys) != tc.keys || c.NullsNotDistinct != tc.nulls || (c.Expr != nil) != tc.expr || c.Deferrable != attr.deferable || c.InitDeferred != attr.deferred || c.SkipValidation != attr.skip || c.InitiallyValid == attr.skip || c.NoInherit != attr.noInherit || c.Option != nil || c.Options != nil || (c.AccessMethod != "") != tc.excluded || (c.WhereClause != nil) != tc.excluded || (c.ExclusionOptions != nil) != tc.excluded || c.GeneratedWhen != 0 {
					t.Fatalf("table constraint fields = %#v", c)
				}
				if raw, err := c.Span().Slice(sql); err != nil || raw != tc.def+attr.sql {
					t.Fatalf("table constraint span = %q/%v", raw, err)
				}
				if c.Name.Name != "C" || c.Name.Raw != `"C"` || c.Name.Quote != lex.QuoteDouble {
					t.Fatalf("constraint name = %#v", c.Name)
				}
				if c.IndexName.Present() != tc.index || (tc.index && (c.IndexName.Name != "Idx" || c.IndexName.Raw != `"Idx"`)) {
					t.Fatalf("existing index = %#v", c.IndexName)
				}
				if tc.keys == 0 && c.Keys != nil {
					t.Fatalf("absent keys lost nilness: %#v", c.Keys)
				}
				for i, key := range c.Keys {
					core := key.IndexKeyPartCore()
					if len(core.Column.Parts) != 1 || core.Column.Parts[0].Name != []string{"a", "b"}[i] || core.PrefixLength != -1 || core.Expr != nil || core.Column.Parts[0].Raw != "" || core.Column.Parts[0].Span != (loc.Span{}) {
						t.Fatalf("constraint key metadata = %#v", core)
					}
				}
				if tc.include {
					if len(c.Including) != 1 || c.Including[0].Name != "é" || c.Including[0].Raw != `"é"` || c.IndexSpace.Name != "Space" || c.IndexSpace.Raw != `"Space"` {
						t.Fatalf("include/tablespace = %#v/%#v", c.Including, c.IndexSpace)
					}
					for _, ident := range []lex.Ident{c.Including[0], c.IndexSpace} {
						if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw {
							t.Fatalf("constraint identifier span = %q/%v", raw, err)
						}
					}
				} else if c.Including != nil || c.IndexSpace.Present() {
					t.Fatalf("unmodeled include/tablespace = %#v/%#v", c.Including, c.IndexSpace)
				}
				if tc.kind == ast.ConstraintForeignKey {
					if c.Refer == nil || c.Refer.ReferenceDefCore().Table.TableRefCore().Name.Parts[0].Name != "parent" {
						t.Fatalf("table foreign reference = %#v", c.Refer)
					}
				} else if c.Refer != nil {
					t.Fatalf("unexpected reference = %#v", c.Refer)
				}
				seenKeys, seenConstraint := 0, false
				if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == c {
						seenConstraint = true
					}
					for _, key := range c.Keys {
						if node == key {
							seenKeys++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || !seenConstraint || seenKeys != tc.keys {
					t.Fatalf("constraint Visitor = %d/%v/%v", seenKeys, seenConstraint, ok)
				}
				var out strings.Builder
				restoreErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
				if restoreErr != nil {
					t.Fatal(restoreErr)
				}
				if tc.excluded && !strings.Contains(out.String(), `EXCLUDE USING "gist" ("a" WITH =) INCLUDE ("é") WITH (`) {
					t.Fatal(out.String())
				}
				mustParseOne(t, out.String())
				if _, err := p.ParseOneStmt("CREATE TABLE later (a int UNIQUE)"); err != nil {
					t.Fatal(err)
				}
				var after strings.Builder
				afterErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
				if after.String() != out.String() || (afterErr == nil) != (restoreErr == nil) || c.InitDeferred != attr.deferred {
					t.Fatal("parser reuse changed retained table constraint")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, suffix        string
		match               byte
		delete, update      ast.ReferOptionType
		columns, referenced bool
	}{
		{name: "reference defaults", match: 's'},
		{name: "reference full", suffix: ` ("é", b) MATCH FULL`, match: 'f', referenced: true},
		{name: "reference partial", suffix: " MATCH PARTIAL", match: 'p'},
		{name: "reference simple", suffix: " MATCH SIMPLE", match: 's'},
		{name: "delete no action", suffix: " ON DELETE NO ACTION", match: 's', delete: ast.ReferOptionNoAction},
		{name: "delete restrict", suffix: " ON DELETE RESTRICT", match: 's', delete: ast.ReferOptionRestrict},
		{name: "delete cascade", suffix: " ON DELETE CASCADE", match: 's', delete: ast.ReferOptionCascade},
		{name: "delete set null columns", suffix: ` ON DELETE SET NULL ("é", b)`, match: 's', delete: ast.ReferOptionSetNull, columns: true},
		{name: "delete set default columns", suffix: ` ON DELETE SET DEFAULT ("é", b)`, match: 's', delete: ast.ReferOptionSetDefault, columns: true},
		{name: "update no action", suffix: " ON UPDATE NO ACTION", match: 's', update: ast.ReferOptionNoAction},
		{name: "update restrict", suffix: " ON UPDATE RESTRICT", match: 's', update: ast.ReferOptionRestrict},
		{name: "update cascade", suffix: " ON UPDATE CASCADE", match: 's', update: ast.ReferOptionCascade},
		{name: "update set null", suffix: " ON UPDATE SET NULL", match: 's', update: ast.ReferOptionSetNull},
		{name: "update set default", suffix: " ON UPDATE SET DEFAULT", match: 's', update: ast.ReferOptionSetDefault},
		{name: "update then delete", suffix: ` ("é", b) MATCH FULL ON UPDATE CASCADE ON DELETE SET NULL ("é", b)`, match: 'f', update: ast.ReferOptionCascade, delete: ast.ReferOptionSetNull, columns: true, referenced: true},
		{name: "delete then update", suffix: ` ("é", b) MATCH FULL ON DELETE SET NULL ("é", b) ON UPDATE CASCADE`, match: 'f', update: ast.ReferOptionCascade, delete: ast.ReferOptionSetNull, columns: true, referenced: true},
	} {
		for _, column := range []bool{true, false} {
			label := "table "
			if column {
				label = "column "
			}
			t.Run(label+tc.name, func(t *testing.T) {
				p := pgparser.New()
				reference := `REFERENCES "Σ"."P"` + tc.suffix
				sql := "CREATE TABLE t (a int, b int, FOREIGN KEY (a, b) " + reference + ")"
				if column {
					sql = "CREATE TABLE t (a int " + reference + ", b int)"
				}
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				table := stmt.(*ast.CreateTableStmt)
				var ref *ast.ReferenceDef
				if column {
					o := table.Columns[0].(*ast.ColumnDef).Options[0]
					if o.Tp != ast.ColumnOptionReference {
						t.Fatalf("column reference type = %v", o.Tp)
					}
					ref = o.Refer
				} else {
					c := table.Constraints[0].(*ast.Constraint)
					if !c.InitiallyValid || c.Tp != ast.ConstraintForeignKey {
						t.Fatalf("foreign constraint = %#v", c)
					}
					ref = c.Refer.(*ast.ReferenceDef)
				}
				if ref == nil || ref.Match != tc.match || ref.Span() != loc.InvalidSpan() || ref.OnDelete == nil && tc.delete != 0 || ref.OnUpdate == nil && tc.update != 0 {
					t.Fatalf("reference shape = %#v", ref)
				}
				name := ref.Table.TableRefCore().Name
				if len(name.Parts) != 2 || name.Parts[0].Name != "Σ" || name.Parts[1].Name != "P" {
					t.Fatalf("reference table = %#v", name)
				}
				for _, part := range name.Parts {
					if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("reference synthetic table metadata = %#v", part)
					}
				}
				if tc.referenced {
					if len(ref.Columns) != 2 {
						t.Fatalf("reference columns = %#v", ref.Columns)
					}
					for i, key := range ref.Columns {
						core := key.IndexKeyPartCore()
						if core.Column.Parts[0].Name != []string{"é", "b"}[i] || core.PrefixLength != -1 || core.Column.Parts[0].Raw != "" {
							t.Fatalf("reference key metadata = %#v", core)
						}
					}
				} else if ref.Columns != nil {
					t.Fatalf("absent reference columns = %#v", ref.Columns)
				}
				if tc.delete == 0 {
					if ref.OnDelete != nil {
						t.Fatalf("absent ON DELETE = %#v", ref.OnDelete)
					}
				} else {
					if ref.OnDelete.ReferOpt != tc.delete || ref.OnDelete.Span() != loc.InvalidSpan() {
						t.Fatalf("delete action = %#v", ref.OnDelete)
					}
					if tc.columns {
						if len(ref.OnDelete.Columns) != 2 || ref.OnDelete.Columns[0].Name != "é" || ref.OnDelete.Columns[1].Name != "b" || ref.OnDelete.Columns[0] == ref.OnDelete.Columns[1] {
							t.Fatalf("delete column order/ownership = %#v", ref.OnDelete.Columns)
						}
					} else if ref.OnDelete.Columns != nil {
						t.Fatalf("absent delete columns = %#v", ref.OnDelete.Columns)
					}
				}
				if tc.update == 0 {
					if ref.OnUpdate != nil {
						t.Fatalf("absent ON UPDATE = %#v", ref.OnUpdate)
					}
				} else if ref.OnUpdate.ReferOpt != tc.update || ref.OnUpdate.Span() != loc.InvalidSpan() {
					t.Fatalf("update action = %#v", ref.OnUpdate)
				}
				seen := 0
				if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == ref {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("reference ownership Visitor = %d/%v", seen, ok)
				}
				before := restoreString(t, stmt)
				if _, err := p.ParseOneStmt("CREATE TABLE later (a int REFERENCES other)"); err != nil {
					t.Fatal(err)
				}
				if restoreString(t, stmt) != before {
					t.Fatal("parser reuse changed retained foreign key")
				}
			})
		}
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid update columns", sql: "CREATE TABLE t (a int REFERENCES p ON UPDATE SET NULL (a))"},
		{name: "invalid missing reference", sql: "CREATE TABLE t (a int REFERENCES)"},
		{name: "invalid missing foreign keys", sql: "CREATE TABLE t (a int, FOREIGN KEY () REFERENCES p)"},
		{name: "invalid generated expression", sql: "CREATE TABLE t (a int GENERATED ALWAYS AS () STORED)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("CREATE TABLE valid (a int, UNIQUE (a) INITIALLY DEFERRED)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestCopyConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, file                                string
		from, program, standard, query, columns, where bool
	}{
		{name: "table from stdin", sql: "COPY t FROM STDIN", from: true, standard: true},
		{name: "table to stdout", sql: "COPY t TO STDOUT", standard: true},
		{name: "table from stdout legacy", sql: "COPY t FROM STDOUT", from: true, standard: true},
		{name: "table to stdin legacy", sql: "COPY t TO STDIN", standard: true},
		{name: "table file", sql: "COPY t FROM '/tmp/é'", from: true, file: "/tmp/é"},
		{name: "table empty file", sql: "COPY t TO ''"},
		{name: "table program", sql: "COPY t FROM PROGRAM 'cat input'", from: true, program: true, file: "cat input"},
		{name: "table only projection", sql: `COPY ONLY ("Σ"."T") TO STDOUT`, standard: true},
		{name: "table star projection", sql: `COPY "Σ"."T" * TO STDOUT`, standard: true},
		{name: "table columns filter", sql: `COPY "Σ"."T" ("é", b) FROM STDIN WHERE b > 0`, from: true, standard: true, columns: true, where: true},
		{name: "query select", sql: "COPY (SELECT 1) TO STDOUT", query: true, standard: true},
		{name: "query values file", sql: "COPY (VALUES (1), (2)) TO '/tmp/out'", query: true, file: "/tmp/out"},
		{name: "query cte program", sql: "COPY (WITH c AS (SELECT 1) SELECT * FROM c) TO PROGRAM 'cat'", query: true, program: true, file: "cat"},
		{name: "query mismatched standard", sql: "COPY (SELECT 1) TO STDIN", query: true, standard: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.sql
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CopyStmt)
			if n.IsFrom != tc.from || n.Program != tc.program || n.Std != tc.standard || n.FileName != tc.file || (n.Query != nil) != tc.query || (n.Table != nil) == tc.query || (n.Columns != nil) != tc.columns || (n.WhereClause != nil) != tc.where || n.Options != nil {
				t.Fatalf("COPY fields = %#v", n)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("COPY root span = %q/%v", raw, err)
			}
			if n.Table != nil && strings.Contains(tc.sql, `"Σ"`) {
				parts := n.Table.Name.Parts
				if len(parts) != 2 || parts[0].Name != "Σ" || parts[1].Name != "T" {
					t.Fatalf("COPY table = %#v", parts)
				}
				for _, part := range parts {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
						t.Fatalf("COPY table source = %#v/%q/%v", part, raw, err)
					}
				}
			}
			if tc.columns {
				if len(n.Columns) != 2 || n.Columns[0].Name != "é" || n.Columns[1].Name != "b" || n.Columns[0] == n.Columns[1] || n.Columns[0].Span() != loc.InvalidSpan() {
					t.Fatalf("COPY synthetic columns = %#v", n.Columns)
				}
			}
			seenTable, seenQuery, seenWhere := false, false, false
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if n.Table != nil && node == n.Table {
					seenTable = true
				}
				if n.Query != nil && node == n.Query {
					seenQuery = true
				}
				if n.WhereClause != nil && node == n.WhereClause {
					seenWhere = true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seenTable == tc.query || seenQuery != tc.query || seenWhere != tc.where {
				t.Fatalf("COPY Visitor = %v/%v/%v/%v", seenTable, seenQuery, seenWhere, ok)
			}
			before := restoreString(t, n)
			queryText, querySpan := "", loc.InvalidSpan()
			if n.Query != nil {
				queryText, querySpan = strings.Clone(n.Query.Text()), n.Query.Span()
				if raw, err := querySpan.Slice(sql); err != nil || raw == "" {
					t.Fatalf("COPY query span = %q/%v", raw, err)
				}
			}
			if _, err := p.ParseOneStmt("COPY broken FROM PROGRAM STDIN"); err == nil {
				t.Fatal("accepted standard PROGRAM")
			}
			if _, err := p.ParseOneStmt("COPY later FROM STDIN"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, n) != before || (n.Query != nil && (n.Query.Text() != queryText || n.Query.Span() != querySpan)) {
				t.Fatal("parser reuse changed retained COPY")
			}
		})
	}
	for _, tc := range []struct{ name, sql, option, value, kind string }{
		{name: "binary", sql: "BINARY", option: "format", value: "binary", kind: "string"},
		{name: "freeze", sql: "FREEZE", option: "freeze", kind: "boolean"},
		{name: "delimiter", sql: "DELIMITER AS '|'", option: "delimiter", value: "|", kind: "string"},
		{name: "null", sql: "NULL AS 'nil'", option: "null", value: "nil", kind: "string"},
		{name: "csv", sql: "CSV", option: "format", value: "csv", kind: "string"},
		{name: "header", sql: "HEADER", option: "header", kind: "boolean"},
		{name: "quote", sql: `QUOTE AS '"'`, option: "quote", value: `"`, kind: "string"},
		{name: "escape", sql: "ESCAPE AS '*'", option: "escape", value: "*", kind: "string"},
		{name: "force quote columns", sql: `FORCE QUOTE "é", b`, option: "force_quote", kind: "list"},
		{name: "force quote star", sql: "FORCE QUOTE *", option: "force_quote", kind: "star"},
		{name: "force not null columns", sql: `FORCE NOT NULL "é", b`, option: "force_not_null", kind: "list"},
		{name: "force not null star", sql: "FORCE NOT NULL *", option: "force_not_null", kind: "star"},
		{name: "force null columns", sql: `FORCE NULL "é", b`, option: "force_null", kind: "list"},
		{name: "force null star", sql: "FORCE NULL *", option: "force_null", kind: "star"},
		{name: "encoding", sql: "ENCODING 'utf8'", option: "encoding", value: "utf8", kind: "string"},
	} {
		for _, query := range []bool{false, true} {
			label, head := "table ", "COPY t TO STDOUT WITH "
			if query {
				label, head = "query ", "COPY (SELECT 1) TO STDOUT WITH "
			}
			t.Run(label+tc.name, func(t *testing.T) {
				sql := head + tc.sql
				stmt, err := pgparser.New().ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CopyStmt)
				if len(n.Options) != 1 {
					t.Fatalf("COPY options = %#v", n.Options)
				}
				d := n.Options[0]
				if d.Defname != tc.option || d.Defnamespace != "" || d.Location != 0 || d.Defaction != 0 || d.Arg == nil {
					t.Fatalf("legacy COPY option = %#v", d)
				}
				if raw, err := d.Span().Slice(sql); err != nil || raw != tc.sql {
					t.Fatalf("COPY option span = %q/%v", raw, err)
				}
				switch tc.kind {
				case "string":
					arg, ok := d.Arg.(*ast.String)
					if !ok || arg.Str != tc.value || arg.Span() != loc.InvalidSpan() {
						t.Fatalf("legacy COPY string storage = %#v", d.Arg)
					}
				case "boolean":
					arg, ok := d.Arg.(*ast.Boolean)
					if !ok || !arg.Boolval || arg.Span() != loc.InvalidSpan() {
						t.Fatalf("legacy COPY boolean storage = %#v", d.Arg)
					}
				case "star":
					if _, ok := d.Arg.(*ast.A_Star); !ok || d.Arg.Span() != loc.InvalidSpan() {
						t.Fatalf("legacy COPY star storage = %#v", d.Arg)
					}
				case "list":
					arg, ok := d.Arg.(*ast.List)
					if !ok || len(arg.Items) != 2 || arg.Items[0].(*ast.String).Str != "é" || arg.Items[1].(*ast.String).Str != "b" {
						t.Fatalf("COPY column argument order = %#v", d.Arg)
					}
				}
				seen, seenArg := 0, false
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == d {
						seen++
					}
					if node == d.Arg {
						seenArg = true
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 || !seenArg {
					t.Fatalf("COPY option pointer/Visitor = %d/%v/%v", seen, seenArg, ok)
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, tc := range []struct {
		name, sql     string
		names, values []string
	}{
		{name: "prefix binary", sql: "COPY BINARY t FROM STDIN", names: []string{"format"}, values: []string{"binary"}},
		{name: "prefix delimiters", sql: "COPY t FROM STDIN USING DELIMITERS '|'", names: []string{"delimiter"}, values: []string{"|"}},
		{name: "prefix without using", sql: "COPY t FROM STDIN DELIMITERS '|'", names: []string{"delimiter"}, values: []string{"|"}},
		{name: "prefix and repeated options", sql: "COPY BINARY t FROM STDIN DELIMITERS '|' WITH CSV DELIMITER ','", names: []string{"format", "delimiter", "format", "delimiter"}, values: []string{"binary", "|", "csv", ","}},
		{name: "prefix and generic options", sql: "COPY BINARY t FROM STDIN DELIMITERS '|' WITH (FORMAT csv, FORMAT text)", names: []string{"format", "delimiter", "format", "format"}, values: []string{"binary", "|", "csv", "text"}},
		{name: "query generic duplicates", sql: "COPY (SELECT 1) TO STDOUT WITH (FORMAT csv, FORMAT text)", names: []string{"format", "format"}, values: []string{"csv", "text"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CopyStmt)
			if len(n.Options) != len(tc.names) {
				t.Fatalf("COPY ordered options = %#v", n.Options)
			}
			for i, option := range n.Options {
				arg, ok := option.Arg.(*ast.String)
				if !ok || option.Defname != tc.names[i] || arg.Str != tc.values[i] || option.Location != 0 {
					t.Fatalf("COPY prefix/order = %#v", n.Options)
				}
				if !option.Span().Valid() || (i > 0 && option == n.Options[i-1]) {
					t.Fatalf("COPY option span/ownership = %#v", option)
				}
			}
			before := restoreString(t, n)
			if _, err := p.ParseOneStmt("COPY later TO STDOUT WITH CSV"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, n) != before || n.Options[0].Arg.(*ast.String).Str != tc.values[0] {
				t.Fatal("parser reuse changed retained COPY option prefix")
			}
		})
	}
	for _, tc := range []struct {
		name, sql string
		program   bool
	}{
		{name: "invalid table program stdin", sql: "COPY t FROM PROGRAM STDIN", program: true},
		{name: "invalid query program stdout", sql: "COPY (SELECT 1) TO PROGRAM STDOUT", program: true},
		{name: "invalid copy query from", sql: "COPY (SELECT 1) FROM STDIN"},
		{name: "invalid option", sql: "COPY t FROM STDIN WITH (FORMAT) WHERE"},
		{name: "invalid missing target", sql: "COPY FROM STDIN"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			_, err := p.ParseOneStmt(tc.sql)
			if err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if tc.program && !strings.Contains(err.Error(), "COPY PROGRAM requires a file name") {
				t.Fatalf("COPY PROGRAM diagnostic = %v", err)
			}
			if _, err := p.ParseOneStmt("COPY valid TO STDOUT"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterCompositeConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, head, kind      string
		missing, only, source bool
	}{
		{name: "table", head: `ALTER TABLE "Σ"."T"`, source: true},
		{name: "table missing", head: `ALTER TABLE IF EXISTS "Σ"."T"`, missing: true, source: true},
		{name: "table only", head: `ALTER TABLE ONLY ("Σ"."T")`, only: true, source: true},
		{name: "table missing only", head: `ALTER TABLE IF EXISTS ONLY "Σ"."T"`, missing: true, only: true, source: true},
		{name: "table star", head: `ALTER TABLE "Σ"."T" *`, source: true},
		{name: "index", head: `ALTER INDEX "Σ"."T"`, kind: "INDEX"},
		{name: "index missing", head: `ALTER INDEX IF EXISTS "Σ"."T"`, kind: "INDEX", missing: true},
		{name: "sequence", head: `ALTER SEQUENCE "Σ"."T"`, kind: "SEQUENCE"},
		{name: "sequence missing", head: `ALTER SEQUENCE IF EXISTS "Σ"."T"`, kind: "SEQUENCE", missing: true},
		{name: "view", head: `ALTER VIEW "Σ"."T"`, kind: "VIEW"},
		{name: "view missing", head: `ALTER VIEW IF EXISTS "Σ"."T"`, kind: "VIEW", missing: true},
		{name: "materialized view", head: `ALTER MATERIALIZED VIEW "Σ"."T"`, kind: "MATERIALIZED VIEW"},
		{name: "materialized missing", head: `ALTER MATERIALIZED VIEW IF EXISTS "Σ"."T"`, kind: "MATERIALIZED VIEW", missing: true},
		{name: "foreign table", head: `ALTER FOREIGN TABLE ONLY "Σ"."T"`, kind: "FOREIGN TABLE", source: true, only: true},
		{name: "foreign missing", head: `ALTER FOREIGN TABLE IF EXISTS "Σ"."T"`, kind: "FOREIGN TABLE", source: true, missing: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			body := tc.head + " SET (fillfactor=70), RESET (autovacuum_enabled)"
			sql := "/*é*/ " + body
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			if n.Objtype != tc.kind || n.MissingOk != tc.missing || n.Only != tc.only || n.Table == nil || len(n.Specs) != 2 || n.Specs[0].Tp != ast.AlterTableSetRelOptions || n.Specs[1].Tp != ast.AlterTableResetRelOptions || n.Specs[0] == n.Specs[1] {
				t.Fatalf("ALTER relation projection = %#v", n)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ALTER relation span = %q/%v", raw, err)
			}
			parts := n.Table.Name.Parts
			if len(parts) != 2 || parts[0].Name != "Σ" || parts[1].Name != "T" {
				t.Fatalf("ALTER relation names = %#v", parts)
			}
			persistence := byte('p')
			if tc.source {
				persistence = 0
			}
			if n.Table.Relpersistence != persistence {
				t.Fatalf("ALTER persistence = %q", n.Table.Relpersistence)
			}
			for _, part := range parts {
				if tc.source {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
						t.Fatalf("ALTER source name = %#v/%q/%v", part, raw, err)
					}
				} else if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
					t.Fatalf("ALTER synthetic name = %#v", part)
				}
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				for _, spec := range n.Specs {
					if node == spec {
						seen++
					}
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
				t.Fatalf("ALTER spec Visitor = %d/%v", seen, ok)
			}
			before := restoreString(t, n)
			if _, err := p.ParseOneStmt("ALTER TABLE later ADD COLUMN z int"); err != nil {
				t.Fatal(err)
			}
			if restoreString(t, n) != before || len(n.Specs) != 2 || n.Specs[0].RelOptions == n.Specs[1].RelOptions {
				t.Fatal("ALTER retained spec order/ownership changed")
			}
		})
	}
	t.Run("index attach partition", func(t *testing.T) {
		sql := `ALTER INDEX "Σ"."I" ATTACH PARTITION "Σ"."P"`
		stmt, err := pgparser.New().ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterTableStmt)
		if n.Objtype != "INDEX" || n.MissingOk || n.Only || len(n.Specs) != 1 || n.Specs[0].Tp != ast.AlterTableAttachPartition || n.Specs[0].Span() != loc.InvalidSpan() || n.Table.Relpersistence != 'p' || n.Specs[0].NewTable.Relpersistence != 'p' || n.Table == n.Specs[0].NewTable || n.Table.Name.Parts[1].Name != "I" || n.Specs[0].NewTable.Name.Parts[1].Name != "P" {
			t.Fatalf("INDEX attach = %#v", n)
		}
		_ = restoreString(t, n)
	})
	for kind, objectType := range map[string]ast.ObjectType{
		"TABLE":             ast.OBJECT_TABLE,
		"INDEX":             ast.OBJECT_INDEX,
		"MATERIALIZED VIEW": ast.OBJECT_MATVIEW,
	} {
		for _, owners := range []bool{false, true} {
			for _, nowait := range []bool{false, true} {
				name := kind + " plain"
				if owners {
					name += " owners"
				}
				if nowait {
					name += " nowait"
				}
				t.Run(name, func(t *testing.T) {
					sql := `ALTER ` + kind + ` ALL IN TABLESPACE "Old"`
					if owners {
						sql += ` OWNED BY "Alice", CURRENT_USER`
					}
					sql += ` SET TABLESPACE "New"`
					if nowait {
						sql += " NOWAIT"
					}
					stmt, err := pgparser.New().ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.AlterTableMoveAllStmt)
					if n.OrigTablespacename != "Old" || n.NewTablespacename != "New" || n.Nowait != nowait || n.ObjType != int(objectType) || (n.Roles != nil) != owners {
						t.Fatalf("MOVE ALL projection = %#v", n)
					}
					if owners {
						if len(n.Roles.Items) != 2 || n.Roles.Items[0] == n.Roles.Items[1] {
							t.Fatalf("MOVE owner order = %#v", n.Roles)
						}
						role := n.Roles.Items[0].(*ast.RoleSpec)
						if role.Rolename.Name != "Alice" {
							t.Fatalf("MOVE role spelling = %#v", role)
						}
					}
					seen := false
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						if n.Roles != nil && node == n.Roles {
							seen = true
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != owners {
						t.Fatalf("MOVE role Visitor = %v/%v", seen, ok)
					}
					if got := restoreString(t, n); got != sql {
						t.Fatalf("MOVE Restore = %q, want %q", got, sql)
					}
				})
			}
		}
	}
	for _, command := range []struct {
		name, sql           string
		kind                ast.AlterTableType
		missing, typed, add bool
	}{
		{name: "add attribute", sql: `ADD ATTRIBUTE "é" text`, kind: ast.AlterTableAddColumns, typed: true, add: true},
		{name: "drop attribute", sql: `DROP ATTRIBUTE "é"`, kind: ast.AlterTableDropColumn},
		{name: "drop missing attribute", sql: `DROP ATTRIBUTE IF EXISTS "é"`, kind: ast.AlterTableDropColumn, missing: true},
		{name: "set data type", sql: `ALTER ATTRIBUTE "é" SET DATA TYPE text`, kind: ast.AlterTableAlterColumnType, typed: true},
		{name: "short type", sql: `ALTER ATTRIBUTE "é" TYPE text`, kind: ast.AlterTableAlterColumnType, typed: true},
	} {
		for _, behavior := range []struct {
			name, sql string
			value     ast.DropBehavior
		}{
			{name: "default", value: ast.DROP_RESTRICT},
			{name: "restrict", sql: " RESTRICT", value: ast.DROP_RESTRICT},
			{name: "cascade", sql: " CASCADE", value: ast.DROP_CASCADE},
		} {
			collations := []bool{false}
			if command.typed {
				collations = append(collations, true)
			}
			for _, collate := range collations {
				name := command.name + " " + behavior.name
				if collate {
					name += " collate"
				}
				t.Run(name, func(t *testing.T) {
					p := pgparser.New()
					def := command.sql
					if collate {
						def += ` COLLATE "Σ"."C"`
					}
					def += behavior.sql
					sql := `ALTER TYPE "Cat"."Σ"."T" ` + def
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.AlterTableStmt)
					if n.Objtype != "TYPE" || n.Table.Relpersistence != 0 || n.MissingOk || n.Only || len(n.Table.Name.Parts) != 3 || n.Table.Name.Parts[0].Name != "Cat" || len(n.Specs) != 1 {
						t.Fatalf("ALTER TYPE root = %#v", n)
					}
					spec := n.Specs[0]
					if spec.Tp != command.kind || !spec.Attribute || spec.MissingOk != command.missing || spec.Behavior != behavior.value || (spec.OldColumnName == nil) != command.add {
						t.Fatalf("ALTER ATTRIBUTE flags = %#v", spec)
					}
					if raw, err := spec.Span().Slice(sql); err != nil || raw != def {
						t.Fatalf("ALTER ATTRIBUTE span = %q/%v", raw, err)
					}
					if spec.OldColumnName != nil && (spec.OldColumnName.Name != "é" || spec.OldColumnName.Span() != loc.InvalidSpan()) {
						t.Fatalf("ALTER old name = %#v", spec.OldColumnName)
					}
					if command.typed {
						if len(spec.NewColumns) != 1 {
							t.Fatalf("ALTER typed columns = %#v", spec.NewColumns)
						}
						column := spec.NewColumns[0]
						if len(column.Name.Parts) != 1 || column.Name.Parts[0].Name != "é" || column.Name.Parts[0].Raw != "" || column.Name.Parts[0].Span != (loc.Span{}) || column.Type == nil || (column.Options != nil) != collate || column.Span().Valid() != command.add {
							t.Fatalf("ALTER typed column = %#v", column)
						}
						if collate {
							if len(column.Options) != 1 || column.Options[0].Tp != ast.ColumnOptionCollate || column.Options[0].StrValue != "Σ.C" || column.Options[0].Span() != loc.InvalidSpan() {
								t.Fatalf("ALTER collation = %#v", column.Options)
							}
						}
						if command.add {
							if raw, err := column.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, `"é" text`) || strings.Contains(raw, "CASCADE") {
								t.Fatalf("ADD column source = %q/%v", raw, err)
							}
						}
					} else if spec.NewColumns != nil {
						t.Fatalf("DROP gained typed columns = %#v", spec.NewColumns)
					}
					seenType, seenOld := false, false
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						if command.typed && node == spec.NewColumns[0].Type {
							seenType = true
						}
						if spec.OldColumnName != nil && node == spec.OldColumnName {
							seenOld = true
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seenType != command.typed || seenOld == command.add {
						t.Fatalf("ALTER typed Visitor = %v/%v/%v", seenType, seenOld, ok)
					}
					before := restoreString(t, n)
					if _, err := p.ParseOneStmt("ALTER TYPE later DROP ATTRIBUTE x"); err != nil {
						t.Fatal(err)
					}
					if restoreString(t, n) != before || n.Specs[0] != spec {
						t.Fatal("ALTER retained attribute changed")
					}
				})
			}
		}
	}
	for _, tc := range []struct{ name, sql, catalog, schema, relation string }{
		{name: "one name", sql: `"T"`, relation: "T"},
		{name: "two names", sql: `"Σ"."T"`, schema: "Σ", relation: "T"},
		{name: "three names", sql: `"Cat"."Σ"."T"`, catalog: "Cat", schema: "Σ", relation: "T"},
		{name: "overqualified legacy", sql: `a.b.c.d`},
	} {
		for _, empty := range []bool{false, true} {
			name := tc.name
			if empty {
				name += " empty"
			}
			t.Run(name, func(t *testing.T) {
				p := pgparser.New()
				columns := `"é" text COLLATE "C", b int`
				if empty {
					columns = ""
				}
				sql := "CREATE TYPE " + tc.sql + " AS (" + columns + ")"
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CompositeTypeStmt)
				if n.Typevar == nil || n.Typevar.Catalogname != tc.catalog || n.Typevar.Schemaname != tc.schema || n.Typevar.Relname != tc.relation || !n.Typevar.Inh || n.Typevar.Relpersistence != 'p' || n.Typevar.Location != -1 || n.Typevar.Span() != loc.InvalidSpan() || (n.Coldeflist == nil) != empty {
					t.Fatalf("CREATE TYPE projection = %#v", n)
				}
				if !empty {
					if len(n.Coldeflist.Items) != 2 || n.Coldeflist.Items[0] == n.Coldeflist.Items[1] {
						t.Fatalf("CREATE TYPE columns = %#v", n.Coldeflist)
					}
					first := n.Coldeflist.Items[0].(*ast.ColumnDef)
					if first.Name.Parts[0].Name != "é" || first.Options[0].StrValue != "C" || !first.Span().Valid() {
						t.Fatalf("CREATE TYPE column = %#v", first)
					}
				}
				seenRange, seenColumns := false, 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == n.Typevar {
						seenRange = true
					}
					if _, yes := node.(*ast.ColumnDef); yes {
						seenColumns++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || !seenRange || (!empty && seenColumns != 2) || (empty && seenColumns != 0) {
					t.Fatalf("CREATE TYPE Visitor = %v/%d/%v", seenRange, seenColumns, ok)
				}
				if tc.relation == "" {
					if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); !errors.Is(err, ast.ErrUnsupportedRestore) {
						t.Fatalf("overqualified CREATE TYPE Restore = %v", err)
					}
				} else {
					_ = restoreString(t, n)
				}
				if _, err := p.ParseOneStmt("CREATE TYPE later AS (x int)"); err != nil {
					t.Fatal(err)
				}
				if n.Typevar.Relname != tc.relation || (n.Coldeflist == nil) != empty {
					t.Fatal("CREATE TYPE retained AST changed")
				}
			})
		}
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "anonymous function columns", sql: `SELECT * FROM f() AS ("é" text COLLATE "C")`},
		{name: "named function columns", sql: `SELECT * FROM f() AS f ("é" text COLLATE "C")`},
		{name: "bare function columns", sql: `SELECT * FROM f() f ("é" text COLLATE "C")`},
		{name: "rows from columns", sql: `SELECT * FROM ROWS FROM(f() AS ("é" text COLLATE "C"))`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			seen := 0
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if column, yes := node.(*ast.ColumnDef); yes {
					seen++
					if column.Name.Parts[0].Name != "é" || column.Name.Parts[0].Raw != "" || len(column.Options) != 1 || column.Options[0].StrValue != "C" || !column.Span().Valid() {
						t.Fatalf("shared typed column = %#v", column)
					}
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("shared typed column Visitor = %d/%v", seen, ok)
			}
			_ = restoreString(t, stmt)
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid missing type", sql: "CREATE TYPE t AS (a)"},
		{name: "invalid attribute type", sql: "ALTER TYPE t ALTER ATTRIBUTE a TYPE"},
		{name: "invalid attribute name", sql: "ALTER TYPE t DROP ATTRIBUTE"},
		{name: "invalid alter command", sql: "ALTER TABLE t SET"},
		{name: "invalid function type", sql: "SELECT * FROM f() AS (a)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("ALTER TYPE valid ADD ATTRIBUTE a int"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestTriggerConstructionAlignment(t *testing.T) {
	for _, timing := range []struct {
		name, sql string
		value     int16
		replace   bool
	}{
		{name: "before", sql: "BEFORE", value: ast.TRIGGER_TYPE_BEFORE},
		{name: "after replace", sql: "AFTER", value: ast.TRIGGER_TYPE_AFTER, replace: true},
		{name: "instead of", sql: "INSTEAD OF", value: ast.TRIGGER_TYPE_INSTEAD},
	} {
		for _, event := range []struct {
			name, sql    string
			value        int16
			row, columns bool
		}{
			{name: "insert", sql: "INSERT", value: ast.TRIGGER_TYPE_INSERT},
			{name: "delete", sql: "DELETE", value: ast.TRIGGER_TYPE_DELETE},
			{name: "update row", sql: "UPDATE", value: ast.TRIGGER_TYPE_UPDATE, row: true},
			{name: "update columns", sql: `UPDATE OF "é", b`, value: ast.TRIGGER_TYPE_UPDATE, row: true, columns: true},
			{name: "truncate", sql: "TRUNCATE", value: ast.TRIGGER_TYPE_TRUNCATE},
		} {
			t.Run(timing.name+" "+event.name, func(t *testing.T) {
				p := pgparser.New()
				body := "CREATE "
				if timing.replace {
					body += "OR REPLACE "
				}
				body += `TRIGGER "é" ` + timing.sql + " " + event.sql + ` ON "Σ"."T"`
				if event.row {
					body += " FOR EACH ROW"
				}
				body += ` WHEN (new.a > 0) EXECUTE FUNCTION "Σ"."F"()`
				sql := "/*é*/ " + body
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateTrigStmt)
				if n.Replace != timing.replace || n.IsConstraint || n.Trigname != "é" || n.Row != event.row || n.Timing != timing.value || n.Events != event.value || (n.Columns != nil) != event.columns || n.WhenClause == nil || n.Args != nil || n.TransitionRels != nil || n.Constrrel != nil || n.Deferrable || n.Initdeferred {
					t.Fatalf("ordinary trigger projection = %#v", n)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("trigger span = %q/%v", raw, err)
				}
				parts := n.Relation.Name.Parts
				if len(parts) != 2 || parts[0].Name != "Σ" || parts[1].Name != "T" || n.Relation.Relpersistence != 'p' {
					t.Fatalf("trigger relation = %#v", n.Relation)
				}
				for _, part := range parts {
					if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("trigger synthetic name = %#v", part)
					}
				}
				if n.Funcname == nil || len(n.Funcname.Items) != 2 || n.Funcname.Items[0].(*ast.String).Str != "Σ" || n.Funcname.Items[1].(*ast.String).Str != "F" {
					t.Fatalf("trigger function name = %#v", n.Funcname)
				}
				if event.columns {
					if len(n.Columns.Items) != 2 || n.Columns.Items[0].(*ast.String).Str != "é" || n.Columns.Items[1].(*ast.String).Str != "b" {
						t.Fatalf("trigger update columns = %#v", n.Columns)
					}
				}
				children := []ast.Node{n.Relation, n.Funcname, n.WhenClause}
				if n.Columns != nil {
					children = append(children, n.Columns)
				}
				seen := make([]int, len(children))
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, child := range children {
						if node == child {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("trigger Visitor aborted")
				}
				for i, count := range seen {
					if count != 1 {
						t.Fatalf("trigger child %d visited %d times", i, count)
					}
				}
				before := restoreString(t, n)
				if _, err := p.ParseOneStmt("CREATE TRIGGER broken BEFORE ON t EXECUTE FUNCTION f()"); err == nil {
					t.Fatal("accepted missing trigger event")
				}
				if _, err := p.ParseOneStmt("CREATE TRIGGER later AFTER INSERT ON later EXECUTE FUNCTION f()"); err != nil {
					t.Fatal(err)
				}
				if restoreString(t, n) != before || n.Events != event.value || n.Trigname != "é" {
					t.Fatal("parser reuse changed retained trigger")
				}
			})
		}
	}
	for _, attr := range []struct {
		name, sql            string
		deferrable, deferred bool
	}{
		{name: "constraint defaults"},
		{name: "constraint deferrable", sql: " DEFERRABLE", deferrable: true},
		{name: "constraint not deferrable", sql: " NOT DEFERRABLE"},
		{name: "constraint initially deferred", sql: " INITIALLY DEFERRED", deferrable: true, deferred: true},
		{name: "constraint initially immediate", sql: " INITIALLY IMMEDIATE"},
		{name: "constraint ignored not valid", sql: " NOT VALID"},
		{name: "constraint ignored no inherit", sql: " NO INHERIT"},
		{name: "constraint conflicting attrs", sql: " DEFERRABLE INITIALLY DEFERRED NOT VALID NO INHERIT", deferrable: true, deferred: true},
	} {
		for _, from := range []bool{false, true} {
			name := attr.name
			if from {
				name += " from"
			}
			t.Run(name, func(t *testing.T) {
				p := pgparser.New()
				sql := `CREATE OR REPLACE CONSTRAINT TRIGGER "é" AFTER UPDATE OF a OR INSERT ON "Σ"."T"`
				if from {
					sql += ` FROM "Σ"."R"`
				}
				sql += attr.sql + ` FOR EACH ROW WHEN (new.a > 0) EXECUTE PROCEDURE "Σ"."F"('x', 2)`
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateTrigStmt)
				if !n.IsConstraint || !n.Replace || n.Trigname != "é" || !n.Row || n.Timing != ast.TRIGGER_TYPE_AFTER || n.Events != ast.TRIGGER_TYPE_UPDATE|ast.TRIGGER_TYPE_INSERT || n.Deferrable != attr.deferrable || n.Initdeferred != attr.deferred || (n.Constrrel != nil) != from || n.TransitionRels != nil || n.WhenClause == nil || n.Columns == nil || len(n.Columns.Items) != 1 || n.Columns.Items[0].(*ast.String).Str != "a" || n.Args == nil || len(n.Args.Items) != 2 {
					t.Fatalf("constraint trigger = %#v", n)
				}
				if from {
					r := n.Constrrel
					if r.Catalogname != "" || r.Schemaname != "Σ" || r.Relname != "R" || !r.Inh || r.Relpersistence != 'p' || r.Location != 0 {
						t.Fatalf("constraint FROM RangeVar = %#v", r)
					}
					if raw, err := r.Span().Slice(sql); err != nil || raw != `FROM "Σ"."R"` {
						t.Fatalf("constraint FROM span = %q/%v", raw, err)
					}
				}
				children := []ast.Node{n.Relation, n.Funcname, n.Args, n.Columns, n.WhenClause}
				if from {
					children = append(children, n.Constrrel)
				}
				seen := make([]int, len(children))
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, child := range children {
						if node == child {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("constraint trigger Visitor aborted")
				}
				for i, count := range seen {
					if count != 1 {
						t.Fatalf("constraint child %d visited %d times", i, count)
					}
				}
				before := restoreString(t, n)
				if strings.Contains(before, "NOT VALID") || strings.Contains(before, "NO INHERIT") {
					t.Fatalf("ignored trigger attrs became modeled: %s", before)
				}
				if _, err := p.ParseOneStmt("CREATE CONSTRAINT TRIGGER later AFTER INSERT ON t FOR EACH ROW EXECUTE FUNCTION f()"); err != nil {
					t.Fatal(err)
				}
				if restoreString(t, n) != before || n.Deferrable != attr.deferrable {
					t.Fatal("retained constraint trigger changed")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		events    int16
		columns   []string
	}{
		{name: "merge no columns", sql: "INSERT OR DELETE", events: ast.TRIGGER_TYPE_INSERT | ast.TRIGGER_TYPE_DELETE},
		{name: "merge left columns", sql: "UPDATE OF a OR DELETE", events: ast.TRIGGER_TYPE_UPDATE | ast.TRIGGER_TYPE_DELETE, columns: []string{"a"}},
		{name: "merge right columns", sql: "INSERT OR UPDATE OF a", events: ast.TRIGGER_TYPE_INSERT | ast.TRIGGER_TYPE_UPDATE, columns: []string{"a"}},
		{name: "merge all events", sql: "DELETE OR INSERT OR UPDATE OF a, b OR TRUNCATE", events: ast.TRIGGER_TYPE_INSERT | ast.TRIGGER_TYPE_DELETE | ast.TRIGGER_TYPE_UPDATE | ast.TRIGGER_TYPE_TRUNCATE, columns: []string{"a", "b"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt("CREATE TRIGGER tr AFTER " + tc.sql + " ON t EXECUTE FUNCTION f()")
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CreateTrigStmt)
			if n.Events != tc.events || (n.Columns == nil) != (tc.columns == nil) {
				t.Fatalf("merged event/column nilness = %#v", n)
			}
			if tc.columns != nil {
				if len(n.Columns.Items) != len(tc.columns) {
					t.Fatalf("merged column count = %#v", n.Columns)
				}
				for i, item := range n.Columns.Items {
					col, ok := item.(*ast.String)
					if !ok || col.Str != tc.columns[i] || !col.Span().Valid() {
						t.Fatalf("merged column %d = %#v", i, item)
					}
					for _, prior := range n.Columns.Items[:i] {
						if item == prior {
							t.Fatal("merged column tokens share a node")
						}
					}
				}
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct {
		name, sql    string
		isNew, table bool
		both         bool
	}{
		{name: "old table", sql: `OLD TABLE AS "é"`, table: true},
		{name: "new table", sql: `NEW TABLE "é"`, isNew: true, table: true},
		{name: "old row", sql: `OLD ROW AS "é"`},
		{name: "new row", sql: `NEW ROW "é"`, isNew: true},
		{name: "both transition tables", sql: `OLD TABLE AS "é" NEW TABLE AS n`, table: true, both: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE TRIGGER tr AFTER UPDATE ON t REFERENCING " + tc.sql + " FOR EACH STATEMENT EXECUTE FUNCTION f()"
			stmt, err := pgparser.New().ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CreateTrigStmt)
			wantCount := 1
			if tc.both {
				wantCount = 2
			}
			if n.TransitionRels == nil || len(n.TransitionRels.Items) != wantCount {
				t.Fatalf("trigger transitions = %#v", n.TransitionRels)
			}
			first := n.TransitionRels.Items[0].(*ast.TriggerTransition)
			if first.Name != "é" || first.IsNew != tc.isNew || first.IsTable != tc.table || !first.Span().Valid() {
				t.Fatalf("trigger first transition = %#v", first)
			}
			if tc.both {
				second := n.TransitionRels.Items[1].(*ast.TriggerTransition)
				if first == second || second.Name != "n" || !second.IsNew || !second.IsTable {
					t.Fatalf("trigger transition order = %#v", n.TransitionRels)
				}
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				for _, transition := range n.TransitionRels.Items {
					if node == transition {
						seen++
					}
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != wantCount {
				t.Fatalf("transition Visitor = %d/%v", seen, ok)
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct {
		name, sql string
		values    []string
	}{
		{name: "args omitted"},
		{name: "integer arg", sql: "7", values: []string{"7"}},
		{name: "float arg", sql: "1.250", values: []string{"1.250"}},
		{name: "string arg", sql: "'é''x'", values: []string{"é'x"}},
		{name: "keyword arg", sql: "select", values: []string{"select"}},
		{name: "all arg forms", sql: "7, 1.250, 'é''x', select", values: []string{"7", "1.250", "é'x", "select"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "CREATE TRIGGER tr BEFORE INSERT ON t EXECUTE FUNCTION f(" + tc.sql + ")"
			stmt, err := pgparser.New().ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CreateTrigStmt)
			if (n.Args == nil) != (tc.values == nil) {
				t.Fatalf("trigger args nilness = %#v", n.Args)
			}
			if tc.values != nil {
				if len(n.Args.Items) != len(tc.values) {
					t.Fatalf("trigger args count = %#v", n.Args)
				}
				for i, item := range n.Args.Items {
					arg, ok := item.(*ast.String)
					if !ok || arg.Str != tc.values[i] || !arg.Span().Valid() {
						t.Fatalf("trigger arg %d = %#v", i, item)
					}
					if raw, err := arg.Span().Slice(sql); err != nil || raw == "" {
						t.Fatalf("trigger arg source = %q/%v", raw, err)
					}
				}
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid missing event", sql: "CREATE TRIGGER tr BEFORE ON t EXECUTE FUNCTION f()"},
		{name: "invalid missing update column", sql: "CREATE TRIGGER tr AFTER UPDATE OF ON t EXECUTE FUNCTION f()"},
		{name: "invalid constraint timing", sql: "CREATE CONSTRAINT TRIGGER tr BEFORE INSERT ON t FOR EACH ROW EXECUTE FUNCTION f()"},
		{name: "invalid transition name", sql: "CREATE TRIGGER tr AFTER INSERT ON t REFERENCING OLD TABLE AS FOR EACH ROW EXECUTE FUNCTION f()"},
		{name: "invalid argument comma", sql: "CREATE TRIGGER tr AFTER INSERT ON t EXECUTE FUNCTION f(,)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("CREATE TRIGGER valid AFTER INSERT ON t EXECUTE FUNCTION f()"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestIndexConstructionAlignment(t *testing.T) {
	for _, missing := range []bool{false, true} {
		for _, concurrent := range []bool{false, true} {
			for _, only := range []bool{false, true} {
				for _, nulls := range []struct {
					name, sql string
					distinct  bool
				}{
					{name: "implicit nulls"}, {name: "distinct nulls", sql: " NULLS DISTINCT"}, {name: "not distinct nulls", sql: " NULLS NOT DISTINCT", distinct: true},
				} {
					name := nulls.name
					if missing {
						name += " missing"
					}
					if concurrent {
						name += " concurrent"
					}
					if only {
						name += " only"
					}
					t.Run(name, func(t *testing.T) {
						p := pgparser.New()
						body := "CREATE UNIQUE INDEX "
						if concurrent {
							body += "CONCURRENTLY "
						}
						if missing {
							body += "IF NOT EXISTS "
						}
						body += `"Σ"."I" ON `
						if only {
							body += "ONLY "
						}
						body += `"Σ"."T" USING "btree" ("é" DESC NULLS LAST) INCLUDE ("b", "b")` + nulls.sql + ` WITH (fillfactor=70) TABLESPACE "Space" WHERE "é" > 0`
						sql := "/*é*/ " + body
						stmt, err := p.ParseOneStmt(sql)
						if err != nil {
							t.Fatal(err)
						}
						n := stmt.(*ast.CreateIndexStmt)
						if !n.Unique || n.IfNotExists != missing || n.Concurrently != concurrent || n.NullsNotDistinct != nulls.distinct || n.Only != only || n.IndexOption != nil || len(n.IndexColNames) != 1 || len(n.Include) != 2 || n.WithOptions == nil || n.Where == nil {
							t.Fatalf("CREATE INDEX flags = %#v", n)
						}
						if raw, err := n.Span().Slice(sql); err != nil || raw != body {
							t.Fatalf("index root span = %q/%v", raw, err)
						}
						if len(n.IndexName.Parts) != 2 || n.IndexName.Parts[0].Name != "Σ" || n.IndexName.Parts[1].Name != "I" {
							t.Fatalf("index name = %#v", n.IndexName)
						}
						for _, part := range n.IndexName.Parts {
							if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
								t.Fatalf("index spelling = %#v/%q/%v", part, raw, err)
							}
						}
						for _, ident := range []lex.Ident{n.Using, n.Tablespace} {
							if raw, err := ident.Span.Slice(sql); err != nil || raw != ident.Raw || ident.Quote != lex.QuoteDouble {
								t.Fatalf("index option name = %#v/%q/%v", ident, raw, err)
							}
						}
						if n.Using.Name != "btree" || n.Tablespace.Name != "Space" || len(n.Table.Name.Parts) != 2 || n.Table.Name.Parts[1].Name != "T" {
							t.Fatalf("index relation/options = %#v", n)
						}
						key := n.IndexColNames[0]
						if len(key.Column.Parts) != 1 || key.Column.Parts[0].Name != "é" || key.Column.Parts[0].Raw != "" || key.Column.Parts[0].Span != (loc.Span{}) || key.PrefixLength != -1 || !key.Desc || key.NullsOrder != 2 || key.Span() != loc.InvalidSpan() {
							t.Fatalf("index synthetic key = %#v", key)
						}
						if n.Include[0] == n.Include[1] || n.Include[0].Name != "b" || n.Include[1].Name != "b" || n.Include[0].Span() != loc.InvalidSpan() || n.Include[1].Span() != loc.InvalidSpan() {
							t.Fatalf("index INCLUDE projection = %#v", n.Include)
						}
						children := []ast.Node{n.Table, key, n.Include[0], n.Include[1], n.WithOptions, n.Where}
						seen := make([]int, len(children))
						if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
							for i, child := range children {
								if node == child {
									seen[i]++
								}
							}
							return node, false
						}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
							t.Fatal("index Visitor aborted")
						}
						for i, count := range seen {
							if count != 1 {
								t.Fatalf("index child %d visited %d times", i, count)
							}
						}
						before := restoreString(t, n)
						if strings.Contains(before, " ON ONLY ") != only {
							t.Fatalf("incorrect inheritance marker: %s", before)
						}
						if _, err := p.ParseOneStmt("CREATE INDEX later ON later (x)"); err != nil {
							t.Fatal(err)
						}
						if restoreString(t, n) != before || n.IndexColNames[0] != key || n.Include[0].Name != "b" {
							t.Fatal("index parser reuse changed retained AST")
						}
					})
				}
			}
		}
	}
	for _, form := range []struct {
		name, sql     string
		expr, options bool
	}{
		{name: "column", sql: `"é"`}, {name: "column opclass options", sql: `"é"`, options: true},
		{name: "function", sql: `lower("é")`, expr: true}, {name: "function opclass options", sql: `lower("é")`, expr: true, options: true},
		{name: "expression", sql: `("é" + 1)`, expr: true}, {name: "expression opclass options", sql: `("é" + 1)`, expr: true, options: true},
	} {
		for _, sort := range []struct {
			name, sql string
			desc      bool
			nulls     int
		}{
			{name: "default sort"}, {name: "ascending first", sql: " ASC NULLS FIRST", nulls: 1}, {name: "descending last", sql: " DESC NULLS LAST", desc: true, nulls: 2},
		} {
			t.Run(form.name+" "+sort.name, func(t *testing.T) {
				def := form.sql + ` COLLATE "Σ"."C" "Σ"."ops"`
				if form.options {
					def += " (distance=2)"
				}
				def += sort.sql
				sql := "CREATE INDEX i ON t (" + def + ")"
				stmt, err := pgparser.New().ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateIndexStmt)
				key := n.IndexColNames[0]
				if len(n.IndexColNames) != 1 || key.PrefixLength != -1 || key.Desc != sort.desc || key.NullsOrder != sort.nulls || (key.Expr != nil) != form.expr || (key.OpclassOptions != nil) != form.options || key.Collation == nil || key.Opclass == nil || key.Span() != loc.InvalidSpan() {
					t.Fatalf("key projection = %#v", key)
				}
				if len(key.Collation.Items) != 2 || key.Collation.Items[0].(*ast.String).Str != "Σ" || key.Collation.Items[1].(*ast.String).Str != "C" || len(key.Opclass.Items) != 2 || key.Opclass.Items[1].(*ast.String).Str != "ops" {
					t.Fatalf("key metadata = %#v", key)
				}
				if form.expr {
					if len(key.Column.Parts) != 0 || !key.Expr.Span().Valid() {
						t.Fatalf("expression key = %#v", key)
					}
				} else if len(key.Column.Parts) != 1 || key.Column.Parts[0].Name != "é" {
					t.Fatalf("column key = %#v", key)
				}
				children := []ast.Node{key.Collation, key.Opclass}
				if form.options {
					children = append(children, key.OpclassOptions)
				}
				if form.expr {
					children = append(children, key.Expr)
				}
				seen := make([]int, len(children))
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, child := range children {
						if node == child {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("key metadata Visitor aborted")
				}
				for i, count := range seen {
					if count != 1 {
						t.Fatalf("key child %d visited %d times", i, count)
					}
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, tc := range []struct {
		name, sql                    string
		named, include, emptyInclude bool
	}{
		{name: "unnamed", sql: "CREATE INDEX ON t (a)"},
		{name: "named defaults", sql: "CREATE INDEX i ON t (a)", named: true},
		{name: "table star", sql: "CREATE INDEX i ON t * (a)", named: true},
		{name: "include ignores metadata", sql: `CREATE INDEX i ON t (a) INCLUDE (b COLLATE "C" ops DESC NULLS LAST)`, named: true, include: true},
		{name: "include expression empty name", sql: "CREATE INDEX i ON t (a) INCLUDE ((b+1))", named: true, include: true, emptyInclude: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CreateIndexStmt)
			if (len(n.IndexName.Parts) > 0) != tc.named || n.Unique || n.Concurrently || n.Only || n.NullsNotDistinct || n.Using.Present() || n.Tablespace.Present() || n.WithOptions != nil || n.Where != nil || (n.Include != nil) != tc.include {
				t.Fatalf("index defaults = %#v", n)
			}
			if tc.include {
				want := "b"
				if tc.emptyInclude {
					want = ""
				}
				if len(n.Include) != 1 || n.Include[0].Name != want || n.Include[0].Span() != loc.InvalidSpan() {
					t.Fatalf("legacy include = %#v", n.Include)
				}
			}
			if !tc.emptyInclude {
				_ = restoreString(t, n)
			}
		})
	}
	t.Run("exclusion discards index metadata", func(t *testing.T) {
		sql := `CREATE TABLE t (a text, EXCLUDE USING gist (a COLLATE "C" ops DESC NULLS LAST WITH =))`
		stmt, err := pgparser.New().ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreateTableStmt)
		if len(n.Constraints) != 1 {
			t.Fatalf("exclusion constraints = %#v", n.Constraints)
		}
		constraint := n.Constraints[0].(*ast.Constraint)
		if constraint.Tp != ast.ConstraintExclude || len(constraint.Keys) != 1 || constraint.AccessMethod != "gist" || constraint.WhereClause != nil {
			t.Fatalf("exclusion projection = %#v", constraint)
		}
		if got := restoreString(t, n); !strings.Contains(got, `"a" COLLATE "C" "ops" DESC NULLS LAST WITH =`) {
			t.Fatal(got)
		}
	})
	for _, tc := range []struct{ name, sql string }{
		{name: "invalid empty keys", sql: "CREATE INDEX i ON t ()"},
		{name: "invalid collation", sql: "CREATE INDEX i ON t (a COLLATE)"},
		{name: "invalid include", sql: "CREATE INDEX i ON t (a) INCLUDE ()"},
		{name: "invalid predicate", sql: "CREATE INDEX i ON t (a) WHERE"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %s", tc.sql)
			}
			if _, err := p.ParseOneStmt("CREATE INDEX valid ON t (a)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestTableConstructionAlignment(t *testing.T) {
	for _, persistence := range []struct {
		name, sql string
		value     byte
		temporary bool
	}{
		{name: "permanent", value: 'p'},
		{name: "temporary", sql: "TEMPORARY ", value: 't', temporary: true},
		{name: "unlogged", sql: "UNLOGGED ", value: 'u'},
	} {
		for _, missing := range []bool{false, true} {
			for _, definition := range []struct {
				name, sql                   string
				columns, constraints, likes int
				typed, options              bool
			}{
				{name: "empty", sql: "()"},
				{name: "mixed", sql: `(a integer, UNIQUE(a), b text) INHERITS ("Σ"."Parent", "Σ"."Parent") PARTITION BY RANGE(a) USING heap WITH (fillfactor=70) ON COMMIT DROP TABLESPACE "Space"`, columns: 2, constraints: 1, options: true},
				{name: "like", sql: `(LIKE "Σ"."Old" INCLUDING DEFAULTS)`, likes: 1},
				{name: "typed", sql: `OF "Σ"."Type"`, typed: true},
			} {
				name := persistence.name + " " + definition.name
				if missing {
					name += " missing"
				}
				t.Run(name, func(t *testing.T) {
					body := "CREATE " + persistence.sql + "TABLE "
					if missing {
						body += "IF NOT EXISTS "
					}
					body += `"Σ"."T" ` + definition.sql
					sql := "/*é*/ " + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.CreateTableStmt)
					table := n.Table.(*ast.TableName)
					if n.Temporary != persistence.temporary || n.IfNotExists != missing || table.Relpersistence != persistence.value || n.OrReplace || len(n.Columns) != definition.columns || len(n.Constraints) != definition.constraints || len(n.LikeClauses) != definition.likes || (n.ReferTable != nil) != definition.typed {
						t.Fatalf("table definition = %#v", n)
					}
					if (n.Columns == nil) != (definition.columns == 0) || (n.Constraints == nil) != (definition.constraints == 0) || (n.LikeClauses == nil) != (definition.likes == 0) {
						t.Fatal("table element nilness changed")
					}
					if raw, err := n.Span().Slice(sql); err != nil || raw != body {
						t.Fatalf("table root span = %q/%v", raw, err)
					}
					if len(table.Name.Parts) != 2 || table.Name.Parts[0].Name != "Σ" || table.Name.Parts[1].Name != "T" {
						t.Fatalf("table name = %#v", table.Name)
					}
					for _, part := range table.Name.Parts {
						if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
							t.Fatalf("source table spelling = %#v/%q/%v", part, raw, err)
						}
					}
					children := []ast.Node{table}
					for _, c := range n.Columns {
						children = append(children, c)
					}
					for _, c := range n.Constraints {
						children = append(children, c)
					}
					for _, c := range n.LikeClauses {
						children = append(children, c)
					}
					if definition.typed {
						if n.ReferTable == table || n.ReferTable.Relpersistence != 0 || n.ReferTable.Name.Parts[1].Raw != `"Type"` {
							t.Fatalf("typed table = %#v", n.ReferTable)
						}
						children = append(children, n.ReferTable)
					}
					if definition.options {
						if len(n.Inherits) != 2 || n.Inherits[0] == n.Inherits[1] || n.Inherits[0].Name.Parts[1].Name != "Parent" || n.Inherits[0].Name.Parts[1].Raw != `"Parent"` || n.PartitionBy == nil || n.AccessMethod != "heap" || n.WithOptions == nil || n.OnCommit != ast.ONCOMMIT_DROP || n.Tablespace.Name != "Space" || n.Tablespace.Raw != `"Space"` {
							t.Fatalf("table options = %#v", n)
						}
						for _, parent := range n.Inherits {
							if raw, err := parent.Span().Slice(sql); err != nil || raw != `"Σ"."Parent"` || parent.Name.Parts[1].Quote != lex.QuoteDouble {
								t.Fatalf("inherited table = %#v, span = %q/%v", parent, raw, err)
							}
						}
						children = append(children, n.Inherits[0], n.Inherits[1], n.PartitionBy, n.WithOptions)
					} else if n.Inherits != nil || n.PartitionBy != nil || n.WithOptions != nil || n.AccessMethod != "" || n.OnCommit != ast.ONCOMMIT_NOOP || n.Tablespace.Present() {
						t.Fatalf("absent table options = %#v", n)
					}
					seen := make([]int, len(children))
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						for i, c := range children {
							if node == c {
								seen[i]++
							}
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
						t.Fatal("table Visitor aborted")
					}
					for i, c := range seen {
						if c != 1 {
							t.Fatalf("table child %d visits = %d", i, c)
						}
					}
					var out strings.Builder
					err = n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
					if err != nil {
						t.Fatal(err)
					}
					if definition.likes != 0 && !strings.Contains(out.String(), `LIKE "Σ"."Old" INCLUDING DEFAULTS`) {
						t.Fatal(out.String())
					}
					before := out.String()
					if _, err := p.ParseOneStmt("CREATE TABLE later(z integer)"); err != nil {
						t.Fatal(err)
					}
					out.Reset()
					_ = n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
					if before != out.String() || n.Table != table {
						t.Fatal("table retained AST changed")
					}
				})
			}
		}
		for _, bound := range []struct{ name, sql string }{{name: "range", sql: "FOR VALUES FROM (1) TO (10)"}, {name: "list", sql: "FOR VALUES IN (1,2)"}, {name: "default", sql: "DEFAULT"}} {
			t.Run(persistence.name+" partition "+bound.name, func(t *testing.T) {
				body := `CREATE ` + persistence.sql + `TABLE "Σ"."T" PARTITION OF "Σ"."Parent" ` + bound.sql + ` USING heap WITH (fillfactor=70) ON COMMIT DELETE ROWS TABLESPACE "Space"`
				sql := "/*é*/ " + body
				stmt, err := pgparser.New().ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateTableStmt)
				if n.PartitionBound == nil || n.ReferTable == nil || n.ReferTable.Name.Parts[1].Name != "Parent" || n.ReferTable.Relpersistence != 0 || n.Table.(*ast.TableName).Relpersistence != persistence.value || n.Temporary != persistence.temporary || n.Columns != nil || n.Constraints != nil || n.OnCommit != ast.ONCOMMIT_DELETE_ROWS || n.WithOptions == nil || n.AccessMethod != "heap" || n.Tablespace.Raw != `"Space"` {
					t.Fatalf("table partition = %#v", n)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("partition span = %q/%v", raw, err)
				}
				_ = restoreString(t, n)
			})
		}
		for _, missing := range []bool{false, true} {
			for _, execute := range []bool{false, true} {
				for _, data := range []bool{false, true} {
					name := persistence.name + " CTAS"
					if missing {
						name += " missing"
					}
					if execute {
						name += " execute"
					}
					if data {
						name += " data"
					}
					t.Run(name, func(t *testing.T) {
						body := "CREATE " + persistence.sql + "TABLE "
						if missing {
							body += "IF NOT EXISTS "
						}
						body += `"Σ"."T" (alias) USING heap WITH (fillfactor=70) ON COMMIT DROP TABLESPACE "Space" AS `
						if execute {
							body += "EXECUTE prepared(1)"
						} else {
							body += "SELECT 1"
						}
						if data {
							body += " WITH DATA"
						} else {
							body += " WITH NO DATA"
						}
						sql := "/*é*/ " + body
						p := pgparser.New()
						stmt, err := p.ParseOneStmt(sql)
						if err != nil {
							t.Fatal(err)
						}
						n := stmt.(*ast.CreateTableStmt)
						table := n.Table.(*ast.TableName)
						if n.Temporary != (persistence.value != 'p') || n.IfNotExists != missing || table.Relpersistence != persistence.value || len(table.Name.Parts) != 2 || table.Name.Parts[1].Name != "T" || table.Name.Parts[1].Raw != "" || table.Name.Parts[1].Span != (loc.Span{}) || table.Span() != (loc.Span{}) || n.Columns != nil || n.AsColumns == nil || n.WithOptions == nil || n.AccessMethod != "heap" || n.OnCommit != ast.ONCOMMIT_DROP || n.Tablespace.Name != "Space" || n.SkipData == data {
							t.Fatalf("CTAS projection = %#v", n)
						}
						if execute {
							if n.Execute != "prepared" || n.Query != nil {
								t.Fatalf("CTAS EXECUTE name = %q/%T", n.Execute, n.Query)
							}
						} else {
							if _, ok := n.Query.(*ast.SelectStmt); !ok || n.Execute != "" {
								t.Fatalf("CTAS SELECT = %T/%q", n.Query, n.Execute)
							}
						}
						if raw, err := n.Span().Slice(sql); err != nil || raw != body {
							t.Fatalf("CTAS span = %q/%v", raw, err)
						}
						seenTable, seenQuery := 0, 0
						if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
							if node == table {
								seenTable++
							}
							if n.Query != nil && node == n.Query {
								seenQuery++
							}
							return node, false
						}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seenTable != 1 || (!execute && seenQuery != 1) {
							t.Fatalf("CTAS Visitor = %d/%d/%v", seenTable, seenQuery, ok)
						}
						var out strings.Builder
						err = n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
						if err != nil {
							t.Fatal(err)
						}
						round := mustParseOne(t, out.String()).(*ast.CreateTableStmt)
						if round.SkipData == data || round.Execute != n.Execute || len(round.ExecuteParams) != len(n.ExecuteParams) || round.AsColumns == nil || round.OnCommit != n.OnCommit {
							t.Fatal(out.String())
						}
						before := out.String()
						if _, err := p.ParseOneStmt("CREATE TABLE later AS SELECT 2"); err != nil {
							t.Fatal(err)
						}
						out.Reset()
						_ = n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
						if before != out.String() || n.Table != table {
							t.Fatal("CTAS reuse changed retained AST")
						}
					})
				}
			}
		}
	}
	for _, missing := range []bool{false, true} {
		for _, partition := range []bool{false, true} {
			name := "foreign"
			if missing {
				name += " missing"
			}
			if partition {
				name += " partition"
			}
			t.Run(name, func(t *testing.T) {
				body := "CREATE FOREIGN TABLE "
				if missing {
					body += "IF NOT EXISTS "
				}
				body += `"Σ"."T" `
				if partition {
					body += `PARTITION OF "Σ"."Parent" FOR VALUES FROM (1) TO (10)`
				} else {
					body += `(a integer) INHERITS ("Σ"."Parent")`
				}
				body += ` SERVER remote OPTIONS (table_name 'source')`
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateForeignTableStmt)
				if n.Base.IfNotExists != missing || n.Servername != "remote" || n.Options == nil || len(n.Options.Items) != 1 || n.Base.Relation.Relpersistence != 'p' || n.Base.Relation.Name.Parts[1].Name != "T" || n.Base.Relation.Name.Parts[1].Raw != "" || n.Base.InhRelations == nil || len(n.Base.InhRelations.Items) != 1 {
					t.Fatalf("foreign table = %#v", n)
				}
				switch {
				case partition:
					parent := n.Base.InhRelations.Items[0].(*ast.RangeVar)
					if n.Base.Partbound == nil || n.Base.TableElts != nil || parent.Location != 0 || !parent.Inh || parent.Relpersistence != 'p' || parent.Relname != "Parent" {
						t.Fatalf("foreign partition = %#v", n.Base)
					}
					if raw, err := n.Base.Relation.Span().Slice(sql); err != nil || raw != `"Σ"."T"` {
						t.Fatalf("foreign partition relation span = %q/%v", raw, err)
					}
					if raw, err := parent.Span().Slice(sql); err != nil || raw != `"Σ"."Parent"` {
						t.Fatalf("foreign partition parent span = %q/%v", raw, err)
					}
				case n.Base.Partbound != nil || len(n.Base.TableElts.Items) != 1:
					t.Fatalf("foreign definitions = %#v", n.Base)
				case n.Base.Relation.Span() != (loc.Span{}):
					t.Fatalf("foreign INHERITS relation span = %#v", n.Base.Relation.Span())
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("foreign span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == n.Base.Relation {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("foreign Visitor = %d/%v", seen, ok)
				}
				want := "CREATE FOREIGN TABLE "
				if missing {
					want += "IF NOT EXISTS "
				}
				if partition {
					want += `"Σ"."T" PARTITION OF "Σ"."Parent" FOR VALUES FROM (1) TO (10)`
				} else {
					want += `"Σ"."T" ("a" INTEGER) INHERITS ("Σ"."Parent")`
				}
				want += ` SERVER "remote" OPTIONS ("table_name" 'source')`
				if got := restoreString(t, n); got != want {
					t.Fatalf("foreign table Restore = %q, want %q", got, want)
				}
				table := n.Base.Relation
				if _, err := p.ParseOneStmt("CREATE FOREIGN TABLE later(a integer) SERVER other"); err != nil {
					t.Fatal(err)
				}
				if n.Base.Relation != table || table.Name.Parts[1].Name != "T" {
					t.Fatal("foreign reuse changed retained AST")
				}
			})
		}
	}
	for _, unlogged := range []bool{false, true} {
		for _, missing := range []bool{false, true} {
			for _, data := range []bool{false, true} {
				name := "materialized"
				if unlogged {
					name += " unlogged"
				}
				if missing {
					name += " missing"
				}
				if data {
					name += " data"
				}
				t.Run(name, func(t *testing.T) {
					body := "CREATE "
					persistence := byte('p')
					if unlogged {
						body += "UNLOGGED "
						persistence = 'u'
					}
					body += "MATERIALIZED VIEW "
					if missing {
						body += "IF NOT EXISTS "
					}
					target := `"Σ"."T" (alias) USING heap WITH (fillfactor=70) TABLESPACE "Space"`
					body += target + " AS SELECT 1"
					if data {
						body += " WITH DATA"
					} else {
						body += " WITH NO DATA"
					}
					sql := "/*é*/ " + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.CreateTableAsStmt)
					into := n.Into
					if n.Objtype != "OBJECT_MATVIEW" || n.IfNotExists != missing || n.IsSelectInto || into == nil || into.Rel.Relpersistence != persistence || into.SkipData == data || into.AccessMethod != "heap" || into.Options == nil || len(into.Options.Items) != 1 || into.ColNames == nil || len(into.ColNames.Items) != 1 || into.ColNames.Items[0].(*ast.String).Str != "alias" || into.OnCommit != ast.ONCOMMIT_NOOP || into.TableSpaceName.Raw != `"Space"` || into.Rel.Name.Parts[1].Raw != "" || into.Rel.Span() != (loc.Span{}) {
						t.Fatalf("materialized target = %#v/%#v", n, into)
					}
					if raw, err := into.Span().Slice(sql); err != nil || raw != target {
						t.Fatalf("materialized target span = %q/%v", raw, err)
					}
					if raw, err := n.Span().Slice(sql); err != nil || raw != body {
						t.Fatalf("materialized root span = %q/%v", raw, err)
					}
					seen := 0
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						if node == into || node == into.Rel || node == n.Query || node == into.Options || node == into.ColNames {
							seen++
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 5 {
						t.Fatalf("materialized Visitor = %d/%v", seen, ok)
					}
					var out strings.Builder
					if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
						t.Fatalf("materialized Restore = %v", err)
					}
					if got := mustParseOne(t, out.String()).(*ast.CreateTableAsStmt); got.Into.SkipData == data || got.Into.ColNames == nil || got.Into.Options == nil {
						t.Fatal(out.String())
					}
					if _, err := p.ParseOneStmt("CREATE MATERIALIZED VIEW later AS SELECT 2"); err != nil {
						t.Fatal(err)
					}
					if n.Into != into || into.Rel.Name.Parts[1].Name != "T" || into.SkipData == data {
						t.Fatal("materialized reuse changed retained target")
					}
				})
			}
		}
	}
	t.Run("CTAS empty SELECT target", func(t *testing.T) {
		n := mustParseOne(t, "CREATE TABLE t AS SELECT").(*ast.CreateTableStmt)
		q := n.Query.(*ast.SelectStmt)
		if q.Fields == nil || len(q.Fields.Items) != 0 {
			t.Fatalf("empty SELECT fields = %#v", q.Fields)
		}
		_ = restoreString(t, n)
	})
	for _, sql := range []string{"CREATE TABLE", "CREATE TABLE t (a)", "CREATE TABLE t PARTITION OF p FOR VALUES FROM (1)", "CREATE TABLE t AS SELECT FROM", "CREATE FOREIGN TABLE t(a integer)", "CREATE MATERIALIZED VIEW t AS"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid table accepted")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE valid(a integer)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestPartitionConstructionAlignment(t *testing.T) {
	for _, strategy := range []struct{ name, sql, want string }{
		{name: "range", sql: "range", want: "r"},
		{name: "list", sql: "LIST", want: "l"},
		{name: "hash", sql: "Hash", want: "h"},
		{name: "quoted range", sql: `"Range"`, want: "r"},
	} {
		for _, key := range []struct {
			name, sql  string
			expression bool
		}{
			{name: "column", sql: `"é"`},
			{name: "function", sql: `abs(a)`, expression: true},
			{name: "parenthesized", sql: `(a+1)`, expression: true},
		} {
			for _, metadata := range []bool{false, true} {
				name := strategy.name + " " + key.name
				if metadata {
					name += " metadata"
				}
				t.Run(name, func(t *testing.T) {
					element := key.sql
					if metadata {
						element += ` COLLATE "C" ops`
					}
					body := `CREATE TABLE t(a integer) PARTITION BY ` + strategy.sql + ` (` + element + `)`
					sql := "/*é*/ " + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.CreateTableStmt)
					spec := n.PartitionBy
					if spec == nil || spec.Strategy != strategy.want || spec.Location != -1 || spec.Span() != loc.InvalidSpan() || spec.PartParams == nil || len(spec.PartParams.Items) != 1 {
						t.Fatalf("partition spec = %#v", spec)
					}
					elem := spec.PartParams.Items[0].(*ast.PartitionElem)
					if elem.Location != -1 || (elem.Expr != nil) != key.expression || (elem.Collation != nil) != metadata || (elem.Opclass != nil) != metadata {
						t.Fatalf("partition element = %#v", elem)
					}
					if key.expression {
						if elem.Name != "" {
							t.Fatalf("expression key name = %q", elem.Name)
						}
					} else if elem.Name != "é" {
						t.Fatalf("column key = %q", elem.Name)
					}
					if raw, err := elem.Span().Slice(sql); err != nil || raw != element {
						t.Fatalf("element span = %q/%v", raw, err)
					}
					if metadata && (len(elem.Collation.Items) != 1 || elem.Collation.Items[0].(*ast.String).Str != "C" || len(elem.Opclass.Items) != 1 || elem.Opclass.Items[0].(*ast.String).Str != "ops") {
						t.Fatalf("partition metadata = %#v", elem)
					}
					children := []ast.Node{spec, spec.PartParams, elem}
					if elem.Expr != nil {
						children = append(children, elem.Expr)
					}
					if metadata {
						children = append(children, elem.Collation, elem.Opclass)
					}
					seen := make([]int, len(children))
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						for i, c := range children {
							if node == c {
								seen[i]++
							}
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
						t.Fatal("partition key Visitor aborted")
					}
					for i, c := range seen {
						if c != 1 {
							t.Fatalf("partition key child %d visits = %d", i, c)
						}
					}
					before := restoreString(t, n)
					if _, err := p.ParseOneStmt("CREATE TABLE later(a integer) PARTITION BY HASH(a)"); err != nil {
						t.Fatal(err)
					}
					if n.PartitionBy != spec || spec.PartParams.Items[0] != elem || restoreString(t, n) != before {
						t.Fatal("partition parser reuse changed retained key")
					}
				})
			}
		}
	}
	for _, consumer := range []struct {
		name, head, tail string
		direct, alter    bool
	}{
		{name: "table", head: "CREATE TABLE child PARTITION OF parent ", direct: true},
		{name: "foreign", head: "CREATE FOREIGN TABLE child PARTITION OF parent ", tail: " SERVER remote"},
		{name: "alter", head: "ALTER TABLE parent ATTACH PARTITION child ", alter: true},
	} {
		for _, tc := range []struct {
			name, sql, tag, span, restored string
			count                          int
		}{
			{name: "in", sql: "FOR VALUES IN (1,2,1)", tag: "IN", span: "IN (1,2,1)", restored: "FOR VALUES IN (1, 2, 1)", count: 3},
			{name: "from", sql: "FOR VALUES FROM (1,2) TO (10,20)", tag: "FROM", span: "FROM (1,2) TO (10,20)", restored: "FOR VALUES FROM (1, 2) TO (10, 20)", count: 2},
			{name: "hash", sql: "FOR VALUES WITH (modulus 4, remainder 1)", tag: "WITH", span: "WITH (modulus 4, remainder 1)", restored: "FOR VALUES WITH (MODULUS 4, REMAINDER 1)", count: 2},
			{name: "default", sql: "DEFAULT", tag: "DEFAULT", span: "DEFAULT", restored: "DEFAULT"},
		} {
			t.Run(consumer.name+" bound "+tc.name, func(t *testing.T) {
				body := consumer.head + tc.sql + consumer.tail
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var bound *ast.PartitionBoundSpec
				switch {
				case consumer.direct:
					bound = stmt.(*ast.CreateTableStmt).PartitionBound
				case consumer.alter:
					bound = stmt.(*ast.AlterTableStmt).Specs[0].PartitionBound
				default:
					bound = stmt.(*ast.CreateForeignTableStmt).Base.Partbound.(*ast.PartitionBoundSpec)
				}
				wantTag := tc.tag
				if !consumer.direct && tc.tag == "DEFAULT" {
					wantTag = "default"
				}
				if bound == nil || bound.BoundType != wantTag {
					t.Fatalf("partition bound = %#v", bound)
				}
				switch {
				case consumer.direct:
					if raw, err := bound.Span().Slice(sql); err != nil || raw != tc.span {
						t.Fatalf("direct bound span = %q/%v", raw, err)
					}
				case consumer.alter:
					if bound.Span() != loc.InvalidSpan() {
						t.Fatalf("attach-partition bound span = %#v", bound.Span())
					}
				default:
					if raw, err := bound.Span().Slice(sql); err != nil || raw != tc.sql {
						t.Fatalf("foreign partition bound span = %q/%v", raw, err)
					}
				}
				children := []ast.Node{bound}
				switch tc.tag {
				case "IN":
					if len(bound.In) != tc.count || bound.From != nil || bound.To != nil || bound.Options != nil {
						t.Fatalf("IN values = %#v", bound)
					}
					for _, e := range bound.In {
						children = append(children, e)
					}
				case "FROM":
					if len(bound.From) != tc.count || len(bound.To) != tc.count || bound.In != nil || bound.Options != nil {
						t.Fatalf("FROM values = %#v", bound)
					}
					for _, e := range bound.From {
						children = append(children, e)
					}
					for _, e := range bound.To {
						children = append(children, e)
					}
				case "WITH":
					if bound.In != nil || bound.From != nil || bound.To != nil || bound.Options == nil || len(bound.Options.Items) != 2 {
						t.Fatalf("hash options = %#v", bound)
					}
					children = append(children, bound.Options)
					for i, item := range bound.Options.Items {
						option := item.(*ast.DefElem)
						value := option.Arg.(*ast.Integer)
						wantName, wantValue := "modulus", int64(4)
						if i == 1 {
							wantName, wantValue = "remainder", 1
						}
						wantLocation := ast.ParseLoc(0)
						if !consumer.direct {
							wantLocation = -1
						}
						if option.Defname != wantName || value.Ival != wantValue || option.Location != wantLocation || value.Span() != loc.InvalidSpan() {
							t.Fatalf("hash option = %#v/%#v", option, value)
						}
						if consumer.direct {
							if option.Span() != loc.InvalidSpan() || bound.Options.Span() != loc.InvalidSpan() {
								t.Fatal("inline hash metadata enriched")
							}
						} else {
							raw, err := option.Span().Slice(sql)
							if err != nil || !strings.HasPrefix(raw, wantName) {
								t.Fatalf("named hash option span = %q/%v", raw, err)
							}
						}
						children = append(children, option, value)
					}
				case "DEFAULT":
					if bound.In != nil || bound.From != nil || bound.To != nil || bound.Options != nil {
						t.Fatalf("DEFAULT payload = %#v", bound)
					}
				}
				seen := make([]int, len(children))
				if _, ok := bound.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, c := range children {
						if node == c {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("bound Visitor aborted")
				}
				for i, c := range seen {
					if c != 1 {
						t.Fatalf("bound child %d visits = %d", i, c)
					}
				}
				var out strings.Builder
				if err := bound.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
					t.Fatal(err)
				}
				if out.String() != tc.restored {
					t.Fatalf("bound Restore = %q, want %q", out.String(), tc.restored)
				}
				if consumer.direct || consumer.alter {
					_ = restoreString(t, stmt)
				} else {
					want := `CREATE FOREIGN TABLE "child" PARTITION OF "parent" ` + tc.restored + ` SERVER "remote"`
					if got := restoreString(t, stmt); got != want {
						t.Fatalf("foreign partition Restore = %q, want %q", got, want)
					}
				}
				if _, err := p.ParseOneStmt("CREATE TABLE later PARTITION OF parent DEFAULT"); err != nil {
					t.Fatal(err)
				}
				if bound.BoundType != wantTag {
					t.Fatal("bound parser reuse changed retained AST")
				}
			})
		}
	}
	t.Run("general hash duplicate options", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FOREIGN TABLE t PARTITION OF p FOR VALUES WITH (remainder 1, modulus 4, modulus 4) SERVER remote").(*ast.CreateForeignTableStmt)
		b := n.Base.Partbound.(*ast.PartitionBoundSpec)
		if len(b.Options.Items) != 3 || b.Options.Items[0].(*ast.DefElem).Defname != "remainder" || b.Options.Items[1] == b.Options.Items[2] {
			t.Fatalf("hash option order/ownership = %#v", b.Options)
		}
	})
	t.Run("inline hash unknown names", func(t *testing.T) {
		n := mustParseOne(t, "CREATE TABLE t PARTITION OF p FOR VALUES WITH (alpha 4, beta 1)").(*ast.CreateTableStmt)
		if n.PartitionBound.Options.Items[0].(*ast.DefElem).Defname != "alpha" || n.PartitionBound.Options.Items[1].(*ast.DefElem).Defname != "beta" {
			t.Fatalf("hash option names = %#v", n.PartitionBound.Options)
		}
	})
	for _, sql := range []string{"CREATE TABLE t(a integer) PARTITION BY RANGE()", "CREATE TABLE t(a integer) PARTITION BY RANGE(a COLLATE)", "CREATE TABLE t PARTITION OF p FOR VALUES IN ()", "CREATE TABLE t PARTITION OF p FOR VALUES FROM (1)", "CREATE TABLE t PARTITION OF p FOR VALUES WITH (modulus 4)", "CREATE FOREIGN TABLE t PARTITION OF p FOR VALUES WITH (modulus) SERVER remote"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid partition accepted")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE valid(a integer) PARTITION BY HASH(a)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestColumnDefinitionConstructionAlignment(t *testing.T) {
	for _, consumer := range []struct {
		name, head, tail                   string
		typed, withOptions, foreign, alter bool
	}{
		{name: "table", head: `CREATE TABLE "Σ"."T" (`, tail: ")"},
		{name: "typed", head: `CREATE TABLE "Σ"."T" OF "Σ"."Type" (`, tail: ")", typed: true},
		{name: "typed with options", head: `CREATE TABLE "Σ"."T" OF "Σ"."Type" (`, tail: ")", typed: true, withOptions: true},
		{name: "foreign", head: `CREATE FOREIGN TABLE "Σ"."T" (`, tail: ") SERVER remote", foreign: true},
		{name: "alter add", head: `ALTER TABLE "Σ"."T" ADD COLUMN `, alter: true},
	} {
		for _, tc := range []struct {
			name, sql     string
			types         []ast.ColumnOptionType
			values, spans []string
		}{
			{name: "empty"},
			{name: "collation", sql: `COLLATE "Σ"."C"`, types: []ast.ColumnOptionType{ast.ColumnOptionCollate}, values: []string{"Σ.C"}, spans: []string{`COLLATE "Σ"."C"`}},
			{name: "compression", sql: "COMPRESSION pglz", types: []ast.ColumnOptionType{ast.ColumnOptionCompression}, values: []string{"pglz"}, spans: []string{"COMPRESSION pglz"}},
			{name: "storage", sql: "STORAGE extended", types: []ast.ColumnOptionType{ast.ColumnOptionStorage}, values: []string{"extended"}, spans: []string{"STORAGE extended"}},
			{name: "foreign options", sql: "OPTIONS (column_name 'é', alias 'other')", types: []ast.ColumnOptionType{ast.ColumnOptionForeignOptions}, values: []string{""}, spans: []string{"OPTIONS (column_name 'é', alias 'other')"}},
			{name: "mixed", sql: `COLLATE "Σ"."C" COMPRESSION pglz STORAGE external OPTIONS (column_name 'é')`, types: []ast.ColumnOptionType{ast.ColumnOptionCollate, ast.ColumnOptionCompression, ast.ColumnOptionStorage, ast.ColumnOptionForeignOptions}, values: []string{"Σ.C", "pglz", "external", ""}, spans: []string{`COLLATE "Σ"."C"`, "COMPRESSION pglz", "STORAGE external", "OPTIONS (column_name 'é')"}},
			{name: "duplicate unknown", sql: "COMPRESSION first COMPRESSION mystery STORAGE unusual", types: []ast.ColumnOptionType{ast.ColumnOptionCompression, ast.ColumnOptionCompression, ast.ColumnOptionStorage}, values: []string{"first", "mystery", "unusual"}, spans: []string{"COMPRESSION first", "COMPRESSION mystery", "STORAGE unusual"}},
		} {
			t.Run(consumer.name+" "+tc.name, func(t *testing.T) {
				column := `"é"`
				if !consumer.typed {
					column += " integer"
				}
				if consumer.withOptions {
					column += " WITH OPTIONS"
				}
				if tc.sql != "" {
					column += " " + tc.sql
				}
				body := consumer.head + column + consumer.tail
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var col *ast.ColumnDef
				switch {
				case consumer.foreign:
					col = stmt.(*ast.CreateForeignTableStmt).Base.TableElts.Items[0].(*ast.ColumnDef)
				case consumer.alter:
					col = stmt.(*ast.AlterTableStmt).Specs[0].NewColumns[0]
				default:
					col = stmt.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
				}
				if (col.Type == nil) != consumer.typed || len(col.Name.Parts) != 1 || col.Name.Parts[0].Name != "é" || col.Name.Parts[0].Raw != "" || col.Name.Parts[0].Span != (loc.Span{}) || col.Name.Span != (loc.Span{}) || len(col.Options) != len(tc.types) || (col.Options == nil) != (tc.sql == "") {
					t.Fatalf("column projection = %#v", col)
				}
				if raw, err := col.Span().Slice(sql); err != nil || raw != column {
					t.Fatalf("column span = %q/%v", raw, err)
				}
				children := []ast.Node{col}
				if col.Type != nil {
					children = append(children, col.Type)
				}
				for i, opt := range col.Options {
					if opt.Tp != tc.types[i] || opt.StrValue != tc.values[i] || opt.Expr != nil || opt.Refer != nil || opt.SequenceOptions != nil {
						t.Fatalf("column option %d = %#v", i, opt)
					}
					if raw, err := opt.Span().Slice(sql); err != nil || raw != tc.spans[i] {
						t.Fatalf("column option span = %q/%v", raw, err)
					}
					children = append(children, opt)
					if opt.Tp == ast.ColumnOptionForeignOptions {
						if opt.Options == nil || len(opt.Options.Items) == 0 || opt.Options.Items[0].(*ast.DefElem).Defname != "column_name" || opt.Options.Items[0].(*ast.DefElem).Arg.(*ast.String).Str != "é" {
							t.Fatalf("foreign column options = %#v", opt.Options)
						}
						children = append(children, opt.Options)
					} else if opt.Options != nil {
						t.Fatalf("unexpected option list = %#v", opt.Options)
					}
				}
				if len(col.Options) > 1 && col.Options[0] == col.Options[1] {
					t.Fatal("distinct column options share node")
				}
				seen := make([]int, len(children))
				if _, ok := col.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, c := range children {
						if node == c {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("column Visitor aborted")
				}
				for i, c := range seen {
					if c != 1 {
						t.Fatalf("column child %d visits=%d", i, c)
					}
				}
				var out strings.Builder
				if err := col.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
					t.Fatal(err)
				}
				before := out.String()
				_ = restoreString(t, stmt)
				if _, err := p.ParseOneStmt("CREATE TABLE later(z text)"); err != nil {
					t.Fatal(err)
				}
				out.Reset()
				if err := col.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != before {
					t.Fatalf("retained column Restore=%q/%v", out.String(), err)
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		flags     uint32
	}{
		{name: "bare"},
		{name: "comments", sql: "INCLUDING COMMENTS", flags: 1},
		{name: "compression", sql: "INCLUDING COMPRESSION", flags: 2},
		{name: "constraints", sql: "INCLUDING CONSTRAINTS", flags: 4},
		{name: "defaults", sql: "INCLUDING DEFAULTS", flags: 8},
		{name: "generated", sql: "INCLUDING GENERATED", flags: 16},
		{name: "identity", sql: "INCLUDING IDENTITY", flags: 32},
		{name: "indexes", sql: "INCLUDING INDEXES", flags: 64},
		{name: "statistics", sql: "INCLUDING STATISTICS", flags: 128},
		{name: "storage", sql: "INCLUDING STORAGE", flags: 256},
		{name: "all", sql: "INCLUDING ALL", flags: 0xffffffff},
		{name: "exclude only", sql: "EXCLUDING DEFAULTS"},
		{name: "include exclude", sql: "INCLUDING ALL EXCLUDING DEFAULTS", flags: 0xfffffff7},
		{name: "duplicate include", sql: "INCLUDING DEFAULTS INCLUDING DEFAULTS", flags: 8},
		{name: "mixed", sql: "INCLUDING DEFAULTS EXCLUDING DEFAULTS INCLUDING COMMENTS", flags: 1},
	} {
		t.Run("like "+tc.name, func(t *testing.T) {
			like := `LIKE "Σ"."Original"`
			if tc.sql != "" {
				like += " " + tc.sql
			}
			body := "CREATE TABLE t (" + like + ")"
			sql := "/*é*/ " + body
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.CreateTableStmt)
			clause := n.LikeClauses[0]
			table := clause.Relation
			if n.Columns != nil || n.Constraints != nil || len(n.LikeClauses) != 1 || clause.Options != tc.flags || clause.RelationOid != 0 || clause.Columns != nil || clause.AncillaryData != nil || table.Relpersistence != 'p' || len(table.Name.Parts) != 2 || table.Name.Parts[1].Name != "Original" || table.Name.Parts[1].Raw != "" || table.Span() != (loc.Span{}) {
				t.Fatalf("LIKE projection=%#v/%#v", clause, table)
			}
			if raw, err := clause.Span().Slice(sql); err != nil || raw != like {
				t.Fatalf("LIKE span=%q/%v", raw, err)
			}
			seen := 0
			if _, ok := clause.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == table {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("LIKE Visitor=%d/%v", seen, ok)
			}
			var out strings.Builder
			if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || !strings.Contains(out.String(), "LIKE ") {
				t.Fatalf("LIKE Restore=%q/%v", out.String(), err)
			}
			if _, err := p.ParseOneStmt("CREATE TABLE later(LIKE other)"); err != nil {
				t.Fatal(err)
			}
			if clause.Relation != table || table.Name.Parts[1].Name != "Original" || clause.Options != tc.flags {
				t.Fatal("LIKE parser reuse changed retained node")
			}
		})
	}
	t.Run("foreign option without argument", func(t *testing.T) {
		n := mustParseOne(t, "CREATE TABLE t(a integer OPTIONS (x))").(*ast.CreateTableStmt)
		opt := n.Columns[0].(*ast.ColumnDef).Options[0]
		item := opt.Options.Items[0].(*ast.DefElem)
		if opt.Tp != ast.ColumnOptionForeignOptions || item.Defname != "x" || item.Arg != nil || item.Location != -1 {
			t.Fatalf("bare foreign option = %#v/%#v", opt, item)
		}
	})
	for _, sql := range []string{"CREATE TABLE t(a integer COLLATE)", "CREATE TABLE t(a integer COMPRESSION)", "CREATE TABLE t(a integer STORAGE)", "CREATE TABLE t(a integer OPTIONS (x,))", "CREATE TABLE t(LIKE)", "CREATE TABLE t OF typ (a WITH)"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid column accepted")
			}
			if _, err := p.ParseOneStmt("CREATE TABLE valid(a integer)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestConstraintAttributesConstructionAlignment(t *testing.T) {
	for _, consumer := range []struct {
		name, head, tail              string
		typed, foreign, domain, alter bool
	}{
		{name: "table", head: "CREATE TABLE t(a integer ", tail: ")"},
		{name: "typed", head: "CREATE TABLE t OF typ(a WITH OPTIONS ", tail: ")", typed: true},
		{name: "foreign", head: "CREATE FOREIGN TABLE t(a integer ", tail: ") SERVER remote", foreign: true},
		{name: "domain", head: "CREATE DOMAIN d AS integer ", domain: true},
		{name: "alter", head: "ALTER TABLE t ADD COLUMN a integer ", alter: true},
	} {
		for _, tc := range []struct {
			name, sql string
			values    []string
		}{
			{name: "deferrable", sql: "DEFERRABLE", values: []string{"deferrable"}},
			{name: "not deferrable", sql: "NOT DEFERRABLE", values: []string{"not deferrable"}},
			{name: "deferred", sql: "INITIALLY DEFERRED", values: []string{"initially deferred"}},
			{name: "immediate", sql: "INITIALLY IMMEDIATE", values: []string{"initially immediate"}},
		} {
			t.Run("column "+consumer.name+" "+tc.name, func(t *testing.T) {
				sql := "/*é*/ " + consumer.head + tc.sql + consumer.tail
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var options []*ast.ColumnOption
				switch {
				case consumer.domain:
					options = stmt.(*ast.CreateDomainStmt).Constraints
				case consumer.foreign:
					options = stmt.(*ast.CreateForeignTableStmt).Base.TableElts.Items[0].(*ast.ColumnDef).Options
				case consumer.alter:
					options = stmt.(*ast.AlterTableStmt).Specs[0].NewColumns[0].Options
				default:
					options = stmt.(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef).Options
				}
				if len(options) != len(tc.values) {
					t.Fatalf("attributes = %#v", options)
				}
				for i, opt := range options {
					if opt.Tp != ast.ColumnOptionNoOption || opt.StrValue != tc.values[i] || opt.Expr != nil || opt.Refer != nil || opt.Options != nil || opt.SequenceOptions != nil || opt.Stored || opt.NullsNotDistinct || opt.GeneratedWhen != 0 {
						t.Fatalf("attribute %d = %#v", i, opt)
					}
					if raw, err := opt.Span().Slice(sql); err != nil || raw != strings.ToUpper(tc.values[i]) {
						t.Fatalf("attribute span = %q/%v", raw, err)
					}
					var out strings.Builder
					if err := opt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != strings.ToUpper(tc.values[i]) {
						t.Fatalf("attribute Restore = %q/%v", out.String(), err)
					}
					if i > 0 && opt == options[0] {
						t.Fatal("attribute nodes share ownership")
					}
				}
				seen := make([]int, len(options))
				if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					for i, opt := range options {
						if node == opt {
							seen[i]++
						}
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
					t.Fatal("attribute Visitor aborted")
				}
				for i, count := range seen {
					if count != 1 {
						t.Fatalf("attribute %d visits=%d", i, count)
					}
				}
				if _, err := p.ParseOneStmt("CREATE TABLE later(z integer)"); err != nil {
					t.Fatal(err)
				}
				if options[0].StrValue != tc.values[0] {
					t.Fatal("parser reuse changed retained attributes")
				}
			})
		}
	}
	for _, kind := range []struct {
		name, sql string
		tp        ast.ConstraintType
		expr      bool
	}{
		{name: "check", sql: "CHECK (VALUE > 0)", tp: ast.ConstraintCheck, expr: true},
		{name: "not null", sql: "NOT NULL", tp: ast.ConstraintNotNull},
	} {
		for _, attr := range []struct {
			name, sql                             string
			deferrable, deferred, skip, noInherit bool
		}{
			{name: "empty"},
			{name: "deferrable", sql: " DEFERRABLE", deferrable: true},
			{name: "not deferrable", sql: " NOT DEFERRABLE"},
			{name: "deferred", sql: " INITIALLY DEFERRED", deferrable: true, deferred: true},
			{name: "immediate", sql: " INITIALLY IMMEDIATE"},
			{name: "not valid", sql: " NOT VALID", skip: true},
			{name: "no inherit", sql: " NO INHERIT", noInherit: true},
			{name: "conflicting", sql: " DEFERRABLE INITIALLY DEFERRED NOT VALID NO INHERIT", deferrable: true, deferred: true, skip: true, noInherit: true},
			{name: "reverse conflict", sql: " INITIALLY DEFERRED DEFERRABLE", deferrable: true, deferred: true},
		} {
			for _, named := range []bool{false, true} {
				name := "domain " + kind.name + " " + attr.name
				if named {
					name += " named"
				}
				t.Run(name, func(t *testing.T) {
					inner := kind.sql + attr.sql
					body := inner
					if named {
						body = `CONSTRAINT "é" ` + body
					}
					sql := `/*é*/ ALTER DOMAIN "Σ"."D" ADD ` + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.AlterDomainStmt)
					c := n.Def.(*ast.Constraint)
					if n.Subtype != 'C' || c.Tp != kind.tp || (c.Expr != nil) != kind.expr || c.Deferrable != attr.deferrable || c.InitDeferred != attr.deferred || c.SkipValidation != attr.skip || c.InitiallyValid == attr.skip || c.NoInherit != attr.noInherit || c.Keys != nil || c.Refer != nil || c.Option != nil {
						t.Fatalf("domain constraint = %#v", c)
					}
					if raw, err := c.Span().Slice(sql); err != nil || raw != inner {
						t.Fatalf("domain child span = %q/%v", raw, err)
					}
					if c.Name.Present() != named {
						t.Fatalf("domain name = %#v", c.Name)
					}
					if named {
						if c.Name.Name != "é" || c.Name.Raw != `"é"` || c.Name.Quote != lex.QuoteDouble {
							t.Fatalf("domain name metadata = %#v", c.Name)
						}
						if raw, err := c.Name.Span.Slice(sql); err != nil || raw != `"é"` {
							t.Fatalf("domain name span = %q/%v", raw, err)
						}
					}
					seen := 0
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
						if node == c {
							seen++
						}
						return node, false
					}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
						t.Fatalf("domain Visitor = %d/%v", seen, ok)
					}
					var out strings.Builder
					if err := c.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
						t.Fatalf("domain child Restore = %v", err)
					}
					if got := restoreString(t, n); !strings.HasSuffix(got, " ADD "+out.String()) {
						t.Fatalf("domain root Restore = %s", got)
					}
					if _, err := p.ParseOneStmt("ALTER DOMAIN later ADD CHECK (VALUE > 1)"); err != nil {
						t.Fatal(err)
					}
					if n.Def != c || c.Deferrable != attr.deferrable || c.InitiallyValid == attr.skip {
						t.Fatal("parser reuse changed domain child")
					}
				})
			}
		}
	}
	for _, consumer := range []struct {
		name, head, tail string
		alter            bool
	}{
		{name: "table", head: "CREATE TABLE t(a integer, ", tail: ")"},
		{name: "alter", head: "ALTER TABLE t ADD ", alter: true},
	} {
		for _, tc := range []struct {
			name, def string
			tp        ast.ConstraintType
		}{
			{name: "check", def: "CHECK (a > 0)", tp: ast.ConstraintCheck},
			{name: "unique", def: "UNIQUE (a)", tp: ast.ConstraintUniq},
		} {
			t.Run("named "+consumer.name+" "+tc.name, func(t *testing.T) {
				inner := tc.def + " INITIALLY DEFERRED"
				sql := "/*é*/ " + consumer.head + `CONSTRAINT "C""é" ` + inner + consumer.tail
				stmt := mustParseOne(t, sql)
				var c *ast.Constraint
				if consumer.alter {
					c = stmt.(*ast.AlterTableStmt).Specs[0].Constraint
				} else {
					c = stmt.(*ast.CreateTableStmt).Constraints[0].(*ast.Constraint)
				}
				if c.Tp != tc.tp || c.Name.Name != `C"é` || c.Name.Raw != `"C""é"` || c.Name.Quote != lex.QuoteDouble || !c.Deferrable || !c.InitDeferred {
					t.Fatalf("table name/flags = %#v", c)
				}
				if raw, err := c.Span().Slice(sql); err != nil || raw != inner {
					t.Fatalf("table child span = %q/%v", raw, err)
				}
				if raw, err := c.Name.Span.Slice(sql); err != nil || raw != `"C""é"` {
					t.Fatalf("table name span = %q/%v", raw, err)
				}
				_ = restoreString(t, stmt)
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		action    ast.ReferOptionType
	}{
		{name: "no action", sql: "NO ACTION", action: ast.ReferOptionNoAction},
		{name: "restrict", sql: "RESTRICT", action: ast.ReferOptionRestrict},
		{name: "cascade", sql: "CASCADE", action: ast.ReferOptionCascade},
		{name: "set null", sql: "SET NULL", action: ast.ReferOptionSetNull},
		{name: "set default", sql: "SET DEFAULT", action: ast.ReferOptionSetDefault},
	} {
		t.Run("update "+tc.name, func(t *testing.T) {
			sql := "CREATE TABLE t(a integer, FOREIGN KEY (a) REFERENCES parent(id) ON DELETE SET NULL (a) ON UPDATE " + tc.sql + ")"
			n := mustParseOne(t, sql).(*ast.CreateTableStmt)
			ref := n.Constraints[0].(*ast.Constraint).Refer.(*ast.ReferenceDef)
			if ref.OnUpdate == nil || ref.OnUpdate.ReferOpt != tc.action || ref.OnDelete == nil || len(ref.OnDelete.Columns) != 1 {
				t.Fatalf("reference action = %#v", ref)
			}
			_ = restoreString(t, n)
		})
	}
	for _, action := range []string{"SET NULL", "SET DEFAULT"} {
		for _, suffix := range []string{")", ") broken", " ON DELETE CASCADE)"} {
			t.Run("rejected update "+action+suffix, func(t *testing.T) {
				sql := "CREATE TABLE t(a integer, FOREIGN KEY (a) REFERENCES parent(id) ON UPDATE " + action + " (a)" + suffix
				p := pgparser.New()
				if _, err := p.ParseOneStmt(sql); err == nil {
					t.Fatal("ON UPDATE columns accepted")
				} else {
					diagnostics := pgparser.ParseDiagnostics(err)
					if len(diagnostics) == 0 || !strings.HasPrefix(diagnostics[0].Message, "ON UPDATE cannot specify columns at line 1 near ") {
						t.Fatalf("ON UPDATE diagnostic = %#v / %v", diagnostics, err)
					}
					var parseError *pgparser.ParseError
					if !errors.As(err, &parseError) || !parseError.Span.Within(len(sql)) || int(parseError.Span.Start) != strings.Index(sql, "ON UPDATE") {
						t.Fatalf("ON UPDATE position = %#v / %v", parseError, err)
					}
				}
				if _, err := p.ParseOneStmt("CREATE TABLE valid(a integer REFERENCES parent(id) ON UPDATE CASCADE)"); err != nil {
					t.Fatal(err)
				}
			})
		}
	}
	for _, names := range []string{"ALL", `"é"`, `"Σ"."é", other, "é"`} {
		for _, mode := range []struct {
			name     string
			deferred bool
		}{{name: "DEFERRED", deferred: true}, {name: "IMMEDIATE"}} {
			t.Run("set "+names+" "+mode.name, func(t *testing.T) {
				sql := "/*é*/ SET CONSTRAINTS " + names + " " + mode.name
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.ConstraintsSetStmt)
				if n.Constraints != nil || n.Deferred != mode.deferred || (n.Names == nil) != (names == "ALL") {
					t.Fatalf("SET projection = %#v", n)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != sql[len("/*é*/ "):] {
					t.Fatalf("SET span = %q/%v", raw, err)
				}
				seen, wantSeen := 0, 1
				if names != "ALL" {
					wantSeen += 2 + strings.Count(names, ",")
				}
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { seen++; return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != wantSeen {
					t.Fatalf("SET Visitor = %d/%v", seen, ok)
				}
				want := "SET CONSTRAINTS " + strings.ReplaceAll(names, "other", `"other"`) + " " + mode.name
				if got := restoreString(t, n); got != want {
					t.Fatalf("SET Restore = %q, want %q", got, want)
				}
				if _, err := p.ParseOneStmt("SET CONSTRAINTS ALL IMMEDIATE"); err != nil {
					t.Fatal(err)
				}
				if n.Deferred != mode.deferred || n.Constraints != nil || restoreString(t, n) != want {
					t.Fatal("parser reuse changed SET")
				}
			})
		}
	}
	for _, sql := range []string{"ALTER DOMAIN d ADD CHECK ()", "ALTER DOMAIN d ADD CONSTRAINT c", "CREATE TABLE t(a integer, CONSTRAINT c)", "SET CONSTRAINTS ALL"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid constraint accepted")
			}
			if _, err := p.ParseOneStmt("ALTER DOMAIN d ADD NOT NULL"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterColumnDefinitionConstructionAlignment(t *testing.T) {
	for _, form := range []struct {
		name, sql string
		missing   bool
	}{
		{name: "short", sql: "ADD "},
		{name: "column", sql: "ADD COLUMN "},
		{name: "missing short", sql: "ADD IF NOT EXISTS ", missing: true},
		{name: "missing column", sql: "ADD COLUMN IF NOT EXISTS ", missing: true},
	} {
		t.Run("add "+form.name, func(t *testing.T) {
			body := form.sql + `"é" integer DEFAULT 7`
			sql := "/*é*/ ALTER TABLE t " + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			s := n.Specs[0]
			if s.Tp != ast.AlterTableAddColumns || s.MissingOk != form.missing || len(s.NewColumns) != 1 || s.OldColumnName != nil || s.Def != nil {
				t.Fatalf("ADD spec = %#v", s)
			}
			col := s.NewColumns[0]
			if col.Type == nil || len(col.Name.Parts) != 1 || col.Name.Parts[0].Name != "é" || len(col.Options) != 1 || col.Options[0].Tp != ast.ColumnOptionDefaultValue {
				t.Fatalf("ADD column = %#v", col)
			}
			if raw, err := s.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ADD span = %q/%v", raw, err)
			}
			if raw, err := col.Span().Slice(sql); err != nil || raw != `"é" integer DEFAULT 7` {
				t.Fatalf("ADD child span = %q/%v", raw, err)
			}
			_ = restoreString(t, n)
		})
	}
	for _, form := range []struct {
		name, sql string
		missing   bool
	}{
		{name: "short", sql: `DROP "é"`},
		{name: "column", sql: `DROP COLUMN "é"`},
		{name: "missing short", sql: `DROP IF EXISTS "é"`, missing: true},
		{name: "missing column", sql: `DROP COLUMN IF EXISTS "é"`, missing: true},
	} {
		for _, behavior := range []struct {
			name, sql string
			value     ast.DropBehavior
		}{
			{name: "default", value: ast.DROP_RESTRICT},
			{name: "restrict", sql: " RESTRICT", value: ast.DROP_RESTRICT},
			{name: "cascade", sql: " CASCADE", value: ast.DROP_CASCADE},
		} {
			t.Run("drop "+form.name+" "+behavior.name, func(t *testing.T) {
				body := form.sql + behavior.sql
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableDropColumn || s.MissingOk != form.missing || s.Behavior != behavior.value || s.NewColumns != nil || s.OldColumnName.Name != "é" || s.OldColumnName.Span() != loc.InvalidSpan() {
					t.Fatalf("DROP spec = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("DROP span = %q/%v", raw, err)
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, column := range []string{"", "COLUMN "} {
		for _, tc := range []struct {
			name, sql string
			tp        ast.AlterTableType
			expr      bool
		}{
			{name: "set default", sql: "SET DEFAULT 1+2", tp: ast.AlterTableModifyColumn, expr: true},
			{name: "drop default", sql: "DROP DEFAULT", tp: ast.AlterTableDropDefault},
			{name: "set not null", sql: "SET NOT NULL", tp: ast.AlterTableSetNotNull},
			{name: "drop not null", sql: "DROP NOT NULL", tp: ast.AlterTableDropNotNull},
		} {
			t.Run("alter "+column+tc.name, func(t *testing.T) {
				body := `ALTER ` + column + `"é" ` + tc.sql
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != tc.tp || s.OldColumnName.Name != "é" || s.OldColumnName.Span() != loc.InvalidSpan() || (s.Def != nil) != tc.expr || s.NewColumns != nil {
					t.Fatalf("default/null spec = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("default/null span = %q/%v", raw, err)
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, column := range []string{"", "COLUMN "} {
		for _, spelling := range []string{"TYPE ", "SET DATA TYPE "} {
			for _, collate := range []bool{false, true} {
				for _, using := range []bool{false, true} {
					name := "type " + column + spelling
					if collate {
						name += "collate "
					}
					if using {
						name += "using"
					}
					t.Run(name, func(t *testing.T) {
						body := `ALTER ` + column + `"é" ` + spelling + "text"
						if collate {
							body += ` COLLATE "Σ"."C"`
						}
						if using {
							body += ` USING "é"::text`
						}
						sql := "/*é*/ ALTER TABLE t " + body
						p := pgparser.New()
						stmt, err := p.ParseOneStmt(sql)
						if err != nil {
							t.Fatal(err)
						}
						n := stmt.(*ast.AlterTableStmt)
						s := n.Specs[0]
						if s.Tp != ast.AlterTableAlterColumnType || s.OldColumnName.Name != "é" || len(s.NewColumns) != 1 || (s.Def != nil) != using {
							t.Fatalf("type spec = %#v", s)
						}
						col := s.NewColumns[0]
						if col.Type == nil || col.Name.Parts != nil || col.Name.Span != (loc.Span{}) || col.Span() != loc.InvalidSpan() || (col.Options != nil) != collate {
							t.Fatalf("nameless type column = %#v", col)
						}
						if collate {
							opt := col.Options[0]
							if len(col.Options) != 1 || opt.Tp != ast.ColumnOptionCollate || opt.StrValue != "Σ.C" || opt.Span() != loc.InvalidSpan() || opt.Options != nil || opt.Expr != nil {
								t.Fatalf("synthetic collation = %#v", opt)
							}
						}
						if raw, err := s.Span().Slice(sql); err != nil || raw != body {
							t.Fatalf("type spec span = %q/%v", raw, err)
						}
						if using {
							if raw, err := s.Def.Span().Slice(sql); err != nil || raw != `"é"::text` {
								t.Fatalf("USING span = %q/%v", raw, err)
							}
						}
						children := []ast.Node{s, s.OldColumnName, col, col.Type}
						if using {
							children = append(children, s.Def)
						}
						if collate {
							children = append(children, col.Options[0])
						}
						seen := make([]int, len(children))
						if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
							for i, child := range children {
								if node == child {
									seen[i]++
								}
							}
							return node, false
						}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
							t.Fatal("type Visitor aborted")
						}
						for i, count := range seen {
							if count != 1 {
								t.Fatalf("type child %d visits=%d", i, count)
							}
						}
						before := restoreString(t, n)
						if _, err := p.ParseOneStmt("ALTER TABLE later ALTER COLUMN z TYPE integer"); err != nil {
							t.Fatal(err)
						}
						if s.NewColumns[0] != col || restoreString(t, n) != before {
							t.Fatal("type parser reuse changed retained AST")
						}
					})
				}
			}
		}
	}
	for _, sql := range []string{
		`ALTER TYPE typ ALTER ATTRIBUTE "é" TYPE text COLLATE "Σ"."C"`,
		`ALTER TYPE typ ALTER ATTRIBUTE "é" SET DATA TYPE text COLLATE "Σ"."C"`,
		`ALTER TYPE typ ADD ATTRIBUTE "é" text COLLATE "Σ"."C"`,
		`CREATE TYPE typ AS ("é" text COLLATE "Σ"."C")`,
	} {
		t.Run("shared collation "+sql, func(t *testing.T) {
			n := mustParseOne(t, sql)
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if opt, ok := node.(*ast.ColumnOption); ok && opt.Tp == ast.ColumnOptionCollate {
					seen++
					if opt.StrValue != "Σ.C" || opt.Span() != loc.InvalidSpan() {
						t.Fatalf("typed collation = %#v", opt)
					}
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("typed collation Visitor=%d/%v", seen, ok)
			}
			if restored := restoreString(t, n); !strings.Contains(restored, `COLLATE "Σ"."C"`) {
				t.Fatalf("lost collation qualifier in %s", restored)
			}
		})
	}
	t.Run("multiple commands and writeback", func(t *testing.T) {
		p := pgparser.New()
		node, err := p.ParseOneStmt(`ALTER TABLE t ADD a integer, ALTER a SET DEFAULT 1, ALTER COLUMN a TYPE text USING a::text, DROP COLUMN IF EXISTS z CASCADE`)
		if err != nil {
			t.Fatal(err)
		}
		n := node.(*ast.AlterTableStmt)
		if len(n.Specs) != 4 || n.Specs[0].Tp != ast.AlterTableAddColumns || n.Specs[1].Tp != ast.AlterTableModifyColumn || n.Specs[2].Tp != ast.AlterTableAlterColumnType || n.Specs[3].Tp != ast.AlterTableDropColumn {
			t.Fatalf("command order = %#v", n.Specs)
		}
		old := n.Specs[0].NewColumns[0]
		replacement := mustParseOne(t, "CREATE TABLE other(b text)").(*ast.CreateTableStmt).Columns[0].(*ast.ColumnDef)
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0].NewColumns[0] != replacement {
			t.Fatal("column Visitor writeback lost")
		}
		before := restoreString(t, n)
		if _, err := p.ParseOneStmt("ALTER TABLE later DROP a"); err != nil {
			t.Fatal(err)
		}
		if restoreString(t, n) != before {
			t.Fatal("multiple commands changed after reuse")
		}
	})
	for _, sql := range []string{"ALTER TABLE t ADD COLUMN", "ALTER TABLE t DROP COLUMN", "ALTER TABLE t ALTER COLUMN a TYPE", "ALTER TABLE t ALTER a SET DATA TYPE text COLLATE", "ALTER TABLE t ALTER a TYPE text USING"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid ALTER column accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t ADD a integer"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterColumnStorageConstructionAlignment(t *testing.T) {
	for _, column := range []string{"", "COLUMN "} {
		for _, target := range []struct {
			name, sql string
			numeric   bool
		}{{name: "named", sql: `"é"`}, {name: "numeric", sql: "3", numeric: true}} {
			for _, value := range []struct {
				sql    string
				number int64
			}{{sql: "-1", number: -1}, {sql: "0"}, {sql: "+7", number: 7}, {sql: "10000", number: 10000}, {sql: "2147483648", number: 2147483648}} {
				t.Run("statistics "+column+target.name+" "+value.sql, func(t *testing.T) {
					body := "ALTER " + column + target.sql + " SET STATISTICS " + value.sql
					sql := "/*é*/ ALTER TABLE t " + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.AlterTableStmt)
					s := n.Specs[0]
					if s.Tp != ast.AlterTableSetStatistics || s.Num != value.number || (s.OldColumnName == nil) != target.numeric || (s.Def != nil) != target.numeric || s.NewColumns != nil || s.RelOptions != nil {
						t.Fatalf("statistics = %#v", s)
					}
					if target.numeric {
						if v, ok := s.Def.(ast.ValueExpr); !ok || v.GetValue() != int64(3) || v.Span() != loc.InvalidSpan() {
							t.Fatalf("numeric target = %#v", s.Def)
						}
					} else if s.OldColumnName.Name != "é" || s.OldColumnName.Span() != loc.InvalidSpan() {
						t.Fatalf("named target = %#v", s.OldColumnName)
					}
					if raw, err := s.Span().Slice(sql); err != nil || raw != body {
						t.Fatalf("statistics span = %q/%v", raw, err)
					}
					before := restoreString(t, n)
					if _, err := p.ParseOneStmt("ALTER TABLE later ALTER z SET STATISTICS 1"); err != nil {
						t.Fatal(err)
					}
					if s.Num != value.number || restoreString(t, n) != before {
						t.Fatal("statistics changed after reuse")
					}
				})
			}
		}
		for _, tc := range []struct{ sql, want string }{{sql: "extended", want: "extended"}, {sql: "external", want: "external"}, {sql: "unusual", want: "unusual"}, {sql: "DEFAULT", want: "default"}} {
			t.Run("storage "+column+tc.sql, func(t *testing.T) {
				body := "ALTER " + column + `"é" SET STORAGE ` + tc.sql
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableSetStorage || s.Storage != tc.want || s.OldColumnName.Name != "é" || s.OldColumnName.Span() != loc.InvalidSpan() || s.Def != nil || s.RelOptions != nil {
					t.Fatalf("storage = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("storage span = %q/%v", raw, err)
				}
				_ = restoreString(t, n)
			})
		}
		for _, tc := range []struct{ sql, want string }{{sql: "pglz", want: "pglz"}, {sql: "mystery", want: "mystery"}, {sql: "DEFAULT", want: "default"}} {
			t.Run("compression "+column+tc.sql, func(t *testing.T) {
				body := "ALTER " + column + `"é" SET COMPRESSION ` + tc.sql
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableGeneric || s.Subtype != ast.AT_SetCompression || s.Def.(*ast.String).Str != tc.want || s.Def.Span() != loc.InvalidSpan() || s.OldColumnName.Name != "é" || s.Storage != "" {
					t.Fatalf("compression = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("compression span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == s.Def {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("compression Visitor = %d/%v", seen, ok)
				}
				_ = restoreString(t, n)
			})
		}
		t.Run("foreign options "+column, func(t *testing.T) {
			body := "ALTER " + column + `"é" OPTIONS (ADD alpha 'one', SET alpha 'two', DROP beta, bare)`
			sql := "/*é*/ ALTER TABLE t " + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			s := n.Specs[0]
			list := s.Def.(*ast.List)
			if s.Tp != ast.AlterTableAlterColumn || s.OldColumnName.Name != "é" || s.RelOptions != nil || len(list.Items) != 4 {
				t.Fatalf("foreign options = %#v", s)
			}
			for i, tc := range []struct {
				name   string
				action int
				value  string
			}{{name: "alpha", action: int(ast.DEFELEM_ADD), value: "one"}, {name: "alpha", action: int(ast.DEFELEM_SET), value: "two"}, {name: "beta", action: int(ast.DEFELEM_DROP)}, {name: "bare", action: int(ast.DEFELEM_UNSPEC)}} {
				item := list.Items[i].(*ast.DefElem)
				if item.Defname != tc.name || item.Defaction != tc.action || item.Location != -1 || (item.Arg != nil) != (i < 2) {
					t.Fatalf("foreign item %d = %#v", i, item)
				}
				if i < 2 && item.Arg.(*ast.String).Str != tc.value {
					t.Fatalf("foreign argument = %#v", item.Arg)
				}
			}
			if list.Items[0] == list.Items[1] {
				t.Fatal("duplicate foreign options share node")
			}
			_ = restoreString(t, n)
		})
	}
	for _, mode := range []struct {
		name, sql string
		tp        ast.AlterTableType
		valued    bool
	}{
		{name: "set", sql: "SET (n_distinct=1, n_distinct=2, bare)", tp: ast.AlterTableSetRelOptions, valued: true},
		{name: "reset", sql: "RESET (n_distinct, n_distinct, bare)", tp: ast.AlterTableResetRelOptions},
	} {
		t.Run("reloptions "+mode.name, func(t *testing.T) {
			body := `ALTER COLUMN "é" ` + mode.sql
			sql := "/*é*/ ALTER TABLE t " + body
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			s := n.Specs[0]
			list := s.RelOptions
			if s.Tp != mode.tp || list == nil || len(list.Items) != 3 || s.Def != nil || s.OldColumnName.Name != "é" {
				t.Fatalf("reloptions = %#v", s)
			}
			for i, name := range []string{"n_distinct", "n_distinct", "bare"} {
				item := list.Items[i].(*ast.DefElem)
				if item.Defname != name || item.Location != -1 || (item.Arg != nil) != (mode.valued && i < 2) {
					t.Fatalf("reloption = %#v", item)
				}
				if raw, err := item.Span().Slice(sql); err != nil || !strings.HasPrefix(raw, name) {
					t.Fatalf("reloption span = %q/%v", raw, err)
				}
			}
			if list.Items[0] == list.Items[1] {
				t.Fatal("duplicate reloptions share node")
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == list {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("reloption Visitor = %d/%v", seen, ok)
			}
			before := restoreString(t, n)
			if _, err := p.ParseOneStmt("ALTER TABLE later ALTER COLUMN z RESET (bare)"); err != nil {
				t.Fatal(err)
			}
			if s.RelOptions != list || restoreString(t, n) != before {
				t.Fatal("reuse changed reloptions")
			}
		})
	}
	t.Run("mixed ownership and writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ALTER a SET STORAGE extended, ALTER COLUMN 2 SET STATISTICS -1, ALTER COLUMN a SET (bare)").(*ast.AlterTableStmt)
		if len(n.Specs) != 3 || n.Specs[0].Tp != ast.AlterTableSetStorage || n.Specs[1].Tp != ast.AlterTableSetStatistics || n.Specs[2].Tp != ast.AlterTableSetRelOptions {
			t.Fatalf("mixed specs = %#v", n.Specs)
		}
		old := n.Specs[2].RelOptions
		replacement := mustParseOne(t, "ALTER TABLE t ALTER COLUMN a RESET (other)").(*ast.AlterTableStmt).Specs[0].RelOptions
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[2].RelOptions != replacement {
			t.Fatal("reloptions Visitor writeback lost")
		}
		_ = restoreString(t, n)
	})
	for _, sql := range []string{"ALTER TABLE t ALTER a SET STORAGE", "ALTER TABLE t ALTER 3 SET STATISTICS", "ALTER TABLE t ALTER a SET COMPRESSION", "ALTER TABLE t ALTER a OPTIONS ()", "ALTER TABLE t ALTER COLUMN a SET ()"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid column option accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t ALTER a SET STORAGE extended"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestColumnGenerationIdentityConstructionAlignment(t *testing.T) {
	for _, column := range []string{"", "COLUMN "} {
		for _, expr := range []string{"a+1", "42", `"é"::text`} {
			t.Run("expression "+column+expr, func(t *testing.T) {
				body := "ALTER " + column + `"é" SET EXPRESSION AS (` + expr + ")"
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableGeneric || s.Subtype != ast.AT_SetExpression || s.OldColumnName.Name != "é" || s.OldColumnName.Span() != loc.InvalidSpan() || s.Def == nil || s.NewColumns != nil {
					t.Fatalf("generated expression = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("expression spec span = %q/%v", raw, err)
				}
				if raw, err := s.Def.Span().Slice(sql); err != nil || raw != expr {
					t.Fatalf("expression child span = %q/%v", raw, err)
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, kind := range []string{"EXPRESSION", "IDENTITY"} {
		for _, missing := range []bool{false, true} {
			name := "drop " + kind
			if missing {
				name += " missing"
			}
			t.Run(name, func(t *testing.T) {
				body := `ALTER COLUMN "é" DROP ` + kind
				if missing {
					body += " IF EXISTS"
				}
				n := mustParseOne(t, "ALTER TABLE t "+body).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableGeneric || s.MissingOk != missing || s.Def != nil || s.OldColumnName.Name != "é" {
					t.Fatalf("drop generated = %#v", s)
				}
				if got := restoreString(t, n); got != `ALTER TABLE "t" `+body {
					t.Fatalf("drop generated Restore = %q", got)
				}
			})
		}
	}
	for _, mode := range []struct {
		sql       string
		generated byte
	}{{sql: "ALWAYS", generated: 'a'}, {sql: "BY DEFAULT", generated: 'd'}} {
		for _, options := range []string{"", " ()", " (START WITH 7 INCREMENT BY 2 CACHE 3)"} {
			t.Run("long add "+mode.sql+options, func(t *testing.T) {
				body := `ALTER COLUMN "é" ADD GENERATED ` + mode.sql + " AS IDENTITY" + options
				sql := "/*é*/ ALTER TABLE t " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.AlterTableStmt)
				s := n.Specs[0]
				c := s.Def.(*ast.Constraint)
				if s.Tp != ast.AlterTableGeneric || s.Subtype != ast.AT_AddIdentity || c.GeneratedWhen != mode.generated || s.NewColumns != nil || s.OldColumnName.Name != "é" || s.MissingOk {
					t.Fatalf("long identity projection = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("long identity span = %q/%v", raw, err)
				}
				before := restoreString(t, n)
				if _, err := p.ParseOneStmt("ALTER TABLE later ALTER COLUMN z ADD GENERATED ALWAYS AS IDENTITY"); err != nil {
					t.Fatal(err)
				}
				if s.Def != c || restoreString(t, n) != before {
					t.Fatal("reuse changed identity definition")
				}
			})
		}
		for _, options := range []string{"", " (START WITH 7 INCREMENT BY 2 CACHE 3)"} {
			t.Run("short add "+mode.sql+options, func(t *testing.T) {
				body := `ALTER "é" ADD GENERATED ` + mode.sql + " AS IDENTITY" + options
				n := mustParseOne(t, "ALTER TABLE t "+body).(*ast.AlterTableStmt)
				s := n.Specs[0]
				c := s.Def.(*ast.Constraint)
				if s.Tp != ast.AlterTableGeneric || c.Tp != ast.ConstraintNoConstraint || c.GeneratedWhen != mode.generated || c.Span() != loc.InvalidSpan() || c.Expr != nil || c.Keys != nil || c.Options != nil || c.InitiallyValid || s.OldColumnName.Name != "é" {
					t.Fatalf("legacy short identity projection = %#v/%#v", s, c)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == c {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("short identity Visitor = %d/%v", seen, ok)
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, tc := range []struct {
		name, sql, defname, span, kind, text string
		number                               int64
		count                                int
	}{
		{name: "restart bare", sql: "RESTART", defname: "restart", span: "RESTART", kind: "nil", count: 1},
		{name: "restart zero", sql: "RESTART WITH 0", defname: "restart", span: "RESTART WITH 0", kind: "integer", count: 1},
		{name: "restart negative", sql: "RESTART -2", defname: "restart", span: "RESTART -2", kind: "integer", number: -2, count: 1},
		{name: "restart plus", sql: "RESTART +7", defname: "restart", span: "RESTART +7", kind: "integer", number: 7, count: 1},
		{name: "restart float", sql: "RESTART WITH 7.5", defname: "restart", span: "RESTART WITH 7.5", kind: "float", text: "7.5", count: 1},
		{name: "restart negative float", sql: "RESTART -7.5", defname: "restart", span: "RESTART -7.5", kind: "float", text: "-7.5", count: 1},
		{name: "generated always", sql: "SET GENERATED ALWAYS", defname: "generated", span: "SET GENERATED ALWAYS", kind: "value", number: int64('a'), count: 1},
		{name: "generated default", sql: "SET GENERATED BY DEFAULT", defname: "generated", span: "SET GENERATED BY DEFAULT", kind: "value", number: int64('d'), count: 1},
		{name: "set cache", sql: "SET CACHE 3", defname: "cache", span: "CACHE 3", kind: "integer", number: 3, count: 1},
		{name: "set increment", sql: "SET INCREMENT BY 2", defname: "increment", span: "INCREMENT BY 2", kind: "integer", number: 2, count: 1},
		{name: "set cycle", sql: "SET NO CYCLE", defname: "cycle", span: "NO CYCLE", kind: "boolean", count: 1},
		{name: "duplicate restart", sql: "RESTART RESTART WITH 2 SET GENERATED ALWAYS", defname: "restart", span: "RESTART", kind: "nil", count: 3},
	} {
		t.Run("options "+tc.name, func(t *testing.T) {
			body := `ALTER COLUMN "é" ` + tc.sql
			sql := "/*é*/ ALTER TABLE t " + body
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			s := n.Specs[0]
			list := s.Def.(*ast.List)
			if s.Tp != ast.AlterTableGeneric || s.Subtype != ast.AT_SetIdentity || len(list.Items) != tc.count || s.OldColumnName.Name != "é" {
				t.Fatalf("identity options = %#v", s)
			}
			d := list.Items[0].(*ast.DefElem)
			if d.Defname != tc.defname || d.Location != -1 || d.Defaction != 0 {
				t.Fatalf("identity option = %#v", d)
			}
			if raw, err := d.Span().Slice(sql); err != nil || raw != tc.span {
				t.Fatalf("identity option span = %q/%v", raw, err)
			}
			switch tc.kind {
			case "nil":
				if d.Arg != nil {
					t.Fatalf("bare restart argument = %#v", d.Arg)
				}
			case "integer":
				if d.Arg.(*ast.Integer).Ival != tc.number || !d.Arg.Span().Valid() {
					t.Fatalf("numeric restart = %#v", d.Arg)
				}
			case "float":
				if d.Arg.(*ast.Float).Fval != tc.text || !d.Arg.Span().Valid() {
					t.Fatalf("float restart = %#v", d.Arg)
				}
			case "value":
				if d.Arg.(ast.ValueExpr).GetValue() != tc.number || d.Arg.Span() != loc.InvalidSpan() {
					t.Fatalf("generated mode = %#v", d.Arg)
				}
			case "boolean":
				if d.Arg.(*ast.Boolean).Boolval || d.Arg.Span() != loc.InvalidSpan() {
					t.Fatalf("cycle argument = %#v", d.Arg)
				}
			}
			if tc.count > 1 && (list.Items[0] == list.Items[1] || list.Items[1].(*ast.DefElem).Arg.(*ast.Integer).Ival != 2 || list.Items[2].(*ast.DefElem).Defname != "generated") {
				t.Fatalf("identity option order/ownership = %#v", list)
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == list || node == d {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
				t.Fatalf("option Visitor = %d/%v", seen, ok)
			}
			_ = restoreString(t, n)
			if _, err := p.ParseOneStmt("ALTER TABLE later ALTER COLUMN z RESTART"); err != nil {
				t.Fatal(err)
			}
			if s.Def != list || list.Items[0] != d || d.Defname != tc.defname {
				t.Fatal("reuse changed identity options")
			}
		})
	}
	t.Run("multi-command writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ALTER COLUMN a RESTART WITH 7, ALTER a SET EXPRESSION AS (a+1), ALTER COLUMN a DROP IDENTITY IF EXISTS").(*ast.AlterTableStmt)
		if len(n.Specs) != 3 || !n.Specs[2].MissingOk {
			t.Fatalf("identity command order = %#v", n.Specs)
		}
		old := n.Specs[0].Def
		replacement := mustParseOne(t, "ALTER TABLE t ALTER COLUMN b SET GENERATED ALWAYS").(*ast.AlterTableStmt).Specs[0].Def
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0].Def != replacement {
			t.Fatal("identity list Visitor writeback lost")
		}
	})
	for _, sql := range []string{"ALTER TABLE t ALTER a SET EXPRESSION AS ()", "ALTER TABLE t ALTER COLUMN a DROP EXPRESSION IF", "ALTER TABLE t ALTER COLUMN a ADD GENERATED ALWAYS AS", "ALTER TABLE t ALTER a ADD GENERATED BY DEFAULT AS IDENTITY (CACHE)", "ALTER TABLE t ALTER COLUMN a RESTART WITH", "ALTER TABLE t ALTER COLUMN a SET GENERATED", "ALTER TABLE t ALTER COLUMN a DROP IDENTITY IF"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid identity command accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t ALTER COLUMN a RESTART"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterConstraintConstructionAlignment(t *testing.T) {
	for _, tc := range []struct {
		name, sql, inner string
		tp               ast.ConstraintType
		named            bool
	}{
		{name: "check", sql: "CHECK (a > 0)", inner: "CHECK (a > 0)", tp: ast.ConstraintCheck},
		{name: "named check", sql: `CONSTRAINT "ç" CHECK (a > 0) NOT VALID NO INHERIT`, inner: "CHECK (a > 0) NOT VALID NO INHERIT", tp: ast.ConstraintCheck, named: true},
		{name: "primary", sql: "PRIMARY KEY (a)", inner: "PRIMARY KEY (a)", tp: ast.ConstraintPrimaryKey},
		{name: "unique", sql: "UNIQUE (a)", inner: "UNIQUE (a)", tp: ast.ConstraintUniq},
		{name: "named unique", sql: `CONSTRAINT "ç" UNIQUE (a) DEFERRABLE INITIALLY DEFERRED`, inner: "UNIQUE (a) DEFERRABLE INITIALLY DEFERRED", tp: ast.ConstraintUniq, named: true},
		{name: "foreign", sql: "FOREIGN KEY (a) REFERENCES parent(id)", inner: "FOREIGN KEY (a) REFERENCES parent(id)", tp: ast.ConstraintForeignKey},
	} {
		t.Run("add "+tc.name, func(t *testing.T) {
			body := "ADD " + tc.sql
			sql := "/*é*/ ALTER TABLE t " + body
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			s := n.Specs[0]
			c := s.Constraint
			if s.Tp != ast.AlterTableAddConstraint || c == nil || c.Tp != tc.tp || s.Def != nil || s.NewColumns != nil || s.OldColumnName != nil || s.Name != "" {
				t.Fatalf("ADD constraint = %#v", s)
			}
			if raw, err := s.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ADD spec span = %q/%v", raw, err)
			}
			if raw, err := c.Span().Slice(sql); err != nil || raw != tc.inner {
				t.Fatalf("ADD child span = %q/%v", raw, err)
			}
			if c.Name.Present() != tc.named {
				t.Fatalf("ADD constraint name = %#v", c.Name)
			}
			if tc.named && (c.Name.Name != "ç" || c.Name.Raw != `"ç"` || c.Name.Quote != lex.QuoteDouble) {
				t.Fatalf("ADD name metadata = %#v", c.Name)
			}
			if tc.name == "named check" && (!c.SkipValidation || c.InitiallyValid || !c.NoInherit) {
				t.Fatalf("ADD check attributes = %#v", c)
			}
			if tc.name == "named unique" && (!c.Deferrable || !c.InitDeferred) {
				t.Fatalf("ADD unique attributes = %#v", c)
			}
			if (c.Expr != nil) != (tc.tp == ast.ConstraintCheck) || (c.Refer != nil) != (tc.tp == ast.ConstraintForeignKey) {
				t.Fatalf("ADD child projection = %#v", c)
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == c {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("ADD Visitor = %d/%v", seen, ok)
			}
			before := restoreString(t, n)
			if _, err := p.ParseOneStmt("ALTER TABLE later ADD CHECK (b > 0)"); err != nil {
				t.Fatal(err)
			}
			if s.Constraint != c || restoreString(t, n) != before {
				t.Fatal("reuse changed ADD constraint")
			}
		})
	}
	for _, missing := range []bool{false, true} {
		for _, behavior := range []struct {
			name, sql string
			value     ast.DropBehavior
		}{{name: "default", value: ast.DROP_RESTRICT}, {name: "restrict", sql: " RESTRICT", value: ast.DROP_RESTRICT}, {name: "cascade", sql: " CASCADE", value: ast.DROP_CASCADE}} {
			name := "drop " + behavior.name
			if missing {
				name += " missing"
			}
			t.Run(name, func(t *testing.T) {
				body := "DROP CONSTRAINT "
				if missing {
					body += "IF EXISTS "
				}
				body += `"ç"` + behavior.sql
				sql := "/*é*/ ALTER TABLE t " + body
				n := mustParseOne(t, sql).(*ast.AlterTableStmt)
				s := n.Specs[0]
				if s.Tp != ast.AlterTableGeneric || s.Subtype != ast.AT_DropConstraint || s.Name != "ç" || s.Behavior != behavior.value || s.MissingOk != missing || s.Constraint != nil || s.Def != nil || s.OldColumnName != nil || s.NewColumnName != nil {
					t.Fatalf("DROP constraint = %#v", s)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("DROP span = %q/%v", raw, err)
				}
				if got := restoreString(t, n); got != `ALTER TABLE "t" `+strings.TrimSuffix(body, " RESTRICT") {
					t.Fatalf("DROP constraint Restore = %q", got)
				}
			})
		}
	}
	for _, tc := range []struct{ name, sql, want string }{
		{name: "empty", want: "NOT DEFERRABLE initially immediate"},
		{name: "deferrable", sql: " DEFERRABLE", want: "DEFERRABLE initially immediate"},
		{name: "not deferrable", sql: " NOT DEFERRABLE", want: "NOT DEFERRABLE initially immediate"},
		{name: "deferred", sql: " INITIALLY DEFERRED", want: "DEFERRABLE initially deferred"},
		{name: "immediate", sql: " INITIALLY IMMEDIATE", want: "NOT DEFERRABLE initially immediate"},
		{name: "both", sql: " DEFERRABLE INITIALLY DEFERRED", want: "DEFERRABLE initially deferred"},
		{name: "reverse duplicates", sql: " INITIALLY DEFERRED DEFERRABLE", want: "DEFERRABLE initially deferred"},
	} {
		t.Run("alter "+tc.name, func(t *testing.T) {
			body := `ALTER CONSTRAINT "ç"` + tc.sql
			sql := "/*é*/ ALTER TABLE t " + body
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			s := n.Specs[0]
			if s.Tp != ast.AlterTableAlterConstraint || s.Name != "ç" || s.ConstraintOptions != tc.want || s.Constraint != nil || s.Def != nil || s.MissingOk {
				t.Fatalf("ALTER constraint = %#v", s)
			}
			if raw, err := s.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ALTER constraint span = %q/%v", raw, err)
			}
			if got := restoreString(t, n); got != `ALTER TABLE "t" ALTER CONSTRAINT "ç" `+tc.want {
				t.Fatalf("ALTER Restore = %q", got)
			}
			if _, err := p.ParseOneStmt("ALTER TABLE later ALTER CONSTRAINT other"); err != nil {
				t.Fatal(err)
			}
			if s.ConstraintOptions != tc.want {
				t.Fatal("reuse changed ALTER constraint options")
			}
		})
	}
	for _, tc := range []struct{ sql, want string }{{sql: "plain", want: "plain"}, {sql: `"ç"`, want: "ç"}, {sql: `"A""B"`, want: `A"B`}} {
		t.Run("validate "+tc.sql, func(t *testing.T) {
			body := "VALIDATE CONSTRAINT " + tc.sql
			sql := "/*é*/ ALTER TABLE t " + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			s := n.Specs[0]
			if s.Tp != ast.AlterTableValidateConstraint || s.Name != tc.want || s.Constraint != nil || s.Def != nil || s.ConstraintOptions != "" {
				t.Fatalf("VALIDATE = %#v", s)
			}
			if raw, err := s.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("VALIDATE span = %q/%v", raw, err)
			}
			_ = restoreString(t, n)
		})
	}
	for _, missing := range []bool{false, true} {
		for _, table := range []struct{ name, sql string }{{name: "plain", sql: `"Σ"."T"`}, {name: "star", sql: `"Σ"."T" *`}, {name: "only", sql: `ONLY "Σ"."T"`}, {name: "parenthesized only", sql: `ONLY ("Σ"."T")`}} {
			name := "rename " + table.name
			if missing {
				name += " missing"
			}
			t.Run(name, func(t *testing.T) {
				body := "ALTER TABLE "
				if missing {
					body += "IF EXISTS "
				}
				body += table.sql + ` RENAME CONSTRAINT "ç" TO "ñ"`
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.AlterTableStmt)
				if len(n.Specs) != 1 || n.MissingOk != missing || n.Only != strings.HasPrefix(table.sql, "ONLY ") || n.Objtype != "" || n.Table.Relpersistence != 0 {
					t.Fatalf("RENAME root = %#v", n)
				}
				s := n.Specs[0]
				if s.Tp != ast.AlterTableRenameConstraint || s.Name != "ç" || s.NewColumnName.Name != "ñ" || s.NewColumnName.Span() != loc.InvalidSpan() || s.Span() != loc.InvalidSpan() || s.MissingOk || s.OldColumnName != nil || s.Constraint != nil || s.Def != nil {
					t.Fatalf("RENAME spec = %#v", s)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("RENAME root span = %q/%v", raw, err)
				}
				parts := n.Table.Name.Parts
				if len(parts) != 2 || parts[0].Name != "Σ" || parts[1].Name != "T" {
					t.Fatalf("RENAME relation = %#v", parts)
				}
				for _, part := range parts {
					if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
						t.Fatalf("RENAME table metadata = %#v/%q/%v", part, raw, err)
					}
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == s || node == n.Table || node == s.NewColumnName {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 3 {
					t.Fatalf("RENAME Visitor = %d/%v", seen, ok)
				}
				want := `ALTER TABLE `
				if missing {
					want += "IF EXISTS "
				}
				if strings.HasPrefix(table.sql, "ONLY ") {
					want += "ONLY "
				}
				want += `"Σ"."T" RENAME CONSTRAINT "ç" TO "ñ"`
				if got := restoreString(t, n); got != want {
					t.Fatalf("RENAME Restore = %q", got)
				}
				if _, err := p.ParseOneStmt("ALTER TABLE later RENAME CONSTRAINT a TO b"); err != nil {
					t.Fatal(err)
				}
				if n.Specs[0] != s || restoreString(t, n) != want {
					t.Fatal("reuse changed RENAME")
				}
			})
		}
	}
	t.Run("command order and duplicate ownership", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ADD CHECK (a > 0), ADD CHECK (a > 0), VALIDATE CONSTRAINT c, ALTER CONSTRAINT c INITIALLY DEFERRED").(*ast.AlterTableStmt)
		if len(n.Specs) != 4 || n.Specs[0] == n.Specs[1] || n.Specs[0].Constraint == n.Specs[1].Constraint || n.Specs[2].Tp != ast.AlterTableValidateConstraint || n.Specs[3].ConstraintOptions != "DEFERRABLE initially deferred" {
			t.Fatalf("constraint order/ownership = %#v", n.Specs)
		}
		_ = restoreString(t, n)
	})
	t.Run("Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ADD CHECK (a > 0)").(*ast.AlterTableStmt)
		old := n.Specs[0].Constraint
		replacement := mustParseOne(t, "ALTER TABLE t ADD UNIQUE (b)").(*ast.AlterTableStmt).Specs[0].Constraint
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0].Constraint != replacement {
			t.Fatal("constraint Visitor writeback lost")
		}
		rename := mustParseOne(t, "ALTER TABLE t RENAME CONSTRAINT c TO d").(*ast.AlterTableStmt)
		oldName := rename.Specs[0].NewColumnName
		newName := &ast.ColumnName{Name: "replacement"}
		if _, ok := rename.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldName {
				return newName, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || rename.Specs[0].NewColumnName != newName {
			t.Fatal("rename Visitor writeback lost")
		}
		if got := restoreString(t, rename); got != `ALTER TABLE "t" RENAME CONSTRAINT "c" TO "replacement"` {
			t.Fatalf("writeback Restore = %q", got)
		}
	})
	for _, sql := range []string{"ALTER TABLE t ADD CONSTRAINT", "ALTER TABLE t DROP CONSTRAINT", "ALTER TABLE t DROP CONSTRAINT IF EXISTS", "ALTER TABLE t VALIDATE CONSTRAINT", "ALTER TABLE t ALTER CONSTRAINT c INITIALLY", "ALTER TABLE IF EXISTS t RENAME CONSTRAINT c TO"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid ALTER constraint accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t VALIDATE CONSTRAINT c"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterInheritancePartitionConstructionAlignment(t *testing.T) {
	for _, form := range []struct {
		name, head, tail     string
		tp                   ast.AlterTableType
		concurrent, finalize bool
	}{
		{name: "inherit", head: "INHERIT ", tp: ast.AlterTableInherit},
		{name: "no inherit", head: "NO INHERIT ", tp: ast.AlterTableNoInherit},
		{name: "of", head: "OF ", tp: ast.AlterTableOf},
		{name: "detach", head: "DETACH PARTITION ", tp: ast.AlterTableDetachPartition},
		{name: "detach concurrent", head: "DETACH PARTITION ", tail: " CONCURRENTLY", tp: ast.AlterTableDetachPartition, concurrent: true},
		{name: "detach finalize", head: "DETACH PARTITION ", tail: " FINALIZE", tp: ast.AlterTableDetachPartition, finalize: true},
	} {
		for _, name := range []struct {
			label, sql string
			parts      []string
		}{
			{label: "single", sql: "parent", parts: []string{"parent"}},
			{label: "qualified", sql: `"Σ"."P"`, parts: []string{"Σ", "P"}},
			{label: "catalog", sql: `"Cat"."Σ"."P"`, parts: []string{"Cat", "Σ", "P"}},
		} {
			t.Run(form.name+" "+name.label, func(t *testing.T) {
				body := form.head + name.sql + form.tail
				sql := "/*é*/ ALTER TABLE t " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.AlterTableStmt)
				s := n.Specs[0]
				relation := s.NewTable
				if s.Tp != form.tp || relation == nil || relation == n.Table || s.Concurrent != form.concurrent || s.Finalize != form.finalize || s.PartitionBound != nil || s.Def != nil || s.OldColumnName != nil || s.MissingOk {
					t.Fatalf("relation spec = %#v", s)
				}
				if len(relation.Name.Parts) != len(name.parts) || relation.Relpersistence != 0 || relation.Span() != loc.InvalidSpan() {
					t.Fatalf("synthetic relation = %#v", relation)
				}
				for i, part := range relation.Name.Parts {
					if part.Name != name.parts[i] || part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("synthetic relation part = %#v", part)
					}
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("relation spec span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == relation {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("relation Visitor = %d/%v", seen, ok)
				}
				before := restoreString(t, n)
				if _, err := p.ParseOneStmt("ALTER TABLE later INHERIT other"); err != nil {
					t.Fatal(err)
				}
				if s.NewTable != relation || restoreString(t, n) != before {
					t.Fatal("reuse changed relation command")
				}
			})
		}
	}
	t.Run("not of", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t NOT OF").(*ast.AlterTableStmt)
		s := n.Specs[0]
		if s.Tp != ast.AlterTableNotOf || s.NewTable != nil || s.PartitionBound != nil || s.Def != nil || s.Concurrent || s.Finalize {
			t.Fatalf("NOT OF = %#v", s)
		}
		if got := restoreString(t, n); got != `ALTER TABLE "t" NOT OF` {
			t.Fatalf("NOT OF Restore = %q", got)
		}
	})
	for _, table := range []struct {
		name, sql string
		parts     int
	}{{name: "single", sql: "child", parts: 1}, {name: "qualified", sql: `"Σ"."P"`, parts: 2}, {name: "catalog", sql: `"Cat"."Σ"."P"`, parts: 3}} {
		for _, bound := range []struct{ name, sql, tag string }{
			{name: "list", sql: "FOR VALUES IN (1,2,1)", tag: "IN"},
			{name: "range", sql: "FOR VALUES FROM (1,2) TO (10,20)", tag: "FROM"},
			{name: "hash", sql: "FOR VALUES WITH (modulus 4, remainder 1)", tag: "WITH"},
			{name: "default", sql: "DEFAULT", tag: "default"},
		} {
			t.Run("attach "+table.name+" "+bound.name, func(t *testing.T) {
				body := "ATTACH PARTITION " + table.sql + " " + bound.sql
				sql := "/*é*/ ALTER TABLE t " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.AlterTableStmt)
				s := n.Specs[0]
				b := s.PartitionBound
				if s.Tp != ast.AlterTableAttachPartition || s.NewTable == nil || len(s.NewTable.Name.Parts) != table.parts || s.Concurrent || s.Finalize || b == nil || b.BoundType != bound.tag || b.Span() != loc.InvalidSpan() {
					t.Fatalf("ATTACH = %#v/%#v", s, b)
				}
				if s.NewTable.Span() != loc.InvalidSpan() || s.NewTable.Relpersistence != 0 {
					t.Fatalf("ATTACH synthetic table = %#v", s.NewTable)
				}
				for _, part := range s.NewTable.Name.Parts {
					if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("ATTACH relation metadata = %#v", part)
					}
				}
				switch bound.tag {
				case "IN":
					if len(b.In) != 3 || b.From != nil || b.To != nil || b.Options != nil || b.In[0] == b.In[2] {
						t.Fatalf("ATTACH list = %#v", b)
					}
				case "FROM":
					if len(b.From) != 2 || len(b.To) != 2 || b.In != nil || b.Options != nil {
						t.Fatalf("ATTACH range = %#v", b)
					}
				case "WITH":
					if b.Options == nil || len(b.Options.Items) != 2 || b.From != nil || b.To != nil || b.In != nil {
						t.Fatalf("ATTACH hash = %#v", b)
					}
					for i, want := range []struct {
						name  string
						value int64
					}{{name: "modulus", value: 4}, {name: "remainder", value: 1}} {
						d := b.Options.Items[i].(*ast.DefElem)
						if d.Defname != want.name || d.Location != -1 || d.Arg.(*ast.Integer).Ival != want.value || d.Arg.Span() != loc.InvalidSpan() || !d.Span().Valid() {
							t.Fatalf("ATTACH hash option = %#v", d)
						}
					}
				case "default":
					if b.In != nil || b.From != nil || b.To != nil || b.Options != nil {
						t.Fatalf("ATTACH default = %#v", b)
					}
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("ATTACH spec span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == b || node == s.NewTable {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
					t.Fatalf("ATTACH Visitor = %d/%v", seen, ok)
				}
				before := restoreString(t, n)
				if _, err := p.ParseOneStmt("ALTER TABLE later ATTACH PARTITION other DEFAULT"); err != nil {
					t.Fatal(err)
				}
				if s.PartitionBound != b || restoreString(t, n) != before {
					t.Fatal("reuse changed ATTACH bound")
				}
			})
		}
	}
	t.Run("multiple command ownership", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t INHERIT parent, INHERIT parent, ATTACH PARTITION child DEFAULT, DETACH PARTITION child CONCURRENTLY, NOT OF").(*ast.AlterTableStmt)
		if len(n.Specs) != 5 || n.Specs[0].NewTable == n.Specs[1].NewTable || n.Specs[0] == n.Specs[1] || n.Specs[2].PartitionBound == nil || !n.Specs[3].Concurrent || n.Specs[4].NewTable != nil || n.Specs[4].Tp != ast.AlterTableNotOf {
			t.Fatalf("relation command order = %#v", n.Specs)
		}
		_ = restoreString(t, n)
	})
	t.Run("Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t ATTACH PARTITION child DEFAULT").(*ast.AlterTableStmt)
		s := n.Specs[0]
		oldTable, oldBound := s.NewTable, s.PartitionBound
		replacement := mustParseOne(t, "ALTER TABLE other ATTACH PARTITION replacement FOR VALUES IN (7)").(*ast.AlterTableStmt).Specs[0]
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldTable {
				return replacement.NewTable, true
			}
			if node == oldBound {
				return replacement.PartitionBound, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || s.NewTable != replacement.NewTable || s.PartitionBound != replacement.PartitionBound {
			t.Fatal("partition Visitor writeback lost")
		}
		if got := restoreString(t, n); got != `ALTER TABLE "t" ATTACH PARTITION "replacement" FOR VALUES IN (7)` {
			t.Fatalf("partition writeback Restore = %q", got)
		}
	})
	for _, sql := range []string{"ALTER TABLE t INHERIT", "ALTER TABLE t NO INHERIT", "ALTER TABLE t OF", "ALTER TABLE t ATTACH PARTITION child", "ALTER TABLE t ATTACH PARTITION child DEFAULT CONCURRENTLY", "ALTER TABLE t DETACH PARTITION child CONCURRENTLY FINALIZE", "ALTER TABLE t INHERIT a.b.c.d"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid relation command accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t DETACH PARTITION child"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestAlterRelationStorageConstructionAlignment(t *testing.T) {
	for _, consumer := range []struct {
		name, head, kind string
		missing, only    bool
	}{
		{name: "table", head: "ALTER TABLE t"},
		{name: "missing only", head: "ALTER TABLE IF EXISTS ONLY t", missing: true, only: true},
		{name: "foreign", head: "ALTER FOREIGN TABLE t", kind: "FOREIGN TABLE"},
		{name: "materialized", head: "ALTER MATERIALIZED VIEW v", kind: "MATERIALIZED VIEW"},
	} {
		for _, tc := range []struct {
			name, sql, value, set, restored string
			tp                              ast.AlterTableType
		}{
			{name: "cluster", sql: `CLUSTER ON "Idx"`, value: "Idx", restored: `CLUSTER ON "Idx"`, tp: ast.AlterTableSetCluster},
			{name: "without cluster", sql: "SET WITHOUT CLUSTER", restored: "SET WITHOUT CLUSTER", tp: ast.AlterTableSetWithoutCluster},
			{name: "without oids", sql: "SET WITHOUT OIDS", value: "without", set: "oids", restored: "SET WITHOUT OIDS", tp: ast.AlterTableSetOption},
			{name: "logged", sql: "SET LOGGED", restored: "SET LOGGED", tp: ast.AlterTableSetLogged},
			{name: "unlogged", sql: "SET UNLOGGED", restored: "SET UNLOGGED", tp: ast.AlterTableSetUnlogged},
			{name: "access method", sql: `SET ACCESS METHOD "Heap"`, value: "Heap", tp: ast.AlterTableGeneric, restored: `SET ACCESS METHOD "Heap"`},
			{name: "default method", sql: "SET ACCESS METHOD DEFAULT", tp: ast.AlterTableGeneric, restored: "SET ACCESS METHOD DEFAULT"},
			{name: "tablespace", sql: `SET TABLESPACE "Σ"`, value: "Σ", restored: `SET TABLESPACE "Σ"`, tp: ast.AlterTableSetTablespace},
		} {
			t.Run(consumer.name+" "+tc.name, func(t *testing.T) {
				body := consumer.head + " " + tc.sql
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.AlterTableStmt)
				s := n.Specs[0]
				if n.Objtype != consumer.kind || n.MissingOk != consumer.missing || n.Only != consumer.only || len(n.Specs) != 1 || s.Tp != tc.tp || s.Name != tc.value || s.SetValue != tc.set || s.OldColumnName != nil || s.NewTable != nil || s.Def != nil || s.RelOptions != nil || s.Constraint != nil || s.MissingOk {
					t.Fatalf("relation storage = %#v/%#v", n, s)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("storage root span = %q/%v", raw, err)
				}
				if raw, err := s.Span().Slice(sql); err != nil || raw != tc.sql {
					t.Fatalf("storage spec span = %q/%v", raw, err)
				}
				if got := restoreString(t, n); !strings.HasSuffix(got, " "+tc.restored) {
					t.Fatalf("storage Restore = %q", got)
				}
				if _, err := p.ParseOneStmt("ALTER TABLE later SET LOGGED"); err != nil {
					t.Fatal(err)
				}
				if s.Name != tc.value || s.SetValue != tc.set || n.Specs[0] != s {
					t.Fatal("reuse changed scalar storage spec")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		tp        ast.AlterTableType
		valued    bool
	}{
		{name: "set", sql: "SET (fillfactor=70, ns.opt='one', ns.bare, bare, fillfactor=80)", tp: ast.AlterTableSetRelOptions, valued: true},
		{name: "reset", sql: "RESET (fillfactor, ns.opt, ns.bare, bare, fillfactor)", tp: ast.AlterTableResetRelOptions},
	} {
		t.Run("reloptions "+tc.name, func(t *testing.T) {
			sql := "/*é*/ ALTER TABLE t " + tc.sql
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTableStmt)
			s := n.Specs[0]
			list := s.RelOptions
			if s.Tp != tc.tp || list == nil || len(list.Items) != 5 || s.OldColumnName != nil || s.Def != nil || list.Items[0] == list.Items[4] {
				t.Fatalf("relation options = %#v", s)
			}
			for i, want := range []struct{ namespace, name string }{{name: "fillfactor"}, {namespace: "ns", name: "opt"}, {namespace: "ns", name: "bare"}, {name: "bare"}, {name: "fillfactor"}} {
				d := list.Items[i].(*ast.DefElem)
				if d.Defnamespace != want.namespace || d.Defname != want.name || d.Location != -1 || (d.Arg != nil) != (tc.valued && (i < 2 || i == 4)) || !d.Span().Valid() {
					t.Fatalf("relation option %d = %#v", i, d)
				}
			}
			if tc.valued && (list.Items[0].(*ast.DefElem).Arg.(*ast.Integer).Ival != 70 || list.Items[1].(*ast.DefElem).Arg.(*ast.String).Str != "one" || list.Items[4].(*ast.DefElem).Arg.(*ast.Integer).Ival != 80) {
				t.Fatalf("relation option values = %#v", list)
			}
			if raw, err := s.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("reloption spec span = %q/%v", raw, err)
			}
			seen := 0
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == list {
					seen++
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
				t.Fatalf("reloption Visitor = %d/%v", seen, ok)
			}
			before := restoreString(t, n)
			if strings.Contains(before, "ALTER COLUMN") {
				t.Fatalf("relation Restore acquired a column target: %q", before)
			}
			if _, err := p.ParseOneStmt("ALTER TABLE later RESET (bare)"); err != nil {
				t.Fatal(err)
			}
			if s.RelOptions != list || restoreString(t, n) != before {
				t.Fatal("reuse changed relation options")
			}
		})
	}
	t.Run("foreign options", func(t *testing.T) {
		body := "OPTIONS (ADD alpha 'one', SET alpha 'two', DROP beta, bare)"
		sql := "/*é*/ ALTER FOREIGN TABLE t " + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterTableStmt)
		s := n.Specs[0]
		list := s.Def.(*ast.List)
		if s.Tp != ast.AlterTableForeignOptions || s.RelOptions != nil || s.OldColumnName != nil || len(list.Items) != 4 || list.Items[0] == list.Items[1] {
			t.Fatalf("foreign options = %#v", s)
		}
		for i, want := range []struct {
			name, value string
			action      int
		}{{name: "alpha", value: "one", action: int(ast.DEFELEM_ADD)}, {name: "alpha", value: "two", action: int(ast.DEFELEM_SET)}, {name: "beta", action: int(ast.DEFELEM_DROP)}, {name: "bare", action: int(ast.DEFELEM_UNSPEC)}} {
			d := list.Items[i].(*ast.DefElem)
			if d.Defname != want.name || d.Defaction != want.action || d.Location != -1 || (d.Arg != nil) != (i < 2) || !d.Span().Valid() {
				t.Fatalf("foreign option %d = %#v", i, d)
			}
			if i < 2 && d.Arg.(*ast.String).Str != want.value {
				t.Fatalf("foreign argument = %#v", d.Arg)
			}
		}
		if raw, err := s.Span().Slice(sql); err != nil || raw != body {
			t.Fatalf("foreign spec span = %q/%v", raw, err)
		}
		before := restoreString(t, n)
		if _, err := p.ParseOneStmt("ALTER FOREIGN TABLE later OPTIONS (DROP other)"); err != nil {
			t.Fatal(err)
		}
		if s.Def != list || restoreString(t, n) != before {
			t.Fatal("reuse changed foreign options")
		}
	})
	t.Run("mixed ownership", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t SET LOGGED, SET (bare), SET (bare), SET TABLESPACE other").(*ast.AlterTableStmt)
		if len(n.Specs) != 4 || n.Specs[0].Tp != ast.AlterTableSetLogged || n.Specs[1].RelOptions == n.Specs[2].RelOptions || n.Specs[1].RelOptions.Items[0] == n.Specs[2].RelOptions.Items[0] || n.Specs[3].Name != "other" {
			t.Fatalf("storage order/ownership = %#v", n.Specs)
		}
		_ = restoreString(t, n)
	})
	t.Run("Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t SET (bare), OPTIONS (DROP old)").(*ast.AlterTableStmt)
		oldList, oldDef := n.Specs[0].RelOptions, n.Specs[1].Def
		replacement := mustParseOne(t, "ALTER TABLE other RESET (newoption), OPTIONS (ADD other 'value')").(*ast.AlterTableStmt)
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldList {
				return replacement.Specs[0].RelOptions, true
			}
			if node == oldDef {
				return replacement.Specs[1].Def, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0].RelOptions != replacement.Specs[0].RelOptions || n.Specs[1].Def != replacement.Specs[1].Def {
			t.Fatal("storage list Visitor writeback lost")
		}
		_ = restoreString(t, n)
	})
	for _, sql := range []string{"ALTER TABLE t CLUSTER ON", "ALTER TABLE t SET ACCESS METHOD", "ALTER TABLE t SET TABLESPACE", "ALTER TABLE t SET ()", "ALTER TABLE t RESET ()", "ALTER FOREIGN TABLE t OPTIONS ()"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid relation storage accepted")
			}
			if _, err := p.ParseOneStmt("ALTER TABLE t SET UNLOGGED"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRenameRelationConstructionAlignment(t *testing.T) {
	for _, form := range []struct {
		name, head, tail, sub string
		tp, relation          ast.ObjectType
		missing, source       bool
	}{
		{name: "table", head: "ALTER TABLE ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TABLE, source: true},
		{name: "table missing", head: "ALTER TABLE IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TABLE, missing: true, source: true},
		{name: "table column", head: "ALTER TABLE ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_TABLE, source: true},
		{name: "table short column", head: "ALTER TABLE ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_TABLE, source: true},
		{name: "table missing column", head: "ALTER TABLE IF EXISTS ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_TABLE, missing: true, source: true},
		{name: "table missing short column", head: "ALTER TABLE IF EXISTS ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_TABLE, missing: true, source: true},
		{name: "index", head: "ALTER INDEX ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_INDEX},
		{name: "index missing", head: "ALTER INDEX IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_INDEX, missing: true},
		{name: "sequence", head: "ALTER SEQUENCE ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_SEQUENCE},
		{name: "sequence missing", head: "ALTER SEQUENCE IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_SEQUENCE, missing: true},
		{name: "view", head: "ALTER VIEW ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_VIEW},
		{name: "view missing", head: "ALTER VIEW IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_VIEW, missing: true},
		{name: "view column", head: "ALTER VIEW ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_VIEW},
		{name: "view short column", head: "ALTER VIEW ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_VIEW},
		{name: "materialized", head: "ALTER MATERIALIZED VIEW ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_MATVIEW},
		{name: "materialized missing", head: "ALTER MATERIALIZED VIEW IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_MATVIEW, missing: true},
		{name: "materialized column", head: "ALTER MATERIALIZED VIEW ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_MATVIEW},
		{name: "materialized short column", head: "ALTER MATERIALIZED VIEW ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_MATVIEW},
		{name: "type attribute", head: "ALTER TYPE ", tail: ` RENAME ATTRIBUTE "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_ATTRIBUTE, relation: ast.OBJECT_TYPE},
		{name: "foreign", head: "ALTER FOREIGN TABLE ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_FOREIGN_TABLE, source: true},
		{name: "foreign missing", head: "ALTER FOREIGN TABLE IF EXISTS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_FOREIGN_TABLE, missing: true, source: true},
		{name: "foreign column", head: "ALTER FOREIGN TABLE ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_FOREIGN_TABLE, source: true},
		{name: "foreign short column", head: "ALTER FOREIGN TABLE ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_FOREIGN_TABLE, source: true},
		{name: "foreign missing column", head: "ALTER FOREIGN TABLE IF EXISTS ", tail: ` RENAME COLUMN "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_FOREIGN_TABLE, missing: true, source: true},
		{name: "foreign missing short column", head: "ALTER FOREIGN TABLE IF EXISTS ", tail: ` RENAME "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_COLUMN, relation: ast.OBJECT_FOREIGN_TABLE, missing: true, source: true},
	} {
		for _, name := range []struct {
			label, sql string
			parts      []string
		}{{label: "single", sql: `"T"`, parts: []string{"T"}}, {label: "qualified", sql: `"Σ"."T"`, parts: []string{"Σ", "T"}}, {label: "catalog", sql: `"Cat"."Σ"."T"`, parts: []string{"Cat", "Σ", "T"}}} {
			t.Run(form.name+" "+name.label, func(t *testing.T) {
				body := form.head + name.sql + form.tail
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.RenameStmt)
				relation := n.Relation
				behavior := ast.DropBehavior(0)
				if form.tp == ast.OBJECT_ATTRIBUTE {
					behavior = ast.DROP_RESTRICT
				}
				if n.RenameType != form.tp || n.RelationType != form.relation || n.Subname != form.sub || n.Newname != "ñ" || n.MissingOk != form.missing || n.Behavior != behavior || n.Object != nil || relation == nil {
					t.Fatalf("relation rename = %#v", n)
				}
				persistence := byte('p')
				if form.source {
					persistence = 0
				}
				if relation.Relpersistence != persistence || len(relation.Name.Parts) != len(name.parts) {
					t.Fatalf("rename relation = %#v", relation)
				}
				for i, part := range relation.Name.Parts {
					if part.Name != name.parts[i] {
						t.Fatalf("rename name part = %#v", part)
					}
					if form.source {
						if raw, err := part.Span.Slice(sql); err != nil || raw != part.Raw || part.Quote != lex.QuoteDouble {
							t.Fatalf("rename source metadata = %#v/%q/%v", part, raw, err)
						}
					} else if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("rename synthetic metadata = %#v", part)
					}
				}
				if form.source {
					if raw, err := relation.Span().Slice(sql); err != nil || raw != name.sql {
						t.Fatalf("rename source relation span = %q/%v", raw, err)
					}
				} else if relation.Span() != (loc.Span{}) {
					t.Fatalf("rename synthetic relation span = %#v", relation.Span())
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("rename root span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == relation {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 1 {
					t.Fatalf("rename Visitor = %d/%v", seen, ok)
				}
				restoreString(t, n)
				if _, err := p.ParseOneStmt("ALTER TABLE later RENAME TO other"); err != nil {
					t.Fatal(err)
				}
				if n.Relation != relation || n.Newname != "ñ" || n.Subname != form.sub {
					t.Fatal("reuse changed rename")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		behavior  ast.DropBehavior
	}{{name: "restrict", sql: "RESTRICT", behavior: ast.DROP_RESTRICT}, {name: "cascade", sql: "CASCADE", behavior: ast.DROP_CASCADE}} {
		t.Run("attribute "+tc.name, func(t *testing.T) {
			n := mustParseOne(t, `ALTER TYPE "Σ"."T" RENAME ATTRIBUTE "ç" TO "ñ" `+tc.sql).(*ast.RenameStmt)
			if n.RenameType != ast.OBJECT_ATTRIBUTE || n.RelationType != ast.OBJECT_TYPE || n.Behavior != tc.behavior || n.Subname != "ç" || n.Newname != "ñ" {
				t.Fatalf("attribute behavior = %#v", n)
			}
		})
	}
	for _, head := range []string{"ALTER TABLE ", "ALTER TABLE IF EXISTS ", "ALTER FOREIGN TABLE ", "ALTER FOREIGN TABLE IF EXISTS "} {
		t.Run("only wrapper "+head, func(t *testing.T) {
			n := mustParseOne(t, head+`ONLY ("Σ"."T") RENAME TO "ñ"`).(*ast.RenameStmt)
			if n.Relation == nil || len(n.Relation.Name.Parts) != 2 || n.Relation.Relpersistence != 0 || n.Newname != "ñ" {
				t.Fatalf("ONLY rename projection = %#v", n)
			}
		})
	}
	t.Run("Visitor writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TABLE t RENAME TO other").(*ast.RenameStmt)
		old := n.Relation
		replacement := mustParseOne(t, "ALTER VIEW replacement RENAME TO other").(*ast.RenameStmt).Relation
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Relation != replacement {
			t.Fatal("rename relation Visitor writeback lost")
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return &ast.ColumnName{Name: "invalid"}, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); ok || n.Relation != replacement {
			t.Fatal("rename accepted incompatible relation replacement")
		}
	})
	for _, sql := range []string{"ALTER TABLE t RENAME TO", "ALTER TABLE IF EXISTS t RENAME COLUMN c TO", "ALTER INDEX i RENAME TO", "ALTER SEQUENCE s RENAME TO", "ALTER VIEW v RENAME COLUMN c TO", "ALTER MATERIALIZED VIEW v RENAME TO", "ALTER TYPE t RENAME ATTRIBUTE a TO"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid relation rename accepted")
			}
			if _, err := p.ParseOneStmt("ALTER FOREIGN TABLE t RENAME TO other"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRenameObjectConstructionAlignment(t *testing.T) {
	for _, kind := range []struct {
		name, sql string
		tp        ast.ObjectType
	}{{name: "function", sql: "FUNCTION", tp: ast.OBJECT_FUNCTION}, {name: "procedure", sql: "PROCEDURE", tp: ast.OBJECT_PROCEDURE}, {name: "routine", sql: "ROUTINE", tp: ast.OBJECT_ROUTINE}} {
		for _, signature := range []struct {
			name, sql   string
			unspecified bool
			parts, args int
		}{
			{name: "unspecified", sql: `"F"`, unspecified: true, parts: 1},
			{name: "qualified unspecified", sql: `"Σ"."F"`, unspecified: true, parts: 2},
			{name: "empty", sql: `"Σ"."F"()`, parts: 2},
			{name: "arguments", sql: `"Σ"."F"(integer, text)`, parts: 2, args: 2},
		} {
			t.Run(kind.name+" "+signature.name, func(t *testing.T) {
				body := "ALTER " + kind.sql + " " + signature.sql + ` RENAME TO "ñ"`
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.RenameStmt)
				o := n.Object.(*ast.ObjectWithArgs)
				if n.RenameType != kind.tp || n.Relation != nil || n.RelationType != 0 || n.Subname != "" || n.Newname != "ñ" || n.MissingOk || o.ArgsUnspecified != signature.unspecified || len(o.Objname.Items) != signature.parts || (o.Objargs != nil) != (signature.args > 0) {
					t.Fatalf("rename signature = %#v/%#v", n, o)
				}
				if o.Objname.Items[len(o.Objname.Items)-1].(*ast.String).Str != "F" {
					t.Fatalf("signature name = %#v", o.Objname)
				}
				if signature.args > 0 {
					if len(o.Objargs.Items) != 2 {
						t.Fatalf("signature args = %#v", o.Objargs)
					}
					for _, arg := range o.Objargs.Items {
						if _, ok := arg.(ast.TypeNode); !ok {
							t.Fatalf("signature argument type = %T", arg)
						}
					}
				}
				if raw, err := o.Span().Slice(sql); err != nil || raw != signature.sql {
					t.Fatalf("signature span = %q/%v", raw, err)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("signature root span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == o || node == o.Objname {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
					t.Fatalf("signature Visitor = %d/%v", seen, ok)
				}
				restoreString(t, n)
				if _, err := p.ParseOneStmt("ALTER FUNCTION later(integer) RENAME TO other"); err != nil {
					t.Fatal(err)
				}
				if n.Object != o || n.Newname != "ñ" || o.ArgsUnspecified != signature.unspecified {
					t.Fatal("reuse changed signature rename")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql string
		args      int
		star      bool
	}{
		{name: "star", sql: `"Σ"."A"(*)`, args: 1, star: true},
		{name: "arguments", sql: `"Σ"."A"(integer, text)`, args: 2},
		{name: "ordered", sql: `"Σ"."A"(ORDER BY integer)`, args: 1},
		{name: "direct and ordered", sql: `"Σ"."A"(integer ORDER BY text)`, args: 2},
	} {
		t.Run("aggregate "+tc.name, func(t *testing.T) {
			sql := "/*é*/ ALTER AGGREGATE " + tc.sql + ` RENAME TO "ñ"`
			n := mustParseOne(t, sql).(*ast.RenameStmt)
			o := n.Object.(*ast.ObjectWithArgs)
			if n.RenameType != ast.OBJECT_AGGREGATE || n.Relation != nil || n.Newname != "ñ" || o.ArgsUnspecified || len(o.Objname.Items) != 2 || len(o.Objargs.Items) != tc.args {
				t.Fatalf("aggregate rename = %#v/%#v", n, o)
			}
			if tc.star {
				if _, ok := o.Objargs.Items[0].(*ast.A_Star); !ok {
					t.Fatalf("aggregate star = %T", o.Objargs.Items[0])
				}
			} else {
				for _, arg := range o.Objargs.Items {
					if _, ok := arg.(ast.TypeNode); !ok {
						t.Fatalf("aggregate argument type = %T", arg)
					}
				}
			}
			if raw, err := o.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("aggregate span = %q/%v", raw, err)
			}
			restoreString(t, n)
		})
	}
	for _, kind := range []struct {
		name, head, tail, sub string
		tp                    ast.ObjectType
	}{
		{name: "collation", head: "ALTER COLLATION ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_COLLATION},
		{name: "conversion", head: "ALTER CONVERSION ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_CONVERSION},
		{name: "domain", head: "ALTER DOMAIN ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_DOMAIN},
		{name: "domain constraint", head: "ALTER DOMAIN ", tail: ` RENAME CONSTRAINT "ç" TO "ñ"`, sub: "ç", tp: ast.OBJECT_DOMCONSTRAINT},
		{name: "type", head: "ALTER TYPE ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TYPE},
		{name: "text parser", head: "ALTER TEXT SEARCH PARSER ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TSPARSER},
		{name: "text dictionary", head: "ALTER TEXT SEARCH DICTIONARY ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TSDICTIONARY},
		{name: "text template", head: "ALTER TEXT SEARCH TEMPLATE ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TSTEMPLATE},
		{name: "text configuration", head: "ALTER TEXT SEARCH CONFIGURATION ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_TSCONFIGURATION},
		{name: "statistics", head: "ALTER STATISTICS ", tail: ` RENAME TO "ñ"`, tp: ast.OBJECT_STATISTIC_EXT},
	} {
		for _, name := range []struct {
			label, sql string
			parts      []string
		}{{label: "single", sql: `"O"`, parts: []string{"O"}}, {label: "qualified", sql: `"Σ"."O"`, parts: []string{"Σ", "O"}}, {label: "catalog", sql: `"Cat"."Σ"."O"`, parts: []string{"Cat", "Σ", "O"}}} {
			t.Run(kind.name+" "+name.label, func(t *testing.T) {
				body := kind.head + name.sql + kind.tail
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.RenameStmt)
				list := n.Object.(*ast.List)
				if n.RenameType != kind.tp || n.Relation != nil || n.RelationType != 0 || n.Subname != kind.sub || n.Newname != "ñ" || n.MissingOk || len(list.Items) != len(name.parts) {
					t.Fatalf("qualified object rename = %#v", n)
				}
				for i, want := range name.parts {
					part := list.Items[i].(*ast.String)
					if part.Str != want {
						t.Fatalf("object part = %#v", part)
					}
					if raw, err := part.Span().Slice(sql); err != nil || raw != `"`+want+`"` {
						t.Fatalf("object part span = %q/%v", raw, err)
					}
				}
				if raw, err := list.Span().Slice(sql); err != nil || raw != name.sql {
					t.Fatalf("object list span = %q/%v", raw, err)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("object root span = %q/%v", raw, err)
				}
				if got := restoreString(t, n); got != body {
					t.Fatalf("object Restore = %q, want %q", got, body)
				}
				if _, err := p.ParseOneStmt("ALTER TYPE later RENAME TO other"); err != nil {
					t.Fatal(err)
				}
				if n.Object != list || n.Subname != kind.sub {
					t.Fatal("reuse changed qualified object")
				}
			})
		}
	}
	for _, kind := range []struct {
		name, sql string
		tp        ast.ObjectType
	}{{name: "class", sql: "CLASS", tp: ast.OBJECT_OPCLASS}, {name: "family", sql: "FAMILY", tp: ast.OBJECT_OPFAMILY}} {
		for _, name := range []struct {
			label, sql string
			count      int
		}{{label: "single", sql: `"O"`, count: 1}, {label: "qualified", sql: `"Σ"."O"`, count: 2}, {label: "catalog", sql: `"Cat"."Σ"."O"`, count: 3}} {
			t.Run("operator "+kind.name+" "+name.label, func(t *testing.T) {
				sql := "/*é*/ ALTER OPERATOR " + kind.sql + " " + name.sql + ` USING "BTree" RENAME TO "ñ"`
				n := mustParseOne(t, sql).(*ast.RenameStmt)
				list := n.Object.(*ast.List)
				method := list.Items[0].(*ast.String)
				if n.RenameType != kind.tp || n.Relation != nil || n.Newname != "ñ" || len(list.Items) != name.count+1 || method.Str != "BTree" || method.Span() != loc.InvalidSpan() || list.Items[len(list.Items)-1].(*ast.String).Str != "O" {
					t.Fatalf("operator rename = %#v/%#v", n, list)
				}
				if raw, err := list.Span().Slice(sql); err != nil || raw != name.sql {
					t.Fatalf("operator list span = %q/%v", raw, err)
				}
				seen := 0
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == list || node == method {
						seen++
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || seen != 2 {
					t.Fatalf("operator Visitor = %d/%v", seen, ok)
				}
				restoreString(t, n)
			})
		}
	}
	for _, kind := range []struct {
		name, sql string
		tp        ast.ObjectType
	}{{name: "server", sql: "SERVER", tp: ast.OBJECT_FOREIGN_SERVER}, {name: "wrapper", sql: "FOREIGN DATA WRAPPER", tp: ast.OBJECT_FDW}, {name: "language", sql: "LANGUAGE", tp: ast.OBJECT_LANGUAGE}, {name: "procedural language", sql: "PROCEDURAL LANGUAGE", tp: ast.OBJECT_LANGUAGE}} {
		t.Run("scalar "+kind.name, func(t *testing.T) {
			n := mustParseOne(t, "ALTER "+kind.sql+` "O" RENAME TO "ñ"`).(*ast.RenameStmt)
			o := n.Object.(*ast.String)
			if n.RenameType != kind.tp || n.Relation != nil || n.RelationType != 0 || n.Newname != "ñ" || n.Subname != "" || n.MissingOk || o.Str != "O" || o.Span() != loc.InvalidSpan() {
				t.Fatalf("scalar rename = %#v/%#v", n, o)
			}
			restoreString(t, n)
		})
	}
	t.Run("Object Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER COLLATION old RENAME TO other").(*ast.RenameStmt)
		old := n.Object
		replacement := mustParseOne(t, "ALTER COLLATION replacement RENAME TO other").(*ast.RenameStmt).Object
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Object != replacement {
			t.Fatal("rename Object Visitor writeback lost")
		}
		incompatible := mustParseOne(t, "ALTER SERVER scalar RENAME TO other").(*ast.RenameStmt).Object
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == replacement {
				return incompatible, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); ok || n.Object != replacement {
			t.Fatal("rename Object accepted incompatible Enter replacement")
		}
	})
	for _, sql := range []string{"ALTER FUNCTION f(integer RENAME TO x", "ALTER AGGREGATE a(*) RENAME TO", "ALTER DOMAIN d RENAME CONSTRAINT c TO", "ALTER OPERATOR CLASS c USING RENAME TO x", "ALTER SERVER s RENAME TO", "ALTER TEXT SEARCH CONFIGURATION c RENAME TO", "ALTER LANGUAGE l RENAME TO"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid object rename accepted")
			}
			if _, err := p.ParseOneStmt("ALTER SERVER later RENAME TO other"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRoutineSignatureConstructionAlignment(t *testing.T) {
	for _, form := range []struct {
		name, head, tail         string
		procedure, scalar, table bool
	}{
		{name: "scalar", head: "FUNCTION", tail: " RETURNS integer", scalar: true},
		{name: "table", head: "FUNCTION", tail: ` RETURNS TABLE ("N" integer, "S" text)`, table: true},
		{name: "implicit", head: "FUNCTION"},
		{name: "procedure", head: "PROCEDURE", procedure: true},
	} {
		for _, replace := range []bool{false, true} {
			for _, options := range []bool{false, true} {
				label := "create " + form.name
				if replace {
					label += " replace"
				}
				if options {
					label += " options"
				}
				t.Run(label, func(t *testing.T) {
					body := "CREATE "
					if replace {
						body += "OR REPLACE "
					}
					body += form.head + ` "Σ"."F"()` + form.tail
					if options {
						body += " LANGUAGE sql IMMUTABLE IMMUTABLE"
					}
					body += " RETURN 1"
					sql := "/*é*/ " + body
					p := pgparser.New()
					stmt, err := p.ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					n := stmt.(*ast.CreateFunctionStmt)
					if n.OrReplace != replace || n.IsProcedure != form.procedure || n.Params != nil || (n.Returns != nil) != form.scalar || (n.ReturnTable != nil) != form.table || n.Body == nil || (n.Options != nil) != options {
						t.Fatalf("routine form = %#v", n)
					}
					if len(n.Name.Name.Parts) != 2 || n.Name.Name.Parts[0].Name != "Σ" || n.Name.Name.Parts[1].Name != "F" || n.Name.Relpersistence != 0 {
						t.Fatalf("routine name = %#v", n.Name)
					}
					for _, part := range n.Name.Name.Parts {
						if part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
							t.Fatalf("routine synthetic metadata = %#v", part)
						}
					}
					if options {
						if len(n.Options) != 3 || n.Options[0].Defname != "language" || n.Options[1].Defname != "volatility" || n.Options[2].Defname != "volatility" || n.Options[1] == n.Options[2] {
							t.Fatalf("routine option order/ownership = %#v", n.Options)
						}
					}
					if form.table {
						if len(n.ReturnTable.Items) != 2 {
							t.Fatal("table return count")
						}
						for i, name := range []string{"N", "S"} {
							c := n.ReturnTable.Items[i].(*ast.FunctionParameter)
							if c.Name != name || c.Mode != ast.FUNC_PARAM_TABLE || c.ArgType == nil || c.Defexpr != nil {
								t.Fatalf("return column = %#v", c)
							}
						}
					}
					if raw, err := n.Span().Slice(sql); err != nil || raw != body {
						t.Fatalf("routine root span = %q/%v", raw, err)
					}
					before := restoreString(t, n)
					oldName, oldBody := n.Name, n.Body
					if _, err := p.ParseOneStmt("CREATE FUNCTION later() RETURNS integer RETURN 2"); err != nil {
						t.Fatal(err)
					}
					if n.Name != oldName || n.Body != oldBody || restoreString(t, n) != before {
						t.Fatal("reuse changed routine")
					}
				})
			}
		}
	}
	for _, tc := range []struct {
		name, sql, param string
		mode             ast.FunctionParameterMode
	}{
		{name: "class name type", sql: `IN "X" integer`, param: "X", mode: ast.FUNC_PARAM_IN},
		{name: "name class type", sql: `"X" OUT integer`, param: "X", mode: ast.FUNC_PARAM_OUT},
		{name: "name type", sql: `"X" integer`, param: "X", mode: ast.FUNC_PARAM_IN},
		{name: "class type", sql: "OUT integer", mode: ast.FUNC_PARAM_OUT},
		{name: "type", sql: "integer", mode: ast.FUNC_PARAM_IN},
		{name: "inout", sql: `INOUT "X" integer`, param: "X", mode: ast.FUNC_PARAM_INOUT},
		{name: "in out", sql: `IN OUT "X" integer`, param: "X", mode: ast.FUNC_PARAM_INOUT},
		{name: "variadic", sql: `VARIADIC "X" integer[]`, param: "X", mode: ast.FUNC_PARAM_VARIADIC},
	} {
		for _, suffix := range []string{"", " DEFAULT 7", " = 7"} {
			t.Run("parameter "+tc.name+suffix, func(t *testing.T) {
				sql := "/*é*/ CREATE FUNCTION f(" + tc.sql + suffix + ") RETURNS integer RETURN 1"
				n := mustParseOne(t, sql).(*ast.CreateFunctionStmt)
				if n.Params == nil || len(n.Params.Items) != 1 {
					t.Fatal("routine parameter count")
				}
				p := n.Params.Items[0].(*ast.FunctionParameter)
				if p.Name != tc.param || p.Mode != tc.mode || p.ArgType == nil || (p.Defexpr != nil) != (suffix != "") {
					t.Fatalf("routine parameter = %#v", p)
				}
				if raw, err := p.Span().Slice(sql); err != nil || raw != tc.sql {
					t.Fatalf("parameter span widened to default = %q/%v", raw, err)
				}
				if suffix != "" {
					if raw, err := p.Defexpr.Span().Slice(sql); err != nil || raw != "7" {
						t.Fatalf("default span = %q/%v", raw, err)
					}
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, kind := range []string{"FUNCTION", "PROCEDURE", "ROUTINE"} {
		for _, restrict := range []bool{false, true} {
			label := "alter " + kind
			if restrict {
				label += " restrict"
			}
			t.Run(label, func(t *testing.T) {
				body := "ALTER " + kind + ` "Σ"."F"(integer, text) IMMUTABLE STRICT IMMUTABLE`
				if restrict {
					body += " RESTRICT"
				}
				sql := "/*é*/ " + body
				n := mustParseOne(t, sql).(*ast.AlterFunctionStmt)
				f := n.Func.(*ast.ObjectWithArgs)
				if n.Objtype != kind || len(n.Actions) != 3 || n.Actions[0].Defname != "volatility" || n.Actions[1].Defname != "strict" || n.Actions[2].Defname != "volatility" || n.Actions[0] == n.Actions[2] || f.ArgsUnspecified || len(f.Objargs.Items) != 2 {
					t.Fatalf("alter routine = %#v", n)
				}
				if raw, err := n.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("alter root span = %q/%v", raw, err)
				}
				if strings.Contains(restoreString(t, n), "RESTRICT") {
					t.Fatal("ignored RESTRICT appeared in Restore")
				}
			})
		}
	}
	t.Run("nil options and body", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f()").(*ast.CreateFunctionStmt)
		if n.Params != nil || n.Returns != nil || n.ReturnTable != nil || n.Options != nil || n.Body != nil {
			t.Fatalf("empty routine nilness = %#v", n)
		}
		_ = restoreString(t, n)
	})
	t.Run("parameter order ownership and Visitor", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f(a integer DEFAULT 1, b text = 'x') RETURNS TABLE (c integer, d text) LANGUAGE sql RETURN 1").(*ast.CreateFunctionStmt)
		a, b := n.Params.Items[0].(*ast.FunctionParameter), n.Params.Items[1].(*ast.FunctionParameter)
		if a == b || a.Name != "a" || b.Name != "b" || a.Defexpr == b.Defexpr {
			t.Fatal("routine parameter ownership/order")
		}
		replacement := mustParseOne(t, "CREATE FUNCTION other(z integer DEFAULT 9) RETURNS TABLE (x text) LANGUAGE c RETURN 2").(*ast.CreateFunctionStmt)
		oldParams, oldTable, oldOption := n.Params, n.ReturnTable, n.Options[0]
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldParams {
				return replacement.Params, true
			}
			if node == oldTable {
				return replacement.ReturnTable, true
			}
			if node == oldOption {
				return replacement.Options[0], true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Params != replacement.Params || n.ReturnTable != replacement.ReturnTable || n.Options[0] != replacement.Options[0] {
			t.Fatal("routine child Visitor writeback lost")
		}
		_ = restoreString(t, n)
	})
	for _, sql := range []string{"CREATE FUNCTION f(", "CREATE FUNCTION f(x integer DEFAULT)", "CREATE FUNCTION f() RETURNS TABLE ()", "CREATE PROCEDURE p(x integer DEFAULT)", "ALTER FUNCTION f(integer)", "ALTER PROCEDURE p() STRICT RESTRICT extra"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid routine accepted")
			}
			if _, err := p.ParseOneStmt("CREATE FUNCTION later() RETURNS integer RETURN 1"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRoutineOptionConstructionAlignment(t *testing.T) {
	for _, head := range []string{"CREATE FUNCTION f() RETURNS integer ", "ALTER FUNCTION f() ", "ALTER PROCEDURE p() ", "ALTER ROUTINE r() "} {
		for _, tc := range []struct {
			name, sql, key, kind, text string
			value                      int64
		}{
			{name: "immutable", sql: "IMMUTABLE", key: "volatility", kind: "string", text: "immutable"},
			{name: "stable", sql: "STABLE", key: "volatility", kind: "string", text: "stable"},
			{name: "volatile", sql: "VOLATILE", key: "volatility", kind: "string", text: "volatile"},
			{name: "strict", sql: "STRICT", key: "strict", kind: "integer", value: 1},
			{name: "called", sql: "CALLED ON NULL INPUT", key: "strict", kind: "integer"},
			{name: "returns null", sql: "RETURNS NULL ON NULL INPUT", key: "strict", kind: "integer", value: 1},
			{name: "definer", sql: "SECURITY DEFINER", key: "security", kind: "integer", value: 1},
			{name: "invoker", sql: "SECURITY INVOKER", key: "security", kind: "integer"},
			{name: "leakproof", sql: "LEAKPROOF", key: "leakproof", kind: "integer", value: 1},
			{name: "not leakproof", sql: "NOT LEAKPROOF", key: "leakproof", kind: "integer"},
			{name: "cost", sql: "COST 2.5", key: "cost", kind: "float", text: "2.5"},
			{name: "rows", sql: "ROWS -3", key: "rows", kind: "numeric integer", value: -3, text: "-3"},
			{name: "parallel", sql: `PARALLEL "Safe"`, key: "parallel", kind: "string", text: "Safe"},
			{name: "set", sql: "SET work_mem TO '2MB'", key: "set", kind: "set"},
			{name: "reset", sql: "RESET ALL", key: "set", kind: "reset"},
			{name: "support", sql: `SUPPORT "Σ"."F"`, key: "support", kind: "list"},
		} {
			t.Run(head+tc.name, func(t *testing.T) {
				sql := "/*é*/ " + head + tc.sql
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var options []*ast.DefElem
				switch n := stmt.(type) {
				case *ast.CreateFunctionStmt:
					options = n.Options
				case *ast.AlterFunctionStmt:
					options = n.Actions
				default:
					t.Fatalf("routine option root = %T", stmt)
				}
				if len(options) != 1 {
					t.Fatalf("routine options = %#v", options)
				}
				d := options[0]
				if d.Defname != tc.key || d.Defnamespace != "" || d.Location != 0 || d.Defaction != 0 || d.Arg == nil {
					t.Fatalf("routine option = %#v", d)
				}
				if raw, err := d.Span().Slice(sql); err != nil || raw != tc.sql {
					t.Fatalf("option span = %q/%v", raw, err)
				}
				switch tc.kind {
				case "string":
					a := d.Arg.(*ast.String)
					if a.Str != tc.text || a.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic option String = %#v", a)
					}
				case "integer":
					a := d.Arg.(*ast.Integer)
					if a.Ival != tc.value || a.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic option Integer = %#v", a)
					}
				case "numeric integer":
					a := d.Arg.(*ast.Integer)
					if a.Ival != tc.value {
						t.Fatalf("native option Integer = %#v", a)
					}
					if raw, err := a.Span().Slice(sql); err != nil || raw != tc.text {
						t.Fatalf("numeric span = %q/%v", raw, err)
					}
				case "float":
					a := d.Arg.(*ast.Float)
					if a.Fval != tc.text {
						t.Fatalf("native option Float = %#v", a)
					}
					if raw, err := a.Span().Slice(sql); err != nil || raw != tc.text {
						t.Fatalf("float span = %q/%v", raw, err)
					}
				case "set":
					a := d.Arg.(*ast.VariableSetStmt)
					if a.Name != "work_mem" || a.Args == nil || len(a.Args.Items) != 1 {
						t.Fatalf("native SET = %#v", a)
					}
				case "reset":
					if _, ok := d.Arg.(*ast.VariableSetStmt); !ok {
						t.Fatalf("native RESET = %T", d.Arg)
					}
				case "list":
					a := d.Arg.(*ast.List)
					if len(a.Items) != 2 || a.Items[0].(*ast.String).Str != "Σ" || a.Items[1].(*ast.String).Str != "F" {
						t.Fatalf("native support list = %#v", a)
					}
				}
				before := restoreString(t, stmt)
				arg := d.Arg
				if _, err := p.ParseOneStmt("ALTER FUNCTION later() STABLE"); err != nil {
					t.Fatal(err)
				}
				if d.Arg != arg || restoreString(t, stmt) != before {
					t.Fatal("reuse changed routine option")
				}
			})
		}
	}
	for _, tc := range []struct {
		name, sql, key string
		count          int
	}{
		{name: "as single", sql: "AS 'body'", key: "as", count: 1},
		{name: "as pair", sql: "AS 'file', 'symbol'", key: "as", count: 2},
		{name: "language", sql: "LANGUAGE 'SQL'", key: "language"},
		{name: "transform", sql: `TRANSFORM FOR TYPE integer, FOR TYPE "Σ"."T", FOR TYPE integer`, key: "transform", count: 3},
		{name: "window", sql: "WINDOW", key: "window"},
	} {
		t.Run("create only "+tc.name, func(t *testing.T) {
			sql := "/*é*/ CREATE FUNCTION f() RETURNS integer " + tc.sql
			n := mustParseOne(t, sql).(*ast.CreateFunctionStmt)
			d := n.Options[0]
			if len(n.Options) != 1 || d.Defname != tc.key || d.Location != 0 || d.Defaction != 0 {
				t.Fatalf("CREATE option = %#v", d)
			}
			if raw, err := d.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("CREATE option span = %q/%v", raw, err)
			}
			switch tc.key {
			case "as":
				list := d.Arg.(*ast.List)
				if len(list.Items) != tc.count {
					t.Fatal("AS argument count")
				}
				for _, arg := range list.Items {
					if arg.(*ast.String).Span() != loc.InvalidSpan() {
						t.Fatalf("AS synthetic argument = %#v", arg)
					}
				}
			case "language":
				arg := d.Arg.(*ast.String)
				if arg.Str != "SQL" || arg.Span() != loc.InvalidSpan() {
					t.Fatalf("LANGUAGE argument = %#v", arg)
				}
			case "window":
				arg := d.Arg.(*ast.Integer)
				if arg.Ival != 1 || arg.Span() != loc.InvalidSpan() {
					t.Fatalf("WINDOW argument = %#v", arg)
				}
			case "transform":
				list := d.Arg.(*ast.List)
				if len(list.Items) != tc.count || list.Items[0] == list.Items[2] {
					t.Fatal("TRANSFORM count/ownership")
				}
				for _, arg := range list.Items {
					wrapper := arg.(*ast.DataType)
					if wrapper.Type == nil || wrapper.Span() != loc.InvalidSpan() || !wrapper.Type.Span().Valid() {
						t.Fatalf("TRANSFORM native wrapper = %#v", wrapper)
					}
				}
				if raw, err := list.Span().Slice(sql); err != nil || raw != "FOR TYPE integer" {
					t.Fatalf("TRANSFORM list span = %q/%v", raw, err)
				}
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct{ sql, value string }{{sql: "COST +1.5", value: "1.5"}, {sql: "COST -1.5", value: "-1.5"}, {sql: "ROWS +2", value: "2"}, {sql: "ROWS 0", value: "0"}} {
		t.Run("numeric "+tc.sql, func(t *testing.T) {
			sql := "ALTER FUNCTION f() " + tc.sql
			n := mustParseOne(t, sql).(*ast.AlterFunctionStmt)
			arg := n.Actions[0].Arg
			if f, ok := arg.(*ast.Float); ok {
				if f.Fval != tc.value {
					t.Fatalf("signed float = %#v", f)
				}
			} else {
				i := arg.(*ast.Integer)
				if (tc.value == "2" && i.Ival != 2) || (tc.value == "0" && i.Ival != 0) {
					t.Fatalf("signed integer = %#v", i)
				}
			}
			_ = restoreString(t, n)
		})
	}
	t.Run("duplicate order ownership", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f() RETURNS integer IMMUTABLE STABLE IMMUTABLE STRICT CALLED ON NULL INPUT").(*ast.CreateFunctionStmt)
		if len(n.Options) != 5 || n.Options[0] == n.Options[2] || n.Options[0].Arg == n.Options[2].Arg || n.Options[0].Arg.(*ast.String).Str != "immutable" || n.Options[1].Arg.(*ast.String).Str != "stable" || n.Options[4].Arg.(*ast.Integer).Ival != 0 {
			t.Fatalf("option order/ownership = %#v", n.Options)
		}
		_ = restoreString(t, n)
	})
	t.Run("option Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "CREATE FUNCTION f() RETURNS integer TRANSFORM FOR TYPE integer LANGUAGE sql").(*ast.CreateFunctionStmt)
		replacement := mustParseOne(t, "CREATE FUNCTION other() RETURNS integer TRANSFORM FOR TYPE text LANGUAGE c").(*ast.CreateFunctionStmt)
		oldList, oldOption := n.Options[0].Arg, n.Options[1]
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldList {
				return replacement.Options[0].Arg, true
			}
			if node == oldOption {
				return replacement.Options[1], true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Options[0].Arg != replacement.Options[0].Arg || n.Options[1] != replacement.Options[1] {
			t.Fatal("routine option Visitor writeback lost")
		}
		_ = restoreString(t, n)
	})
	for _, sql := range []string{"CREATE FUNCTION f() RETURNS integer LANGUAGE", "CREATE FUNCTION f() RETURNS integer AS", "CREATE FUNCTION f() RETURNS integer TRANSFORM FOR TYPE", "ALTER FUNCTION f() COST", "ALTER FUNCTION f() PARALLEL", "ALTER FUNCTION f() SUPPORT"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid routine option accepted")
			}
			if _, err := p.ParseOneStmt("ALTER FUNCTION later() IMMUTABLE"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestRoutineBodyExecutionConstructionAlignment(t *testing.T) {
	for _, head := range []string{"CREATE FUNCTION f() RETURNS integer ", "CREATE PROCEDURE p() "} {
		for _, tc := range []struct {
			name, sql string
			count     int
		}{
			{name: "empty"}, {name: "semicolon", sql: ";"}, {name: "semicolons", sql: ";;;"},
			{name: "return", sql: "RETURN 1;", count: 1},
			{name: "leading", sql: "; RETURN 1;", count: 1},
			{name: "trailing", sql: "RETURN 1; ;;", count: 1},
			{name: "multiple", sql: "RETURN 1; RETURN 2;", count: 2},
			{name: "nested", sql: "CREATE FUNCTION inner_fn() RETURNS integer BEGIN ATOMIC RETURN 1; END; RETURN 2;", count: 2},
		} {
			t.Run(head+tc.name, func(t *testing.T) {
				body := "BEGIN ATOMIC " + tc.sql + " END"
				sql := "/*é*/ " + head + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				n := stmt.(*ast.CreateFunctionStmt)
				b := n.Body.(*ast.BeginAtomicStmt)
				if (b.List != nil) != (tc.count > 0) {
					t.Fatalf("atomic list nilness = %#v", b.List)
				}
				if b.List != nil {
					if len(b.List.Items) != tc.count {
						t.Fatalf("atomic count = %#v", b.List)
					}
					for _, item := range b.List.Items {
						if item == nil || !item.Span().Valid() {
							t.Fatalf("atomic statement = %#v", item)
						}
					}
					if raw, err := b.List.Span().Slice(sql); err != nil || strings.Contains(raw, "RETURN 2") {
						t.Fatalf("atomic first-list span = %q/%v", raw, err)
					}
				}
				if raw, err := b.Span().Slice(sql); err != nil || raw != body {
					t.Fatalf("atomic body span = %q/%v", raw, err)
				}
				before := restoreString(t, n)
				old := b.List
				if _, err := p.ParseOneStmt("CREATE PROCEDURE later() BEGIN ATOMIC RETURN 9; END"); err != nil {
					t.Fatal(err)
				}
				if b.List != old || restoreString(t, n) != before {
					t.Fatal("reuse changed atomic body")
				}
			})
		}
	}
	for _, tc := range []struct{ expr, span string }{
		{expr: "1", span: "1"},
		{expr: "NULL", span: "NULL"},
		{expr: "'x'", span: "'x'"},
		{expr: "1+2", span: "1+2"},
		{expr: "ARRAY[1,2]", span: "[1,2]"},
	} {
		t.Run("return "+tc.expr, func(t *testing.T) {
			sql := "/*é*/ CREATE FUNCTION f() RETURNS integer RETURN " + tc.expr
			n := mustParseOne(t, sql).(*ast.CreateFunctionStmt)
			r := n.Body.(*ast.ReturnStmt)
			if r.Expr == nil {
				t.Fatal("RETURN expression missing")
			}
			if raw, err := r.Span().Slice(sql); err != nil || raw != "RETURN "+tc.expr {
				t.Fatalf("RETURN span = %q/%v", raw, err)
			}
			if raw, err := r.Expr.Span().Slice(sql); err != nil || raw != tc.span {
				t.Fatalf("RETURN expression span = %q/%v, want %q", raw, err, tc.span)
			}
			_ = restoreString(t, n)
		})
	}
	for _, call := range []string{"f()", `"Σ"."P"(1)`, "f(1, 'x')", "f(NULL)", "f((1+2))", "f(ARRAY[1,2])"} {
		t.Run("call "+call, func(t *testing.T) {
			sql := "/*é*/ CALL " + call
			n := mustParseOne(t, sql).(*ast.CallStmt)
			if n.Proc == nil {
				t.Fatal("CALL procedure missing")
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != "CALL "+call {
				t.Fatalf("CALL span = %q/%v", raw, err)
			}
			if raw, err := n.Proc.Span().Slice(sql); err != nil || raw != call {
				t.Fatalf("CALL expression span = %q/%v", raw, err)
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct {
		name, sql, language string
		values              []string
	}{
		{name: "plain", sql: "DO 'one'", values: []string{"one"}},
		{name: "empty", sql: "DO ''", values: []string{""}},
		{name: "dollar", sql: "DO $$one$$", values: []string{"one"}},
		{name: "language after", sql: "DO 'one' LANGUAGE sql", language: "sql", values: []string{"one"}},
		{name: "language before", sql: "DO LANGUAGE sql 'one'", language: "sql", values: []string{"one"}},
		{name: "string language", sql: "DO LANGUAGE 'SQL' 'one'", language: "SQL", values: []string{"one"}},
		{name: "quoted language", sql: `DO 'one' LANGUAGE "PLpgSQL"`, language: "PLpgSQL", values: []string{"one"}},
		{name: "duplicate code", sql: "DO 'one' 'two'", values: []string{"one", "two"}},
		{name: "duplicate language", sql: "DO LANGUAGE sql LANGUAGE c 'one'", language: "sql", values: []string{"one"}},
		{name: "mixed", sql: "DO 'one' LANGUAGE sql 'two' LANGUAGE c", language: "sql", values: []string{"one", "two"}},
		{name: "empty then code", sql: "DO '' 'two'", values: []string{"", "two"}},
		{name: "code then empty", sql: "DO 'one' ''", values: []string{"one", ""}},
	} {
		t.Run("do "+tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.sql
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.DoStmt)
			if n.Language != tc.language || len(n.Exprs) != len(tc.values) {
				t.Fatalf("DO = %#v", n)
			}
			for i, want := range tc.values {
				if v, ok := n.Exprs[i].(ast.ValueExpr); !ok || v.GetValue() != want || v.Span() != loc.InvalidSpan() {
					t.Fatalf("DO expression = %#v", n.Exprs[i])
				}
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != tc.sql {
				t.Fatalf("DO span = %q/%v", raw, err)
			}
			before := restoreString(t, n)
			first := n.Exprs[0]
			if _, err := p.ParseOneStmt("DO 'later'"); err != nil {
				t.Fatal(err)
			}
			if n.Exprs[0] != first || restoreString(t, n) != before {
				t.Fatal("reuse changed DO")
			}
		})
	}
	for _, tc := range []struct{ sql, token, context string }{
		{sql: "DO LANGUAGE sql", token: "sql", context: `"DO LANGUAGE sql"`},
		{sql: "DO LANGUAGE 'sql'", token: "'sql'", context: `"DO LANGUAGE 'sql'"`},
		{sql: "DO LANGUAGE sql LANGUAGE c", token: "c", context: `"LANGUAGE sql LANGUAGE c"`},
		{sql: `DO LANGUAGE "SQL"`, token: `"SQL"`, context: `"DO LANGUAGE \"SQL\""`},
	} {
		t.Run("missing code "+tc.sql, func(t *testing.T) {
			p := pgparser.New()
			_, err := p.ParseOneStmt(tc.sql)
			diagnostics := pgparser.ParseDiagnostics(err)
			if len(diagnostics) != 1 {
				t.Fatalf("missing DO code: got %d diagnostics, error %v", len(diagnostics), err)
			}
			diag := diagnostics[0]
			wantMessage := "DO statement has no code at line 1 near " + tc.context
			if diag.Message != wantMessage || diag.Code != "42000" {
				t.Fatalf("missing DO code: got %s %q, want 42000 %q", diag.Code, diag.Message, wantMessage)
			}
			wantSpan := loc.Span{Start: loc.ByteOffset(len(tc.sql) - len(tc.token)), End: loc.ByteOffset(len(tc.sql))}
			if diag.Span != wantSpan {
				t.Fatalf("missing DO code span = %v, want %v", diag.Span, wantSpan)
			}
			if _, err := p.ParseOneStmt("DO 'later'"); err != nil {
				t.Fatal(err)
			}
		})
	}
	t.Run("atomic Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "CREATE PROCEDURE p() BEGIN ATOMIC RETURN 1; END").(*ast.CreateFunctionStmt).Body.(*ast.BeginAtomicStmt)
		replacement := mustParseOne(t, "CREATE PROCEDURE other() BEGIN ATOMIC RETURN 2; END").(*ast.CreateFunctionStmt).Body.(*ast.BeginAtomicStmt).List
		old := n.List
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.List != replacement {
			t.Fatal("atomic Visitor writeback lost")
		}
	})
	t.Run("CALL Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "CALL p(1)").(*ast.CallStmt)
		replacement := mustParseOne(t, "CALL other(2)").(*ast.CallStmt).Proc
		old := n.Proc
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Proc != replacement {
			t.Fatal("CALL Visitor writeback lost")
		}
	})
	t.Run("DO Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "DO 'one'").(*ast.DoStmt)
		replacement := mustParseOne(t, "DO 'two'").(*ast.DoStmt).Exprs[0]
		old := n.Exprs[0]
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Exprs[0] != replacement {
			t.Fatal("DO Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE PROCEDURE p() BEGIN ATOMIC RETURN; END", "CREATE PROCEDURE p() BEGIN ATOMIC RETURN 1 END", "CREATE PROCEDURE p() BEGIN ATOMIC RETURN 1;", "CALL", "CALL f(", "DO LANGUAGE"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid routine body accepted")
			}
			if _, err := p.ParseOneStmt("CALL later()"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestDatabaseConstructionAlignment(t *testing.T) {
	const rawName = `"Dä""b"`
	const decodedName = `Dä"b`
	assertIdent := func(t *testing.T, sql string, got lex.Ident, name, raw string, quote lex.QuoteStyle) {
		t.Helper()
		start := loc.ByteOffset(strings.Index(sql, raw))
		want := lex.Ident{Name: name, Raw: raw, Quote: quote, Span: loc.Span{Start: start, End: start + loc.ByteOffset(len(raw))}}
		if got != want {
			t.Fatalf("identifier = %+v, want %+v", got, want)
		}
	}
	assertRootSpan := func(t *testing.T, sql string, stmt ast.StmtNode, want string) {
		t.Helper()
		if raw, err := stmt.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("statement span = %q/%v, want %q", raw, err, want)
		}
	}
	for _, form := range []struct {
		name, head, tail    string
		create, ifNotExists bool
	}{
		{name: "create", head: "CREATE DATABASE ", create: true},
		{name: "create if not exists with", head: "CREATE DATABASE IF NOT EXISTS ", tail: " WITH", create: true, ifNotExists: true},
		{name: "alter", head: "ALTER DATABASE "},
		{name: "alter with", head: "ALTER DATABASE ", tail: " WITH"},
	} {
		for _, tc := range []struct {
			name, sql string
			options   []ast.DatabaseOption
		}{
			{name: "no options"},
			{name: "defaults", sql: " OWNER DEFAULT TEMPLATE = DEFAULT CONNECTION LIMIT DEFAULT", options: []ast.DatabaseOption{
				{Tp: ast.DatabaseOptionOwner, Default: true}, {Tp: ast.DatabaseOptionTemplate, Default: true},
				{Tp: ast.DatabaseOptionConnectionLimit, Default: true},
			}},
			{name: "named options", sql: ` OWNER "Owner" TEMPLATE template0 TABLESPACE "Späce" ENCODING 'UTF8' LC_COLLATE 'C' LC_CTYPE 'C'`, options: []ast.DatabaseOption{
				{Tp: ast.DatabaseOptionOwner, Value: "Owner"}, {Tp: ast.DatabaseOptionTemplate, Value: "template0"},
				{Tp: ast.DatabaseOptionTablespace, Value: "Späce"}, {Tp: ast.DatabaseOptionEncoding, Value: "UTF8"},
				{Tp: ast.DatabaseOptionLCCollate, Value: "C"}, {Tp: ast.DatabaseOptionLCType, Value: "C"},
			}},
			{name: "numeric options", sql: ` CONNECTION LIMIT = -1 custom +2 amount -1.5`, options: []ast.DatabaseOption{
				{Tp: ast.DatabaseOptionConnectionLimit, Value: "-1"}, {Name: "custom", Value: "2"}, {Name: "amount", Value: "-1.5"},
			}},
			{name: "boolean options", sql: " allow_connections true is_template false enabled on", options: []ast.DatabaseOption{
				{Name: "allow_connections", Value: "true"}, {Name: "is_template", Value: "false"}, {Name: "enabled", Value: "on"},
			}},
			{name: "quoted option and empty string", sql: ` "CustomOpt" = '' "CustomOpt" DEFAULT`, options: []ast.DatabaseOption{
				{Name: "CustomOpt"}, {Name: "CustomOpt", Default: true},
			}},
			{name: "duplicate options", sql: " ENCODING 'UTF8' ENCODING 'LATIN1' ENCODING 'UTF8'", options: []ast.DatabaseOption{
				{Tp: ast.DatabaseOptionEncoding, Value: "UTF8"}, {Tp: ast.DatabaseOptionEncoding, Value: "LATIN1"},
				{Tp: ast.DatabaseOptionEncoding, Value: "UTF8"},
			}},
			{name: "case-folded kind but preserved custom name", sql: ` "OWNER" = "Àpp" "Location" 'path'`, options: []ast.DatabaseOption{
				{Tp: ast.DatabaseOptionOwner, Value: "Àpp"}, {Name: "Location", Value: "path"},
			}},
		} {
			t.Run(form.name+" "+tc.name, func(t *testing.T) {
				body := form.head + rawName + form.tail + tc.sql
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				var name lex.Ident
				var options []*ast.DatabaseOption
				if form.create {
					n := stmt.(*ast.CreateDatabaseStmt)
					if n.IfNotExists != form.ifNotExists {
						t.Fatalf("IfNotExists = %t", n.IfNotExists)
					}
					name, options = n.Name, n.Options
				} else {
					n := stmt.(*ast.AlterDatabaseStmt)
					if n.AlterDefaultDatabase || n.RenameTo.Present() || n.Tablespace.Present() {
						t.Fatalf("ALTER option fields = %#v", n)
					}
					name, options = n.Name, n.Options
				}
				assertIdent(t, sql, name, decodedName, rawName, lex.QuoteDouble)
				assertRootSpan(t, sql, stmt, body)
				if len(options) != len(tc.options) || (options == nil) != (tc.options == nil) {
					t.Fatalf("database option count/nilness = %#v", options)
				}
				for i, want := range tc.options {
					if got := options[i]; got == nil || *got != want {
						t.Fatalf("option %d = %+v, want %+v", i, got, want)
					}
				}
				if tc.name == "duplicate options" && options[0] == options[2] {
					t.Fatal("duplicate option occurrences share a node")
				}
				before := restoreString(t, stmt)
				if _, err := p.ParseOneStmt("CREATE DATABASE later"); err != nil {
					t.Fatal(err)
				}
				if restoreString(t, stmt) != before {
					t.Fatal("parser reuse changed the database statement")
				}
			})
		}
	}
	for _, tc := range []struct {
		clause string
		rename bool
	}{
		{clause: "RENAME TO", rename: true},
		{clause: "SET TABLESPACE"},
	} {
		t.Run(tc.clause, func(t *testing.T) {
			body := "ALTER DATABASE " + rawName + " " + tc.clause + ` "Néw"`
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterDatabaseStmt)
			if n.Options != nil || n.AlterDefaultDatabase || n.RenameTo.Present() != tc.rename || n.Tablespace.Present() == tc.rename {
				t.Fatalf("ALTER action fields = %#v", n)
			}
			assertIdent(t, sql, n.Name, decodedName, rawName, lex.QuoteDouble)
			target := n.Tablespace
			if tc.rename {
				target = n.RenameTo
			}
			assertIdent(t, sql, target, "Néw", `"Néw"`, lex.QuoteDouble)
			assertRootSpan(t, sql, n, body)
			_ = restoreString(t, n)
		})
	}
	for _, missing := range []string{"", "IF EXISTS "} {
		for _, suffix := range []string{"", " (FORCE)", " WITH (FORCE, FORCE)"} {
			t.Run("drop "+missing+suffix, func(t *testing.T) {
				body := "DROP DATABASE " + missing + rawName + suffix
				sql := "/*é*/ " + body
				n := mustParseOne(t, sql).(*ast.DropdbStmt)
				assertRootSpan(t, sql, n, body)
				if n.MissingOk != (missing != "") || (n.Options == nil) != (suffix == "") {
					t.Fatalf("DROP fields = %#v", n)
				}
				assertIdent(t, sql, n.Dbname, decodedName, rawName, lex.QuoteDouble)
				if n.Options != nil {
					if len(n.Options.Items) != strings.Count(suffix, "FORCE") {
						t.Fatalf("DROP options = %#v", n.Options)
					}
					if raw, err := n.Options.Span().Slice(sql); err != nil || raw != "FORCE" {
						t.Fatalf("DROP option list span = %q/%v", raw, err)
					}
					for i, item := range n.Options.Items {
						d := item.(*ast.DefElem)
						if d.Defname != "force" || d.Defnamespace != "" || d.Location != -1 || d.Defaction != 0 || d.Arg != nil {
							t.Fatalf("FORCE option = %#v", d)
						}
						start := strings.Index(sql, "FORCE")
						if i == 1 {
							start = strings.LastIndex(sql, "FORCE")
						}
						if d.Span() != (loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len("FORCE"))}) {
							t.Fatalf("FORCE %d span = %v", i, d.Span())
						}
					}
				}
				want := strings.Replace(body, " (FORCE)", " WITH (FORCE)", 1)
				if got := restoreString(t, n); got != want {
					t.Fatalf("DROP DATABASE Restore = %q, want %q", got, want)
				}
			})
		}
	}
	t.Run("drop option list visitor replacement", func(t *testing.T) {
		n := mustParseOne(t, "DROP DATABASE db (FORCE)").(*ast.DropdbStmt)
		old := n.Options
		want := mustParseOne(t, "DROP DATABASE later (FORCE, FORCE)").(*ast.DropdbStmt).Options
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Options != want {
			t.Fatal("DROP options Visitor writeback lost")
		}
	})
	t.Run("connection limit validated by Restore", func(t *testing.T) {
		n := mustParseOne(t, "CREATE DATABASE db CONNECTION LIMIT -2").(*ast.CreateDatabaseStmt)
		if len(n.Options) != 1 || n.Options[0].Value != "-2" {
			t.Fatalf("parsed connection limit = %#v", n.Options)
		}
		err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{}))
		if err == nil || !strings.Contains(err.Error(), "invalid database connection limit") {
			t.Fatalf("invalid connection limit Restore error = %v", err)
		}
	})
	for _, sql := range []string{
		"CREATE DATABASE IF NOT EXISTS", "CREATE DATABASE db OWNER =", "ALTER DATABASE db RENAME TO",
		"ALTER DATABASE db SET TABLESPACE", "DROP DATABASE db (FORCE,)", "DROP DATABASE db WITH ()",
	} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid database statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE DATABASE later"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestSchemaConstructionAlignment(t *testing.T) {
	const rawName = `"Sché""ma"`
	assertIdent := func(t *testing.T, sql string, got lex.Ident, name, raw string, quote lex.QuoteStyle) {
		t.Helper()
		start := loc.ByteOffset(strings.Index(sql, raw))
		want := lex.Ident{Name: name, Raw: raw, Quote: quote, Span: loc.Span{Start: start, End: start + loc.ByteOffset(len(raw))}}
		if got != want {
			t.Fatalf("identifier = %+v, want %+v", got, want)
		}
	}
	assertCreate := func(t *testing.T, body string, guarded, named bool) (*ast.CreateSchemaStmt, string) {
		t.Helper()
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql).(*ast.CreateSchemaStmt)
		if n.IfNotExists != guarded {
			t.Fatalf("IF NOT EXISTS = %t, want %t", n.IfNotExists, guarded)
		}
		if slice, err := n.Span().Slice(sql); err != nil || slice != body {
			t.Fatalf("CREATE SCHEMA span = %q/%v, want %q", slice, err, body)
		}
		if named {
			assertIdent(t, sql, n.Name, `Sché"ma`, rawName, lex.QuoteDouble)
		} else if n.Name != (lex.Ident{Span: loc.InvalidSpan()}) {
			t.Fatalf("omitted schema identifier = %+v", n.Name)
		}
		return n, sql
	}
	for _, flag := range []string{"", "IF NOT EXISTS "} {
		head := "CREATE SCHEMA " + flag
		for _, named := range []bool{false, true} {
			name := ""
			if named {
				name = rawName + " "
			}
			for _, role := range []struct {
				sql, name string
				kind      ast.RoleSpecType
				quote     lex.QuoteStyle
			}{
				{sql: `"Rô""le"`, name: `Rô"le`, kind: ast.ROLESPEC_CSTRING, quote: lex.QuoteDouble},
				{sql: "AppRole", name: "approle", kind: ast.ROLESPEC_CSTRING},
				{sql: "PUBLIC", name: "public", kind: ast.ROLESPEC_PUBLIC},
				{sql: `"public"`, name: "public", kind: ast.ROLESPEC_CSTRING, quote: lex.QuoteDouble},
				{sql: "CURRENT_ROLE", kind: ast.ROLESPEC_CURRENT_ROLE},
				{sql: "CURRENT_USER", kind: ast.ROLESPEC_CURRENT_USER},
				{sql: "SESSION_USER", kind: ast.ROLESPEC_SESSION_USER},
			} {
				body := head + name + "AUTHORIZATION " + role.sql
				t.Run(body, func(t *testing.T) {
					n, sql := assertCreate(t, body, flag != "", named)
					if n.Authorization == nil || n.Authorization.Roletype != int(role.kind) {
						t.Fatalf("schema authorization = %#v", n.Authorization)
					}
					if raw, err := n.Authorization.Span().Slice(sql); err != nil || raw != role.sql {
						t.Fatalf("role span = %q/%v, want %q", raw, err, role.sql)
					}
					if role.name != "" {
						assertIdent(t, sql, n.Authorization.Rolename, role.name, role.sql, role.quote)
					} else if n.Authorization.Rolename != (lex.Ident{}) {
						t.Fatalf("special role identifier = %+v", n.Authorization.Rolename)
					}
					_ = restoreString(t, n)
				})
			}
		}
		for _, tail := range []string{"", " AUTHORIZATION app"} {
			for _, elements := range []string{"", " CREATE TABLE t (id INT) CREATE VIEW v AS SELECT 1"} {
				if flag != "" && elements != "" {
					// PostgreSQL rejects schema elements with IF NOT EXISTS.
					continue
				}
				base := head + rawName + tail
				body := base + elements
				t.Run("elements "+body, func(t *testing.T) {
					n, _ := assertCreate(t, body, flag != "", true)
					if (n.Authorization != nil) != (tail != "") {
						t.Fatalf("schema authorization = %#v", n.Authorization)
					}
					want := restoreString(t, mustParseOne(t, base))
					if elements != "" {
						want += ` CREATE TABLE "t" ("id" INTEGER) CREATE VIEW "v" AS SELECT 1`
					}
					if got := restoreString(t, n); got != want {
						t.Fatalf("restored schema with elements = %q, want %q", got, want)
					}
				})
			}
		}
	}
	for _, tc := range []struct{ names, old, next string }{
		{names: "OLD_SCHEMA RENAME TO NEW_SCHEMA", old: "old_schema", next: "new_schema"},
		{names: `"Sché""ma" RENAME TO "Néw"`, old: `Sché"ma`, next: "Néw"},
		{names: `"Current_User" RENAME TO after`, old: "Current_User", next: "after"},
	} {
		t.Run("rename "+tc.names, func(t *testing.T) {
			body := "ALTER SCHEMA " + tc.names
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.RenameStmt)
			if n.RenameType != ast.OBJECT_SCHEMA || n.Subname != tc.old || n.Newname != tc.next {
				t.Fatalf("schema rename = %#v", n)
			}
			if n.Object != nil || n.Relation != nil || n.RelationType != 0 || n.Behavior != 0 || n.MissingOk {
				t.Fatalf("schema rename has unexpected fields: %#v", n)
			}
			if raw, err := n.Span().Slice(sql); err != nil || raw != body {
				t.Fatalf("ALTER SCHEMA span = %q/%v", raw, err)
			}
			restoreString(t, n)
		})
	}
	t.Run("authorization reuse and visitor replacement", func(t *testing.T) {
		p := pgparser.New()
		stmt, err := p.ParseOneStmt("CREATE SCHEMA owned_schema AUTHORIZATION CURRENT_USER")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreateSchemaStmt)
		old := n.Authorization
		stmt, err = p.ParseOneStmt(`CREATE SCHEMA later AUTHORIZATION "Other"`)
		if err != nil {
			t.Fatal(err)
		}
		want := stmt.(*ast.CreateSchemaStmt).Authorization
		if n.Authorization != old || old.Roletype != int(ast.ROLESPEC_CURRENT_USER) {
			t.Fatal("parser reuse changed the previous authorization")
		}
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Authorization != want {
			t.Fatal("schema authorization Visitor writeback lost")
		}
	})
	for _, sql := range []string{
		"CREATE SCHEMA", "CREATE SCHEMA IF NOT EXISTS", "CREATE SCHEMA AUTHORIZATION",
		"CREATE SCHEMA s CREATE TABLE t AS SELECT 1", "ALTER SCHEMA s RENAME TO",
	} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid schema statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE SCHEMA later"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestSequenceConstructionAlignment(t *testing.T) {
	const name = `"Schéma"."S"`
	assertName := func(t *testing.T, n *ast.TableName) {
		t.Helper()
		if n.Relpersistence != 'p' || len(n.Name.Parts) != 2 {
			t.Fatalf("sequence name = %#v", n)
		}
		if n.Name.Parts[0] != (lex.Ident{Name: "Schéma"}) || n.Name.Parts[1] != (lex.Ident{Name: "S"}) {
			t.Fatalf("sequence identifier metadata = %+v", n.Name.Parts)
		}
	}
	assertSpan := func(t *testing.T, sql string, n ast.Node, want string) {
		t.Helper()
		if got, err := n.Span().Slice(sql); err != nil || got != want {
			t.Fatalf("%T span = %q/%v, want %q", n, got, err, want)
		}
	}
	for _, persistence := range []string{"", "TEMP ", "TEMPORARY ", "LOCAL TEMP ", "LOCAL TEMPORARY ", "UNLOGGED "} {
		for _, guard := range []string{"", "IF NOT EXISTS "} {
			body := "CREATE " + persistence + "SEQUENCE " + guard + name
			t.Run(body, func(t *testing.T) {
				sql := "/*é*/ " + body
				n := mustParseOne(t, sql).(*ast.CreateSequenceStmt)
				if n.IfNotExists != (guard != "") || n.Temporary != strings.Contains(persistence, "TEMP") || n.Options != nil {
					t.Fatalf("sequence persistence, flags or empty options = %#v", n)
				}
				assertName(t, n.Name)
				assertSpan(t, sql, n, body)
				prefix := persistence
				if strings.Contains(prefix, "TEMP") {
					prefix = "TEMPORARY "
				}
				if got, want := restoreString(t, n), "CREATE "+prefix+"SEQUENCE "+guard+name; got != want {
					t.Fatalf("sequence Restore = %q, want %q", got, want)
				}
			})
		}
	}
	for _, head := range []string{"CREATE SEQUENCE " + name + " ", "ALTER SEQUENCE IF EXISTS " + name + " "} {
		for _, tc := range []struct {
			sql, name, kind, text, argSpan string
			integer                        int64
			boolean                        bool
		}{
			{sql: "AS bigint", name: "as", kind: "type"},
			{sql: "CACHE +2.5", name: "cache", kind: "float", text: "2.5", argSpan: "+2.5"},
			{sql: "CYCLE", name: "cycle", kind: "boolean", boolean: true},
			{sql: "NO CYCLE", name: "cycle", kind: "boolean"},
			{sql: "INCREMENT BY -2", name: "increment", kind: "integer", integer: -2, argSpan: "-2"},
			{sql: "MAXVALUE 99", name: "maxvalue", kind: "integer", integer: 99, argSpan: "99"},
			{sql: "MINVALUE -1", name: "minvalue", kind: "integer", integer: -1, argSpan: "-1"},
			{sql: "NO MAXVALUE", name: "maxvalue", kind: "nil"},
			{sql: "NO MINVALUE", name: "minvalue", kind: "nil"},
			{sql: `OWNED BY "Schéma"."Col"`, name: "owned_by", kind: "list", text: "Col", argSpan: `"Schéma"."Col"`},
			{sql: `SEQUENCE NAME "Schéma"."New"`, name: "sequence_name", kind: "list", text: "New", argSpan: `"Schéma"."New"`},
			{sql: "START WITH +3", name: "start", kind: "integer", integer: 3, argSpan: "+3"},
			{sql: "RESTART", name: "restart", kind: "nil"},
			{sql: "RESTART WITH 0", name: "restart", kind: "integer", argSpan: "0"},
			{sql: "LOGGED", name: "logged", kind: "boolean", boolean: true},
			{sql: "UNLOGGED", name: "logged", kind: "boolean"},
		} {
			t.Run(head+tc.sql, func(t *testing.T) {
				body := head + tc.sql
				sql := "/*é*/ " + body
				stmt := mustParseOne(t, sql)
				var options *ast.List
				switch n := stmt.(type) {
				case *ast.CreateSequenceStmt:
					assertName(t, n.Name)
					options = n.Options
				case *ast.AlterSeqStmt:
					if !n.MissingOk || n.ForIdentity {
						t.Fatalf("ALTER SEQUENCE flags = %#v", n)
					}
					assertName(t, n.Sequence)
					options = n.Options
				default:
					t.Fatalf("sequence root = %T", stmt)
				}
				assertSpan(t, sql, stmt, body)
				if options == nil || len(options.Items) != 1 {
					t.Fatalf("sequence option list = %#v", options)
				}
				assertSpan(t, sql, options, tc.sql)
				d := options.Items[0].(*ast.DefElem)
				if d.Defname != tc.name || d.Location != -1 || d.Defaction != 0 || d.Defnamespace != "" {
					t.Fatalf("sequence option = %#v", d)
				}
				assertSpan(t, sql, d, tc.sql)
				switch tc.kind {
				case "nil":
					if d.Arg != nil {
						t.Fatalf("sequence option has unexpected argument %#v", d.Arg)
					}
				case "type":
					arg := d.Arg.(*ast.DataType)
					tp := arg.Type.(*ast.SyntaxTypeName)
					assertSpan(t, sql, tp, "bigint")
					if arg.Span() != loc.InvalidSpan() || strings.Join(tp.FieldType.PGName, ".") != "int8" {
						t.Fatalf("sequence AS wrapper = %#v", arg)
					}
				case "float":
					if arg := d.Arg.(*ast.Float); arg.Fval != tc.text {
						t.Fatalf("sequence float = %#v", arg)
					}
					assertSpan(t, sql, d.Arg, tc.argSpan)
				case "integer":
					if arg := d.Arg.(*ast.Integer); arg.Ival != tc.integer {
						t.Fatalf("sequence integer = %#v", arg)
					}
					assertSpan(t, sql, d.Arg, tc.argSpan)
				case "boolean":
					if arg := d.Arg.(*ast.Boolean); arg.Boolval != tc.boolean || arg.Span() != loc.InvalidSpan() {
						t.Fatalf("sequence boolean = %#v", arg)
					}
				case "list":
					arg := d.Arg.(*ast.List)
					if len(arg.Items) != 2 || arg.Items[0].(*ast.String).Str != "Schéma" || arg.Items[1].(*ast.String).Str != tc.text {
						t.Fatalf("sequence name argument = %#v", arg)
					}
					assertSpan(t, sql, arg, tc.argSpan)
					assertSpan(t, sql, arg.Items[0], `"Schéma"`)
					assertSpan(t, sql, arg.Items[1], `"`+tc.text+`"`)
				}
				_ = restoreString(t, stmt)
			})
		}
	}
	t.Run("option order ownership and visitor", func(t *testing.T) {
		const sql = `ALTER SEQUENCE "Schéma"."S" CYCLE NO CYCLE CYCLE`
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterSeqStmt)
		if n.MissingOk || n.ForIdentity {
			t.Fatalf("ALTER SEQUENCE flags = %#v", n)
		}
		old := n.Options
		assertSpan(t, sql, old, "CYCLE")
		if len(old.Items) != 3 || old.Items[0] == old.Items[2] {
			t.Fatalf("sequence duplicate ownership = %#v", old)
		}
		for i, want := range []bool{true, false, true} {
			if got := old.Items[i].(*ast.DefElem).Arg.(*ast.Boolean).Boolval; got != want {
				t.Fatalf("cycle %d = %t, want %t", i, got, want)
			}
		}
		stmt, err = p.ParseOneStmt("ALTER SEQUENCE later CACHE 2")
		if err != nil {
			t.Fatal(err)
		}
		want := stmt.(*ast.AlterSeqStmt).Options
		if n.Options != old || want == old || len(old.Items) != 3 {
			t.Fatal("parser reuse changed prior sequence options")
		}
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Options != want {
			t.Fatal("ALTER SEQUENCE options Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE TEMP SEQUENCE", "CREATE SEQUENCE s AS", "ALTER SEQUENCE s", "ALTER SEQUENCE s CACHE -", "ALTER SEQUENCE s SEQUENCE NAME"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid sequence statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE SEQUENCE later"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestDomainConstructionAlignment(t *testing.T) {
	const rawName = `"Sçh"."Dö""m"`
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertName := func(t *testing.T, sql string, list *ast.List) {
		t.Helper()
		if list == nil || len(list.Items) != 2 {
			t.Fatalf("domain name = %#v", list)
		}
		assertSpan(t, sql, list, rawName)
		for i, tc := range []struct{ name, raw string }{{"Sçh", `"Sçh"`}, {`Dö"m`, `"Dö""m"`}} {
			name := list.Items[i].(*ast.String)
			if name.Str != tc.name {
				t.Fatalf("domain name part %d = %q, want %q", i, name.Str, tc.name)
			}
			assertSpan(t, sql, name, tc.raw)
		}
	}
	for _, as := range []string{"", "AS "} {
		for _, tc := range []struct {
			options string
			spans   []string
			types   []ast.ColumnOptionType
		}{
			{},
			{options: " DEFAULT NULL", spans: []string{"DEFAULT NULL"}, types: []ast.ColumnOptionType{ast.ColumnOptionDefaultValue}},
			{options: " NOT NULL", spans: []string{"NOT NULL"}, types: []ast.ColumnOptionType{ast.ColumnOptionNotNull}},
			{options: " DEFAULT 7 NOT NULL CHECK (VALUE > 0)", spans: []string{"DEFAULT 7", "NOT NULL", "CHECK (VALUE > 0)"}, types: []ast.ColumnOptionType{ast.ColumnOptionDefaultValue, ast.ColumnOptionNotNull, ast.ColumnOptionCheck}},
		} {
			body := "CREATE DOMAIN " + rawName + " " + as + "integer" + tc.options
			t.Run(body, func(t *testing.T) {
				sql := "/*é*/ " + body
				n := mustParseOne(t, sql).(*ast.CreateDomainStmt)
				if n.CollClause != nil || len(n.Constraints) != len(tc.types) || (n.Constraints == nil) != (tc.types == nil) {
					t.Fatalf("domain constraints = %#v, collation = %#v", n.Constraints, n.CollClause)
				}
				assertSpan(t, sql, n, body)
				assertName(t, sql, n.Domainname)
				assertSpan(t, sql, n.Typname, "integer")
				for i, want := range tc.types {
					if n.Constraints[i].Tp != want {
						t.Fatalf("constraint %d = %#v", i, n.Constraints[i])
					}
					assertSpan(t, sql, n.Constraints[i], tc.spans[i])
				}
				_ = restoreString(t, n)
			})
		}
	}
	for _, tc := range []struct {
		clause, name, defSpan string
		subtype               byte
		behavior              ast.DropBehavior
		missing               bool
	}{
		{clause: "SET DEFAULT NULL", subtype: 'T', defSpan: "NULL"},
		{clause: "SET DEFAULT 17", subtype: 'T', defSpan: "17"},
		{clause: "SET DEFAULT 'é'", subtype: 'T', defSpan: "'é'"},
		{clause: "DROP DEFAULT", subtype: 'T'},
		{clause: "DROP NOT NULL", subtype: 'N'},
		{clause: "SET NOT NULL", subtype: 'O'},
		{clause: "ADD CHECK (VALUE > 0)", subtype: 'C', defSpan: "CHECK (VALUE > 0)"},
		{clause: `ADD CONSTRAINT "Cç" CHECK (VALUE > 0)`, subtype: 'C', defSpan: "CHECK (VALUE > 0)"},
		{clause: "DROP CONSTRAINT C", subtype: 'X', name: "c"},
		{clause: "DROP CONSTRAINT C RESTRICT", subtype: 'X', name: "c"},
		{clause: "DROP CONSTRAINT C CASCADE", subtype: 'X', name: "c", behavior: ast.DROP_CASCADE},
		{clause: `DROP CONSTRAINT IF EXISTS "Cç"`, subtype: 'X', name: "Cç", missing: true},
		{clause: `DROP CONSTRAINT IF EXISTS "Cç" RESTRICT`, subtype: 'X', name: "Cç", missing: true},
		{clause: `DROP CONSTRAINT IF EXISTS "Cç" CASCADE`, subtype: 'X', name: "Cç", missing: true, behavior: ast.DROP_CASCADE},
		{clause: `VALIDATE CONSTRAINT "Cç"`, subtype: 'V', name: "Cç"},
	} {
		t.Run(tc.clause, func(t *testing.T) {
			body := "ALTER DOMAIN " + rawName + " " + tc.clause
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterDomainStmt)
			if n.Subtype != tc.subtype || n.Name != tc.name || n.Behavior != tc.behavior || n.MissingOk != tc.missing || (n.Def != nil) != (tc.defSpan != "") {
				t.Fatalf("ALTER DOMAIN payload = %#v", n)
			}
			assertName(t, sql, n.Typname)
			assertSpan(t, sql, n, body)
			if n.Def != nil {
				assertSpan(t, sql, n.Def, tc.defSpan)
				if tc.subtype == 'T' {
					if _, ok := n.Def.(ast.ExprNode); !ok {
						t.Fatalf("default payload = %T", n.Def)
					}
				} else if c := n.Def.(*ast.Constraint); c.Tp != ast.ConstraintCheck {
					t.Fatalf("ADD payload = %#v", c)
				}
			}
			_ = restoreString(t, n)
		})
	}
	t.Run("default ownership and Visitor replacement", func(t *testing.T) {
		p := pgparser.New()
		stmt, err := p.ParseOneStmt("ALTER DOMAIN first SET DEFAULT 17")
		if err != nil {
			t.Fatal(err)
		}
		first := stmt.(*ast.AlterDomainStmt)
		old := first.Def
		stmt, err = p.ParseOneStmt("ALTER DOMAIN second SET DEFAULT 29")
		if err != nil {
			t.Fatal(err)
		}
		want := stmt.(*ast.AlterDomainStmt).Def
		var restored strings.Builder
		if err := old.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &restored)); err != nil {
			t.Fatal(err)
		}
		if first.Def != old || old == want || restored.String() != "17" {
			t.Fatal("parser reuse changed the previous domain default")
		}
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := first.Accept(v); !ok || first.Def != want {
			t.Fatal("ALTER DOMAIN default Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE DOMAIN d AS", "ALTER DOMAIN d SET DEFAULT", "ALTER DOMAIN d DROP NOT", "ALTER DOMAIN d DROP CONSTRAINT IF EXISTS", "ALTER DOMAIN d VALIDATE CONSTRAINT"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid domain statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE DOMAIN later AS integer"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestTypeDefinitionConstructionAlignment(t *testing.T) {
	const rawName = `"Sçh"."Ty""pe"`
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertNativeName := func(t *testing.T, sql string, name *ast.List) {
		t.Helper()
		assertSpan(t, sql, name, rawName)
		if len(name.Items) != 2 || name.Items[0].(*ast.String).Str != "Sçh" || name.Items[1].(*ast.String).Str != `Ty"pe` {
			t.Fatalf("type name = %#v", name)
		}
		assertSpan(t, sql, name.Items[0], `"Sçh"`)
		assertSpan(t, sql, name.Items[1], `"Ty""pe"`)
	}
	assertSyntheticName := func(t *testing.T, name *ast.TableName) {
		t.Helper()
		if name.Span() != loc.InvalidSpan() || len(name.Name.Parts) != 2 ||
			name.Name.Parts[0] != (lex.Ident{Name: "Sçh"}) || name.Name.Parts[1] != (lex.Ident{Name: `Ty"pe`}) {
			t.Fatalf("synthetic type name = %#v", name)
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := "/*é*/ " + body
		stmt := mustParseOne(t, sql)
		assertSpan(t, sql, stmt, body)
		restoreString(t, stmt)
		return stmt, sql
	}
	for _, tc := range []struct {
		clause, old, next, neighbor string
		after, skip                 bool
	}{
		{clause: "ADD VALUE ''", after: true},
		{clause: "ADD VALUE IF NOT EXISTS 'é'", next: "é", after: true, skip: true},
		{clause: "ADD VALUE 'it''s' BEFORE 'last'", next: "it's", neighbor: "last"},
		{clause: "ADD VALUE IF NOT EXISTS 'first' BEFORE ''", next: "first", skip: true},
		{clause: "ADD VALUE 'last' AFTER ''", next: "last", after: true},
		{clause: "ADD VALUE IF NOT EXISTS 'last' AFTER 'é'", next: "last", neighbor: "é", after: true, skip: true},
		{clause: "RENAME VALUE '' TO 'new'", next: "new"},
		{clause: "RENAME VALUE 'it''s' TO ''", old: "it's"},
	} {
		t.Run(tc.clause, func(t *testing.T) {
			stmt, sql := parse(t, "ALTER TYPE "+rawName+" "+tc.clause)
			n := stmt.(*ast.AlterEnumStmt)
			assertNativeName(t, sql, n.Typname)
			if n.Oldval != tc.old || n.Newval != tc.next || n.NewvalNeighbor != tc.neighbor || n.NewvalIsAfter != tc.after || n.SkipIfNewvalExists != tc.skip {
				t.Fatalf("ALTER ENUM fields = %#v", n)
			}
		})
	}
	for _, tc := range []struct {
		values string
		want   []string
	}{
		{values: "()"},
		{values: "('')", want: []string{""}},
		{values: "('é', 'it''s', 'é')", want: []string{"é", "it's", "é"}},
	} {
		t.Run("enum "+tc.values, func(t *testing.T) {
			stmt, sql := parse(t, "CREATE TYPE "+rawName+" AS ENUM "+tc.values)
			n := stmt.(*ast.CreateEnumStmt)
			assertSyntheticName(t, n.TypeName)
			if (n.Vals == nil) != (tc.want == nil) {
				t.Fatalf("ENUM list = %#v", n.Vals)
			}
			if n.Vals == nil {
				return
			}
			assertSpan(t, sql, n.Vals, "'"+tc.want[0]+"'")
			if len(n.Vals.Items) != len(tc.want) {
				t.Fatalf("ENUM values = %#v", n.Vals)
			}
			for i, want := range tc.want {
				val := n.Vals.Items[i].(*ast.String)
				if val.Str != want || val.Span() != loc.InvalidSpan() || (i > 0 && val == n.Vals.Items[0]) {
					t.Fatalf("ENUM value %d = %#v", i, val)
				}
			}
		})
	}
	t.Run("shell definition", func(t *testing.T) {
		stmt, sql := parse(t, "CREATE TYPE "+rawName)
		n := stmt.(*ast.DefineStmt)
		assertNativeName(t, sql, n.Defnames)
		if n.Kind != ast.OBJECT_TYPE || n.Definition != nil || n.Args != nil || n.IfNotExists || n.Replace || n.Oldstyle {
			t.Fatalf("shell type fields = %#v", n)
		}
	})
	for _, tc := range []struct {
		head, clause string
		operator     bool
	}{
		{head: "CREATE TYPE ", clause: ""},
		{head: "CREATE TYPE ", clause: " AS RANGE"},
		{head: "ALTER TYPE ", clause: " SET", operator: true},
	} {
		body := tc.head + rawName + tc.clause + " (subtype = integer, custom = NONE, custom = -2, flag)"
		t.Run(body, func(t *testing.T) {
			stmt, sql := parse(t, body)
			var options *ast.List
			switch n := stmt.(type) {
			case *ast.DefineStmt:
				if n.Kind != ast.OBJECT_TYPE || n.Args != nil || n.IfNotExists || n.Replace || n.Oldstyle || tc.clause != "" {
					t.Fatalf("defined type = %#v", n)
				}
				assertNativeName(t, sql, n.Defnames)
				options = n.Definition
			case *ast.CreateRangeStmt:
				if tc.clause != " AS RANGE" {
					t.Fatalf("unexpected RANGE statement for %s", body)
				}
				assertSyntheticName(t, n.TypeName)
				options = n.Params
			case *ast.AlterTypeStmt:
				if !tc.operator {
					t.Fatalf("unexpected ALTER statement for %s", body)
				}
				assertSyntheticName(t, n.TypeName)
				options = n.Options
			default:
				t.Fatalf("type root = %T", stmt)
			}
			if options == nil || len(options.Items) != 4 || options.Items[1] == options.Items[2] {
				t.Fatalf("type options = %#v", options)
			}
			assertSpan(t, sql, options, "subtype = integer")
			for i, spec := range []struct{ name, span string }{
				{"subtype", "subtype = integer"}, {"custom", "custom = NONE"}, {"custom", "custom = -2"}, {"flag", "flag"},
			} {
				d := options.Items[i].(*ast.DefElem)
				if d.Defname != spec.name || d.Location != -1 || d.Defnamespace != "" || d.Defaction != 0 {
					t.Fatalf("option %d = %#v", i, d)
				}
				assertSpan(t, sql, d, spec.span)
			}
			if arg := options.Items[0].(*ast.DefElem).Arg.(*ast.DataType); arg.Type == nil {
				t.Fatal("type option lost native type")
			}
			if arg := options.Items[1].(*ast.DefElem).Arg; tc.operator {
				if arg != nil {
					t.Fatalf("ALTER NONE argument = %#v", arg)
				}
			} else if arg.(*ast.String).Str != "none" {
				t.Fatalf("definition NONE argument = %#v", arg)
			}
			if options.Items[2].(*ast.DefElem).Arg.(*ast.Integer).Ival != -2 || options.Items[3].(*ast.DefElem).Arg != nil {
				t.Fatalf("numeric/bare type options = %#v", options)
			}
		})
	}
	t.Run("enum option Visitor and reuse", func(t *testing.T) {
		p := pgparser.New()
		stmt, err := p.ParseOneStmt("CREATE TYPE t AS ENUM ('old')")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreateEnumStmt)
		old := n.Vals
		stmt, err = p.ParseOneStmt("CREATE TYPE t AS ENUM ('new', 'next')")
		if err != nil {
			t.Fatal(err)
		}
		want := stmt.(*ast.CreateEnumStmt).Vals
		if old == want || n.Vals != old || old.Items[0].(*ast.String).Str != "old" {
			t.Fatal("parser reuse changed enum values")
		}
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Vals != want {
			t.Fatal("ENUM list Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE TYPE t AS ENUM ('x',)", "CREATE TYPE t AS RANGE ()", "ALTER TYPE t SET ()", "ALTER TYPE t ADD VALUE 'x' AFTER", "ALTER TYPE t RENAME VALUE 'x' TO"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid type statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE TYPE later"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestCollationConstructionAlignment(t *testing.T) {
	const target = `"Sçh"."Coll""ation"`
	const source = `"Src"."Cé"`
	assertSpan := func(t *testing.T, sql string, n ast.Node, want string) {
		t.Helper()
		if raw, err := n.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", n, raw, err, want)
		}
	}
	assertName := func(t *testing.T, sql string, name *ast.List, raw string, want ...string) {
		t.Helper()
		assertSpan(t, sql, name, raw)
		if len(name.Items) != len(want) {
			t.Fatalf("collation name = %#v", name)
		}
		for i, part := range name.Items {
			if part.(*ast.String).Str != want[i] {
				t.Fatalf("name part %d = %#v", i, part)
			}
			assertSpan(t, sql, part, strings.Split(raw, ".")[i])
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql)
		assertSpan(t, sql, n, body)
		restoreString(t, n)
		return n, sql
	}
	for _, guard := range []string{"", "IF NOT EXISTS "} {
		for _, tc := range []struct {
			clause string
			copied bool
		}{
			{clause: " (locale = 'é', locale = 'C', deterministic = false)"},
			{clause: " FROM " + source, copied: true},
		} {
			body := "CREATE COLLATION " + guard + target + tc.clause
			t.Run(body, func(t *testing.T) {
				stmt, sql := parse(t, body)
				n := stmt.(*ast.DefineStmt)
				assertName(t, sql, n.Defnames, target, "Sçh", `Coll"ation`)
				if n.Kind != ast.OBJECT_COLLATION || n.IfNotExists != (guard != "") || n.Args != nil || n.Oldstyle || n.Replace {
					t.Fatalf("collation fields = %#v", n)
				}
				if tc.copied {
					if len(n.Definition.Items) != 1 || n.Definition.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic FROM list = %#v", n.Definition)
					}
					d := n.Definition.Items[0].(*ast.DefElem)
					if d.Defname != "from" || d.Location != -1 || d.Defnamespace != "" || d.Defaction != 0 || d.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic FROM option = %#v", d)
					}
					if d.Arg == n.Defnames {
						t.Fatal("source and target names share a list")
					}
					assertName(t, sql, d.Arg.(*ast.List), source, "Src", "Cé")
					return
				}
				options := n.Definition.Items
				if len(options) != 3 || options[0] == options[1] {
					t.Fatalf("collation definition = %#v", n.Definition)
				}
				assertSpan(t, sql, n.Definition, "locale = 'é'")
				for i, want := range []string{"é", "C", "false"} {
					d := options[i].(*ast.DefElem)
					if d.Arg.(*ast.String).Str != want || d.Location != -1 {
						t.Fatalf("collation option %d = %#v", i, d)
					}
				}
			})
		}
	}
	t.Run("refresh and name Visitor replacement", func(t *testing.T) {
		stmt, sql := parse(t, "ALTER COLLATION "+target+" REFRESH VERSION")
		n := stmt.(*ast.AlterCollationStmt)
		assertName(t, sql, n.Collname, target, "Sçh", `Coll"ation`)
		old := n.Collname
		want := mustParseOne(t, "ALTER COLLATION later REFRESH VERSION").(*ast.AlterCollationStmt).Collname
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Collname != want {
			t.Fatal("collation name Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE COLLATION c FROM", "CREATE COLLATION IF NOT EXISTS c ()", "ALTER COLLATION c REFRESH"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid collation statement accepted")
			}
			if _, err := p.ParseOneStmt("CREATE COLLATION later FROM source"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestOperatorAggregateDefinitionConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, n ast.Node, want string) {
		t.Helper()
		if got, err := n.Span().Slice(sql); err != nil || got != want {
			t.Fatalf("%T span = %q/%v, want %q", n, got, err, want)
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := "/* é */ " + body
		n := mustParseOne(t, sql)
		assertSpan(t, sql, n, body)
		restoreString(t, n)
		return n, sql
	}
	const aggregate = `"Schéma"."Agg""é"`
	for _, tc := range []struct {
		args    string
		count   int
		direct  int64
		old     bool
		replace bool
	}{
		{args: "(*)", direct: -1},
		{args: "(integer, bigint)", count: 2, direct: -1, replace: true},
		{args: "(ORDER BY integer)", count: 1},
		{args: "(integer ORDER BY bigint)", count: 2, direct: 1},
		{old: true},
		{old: true, replace: true},
	} {
		prefix := "CREATE "
		if tc.replace {
			prefix += "OR REPLACE "
		}
		body := prefix + "AGGREGATE " + aggregate + tc.args + " (sfunc = NONE, stype = bigint)"
		t.Run(body, func(t *testing.T) {
			stmt, sql := parse(t, body)
			n := stmt.(*ast.DefineStmt)
			if n.Kind != ast.OBJECT_AGGREGATE || n.Oldstyle != tc.old || n.Replace != tc.replace || n.IfNotExists {
				t.Fatalf("aggregate flags = %#v", n)
			}
			assertSpan(t, sql, n.Defnames, aggregate)
			name := n.Defnames.Items
			if len(name) != 2 || name[0].(*ast.String).Str != "Schéma" || name[1].(*ast.String).Str != `Agg"é` {
				t.Fatalf("aggregate name = %#v", name)
			}
			assertSpan(t, sql, n.Definition, "sfunc = NONE")
			options := n.Definition.Items
			if len(options) != 2 || options[0].(*ast.DefElem).Arg.(*ast.String).Str != "none" || options[1].(*ast.DefElem).Arg.(*ast.DataType).Type == nil {
				t.Fatalf("aggregate definition = %#v", n.Definition)
			}
			if tc.old {
				if n.Args != nil {
					t.Fatalf("legacy aggregate args = %#v", n.Args)
				}
				return
			}
			assertSpan(t, sql, n.Args, tc.args)
			if len(n.Args.Items) != 2 || n.Args.Items[1].(*ast.Integer).Ival != tc.direct {
				t.Fatalf("aggregate args = %#v", n.Args)
			}
			if tc.count == 0 {
				if n.Args.Items[0] != nil {
					t.Fatalf("star aggregate args = %#v", n.Args)
				}
				return
			}
			args := n.Args.Items[0].(*ast.List).Items
			if len(args) != tc.count || (len(args) == 2 && args[0] == args[1]) {
				t.Fatalf("aggregate argument nodes = %#v", args)
			}
		})
	}
	const operator = `"Schéma".+`
	assertOperator := func(t *testing.T, name *ast.List) {
		t.Helper()
		if len(name.Items) != 2 || name.Items[0].(*ast.String).Str != "Schéma" || name.Items[1].(*ast.String).Str != "+" {
			t.Fatalf("operator name = %#v", name)
		}
	}
	t.Run("create operator definition", func(t *testing.T) {
		stmt, sql := parse(t, "CREATE OPERATOR "+operator+" (leftarg = integer, rightarg = NONE)")
		n := stmt.(*ast.DefineStmt)
		assertOperator(t, n.Defnames)
		assertSpan(t, sql, n.Defnames, operator)
		if n.Kind != ast.OBJECT_OPERATOR || n.Replace || n.Oldstyle || n.IfNotExists || n.Args != nil {
			t.Fatalf("operator definition = %#v", n)
		}
		if len(n.Definition.Items) != 2 || n.Definition.Items[1].(*ast.DefElem).Arg.(*ast.String).Str != "none" {
			t.Fatalf("operator NONE = %#v", n.Definition)
		}
	})
	for _, args := range []struct {
		sql     string
		missing int
	}{
		{"(integer, bigint)", -1}, {"(NONE, bigint)", 0}, {"(integer, NONE)", 1},
	} {
		t.Run(args.sql, func(t *testing.T) {
			stmt, sql := parse(t, "ALTER OPERATOR "+operator+args.sql+` SET ("hint" = select, "hint" = 'O''é', kind = integer, sortop = +, scale = -2, bare, missing = NONE)`)
			n := stmt.(*ast.AlterOperatorStmt)
			assertOperator(t, n.Opername.Objname)
			assertSpan(t, sql, n.Opername, operator+args.sql)
			assertSpan(t, sql, n.Opername.Objargs, args.sql)
			argNodes := n.Opername.Objargs.Items
			if len(argNodes) != 2 || n.Opername.ArgsUnspecified {
				t.Fatalf("operator arguments = %#v", n.Opername)
			}
			for i, arg := range argNodes {
				if i == args.missing {
					if arg != nil {
						t.Fatalf("missing argument = %#v", arg)
					}
					continue
				}
				if arg.(*ast.DataType).Type == nil || arg.Span() != loc.InvalidSpan() {
					t.Fatalf("operator argument = %#v", arg)
				}
			}
			options := n.Options.Items
			if len(options) != 7 || options[0] == options[1] {
				t.Fatalf("operator options = %#v", n.Options)
			}
			assertSpan(t, sql, n.Options, `"hint" = select`)
			for i, want := range []struct{ key, raw string }{
				{"hint", `"hint" = select`}, {"hint", `"hint" = 'O''é'`}, {"kind", "kind = integer"}, {"sortop", "sortop = +"},
				{"scale", "scale = -2"}, {"bare", "bare"}, {"missing", "missing = NONE"},
			} {
				d := options[i].(*ast.DefElem)
				assertSpan(t, sql, d, want.raw)
				if d.Defname != want.key || d.Location != -1 || d.Defnamespace != "" || d.Defaction != 0 {
					t.Fatalf("option %d = %#v", i, d)
				}
			}
			if options[0].(*ast.DefElem).Arg.(*ast.String).Str != "select" || options[1].(*ast.DefElem).Arg.(*ast.String).Str != "O'é" {
				t.Fatalf("string options = %#v", n.Options)
			}
			tp := options[2].(*ast.DefElem).Arg.(*ast.DataType)
			assertSpan(t, sql, tp, "integer")
			assertSpan(t, sql, tp.Type, "integer")
			op := options[3].(*ast.DefElem).Arg.(*ast.List)
			if len(op.Items) != 1 || op.Items[0].(*ast.String).Str != "+" || options[4].(*ast.DefElem).Arg.(*ast.Integer).Ival != -2 {
				t.Fatalf("operator/numeric options = %#v", n.Options)
			}
			if options[5].(*ast.DefElem).Arg != nil || options[6].(*ast.DefElem).Arg != nil {
				t.Fatalf("nil options = %#v", n.Options)
			}
		})
	}
	t.Run("operator Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER OPERATOR + (integer, integer) SET (bare)").(*ast.AlterOperatorStmt)
		old := n.Opername
		want := mustParseOne(t, "ALTER OPERATOR - (NONE, integer) SET (bare)").(*ast.AlterOperatorStmt).Opername
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return want, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if _, ok := n.Accept(v); !ok || n.Opername != want {
			t.Fatal("operator Visitor writeback lost")
		}
	})
	for _, sql := range []string{"CREATE AGGREGATE a (*) ()", "ALTER OPERATOR + (integer, integer) SET ()", "ALTER OPERATOR + (integer) SET (bare)"} {
		t.Run("invalid "+sql, func(t *testing.T) {
			p := pgparser.New()
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatal("invalid aggregate/operator statement accepted")
			} else if strings.Contains(sql, "(integer)") && !strings.Contains(err.Error(), "use NONE to denote") {
				t.Fatalf("missing operator argument diagnostic = %v", err)
			}
			if _, err := p.ParseOneStmt("CREATE AGGREGATE a (*) (sfunc = NONE)"); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestDefinitionOptionConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	type option struct {
		namespace, name, raw, argRaw, text, pgType string
	}
	for _, tc := range []struct {
		name, body string
		kind       ast.ObjectType
		options    []option
	}{
		{
			name: "definition arguments",
			body: `CREATE TYPE t (subtype = integer, custom = SeLeCt, custom = 'O''é', unset = NONE, flag)`,
			kind: ast.OBJECT_TYPE,
			options: []option{
				{name: "subtype", raw: "subtype = integer", argRaw: "integer", pgType: "int4"},
				{name: "custom", raw: "custom = SeLeCt", argRaw: "SeLeCt", text: "select"},
				{name: "custom", raw: "custom = 'O''é'", argRaw: "'O''é'", text: "O'é"},
				{name: "unset", raw: "unset = NONE", argRaw: "NONE", text: "none"},
				{name: "flag", raw: "flag"},
			},
		},
		{
			name: "old aggregate",
			body: `CREATE OR REPLACE AGGREGATE s.a (sfunc = NONE, stype = bigint)`,
			kind: ast.OBJECT_AGGREGATE,
			options: []option{
				{name: "sfunc", raw: "sfunc = NONE", argRaw: "NONE", text: "none"},
				{name: "stype", raw: "stype = bigint", argRaw: "bigint", pgType: "int8"},
			},
		},
		{
			name: "relation options",
			body: `CREATE INDEX i ON t (a) WITH (flag = FALSE, "Té".opt = NONE, "Té".bare, bare, flag = TRUE)`,
			options: []option{
				{name: "flag", raw: "flag = FALSE", argRaw: "FALSE", text: "false"},
				{namespace: "Té", name: "opt", raw: `"Té".opt = NONE`, argRaw: "NONE", text: "none"},
				{namespace: "Té", name: "bare", raw: `"Té".bare`},
				{name: "bare", raw: "bare"},
				{name: "flag", raw: "flag = TRUE", argRaw: "TRUE", text: "true"},
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			stmt, err := pgparser.New().ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			assertSpan(t, sql, stmt, tc.body)
			var list *ast.List
			if tc.kind == 0 {
				list = stmt.(*ast.CreateIndexStmt).WithOptions
			} else {
				n := stmt.(*ast.DefineStmt)
				old := tc.kind == ast.OBJECT_AGGREGATE
				if n.Kind != tc.kind || n.Oldstyle != old || n.Replace != old || n.IfNotExists || n.Args != nil {
					t.Fatalf("definition shape = %#v", n)
				}
				if old {
					if n.Defnames == nil || len(n.Defnames.Items) != 2 ||
						n.Defnames.Items[0].(*ast.String).Str != "s" || n.Defnames.Items[1].(*ast.String).Str != "a" {
						t.Fatalf("old aggregate name = %#v", n.Defnames)
					}
					assertSpan(t, sql, n.Defnames, "s.a")
				}
				list = n.Definition
			}
			if list == nil || len(list.Items) != len(tc.options) {
				t.Fatalf("options = %#v", list)
			}
			assertSpan(t, sql, list, tc.options[0].raw)
			for i, want := range tc.options {
				d := list.Items[i].(*ast.DefElem)
				if d.Defname != want.name || d.Defnamespace != want.namespace || d.Location != -1 || d.Defaction != 0 {
					t.Fatalf("option %d = %#v", i, d)
				}
				assertSpan(t, sql, d, want.raw)
				if want.argRaw == "" {
					if d.Arg != nil {
						t.Fatalf("bare option %d argument = %#v", i, d.Arg)
					}
					continue
				}
				if want.pgType != "" {
					arg := d.Arg.(*ast.DataType)
					tp := arg.Type.(*ast.SyntaxTypeName)
					if len(tp.FieldType.PGName) != 1 || tp.FieldType.PGName[0] != want.pgType {
						t.Fatalf("type argument %d = %#v", i, tp)
					}
					assertSpan(t, sql, tp, want.argRaw)
				} else if arg := d.Arg.(*ast.String); arg.Str != want.text {
					t.Fatalf("string argument %d = %q, want %q", i, arg.Str, want.text)
				}
				assertSpan(t, sql, d.Arg, want.argRaw)
			}
		})
	}
	t.Run("malformed option and reuse", func(t *testing.T) {
		const head = "/*é*/ CREATE INDEX i ON t (a)\nWITH "
		const valid = head + `(toast.opt = 'same', toast.opt = 'same')`
		const invalid = head + `(toast.opt = )`
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(valid)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreateIndexStmt)
		list := n.WithOptions
		if list == nil || len(list.Items) != 2 {
			t.Fatalf("duplicate options = %#v", list)
		}
		first, second := list.Items[0].(*ast.DefElem), list.Items[1].(*ast.DefElem)
		arg := first.Arg.(*ast.String)
		if first == second || arg == second.Arg || first.Span().End > second.Span().Start || list.Span() != first.Span() {
			t.Fatalf("duplicate option nodes or list span = %#v / %#v / %v", first, second, list.Span())
		}
		stmt, err = p.ParseOneStmt(invalid)
		var parseErr *pgparser.ParseError
		if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
			t.Fatalf("malformed option = %T / %v", stmt, err)
		}
		diagnostics := pgparser.ParseDiagnostics(err)
		if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ")" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
			t.Fatalf("malformed option diagnostic = %q/%v; %#v", raw, sliceErr, diagnostics)
		}
		stmt, err = p.ParseOneStmt(head + `(toast.opt = 'fresh')`)
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.CreateIndexStmt).WithOptions
		if fresh == nil || len(fresh.Items) != 1 || fresh == list || fresh.Items[0] == first || fresh.Items[0] == second ||
			n.WithOptions != list || len(list.Items) != 2 || list.Items[0] != first || list.Items[1] != second || first.Arg != arg || arg.Str != "same" {
			t.Fatal("parser reuse changed existing option pointers or values")
		}
		if freshArg := fresh.Items[0].(*ast.DefElem).Arg.(*ast.String); freshArg == arg || freshArg.Str != "fresh" {
			t.Fatalf("reused parser argument = %#v", freshArg)
		}
		assertSpan(t, valid, list, "toast.opt = 'same'")
		assertSpan(t, valid, arg, "'same'")
	})
}

func TestTypeNameArrayConstructionAlignment(t *testing.T) {
	spanOf := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			return loc.InvalidSpan()
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	sourceIdent := func(sql, raw, name string, quote lex.QuoteStyle) lex.Ident {
		return lex.Ident{Name: name, Raw: raw, Quote: quote, Span: spanOf(sql, raw)}
	}
	checkName := func(t *testing.T, tp *ast.SyntaxTypeName, span loc.Span, parts ...lex.Ident) {
		t.Helper()
		var names []string
		for _, part := range parts {
			names = append(names, part.Name)
		}
		if tp.Name.Span != span || !reflect.DeepEqual(tp.Name.Parts, parts) || !reflect.DeepEqual(tp.FieldType.PGName, names) {
			t.Fatalf("name = %#v / %q, want %v / %#v", tp.Name, tp.FieldType.PGName, span, parts)
		}
	}
	checkBounds := func(t *testing.T, sql string, tp *ast.SyntaxTypeName, want []int64, raw ...string) {
		t.Helper()
		if !reflect.DeepEqual(tp.FieldType.PGArrayBounds, want) || len(tp.ArrayBounds) != len(want) || (tp.ArrayBounds == nil) != (want == nil) {
			t.Fatalf("%q: bounds = %#v / %#v, want %v", sql, tp.ArrayBounds, tp.FieldType.PGArrayBounds, want)
		}
		for i, n := range want {
			bound := tp.ArrayBounds[i]
			if bound.Span != spanOf(sql, raw[i]) {
				t.Fatalf("%q: bound %d span = %v, want %q", sql, i, bound.Span, raw[i])
			}
			if n < 0 {
				if bound.Size != nil {
					t.Fatalf("%q: unsized bound %d = %#v", sql, i, bound.Size)
				}
				continue
			}
			sizeRaw := strings.Trim(raw[i], "[] ")
			start := bound.Span.Start + loc.ByteOffset(strings.Index(raw[i], sizeRaw))
			sizeSpan := loc.Span{Start: start, End: start + loc.ByteOffset(len(sizeRaw))}
			size, ok := bound.Size.(*ast.LiteralExpr)
			if !ok || size.Kind != pkast.LiteralInteger || size.GetValue() != n || size.Raw != sizeRaw || size.Span() != sizeSpan {
				t.Fatalf("%q: bound %d size = %#v, want %d at %v with raw %q", sql, i, bound.Size, n, sizeSpan, sizeRaw)
			}
		}
	}
	t.Run("generic names and ordered bounds", func(t *testing.T) {
		const qualified = `"Sçh" . "Ty""pe"`
		const typeSQL = qualified + "(2+1,4) [ ] [007][0]"
		const sql = "/*é*/ CREATE TABLE t (a MiXeD, b " + typeSQL + ")"
		stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
		plain := stmt.Columns[0].ColumnDefCore().Type.(*ast.SyntaxTypeName)
		part := sourceIdent(sql, "MiXeD", "mixed", lex.QuoteUnquoted)
		checkName(t, plain, part.Span, part)
		checkBounds(t, sql, plain, nil)
		if plain.Span() != part.Span || plain.Modifiers != nil || plain.FieldType.PGModifiers != nil {
			t.Fatalf("plain type span or modifiers = %#v", plain)
		}
		tp := stmt.Columns[1].ColumnDefCore().Type.(*ast.SyntaxTypeName)
		checkName(t, tp, spanOf(sql, qualified), sourceIdent(sql, `"Sçh"`, "Sçh", lex.QuoteDouble), sourceIdent(sql, `"Ty""pe"`, `Ty"pe`, lex.QuoteDouble))
		checkBounds(t, sql, tp, []int64{-1, 7, 0}, "[ ]", "[007]", "[0]")
		if tp.Span() != spanOf(sql, typeSQL) || len(tp.Modifiers) != 2 || tp.Modifiers[0].Span() != spanOf(sql, "2+1") || tp.Modifiers[1].Span() != spanOf(sql, "4") ||
			!reflect.DeepEqual(tp.FieldType.PGModifiers, []string{"2+1", "4"}) || tp.FieldType.Decimal != 4 {
			t.Fatalf("qualified type span or modifiers = %#v / %#v", tp, tp.FieldType)
		}
	})
	t.Run("ARRAY keyword and SETOF", func(t *testing.T) {
		for _, tc := range []struct {
			typeSQL string
			setOf   bool
			bounds  []int64
			raw     []string
		}{
			{"SeToF iNt [ 5 ][]", true, []int64{5, -1}, []string{"[ 5 ]", "[]"}},
			{"iNt ArRaY [ 007 ]", false, []int64{7}, []string{"[ 007 ]"}},
			{"SeToF iNt ArRaY [ 0 ]", true, []int64{0}, []string{"[ 0 ]"}},
			{"iNt ArRaY", false, []int64{-1}, []string{"ArRaY"}},
			{"SeToF iNt ArRaY", true, []int64{-1}, []string{"ArRaY"}},
		} {
			sql := "/*é*/ CREATE FUNCTION f() RETURNS " + tc.typeSQL + " LANGUAGE sql AS 'SELECT 1'"
			tp := mustParseOne(t, sql).(*ast.CreateFunctionStmt).Returns.(*ast.SyntaxTypeName)
			part := sourceIdent(sql, "iNt", "int4", lex.QuoteUnquoted)
			checkName(t, tp, part.Span, part)
			checkBounds(t, sql, tp, tc.bounds, tc.raw...)
			if tp.Span() != spanOf(sql, tc.typeSQL) || tp.SetOf != tc.setOf || tp.FieldType.PGSetOf != tc.setOf || tp.PercentType || tp.FieldType.PGPercentType {
				t.Fatalf("%q: type span or qualifiers = %#v / %#v", tc.typeSQL, tp, tp.FieldType)
			}
		}
	})
	t.Run("percent type source and synthetic names", func(t *testing.T) {
		const arg = `"Sçh"."Ta""ble".CoL%tYpE`
		const result = `SeToF "Óther".TaBle."Fi""eld"%TyPe`
		const sql = "/*é*/ CREATE FUNCTION f(x " + arg + ") RETURNS " + result + " LANGUAGE sql RETURN x"
		stmt := mustParseOne(t, sql).(*ast.CreateFunctionStmt)
		for _, tc := range []struct {
			tp                           *ast.SyntaxTypeName
			typeSQL, raw, name, rel, col string
			setOf                        bool
		}{
			{stmt.Params.Items[0].(*ast.FunctionParameter).ArgType.(*ast.SyntaxTypeName), arg, `"Sçh"`, "Sçh", `Ta"ble`, "col", false},
			{stmt.Returns.(*ast.SyntaxTypeName), result, `"Óther"`, "Óther", "table", `Fi"eld`, true},
		} {
			part := sourceIdent(sql, tc.raw, tc.name, lex.QuoteDouble)
			// AttributeNameList supplies decoded names with no source spans.
			checkName(t, tc.tp, part.Span, part, lex.Ident{Name: tc.rel, Span: loc.InvalidSpan()}, lex.Ident{Name: tc.col, Span: loc.InvalidSpan()})
			checkBounds(t, sql, tc.tp, nil)
			if tc.tp.Span() != spanOf(sql, tc.typeSQL) || !tc.tp.PercentType || !tc.tp.FieldType.PGPercentType || tc.tp.SetOf != tc.setOf || tc.tp.FieldType.PGSetOf != tc.setOf {
				t.Fatalf("%q: type span or qualifiers = %#v / %#v", tc.typeSQL, tc.tp, tc.tp.FieldType)
			}
		}
		const want = `CREATE FUNCTION "f"("x" "Sçh"."Ta""ble"."col"%TYPE) RETURNS SETOF "Óther"."table"."Fi""eld"%TYPE LANGUAGE "sql" RETURN "x"`
		if got := restoreString(t, stmt); got != want {
			t.Fatalf("Restore = %q, want %q", got, want)
		}
	})
	t.Run("modifier and bound errors with parser reuse", func(t *testing.T) {
		p := pgparser.New()
		parseType := func(sql string) *ast.SyntaxTypeName {
			t.Helper()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			return stmt.(*ast.CreateTableStmt).Columns[0].ColumnDefCore().Type.(*ast.SyntaxTypeName)
		}
		const original = `CREATE TABLE t (a app.widget(3)[7])`
		old := parseType(original)
		oldSize := old.ArrayBounds[0].Size
		const mods = `CREATE TABLE t (a widget(JSON_ARRAYAGG(1)), b app.widget(JSON_ARRAYAGG(2)))`
		stmt, err := p.ParseOneStmt(mods)
		if err != nil {
			t.Fatal(err)
		}
		for i, want := range []string{"JSON_ARRAYAGG(1)", "JSON_ARRAYAGG(2)"} {
			tp := stmt.(*ast.CreateTableStmt).Columns[i].ColumnDefCore().Type.(*ast.SyntaxTypeName)
			if !reflect.DeepEqual(tp.FieldType.PGModifiers, []string{want}) {
				t.Fatalf("modifier %d = %v, want %s", i, tp.FieldType.PGModifiers, want)
			}
		}
		if err := restoreTestdataStatement(stmt); err != nil {
			t.Fatal(err)
		}
		const badBound = `/*é*/ CREATE TABLE t (a widget ARRAY[-1])`
		stmt, err = p.ParseOneStmt(badBound)
		diags := pgparser.ParseDiagnostics(err)
		if stmt != nil || len(diags) != 1 || diags[0].Code != "42000" || diags[0].Span != spanOf(badBound, "-") {
			t.Fatalf("invalid bound = %T, %v; want one syntax diagnostic at '-'", stmt, err)
		}
		const later = `CREATE TABLE t (a app.widget(6)[8])`
		next := parseType(later)
		checkBounds(t, original, old, []int64{7}, "[7]")
		checkBounds(t, later, next, []int64{8}, "[8]")
		if old == next || old.FieldType == next.FieldType || old.ArrayBounds[0].Size != oldSize || next.ArrayBounds[0].Size == oldSize ||
			old.Modifiers[0] == next.Modifiers[0] || !reflect.DeepEqual(old.FieldType.PGModifiers, []string{"3"}) || !reflect.DeepEqual(next.FieldType.PGModifiers, []string{"6"}) {
			t.Fatal("parser reuse overwrote or shared type syntax or metadata")
		}
	})
}

func TestNumericDatetimeTypeConstructionAlignment(t *testing.T) {
	// These are the compatibility IDs in postgres/type.go, not PostgreSQL OIDs.
	const (
		typeFloat     byte = 4
		typeDouble    byte = 5
		typeTimestamp byte = 7
		typeDuration  byte = 11
		typeNumeric   byte = 0xf6
	)
	type modifier struct {
		source, raw, value string
		kind               pkast.LiteralKind
	}
	type typeCase struct {
		spelling, name string
		id             byte
		flen, scale    int
		keywords       []string
		pgModifiers    []string
		modifiers      []modifier
	}
	float25 := typeCase{
		spelling: "FLOAT(25)", name: "float8", id: typeDouble, flen: -1, scale: -1,
		keywords: []string{"FLOAT"}, modifiers: []modifier{{"25", "25", "25", pkast.LiteralInteger}},
	}
	stampTZ := typeCase{
		spelling: "TiMeStAmP(03) WITH TIME ZONE", name: "timestamptz", id: typeTimestamp, flen: 3, scale: -1,
		pgModifiers: []string{"3"}, modifiers: []modifier{{"03", "3", "3", pkast.LiteralInteger}},
	}
	spanAt := func(start int, raw string) loc.Span {
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkType := func(t *testing.T, tp *ast.SyntaxTypeName, start int, tc typeCase, suffix string, setOf bool) {
		t.Helper()
		ft := tp.FieldType
		if ft == nil || ft.Tp != tc.id || ft.Flen != tc.flen || ft.Decimal != tc.scale ||
			!reflect.DeepEqual(ft.PGName, []string{tc.name}) || !reflect.DeepEqual(ft.PGModifiers, tc.pgModifiers) {
			t.Fatalf("field for %s = %#v, want %s (id %d, length %d, scale %d, modifiers %#v)",
				tc.spelling, ft, tc.name, tc.id, tc.flen, tc.scale, tc.pgModifiers)
		}
		if ft.PGSetOf != setOf || tp.SetOf != setOf || ft.PGPercentType || tp.PercentType ||
			ft.PGInterval != "" || tp.IntervalFields != "" || tp.ModifiersAfterFields {
			t.Fatalf("type qualifiers = %#v, field = %#v", tp, ft)
		}
		typeSpan := spanAt(start, tc.spelling+suffix)
		if setOf {
			typeSpan.Start -= loc.ByteOffset(len("SETOF "))
		}
		validateSpan(t, "type", tp.Span(), typeSpan)
		if suffix == "" && (tp.ArrayBounds != nil || ft.PGArrayBounds != nil) {
			t.Fatalf("unexpected array bounds: %#v / %#v", tp.ArrayBounds, ft.PGArrayBounds)
		}
		if !reflect.DeepEqual(tp.Keywords, tc.keywords) {
			t.Fatalf("keywords = %#v, want %#v", tp.Keywords, tc.keywords)
		}
		if tc.keywords == nil {
			nameSpan := spanAt(start, tc.spelling)
			wantParts := []lex.Ident{{Name: tc.name, Raw: tc.spelling, Span: nameSpan}}
			if !reflect.DeepEqual(tp.Name.Parts, wantParts) {
				t.Fatalf("name parts = %#v, want %#v", tp.Name.Parts, wantParts)
			}
			validateSpan(t, "name", tp.Name.Span, nameSpan)
		} else if !reflect.DeepEqual(tp.Name, ast.QualifiedName{}) {
			t.Fatalf("explicit FLOAT name = %#v, want zero value", tp.Name)
		}
		if len(tp.Modifiers) != len(tc.modifiers) || (tp.Modifiers == nil) != (tc.modifiers == nil) {
			t.Fatalf("syntax modifiers = %#v, want %#v", tp.Modifiers, tc.modifiers)
		}
		for i, want := range tc.modifiers {
			expr := tp.Modifiers[i]
			validateSpan(t, "modifier", expr.Span(), spanAt(start+strings.Index(tc.spelling, want.source), want.source))
			if want.kind == pkast.LiteralUnknown {
				if _, ok := expr.(*ast.BinaryOperationExpr); !ok {
					t.Fatalf("modifier %d = %T, want binary expression", i, expr)
				}
			} else if lit, ok := expr.(*ast.LiteralExpr); !ok || lit.Kind != want.kind || lit.Raw != want.raw || lit.Value != want.value {
				t.Fatalf("modifier %d = %#v, want %#v", i, expr, want)
			}
			if got := restoreNode(t, expr); got != want.value {
				t.Fatalf("modifier %d restored to %q, want %q", i, got, want.value)
			}
		}
	}

	const prefix = "/*é*/ CREATE TABLE t (x "
	for _, tc := range []typeCase{
		{spelling: "DECIMAL", name: "numeric", id: typeNumeric, flen: -1, scale: -1},
		{spelling: "dEc", name: "numeric", id: typeNumeric, flen: -1, scale: -1},
		{spelling: "NuMeRiC", name: "numeric", id: typeNumeric, flen: -1, scale: -1},
		{spelling: "DECIMAL(09, -2)", name: "numeric", id: typeNumeric, flen: 9, scale: -1,
			pgModifiers: []string{"9", "-2"}, modifiers: []modifier{{"09", "09", "9", pkast.LiteralInteger}, {"-2", "", "-2", pkast.LiteralInteger}}},
		{spelling: "DEC(2+1, 04, 05)", name: "numeric", id: typeNumeric, flen: -1, scale: 5,
			pgModifiers: []string{"2+1", "4", "5"}, modifiers: []modifier{{"2+1", "", "2+1", pkast.LiteralUnknown}, {"04", "04", "4", pkast.LiteralInteger}, {"05", "05", "5", pkast.LiteralInteger}}},
		{spelling: "NUMERIC(0, 2)", name: "numeric", id: typeNumeric, flen: 0, scale: 2,
			pgModifiers: []string{"0", "2"}, modifiers: []modifier{{"0", "0", "0", pkast.LiteralInteger}, {"2", "2", "2", pkast.LiteralInteger}}},
		{spelling: "NUMERIC(9223372036854775808)", name: "numeric", id: typeNumeric, flen: -1, scale: -1,
			pgModifiers: []string{"9223372036854775808"}, modifiers: []modifier{{"9223372036854775808", "9223372036854775808", "9223372036854775808", pkast.LiteralFloat}}},
		{spelling: "FLOAT", name: "float8", id: typeDouble, flen: -1, scale: -1},
		{spelling: "FLOAT(0)", name: "float4", id: typeFloat, flen: -1, scale: -1,
			keywords: []string{"FLOAT"}, modifiers: []modifier{{"0", "0", "0", pkast.LiteralInteger}}},
		{spelling: "FLOAT(0x18)", name: "float4", id: typeFloat, flen: -1, scale: -1,
			keywords: []string{"FLOAT"}, modifiers: []modifier{{"0x18", "0x18", "24", pkast.LiteralInteger}}},
		float25,
		{spelling: "FLOAT(53)", name: "float8", id: typeDouble, flen: -1, scale: -1,
			keywords: []string{"FLOAT"}, modifiers: []modifier{{"53", "53", "53", pkast.LiteralInteger}}},
		{spelling: "FLOAT(54)", name: "float8", id: typeDouble, flen: -1, scale: -1,
			keywords: []string{"FLOAT"}, modifiers: []modifier{{"54", "54", "54", pkast.LiteralInteger}}},
		{spelling: "FLOAT(9223372036854775807)", name: "float8", id: typeDouble, flen: -1, scale: -1,
			keywords: []string{"FLOAT"}, modifiers: []modifier{{"9223372036854775807", "9223372036854775807", "9223372036854775807", pkast.LiteralInteger}}},
		{spelling: "TIMESTAMP", name: "timestamp", id: typeTimestamp, flen: -1, scale: -1},
		{spelling: "TIMESTAMP WITHOUT TIME ZONE", name: "timestamp", id: typeTimestamp, flen: -1, scale: -1},
		{spelling: "TIMESTAMP WITH TIME ZONE", name: "timestamptz", id: typeTimestamp, flen: -1, scale: -1},
		{spelling: "TIMESTAMP(0)", name: "timestamp", id: typeTimestamp, flen: 0, scale: -1,
			pgModifiers: []string{"0"}, modifiers: []modifier{{"0", "0", "0", pkast.LiteralInteger}}},
		{spelling: "TIMESTAMP(7) WITHOUT TIME ZONE", name: "timestamp", id: typeTimestamp, flen: 7, scale: -1,
			pgModifiers: []string{"7"}, modifiers: []modifier{{"7", "7", "7", pkast.LiteralInteger}}},
		stampTZ,
		{spelling: "TIME", name: "time", id: typeDuration, flen: -1, scale: -1},
		{spelling: "TIME WITHOUT TIME ZONE", name: "time", id: typeDuration, flen: -1, scale: -1},
		{spelling: "TIME WITH TIME ZONE", name: "timetz", id: typeDuration, flen: -1, scale: -1},
		{spelling: "TIME(0)", name: "time", id: typeDuration, flen: 0, scale: -1,
			pgModifiers: []string{"0"}, modifiers: []modifier{{"0", "0", "0", pkast.LiteralInteger}}},
		{spelling: "TIME(07) WITHOUT TIME ZONE", name: "time", id: typeDuration, flen: 7, scale: -1,
			pgModifiers: []string{"7"}, modifiers: []modifier{{"07", "7", "7", pkast.LiteralInteger}}},
		{spelling: "TIME(06) WITH /*tz*/ TIME ZONE", name: "timetz", id: typeDuration, flen: 6, scale: -1,
			pgModifiers: []string{"6"}, modifiers: []modifier{{"06", "6", "6", pkast.LiteralInteger}}},
	} {
		t.Run(tc.spelling, func(t *testing.T) {
			stmt := mustParseOne(t, prefix+tc.spelling+")").(*ast.CreateTableStmt)
			tp := stmt.Columns[0].ColumnDefCore().Type.(*ast.SyntaxTypeName)
			checkType(t, tp, len(prefix), tc, "", false)
		})
	}
	t.Run("typed string casts", func(t *testing.T) {
		sql := "/*é*/ SELECT " + float25.spelling + " '1', " + stampTZ.spelling + " '2000-01-01'"
		stmt := mustParseSelect(t, sql)
		for i, tc := range []typeCase{float25, stampTZ} {
			cast := stmt.Fields.Items[i].Expr.(*ast.FuncCastExpr)
			checkType(t, cast.Tp.(*ast.SyntaxTypeName), strings.Index(sql, tc.spelling), tc, "", false)
		}
	})
	t.Run("setof datetime array", func(t *testing.T) {
		const head = "/*é*/ CREATE FUNCTION f() RETURNS SETOF "
		const bounds = "[][07][0]"
		stmt := mustParseOne(t, head+stampTZ.spelling+bounds+" LANGUAGE SQL AS 'SELECT 1'").(*ast.CreateFunctionStmt)
		tp := stmt.Returns.(*ast.SyntaxTypeName)
		checkType(t, tp, len(head), stampTZ, bounds, true)
		if !reflect.DeepEqual(tp.FieldType.PGArrayBounds, []int64{-1, 7, 0}) || len(tp.ArrayBounds) != 3 || tp.ArrayBounds[0].Size != nil {
			t.Fatalf("array bounds = %#v / %#v", tp.FieldType.PGArrayBounds, tp.ArrayBounds)
		}
		start := len(head) + len(stampTZ.spelling)
		for i, want := range []struct{ raw, size string }{{"[]", ""}, {"[07]", "7"}, {"[0]", "0"}} {
			bound := tp.ArrayBounds[i]
			validateSpan(t, "array bound", bound.Span, spanAt(start, want.raw))
			if want.size != "" {
				literal := bound.Size.(*ast.LiteralExpr)
				digits := strings.Trim(want.raw, "[]")
				if literal.Kind != pkast.LiteralInteger || literal.Raw != digits || literal.Value != want.size {
					t.Fatalf("array bound size = %#v", literal)
				}
				validateSpan(t, "array bound size", literal.Span(), spanAt(start+1, digits))
			}
			start += len(want.raw)
		}
		if got := restoreNode(t, tp); got != `SETOF "timestamptz"(3)[][7][0]` {
			t.Fatalf("restored datetime array = %q", got)
		}
	})

	type diagnosticCase struct{ through, token, message string }
	checkDiagnostics := func(t *testing.T, sql string, err error, wants []diagnosticCase) {
		t.Helper()
		diagnostics := pgparser.ParseDiagnostics(err)
		if len(diagnostics) != len(wants) {
			t.Fatalf("got %d diagnostics, want %d: %v", len(diagnostics), len(wants), err)
		}
		for i, want := range wants {
			diag := diagnostics[i]
			if diag.Code != "42000" || diag.Message != want.message {
				t.Fatalf("diagnostic %d = %s %q, want 42000 %q", i, diag.Code, diag.Message, want.message)
			}
			end := strings.Index(sql, want.through) + len(want.through)
			validateSpan(t, "diagnostic", diag.Span, spanAt(end-len(want.token), want.token))
			var parseErr *pgparser.ParseError
			if !errors.As(diag.Cause, &parseErr) || parseErr.Position != end {
				t.Fatalf("diagnostic %d cause = %#v, want ParseError at byte %d", i, diag.Cause, end)
			}
		}
	}
	for _, tc := range []struct{ spelling, through, token, near string }{
		{"FLOAT(-1)", "FLOAT(-", "-", `"TABLE t (x FLOAT(-1))"`},
		{"FLOAT(1.5)", "FLOAT(1.5", "1.5", `"TABLE t (x FLOAT(1.5))"`},
		{"FLOAT(9223372036854775808)", "FLOAT(9223372036854775808", "9223372036854775808", `"9223372036854775808))"`},
		{"TIMESTAMP(-1) WITH TIME ZONE", "TIMESTAMP(-", "-", `"t (x TIMESTAMP(-1) WITH TIME ZON"`},
		{"TIME(1.5) WITHOUT TIME ZONE", "TIME(1.5", "1.5", `"TABLE t (x TIME(1.5) WITHOUT TIME Z"`},
		{"TIME(9223372036854775808)", "TIME(9223372036854775808", "9223372036854775808", `"9223372036854775808))"`},
	} {
		t.Run("invalid "+tc.spelling, func(t *testing.T) {
			sql := prefix + tc.spelling + ")"
			stmt, err := pgparser.New().ParseOneStmt(sql)
			if stmt != nil {
				t.Fatalf("invalid precision returned %T", stmt)
			}
			checkDiagnostics(t, sql, err, []diagnosticCase{{tc.through, tc.token, "syntax error at line 1 near " + tc.near}})
		})
	}
	t.Run("modifier diagnostics continue in order", func(t *testing.T) {
		const modifiers = "/*é*/ CREATE TABLE t (a DECIMAL(2, JSON_ARRAYAGG(1)), b DEC(JSON_ARRAYAGG(2)), c NUMERIC(JSON_ARRAYAGG(3)))"
		const sql = modifiers + "; SELECT 1;\nCREATE TABLE u (x FLOAT(-1))"
		p := pgparser.New()
		if err := restoreTestdataStatement(mustParseOne(t, modifiers)); err != nil {
			t.Fatal(err)
		}
		stmts, err := p.Parse(sql)
		if stmts != nil {
			t.Fatalf("failed batch returned %d statements", len(stmts))
		}
		checkDiagnostics(t, sql, err, []diagnosticCase{
			{"FLOAT(-", "-", `syntax error at line 2 near "TABLE u (x FLOAT(-1))"`},
		})
		stmt, err := p.ParseOneStmt(prefix + float25.spelling + ")")
		if err != nil {
			t.Fatal(err)
		}
		tp := stmt.(*ast.CreateTableStmt).Columns[0].ColumnDefCore().Type.(*ast.SyntaxTypeName)
		checkType(t, tp, len(prefix), float25, "", false)
	})
}

func TestCharacterBitTypeConstructionAlignment(t *testing.T) {
	// These are compatibility IDs from postgres/type.go.
	const (
		typeVarchar byte = 15
		typeBit     byte = 16
		typeString  byte = 0xfe
	)
	type modifier struct {
		source, raw, text string
		binary            bool
	}
	type typeCase struct {
		spelling, name string
		id             byte
		flen           int
		modifiers      []modifier
	}
	spanAt := func(start int, raw string) loc.Span {
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkType := func(t *testing.T, tp *ast.SyntaxTypeName, start int, tc typeCase) {
		t.Helper()
		var pgModifiers []string
		for _, mod := range tc.modifiers {
			pgModifiers = append(pgModifiers, mod.text)
		}
		ft := tp.FieldType
		if ft == nil || ft.Tp != tc.id || ft.Flen != tc.flen || ft.Decimal != -1 ||
			!reflect.DeepEqual(ft.PGName, []string{tc.name}) || !reflect.DeepEqual(ft.PGModifiers, pgModifiers) {
			t.Fatalf("field for %s = %#v, want %s (id %d, length %d, scale -1, modifiers %#v)",
				tc.spelling, ft, tc.name, tc.id, tc.flen, pgModifiers)
		}
		if tp.Keywords != nil || tp.ArrayBounds != nil || ft.PGArrayBounds != nil || tp.SetOf || ft.PGSetOf ||
			tp.PercentType || ft.PGPercentType || tp.IntervalFields != "" || ft.PGInterval != "" || tp.ModifiersAfterFields {
			t.Fatalf("unexpected type qualifiers: %#v / %#v", tp, ft)
		}
		typeSpan := spanAt(start, tc.spelling)
		validateSpan(t, "type", tp.Span(), typeSpan)
		validateSpan(t, "name", tp.Name.Span, typeSpan)
		wantParts := []lex.Ident{{Name: tc.name, Raw: tc.spelling, Span: typeSpan}}
		if !reflect.DeepEqual(tp.Name.Parts, wantParts) {
			t.Fatalf("name = %#v, want %#v", tp.Name.Parts, wantParts)
		}
		if len(tp.Modifiers) != len(tc.modifiers) || (tp.Modifiers == nil) != (tc.modifiers == nil) {
			t.Fatalf("syntax modifiers = %#v, want %#v", tp.Modifiers, tc.modifiers)
		}
		for i, want := range tc.modifiers {
			expr := tp.Modifiers[i]
			wantSpan := loc.InvalidSpan()
			if want.source != "" {
				wantSpan = spanAt(start+strings.Index(tc.spelling, want.source), want.source)
			}
			validateSpan(t, "modifier", expr.Span(), wantSpan)
			if want.binary {
				if _, ok := expr.(*ast.BinaryOperationExpr); !ok {
					t.Fatalf("modifier %d = %T, want binary expression", i, expr)
				}
			} else if lit, ok := expr.(*ast.LiteralExpr); !ok || lit.Kind != pkast.LiteralInteger ||
				lit.Raw != want.raw || lit.Value != want.text {
				t.Fatalf("modifier %d = %#v, want integer with Raw %q and Value %q", i, expr, want.raw, want.text)
			}
		}
		wantRestore := `"` + tc.name + `"`
		if len(pgModifiers) != 0 {
			wantRestore += "(" + strings.Join(pgModifiers, ", ") + ")"
		}
		if got := restoreNode(t, tp); got != wantRestore {
			t.Fatalf("restored type = %q, want %q", got, wantRestore)
		}
	}

	const tablePrefix = "/*é*/ CREATE TABLE t (x "
	const selectPrefix = "/*é*/ SELECT "
	checkBoth := func(t *testing.T, tc typeCase) {
		t.Helper()
		table := mustParseOne(t, tablePrefix+tc.spelling+")").(*ast.CreateTableStmt)
		columnType := table.Columns[0].ColumnDefCore().Type.(*ast.SyntaxTypeName)
		checkType(t, columnType, len(tablePrefix), tc)

		query := mustParseSelect(t, selectPrefix+tc.spelling+" '01'")
		cast := query.Fields.Items[0].Expr.(*ast.FuncCastExpr)
		checkType(t, cast.Tp.(*ast.SyntaxTypeName), len(selectPrefix), tc)
		validateSpan(t, "typed string", cast.Span(), spanAt(len(selectPrefix), tc.spelling+" '01'"))
	}
	for _, tc := range []struct {
		spelling, name string
		id             byte
	}{
		{"ChArAcTeR", "bpchar", typeString},
		{"CHARACTER VARYING", "varchar", typeVarchar},
		{"CHAR", "bpchar", typeString},
		{"CHAR VARYING", "varchar", typeVarchar},
		{"NATIONAL CHARACTER", "bpchar", typeString},
		{"NATIONAL /*type*/ CHARACTER VARYING", "varchar", typeVarchar},
		{"NATIONAL CHAR", "bpchar", typeString},
		{"NATIONAL CHAR VARYING", "varchar", typeVarchar},
		{"NCHAR", "bpchar", typeString},
		{"nchar varying", "varchar", typeVarchar},
	} {
		t.Run(tc.spelling, func(t *testing.T) {
			checkBoth(t, typeCase{spelling: tc.spelling, name: tc.name, id: tc.id, flen: -1})
			checkBoth(t, typeCase{
				spelling: tc.spelling + " ( /*length*/ 0x07 )", name: tc.name, id: tc.id, flen: 7,
				modifiers: []modifier{{source: "0x07", raw: "7", text: "7"}},
			})
		})
	}
	bareBit := typeCase{spelling: "BIT", name: "bit", id: typeBit, flen: 1,
		modifiers: []modifier{{raw: "1", text: "1"}}}
	for _, tc := range []typeCase{
		bareBit,
		{spelling: "BIT VARYING", name: "varbit", id: typeBit, flen: -1},
		{spelling: "BIT VARYING(0)", name: "varbit", id: typeBit, flen: 0,
			modifiers: []modifier{{source: "0", raw: "0", text: "0"}}},
		{spelling: "BIT(07, -2)", name: "bit", id: typeBit, flen: 7,
			modifiers: []modifier{{source: "07", raw: "07", text: "7"}, {source: "-2", text: "-2"}}},
		{spelling: "BiT VaRyInG(2+1, 04)", name: "varbit", id: typeBit, flen: -1,
			modifiers: []modifier{{source: "2+1", text: "2+1", binary: true}, {source: "04", raw: "04", text: "4"}}},
		{spelling: "BIT VARYING(-2)", name: "varbit", id: typeBit, flen: -1,
			modifiers: []modifier{{source: "-2", text: "-2"}}},
	} {
		t.Run(tc.spelling, func(t *testing.T) { checkBoth(t, tc) })
	}

	type diagnosticCase struct{ through, token, message string }
	checkDiagnostics := func(t *testing.T, sql string, err error, wants []diagnosticCase) {
		t.Helper()
		diagnostics := pgparser.ParseDiagnostics(err)
		if len(diagnostics) != len(wants) {
			t.Fatalf("got %d diagnostics, want %d: %v", len(diagnostics), len(wants), err)
		}
		for i, want := range wants {
			diag := diagnostics[i]
			if diag.Code != "42000" || diag.Message != want.message {
				t.Fatalf("diagnostic %d = %s %q, want 42000 %q", i, diag.Code, diag.Message, want.message)
			}
			end := strings.Index(sql, want.through) + len(want.through)
			validateSpan(t, "diagnostic", diag.Span, spanAt(end-len(want.token), want.token))
			var parseErr *pgparser.ParseError
			if !errors.As(diag.Cause, &parseErr) || parseErr.Position != end {
				t.Fatalf("diagnostic %d cause = %#v, want ParseError at byte %d", i, diag.Cause, end)
			}
		}
	}
	for _, tc := range []struct {
		name, sql string
		want      diagnosticCase
	}{
		{"signed length", tablePrefix + "CHAR(-1))",
			diagnosticCase{"CHAR(-", "-", `syntax error at line 1 near "TABLE t (x CHAR(-1))"`}},
		{"fractional constant length", selectPrefix + "NATIONAL CHAR VARYING(1.5) 'x'",
			diagnosticCase{"VARYING(1.5", "1.5", `syntax error at line 1 near "CHAR VARYING(1.5) 'x'"`}},
		{"overflowing length", tablePrefix + "NCHAR(9223372036854775808))",
			diagnosticCase{
				through: "NCHAR(9223372036854775808", token: "9223372036854775808",
				message: `syntax error at line 1 near "9223372036854775808))"`,
			}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, err := pgparser.New().ParseOneStmt(tc.sql)
			if stmt != nil {
				t.Fatalf("invalid length returned %T", stmt)
			}
			checkDiagnostics(t, tc.sql, err, []diagnosticCase{tc.want})
		})
	}
	t.Run("modifier diagnostics and parser reuse", func(t *testing.T) {
		const table = "/*é*/ CREATE TABLE t (a BIT(02, JSON_ARRAYAGG(1), JSON_ARRAYAGG(9)))"
		const cast = "SELECT BIT VARYING(JSON_ARRAYAGG(2)) '01'"
		const sql = table + "; " + cast + ";\nCREATE TABLE u (x NCHAR(-1))"
		p := pgparser.New()
		for _, statement := range []string{table, cast} {
			if err := restoreTestdataStatement(mustParseOne(t, statement)); err != nil {
				t.Fatal(err)
			}
		}
		stmts, err := p.Parse(sql)
		if stmts != nil {
			t.Fatalf("failed batch returned %d statements", len(stmts))
		}
		checkDiagnostics(t, sql, err, []diagnosticCase{
			{"NCHAR(-", "-", `syntax error at line 2 near "TABLE u (x NCHAR(-1))"`},
		})

		const validSQL = selectPrefix + "BIT '01', CHAR(0) 'x'"
		stmt, err := p.ParseOneStmt(validSQL)
		if err != nil {
			t.Fatal(err)
		}
		zeroChar := typeCase{spelling: "CHAR(0)", name: "bpchar", id: typeString, flen: 0,
			modifiers: []modifier{{source: "0", raw: "0", text: "0"}}}
		for i, tc := range []typeCase{bareBit, zeroChar} {
			cast := stmt.(*ast.SelectStmt).Fields.Items[i].Expr.(*ast.FuncCastExpr)
			checkType(t, cast.Tp.(*ast.SyntaxTypeName), strings.Index(validSQL, tc.spelling), tc)
		}
	})
}

func TestRoutineDropTargetConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := "/*é*/ " + body
		stmt := mustParseOne(t, sql)
		assertSpan(t, sql, stmt, body)
		return stmt, sql
	}
	restoreErr := func(node ast.Node) error {
		return node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{}))
	}
	assertNames := func(t *testing.T, names []*ast.TableName, want [][]string) {
		t.Helper()
		if len(names) != len(want) {
			t.Fatalf("target count = %d, want %d", len(names), len(want))
		}
		for i, name := range names {
			if name == nil || len(name.Name.Parts) != len(want[i]) {
				t.Fatalf("target %d = %#v, want %q", i, name, want[i])
			}
			for j, part := range name.Name.Parts {
				if part != (lex.Ident{Name: want[i][j]}) {
					t.Fatalf("target %d part %d = %#v, want synthetic name %q", i, j, part, want[i][j])
				}
			}
		}
	}
	assertTypes := func(t *testing.T, sql string, args *ast.List, want []string) {
		t.Helper()
		if args == nil || len(args.Items) != len(want) || args.Span() != loc.InvalidSpan() {
			t.Fatalf("synthetic signature list = %#v, want %q", args, want)
		}
		for i, item := range args.Items {
			if param, ok := item.(*ast.FunctionParameter); ok {
				item = param.ArgType
			}
			tp, ok := item.(ast.TypeNode)
			if !ok || tp.TypeCore() == nil {
				t.Fatalf("signature slot %d = %#v", i, item)
			}
			assertSpan(t, sql, tp, want[i])
		}
	}
	for _, tc := range []struct {
		name, body, restored string
		procedure, missing   bool
		behavior             ast.DropBehavior
		names, args          [][]string
	}{
		{
			name: "function mixed signatures",
			body: `DROP FUNCTION "Schéma"."F""é"(IN x integer, OUT y text), ` +
				`empty(), authorization, "Schéma"."Bare", plain RESTRICT`,
			restored: `DROP FUNCTION "Schéma"."F""é"(IN "x" INTEGER, OUT "y" "text"), "empty"(), "authorization", "Schéma"."Bare", "plain"`,
			behavior: ast.DROP_RESTRICT,
			names:    [][]string{{"Schéma", `F"é`}, {"empty"}, {"authorization"}, {"Schéma", "Bare"}, {"plain"}},
			args:     [][]string{{"integer", "text"}, {}, nil, nil, nil},
		},
		{
			name:     "function if exists without signatures",
			body:     `DROP FUNCTION IF EXISTS plain, "Schéma"."Bare" CASCADE`,
			restored: `DROP FUNCTION IF EXISTS "plain", "Schéma"."Bare" CASCADE`,
			missing:  true,
			behavior: ast.DROP_CASCADE,
			names:    [][]string{{"plain"}, {"Schéma", "Bare"}},
		},
		{
			name: "procedure empty signature", body: "DROP PROCEDURE p()", restored: `DROP PROCEDURE "p"()`,
			procedure: true, behavior: ast.DROP_RESTRICT, names: [][]string{{"p"}}, args: [][]string{{}},
		},
		{
			name: "procedure if exists", body: "DROP PROCEDURE IF EXISTS p(OUT x text), q CASCADE",
			restored:  `DROP PROCEDURE IF EXISTS "p"(OUT "x" "text"), "q" CASCADE`,
			procedure: true, missing: true, behavior: ast.DROP_CASCADE,
			names: [][]string{{"p"}, {"q"}}, args: [][]string{{"text"}, nil},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, sql := parse(t, tc.body)
			var name *ast.TableName
			var names []*ast.TableName
			var args []*ast.List
			var missing bool
			var behavior ast.DropBehavior
			if tc.procedure {
				n := stmt.(*ast.DropProcedureStmt)
				name, names, args, missing, behavior = n.Name, n.Names, n.Arguments, n.IfExists, n.Behavior
			} else {
				n := stmt.(*ast.DropFunctionStmt)
				name, names, args, missing, behavior = n.Name, n.Names, n.Arguments, n.IfExists, n.Behavior
			}
			assertNames(t, names, tc.names)
			if name != names[0] || missing != tc.missing || behavior != tc.behavior {
				t.Fatalf("routine drop fields = %#v", stmt)
			}
			if len(args) != len(tc.args) || (args == nil) != (tc.args == nil) {
				t.Fatalf("routine signature slots = %#v", args)
			}
			for i, want := range tc.args {
				if want == nil {
					if args[i] != nil {
						t.Fatalf("omitted signature %d = %#v", i, args[i])
					}
					continue
				}
				assertTypes(t, sql, args[i], want)
			}
			if args == nil && name.Span() != loc.InvalidSpan() {
				t.Fatalf("unsigned routine name span = %v", name.Span())
			}
			if got := restoreString(t, stmt); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body string
		kind       ast.ObjectType
		behavior   ast.DropBehavior
		missing    bool
		names      [][]string
	}{
		{
			name: "routine names", body: `DROP ROUTINE "Schéma".r(integer), bare CASCADE`,
			kind: ast.OBJECT_ROUTINE, behavior: ast.DROP_CASCADE, names: [][]string{{"Schéma", "r"}, {"bare"}},
		},
		{
			name: "routine if exists", body: "DROP ROUTINE IF EXISTS r() RESTRICT",
			kind: ast.OBJECT_ROUTINE, missing: true, names: [][]string{{"r"}},
		},
		{
			name: "aggregate signed targets", body: `DROP AGGREGATE a(*), plain(integer), "Schéma"."Keep"(text) RESTRICT`,
			kind: ast.OBJECT_AGGREGATE,
		},
		{
			name: "aggregate if exists with signature", body: "DROP AGGREGATE IF EXISTS a(integer ORDER BY text) CASCADE",
			kind: ast.OBJECT_AGGREGATE, missing: true, behavior: ast.DROP_CASCADE,
		},
		{
			name: "operator targets", body: `DROP OPERATOR "Schéma".+ (integer, text), - (NONE, integer)`,
			kind: ast.OBJECT_OPERATOR,
		},
		{
			name: "operator if exists", body: "DROP OPERATOR IF EXISTS + (integer, NONE) CASCADE",
			kind: ast.OBJECT_OPERATOR, missing: true, behavior: ast.DROP_CASCADE,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, _ := parse(t, tc.body)
			n := stmt.(*ast.DropStmt)
			if n.RemoveType != int(tc.kind) || n.Behavior != int(tc.behavior) || n.Missing_ok != tc.missing || n.Concurrent {
				t.Fatalf("generic drop fields = %#v", n)
			}
			if tc.names == nil && n.Objects != nil {
				t.Fatalf("generic drop objects = %#v, want nil", n.Objects)
			}
			assertNames(t, n.Objects, tc.names)
			restoreString(t, n)
			seen, targets := 0, 0
			v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if _, ok := node.(*ast.TableName); ok {
					if seen >= len(n.Objects) || node != n.Objects[seen] {
						t.Fatalf("unexpected generic drop child %d: %T", seen, node)
					}
					seen++
				}
				if _, ok := node.(*ast.ObjectWithArgs); ok {
					if targets >= len(n.TargetNodes.Items) || node != n.TargetNodes.Items[targets] {
						t.Fatalf("unexpected generic drop signature %d: %T", targets, node)
					}
					targets++
				}
				return node
			}}
			if _, ok := n.Accept(v); !ok || seen != len(n.Objects) || targets == 0 || targets != len(n.TargetNodes.Items) {
				t.Fatalf("generic drop Visitor = %d names, %d signatures/%v", seen, targets, ok)
			}
		})
	}
	for _, tc := range []struct {
		target, nameSpan string
		unspecified      bool
	}{
		{target: `"Schéma"."Bare"`, nameSpan: `."Bare"`, unspecified: true},
		{target: `"Schéma"."Bare"()`, nameSpan: `"Schéma"."Bare"`},
	} {
		t.Run("function signature "+tc.target, func(t *testing.T) {
			stmt, sql := parse(t, "ALTER FUNCTION "+tc.target+" RENAME TO later")
			o := stmt.(*ast.RenameStmt).Object.(*ast.ObjectWithArgs)
			assertSpan(t, sql, o, tc.target)
			assertSpan(t, sql, o.Objname, tc.nameSpan)
			if o.ArgsUnspecified != tc.unspecified || o.Objargs != nil {
				t.Fatalf("function signature = %#v", o)
			}
		})
	}
	for _, argSQL := range []string{"(*)", "(integer ORDER BY text)"} {
		t.Run("aggregate signature "+argSQL, func(t *testing.T) {
			const name = `"Schéma"."Agg"`
			stmt, sql := parse(t, "ALTER AGGREGATE "+name+argSQL+" RENAME TO later")
			o := stmt.(*ast.RenameStmt).Object.(*ast.ObjectWithArgs)
			assertSpan(t, sql, o, name+argSQL)
			assertSpan(t, sql, o.Objname, name)
			if o.ArgsUnspecified || o.Objargs == nil || o.Objargs.Span() != loc.InvalidSpan() {
				t.Fatalf("aggregate signature = %#v", o)
			}
			if argSQL == "(*)" {
				if len(o.Objargs.Items) != 1 {
					t.Fatalf("star signature = %#v", o.Objargs.Items)
				}
				if star, ok := o.Objargs.Items[0].(*ast.A_Star); !ok || star.Span() != loc.InvalidSpan() {
					t.Fatalf("star signature item = %#v", o.Objargs.Items[0])
				}
				return
			}
			assertTypes(t, sql, o.Objargs, []string{"integer", "text"})
		})
	}
	for _, tc := range []struct {
		args  string
		types [2]string
	}{
		{args: "(integer, text)", types: [2]string{"integer", "text"}},
		{args: "(NONE, text)", types: [2]string{"", "text"}},
		{args: "(integer, NONE)", types: [2]string{"integer", ""}},
	} {
		t.Run("operator signature "+tc.args, func(t *testing.T) {
			const name = `"Schéma".+`
			target := name + " " + tc.args
			stmt, sql := parse(t, "ALTER OPERATOR "+target+" SET (bare)")
			o := stmt.(*ast.AlterOperatorStmt).Opername
			assertSpan(t, sql, o, target)
			assertSpan(t, sql, o.Objname, name)
			assertSpan(t, sql, o.Objargs, tc.args)
			parts := o.Objname.Items
			if len(parts) != 2 || parts[0].(*ast.String).Str != "Schéma" || parts[1].(*ast.String).Str != "+" {
				t.Fatalf("operator name = %#v", parts)
			}
			if o.ArgsUnspecified || len(o.Objargs.Items) != 2 {
				t.Fatalf("operator argument list = %#v", o)
			}
			for i, arg := range o.Objargs.Items {
				if tc.types[i] == "" {
					if arg != nil {
						t.Fatalf("NONE slot %d = %#v", i, arg)
					}
					continue
				}
				tp := arg.(*ast.DataType)
				if tp.Type == nil || tp.Span() != loc.InvalidSpan() {
					t.Fatalf("operator type wrapper %d = %#v", i, tp)
				}
				assertSpan(t, sql, tp.Type, tc.types[i])
			}
			if err := restoreErr(o); err != nil {
				t.Fatalf("operator signature Restore = %v", err)
			}
			v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node { return node }}
			if _, ok := stmt.Accept(v); !ok {
				t.Fatal("operator Visitor failed")
			}
		})
	}
	t.Run("routine target and argument list Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, "DROP FUNCTION f, g(integer), h()").(*ast.DropFunctionStmt)
		want := mustParseOne(t, "DROP FUNCTION later(text)").(*ast.DropFunctionStmt)
		oldName, oldArgs := n.Name, n.Arguments[1]
		v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			switch node {
			case oldName:
				return want.Name
			case oldArgs:
				return want.Arguments[0]
			default:
				return node
			}
		}}
		if _, ok := n.Accept(v); !ok || n.Name != want.Name || n.Names[0] != want.Name || n.Arguments[1] != want.Arguments[0] {
			t.Fatal("routine target or signature replacement was lost")
		}
		if got := restoreString(t, n); got != `DROP FUNCTION "later", "g"("text"), "h"()` {
			t.Fatalf("Restore after Visitor = %q", got)
		}
	})
	t.Run("operator missing argument diagnostic and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const message = "missing argument, use NONE to denote the missing argument of a unary operator"
		n, err := p.ParseOneStmt("/*é*/ DROP OPERATOR + (integer)")
		if n != nil || err == nil || !strings.Contains(err.Error(), message) {
			t.Fatalf("missing operator argument = %T/%v", n, err)
		}
		if _, err := p.ParseOneStmt("DROP OPERATOR + (NONE, integer)"); err != nil {
			t.Fatal(err)
		}
	})
}
func TestTriggerRuleConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if !ast.NodePresent(node) {
			t.Fatalf("missing node for span %q", want)
		}
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	for _, tc := range []struct {
		name, command, target, mode string
		tp                          ast.AlterTableType
	}{
		{"enable trigger", `ENABLE TRIGGER "Tré"`, "Tré", "DEFAULT", ast.AlterTableEnableTrigger},
		{"always trigger", `ENABLE ALWAYS TRIGGER "Tré"`, "Tré", "ALWAYS", ast.AlterTableEnableTrigger},
		{"replica trigger", `ENABLE REPLICA TRIGGER "Tré"`, "Tré", "REPLICA", ast.AlterTableEnableTrigger},
		{"disable trigger", `DISABLE TRIGGER "Tré"`, "Tré", "DEFAULT", ast.AlterTableDisableTrigger},
		{"enable all", "ENABLE TRIGGER ALL", "ALL", "ALL", ast.AlterTableEnableTrigger},
		{"disable all", "DISABLE TRIGGER ALL", "ALL", "ALL", ast.AlterTableDisableTrigger},
		{"enable user", "ENABLE TRIGGER USER", "USER", "USER", ast.AlterTableEnableTrigger},
		{"disable user", "DISABLE TRIGGER USER", "USER", "USER", ast.AlterTableDisableTrigger},
		{"enable rule", `ENABLE RULE "Ré"`, "Ré", "RULE", ast.AlterTableEnableRule},
		{"always rule", `ENABLE ALWAYS RULE "Ré"`, "Ré", "ALWAYS", ast.AlterTableEnableRule},
		{"replica rule", `ENABLE REPLICA RULE "Ré"`, "Ré", "REPLICA", ast.AlterTableEnableRule},
		{"disable rule", `DISABLE RULE "Ré"`, "Ré", "RULE", ast.AlterTableDisableRule},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := `ALTER TABLE "Σ"."T" ` + tc.command
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			if n.Table == nil || len(n.Specs) != 1 || n.Only || n.MissingOk || n.Objtype != "" {
				t.Fatalf("ALTER wrapper = %#v", n)
			}
			spec := n.Specs[0]
			got, want := *spec, ast.AlterTableSpec{Tp: tc.tp, Name: tc.target, TriggerMode: tc.mode}
			got.SetSpan(loc.InvalidSpan())
			want.SetSpan(loc.InvalidSpan())
			if !reflect.DeepEqual(got, want) {
				t.Fatalf("trigger/rule spec = %#v, want %#v", got, want)
			}
			assertSpan(t, sql, n, body)
			assertSpan(t, sql, n.Table, `"Σ"."T"`)
			assertSpan(t, sql, spec, tc.command)
			seen := 0
			if node, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == spec {
					seen++
				}
				return node
			}}); !ok || node != n || seen != 1 || n.Specs[0] != spec {
				t.Fatalf("spec Visitor = %T/%v/%d", node, ok, seen)
			}
			if got := restoreString(t, n); got != body {
				t.Fatalf("ALTER Restore = %q, want %q", got, body)
			}
		})
	}
	t.Run("ordered commands and reuse", func(t *testing.T) {
		const body = `ALTER TABLE IF EXISTS ONLY "Σ"."T" ENABLE TRIGGER "ALL", DISABLE TRIGGER ALL, ENABLE RULE "Ré"`
		const sql = "/*é*/ " + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.AlterTableStmt)
		if !n.MissingOk || !n.Only || len(n.Specs) != 3 || n.Specs[0] == n.Specs[1] || n.Specs[1] == n.Specs[2] {
			t.Fatalf("command ownership = %#v", n)
		}
		first, second, third := n.Specs[0], n.Specs[1], n.Specs[2]
		if first.Name != "ALL" || first.TriggerMode != "DEFAULT" || second.Name != "ALL" || second.TriggerMode != "ALL" || third.Name != "Ré" || third.TriggerMode != "RULE" {
			t.Fatalf("command order/modes = %#v / %#v / %#v", first, second, third)
		}
		assertSpan(t, sql, first, `ENABLE TRIGGER "ALL"`)
		assertSpan(t, sql, second, "DISABLE TRIGGER ALL")
		assertSpan(t, sql, third, `ENABLE RULE "Ré"`)
		if got := restoreString(t, n); got != body {
			t.Fatalf("multi-command Restore = %q", got)
		}
		if _, err := p.ParseOneStmt("ALTER TABLE later ENABLE TRIGGER USER"); err != nil {
			t.Fatal(err)
		}
		if n.Specs[0] != first || n.Specs[1] != second || n.Specs[2] != third || restoreString(t, n) != body {
			t.Fatal("reuse changed retained command pointers or values")
		}
	})
	for _, tc := range []struct {
		name, body string
		tp         ast.ObjectType
	}{
		{"rename rule", `ALTER RULE "Ré" ON "Cat"."Σ"."T" RENAME TO "Né"`, ast.OBJECT_RULE},
		{"rename trigger", `ALTER TRIGGER "Ré" ON "Cat"."Σ"."T" RENAME TO "Né"`, ast.OBJECT_TRIGGER},
		{"rename event trigger", `ALTER EVENT TRIGGER "Ré" RENAME TO "Né"`, ast.OBJECT_EVENT_TRIGGER},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.RenameStmt)
			if n.RenameType != tc.tp || n.RelationType != 0 || n.Newname != "Né" || n.Behavior != 0 || n.MissingOk {
				t.Fatalf("rename flags = %#v", n)
			}
			var child ast.Node
			if tc.tp == ast.OBJECT_EVENT_TRIGGER {
				object, ok := n.Object.(*ast.String)
				if !ok || object.Str != "Ré" || object.Span() != loc.InvalidSpan() || n.Relation != nil || n.Subname != "" {
					t.Fatalf("event trigger rename target = %#v", n)
				}
				child = object
			} else {
				relation := n.Relation
				if relation == nil || n.Object != nil || n.Subname != "Ré" || relation.Relpersistence != 'p' || relation.Span() != (loc.Span{}) || len(relation.Name.Parts) != 3 {
					t.Fatalf("relation rename target = %#v", n)
				}
				for i, want := range []string{"Cat", "Σ", "T"} {
					part := relation.Name.Parts[i]
					if part.Name != want || part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
						t.Fatalf("synthetic relation part %d = %#v", i, part)
					}
				}
				child = relation
			}
			assertSpan(t, sql, n, tc.body)
			seen := 0
			if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == child {
					seen++
				}
				return node
			}}); !ok || seen != 1 {
				t.Fatalf("rename Visitor = %d/%v", seen, ok)
			}
			if got := restoreString(t, n); got != tc.body {
				t.Fatalf("rename Restore = %q, want %q", got, tc.body)
			}
		})
	}
	for _, tc := range []struct {
		name, body, event, function string
		parts                       []string
		when                        bool
	}{
		{"create event trigger", `CREATE EVENT TRIGGER "Év" ON ddl_command_start EXECUTE FUNCTION handler()`, "ddl_command_start", "handler", []string{"handler"}, false},
		{"create filtered event trigger", `CREATE EVENT TRIGGER "Év" ON "DDL_Start" WHEN "Tág" IN ('CREATE TABLE', 'O''é', 'CREATE TABLE') AND "Tág" IN ('DROP TABLE') EXECUTE PROCEDURE "Σ"."F"()`, "DDL_Start", `"Σ"."F"`, []string{"Σ", "F"}, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.CreateEventTrigStmt)
			if n.Trigname != "Év" || n.Eventname != tc.event || (n.Whenclause != nil) != tc.when || n.Funcname == nil || len(n.Funcname.Items) != len(tc.parts) {
				t.Fatalf("event trigger = %#v", n)
			}
			assertSpan(t, sql, n, tc.body)
			assertSpan(t, sql, n.Funcname, tc.function)
			children := map[ast.Node]int{n: 0, n.Funcname: 0}
			for i, want := range tc.parts {
				part := n.Funcname.Items[i].(*ast.String)
				if part.Str != want {
					t.Fatalf("function part %d = %q, want %q", i, part.Str, want)
				}
				children[part] = 0
			}
			if n.Funcname.Items[0].Span() != loc.InvalidSpan() {
				t.Fatal("synthetic first function name acquired a span")
			}
			if tc.when {
				if len(n.Whenclause.Items) != 2 || n.Whenclause == n.Funcname || n.Whenclause.Items[0] == n.Whenclause.Items[1] {
					t.Fatalf("WHEN ownership = %#v", n.Whenclause)
				}
				children[n.Whenclause] = 0
				assertSpan(t, sql, n.Whenclause, `"Tág" IN ('CREATE TABLE', 'O''é', 'CREATE TABLE')`)
				for i, want := range []struct {
					raw, first string
					values     []string
				}{
					{`"Tág" IN ('CREATE TABLE', 'O''é', 'CREATE TABLE')`, "'CREATE TABLE'", []string{"CREATE TABLE", "O'é", "CREATE TABLE"}},
					{`"Tág" IN ('DROP TABLE')`, "'DROP TABLE'", []string{"DROP TABLE"}},
				} {
					def := n.Whenclause.Items[i].(*ast.DefElem)
					values, ok := def.Arg.(*ast.List)
					if !ok || def.Defname != "Tág" || def.Defnamespace != "" || def.Defaction != 0 || def.Location != 0 || len(values.Items) != len(want.values) {
						t.Fatalf("WHEN item %d = %#v", i, def)
					}
					children[def], children[values] = 0, 0
					assertSpan(t, sql, def, want.raw)
					assertSpan(t, sql, values, want.first)
					for j, text := range want.values {
						value := values.Items[j].(*ast.String)
						if value.Str != text || value.Span() != loc.InvalidSpan() {
							t.Fatalf("WHEN value %d/%d = %#v", i, j, value)
						}
						children[value] = 0
					}
					if i == 0 && values.Items[0] == values.Items[2] {
						t.Fatal("duplicate WHEN values share a node")
					}
				}
			}
			if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if _, tracked := children[node]; tracked {
					children[node]++
				}
				return node
			}}); !ok {
				t.Fatal("event trigger Visitor failed")
			}
			for node, count := range children {
				if count != 1 {
					t.Fatalf("event trigger child %T visited %d times", node, count)
				}
			}
			restoreString(t, n)
		})
	}
	for _, tc := range []struct {
		name, mode string
		enabled    byte
	}{
		{"event enable", "ENABLE", ast.TRIGGER_FIRES_ON_ORIGIN},
		{"event replica", "ENABLE REPLICA", ast.TRIGGER_FIRES_ON_REPLICA},
		{"event always", "ENABLE ALWAYS", ast.TRIGGER_FIRES_ALWAYS},
		{"event disable", "DISABLE", ast.TRIGGER_DISABLED},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := `ALTER EVENT TRIGGER "Év" ` + tc.mode
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterEventTrigStmt)
			if n.Trigname != "Év" || n.Tgenabled != tc.enabled {
				t.Fatalf("event enable byte = %#v", n)
			}
			assertSpan(t, sql, n, body)
			seen := 0
			if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				seen++
				if node != n {
					t.Fatalf("unexpected event mode child %T", node)
				}
				return node
			}}); !ok || seen != 1 {
				t.Fatalf("event mode Visitor = %d/%v", seen, ok)
			}
			if got := restoreString(t, n); got != body {
				t.Fatalf("ALTER EVENT TRIGGER Restore = %q, want %q", got, body)
			}
		})
	}
	for _, tc := range []struct {
		name, event, mode, action, where, listRaw string
		cmd                                       ast.CmdType
		replace, instead                          bool
		raws                                      []string
		kinds                                     []ast.StmtNode
	}{
		{name: "rule select nothing", event: "SELECT", action: "NOTHING", cmd: ast.CMD_SELECT},
		{name: "rule update also nothing", event: "UPDATE", mode: "ALSO ", action: "NOTHING", cmd: ast.CMD_UPDATE},
		{name: "rule delete instead empty", event: "DELETE", mode: "INSTEAD ", action: "()", cmd: ast.CMD_DELETE, instead: true},
		{name: "rule replace empty separators", event: "INSERT", action: "(;;)", cmd: ast.CMD_INSERT, replace: true},
		{name: "rule single action", event: "INSERT", action: "SELECT 1", cmd: ast.CMD_INSERT, listRaw: "SELECT 1", raws: []string{"SELECT 1"}, kinds: []ast.StmtNode{&ast.SelectStmt{}}},
		{name: "rule parenthesized action", event: "INSERT", action: "(SELECT 1;)", cmd: ast.CMD_INSERT, listRaw: "SELECT 1", raws: []string{"SELECT 1"}, kinds: []ast.StmtNode{&ast.SelectStmt{}}},
		{name: "rule leading empty action", event: "INSERT", action: `(; NOTIFY "ché", 'O''é';;)`, cmd: ast.CMD_INSERT, listRaw: `; NOTIFY "ché", 'O''é'`, raws: []string{`NOTIFY "ché", 'O''é'`}, kinds: []ast.StmtNode{&ast.NotifyStmt{}}},
		{name: "rule mixed actions", event: "UPDATE", mode: "ALSO ", action: "(SELECT 1;; INSERT INTO dst VALUES (2); UPDATE dst SET a = 3; DELETE FROM dst; NOTIFY ch, 'x';)", cmd: ast.CMD_UPDATE, listRaw: "SELECT 1", raws: []string{"SELECT 1", "INSERT INTO dst VALUES (2)", "UPDATE dst SET a = 3", "DELETE FROM dst", "NOTIFY ch, 'x'"}, kinds: []ast.StmtNode{&ast.SelectStmt{}, &ast.InsertStmt{}, &ast.UpdateStmt{}, &ast.DeleteStmt{}, &ast.NotifyStmt{}}},
		{name: "rule duplicate actions", event: "DELETE", action: "(NOTIFY ch;NOTIFY ch;)", cmd: ast.CMD_DELETE, listRaw: "NOTIFY ch", raws: []string{"NOTIFY ch", "NOTIFY ch"}, kinds: []ast.StmtNode{&ast.NotifyStmt{}, &ast.NotifyStmt{}}},
		{name: "rule where replace instead", event: "DELETE", mode: "INSTEAD ", action: "(SELECT $1; NOTIFY ch)", where: "$1 > 0", cmd: ast.CMD_DELETE, replace: true, instead: true, listRaw: "SELECT $1", raws: []string{"SELECT $1", "NOTIFY ch"}, kinds: []ast.StmtNode{&ast.SelectStmt{}, &ast.NotifyStmt{}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "CREATE "
			if tc.replace {
				body += "OR REPLACE "
			}
			body += `RULE "Ré" AS ON ` + tc.event + ` TO "Cat"."Σ"."T"`
			if tc.where != "" {
				body += " WHERE " + tc.where
			}
			body += " DO " + tc.mode + tc.action
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.RuleStmt)
			if n.Rulename != "Ré" || n.Event != tc.cmd || n.Replace != tc.replace || n.Instead != tc.instead || (n.WhereClause != nil) != (tc.where != "") || (n.Actions != nil) != (len(tc.raws) != 0) {
				t.Fatalf("rule fields = %#v", n)
			}
			relation := n.Relation
			if relation == nil || relation.Relpersistence != 'p' || relation.Span() != (loc.Span{}) || len(relation.Name.Parts) != 3 {
				t.Fatalf("rule relation = %#v", relation)
			}
			for i, want := range []string{"Cat", "Σ", "T"} {
				part := relation.Name.Parts[i]
				if part.Name != want || part.Raw != "" || part.Quote != lex.QuoteUnquoted || part.Span != (loc.Span{}) {
					t.Fatalf("rule synthetic part %d = %#v", i, part)
				}
			}
			assertSpan(t, sql, n, body)
			children := map[ast.Node]int{n: 0, relation: 0}
			if tc.where != "" {
				assertSpan(t, sql, n.WhereClause, tc.where)
				children[n.WhereClause] = 0
			}
			if n.Actions != nil {
				if len(n.Actions.Items) != len(tc.raws) {
					t.Fatalf("rule action count = %d, want %d", len(n.Actions.Items), len(tc.raws))
				}
				assertSpan(t, sql, n.Actions, tc.listRaw)
				children[n.Actions] = 0
				for i, raw := range tc.raws {
					action := n.Actions.Items[i]
					if reflect.TypeOf(action) != reflect.TypeOf(tc.kinds[i]) {
						t.Fatalf("action %d = %T, want %T", i, action, tc.kinds[i])
					}
					assertSpan(t, sql, action, raw)
					if _, duplicate := children[action]; duplicate {
						t.Fatalf("action %d reuses an earlier child pointer", i)
					}
					children[action] = 0
					if i > 0 && n.Actions.Items[i-1].Span().End > action.Span().Start {
						t.Fatal("rule action order changed")
					}
				}
				if tc.name == "rule leading empty action" {
					notify := n.Actions.Items[0].(*ast.NotifyStmt)
					if notify.Channel != "ché" || notify.Payload != "O'é" {
						t.Fatalf("NOTIFY action = %#v", notify)
					}
				}
			}
			if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if _, tracked := children[node]; tracked {
					children[node]++
				}
				return node
			}}); !ok {
				t.Fatal("rule Visitor failed")
			}
			for node, count := range children {
				if count != 1 {
					t.Fatalf("rule child %T visited %d times", node, count)
				}
			}
			got := restoreString(t, n)
			if next := restoreString(t, mustParseOne(t, got)); next != got {
				t.Fatalf("unstable restore %q -> %q", got, next)
			}
		})
	}
	t.Run("Visitor writeback and list rejection", func(t *testing.T) {
		event := mustParseOne(t, "CREATE EVENT TRIGGER e ON ddl_command_start WHEN tag IN ('old') EXECUTE FUNCTION f()").(*ast.CreateEventTrigStmt)
		def := event.Whenclause.Items[0].(*ast.DefElem)
		oldValues := def.Arg
		values := &ast.List{Items: []ast.Node{&ast.String{Str: "replacement"}}}
		if _, ok := event.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == oldValues {
				return values
			}
			return node
		}}); !ok || def.Arg != values {
			t.Fatal("WHEN value-list Visitor writeback lost")
		}
		oldWhen, oldFunction := event.Whenclause, event.Funcname
		when, function := &ast.List{Items: oldWhen.Items}, &ast.List{Items: []ast.Node{&ast.String{Str: "other"}}}
		if _, ok := event.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			switch node {
			case oldWhen:
				return when
			case oldFunction:
				return function
			}
			return node
		}}); !ok || event.Whenclause != when || event.Funcname != function || when.Items[0] != def || def.Arg != values {
			t.Fatal("event list Visitor writeback lost")
		}
		if _, ok := event.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == when {
				return &ast.String{Str: "invalid list"}
			}
			return node
		}}); ok || event.Whenclause != when || event.Funcname != function {
			t.Fatal("event trigger accepted an incompatible list replacement")
		}
		rule := mustParseOne(t, "CREATE RULE r AS ON INSERT TO s.t WHERE TRUE DO (SELECT 1; NOTIFY ch)").(*ast.RuleStmt)
		other := mustParseOne(t, "CREATE RULE r AS ON INSERT TO x.y WHERE FALSE DO (NOTIFY other)").(*ast.RuleStmt)
		oldRelation, oldWhere, oldActions := rule.Relation, rule.WhereClause, rule.Actions
		if _, ok := rule.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			switch node {
			case oldRelation:
				return other.Relation
			case oldWhere:
				return other.WhereClause
			case oldActions:
				return other.Actions
			}
			return node
		}}); !ok || rule.Relation != other.Relation || rule.WhereClause != other.WhereClause || rule.Actions != other.Actions {
			t.Fatal("rule child Visitor writeback lost")
		}
		oldAction := rule.Actions.Items[0]
		replacement := &ast.NotifyStmt{Channel: "replacement"}
		if _, ok := rule.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == oldAction {
				return replacement
			}
			return node
		}}); !ok || rule.Actions.Items[0] != replacement {
			t.Fatal("rule list item Visitor writeback lost")
		}
		if _, ok := rule.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == rule.Actions {
				return &ast.String{Str: "invalid list"}
			}
			return node
		}}); ok || rule.Actions != other.Actions {
			t.Fatal("rule accepted an incompatible action-list replacement")
		}
	})
	for _, tc := range []struct{ name, body string }{
		{"invalid event WHEN and reuse", "CREATE EVENT TRIGGER e ON ddl_command_start WHEN tag IN ()"},
		{"invalid event mode and reuse", "ALTER EVENT TRIGGER e ENABLE )"},
		{"invalid rename and reuse", "ALTER TRIGGER tr ON s.t RENAME TO )"},
		{"invalid rule action and reuse", "CREATE RULE r AS ON INSERT TO s.t DO (NOTIFY )"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const validEvent = "/*é*/ CREATE EVENT TRIGGER e ON ddl_command_start WHEN tag IN ('same', 'same') EXECUTE FUNCTION s.f()"
			const validRule = "/*é*/ CREATE RULE r AS ON INSERT TO s.t WHERE TRUE DO (NOTIFY ch;; SELECT 1;)"
			p := pgparser.New()
			stmt, err := p.ParseOneStmt(validEvent)
			if err != nil {
				t.Fatal(err)
			}
			event := stmt.(*ast.CreateEventTrigStmt)
			when, function := event.Whenclause, event.Funcname
			def := when.Items[0].(*ast.DefElem)
			values := def.Arg.(*ast.List)
			first, second := values.Items[0].(*ast.String), values.Items[1].(*ast.String)
			if first == second {
				t.Fatal("retained duplicate values share a node")
			}
			stmt, err = p.ParseOneStmt(validRule)
			if err != nil {
				t.Fatal(err)
			}
			rule := stmt.(*ast.RuleStmt)
			relation, where, actions := rule.Relation, rule.WhereClause, rule.Actions
			notify, selectStmt := actions.Items[0], actions.Items[1]
			invalid := "/*é*/\n" + tc.body
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("malformed trigger/rule = %T/%v", stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ")" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message {
				t.Fatalf("malformed diagnostic = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("CREATE EVENT TRIGGER fresh ON ddl_command_end EXECUTE FUNCTION fresh()")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.CreateEventTrigStmt)
			if fresh.Whenclause != nil || fresh.Funcname == function || fresh.Trigname != "fresh" || fresh.Eventname != "ddl_command_end" {
				t.Fatalf("fresh event trigger = %#v", fresh)
			}
			if _, err := p.ParseOneStmt("CREATE RULE fresh AS ON DELETE TO later DO NOTHING"); err != nil {
				t.Fatal(err)
			}
			if event.Whenclause != when || event.Funcname != function || event.Trigname != "e" || event.Eventname != "ddl_command_start" || len(when.Items) != 1 || when.Items[0] != def || def.Arg != values || len(values.Items) != 2 || values.Items[0] != first || values.Items[1] != second || first.Str != "same" || second.Str != "same" {
				t.Fatal("reuse changed retained event child pointers or values")
			}
			if rule.Relation != relation || rule.WhereClause != where || rule.Actions != actions || rule.Rulename != "r" || rule.Event != ast.CMD_INSERT || rule.Replace || rule.Instead || len(actions.Items) != 2 || actions.Items[0] != notify || actions.Items[1] != selectStmt || notify.(*ast.NotifyStmt).Channel != "ch" {
				t.Fatal("reuse changed retained rule child pointers or values")
			}
			assertSpan(t, validEvent, when, "tag IN ('same', 'same')")
			assertSpan(t, validEvent, values, "'same'")
			assertSpan(t, validRule, where, "TRUE")
			assertSpan(t, validRule, actions, "NOTIFY ch")
			if got := restoreString(t, event); got != `CREATE EVENT TRIGGER "e" ON "ddl_command_start" WHEN "tag" IN ('same', 'same') EXECUTE FUNCTION "s"."f"()` {
				t.Fatalf("retained event trigger Restore = %q", got)
			}
			got := restoreString(t, rule)
			if next := restoreString(t, mustParseOne(t, got)); next != got {
				t.Fatalf("unstable restore %q -> %q", got, next)
			}
		})
	}
}

func TestLanguageLoadingConstructionAlignment(t *testing.T) {
	const qualified = `CaT."Sçh"."H""é"`
	const installed = `CREATE OR REPLACE TRUSTED PROCEDURAL LANGUAGE "Lé""g" HANDLER ` + qualified + ` INLINE ` + qualified + ` VALIDATOR ` + qualified
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertHandler := func(t *testing.T, sql string, list *ast.List, raw string) {
		t.Helper()
		if raw == "" {
			if list != nil {
				t.Fatalf("absent handler = %#v", list)
			}
			return
		}
		parts, span := []string{raw}, raw
		if raw == qualified {
			parts, span = []string{"cat", "Sçh", `H"é`}, `."Sçh"`
		}
		if list == nil || len(list.Items) != len(parts) {
			t.Fatalf("handler %q = %#v", raw, list)
		}
		assertSpan(t, sql, list, span)
		for i, want := range parts {
			part := list.Items[i].(*ast.String)
			if part.Str != want || part.Span() != loc.InvalidSpan() {
				t.Fatalf("handler %q part %d = %#v / %v", raw, i, part, part.Span())
			}
		}
	}
	for _, tc := range []struct {
		name, body, language string
		replace, trusted     bool
		handlers             [3]string
	}{
		{name: "parameterless", body: `CREATE LANGUAGE PlMiXeD`, language: "plmixed"},
		{name: "parameterless flags", body: `CREATE OR REPLACE TRUSTED PROCEDURAL LANGUAGE "Lé""g"`, language: `Lé"g`, replace: true, trusted: true},
		{name: "handler only", body: `CREATE LANGUAGE x HANDLER h`, language: "x", handlers: [3]string{"h"}},
		{name: "inline", body: `CREATE OR REPLACE PROCEDURAL LANGUAGE x HANDLER h INLINE i`, language: "x", replace: true, handlers: [3]string{"h", "i"}},
		{name: "validator", body: `CREATE TRUSTED LANGUAGE x HANDLER h VALIDATOR v`, language: "x", trusted: true, handlers: [3]string{"h", "", "v"}},
		{name: "no validator", body: `CREATE LANGUAGE x HANDLER h NO VALIDATOR`, language: "x", handlers: [3]string{"h"}},
		{name: "qualified repeated handlers", body: installed, language: `Lé"g`, replace: true, trusted: true, handlers: [3]string{qualified, qualified, qualified}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.CreatePLangStmt)
			if n.Plname != tc.language || n.Replace != tc.replace || n.Pltrusted != tc.trusted {
				t.Fatalf("language fields = %#v", n)
			}
			assertSpan(t, sql, n, tc.body)
			lists := []*ast.List{n.Plhandler, n.Plinline, n.Plvalidator}
			for i, list := range lists {
				assertHandler(t, sql, list, tc.handlers[i])
				for _, earlier := range lists[:i] {
					if list != nil && earlier != nil && (list == earlier || list.Items[0] == earlier.Items[0]) {
						t.Fatal("handler occurrences share a list or name node")
					}
				}
			}
			restoreString(t, n)
		})
	}
	t.Run("handler Visitor writeback", func(t *testing.T) {
		sql := "/*é*/ " + installed
		n := mustParseOne(t, sql).(*ast.CreatePLangStmt)
		old := []*ast.List{n.Plhandler, n.Plinline, n.Plvalidator}
		const freshSQL = `CREATE LANGUAGE fresh HANDLER nh INLINE ni VALIDATOR nv`
		fresh := mustParseOne(t, freshSQL).(*ast.CreatePLangStmt)
		want := []*ast.List{fresh.Plhandler, fresh.Plinline, fresh.Plvalidator}
		visited := 0
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == n {
					visited++
				}
				for i, list := range old {
					if node == list {
						visited++
						return want[i], true
					}
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if got, ok := n.Accept(v); !ok || got != n || visited != 4 || n.Plhandler != want[0] || n.Plinline != want[1] || n.Plvalidator != want[2] {
			t.Fatal("language Visitor lost the concrete root or list writeback")
		}
		if n.Plname != `Lé"g` || !n.Replace || !n.Pltrusted {
			t.Fatalf("Visitor changed language flags = %#v", n)
		}
		assertSpan(t, sql, n, installed)
		for i, list := range want {
			assertHandler(t, freshSQL, list, []string{"nh", "ni", "nv"}[i])
			assertHandler(t, sql, old[i], qualified)
		}
	})
	for _, tc := range []struct{ name, body, path, restored string }{
		{"load escaped path", `LOAD 'lib/O''é.so'`, "lib/O'é.so", `LOAD 'lib/O''é.so'`},
		{"load dollar quoted path", `LOAD $lib$lib/O'é.so$lib$`, "lib/O'é.so", `LOAD 'lib/O''é.so'`},
		{"load empty path", `LOAD ''`, "", `LOAD ''`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.LoadStmt)
			if n.Path != tc.path {
				t.Fatalf("LOAD path = %q, want %q", n.Path, tc.path)
			}
			assertSpan(t, sql, n, tc.body)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("LOAD Restore = %q, want %q", got, tc.restored)
			}
			if got := mustParseOne(t, tc.restored).(*ast.LoadStmt).Path; got != tc.path {
				t.Fatalf("restored LOAD path = %q", got)
			}
			replacement := *n
			replacement.Path = "later"
			v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node != n {
					t.Fatalf("unexpected LOAD child %T", node)
				}
				return &replacement
			}}
			if got, ok := n.Accept(v); !ok || got != &replacement || n.Path != tc.path || replacement.Span() != n.Span() {
				t.Fatal("LOAD Visitor lost concrete-root replacement or changed the original")
			}
		})
	}
	t.Run("diagnostic and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		sql := "/*é*/ " + installed
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreatePLangStmt)
		lists := []*ast.List{n.Plhandler, n.Plinline, n.Plvalidator}
		items := []ast.Node{lists[0].Items[0], lists[1].Items[0], lists[2].Items[0]}
		const loadSQL = `LOAD 'old''é.so'`
		stmt, err = p.ParseOneStmt(loadSQL)
		if err != nil {
			t.Fatal(err)
		}
		load := stmt.(*ast.LoadStmt)
		for _, bad := range []string{
			`CREATE LANGUAGE x HANDLER ;`,
			`CREATE LANGUAGE x HANDLER h INLINE ;`,
			`CREATE LANGUAGE x HANDLER h VALIDATOR ;`,
			`LOAD ;`,
		} {
			invalid := "/*é*/\n" + bad
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("%q diagnostic span = %q/%v; %#v", invalid, raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt(`CREATE LANGUAGE fresh`)
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.CreatePLangStmt)
			if fresh == n || fresh.Plname != "fresh" || fresh.Replace || fresh.Pltrusted || fresh.Plhandler != nil || fresh.Plinline != nil || fresh.Plvalidator != nil {
				t.Fatalf("reused parameterless language = %#v", fresh)
			}
		}
		stmt, err = p.ParseOneStmt(`CREATE LANGUAGE later HANDLER nh`)
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.CreatePLangStmt)
		if fresh.Plname != "later" || fresh.Replace || fresh.Pltrusted || fresh.Plinline != nil || fresh.Plvalidator != nil || n.Plname != `Lé"g` || !n.Replace || !n.Pltrusted || n.Plhandler != lists[0] || n.Plinline != lists[1] || n.Plvalidator != lists[2] {
			t.Fatal("parser reuse changed language fields or original list pointers")
		}
		assertHandler(t, `CREATE LANGUAGE later HANDLER nh`, fresh.Plhandler, "nh")
		for i, list := range lists {
			if list.Items[0] != items[i] || fresh.Plhandler == list || fresh.Plhandler.Items[0] == items[i] {
				t.Fatal("parser reuse changed or shared an existing name node")
			}
			assertHandler(t, sql, list, qualified)
		}
		stmt, err = p.ParseOneStmt(`LOAD 'fresh.so'`)
		if err != nil {
			t.Fatal(err)
		}
		if freshLoad := stmt.(*ast.LoadStmt); freshLoad == load || freshLoad.Path != "fresh.so" || load.Path != "old'é.so" {
			t.Fatal("parser reuse changed or shared a LOAD statement")
		}
		assertSpan(t, sql, n, installed)
		assertSpan(t, loadSQL, load, loadSQL)
	})
}

func TestForeignWrapperOptionConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	type option struct {
		name, raw, argRaw, text string
		action                  int
		parts                   []string
	}
	assertOptions := func(t *testing.T, sql string, list *ast.List, firstSpan string, wants []option) {
		t.Helper()
		if wants == nil {
			if list != nil {
				t.Fatalf("absent options = %#v", list)
			}
			return
		}
		if list == nil || len(list.Items) != len(wants) {
			t.Fatalf("options = %#v, want %d items", list, len(wants))
		}
		if firstSpan == "" {
			firstSpan = wants[0].raw
		}
		assertSpan(t, sql, list, firstSpan)
		for i, want := range wants {
			d := list.Items[i].(*ast.DefElem)
			if d.Defname != want.name || d.Defnamespace != "" || d.Defaction != want.action || d.Location != -1 {
				t.Fatalf("option %d = %#v", i, d)
			}
			assertSpan(t, sql, d, want.raw)
			for _, earlier := range list.Items[:i] {
				if d == earlier || (d.Arg != nil && d.Arg == earlier.(*ast.DefElem).Arg) {
					t.Fatal("option occurrences share a node or argument")
				}
			}
			if want.argRaw == "" {
				if d.Arg != nil {
					t.Fatalf("option %d has an unexpected argument %#v", i, d.Arg)
				}
				continue
			}
			assertSpan(t, sql, d.Arg, want.argRaw)
			if want.parts == nil {
				if arg := d.Arg.(*ast.String); arg.Str != want.text {
					t.Fatalf("option %d string = %q, want %q", i, arg.Str, want.text)
				}
				continue
			}
			arg := d.Arg.(*ast.List)
			if len(arg.Items) != len(want.parts) {
				t.Fatalf("handler %d = %#v", i, arg)
			}
			for j, text := range want.parts {
				if part := arg.Items[j].(*ast.String); part.Str != text || part.Span() != loc.InvalidSpan() {
					t.Fatalf("handler %d part %d = %#v / %v", i, j, part, part.Span())
				}
			}
		}
	}
	fields := func(t *testing.T, stmt ast.StmtNode, alter bool, name string) (*ast.List, *ast.List) {
		t.Helper()
		switch n := stmt.(type) {
		case *ast.CreateFdwStmt:
			if alter || n.Fdwname != name {
				t.Fatalf("CREATE wrapper = %#v", n)
			}
			return n.FuncOptions, n.Options
		case *ast.AlterFdwStmt:
			if !alter || n.Fdwname != name {
				t.Fatalf("ALTER wrapper = %#v", n)
			}
			return n.FuncOptions, n.Options
		default:
			t.Fatalf("wrapper root = %T", stmt)
			return nil, nil
		}
	}
	for _, tc := range []struct {
		name, body, wrapper, optionSpan string
		alter                           bool
		funcs, options                  []option
	}{
		{name: "create minimal", body: `CREATE FOREIGN DATA WRAPPER MiXeD`, wrapper: "mixed"},
		{
			name: "create qualified functions", body: `CREATE FOREIGN DATA WRAPPER "Wé""r" HANDLER CaT."Sçh"."H""é" VALIDATOR v`, wrapper: `Wé"r`,
			funcs: []option{
				{name: "handler", raw: `HANDLER CaT."Sçh"."H""é"`, argRaw: `."Sçh"`, parts: []string{"cat", "Sçh", `H"é`}},
				{name: "validator", raw: "VALIDATOR v", argRaw: "v", parts: []string{"v"}},
			},
		},
		{
			name: "create disabled functions", body: `CREATE FOREIGN DATA WRAPPER w NO HANDLER NO VALIDATOR`, wrapper: "w",
			funcs: []option{{name: "handler", raw: "NO HANDLER"}, {name: "validator", raw: "NO VALIDATOR"}},
		},
		{
			name: "create NONE names", body: `CREATE FOREIGN DATA WRAPPER w HANDLER NONE VALIDATOR NONE`, wrapper: "w",
			funcs: []option{
				{name: "handler", raw: "HANDLER NONE", argRaw: "NONE", parts: []string{"none"}},
				{name: "validator", raw: "VALIDATOR NONE", argRaw: "NONE", parts: []string{"none"}},
			},
		},
		{
			name: "create generic arguments", body: `CREATE FOREIGN DATA WRAPPER w OPTIONS (bare, "Ké" 'O''é', none 'NONE', empty '', d $q$é$q$)`, wrapper: "w",
			options: []option{
				{name: "bare", raw: "bare"},
				{name: "Ké", raw: `"Ké" 'O''é'`, argRaw: `'O''é'`, text: "O'é"},
				{name: "none", raw: "none 'NONE'", argRaw: "'NONE'", text: "NONE"},
				{name: "empty", raw: "empty ''", argRaw: "''"},
				{name: "d", raw: "d $q$é$q$", argRaw: "$q$é$q$", text: "é"},
			},
		},
		{
			name: "alter functions only", body: `ALTER FOREIGN DATA WRAPPER w HANDLER h NO VALIDATOR`, wrapper: "w", alter: true,
			funcs: []option{{name: "handler", raw: "HANDLER h", argRaw: "h", parts: []string{"h"}}, {name: "validator", raw: "NO VALIDATOR"}},
		},
		{
			name: "alter functions and options", body: `ALTER FOREIGN DATA WRAPPER w NO HANDLER VALIDATOR v OPTIONS (SET "Ké" 'new', ADD fresh, DROP old, bare 'last')`, wrapper: "w", alter: true,
			funcs:      []option{{name: "handler", raw: "NO HANDLER"}, {name: "validator", raw: "VALIDATOR v", argRaw: "v", parts: []string{"v"}}},
			optionSpan: `SET "Ké" 'new'`,
			options: []option{
				{name: "Ké", raw: `"Ké" 'new'`, argRaw: "'new'", text: "new", action: int(ast.DEFELEM_SET)},
				{name: "fresh", raw: "fresh", action: int(ast.DEFELEM_ADD)},
				{name: "old", raw: "DROP old", action: int(ast.DEFELEM_DROP)},
				{name: "bare", raw: "bare 'last'", argRaw: "'last'", text: "last"},
			},
		},
		{
			name: "alter generic actions", body: `ALTER FOREIGN DATA WRAPPER w OPTIONS (flag, flag 'x', ADD flag 'x', SET flag 'y', ADD bare, SET bare, DROP flag)`, wrapper: "w", alter: true,
			options: []option{
				{name: "flag", raw: "flag"},
				{name: "flag", raw: "flag 'x'", argRaw: "'x'", text: "x"},
				{name: "flag", raw: "flag 'x'", argRaw: "'x'", text: "x", action: int(ast.DEFELEM_ADD)},
				{name: "flag", raw: "flag 'y'", argRaw: "'y'", text: "y", action: int(ast.DEFELEM_SET)},
				{name: "bare", raw: "bare", action: int(ast.DEFELEM_ADD)},
				{name: "bare", raw: "bare", action: int(ast.DEFELEM_SET)},
				{name: "flag", raw: "DROP flag", action: int(ast.DEFELEM_DROP)},
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			stmt := mustParseOne(t, sql)
			funcs, options := fields(t, stmt, tc.alter, tc.wrapper)
			assertSpan(t, sql, stmt, tc.body)
			assertOptions(t, sql, funcs, "", tc.funcs)
			assertOptions(t, sql, options, tc.optionSpan, tc.options)
			if funcs != nil && funcs == options {
				t.Fatal("function and generic options share their list")
			}
			restoreString(t, stmt)
		})
	}
	for _, head := range []string{"CREATE", "ALTER"} {
		t.Run(head+" Visitor writeback", func(t *testing.T) {
			body := head + " FOREIGN DATA WRAPPER w HANDLER h OPTIONS (alpha 'old')"
			stmt := mustParseOne(t, body)
			funcs, options := fields(t, stmt, head == "ALTER", "w")
			handler, generic := funcs.Items[0].(*ast.DefElem), options.Items[0].(*ast.DefElem)
			oldHandler, oldArg := handler.Arg, generic.Arg
			fresh := mustParseOne(t, head+" FOREIGN DATA WRAPPER fresh HANDLER nh OPTIONS (beta 'fresh')")
			newFuncs, newOptions := fields(t, fresh, head == "ALTER", "fresh")
			newHandler := newFuncs.Items[0].(*ast.DefElem).Arg
			newArg := newOptions.Items[0].(*ast.DefElem).Arg
			seen := 0
			if got, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == stmt || node == funcs || node == options || node == handler || node == generic {
					seen++
				}
				if node == oldHandler {
					seen++
					return newHandler, true
				}
				if node == oldArg {
					seen++
					return newArg, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || got != stmt || seen != 7 || handler.Arg != newHandler || generic.Arg != newArg {
				t.Fatal("wrapper Visitor lost the concrete root, traversal or argument writeback")
			}
			if _, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == funcs {
					return newFuncs, true
				}
				if node == options {
					return newOptions, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("wrapper list Visitor aborted")
			}
			gotFuncs, gotOptions := fields(t, stmt, head == "ALTER", "w")
			if gotFuncs != newFuncs || gotOptions != newOptions || oldHandler.(*ast.List).Items[0].(*ast.String).Str != "h" || oldArg.(*ast.String).Str != "old" {
				t.Fatal("wrapper list writeback changed retained arguments")
			}
			assertSpan(t, body, stmt, body)
		})
	}
	t.Run("shared foreign table options and Restore", func(t *testing.T) {
		const body = "ALTER FOREIGN TABLE t OPTIONS (ADD alpha 'one', SET alpha 'two', DROP beta, bare)"
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql).(*ast.AlterTableStmt)
		if len(n.Specs) != 1 || n.Specs[0].Tp != ast.AlterTableForeignOptions {
			t.Fatalf("shared foreign options = %#v", n.Specs)
		}
		assertOptions(t, sql, n.Specs[0].Def.(*ast.List), "ADD alpha 'one'", []option{
			{name: "alpha", raw: "alpha 'one'", argRaw: "'one'", text: "one", action: int(ast.DEFELEM_ADD)},
			{name: "alpha", raw: "alpha 'two'", argRaw: "'two'", text: "two", action: int(ast.DEFELEM_SET)},
			{name: "beta", raw: "DROP beta", action: int(ast.DEFELEM_DROP)},
			{name: "bare", raw: "bare"},
		})
		assertSpan(t, sql, n, body)
		_ = restoreString(t, n)
	})
	t.Run("duplicate ownership diagnostic and reuse", func(t *testing.T) {
		const body = `CREATE FOREIGN DATA WRAPPER "Wé""r" HANDLER h HANDLER h OPTIONS (dup 'same', dup 'same')`
		sql := "/*é*/ " + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CreateFdwStmt)
		funcs, options := n.FuncOptions, n.Options
		assertOptions(t, sql, funcs, "", []option{
			{name: "handler", raw: "HANDLER h", argRaw: "h", parts: []string{"h"}},
			{name: "handler", raw: "HANDLER h", argRaw: "h", parts: []string{"h"}},
		})
		assertOptions(t, sql, options, "", []option{{name: "dup", raw: "dup 'same'", argRaw: "'same'", text: "same"}, {name: "dup", raw: "dup 'same'", argRaw: "'same'", text: "same"}})
		f0, f1 := funcs.Items[0].(*ast.DefElem), funcs.Items[1].(*ast.DefElem)
		d0, d1 := options.Items[0].(*ast.DefElem), options.Items[1].(*ast.DefElem)
		h0, h1, arg0, arg1 := f0.Arg.(*ast.List), f1.Arg.(*ast.List), d0.Arg, d1.Arg
		if funcs == options || h0.Items[0] == h1.Items[0] || f0.Span().End > f1.Span().Start || d0.Span().End > d1.Span().Start || h0.Span().End > h1.Span().Start || arg0.Span().End > arg1.Span().Start {
			t.Fatal("duplicate pointers or byte ranges overlap")
		}
		for _, bad := range []string{
			"CREATE FOREIGN DATA WRAPPER w HANDLER ;",
			"CREATE FOREIGN DATA WRAPPER w NO ;",
			"CREATE FOREIGN DATA WRAPPER w OPTIONS (bare, ;",
			"CREATE FOREIGN DATA WRAPPER w OPTIONS ()",
			"ALTER FOREIGN DATA WRAPPER w ;",
			"ALTER FOREIGN DATA WRAPPER w OPTIONS (DROP ;",
		} {
			invalid := "/*é*/\n" + bad
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != invalid[len(invalid)-1:] || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("diagnostic span = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("ALTER FOREIGN DATA WRAPPER fresh OPTIONS (DROP old)")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.AlterFdwStmt)
			if fresh.Fdwname != "fresh" || fresh.FuncOptions != nil || fresh.Options == options || len(fresh.Options.Items) != 1 || fresh.Options.Items[0] == d0 || fresh.Options.Items[0] == d1 {
				t.Fatalf("reused ALTER wrapper = %#v", fresh)
			}
		}
		stmt, err = p.ParseOneStmt("CREATE FOREIGN DATA WRAPPER later")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.CreateFdwStmt)
		if fresh == n || fresh.Fdwname != "later" || fresh.FuncOptions != nil || fresh.Options != nil ||
			n.Fdwname != `Wé"r` || n.FuncOptions != funcs || n.Options != options || len(funcs.Items) != 2 || len(options.Items) != 2 ||
			funcs.Items[0] != f0 || funcs.Items[1] != f1 || options.Items[0] != d0 || options.Items[1] != d1 ||
			f0.Arg != h0 || f1.Arg != h1 || d0.Arg != arg0 || d1.Arg != arg1 ||
			arg0.(*ast.String).Str != "same" || arg1.(*ast.String).Str != "same" ||
			h0.Items[0].(*ast.String).Str != "h" || h1.Items[0].(*ast.String).Str != "h" {
			t.Fatal("parser reuse changed retained wrapper fields, children or values")
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, funcs, "HANDLER h")
		assertSpan(t, sql, options, "dup 'same'")
		assertSpan(t, sql, arg0, "'same'")
	})
}

func TestForeignServerConstructionAlignment(t *testing.T) {
	checkSpan := func(t *testing.T, sql, raw string, n ast.Node) {
		t.Helper()
		start := strings.Index(sql, raw)
		want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
		if start < 0 || n.Span() != want {
			t.Fatalf("%T span = %v, want %q at %v", n, n.Span(), raw, want)
		}
	}
	checkOptions := func(t *testing.T, got, want []*ast.ServerOption) {
		t.Helper()
		if (got == nil) != (want == nil) || len(got) != len(want) {
			t.Fatalf("server options = %#v, want %#v", got, want)
		}
		for i, option := range got {
			if option == nil || !reflect.DeepEqual(option, want[i]) {
				t.Fatalf("server option %d = %#v, want %#v (including synthetic span)", i, option, want[i])
			}
			for j := 0; j < i; j++ {
				if option == got[j] {
					t.Fatal("server options share a node")
				}
			}
		}
	}
	for _, tc := range []struct {
		name, body, server, kind, version, wrapper, restored string
		options                                              []*ast.ServerOption
	}{
		{"bare create", `CREATE SERVER s FOREIGN DATA WRAPPER w`, "s", "", "", "w", `CREATE SERVER "s" FOREIGN DATA WRAPPER "w"`, nil},
		{"guarded create", `CREATE SERVER IF NOT EXISTS s FOREIGN DATA WRAPPER w`, "s", "", "", "w", `CREATE SERVER IF NOT EXISTS "s" FOREIGN DATA WRAPPER "w"`, nil},
		{"decoded fields and options", `CREATE SERVER IF NOT EXISTS "Sér""ver" TYPE 'ty''pe' VERSION 'v''1' FOREIGN DATA WRAPPER "Fd""w" OPTIONS (HOST E'line\nend', "Op""t" 'v''é')`, `Sér"ver`, "ty'pe", "v'1", `Fd"w`, `CREATE SERVER IF NOT EXISTS "Sér""ver" TYPE 'ty''pe' VERSION 'v''1' FOREIGN DATA WRAPPER "Fd""w" OPTIONS("host" 'line
end', "Op""t" 'v''é')`, []*ast.ServerOption{{Name: "host", Value: "line\nend"}, {Name: `Op"t`, Value: "v'é"}}},
		{"null create version", `CREATE SERVER s VERSION NULL FOREIGN DATA WRAPPER w`, "s", "", "", "w", `CREATE SERVER "s" FOREIGN DATA WRAPPER "w"`, nil},
		{"empty create type and version", `CREATE SERVER s TYPE '' VERSION '' FOREIGN DATA WRAPPER w`, "s", "", "", "w", `CREATE SERVER "s" FOREIGN DATA WRAPPER "w"`, nil},
		{"valueless create option", `CREATE SERVER s FOREIGN DATA WRAPPER w OPTIONS (bare)`, "s", "", "", "w", `CREATE SERVER "s" FOREIGN DATA WRAPPER "w" OPTIONS("bare" '')`, []*ast.ServerOption{{Name: "bare"}}},
		{"ordered duplicate options", `CREATE SERVER s FOREIGN DATA WRAPPER w OPTIONS (dup 'one', dup 'two')`, "s", "", "", "w", `CREATE SERVER "s" FOREIGN DATA WRAPPER "w" OPTIONS("dup" 'one', "dup" 'two')`, []*ast.ServerOption{{Name: "dup", Value: "one"}, {Name: "dup", Value: "two"}}},
		{"unquoted names fold", `CREATE SERVER MiXeD TYPE 'MiXeD' FOREIGN DATA WRAPPER WrApPeR`, "mixed", "MiXeD", "", "wrapper", `CREATE SERVER "mixed" TYPE 'MiXeD' FOREIGN DATA WRAPPER "wrapper"`, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n, ok := mustParseOne(t, sql).(*ast.CreateServerStmt)
			if !ok || n.Name != tc.server || n.ServerType != tc.kind || n.Version != tc.version || n.Wrapper != tc.wrapper {
				t.Fatalf("CREATE SERVER = %#v", n)
			}
			checkSpan(t, sql, tc.body, n)
			checkOptions(t, n.Options, tc.options)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body, version, restored string
		options                       []*ast.ServerOption
		stable                        bool
	}{
		{"version and options", `ALTER SERVER "Sér""ver" VERSION 'v''2' OPTIONS (host 'new')`, "v'2", `ALTER SERVER "Sér""ver" VERSION 'v''2' OPTIONS("host" 'new')`, []*ast.ServerOption{{Name: "host", Value: "new"}}, true},
		{"version only", `ALTER SERVER "Sér""ver" VERSION 'v2'`, "v2", `ALTER SERVER "Sér""ver" VERSION 'v2'`, nil, true},
		{"options only", `ALTER SERVER "Sér""ver" OPTIONS (host 'new')`, "", `ALTER SERVER "Sér""ver" OPTIONS("host" 'new')`, []*ast.ServerOption{{Name: "host", Value: "new"}}, true},
		{"null version loses clause", `ALTER SERVER "Sér""ver" VERSION NULL`, "", `ALTER SERVER "Sér""ver"`, nil, false},
		{"empty version loses clause", `ALTER SERVER "Sér""ver" VERSION ''`, "", `ALTER SERVER "Sér""ver"`, nil, false},
		{"null version with options", `ALTER SERVER "Sér""ver" VERSION NULL OPTIONS (bare)`, "", `ALTER SERVER "Sér""ver" OPTIONS("bare" '')`, []*ast.ServerOption{{Name: "bare"}}, true},
		{"option actions", `ALTER SERVER "Sér""ver" OPTIONS (SET host 'a', ADD "Op""t" 'b', DROP old, bare)`, "", `ALTER SERVER "Sér""ver" OPTIONS(SET "host" 'a', ADD "Op""t" 'b', DROP "old", "bare" '')`, []*ast.ServerOption{{Name: "host", Value: "a", Action: int(ast.DEFELEM_SET)}, {Name: `Op"t`, Value: "b", Action: int(ast.DEFELEM_ADD)}, {Name: "old", Action: int(ast.DEFELEM_DROP)}, {Name: "bare"}}, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n, ok := mustParseOne(t, sql).(*ast.AlterServerStmt)
			if !ok || n.Name != `Sér"ver` || n.Version != tc.version {
				t.Fatalf("ALTER SERVER = %#v", n)
			}
			checkSpan(t, sql, tc.body, n)
			checkOptions(t, n.Options, tc.options)
			var out strings.Builder
			if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != tc.restored {
				t.Fatalf("Restore = %q / %v, want %q", out.String(), err, tc.restored)
			}
			if tc.stable {
				_ = restoreString(t, n)
			} else if stmt, err := pgparser.New().ParseOneStmt(out.String()); err == nil || stmt != nil {
				t.Fatal("version-only empty ALTER unexpectedly round-trips")
			}
		})
	}
	for _, tc := range []struct {
		name, body, server, restored string
		guarded                      bool
	}{
		{"drop single", `DROP SERVER MiXeD`, "mixed", `DROP SERVER "mixed"`, false},
		{"drop guarded", `DROP SERVER IF EXISTS "Sér""ver"`, `Sér"ver`, `DROP SERVER IF EXISTS "Sér""ver"`, true},
		{"drop multiple names cascade", `DROP SERVER "Sér""ver", ignored CASCADE`, `Sér"ver`, `DROP SERVER "Sér""ver", "ignored" CASCADE`, false},
		{"drop guarded multiple names restrict", `DROP SERVER IF EXISTS MiXeD, ignored RESTRICT`, "mixed", `DROP SERVER IF EXISTS "mixed", "ignored"`, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.DropServerStmt)
			if n.Name != tc.server || n.IfExists != tc.guarded {
				t.Fatalf("DROP SERVER = %#v", n)
			}
			checkSpan(t, sql, tc.body, n)
			var visited []ast.Node
			if got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node { visited = append(visited, node); return node }}); !ok || got != n || !reflect.DeepEqual(visited, []ast.Node{n}) {
				t.Fatalf("DROP Visitor = %#v", visited)
			}
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	for _, kind := range []string{"CREATE", "ALTER"} {
		t.Run(kind+" option visitor identity and writeback", func(t *testing.T) {
			body := kind + " SERVER s "
			if kind == "CREATE" {
				body += "FOREIGN DATA WRAPPER w "
			}
			n := mustParseOne(t, body+"OPTIONS (a 'one', b 'two')")
			var options []*ast.ServerOption
			switch stmt := n.(type) {
			case *ast.CreateServerStmt:
				options = stmt.Options
			case *ast.AlterServerStmt:
				options = stmt.Options
			}
			first, second, slot := options[0], options[1], &options[0]
			replacement := &ast.ServerOption{Name: "changed", Value: "new"}
			var visited []ast.Node
			got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				visited = append(visited, node)
				if node == first {
					return replacement
				}
				return node
			}})
			if !ok || got != n || !reflect.DeepEqual(visited, []ast.Node{n, first, second}) || &options[0] != slot || options[0] != replacement || options[1] != second || first.Value != "one" {
				t.Fatalf("option Visitor lost identity or writeback: %#v", visited)
			}
			var after []*ast.ServerOption
			switch stmt := n.(type) {
			case *ast.CreateServerStmt:
				after = stmt.Options
			case *ast.AlterServerStmt:
				after = stmt.Options
			}
			if &after[0] != slot || after[0] != replacement {
				t.Fatal("Visitor replaced the options slice")
			}
			_ = restoreString(t, n)
		})
	}
	for _, tc := range []struct{ body, near string }{
		{"CREATE SERVER s FOREIGN DATA WRAPPER )", "FOREIGN DATA WRAPPER )"},
		{"CREATE SERVER s TYPE ) FOREIGN DATA WRAPPER w", "CREATE SERVER s TYPE ) FOREIGN DATA WR"},
		{"ALTER SERVER s OPTIONS ()", "SERVER s OPTIONS ()"},
		{"ALTER SERVER s VERSION )", "SERVER s VERSION )"},
		{"DROP SERVER IF EXISTS )", "SERVER IF EXISTS )"},
	} {
		t.Run("invalid "+tc.body, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.body
			stmt, err := p.ParseOneStmt(sql)
			diags := pgparser.ParseDiagnostics(err)
			var parseErr *pgparser.ParseError
			start := strings.Index(sql, ")")
			want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + 1)}
			wantMessage := "syntax error at line 1 near \"" + tc.near + "\""
			if stmt != nil || len(diags) != 1 || diags[0].Code != "42000" || diags[0].Span != want || !errors.As(err, &parseErr) || parseErr.Position != start+1 || diags[0].Message != wantMessage || parseErr.Message != wantMessage {
				t.Fatalf("invalid SERVER = %T / %v / %#v, want one diagnostic at %v", stmt, err, diags, want)
			}
			if _, err := p.ParseOneStmt("CREATE SERVER later FOREIGN DATA WRAPPER w"); err != nil {
				t.Fatalf("parser reuse: %v", err)
			}
		})
	}
	t.Run("parser reuse retains options and clears omitted fields", func(t *testing.T) {
		p := pgparser.New()
		const sql = "/*é*/ CREATE SERVER old TYPE 'kind' VERSION 'v1' FOREIGN DATA WRAPPER w OPTIONS (a 'one', b 'two')"
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		old := stmt.(*ast.CreateServerStmt)
		first, second, slot, oldSpan := old.Options[0], old.Options[1], &old.Options[0], old.Span()
		if _, err := p.ParseOneStmt("ALTER SERVER broken OPTIONS ()"); err == nil {
			t.Fatal("invalid options accepted")
		}
		stmt, err = p.ParseOneStmt("ALTER SERVER later OPTIONS (a 'new')")
		if err != nil {
			t.Fatal(err)
		}
		next := stmt.(*ast.AlterServerStmt)
		stmt, err = p.ParseOneStmt("CREATE SERVER fresh FOREIGN DATA WRAPPER other")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.CreateServerStmt)
		if old.Name != "old" || old.ServerType != "kind" || old.Version != "v1" || old.Wrapper != "w" || old.Span() != oldSpan || &old.Options[0] != slot || old.Options[0] != first || old.Options[1] != second || first.Value != "one" || second.Value != "two" || next.Version != "" || next.Options[0] == first || next.Options[0].Value != "new" || fresh.Options != nil || fresh.Version != "" || fresh.ServerType != "" {
			t.Fatal("parser reuse changed or shared SERVER state")
		}
		checkOptions(t, old.Options, []*ast.ServerOption{{Name: "a", Value: "one"}, {Name: "b", Value: "two"}})
	})
}

func TestUserMappingConstructionAlignment(t *testing.T) {
	spanOf := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			return loc.InvalidSpan()
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkSpan := func(t *testing.T, sql, raw string, n ast.Node) {
		t.Helper()
		if want := spanOf(sql, raw); !want.Valid() || n.Span() != want {
			t.Fatalf("%T span = %v, want %q at %v", n, n.Span(), raw, want)
		}
	}
	type optionCase struct {
		raw, defRaw, name, argRaw, value string
		action                           ast.DefElemAction
	}
	createOptions := []optionCase{
		{`"Op""t" 'v''é'`, `"Op""t" 'v''é'`, `Op"t`, `'v''é'`, "v'é", ast.DEFELEM_UNSPEC},
		{"bare", "bare", "bare", "", "", ast.DEFELEM_UNSPEC},
	}
	alterOptions := []optionCase{
		{`SET host 'new'`, `host 'new'`, "host", `'new'`, "new", ast.DEFELEM_SET},
		{`ADD "Op""t" 'v''é'`, `"Op""t" 'v''é'`, `Op"t`, `'v''é'`, "v'é", ast.DEFELEM_ADD},
		{"DROP old", "DROP old", "old", "", "", ast.DEFELEM_DROP},
		{"bare", "bare", "bare", "", "", ast.DEFELEM_UNSPEC},
	}
	checkOptions := func(t *testing.T, sql string, got *ast.List, want []optionCase) {
		t.Helper()
		if want == nil {
			if got != nil {
				t.Fatalf("omitted options = %#v, want nil", got)
			}
			return
		}
		if got == nil || got.Items == nil || len(got.Items) != len(want) {
			t.Fatalf("options = %#v, want %d items", got, len(want))
		}
		// The list keeps its first reduction span, not the whole OPTIONS clause.
		checkSpan(t, sql, want[0].raw, got)
		for i, w := range want {
			def, ok := got.Items[i].(*ast.DefElem)
			if !ok || def.Defname != w.name || def.Defnamespace != "" || def.Location != -1 || def.Defaction != int(w.action) {
				t.Fatalf("option %d = %#v, want %#v", i, got.Items[i], w)
			}
			checkSpan(t, sql, w.defRaw, def)
			if w.argRaw == "" {
				if def.Arg != nil {
					t.Fatalf("option %d argument = %#v, want nil", i, def.Arg)
				}
			} else {
				arg, ok := def.Arg.(*ast.String)
				if !ok || arg.Str != w.value {
					t.Fatalf("option %d argument = %#v, want %q", i, def.Arg, w.value)
				}
				checkSpan(t, sql, w.argRaw, arg)
			}
		}
	}
	for _, role := range []struct {
		name, raw, decoded, restored string
		kind                         ast.RoleSpecType
		quote                        lex.QuoteStyle
	}{
		{"USER alias", "UsEr", "", "CURRENT_USER", ast.ROLESPEC_CURRENT_USER, lex.QuoteUnquoted},
		{"current user", "CURRENT_USER", "", "CURRENT_USER", ast.ROLESPEC_CURRENT_USER, lex.QuoteUnquoted},
		{"current role", "CURRENT_ROLE", "", "CURRENT_ROLE", ast.ROLESPEC_CURRENT_ROLE, lex.QuoteUnquoted},
		{"session user", "SESSION_USER", "", "SESSION_USER", ast.ROLESPEC_SESSION_USER, lex.QuoteUnquoted},
		{"public keyword", "PUBLIC", "public", "PUBLIC", ast.ROLESPEC_PUBLIC, lex.QuoteUnquoted},
		{"quoted public", `"public"`, "public", `"public"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
		{"quoted user", `"user"`, "user", `"user"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
		{"quoted current user", `"current_user"`, "current_user", `"current_user"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
		{"quoted current role", `"current_role"`, "current_role", `"current_role"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
		{"quoted session user", `"session_user"`, "session_user", `"session_user"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
		{"unquoted name", "AppRole", "approle", `"approle"`, ast.ROLESPEC_CSTRING, lex.QuoteUnquoted},
		{"decoded quoted name", `"Rô""le"`, `Rô"le`, `"Rô""le"`, ast.ROLESPEC_CSTRING, lex.QuoteDouble},
	} {
		for _, guarded := range []bool{false, true} {
			name := role.name + " plain lifecycle"
			if guarded {
				name = role.name + " guarded lifecycle"
			}
			t.Run(name, func(t *testing.T) {
				checkRole := func(sql string, got *ast.RoleSpec) {
					t.Helper()
					if got == nil || got.Roletype != int(role.kind) || got.Location != 0 {
						t.Fatalf("authentication = %#v, want %v", got, role.kind)
					}
					checkSpan(t, sql, role.raw, got)
					want := lex.Ident{}
					if role.decoded != "" {
						want = lex.Ident{Name: role.decoded, Raw: role.raw, Quote: role.quote, Span: spanOf(sql, role.raw)}
					}
					if got.Rolename != want {
						t.Fatalf("authentication name = %#v, want %#v", got.Rolename, want)
					}
					var out strings.Builder
					if err := got.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != role.restored {
						t.Fatalf("role Restore = %q / %v, want %q", out.String(), err, role.restored)
					}
				}
				createHead, dropHead := "CREATE USER MAPPING ", "DROP USER MAPPING "
				if guarded {
					createHead += "IF NOT EXISTS "
					dropHead += "IF EXISTS "
				}
				tail := "FOR " + role.raw + ` SERVER "Sér""ver"`
				createBody := createHead + tail
				var wantCreate []optionCase
				if guarded {
					createBody += ` OPTIONS ("Op""t" 'v''é', bare)`
					wantCreate = createOptions
				}
				createSQL := "/*é*/ " + createBody
				created := mustParseOne(t, createSQL).(*ast.CreateUserMappingStmt)
				if created.IfNotExists != guarded || created.Servername != `Sér"ver` {
					t.Fatalf("CREATE USER MAPPING = %#v", created)
				}
				checkSpan(t, createSQL, createBody, created)
				checkRole(createSQL, created.User)
				checkOptions(t, createSQL, created.Options, wantCreate)
				restoreString(t, created)
				alterBody := "ALTER USER MAPPING " + tail + ` OPTIONS (SET host 'new', ADD "Op""t" 'v''é', DROP old, bare)`
				alterSQL := "/*é*/ " + alterBody
				altered := mustParseOne(t, alterSQL).(*ast.AlterUserMappingStmt)
				if altered.Servername != `Sér"ver` {
					t.Fatalf("ALTER USER MAPPING = %#v", altered)
				}
				checkSpan(t, alterSQL, alterBody, altered)
				checkRole(alterSQL, altered.User)
				checkOptions(t, alterSQL, altered.Options, alterOptions)
				restoreString(t, altered)
				dropBody := dropHead + tail
				dropSQL := "/*é*/ " + dropBody
				dropped := mustParseOne(t, dropSQL).(*ast.DropUserMappingStmt)
				if dropped.MissingOk != guarded || dropped.Servername != `Sér"ver` {
					t.Fatalf("DROP USER MAPPING = %#v", dropped)
				}
				checkSpan(t, dropSQL, dropBody, dropped)
				checkRole(dropSQL, dropped.User)
				restoreString(t, dropped)
			})
		}
	}
	for _, tc := range []struct {
		name, body string
		guarded    bool
		options    []optionCase
	}{
		{"plain create retains duplicate options", `CREATE USER MAPPING FOR USER SERVER MiXeD OPTIONS (dup 'one', dup 'two')`, false, []optionCase{{`dup 'one'`, `dup 'one'`, "dup", `'one'`, "one", ast.DEFELEM_UNSPEC}, {`dup 'two'`, `dup 'two'`, "dup", `'two'`, "two", ast.DEFELEM_UNSPEC}}},
		{"guarded create nil options", `CREATE USER MAPPING IF NOT EXISTS FOR USER SERVER MiXeD`, true, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.CreateUserMappingStmt)
			if n.IfNotExists != tc.guarded || n.Servername != "mixed" {
				t.Fatalf("CREATE USER MAPPING = %#v", n)
			}
			checkSpan(t, sql, tc.body, n)
			checkOptions(t, sql, n.Options, tc.options)
			restoreString(t, n)
		})
	}
	for _, kind := range []string{"CREATE", "ALTER", "DROP"} {
		t.Run(kind+" visitor identity and replacement", func(t *testing.T) {
			body := kind + " USER MAPPING FOR USER SERVER s"
			if kind != "DROP" {
				body += " OPTIONS (a 'one')"
			}
			n := mustParseOne(t, body)
			var oldRole *ast.RoleSpec
			var oldList *ast.List
			switch stmt := n.(type) {
			case *ast.CreateUserMappingStmt:
				oldRole, oldList = stmt.User, stmt.Options
			case *ast.AlterUserMappingStmt:
				oldRole, oldList = stmt.User, stmt.Options
			case *ast.DropUserMappingStmt:
				oldRole = stmt.User
			}
			want := []ast.Node{n, oldRole}
			if oldList != nil {
				def := oldList.Items[0].(*ast.DefElem)
				want = append(want, oldList, def, def.Arg)
			}
			var visited []ast.Node
			if got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node { visited = append(visited, node); return node }}); !ok || got != n || !reflect.DeepEqual(visited, want) {
				t.Fatalf("native Visitor order = %#v, want %#v", visited, want)
			}
			replacement := mustParseOne(t, `CREATE USER MAPPING FOR "Other" SERVER next OPTIONS (b 'two')`).(*ast.CreateUserMappingStmt)
			visited = nil
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					visited = append(visited, node)
					if node == oldRole {
						return replacement.User, true
					}
					if oldList != nil && node == oldList {
						return replacement.Options, true
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			want = []ast.Node{n, oldRole}
			if oldList != nil {
				want = append(want, oldList)
			}
			if !ok || got != n || !reflect.DeepEqual(visited, want) || oldRole.Roletype != int(ast.ROLESPEC_CURRENT_USER) {
				t.Fatalf("replacement Visitor = %#v", visited)
			}
			switch stmt := n.(type) {
			case *ast.CreateUserMappingStmt:
				if stmt.User != replacement.User || stmt.Options != replacement.Options {
					t.Fatal("CREATE Visitor did not retain replacement pointers")
				}
			case *ast.AlterUserMappingStmt:
				if stmt.User != replacement.User || stmt.Options != replacement.Options {
					t.Fatal("ALTER Visitor did not retain replacement pointers")
				}
			case *ast.DropUserMappingStmt:
				if stmt.User != replacement.User {
					t.Fatal("DROP Visitor did not retain replacement pointer")
				}
			}
			if oldList != nil && oldList.Items[0].(*ast.DefElem).Arg.(*ast.String).Str != "one" {
				t.Fatal("Visitor mutated the replaced option list")
			}
			wantSQL := kind + ` USER MAPPING FOR "Other" SERVER "s"`
			if oldList != nil {
				wantSQL += ` OPTIONS ("b" 'two')`
			}
			if restored := restoreString(t, n); restored != wantSQL {
				t.Fatalf("restored visitor edits = %q, want %q", restored, wantSQL)
			}
		})
	}
	for _, tc := range []struct{ body, near string }{
		{"CREATE USER MAPPING FOR ) SERVER s", "USER MAPPING FOR ) SERVER s"},
		{"CREATE USER MAPPING FOR USER SERVER s OPTIONS ()", "SERVER s OPTIONS ()"},
		{"ALTER USER MAPPING FOR USER SERVER s OPTIONS ()", "SERVER s OPTIONS ()"},
		{"DROP USER MAPPING FOR USER SERVER )", "FOR USER SERVER )"},
	} {
		t.Run("invalid "+tc.body, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ " + tc.body
			stmt, err := p.ParseOneStmt(sql)
			diags := pgparser.ParseDiagnostics(err)
			var parseErr *pgparser.ParseError
			want := spanOf(sql, ")")
			wantMessage := "syntax error at line 1 near \"" + tc.near + "\""
			if stmt != nil || len(diags) != 1 || diags[0].Code != "42000" || diags[0].Span != want || !errors.As(err, &parseErr) || parseErr.Position != int(want.End) || diags[0].Message != wantMessage || parseErr.Message != wantMessage {
				t.Fatalf("invalid USER MAPPING = %T / %v / %#v, want one diagnostic at %v", stmt, err, diags, want)
			}
			if _, err := p.ParseOneStmt("CREATE USER MAPPING FOR USER SERVER later"); err != nil {
				t.Fatalf("parser reuse: %v", err)
			}
		})
	}
	t.Run("parser reuse preserves native children and clears flags", func(t *testing.T) {
		p := pgparser.New()
		const body = `CREATE USER MAPPING IF NOT EXISTS FOR "Rô""le" SERVER old OPTIONS ("Op""t" 'v''é', bare)`
		const sql = "/*é*/ " + body
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		old := stmt.(*ast.CreateUserMappingStmt)
		role, list, first, arg := old.User, old.Options, old.Options.Items[0], old.Options.Items[0].(*ast.DefElem).Arg
		if _, err := p.ParseOneStmt("ALTER USER MAPPING FOR USER SERVER broken OPTIONS ()"); err == nil {
			t.Fatal("invalid mapping options accepted")
		}
		stmt, err = p.ParseOneStmt("CREATE USER MAPPING FOR USER SERVER fresh")
		if err != nil {
			t.Fatal(err)
		}
		next := stmt.(*ast.CreateUserMappingStmt)
		stmt, err = p.ParseOneStmt("ALTER USER MAPPING FOR SESSION_USER SERVER later OPTIONS (b 'new')")
		if err != nil {
			t.Fatal(err)
		}
		later := stmt.(*ast.AlterUserMappingStmt)
		if old.User != role || old.Options != list || list.Items[0] != first || first.(*ast.DefElem).Arg != arg || !old.IfNotExists || old.Servername != "old" || role.Rolename.Name != `Rô"le` || next.IfNotExists || next.Options != nil || next.User == role || next.User.Roletype != int(ast.ROLESPEC_CURRENT_USER) || later.User == role || later.Options == list || later.Options.Items[0] == first || later.Options.Items[0].(*ast.DefElem).Arg == arg {
			t.Fatal("parser reuse changed or shared USER MAPPING state")
		}
		checkSpan(t, sql, body, old)
		checkSpan(t, sql, `"Rô""le"`, role)
		checkOptions(t, sql, list, createOptions)
		restoreString(t, old)
	})
}

func TestForeignSchemaImportConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	type relation struct {
		raw, nameRaw string
		names, parts []string
		only         bool
	}
	type option struct {
		name, raw, argRaw, text string
	}
	if ast.FDW_IMPORT_SCHEMA_ALL != 0 || ast.FDW_IMPORT_SCHEMA_LIMIT_TO != 1 || ast.FDW_IMPORT_SCHEMA_EXCEPT != 2 {
		t.Fatal("foreign schema import flag values changed")
	}
	for _, tc := range []struct {
		name, body, remote, server, into, restored string
		listType                                   ast.ImportForeignSchemaType
		tables                                     []relation
		options                                    []option
	}{
		{
			name: "all tables without options", body: `IMPORT FOREIGN SCHEMA ReMoTe FROM SERVER SeRvEr INTO LoCaL`,
			remote: "remote", server: "server", into: "local",
			restored: `IMPORT FOREIGN SCHEMA "remote" FROM SERVER "server" INTO "local"`,
		},
		{
			name: "all tables decoded names and options", body: `IMPORT FOREIGN SCHEMA "Ré""m" FROM SERVER "Sé""r" INTO "Lö""c" OPTIONS (bare, "Ké" 'O''é', empty '', dollar $q$é$q$, dup 'one', dup 'two')`,
			remote: `Ré"m`, server: `Sé"r`, into: `Lö"c`,
			options: []option{
				{name: "bare", raw: "bare"},
				{name: "Ké", raw: `"Ké" 'O''é'`, argRaw: `'O''é'`, text: "O'é"},
				{name: "empty", raw: "empty ''", argRaw: "''"},
				{name: "dollar", raw: "dollar $q$é$q$", argRaw: "$q$é$q$", text: "é"},
				{name: "dup", raw: "dup 'one'", argRaw: "'one'", text: "one"},
				{name: "dup", raw: "dup 'two'", argRaw: "'two'", text: "two"},
			},
			restored: `IMPORT FOREIGN SCHEMA "Ré""m" FROM SERVER "Sé""r" INTO "Lö""c" OPTIONS ("bare", "Ké" 'O''é', "empty" '', "dollar" 'é', "dup" 'one', "dup" 'two')`,
		},
		{
			name: "limit one table", body: `IMPORT FOREIGN SCHEMA r LIMIT TO (MiXeD) FROM SERVER s INTO l`,
			remote: "r", server: "s", into: "l", listType: ast.FDW_IMPORT_SCHEMA_LIMIT_TO,
			tables:   []relation{{raw: "MiXeD", nameRaw: "MiXeD", names: []string{"mixed"}, parts: []string{"MiXeD"}}},
			restored: `IMPORT FOREIGN SCHEMA "r" LIMIT TO ("mixed") FROM SERVER "s" INTO "l"`,
		},
		{
			name: "except qualified ONLY table", body: `IMPORT FOREIGN SCHEMA r EXCEPT (ONLY "Σ"."T""é") FROM SERVER s INTO l`,
			remote: "r", server: "s", into: "l", listType: ast.FDW_IMPORT_SCHEMA_EXCEPT,
			tables:   []relation{{raw: `ONLY "Σ"."T""é"`, nameRaw: `"Σ"."T""é"`, names: []string{"Σ", `T"é`}, parts: []string{`"Σ"`, `"T""é"`}, only: true}},
			restored: `IMPORT FOREIGN SCHEMA "r" EXCEPT (ONLY "Σ"."T""é") FROM SERVER "s" INTO "l"`,
		},
		{
			name: "limit relation variants and options", body: `IMPORT FOREIGN SCHEMA r LIMIT TO (CaT."Sçh"."T""é" *, ONLY Sc.t, ONLY (PaR), MiXeD) FROM SERVER s INTO l OPTIONS (flag, flag 'same')`,
			remote: "r", server: "s", into: "l", listType: ast.FDW_IMPORT_SCHEMA_LIMIT_TO,
			tables: []relation{
				{raw: `CaT."Sçh"."T""é" *`, nameRaw: `CaT."Sçh"."T""é"`, names: []string{"cat", "Sçh", `T"é`}, parts: []string{"CaT", `"Sçh"`, `"T""é"`}},
				{raw: "ONLY Sc.t", nameRaw: "Sc.t", names: []string{"sc", "t"}, parts: []string{"Sc", "t"}, only: true},
				{raw: "ONLY (PaR)", nameRaw: "PaR", names: []string{"par"}, parts: []string{"PaR"}, only: true},
				{raw: "MiXeD", nameRaw: "MiXeD", names: []string{"mixed"}, parts: []string{"MiXeD"}},
			},
			options:  []option{{name: "flag", raw: "flag"}, {name: "flag", raw: "flag 'same'", argRaw: "'same'", text: "same"}},
			restored: `IMPORT FOREIGN SCHEMA "r" LIMIT TO ("cat"."Sçh"."T""é", ONLY "sc"."t", ONLY "par", "mixed") FROM SERVER "s" INTO "l" OPTIONS ("flag", "flag" 'same')`,
		},
		{
			name: "except duplicate tables and options", body: `IMPORT FOREIGN SCHEMA r EXCEPT (dup, dup) FROM SERVER s INTO l OPTIONS (dup 'same', dup 'same')`,
			remote: "r", server: "s", into: "l", listType: ast.FDW_IMPORT_SCHEMA_EXCEPT,
			tables: []relation{
				{raw: "dup", nameRaw: "dup", names: []string{"dup"}, parts: []string{"dup"}},
				{raw: "dup", nameRaw: "dup", names: []string{"dup"}, parts: []string{"dup"}},
			},
			options:  []option{{name: "dup", raw: "dup 'same'", argRaw: "'same'", text: "same"}, {name: "dup", raw: "dup 'same'", argRaw: "'same'", text: "same"}},
			restored: `IMPORT FOREIGN SCHEMA "r" EXCEPT ("dup", "dup") FROM SERVER "s" INTO "l" OPTIONS ("dup" 'same', "dup" 'same')`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/\n" + tc.body
			n := mustParseOne(t, sql).(*ast.ImportForeignSchemaStmt)
			if n.RemoteSchema != tc.remote || n.Server != tc.server || n.Into != tc.into || n.ListType != tc.listType {
				t.Fatalf("import payload = %#v", n)
			}
			assertSpan(t, sql, n, tc.body)
			if (n.TableList == nil) != (tc.tables == nil) || (n.OptionDefs == nil) != (tc.options == nil) {
				t.Fatalf("import list nilness = %#v / %#v", n.TableList, n.OptionDefs)
			}
			if n.TableList != nil {
				if n.TableList == n.OptionDefs || len(n.TableList.Items) != len(tc.tables) {
					t.Fatalf("table list = %#v", n.TableList)
				}
				tableSources := make([]string, len(tc.tables))
				for i, table := range tc.tables {
					tableSources[i] = table.raw
				}
				assertSpan(t, sql, n.TableList, strings.Join(tableSources, ", "))
				for i, want := range tc.tables {
					source := n.TableList.Items[i].(*ast.TableSource)
					table := source.Source.(*ast.TableName)
					if source.Only != want.only || source.Lateral || source.Alias != (lex.Ident{Span: loc.InvalidSpan()}) || source.Columns != nil || source.ColDefs != nil || source.TableSample != nil ||
						table.Relpersistence != 0 || table.DBInfo != nil || table.TableInfo != nil || table.IndexHints != nil || table.PartitionNames != nil || len(table.Name.Parts) != len(want.names) {
						t.Fatalf("table %d = %#v / %#v", i, source, table)
					}
					assertSpan(t, sql, source, want.raw)
					assertSpan(t, sql, table, want.nameRaw)
					if table.Name.Span != table.Span() {
						t.Fatalf("table %d name span = %v, table = %v", i, table.Name.Span, table.Span())
					}
					for j, part := range table.Name.Parts {
						quote := lex.QuoteUnquoted
						if strings.HasPrefix(want.parts[j], `"`) {
							quote = lex.QuoteDouble
						}
						if raw, err := part.Span.Slice(sql); err != nil || raw != want.parts[j] || part.Raw != raw || part.Name != want.names[j] || part.Quote != quote {
							t.Fatalf("table %d part %d = %#v / %q / %v", i, j, part, raw, err)
						}
					}
					for _, earlier := range n.TableList.Items[:i] {
						previous := earlier.(*ast.TableSource)
						previousTable := previous.Source.(*ast.TableName)
						if source == previous || table == previousTable || &table.Name.Parts[0] == &previousTable.Name.Parts[0] || previous.Span().End > source.Span().Start {
							t.Fatal("table occurrences share nodes, name storage or byte ranges")
						}
					}
				}
			}
			var names []string
			if n.OptionDefs != nil {
				if len(n.OptionDefs.Items) != len(tc.options) {
					t.Fatalf("option definitions = %#v", n.OptionDefs)
				}
				assertSpan(t, sql, n.OptionDefs, tc.options[0].raw)
				for i, want := range tc.options {
					d := n.OptionDefs.Items[i].(*ast.DefElem)
					names = append(names, want.name)
					if d.Defname != want.name || d.Defnamespace != "" || d.Defaction != int(ast.DEFELEM_UNSPEC) || d.Location != -1 {
						t.Fatalf("option %d = %#v", i, d)
					}
					assertSpan(t, sql, d, want.raw)
					if want.argRaw == "" {
						if d.Arg != nil {
							t.Fatalf("bare option %d argument = %#v", i, d.Arg)
						}
					} else {
						arg := d.Arg.(*ast.String)
						if arg.Str != want.text {
							t.Fatalf("option %d string = %q, want %q", i, arg.Str, want.text)
						}
						assertSpan(t, sql, arg, want.argRaw)
					}
					for _, earlier := range n.OptionDefs.Items[:i] {
						previous := earlier.(*ast.DefElem)
						if d == previous || (d.Arg != nil && d.Arg == previous.Arg) || previous.Span().End > d.Span().Start {
							t.Fatal("option occurrences share nodes, arguments or byte ranges")
						}
					}
				}
			}
			if !reflect.DeepEqual(n.Options, names) {
				t.Fatalf("legacy option names = %#v, want %#v", n.Options, names)
			}
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	t.Run("Visitor child and list writeback", func(t *testing.T) {
		const body = "IMPORT FOREIGN SCHEMA r LIMIT TO (a) FROM SERVER s INTO l OPTIONS (alpha 'old')"
		n := mustParseOne(t, body).(*ast.ImportForeignSchemaStmt)
		tables, options := n.TableList, n.OptionDefs
		source, def := tables.Items[0].(*ast.TableSource), options.Items[0].(*ast.DefElem)
		oldTable, oldArg := source.Source.(*ast.TableName), def.Arg.(*ast.String)
		fresh := mustParseOne(t, "IMPORT FOREIGN SCHEMA r EXCEPT (ONLY b) FROM SERVER s INTO l OPTIONS (beta 'fresh')").(*ast.ImportForeignSchemaStmt)
		newTable := fresh.TableList.Items[0].(*ast.TableSource).Source.(*ast.TableName)
		newArg := fresh.OptionDefs.Items[0].(*ast.DefElem).Arg
		var seen []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			if node == oldTable {
				return newTable, true
			}
			if node == oldArg {
				return newArg, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, tables, source, oldTable, options, def, oldArg}) || source.Source != newTable || def.Arg != newArg || n.TableList != tables || n.OptionDefs != options {
			t.Fatal("import Visitor lost the concrete root, traversal order or child writeback")
		}
		if got := restoreString(t, n); got != `IMPORT FOREIGN SCHEMA "r" LIMIT TO ("b") FROM SERVER "s" INTO "l" OPTIONS ("alpha" 'fresh')` {
			t.Fatalf("child-replaced Restore = %q", got)
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == tables {
				return fresh.TableList, true
			}
			if node == options {
				return fresh.OptionDefs, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.TableList != fresh.TableList || n.OptionDefs != fresh.OptionDefs || n.ListType != ast.FDW_IMPORT_SCHEMA_LIMIT_TO || !reflect.DeepEqual(n.Options, []string{"alpha"}) || oldTable.Name.Parts[0].Name != "a" || oldArg.Str != "old" {
			t.Fatal("list writeback changed selection, legacy names or retained children")
		}
		if got := restoreString(t, n); got != `IMPORT FOREIGN SCHEMA "r" LIMIT TO (ONLY "b") FROM SERVER "s" INTO "l" OPTIONS ("beta" 'fresh')` {
			t.Fatalf("list-replaced Restore = %q", got)
		}
		assertSpan(t, body, n, body)
	})
	t.Run("diagnostics and parser reuse", func(t *testing.T) {
		const body = `IMPORT FOREIGN SCHEMA "Ré" EXCEPT ("Σ"."T", "Σ"."T") FROM SERVER "Sé" INTO "Lö" OPTIONS (dup 'same', dup 'same')`
		sql := "/*é*/\n" + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.ImportForeignSchemaStmt)
		tables, options := n.TableList, n.OptionDefs
		s0, s1 := tables.Items[0].(*ast.TableSource), tables.Items[1].(*ast.TableSource)
		t0, t1 := s0.Source.(*ast.TableName), s1.Source.(*ast.TableName)
		d0, d1 := options.Items[0].(*ast.DefElem), options.Items[1].(*ast.DefElem)
		a0, a1 := d0.Arg, d1.Arg
		for _, bad := range []string{
			"IMPORT FOREIGN SCHEMA ;",
			"IMPORT FOREIGN SCHEMA r LIMIT TO ()",
			"IMPORT FOREIGN SCHEMA r EXCEPT (a, ;",
			"IMPORT FOREIGN SCHEMA r LIMIT TO (ONLY ;",
			"IMPORT FOREIGN SCHEMA r FROM SERVER ;",
			"IMPORT FOREIGN SCHEMA r FROM SERVER s INTO ;",
			"IMPORT FOREIGN SCHEMA r FROM SERVER s INTO l OPTIONS ()",
			"IMPORT FOREIGN SCHEMA r FROM SERVER s INTO l OPTIONS (key 'v', ;",
		} {
			invalid := "/*é*/\n" + bad
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != invalid[len(invalid)-1:] || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("diagnostic span = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("IMPORT FOREIGN SCHEMA fresh LIMIT TO (next) FROM SERVER srv INTO dst OPTIONS (new 'value')")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.ImportForeignSchemaStmt)
			if fresh == n || fresh.RemoteSchema != "fresh" || fresh.Server != "srv" || fresh.Into != "dst" || fresh.ListType != ast.FDW_IMPORT_SCHEMA_LIMIT_TO || fresh.TableList == tables || fresh.OptionDefs == options || len(fresh.TableList.Items) != 1 || len(fresh.OptionDefs.Items) != 1 || !reflect.DeepEqual(fresh.Options, []string{"new"}) || fresh.TableList.Items[0] == s0 || fresh.TableList.Items[0] == s1 || fresh.OptionDefs.Items[0] == d0 || fresh.OptionDefs.Items[0] == d1 {
				t.Fatalf("reused import = %#v", fresh)
			}
		}
		stmt, err = p.ParseOneStmt("IMPORT FOREIGN SCHEMA later FROM SERVER srv INTO dst")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.ImportForeignSchemaStmt)
		if fresh == n || fresh.RemoteSchema != "later" || fresh.ListType != ast.FDW_IMPORT_SCHEMA_ALL || fresh.TableList != nil || fresh.OptionDefs != nil || fresh.Options != nil ||
			n.RemoteSchema != "Ré" || n.Server != "Sé" || n.Into != "Lö" || n.ListType != ast.FDW_IMPORT_SCHEMA_EXCEPT || !reflect.DeepEqual(n.Options, []string{"dup", "dup"}) || n.TableList != tables || n.OptionDefs != options ||
			len(tables.Items) != 2 || len(options.Items) != 2 || tables.Items[0] != s0 || tables.Items[1] != s1 || options.Items[0] != d0 || options.Items[1] != d1 || s0.Source != t0 || s1.Source != t1 || d0.Arg != a0 || d1.Arg != a1 ||
			t0.Name.Parts[0].Name != "Σ" || t0.Name.Parts[1].Name != "T" || t1.Name.Parts[0].Name != "Σ" || t1.Name.Parts[1].Name != "T" || a0.(*ast.String).Str != "same" || a1.(*ast.String).Str != "same" {
			t.Fatal("parser reuse changed retained import fields, lists or children")
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, tables, `"Σ"."T", "Σ"."T"`)
		assertSpan(t, sql, s0, `"Σ"."T"`)
		assertSpan(t, sql, t0, `"Σ"."T"`)
		assertSpan(t, sql, options, "dup 'same'")
		assertSpan(t, sql, a0, "'same'")
		if got := restoreString(t, n); got != `IMPORT FOREIGN SCHEMA "Ré" EXCEPT ("Σ"."T", "Σ"."T") FROM SERVER "Sé" INTO "Lö" OPTIONS ("dup" 'same', "dup" 'same')` {
			t.Fatalf("retained import Restore = %q", got)
		}
	})
}
func TestObjectSchemaConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if !ast.NodePresent(node) {
			t.Fatalf("missing node for span %q", want)
		}
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	parse := func(t *testing.T, body string) (*ast.AlterObjectSchemaStmt, string) {
		t.Helper()
		const prefix = "/*é*/\n"
		sql := prefix + body
		n := mustParseOne(t, sql).(*ast.AlterObjectSchemaStmt)
		if n.Newschema != `N"é` || n.Span() != (loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}) {
			t.Fatalf("schema/root span = %#v / %v", n, n.Span())
		}
		restoreString(t, n)
		return n, sql
	}
	checkVisitor := func(t *testing.T, n *ast.AlterObjectSchemaStmt, child ast.Node, wantOK bool) {
		t.Helper()
		rootVisits, childVisits := 0, 0
		node, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == n {
				rootVisits++
			}
			if node == child {
				childVisits++
			}
			return node
		}})
		if ok != wantOK || node != n || rootVisits != 1 || childVisits != 1 {
			t.Fatalf("Visitor = %T/%v, root=%d child=%d, want success=%v", node, ok, rootVisits, childVisits, wantOK)
		}
	}
	for _, tc := range []struct {
		name, command string
		kind          ast.ObjectType
		accessMethod  bool
	}{
		{"collation", "COLLATION", ast.OBJECT_COLLATION, false},
		{"conversion", "CONVERSION", ast.OBJECT_CONVERSION, false},
		{"domain", "DOMAIN", ast.OBJECT_DOMAIN, false},
		{"operator class", "OPERATOR CLASS", ast.OBJECT_OPCLASS, true},
		{"operator family", "OPERATOR FAMILY", ast.OBJECT_OPFAMILY, true},
		{"statistics", "STATISTICS", ast.OBJECT_STATISTIC_EXT, false},
		{"text search parser", "TEXT SEARCH PARSER", ast.OBJECT_TSPARSER, false},
		{"text search dictionary", "TEXT SEARCH DICTIONARY", ast.OBJECT_TSDICTIONARY, false},
		{"text search template", "TEXT SEARCH TEMPLATE", ast.OBJECT_TSTEMPLATE, false},
		{"text search configuration", "TEXT SEARCH CONFIGURATION", ast.OBJECT_TSCONFIGURATION, false},
		{"type", "TYPE", ast.OBJECT_TYPE, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const target = `"Σ"."O""é"`
			body := "ALTER " + tc.command + " " + target
			if tc.accessMethod {
				body += ` USING "Mé"`
			}
			body += ` SET SCHEMA "N""é"`
			n, sql := parse(t, body)
			list, ok := n.Object.(*ast.List)
			if !ok || n.ObjectType != tc.kind || n.Relation != nil || n.MissingOk {
				t.Fatalf("native list target = %#v", n)
			}
			want := []string{"Σ", `O"é`}
			if tc.accessMethod {
				want = append([]string{"Mé"}, want...)
			}
			if len(list.Items) != len(want) {
				t.Fatalf("target list = %#v, want %q", list, want)
			}
			assertSpan(t, sql, list, target)
			for i, text := range want {
				part, ok := list.Items[i].(*ast.String)
				if !ok || part.Str != text {
					t.Fatalf("target part %d = %#v, want %q", i, list.Items[i], text)
				}
				if tc.accessMethod && i == 0 {
					if part.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic access method span = %v", part.Span())
					}
					continue
				}
				assertSpan(t, sql, part, `"`+strings.ReplaceAll(text, `"`, `""`)+`"`)
			}
			checkVisitor(t, n, list, true)
			other, _ := parse(t, body)
			otherList := other.Object.(*ast.List)
			if otherList == list {
				t.Fatal("separate statements share the object list")
			}
			for i := range list.Items {
				if otherList.Items[i] == list.Items[i] {
					t.Fatalf("separate statements share target part %d", i)
				}
			}
		})
	}
	t.Run("extension scalar", func(t *testing.T) {
		n, _ := parse(t, `ALTER EXTENSION "E""é" SET SCHEMA "N""é"`)
		object, ok := n.Object.(*ast.String)
		if !ok || n.ObjectType != ast.OBJECT_EXTENSION || n.Relation != nil || n.MissingOk || object.Str != `E"é` || object.Span() != loc.InvalidSpan() {
			t.Fatalf("extension scalar = %#v / %#v", n, n.Object)
		}
		checkVisitor(t, n, object, true)
	})
	for _, tc := range []struct {
		name, command, target, nameSpan, argSpan string
		kind                                     ast.ObjectType
		names, args                              []string
		unspecified, star, operator              bool
	}{
		{name: "aggregate star", command: "AGGREGATE", target: `"Σ"."F""é"(*)`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_AGGREGATE, names: []string{"Σ", `F"é`}, star: true},
		{name: "aggregate ordered duplicate types", command: "AGGREGATE", target: `"Σ"."F""é"(integer ORDER BY integer)`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_AGGREGATE, names: []string{"Σ", `F"é`}, args: []string{"integer", "integer"}},
		{name: "function unspecified", command: "FUNCTION", target: `"F""é"`, kind: ast.OBJECT_FUNCTION, names: []string{`F"é`}, unspecified: true},
		{name: "function qualified unspecified", command: "FUNCTION", target: `"Σ"."F""é"`, nameSpan: `."F""é"`, kind: ast.OBJECT_FUNCTION, names: []string{"Σ", `F"é`}, unspecified: true},
		{name: "function empty signature", command: "FUNCTION", target: `"Σ"."F""é"()`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_FUNCTION, names: []string{"Σ", `F"é`}},
		{name: "function named and duplicate types", command: "FUNCTION", target: `"Σ"."F""é"(IN x integer, OUT y text, integer)`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_FUNCTION, names: []string{"Σ", `F"é`}, args: []string{"integer", "text", "integer"}},
		{name: "procedure signature", command: "PROCEDURE", target: `"Σ"."F""é"(text)`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_PROCEDURE, names: []string{"Σ", `F"é`}, args: []string{"text"}},
		{name: "routine signature", command: "ROUTINE", target: `"Σ"."F""é"(integer)`, nameSpan: `"Σ"."F""é"`, kind: ast.OBJECT_ROUTINE, names: []string{"Σ", `F"é`}, args: []string{"integer"}},
		{name: "operator binary", command: "OPERATOR", target: `"Σ".+ (integer, text)`, nameSpan: `"Σ".+`, argSpan: "(integer, text)", kind: ast.OBJECT_OPERATOR, names: []string{"Σ", "+"}, args: []string{"integer", "text"}, operator: true},
		{name: "operator missing left", command: "OPERATOR", target: `"Σ".+ (NONE, text)`, nameSpan: `"Σ".+`, argSpan: "(NONE, text)", kind: ast.OBJECT_OPERATOR, names: []string{"Σ", "+"}, args: []string{"", "text"}, operator: true},
		{name: "operator missing right", command: "OPERATOR", target: `"Σ".+ (integer, NONE)`, nameSpan: `"Σ".+`, argSpan: "(integer, NONE)", kind: ast.OBJECT_OPERATOR, names: []string{"Σ", "+"}, args: []string{"integer", ""}, operator: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n, sql := parse(t, "ALTER "+tc.command+" "+tc.target+` SET SCHEMA "N""é"`)
			o, ok := n.Object.(*ast.ObjectWithArgs)
			if !ok || n.Relation != nil || n.ObjectType != tc.kind || n.MissingOk || o.ArgsUnspecified != tc.unspecified || o.Objname == nil || len(o.Objname.Items) != len(tc.names) {
				t.Fatalf("native signature = %#v / %#v", n, n.Object)
			}
			assertSpan(t, sql, o, tc.target)
			if tc.nameSpan == "" {
				if o.Objname.Span() != loc.InvalidSpan() {
					t.Fatalf("synthetic bare name list span = %v", o.Objname.Span())
				}
			} else {
				assertSpan(t, sql, o.Objname, tc.nameSpan)
			}
			for i, name := range tc.names {
				part := o.Objname.Items[i].(*ast.String)
				if part.Str != name {
					t.Fatalf("signature name %d = %q, want %q", i, part.Str, name)
				}
				switch {
				case tc.operator:
					raw := "+"
					if i == 0 {
						raw = `"Σ"`
					}
					assertSpan(t, sql, part, raw)
				case i == 0:
					if part.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic signature name %d span = %v", i, part.Span())
					}
				default:
					assertSpan(t, sql, part, `"F""é"`)
				}
			}
			switch {
			case tc.star:
				if o.Objargs == nil || len(o.Objargs.Items) != 1 || o.Objargs.Span() != loc.InvalidSpan() {
					t.Fatalf("aggregate star list = %#v", o.Objargs)
				}
				if star, ok := o.Objargs.Items[0].(*ast.A_Star); !ok || star.Span() != loc.InvalidSpan() {
					t.Fatalf("aggregate star = %#v", o.Objargs.Items[0])
				}
			case len(tc.args) == 0:
				if o.Objargs != nil {
					t.Fatalf("absent/empty signature args = %#v, want nil", o.Objargs)
				}
			default:
				if o.Objargs == nil || o.Objargs == o.Objname || len(o.Objargs.Items) != len(tc.args) {
					t.Fatalf("signature args = %#v", o.Objargs)
				}
				if tc.operator {
					assertSpan(t, sql, o.Objargs, tc.argSpan)
				} else if o.Objargs.Span() != loc.InvalidSpan() {
					t.Fatalf("extracted signature list acquired span %v", o.Objargs.Span())
				}
				for i, text := range tc.args {
					arg := o.Objargs.Items[i]
					if text == "" {
						if arg != nil {
							t.Fatalf("NONE slot %d = %#v", i, arg)
						}
						continue
					}
					if tc.operator {
						wrapper, ok := arg.(*ast.DataType)
						if !ok || wrapper.Type == nil || wrapper.Span() != loc.InvalidSpan() {
							t.Fatalf("operator argument %d = %#v", i, arg)
						}
						arg = wrapper.Type
					}
					tp, ok := arg.(ast.TypeNode)
					if !ok || tp.TypeCore() == nil {
						t.Fatalf("signature type %d = %#v", i, arg)
					}
					assertSpan(t, sql, tp, text)
					for j := 0; j < i; j++ {
						if text == tc.args[j] && (o.Objargs.Items[j] == o.Objargs.Items[i] || o.Objargs.Items[j].Span().Start >= o.Objargs.Items[i].Span().Start) {
							t.Fatalf("duplicate signature type %d aliases an earlier type", i)
						}
					}
				}
			}
			checkVisitor(t, n, o, true)
		})
	}
	for _, tc := range []struct {
		name, command, target, rawName string
		kind                           ast.ObjectType
		parts                          []string
		missing, sourced               bool
	}{
		{"table", "TABLE", `"Cat"."Σ"."T""é"`, `"Cat"."Σ"."T""é"`, ast.OBJECT_TABLE, []string{"Cat", "Σ", `T"é`}, false, true},
		{"table if exists ONLY", "TABLE IF EXISTS", `ONLY ("Σ"."T""é")`, `"Σ"."T""é"`, ast.OBJECT_TABLE, []string{"Σ", `T"é`}, true, true},
		{"sequence", "SEQUENCE", `"Séq"`, `"Séq"`, ast.OBJECT_SEQUENCE, []string{"Séq"}, false, false},
		{"sequence if exists", "SEQUENCE IF EXISTS", `"Σ"."Séq"`, `"Σ"."Séq"`, ast.OBJECT_SEQUENCE, []string{"Σ", "Séq"}, true, false},
		{"view", "VIEW", `"Cat"."Σ"."Vé"`, `"Cat"."Σ"."Vé"`, ast.OBJECT_VIEW, []string{"Cat", "Σ", "Vé"}, false, false},
		{"view if exists", "VIEW IF EXISTS", `"Vé"`, `"Vé"`, ast.OBJECT_VIEW, []string{"Vé"}, true, false},
		{"materialized view", "MATERIALIZED VIEW", `"Σ"."Vé"`, `"Σ"."Vé"`, ast.OBJECT_MATVIEW, []string{"Σ", "Vé"}, false, false},
		{"materialized view if exists", "MATERIALIZED VIEW IF EXISTS", `"Cat"."Σ"."Vé"`, `"Cat"."Σ"."Vé"`, ast.OBJECT_MATVIEW, []string{"Cat", "Σ", "Vé"}, true, false},
		{"foreign table", "FOREIGN TABLE", `"Σ"."T""é"`, `"Σ"."T""é"`, ast.OBJECT_FOREIGN_TABLE, []string{"Σ", `T"é`}, false, true},
		{"foreign table if exists", "FOREIGN TABLE IF EXISTS", `"Cat"."Σ"."T""é"`, `"Cat"."Σ"."T""é"`, ast.OBJECT_FOREIGN_TABLE, []string{"Cat", "Σ", `T"é`}, true, true},
		{"table trailing star", "TABLE", `"Σ"."T""é" *`, `"Σ"."T""é"`, ast.OBJECT_TABLE, []string{"Σ", `T"é`}, false, true},
		{"foreign table ONLY", "FOREIGN TABLE", `ONLY "Σ"."T""é"`, `"Σ"."T""é"`, ast.OBJECT_FOREIGN_TABLE, []string{"Σ", `T"é`}, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n, sql := parse(t, "ALTER "+tc.command+" "+tc.target+` SET SCHEMA "N""é"`)
			relation := n.Relation
			if n.ObjectType != tc.kind || n.Object != nil || n.MissingOk != tc.missing || relation == nil || len(relation.Name.Parts) != len(tc.parts) || relation.DBInfo != nil || relation.TableInfo != nil || relation.IndexHints != nil || relation.PartitionNames != nil {
				t.Fatalf("relation target = %#v / %#v", n, relation)
			}
			if tc.sourced {
				if relation.Relpersistence != 0 || relation.Name.Span != relation.Span() {
					t.Fatalf("sourced relation metadata = %#v", relation)
				}
				assertSpan(t, sql, relation, tc.rawName)
			} else if relation.Relpersistence != 'p' || relation.Span() != (loc.Span{}) || relation.Name.Span != (loc.Span{}) {
				t.Fatalf("synthetic relation metadata = %#v", relation)
			}
			for i, name := range tc.parts {
				part := relation.Name.Parts[i]
				if !tc.sourced {
					if part != (lex.Ident{Name: name}) {
						t.Fatalf("synthetic relation part %d = %#v", i, part)
					}
					continue
				}
				raw := `"` + strings.ReplaceAll(name, `"`, `""`) + `"`
				start := strings.Index(sql, raw)
				want := lex.Ident{Name: name, Raw: raw, Quote: lex.QuoteDouble, Span: loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}}
				if part != want {
					t.Fatalf("sourced relation part %d = %#v, want %#v", i, part, want)
				}
			}
			checkVisitor(t, n, relation, true)
		})
	}
	t.Run("Visitor object and signature list writeback", func(t *testing.T) {
		n, _ := parse(t, `ALTER FUNCTION "Σ"."F""é"(integer) SET SCHEMA "N""é"`)
		other, _ := parse(t, `ALTER PROCEDURE "Σ"."Gé"(text) SET SCHEMA "N""é"`)
		old := n.Object.(*ast.ObjectWithArgs)
		replacement := *old
		want := other.Object.(*ast.ObjectWithArgs)
		seen := 0
		if node, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			switch node {
			case old:
				seen++
				return &replacement
			case old.Objname:
				return want.Objname
			case old.Objargs:
				return want.Objargs
			}
			return node
		}}); !ok || node != n || seen != 1 || n.Object != &replacement || replacement.Objname != want.Objname || replacement.Objargs != want.Objargs || old.Objname == want.Objname || old.Objargs == want.Objargs || n.ObjectType != ast.OBJECT_FUNCTION {
			t.Fatal("object or nested signature list replacement was lost")
		}
		listStmt, _ := parse(t, `ALTER OPERATOR CLASS "Σ"."Oé" USING "Mé" SET SCHEMA "N""é"`)
		list := listStmt.Object.(*ast.List)
		first := list.Items[0]
		newFirst := &ast.String{Str: "replacement"}
		if _, ok := listStmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == first {
				return newFirst
			}
			return node
		}}); !ok || listStmt.Object != list || list.Items[0] != newFirst || len(list.Items) != 3 {
			t.Fatal("access-method item replacement was lost")
		}
	})
	t.Run("Visitor relation writeback", func(t *testing.T) {
		n, _ := parse(t, `ALTER TABLE IF EXISTS "Σ"."Té" SET SCHEMA "N""é"`)
		other, _ := parse(t, `ALTER VIEW "Vé" SET SCHEMA "N""é"`)
		old := n.Relation
		if node, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == old {
				return other.Relation
			}
			return node
		}}); !ok || node != n || n.Relation != other.Relation || n.Object != nil || n.ObjectType != ast.OBJECT_TABLE || !n.MissingOk || n.Newschema != `N"é` {
			t.Fatal("relation replacement or parent fields changed")
		}
	})
	t.Run("Visitor incompatible typed children", func(t *testing.T) {
		for _, body := range []string{`ALTER TABLE "Té" SET SCHEMA "N""é"`, `ALTER FUNCTION "Fé"(integer) SET SCHEMA "N""é"`} {
			n, _ := parse(t, body)
			var old ast.Node = n.Relation
			if n.Relation == nil {
				old = n.Object.(*ast.ObjectWithArgs).Objargs
			}
			if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == old {
					return &ast.String{Str: "wrong child type"}
				}
				return node
			}}); ok {
				t.Fatal("Visitor accepted an incompatible typed child")
			}
			if n.Relation != nil && n.Relation != old || n.Relation == nil && n.Object.(*ast.ObjectWithArgs).Objargs != old {
				t.Fatal("failed Visitor overwrote the original child")
			}
		}
	})
	t.Run("retained payloads and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const sql = `/*é*/ ALTER OPERATOR FAMILY "Σ"."O""é" USING "Mé" SET SCHEMA "N""é"`
		first, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.AlterObjectSchemaStmt)
		rootSpan := n.Span()
		list := n.Object.(*ast.List)
		items := append([]ast.Node(nil), list.Items...)
		spans := []loc.Span{list.Span(), items[0].Span(), items[1].Span(), items[2].Span()}
		for _, body := range []string{`ALTER TABLE IF EXISTS "Té" SET SCHEMA "Né"`, `ALTER EXTENSION "Eé" SET SCHEMA "Né"`, `ALTER FUNCTION "Fé"() SET SCHEMA "Né"`} {
			if _, err := p.ParseOneStmt(body); err != nil {
				t.Fatal(err)
			}
		}
		if _, err := p.ParseOneStmt(`ALTER TYPE "Oé" SET SCHEMA )`); err == nil {
			t.Fatal("expected malformed SET SCHEMA to fail")
		}
		second, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		other := second.(*ast.AlterObjectSchemaStmt)
		if n.Object != list || n.Relation != nil || n.MissingOk || n.ObjectType != ast.OBJECT_OPFAMILY || n.Newschema != `N"é` || n.Span() != rootSpan || other == n || other.Object == list || other.MissingOk || list.Span() != spans[0] {
			t.Fatal("parser reuse changed or shared the retained object")
		}
		for i, text := range []string{"Mé", "Σ", `O"é`} {
			if list.Items[i] != items[i] || items[i].(*ast.String).Str != text || items[i].Span() != spans[i+1] || other.Object.(*ast.List).Items[i] == items[i] {
				t.Fatalf("retained target part %d changed or aliases the next statement", i)
			}
		}
		assertSpan(t, sql, list, `"Σ"."O""é"`)
	})
	for _, tc := range []struct {
		name, body, message, through string
	}{
		{"missing destination", `ALTER TYPE "Σ"."Oé" SET SCHEMA )`, "syntax error", ""},
		{"missing access method", `ALTER OPERATOR CLASS "Σ"."Oé" USING )`, "syntax error", ""},
		{"malformed IF EXISTS", `ALTER FOREIGN TABLE IF )`, "syntax error", ""},
		{"malformed signature", `ALTER FUNCTION "Σ"."Fé"(integer,)`, "syntax error", ""},
		{"operator missing argument", `ALTER OPERATOR + (integer) SET SCHEMA "Né"`, "missing argument, use NONE to denote the missing argument of a unary operator", "(integer)"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/\n" + tc.body
			end := len(sql)
			if tc.through != "" {
				end = strings.Index(sql, tc.through) + len(tc.through)
			}
			stmt, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != end || !strings.HasPrefix(parseErr.Message, tc.message+" at line 2 near ") {
				t.Fatalf("diagnostic = %T/%v", stmt, err)
			}
			wantSpan := loc.Span{Start: loc.ByteOffset(end - 1), End: loc.ByteOffset(end)}
			diagnostics := pgparser.ParseDiagnostics(err)
			if parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != wantSpan || diagnostics[0].Message != parseErr.Message || diagnostics[0].Cause != parseErr {
				t.Fatalf("diagnostic payload = %#v / %#v", parseErr, diagnostics)
			}
			good, err := p.ParseOneStmt(`ALTER VIEW "Vé" SET SCHEMA "Né"`)
			if err != nil {
				t.Fatal(err)
			}
			if n := good.(*ast.AlterObjectSchemaStmt); n.MissingOk || n.Object != nil || n.ObjectType != ast.OBJECT_VIEW || n.Newschema != "Né" || n.Relation.Name.Parts[0].Name != "Vé" {
				t.Fatalf("reuse after diagnostic = %#v", n)
			}
		})
	}
}
func TestTextSearchConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if !ast.NodePresent(node) {
			t.Fatalf("missing node for span %q", want)
		}
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertName := func(t *testing.T, sql string, list *ast.List, raw string, names, raws []string) {
		t.Helper()
		if list == nil || len(list.Items) != len(names) || len(names) != len(raws) {
			t.Fatalf("name list = %#v, want %q", list, names)
		}
		assertSpan(t, sql, list, raw)
		for i, want := range names {
			part, ok := list.Items[i].(*ast.String)
			if !ok || part.Str != want {
				t.Fatalf("name part %d = %#v, want %q", i, list.Items[i], want)
			}
			assertSpan(t, sql, part, raws[i])
			if i > 0 && (list.Items[i-1] == part || list.Items[i-1].Span().End > part.Span().Start) {
				t.Fatal("name parts lost distinct pointers or source order")
			}
		}
	}
	assertVisits := func(t *testing.T, stmt ast.StmtNode, want []ast.Node) {
		t.Helper()
		tracked := make(map[ast.Node]bool, len(want))
		for _, node := range want {
			if tracked[node] {
				t.Fatalf("expected children share a pointer: %T", node)
			}
			tracked[node] = true
		}
		var got []ast.Node
		if node, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if tracked[node] {
				got = append(got, node)
			}
			return node
		}}); !ok || node != stmt || len(got) != len(want) {
			t.Fatalf("Visitor = %T/%v, watched children %d, want %d", node, ok, len(got), len(want))
		}
		for i := range want {
			if got[i] != want[i] {
				t.Fatalf("Visitor order at %d = %T, want original %T pointer", i, got[i], want[i])
			}
		}
	}
	const target = `"Cat"."Σ"."Ts""é"`
	const definition = `("Opté" = 'O''é', "Opté" = 'O''é', "Opté", subtype = integer, count = -7)`
	for _, tc := range []struct {
		name, head string
		kind       ast.ObjectType
		alter      bool
	}{
		{"create parser", "CREATE TEXT SEARCH PARSER ", ast.OBJECT_TSPARSER, false},
		{"create dictionary", "CREATE TEXT SEARCH DICTIONARY ", ast.OBJECT_TSDICTIONARY, false},
		{"create template", "CREATE TEXT SEARCH TEMPLATE ", ast.OBJECT_TSTEMPLATE, false},
		{"create configuration", "CREATE TEXT SEARCH CONFIGURATION ", ast.OBJECT_TSCONFIGURATION, false},
		{"alter dictionary", "ALTER TEXT SEARCH DICTIONARY ", 0, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.head + target + " " + definition
			sql := "/*é*/ " + body
			stmt := mustParseOne(t, sql)
			var name, options *ast.List
			if tc.alter {
				n := stmt.(*ast.AlterTSDictionaryStmt)
				name, options = n.Dictname, n.Options
			} else {
				n := stmt.(*ast.DefineStmt)
				if n.Kind != tc.kind || n.Oldstyle || n.Replace || n.IfNotExists || n.Args != nil {
					t.Fatalf("text-search definition flags = %#v", n)
				}
				name, options = n.Defnames, n.Definition
			}
			assertSpan(t, sql, stmt, body)
			assertName(t, sql, name, target, []string{"Cat", "Σ", `Ts"é`}, []string{`"Cat"`, `"Σ"`, `"Ts""é"`})
			if options == nil || options == name || len(options.Items) != 5 {
				t.Fatalf("text-search options = %#v", options)
			}
			assertSpan(t, sql, options, `"Opté" = 'O''é'`)
			children := []ast.Node{stmt, name}
			children = append(children, name.Items...)
			children = append(children, options)
			for i, want := range []struct{ name, raw, arg string }{
				{"Opté", `"Opté" = 'O''é'`, `'O''é'`},
				{"Opté", `"Opté" = 'O''é'`, `'O''é'`},
				{"Opté", `"Opté"`, ""},
				{"subtype", "subtype = integer", "integer"},
				{"count", "count = -7", "-7"},
			} {
				d := options.Items[i].(*ast.DefElem)
				if d.Defname != want.name || d.Defnamespace != "" || d.Defaction != 0 || d.Location != -1 || (d.Arg != nil) != (want.arg != "") {
					t.Fatalf("option %d = %#v", i, d)
				}
				assertSpan(t, sql, d, want.raw)
				if i > 0 && (options.Items[i-1] == d || options.Items[i-1].Span().End > d.Span().Start) {
					t.Fatal("option pointers or source order changed")
				}
				children = append(children, d)
				if d.Arg != nil {
					assertSpan(t, sql, d.Arg, want.arg)
					children = append(children, d.Arg)
				}
				if i == 3 {
					tp := d.Arg.(*ast.DataType).Type.(*ast.SyntaxTypeName)
					if !reflect.DeepEqual(tp.FieldType.PGName, []string{"int4"}) {
						t.Fatalf("native option type = %#v", tp)
					}
					assertSpan(t, sql, tp, "integer")
					children = append(children, tp)
				}
			}
			first, second := options.Items[0].(*ast.DefElem), options.Items[1].(*ast.DefElem)
			if first.Arg == second.Arg || first.Arg.(*ast.String).Str != "O'é" || second.Arg.(*ast.String).Str != "O'é" || options.Items[4].(*ast.DefElem).Arg.(*ast.Integer).Ival != -7 {
				t.Fatal("native option values or duplicate ownership changed")
			}
			assertVisits(t, stmt, children)
			restoreString(t, stmt)
		})
	}
	for _, tc := range []struct {
		name, clause               string
		kind                       ast.AlterTSConfigType
		tokens, dicts              bool
		override, replace, missing bool
	}{
		{"add mapping", `ADD MAPPING FOR "Wörd", asciiword, "Wörd" WITH "Σ"."D", "Σ"."D", simple`, ast.ALTER_TSCONFIG_ADD_MAPPING, true, true, false, false, false},
		{"alter mapping", `ALTER MAPPING FOR "Wörd", asciiword, "Wörd" WITH "Σ"."D", "Σ"."D", simple`, ast.ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN, true, true, true, false, false},
		{"replace dictionary", `ALTER MAPPING REPLACE "Σ"."D" WITH "Σ"."D"`, ast.ALTER_TSCONFIG_REPLACE_DICT, false, true, false, true, false},
		{"replace dictionary for tokens", `ALTER MAPPING FOR "Wörd", asciiword, "Wörd" REPLACE "Σ"."D" WITH "Σ"."D"`, ast.ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN, true, true, false, true, false},
		{"drop mapping", `DROP MAPPING FOR "Wörd", asciiword, "Wörd"`, ast.ALTER_TSCONFIG_DROP_MAPPING, true, false, false, false, false},
		{"drop mapping if exists", `DROP MAPPING IF EXISTS FOR "Wörd", asciiword, "Wörd"`, ast.ALTER_TSCONFIG_DROP_MAPPING, true, false, false, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "ALTER TEXT SEARCH CONFIGURATION " + target + " " + tc.clause
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterTSConfigurationStmt)
			if n.Kind != tc.kind || n.Override != tc.override || n.Replace != tc.replace || n.MissingOk != tc.missing || (n.Tokentype != nil) != tc.tokens || (n.Dicts != nil) != tc.dicts {
				t.Fatalf("configuration flags/nils = %#v", n)
			}
			assertSpan(t, sql, n, body)
			assertName(t, sql, n.Cfgname, target, []string{"Cat", "Σ", `Ts"é`}, []string{`"Cat"`, `"Σ"`, `"Ts""é"`})
			children := []ast.Node{n, n.Cfgname}
			children = append(children, n.Cfgname.Items...)
			if tc.tokens {
				assertName(t, sql, n.Tokentype, `"Wörd"`, []string{"Wörd", "asciiword", "Wörd"}, []string{`"Wörd"`, "asciiword", `"Wörd"`})
				children = append(children, n.Tokentype)
				children = append(children, n.Tokentype.Items...)
			}
			if tc.dicts {
				count := 3
				if tc.replace {
					count = 2
					if n.Dicts.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic replacement wrapper acquired span %v", n.Dicts.Span())
					}
				} else {
					assertSpan(t, sql, n.Dicts, `"Σ"."D"`)
				}
				if len(n.Dicts.Items) != count || n.Dicts == n.Cfgname || n.Dicts == n.Tokentype {
					t.Fatalf("dictionary wrapper = %#v", n.Dicts)
				}
				children = append(children, n.Dicts)
				for i, item := range n.Dicts.Items {
					dict := item.(*ast.List)
					if i < 2 {
						assertName(t, sql, dict, `"Σ"."D"`, []string{"Σ", "D"}, []string{`"Σ"`, `"D"`})
					} else {
						assertName(t, sql, dict, "simple", []string{"simple"}, []string{"simple"})
					}
					if dict == n.Dicts || dict == n.Cfgname || dict == n.Tokentype || (i > 0 && (n.Dicts.Items[i-1] == dict || n.Dicts.Items[i-1].Span().End > dict.Span().Start)) {
						t.Fatal("nested dictionary pointers or order changed")
					}
					children = append(children, dict)
					children = append(children, dict.Items...)
				}
			}
			assertVisits(t, n, children)
			restoreString(t, n)
		})
	}
	for _, tc := range []struct{ name, body string }{
		{"definition Visitor writeback and rejection", "CREATE TEXT SEARCH PARSER p (flag, val = 'old')"},
		{"dictionary Visitor writeback and rejection", "ALTER TEXT SEARCH DICTIONARY d (flag, val = 'old')"},
		{"configuration Visitor writeback and rejection", "ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING FOR word REPLACE s.d WITH s.d"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.body)
			var slots []**ast.List
			var options *ast.List
			switch n := stmt.(type) {
			case *ast.DefineStmt:
				slots, options = []**ast.List{&n.Defnames, &n.Definition}, n.Definition
			case *ast.AlterTSDictionaryStmt:
				slots, options = []**ast.List{&n.Dictname, &n.Options}, n.Options
			case *ast.AlterTSConfigurationStmt:
				slots = []**ast.List{&n.Cfgname, &n.Tokentype, &n.Dicts}
			default:
				t.Fatalf("unexpected Visitor root %T", stmt)
			}
			for _, slot := range slots {
				old := *slot
				replacement := &ast.List{Items: append([]ast.Node(nil), old.Items...)}
				if node, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == old {
						return replacement
					}
					return node
				}}); !ok || node != stmt || *slot != replacement {
					t.Fatal("native list Visitor writeback lost")
				}
				for i, item := range old.Items {
					if replacement.Items[i] != item {
						t.Fatal("list replacement copied a child")
					}
				}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == replacement {
						return &ast.String{Str: "invalid list"}
					}
					return node
				}}); ok || *slot != replacement {
					t.Fatal("statement accepted an incompatible list replacement")
				}
			}
			if options != nil {
				def := options.Items[1].(*ast.DefElem)
				old := def.Arg
				value := &ast.String{Str: "replacement"}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == old {
						return value
					}
					return node
				}}); !ok || def.Arg != value {
					t.Fatal("DefElem argument Visitor writeback lost")
				}
			} else {
				n := stmt.(*ast.AlterTSConfigurationStmt)
				old := n.Dicts.Items[0]
				dict := &ast.List{Items: []ast.Node{&ast.String{Str: "other"}}}
				if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == old {
						return dict
					}
					return node
				}}); !ok || n.Dicts.Items[0] != dict {
					t.Fatal("nested dictionary Visitor writeback lost")
				}
				oldName := dict.Items[0]
				name := &ast.String{Str: "rewritten"}
				if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == oldName {
						return name
					}
					return node
				}}); !ok || dict.Items[0] != name {
					t.Fatal("dictionary name Visitor writeback lost")
				}
			}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == stmt {
					return &ast.List{}
				}
				return node
			}}); ok {
				t.Fatal("statement accepted an incompatible outer replacement")
			}
			restoreString(t, stmt)
		})
	}
	for _, tc := range []struct{ name, body string }{
		{"invalid parser definition and reuse", "CREATE TEXT SEARCH PARSER p ()"},
		{"invalid dictionary definition and reuse", "CREATE TEXT SEARCH DICTIONARY d ()"},
		{"invalid template definition and reuse", "CREATE TEXT SEARCH TEMPLATE t ()"},
		{"invalid configuration definition and reuse", "CREATE TEXT SEARCH CONFIGURATION c ()"},
		{"invalid dictionary option and reuse", "ALTER TEXT SEARCH DICTIONARY d (val = )"},
		{"invalid add mapping and reuse", "ALTER TEXT SEARCH CONFIGURATION c ADD MAPPING FOR )"},
		{"invalid alter mapping and reuse", "ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING FOR word WITH )"},
		{"invalid replace dictionary and reuse", "ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING REPLACE s.d WITH )"},
		{"invalid replace for tokens and reuse", "ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING FOR word REPLACE s.d WITH )"},
		{"invalid drop mapping and reuse", "ALTER TEXT SEARCH CONFIGURATION c DROP MAPPING IF EXISTS FOR )"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			type retained struct {
				stmt   ast.StmtNode
				nodes  []ast.Node
				spans  []loc.Span
				values []any
			}
			var saved []retained
			for _, body := range []string{
				`CREATE TEXT SEARCH PARSER "Σ".p (val = 'same', val = 'same', flag)`,
				`ALTER TEXT SEARCH DICTIONARY "Σ".d (val = 'same', val = 'same', flag)`,
				`ALTER TEXT SEARCH CONFIGURATION "Σ".c ALTER MAPPING FOR word, word REPLACE "Σ".d WITH "Σ".d`,
			} {
				stmt, err := p.ParseOneStmt("/*é*/ " + body)
				if err != nil {
					t.Fatal(err)
				}
				snapshot := retained{stmt: stmt}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					snapshot.nodes = append(snapshot.nodes, node)
					snapshot.spans = append(snapshot.spans, node.Span())
					// Copy list slots because later parses must not reuse their backing arrays.
					var value any
					if list, ok := node.(*ast.List); ok {
						value = append([]ast.Node(nil), list.Items...)
					} else {
						value = reflect.ValueOf(node).Elem().Interface()
					}
					snapshot.values = append(snapshot.values, value)
					return node
				}}); !ok {
					t.Fatal("retained text-search traversal failed")
				}
				saved = append(saved, snapshot)
			}
			invalid := "/*é*/\n" + tc.body
			stmt, err := p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || parseErr.Span != (loc.Span{Start: loc.ByteOffset(len(invalid) - 1), End: loc.ByteOffset(len(invalid))}) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("malformed text search = %T/%v", stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ")" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message {
				t.Fatalf("text-search diagnostic = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("CREATE TEXT SEARCH TEMPLATE fresh (flag)")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.DefineStmt)
			if fresh.Kind != ast.OBJECT_TSTEMPLATE || fresh.Oldstyle || fresh.Replace || fresh.IfNotExists || fresh.Args != nil {
				t.Fatalf("fresh definition = %#v", fresh)
			}
			stmt, err = p.ParseOneStmt("ALTER TEXT SEARCH CONFIGURATION fresh DROP MAPPING FOR asciiword")
			if err != nil {
				t.Fatal(err)
			}
			n := stmt.(*ast.AlterTSConfigurationStmt)
			if n.Kind != ast.ALTER_TSCONFIG_DROP_MAPPING || n.Dicts != nil || n.Override || n.Replace || n.MissingOk || n.Cfgname.Items[0].(*ast.String).Str != "fresh" || len(n.Tokentype.Items) != 1 || n.Tokentype.Items[0].(*ast.String).Str != "asciiword" {
				t.Fatalf("fresh configuration = %#v", n)
			}
			for _, snapshot := range saved {
				i := 0
				if node, ok := snapshot.stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if i >= len(snapshot.nodes) || node != snapshot.nodes[i] || node.Span() != snapshot.spans[i] {
						t.Fatalf("reuse changed retained %T pointer, span or order at %d", node, i)
					}
					if list, ok := node.(*ast.List); ok {
						want := snapshot.values[i].([]ast.Node)
						if len(list.Items) != len(want) || (list.Items == nil) != (want == nil) {
							t.Fatal("reuse changed retained list size or nilness")
						}
						for j, item := range want {
							if list.Items[j] != item {
								t.Fatal("reuse changed retained list child ownership")
							}
						}
					} else if !reflect.DeepEqual(reflect.ValueOf(node).Elem().Interface(), snapshot.values[i]) {
						t.Fatalf("reuse changed retained %T values", node)
					}
					i++
					return node
				}}); !ok || node != snapshot.stmt || i != len(snapshot.nodes) {
					t.Fatalf("reuse changed retained tree = %T/%v/%d", node, ok, i)
				}
				restoreString(t, snapshot.stmt)
			}
		})
	}
}

func TestStatisticsConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	const qualified = `CaT."Sçh"."St""é"`
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if !ast.NodePresent(node) {
			t.Fatalf("missing node for span %q", want)
		}
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertRootSpan := func(t *testing.T, sql, body string, node ast.Node) {
		t.Helper()
		assertSpan(t, sql, node, body)
		want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(prefix) + len(body))}
		if node.Span() != want {
			t.Fatalf("root byte span = %v, want %v", node.Span(), want)
		}
	}
	assertRestore := func(t *testing.T, node ast.Node, want string) {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != want {
			t.Fatalf("%T Restore = %q/%v, want %q", node, out.String(), err, want)
		}
	}
	assertNames := func(t *testing.T, sql string, list *ast.List, values, raw []string, span string) {
		t.Helper()
		if values == nil {
			if list != nil {
				t.Fatalf("absent names = %#v", list)
			}
			return
		}
		if list == nil || len(list.Items) != len(values) {
			t.Fatalf("names = %#v, want %q", list, values)
		}
		assertSpan(t, sql, list, span)
		for i, want := range values {
			part, ok := list.Items[i].(*ast.String)
			if !ok || part.Str != want {
				t.Fatalf("name %d = %#v, want %q", i, list.Items[i], want)
			}
			assertSpan(t, sql, part, raw[i])
			for _, earlier := range list.Items[:i] {
				if earlier == part {
					t.Fatal("name occurrences share a node")
				}
			}
		}
	}
	assertLiteral := func(t *testing.T, sql string, node ast.Node, raw, value string, kind pkast.LiteralKind) {
		t.Helper()
		literal, ok := node.(*ast.LiteralExpr)
		if !ok || literal.Kind != kind || literal.Raw != raw || literal.Value != value {
			t.Fatalf("literal = %#v, want %q/%q/%v", node, raw, value, kind)
		}
		assertSpan(t, sql, literal, raw)
	}
	type parameter struct{ raw, name, shape string }
	for _, tc := range []struct {
		name, body, defSpan string
		defs, defRaw        []string
		kinds, kindRaw      []string
		params              []parameter
		missing             bool
	}{
		{name: "unnamed identifier", body: `CREATE STATISTICS ON MiXeD FROM t`, params: []parameter{{raw: "MiXeD", name: "mixed"}}},
		{name: "named quoted identifier", body: `CREATE STATISTICS MiXeD ON "C""é" FROM t`, defSpan: "MiXeD", defs: []string{"mixed"}, defRaw: []string{"MiXeD"}, params: []parameter{{raw: `"C""é"`, name: `C"é`}}},
		{name: "qualified names and ordered kinds", body: `CREATE STATISTICS ` + qualified + ` (ndistinct, "MCV", ndistinct, made_up) ON a, a FROM sch.t, other`, defSpan: qualified, defs: []string{"cat", "Sçh", `St"é`}, defRaw: []string{"CaT", `"Sçh"`, `"St""é"`}, kinds: []string{"ndistinct", "MCV", "ndistinct", "made_up"}, kindRaw: []string{"ndistinct", `"MCV"`, "ndistinct", "made_up"}, params: []parameter{{raw: "a", name: "a"}, {raw: "a", name: "a"}}},
		{name: "if not exists native function and integer", body: `CREATE STATISTICS IF NOT EXISTS "Sçh"."St""é" ON lower('O''é'), (007) FROM t`, defSpan: `"Sçh"."St""é"`, defs: []string{"Sçh", `St"é`}, defRaw: []string{`"Sçh"`, `"St""é"`}, params: []parameter{{raw: `lower('O''é')`, shape: "function"}, {raw: "(007)", shape: "integer"}}, missing: true},
		{name: "native SQL value precision", body: `CREATE STATISTICS x ON CURRENT_TIMESTAMP(03) FROM t`, defSpan: "x", defs: []string{"x"}, defRaw: []string{"x"}, params: []parameter{{raw: "CURRENT_TIMESTAMP(03)", shape: "sql value"}}},
		{name: "native definition call", body: `CREATE STATISTICS x ON COLLATION FOR ("C""é") FROM t`, defSpan: "x", defs: []string{"x"}, defRaw: []string{"x"}, params: []parameter{{raw: `COLLATION FOR ("C""é")`, shape: "definition"}}},
		{name: "parenthesized binary expression", body: `CREATE STATISTICS x ON ("C""é" + 007) FROM t`, defSpan: "x", defs: []string{"x"}, defRaw: []string{"x"}, params: []parameter{{raw: `("C""é" + 007)`, shape: "binary"}}},
		{name: "parenthesized literal spelling", body: `CREATE STATISTICS x ON (0x18), ('O''é') FROM t`, defSpan: "x", defs: []string{"x"}, defRaw: []string{"x"}, params: []parameter{{raw: "(0x18)", shape: "hex"}, {raw: "('O''é')", shape: "string"}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			n := mustParseOne(t, sql).(*ast.CreateStatsStmt)
			if n.IfNotExists != tc.missing || n.Relations == nil || n.Stxcomment != "" || n.Exprs == nil || len(n.Exprs.Items) != len(tc.params) {
				t.Fatalf("CREATE STATISTICS fields = %#v", n)
			}
			assertRootSpan(t, sql, tc.body, n)
			assertNames(t, sql, n.Defnames, tc.defs, tc.defRaw, tc.defSpan)
			kindSpan := ""
			if tc.kindRaw != nil {
				kindSpan = tc.kindRaw[0]
			}
			assertNames(t, sql, n.StatTypes, tc.kinds, tc.kindRaw, kindSpan)
			assertSpan(t, sql, n.Exprs, tc.params[0].raw)
			from := strings.Split(tc.body, " FROM ")[1]
			assertSpan(t, sql, n.Relations, from)
			sources := strings.Split(from, ", ")
			if len(n.Relations.Items) != len(sources) {
				t.Fatalf("FROM sources = %#v", n.Relations.Items)
			}
			expected := []ast.Node{n, n.Exprs, n.Relations}
			for i, source := range n.Relations.Items {
				assertSpan(t, sql, source, sources[i])
				expected = append(expected, source)
			}
			for _, list := range []*ast.List{n.Defnames, n.StatTypes} {
				if list != nil {
					expected = append(expected, list)
					expected = append(expected, list.Items...)
				}
			}
			for i, want := range tc.params {
				elem, ok := n.Exprs.Items[i].(*ast.StatsElem)
				if !ok || elem.Name != want.name || (elem.Expr == nil) != (want.shape == "") {
					t.Fatalf("parameter %d = %#v", i, n.Exprs.Items[i])
				}
				assertSpan(t, sql, elem, want.raw)
				expected = append(expected, elem)
				if elem.Expr != nil {
					expected = append(expected, elem.Expr)
				}
				for _, earlier := range n.Exprs.Items[:i] {
					previous := earlier.(*ast.StatsElem)
					if previous == elem || previous.Span() == elem.Span() || (elem.Expr != nil && previous.Expr == elem.Expr) {
						t.Fatal("parameter occurrences share a node, expression or span")
					}
				}
				switch want.shape {
				case "function":
					call, ok := elem.Expr.(*ast.FuncCallExpr)
					if !ok || len(call.Name.Parts) != 1 || call.Name.Parts[0].Name != "lower" || len(call.Args) != 1 || call.KeywordForm || call.Star || call.Distinct || call.Filter != nil || call.WithinGroup != nil || call.OrderBy != nil {
						t.Fatalf("native call = %#v", elem.Expr)
					}
					assertSpan(t, sql, call, want.raw)
					assertLiteral(t, sql, call.Args[0], "'O''é'", "O'é", pkast.LiteralString)
					assertRestore(t, call, "LOWER('O''é')")
				case "integer", "hex", "string":
					raw := want.raw[1 : len(want.raw)-1]
					value, kind, restored := "7", pkast.LiteralInteger, "7"
					switch want.shape {
					case "hex":
						value, restored = "24", "24"
					case "string":
						value, kind, restored = "O'é", pkast.LiteralString, "'O''é'"
					}
					assertLiteral(t, sql, elem.Expr, raw, value, kind)
					assertRestore(t, elem.Expr, restored)
				case "binary":
					binary, ok := elem.Expr.(*ast.BinaryOperationExpr)
					if !ok || binary.OpName != "" {
						t.Fatalf("native binary = %#v", elem.Expr)
					}
					assertSpan(t, sql, binary, `"C""é" + 007`)
					column := binary.Left.(*ast.ColumnNameExpr)
					if len(column.Name.Parts) != 1 || column.Name.Parts[0].Name != `C"é` || column.Name.Parts[0].Raw != `"C""é"` || column.Name.Parts[0].Quote != lex.QuoteDouble {
						t.Fatalf("native column = %#v", column)
					}
					assertSpan(t, sql, column, `"C""é"`)
					assertLiteral(t, sql, binary.Right, "007", "7", pkast.LiteralInteger)
					var out strings.Builder
					if err := binary.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || strings.ReplaceAll(out.String(), " ", "") != `"C""é"+7` {
						t.Fatalf("binary Restore = %q/%v", out.String(), err)
					}
				case "sql value":
					value, ok := elem.Expr.(*ast.SQLValueFunction)
					if !ok || value.Op != ast.SVFOP_CURRENT_TIMESTAMP_N || value.Typmod != 3 || value.Location != -1 {
						t.Fatalf("native SQL value = %#v", elem.Expr)
					}
					assertSpan(t, sql, value, want.raw)
					assertRestore(t, value, "CURRENT_TIMESTAMP(3)")
				case "definition":
					call, ok := elem.Expr.(*ast.FuncCall)
					if !ok || call.Funcname == nil || len(call.Funcname.Items) != 2 || call.Args == nil || len(call.Args.Items) != 1 || call.FuncFormat != int(ast.COERCE_SQL_SYNTAX) || call.Location != -1 || call.AggOrder != nil || call.AggFilter != nil || call.Over != nil || call.AggWithinGroup || call.AggStar || call.AggDistinct || call.FuncVariadic {
						t.Fatalf("native definition carrier = %#v", elem.Expr)
					}
					assertSpan(t, sql, call, want.raw)
					if call.Funcname.Span() != loc.InvalidSpan() || call.Args.Span() != loc.InvalidSpan() {
						t.Fatal("synthetic definition lists gained source spans")
					}
					for j, name := range []string{"pg_catalog", "pg_collation_for"} {
						part := call.Funcname.Items[j].(*ast.String)
						if part.Str != name || part.Span() != loc.InvalidSpan() {
							t.Fatalf("definition function name = %#v/%v", part, part.Span())
						}
					}
					column := call.Args.Items[0].(*ast.ColumnNameExpr)
					if len(column.Name.Parts) != 1 || column.Name.Parts[0].Name != `C"é` || column.Name.Parts[0].Raw != `"C""é"` || column.Name.Parts[0].Quote != lex.QuoteDouble {
						t.Fatalf("definition argument = %#v", column)
					}
					assertSpan(t, sql, column, `"C""é"`)
					assertRestore(t, call, `COLLATION FOR ("C""é")`)
				}
				if err := elem.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); err != nil {
					t.Fatalf("StatsElem Restore = %v", err)
				}
			}
			seen := make(map[ast.Node]int)
			if got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				seen[node]++
				return node
			}}); !ok || got != n {
				t.Fatal("CREATE Visitor lost the concrete root")
			}
			for _, node := range expected {
				if seen[node] != 1 {
					t.Fatalf("Visitor reached %T %d times", node, seen[node])
				}
			}
			if err := restoreTestdataStatement(n); err != nil {
				t.Fatal(err)
			}
		})
	}
	for _, mode := range []struct {
		name, clause string
		missing      bool
	}{{name: "alter"}, {name: "alter if exists", clause: "IF EXISTS ", missing: true}} {
		for _, value := range []struct {
			name, sql string
			want      int64
		}{
			{name: "default", sql: "DEFAULT"},
			{name: "zero", sql: "0"},
			{name: "signed plus and leading zeros", sql: "+009", want: 9},
			{name: "signed negative", sql: "-001", want: -1},
			{name: "hexadecimal", sql: "0x18", want: 24},
			{name: "wide integer", sql: "2147483648", want: 2147483648},
			{name: "int64 maximum", sql: "9223372036854775807", want: 9223372036854775807},
			{name: "negative int64 maximum", sql: "-9223372036854775807", want: -9223372036854775807},
		} {
			t.Run(mode.name+" "+value.name, func(t *testing.T) {
				body := "ALTER STATISTICS " + mode.clause + qualified + " SET STATISTICS " + value.sql
				sql := prefix + body + "; -- tail"
				n := mustParseOne(t, sql).(*ast.AlterStatsStmt)
				// Keep the original architecture-dependent int conversion.
				if n.MissingOk != mode.missing || n.Stxstattarget != int(value.want) {
					t.Fatalf("ALTER STATISTICS = %#v, want target %d", n, int(value.want))
				}
				assertRootSpan(t, sql, body, n)
				assertNames(t, sql, n.Defnames, []string{"cat", "Sçh", `St"é`}, []string{"CaT", `"Sçh"`, `"St""é"`}, qualified)
				seen := make(map[ast.Node]int)
				if got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if _, transient := node.(*ast.Integer); transient {
						t.Fatal("ALTER retained its transient Integer carrier")
					}
					seen[node]++
					return node
				}}); !ok || got != n || len(seen) != 5 || seen[n] != 1 || seen[n.Defnames] != 1 {
					t.Fatal("ALTER Visitor lost the root or name list")
				}
				for _, part := range n.Defnames.Items {
					if seen[part] != 1 {
						t.Fatal("ALTER Visitor lost a qualified-name component")
					}
				}
				if got := restoreString(t, n); strings.HasSuffix(got, " DEFAULT") != (value.sql == "DEFAULT") {
					t.Fatalf("ALTER STATISTICS Restore = %s", got)
				}
			})
		}
	}
	t.Run("create Visitor list writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, `CREATE STATISTICS IF NOT EXISTS old (ndistinct) ON a FROM t`).(*ast.CreateStatsStmt)
		fresh := mustParseOne(t, `CREATE STATISTICS fresh (mcv) ON (007) FROM u`).(*ast.CreateStatsStmt)
		old := []*ast.List{n.Defnames, n.StatTypes, n.Exprs, n.Relations}
		want := []*ast.List{fresh.Defnames, fresh.StatTypes, fresh.Exprs, fresh.Relations}
		visited := 0
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == n {
					visited++
				}
				for i, list := range old {
					if node == list {
						visited++
						return want[i], true
					}
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if got, ok := n.Accept(v); !ok || got != n || visited != 5 || n.Defnames != want[0] || n.StatTypes != want[1] || n.Exprs != want[2] || !n.IfNotExists || n.Relations != want[3] {
			t.Fatal("CREATE Visitor lost list writeback or flags")
		}
		if old[0].Items[0].(*ast.String).Str != "old" || old[1].Items[0].(*ast.String).Str != "ndistinct" || old[2].Items[0].(*ast.StatsElem).Name != "a" {
			t.Fatal("CREATE Visitor changed detached original children")
		}
		for i := range want {
			candidate := mustParseOne(t, `CREATE STATISTICS x (ndistinct) ON a FROM t`).(*ast.CreateStatsStmt)
			list := []*ast.List{candidate.Defnames, candidate.StatTypes, candidate.Exprs, candidate.Relations}[i]
			if _, ok := candidate.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == list {
					return &ast.String{Str: "wrong list type"}
				}
				return node
			}}); ok {
				t.Fatalf("CREATE accepted incompatible list %d", i)
			}
		}
	})
	t.Run("parameter Visitor native node writeback and rejection", func(t *testing.T) {
		const body = `CREATE STATISTICS x ON (007) FROM t`
		n := mustParseOne(t, body).(*ast.CreateStatsStmt)
		elem := n.Exprs.Items[0].(*ast.StatsElem)
		old := elem.Expr
		replacement := &ast.Integer{Ival: 19}
		if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == old {
				return replacement
			}
			return node
		}}); ok || elem.Expr != old {
			t.Fatal("LiteralExpr accepted an incompatible Enter replacement")
		}
		if got, ok := n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, false },
			leave: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return replacement, true
				}
				return node, true
			},
		}); !ok || got != n || n.Exprs.Items[0] != elem || elem.Expr != replacement || elem.Name != "" || replacement.Span() != loc.InvalidSpan() {
			t.Fatal("StatsElem Visitor lost native Node writeback")
		}
		assertSpan(t, body, elem, "(007)")
		assertLiteral(t, body, old, "007", "7", pkast.LiteralInteger)
		if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == elem {
				return &ast.String{Str: "wrong StatsElem type"}
			}
			return node
		}}); ok {
			t.Fatal("Visitor accepted an incompatible StatsElem replacement")
		}
	})
	t.Run("alter Visitor name writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, `ALTER STATISTICS IF EXISTS old SET STATISTICS -017`).(*ast.AlterStatsStmt)
		fresh := mustParseOne(t, `ALTER STATISTICS "Sçh"."Fresh" SET STATISTICS DEFAULT`).(*ast.AlterStatsStmt)
		old := n.Defnames
		if got, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == old {
				return fresh.Defnames
			}
			return node
		}}); !ok || got != n || n.Defnames != fresh.Defnames || !n.MissingOk || n.Stxstattarget != -17 || old.Items[0].(*ast.String).Str != "old" {
			t.Fatal("ALTER Visitor lost name writeback or changed scalar fields")
		}
		if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == n.Defnames {
				return &ast.String{Str: "wrong list type"}
			}
			return node
		}}); ok {
			t.Fatal("ALTER Visitor accepted an incompatible name list")
		}
	})
	for _, tc := range []struct{ name, body string }{
		{name: "missing guarded name diagnostic and reuse", body: `CREATE STATISTICS IF NOT EXISTS ;`},
		{name: "missing kind diagnostic and reuse", body: `CREATE STATISTICS x (ndistinct, ;`},
		{name: "missing parameter diagnostic and reuse", body: `CREATE STATISTICS x ON a, ;`},
		{name: "missing target diagnostic and reuse", body: `ALTER STATISTICS x SET STATISTICS ;`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			const createBody = `CREATE STATISTICS IF NOT EXISTS "Old"."St" (ndistinct, ndistinct) ON "C""é", lower('O''é'), (007) FROM t, u`
			createSQL := prefix + createBody
			stmt, err := p.ParseOneStmt(createSQL)
			if err != nil {
				t.Fatal(err)
			}
			create := stmt.(*ast.CreateStatsStmt)
			names, kinds, params := create.Defnames, create.StatTypes, create.Exprs
			retained := append([]ast.Node{create, names, kinds, params}, names.Items...)
			retained = append(retained, kinds.Items...)
			retained = append(retained, params.Items...)
			call := params.Items[1].(*ast.StatsElem).Expr.(*ast.FuncCallExpr)
			arg := call.Args[0]
			literal := params.Items[2].(*ast.StatsElem).Expr
			retained = append(retained, call, arg, literal)
			spans := make([]loc.Span, len(retained))
			for i, node := range retained {
				spans[i] = node.Span()
			}
			const alterBody = `ALTER STATISTICS IF EXISTS "Old"."St" SET STATISTICS -017`
			stmt, err = p.ParseOneStmt(prefix + alterBody)
			if err != nil {
				t.Fatal(err)
			}
			alter := stmt.(*ast.AlterStatsStmt)
			alterNames := alter.Defnames
			invalid := prefix + tc.body
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("statistics diagnostic = %T/%v", stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || parseErr.Span != (loc.Span{Start: loc.ByteOffset(len(invalid) - 1), End: loc.ByteOffset(len(invalid))}) || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message {
				t.Fatalf("statistics diagnostic span = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt(`CREATE STATISTICS ON later FROM fresh`)
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.CreateStatsStmt)
			if fresh == create || fresh.IfNotExists || fresh.Defnames != nil || fresh.StatTypes != nil || fresh.Relations == nil || fresh.Relations == create.Relations || len(fresh.Relations.Items) != 1 || fresh.Stxcomment != "" || fresh.Exprs == params || len(fresh.Exprs.Items) != 1 || fresh.Exprs.Items[0].(*ast.StatsElem).Name != "later" || fresh.Exprs.Items[0].(*ast.StatsElem).Expr != nil {
				t.Fatalf("reused CREATE = %#v", fresh)
			}
			stmt, err = p.ParseOneStmt(`ALTER STATISTICS fresh SET STATISTICS DEFAULT`)
			if err != nil {
				t.Fatal(err)
			}
			freshAlter := stmt.(*ast.AlterStatsStmt)
			if freshAlter == alter || freshAlter.Defnames == alterNames || freshAlter.MissingOk || freshAlter.Stxstattarget != 0 || alter.Defnames != alterNames || !alter.MissingOk || alter.Stxstattarget != -17 {
				t.Fatal("parser reuse changed ALTER fields or shared its name list")
			}
			if create.Defnames != names || create.StatTypes != kinds || create.Exprs != params || !create.IfNotExists || create.Relations == nil || len(create.Relations.Items) != 2 || create.Stxcomment != "" || len(params.Items) != 3 || params.Items[0].(*ast.StatsElem).Name != `C"é` || params.Items[0].(*ast.StatsElem).Expr != nil || params.Items[1].(*ast.StatsElem).Expr != call || params.Items[2].(*ast.StatsElem).Expr != literal || len(call.Args) != 1 || call.Args[0] != arg {
				t.Fatal("parser reuse changed CREATE fields or child pointers")
			}
			for i, node := range append(append(append([]ast.Node{}, names.Items...), kinds.Items...), params.Items...) {
				if node != retained[4+i] || fresh.Exprs.Items[0] == node {
					t.Fatal("parser reuse changed or shared retained list members")
				}
			}
			for i, node := range retained {
				if node.Span() != spans[i] {
					t.Fatal("parser reuse changed a retained source span")
				}
			}
			assertNames(t, createSQL, names, []string{"Old", "St"}, []string{`"Old"`, `"St"`}, `"Old"."St"`)
			assertNames(t, createSQL, kinds, []string{"ndistinct", "ndistinct"}, []string{"ndistinct", "ndistinct"}, "ndistinct")
			assertNames(t, prefix+alterBody, alterNames, []string{"Old", "St"}, []string{`"Old"`, `"St"`}, `"Old"."St"`)
			assertLiteral(t, createSQL, call.Args[0], "'O''é'", "O'é", pkast.LiteralString)
			assertLiteral(t, createSQL, literal, "007", "7", pkast.LiteralInteger)
			assertRootSpan(t, createSQL, createBody, create)
			assertRootSpan(t, prefix+alterBody, alterBody, alter)
			_ = restoreString(t, create)
			_ = restoreString(t, alter)
		})
	}
}

func TestOperatorClassConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/ "
	const richMembers = `OPERATOR 1 "Sçh".< FOR ORDER BY "Sçh".sort RECHECK, ` +
		`OPERATOR 2 "Sçh".>(integer,text) FOR SEARCH RECHECK, ` +
		`FUNCTION 3 "Sçh".cmp(integer,text), FUNCTION 4 (integer,text) "Sçh".extra(), STORAGE text[]`
	const richClass = `CREATE OPERATOR CLASS "Sçh"."C""é" DEFAULT FOR TYPE integer USING "Amé" FAMILY "Sçh"."Fé" AS ` + richMembers
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertRestore := func(t *testing.T, node ast.Node) {
		t.Helper()
		var out strings.Builder
		err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
		if err != nil || out.Len() == 0 {
			t.Fatalf("%T Restore = %q / %v", node, out.String(), err)
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := prefix + body
		stmt := mustParseOne(t, sql)
		assertSpan(t, sql, stmt, body)
		assertRestore(t, stmt)
		return stmt, sql
	}
	assertStrings := func(t *testing.T, list *ast.List, want ...string) {
		t.Helper()
		if list == nil || len(list.Items) != len(want) {
			t.Fatalf("name list = %#v, want %q", list, want)
		}
		for i, text := range want {
			part, ok := list.Items[i].(*ast.String)
			if !ok || part.Str != text {
				t.Fatalf("name part %d = %#v, want %q", i, list.Items[i], text)
			}
		}
	}
	assertType := func(t *testing.T, sql string, node ast.TypeNode, raw, name string) {
		t.Helper()
		tp, ok := node.(*ast.SyntaxTypeName)
		if !ok || tp.FieldType == nil || !reflect.DeepEqual(tp.FieldType.PGName, []string{name}) {
			t.Fatalf("type = %#v, want %q", node, name)
		}
		assertSpan(t, sql, tp, raw)
	}
	for _, tc := range []struct {
		name, body, am, handlerSpan string
		kind                        byte
		parts                       []string
	}{
		{"access index", `CREATE ACCESS METHOD MiXeD TYPE INDEX HANDLER h`, "mixed", "h", byte(ast.AMTYPE_INDEX), []string{"h"}},
		{"access table qualified handler", `CREATE ACCESS METHOD "Amé" TYPE TABLE HANDLER CaT."Sçh"."H""é"`, "Amé", `."Sçh"`, byte(ast.AMTYPE_TABLE), []string{"cat", "Sçh", `H"é`}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, sql := parse(t, tc.body)
			n := stmt.(*ast.CreateAmStmt)
			if n.Amname != tc.am || n.Amtype != tc.kind {
				t.Fatalf("access method fields = %#v", n)
			}
			assertStrings(t, n.HandlerName, tc.parts...)
			assertSpan(t, sql, n.HandlerName, tc.handlerSpan)
			for _, part := range n.HandlerName.Items {
				if part.Span() != loc.InvalidSpan() {
					t.Fatalf("handler child acquired source span: %v", part.Span())
				}
			}
		})
	}
	for _, rich := range []bool{false, true} {
		name, body := "class defaults", `CREATE OPERATOR CLASS c FOR TYPE integer USING btree AS OPERATOR 1 <`
		if rich {
			name, body = "class family and ordered members", richClass
		}
		t.Run(name, func(t *testing.T) {
			stmt, sql := parse(t, body)
			n := stmt.(*ast.CreateOpClassStmt)
			assertType(t, sql, n.Datatype, "integer", "int4")
			if n.IsDefault != rich || (n.Opfamilyname != nil) != rich || n.Items == nil {
				t.Fatalf("class flags and lists = %#v", n)
			}
			if !rich {
				if n.Amname != "btree" || len(n.Items.Items) != 1 {
					t.Fatalf("default class = %#v", n)
				}
				assertStrings(t, n.Opclassname, "c")
				assertSpan(t, sql, n.Opclassname, "c")
				assertSpan(t, sql, n.Opclassname.Items[0], "c")
				assertSpan(t, sql, n.Items, "OPERATOR 1 <")
				return
			}
			if n.Amname != "Amé" || len(n.Items.Items) != 5 || n.Opclassname == n.Opfamilyname || n.Opclassname.Items[0] == n.Opfamilyname.Items[0] {
				t.Fatalf("rich class fields or ownership = %#v", n)
			}
			assertStrings(t, n.Opclassname, "Sçh", `C"é`)
			assertStrings(t, n.Opfamilyname, "Sçh", "Fé")
			assertSpan(t, sql, n.Opclassname, `"Sçh"."C""é"`)
			assertSpan(t, sql, n.Opfamilyname, `"Sçh"."Fé"`)
			for _, list := range []*ast.List{n.Opclassname, n.Opfamilyname} {
				assertSpan(t, sql, list.Items[0], `"Sçh"`)
			}
			assertSpan(t, sql, n.Opclassname.Items[1], `"C""é"`)
			assertSpan(t, sql, n.Opfamilyname.Items[1], `"Fé"`)
			members := []string{
				`OPERATOR 1 "Sçh".< FOR ORDER BY "Sçh".sort RECHECK`,
				`OPERATOR 2 "Sçh".>(integer,text) FOR SEARCH RECHECK`,
				`FUNCTION 3 "Sçh".cmp(integer,text)`, `FUNCTION 4 (integer,text) "Sçh".extra()`, `STORAGE text[]`,
			}
			assertSpan(t, sql, n.Items, members[0])
			for i, member := range members {
				item := n.Items.Items[i].(*ast.CreateOpClassItem)
				assertSpan(t, sql, item, member)
				assertRestore(t, item)
				if (item.ClassArgs != nil) != (i == 3) || i == 3 && len(item.ClassArgs.Items) != 2 {
					t.Fatalf("member %d class arguments = %#v", i, item.ClassArgs)
				}
				for _, earlier := range n.Items.Items[:i] {
					if earlier == item {
						t.Fatal("members share a node")
					}
				}
			}
		})
	}
	for _, tc := range []struct {
		name, member, object, restored, nameSpan string
		kind, number                             int
		names, args, partSpans                   []string
		bare, unspecified, order, classArgs      bool
	}{
		{name: "bare operator order recheck", member: `OPERATOR 32767 "Sçh".< FOR ORDER BY "Sçh"."Fé" RECHECK`, kind: ast.OPCLASS_ITEM_OPERATOR, number: 32767, names: []string{"Sçh", "<"}, bare: true, order: true, restored: `"Sçh".<`, nameSpan: `"Sçh".<`, partSpans: []string{`"Sçh"`, "<"}},
		{name: "bare operator search", member: `OPERATOR 0 < FOR SEARCH`, kind: ast.OPCLASS_ITEM_OPERATOR, names: []string{"<"}, bare: true, restored: `<`, nameSpan: "<", partSpans: []string{"<"}},
		{name: "bare operator default purpose", member: `OPERATOR 7 <`, kind: ast.OPCLASS_ITEM_OPERATOR, number: 7, names: []string{"<"}, bare: true, restored: `<`, nameSpan: "<", partSpans: []string{"<"}},
		{name: "typed binary operator", member: `OPERATOR 8 "Sçh".>(integer,text) FOR SEARCH RECHECK`, object: `"Sçh".>(integer,text)`, kind: ast.OPCLASS_ITEM_OPERATOR, number: 8, names: []string{"Sçh", ">"}, args: []string{"integer", "text"}, restored: `"Sçh".> ("int4", "text")`, nameSpan: `"Sçh".>`, partSpans: []string{`"Sçh"`, ">"}},
		{name: "typed unary left none", member: `OPERATOR 9 <(NONE,text)`, object: `<(NONE,text)`, kind: ast.OPCLASS_ITEM_OPERATOR, number: 9, names: []string{"<"}, args: []string{"", "text"}, restored: `< (NONE, "text")`, nameSpan: "<", partSpans: []string{"<"}},
		{name: "typed unary right none", member: `OPERATOR 10 >(integer,NONE)`, object: `>(integer,NONE)`, kind: ast.OPCLASS_ITEM_OPERATOR, number: 10, names: []string{">"}, args: []string{"integer", ""}, restored: `> ("int4", NONE)`, nameSpan: ">", partSpans: []string{">"}},
		{name: "function signature", member: `FUNCTION 11 cmp(integer,text)`, object: `cmp(integer,text)`, kind: ast.OPCLASS_ITEM_FUNCTION, number: 11, names: []string{"cmp"}, args: []string{"integer", "text"}, restored: `"cmp"("int4", "text")`},
		{name: "function unspecified arguments", member: `FUNCTION 12 cmp`, object: `cmp`, kind: ast.OPCLASS_ITEM_FUNCTION, number: 12, names: []string{"cmp"}, unspecified: true, restored: `"cmp"`},
		{name: "function class arguments", member: `FUNCTION 13 (integer,text) extra()`, object: `extra()`, kind: ast.OPCLASS_ITEM_FUNCTION, number: 13, classArgs: true, names: []string{"extra"}, restored: `"extra"()`},
		{name: "storage member", member: `STORAGE text[]`, kind: ast.OPCLASS_ITEM_STORAGETYPE},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, sql := parse(t, `ALTER OPERATOR FAMILY f USING btree ADD `+tc.member)
			n := stmt.(*ast.AlterOpFamilyStmt)
			if n.IsDrop || n.Amname != "btree" || n.Items == nil || len(n.Items.Items) != 1 {
				t.Fatalf("ADD carrier = %#v", n)
			}
			item := n.Items.Items[0].(*ast.CreateOpClassItem)
			if item.Itemtype != tc.kind || item.Number != tc.number || (item.ClassArgs != nil) != tc.classArgs || (item.OrderFamily != nil) != tc.order {
				t.Fatalf("member fields = %#v", item)
			}
			assertSpan(t, sql, n.Items, tc.member)
			assertSpan(t, sql, item, tc.member)
			assertRestore(t, item)
			if tc.kind == ast.OPCLASS_ITEM_STORAGETYPE {
				if item.Name != nil {
					t.Fatalf("storage has a name: %#v", item)
				}
				assertType(t, sql, item.Storedtype, "text[]", "text")
				return
			}
			if item.Storedtype != nil || item.Name == nil || item.Name.ArgsUnspecified != tc.unspecified {
				t.Fatalf("operator/function shape = %#v", item)
			}
			obj := item.Name
			assertStrings(t, obj.Objname, tc.names...)
			if tc.bare {
				if obj.Span() != loc.InvalidSpan() || obj.Objargs != nil || obj.ArgsUnspecified {
					t.Fatalf("synthetic bare operator signature = %#v / %v", obj, obj.Span())
				}
			} else {
				assertSpan(t, sql, obj, tc.object)
			}
			switch {
			case tc.kind == ast.OPCLASS_ITEM_OPERATOR:
				assertSpan(t, sql, obj.Objname, tc.nameSpan)
				for i, part := range obj.Objname.Items {
					assertSpan(t, sql, part, tc.partSpans[i])
				}
			case tc.unspecified:
				if obj.Objname.Span() != loc.InvalidSpan() {
					t.Fatal("unspecified function name list acquired a span")
				}
			default:
				assertSpan(t, sql, obj.Objname, tc.names[0])
			}
			if tc.order {
				assertStrings(t, item.OrderFamily, "Sçh", "Fé")
				assertSpan(t, sql, item.OrderFamily, `"Sçh"."Fé"`)
				assertSpan(t, sql, item.OrderFamily.Items[0], `"Sçh"`)
				assertSpan(t, sql, item.OrderFamily.Items[1], `"Fé"`)
			}
			if tc.args == nil {
				if obj.Objargs != nil {
					t.Fatalf("absent signature arguments = %#v", obj.Objargs)
				}
			} else {
				if obj.Objargs == nil || len(obj.Objargs.Items) != len(tc.args) {
					t.Fatalf("signature arguments = %#v", obj.Objargs)
				}
				if tc.kind == ast.OPCLASS_ITEM_OPERATOR {
					argsStart := strings.IndexByte(tc.object, '(')
					if argsStart < 0 {
						t.Fatal("operator signature fixture has no opening parenthesis")
					}
					assertSpan(t, sql, obj.Objargs, tc.object[argsStart:])
				} else if obj.Objargs.Span() != loc.InvalidSpan() {
					t.Fatal("extracted function argument list acquired a span")
				}
				for i, raw := range tc.args {
					arg := obj.Objargs.Items[i]
					if raw == "" {
						if arg != nil {
							t.Fatalf("NONE argument %d = %#v", i, arg)
						}
						continue
					}
					var tp ast.TypeNode
					if tc.kind == ast.OPCLASS_ITEM_OPERATOR {
						wrapped := arg.(*ast.DataType)
						if wrapped.Span() != loc.InvalidSpan() {
							t.Fatal("operator type wrapper acquired a span")
						}
						tp = wrapped.Type
					} else {
						tp = arg.(ast.TypeNode)
					}
					normalized := raw
					if raw == "integer" {
						normalized = "int4"
					}
					assertType(t, sql, tp, raw, normalized)
				}
			}
			var out strings.Builder
			err := obj.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
			if err != nil {
				t.Fatal(err)
			}
			unary := len(tc.args) == 2 && (tc.args[0] == "" || tc.args[1] == "")
			if unary {
				visited := 0
				if got, ok := n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) {
						if _, yes := node.(*ast.DataType); yes {
							visited++
						}
						return node, false
					},
					leave: func(node ast.Node) (ast.Node, bool) { return node, true },
				}); !ok || got != n || visited != 1 {
					t.Fatalf("unary nil-slot Visitor = %T/%v, arguments %d", got, ok, visited)
				}
			}
			if out.String() != tc.restored {
				t.Fatalf("signature Restore = %q, want %q", out.String(), tc.restored)
			}
		})
	}
	t.Run("create family", func(t *testing.T) {
		stmt, sql := parse(t, `CREATE OPERATOR FAMILY "Sçh"."Fé" USING MiXeD`)
		n := stmt.(*ast.CreateOpFamilyStmt)
		if n.Amname != "mixed" {
			t.Fatalf("family access method = %q", n.Amname)
		}
		assertStrings(t, n.Opfamilyname, "Sçh", "Fé")
		assertSpan(t, sql, n.Opfamilyname, `"Sçh"."Fé"`)
		assertSpan(t, sql, n.Opfamilyname.Items[0], `"Sçh"`)
		assertSpan(t, sql, n.Opfamilyname.Items[1], `"Fé"`)
	})
	for _, drop := range []bool{false, true} {
		name, operation, first, second := "alter family add repeated operators", "ADD", `OPERATOR 1 <`, `OPERATOR 1 <`
		if drop {
			name, operation, first, second = "alter family drop types", "DROP", `OPERATOR 0 (integer,text)`, `FUNCTION 32767 (text,integer)`
		}
		t.Run(name, func(t *testing.T) {
			stmt, sql := parse(t, `ALTER OPERATOR FAMILY "Sçh"."Fé" USING "Amé" `+operation+` `+first+`, `+second)
			n := stmt.(*ast.AlterOpFamilyStmt)
			if n.IsDrop != drop || n.Amname != "Amé" || n.Items == nil || len(n.Items.Items) != 2 || n.Items.Items[0] == n.Items.Items[1] {
				t.Fatalf("alter family fields and ownership = %#v", n)
			}
			assertStrings(t, n.Opfamilyname, "Sçh", "Fé")
			assertSpan(t, sql, n.Opfamilyname, `"Sçh"."Fé"`)
			assertSpan(t, sql, n.Items, first)
			for i, raw := range []string{first, second} {
				item := n.Items.Items[i].(*ast.CreateOpClassItem)
				assertSpan(t, sql, item, raw)
				if i > 0 && n.Items.Items[i-1].Span().End >= item.Span().Start {
					t.Fatal("member occurrence spans overlap")
				}
				if (item.ClassArgs != nil) != drop || item.Storedtype != nil || item.OrderFamily != nil {
					t.Fatalf("alter member optional fields = %#v", item)
				}
				if drop {
					wantKind, wantNumber := ast.OPCLASS_ITEM_OPERATOR, 0
					if i == 1 {
						wantKind, wantNumber = ast.OPCLASS_ITEM_FUNCTION, 32767
					}
					if item.Itemtype != wantKind || item.Number != wantNumber || item.Name != nil || len(item.ClassArgs.Items) != 2 {
						t.Fatalf("DROP member fields = %#v", item)
					}
				} else if item.Itemtype != ast.OPCLASS_ITEM_OPERATOR || item.Number != 1 || item.Name == nil {
					t.Fatalf("ADD member = %#v", item)
				}
			}
			if !drop {
				a, b := n.Items.Items[0].(*ast.CreateOpClassItem), n.Items.Items[1].(*ast.CreateOpClassItem)
				if a.Name == b.Name || a.Name.Objname == b.Name.Objname || a.Name.Objname.Items[0] == b.Name.Objname.Items[0] {
					t.Fatal("repeated operators share signature/name ownership")
				}
			}
		})
	}
	for _, tc := range []struct {
		name, body string
		kind       ast.ObjectType
		behavior   ast.DropBehavior
		missing    bool
		parts      []string
	}{
		{"drop class", `DROP OPERATOR CLASS MiXeD USING btree`, ast.OBJECT_OPCLASS, ast.DROP_RESTRICT, false, []string{"btree", "mixed"}},
		{"drop class if exists", `DROP OPERATOR CLASS IF EXISTS "Sçh"."C""é" USING "Amé" CASCADE`, ast.OBJECT_OPCLASS, ast.DROP_CASCADE, true, []string{"Amé", "Sçh", `C"é`}},
		{"drop family", `DROP OPERATOR FAMILY "Sçh"."Fé" USING btree RESTRICT`, ast.OBJECT_OPFAMILY, ast.DROP_RESTRICT, false, []string{"btree", "Sçh", "Fé"}},
		{"drop family if exists", `DROP OPERATOR FAMILY IF EXISTS "Fé" USING "Amé" CASCADE`, ast.OBJECT_OPFAMILY, ast.DROP_CASCADE, true, []string{"Amé", "Fé"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, _ := parse(t, tc.body)
			n := stmt.(*ast.DropStmt)
			if n.RemoveType != int(tc.kind) || n.Behavior != int(tc.behavior) || n.Missing_ok != tc.missing || n.Concurrent || len(n.Objects) != len(tc.parts) {
				t.Fatalf("DROP fields = %#v", n)
			}
			for i, text := range tc.parts {
				object := n.Objects[i]
				if object == nil || object.Span() != (loc.Span{}) || object.Name.Span != (loc.Span{}) || len(object.Name.Parts) != 1 || object.Name.Parts[0] != (lex.Ident{Name: text}) {
					t.Fatalf("synthetic DROP target %d = %#v, want %q", i, object, text)
				}
				for _, earlier := range n.Objects[:i] {
					if object == earlier {
						t.Fatal("DROP targets share node ownership")
					}
				}
			}
			seen := 0
			if got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if _, yes := node.(*ast.TableName); yes {
						if node != n.Objects[seen] {
							t.Fatal("DROP Visitor reordered targets")
						}
						seen++
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			}); !ok || got != n || seen != len(tc.parts) {
				t.Fatalf("DROP concrete Visitor = %T/%v, targets %d", got, ok, seen)
			}
		})
	}
	t.Run("concrete Visitor replacement and child writeback", func(t *testing.T) {
		rewrite := func(root ast.Node, replacements map[ast.Node]ast.Node) {
			t.Helper()
			seen := make(map[ast.Node]int)
			span := root.Span()
			got, ok := root.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					seen[node]++
					if replacement, yes := replacements[node]; yes {
						return replacement, true
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			if !ok || got != root || seen[root] != 1 || root.Span() != span {
				t.Fatalf("%T Visitor lost its concrete root/span", root)
			}
			for old := range replacements {
				if seen[old] != 1 {
					t.Fatalf("%T child was visited %d times", old, seen[old])
				}
			}
		}
		n := mustParseOne(t, prefix+richClass).(*ast.CreateOpClassStmt)
		fresh := mustParseOne(t, prefix+strings.ReplaceAll(richClass, "Sçh", "Néw")).(*ast.CreateOpClassStmt)
		oldItems := n.Items
		rewrite(n, map[ast.Node]ast.Node{n.Datatype: fresh.Datatype, n.Opclassname: fresh.Opclassname, n.Opfamilyname: fresh.Opfamilyname, n.Items: fresh.Items})
		if n.Datatype != fresh.Datatype || n.Opclassname != fresh.Opclassname || n.Opfamilyname != fresh.Opfamilyname || n.Items != fresh.Items || !n.IsDefault || n.Amname != "Amé" {
			t.Fatal("class Visitor lost direct child pointer writeback or scalar fields")
		}
		typed, next := oldItems.Items[1].(*ast.CreateOpClassItem), fresh.Items.Items[1].(*ast.CreateOpClassItem)
		oldName := typed.Name
		rewrite(typed, map[ast.Node]ast.Node{typed.Name: next.Name})
		if typed.Name != next.Name || typed.Number != 2 || typed.ClassArgs != nil {
			t.Fatal("item Visitor lost ObjectWithArgs pointer writeback")
		}
		rewrite(oldName, map[ast.Node]ast.Node{oldName.Objname: next.Name.Objname, oldName.Objargs: next.Name.Objargs})
		if oldName.Objname != next.Name.Objname || oldName.Objargs != next.Name.Objargs {
			t.Fatal("ObjectWithArgs Visitor lost name/argument list writeback")
		}
		bare, nextBare := oldItems.Items[0].(*ast.CreateOpClassItem), fresh.Items.Items[0].(*ast.CreateOpClassItem)
		rewrite(bare, map[ast.Node]ast.Node{bare.OrderFamily: nextBare.OrderFamily})
		if bare.OrderFamily != nextBare.OrderFamily || bare.Name.Span() != loc.InvalidSpan() {
			t.Fatal("item Visitor lost order-family writeback or stamped a synthetic signature")
		}
		storage, nextStorage := oldItems.Items[4].(*ast.CreateOpClassItem), fresh.Items.Items[4].(*ast.CreateOpClassItem)
		rewrite(storage, map[ast.Node]ast.Node{storage.Storedtype: nextStorage.Storedtype})
		if storage.Storedtype != nextStorage.Storedtype {
			t.Fatal("storage Visitor lost TypeNode writeback")
		}
		rewrite(oldItems, map[ast.Node]ast.Node{bare: nextBare})
		if oldItems.Items[0] != nextBare {
			t.Fatal("member list Visitor lost concrete item writeback")
		}
		am := mustParseOne(t, `CREATE ACCESS METHOD a TYPE INDEX HANDLER h`).(*ast.CreateAmStmt)
		amNext := mustParseOne(t, `CREATE ACCESS METHOD b TYPE TABLE HANDLER nh`).(*ast.CreateAmStmt)
		rewrite(am, map[ast.Node]ast.Node{am.HandlerName: amNext.HandlerName})
		if am.HandlerName != amNext.HandlerName || am.Amname != "a" || am.Amtype != byte(ast.AMTYPE_INDEX) {
			t.Fatal("access-method Visitor changed scalar fields or lost handler writeback")
		}
		family := mustParseOne(t, `CREATE OPERATOR FAMILY f USING btree`).(*ast.CreateOpFamilyStmt)
		familyNext := mustParseOne(t, `CREATE OPERATOR FAMILY nf USING hash`).(*ast.CreateOpFamilyStmt)
		rewrite(family, map[ast.Node]ast.Node{family.Opfamilyname: familyNext.Opfamilyname})
		if family.Opfamilyname != familyNext.Opfamilyname || family.Amname != "btree" {
			t.Fatal("family Visitor lost name writeback")
		}
		alter := mustParseOne(t, `ALTER OPERATOR FAMILY f USING btree DROP OPERATOR 1 (integer,text)`).(*ast.AlterOpFamilyStmt)
		alterNext := mustParseOne(t, `ALTER OPERATOR FAMILY nf USING hash DROP FUNCTION 2 (text,integer)`).(*ast.AlterOpFamilyStmt)
		rewrite(alter, map[ast.Node]ast.Node{alter.Opfamilyname: alterNext.Opfamilyname, alter.Items: alterNext.Items})
		if alter.Opfamilyname != alterNext.Opfamilyname || alter.Items != alterNext.Items || !alter.IsDrop || alter.Amname != "btree" {
			t.Fatal("alter-family Visitor lost list writeback or scalar fields")
		}
		drop := mustParseOne(t, `DROP OPERATOR CLASS c USING btree`).(*ast.DropStmt)
		dropNext := mustParseOne(t, `DROP OPERATOR CLASS nc USING hash`).(*ast.DropStmt)
		rewrite(drop, map[ast.Node]ast.Node{drop.Objects[0]: dropNext.Objects[0], drop.Objects[1]: dropNext.Objects[1]})
		if drop.Objects[0] != dropNext.Objects[0] || drop.Objects[1] != dropNext.Objects[1] || drop.RemoveType != int(ast.OBJECT_OPCLASS) {
			t.Fatal("DROP Visitor lost target pointer writeback")
		}
		for _, pair := range [][2]ast.Node{{am, amNext}, {n, fresh}, {family, familyNext}, {alter, alterNext}, {drop, dropNext}} {
			seen := 0
			got, ok := pair[0].Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == pair[0] {
					seen++
					return pair[1]
				}
				return node
			}})
			if !ok || got != pair[1] || seen != 1 || reflect.TypeOf(got) != reflect.TypeOf(pair[0]) {
				t.Fatalf("%T concrete-root replacement = %T/%v, visits %d", pair[0], got, ok, seen)
			}
		}
	})
	t.Run("diagnostics and success failure success reuse", func(t *testing.T) {
		p := pgparser.New()
		bodies := []string{
			`CREATE ACCESS METHOD "Amé" TYPE TABLE HANDLER CaT."Sçh"."H""é"`, richClass,
			`CREATE OPERATOR FAMILY "Sçh"."Fé" USING "Amé"`,
			`ALTER OPERATOR FAMILY "Sçh"."Fé" USING "Amé" DROP OPERATOR 1 (integer,text), FUNCTION 2 (text,integer)`,
			`DROP OPERATOR CLASS IF EXISTS "Sçh"."C""é" USING "Amé" CASCADE`,
		}
		retained, expected := make([]ast.StmtNode, len(bodies)), make([]ast.StmtNode, len(bodies))
		owned := make(map[ast.Node]loc.Span)
		order := make([][]ast.Node, len(bodies))
		for i, body := range bodies {
			var err error
			retained[i], err = p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			expected[i] = mustParseOne(t, prefix+body)
			if _, ok := retained[i].Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if _, exists := owned[node]; exists {
						t.Fatalf("retained AST shares %T node ownership", node)
					}
					owned[node] = node.Span()
					order[i] = append(order[i], node)
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			}); !ok {
				t.Fatal("retained AST Visitor failed")
			}
		}
		for _, body := range []string{
			`CREATE ACCESS METHOD am TYPE INDEX HANDLER ;`,
			`CREATE OPERATOR CLASS c FOR TYPE integer USING btree AS ;`,
			`CREATE OPERATOR CLASS c FOR TYPE integer USING btree AS OPERATOR 1 <(integer, ;`,
			`ALTER OPERATOR FAMILY f USING btree ADD FUNCTION 1 (integer,text) ;`,
			`CREATE OPERATOR FAMILY f USING ;`,
			`ALTER OPERATOR FAMILY f USING btree DROP OPERATOR 1 (integer, ;`,
			`DROP OPERATOR CLASS c USING ;`,
			`DROP OPERATOR FAMILY IF EXISTS f USING ;`,
		} {
			invalid := "/*é*/\n" + body
			stmt, err := p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message {
				t.Fatalf("%q diagnostic span = %q/%v; %#v", invalid, raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt(`CREATE OPERATOR CLASS fresh FOR TYPE text USING hash AS STORAGE text`)
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.CreateOpClassStmt)
			if fresh.IsDefault || fresh.Opfamilyname != nil || fresh.Amname != "hash" || fresh.Items == nil || len(fresh.Items.Items) != 1 || fresh.Items.Items[0].(*ast.CreateOpClassItem).ClassArgs != nil {
				t.Fatalf("reused parser retained previous class state: %#v", fresh)
			}
			if _, ok := fresh.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if _, shared := owned[node]; shared {
						t.Fatal("reused parser shared a retained AST pointer")
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			}); !ok {
				t.Fatal("reused parser produced an invalid AST")
			}
		}
		for i, stmt := range retained {
			if !reflect.DeepEqual(stmt, expected[i]) {
				t.Fatalf("reuse changed retained %T values", stmt)
			}
			seen := 0
			if _, ok := stmt.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if seen >= len(order[i]) || node != order[i][seen] || node.Span() != owned[node] {
						t.Fatalf("reuse changed retained %T pointer order/span", node)
					}
					seen++
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			}); !ok || seen != len(order[i]) {
				t.Fatal("reuse changed retained AST traversal")
			}
			assertSpan(t, prefix+bodies[i], stmt, bodies[i])
			assertRestore(t, stmt)
		}
	})
}

func TestCastTransformConversionConstructionAlignment(t *testing.T) {
	const writtenType = `"Sçh"."T""é"[2]`
	const functionName = `CaT."Sçh"."F""é"`
	const signature = functionName + `(IN x ` + writtenType + `, OUT y integer)`
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	parse := func(t *testing.T, body string) (ast.StmtNode, string) {
		t.Helper()
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql)
		assertSpan(t, sql, n, body)
		return n, sql
	}
	nodeText := func(t *testing.T, node ast.Node) string {
		t.Helper()
		var out strings.Builder
		if err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
			t.Fatal(err)
		}
		return out.String()
	}
	assertIdentity := func(t *testing.T, root ast.Node) {
		t.Helper()
		roots := 0
		v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if !ast.NodePresent(node) {
				t.Fatal("Visitor received a nil child")
			}
			if node == root {
				roots++
			}
			return node
		}}
		if got, ok := root.Accept(v); !ok || got != root || roots != 1 {
			t.Fatalf("%T identity Visitor = %T / %v, root visits %d", root, got, ok, roots)
		}
	}
	assertType := func(t *testing.T, sql string, node ast.TypeNode, raw string) *ast.SyntaxTypeName {
		t.Helper()
		tp, ok := node.(*ast.SyntaxTypeName)
		if !ok || tp == nil || tp.FieldType == nil || tp.TypeCore() != &tp.BaseTypeName || tp.SetOf || tp.PercentType || tp.Modifiers != nil || tp.Keywords != nil {
			t.Fatalf("native type %q = %#v", raw, node)
		}
		assertSpan(t, sql, tp, raw)
		if raw == writtenType {
			if !reflect.DeepEqual(tp.FieldType.PGName, []string{"Sçh", `T"é`}) || !reflect.DeepEqual(tp.FieldType.PGArrayBounds, []int64{2}) || len(tp.Name.Parts) != 2 || len(tp.ArrayBounds) != 1 {
				t.Fatalf("qualified array metadata = %#v / %#v", tp, tp.FieldType)
			}
			for i, spelling := range []string{`"Sçh"`, `"T""é"`} {
				part := tp.Name.Parts[i]
				if value, err := part.Span.Slice(sql); err != nil || value != spelling || part.Raw != spelling || part.Quote != lex.QuoteDouble || part.Name != []string{"Sçh", `T"é`}[i] {
					t.Fatalf("type part %d = %#v / %q / %v", i, part, value, err)
				}
			}
			if value, err := tp.Name.Span.Slice(sql); err != nil || value != `"Sçh"."T""é"` {
				t.Fatalf("type name span = %q / %v", value, err)
			}
			bound := tp.ArrayBounds[0]
			if value, err := bound.Span.Slice(sql); err != nil || value != "[2]" {
				t.Fatalf("array bound span = %q / %v", value, err)
			}
			size, ok := bound.Size.(*ast.LiteralExpr)
			if !ok || size.Kind != pkast.LiteralInteger || size.Raw != "2" || size.Value != "2" {
				t.Fatalf("array size = %#v", bound.Size)
			}
			assertSpan(t, sql, size, "2")
			if got := nodeText(t, tp); got != writtenType {
				t.Fatalf("qualified type Restore = %q", got)
			}
		} else {
			if raw != "integer" || !reflect.DeepEqual(tp.FieldType.PGName, []string{"int4"}) || tp.ArrayBounds != nil || tp.FieldType.PGArrayBounds != nil || len(tp.Name.Parts) != 1 {
				t.Fatalf("integer metadata = %#v / %#v", tp, tp.FieldType)
			}
			part := tp.Name.Parts[0]
			if value, err := part.Span.Slice(sql); err != nil || value != raw || part.Name != "int4" || part.Raw != raw || part.Quote != lex.QuoteUnquoted || nodeText(t, tp) != `"int4"` {
				t.Fatalf("integer name = %#v / %q / %v", part, value, err)
			}
		}
		return tp
	}
	type functionCase struct {
		raw, restored string
		names, args   []string
		unspecified   bool
	}
	rich := functionCase{raw: signature, restored: `"cat"."Sçh"."F""é"(IN "x" ` + writtenType + `, OUT "y" "int4")`, names: []string{"cat", "Sçh", `F"é`}, args: []string{writtenType, "integer"}}
	bare := functionCase{raw: "bare", restored: `"bare"`, names: []string{"bare"}, unspecified: true}
	empty := functionCase{raw: "same()", restored: `"same"()`, names: []string{"same"}}
	typed := functionCase{raw: "same(integer)", restored: `"same"("int4")`, names: []string{"same"}, args: []string{"integer"}}
	assertFunction := func(t *testing.T, sql string, node *ast.ObjectWithArgs, want functionCase) {
		t.Helper()
		if node == nil || node.Objname == nil || len(node.Objname.Items) != len(want.names) || node.ArgsUnspecified != want.unspecified || (node.Objargs == nil) != (want.args == nil) {
			t.Fatalf("function %q = %#v", want.raw, node)
		}
		assertSpan(t, sql, node, want.raw)
		name := want.raw
		if i := strings.IndexByte(name, '('); i >= 0 {
			name = name[:i]
		}
		if want.unspecified {
			if node.Objname.Span() != loc.InvalidSpan() {
				t.Fatalf("bare function name span = %v", node.Objname.Span())
			}
		} else {
			assertSpan(t, sql, node.Objname, name)
		}
		for i, value := range want.names {
			part := node.Objname.Items[i].(*ast.String)
			if part.Str != value || (i == 0 && part.Span() != loc.InvalidSpan()) {
				t.Fatalf("function name %d = %#v / %v", i, part, part.Span())
			}
			if i > 0 {
				assertSpan(t, sql, part, []string{"", `"Sçh"`, `"F""é"`}[i])
			}
		}
		if node.Objargs != nil {
			if len(node.Objargs.Items) != len(want.args) || node.Objargs.Span() != loc.InvalidSpan() {
				t.Fatalf("synthetic argument list = %#v", node.Objargs)
			}
			for i, raw := range want.args {
				assertType(t, sql, node.Objargs.Items[i].(ast.TypeNode), raw)
			}
		}
		if got := nodeText(t, node); got != want.restored {
			t.Fatalf("function Restore = %q, want %q", got, want.restored)
		}
	}
	for _, form := range []struct {
		name, sql string
		function  bool
		inout     bool
	}{
		{"function", "WITH FUNCTION " + signature, true, false},
		{"without function", "WITHOUT FUNCTION", false, false},
		{"inout", "WITH INOUT", false, true},
	} {
		for _, context := range []struct {
			name, sql string
			value     ast.CoercionContext
		}{
			{"explicit", "", ast.COERCION_EXPLICIT},
			{"implicit", " AS IMPLICIT", ast.COERCION_IMPLICIT},
			{"assignment", " AS ASSIGNMENT", ast.COERCION_ASSIGNMENT},
		} {
			t.Run("cast "+form.name+" "+context.name, func(t *testing.T) {
				stmt, sql := parse(t, "CREATE CAST ("+writtenType+" AS integer) "+form.sql+context.sql)
				n := stmt.(*ast.CreateCastStmt)
				source := assertType(t, sql, n.Sourcetype, writtenType)
				target := assertType(t, sql, n.Targettype, "integer")
				if n.Context != context.value || n.Inout != form.inout || (n.Func != nil) != form.function || source == target || source.FieldType == target.FieldType {
					t.Fatalf("cast fields = %#v", n)
				}
				if form.function {
					assertFunction(t, sql, n.Func, rich)
					for i, outer := range []*ast.SyntaxTypeName{source, target} {
						arg := n.Func.Objargs.Items[i].(*ast.SyntaxTypeName)
						if arg == outer || arg.FieldType == outer.FieldType {
							t.Fatal("cast and signature occurrences share a type")
						}
					}
				}
				restoreString(t, n)
				assertIdentity(t, n)
			})
		}
	}
	for _, tc := range []struct {
		name, elements, language, decoded string
		replace                           bool
		from, to                          *functionCase
	}{
		{"transform from only", "FROM SQL WITH FUNCTION " + signature, "PlMiXeD", "plmixed", false, &rich, nil},
		{"transform to only", "TO SQL WITH FUNCTION bare", `"Lé""g"`, `Lé"g`, true, nil, &bare},
		{"transform from then to", "FROM SQL WITH FUNCTION same(), TO SQL WITH FUNCTION same()", "x", "x", false, &empty, &empty},
		{"transform to then from", "TO SQL WITH FUNCTION same(integer), FROM SQL WITH FUNCTION " + signature, `"Lé""g"`, `Lé"g`, true, &rich, &typed},
	} {
		t.Run(tc.name, func(t *testing.T) {
			head := "CREATE "
			if tc.replace {
				head += "OR REPLACE "
			}
			stmt, sql := parse(t, head+"TRANSFORM FOR "+writtenType+" LANGUAGE "+tc.language+" ("+tc.elements+")")
			n := stmt.(*ast.CreateTransformStmt)
			if n.Replace != tc.replace || n.Lang != tc.decoded {
				t.Fatalf("transform fields = %#v", n)
			}
			assertType(t, sql, n.TypeName, writtenType)
			for i, node := range []*ast.ObjectWithArgs{n.Fromsql, n.Tosql} {
				want := []*functionCase{tc.from, tc.to}[i]
				if want == nil {
					if node != nil {
						t.Fatalf("absent transform function %d = %#v", i, node)
					}
					continue
				}
				assertFunction(t, sql, node, *want)
			}
			if n.Fromsql != nil && n.Tosql != nil {
				if n.Fromsql == n.Tosql || n.Fromsql.Objname == n.Tosql.Objname || n.Fromsql.Objname.Items[0] == n.Tosql.Objname.Items[0] {
					t.Fatal("transform functions share an occurrence")
				}
				if n.Fromsql.Objargs != nil && (n.Fromsql.Objargs == n.Tosql.Objargs || n.Fromsql.Objargs.Items[0] == n.Tosql.Objargs.Items[0]) {
					t.Fatal("transform signatures share an occurrence")
				}
			}
			restoreString(t, n)
			assertIdentity(t, n)
		})
	}
	assertDrop := func(t *testing.T, n *ast.DropStmt, kind ast.ObjectType, missing bool, behavior ast.DropBehavior, names []string) {
		t.Helper()
		if n.RemoveType != int(kind) || n.Missing_ok != missing || n.Behavior != int(behavior) || n.Concurrent || n.Objects == nil || len(n.Objects) != len(names) {
			t.Fatalf("drop fields = %#v", n)
		}
		for i, value := range names {
			table := n.Objects[i]
			if table == nil || len(table.Name.Parts) != 1 || table.Name.Parts[0] != (lex.Ident{Name: value}) || table.Name.Span != (loc.Span{}) || table.Span() != (loc.Span{}) || table.Relpersistence != 0 {
				t.Fatalf("synthetic drop target %d = %#v", i, table)
			}
			for _, prior := range n.Objects[:i] {
				if prior == table || &prior.Name.Parts[0] == &table.Name.Parts[0] {
					t.Fatal("drop targets share storage")
				}
			}
		}
	}
	for _, tc := range []struct {
		name, body string
		kind       ast.ObjectType
		missing    bool
		behavior   ast.DropBehavior
		names      []string
	}{
		{"drop cast default", "DROP CAST (" + writtenType + " AS integer)", ast.OBJECT_CAST, false, ast.DROP_RESTRICT, []string{writtenType, `"int4"`}},
		{"drop cast cascade", "DROP CAST IF EXISTS (" + writtenType + " AS integer) CASCADE", ast.OBJECT_CAST, true, ast.DROP_CASCADE, []string{writtenType, `"int4"`}},
		{"drop cast repeated type restrict", "DROP CAST (integer AS integer) RESTRICT", ast.OBJECT_CAST, false, ast.DROP_RESTRICT, []string{`"int4"`, `"int4"`}},
		{"drop transform default", "DROP TRANSFORM FOR " + writtenType + " LANGUAGE PlMiXeD", ast.OBJECT_TRANSFORM, false, ast.DROP_RESTRICT, []string{writtenType, "plmixed"}},
		{"drop transform cascade", "DROP TRANSFORM IF EXISTS FOR " + writtenType + ` LANGUAGE "Lé""g" CASCADE`, ast.OBJECT_TRANSFORM, true, ast.DROP_CASCADE, []string{writtenType, `Lé"g`}},
		{"drop transform dotted language restrict", `DROP TRANSFORM IF EXISTS FOR integer LANGUAGE "l.g" RESTRICT`, ast.OBJECT_TRANSFORM, true, ast.DROP_RESTRICT, []string{`"int4"`, "l.g"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, _ := parse(t, tc.body)
			n := stmt.(*ast.DropStmt)
			assertDrop(t, n, tc.kind, tc.missing, tc.behavior, tc.names)
			restoreString(t, n)
			assertIdentity(t, n)
		})
	}
	assertNameList := func(t *testing.T, sql string, list *ast.List, raw string, spellings, names []string) {
		t.Helper()
		if list == nil || len(list.Items) != len(names) {
			t.Fatalf("name list %q = %#v", raw, list)
		}
		assertSpan(t, sql, list, raw)
		for i, name := range names {
			part := list.Items[i].(*ast.String)
			if part.Str != name {
				t.Fatalf("name part %d = %q, want %q", i, part.Str, name)
			}
			assertSpan(t, sql, part, spellings[i])
		}
	}
	const conversionName = `CaT."Sçh"."C""é"`
	for _, tc := range []struct {
		name, body, raw, from, to string
		spellings, names          []string
		def                       bool
	}{
		{"conversion plain", `CREATE CONVERSION MiXeD FOR 'UTF8' TO 'LATIN1' FROM MiXeD`, "MiXeD", "UTF8", "LATIN1", []string{"MiXeD"}, []string{"mixed"}, false},
		{"conversion default repeated qualified name", `CREATE DEFAULT CONVERSION ` + conversionName + ` FOR 'U''TFé' TO 'Lé' FROM ` + conversionName, conversionName, "U'TFé", "Lé", []string{"CaT", `"Sçh"`, `"C""é"`}, []string{"cat", "Sçh", `C"é`}, true},
		{"conversion empty and dollar encoding", `CREATE CONVERSION c FOR '' TO $enc$L'ATé$enc$ FROM c`, "c", "", "L'ATé", []string{"c"}, []string{"c"}, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt, sql := parse(t, tc.body)
			n := stmt.(*ast.CreateConversionStmt)
			if n.Def != tc.def || n.ForEncodingName != tc.from || n.ToEncodingName != tc.to {
				t.Fatalf("conversion fields = %#v", n)
			}
			assertNameList(t, sql, n.ConversionName, tc.raw, tc.spellings, tc.names)
			assertNameList(t, sql, n.FuncName, tc.raw, tc.spellings, tc.names)
			if n.ConversionName == n.FuncName || n.ConversionName.Items[0] == n.FuncName.Items[0] || n.ConversionName.Span() == n.FuncName.Span() {
				t.Fatal("conversion names share an occurrence")
			}
			restoreString(t, n)
			assertIdentity(t, n)
		})
	}
	t.Run("cast Visitor writeback", func(t *testing.T) {
		stmt, sql := parse(t, "CREATE CAST ("+writtenType+" AS integer) WITH FUNCTION "+signature+" AS IMPLICIT")
		n := stmt.(*ast.CreateCastStmt)
		fresh := mustParseOne(t, "CREATE CAST (integer AS "+writtenType+") WITH FUNCTION other(text)").(*ast.CreateCastStmt)
		oldSource, oldTarget, oldFunc := n.Sourcetype, n.Targettype, n.Func
		old, want := []ast.Node{oldSource, oldTarget, oldFunc}, []ast.Node{fresh.Sourcetype, fresh.Targettype, fresh.Func}
		visited := 0
		v := &projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				visited++
			}
			for i, child := range old {
				if node == child {
					visited++
					return want[i], true
				}
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}
		if got, ok := n.Accept(v); !ok || got != n || visited != 4 || n.Sourcetype != fresh.Sourcetype || n.Targettype != fresh.Targettype || n.Func != fresh.Func || n.Context != ast.COERCION_IMPLICIT || n.Inout {
			t.Fatal("cast Visitor lost concrete root, child writeback or flags")
		}
		assertSpan(t, sql, n, strings.TrimPrefix(sql, "/*é*/ "))
		assertType(t, sql, oldSource, writtenType)
		assertType(t, sql, oldTarget, "integer")
		assertFunction(t, sql, oldFunc, rich)
	})
	t.Run("transform Visitor writeback", func(t *testing.T) {
		stmt, sql := parse(t, "CREATE OR REPLACE TRANSFORM FOR "+writtenType+` LANGUAGE "Lé""g" (TO SQL WITH FUNCTION same(integer), FROM SQL WITH FUNCTION same(integer))`)
		n := stmt.(*ast.CreateTransformStmt)
		fresh := mustParseOne(t, "CREATE TRANSFORM FOR integer LANGUAGE other (FROM SQL WITH FUNCTION f(), TO SQL WITH FUNCTION g())").(*ast.CreateTransformStmt)
		oldType, oldFrom, oldTo := n.TypeName, n.Fromsql, n.Tosql
		old, want := []ast.Node{oldType, oldFrom, oldTo}, []ast.Node{fresh.TypeName, fresh.Fromsql, fresh.Tosql}
		visited := 0
		v := &projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				visited++
			}
			for i, child := range old {
				if node == child {
					visited++
					return want[i], true
				}
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}
		if got, ok := n.Accept(v); !ok || got != n || visited != 4 || n.TypeName != fresh.TypeName || n.Fromsql != fresh.Fromsql || n.Tosql != fresh.Tosql || !n.Replace || n.Lang != `Lé"g` {
			t.Fatal("transform Visitor lost concrete root, child writeback or flags")
		}
		assertSpan(t, sql, n, strings.TrimPrefix(sql, "/*é*/ "))
		assertType(t, sql, oldType, writtenType)
		assertFunction(t, sql, oldFrom, typed)
		assertFunction(t, sql, oldTo, typed)
	})
	t.Run("drop Visitor writeback", func(t *testing.T) {
		stmt, sql := parse(t, "DROP CAST IF EXISTS (integer AS integer) CASCADE")
		n := stmt.(*ast.DropStmt)
		fresh := mustParseOne(t, "DROP TRANSFORM FOR text LANGUAGE later").(*ast.DropStmt)
		old := append([]*ast.TableName(nil), n.Objects...)
		visited := 0
		v := &projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				visited++
			}
			for i, child := range old {
				if node == child {
					visited++
					return fresh.Objects[i], true
				}
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}
		if got, ok := n.Accept(v); !ok || got != n || visited != 3 || n.Objects[0] != fresh.Objects[0] || n.Objects[1] != fresh.Objects[1] {
			t.Fatal("drop Visitor lost concrete root or target writeback")
		}
		assertDrop(t, n, ast.OBJECT_CAST, true, ast.DROP_CASCADE, []string{`"text"`, "later"})
		for _, table := range old {
			if table.Name.Parts[0] != (lex.Ident{Name: `"int4"`}) || table.Span() != (loc.Span{}) {
				t.Fatal("drop Visitor changed a detached target")
			}
		}
		assertSpan(t, sql, n, strings.TrimPrefix(sql, "/*é*/ "))
	})
	t.Run("conversion Visitor writeback", func(t *testing.T) {
		stmt, sql := parse(t, "CREATE DEFAULT CONVERSION "+conversionName+" FOR 'UTF8' TO 'LATIN1' FROM "+conversionName)
		n := stmt.(*ast.CreateConversionStmt)
		fresh := mustParseOne(t, "CREATE CONVERSION fresh FOR 'A' TO 'B' FROM other").(*ast.CreateConversionStmt)
		old := []*ast.List{n.ConversionName, n.FuncName}
		want := []*ast.List{fresh.ConversionName, fresh.FuncName}
		visited := 0
		v := &projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				visited++
			}
			for i, child := range old {
				if node == child {
					visited++
					return want[i], true
				}
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}
		if got, ok := n.Accept(v); !ok || got != n || visited != 3 || n.ConversionName != want[0] || n.FuncName != want[1] || !n.Def || n.ForEncodingName != "UTF8" || n.ToEncodingName != "LATIN1" {
			t.Fatal("conversion Visitor lost concrete root, list writeback or flags")
		}
		for _, list := range old {
			assertNameList(t, sql, list, conversionName, []string{"CaT", `"Sçh"`, `"C""é"`}, []string{"cat", "Sçh", `C"é`})
		}
		assertSpan(t, sql, n, strings.TrimPrefix(sql, "/*é*/ "))
	})
	t.Run("diagnostic and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		read := func(body string) (ast.StmtNode, string) {
			sql := "/*é*/ " + body
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			assertSpan(t, sql, stmt, body)
			return stmt, sql
		}
		stmt, castSQL := read("CREATE CAST (" + writtenType + " AS integer) WITH FUNCTION " + signature + " AS ASSIGNMENT")
		cast := stmt.(*ast.CreateCastStmt)
		oldSource, oldTarget, oldFunc := cast.Sourcetype, cast.Targettype, cast.Func
		oldNames, oldArgs := oldFunc.Objname, oldFunc.Objargs
		oldArg := oldArgs.Items[0]
		stmt, transformSQL := read("CREATE OR REPLACE TRANSFORM FOR " + writtenType + ` LANGUAGE "Lé""g" (FROM SQL WITH FUNCTION same(integer))`)
		transform := stmt.(*ast.CreateTransformStmt)
		oldType, oldFrom := transform.TypeName, transform.Fromsql
		stmt, conversionSQL := read("CREATE DEFAULT CONVERSION " + conversionName + " FOR 'UTF8' TO 'LATIN1' FROM " + conversionName)
		conversion := stmt.(*ast.CreateConversionStmt)
		oldConversion, oldConversionFunc := conversion.ConversionName, conversion.FuncName
		oldConversionPart, oldConversionFuncPart := oldConversion.Items[0], oldConversionFunc.Items[0]
		stmt, dropSQL := read("DROP CAST IF EXISTS (" + writtenType + " AS integer) CASCADE")
		drop := stmt.(*ast.DropStmt)
		oldTargets := append([]*ast.TableName(nil), drop.Objects...)
		for _, bad := range []string{
			"CREATE CAST (integer AS text) WITH FUNCTION ;",
			"CREATE CAST (integer AS text) WITHOUT ;",
			"CREATE CAST (integer AS text) WITH INOUT AS ;",
			"DROP CAST (integer AS ;",
			"CREATE TRANSFORM FOR integer LANGUAGE x (FROM SQL WITH FUNCTION ;",
			"DROP TRANSFORM FOR integer LANGUAGE ;",
			"CREATE CONVERSION c FOR 'UTF8' TO 'LATIN1' FROM ;",
		} {
			invalid := "/*é*/\n" + bad
			got, err := p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if got != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("%q diagnostic span = %q/%v; %#v", invalid, raw, sliceErr, diagnostics)
			}
			got, freshSQL := read("CREATE CAST (integer AS integer) WITHOUT FUNCTION")
			fresh := got.(*ast.CreateCastStmt)
			if fresh == cast || fresh.Sourcetype == oldSource || fresh.Sourcetype == fresh.Targettype || fresh.Func != nil || fresh.Inout || fresh.Context != ast.COERCION_EXPLICIT {
				t.Fatalf("reused cast = %#v", fresh)
			}
			assertType(t, freshSQL, fresh.Sourcetype, "integer")
			assertType(t, freshSQL, fresh.Targettype, "integer")
		}
		stmt, _ = read("CREATE TRANSFORM FOR integer LANGUAGE later (TO SQL WITH FUNCTION bare)")
		if fresh := stmt.(*ast.CreateTransformStmt); fresh == transform || fresh.TypeName == oldType || fresh.Replace || fresh.Lang != "later" || fresh.Fromsql != nil || fresh.Tosql == nil || fresh.Tosql == oldFrom {
			t.Fatalf("reused transform = %#v", fresh)
		}
		stmt, _ = read("CREATE CONVERSION fresh FOR 'A' TO 'B' FROM other")
		if fresh := stmt.(*ast.CreateConversionStmt); fresh == conversion || fresh.Def || fresh.ForEncodingName != "A" || fresh.ToEncodingName != "B" || fresh.ConversionName == oldConversion || fresh.FuncName == oldConversionFunc || fresh.ConversionName.Items[0] == oldConversionPart || fresh.FuncName.Items[0] == oldConversionFuncPart {
			t.Fatalf("reused conversion = %#v", fresh)
		}
		stmt, _ = read("DROP TRANSFORM FOR text LANGUAGE later")
		freshDrop := stmt.(*ast.DropStmt)
		assertDrop(t, freshDrop, ast.OBJECT_TRANSFORM, false, ast.DROP_RESTRICT, []string{`"text"`, "later"})
		if freshDrop == drop || freshDrop.Objects[0] == oldTargets[0] || freshDrop.Objects[1] == oldTargets[1] || cast.Sourcetype != oldSource || cast.Targettype != oldTarget || cast.Func != oldFunc || cast.Context != ast.COERCION_ASSIGNMENT || cast.Inout || oldFunc.Objname != oldNames || oldFunc.Objargs != oldArgs || oldArgs.Items[0] != oldArg {
			t.Fatal("parser reuse changed or shared retained cast/drop pointers")
		}
		assertType(t, castSQL, oldSource, writtenType)
		assertType(t, castSQL, oldTarget, "integer")
		assertFunction(t, castSQL, oldFunc, rich)
		if transform.TypeName != oldType || transform.Fromsql != oldFrom || transform.Tosql != nil || !transform.Replace || transform.Lang != `Lé"g` || conversion.ConversionName != oldConversion || conversion.FuncName != oldConversionFunc || oldConversion.Items[0] != oldConversionPart || oldConversionFunc.Items[0] != oldConversionFuncPart || !conversion.Def || conversion.ForEncodingName != "UTF8" || conversion.ToEncodingName != "LATIN1" || drop.Objects[0] != oldTargets[0] || drop.Objects[1] != oldTargets[1] {
			t.Fatal("parser reuse changed retained transform/conversion/drop fields")
		}
		assertType(t, transformSQL, oldType, writtenType)
		assertFunction(t, transformSQL, oldFrom, typed)
		for _, list := range []*ast.List{oldConversion, oldConversionFunc} {
			assertNameList(t, conversionSQL, list, conversionName, []string{"CaT", `"Sçh"`, `"C""é"`}, []string{"cat", "Sçh", `C"é`})
		}
		assertDrop(t, drop, ast.OBJECT_CAST, true, ast.DROP_CASCADE, []string{writtenType, `"int4"`})
		for i, node := range []ast.Node{cast, transform, conversion, drop} {
			sql := []string{castSQL, transformSQL, conversionSQL, dropSQL}[i]
			assertSpan(t, sql, node, strings.TrimPrefix(sql, "/*é*/ "))
		}
	})
}

func TestTransactionConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, raw string) {
		t.Helper()
		start := strings.Index(sql, raw)
		want := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
		if start < 0 || node.Span() != want {
			t.Fatalf("%T span = %v, want %q at %v", node, node.Span(), raw, want)
		}
	}
	assertLeaf := func(t *testing.T, node ast.StmtNode, replacement ast.Node) {
		t.Helper()
		entered, left := 0, 0
		v := &projectionVisitor{
			enter: func(n ast.Node) (ast.Node, bool) {
				if n != node {
					t.Fatalf("unexpected %T child of %T", n, node)
				}
				entered++
				return n, false
			},
			leave: func(n ast.Node) (ast.Node, bool) { left++; return n, true },
		}
		if got, ok := node.Accept(v); !ok || got != node || entered != 1 || left != 1 {
			t.Fatal("leaf Visitor lost the concrete root or visited a synthetic child")
		}
		rewrite := pgRewriteVisitor{rewrite: func(n ast.Node) ast.Node {
			if n != node {
				t.Fatalf("unexpected replacement traversal of %T", n)
			}
			return replacement
		}}
		if got, ok := node.Accept(rewrite); !ok || got != replacement || replacement.Span() != node.Span() {
			t.Fatal("leaf Visitor lost concrete-root replacement or its span")
		}
	}
	type mode struct {
		raw, name string
		value     any
	}
	serial := mode{"ISOLATION LEVEL SERIALIZABLE", "transaction_isolation", "serializable"}
	committed := mode{"ISOLATION LEVEL READ COMMITTED", "transaction_isolation", "read committed"}
	repeatable := mode{"ISOLATION LEVEL REPEATABLE READ", "transaction_isolation", "repeatable read"}
	readOnly := mode{"READ ONLY", "transaction_read_only", int64(1)}
	readWrite := mode{"READ WRITE", "transaction_read_only", int64(0)}
	deferrable := mode{"DEFERRABLE", "transaction_deferrable", int64(1)}
	notDeferrable := mode{"NOT DEFERRABLE", "transaction_deferrable", int64(0)}
	assertModes := func(t *testing.T, sql string, list *ast.List, want []mode) {
		t.Helper()
		if list == nil || list.Items == nil || len(list.Items) != len(want) {
			t.Fatalf("transaction mode list = %#v, want %d items", list, len(want))
		}
		// The first successful stamp survives later append reductions.
		assertSpan(t, sql, list, want[0].raw)
		cursor := 0
		for i, expected := range want {
			d, ok := list.Items[i].(*ast.DefElem)
			if !ok || d == nil || d.Defname != expected.name || d.Defnamespace != "" || d.Defaction != int(ast.DEFELEM_UNSPEC) || d.Location != -1 {
				t.Fatalf("mode %d = %#v, want %#v", i, list.Items[i], expected)
			}
			offset := strings.Index(sql[cursor:], expected.raw)
			start := cursor + offset
			wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(expected.raw))}
			if offset < 0 || d.Span() != wantSpan {
				t.Fatalf("mode %d span = %v, want %v", i, d.Span(), wantSpan)
			}
			cursor = start + len(expected.raw)
			value, ok := d.Arg.(*ast.LiteralExpr)
			kind := pkast.LiteralInteger
			if _, isString := expected.value.(string); isString {
				kind = pkast.LiteralString
			}
			if !ok || value == nil || value.Kind != kind || value.GetValue() != expected.value || value.Raw != "" || value.Span() != loc.InvalidSpan() {
				t.Fatalf("mode %d synthetic value = %#v, want %#v", i, d.Arg, expected.value)
			}
			for _, earlier := range list.Items[:i] {
				if earlier == d || earlier.(*ast.DefElem).Arg == d.Arg {
					t.Fatal("mode occurrences share a DefElem or value pointer")
				}
			}
		}
	}
	on, off := true, false
	const duplicates = "ISOLATION LEVEL READ COMMITTED, ISOLATION LEVEL SERIALIZABLE READ ONLY, READ WRITE DEFERRABLE, NOT DEFERRABLE"
	for _, tc := range []struct {
		name, body, isolation, restored string
		readOnly, deferrable            *bool
	}{
		{"begin empty", "BEGIN", "", "BEGIN", nil, nil},
		{"begin work empty", "BEGIN WORK", "", "BEGIN", nil, nil},
		{"start empty", "START TRANSACTION", "", "START TRANSACTION", nil, nil},
		{"begin all true", "BEGIN ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE", "SERIALIZABLE", "BEGIN ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE", &on, &on},
		{"start uncommitted", "START TRANSACTION ISOLATION LEVEL READ UNCOMMITTED", "READ UNCOMMITTED", "START TRANSACTION ISOLATION LEVEL READ UNCOMMITTED", nil, nil},
		{"begin all false", "BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED, READ WRITE, NOT DEFERRABLE", "READ COMMITTED", "BEGIN ISOLATION LEVEL READ COMMITTED READ WRITE NOT DEFERRABLE", &off, &off},
		{"start repeatable", "START TRANSACTION ISOLATION LEVEL REPEATABLE READ", "REPEATABLE READ", "START TRANSACTION ISOLATION LEVEL REPEATABLE READ", nil, nil},
		{"begin read only", "BEGIN READ ONLY", "", "BEGIN READ ONLY", &on, nil},
		{"start not deferrable", "START TRANSACTION NOT DEFERRABLE", "", "START TRANSACTION NOT DEFERRABLE", nil, &off},
		{"begin duplicate overwrite", "BEGIN " + duplicates, "SERIALIZABLE", "BEGIN ISOLATION LEVEL SERIALIZABLE READ WRITE NOT DEFERRABLE", &off, &off},
		{"start duplicate overwrite", "START TRANSACTION " + duplicates, "SERIALIZABLE", "START TRANSACTION ISOLATION LEVEL SERIALIZABLE READ WRITE NOT DEFERRABLE", &off, &off},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.BeginStmt)
			if n.IsolationLevel != tc.isolation || !reflect.DeepEqual(n.ReadOnly, tc.readOnly) || !reflect.DeepEqual(n.Deferrable, tc.deferrable) {
				t.Fatalf("BEGIN modes = %#v", n)
			}
			if n.ReadOnly != nil && n.Deferrable != nil && n.ReadOnly == n.Deferrable {
				t.Fatal("BEGIN flags share a pointer")
			}
			assertSpan(t, sql, n, tc.body)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("BEGIN Restore = %q, want %q", got, tc.restored)
			}
			reparsed := mustParseOne(t, tc.restored).(*ast.BeginStmt)
			if reparsed == n || !reflect.DeepEqual(reparsed.ReadOnly, n.ReadOnly) || !reflect.DeepEqual(reparsed.Deferrable, n.Deferrable) || reparsed.IsolationLevel != n.IsolationLevel || n.ReadOnly != nil && reparsed.ReadOnly == n.ReadOnly || n.Deferrable != nil && reparsed.Deferrable == n.Deferrable {
				t.Fatal("BEGIN reparse changed values or shared flag storage")
			}
			replacement := *n
			replacement.IsolationLevel = "READ COMMITTED"
			assertLeaf(t, n, &replacement)
			if n.IsolationLevel != tc.isolation {
				t.Fatal("BEGIN root replacement changed the original")
			}
		})
	}
	for _, command := range []struct {
		name, sql string
		kind      ast.TransactionStmtKind
	}{
		{"prepare", "PREPARE TRANSACTION ", ast.TRANS_STMT_PREPARE},
		{"commit prepared", "COMMIT PREPARED ", ast.TRANS_STMT_COMMIT_PREPARED},
		{"rollback prepared", "ROLLBACK PREPARED ", ast.TRANS_STMT_ROLLBACK_PREPARED},
	} {
		for _, literal := range []struct{ name, raw, value string }{
			{"escaped gid", `'G''é'`, "G'é"},
			{"dollar gid", `$gid$G'é$gid$`, "G'é"},
			{"empty gid", `''`, ""},
		} {
			t.Run(command.name+" "+literal.name, func(t *testing.T) {
				body := command.sql + literal.raw
				sql := "/*é*/ " + body
				n := mustParseOne(t, sql).(*ast.TransactionStmt)
				if n.Kind != command.kind || n.Gid != literal.value || n.Options != nil || n.Savepoint != "" || n.Chain || n.Location != 0 {
					t.Fatalf("prepared transaction = %#v", n)
				}
				assertSpan(t, sql, n, body)
				want := command.sql + "'" + strings.ReplaceAll(literal.value, "'", "''") + "'"
				if got := restoreString(t, n); got != want {
					t.Fatalf("prepared transaction Restore = %q, want %q", got, want)
				}
				replacement := *n
				replacement.Gid = "later"
				assertLeaf(t, n, &replacement)
				if n.Gid != literal.value || n.Options != nil {
					t.Fatal("prepared root replacement changed the original")
				}
			})
		}
	}
	for _, tc := range []struct{ name, body, kind, value, restored string }{
		{"rollback explicit savepoint", `ROLLBACK WORK TO SAVEPOINT "Sá""ve"`, "rollback", `Sá"ve`, `ROLLBACK TO SAVEPOINT "Sá""ve"`},
		{"rollback short savepoint", `ROLLBACK TRANSACTION TO MiXeD`, "rollback", "mixed", `ROLLBACK TO SAVEPOINT "mixed"`},
		{"savepoint keyword as rollback name", `ROLLBACK TO SAVEPOINT`, "rollback", "savepoint", `ROLLBACK TO SAVEPOINT "savepoint"`},
		{"quoted savepoint", `SAVEPOINT "Sá""ve"`, "savepoint", `Sá"ve`, `SAVEPOINT "Sá""ve"`},
		{"folded savepoint", `SAVEPOINT MiXeD`, "savepoint", "mixed", `SAVEPOINT "mixed"`},
		{"release explicit savepoint", `RELEASE SAVEPOINT "Sá""ve"`, "release", `Sá"ve`, `RELEASE SAVEPOINT "Sá""ve"`},
		{"release short savepoint", `RELEASE MiXeD`, "release", "mixed", `RELEASE SAVEPOINT "mixed"`},
		{"savepoint keyword as release name", `RELEASE SAVEPOINT`, "release", "savepoint", `RELEASE SAVEPOINT "savepoint"`},
		{"rollback chain", `ROLLBACK WORK AND CHAIN`, "rollback", "", `ROLLBACK AND CHAIN`},
		{"abort no chain discarded", `ABORT TRANSACTION AND NO CHAIN`, "rollback", "", `ROLLBACK`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql)
			var kind, value string
			var replacement ast.Node
			switch n := n.(type) {
			case *ast.RollbackStmt:
				kind, value = "rollback", n.SavepointName
				copy := *n
				copy.SavepointName = "later"
				replacement = &copy
			case *ast.SavepointStmt:
				kind, value = "savepoint", n.Name
				copy := *n
				copy.Name = "later"
				replacement = &copy
			case *ast.ReleaseSavepointStmt:
				kind, value = "release", n.Name
				copy := *n
				copy.Name = "later"
				replacement = &copy
			default:
				t.Fatalf("savepoint statement = %T", n)
			}
			if kind != tc.kind || value != tc.value {
				t.Fatalf("savepoint kind/name = %q/%q, want %q/%q", kind, value, tc.kind, tc.value)
			}
			assertSpan(t, sql, n, tc.body)
			assertLeaf(t, n, replacement)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("savepoint Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body, parameter, restored string
		local                           bool
		modes                           []mode
	}{
		{"transaction modes", `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ ONLY DEFERRABLE`, "TRANSACTION", `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE, READ ONLY, DEFERRABLE`, false, []mode{serial, readOnly, deferrable}},
		{"session characteristics", `SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ READ WRITE NOT DEFERRABLE`, "SESSION CHARACTERISTICS", `SET SESSION CHARACTERISTICS AS TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ WRITE, NOT DEFERRABLE`, false, []mode{repeatable, readWrite, notDeferrable}},
		{"local transaction", `SET LOCAL TRANSACTION READ ONLY`, "TRANSACTION", `SET LOCAL TRANSACTION READ ONLY`, true, []mode{readOnly}},
		{"explicit session transaction", `SET SESSION TRANSACTION READ WRITE`, "TRANSACTION", `SET TRANSACTION READ WRITE`, false, []mode{readWrite}},
		{"set duplicate modes retained", `SET TRANSACTION ` + duplicates, "TRANSACTION", `SET TRANSACTION ISOLATION LEVEL READ COMMITTED, ISOLATION LEVEL SERIALIZABLE, READ ONLY, READ WRITE, DEFERRABLE, NOT DEFERRABLE`, false, []mode{committed, serial, readOnly, readWrite, deferrable, notDeferrable}},
		{"local session characteristics", `SET LOCAL SESSION CHARACTERISTICS AS TRANSACTION DEFERRABLE`, "SESSION CHARACTERISTICS", `SET LOCAL SESSION CHARACTERISTICS AS TRANSACTION DEFERRABLE`, true, []mode{deferrable}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.VariableSetStmt)
			if n.Kind != ast.VAR_SET_MULTI || n.Name != tc.parameter || n.IsLocal != tc.local {
				t.Fatalf("transaction SET = %#v", n)
			}
			// appendStatement resets the root span to the complete statement.
			assertSpan(t, sql, n, tc.body)
			assertModes(t, sql, n.Args, tc.modes)
			list := n.Args
			items := append([]ast.Node(nil), list.Items...)
			visited := 0
			v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node { visited++; return node }}
			if got, ok := n.Accept(v); !ok || got != n || n.Args != list || visited != 2+2*len(tc.modes) {
				t.Fatal("SET identity Visitor lost concrete nodes or list ownership")
			}
			for i, item := range items {
				if list.Items[i] != item {
					t.Fatal("SET identity Visitor replaced an option")
				}
			}
			assertModes(t, sql, n.Args, tc.modes)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("SET Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body, value, restored string
		local                       bool
	}{
		{"snapshot escaped", `SET TRANSACTION SNAPSHOT 'snap''é'`, "snap'é", `SET TRANSACTION SNAPSHOT 'snap''é'`, false},
		{"snapshot dollar local", `SET LOCAL TRANSACTION SNAPSHOT $s$snap'é$s$`, "snap'é", `SET LOCAL TRANSACTION SNAPSHOT 'snap''é'`, true},
		{"snapshot empty session", `SET SESSION TRANSACTION SNAPSHOT ''`, "", `SET TRANSACTION SNAPSHOT ''`, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.VariableSetStmt)
			if n.Kind != ast.VAR_SET_MULTI || n.Name != "TRANSACTION SNAPSHOT" || n.IsLocal != tc.local || n.Args == nil || n.Args.Items == nil || len(n.Args.Items) != 1 || n.Args.Span() != loc.InvalidSpan() {
				t.Fatalf("snapshot SET = %#v", n)
			}
			value, ok := n.Args.Items[0].(*ast.LiteralExpr)
			if !ok || value.Kind != pkast.LiteralString || value.GetValue() != tc.value || value.Raw != "" || value.Span() != loc.InvalidSpan() {
				t.Fatalf("snapshot synthetic value = %#v", n.Args.Items[0])
			}
			assertSpan(t, sql, n, tc.body)
			if got := restoreString(t, n); got != tc.restored {
				t.Fatalf("snapshot Restore = %q, want %q", got, tc.restored)
			}
		})
	}
	t.Run("mode list Visitor writeback", func(t *testing.T) {
		const body = `SET LOCAL TRANSACTION ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE`
		const freshSQL = `SET TRANSACTION ISOLATION LEVEL READ COMMITTED READ WRITE NOT DEFERRABLE`
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql).(*ast.VariableSetStmt)
		old := n.Args
		fresh := mustParseOne(t, freshSQL).(*ast.VariableSetStmt)
		visited := 0
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				visited++
				if node == old {
					return fresh.Args, true
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if got, ok := n.Accept(v); !ok || got != n || visited != 2 || n.Args != fresh.Args || n.Args == old || n.Kind != ast.VAR_SET_MULTI || n.Name != "TRANSACTION" || !n.IsLocal {
			t.Fatal("SET Visitor lost concrete root, flags or list replacement")
		}
		assertModes(t, sql, old, []mode{serial, readOnly, deferrable})
		assertModes(t, freshSQL, n.Args, []mode{committed, readWrite, notDeferrable})
		for i, item := range old.Items {
			if item == n.Args.Items[i] || item.(*ast.DefElem).Arg == n.Args.Items[i].(*ast.DefElem).Arg {
				t.Fatal("separate SET statements share an option or value")
			}
		}
		assertSpan(t, sql, n, body)
		if got := restoreString(t, n); got != `SET LOCAL TRANSACTION ISOLATION LEVEL READ COMMITTED, READ WRITE, NOT DEFERRABLE` {
			t.Fatalf("replaced list Restore = %q", got)
		}
	})
	t.Run("mode DefElem and literal Visitor writeback", func(t *testing.T) {
		const body = `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE`
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql).(*ast.VariableSetStmt)
		list := n.Args
		old := []*ast.DefElem{list.Items[0].(*ast.DefElem), list.Items[1].(*ast.DefElem), list.Items[2].(*ast.DefElem)}
		args := []ast.Node{old[0].Arg, old[1].Arg, old[2].Arg}
		replacement := *old[0]
		replacement.Arg = ast.NewValueExpr("read committed")
		v := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node == old[0] {
					return &replacement, true
				}
				if _, ok := node.(ast.ValueExpr); ok {
					return ast.NewValueExpr(int64(0)), false
				}
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if got, ok := n.Accept(v); !ok || got != n || n.Args != list || list.Items[0] != &replacement || old[0].Arg != args[0] || args[0].(ast.ValueExpr).GetValue() != "serializable" {
			t.Fatal("SET Visitor lost DefElem replacement or changed the detached option")
		}
		for i := 1; i < len(old); i++ {
			if list.Items[i] != old[i] || old[i].Arg == args[i] || args[i].(ast.ValueExpr).GetValue() != int64(1) {
				t.Fatal("SET Visitor lost literal writeback or mutated a detached literal")
			}
		}
		assertModes(t, sql, list, []mode{{serial.raw, serial.name, "read committed"}, {readOnly.raw, readOnly.name, int64(0)}, {deferrable.raw, deferrable.name, int64(0)}})
		assertSpan(t, sql, n, body)
		if got := restoreString(t, n); got != `SET TRANSACTION ISOLATION LEVEL READ COMMITTED, READ WRITE, NOT DEFERRABLE` {
			t.Fatalf("replaced mode Restore = %q", got)
		}
	})
	t.Run("snapshot literal and root Visitor writeback", func(t *testing.T) {
		const body = `SET LOCAL TRANSACTION SNAPSHOT 'old''é'`
		sql := "/*é*/ " + body
		n := mustParseOne(t, sql).(*ast.VariableSetStmt)
		list, old := n.Args, n.Args.Items[0]
		replacement := ast.NewValueExpr("new'é")
		v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
			if node == old {
				return replacement
			}
			return node
		}}
		if got, ok := n.Accept(v); !ok || got != n || n.Args != list || list.Items[0] != replacement || old.(ast.ValueExpr).GetValue() != "old'é" || !n.IsLocal || n.Name != "TRANSACTION SNAPSHOT" || n.Kind != ast.VAR_SET_MULTI || list.Span() != loc.InvalidSpan() || replacement.Span() != loc.InvalidSpan() {
			t.Fatal("snapshot Visitor lost literal writeback, flags or synthetic spans")
		}
		assertSpan(t, sql, n, body)
		if got := restoreString(t, n); got != `SET LOCAL TRANSACTION SNAPSHOT 'new''é'` {
			t.Fatalf("replaced snapshot Restore = %q", got)
		}
		copy := *n
		copy.IsLocal = false
		rootVisitor := &projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				if node != n {
					t.Fatalf("unexpected root replacement child %T", node)
				}
				return &copy, true
			},
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		}
		if got, ok := n.Accept(rootVisitor); !ok || got != &copy || !n.IsLocal || copy.Span() != n.Span() {
			t.Fatal("snapshot Visitor lost concrete-root replacement")
		}
	})
	t.Run("diagnostic and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		parse := func(sql string) ast.StmtNode {
			t.Helper()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			return n
		}
		const beginSQL = `BEGIN ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE`
		const preparedSQL = `PREPARE TRANSACTION 'keep''é'`
		const setSQL = `SET LOCAL TRANSACTION ISOLATION LEVEL SERIALIZABLE READ ONLY DEFERRABLE`
		const snapshotSQL = `SET TRANSACTION SNAPSHOT 'snap''é'`
		begin := parse(beginSQL).(*ast.BeginStmt)
		prepared := parse(preparedSQL).(*ast.TransactionStmt)
		set := parse(setSQL).(*ast.VariableSetStmt)
		snapshot := parse(snapshotSQL).(*ast.VariableSetStmt)
		readPtr, deferPtr := begin.ReadOnly, begin.Deferrable
		list, snapshotList := set.Args, snapshot.Args
		items := append([]ast.Node(nil), list.Items...)
		args := []ast.Node{items[0].(*ast.DefElem).Arg, items[1].(*ast.DefElem).Arg, items[2].(*ast.DefElem).Arg}
		snapshotArg := snapshotList.Items[0]
		texts := []string{begin.Text(), prepared.Text(), set.Text(), snapshot.Text()}
		for _, bad := range []string{
			`START TRANSACTION ISOLATION LEVEL ;`,
			`BEGIN READ ;`,
			`PREPARE TRANSACTION ;`,
			`COMMIT PREPARED ;`,
			`ROLLBACK PREPARED ;`,
			`ROLLBACK TO ;`,
			`SAVEPOINT ;`,
			`RELEASE ;`,
			`SET TRANSACTION ISOLATION LEVEL ;`,
			`SET SESSION CHARACTERISTICS AS TRANSACTION READ ;`,
			`SET TRANSACTION SNAPSHOT ;`,
		} {
			invalid := "/*é*/\n" + bad
			n, err := p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if n != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, n, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("%q diagnostic span = %q/%v; %#v", invalid, raw, sliceErr, diagnostics)
			}
			fresh := parse(`BEGIN`).(*ast.BeginStmt)
			if fresh == begin || fresh.IsolationLevel != "" || fresh.ReadOnly != nil || fresh.Deferrable != nil {
				t.Fatalf("reused empty BEGIN = %#v", fresh)
			}
		}
		fresh := parse(`SET TRANSACTION READ WRITE`).(*ast.VariableSetStmt)
		if fresh == set || fresh.Args == list || fresh.Args.Items[0] == items[0] || fresh.Args.Items[0].(*ast.DefElem).Arg == args[0] || fresh.IsLocal || fresh.Name != "TRANSACTION" || fresh.Kind != ast.VAR_SET_MULTI {
			t.Fatal("reused SET shared children or retained LOCAL")
		}
		assertModes(t, `SET TRANSACTION READ WRITE`, fresh.Args, []mode{readWrite})
		freshSnapshot := parse(`SET TRANSACTION SNAPSHOT ''`).(*ast.VariableSetStmt)
		if freshSnapshot == snapshot || freshSnapshot.Args == snapshotList || freshSnapshot.Args.Items[0] == snapshotArg || freshSnapshot.Args.Items[0].(ast.ValueExpr).GetValue() != "" {
			t.Fatal("reused snapshot shared storage or retained a value")
		}
		if begin.IsolationLevel != "SERIALIZABLE" || begin.ReadOnly != readPtr || begin.Deferrable != deferPtr || !*readPtr || !*deferPtr || prepared.Kind != ast.TRANS_STMT_PREPARE || prepared.Gid != "keep'é" || prepared.Options != nil || prepared.Savepoint != "" || prepared.Chain || prepared.Location != 0 || set.Args != list || !set.IsLocal || set.Name != "TRANSACTION" || set.Kind != ast.VAR_SET_MULTI || snapshot.Args != snapshotList || snapshotList.Items[0] != snapshotArg || snapshotArg.(ast.ValueExpr).GetValue() != "snap'é" {
			t.Fatal("parser reuse changed retained transaction fields or pointers")
		}
		for i, item := range items {
			if list.Items[i] != item || item.(*ast.DefElem).Arg != args[i] {
				t.Fatal("parser reuse changed retained option/value pointers")
			}
		}
		assertModes(t, setSQL, list, []mode{serial, readOnly, deferrable})
		if snapshotList.Span() != loc.InvalidSpan() || snapshotArg.Span() != loc.InvalidSpan() {
			t.Fatal("parser reuse changed synthetic snapshot spans")
		}
		for i, n := range []ast.StmtNode{begin, prepared, set, snapshot} {
			assertSpan(t, []string{beginSQL, preparedSQL, setSQL, snapshotSQL}[i], n, []string{beginSQL, preparedSQL, setSQL, snapshotSQL}[i])
			if n.Text() != texts[i] {
				t.Fatal("parser reuse changed retained source text")
			}
		}
	})
}

func TestExplainConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	const query = `SELECT 'O''é' AS "Aé"`
	if ast.ExplainFormatROW != "row" || ast.ExplainFormatDOT != "dot" || ast.SelectLockNone != 0 || ast.SelectLockWaitDefault != 0 {
		t.Fatal("explain format strings or query lock defaults changed")
	}
	for _, tc := range []struct {
		name, prefix, format, restored string
		options                        []string
		analyze, directRestore         bool
	}{
		{
			name: "plain", prefix: "EXPLAIN", restored: "EXPLAIN",
		},
		{
			name: "legacy analyze", prefix: "EXPLAIN ANALYZE", analyze: true,
			options: []string{"analyze"}, restored: "EXPLAIN (ANALYZE)",
		},
		{
			name: "legacy verbose", prefix: "EXPLAIN VERBOSE",
			options: []string{"verbose"}, restored: "EXPLAIN (VERBOSE)",
		},
		{
			name: "legacy analyze verbose", prefix: "EXPLAIN ANALYZE VERBOSE", analyze: true,
			options: []string{"analyze", "verbose"}, restored: "EXPLAIN (ANALYZE, VERBOSE)",
		},
		{
			name: "parenthesized flags", prefix: "EXPLAIN (ANALYZE, VERBOSE)", format: "text",
			options: []string{"analyze", "verbose"}, restored: "EXPLAIN (ANALYZE, VERBOSE)",
		},
		{
			name: "explicit flag values and integers", prefix: "EXPLAIN (ANALYZE false, VERBOSE on, timing true, costs -2, buffers +3)", format: "text",
			options:  []string{"analyze false", "verbose on", "timing true", "costs -2", "buffers 3"},
			restored: "EXPLAIN (ANALYZE FALSE, VERBOSE ON, TIMING TRUE, COSTS -2, BUFFERS 3)",
		},
		{
			name: "last format wins", prefix: "EXPLAIN (Format yaml, FORMAT JSON, format XML)", format: "xml",
			options: []string{"format yaml", "format json", "format xml"}, restored: "EXPLAIN (FORMAT YAML, FORMAT JSON, FORMAT XML)",
		},
		{
			name: "row and dot format strings", prefix: "EXPLAIN (FORMAT row, FORMAT dot)", format: ast.ExplainFormatDOT,
			options: []string{"format " + ast.ExplainFormatROW, "format " + ast.ExplainFormatDOT}, restored: "EXPLAIN (FORMAT ROW, FORMAT DOT)",
		},
		{
			name: "default format string", prefix: "EXPLAIN (FORMAT DEFAULT)", format: "default",
			options: []string{"format default"}, restored: "EXPLAIN (FORMAT DEFAULT)",
		},
		{
			name: "unknown format string", prefix: "EXPLAIN (FORMAT not_a_format)", format: "not_a_format",
			options: []string{"format not_a_format"}, restored: "EXPLAIN (FORMAT NOT_A_FORMAT)",
		},
		{
			name: "quoted key and format case", prefix: `EXPLAIN ("FORMAT" 'JsOn', "MiXeD" 'Word')`, format: "JsOn",
			options: []string{"FORMAT JsOn", "MiXeD Word"}, restored: "EXPLAIN (FORMAT JSON, MIXED WORD)",
		},
		{
			name: "non-string options lose values", prefix: "EXPLAIN (x 1.25, y *, z ('a', 'é'), FORMAT 2.5)", format: "text",
			options: []string{"x", "y", "z", "format"}, restored: "EXPLAIN (X, Y, Z, FORMAT)",
		},
		{
			name: "integer format string", prefix: "EXPLAIN (FORMAT -2)", format: "-2",
			options: []string{"format -2"}, restored: "EXPLAIN (FORMAT -2)",
		},
		{
			name: "bare format default", prefix: "EXPLAIN (FORMAT)", format: "text",
			options: []string{"format"}, restored: "EXPLAIN (FORMAT)",
		},
		{
			name: "decoded empty option strings", prefix: `EXPLAIN (x 'O''é', y $q$é$q$, z '')`, format: "text", directRestore: true,
			options: []string{"x O'é", "y é", "z "}, restored: "EXPLAIN (X O'É, Y É, Z )",
		},
		{
			name: "multiword format remains text", prefix: "EXPLAIN (FORMAT 'json yaml')", format: "text", directRestore: true,
			options: []string{"format json yaml"}, restored: "EXPLAIN (FORMAT JSON YAML)",
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.prefix + " " + query
			sql := "/*é*/\n" + body
			n := mustParseOne(t, sql).(*ast.ExplainStmt)
			if n.Analyze != tc.analyze || n.Format != tc.format || !reflect.DeepEqual(n.Options, tc.options) || (n.Options == nil) != (tc.options == nil) {
				t.Fatalf("explain fields = %#v, want Analyze=%v Format=%q Options=%#v", n, tc.analyze, tc.format, tc.options)
			}
			q, ok := n.Stmt.(*ast.SelectStmt)
			if !ok || q.Fields == nil || len(q.Fields.Items) != 1 || q.SelectStmtOpts == nil || !reflect.DeepEqual(q.SelectStmtOpts, &ast.SelectStmtOpts{}) || q.Distinct || q.With != nil || q.From != nil || q.Where != nil || q.GroupBy != nil || q.Having != nil || q.OrderBy != nil || q.Limit != nil || q.IntoTable != nil || q.LockTp != ast.SelectLockNone || q.LockWaitPolicy != ast.SelectLockWaitDefault || q.Locking != nil || q.LockedTables != nil {
				t.Fatalf("native SELECT child = %#v", n.Stmt)
			}
			item := q.Fields.Items[0]
			value, ok := item.Expr.(*ast.LiteralExpr)
			if !ok || value.Kind != pkast.LiteralString || value.Value != "O'é" || value.GetValue() != "O'é" || value.Raw != "'O''é' " || item.Alias.Name != "Aé" || item.Alias.Raw != `"Aé"` || item.Alias.Quote != lex.QuoteDouble {
				t.Fatalf("SELECT item = %#v, literal = %#v", item, item.Expr)
			}
			assertSpan(t, sql, n, body)
			assertSpan(t, sql, q, query)
			assertSpan(t, sql, q.Fields, `'O''é' AS "Aé"`)
			assertSpan(t, sql, item, `'O''é' AS "Aé"`)
			assertSpan(t, sql, value, "'O''é' ")
			if raw, err := item.Alias.Span.Slice(sql); err != nil || raw != `"Aé"` {
				t.Fatalf("alias source = %q/%v", raw, err)
			}
			want := tc.restored + " " + query
			if tc.directRestore {
				// Option strings are emitted as keywords without reconstructing quoting.
				var out strings.Builder
				if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != want {
					t.Fatalf("direct Restore = %q/%v, want %q", out.String(), err, want)
				}
			} else if got := restoreString(t, n); got != want {
				t.Fatalf("Restore = %q, want %q", got, want)
			}
			if n.Stmt != q || q.Fields.Items[0] != item || item.Expr != value || n.Analyze != tc.analyze || n.Format != tc.format || !reflect.DeepEqual(n.Options, tc.options) {
				t.Fatal("Restore changed the retained explain payload or child pointers")
			}
		})
	}
	t.Run("non-query explainable child", func(t *testing.T) {
		const childSQL = "CREATE TABLE t (id INT)"
		const body = "EXPLAIN " + childSQL
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.ExplainStmt)
		child, ok := n.Stmt.(*ast.CreateTableStmt)
		if !ok || n.Analyze || n.Format != "" || n.Options != nil {
			t.Fatalf("EXPLAIN definition = %#v / %T", n, n.Stmt)
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, child, childSQL)
		if got, want := restoreString(t, n), `EXPLAIN CREATE TABLE "t" ("id" INTEGER)`; got != want || n.Stmt != child {
			t.Fatalf("definition Restore = %q, want %q", got, want)
		}
	})
	t.Run("Visitor child replacement and ownership", func(t *testing.T) {
		const body = "EXPLAIN ANALYZE VERBOSE " + query
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.ExplainStmt)
		old := n.Stmt.(*ast.SelectStmt)
		fields, item := old.Fields, old.Fields.Items[0]
		value := item.Expr.(*ast.LiteralExpr)
		options := n.Options
		fresh := mustParseOne(t, "SELECT 2").(*ast.SelectStmt)
		var seen, left []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			if node == old {
				return fresh, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			left = append(left, node)
			return node, true
		}})
		if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, old}) || !reflect.DeepEqual(left, []ast.Node{fresh, n}) || n.Stmt != fresh || !n.Analyze || n.Format != "" || !reflect.DeepEqual(n.Options, []string{"analyze", "verbose"}) || &n.Options[0] != &options[0] {
			t.Fatal("Visitor changed the concrete root, traversal, child writeback or explain fields")
		}
		if old.Fields != fields || old.Fields.Items[0] != item || item.Expr != value || value.Value != "O'é" || item.Alias.Name != "Aé" {
			t.Fatal("Visitor changed the detached SELECT child")
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, old, query)
		assertSpan(t, sql, value, "'O''é' ")
		if got := restoreString(t, n); got != "EXPLAIN (ANALYZE, VERBOSE) SELECT 2" {
			t.Fatalf("child-replaced Restore = %q", got)
		}
	})
	t.Run("Visitor root replacement and stop signals", func(t *testing.T) {
		n := mustParseOne(t, "EXPLAIN SELECT 1").(*ast.ExplainStmt)
		old := n.Stmt
		fresh := mustParseOne(t, "EXPLAIN (FORMAT JSON) SELECT 2").(*ast.ExplainStmt)
		child := fresh.Stmt
		var seen, left []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			if node == n {
				return fresh, false
			}
			return node, true
		}, leave: func(node ast.Node) (ast.Node, bool) {
			left = append(left, node)
			return node, true
		}})
		if !ok || got != fresh || !reflect.DeepEqual(seen, []ast.Node{n, child}) || !reflect.DeepEqual(left, []ast.Node{child, fresh}) || n.Stmt != old || n.Options != nil || n.Format != "" || fresh.Stmt != child || fresh.Analyze || fresh.Format != "json" || !reflect.DeepEqual(fresh.Options, []string{"format json"}) {
			t.Fatal("Visitor root replacement lost concrete identity or mutated the original")
		}
		seen, left = nil, nil
		got, ok = n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			return node, true
		}, leave: func(node ast.Node) (ast.Node, bool) {
			left = append(left, node)
			return node, true
		}})
		if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n}) || !reflect.DeepEqual(left, []ast.Node{n}) || n.Stmt != old {
			t.Fatal("Visitor ignored root skipChildren")
		}
		seen, left = nil, nil
		got, ok = n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			return node, node == old
		}, leave: func(node ast.Node) (ast.Node, bool) {
			left = append(left, node)
			return node, false
		}})
		if ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, old}) || !reflect.DeepEqual(left, []ast.Node{old}) || n.Stmt != old {
			t.Fatal("Visitor did not propagate child rejection before root Leave")
		}
	})
	t.Run("diagnostics and parser reuse", func(t *testing.T) {
		const body = "EXPLAIN (ANALYZE false, FORMAT JSON, FORMAT YAML) " + query
		sql := "/*é*/\n" + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.ExplainStmt)
		q := n.Stmt.(*ast.SelectStmt)
		fields, item := q.Fields, q.Fields.Items[0]
		value := item.Expr.(*ast.LiteralExpr)
		options := n.Options
		text := n.Text()
		for _, bad := range []struct{ body, token string }{
			{"EXPLAIN ;", ";"},
			{"EXPLAIN ANALYZE ;", ";"},
			{"EXPLAIN VERBOSE ;", ";"},
			{"EXPLAIN ANALYZE VERBOSE ;", ";"},
			{"EXPLAIN ()", ")"},
			{"EXPLAIN (ANALYZE, ;", ";"},
			{"EXPLAIN (FORMAT ;", ";"},
			{"EXPLAIN (FORMAT JSON) ;", ";"},
			{"EXPLAIN VERBOSE ANALYZE", "ANALYZE"},
		} {
			invalid := "/*é*/\n" + bad.body
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(invalid) - len(bad.token)), End: loc.ByteOffset(len(invalid))}
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != bad.token || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != wantSpan {
				t.Fatalf("%q diagnostic source = %q/%v; %#v", invalid, raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("EXPLAIN ANALYZE SELECT 2")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.ExplainStmt)
			child := fresh.Stmt.(*ast.SelectStmt)
			if fresh == n || child == q || child.Fields == fields || child.Fields.Items[0] == item || child.Fields.Items[0].Expr == value || !fresh.Analyze || fresh.Format != "" || !reflect.DeepEqual(fresh.Options, []string{"analyze"}) || &fresh.Options[0] == &options[0] {
				t.Fatalf("reused explain = %#v / %#v", fresh, child)
			}
		}
		stmt, err = p.ParseOneStmt("EXPLAIN SELECT 3")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.ExplainStmt)
		if fresh == n || fresh.Stmt == q || fresh.Analyze || fresh.Format != "" || fresh.Options != nil || n.Analyze || n.Format != "yaml" || !reflect.DeepEqual(n.Options, []string{"analyze false", "format json", "format yaml"}) || &n.Options[0] != &options[0] || n.Text() != text || n.Stmt != q || q.Fields != fields || q.Fields.Items[0] != item || item.Expr != value || value.Kind != pkast.LiteralString || value.Value != "O'é" || value.Raw != "'O''é' " || item.Alias.Name != "Aé" || item.Alias.Raw != `"Aé"` || item.Alias.Quote != lex.QuoteDouble {
			t.Fatal("parser reuse changed retained explain fields, option storage, source text or child pointers")
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, q, query)
		assertSpan(t, sql, fields, `'O''é' AS "Aé"`)
		assertSpan(t, sql, item, `'O''é' AS "Aé"`)
		assertSpan(t, sql, value, "'O''é' ")
		if got := restoreString(t, n); got != "EXPLAIN (ANALYZE FALSE, FORMAT JSON, FORMAT YAML) "+query {
			t.Fatalf("retained explain Restore = %q", got)
		}
	})
}

func TestObjectPrivilegeConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	type roleWant struct {
		raw, name string
		kind      ast.RoleSpecType
	}
	assertRole := func(t *testing.T, sql string, role *ast.RoleSpec, want roleWant) {
		t.Helper()
		if role == nil || role.Roletype != int(want.kind) {
			t.Fatalf("role = %#v, want %#v", role, want)
		}
		assertSpan(t, sql, role, want.raw)
		if want.kind != ast.ROLESPEC_CSTRING && want.kind != ast.ROLESPEC_PUBLIC {
			if role.Rolename != (lex.Ident{}) {
				t.Fatalf("special role acquired an identifier: %#v", role.Rolename)
			}
			return
		}
		quote := lex.QuoteUnquoted
		if strings.HasPrefix(want.raw, `"`) {
			quote = lex.QuoteDouble
		}
		if role.Rolename.Name != want.name || role.Rolename.Raw != want.raw || role.Rolename.Quote != quote || role.Rolename.Span != role.Span() {
			t.Fatalf("role identifier = %#v, want %#v", role.Rolename, want)
		}
	}
	type payload struct {
		kind     ast.ObjectTypeType
		objects  []*ast.TableName
		targets  *ast.List
		privs    []*ast.PrivElem
		users    []*ast.UserSpec
		grantor  *ast.RoleSpec
		option   bool
		behavior ast.DropBehavior
	}
	view := func(t *testing.T, stmt ast.StmtNode) payload {
		t.Helper()
		switch n := stmt.(type) {
		case *ast.GrantStmt:
			if n.Level != nil || n.WithGrant || n.IsGrant || n.Behavior != 0 {
				t.Fatalf("grant defaults = %#v", n)
			}
			return payload{n.ObjectType, n.Objects, n.TargetNodes, n.Privs, n.Users, n.Grantor, n.GrantOption, n.Behavior}
		case *ast.RevokeStmt:
			if n.Level != nil {
				t.Fatalf("revoke level = %#v", n.Level)
			}
			return payload{n.ObjectType, n.Objects, n.TargetNodes, n.Privs, n.Users, n.Grantor, n.GrantOption, n.Behavior}
		default:
			t.Fatalf("object privilege statement = %T", stmt)
			return payload{}
		}
	}
	assertNames := func(t *testing.T, objects []*ast.TableName, want [][]string, qualified bool) {
		t.Helper()
		if (objects == nil) != (want == nil) || len(objects) != len(want) {
			t.Fatalf("objects = %#v, want %q", objects, want)
		}
		for i, names := range want {
			n := objects[i]
			span := loc.Span{}
			if qualified {
				span = loc.InvalidSpan()
			}
			if n == nil || n.Span() != span || n.Name.Span != (loc.Span{}) || len(n.Name.Parts) != len(names) || n.Relpersistence != 0 || n.DBInfo != nil || n.TableInfo != nil || n.IndexHints != nil || n.PartitionNames != nil {
				t.Fatalf("synthetic object %d = %#v", i, n)
			}
			for j, name := range names {
				if n.Name.Parts[j] != (lex.Ident{Name: name}) {
					t.Fatalf("synthetic object %d part %d = %#v", i, j, n.Name.Parts[j])
				}
			}
			for _, earlier := range objects[:i] {
				if n == earlier || &n.Name.Parts[0] == &earlier.Name.Parts[0] {
					t.Fatal("object occurrences share nodes or name storage")
				}
			}
		}
	}
	const qualified = `CaT."Sçh"."T""é", plain, plain`
	const qualifiedRestore = `"cat"."Sçh"."T""é", "plain", "plain"`
	const named = `MiXeD, "Σ""é", MiXeD`
	const namedRestore = `"mixed", "Σ""é", "mixed"`
	const signatures = `"Σ"."F""é"(integer, text), empty(), plain, "Σ"."Bare"`
	const signaturesRestore = `"Σ"."F""é"(INTEGER, "text"), "empty"(), "plain", "Σ"."Bare"`
	qualifiedNames := [][]string{{"cat", "Sçh", `T"é`}, {"plain"}, {"plain"}}
	namedNames := [][]string{{"mixed"}, {`Σ"é`}, {"mixed"}}
	signatureNames := [][]string{{"Σ", `F"é`}, {"empty"}, {"plain"}, {"Σ", "Bare"}}
	for _, tc := range []struct {
		name, target, restored string
		kind                   ast.ObjectTypeType
		enum                   int
		names                  [][]string
		qualified, native      bool
	}{
		{name: "target 00 implicit table", target: qualified, restored: "TABLE " + qualifiedRestore, kind: ast.ObjectTypeTable, enum: 2, names: qualifiedNames, qualified: true},
		{name: "target 01 explicit table", target: "TABLE " + qualified, restored: "TABLE " + qualifiedRestore, kind: ast.ObjectTypeTable, enum: 2, names: qualifiedNames, qualified: true},
		{name: "target 02 sequence", target: "SEQUENCE " + qualified, restored: "SEQUENCE " + qualifiedRestore, kind: ast.ObjectTypeSequence, enum: 3, names: qualifiedNames, qualified: true},
		{name: "target 03 foreign data wrapper", target: "FOREIGN DATA WRAPPER " + named, restored: "FOREIGN DATA WRAPPER " + namedRestore, kind: ast.ObjectTypeForeignDataWrapper, enum: 12, names: namedNames},
		{name: "target 04 foreign server", target: "FOREIGN SERVER " + named, restored: "FOREIGN SERVER " + namedRestore, kind: ast.ObjectTypeForeignServer, enum: 13, names: namedNames},
		{name: "target 05 function signatures", target: "FUNCTION " + signatures, restored: "FUNCTION " + signaturesRestore, kind: ast.ObjectTypeFunction, enum: 4, names: signatureNames, native: true},
		{name: "target 06 procedure signatures", target: "PROCEDURE " + signatures, restored: "PROCEDURE " + signaturesRestore, kind: ast.ObjectTypeProcedure, enum: 5, names: signatureNames, native: true},
		{name: "target 07 routine signatures", target: "ROUTINE " + signatures, restored: "ROUTINE " + signaturesRestore, kind: ast.ObjectTypeRoutine, enum: 14, names: signatureNames, native: true},
		{name: "target 08 type", target: "TYPE " + qualified, restored: "TYPE " + qualifiedRestore, kind: ast.ObjectTypeUserType, enum: 8, names: qualifiedNames, qualified: true},
		{name: "target 09 domain", target: "DOMAIN " + qualified, restored: "DOMAIN " + qualifiedRestore, kind: ast.ObjectTypeDomain, enum: 11, names: qualifiedNames, qualified: true},
		{name: "target 10 language", target: "LANGUAGE " + named, restored: "LANGUAGE " + namedRestore, kind: ast.ObjectTypeLanguage, enum: 10, names: namedNames},
		{name: "target 11 native large objects", target: "LARGE OBJECT 1, +2, -3, 1.25, -2.5, 1", restored: "LARGE OBJECT 1, 2, -3, 1.25, -2.5, 1", kind: ast.ObjectTypeLargeObject, enum: 15, native: true},
		{name: "target 12 schema", target: "SCHEMA " + named, restored: "SCHEMA " + namedRestore, kind: ast.ObjectTypeSchema, enum: 6, names: namedNames},
		{name: "target 13 database", target: "DATABASE " + named, restored: "DATABASE " + namedRestore, kind: ast.ObjectTypeDatabase, enum: 7, names: namedNames},
		{name: "target 14 tablespace", target: "TABLESPACE " + named, restored: "TABLESPACE " + namedRestore, kind: ast.ObjectTypeTablespace, enum: 9, names: namedNames},
		{name: "target 15 all tables in schema", target: "ALL TABLES IN SCHEMA " + named, restored: "ALL TABLES IN SCHEMA " + namedRestore, kind: ast.ObjectTypeAllTablesInSchema, enum: 16, names: namedNames},
		{name: "target 16 all sequences in schema", target: "ALL SEQUENCES IN SCHEMA " + named, restored: "ALL SEQUENCES IN SCHEMA " + namedRestore, kind: ast.ObjectTypeAllSequencesInSchema, enum: 17, names: namedNames},
		{name: "target 17 all functions in schema", target: "ALL FUNCTIONS IN SCHEMA " + named, restored: "ALL FUNCTIONS IN SCHEMA " + namedRestore, kind: ast.ObjectTypeAllFunctionsInSchema, enum: 18, names: namedNames},
		{name: "target 18 all procedures in schema", target: "ALL PROCEDURES IN SCHEMA " + named, restored: "ALL PROCEDURES IN SCHEMA " + namedRestore, kind: ast.ObjectTypeAllProceduresInSchema, enum: 19, names: namedNames},
		{name: "target 19 all routines in schema", target: "ALL ROUTINES IN SCHEMA " + named, restored: "ALL ROUTINES IN SCHEMA " + namedRestore, kind: ast.ObjectTypeAllRoutinesInSchema, enum: 20, names: namedNames},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "GRANT ALL ON " + tc.target + " TO reader"
			sql := "/*é*/\n" + body
			n := mustParseOne(t, sql).(*ast.GrantStmt)
			p := view(t, n)
			if p.kind != tc.kind || int(p.kind) != tc.enum || p.option || p.grantor != nil || (p.targets != nil) != tc.native || len(p.privs) != 1 || p.privs[0].Name != "all" || uint32(p.privs[0].Priv) != 2097152 || p.privs[0].Cols != nil || p.privs[0].Span() != loc.InvalidSpan() || len(p.users) != 1 || !p.users[0].IsRole || p.users[0].AuthOpt != nil || p.users[0].User == nil || p.users[0].User.Username != "reader" {
				t.Fatalf("target payload = %#v", p)
			}
			assertSpan(t, sql, n, body)
			assertRole(t, sql, p.users[0].Role, roleWant{raw: "reader", name: "reader", kind: ast.ROLESPEC_CSTRING})
			assertNames(t, p.objects, tc.names, tc.qualified)
			if tc.kind == ast.ObjectTypeLargeObject {
				if len(p.targets.Items) != 6 {
					t.Fatalf("numeric targets = %#v", p.targets)
				}
				assertSpan(t, sql, p.targets, "1")
				for i, want := range []struct {
					raw, text string
					integer   int64
				}{{raw: "1", integer: 1}, {raw: "+2", integer: 2}, {raw: "-3", integer: -3}, {raw: "1.25", text: "1.25"}, {raw: "-2.5", text: "-2.5"}, {raw: "1", integer: 1}} {
					item := p.targets.Items[i]
					assertSpan(t, sql, item, want.raw)
					if want.text == "" {
						if v, ok := item.(*ast.Integer); !ok || v.Ival != want.integer {
							t.Fatalf("numeric target %d = %#v", i, item)
						}
					} else if v, ok := item.(*ast.Float); !ok || v.Fval != want.text {
						t.Fatalf("numeric target %d = %#v", i, item)
					}
					for _, previous := range p.targets.Items[:i] {
						if item == previous || previous.Span().End > item.Span().Start {
							t.Fatal("numeric targets share nodes or byte ranges")
						}
					}
				}
			} else if tc.native {
				if len(p.targets.Items) != 4 {
					t.Fatalf("routine targets = %#v", p.targets)
				}
				assertSpan(t, sql, p.targets, `"Σ"."F""é"(integer, text)`)
				for i, want := range []struct {
					raw, nameRaw string
					unspecified  bool
					args         []string
				}{
					{raw: `"Σ"."F""é"(integer, text)`, nameRaw: `"Σ"."F""é"`, args: []string{"integer", "text"}},
					{raw: "empty()", nameRaw: "empty"},
					{raw: "plain", unspecified: true},
					{raw: `"Σ"."Bare"`, nameRaw: `."Bare"`, unspecified: true},
				} {
					o := p.targets.Items[i].(*ast.ObjectWithArgs)
					if o.ArgsUnspecified != want.unspecified || o.Objname == nil || len(o.Objname.Items) != len(tc.names[i]) || (o.Objargs == nil) != (want.args == nil) {
						t.Fatalf("signature %d = %#v", i, o)
					}
					assertSpan(t, sql, o, want.raw)
					if want.nameRaw == "" {
						if o.Objname.Span() != loc.InvalidSpan() {
							t.Fatalf("unspecified synthetic name list = %#v", o.Objname)
						}
					} else {
						assertSpan(t, sql, o.Objname, want.nameRaw)
					}
					for j, name := range tc.names[i] {
						part := o.Objname.Items[j].(*ast.String)
						if part.Str != name || (j == 0 && part.Span() != loc.InvalidSpan()) {
							t.Fatalf("signature %d part %d = %#v", i, j, part)
						}
						if j > 0 {
							raw := `"F""é"`
							if i == 3 {
								raw = `"Bare"`
							}
							assertSpan(t, sql, part, raw)
						}
					}
					if o.Objargs != nil {
						if o.Objargs.Span() != loc.InvalidSpan() || len(o.Objargs.Items) != len(want.args) {
							t.Fatalf("synthetic signature args = %#v", o.Objargs)
						}
						for j, raw := range want.args {
							tp, ok := o.Objargs.Items[j].(ast.TypeNode)
							if !ok || tp.TypeCore() == nil {
								t.Fatalf("signature type = %T", o.Objargs.Items[j])
							}
							assertSpan(t, sql, tp, raw)
						}
					}
					for _, previous := range p.targets.Items[:i] {
						earlier := previous.(*ast.ObjectWithArgs)
						if o == earlier || o.Objname == earlier.Objname || (o.Objargs != nil && o.Objargs == earlier.Objargs) || earlier.Span().End > o.Span().Start {
							t.Fatal("signature occurrences share nodes, lists or byte ranges")
						}
					}
				}
			}
			if got := restoreString(t, n); got != "GRANT ALL ON "+tc.restored+` TO "reader"` {
				t.Fatalf("target Restore = %q", got)
			}
		})
	}
	type privilegeWant struct {
		name string
		enum uint32
		cols []string
	}
	for _, tc := range []struct {
		name, privileges, restored string
		privs                      []privilegeWant
		restoreError               bool
	}{
		{name: "privileges 00 all privileges columns", privileges: `ALL PRIVILEGES ("Cé", c, "Cé")`, restored: `ALL ("Cé","c","Cé")`, privs: []privilegeWant{{name: "all", enum: 2097152, cols: []string{"Cé", "c", "Cé"}}}},
		{name: "privileges 01 all columns", privileges: `ALL ("Cé", c)`, restored: `ALL ("Cé","c")`, privs: []privilegeWant{{name: "all", enum: 2097152, cols: []string{"Cé", "c"}}}},
		{name: "privilege 00 select columns", privileges: `SELECT ("Cé", c)`, restored: `SELECT ("Cé","c")`, privs: []privilegeWant{{name: "select", enum: 4, cols: []string{"Cé", "c"}}}},
		{name: "privilege 01 references columns", privileges: `REFERENCES ("Cé", c)`, restored: `REFERENCES ("Cé","c")`, privs: []privilegeWant{{name: "references", cols: []string{"Cé", "c"}}}},
		{name: "privilege 02 create columns", privileges: `CREATE ("Cé", c)`, restored: `CREATE ("Cé","c")`, privs: []privilegeWant{{name: "create", enum: 2, cols: []string{"Cé", "c"}}}},
		{name: "privilege 03 alter system", privileges: "ALTER SYSTEM", restored: "ALTER SYSTEM", privs: []privilegeWant{{name: "alter system"}}},
		{name: "privilege 04 decoded identifier columns", privileges: `"UpDaTe" ("Cé", c)`, restored: `UPDATE ("Cé","c")`, privs: []privilegeWant{{name: "UpDaTe", enum: 16, cols: []string{"Cé", "c"}}}},
		{name: "all privileges without columns", privileges: "ALL PRIVILEGES", restored: "ALL", privs: []privilegeWant{{name: "all", enum: 2097152}}},
		{name: "explicit ordered duplicate privileges", privileges: `SELECT, INSERT (a), SELECT (b), execute`, restored: `SELECT, INSERT ("a"), SELECT ("b"), EXECUTE`, privs: []privilegeWant{{name: "select", enum: 4}, {name: "insert", enum: 8, cols: []string{"a"}}, {name: "select", enum: 4, cols: []string{"b"}}, {name: "execute", enum: 32768}}},
		{name: "quoted unsupported privilege preserves restore error", privileges: `"Odd"`, privs: []privilegeWant{{name: "Odd"}}, restoreError: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "GRANT " + tc.privileges + " ON TABLE t TO reader"
			sql := "/*é*/\n" + body
			n := mustParseOne(t, sql).(*ast.GrantStmt)
			if n.Privs == nil || len(n.Privs) != len(tc.privs) {
				t.Fatalf("privileges = %#v", n.Privs)
			}
			assertSpan(t, sql, n, body)
			for i, want := range tc.privs {
				p := n.Privs[i]
				if p.Name != want.name || uint32(p.Priv) != want.enum || p.Span() != loc.InvalidSpan() || (p.Cols == nil) != (want.cols == nil) || len(p.Cols) != len(want.cols) {
					t.Fatalf("privilege %d = %#v, want %#v", i, p, want)
				}
				for j, name := range want.cols {
					col := p.Cols[j]
					if col.Name != name || col.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic column %d = %#v", j, col)
					}
					for _, previous := range p.Cols[:j] {
						if col == previous {
							t.Fatal("column occurrences share nodes")
						}
					}
				}
				for _, previous := range n.Privs[:i] {
					if p == previous {
						t.Fatal("privilege occurrences share nodes")
					}
				}
			}
			if tc.restoreError {
				err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{}))
				if err == nil || !strings.Contains(err.Error(), "unsupported privilege name") {
					t.Fatalf("unsupported privilege Restore = %v", err)
				}
			} else if got := restoreString(t, n); got != "GRANT "+tc.restored+` ON TABLE "t" TO "reader"` {
				t.Fatalf("privilege Restore = %q", got)
			}
		})
	}
	const grantees = `GROUP "Ré""ad", PUBLIC, "public", CURRENT_ROLE, CURRENT_USER, SESSION_USER, dup, dup`
	const granteesRestore = `"Ré""ad", PUBLIC, "public", CURRENT_ROLE, CURRENT_USER, SESSION_USER, "dup", "dup"`
	richRoles := []roleWant{
		{raw: `"Ré""ad"`, name: `Ré"ad`, kind: ast.ROLESPEC_CSTRING},
		{raw: "PUBLIC", name: "public", kind: ast.ROLESPEC_PUBLIC},
		{raw: `"public"`, name: "public", kind: ast.ROLESPEC_CSTRING},
		{raw: "CURRENT_ROLE", kind: ast.ROLESPEC_CURRENT_ROLE},
		{raw: "CURRENT_USER", kind: ast.ROLESPEC_CURRENT_USER},
		{raw: "SESSION_USER", kind: ast.ROLESPEC_SESSION_USER},
		{raw: "dup", name: "dup", kind: ast.ROLESPEC_CSTRING},
		{raw: "dup", name: "dup", kind: ast.ROLESPEC_CSTRING},
	}
	for _, tc := range []struct {
		name, head, tail, restoredTail string
		grantor                        *roleWant
		option, revoke, rich           bool
		behavior                       ast.DropBehavior
	}{
		{name: "grant option and all grantee forms", head: "GRANT", tail: " WITH GRANT OPTION GRANTED BY SESSION_USER", restoredTail: " WITH GRANT OPTION GRANTED BY SESSION_USER", grantor: &roleWant{raw: "SESSION_USER", kind: ast.ROLESPEC_SESSION_USER}, option: true, rich: true},
		{name: "grant named grantor without option", head: "GRANT", tail: ` GRANTED BY "Ow""ner"`, restoredTail: ` GRANTED BY "Ow""ner"`, grantor: &roleWant{raw: `"Ow""ner"`, name: `Ow"ner`, kind: ast.ROLESPEC_CSTRING}},
		{name: "revoke default restrict", head: "REVOKE", restoredTail: " RESTRICT", revoke: true, behavior: ast.DROP_RESTRICT},
		{name: "revoke explicit restrict and grantor", head: "REVOKE", tail: " GRANTED BY CURRENT_USER RESTRICT", restoredTail: " GRANTED BY CURRENT_USER RESTRICT", grantor: &roleWant{raw: "CURRENT_USER", kind: ast.ROLESPEC_CURRENT_USER}, revoke: true, behavior: ast.DROP_RESTRICT},
		{name: "revoke cascade", head: "REVOKE", tail: " CASCADE", restoredTail: " CASCADE", revoke: true, behavior: ast.DROP_CASCADE},
		{name: "revoke grant option cascade and grantor", head: "REVOKE GRANT OPTION FOR", tail: " GRANTED BY CURRENT_ROLE CASCADE", restoredTail: " GRANTED BY CURRENT_ROLE CASCADE", grantor: &roleWant{raw: "CURRENT_ROLE", kind: ast.ROLESPEC_CURRENT_ROLE}, option: true, revoke: true, behavior: ast.DROP_CASCADE},
		{name: "revoke grant option default restrict", head: "REVOKE GRANT OPTION FOR", restoredTail: " RESTRICT", option: true, revoke: true, behavior: ast.DROP_RESTRICT},
	} {
		t.Run(tc.name, func(t *testing.T) {
			users, restoredUsers := "reader", `"reader"`
			roles := []roleWant{{raw: "reader", name: "reader", kind: ast.ROLESPEC_CSTRING}}
			if tc.rich {
				users, restoredUsers, roles = grantees, granteesRestore, richRoles
			}
			join := " TO "
			if tc.revoke {
				join = " FROM "
			}
			body := tc.head + " SELECT ON TABLE t" + join + users + tc.tail
			sql := "/*é*/\n" + body
			n := mustParseOne(t, sql)
			p := view(t, n)
			_, isRevoke := n.(*ast.RevokeStmt)
			if isRevoke != tc.revoke || p.kind != ast.ObjectTypeTable || p.targets != nil || p.option != tc.option || p.behavior != tc.behavior || (p.grantor == nil) != (tc.grantor == nil) || p.privs == nil || len(p.privs) != 1 || p.privs[0].Name != "select" || uint32(p.privs[0].Priv) != 4 || p.privs[0].Cols != nil || p.users == nil || len(p.users) != len(roles) {
				t.Fatalf("statement flags = %#v", p)
			}
			assertNames(t, p.objects, [][]string{{"t"}}, true)
			assertSpan(t, sql, n, body)
			for i, want := range roles {
				u := p.users[i]
				if u == nil || !u.IsRole || u.AuthOpt != nil || u.User == nil || u.User.Username != want.name {
					t.Fatalf("user %d = %#v", i, u)
				}
				assertRole(t, sql, u.Role, want)
				for _, earlier := range p.users[:i] {
					if u == earlier || u.Role == earlier.Role || u.User == earlier.User || earlier.Role.Span().End > u.Role.Span().Start {
						t.Fatal("grantee occurrences share wrappers, roles, identities or byte ranges")
					}
				}
			}
			if tc.grantor != nil {
				assertRole(t, sql, p.grantor, *tc.grantor)
				for _, u := range p.users {
					if p.grantor == u.Role {
						t.Fatal("grantor aliases a grantee")
					}
				}
			}
			if got := restoreString(t, n); got != tc.head+` SELECT ON TABLE "t"`+join+restoredUsers+tc.restoredTail {
				t.Fatalf("statement Restore = %q", got)
			}
		})
	}
	for _, tc := range []struct{ name, head, join, end string }{
		{name: "Grant Visitor direct child and list writeback", head: "GRANT", join: " TO "},
		{name: "Revoke Visitor direct child and list writeback", head: "REVOKE", join: " FROM ", end: " RESTRICT"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.head + " SELECT (c) ON FUNCTION f()" + tc.join + "reader GRANTED BY owner"
			n := mustParseOne(t, body)
			p := view(t, n)
			o := p.targets.Items[0].(*ast.ObjectWithArgs)
			priv, column := p.privs[0], p.privs[0].Cols[0]
			object, role, grantor := p.objects[0], p.users[0].Role, p.grantor
			var seen []ast.Node
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				seen = append(seen, node)
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, p.targets, o, o.Objname, o.Objname.Items[0], priv, column, object, role, grantor}) {
				t.Fatalf("Visitor concrete root or traversal = %#v/%v", seen, ok)
			}
			fresh := mustParseOne(t, tc.head+" REFERENCES (d) ON FUNCTION g()"+tc.join+"writer GRANTED BY sponsor")
			f := view(t, fresh)
			replacements := map[ast.Node]ast.Node{o: f.targets.Items[0], column: f.privs[0].Cols[0], object: f.objects[0], role: f.users[0].Role, grantor: f.grantor}
			if got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if replacement, exists := replacements[node]; exists {
					return replacement, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || got != n {
				t.Fatal("Visitor rejected child replacement")
			}
			q := view(t, n)
			if q.targets != p.targets || q.targets.Items[0] != f.targets.Items[0] || q.privs[0] != priv || priv.Cols[0] != f.privs[0].Cols[0] || q.objects[0] != f.objects[0] || q.users[0] != p.users[0] || q.users[0].Role != f.users[0].Role || q.users[0].User.Username != "reader" || q.grantor != f.grantor {
				t.Fatal("Visitor lost pointer writeback or changed the legacy user snapshot")
			}
			if got := restoreString(t, n); got != tc.head+` SELECT ("d") ON FUNCTION "g"()`+tc.join+`"writer" GRANTED BY "sponsor"`+tc.end {
				t.Fatalf("child-replaced Restore = %q", got)
			}
			third := view(t, mustParseOne(t, tc.head+" UPDATE ON FUNCTION h()"+tc.join+"later"))
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == p.targets {
					return third.targets, true
				}
				if node == priv {
					return third.privs[0], true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("Visitor rejected list or privilege replacement")
			}
			q = view(t, n)
			if q.targets != third.targets || q.privs[0] != third.privs[0] || q.objects[0] != f.objects[0] || object.Name.Parts[0].Name != "f" || o.Objname.Items[0].(*ast.String).Str != "f" || column.Name != "c" || role.Rolename.Name != "reader" || grantor.Rolename.Name != "owner" {
				t.Fatal("list writeback changed legacy targets or retained children")
			}
			if got := restoreString(t, n); got != tc.head+` UPDATE ON FUNCTION "h"()`+tc.join+`"writer" GRANTED BY "sponsor"`+tc.end {
				t.Fatalf("list-replaced Restore = %q", got)
			}
			assertSpan(t, body, n, body)
		})
	}
	t.Run("diagnostics and retained AST parser reuse", func(t *testing.T) {
		const body = `GRANT SELECT ("É", "É"), SELECT ON "Σ"."T", "Σ"."T" TO dup, dup WITH GRANT OPTION GRANTED BY "Owner"`
		sql := "/*é*/\n" + body
		parser := pgparser.New()
		stmt, err := parser.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.GrantStmt)
		p := view(t, n)
		first, second := n.Objects[0], n.Objects[1]
		priv, column := n.Privs[0], n.Privs[0].Cols[0]
		user, role, grantor := n.Users[0], n.Users[0].Role, n.Grantor
		before := restoreString(t, n)
		for _, bad := range []string{
			"GRANT ;",
			"GRANT ALL ON ;",
			"GRANT ALL ON FUNCTION ;",
			"GRANT ALL ON FUNCTION f(;",
			"GRANT ALL ON LARGE OBJECT ;",
			"GRANT ALL ON ALL TABLES IN SCHEMA ;",
			"GRANT SELECT (;",
			"GRANT ALL ON t TO ;",
			"GRANT ALL ON t TO r WITH GRANT ;",
			"GRANT ALL ON t TO r GRANTED BY ;",
			"REVOKE ALL ON t FROM ;",
			"REVOKE GRANT OPTION FOR ;",
			"REVOKE ALL ON t FROM r GRANTED BY ;",
		} {
			invalid := "/*é*/\n" + bad
			stmt, err = parser.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T/%v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ";" || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("diagnostic span = %q/%v, %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = parser.ParseOneStmt("REVOKE GRANT OPTION FOR ALL ON FUNCTION fresh() FROM CURRENT_USER CASCADE")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.RevokeStmt)
			if fresh.ObjectType != ast.ObjectTypeFunction || !fresh.GrantOption || fresh.Behavior != ast.DROP_CASCADE || fresh.Grantor != nil || fresh.TargetNodes == nil || len(fresh.Objects) != 1 || fresh.Objects[0] == first || fresh.Objects[0] == second || len(fresh.Privs) != 1 || fresh.Privs[0] == priv || fresh.Privs[0].Name != "all" || fresh.Privs[0].Cols != nil || len(fresh.Users) != 1 || fresh.Users[0] == user || fresh.Users[0].Role == role || fresh.Users[0].Role.Roletype != int(ast.ROLESPEC_CURRENT_USER) {
				t.Fatalf("reused revoke = %#v", fresh)
			}
		}
		stmt, err = parser.ParseOneStmt("GRANT ALL ON SCHEMA later TO reader")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.GrantStmt)
		if fresh == n || fresh.ObjectType != ast.ObjectTypeSchema || fresh.TargetNodes != nil || fresh.GrantOption || fresh.WithGrant || fresh.IsGrant || fresh.Grantor != nil || fresh.Behavior != 0 || len(fresh.Privs) != 1 || fresh.Privs[0].Cols != nil || len(fresh.Users) != 1 || fresh.Users[0].Role.Rolename.Name != "reader" {
			t.Fatalf("reused default grant = %#v", fresh)
		}
		if n.Objects[0] != first || n.Objects[1] != second || first == second || &first.Name.Parts[0] == &second.Name.Parts[0] || n.Privs[0] != priv || n.Privs[1] == priv || priv.Cols[0] != column || priv.Cols[1] == column || n.Users[0] != user || n.Users[1] == user || n.Users[1].Role == role || user.Role != role || n.Grantor != grantor || n.TargetNodes != p.targets || !n.GrantOption || restoreString(t, n) != before {
			t.Fatal("parser reuse changed retained slices, child pointers, payloads or Restore")
		}
		assertSpan(t, sql, n, body)
		assertRole(t, sql, role, roleWant{raw: "dup", name: "dup", kind: ast.ROLESPEC_CSTRING})
		assertRole(t, sql, grantor, roleWant{raw: `"Owner"`, name: "Owner", kind: ast.ROLESPEC_CSTRING})
	})
}

func TestRoleMembershipConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want {
			t.Fatalf("%T span = %q/%v, want %q", node, raw, err, want)
		}
	}
	assertIdent := func(t *testing.T, sql string, ident lex.Ident, name, raw string, quote lex.QuoteStyle) {
		t.Helper()
		if ident.Name != name || ident.Raw != raw || ident.Quote != quote {
			t.Fatalf("ident = %#v, want %q/%q/%v", ident, name, raw, quote)
		}
		if got, err := ident.Span.Slice(sql); err != nil || got != raw {
			t.Fatalf("ident span = %q/%v, want %q", got, err, raw)
		}
	}
	assertSyntheticRole := func(t *testing.T, sql string, item ast.Node, name, raw string, quote lex.QuoteStyle) {
		t.Helper()
		spec, ok := item.(*ast.RoleSpec)
		if !ok || spec.Roletype != int(ast.ROLESPEC_CSTRING) || spec.Location != 0 || spec.Span() != loc.InvalidSpan() {
			t.Fatalf("synthetic role = %T/%#v", item, item)
		}
		assertIdent(t, sql, spec.Rolename, name, raw, quote)
	}
	assertUserRole := func(t *testing.T, sql string, item ast.Node, roletype int, span string) *ast.RoleSpec {
		t.Helper()
		spec, ok := item.(*ast.RoleSpec)
		if !ok || spec.Roletype != roletype || spec.Location != 0 {
			t.Fatalf("user role = %T/%#v, want type %d", item, item, roletype)
		}
		assertSpan(t, sql, spec, span)
		return spec
	}
	if ast.ROLESPEC_CSTRING != 0 || ast.ROLESPEC_CURRENT_ROLE != 1 || ast.ROLESPEC_CURRENT_USER != 2 || ast.ROLESPEC_SESSION_USER != 3 || ast.ROLESPEC_PUBLIC != 4 ||
		ast.DROP_RESTRICT != 0 || ast.DROP_CASCADE != 1 {
		t.Fatal("role membership enum or drop behavior values changed")
	}
	t.Run("grant without options", func(t *testing.T) {
		const body = `GRANT "Readers", writers TO member, CURRENT_USER`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.GrantRoleStmt)
		if n.Options != nil || n.Grantor != nil || n.Roles == nil || n.Users == nil || n.Roles == n.Users ||
			len(n.Roles.Items) != 2 || len(n.Users.Items) != 2 || n.Roles.Items[0] == n.Roles.Items[1] {
			t.Fatalf("grant storage = %#v", n)
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, n.Roles, `"Readers"`)
		assertSpan(t, sql, n.Users, `member`)
		assertSyntheticRole(t, sql, n.Roles.Items[0], "Readers", `"Readers"`, lex.QuoteDouble)
		assertSyntheticRole(t, sql, n.Roles.Items[1], "writers", "writers", lex.QuoteUnquoted)
		member := assertUserRole(t, sql, n.Users.Items[0], int(ast.ROLESPEC_CSTRING), "member")
		assertIdent(t, sql, member.Rolename, "member", "member", lex.QuoteUnquoted)
		current := assertUserRole(t, sql, n.Users.Items[1], int(ast.ROLESPEC_CURRENT_USER), "CURRENT_USER")
		if current.Rolename != (lex.Ident{}) {
			t.Fatalf("CURRENT_USER name = %#v", current.Rolename)
		}
		if n.Roles.Items[0] == n.Users.Items[0] || n.Roles.Items[1] == n.Users.Items[1] {
			t.Fatal("role and grantee occurrences share nodes")
		}
		if got := restoreString(t, n); got != `GRANT "Readers", "writers" TO "member", CURRENT_USER` {
			t.Fatalf("Restore = %q", got)
		}
	})
	t.Run("grant options and grantor", func(t *testing.T) {
		const body = `GRANT "Readers", writers TO member, CURRENT_USER WITH ADMIN OPTION, INHERIT TRUE, SET FALSE GRANTED BY SESSION_USER`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.GrantRoleStmt)
		if n.Options == nil || n.Grantor == nil || n.Roles == nil || n.Users == nil || n.Options == n.Roles || n.Options == n.Users ||
			len(n.Options.Items) != 3 {
			t.Fatalf("grant storage = %#v", n)
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, n.Options, `ADMIN OPTION`)
		for i, want := range []struct {
			name, span, argSpan string
			value               bool
		}{
			{name: "admin", span: "ADMIN OPTION", argSpan: "OPTION", value: true},
			{name: "inherit", span: "INHERIT TRUE", argSpan: "TRUE", value: true},
			{name: "set", span: "SET FALSE", argSpan: "FALSE", value: false},
		} {
			def, ok := n.Options.Items[i].(*ast.DefElem)
			if !ok || def.Defname != want.name || def.Defnamespace != "" || def.Defaction != int(ast.DEFELEM_UNSPEC) || def.Location != -1 {
				t.Fatalf("option %d = %#v", i, n.Options.Items[i])
			}
			assertSpan(t, sql, def, want.span)
			arg, ok := def.Arg.(*ast.Boolean)
			if !ok || arg.Boolval != want.value {
				t.Fatalf("option %d argument = %#v, want %v", i, def.Arg, want.value)
			}
			assertSpan(t, sql, arg, want.argSpan)
			if i > 0 && (def == n.Options.Items[i-1] || def.Arg == n.Options.Items[i-1].(*ast.DefElem).Arg) {
				t.Fatal("option occurrences share nodes or arguments")
			}
		}
		grantor := assertUserRole(t, sql, n.Grantor, int(ast.ROLESPEC_SESSION_USER), "SESSION_USER")
		if grantor.Rolename != (lex.Ident{}) {
			t.Fatalf("SESSION_USER name = %#v", grantor.Rolename)
		}
		if got := restoreString(t, n); got != `GRANT "Readers", "writers" TO "member", CURRENT_USER WITH ADMIN TRUE, INHERIT TRUE, SET FALSE GRANTED BY SESSION_USER` {
			t.Fatalf("Restore = %q", got)
		}
	})
	t.Run("revoke defaults", func(t *testing.T) {
		const body = `REVOKE readers FROM member`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.RevokeRoleStmt)
		if n.GrantOption != "" || n.Behavior != ast.DROP_RESTRICT || n.Grantor != nil || n.Roles == nil || n.Users == nil || n.Roles == n.Users ||
			len(n.Roles.Items) != 1 || len(n.Users.Items) != 1 {
			t.Fatalf("revoke storage = %#v", n)
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, n.Roles, "readers")
		assertSpan(t, sql, n.Users, "member")
		assertSyntheticRole(t, sql, n.Roles.Items[0], "readers", "readers", lex.QuoteUnquoted)
		member := assertUserRole(t, sql, n.Users.Items[0], int(ast.ROLESPEC_CSTRING), "member")
		assertIdent(t, sql, member.Rolename, "member", "member", lex.QuoteUnquoted)
		if got := restoreString(t, n); got != `REVOKE "readers" FROM "member" RESTRICT` {
			t.Fatalf("Restore = %q", got)
		}
		const granted = `REVOKE readers FROM member GRANTED BY CURRENT_USER`
		sql = "/*é*/\n" + granted
		n = mustParseOne(t, sql).(*ast.RevokeRoleStmt)
		if n.GrantOption != "" || n.Behavior != ast.DROP_RESTRICT || n.Grantor == nil {
			t.Fatalf("granted revoke storage = %#v", n)
		}
		grantor := assertUserRole(t, sql, n.Grantor, int(ast.ROLESPEC_CURRENT_USER), "CURRENT_USER")
		if grantor.Rolename != (lex.Ident{}) {
			t.Fatalf("CURRENT_USER grantor name = %#v", grantor.Rolename)
		}
		if got := restoreString(t, n); got != `REVOKE "readers" FROM "member" GRANTED BY CURRENT_USER RESTRICT` {
			t.Fatalf("granted Restore = %q", got)
		}
	})
	t.Run("revoke option and cascade", func(t *testing.T) {
		const body = `REVOKE ADMIN OPTION FOR readers FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.RevokeRoleStmt)
		if n.GrantOption != "admin" || n.Behavior != ast.DROP_CASCADE || n.Grantor == nil || n.Roles == nil || n.Users == nil || len(n.Roles.Items) != 1 || len(n.Users.Items) != 1 {
			t.Fatalf("revoke option storage = %#v", n)
		}
		assertSpan(t, sql, n, body)
		assertSyntheticRole(t, sql, n.Roles.Items[0], "readers", "readers", lex.QuoteUnquoted)
		assertUserRole(t, sql, n.Users.Items[0], int(ast.ROLESPEC_CURRENT_USER), "CURRENT_USER")
		assertUserRole(t, sql, n.Grantor, int(ast.ROLESPEC_SESSION_USER), "SESSION_USER")
		if got := restoreString(t, n); got != `REVOKE ADMIN OPTION FOR "readers" FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE` {
			t.Fatalf("Restore = %q", got)
		}
	})
	t.Run("role identities and nilness", func(t *testing.T) {
		const body = `GRANT public, "Σ" TO CURRENT_ROLE, CURRENT_USER, SESSION_USER, public, "public" GRANTED BY CURRENT_USER`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.GrantRoleStmt)
		if n.Options != nil || n.Grantor == nil || n.Roles == nil || n.Users == nil || len(n.Roles.Items) != 2 || len(n.Users.Items) != 5 {
			t.Fatalf("identity storage = %#v", n)
		}
		assertSyntheticRole(t, sql, n.Roles.Items[0], "public", "public", lex.QuoteUnquoted)
		assertSyntheticRole(t, sql, n.Roles.Items[1], "Σ", `"Σ"`, lex.QuoteDouble)
		assertUserRole(t, sql, n.Users.Items[0], int(ast.ROLESPEC_CURRENT_ROLE), "CURRENT_ROLE")
		assertUserRole(t, sql, n.Users.Items[1], int(ast.ROLESPEC_CURRENT_USER), "CURRENT_USER")
		assertUserRole(t, sql, n.Users.Items[2], int(ast.ROLESPEC_SESSION_USER), "SESSION_USER")
		public := assertUserRole(t, sql, n.Users.Items[3], int(ast.ROLESPEC_PUBLIC), "public")
		assertIdent(t, sql, public.Rolename, "public", "public", lex.QuoteUnquoted)
		quoted := assertUserRole(t, sql, n.Users.Items[4], int(ast.ROLESPEC_CSTRING), `"public"`)
		assertIdent(t, sql, quoted.Rolename, "public", `"public"`, lex.QuoteDouble)
		assertUserRole(t, sql, n.Grantor, int(ast.ROLESPEC_CURRENT_USER), "CURRENT_USER")
		if n.Users.Items[0] == n.Users.Items[1] || n.Users.Items[3] == n.Users.Items[4] || n.Roles.Items[0] == n.Users.Items[3] {
			t.Fatal("role identities share nodes")
		}
		if got := restoreString(t, n); got != `GRANT "public", "Σ" TO CURRENT_ROLE, CURRENT_USER, SESSION_USER, PUBLIC, "public" GRANTED BY CURRENT_USER` {
			t.Fatalf("Restore = %q", got)
		}
	})
	t.Run("grant Visitor and child writeback", func(t *testing.T) {
		const body = `GRANT readers TO member WITH ADMIN OPTION GRANTED BY SESSION_USER`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.GrantRoleStmt)
		roles, users, options, grantor := n.Roles, n.Users, n.Options, n.Grantor
		role, user := roles.Items[0], users.Items[0]
		def := options.Items[0].(*ast.DefElem)
		arg := def.Arg
		fresh := mustParseOne(t, `GRANT later TO next WITH ADMIN FALSE GRANTED BY CURRENT_USER`).(*ast.GrantRoleStmt)
		newRole, newUser := fresh.Roles.Items[0], fresh.Users.Items[0]
		newArg := fresh.Options.Items[0].(*ast.DefElem).Arg
		var seen []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			if node == role {
				return newRole, true
			}
			if node == user {
				return newUser, true
			}
			if node == arg {
				return newArg, true
			}
			if node == grantor {
				return fresh.Grantor, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, roles, role, users, user, options, def, arg, grantor}) ||
			n.Roles != roles || n.Users != users || n.Options != options || roles.Items[0] != newRole || users.Items[0] != newUser || def.Arg != newArg || n.Grantor != fresh.Grantor {
			t.Fatal("grant Visitor lost the concrete root, traversal order or child writeback")
		}
		if got := restoreString(t, n); got != `GRANT "later" TO "next" WITH ADMIN FALSE GRANTED BY CURRENT_USER` {
			t.Fatalf("child-replaced Restore = %q", got)
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == roles {
				return fresh.Roles, true
			}
			if node == users {
				return fresh.Users, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Roles != fresh.Roles || n.Users != fresh.Users || n.Options != options || n.Grantor != fresh.Grantor ||
			role.(*ast.RoleSpec).Rolename.Name != "readers" || user.(*ast.RoleSpec).Rolename.Name != "member" || arg.(*ast.Boolean).Boolval != true {
			t.Fatal("grant list writeback changed retained children or options")
		}
		if got := restoreString(t, n); got != `GRANT "later" TO "next" WITH ADMIN FALSE GRANTED BY CURRENT_USER` {
			t.Fatalf("list-replaced Restore = %q", got)
		}
		assertSpan(t, sql, n, body)
	})
	t.Run("revoke Visitor and grantor writeback", func(t *testing.T) {
		const body = `REVOKE ADMIN OPTION FOR readers FROM member GRANTED BY SESSION_USER CASCADE`
		sql := "/*é*/\n" + body
		n := mustParseOne(t, sql).(*ast.RevokeRoleStmt)
		roles, users, grantor := n.Roles, n.Users, n.Grantor
		role, user := roles.Items[0], users.Items[0]
		fresh := mustParseOne(t, `REVOKE inherit OPTION FOR later FROM next GRANTED BY CURRENT_USER RESTRICT`).(*ast.RevokeRoleStmt)
		newRole, newUser := fresh.Roles.Items[0], fresh.Users.Items[0]
		var seen []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			seen = append(seen, node)
			if node == role {
				return newRole, true
			}
			if node == user {
				return newUser, true
			}
			if node == grantor {
				return fresh.Grantor, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || !reflect.DeepEqual(seen, []ast.Node{n, roles, role, users, user, grantor}) ||
			n.Roles != roles || n.Users != users || roles.Items[0] != newRole || users.Items[0] != newUser || n.Grantor != fresh.Grantor || n.GrantOption != "admin" || n.Behavior != ast.DROP_CASCADE {
			t.Fatal("revoke Visitor lost the concrete root, traversal order or writeback")
		}
		if got := restoreString(t, n); got != `REVOKE ADMIN OPTION FOR "later" FROM "next" GRANTED BY CURRENT_USER CASCADE` {
			t.Fatalf("child-replaced Restore = %q", got)
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == users {
				return fresh.Users, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Users != fresh.Users || n.Roles != roles || n.Grantor != fresh.Grantor ||
			role.(*ast.RoleSpec).Rolename.Name != "readers" || user.(*ast.RoleSpec).Rolename.Name != "member" {
			t.Fatal("revoke list writeback changed retained children")
		}
		if got := restoreString(t, n); got != `REVOKE ADMIN OPTION FOR "later" FROM "next" GRANTED BY CURRENT_USER CASCADE` {
			t.Fatalf("list-replaced Restore = %q", got)
		}
		assertSpan(t, sql, n, body)
	})
	t.Run("diagnostics and parser reuse", func(t *testing.T) {
		const body = `GRANT readers TO member WITH ADMIN TRUE GRANTED BY SESSION_USER`
		sql := "/*é*/\n" + body
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.GrantRoleStmt)
		roles, users, options, grantor := n.Roles, n.Users, n.Options, n.Grantor
		role, user := roles.Items[0], users.Items[0]
		def := options.Items[0].(*ast.DefElem)
		arg := def.Arg
		for _, bad := range []string{
			"GRANT ;",
			"GRANT r TO ;",
			"GRANT r TO u WITH ;",
			"GRANT r TO u WITH ADMIN ;",
			"GRANT r TO u GRANTED BY ;",
			"REVOKE ;",
			"REVOKE r FROM ;",
			"REVOKE ADMIN OPTION FOR r FROM ;",
		} {
			invalid := "/*é*/\n" + bad
			stmt, err = p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || parseErr.Position != len(invalid) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T / %v", invalid, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != invalid[len(invalid)-1:] || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span {
				t.Fatalf("diagnostic span = %q/%v; %#v", raw, sliceErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("GRANT next TO later WITH SET FALSE GRANTED BY CURRENT_USER")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.GrantRoleStmt)
			if fresh == n || fresh.Roles == roles || fresh.Users == users || fresh.Options == options || fresh.Grantor == grantor ||
				len(fresh.Roles.Items) != 1 || len(fresh.Users.Items) != 1 || len(fresh.Options.Items) != 1 || fresh.Grantor == nil {
				t.Fatalf("reused grant = %#v", fresh)
			}
		}
		if _, err := p.ParseOneStmt("GRANT readers(a) TO member"); err == nil {
			t.Fatal("accepted a column list on a role name")
		}
		for _, text := range []string{
			"GRANT readers TO member WITH unknown_option TRUE",
			"REVOKE unknown_option OPTION FOR readers FROM member",
		} {
			stmt := mustParseOne(t, text)
			var out strings.Builder
			if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil || strings.Contains(out.String(), "unknown_option") {
				t.Fatalf("unknown role option restored: %q (%v)", out.String(), err)
			}
		}
		stmt, err = p.ParseOneStmt("REVOKE later FROM next GRANTED BY CURRENT_USER")
		if err != nil {
			t.Fatal(err)
		}
		fresh := stmt.(*ast.RevokeRoleStmt)
		if fresh == nil || n.Roles != roles || n.Users != users || n.Options != options || n.Grantor != grantor ||
			roles.Items[0] != role || users.Items[0] != user || options.Items[0] != def || def.Arg != arg ||
			role.(*ast.RoleSpec).Rolename.Name != "readers" || user.(*ast.RoleSpec).Rolename.Name != "member" || arg.(*ast.Boolean).Boolval != true {
			t.Fatal("parser reuse changed retained membership fields, lists or children")
		}
		assertSpan(t, sql, n, body)
		assertSpan(t, sql, roles, "readers")
		assertSpan(t, sql, arg.(*ast.Boolean), "TRUE")
		if got := restoreString(t, n); got != `GRANT "readers" TO "member" WITH ADMIN TRUE GRANTED BY SESSION_USER` {
			t.Fatalf("retained Restore = %q", got)
		}
	})
}

// External preparation only. Append to tests/pg_correctness_test.go after the
// family42 sealed-parent gate. Uses that file's existing imports and helpers.
// Source-derived expectations; not compiled or executed during preparation.
func TestRoleIdentityLifecycleConstructionAlignment(t *testing.T) {
	assertSpan := func(t *testing.T, sql string, node ast.Node, want string) {
		t.Helper()
		if raw, err := node.Span().Slice(sql); err != nil || raw != want || node.Span().Empty() {
			t.Fatalf("%T span = %v/%q/%v, want %q", node, node.Span(), raw, err, want)
		}
	}
	assertRole := func(t *testing.T, sql string, role *ast.RoleSpec, raw, name string, kind ast.RoleSpecType) {
		t.Helper()
		if role == nil || role.Roletype != int(kind) || role.Location != 0 {
			t.Fatalf("role identity = %#v, want kind %d", role, kind)
		}
		assertSpan(t, sql, role, raw)
		if kind == ast.ROLESPEC_CSTRING || kind == ast.ROLESPEC_PUBLIC {
			quote := lex.QuoteUnquoted
			if strings.HasPrefix(raw, `"`) {
				quote = lex.QuoteDouble
			}
			if role.Rolename.Name != name || role.Rolename.Raw != raw || role.Rolename.Quote != quote || role.Rolename.Span != role.Span() {
				t.Fatalf("source role name = %#v, want %q/%q/%v", role.Rolename, name, raw, quote)
			}
		} else if role.Rolename != (lex.Ident{}) {
			t.Fatalf("keyword role acquired identifier metadata: %#v", role.Rolename)
		}
	}
	assertVisits := func(t *testing.T, root ast.Node, want []ast.Node) {
		t.Helper()
		var entered, stack []ast.Node
		leaves := 0
		got, ok := root.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				entered = append(entered, node)
				stack = append(stack, node)
				return node, false
			},
			leave: func(node ast.Node) (ast.Node, bool) {
				if len(stack) == 0 || stack[len(stack)-1] != node {
					t.Fatalf("Visitor Leave order changed for %T", node)
				}
				stack = stack[:len(stack)-1]
				leaves++
				return node, true
			},
		})
		if !ok || got != root || len(entered) != len(want) || leaves != len(want) || len(stack) != 0 {
			t.Fatalf("Visitor = %T/%v, entered/leaves = %d/%d, want %d", got, ok, len(entered), leaves, len(want))
		}
		for i := range want {
			if entered[i] != want[i] {
				t.Fatalf("Visitor child %d = %T, want original %T pointer", i, entered[i], want[i])
			}
		}
		for _, replacement := range []ast.Node{&ast.String{Str: "wrong outer"}, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node)} {
			if _, ok := root.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == root {
					return replacement
				}
				return node
			}}); ok {
				t.Fatalf("%T accepted incompatible or typed-nil outer", root)
			}
		}
		enters, skips := 0, 0
		if got, ok := root.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { enters++; return node, true },
			leave: func(node ast.Node) (ast.Node, bool) { skips++; return node, true },
		}); !ok || got != root || enters != 1 || skips != 1 {
			t.Fatal("Visitor root skip contract changed")
		}
		if got, ok := root.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, false },
			leave: func(node ast.Node) (ast.Node, bool) { return node, node != root },
		}); ok || got != root {
			t.Fatal("Visitor root Leave rejection changed")
		}
	}
	assertRestore := func(t *testing.T, node ast.Node, want string, unsupported bool) {
		t.Helper()
		var out strings.Builder
		err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
		if unsupported {
			message := ast.ErrUnsupportedRestore.Error() + " for " + reflect.TypeOf(node).String()
			if !errors.Is(err, ast.ErrUnsupportedRestore) || err.Error() != message || out.Len() != 0 {
				t.Fatalf("unsupported %T Restore = %q/%v, want %q", node, out.String(), err, message)
			}
			return
		}
		if err != nil || out.String() != want {
			t.Fatalf("%T Restore = %q/%v, want %q", node, out.String(), err, want)
		}
	}
	for _, tc := range []struct {
		name, raw, value, restored string
		kind                       ast.RoleSpecType
	}{
		{"identity folded", "MiXeD", "mixed", `"mixed"`, ast.ROLESPEC_CSTRING},
		{"identity quoted escape", `"R""é"`, `R"é`, `"R""é"`, ast.ROLESPEC_CSTRING},
		{"identity public", "public", "public", "PUBLIC", ast.ROLESPEC_PUBLIC},
		{"identity folded public", "PUBLIC", "public", "PUBLIC", ast.ROLESPEC_PUBLIC},
		{"identity quoted public", `"public"`, "public", `"public"`, ast.ROLESPEC_CSTRING},
		{"identity quoted uppercase public", `"PUBLIC"`, "PUBLIC", `"PUBLIC"`, ast.ROLESPEC_CSTRING},
		{"identity current role", "CURRENT_ROLE", "", "CURRENT_ROLE", ast.ROLESPEC_CURRENT_ROLE},
		{"identity current user", "CURRENT_USER", "", "CURRENT_USER", ast.ROLESPEC_CURRENT_USER},
		{"identity session user", "SESSION_USER", "", "SESSION_USER", ast.ROLESPEC_SESSION_USER},
		{"identity quoted current role", `"current_role"`, "current_role", `"current_role"`, ast.ROLESPEC_CSTRING},
		{"identity quoted current user", `"current_user"`, "current_user", `"current_user"`, ast.ROLESPEC_CSTRING},
		{"identity quoted session user", `"session_user"`, "session_user", `"session_user"`, ast.ROLESPEC_CSTRING},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "ALTER ROLE " + tc.raw + " WITH LOGIN"
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterUserStmt)
			assertSpan(t, sql, n, body)
			assertRole(t, sql, n.Role, tc.raw, tc.value, tc.kind)
			if !n.IsAlterRole || n.IfExists || n.CurrentAuth != nil || len(n.Specs) != 1 || n.Specs[0].User == nil || n.Specs[0].User.Username != tc.value || !n.Specs[0].IsRole || n.Specs[0].Role != nil || n.Specs[0].AuthOpt != nil || n.RoleOptions == nil || len(n.RoleOptions.Items) != 1 {
				t.Fatalf("identity projection = %#v/%#v", n, n.Specs)
			}
			d := n.RoleOptions.Items[0].(*ast.DefElem)
			if d.Defname != "canlogin" || d.Defnamespace != "" || d.Defaction != 0 || d.Location != -1 || !reflect.DeepEqual(d.Arg, &ast.Boolean{Boolval: true}) {
				t.Fatalf("identity option = %#v", d)
			}
			assertVisits(t, n, []ast.Node{n, n.Role, n.RoleOptions, d, d.Arg})
			assertRestore(t, n.Role, tc.restored, false)
			assertRestore(t, n, "ALTER ROLE "+tc.restored+" LOGIN", false)
			if got := restoreString(t, n); got != "ALTER ROLE "+tc.restored+" LOGIN" {
				t.Fatalf("role identity Restore round trip = %q", got)
			}
		})
	}
	for _, tc := range []struct{ name, body, old, next string }{
		{"rename role folded", "ALTER ROLE MiXeD RENAME TO NeXt", "mixed", "next"},
		{"rename user quoted", `ALTER USER "R""é" RENAME TO "N""É"`, `R"é`, `N"É`},
		{"rename current role", "ALTER ROLE CURRENT_ROLE RENAME TO r", "", "r"},
		{"rename current user", "ALTER USER CURRENT_USER RENAME TO u", "", "u"},
		{"rename session user", "ALTER ROLE SESSION_USER RENAME TO r", "", "r"},
		{"rename public", "ALTER ROLE PUBLIC RENAME TO r", "public", "r"},
		{"rename quoted public", `ALTER USER "public" RENAME TO "PUBLIC"`, "public", "PUBLIC"},
		{"rename quoted current user", `ALTER USER "current_user" RENAME TO u`, "current_user", "u"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ " + tc.body
			n := mustParseOne(t, sql).(*ast.RenameStmt)
			if n.RenameType != ast.OBJECT_ROLE || n.Subname != tc.old || n.Newname != tc.next || n.RelationType != 0 || n.Relation != nil || n.Object != nil || n.Behavior != 0 || n.MissingOk {
				t.Fatalf("role rename = %#v", n)
			}
			assertSpan(t, sql, n, tc.body)
			assertVisits(t, n, []ast.Node{n})
			if tc.old == "" {
				assertRestore(t, n, "", true)
			} else {
				restoreString(t, n)
			}
		})
	}
	const membership = `ADMIN MiXeD, "R""é", MiXeD ROLE CURRENT_ROLE, CURRENT_USER IN ROLE SESSION_USER, public IN GROUP "public", "CURRENT_USER"`
	for _, tc := range []struct {
		name, head, number string
		group, role, rich  bool
		sysid              int64
	}{
		{name: "create group empty", head: `CREATE GROUP "G""é"`, group: true},
		{name: "create group with empty", head: "CREATE GROUP MiXeD WITH", group: true},
		{name: "create role control", head: "CREATE ROLE MiXeD", role: true},
		{name: "create user control", head: "CREATE USER MiXeD"},
		{name: "create group all residual options", head: "CREATE GROUP MiXeD WITH", group: true, rich: true, number: "9223372036854775807", sysid: 9223372036854775807},
		{name: "create role all residual options", head: "CREATE ROLE MiXeD", role: true, rich: true, number: "0"},
		{name: "create user all residual options", head: "CREATE USER MiXeD WITH", rich: true, number: "7", sysid: 7},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.head
			if tc.rich {
				body += " SYSID " + tc.number + " " + membership
			}
			sql := "/*é*/ " + body
			stmt := mustParseOne(t, sql)
			var options *ast.List
			children := []ast.Node{stmt}
			if tc.group {
				n, ok := stmt.(*ast.CreateRoleStmt)
				want := "mixed"
				if tc.name == "create group empty" {
					want = `G"é`
				}
				if !ok || n.StmtType != ast.ROLESTMT_GROUP || n.Role != want {
					t.Fatalf("CREATE GROUP native storage = %#v", stmt)
				}
				options = n.Options
			} else {
				n, ok := stmt.(*ast.CreateUserStmt)
				if !ok || n.IsCreateRole != tc.role || n.IfNotExists || n.TslOptions != nil || n.ResourceOptions != nil || n.PasswordOrLockOptions != nil || n.Role == nil || n.Role.Roletype != int(ast.ROLESPEC_CSTRING) || n.Role.Rolename.Name != "mixed" || n.Role.Span() != loc.InvalidSpan() || len(n.Specs) != 1 || n.Specs[0].User == nil || n.Specs[0].User.Username != "mixed" || n.Specs[0].IsRole != tc.role || n.Specs[0].Role != nil || n.Specs[0].AuthOpt != nil {
					t.Fatalf("CREATE ROLE/USER control storage = %#v", stmt)
				}
				options = n.RoleOptions
				children = append(children, n.Role)
			}
			assertSpan(t, sql, stmt, body)
			if (options != nil) != tc.rich {
				t.Fatalf("create option nilness = %#v", options)
			}
			if tc.rich {
				if len(options.Items) != 5 {
					t.Fatalf("create option count = %d", len(options.Items))
				}
				assertSpan(t, sql, options, "SYSID "+tc.number)
				children = append(children, options)
				for i, want := range []struct {
					key, raw string
					rawRoles []string
					names    []string
					kinds    []ast.RoleSpecType
				}{
					{key: "sysid", raw: "SYSID " + tc.number},
					{"adminmembers", `ADMIN MiXeD, "R""é", MiXeD`, []string{"MiXeD", `"R""é"`, "MiXeD"}, []string{"mixed", `R"é`, "mixed"}, []ast.RoleSpecType{ast.ROLESPEC_CSTRING, ast.ROLESPEC_CSTRING, ast.ROLESPEC_CSTRING}},
					{"rolemembers", "ROLE CURRENT_ROLE, CURRENT_USER", []string{"CURRENT_ROLE", "CURRENT_USER"}, []string{"", ""}, []ast.RoleSpecType{ast.ROLESPEC_CURRENT_ROLE, ast.ROLESPEC_CURRENT_USER}},
					{"addroleto", "IN ROLE SESSION_USER, public", []string{"SESSION_USER", "public"}, []string{"", "public"}, []ast.RoleSpecType{ast.ROLESPEC_SESSION_USER, ast.ROLESPEC_PUBLIC}},
					{"addroleto", `IN GROUP "public", "CURRENT_USER"`, []string{`"public"`, `"CURRENT_USER"`}, []string{"public", "CURRENT_USER"}, []ast.RoleSpecType{ast.ROLESPEC_CSTRING, ast.ROLESPEC_CSTRING}},
				} {
					d := options.Items[i].(*ast.DefElem)
					if d.Defname != want.key || d.Location != -1 || d.Defnamespace != "" || d.Defaction != int(ast.DEFELEM_UNSPEC) || d.Arg == nil {
						t.Fatalf("create option %d = %#v", i, d)
					}
					assertSpan(t, sql, d, want.raw)
					children = append(children, d)
					if i > 0 && (options.Items[i-1] == d || options.Items[i-1].Span().End > d.Span().Start) {
						t.Fatal("option ownership/source order changed")
					}
					if i == 0 {
						value := d.Arg.(*ast.Integer)
						if value.Ival != tc.sysid || value.Span() != loc.InvalidSpan() {
							t.Fatalf("SYSID native/synthetic value = %#v", value)
						}
						children = append(children, value)
						continue
					}
					list := d.Arg.(*ast.List)
					if list == options || len(list.Items) != len(want.rawRoles) || list.Span() != list.Items[0].Span() {
						t.Fatalf("membership list = %#v", list)
					}
					children = append(children, list)
					for j, item := range list.Items {
						role := item.(*ast.RoleSpec)
						assertRole(t, sql, role, want.rawRoles[j], want.names[j], want.kinds[j])
						if j > 0 && (list.Items[j-1] == role || list.Items[j-1].Span().End > role.Span().Start) {
							t.Fatal("role member ownership/source order changed")
						}
						children = append(children, role)
					}
					if i == 1 && list.Items[0] == list.Items[2] {
						t.Fatal("equal role members share a node")
					}
				}
				if options.Items[3] == options.Items[4] || options.Items[3].(*ast.DefElem).Arg == options.Items[4].(*ast.DefElem).Arg {
					t.Fatal("IN ROLE and IN GROUP share construction storage")
				}
			}
			assertVisits(t, stmt, children)
			if tc.group {
				restoreString(t, stmt)
			} else {
				want := `CREATE USER "mixed"`
				if tc.role {
					want = `CREATE ROLE "mixed"`
				}
				if tc.rich {
					want += " SYSID " + tc.number + ` ADMIN "mixed", "R""é", "mixed" ROLE CURRENT_ROLE, CURRENT_USER IN ROLE SESSION_USER, PUBLIC IN ROLE "public", "CURRENT_USER"`
				}
				assertRestore(t, stmt, want, false)
				if got := restoreString(t, stmt); got != want {
					t.Fatalf("CREATE ROLE/USER Restore round trip = %q", got)
				}
			}
		})
	}
	const dropMembers = `MiXeD, "R""é", MiXeD, CURRENT_ROLE, CURRENT_USER, SESSION_USER, public, "public"`
	for _, tc := range []struct {
		name, head   string
		role, exists bool
	}{
		{"drop role", "DROP ROLE ", true, false},
		{"drop role if exists", "DROP ROLE IF EXISTS ", true, true},
		{"drop user", "DROP USER ", false, false},
		{"drop user if exists", "DROP USER IF EXISTS ", false, true},
		{"drop group", "DROP GROUP ", true, false},
		{"drop group if exists", "DROP GROUP IF EXISTS ", true, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.head + dropMembers
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.DropUserStmt)
			if n.IsDropRole != tc.role || n.IfExists != tc.exists || n.UserList == nil || len(n.UserList) != 8 {
				t.Fatalf("drop flags/storage = %#v", n)
			}
			for i, name := range []string{"mixed", `R"é`, "mixed", "", "", "", "public", "public"} {
				u := n.UserList[i]
				if u == nil || u.Username != name || u.Hostname != "" || u.CurrentUser || u.AuthUsername != "" || u.AuthHostname != "" {
					t.Fatalf("drop identity %d = %#v, want %q", i, u, name)
				}
				for j := 0; j < i; j++ {
					if u == n.UserList[j] {
						t.Fatal("drop identities share pointers")
					}
				}
			}
			assertSpan(t, sql, n, body)
			assertVisits(t, n, []ast.Node{n})
			want := "DROP USER "
			if tc.role {
				want = "DROP ROLE "
			}
			if tc.exists {
				want += "IF EXISTS "
			}
			want += `"mixed", "R""é", "mixed", "", "", "", "public", "public"`
			assertRestore(t, n, want, false)
			// Legacy projection restores empty names that the lexer rejects.
			if reparsed, err := pgparser.New().ParseOneStmt(want); reparsed != nil || err == nil || !strings.Contains(err.Error(), "zero-length delimited identifier") {
				t.Fatalf("legacy empty drop-name reparse = %T/%v", reparsed, err)
			}
		})
	}
	for _, tc := range []struct {
		name, target, value, verb string
		kind                      ast.RoleSpecType
		action                    int
	}{
		{"alter group add", "CURRENT_USER", "", "ADD", ast.ROLESPEC_CURRENT_USER, 1},
		{"alter group drop", `"G""é"`, `G"é`, "DROP", ast.ROLESPEC_CSTRING, -1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "ALTER GROUP " + tc.target + " " + tc.verb + ` USER MiXeD, "R""é", MiXeD`
			sql := "/*é*/ " + body
			n := mustParseOne(t, sql).(*ast.AlterRoleStmt)
			assertSpan(t, sql, n, body)
			assertRole(t, sql, n.Role, tc.target, tc.value, tc.kind)
			if n.Action != tc.action || n.Options == nil || n.Options.Span() != loc.InvalidSpan() || len(n.Options.Items) != 1 {
				t.Fatalf("ALTER GROUP action/options = %#v", n)
			}
			d := n.Options.Items[0].(*ast.DefElem)
			if d.Defname != "rolemembers" || d.Defnamespace != "" || d.Defaction != 0 || d.Location != -1 || d.Span() != loc.InvalidSpan() {
				t.Fatalf("synthetic ALTER GROUP option = %#v", d)
			}
			list := d.Arg.(*ast.List)
			if list == n.Options || len(list.Items) != 3 || list.Span() != list.Items[0].Span() || list.Items[0] == list.Items[2] {
				t.Fatalf("ALTER GROUP member ownership = %#v", list)
			}
			children := []ast.Node{n, n.Role, n.Options, d, list}
			for i, raw := range []string{"MiXeD", `"R""é"`, "MiXeD"} {
				name := "mixed"
				if i == 1 {
					name = `R"é`
				}
				assertRole(t, sql, list.Items[i].(*ast.RoleSpec), raw, name, ast.ROLESPEC_CSTRING)
				if i > 0 && list.Items[i-1].Span().End > list.Items[i].Span().Start {
					t.Fatal("ALTER GROUP member source order changed")
				}
				children = append(children, list.Items[i])
			}
			assertVisits(t, n, children)
			if got := restoreString(t, n); got != "ALTER GROUP "+tc.target+" "+tc.verb+` USER "mixed", "R""é", "mixed"` {
				t.Fatalf("ALTER GROUP Restore = %q", got)
			}
		})
	}
	for _, tc := range []struct{ name, body string }{
		{"Visitor create group", "CREATE GROUP g SYSID 7 ADMIN a,b"},
		{"Visitor create role", "CREATE ROLE r SYSID 7 ADMIN a,b"},
		{"Visitor create user", "CREATE USER u SYSID 7 ADMIN a,b"},
		{"Visitor alter group", "ALTER GROUP g ADD USER a,b"},
		{"Visitor rename", "ALTER ROLE r RENAME TO s"},
		{"Visitor drop", "DROP ROLE a,b"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.body)
			copy := reflect.New(reflect.TypeOf(stmt).Elem())
			copy.Elem().Set(reflect.ValueOf(stmt).Elem())
			outer := copy.Interface().(ast.Node)
			if got, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == stmt {
					return outer
				}
				return node
			}}); !ok || got != outer || outer == stmt {
				t.Fatal("same-type outer replacement lost")
			}
			var options **ast.List
			var target **ast.RoleSpec
			switch n := stmt.(type) {
			case *ast.CreateRoleStmt:
				options = &n.Options
			case *ast.CreateUserStmt:
				options, target = &n.RoleOptions, &n.Role
			case *ast.AlterRoleStmt:
				options, target = &n.Options, &n.Role
			}
			if target != nil {
				old := *target
				replacement := &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CSTRING), Rolename: lex.Ident{Name: "rewritten"}}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == old {
						return replacement
					}
					return node
				}}); !ok || *target != replacement || old.Rolename.Name == "rewritten" {
					t.Fatal("typed role slot writeback changed")
				}
				if n, ok := stmt.(*ast.CreateUserStmt); ok && n.Specs[0].User.Username == "rewritten" {
					t.Fatal("Visitor unexpectedly synchronized legacy identity projection")
				}
				for _, invalid := range []ast.Node{&ast.String{Str: "wrong role"}, (*ast.RoleSpec)(nil)} {
					if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
						if node == replacement {
							return invalid
						}
						return node
					}}); ok || *target != replacement {
						t.Fatal("typed role slot accepted incompatible replacement")
					}
				}
			}
			if options == nil {
				return
			}
			old := *options
			replacement := &ast.List{Items: append([]ast.Node(nil), old.Items...)}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == old {
					return replacement
				}
				return node
			}}); !ok || *options != replacement {
				t.Fatal("typed options list writeback lost")
			}
			for i, child := range old.Items {
				if replacement.Items[i] != child {
					t.Fatal("options replacement copied a child")
				}
			}
			for _, invalid := range []ast.Node{&ast.String{Str: "wrong options"}, (*ast.List)(nil)} {
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == replacement {
						return invalid
					}
					return node
				}}); ok || *options != replacement {
					t.Fatal("typed options list accepted incompatible replacement")
				}
			}
			index := len(replacement.Items) - 1
			oldDef := replacement.Items[index].(*ast.DefElem)
			def := *oldDef
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == oldDef {
					return &def
				}
				return node
			}}); !ok || replacement.Items[index] != &def || old.Items[index] != oldDef {
				t.Fatal("DefElem list slot writeback/ownership changed")
			}
			members := def.Arg.(*ast.List)
			newMembers := &ast.List{Items: append([]ast.Node(nil), members.Items...)}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == members {
					return newMembers
				}
				return node
			}}); !ok || def.Arg != newMembers || oldDef.Arg != members {
				t.Fatal("membership argument writeback changed")
			}
			first := newMembers.Items[0]
			role := &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CSTRING), Rolename: lex.Ident{Name: "member"}}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if node == first {
					return role
				}
				return node
			}}); !ok || newMembers.Items[0] != role || members.Items[0] != first || newMembers.Items[1] != members.Items[1] {
				t.Fatal("member slot writeback/ownership changed")
			}
			for _, invalid := range []ast.Node{&ast.String{Str: "wrong member"}, (*ast.RoleSpec)(nil)} {
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == role {
						return invalid
					}
					return node
				}}); ok || newMembers.Items[0] != role {
					t.Fatal("member rejection changed")
				}
			}
			visitedLater, leftParent := false, false
			if _, ok := stmt.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					visitedLater = visitedLater || node == newMembers.Items[1]
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) {
					leftParent = leftParent || node == stmt
					return node, node != role
				},
			}); ok || visitedLater || leftParent {
				t.Fatal("child Leave rejection did not stop traversal")
			}
			if len(replacement.Items) == 2 {
				d := replacement.Items[0].(*ast.DefElem)
				oldValue := d.Arg
				value := &ast.Integer{Ival: 9}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == oldValue {
						return value
					}
					return node
				}}); !ok || d.Arg != value || oldValue.(*ast.Integer).Ival != 7 {
					t.Fatal("SYSID argument writeback changed")
				}
			}
			if n, ok := stmt.(*ast.CreateUserStmt); ok {
				keyword := "CREATE USER "
				if n.IsCreateRole {
					keyword = "CREATE ROLE "
				}
				assertRestore(t, stmt, keyword+`"rewritten" SYSID 9 ADMIN "member", "b"`, false)
			} else if _, ok := stmt.(*ast.CreateRoleStmt); ok {
				assertRestore(t, stmt, `CREATE GROUP "g" SYSID 9 ADMIN "member", "b"`, false)
			} else {
				assertRestore(t, stmt, `ALTER GROUP "rewritten" ADD USER "member", "b"`, false)
			}
		})
	}
	for _, tc := range []struct{ name, body, semantic string }{
		{"diagnostic rename role", "ALTER ROLE r RENAME TO )", ""},
		{"diagnostic rename user", "ALTER USER u RENAME TO )", ""},
		{"diagnostic role identity", "DROP ROLE )", ""},
		{"diagnostic create group", "CREATE GROUP )", ""},
		{"diagnostic sysid", "CREATE GROUP g SYSID )", ""},
		{"diagnostic admin members", "CREATE ROLE r ADMIN )", ""},
		{"diagnostic role members", "CREATE USER u ROLE )", ""},
		{"diagnostic in role", "CREATE GROUP g IN ROLE )", ""},
		{"diagnostic in group", "CREATE GROUP g IN GROUP )", ""},
		{"diagnostic drop if exists", "DROP GROUP IF EXISTS )", ""},
		{"diagnostic alter group add", "ALTER GROUP g ADD USER )", ""},
		{"diagnostic alter group drop", "ALTER GROUP g DROP USER )", ""},
		{"diagnostic unknown option", "CREATE GROUP g WITH unknown_option", `unrecognized role option "unknown_option"`},
		{"diagnostic unencrypted password", "CREATE GROUP g UNENCRYPTED PASSWORD 'x'", "UNENCRYPTED PASSWORD is no longer supported"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			type retained struct {
				stmt         ast.StmtNode
				nodes        []ast.Node
				spans        []loc.Span
				values       []any
				pointers     []any
				restored     string
				restoreError string
			}
			valueOf := func(node ast.Node) any {
				switch n := node.(type) {
				case *ast.List:
					return append([]ast.Node(nil), n.Items...)
				case *ast.CreateUserStmt:
					copy := *n
					copy.Specs = make([]*ast.UserSpec, len(n.Specs))
					for i, spec := range n.Specs {
						s, u := *spec, *spec.User
						s.User = &u
						copy.Specs[i] = &s
					}
					return copy
				case *ast.DropUserStmt:
					copy := *n
					copy.UserList = append(copy.UserList[:0:0], n.UserList...)
					for i, user := range n.UserList {
						u := *user
						copy.UserList[i] = &u
					}
					return copy
				default:
					return reflect.ValueOf(node).Elem().Interface()
				}
			}
			extraPointers := func(stmt ast.StmtNode) []any {
				var pointers []any
				switch n := stmt.(type) {
				case *ast.CreateUserStmt:
					for _, spec := range n.Specs {
						pointers = append(pointers, spec, spec.User)
					}
				case *ast.DropUserStmt:
					for _, user := range n.UserList {
						pointers = append(pointers, user)
					}
				}
				return pointers
			}
			var saved []retained
			owned := make(map[any]bool)
			bodies := []string{
				`CREATE GROUP "G""é" SYSID 7 ADMIN a,a IN GROUP CURRENT_ROLE, "public"`,
				`CREATE ROLE "R""é" SYSID 0 ROLE CURRENT_USER, CURRENT_USER`,
				`CREATE USER "U""é" SYSID 7 IN ROLE SESSION_USER, public`,
				`ALTER ROLE CURRENT_USER RENAME TO "N""é"`,
				"DROP GROUP IF EXISTS " + dropMembers,
				`ALTER GROUP CURRENT_ROLE DROP USER a,a,"R""é"`,
			}
			for _, body := range bodies {
				stmt, err := p.ParseOneStmt("/*é*/ " + body)
				if err != nil {
					t.Fatal(err)
				}
				snapshot := retained{stmt: stmt, pointers: extraPointers(stmt)}
				if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if owned[node] {
						t.Fatalf("successful parses share %T", node)
					}
					owned[node] = true
					snapshot.nodes = append(snapshot.nodes, node)
					snapshot.spans = append(snapshot.spans, node.Span())
					snapshot.values = append(snapshot.values, valueOf(node))
					return node
				}}); !ok {
					t.Fatal("retained role tree traversal failed")
				}
				for _, pointer := range snapshot.pointers {
					if owned[pointer] {
						t.Fatal("successful parses share legacy identity storage")
					}
					owned[pointer] = true
				}
				var out strings.Builder
				if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
					snapshot.restoreError = err.Error()
				}
				snapshot.restored = out.String()
				saved = append(saved, snapshot)
			}
			invalid := "/*é*/\n" + tc.body
			stmt, err := p.ParseOneStmt(invalid)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) {
				t.Fatalf("role failure = %T/%v", stmt, err)
			}
			if tc.semantic == "" {
				wantSpan := loc.Span{Start: loc.ByteOffset(len(invalid) - 1), End: loc.ByteOffset(len(invalid))}
				if parseErr.Position != len(invalid) || parseErr.Span != wantSpan || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
					t.Fatalf("role syntax diagnostic = %#v", parseErr)
				}
				if raw, sliceErr := parseErr.Span.Slice(invalid); sliceErr != nil || raw != ")" {
					t.Fatalf("failure source span = %q/%v", raw, sliceErr)
				}
			} else {
				wantSpan := loc.Span{Start: 27, End: 41}
				wantMessage := tc.semantic + ` at line 2 near "WITH unknown_option"`
				if tc.semantic == "UNENCRYPTED PASSWORD is no longer supported" {
					wantSpan = loc.Span{Start: 43, End: 46}
					wantMessage = tc.semantic + ` at line 2 near "UNENCRYPTED PASSWORD 'x'"`
				}
				if parseErr.Message != wantMessage || parseErr.Position != int(wantSpan.End) || parseErr.Span != wantSpan {
					t.Fatalf("role semantic diagnostic = %#v, want %q/%v", parseErr, wantMessage, wantSpan)
				}
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message {
				t.Fatalf("structured role diagnostic = %#v", diagnostics)
			}
			for _, body := range bodies {
				fresh, err := p.ParseOneStmt("/*é*/ " + body)
				if err != nil {
					t.Fatal(err)
				}
				if _, ok := fresh.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if owned[node] {
						t.Fatalf("post-failure parse reused retained %T", node)
					}
					owned[node] = true
					return node
				}}); !ok {
					t.Fatal("post-failure role traversal failed")
				}
				for _, pointer := range extraPointers(fresh) {
					if owned[pointer] {
						t.Fatal("post-failure parse reused legacy identity storage")
					}
					owned[pointer] = true
				}
			}
			for _, snapshot := range saved {
				i := 0
				if got, ok := snapshot.stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if i >= len(snapshot.nodes) || node != snapshot.nodes[i] || node.Span() != snapshot.spans[i] || !reflect.DeepEqual(valueOf(node), snapshot.values[i]) {
						t.Fatalf("reuse changed retained %T pointer/span/value/order at %d", node, i)
					}
					if list, ok := node.(*ast.List); ok {
						want := snapshot.values[i].([]ast.Node)
						if (list.Items == nil) != (want == nil) || len(list.Items) != len(want) {
							t.Fatal("reuse changed retained list nilness/count")
						}
						for j := range want {
							if list.Items[j] != want[j] {
								t.Fatal("reuse changed retained list child pointer")
							}
						}
					}
					i++
					return node
				}}); !ok || got != snapshot.stmt || i != len(snapshot.nodes) {
					t.Fatal("reuse changed retained tree shape")
				}
				pointers := extraPointers(snapshot.stmt)
				if len(pointers) != len(snapshot.pointers) {
					t.Fatal("reuse changed retained legacy projection size")
				}
				for i := range pointers {
					if pointers[i] != snapshot.pointers[i] {
						t.Fatal("reuse changed retained legacy identity pointer")
					}
				}
				var out strings.Builder
				err := snapshot.stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
				message := ""
				if err != nil {
					message = err.Error()
				}
				if out.String() != snapshot.restored || message != snapshot.restoreError {
					t.Fatalf("reuse changed retained Restore = %q/%v", out.String(), err)
				}
			}
		})
	}
}

func TestConfigurationScopeConstructionAlignment(t *testing.T) {
	spanFor := func(t *testing.T, sql, raw string) loc.Span {
		t.Helper()
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q in %q", raw, sql)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	identFor := func(t *testing.T, sql, name, raw string) lex.Ident {
		t.Helper()
		quote := lex.QuoteUnquoted
		if strings.HasPrefix(raw, `"`) {
			quote = lex.QuoteDouble
		}
		return lex.Ident{Name: name, Raw: raw, Quote: quote, Span: spanFor(t, sql, raw)}
	}
	parts := func(t *testing.T, stmt ast.StmtNode) (*ast.RoleSpec, ast.Node) {
		t.Helper()
		switch n := stmt.(type) {
		case *ast.AlterRoleSetStmt:
			return n.Role, n.Setstmt
		case *ast.AlterDatabaseSetStmt:
			return nil, n.Setstmt
		case *ast.AlterSystemStmt:
			return nil, n.Setstmt
		default:
			t.Fatalf("configuration wrapper = %T", stmt)
			return nil, nil
		}
	}
	type argCase struct {
		raw  string
		node ast.Node
	}
	type setCase struct {
		name, clause, raw, parameter, restored string
		kind                                   ast.VariableSetKind
		args                                   []argCase
	}
	clauses := []setCase{
		{name: "string values and duplicates", clause: "SET search_path TO 'Äpp', public, 'Äpp'", raw: "search_path TO 'Äpp', public, 'Äpp'", parameter: "search_path", kind: ast.VAR_SET_VALUE, restored: `SET "search_path" TO 'Äpp', 'public', 'Äpp'`, args: []argCase{
			{raw: "'Äpp'", node: ast.NewValueExpr("Äpp")}, {raw: "public", node: ast.NewValueExpr("public")}, {raw: "'Äpp'", node: ast.NewValueExpr("Äpp")},
		}},
		{name: "equals numeric and boolean string", clause: "SET work_mem = -1, +2.5, true", raw: "work_mem = -1, +2.5, true", parameter: "work_mem", kind: ast.VAR_SET_VALUE, restored: `SET "work_mem" TO -1, 2.5, 'true'`, args: []argCase{
			{raw: "-1", node: &ast.Integer{Ival: -1}}, {raw: "+2.5", node: &ast.Float{Fval: "2.5"}}, {raw: "true", node: ast.NewValueExpr("true")},
		}},
		{name: "default", clause: "SET work_mem TO DEFAULT", raw: "work_mem TO DEFAULT", parameter: "work_mem", kind: ast.VAR_SET_DEFAULT, restored: `SET "work_mem" TO DEFAULT`},
		{name: "from current", clause: "SET work_mem FROM CURRENT", raw: "work_mem FROM CURRENT", parameter: "work_mem", kind: ast.VAR_SET_CURRENT, restored: `SET "work_mem" FROM CURRENT`},
		{name: "reset", clause: "RESET work_mem", raw: "work_mem", parameter: "work_mem", kind: ast.VAR_RESET, restored: `RESET "work_mem"`},
		{name: "reset all", clause: "RESET ALL", raw: "ALL", kind: ast.VAR_RESET_ALL, restored: "RESET ALL"},
		{name: "synthetic schema value", clause: "SET SCHEMA 'Äpp'", raw: "SCHEMA 'Äpp'", parameter: "search_path", kind: ast.VAR_SET_VALUE, restored: `SET "search_path" TO 'Äpp'`, args: []argCase{
			{node: ast.NewValueExpr("Äpp")},
		}},
	}
	systemClauses := []setCase{clauses[0], clauses[1], clauses[2],
		{name: "equals default", clause: "SET work_mem = DEFAULT", raw: "work_mem = DEFAULT", parameter: "work_mem", kind: ast.VAR_SET_DEFAULT, restored: `SET "work_mem" TO DEFAULT`},
		clauses[4], clauses[5],
	}
	for _, form := range []struct {
		name, prefix     string
		all, inDatabase  bool
		database, system bool
	}{
		{name: "role", prefix: `ALTER ROLE "Rö""le" `},
		{name: "role in database", prefix: `ALTER ROLE "Rö""le" IN DATABASE "Dä""b" `, inDatabase: true},
		{name: "role all", prefix: "ALTER ROLE ALL ", all: true},
		{name: "role all in database", prefix: `ALTER ROLE ALL IN DATABASE "Dä""b" `, all: true, inDatabase: true},
		{name: "user", prefix: `ALTER USER "Rö""le" `},
		{name: "user in database", prefix: `ALTER USER "Rö""le" IN DATABASE "Dä""b" `, inDatabase: true},
		{name: "user all", prefix: "ALTER USER ALL ", all: true},
		{name: "user all in database", prefix: `ALTER USER ALL IN DATABASE "Dä""b" `, all: true, inDatabase: true},
		{name: "database", prefix: `ALTER DATABASE "Dä""b" `, database: true},
		{name: "system", prefix: "ALTER SYSTEM ", system: true},
	} {
		cases := clauses
		if form.system {
			cases = systemClauses
		}
		for _, tc := range cases {
			t.Run(form.name+" "+tc.name, func(t *testing.T) {
				body := form.prefix + tc.clause
				sql := "/*é*/ " + body
				p := pgparser.New()
				stmt, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				role, child := parts(t, stmt)
				switch n := stmt.(type) {
				case *ast.AlterRoleSetStmt:
					if form.database || form.system || (role == nil) != form.all {
						t.Fatalf("role wrapper = %#v", n)
					}
					wantDatabase := ""
					if form.inDatabase {
						wantDatabase = `Dä"b`
					}
					if n.Database != wantDatabase {
						t.Fatalf("role database = %q, want %q", n.Database, wantDatabase)
					}
				case *ast.AlterDatabaseSetStmt:
					if !form.database || n.Dbname != identFor(t, sql, `Dä"b`, `"Dä""b"`) {
						t.Fatalf("database wrapper = %#v", n)
					}
				case *ast.AlterSystemStmt:
					if !form.system {
						t.Fatalf("system wrapper = %#v", n)
					}
				}
				if role != nil && (role.Roletype != int(ast.ROLESPEC_CSTRING) || role.Location != 0 || role.Rolename != identFor(t, sql, `Rö"le`, `"Rö""le"`) || role.Span() != spanFor(t, sql, `"Rö""le"`)) {
					t.Fatalf("role identity = %#v", role)
				}
				set, ok := child.(*ast.VariableSetStmt)
				if !ok || set == nil {
					t.Fatalf("configuration child = %T", child)
				}
				if set.Kind != tc.kind || set.Name != tc.parameter || set.IsLocal || set.Text() != "" || (set.Args == nil) != (tc.args == nil) {
					t.Fatalf("SET fields/defaults = %#v", set)
				}
				// The suffix distinguishes RESET ALL from an earlier ROLE/USER ALL.
				childSpan := loc.Span{Start: loc.ByteOffset(len(sql) - len(tc.raw)), End: loc.ByteOffset(len(sql))}
				if stmt.Span() != spanFor(t, sql, body) || set.Span() != childSpan {
					t.Fatalf("root/child spans = %v/%v", stmt.Span(), set.Span())
				}
				wantOrder := []ast.Node{stmt}
				if role != nil {
					wantOrder = append(wantOrder, role)
				}
				wantOrder = append(wantOrder, set)
				var originalItems []ast.Node
				if set.Args != nil {
					if len(set.Args.Items) != len(tc.args) {
						t.Fatalf("SET argument count = %d, want %d", len(set.Args.Items), len(tc.args))
					}
					originalItems = append([]ast.Node(nil), set.Args.Items...)
					wantOrder = append(wantOrder, set.Args)
					cursor := int(set.Span().Start)
					firstSpan := loc.InvalidSpan()
					for i, arg := range tc.args {
						item := set.Args.Items[i]
						wantSpan := loc.InvalidSpan()
						if arg.raw != "" {
							offset := strings.Index(sql[cursor:], arg.raw)
							if offset < 0 {
								t.Fatalf("missing argument source %q", arg.raw)
							}
							start := cursor + offset
							wantSpan = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(arg.raw))}
							cursor = int(wantSpan.End)
						}
						if i == 0 {
							firstSpan = wantSpan
						}
						if item == nil || item.Span() != wantSpan {
							t.Fatalf("argument %d = %#v, want span %v", i, item, wantSpan)
						}
						wantOrder = append(wantOrder, item)
						switch want := arg.node.(type) {
						case *ast.LiteralExpr:
							got, ok := item.(*ast.LiteralExpr)
							if !ok || got.Kind != pkast.LiteralString || got.Raw != "" || got.Value != want.Value || got.GetValue() != want.GetValue() {
								t.Fatalf("string argument %d = %#v", i, item)
							}
						default:
							constant, ok := item.(*ast.A_Const)
							if !ok || constant.Isnull || constant.Location != 0 || constant.Val == nil || constant.Val.Span() != wantSpan {
								t.Fatalf("numeric argument %d = %#v", i, item)
							}
							switch want := arg.node.(type) {
							case *ast.Integer:
								if got, ok := constant.Val.(*ast.Integer); !ok || got.Ival != want.Ival {
									t.Fatalf("integer value = %#v", constant.Val)
								}
							case *ast.Float:
								if got, ok := constant.Val.(*ast.Float); !ok || got.Fval != want.Fval {
									t.Fatalf("float value = %#v", constant.Val)
								}
							}
							wantOrder = append(wantOrder, constant.Val)
						}
					}
					// Lists retain the first source span; schema children remain synthetic.
					if set.Args.Span() != firstSpan || len(originalItems) == 3 && originalItems[0] == originalItems[2] {
						t.Fatalf("argument ownership/list span = %#v/%v", originalItems, set.Args.Span())
					}
				}
				var entered []ast.Node
				got, ok := stmt.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
					leave: func(node ast.Node) (ast.Node, bool) { return node, true },
				})
				if !ok || got != stmt || len(entered) != len(wantOrder) {
					t.Fatalf("Visitor root/order = %T/%#v, want %#v", got, entered, wantOrder)
				}
				for i := range entered {
					if entered[i] != wantOrder[i] {
						t.Fatalf("Visitor pointer %d = %T, want %T", i, entered[i], wantOrder[i])
					}
				}
				if form.system {
					var out strings.Builder
					if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); !errors.Is(err, ast.ErrUnsupportedRestore) || out.Len() != 0 {
						t.Fatalf("wrapper Restore = %q/%v", out.String(), err)
					}
				} else if got, want := restoreString(t, stmt), strings.Replace(form.prefix, "ALTER USER ", "ALTER ROLE ", 1)+tc.restored; got != want {
					t.Fatalf("wrapper Restore = %q, want %q", got, want)
				}
				if restored := restoreString(t, set); restored != tc.restored {
					t.Fatalf("child Restore = %q, want %q", restored, tc.restored)
				}
				rootSpan, rootText, childBefore := stmt.Span(), stmt.Text(), *set
				later, err := p.ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				laterRole, laterChild := parts(t, later)
				_, retainedChild := parts(t, stmt)
				if later == stmt || laterChild == child || retainedChild != child || role != nil && laterRole == role || stmt.Span() != rootSpan || stmt.Text() != rootText || !reflect.DeepEqual(*set, childBefore) || restoreString(t, set) != tc.restored {
					t.Fatal("parser reuse changed or shared a retained wrapper/child")
				}
				if set.Args != nil {
					fresh := laterChild.(*ast.VariableSetStmt).Args
					if fresh == nil || fresh == set.Args || len(fresh.Items) != len(originalItems) {
						t.Fatal("independent parses share the argument list")
					}
					for i, item := range originalItems {
						if set.Args.Items[i] != item || fresh.Items[i] == item {
							t.Fatalf("retained argument pointer %d changed or was shared", i)
						}
					}
				}
			})
		}
	}
	for _, tc := range []struct {
		name, prefix, raw, roleName, database string
		roleType                              ast.RoleSpecType
		databaseIdent                         bool
	}{
		{name: "folded role identity", prefix: "ALTER ROLE MiXeD ", raw: "MiXeD", roleName: "mixed", roleType: ast.ROLESPEC_CSTRING},
		{name: "public role identity", prefix: "ALTER ROLE public ", raw: "public", roleName: "public", roleType: ast.ROLESPEC_PUBLIC},
		{name: "quoted public identity", prefix: `ALTER ROLE "public" `, raw: `"public"`, roleName: "public", roleType: ast.ROLESPEC_CSTRING},
		{name: "current role identity", prefix: "ALTER ROLE CURRENT_ROLE ", raw: "CURRENT_ROLE", roleType: ast.ROLESPEC_CURRENT_ROLE},
		{name: "current user database identity", prefix: "ALTER USER CURRENT_USER IN DATABASE MiXeD ", raw: "CURRENT_USER", database: "mixed", roleType: ast.ROLESPEC_CURRENT_USER},
		{name: "session user database identity", prefix: `ALTER USER SESSION_USER IN DATABASE "Dä""b" `, raw: "SESSION_USER", database: `Dä"b`, roleType: ast.ROLESPEC_SESSION_USER},
		{name: "quoted user database identity", prefix: `ALTER USER "Ré""ader" IN DATABASE "Dä""b" `, raw: `"Ré""ader"`, roleName: `Ré"ader`, database: `Dä"b`, roleType: ast.ROLESPEC_CSTRING},
		{name: "folded database identity", prefix: "ALTER DATABASE MiXeD ", raw: "MiXeD", database: "mixed", databaseIdent: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := tc.prefix + "RESET ALL"
			sql := "/*é*/ " + body
			stmt := mustParseOne(t, sql)
			if stmt.Span() != spanFor(t, sql, body) {
				t.Fatalf("identity root span = %v", stmt.Span())
			}
			if tc.databaseIdent {
				n, ok := stmt.(*ast.AlterDatabaseSetStmt)
				if !ok || n.Dbname != identFor(t, sql, tc.database, tc.raw) {
					t.Fatalf("database identity = %#v", stmt)
				}
			} else {
				n := stmt.(*ast.AlterRoleSetStmt)
				wantName := lex.Ident{}
				if tc.roleName != "" {
					wantName = identFor(t, sql, tc.roleName, tc.raw)
				}
				if n.Database != tc.database || n.Role == nil || n.Role.Roletype != int(tc.roleType) || n.Role.Location != 0 || n.Role.Rolename != wantName || n.Role.Span() != spanFor(t, sql, tc.raw) {
					t.Fatalf("special role identity = %#v", n)
				}
			}
			_, child := parts(t, stmt)
			set, ok := child.(*ast.VariableSetStmt)
			if !ok || set.Kind != ast.VAR_RESET_ALL || set.Name != "" || set.Args != nil || set.IsLocal || set.Span() != spanFor(t, sql, "ALL") {
				t.Fatalf("identity RESET child = %#v", child)
			}
		})
	}
	for _, scope := range []struct{ name, prefix string }{
		{name: "role", prefix: "ALTER ROLE r IN DATABASE db "},
		{name: "database", prefix: "ALTER DATABASE db "},
		{name: "system", prefix: "ALTER SYSTEM "},
	} {
		t.Run(scope.name+" Visitor replacements", func(t *testing.T) {
			n := mustParseOne(t, scope.prefix+"SET work_mem TO 'old'")
			role, child := parts(t, n)
			set := child.(*ast.VariableSetStmt)
			span, text := n.Span(), n.Text()
			if role != nil {
				want := mustParseOne(t, "ALTER ROLE replacement RESET ALL").(*ast.AlterRoleSetStmt).Role
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == role {
						return want, true
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.(*ast.AlterRoleSetStmt).Role != want {
					t.Fatal("role Visitor pointer writeback lost")
				}
			}
			args := mustParseOne(t, "SET work_mem TO 'first', 'second'").(*ast.VariableSetStmt).Args
			oldArgs := set.Args
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == oldArgs {
					return args, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || set.Args != args {
				t.Fatal("argument-list Visitor pointer writeback lost")
			}
			oldLiteral, literal := args.Items[0], ast.NewValueExpr("changed")
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == oldLiteral {
					return literal, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || args.Items[0] != literal || oldLiteral.(ast.ValueExpr).GetValue() != "first" {
				t.Fatal("literal Visitor pointer writeback or detached value lost")
			}
			want := mustParseOne(t, "SET work_mem TO -3").(*ast.VariableSetStmt)
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return want, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("SET child Visitor replacement rejected")
			}
			_, current := parts(t, n)
			if current != want || n.Span() != span || n.Text() != text || restoreString(t, set) != `SET "work_mem" TO 'changed', 'second'` {
				t.Fatal("child writeback changed wrapper metadata or detached SET")
			}
			constant := want.Args.Items[0].(*ast.A_Const)
			oldValue, value := constant.Val, &ast.Integer{Ival: 9}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == oldValue {
					return value, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || constant.Val != value || oldValue.(*ast.Integer).Ival != -3 || restoreString(t, want) != `SET "work_mem" TO 9` {
				t.Fatal("native numeric Visitor writeback lost")
			}
			replacement := mustParseOne(t, scope.prefix+"RESET ALL")
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == n {
					return replacement, false
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			_, retained := parts(t, n)
			if !ok || got != replacement || retained != want {
				t.Fatal("concrete wrapper Visitor replacement lost")
			}
		})
		t.Run(scope.name+" Visitor rejection and skip", func(t *testing.T) {
			n := mustParseOne(t, scope.prefix+"SET work_mem TO 'old'")
			role, child := parts(t, n)
			set := child.(*ast.VariableSetStmt)
			var nilSet *ast.VariableSetStmt
			var nilRoot ast.Node
			switch n.(type) {
			case *ast.AlterRoleSetStmt:
				nilRoot = (*ast.AlterRoleSetStmt)(nil)
			case *ast.AlterDatabaseSetStmt:
				nilRoot = (*ast.AlterDatabaseSetStmt)(nil)
			case *ast.AlterSystemStmt:
				nilRoot = (*ast.AlterSystemStmt)(nil)
			}
			for _, bad := range []ast.Node{nil, nilRoot, &ast.String{Str: "wrong root"}} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == n {
						return bad, true
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); ok {
					t.Fatalf("invalid root replacement %T accepted", bad)
				}
			}
			for _, bad := range []ast.Node{nil, nilSet} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
					if node == child {
						return bad, true
					}
					return node, true
				}}); ok {
					t.Fatalf("nil child replacement %T accepted", bad)
				}
			}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != child }}); ok {
				t.Fatal("child Visitor failure was ignored")
			}
			for _, target := range []ast.Node{role, set.Args} {
				if !ast.NodePresent(target) {
					continue
				}
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
					if node == target {
						return &ast.String{Str: "wrong typed child"}, true
					}
					return node, true
				}}); ok {
					t.Fatalf("wrong concrete child replacement for %T accepted", target)
				}
			}
			currentRole, currentChild := parts(t, n)
			if currentRole != role || currentChild != child || restoreString(t, set) != `SET "work_mem" TO 'old'` {
				t.Fatal("rejected replacement changed retained children")
			}
			entered, left := 0, 0
			if got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }}); !ok || got != n || entered != 1 || left != 1 {
				t.Fatal("root skip did not bypass all children")
			}
			// Setstmt is a Node slot; successful Leave may change its concrete type.
			alternative := &ast.String{Str: "preserved Node contract"}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == child {
					return alternative, true
				}
				return node, true
			}}); !ok {
				t.Fatal("existing Setstmt Node replacement contract narrowed")
			}
			_, currentChild = parts(t, n)
			if currentChild != alternative {
				t.Fatal("Node child replacement pointer lost")
			}
		})
	}
	t.Run("diagnostics and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		retained, err := p.ParseOneStmt(`/*é*/ ALTER USER "Rö""le" IN DATABASE "Dä""b" SET SCHEMA 'Äpp'`)
		if err != nil {
			t.Fatal(err)
		}
		role, child := parts(t, retained)
		set := child.(*ast.VariableSetStmt)
		args, literal := set.Args, set.Args.Items[0]
		span, text, roleBefore := retained.Span(), retained.Text(), *role
		for _, body := range []string{
			"ALTER ROLE r SET work_mem TO ;",
			"ALTER ROLE r IN DATABASE db SET work_mem TO ;",
			"ALTER ROLE ALL SET work_mem TO ;",
			"ALTER ROLE ALL IN DATABASE db SET work_mem TO ;",
			"ALTER USER r SET work_mem TO ;",
			"ALTER USER r IN DATABASE db SET work_mem TO ;",
			"ALTER USER ALL SET work_mem TO ;",
			"ALTER USER ALL IN DATABASE db SET work_mem TO ;",
			"ALTER DATABASE db SET work_mem TO ;",
			"ALTER SYSTEM SET work_mem TO ;",
			"ALTER SYSTEM RESET ;",
		} {
			sql := "/*é*/\n" + body
			if got, err := p.ParseOneStmt(sql); err == nil || got != nil {
				t.Fatalf("incomplete configuration accepted: %q", sql)
			} else {
				diagnostics := pgparser.ParseDiagnostics(err)
				var parseError *pgparser.ParseError
				wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
				if len(diagnostics) != 1 || !errors.As(err, &parseError) {
					t.Fatalf("configuration diagnostics = %#v/%v", diagnostics, err)
				}
				d := diagnostics[0]
				if d.Code != "42000" || !strings.HasPrefix(d.Message, "syntax error at line 2 near ") || d.Span != wantSpan || d.Message != parseError.Message || parseError.Span != wantSpan || parseError.Position != len(sql) {
					t.Fatalf("configuration diagnostic = %#v/%#v", d, parseError)
				}
			}
			fresh, err := p.ParseOneStmt("ALTER SYSTEM RESET ALL")
			if err != nil {
				t.Fatal(err)
			}
			recovered := fresh.(*ast.AlterSystemStmt).Setstmt.(*ast.VariableSetStmt)
			currentRole, currentChild := parts(t, retained)
			if recovered.Kind != ast.VAR_RESET_ALL || recovered.Name != "" || recovered.Args != nil || recovered.IsLocal || currentRole != role || currentChild != child || !reflect.DeepEqual(*role, roleBefore) || retained.Span() != span || retained.Text() != text || set.Args != args || args.Items[0] != literal || args.Span() != loc.InvalidSpan() || literal.Span() != loc.InvalidSpan() || restoreString(t, set) != `SET "search_path" TO 'Äpp'` {
				t.Fatal("success/failure/success reuse changed a retained configuration")
			}
		}
	})
}

func TestConfigurationValueConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(t *testing.T, sql, raw string) loc.Span {
		t.Helper()
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q in %q", raw, sql)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	type argCase struct {
		raw  string
		node ast.Node
	}
	for _, tc := range []struct {
		name, body, parameter, restored string
		kind                            ast.VariableSetKind
		local, syntheticList            bool
		args                            []argCase
	}{
		{name: "generic TO duplicates", body: "SET search_path TO 'Äpp', public, 'Äpp'", parameter: "search_path", kind: ast.VAR_SET_VALUE, restored: `SET "search_path" TO 'Äpp', 'public', 'Äpp'`, args: []argCase{{"'Äpp'", ast.NewValueExpr("Äpp")}, {"public", ast.NewValueExpr("public")}, {"'Äpp'", ast.NewValueExpr("Äpp")}}},
		{name: "generic equals numeric alternatives", body: "SET work_mem = -1, +2.5, true, -3.5, +4, 5, 6.5", parameter: "work_mem", kind: ast.VAR_SET_VALUE, restored: `SET "work_mem" TO -1, 2.5, 'true', -3.5, 4, 5, 6.5`, args: []argCase{{"-1", &ast.Integer{Ival: -1}}, {"+2.5", &ast.Float{Fval: "2.5"}}, {"true", ast.NewValueExpr("true")}, {"-3.5", &ast.Float{Fval: "-3.5"}}, {"+4", &ast.Integer{Ival: 4}}, {"5", &ast.Integer{Ival: 5}}, {"6.5", &ast.Float{Fval: "6.5"}}}},
		{name: "generic TO default", body: `SET "My"."setting" TO DEFAULT`, parameter: "My.setting", kind: ast.VAR_SET_DEFAULT, restored: `SET "My.setting" TO DEFAULT`},
		{name: "generic equals default", body: "SET work_mem = DEFAULT", parameter: "work_mem", kind: ast.VAR_SET_DEFAULT, restored: `SET "work_mem" TO DEFAULT`},
		{name: "from current", body: "SET work_mem FROM CURRENT", parameter: "work_mem", kind: ast.VAR_SET_CURRENT, restored: `SET "work_mem" FROM CURRENT`},
		{name: "LOCAL value", body: "SET LOCAL work_mem TO 1", parameter: "work_mem", kind: ast.VAR_SET_VALUE, local: true, restored: `SET LOCAL "work_mem" TO 1`, args: []argCase{{"1", &ast.Integer{Ival: 1}}}},
		{name: "SESSION value", body: "SET SESSION work_mem TO false", parameter: "work_mem", kind: ast.VAR_SET_VALUE, restored: `SET "work_mem" TO 'false'`, args: []argCase{{"false", ast.NewValueExpr("false")}}},
		{name: "LOCAL default", body: "SET LOCAL ROLE DEFAULT", parameter: "role", kind: ast.VAR_SET_DEFAULT, local: true, restored: `SET LOCAL "role" TO DEFAULT`},
		{name: "timezone string", body: "SET TIME ZONE 'Éurope'", parameter: "timezone", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "timezone" TO 'Éurope'`, args: []argCase{{"'Éurope'", ast.NewValueExpr("Éurope")}}},
		{name: "timezone identifier", body: "SET TIME ZONE UTC", parameter: "timezone", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "timezone" TO 'utc'`, args: []argCase{{"UTC", ast.NewValueExpr("utc")}}},
		{name: "timezone integer", body: "SET TIME ZONE -3", parameter: "timezone", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "timezone" TO -3`, args: []argCase{{"-3", &ast.Integer{Ival: -3}}}},
		{name: "timezone float", body: "SET TIME ZONE +2.5", parameter: "timezone", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "timezone" TO 2.5`, args: []argCase{{"+2.5", &ast.Float{Fval: "2.5"}}}},
		{name: "timezone default", body: "SET TIME ZONE DEFAULT", parameter: "timezone", kind: ast.VAR_SET_DEFAULT, restored: `SET "timezone" TO DEFAULT`},
		{name: "timezone LOCAL sentinel", body: "SET TIME ZONE LOCAL", parameter: "timezone", kind: ast.VAR_SET_DEFAULT, restored: `SET "timezone" TO DEFAULT`},
		{name: "synthetic schema", body: "SET SCHEMA 'Äpp'", parameter: "search_path", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "search_path" TO 'Äpp'`, args: []argCase{{"", ast.NewValueExpr("Äpp")}}},
		{name: "names value", body: "SET NAMES 'UTF8'", parameter: "client_encoding", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "client_encoding" TO 'UTF8'`, args: []argCase{{"", ast.NewValueExpr("UTF8")}}},
		{name: "names default", body: "SET NAMES DEFAULT", parameter: "client_encoding", kind: ast.VAR_SET_DEFAULT, restored: `SET "client_encoding" TO DEFAULT`},
		{name: "names omitted", body: "SET NAMES", parameter: "client_encoding", kind: ast.VAR_SET_DEFAULT, restored: `SET "client_encoding" TO DEFAULT`},
		{name: "names empty value", body: "SET NAMES ''", parameter: "client_encoding", kind: ast.VAR_SET_DEFAULT, restored: `SET "client_encoding" TO DEFAULT`},
		{name: "role word", body: "SET ROLE NONE", parameter: "role", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "role" TO 'none'`, args: []argCase{{"", ast.NewValueExpr("none")}}},
		{name: "role quoted string", body: "SET ROLE 'Rö''le'", parameter: "role", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "role" TO 'Rö''le'`, args: []argCase{{"", ast.NewValueExpr("Rö'le")}}},
		{name: "role default", body: "SET ROLE DEFAULT", parameter: "role", kind: ast.VAR_SET_DEFAULT, restored: `SET "role" TO DEFAULT`},
		{name: "authorization value", body: "SET SESSION AUTHORIZATION reader", parameter: "session_authorization", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "session_authorization" TO 'reader'`, args: []argCase{{"", ast.NewValueExpr("reader")}}},
		{name: "authorization default", body: "SET SESSION AUTHORIZATION DEFAULT", parameter: "session_authorization", kind: ast.VAR_SET_DEFAULT, restored: `SET "session_authorization" TO DEFAULT`},
		{name: "XML document", body: "SET XML OPTION DOCUMENT", parameter: "xmloption", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "xmloption" TO 'DOCUMENT'`, args: []argCase{{"", ast.NewValueExpr("DOCUMENT")}}},
		{name: "XML content", body: "SET XML OPTION CONTENT", parameter: "xmloption", kind: ast.VAR_SET_VALUE, syntheticList: true, restored: `SET "xmloption" TO 'CONTENT'`, args: []argCase{{"", ast.NewValueExpr("CONTENT")}}},
		{name: "LOCAL XML", body: "SET LOCAL XML OPTION DOCUMENT", parameter: "xmloption", kind: ast.VAR_SET_VALUE, local: true, syntheticList: true, restored: `SET LOCAL "xmloption" TO 'DOCUMENT'`, args: []argCase{{"", ast.NewValueExpr("DOCUMENT")}}},
		{name: "reset dotted name", body: `RESET "My"."setting"`, parameter: "My.setting", kind: ast.VAR_RESET, restored: `RESET "My.setting"`},
		{name: "reset all", body: "RESET ALL", kind: ast.VAR_RESET_ALL, restored: "RESET ALL"},
		{name: "reset timezone", body: "RESET TIME ZONE", parameter: "timezone", kind: ast.VAR_RESET, restored: `RESET "timezone"`},
		{name: "reset isolation", body: "RESET TRANSACTION ISOLATION LEVEL", parameter: "transaction_isolation", kind: ast.VAR_RESET, restored: `RESET "transaction_isolation"`},
		{name: "reset authorization", body: "RESET SESSION AUTHORIZATION", parameter: "session_authorization", kind: ast.VAR_RESET, restored: `RESET "session_authorization"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			n := mustParseOne(t, sql).(*ast.VariableSetStmt)
			rootSpan := spanFor(t, sql, tc.body)
			if n.Kind != tc.kind || n.Name != tc.parameter || n.IsLocal != tc.local || (n.Args == nil) != (tc.args == nil) || n.Span() != rootSpan || sql[n.Span().Start:n.Span().End] != tc.body {
				t.Fatalf("configuration fields/span = %#v/%v", n, n.Span())
			}
			wantOrder := []ast.Node{n}
			var originalItems []ast.Node
			if n.Args != nil {
				if len(n.Args.Items) != len(tc.args) {
					t.Fatalf("Args length = %d, want %d", len(n.Args.Items), len(tc.args))
				}
				originalItems = append([]ast.Node(nil), n.Args.Items...)
				wantOrder = append(wantOrder, n.Args)
				cursor := len(prefix)
				listSpan := loc.InvalidSpan()
				for i, arg := range tc.args {
					item := n.Args.Items[i]
					wantSpan := loc.InvalidSpan()
					if arg.raw != "" {
						offset := strings.Index(sql[cursor:], arg.raw)
						if offset < 0 {
							t.Fatalf("missing argument %q", arg.raw)
						}
						start := cursor + offset
						wantSpan = loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(arg.raw))}
						cursor = int(wantSpan.End)
					}
					if i == 0 && !tc.syntheticList {
						listSpan = wantSpan
					}
					if item == nil || item.Span() != wantSpan {
						t.Fatalf("argument %d span = %#v, want %v", i, item, wantSpan)
					}
					for _, earlier := range originalItems[:i] {
						if item == earlier {
							t.Fatalf("argument %d shares an occurrence node", i)
						}
					}
					wantOrder = append(wantOrder, item)
					switch want := arg.node.(type) {
					case *ast.LiteralExpr:
						got, ok := item.(*ast.LiteralExpr)
						if !ok || got.Kind != pkast.LiteralString || got.Raw != "" || got.Value != want.Value || got.GetValue() != want.GetValue() {
							t.Fatalf("string argument %d = %#v", i, item)
						}
					default:
						constant, ok := item.(*ast.A_Const)
						if !ok || constant.Isnull || constant.Location != 0 || constant.Val == nil || constant.Val.Span() != wantSpan {
							t.Fatalf("native constant %d = %#v", i, item)
						}
						switch want := arg.node.(type) {
						case *ast.Integer:
							if got, ok := constant.Val.(*ast.Integer); !ok || got.Ival != want.Ival {
								t.Fatalf("integer value = %#v", constant.Val)
							}
						case *ast.Float:
							if got, ok := constant.Val.(*ast.Float); !ok || got.Fval != want.Fval {
								t.Fatalf("float value = %#v", constant.Val)
							}
						}
						wantOrder = append(wantOrder, constant.Val)
					}
				}
				// The list keeps its first valid stamp; constructed lists stay synthetic.
				if n.Args.Span() != listSpan {
					t.Fatalf("Args span = %v, want %v", n.Args.Span(), listSpan)
				}
			}
			var entered []ast.Node
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			if !ok || got != n || len(entered) != len(wantOrder) || restoreString(t, n) != tc.restored {
				t.Fatalf("Visitor/Restore = %#v/%q", entered, restoreNode(t, n))
			}
			for i, node := range entered {
				if node != wantOrder[i] {
					t.Fatalf("Visitor pointer %d = %T, want original %T", i, node, wantOrder[i])
				}
			}
			before, text := *n, n.Text()
			fresh := mustParseOne(t, sql).(*ast.VariableSetStmt)
			if fresh == n || !reflect.DeepEqual(*n, before) || n.Text() != text || n.Span() != rootSpan {
				t.Fatal("independent parse changed the retained root")
			}
			if n.Args != nil {
				if fresh.Args == n.Args || len(fresh.Args.Items) != len(originalItems) {
					t.Fatal("independent parses share the Args list")
				}
				for i, item := range originalItems {
					if n.Args.Items[i] != item || fresh.Args.Items[i] == item {
						t.Fatalf("argument %d changed or is shared across parses", i)
					}
					if constant, ok := item.(*ast.A_Const); ok && fresh.Args.Items[i].(*ast.A_Const).Val == constant.Val {
						t.Fatalf("native value %d is shared across parses", i)
					}
				}
			}
		})
	}
	for _, tc := range []struct {
		name, body, parameter, restored string
		tp                              ast.ShowStmtType
	}{
		{"SHOW generic", `SHOW "My"."setting"`, "My.setting", `SHOW "My.setting"`, ast.ShowVariables},
		{"SHOW timezone", "SHOW TIME ZONE", "timezone", `SHOW "timezone"`, ast.ShowVariables},
		{"SHOW isolation", "SHOW TRANSACTION ISOLATION LEVEL", "transaction_isolation", `SHOW "transaction_isolation"`, ast.ShowVariables},
		{"SHOW authorization", "SHOW SESSION AUTHORIZATION", "session_authorization", `SHOW "session_authorization"`, ast.ShowVariables},
		{"SHOW all", "SHOW ALL", "all", `SHOW "all"`, ast.ShowVariables},
		{"SHOW schemas alias", "SHOW schemas", "schemas", `SHOW "schemas"`, ast.ShowDatabases},
		{"SHOW tables alias", "SHOW tables", "tables", `SHOW "tables"`, ast.ShowTables},
		{"SHOW quoted mixed case alias", `SHOW "StAtUs"`, "StAtUs", `SHOW "StAtUs"`, ast.ShowStatus},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			n := mustParseOne(t, sql).(*ast.ShowStmt)
			if n.Tp != tc.tp || n.DBName != tc.parameter || n.Table != nil || n.Column != nil || n.Flag != 0 || n.Full || n.User != nil || n.Roles != nil || n.IfNotExists || n.GlobalScope || n.Pattern != nil || n.Where != nil || n.ShowProfileTypes != nil || n.ShowProfileArgs != nil || n.ShowProfileLimit != nil || n.Span() != spanFor(t, sql, tc.body) || sql[n.Span().Start:n.Span().End] != tc.body || restoreString(t, n) != tc.restored {
				t.Fatalf("SHOW fields/span/Restore = %#v/%v/%q", n, n.Span(), restoreNode(t, n))
			}
			var entered []ast.Node
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered = append(entered, node)
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != n || len(entered) != 1 || entered[0] != n {
				t.Fatal("parsed SHOW gained a child or lost concrete identity")
			}
		})
	}
	for _, tc := range []struct{ name, body, parameter, raw, restored string }{
		{"LOCAL transaction", "SET LOCAL TRANSACTION READ ONLY", "TRANSACTION", "READ ONLY", "SET LOCAL TRANSACTION READ ONLY"},
		{"LOCAL session characteristics", "SET LOCAL SESSION CHARACTERISTICS AS TRANSACTION READ ONLY", "SESSION CHARACTERISTICS", "READ ONLY", "SET LOCAL SESSION CHARACTERISTICS AS TRANSACTION READ ONLY"},
		{"LOCAL snapshot", "SET LOCAL TRANSACTION SNAPSHOT 'é'", "TRANSACTION SNAPSHOT", "", "SET LOCAL TRANSACTION SNAPSHOT 'é'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.VariableSetStmt)
			if n.Kind != ast.VAR_SET_MULTI || n.Name != tc.parameter || !n.IsLocal || n.Args == nil || len(n.Args.Items) != 1 || n.Span() != spanFor(t, sql, tc.body) || sql[n.Span().Start:n.Span().End] != tc.body || restoreString(t, n) != tc.restored {
				t.Fatalf("LOCAL multi-setting = %#v", n)
			}
			if tc.raw == "" {
				literal, ok := n.Args.Items[0].(*ast.LiteralExpr)
				if !ok || literal.Kind != pkast.LiteralString || literal.Value != "é" || literal.Raw != "" || literal.Span() != loc.InvalidSpan() || n.Args.Span() != loc.InvalidSpan() {
					t.Fatalf("snapshot synthetic child = %#v", n.Args)
				}
				return
			}
			mode, ok := n.Args.Items[0].(*ast.DefElem)
			if !ok || mode.Defname != "transaction_read_only" || mode.Defnamespace != "" || mode.Defaction != int(ast.DEFELEM_UNSPEC) || mode.Location != -1 || mode.Span() != spanFor(t, sql, tc.raw) || n.Args.Span() != mode.Span() {
				t.Fatalf("transaction mode = %#v", n.Args.Items[0])
			}
			literal, ok := mode.Arg.(*ast.LiteralExpr)
			if !ok || literal.Kind != pkast.LiteralInteger || literal.Value != "1" || literal.Raw != "" || literal.Span() != loc.InvalidSpan() {
				t.Fatalf("synthetic mode value = %#v", mode.Arg)
			}
		})
	}
	t.Run("SET Visitor writeback", func(t *testing.T) {
		n := mustParseOne(t, prefix+"SET LOCAL work_mem TO 'old', -1").(*ast.VariableSetStmt)
		span, text, args := n.Span(), n.Text(), n.Args
		oldLiteral, constant := args.Items[0], args.Items[1].(*ast.A_Const)
		oldValue := constant.Val
		literal, value := ast.NewValueExpr("new"), &ast.Integer{Ival: 9}
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldLiteral:
				return literal, true
			case oldValue:
				return value, true
			default:
				return node, false
			}
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || n.Args != args || args.Items[0] != literal || args.Items[1] != constant || constant.Val != value || oldLiteral.(*ast.LiteralExpr).Value != "old" || oldValue.(*ast.Integer).Ival != -1 || n.Span() != span || n.Text() != text || restoreString(t, n) != `SET LOCAL "work_mem" TO 'new', 9` {
			t.Fatal("literal/native-value writeback changed detached children or root metadata")
		}
		replacementArgs := mustParseOne(t, "SET x TO 'other'").(*ast.VariableSetStmt).Args
		got, ok = n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == args {
				return replacementArgs, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || n.Args != replacementArgs || args.Items[0] != literal {
			t.Fatal("list pointer writeback changed the detached list")
		}
		replacement := &ast.VariableSetStmt{Kind: ast.VAR_RESET_ALL}
		got, ok = n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != replacement || replacement.Args != nil || replacement.Span() != loc.InvalidSpan() || n.Args != replacementArgs || n.Span() != span {
			t.Fatal("concrete replacement inherited source metadata or changed the old root")
		}
	})
	t.Run("SET Visitor rejection skip and native Node slots", func(t *testing.T) {
		n := mustParseOne(t, "SET x TO -1").(*ast.VariableSetStmt)
		args, constant := n.Args, n.Args.Items[0].(*ast.A_Const)
		for _, bad := range []ast.Node{nil, (*ast.VariableSetStmt)(nil), &ast.String{Str: "wrong"}} {
			got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }})
			if ok || got != bad {
				t.Fatalf("invalid root %T accepted", bad)
			}
		}
		for _, bad := range []ast.Node{nil, (*ast.List)(nil), &ast.String{Str: "wrong list"}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == args {
					return bad, true
				}
				return node, true
			}}); ok || n.Args != args {
				t.Fatalf("invalid list %T accepted or written back", bad)
			}
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != constant }}); ok || args.Items[0] != constant {
			t.Fatal("child rejection did not propagate")
		}
		entered := 0
		if got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || got != n || entered != 1 {
			t.Fatal("root skip visited children")
		}
		// A_Const.Val and List.Items keep their existing broad Node contracts.
		oldValue, alternative := constant.Val, &ast.String{Str: "native replacement"}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldValue {
				return alternative, true
			}
			return node, true
		}}); !ok || constant.Val != alternative {
			t.Fatal("A_Const.Val Node contract narrowed")
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == constant {
				return alternative, true
			}
			return node, true
		}}); !ok || args.Items[0] != alternative {
			t.Fatal("List.Items Node contract narrowed")
		}
	})
	t.Run("SHOW Visitor replacement and rejection", func(t *testing.T) {
		n := mustParseOne(t, prefix+"SHOW TIME ZONE").(*ast.ShowStmt)
		for _, skip := range []bool{false, true} {
			replacement := &ast.ShowStmt{Tp: ast.ShowVariables, DBName: "all"}
			got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != replacement || replacement.Span() != loc.InvalidSpan() || n.DBName != "timezone" {
				t.Fatal("SHOW concrete replacement changed old fields or synthetic span")
			}
		}
		for _, bad := range []ast.Node{nil, (*ast.ShowStmt)(nil), &ast.String{Str: "wrong"}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid SHOW reached Leave"); return node, true }}); ok {
				t.Fatalf("invalid SHOW replacement %T accepted", bad)
			}
		}
	})
	t.Run("exact diagnostics and retained configuration reuse", func(t *testing.T) {
		p := pgparser.New()
		stmt, err := p.ParseOneStmt(prefix + "SET LOCAL SCHEMA 'Äpp'")
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.VariableSetStmt)
		span, text, args, literal := n.Span(), n.Text(), n.Args, n.Args.Items[0]
		for _, body := range []string{"SET            ;", "SET work_mem TO ;", "SET work_mem = ;", "SET TIME ZONE  ;", "SET XML OPTION ;", "SET ROLE       ;", "SHOW           ;", "RESET          ;"} {
			sql := prefix + body
			got, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			wantMessage := "syntax error at line 2 near \"" + body + "\""
			if got != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid configuration %q = %T/%v", body, got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			if parseErr.Message != wantMessage || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != wantMessage || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("exact configuration diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt("RESET ALL")
			if err != nil {
				t.Fatal(err)
			}
			reset := fresh.(*ast.VariableSetStmt)
			if reset == n || reset.Kind != ast.VAR_RESET_ALL || reset.Name != "" || reset.Args != nil || reset.IsLocal || n.Kind != ast.VAR_SET_VALUE || n.Name != "search_path" || !n.IsLocal || n.Span() != span || n.Text() != text || n.Args != args || args.Items[0] != literal || args.Span() != loc.InvalidSpan() || literal.Span() != loc.InvalidSpan() || restoreString(t, n) != `SET LOCAL "search_path" TO 'Äpp'` {
				t.Fatal("success/failure/success reuse changed a retained configuration")
			}
		}
	})
}

func TestDiscardConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	for _, tc := range []struct{ name, body, mode string }{
		{"all", "DISCARD ALL", "ALL"},
		{"temp", "DISCARD TEMP", "TEMP"},
		{"temporary alias", "dIsCaRd tEmPoRaRy", "TEMP"},
		{"plans", "DISCARD PLANS", "PLANS"},
		{"sequences", "DISCARD SEQUENCES", "SEQUENCES"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			n := mustParseOne(t, sql).(*ast.DiscardStmt)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(prefix) + len(tc.body))}
			if n.Mode != tc.mode || n.Span() != wantSpan {
				t.Fatalf("DISCARD fields = %#v/%v, want %q/%v", n, n.Span(), tc.mode, wantSpan)
			}
			if got := restoreString(t, n); got != "DISCARD "+tc.mode {
				t.Fatalf("Restore = %q", got)
			}
			var entered, left []ast.Node
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true },
			})
			if !ok || got != n || !reflect.DeepEqual(entered, []ast.Node{n}) || !reflect.DeepEqual(left, []ast.Node{n}) || n.Mode != tc.mode || n.Span() != wantSpan {
				t.Fatal("leaf Visitor changed concrete identity, mode or source stamp")
			}
		})
	}
	t.Run("Visitor concrete replacement and skip", func(t *testing.T) {
		for _, skip := range []bool{false, true} {
			n := mustParseOne(t, "DISCARD ALL").(*ast.DiscardStmt)
			fresh := mustParseOne(t, "DISCARD SEQUENCES").(*ast.DiscardStmt)
			left := 0
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if node != n {
						t.Fatalf("unexpected child %T", node)
					}
					return fresh, skip
				},
				leave: func(node ast.Node) (ast.Node, bool) {
					left++
					if node != fresh {
						t.Fatalf("Leave received %T instead of replacement", node)
					}
					return node, true
				},
			})
			if !ok || got != fresh || left != 1 || n.Mode != "ALL" || fresh.Mode != "SEQUENCES" {
				t.Fatal("replacement or skip changed the original leaf")
			}
		}
	})
	t.Run("Visitor rejection and Leave stop", func(t *testing.T) {
		n := mustParseOne(t, "DISCARD PLANS").(*ast.DiscardStmt)
		left := 0
		wrong := &ast.String{Str: "wrong leaf"}
		got, ok := n.Accept(&projectionVisitor{
			enter: func(ast.Node) (ast.Node, bool) { return wrong, false },
			leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
		})
		if ok || got != wrong || left != 0 || n.Mode != "PLANS" {
			t.Fatal("incompatible Enter replacement accepted")
		}
		got, ok = n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, false },
			leave: func(node ast.Node) (ast.Node, bool) { return node, false },
		})
		if ok || got != n || n.Mode != "PLANS" {
			t.Fatal("Leave stop did not propagate")
		}
	})
	t.Run("diagnostics and retained leaf reuse", func(t *testing.T) {
		p := pgparser.New()
		const body = "DISCARD TEMPORARY"
		stmt, err := p.ParseOneStmt(prefix + body)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.DiscardStmt)
		span, text := n.Span(), n.Text()
		for _, bad := range []struct{ body, token string }{{"DISCARD ;", ";"}, {"DISCARD TABLE ;", "TABLE"}, {"DISCARD ALL, ;", ","}} {
			sql := prefix + bad.body
			stmt, err = p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if stmt != nil || !errors.As(err, &parseErr) || !strings.HasPrefix(parseErr.Message, "syntax error at line 2 near ") {
				t.Fatalf("%q diagnostic = %T/%v", sql, stmt, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			start := len(prefix) + strings.Index(bad.body, bad.token)
			wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(bad.token))}
			if len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Span != parseErr.Span || diagnostics[0].Message != parseErr.Message || parseErr.Span != wantSpan || parseErr.Position != int(wantSpan.End) {
				t.Fatalf("diagnostic fields = %#v/%#v", parseErr, diagnostics)
			}
			stmt, err = p.ParseOneStmt("DISCARD PLANS")
			if err != nil {
				t.Fatal(err)
			}
			fresh := stmt.(*ast.DiscardStmt)
			if fresh == n || fresh.Mode != "PLANS" || n.Mode != "TEMP" || n.Span() != span || n.Text() != text {
				t.Fatal("parser reuse changed the retained mode, source or identity")
			}
		}
		if got := restoreString(t, n); got != "DISCARD TEMP" {
			t.Fatalf("retained Restore = %q", got)
		}
	})
}

func TestNotificationConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	for _, tc := range []struct {
		name, body, channel, payload, restored string
		kind                                   int
		all                                    bool
	}{
		{name: "LISTEN folded channel", body: "LISTEN MiXeD", channel: "mixed", restored: `LISTEN "mixed"`},
		{name: "LISTEN quoted channel", body: `LISTEN "Ché""nel"`, channel: `Ché"nel`, restored: `LISTEN "Ché""nel"`},
		{name: "UNLISTEN channel", body: `UNLISTEN "Ché"`, channel: "Ché", kind: 1, restored: `UNLISTEN "Ché"`},
		{name: "UNLISTEN all", body: "UNLISTEN *", kind: 1, all: true, restored: "UNLISTEN *"},
		{name: "UNLISTEN quoted star", body: `UNLISTEN "*"`, channel: "*", kind: 1, restored: `UNLISTEN "*"`},
		{name: "NOTIFY no payload", body: "NOTIFY MiXeD", channel: "mixed", kind: 2, restored: `NOTIFY "mixed"`},
		{name: "NOTIFY payload spelling", body: `NOTIFY "Ché", 'p''ay'`, channel: "Ché", payload: "p'ay", kind: 2, restored: `NOTIFY "Ché", 'p''ay'`},
		{name: "NOTIFY empty payload loss", body: "NOTIFY channel, ''", channel: "channel", kind: 2, restored: `NOTIFY "channel"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			n := mustParseOne(t, sql)
			switch tc.kind {
			case 0:
				stmt, ok := n.(*ast.ListenStmt)
				if !ok || stmt.Channel != tc.channel {
					t.Fatalf("LISTEN native fields = %#v", n)
				}
			case 1:
				stmt, ok := n.(*ast.UnlistenStmt)
				if !ok || stmt.Channel != tc.channel || stmt.All != tc.all {
					t.Fatalf("UNLISTEN native fields = %#v", n)
				}
			case 2:
				stmt, ok := n.(*ast.NotifyStmt)
				if !ok || stmt.Channel != tc.channel || stmt.Payload != tc.payload {
					t.Fatalf("NOTIFY native fields = %#v", n)
				}
			}
			wantSpan := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(prefix) + len(tc.body))}
			if n.Span() != wantSpan || sql[n.Span().Start:n.Span().End] != tc.body || restoreString(t, n) != tc.restored {
				t.Fatalf("notification span/Restore = %v/%q", n.Span(), restoreNode(t, n))
			}
			var entered, left []ast.Node
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true },
			})
			if !ok || got != n || len(entered) != 1 || entered[0] != n || len(left) != 1 || left[0] != n {
				t.Fatal("decoded channel/payload strings became Visitor children")
			}
			span, text := n.Span(), n.Text()
			fresh := mustParseOne(t, sql)
			if fresh == n || reflect.TypeOf(fresh) != reflect.TypeOf(n) || n.Span() != span || n.Text() != text || restoreString(t, n) != tc.restored {
				t.Fatal("independent parse changed or reused the retained leaf")
			}
		})
	}
	for _, tc := range []struct {
		name, body  string
		replacement ast.StmtNode
		typedNil    ast.Node
	}{
		{"LISTEN", "LISTEN original", &ast.ListenStmt{Channel: "replacement"}, (*ast.ListenStmt)(nil)},
		{"UNLISTEN", "UNLISTEN original", &ast.UnlistenStmt{All: true}, (*ast.UnlistenStmt)(nil)},
		{"NOTIFY", "NOTIFY original, 'old'", &ast.NotifyStmt{Channel: "replacement", Payload: "new"}, (*ast.NotifyStmt)(nil)},
	} {
		t.Run(tc.name+" Visitor replacement and skip", func(t *testing.T) {
			for _, skip := range []bool{false, true} {
				n := mustParseOne(t, prefix+tc.body)
				span, text, restored := n.Span(), n.Text(), restoreNode(t, n)
				entered, left := 0, 0
				got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					entered++
					if node != n {
						t.Fatalf("unexpected child %T", node)
					}
					return tc.replacement, skip
				}, leave: func(node ast.Node) (ast.Node, bool) {
					left++
					if node != tc.replacement {
						t.Fatalf("Leave received %T instead of the replacement", node)
					}
					return node, true
				}})
				if !ok || got != tc.replacement || entered != 1 || left != 1 || tc.replacement.Span() != loc.InvalidSpan() || tc.replacement.Text() != "" || n.Span() != span || n.Text() != text || restoreNode(t, n) != restored {
					t.Fatal("concrete replacement changed old fields or inherited source metadata")
				}
			}
		})
		t.Run(tc.name+" Visitor rejection and Leave stop", func(t *testing.T) {
			n := mustParseOne(t, tc.body)
			restored := restoreNode(t, n)
			for _, bad := range []ast.Node{nil, tc.typedNil, &ast.String{Str: "wrong leaf"}} {
				left := 0
				got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }})
				if ok || got != bad || left != 0 || restoreNode(t, n) != restored {
					t.Fatalf("invalid Enter replacement %T accepted", bad)
				}
			}
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }})
			if ok || got != n || restoreNode(t, n) != restored {
				t.Fatal("Leave rejection was ignored or changed the leaf")
			}
		})
	}
	t.Run("exact diagnostics and retained notifications reuse", func(t *testing.T) {
		p := pgparser.New()
		var retained []ast.StmtNode
		var texts []string
		var spans []loc.Span
		for _, body := range []string{`LISTEN "Ché"`, "UNLISTEN *", `NOTIFY "Ché", 'p''ay'`} {
			n, err := p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			retained = append(retained, n)
			texts = append(texts, n.Text())
			spans = append(spans, n.Span())
		}
		for _, body := range []string{"LISTEN         ;", "UNLISTEN       ;", "NOTIFY         ;", "NOTIFY channel,;"} {
			sql := prefix + body
			n, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if n != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid notification %q = %T/%v", body, n, err)
			}
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			wantMessage := "syntax error at line 2 near \"" + body + "\""
			diagnostics := pgparser.ParseDiagnostics(err)
			if parseErr.Message != wantMessage || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != wantMessage || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("exact notification diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt("NOTIFY fresh")
			if err != nil {
				t.Fatal(err)
			}
			if got := fresh.(*ast.NotifyStmt); got.Channel != "fresh" || got.Payload != "" {
				t.Fatalf("recovered NOTIFY = %#v", got)
			}
			for i, old := range retained {
				if fresh == old || old.Span() != spans[i] || old.Text() != texts[i] {
					t.Fatal("success/failure/success reuse changed a retained leaf")
				}
			}
			if retained[0].(*ast.ListenStmt).Channel != "Ché" || !retained[1].(*ast.UnlistenStmt).All || retained[1].(*ast.UnlistenStmt).Channel != "" || retained[2].(*ast.NotifyStmt).Channel != "Ché" || retained[2].(*ast.NotifyStmt).Payload != "p'ay" {
				t.Fatal("parser reuse changed retained native string fields")
			}
		}
	})
}

func TestPreparedStatementConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(t *testing.T, sql, raw string) loc.Span {
		t.Helper()
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q in %q", raw, sql)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	identFor := func(t *testing.T, sql, name, raw string) lex.Ident {
		t.Helper()
		quote := lex.QuoteUnquoted
		if strings.HasPrefix(raw, `"`) {
			quote = lex.QuoteDouble
		}
		return lex.Ident{Name: name, Raw: raw, Quote: quote, Span: spanFor(t, sql, raw)}
	}
	for _, tc := range []struct {
		name, body, identName, identRaw, canonicalName string
		queryBody                                      string
		query                                          ast.StmtNode
		typeRaws, typeNames                            []string
		kind                                           int
		all, args                                      bool
	}{
		{name: "PREPARE omitted types", body: "PREPARE MiXeD AS SELECT 1", identName: "mixed", identRaw: "MiXeD", canonicalName: `"mixed"`, queryBody: "SELECT 1", query: &ast.SelectStmt{}},
		{name: "PREPARE typed duplicate parameters", body: `PREPARE "Ré""q" (INT, TEXT, INT) AS SELECT 1`, identName: `Ré"q`, identRaw: `"Ré""q"`, canonicalName: `"Ré""q"`, queryBody: "SELECT 1", query: &ast.SelectStmt{}, typeRaws: []string{"INT", "TEXT", "INT"}, typeNames: []string{"int4", "text", "int4"}},
		{name: "PREPARE insert child", body: "PREPARE p AS INSERT INTO t VALUES (1)", identName: "p", identRaw: "p", canonicalName: `"p"`, queryBody: "INSERT INTO t VALUES (1)", query: &ast.InsertStmt{}},
		{name: "PREPARE update child", body: "PREPARE p AS UPDATE t SET a = 1", identName: "p", identRaw: "p", canonicalName: `"p"`, queryBody: "UPDATE t SET a = 1", query: &ast.UpdateStmt{}},
		{name: "PREPARE delete child", body: "PREPARE p AS DELETE FROM t", identName: "p", identRaw: "p", canonicalName: `"p"`, queryBody: "DELETE FROM t", query: &ast.DeleteStmt{}},
		{name: "PREPARE merge child", body: "PREPARE p AS MERGE INTO t USING s ON t.id = s.id WHEN MATCHED THEN DELETE", identName: "p", identRaw: "p", canonicalName: `"p"`, queryBody: "MERGE INTO t USING s ON t.id = s.id WHEN MATCHED THEN DELETE", query: &ast.MergeStmt{}},
		{name: "EXECUTE omitted arguments", body: "EXECUTE MiXeD", identName: "mixed", identRaw: "MiXeD", canonicalName: `"mixed"`, kind: 1},
		{name: "EXECUTE ordered duplicate arguments", body: `EXECUTE "Ré""q" (1, 'é', 1)`, identName: `Ré"q`, identRaw: `"Ré""q"`, canonicalName: `"Ré""q"`, kind: 1, args: true},
		{name: "DEALLOCATE name", body: "DEALLOCATE MiXeD", identName: "mixed", identRaw: "MiXeD", canonicalName: `"mixed"`, kind: 2},
		{name: "DEALLOCATE PREPARE name", body: `DEALLOCATE PREPARE "Ré""q"`, identName: `Ré"q`, identRaw: `"Ré""q"`, canonicalName: `"Ré""q"`, kind: 2},
		{name: "DEALLOCATE all", body: "DEALLOCATE ALL", kind: 2, all: true},
		{name: "DEALLOCATE PREPARE all", body: "DEALLOCATE PREPARE ALL", kind: 2, all: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body + "; -- tail"
			stmt := mustParseOne(t, sql)
			wantSpan := spanFor(t, sql, tc.body)
			if stmt.Span() != wantSpan || sql[stmt.Span().Start:stmt.Span().End] != tc.body {
				t.Fatalf("root span = %v, want %v", stmt.Span(), wantSpan)
			}
			wantIdent := lex.Ident{}
			if !tc.all {
				wantIdent = identFor(t, sql, tc.identName, tc.identRaw)
			}
			wantOrder := []ast.Node{stmt}
			var restored string
			switch tc.kind {
			case 0:
				n, ok := stmt.(*ast.PrepareStmt)
				if !ok || n.Name != wantIdent || (n.Params == nil) != (tc.typeRaws == nil) || len(n.Params) != len(tc.typeRaws) || n.SQLText != "" || n.SQLVar != nil || n.Stmt == nil || reflect.TypeOf(n.Stmt) != reflect.TypeOf(tc.query) || n.Stmt.Text() != "" || n.Stmt.Span() != spanFor(t, sql, tc.queryBody) {
					t.Fatalf("PREPARE native fields = %#v", stmt)
				}
				restored = "PREPARE " + tc.canonicalName
				cursor := strings.Index(sql, "(")
				var canonicalTypes []string
				for i, param := range n.Params {
					tp, ok := param.(*ast.SyntaxTypeName)
					if !ok || tp.TypeCore() != &tp.BaseTypeName || tp.FieldType == nil || tp.SetOf || tp.PercentType || tp.IntervalFields != "" || tp.ModifiersAfterFields || tp.Keywords != nil || tp.Modifiers != nil || tp.ArrayBounds != nil || len(tp.Name.Parts) != 1 {
						t.Fatalf("parameter %d native type = %#v", i, param)
					}
					offset := strings.Index(sql[cursor:], tc.typeRaws[i])
					if offset < 0 {
						t.Fatalf("missing parameter occurrence %d", i)
					}
					start := cursor + offset
					paramSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.typeRaws[i]))}
					cursor = int(paramSpan.End)
					part := lex.Ident{Name: tc.typeNames[i], Raw: tc.typeRaws[i], Span: paramSpan}
					if tp.Span() != paramSpan || tp.Name.Span != paramSpan || tp.Name.Parts[0] != part || restoreNode(t, tp) != `"`+tc.typeNames[i]+`"` {
						t.Fatalf("parameter %d spelling/span = %#v/%v", i, tp, tp.Span())
					}
					if !reflect.DeepEqual(tp.FieldType.PGName, []string{tc.typeNames[i]}) || tp.FieldType.PGModifiers != nil || tp.FieldType.PGArrayBounds != nil || tp.FieldType.PGSetOf || tp.FieldType.PGPercentType {
						t.Fatalf("parameter %d dialect metadata = %#v", i, tp.FieldType)
					}
					for _, earlier := range n.Params[:i] {
						if earlier == param || earlier.(*ast.SyntaxTypeName).FieldType == tp.FieldType {
							t.Fatalf("parameter %d shares an occurrence or dialect metadata", i)
						}
					}
					if tc.typeNames[i] == "int4" {
						canonicalTypes = append(canonicalTypes, "INTEGER")
					} else {
						canonicalTypes = append(canonicalTypes, `"`+tc.typeNames[i]+`"`)
					}
					wantOrder = append(wantOrder, param)
				}
				if len(canonicalTypes) != 0 {
					restored += " (" + strings.Join(canonicalTypes, ", ") + ")"
				}
				control := mustParseOne(t, tc.queryBody)
				if restoreNode(t, n.Stmt) != restoreNode(t, control) {
					t.Fatal("PREPARE changed the preparable child syntax")
				}
				restored += " AS " + restoreNode(t, control)
				// Check the wrapper's child order against the child's own traversal.
				if got, ok := n.Stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					wantOrder = append(wantOrder, node)
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || got != n.Stmt {
					t.Fatal("preparable child Visitor failed")
				}
			case 1:
				n, ok := stmt.(*ast.ExecuteStmt)
				if !ok || n.Name != wantIdent || n.UsingVars != nil || n.ExecID != 0 || (n.Args != nil) != tc.args {
					t.Fatalf("EXECUTE native fields = %#v", stmt)
				}
				restored = "EXECUTE " + tc.canonicalName
				if tc.args {
					if len(n.Args) != 3 || n.Args[0] == n.Args[2] {
						t.Fatalf("EXECUTE argument ownership = %#v", n.Args)
					}
					cursor := strings.Index(sql, "(")
					for i, raw := range []string{"1", "'é'", "1"} {
						literal, ok := n.Args[i].(*ast.LiteralExpr)
						kind, value := pkast.LiteralInteger, "1"
						if i == 1 {
							kind, value = pkast.LiteralString, "é"
						}
						offset := strings.Index(sql[cursor:], raw)
						if offset < 0 {
							t.Fatalf("missing EXECUTE argument %d", i)
						}
						start := cursor + offset
						argSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
						cursor = int(argSpan.End)
						if !ok || literal.Kind != kind || literal.Raw != raw || literal.Value != value || literal.Span() != argSpan {
							t.Fatalf("EXECUTE argument %d = %#v", i, n.Args[i])
						}
						wantOrder = append(wantOrder, n.Args[i])
					}
					restored += " (1, 'é', 1)"
				}
			case 2:
				n, ok := stmt.(*ast.DeallocateStmt)
				if !ok || n.Name != wantIdent || n.All != tc.all {
					t.Fatalf("DEALLOCATE native fields = %#v", stmt)
				}
				restored = "DEALLOCATE PREPARE " + tc.canonicalName
				if tc.all {
					restored = "DEALLOCATE PREPARE ALL"
					// ALL leaves the entire identifier zero, including its zero span.
					if n.Name.Span != (loc.Span{}) {
						t.Fatal("DEALLOCATE ALL acquired a synthetic identifier stamp")
					}
				}
			}
			var entered []ast.Node
			got, ok := stmt.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered = append(entered, node)
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != stmt || len(entered) != len(wantOrder) || restoreString(t, stmt) != restored {
				t.Fatalf("lifecycle Visitor/Restore = %#v/%q, want %q", entered, restoreNode(t, stmt), restored)
			}
			for i, node := range entered {
				if node != wantOrder[i] {
					t.Fatalf("Visitor pointer %d = %T, want original %T", i, node, wantOrder[i])
				}
			}
			span, text := stmt.Span(), stmt.Text()
			fresh := mustParseOne(t, sql)
			if fresh == stmt || stmt.Span() != span || stmt.Text() != text || restoreNode(t, stmt) != restored {
				t.Fatal("independent parse changed the retained lifecycle root")
			}
			switch old := stmt.(type) {
			case *ast.PrepareStmt:
				next := fresh.(*ast.PrepareStmt)
				if old.Stmt == next.Stmt || len(old.Params) != len(next.Params) {
					t.Fatal("independent PREPARE roots share the query")
				}
				for i, param := range old.Params {
					if next.Params[i] == param || next.Params[i].(*ast.SyntaxTypeName).FieldType == param.(*ast.SyntaxTypeName).FieldType {
						t.Fatalf("parameter %d is shared across parses", i)
					}
				}
			case *ast.ExecuteStmt:
				next := fresh.(*ast.ExecuteStmt)
				if len(old.Args) != len(next.Args) {
					t.Fatal("independent EXECUTE argument count changed")
				}
				for i, arg := range old.Args {
					if next.Args[i] == arg || &next.Args[i] == &old.Args[i] {
						t.Fatalf("argument %d or its slice storage is shared across parses", i)
					}
				}
			}
		})
	}
	t.Run("PREPARE Visitor parameter and statement writeback", func(t *testing.T) {
		n := mustParseOne(t, prefix+"PREPARE p (INT, TEXT) AS SELECT 1").(*ast.PrepareStmt)
		donor := mustParseOne(t, "PREPARE donor (BIGINT) AS DELETE FROM t").(*ast.PrepareStmt)
		span, text, oldParam, oldStmt := n.Span(), n.Text(), n.Params[0], n.Stmt
		storage := n.Params
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			entered = append(entered, node)
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldParam:
				return donor.Params[0], true
			case oldStmt:
				return donor.Stmt, true
			default:
				return node, true
			}
		}})
		if !ok || got != n || len(entered) < 4 || entered[0] != n || entered[1] != oldParam || entered[2] != n.Params[1] || entered[3] != oldStmt || n.Params[0] != donor.Params[0] || storage[0] != donor.Params[0] || n.Stmt != donor.Stmt || n.Span() != span || n.Text() != text || oldParam == n.Params[0] || reflect.TypeOf(oldStmt) != reflect.TypeOf(&ast.SelectStmt{}) || restoreString(t, n) != `PREPARE "p" (BIGINT, "text") AS DELETE FROM "t"` {
			t.Fatal("typed parameter or broad StmtNode writeback changed ownership/order")
		}
	})
	t.Run("EXECUTE Visitor argument writeback", func(t *testing.T) {
		n := mustParseOne(t, prefix+"EXECUTE p (1, 'old')").(*ast.ExecuteStmt)
		span, text, old := n.Span(), n.Text(), n.Args[0]
		storage := n.Args
		replacement := ast.NewValueExpr(int64(9))
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || n.Args[0] != replacement || storage[0] != replacement || old.(*ast.LiteralExpr).Value != "1" || replacement.Span() != loc.InvalidSpan() || n.UsingVars != nil || n.ExecID != 0 || n.Span() != span || n.Text() != text || restoreString(t, n) != `EXECUTE "p" (9, 'old')` {
			t.Fatal("EXECUTE writeback copied storage or changed detached/root metadata")
		}
	})
	t.Run("PREPARE rejected parameter and stopped child", func(t *testing.T) {
		n := mustParseOne(t, "PREPARE p (INT) AS SELECT 1").(*ast.PrepareStmt)
		param, child := n.Params[0], n.Stmt
		for _, bad := range []ast.Node{nil, (*ast.SyntaxTypeName)(nil), &ast.String{Str: "wrong type"}} {
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == param {
					return bad, true
				}
				return node, true
			}})
			if ok || got != n || n.Params[0] != param || n.Stmt != child {
				t.Fatalf("invalid TypeNode replacement %T accepted or written back", bad)
			}
		}
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != child }})
		if ok || got != n || n.Stmt != child || n.Params[0] != param {
			t.Fatal("query child rejection did not propagate")
		}
	})
	t.Run("EXECUTE stop retains earlier writes", func(t *testing.T) {
		n := mustParseOne(t, "EXECUTE p (1, 2)").(*ast.ExecuteStmt)
		first, second := n.Args[0], n.Args[1]
		replacement := ast.NewValueExpr(int64(9))
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			entered = append(entered, node)
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			if node == first {
				return replacement, true
			}
			return node, node != second
		}})
		if ok || got != n || len(entered) != 3 || entered[0] != n || entered[1] != first || entered[2] != second || n.Args[0] != replacement || n.Args[1] != second || first.(*ast.LiteralExpr).Value != "1" {
			t.Fatal("EXECUTE stop lost original order or rolled back an earlier write")
		}
	})
	for _, tc := range []struct {
		name, body  string
		replacement ast.StmtNode
		typedNil    ast.Node
	}{
		{"PREPARE", "PREPARE p (INT) AS SELECT 1", &ast.PrepareStmt{SQLText: "synthetic"}, (*ast.PrepareStmt)(nil)},
		{"EXECUTE", "EXECUTE p (1)", &ast.ExecuteStmt{}, (*ast.ExecuteStmt)(nil)},
		{"DEALLOCATE", "DEALLOCATE p", &ast.DeallocateStmt{All: true}, (*ast.DeallocateStmt)(nil)},
	} {
		t.Run(tc.name+" Visitor root replacement rejection and skip", func(t *testing.T) {
			n := mustParseOne(t, prefix+tc.body)
			span, text, restored := n.Span(), n.Text(), restoreNode(t, n)
			for _, bad := range []ast.Node{nil, tc.typedNil, &ast.String{Str: "wrong root"}} {
				left := 0
				got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true }})
				if ok || got != bad || left != 0 {
					t.Fatalf("invalid root replacement %T accepted", bad)
				}
			}
			entered := 0
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != n || entered != 1 {
				t.Fatal("root skip visited children")
			}
			got, ok = n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return tc.replacement, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != tc.replacement || tc.replacement.Span() != loc.InvalidSpan() || tc.replacement.Text() != "" || n.Span() != span || n.Text() != text || restoreNode(t, n) != restored {
				t.Fatal("concrete replacement changed old fields or inherited source metadata")
			}
			got, ok = n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }})
			if ok || got != n {
				t.Fatal("root Leave stop was ignored")
			}
		})
	}
	t.Run("exact diagnostics and retained lifecycle reuse", func(t *testing.T) {
		p := pgparser.New()
		prepareNode, err := p.ParseOneStmt(prefix + `PREPARE "Ré" (INT) AS SELECT 1`)
		if err != nil {
			t.Fatal(err)
		}
		executeNode, err := p.ParseOneStmt(prefix + `EXECUTE "Ré" (1, 'é')`)
		if err != nil {
			t.Fatal(err)
		}
		prepare, execute := prepareNode.(*ast.PrepareStmt), executeNode.(*ast.ExecuteStmt)
		param, query, arg := prepare.Params[0], prepare.Stmt, execute.Args[0]
		paramSpan, querySpan, argSpan := param.Span(), query.Span(), arg.Span()
		prepareBefore, executeBefore := *prepare, *execute
		keywordSQL := prefix + "DEALLOCATE PREPARE ;"
		keywordNode, err := p.ParseOneStmt(keywordSQL)
		if err != nil {
			t.Fatal(err)
		}
		keywordName, ok := keywordNode.(*ast.DeallocateStmt)
		if !ok || keywordName.All || keywordName.Name != identFor(t, keywordSQL, "prepare", "PREPARE") || restoreNode(t, keywordName) != `DEALLOCATE PREPARE "prepare"` {
			t.Fatalf("PREPARE keyword as lifecycle name = %#v", keywordNode)
		}
		for _, bad := range []struct{ body, token string }{
			{"PREPARE p AS    ;", ";"},
			{"PREPARE p(      );", ")"},
			{"EXECUTE        ;", ";"},
			{"EXECUTE p(     ;", ";"},
			{"DEALLOCATE     ;", ";"},
			{"DEALLOCATE PREPARE 1 ;", "1"},
		} {
			sql := prefix + bad.body
			n, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if n != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid lifecycle statement %q = %T/%v", bad.body, n, err)
			}
			start := len(prefix) + strings.Index(bad.body, bad.token)
			wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(bad.token))}
			wantMessage := "syntax error at line 2 near \"" + bad.body + "\""
			diagnostics := pgparser.ParseDiagnostics(err)
			if parseErr.Message != wantMessage || parseErr.Position != int(wantSpan.End) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != wantMessage || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("exact lifecycle diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt("DEALLOCATE ALL")
			if err != nil {
				t.Fatal(err)
			}
			recovered := fresh.(*ast.DeallocateStmt)
			if !recovered.All || recovered.Name != (lex.Ident{}) || !reflect.DeepEqual(*prepare, prepareBefore) || !reflect.DeepEqual(*execute, executeBefore) || prepare.Params[0] != param || prepare.Stmt != query || execute.Args[0] != arg || param.Span() != paramSpan || query.Span() != querySpan || arg.Span() != argSpan || restoreString(t, prepare) != `PREPARE "Ré" (INTEGER) AS SELECT 1` || restoreString(t, execute) != `EXECUTE "Ré" (1, 'é')` {
				t.Fatal("success/failure/success reuse changed retained native fields or children")
			}
		}
	})
}

func TestTableMaintenanceConstructionAlignment(t *testing.T) {
	const prefix = "/*维护é*/ "
	spanOf := func(sql, raw string, after int) loc.Span {
		start := strings.Index(sql[after:], raw) + after
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkRoot := func(t *testing.T, sql, body string, n ast.StmtNode) {
		t.Helper()
		want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}
		if raw, err := n.Span().Slice(sql); err != nil || raw != body || n.Span() != want || n.Text() != sql {
			t.Fatalf("root span/text = %v %q %q / %v", n.Span(), raw, n.Text(), err)
		}
	}
	sourceTable := func(sql, raw string, after int) *ast.TableName {
		span := spanOf(sql, raw, after)
		var parts []lex.Ident
		position := int(span.Start)
		for _, part := range strings.Split(raw, ".") {
			ident := lex.Ident{Name: part, Raw: part, Span: loc.Span{Start: loc.ByteOffset(position), End: loc.ByteOffset(position + len(part))}}
			if strings.HasPrefix(part, `"`) {
				ident.Name, ident.Quote = strings.ReplaceAll(part[1:len(part)-1], `""`, `"`), lex.QuoteDouble
			}
			parts = append(parts, ident)
			position += len(part) + 1
		}
		n := &ast.TableName{BaseTableRef: pkast.BaseTableRef{Name: ast.QualifiedName{Parts: parts, Span: span}}}
		n.SetSpan(span)
		return n
	}
	syntheticTable := func(raw string, stamped bool) *ast.TableName {
		var parts []lex.Ident
		for _, part := range strings.Split(raw, ".") {
			parts = append(parts, lex.Ident{Name: part})
		}
		n := &ast.TableName{BaseTableRef: pkast.BaseTableRef{Name: ast.QualifiedName{Parts: parts, Span: loc.Span{}}}}
		if stamped {
			n.SetSpan(loc.Span{})
		}
		return n
	}
	observe := func(t *testing.T, n ast.Node, want []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
			leave: func(node ast.Node) (ast.Node, bool) { return node, true },
		})
		if !ok || got != n || !reflect.DeepEqual(entered, want) {
			t.Fatalf("visitor order/identity = %v / %#v, want %#v", ok, entered, want)
		}
	}
	for _, tc := range []struct {
		name, body, behavior, restored string
		tables                         []string
		only                           bool
	}{
		{name: "truncate default", body: "TRUNCATE a", behavior: "RESTRICT", tables: []string{"a"}, restored: `TRUNCATE TABLE "a" RESTRICT`},
		{name: "truncate continue identity loss", body: "TRUNCATE TABLE a CONTINUE IDENTITY RESTRICT", behavior: "RESTRICT", tables: []string{"a"}, restored: `TRUNCATE TABLE "a" RESTRICT`},
		{name: "truncate restart duplicates", body: "TRUNCATE ONLY a, a RESTART IDENTITY CASCADE", behavior: "CASCADE", only: true, tables: []string{"a", "a"}, restored: `TRUNCATE TABLE ONLY "a", "a" RESTART IDENTITY CASCADE`},
		{name: "truncate later only", body: "TRUNCATE a, ONLY b", behavior: "RESTRICT", tables: []string{"a", "b"}, restored: `TRUNCATE TABLE "a", ONLY "b" RESTRICT`},
		{name: "truncate star loss", body: "TRUNCATE a *", behavior: "RESTRICT", tables: []string{"a"}, restored: `TRUNCATE TABLE "a" RESTRICT`},
		{name: "truncate quoted target", body: `TRUNCATE "库"."表"`, behavior: "RESTRICT", tables: []string{`"库"."表"`}, restored: `TRUNCATE TABLE "库"."表" RESTRICT`},
		{name: "truncate only parentheses", body: "TRUNCATE ONLY (a)", behavior: "RESTRICT", only: true, tables: []string{"a"}, restored: `TRUNCATE TABLE ONLY "a" RESTRICT`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.TruncateTableStmt)
			var tables []*ast.TableName
			after := len(prefix)
			for _, raw := range tc.tables {
				table := sourceTable(sql, raw, after)
				tables = append(tables, table)
				after = int(table.Span().End)
			}
			want := &ast.TruncateTableStmt{Table: tables[0], Tables: tables, Only: tc.only, Behavior: tc.behavior}
			want.RestartIdentity = strings.Contains(tc.body, "RESTART IDENTITY")
			if strings.Contains(tc.body, ", ONLY b") {
				want.LaterOnly = []bool{false, true}
			}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, tc.body, n)
			if !reflect.DeepEqual(n, want) || n.Table != n.Tables[0] || len(n.Tables) == 2 && n.Tables[0] == n.Tables[1] {
				t.Fatalf("truncate targets/defaults/alias = %#v, want %#v", n, want)
			}
			observe(t, n, []ast.Node{n, n.Table})
			if actual := restoreString(t, n); actual != tc.restored {
				t.Fatalf("truncate restore = %q, want %q", actual, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, modeSQL string
		mode          int
		nowait        bool
	}{
		{name: "lock default", mode: ast.AccessExclusiveLock},
		{name: "lock access share", modeSQL: "ACCESS SHARE", mode: ast.AccessShareLock, nowait: true},
		{name: "lock row share", modeSQL: "ROW SHARE", mode: ast.RowShareLock},
		{name: "lock row exclusive", modeSQL: "ROW EXCLUSIVE", mode: ast.RowExclusiveLock},
		{name: "lock share update exclusive", modeSQL: "SHARE UPDATE EXCLUSIVE", mode: ast.ShareUpdateExclusiveLock},
		{name: "lock share", modeSQL: "SHARE", mode: ast.ShareLock},
		{name: "lock share row exclusive", modeSQL: "SHARE ROW EXCLUSIVE", mode: ast.ShareRowExclusiveLock},
		{name: "lock exclusive", modeSQL: "EXCLUSIVE", mode: ast.ExclusiveLock},
		{name: "lock access exclusive", modeSQL: "ACCESS EXCLUSIVE", mode: ast.AccessExclusiveLock, nowait: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "LOCK TABLE ONLY a, a"
			if tc.modeSQL != "" {
				body += " IN " + tc.modeSQL + " MODE"
			}
			if tc.nowait {
				body += " NOWAIT"
			}
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.LockStmt)
			firstName := sourceTable(sql, "a", len(prefix))
			secondName := sourceTable(sql, "a", int(firstName.Span().End))
			first := &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: firstName, Alias: lex.Ident{Span: loc.InvalidSpan()}}, Only: true}
			first.SetSpan(spanOf(sql, "ONLY a", len(prefix)))
			second := &ast.TableSource{BaseTableSource: pkast.BaseTableSource{Source: secondName, Alias: lex.Ident{Span: loc.InvalidSpan()}}}
			second.SetSpan(secondName.Span())
			list := &ast.List{Items: []ast.Node{first, second}}
			list.SetSpan(loc.Cover(first.Span(), second.Span()))
			want := &ast.LockStmt{Relations: list, Mode: tc.mode, Nowait: tc.nowait}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, body, n)
			if !reflect.DeepEqual(n, want) || n.Relations.Items[0] == n.Relations.Items[1] {
				t.Fatalf("lock list/defaults = %#v, want %#v", n, want)
			}
			a, b := n.Relations.Items[0].(*ast.TableSource), n.Relations.Items[1].(*ast.TableSource)
			observe(t, n, []ast.Node{n, n.Relations, a, a.Source, b, b.Source})
			wantSQL := strings.Replace(body, "ONLY a, a", `ONLY "a", "a"`, 1)
			if tc.modeSQL == "" {
				wantSQL += " IN ACCESS EXCLUSIVE MODE"
			}
			if got := restoreString(t, n); got != wantSQL {
				t.Fatalf("lock Restore = %q, want %q", got, wantSQL)
			}
		})
	}
	for _, tc := range []struct {
		name, body, table, index, restored string
		verbose                            bool
	}{
		{name: "cluster0 options relation", body: "CLUSTER (verbose false, verbose true, extra 3) app.t USING idx", table: "app.t", index: "idx", verbose: true, restored: `CLUSTER VERBOSE "app"."t" USING "idx"`},
		{name: "cluster1 options all", body: "CLUSTER (extra 1)", restored: "CLUSTER"},
		{name: "cluster2 relation", body: "CLUSTER VERBOSE app.t USING idx", table: "app.t", index: "idx", verbose: true, restored: `CLUSTER VERBOSE "app"."t" USING "idx"`},
		{name: "cluster3 all", body: "CLUSTER VERBOSE", verbose: true, restored: "CLUSTER VERBOSE"},
		{name: "cluster4 legacy", body: "CLUSTER VERBOSE idx ON app.t", table: "app.t", index: "idx", verbose: true, restored: `CLUSTER VERBOSE "app"."t" USING "idx"`},
		{name: "cluster plain all", body: "CLUSTER", restored: "CLUSTER"},
		{name: "cluster plain relation", body: "CLUSTER app.t", table: "app.t", restored: `CLUSTER "app"."t"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.ClusterStmt)
			want := &ast.ClusterStmt{Verbose: tc.verbose}
			if tc.table != "" {
				want.Table = syntheticTable(tc.table, false)
			}
			if tc.index != "" {
				want.Index = syntheticTable(tc.index, true)
			}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, tc.body, n)
			if !reflect.DeepEqual(n, want) {
				t.Fatalf("cluster native/synthetic defaults = %#v / %#v, want %#v / %#v", n, n.Table, want, want.Table)
			}
			seen := []ast.Node{n}
			if n.Table != nil {
				seen = append(seen, n.Table)
			}
			if n.Index != nil {
				seen = append(seen, n.Index)
			}
			observe(t, n, seen)
			if actual := restoreString(t, n); actual != tc.restored {
				t.Fatalf("cluster restore = %q, want %q", actual, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body, kind, object, restored string
		concurrently, verbose              bool
	}{
		{name: "reindex0 index", body: "REINDEX INDEX app.ix", kind: "INDEX", object: "app.ix", restored: `REINDEX INDEX "app"."ix"`},
		{name: "reindex0 table options", body: "REINDEX (verbose false, verbose true) TABLE CONCURRENTLY app.t", kind: "TABLE", object: "app.t", concurrently: true, verbose: true, restored: `REINDEX (VERBOSE FALSE, VERBOSE TRUE) TABLE CONCURRENTLY "app"."t"`},
		{name: "reindex1 schema", body: `REINDEX SCHEMA "模式"`, kind: "SCHEMA", object: "模式", restored: `REINDEX SCHEMA "模式"`},
		{name: "reindex1 schema concurrently", body: "REINDEX (other 1) SCHEMA CONCURRENTLY app", kind: "SCHEMA", object: "app", concurrently: true, restored: `REINDEX ("other" 1) SCHEMA CONCURRENTLY "app"`},
		{name: "reindex2 system no name", body: "REINDEX SYSTEM", kind: "SYSTEM", restored: "REINDEX SYSTEM"},
		{name: "reindex2 database no name", body: "REINDEX DATABASE CONCURRENTLY", kind: "DATABASE", concurrently: true, restored: "REINDEX DATABASE CONCURRENTLY"},
		{name: "reindex2 system named", body: "REINDEX (verbose) SYSTEM db", kind: "SYSTEM", object: "db", verbose: true, restored: `REINDEX (VERBOSE) SYSTEM "db"`},
		{name: "reindex2 database named", body: "REINDEX DATABASE db", kind: "DATABASE", object: "db", restored: `REINDEX DATABASE "db"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.ReindexStmt)
			checkRoot(t, sql, tc.body, n)
			if n.ObjectType != tc.kind || n.Name != tc.object || n.Concurrently != tc.concurrently || n.Verbose != tc.verbose || restoreString(t, n) != tc.restored {
				t.Fatalf("reindex = %#v / %q, want %q", n, restoreString(t, n), tc.restored)
			}
			order := []ast.Node{n}
			if n.Options != nil {
				order = append(order, n.Options)
				for _, option := range n.Options.Items {
					order = append(order, option)
					if arg := option.(*ast.DefElem).Arg; arg != nil {
						order = append(order, arg)
					}
				}
			}
			if n.Relation != nil {
				order = append(order, n.Relation)
			}
			observe(t, n, order)
		})
	}
	for _, tc := range []struct {
		name, body, restored string
		concurrently, noData bool
	}{
		{name: "refresh default", body: "REFRESH MATERIALIZED VIEW app.v", restored: `REFRESH MATERIALIZED VIEW "app"."v"`},
		{name: "refresh explicit data loss", body: "REFRESH MATERIALIZED VIEW app.v WITH DATA", restored: `REFRESH MATERIALIZED VIEW "app"."v"`},
		{name: "refresh no data", body: "REFRESH MATERIALIZED VIEW CONCURRENTLY app.v WITH NO DATA", concurrently: true, noData: true, restored: `REFRESH MATERIALIZED VIEW CONCURRENTLY "app"."v" WITH NO DATA`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.RefreshMatViewStmt)
			want := &ast.RefreshMatViewStmt{Concurrently: tc.concurrently, Table: syntheticTable("app.v", false), NoData: tc.noData, DataSpecified: tc.noData}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, tc.body, n)
			if !reflect.DeepEqual(n, want) || restoreString(t, n) != tc.restored {
				t.Fatalf("refresh/default flags = %#v, want %#v", n, want)
			}
			observe(t, n, []ast.Node{n, n.Table})
		})
	}
	for _, tc := range []struct {
		name, body string
	}{
		{name: "truncate root visitor", body: "TRUNCATE a, b"},
		{name: "lock root visitor", body: "LOCK a, b"},
		{name: "cluster root visitor", body: "CLUSTER a USING idx"},
		{name: "reindex root visitor", body: "REINDEX INDEX idx"},
		{name: "refresh root visitor", body: "REFRESH MATERIALIZED VIEW v"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, prefix+tc.body)
			var replacement, typedNil ast.Node
			switch root := n.(type) {
			case *ast.TruncateTableStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.TruncateTableStmt)(nil)
			case *ast.LockStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.LockStmt)(nil)
			case *ast.ClusterStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.ClusterStmt)(nil)
			case *ast.ReindexStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.ReindexStmt)(nil)
			case *ast.RefreshMatViewStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.RefreshMatViewStmt)(nil)
			}
			entered, left := 0, 0
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { entered++; return replacement, true },
				leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
			})
			if !ok || got != replacement || entered != 1 || left != 1 {
				t.Fatalf("root replacement/skip = %T/%v %d/%d", got, ok, entered, left)
			}
			for _, bad := range []ast.Node{nil, typedNil, &ast.String{Str: "wrong"}} {
				left = 0
				got, ok = n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) { return bad, false },
					leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
				})
				if ok || got != bad || left != 0 {
					t.Fatalf("root rejection = %T/%v %d", got, ok, left)
				}
			}
			got, ok = n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { return node, true },
				leave: func(node ast.Node) (ast.Node, bool) { return node, false },
			})
			if ok || got != n {
				t.Fatalf("root Leave rejection = %T/%v", got, ok)
			}
		})
	}
	for _, tc := range []struct {
		name, body string
	}{
		{name: "truncate child writeback", body: "TRUNCATE a, b"},
		{name: "cluster child writeback", body: "CLUSTER a USING idx"},
		{name: "refresh child writeback", body: "REFRESH MATERIALIZED VIEW v"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, prefix+tc.body)
			var original *ast.TableName
			var originalIndex *ast.TableName
			var replacementRoot ast.Node
			switch root := n.(type) {
			case *ast.TruncateTableStmt:
				copy := *root
				original, replacementRoot = root.Table, &copy
			case *ast.ClusterStmt:
				copy := *root
				original, replacementRoot = root.Table, &copy
				originalIndex = root.Index
			case *ast.RefreshMatViewStmt:
				copy := *root
				original, replacementRoot = root.Table, &copy
			}
			replacement := syntheticTable("replacement", false)
			replacementIndex := syntheticTable("replacement_index", true)
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if node == n {
						return replacementRoot, false
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) {
					if node == original {
						return replacement, true
					}
					if originalIndex != nil && node == originalIndex {
						return replacementIndex, true
					}
					return node, true
				},
			})
			if !ok || got != replacementRoot {
				t.Fatalf("root writeback = %T/%v", got, ok)
			}
			switch root := replacementRoot.(type) {
			case *ast.TruncateTableStmt:
				if root.Table != replacement || root.Tables[0] != original || n.(*ast.TruncateTableStmt).Table != original {
					t.Fatal("truncate visitor must replace only Table, leaving Tables unchanged")
				}
			case *ast.ClusterStmt:
				if root.Table != replacement || root.Index != replacementIndex || n.(*ast.ClusterStmt).Table != original || n.(*ast.ClusterStmt).Index != originalIndex {
					t.Fatal("cluster table/index writeback changed")
				}
			case *ast.RefreshMatViewStmt:
				if root.Table != replacement || n.(*ast.RefreshMatViewStmt).Table != original {
					t.Fatal("refresh table writeback changed")
				}
			}
			got, ok = n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { return node, node != original },
			})
			if ok || got != n {
				t.Fatalf("child rejection = %T/%v", got, ok)
			}
			for _, bad := range []ast.Node{nil, (*ast.TableName)(nil), &ast.String{Str: "wrong"}} {
				got, ok = n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) {
						if node == original {
							return bad, false
						}
						return node, false
					},
					leave: func(node ast.Node) (ast.Node, bool) { return node, true },
				})
				if ok || got != n {
					t.Fatalf("table child Enter rejection = %T/%v", got, ok)
				}
			}
		})
	}
	t.Run("lock list and item writeback", func(t *testing.T) {
		n := mustParseOne(t, prefix+"LOCK a, b").(*ast.LockStmt)
		original := n.Relations
		first, second := original.Items[0], original.Items[1]
		root := *n
		list := *original
		list.Items = append([]ast.Node(nil), original.Items...)
		replacement := &ast.TableSource{}
		var seen []ast.Node
		got, ok := n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) {
				seen = append(seen, node)
				if node == n {
					return &root, false
				}
				if node == original {
					return &list, false
				}
				return node, true
			},
			leave: func(node ast.Node) (ast.Node, bool) {
				if node == first {
					return replacement, true
				}
				return node, true
			},
		})
		if !ok || got != &root || root.Relations != &list || root.Relations.Items[0] != replacement || root.Relations.Items[1] != second || n.Relations != original || original.Items[0] != first || !reflect.DeepEqual(seen, []ast.Node{n, original, first, second}) {
			t.Fatalf("lock writeback = %T/%v %#v", got, ok, seen)
		}
		for _, bad := range []ast.Node{nil, (*ast.List)(nil), &ast.String{Str: "wrong"}} {
			got, ok = n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { return node, node == original },
				leave: func(node ast.Node) (ast.Node, bool) {
					if node == original {
						return bad, true
					}
					return node, true
				},
			})
			if ok || got != n || n.Relations != original {
				t.Fatalf("lock concrete list rejection = %T/%v", got, ok)
			}
		}
		firstSource := original.Items[0].(*ast.TableSource)
		secondSource := original.Items[1].(*ast.TableSource)
		originalName, secondName := firstSource.Source, secondSource.Source
		replacementName := syntheticTable("new_name", true)
		got, ok = n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, false },
			leave: func(node ast.Node) (ast.Node, bool) {
				if node == originalName {
					return replacementName, true
				}
				return node, true
			},
		})
		if !ok || got != n || n.Relations != original || original.Items[0] != firstSource || firstSource.Source != replacementName || secondSource.Source != secondName {
			t.Fatalf("lock source writeback = %T/%v", got, ok)
		}
		got, ok = n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, false },
			leave: func(node ast.Node) (ast.Node, bool) { return node, node != replacementName },
		})
		if ok || got != n || firstSource.Source != replacementName {
			t.Fatalf("lock source rejection = %T/%v", got, ok)
		}
	})
	t.Run("maintenance exact diagnostics and reuse", func(t *testing.T) {
		p := pgparser.New()
		valid := prefix + "TRUNCATE ONLY a, a CASCADE"
		stmt, err := p.ParseOneStmt(valid)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.TruncateTableStmt)
		first, second := n.Tables[0], n.Tables[1]
		before := restoreString(t, n)
		for _, tc := range []struct {
			body, near string
		}{
			{body: "TRUNCATE ;", near: `"*é*/\nTRUNCATE ;"`},
			{body: "LOCK TABLE ;", near: `"é*/\nLOCK TABLE ;"`},
			{body: "CLUSTER (verbose) app.t USING ;", near: `"verbose) app.t USING ;"`},
			{body: "REINDEX INDEX ;", near: `"REINDEX INDEX ;"`},
			{body: "REFRESH MATERIALIZED VIEW ;", near: `"MATERIALIZED VIEW ;"`},
		} {
			sql := "/*é*/\n" + tc.body
			bad, parseErr := p.ParseOneStmt(sql)
			var native *pgparser.ParseError
			message := "syntax error at line 2 near " + tc.near
			span := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			diagnostics := pgparser.ParseDiagnostics(parseErr)
			if bad != nil || !errors.As(parseErr, &native) || native.Position != len(sql) || native.Span != span || native.Message != message || len(diagnostics) != 1 {
				t.Fatalf("maintenance error for %q = %T / %#v / %v", sql, bad, native, parseErr)
			}
			if diagnostics[0].Code != "42000" || diagnostics[0].Span != span || diagnostics[0].Message != message || !errors.Is(diagnostics[0], native) {
				t.Fatalf("maintenance diagnostic = %#v", diagnostics[0])
			}
			fresh, recoverErr := p.ParseOneStmt(valid)
			if recoverErr != nil {
				t.Fatal(recoverErr)
			}
			other := fresh.(*ast.TruncateTableStmt)
			if other == n || &other.Tables[0] == &n.Tables[0] || other.Tables[0] == first || other.Tables[1] == second || n.Table != first || n.Tables[0] != first || n.Tables[1] != second || restoreString(t, n) != before {
				t.Fatal("parser reuse changed table pointers, slice ownership or fields")
			}
			checkRoot(t, valid, valid[len(prefix):], n)
		}
	})
}

func TestCommentSecurityLabelConstructionAlignment(t *testing.T) {
	const prefix = "/*注释é*/ "
	checkRoot := func(t *testing.T, sql, body string, n ast.StmtNode) {
		t.Helper()
		want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}
		if raw, err := n.Span().Slice(sql); err != nil || raw != body || n.Span() != want || n.Text() != sql {
			t.Fatalf("root span/text = %v %q %q / %v", n.Span(), raw, n.Text(), err)
		}
	}
	for _, tc := range []struct {
		name, target, kind, suffix, restoredTarget string
		object, parent, extra                      []string
	}{
		{name: "comment0 table", target: `TABLE app."表"`, kind: "table", object: []string{"app", "表"}, restoredTarget: `TABLE "app"."表"`},
		{name: "comment1 column", target: "COLUMN app.t.c", kind: "column", object: []string{"app", "t", "c"}, restoredTarget: `COLUMN "app"."t"."c"`},
		{name: "comment2 schema", target: `SCHEMA "模式"`, kind: "schema", object: []string{"模式"}, restoredTarget: `SCHEMA "模式"`},
		{name: "comment3 type", target: "TYPE app.widget", kind: "type", object: []string{"app", "widget"}, restoredTarget: `TYPE "app"."widget"`},
		{name: "comment4 domain", target: "DOMAIN app.d", kind: "domain", object: []string{"app", "d"}, restoredTarget: `DOMAIN "app"."d"`},
		{name: "comment5 aggregate", target: "AGGREGATE app.agg(int)", kind: "aggregate", object: []string{"app", "agg"}, suffix: `(INTEGER)`, restoredTarget: `AGGREGATE "app"."agg"(INTEGER)`},
		{name: "comment6 function", target: "FUNCTION app.f(int, text)", kind: "function", object: []string{"app", "f"}, suffix: `(INTEGER, "text")`, restoredTarget: `FUNCTION "app"."f"(INTEGER, "text")`},
		{name: "comment7 procedure", target: "PROCEDURE app.p(text)", kind: "procedure", object: []string{"app", "p"}, suffix: `("text")`, restoredTarget: `PROCEDURE "app"."p"("text")`},
		{name: "comment8 routine", target: "ROUTINE app.r()", kind: "routine", object: []string{"app", "r"}, suffix: "()", restoredTarget: `ROUTINE "app"."r"()`},
		{name: "comment9 operator", target: "OPERATOR app.+(int, int)", kind: "operator", object: []string{"app", "+"}, suffix: `(INTEGER, INTEGER)`, restoredTarget: `OPERATOR "app".+(INTEGER, INTEGER)`},
		{name: "comment10 table constraint", target: "CONSTRAINT ck ON app.t", kind: "tabconstraint", object: []string{"ck"}, parent: []string{"app", "t"}, restoredTarget: `CONSTRAINT "ck" ON "app"."t"`},
		{name: "comment11 domain constraint", target: "CONSTRAINT ck ON DOMAIN app.d", kind: "domconstraint", object: []string{"ck"}, parent: []string{"app", "d"}, restoredTarget: `CONSTRAINT "ck" ON DOMAIN "app"."d"`},
		{name: "comment12 policy", target: "POLICY pol ON app.t", kind: "policy", object: []string{"pol"}, parent: []string{"app", "t"}, restoredTarget: `POLICY "pol" ON "app"."t"`},
		{name: "comment13 transform", target: "TRANSFORM FOR app.widget LANGUAGE plpgsql", kind: "transform", suffix: `"app"."widget"`, extra: []string{"plpgsql"}, restoredTarget: `TRANSFORM FOR "app"."widget" LANGUAGE "plpgsql"`},
		{name: "comment14 operator class", target: "OPERATOR CLASS app.oc USING btree", kind: "operator class", object: []string{"app", "oc"}, extra: []string{"btree"}, restoredTarget: `OPERATOR CLASS "app"."oc" USING "btree"`},
		{name: "comment15 operator family", target: "OPERATOR FAMILY app.ofam USING btree", kind: "operator family", object: []string{"app", "ofam"}, extra: []string{"btree"}, restoredTarget: `OPERATOR FAMILY "app"."ofam" USING "btree"`},
		{name: "comment16 large object", target: "LARGE OBJECT 42", kind: "large object", object: []string{"42"}, restoredTarget: "LARGE OBJECT 42"},
		{name: "comment17 wrapper", target: "FOREIGN DATA WRAPPER fdw", kind: "foreign data wrapper", object: []string{"fdw"}, restoredTarget: `FOREIGN DATA WRAPPER "fdw"`},
		{name: "comment18 cast", target: "CAST (int AS text)", kind: "cast", suffix: `"int4" AS "text"`, restoredTarget: `CAST ("int4" AS "text")`},
		{name: "comment19 event trigger", target: "EVENT TRIGGER ev", kind: "event trigger", object: []string{"ev"}, restoredTarget: `EVENT TRIGGER "ev"`},
		{name: "column catalog dropped", target: "COLUMN catalog.app.t.c", kind: "column", object: []string{"app", "t", "c"}, restoredTarget: `COLUMN "app"."t"."c"`},
		{name: "quoted escaped name", target: `TABLE "a""b"."表"`, kind: "table", object: []string{`a"b`, "表"}, restoredTarget: `TABLE "a""b"."表"`},
		{name: "function unspecified", target: "FUNCTION app.f", kind: "function", object: []string{"app", "f"}, restoredTarget: `FUNCTION "app"."f"`},
		{name: "aggregate star", target: "AGGREGATE app.agg(*)", kind: "aggregate", object: []string{"app", "agg"}, suffix: "(*)", restoredTarget: `AGGREGATE "app"."agg"(*)`},
		{name: "operator unary none", target: "OPERATOR +(NONE, int)", kind: "operator", object: []string{"+"}, suffix: `(NONE, INTEGER)`, restoredTarget: `OPERATOR +(NONE, INTEGER)`},
		{name: "large float spelling", target: "LARGE OBJECT -1.25", kind: "large object", object: []string{"-1.25"}, restoredTarget: "LARGE OBJECT -1.25"},
	} {
		texts := []struct {
			name, source, restored string
		}{
			{name: "text", source: `'值''é'`, restored: `'值''é'`},
		}
		if strings.HasPrefix(tc.name, "comment") {
			texts = append(texts,
				struct {
					name, source, restored string
				}{name: "empty", source: "''", restored: "NULL"},
				struct {
					name, source, restored string
				}{name: "null", source: "NULL", restored: "NULL"})
		}
		for _, text := range texts {
			t.Run(tc.name+" "+text.name, func(t *testing.T) {
				body := "COMMENT ON " + tc.target + " IS " + text.source
				sql := prefix + body
				n := mustParseOne(t, sql).(*ast.CommentStmt)
				want := &ast.CommentStmt{ObjectType: tc.kind, ObjectName: tc.object, ParentName: tc.parent, ExtraName: tc.extra, Suffix: tc.suffix}
				if text.name == "text" {
					value := "值'é"
					want.Comment = &value
				}
				want.SetSpan(n.Span())
				want.SetText(sql)
				checkRoot(t, sql, body, n)
				if !reflect.DeepEqual(n, want) {
					t.Fatalf("comment fields/nilness = %#v, want %#v", n, want)
				}
				var out strings.Builder
				if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != "COMMENT ON "+tc.restoredTarget+" IS "+text.restored {
					t.Fatalf("comment restore = %q / %v", out.String(), err)
				}
				var entered, left []ast.Node
				got, ok := n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false },
					leave: func(node ast.Node) (ast.Node, bool) { left = append(left, node); return node, true },
				})
				if !ok || got != n || !reflect.DeepEqual(entered, []ast.Node{n}) || !reflect.DeepEqual(left, []ast.Node{n}) {
					t.Fatalf("comment is not a concrete leaf: %v / %#v / %#v", ok, entered, left)
				}
			})
		}
	}
	for _, tc := range []struct {
		name, providerSource, provider, target, kind, object, restoredTarget string
	}{
		{name: "security0 no provider", target: "TABLE app.t", kind: "TABLE", object: "app.t", restoredTarget: `TABLE "app.t"`},
		{name: "security0 provider", providerSource: ` FOR '供''应'`, provider: "供'应", target: "TABLE app.t", kind: "TABLE", object: "app.t", restoredTarget: `TABLE "app.t"`},
		{name: "security1 no provider", target: "COLUMN app.t.c", kind: "COLUMN", object: "app.t.c", restoredTarget: `COLUMN "app.t.c"`},
		{name: "security1 provider", providerSource: " FOR sepgsql", provider: "sepgsql", target: "COLUMN app.t.c", kind: "COLUMN", object: "app.t.c", restoredTarget: `COLUMN "app.t.c"`},
		{name: "security2 no provider", target: `ROLE "用户"`, kind: "ROLE", object: "用户", restoredTarget: `ROLE "用户"`},
		{name: "security2 provider", providerSource: " FOR sepgsql", provider: "sepgsql", target: `ROLE "用户"`, kind: "ROLE", object: "用户", restoredTarget: `ROLE "用户"`},
		{name: "security empty provider loss", providerSource: " FOR ''", target: "SCHEMA app", kind: "SCHEMA", object: "app", restoredTarget: `SCHEMA "app"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "SECURITY LABEL" + tc.providerSource + " ON " + tc.target + " IS '标''签'"
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.SecurityLabelStmt)
			want := &ast.SecurityLabelStmt{Provider: tc.provider, ObjectType: tc.kind, ObjectName: tc.object, Label: "标'签"}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, body, n)
			if !reflect.DeepEqual(n, want) {
				t.Fatalf("security label = %#v, want %#v", n, want)
			}
			providerSQL := ""
			if tc.provider != "" {
				providerSQL = ` FOR "` + tc.provider + `"`
			}
			var out strings.Builder
			if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil || out.String() != "SECURITY LABEL"+providerSQL+" ON "+tc.restoredTarget+" IS '标''签'" {
				t.Fatalf("security label restore = %q / %v", out.String(), err)
			}
		})
	}
	for _, tc := range []struct {
		name, sql string
	}{
		{name: "comment leaf visitor", sql: "COMMENT ON CONSTRAINT ck ON app.t IS 'x'"},
		{name: "security leaf visitor", sql: "SECURITY LABEL ON TABLE app.t IS 'x'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, prefix+tc.sql)
			var replacement, typedNil ast.Node
			switch root := n.(type) {
			case *ast.CommentStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.CommentStmt)(nil)
			case *ast.SecurityLabelStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.SecurityLabelStmt)(nil)
			}
			for _, skip := range []bool{false, true} {
				entered, left := 0, 0
				got, ok := n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) {
						entered++
						if node != n {
							t.Fatalf("unexpected annotation child %T", node)
						}
						return replacement, skip
					},
					leave: func(node ast.Node) (ast.Node, bool) {
						left++
						if node != replacement {
							t.Fatal("Enter replacement was not passed to Leave")
						}
						return node, true
					},
				})
				if !ok || got != replacement || entered != 1 || left != 1 {
					t.Fatalf("leaf replacement/skip = %T/%v %d/%d", got, ok, entered, left)
				}
			}
			for _, bad := range []ast.Node{nil, typedNil, &ast.String{Str: "wrong"}} {
				left := 0
				got, ok := n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) { return bad, false },
					leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
				})
				if ok || got != bad || left != 0 {
					t.Fatalf("leaf root rejection = %T/%v %d", got, ok, left)
				}
			}
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { return node, false },
			})
			if ok || got != n {
				t.Fatalf("leaf Leave rejection = %T/%v", got, ok)
			}
		})
	}
	t.Run("annotation ownership and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		sql := prefix + "COMMENT ON CONSTRAINT ck ON app.t IS 'kept'"
		stmt, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.CommentStmt)
		text := n.Comment
		object, parent := n.ObjectName, n.ParentName
		for range 2 {
			fresh, parseErr := p.ParseOneStmt(sql)
			if parseErr != nil {
				t.Fatal(parseErr)
			}
			other := fresh.(*ast.CommentStmt)
			if other == n || other.Comment == text || &other.ObjectName[0] == &object[0] || &other.ParentName[0] == &parent[0] {
				t.Fatal("separate annotations share mutable storage")
			}
			*other.Comment, other.ObjectName[0], other.ParentName[0] = "changed", "changed", "changed"
			if n.Comment != text || *text != "kept" || object[0] != "ck" || parent[0] != "app" {
				t.Fatal("a later annotation overwrote retained fields")
			}
		}
		if _, parseErr := p.ParseOneStmt("COMMENT ON TABLE t IS ;"); parseErr == nil {
			t.Fatal("incomplete comment accepted")
		}
		fresh, parseErr := p.ParseOneStmt("COMMENT ON TABLE t IS ''")
		if parseErr != nil || fresh.(*ast.CommentStmt).Comment != nil || n.Comment != text || *text != "kept" {
			t.Fatalf("empty comment or recovery = %T / %v", fresh, parseErr)
		}
		checkRoot(t, sql, sql[len(prefix):], n)
	})
	t.Run("annotation exact diagnostics", func(t *testing.T) {
		for _, tc := range []struct {
			body, near string
		}{
			{body: "COMMENT ON TABLE t IS ;", near: `"COMMENT ON TABLE t IS ;"`},
			{body: "COMMENT ON CONSTRAINT c ON ;", near: `"CONSTRAINT c ON ;"`},
			{body: "COMMENT ON FUNCTION f(int) IS ;", near: `"FUNCTION f(int) IS ;"`},
			{body: "SECURITY LABEL ON TABLE t IS ;", near: `"LABEL ON TABLE t IS ;"`},
			{body: "SECURITY LABEL FOR p ON COLUMN t.c IS ;", near: `"ON COLUMN t.c IS ;"`},
			{body: "SECURITY LABEL ON ROLE r IS ;", near: `"LABEL ON ROLE r IS ;"`},
		} {
			p := pgparser.New()
			sql := "/*é*/\n" + tc.body
			stmt, err := p.ParseOneStmt(sql)
			var native *pgparser.ParseError
			message := "syntax error at line 2 near " + tc.near
			span := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			diagnostics := pgparser.ParseDiagnostics(err)
			if stmt != nil || !errors.As(err, &native) || native.Message != message || native.Position != len(sql) || native.Span != span || len(diagnostics) != 1 {
				t.Fatalf("annotation error for %q = %T / %#v / %v", sql, stmt, native, err)
			}
			if diagnostics[0].Code != "42000" || diagnostics[0].Message != message || diagnostics[0].Span != span || !errors.Is(diagnostics[0], native) {
				t.Fatalf("annotation diagnostic = %#v", diagnostics[0])
			}
			good, recoverErr := p.ParseOneStmt("SECURITY LABEL ON TABLE t IS ''")
			if recoverErr != nil || good.(*ast.SecurityLabelStmt).Label != "" {
				t.Fatalf("annotation recovery = %T / %v", good, recoverErr)
			}
		}
	})
}

func TestCursorConstructionAlignment(t *testing.T) {
	const prefix = "/*游标é*/ "
	spanOf := func(sql, raw string) loc.Span {
		start := strings.LastIndex(sql, raw)
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkRoot := func(t *testing.T, sql, body string, n ast.StmtNode) {
		t.Helper()
		want := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}
		if raw, err := n.Span().Slice(sql); err != nil || raw != body || n.Span() != want || n.Text() != sql {
			t.Fatalf("root span/text = %v %q %q / %v", n.Span(), raw, n.Text(), err)
		}
	}
	for _, tc := range []struct {
		name, body, cursor, restored string
		all                          bool
	}{
		{name: "close name", body: "CLOSE c", cursor: "c", restored: `CLOSE "c"`},
		{name: "close quoted", body: `CLOSE "游""标"`, cursor: `游"标`, restored: `CLOSE "游""标"`},
		{name: "close all", body: "CLOSE ALL", all: true, restored: "CLOSE ALL"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.CloseCursorStmt)
			want := &ast.CloseCursorStmt{Name: tc.cursor, All: tc.all}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, tc.body, n)
			if !reflect.DeepEqual(n, want) || restoreString(t, n) != tc.restored {
				t.Fatalf("close = %#v, want %#v", n, want)
			}
		})
	}
	for _, tc := range []struct {
		name, options, hold, restoredOptions, restoredHold string
		binary, scroll, noScroll, held                     bool
	}{
		{name: "declare defaults"},
		{name: "declare binary", options: " BINARY", binary: true, restoredOptions: " BINARY"},
		{name: "declare scroll", options: " SCROLL", scroll: true, restoredOptions: " SCROLL"},
		{name: "declare no scroll", options: " NO SCROLL", noScroll: true, restoredOptions: " NO SCROLL"},
		{name: "declare hold", hold: " WITH HOLD", held: true, restoredHold: " WITH HOLD"},
		{name: "declare without hold", hold: " WITHOUT HOLD"},
		{name: "declare contradictory scroll", options: " SCROLL NO SCROLL BINARY ASENSITIVE INSENSITIVE", hold: " WITH HOLD", binary: true, scroll: true, noScroll: true, held: true, restoredOptions: " BINARY ASENSITIVE INSENSITIVE SCROLL NO SCROLL", restoredHold: " WITH HOLD"},
		{name: "declare insensitive", options: " INSENSITIVE", restoredOptions: " INSENSITIVE"},
		{name: "declare repeated binary", options: " BINARY BINARY", binary: true, restoredOptions: " BINARY"},
		{name: "declare option order", options: " ASENSITIVE NO SCROLL BINARY", binary: true, noScroll: true, restoredOptions: " BINARY ASENSITIVE NO SCROLL"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := `DECLARE "游"` + tc.options + " CURSOR" + tc.hold + " FOR SELECT *"
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.DeclareCursorStmt)
			query, ok := n.Select.(*ast.SelectStmt)
			if !ok || query == nil {
				t.Fatalf("SELECT child = %T", n.Select)
			}
			star := &ast.WildcardExpr{}
			star.SetSpan(spanOf(sql, "*"))
			item := &ast.SelectItem{Expr: star, Alias: lex.Ident{Span: loc.InvalidSpan()}}
			item.SetSpan(star.Span())
			fields := &ast.FieldList{Items: []*ast.SelectItem{item}}
			fields.SetSpan(star.Span())
			wantQuery := &ast.SelectStmt{SelectStmtOpts: &ast.SelectStmtOpts{}}
			wantQuery.Fields = fields
			wantQuery.SetSpan(spanOf(sql, "SELECT *"))
			want := &ast.DeclareCursorStmt{Name: "游", Binary: tc.binary, Scroll: tc.scroll, NoScroll: tc.noScroll, Hold: tc.held, Select: wantQuery}
			want.Asensitive = strings.Contains(tc.options, " ASENSITIVE")
			want.Insensitive = strings.Contains(tc.options, " INSENSITIVE")
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, body, n)
			if !reflect.DeepEqual(n, want) {
				t.Fatalf("declaration/default children = %#v / %#v, want %#v / %#v", n, query, want, wantQuery)
			}
			var seen []ast.Node
			got, accepted := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { seen = append(seen, node); return node, false },
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			if !accepted || got != n || !reflect.DeepEqual(seen, []ast.Node{n, query, query.Fields, query.Fields.Items[0], query.Fields.Items[0].Expr}) {
				t.Fatalf("declaration visitor = %v / %#v", accepted, seen)
			}
			wantSQL := `DECLARE "游"` + tc.restoredOptions + " CURSOR" + tc.restoredHold + " FOR SELECT *"
			if actual := restoreString(t, n); actual != wantSQL {
				t.Fatalf("declaration restore = %q, want %q", actual, wantSQL)
			}
		})
	}
	for _, verb := range []string{"FETCH", "MOVE"} {
		for _, tc := range []struct {
			name, args, direction, canonical string
			count                            int64
			connectors                       []string
		}{
			{name: "args0 bare", direction: "FORWARD", count: 1, canonical: "FORWARD 1", connectors: []string{""}},
			{name: "args1 connector", direction: "FORWARD", count: 1, canonical: "FORWARD 1", connectors: []string{"FROM ", "IN "}},
			{name: "args2 next", args: "NEXT ", direction: "NEXT", count: 1, canonical: "NEXT"},
			{name: "args3 prior", args: "PRIOR ", direction: "PRIOR", count: 1, canonical: "PRIOR"},
			{name: "args4 first", args: "FIRST ", direction: "FIRST", count: 1, canonical: "FIRST"},
			{name: "args5 last", args: "LAST ", direction: "LAST", count: 1, canonical: "LAST"},
			{name: "args6 absolute", args: "ABSOLUTE -2 ", direction: "ABSOLUTE", count: -2, canonical: "ABSOLUTE -2"},
			{name: "args7 relative", args: "RELATIVE 0 ", direction: "RELATIVE", count: 0, canonical: "RELATIVE 0"},
			{name: "args8 count", args: "+3 ", direction: "FORWARD", count: 3, canonical: "FORWARD 3"},
			{name: "args9 all", args: "ALL ", direction: "ALL", count: ast.FETCH_ALL, canonical: "ALL"},
			{name: "args10 forward", args: "FORWARD ", direction: "FORWARD", count: 1, canonical: "FORWARD 1"},
			{name: "args11 forward all", args: "FORWARD ALL ", direction: "FORWARD", count: ast.FETCH_ALL, canonical: "FORWARD ALL"},
			{name: "args12 forward count", args: "FORWARD +4 ", direction: "FORWARD", count: 4, canonical: "FORWARD 4"},
			{name: "args13 backward", args: "BACKWARD ", direction: "BACKWARD", count: 1, canonical: "BACKWARD 1"},
			{name: "args14 backward count", args: "BACKWARD 5 ", direction: "BACKWARD", count: 5, canonical: "BACKWARD 5"},
			{name: "args15 backward all", args: "BACKWARD ALL ", direction: "BACKWARD", count: ast.FETCH_ALL, canonical: "BACKWARD ALL"},
		} {
			connectors := tc.connectors
			if connectors == nil {
				connectors = []string{"", "FROM ", "IN "}
			}
			for _, connector := range connectors {
				label := strings.TrimSpace(connector)
				if label == "" {
					label = "none"
				}
				t.Run(verb+" "+tc.name+" "+label, func(t *testing.T) {
					body := verb + " " + tc.args + connector + `"游""标"`
					sql := prefix + body
					n := mustParseOne(t, sql).(*ast.FetchCursorStmt)
					want := &ast.FetchCursorStmt{IsMove: verb == "MOVE", Direction: tc.direction, Count: tc.count, Name: `游"标`}
					want.SetSpan(n.Span())
					want.SetText(sql)
					checkRoot(t, sql, body, n)
					if !reflect.DeepEqual(n, want) {
						t.Fatalf("fetch = %#v, want %#v", n, want)
					}
					if actual := restoreString(t, n); actual != verb+" "+tc.canonical+` FROM "游""标"` {
						t.Fatalf("fetch restore = %q", actual)
					}
				})
			}
		}
	}
	for _, tc := range []struct {
		name, body, direction, restored string
		count                           int64
		move                            bool
	}{
		{name: "zero forward loss", body: "FETCH FORWARD 0 c", direction: "FORWARD", restored: `FETCH FORWARD FROM "c"`},
		{name: "negative forward loss", body: "FETCH FORWARD -2 c", direction: "FORWARD", count: -2, restored: `FETCH FORWARD FROM "c"`},
		{name: "zero backward loss", body: "MOVE BACKWARD 0 c", direction: "BACKWARD", move: true, restored: `MOVE BACKWARD FROM "c"`},
		{name: "negative backward loss", body: "MOVE BACKWARD -2 c", direction: "BACKWARD", count: -2, move: true, restored: `MOVE BACKWARD FROM "c"`},
		{name: "implicit negative loss", body: "MOVE -3 c", direction: "FORWARD", count: -3, move: true, restored: `MOVE FORWARD FROM "c"`},
		{name: "numeric sentinel", body: "FETCH 9223372036854775807 c", direction: "FORWARD", count: ast.FETCH_ALL, restored: `FETCH FORWARD ALL FROM "c"`},
		{name: "absolute sentinel loss", body: "FETCH ABSOLUTE 9223372036854775807 c", direction: "ABSOLUTE", count: ast.FETCH_ALL, restored: `FETCH ABSOLUTE ALL FROM "c"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql).(*ast.FetchCursorStmt)
			want := &ast.FetchCursorStmt{IsMove: tc.move, Direction: tc.direction, Count: tc.count, Name: "c"}
			want.SetSpan(n.Span())
			want.SetText(sql)
			checkRoot(t, sql, tc.body, n)
			var out strings.Builder
			if !reflect.DeepEqual(n, want) || n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)) != nil || out.String() != tc.restored {
				t.Fatalf("lossy fetch = %#v / %q, want %#v / %q", n, out.String(), want, tc.restored)
			}
		})
	}
	for _, tc := range []struct {
		name, body string
	}{
		{name: "close root visitor", body: "CLOSE c"},
		{name: "fetch root visitor", body: "MOVE NEXT c"},
		{name: "declare root visitor", body: "DECLARE c CURSOR FOR SELECT *"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseOne(t, prefix+tc.body)
			var replacement ast.Node
			var typedNil ast.Node
			switch root := n.(type) {
			case *ast.CloseCursorStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.CloseCursorStmt)(nil)
			case *ast.FetchCursorStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.FetchCursorStmt)(nil)
			case *ast.DeclareCursorStmt:
				copy := *root
				replacement, typedNil = &copy, (*ast.DeclareCursorStmt)(nil)
			}
			entered, left := 0, 0
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { entered++; return replacement, true },
				leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
			})
			if !ok || got != replacement || entered != 1 || left != 1 {
				t.Fatalf("root skip/replacement = %T/%v %d/%d", got, ok, entered, left)
			}
			for _, bad := range []ast.Node{nil, typedNil, &ast.String{Str: "wrong"}} {
				left = 0
				got, ok = n.Accept(&projectionVisitor{
					enter: func(node ast.Node) (ast.Node, bool) { return bad, false },
					leave: func(node ast.Node) (ast.Node, bool) { left++; return node, true },
				})
				if ok || got != bad || left != 0 {
					t.Fatalf("incompatible root = %T/%v, leaves %d", got, ok, left)
				}
			}
			got, ok = n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) { return node, true },
				leave: func(node ast.Node) (ast.Node, bool) { return node, false },
			})
			if ok || got != n {
				t.Fatalf("root Leave rejection = %T/%v", got, ok)
			}
		})
	}
	t.Run("declare child writeback and rejection", func(t *testing.T) {
		for _, replace := range []ast.StmtNode{mustParseOne(t, "SELECT *"), &ast.CloseCursorStmt{All: true}} {
			n := mustParseOne(t, prefix+"DECLARE c CURSOR FOR SELECT *").(*ast.DeclareCursorStmt)
			original := n.Select
			root := *n
			var entered, left []ast.Node
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					entered = append(entered, node)
					if node == n {
						return &root, false
					}
					return node, true
				},
				leave: func(node ast.Node) (ast.Node, bool) {
					left = append(left, node)
					if node == original {
						return replace, true
					}
					return node, true
				},
			})
			if !ok || got != &root || root.Select != replace || n.Select != original || !reflect.DeepEqual(entered, []ast.Node{n, original}) || !reflect.DeepEqual(left, []ast.Node{original, &root}) {
				t.Fatalf("child/root writeback = %T/%v %#v %#v", got, ok, entered, left)
			}
		}
		for _, bad := range []ast.Node{nil, (*ast.SelectStmt)(nil), &ast.String{Str: "wrong"}} {
			n := mustParseOne(t, "DECLARE c CURSOR FOR SELECT *").(*ast.DeclareCursorStmt)
			child := n.Select
			got, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if node == child {
						return bad, false
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			if ok || got != n || n.Select != child {
				t.Fatalf("child Enter rejection = %T/%v", got, ok)
			}
		}
		n := mustParseOne(t, "DECLARE c CURSOR FOR SELECT *").(*ast.DeclareCursorStmt)
		child := n.Select
		got, ok := n.Accept(&projectionVisitor{
			enter: func(node ast.Node) (ast.Node, bool) { return node, node == child },
			leave: func(node ast.Node) (ast.Node, bool) { return node, node != child },
		})
		if ok || got != n || n.Select != child {
			t.Fatalf("child Leave rejection = %T/%v", got, ok)
		}
	})
	t.Run("diagnostics and retained parser results", func(t *testing.T) {
		p := pgparser.New()
		valid := prefix + "DECLARE c BINARY CURSOR WITH HOLD FOR SELECT *"
		stmt, err := p.ParseOneStmt(valid)
		if err != nil {
			t.Fatal(err)
		}
		n := stmt.(*ast.DeclareCursorStmt)
		child := n.Select.(*ast.SelectStmt)
		fields, item := child.Fields, child.Fields.Items[0]
		before := restoreString(t, n)
		for _, keyword := range []struct {
			body, name, restored string
			move                 bool
		}{
			{body: "FETCH ABSOLUTE", name: "absolute", restored: `FETCH FORWARD 1 FROM "absolute"`},
			{body: "MOVE RELATIVE", name: "relative", restored: `MOVE FORWARD 1 FROM "relative"`, move: true},
		} {
			root, parseErr := p.ParseOneStmt(keyword.body)
			if parseErr != nil {
				t.Fatal(parseErr)
			}
			cursor, ok := root.(*ast.FetchCursorStmt)
			if !ok || cursor.Name != keyword.name || cursor.IsMove != keyword.move || cursor.Direction != "FORWARD" || cursor.Count != 1 || restoreString(t, cursor) != keyword.restored {
				t.Fatalf("keyword cursor name = %#v", root)
			}
		}
		for _, tc := range []struct {
			body, near string
		}{
			{body: "CLOSE ;", near: `"/*é*/\nCLOSE ;"`},
			{body: "DECLARE c CURSOR FOR ;", near: `"DECLARE c CURSOR FOR ;"`},
			{body: "FETCH ABSOLUTE 1 ;", near: `"FETCH ABSOLUTE 1 ;"`},
			{body: "MOVE RELATIVE 1 ;", near: `"MOVE RELATIVE 1 ;"`},
			{body: "FETCH NEXT FROM ;", near: `"FETCH NEXT FROM ;"`},
		} {
			sql := "/*é*/\n" + tc.body
			bad, parseErr := p.ParseOneStmt(sql)
			var native *pgparser.ParseError
			wantMessage := "syntax error at line 2 near " + tc.near
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			diagnostics := pgparser.ParseDiagnostics(parseErr)
			if bad != nil || !errors.As(parseErr, &native) || native.Position != len(sql) || native.Span != wantSpan || native.Message != wantMessage || len(diagnostics) != 1 {
				t.Fatalf("diagnostic for %q = %T / %#v / %v", sql, bad, native, parseErr)
			}
			if diagnostics[0].Code != "42000" || diagnostics[0].Message != wantMessage || diagnostics[0].Span != wantSpan || !errors.Is(diagnostics[0], native) {
				t.Fatalf("structured diagnostic = %#v", diagnostics[0])
			}
			fresh, recoverErr := p.ParseOneStmt(valid)
			if recoverErr != nil {
				t.Fatal(recoverErr)
			}
			other := fresh.(*ast.DeclareCursorStmt)
			otherChild := other.Select.(*ast.SelectStmt)
			if other == n || other.Select == child || otherChild.Fields == fields || otherChild.Fields.Items[0] == item || otherChild.Fields.Items[0].Expr == item.Expr || n.Select != child || child.Fields != fields || fields.Items[0] != item || restoreString(t, n) != before {
				t.Fatal("parser reuse shared or overwrote retained cursor descendants")
			}
			checkRoot(t, valid, valid[len(prefix):], n)
			if raw, sliceErr := child.Span().Slice(valid); sliceErr != nil || raw != "SELECT *" {
				t.Fatalf("retained query span = %q / %v", raw, sliceErr)
			}
		}
	})
}
func TestTablespaceConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q", raw)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	for _, tc := range []struct {
		name, body, raw, value, action, renamed, location, restored string
		kind                                                        int
		ifExists                                                    bool
	}{
		{name: "create defaults", body: "CREATE TABLESPACE ts LOCATION ''", raw: "ts", value: "ts", location: "", restored: `CREATE TABLESPACE "ts" LOCATION ''`},
		{name: "create quoted repeated options", body: `CREATE TABLESPACE "Té" OWNER "Ow" LOCATION '/é''x' WITH (x = 1, x = 2)`, raw: `"Té"`, value: "Té", location: "/é'x", restored: `CREATE TABLESPACE "Té" OWNER "Ow" LOCATION '/é''x' WITH ("x" = 1, "x" = 2)`},
		{name: "drop plain", body: "DROP TABLESPACE ts", raw: "ts", value: "ts", kind: 1, restored: `DROP TABLESPACE "ts"`},
		{name: "drop if exists quoted", body: `DROP TABLESPACE IF EXISTS "Té"`, raw: `"Té"`, value: "Té", kind: 1, ifExists: true, restored: `DROP TABLESPACE IF EXISTS "Té"`},
		{name: "set options", body: "ALTER TABLESPACE ts SET (x = 1, x = 2)", raw: "ts", value: "ts", kind: 2, action: "SET", restored: `ALTER TABLESPACE "ts" SET ("x" = 1, "x" = 2)`},
		{name: "reset options", body: "ALTER TABLESPACE ts RESET (x, x)", raw: "ts", value: "ts", kind: 2, action: "RESET", restored: `ALTER TABLESPACE "ts" RESET ("x", "x")`},
		{name: "rename quoted", body: `ALTER TABLESPACE "Té" RENAME TO "Né"`, raw: `"Té"`, value: "Té", kind: 2, renamed: "Né", restored: `ALTER TABLESPACE "Té" RENAME TO "Né"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			wantIdent := lex.Ident{Name: tc.value, Raw: tc.raw, Span: spanFor(sql, tc.raw)}
			if strings.HasPrefix(tc.raw, `"`) {
				wantIdent.Quote = lex.QuoteDouble
			}
			var options *ast.List
			wantOrder := []ast.Node{n}
			switch tc.kind {
			case 0:
				got := n.(*ast.CreateTablespaceStmt)
				if got.Name != wantIdent || got.Location != tc.location || (got.Owner == nil) != (tc.name == "create defaults") {
					t.Fatalf("create fields = %#v", got)
				}
				if got.Owner != nil {
					owner := got.Owner
					if owner.Roletype != int(ast.ROLESPEC_CSTRING) || owner.Rolename != (lex.Ident{Name: "Ow", Raw: `"Ow"`, Quote: lex.QuoteDouble, Span: spanFor(sql, `"Ow"`)}) || owner.Location != 0 || owner.Span() != spanFor(sql, `"Ow"`) {
						t.Fatalf("owner = %#v", owner)
					}
					wantOrder = append(wantOrder, owner)
				}
				options = got.Options
			case 1:
				got := n.(*ast.DropTablespaceStmt)
				if got.Name != wantIdent || got.IfExists != tc.ifExists {
					t.Fatalf("drop fields = %#v", got)
				}
			case 2:
				got := n.(*ast.AlterTablespaceStmt)
				if got.Name != wantIdent || got.Action != tc.action || got.RenameTo.Name != tc.renamed {
					t.Fatalf("alter fields = %#v", got)
				}
				if tc.renamed == "" && got.RenameTo != (lex.Ident{}) {
					t.Fatal("non-rename acquired a target")
				}
				if tc.renamed != "" && got.RenameTo != (lex.Ident{Name: "Né", Raw: `"Né"`, Quote: lex.QuoteDouble, Span: spanFor(sql, `"Né"`)}) {
					t.Fatalf("rename spelling = %#v", got.RenameTo)
				}
				options = got.Options
			}
			wantOptions := tc.action != "" || tc.name == "create quoted repeated options"
			if (options != nil) != wantOptions || n.Span() != spanFor(sql, tc.body) || n.Text() != sql || restoreString(t, n) != tc.restored {
				t.Fatalf("options/span/Text/Restore = %#v/%v/%q", options, n.Span(), n.Text())
			}
			if options != nil {
				if len(options.Items) != 2 || options.Items[0] == options.Items[1] {
					t.Fatal("repeated options lost occurrence ownership")
				}
				wantOrder = append(wantOrder, options)
				for i, item := range options.Items {
					def := item.(*ast.DefElem)
					raw := []string{"x = 1", "x = 2"}[i]
					if tc.action == "RESET" {
						raw = "x"
					}
					start := strings.Index(sql, raw)
					if tc.action == "RESET" && i == 1 {
						start = strings.LastIndex(sql, raw)
					}
					wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
					if def.Defname != "x" || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != wantSpan || (def.Arg == nil) != (tc.action == "RESET") {
						t.Fatalf("option %d = %#v", i, def)
					}
					wantOrder = append(wantOrder, def)
					if def.Arg != nil {
						value := def.Arg.(*ast.Integer)
						if value.Ival != int64(i+1) || value.Span() != spanFor(sql, []string{"1", "2"}[i]) {
							t.Fatalf("option value = %#v", value)
						}
						wantOrder = append(wantOrder, value)
					}
				}
				if options.Span() != options.Items[0].Span() {
					t.Fatal("option list no longer keeps its first-item span")
				}
			}
			var entered []ast.Node
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != n || len(entered) != len(wantOrder) {
				t.Fatalf("Visitor order = %#v", entered)
			}
			for i, node := range entered {
				if node != wantOrder[i] {
					t.Fatalf("Visitor pointer %d changed", i)
				}
			}
			fresh := mustParseOne(t, sql)
			if fresh == n || n.Text() != sql || restoreNode(t, n) != tc.restored {
				t.Fatal("independent parse changed retained statement")
			}
		})
	}
	for _, tc := range []struct {
		name, raw, restored string
		kind                ast.RoleSpecType
	}{
		{"owner current role", "CURRENT_ROLE", "CURRENT_ROLE", ast.ROLESPEC_CURRENT_ROLE},
		{"owner current user", "CURRENT_USER", "CURRENT_USER", ast.ROLESPEC_CURRENT_USER},
		{"owner session user", "SESSION_USER", "SESSION_USER", ast.ROLESPEC_SESSION_USER},
		{"owner public", "public", "PUBLIC", ast.ROLESPEC_PUBLIC},
		{"owner quoted public", `"public"`, `"public"`, ast.ROLESPEC_CSTRING},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + "CREATE TABLESPACE ts OWNER " + tc.raw + " LOCATION ''"
			n := mustParseOne(t, sql).(*ast.CreateTablespaceStmt)
			if n.Owner == nil || n.Owner.Roletype != int(tc.kind) || n.Owner.Location != 0 || n.Owner.Span() != spanFor(sql, tc.raw) || n.Options != nil || restoreNode(t, n) != `CREATE TABLESPACE "ts" OWNER `+tc.restored+" LOCATION ''" {
				t.Fatalf("special owner = %#v", n)
			}
		})
	}
	t.Run("root Visitor replacement skip and rejection", func(t *testing.T) {
		for _, pair := range [][2]ast.Node{
			{mustParseOne(t, "CREATE TABLESPACE ts OWNER r LOCATION '' WITH (x = 1)"), &ast.CreateTablespaceStmt{}},
			{mustParseOne(t, "ALTER TABLESPACE ts SET (x = 1)"), &ast.AlterTablespaceStmt{}},
			{mustParseOne(t, "DROP TABLESPACE ts"), &ast.DropTablespaceStmt{}},
		} {
			root, replacement := pair[0], pair[1]
			count := 0
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { count++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || count != 1 {
				t.Fatal("root skip visited children")
			}
			for _, skip := range []bool{false, true} {
				count := 0
				got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { count++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
				if !ok || got != replacement || count != 1 || replacement.Span() != loc.InvalidSpan() {
					t.Fatal("root replacement gained metadata or traversed old children")
				}
			}
			for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node), &ast.String{Str: "wrong"}} {
				got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("bad root reached Leave"); return node, true }})
				if ok || got != bad {
					t.Fatal("invalid root accepted")
				}
			}
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
		}
	})
	t.Run("child writeback ownership and assertion", func(t *testing.T) {
		n := mustParseOne(t, prefix+"CREATE TABLESPACE ts OWNER r LOCATION '' WITH (x = 1)").(*ast.CreateTablespaceStmt)
		oldOwner, oldOptions, span, text := n.Owner, n.Options, n.Span(), n.Text()
		fresh := mustParseOne(t, "CREATE TABLESPACE ts OWNER other LOCATION '' WITH (x = 2)").(*ast.CreateTablespaceStmt)
		if fresh.Owner == oldOwner || fresh.Options == oldOptions || fresh.Options.Items[0] == oldOptions.Items[0] {
			t.Fatal("separate parses share children")
		}
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldOwner:
				return fresh.Owner, true
			case oldOptions:
				return fresh.Options, true
			default:
				return node, false
			}
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || n.Owner != fresh.Owner || n.Options != fresh.Options || oldOwner.Rolename.Name != "r" || oldOptions.Items[0].(*ast.DefElem).Arg.(*ast.Integer).Ival != 1 || n.Span() != span || n.Text() != text {
			t.Fatal("child writeback changed detached children or metadata")
		}
		alter := mustParseOne(t, "ALTER TABLESPACE ts SET (x = 1)").(*ast.AlterTablespaceStmt)
		old := alter.Options
		if _, ok := alter.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return fresh.Options, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || alter.Options != fresh.Options {
			t.Fatal("alter options writeback failed")
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != n.Owner }}); ok {
			t.Fatal("owner rejection did not propagate")
		}
		// The existing parent uses a hard assertion after a successful child Leave.
		func() {
			defer func() {
				if recover() == nil {
					t.Fatal("owner type assertion no longer panics")
				}
			}()
			n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == n.Owner {
					return &ast.String{}, true
				}
				return node, true
			}})
		}()
	})
	t.Run("exact diagnostics and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		first, err := p.ParseOneStmt(prefix + "CREATE TABLESPACE ts LOCATION ''")
		if err != nil {
			t.Fatal(err)
		}
		span, text := first.Span(), first.Text()
		for _, body := range []string{"CREATE TABLESPACE ;", "DROP TABLESPACE   ;", "ALTER TABLESPACE  ;"} {
			sql := prefix + body
			got, err := p.ParseOneStmt(sql)
			var pe *pgparser.ParseError
			if got != nil || !errors.As(err, &pe) {
				t.Fatalf("malformed tablespace accepted: %q", body)
			}
			wantMessage := "syntax error at line 2 near \"" + body + "\""
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			d := pgparser.ParseDiagnostics(err)
			if pe.Message != wantMessage || pe.Position != len(sql) || pe.Span != wantSpan || len(d) != 1 || d[0].Message != wantMessage || d[0].Span != wantSpan || d[0].Code != "42000" || d[0].Cause != pe {
				t.Fatalf("diagnostic = %#v/%#v", pe, d)
			}
			next, err := p.ParseOneStmt("DROP TABLESPACE ts")
			if err != nil || next == first || next.(*ast.DropTablespaceStmt).IfExists || first.Span() != span || first.Text() != text || restoreNode(t, first) != `CREATE TABLESPACE "ts" LOCATION ''` {
				t.Fatal("success/failure/success changed retained root")
			}
		}
	})
}
func TestExtensionDependencyConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q", raw)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	visitor := func(t *testing.T, root ast.Node, order []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != root || len(entered) != len(order) {
			t.Fatalf("Visitor order = %#v, want %#v", entered, order)
		}
		for i, node := range entered {
			if node != order[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
		for _, skip := range []bool{false, true} {
			replacement := reflect.New(reflect.TypeOf(root).Elem()).Interface().(ast.Node)
			count := 0
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { count++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != replacement || count != 1 || replacement.Span() != loc.InvalidSpan() {
				t.Fatal("concrete replacement traversed old children or gained source span")
			}
		}
		for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node), &ast.Integer{Ival: 9}} {
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }})
			if ok || got != bad {
				t.Fatal("invalid concrete root accepted")
			}
		}
		count := 0
		if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { count++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || count != 1 {
			t.Fatal("root skip traversed children")
		}
		for _, rejected := range order {
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != rejected }}); ok {
				t.Fatalf("Leave rejection of %T lost", rejected)
			}
		}
	}
	unsupported := func(t *testing.T, n ast.Node, message string) {
		t.Helper()
		var out strings.Builder
		err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
		if !errors.Is(err, ast.ErrUnsupportedRestore) || err.Error() != message || out.String() != "" {
			t.Fatalf("unsupported Restore = %q/%v", out.String(), err)
		}
	}
	for _, tc := range []struct {
		name, body, restored, restoreError string
		update, guarded                    bool
		raws, keys, values                 []string
	}{
		{name: "create defaults", body: "CREATE EXTENSION ex", restored: `CREATE EXTENSION "ex"`},
		{name: "create empty WITH", body: "CREATE EXTENSION ex WITH", restored: `CREATE EXTENSION "ex"`},
		{name: "guarded quoted repeated options", body: `CREATE EXTENSION IF NOT EXISTS "Éx" WITH SCHEMA "Sé" VERSION 'v''1' CASCADE VERSION 'v2'`, guarded: true, raws: []string{`SCHEMA "Sé"`, "VERSION 'v''1' ", "CASCADE", "VERSION 'v2'"}, keys: []string{"schema", "new_version", "cascade", "new_version"}, values: []string{"Sé", "v'1", "true", "v2"}, restored: `CREATE EXTENSION IF NOT EXISTS "Éx" WITH SCHEMA "Sé" VERSION 'v''1' CASCADE VERSION 'v2'`},
		{name: "version bare word", body: "CREATE EXTENSION ex VERSION beta", raws: []string{"VERSION beta"}, keys: []string{"new_version"}, values: []string{"beta"}, restored: `CREATE EXTENSION "ex" WITH VERSION 'beta'`},
		{name: "empty version Restore rejection", body: "CREATE EXTENSION ex VERSION ''", raws: []string{"VERSION ''"}, keys: []string{"new_version"}, values: []string{""}, restoreError: "invalid CREATE EXTENSION new_version option"},
		{name: "update defaults", body: "ALTER EXTENSION ex UPDATE", update: true},
		{name: "update repeated versions", body: "ALTER EXTENSION ex UPDATE TO 'v1' TO 'v2'", update: true, raws: []string{"TO 'v1' ", "TO 'v2'"}, keys: []string{"new_version", "new_version"}, values: []string{"v1", "v2"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			var options *ast.List
			if tc.update {
				root := n.(*ast.AlterExtensionStmt)
				if root.Extname != "ex" {
					t.Fatalf("update fields = %#v", root)
				}
				options = root.Options
			} else {
				root := n.(*ast.CreateExtensionStmt)
				wantName := "ex"
				if tc.guarded {
					wantName = "Éx"
				}
				if root.Extname != wantName || root.IfNotExists != tc.guarded {
					t.Fatalf("create fields = %#v", root)
				}
				options = root.Options
			}
			if n.Span() != spanFor(sql, tc.body) || n.Text() != sql || (options == nil) != (tc.keys == nil) {
				t.Fatalf("root/options metadata = %#v/%v", n, options)
			}
			order := []ast.Node{n}
			if options != nil {
				if len(options.Items) != len(tc.keys) || options.Span() != spanFor(sql, tc.raws[0]) {
					t.Fatalf("option list = %#v", options)
				}
				order = append(order, options)
				for i, item := range options.Items {
					def := item.(*ast.DefElem)
					if def.Defname != tc.keys[i] || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != spanFor(sql, tc.raws[i]) || def.Arg == nil || def.Arg.Span() != loc.InvalidSpan() {
						t.Fatalf("option %d = %#v", i, def)
					}
					if tc.keys[i] == "cascade" {
						if !def.Arg.(*ast.Boolean).Boolval {
							t.Fatal("CASCADE became false")
						}
					} else if def.Arg.(*ast.String).Str != tc.values[i] {
						t.Fatalf("option %d value = %#v", i, def.Arg)
					}
					for _, earlier := range options.Items[:i] {
						if def == earlier || def.Arg == earlier.(*ast.DefElem).Arg {
							t.Fatal("repeated options share nodes")
						}
					}
					order = append(order, def, def.Arg)
				}
			}
			visitor(t, n, order)
			switch {
			case tc.update:
				unsupported(t, n, "SQL restoration is unsupported for *ast.AlterExtensionStmt")
			case tc.restoreError != "":
				var out strings.Builder
				err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
				if err == nil || err.Error() != tc.restoreError || out.String() != "" {
					t.Fatalf("empty version Restore = %q/%v", out.String(), err)
				}
			default:
				if restoreString(t, n) != tc.restored {
					t.Fatal("CREATE EXTENSION Restore changed")
				}
			}
		})
	}
	for _, tc := range []struct {
		name, target, scalar, objtype string
		drop, list                    bool
	}{
		{name: "contents0 schema", target: `SCHEMA "Sé"`, scalar: "Sé"},
		{name: "contents1 table keyword payload", target: "TABLE s.t", scalar: "extension", drop: true},
		{name: "contents2 aggregate", target: "AGGREGATE f(*)", scalar: "extension", objtype: "OBJECT"},
		{name: "contents3 function", target: "FUNCTION f()", scalar: "extension", objtype: "OBJECT", drop: true},
		{name: "contents4 procedure", target: "PROCEDURE f()", scalar: "extension", objtype: "OBJECT"},
		{name: "contents5 routine", target: "ROUTINE f", scalar: "extension", objtype: "OBJECT", drop: true},
		{name: "contents6 operator", target: "OPERATOR +(integer, integer)", scalar: "extension", objtype: "OBJECT"},
		{name: "contents7 operator class", target: `OPERATOR CLASS "Sé".c USING btree`, objtype: "OBJECT", list: true, drop: true},
		{name: "contents8 operator family", target: `OPERATOR FAMILY "Sé".c USING btree`, objtype: "OBJECT", list: true},
		{name: "contents9 domain", target: "DOMAIN s.d", scalar: "extension", objtype: "OBJECT", drop: true},
		{name: "contents10 type", target: "TYPE s.d", scalar: "extension", objtype: "OBJECT"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			action, wantAction := "ADD", 1
			if tc.drop {
				action, wantAction = "DROP", -1
			}
			body := `ALTER EXTENSION "Éx" ` + action + " " + tc.target
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterExtensionContentsStmt)
			wantType := ast.ObjectTypeType(0)
			if tc.objtype == "" {
				wantType = ast.ObjectTypeNone
			}
			if n.Extname != "Éx" || n.Action != wantAction || n.Objtype != tc.objtype || n.ObjectType != wantType || n.Span() != spanFor(sql, body) || n.Text() != sql {
				t.Fatalf("contents fields = %#v", n)
			}
			order := []ast.Node{n, n.Object}
			if tc.list {
				list := n.Object.(*ast.List)
				if len(list.Items) != 3 || list.Span() != spanFor(sql, `"Sé".c`) {
					t.Fatalf("opclass/family list = %#v", list)
				}
				for i, want := range []string{"btree", "Sé", "c"} {
					item := list.Items[i].(*ast.String)
					wantSpan := loc.InvalidSpan()
					if i > 0 {
						wantSpan = spanFor(sql, []string{"", `"Sé"`, "c USING"}[i])
						if i == 2 {
							wantSpan.End = wantSpan.Start + 1
						}
					}
					if item.Str != want || item.Span() != wantSpan {
						t.Fatalf("object part %d = %#v/%v", i, item, item.Span())
					}
					order = append(order, item)
				}
			} else if item := n.Object.(*ast.String); item.Str != tc.scalar || item.Span() != loc.InvalidSpan() {
				t.Fatalf("scalar object = %#v", item)
			}
			visitor(t, n, order)
			unsupported(t, n, "SQL restoration is unsupported for *ast.AlterExtensionContentsStmt")
			fresh := mustParseOne(t, sql).(*ast.AlterExtensionContentsStmt)
			if fresh == n || fresh.Object == n.Object {
				t.Fatal("contents parses share object storage")
			}
			if tc.list {
				fresh.Object.(*ast.List).Items[0] = &ast.String{Str: "changed"}
				if n.Object.(*ast.List).Items[0].(*ast.String).Str != "btree" {
					t.Fatal("contents list backing slice is shared")
				}
			}
		})
	}
	for _, tc := range []struct {
		name, target, relation, objectRaw string
		kind                              ast.ObjectType
		remove, routine, trigger          bool
	}{
		{name: "depends0 function unspecified", target: "FUNCTION f", objectRaw: "f", kind: ast.OBJECT_FUNCTION, routine: true},
		{name: "depends1 procedure", target: "PROCEDURE f", objectRaw: "f", kind: ast.OBJECT_PROCEDURE, remove: true, routine: true},
		{name: "depends2 routine", target: "ROUTINE f", objectRaw: "f", kind: ast.OBJECT_ROUTINE, routine: true},
		{name: "depends3 trigger", target: `TRIGGER "Tr" ON "Sé".t`, relation: "Sé.t", kind: ast.OBJECT_TRIGGER, remove: true, trigger: true},
		{name: "depends4 materialized view", target: `MATERIALIZED VIEW "Sé".t`, relation: "Sé.t", kind: ast.OBJECT_MATVIEW},
		{name: "depends5 index", target: `INDEX "Sé".t`, relation: "Sé.t", kind: ast.OBJECT_INDEX, remove: true},
		{name: "depends function empty signature", target: "FUNCTION f()", objectRaw: "f()", kind: ast.OBJECT_FUNCTION, remove: true, routine: true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			no := ""
			if tc.remove {
				no = "NO "
			}
			body := "ALTER " + tc.target + " " + no + `DEPENDS ON EXTENSION "Éx"`
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterObjectDependsStmt)
			if n.ObjectType != tc.kind || n.Remove != tc.remove || (n.Relation == nil) != (tc.relation == "") || (n.Object == nil) != (!tc.routine && !tc.trigger) || n.Span() != spanFor(sql, body) || n.Text() != sql {
				t.Fatalf("dependency fields = %#v", n)
			}
			ext := n.Extname.(*ast.String)
			if ext.Str != "Éx" || ext.Span() != loc.InvalidSpan() {
				t.Fatalf("extension child = %#v", ext)
			}
			order := []ast.Node{n}
			if n.Relation != nil {
				if n.Relation.Span() != (loc.Span{}) || n.Relation.Relpersistence != 'p' || len(n.Relation.Name.Parts) != 2 || n.Relation.Name.Parts[0].Name != "Sé" || n.Relation.Name.Parts[1].Name != "t" || n.Relation.Name.Parts[0].Raw != "" || n.Relation.Name.Parts[0].Span != (loc.Span{}) || n.Relation.Name.Parts[0].Quote != lex.QuoteUnquoted {
					t.Fatalf("synthetic relation = %#v", n.Relation)
				}
				order = append(order, n.Relation)
			}
			if tc.routine {
				object := n.Object.(*ast.ObjectWithArgs)
				nameSpan := loc.InvalidSpan()
				if tc.objectRaw == "f()" {
					nameSpan = spanFor(sql, "f")
				}
				if object.Span() != spanFor(sql, tc.objectRaw) || object.ArgsUnspecified != (tc.objectRaw == "f") || object.Objargs != nil || object.Objname == nil || len(object.Objname.Items) != 1 || object.Objname.Span() != nameSpan || object.Objname.Items[0].(*ast.String).Str != "f" || object.Objname.Items[0].Span() != loc.InvalidSpan() {
					t.Fatalf("routine carrier = %#v", object)
				}
				order = append(order, object, object.Objname, object.Objname.Items[0])
			}
			if tc.trigger {
				object := n.Object.(*ast.List)
				if object.Span() != loc.InvalidSpan() || len(object.Items) != 1 || object.Items[0].(*ast.String).Str != "Tr" || object.Items[0].Span() != loc.InvalidSpan() {
					t.Fatalf("trigger carrier = %#v", object)
				}
				order = append(order, object, object.Items[0])
			}
			order = append(order, ext)
			visitor(t, n, order)
			unsupported(t, n, "SQL restoration is unsupported for *ast.AlterObjectDependsStmt")
		})
	}
	t.Run("option Visitor writeback and list rejection", func(t *testing.T) {
		for _, sql := range []string{"CREATE EXTENSION ex VERSION 'v1'", "ALTER EXTENSION ex UPDATE TO 'v1'"} {
			n := mustParseOne(t, sql)
			var options *ast.List
			switch root := n.(type) {
			case *ast.CreateExtensionStmt:
				options = root.Options
			case *ast.AlterExtensionStmt:
				options = root.Options
			}
			def, value := options.Items[0].(*ast.DefElem), options.Items[0].(*ast.DefElem).Arg
			replacement := &ast.String{Str: "v2"}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == value {
					return replacement, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || def.Arg != replacement || value.(*ast.String).Str != "v1" {
				t.Fatal("option value writeback failed")
			}
			for _, bad := range []ast.Node{nil, (*ast.List)(nil), &ast.String{}} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
					if node == options {
						return bad, true
					}
					return node, true
				}}); ok {
					t.Fatalf("invalid option list %T accepted", bad)
				}
			}
			newList := &ast.List{Items: []ast.Node{&ast.DefElem{Defname: "cascade", Arg: &ast.Boolean{Boolval: true}, Location: -1}}}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == options {
					return newList, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("list replacement rejected")
			}
			switch root := n.(type) {
			case *ast.CreateExtensionStmt:
				if root.Options != newList {
					t.Fatal("create list not written")
				}
			case *ast.AlterExtensionStmt:
				if root.Options != newList {
					t.Fatal("update list not written")
				}
			}
		}
	})
	t.Run("contents broad Node writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER EXTENSION ex ADD SCHEMA s").(*ast.AlterExtensionContentsStmt)
		old := n.Object
		replacement := &ast.Integer{Ival: 7}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, true
		}}); !ok || n.Object != replacement || old.(*ast.String).Str != "s" {
			t.Fatal("Object Node contract narrowed")
		}
	})
	t.Run("dependency relation object extension writeback", func(t *testing.T) {
		n := mustParseOne(t, "ALTER TRIGGER tr ON s.t DEPENDS ON EXTENSION ex").(*ast.AlterObjectDependsStmt)
		oldRelation, oldObject, oldExt := n.Relation, n.Object, n.Extname
		newRelation := mustParseOne(t, "ALTER INDEX other DEPENDS ON EXTENSION ex").(*ast.AlterObjectDependsStmt).Relation
		for _, bad := range []ast.Node{nil, (*ast.TableName)(nil), &ast.String{}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == oldRelation {
					return bad, true
				}
				return node, true
			}}); ok || n.Relation != oldRelation {
				t.Fatal("invalid relation accepted or written")
			}
		}
		newObject, newExt := &ast.Integer{Ival: 8}, &ast.Boolean{Boolval: true}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == oldRelation {
				return newRelation, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldObject:
				return newObject, true
			case oldExt:
				return newExt, true
			default:
				return node, true
			}
		}}); !ok || n.Relation != newRelation || n.Object != newObject || n.Extname != newExt || oldObject.(*ast.List).Items[0].(*ast.String).Str != "tr" || oldExt.(*ast.String).Str != "ex" {
			t.Fatal("dependency child writeback changed detached values or narrowed Node slots")
		}
	})
	t.Run("exact diagnostics ownership and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		sql := prefix + "CREATE EXTENSION ex VERSION 'v1' VERSION 'v1'"
		first, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.CreateExtensionStmt)
		span, text, options, firstItem := n.Span(), n.Text(), n.Options, n.Options.Items[0]
		for _, body := range []string{"CREATE EXTENSION ;", "ALTER EXTENSION  ;", "ALTER FUNCTION   ;"} {
			badSQL := prefix + body
			got, err := p.ParseOneStmt(badSQL)
			var pe *pgparser.ParseError
			if got != nil || !errors.As(err, &pe) {
				t.Fatalf("malformed extension accepted: %q", body)
			}
			wantMessage := "syntax error at line 2 near \"" + body + "\""
			wantSpan := loc.Span{Start: loc.ByteOffset(len(badSQL) - 1), End: loc.ByteOffset(len(badSQL))}
			d := pgparser.ParseDiagnostics(err)
			if pe.Message != wantMessage || pe.Position != len(badSQL) || pe.Span != wantSpan || len(d) != 1 || d[0].Message != wantMessage || d[0].Span != wantSpan || d[0].Code != "42000" || d[0].Cause != pe {
				t.Fatalf("diagnostic = %#v/%#v", pe, d)
			}
			fresh, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			other := fresh.(*ast.CreateExtensionStmt)
			if other == n || other.Options == options || other.Options.Items[0] == firstItem || other.Options.Items[0].(*ast.DefElem).Arg == firstItem.(*ast.DefElem).Arg {
				t.Fatal("parse results share option storage")
			}
			other.Options.Items[0] = &ast.String{Str: "detached"}
			if n.Span() != span || n.Text() != text || n.Options != options || options.Items[0] != firstItem || restoreNode(t, n) != `CREATE EXTENSION "ex" WITH VERSION 'v1' VERSION 'v1'` {
				t.Fatal("parser reuse changed retained result")
			}
		}
	})
}
func TestRowSecurityConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q", raw)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkVisitor := func(t *testing.T, root ast.Node, order []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != root || len(entered) != len(order) {
			t.Fatalf("Visitor order = %#v", entered)
		}
		for i, node := range entered {
			if node != order[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
		for _, skip := range []bool{false, true} {
			replacement := reflect.New(reflect.TypeOf(root).Elem()).Interface().(ast.Node)
			count := 0
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { count++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != replacement || count != 1 || replacement.Span() != loc.InvalidSpan() {
				t.Fatal("root replacement used old children or metadata")
			}
		}
		for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node), &ast.String{}} {
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }})
			if ok || got != bad {
				t.Fatal("invalid root accepted")
			}
		}
		count := 0
		if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { count++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || count != 1 {
			t.Fatal("root skip visited children")
		}
		for _, rejected := range order {
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != rejected }}); ok {
				t.Fatalf("rejection of %T lost", rejected)
			}
		}
	}
	for _, mode := range []string{"ENABLE", "DISABLE", "FORCE", "NO FORCE"} {
		t.Run("row security "+mode, func(t *testing.T) {
			command := mode + " ROW LEVEL SECURITY"
			body := `ALTER TABLE "Sé".t ` + command
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			if n.Objtype != "" || n.Only || n.MissingOk || n.Table == nil || len(n.Specs) != 1 || n.Span() != spanFor(sql, body) || n.Text() != sql {
				t.Fatalf("ALTER envelope = %#v", n)
			}
			spec := n.Specs[0]
			want := &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: mode}
			want.SetSpan(spanFor(sql, command))
			if !reflect.DeepEqual(spec, want) || restoreString(t, n) != `ALTER TABLE "Sé"."t" `+command {
				t.Fatalf("row security spec = %#v", spec)
			}
			checkVisitor(t, n, []ast.Node{n, n.Table, spec})
			checkVisitor(t, spec, []ast.Node{spec})
		})
	}
	t.Run("repeated commands retain occurrences", func(t *testing.T) {
		body := "ALTER TABLE t ENABLE ROW LEVEL SECURITY, ENABLE ROW LEVEL SECURITY"
		n := mustParseOne(t, prefix+body).(*ast.AlterTableStmt)
		if len(n.Specs) != 2 || n.Specs[0] == n.Specs[1] || n.Specs[0].Span() == n.Specs[1].Span() || restoreNode(t, n) != `ALTER TABLE "t" ENABLE ROW LEVEL SECURITY, ENABLE ROW LEVEL SECURITY` {
			t.Fatal("repeated row-security commands merged")
		}
		old := n.Specs[0]
		replacement := &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: "DISABLE"}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0] != replacement || n.Specs[1].RowLevelSecurity != "ENABLE" || old.RowLevelSecurity != "ENABLE" {
			t.Fatal("command writeback changed detached/repeated commands")
		}
	})
	for _, tc := range []struct {
		name, body, command string
		alter, restrictive  bool
		explicitRoles       bool
		qual, check         string
	}{
		{name: "create defaults", body: `CREATE POLICY "Pé" ON "Sé".t`, command: "all"},
		{name: "permissive select repeated roles", body: `CREATE POLICY "Pé" ON "Sé".t AS PERMISSIVE FOR SELECT TO r, r USING (true) WITH CHECK (false)`, command: "select", explicitRoles: true, qual: "true", check: "false"},
		{name: "restrictive insert", body: `CREATE POLICY "Pé" ON "Sé".t AS restrictive FOR INSERT WITH CHECK (true)`, command: "insert", restrictive: true, check: "true"},
		{name: "update using", body: `CREATE POLICY "Pé" ON "Sé".t FOR UPDATE USING (true)`, command: "update", qual: "true"},
		{name: "delete using", body: `CREATE POLICY "Pé" ON "Sé".t FOR DELETE USING (false)`, command: "delete", qual: "false"},
		{name: "explicit all", body: `CREATE POLICY "Pé" ON "Sé".t FOR ALL`, command: "all"},
		{name: "quoted lowercase restrictive", body: `CREATE POLICY "Pé" ON "Sé".t AS "restrictive"`, command: "all", restrictive: true},
		{name: "alter omitted clauses", body: `ALTER POLICY "Pé" ON "Sé".t`, alter: true},
		{name: "alter repeated roles and expressions", body: `ALTER POLICY "Pé" ON "Sé".t TO r, r USING (true) WITH CHECK (false)`, alter: true, explicitRoles: true, qual: "true", check: "false"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			var table *ast.RangeVar
			var roles *ast.List
			var qual, check ast.Node
			if tc.alter {
				root := n.(*ast.AlterPolicyStmt)
				if root.PolicyName != "Pé" {
					t.Fatalf("alter policy = %#v", root)
				}
				table, roles, qual, check = root.Table, root.Roles, root.Qual, root.WithCheck
			} else {
				root := n.(*ast.CreatePolicyStmt)
				if root.PolicyName != "Pé" || root.CmdName != tc.command || root.Permissive == tc.restrictive {
					t.Fatalf("create policy = %#v", root)
				}
				table, roles, qual, check = root.Table, root.Roles, root.Qual, root.WithCheck
			}
			if table == nil || table.Catalogname != "" || table.Schemaname != "Sé" || table.Relname != "t" || !table.Inh || table.Relpersistence != 'p' || table.Alias != nil || table.Location != -1 || table.Span() != loc.InvalidSpan() || n.Span() != spanFor(sql, tc.body) || n.Text() != sql {
				t.Fatalf("policy source/table = %#v", table)
			}
			order := []ast.Node{n, table}
			if tc.alter && !tc.explicitRoles {
				if roles != nil {
					t.Fatal("ALTER acquired default PUBLIC roles")
				}
			} else {
				if roles == nil {
					t.Fatal("policy lost roles")
				}
				order = append(order, roles)
				if tc.explicitRoles {
					if len(roles.Items) != 2 || roles.Items[0] == roles.Items[1] {
						t.Fatal("explicit repeated roles merged")
					}
					first := strings.Index(sql, "TO r") + 3
					for i, item := range roles.Items {
						role := item.(*ast.RoleSpec)
						start := first + i*3
						wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + 1)}
						if role.Roletype != int(ast.ROLESPEC_CSTRING) || role.Rolename != (lex.Ident{Name: "r", Raw: "r", Span: wantSpan}) || role.Location != 0 || role.Span() != wantSpan {
							t.Fatalf("role %d = %#v", i, role)
						}
						order = append(order, role)
					}
					if roles.Span() != roles.Items[0].Span() {
						t.Fatal("role list span widened")
					}
				} else {
					if len(roles.Items) != 1 || roles.Span() != loc.InvalidSpan() {
						t.Fatalf("default roles = %#v", roles)
					}
					role := roles.Items[0].(*ast.RoleSpec)
					if role.Roletype != int(ast.ROLESPEC_PUBLIC) || role.Rolename != (lex.Ident{}) || role.Location != -1 || role.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic PUBLIC = %#v", role)
					}
					order = append(order, role)
				}
			}
			for i, pair := range []struct {
				node          ast.Node
				value, marker string
			}{{qual, tc.qual, "USING ("}, {check, tc.check, "WITH CHECK ("}} {
				if (pair.node == nil) != (pair.value == "") {
					t.Fatalf("expression %d nilness changed", i)
				}
				if pair.node != nil {
					literal := pair.node.(*ast.LiteralExpr)
					start := strings.Index(sql, pair.marker) + len(pair.marker)
					wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(pair.value))}
					if literal.Kind != pkast.LiteralBoolean || literal.Value != pair.value || literal.Raw != pair.value || literal.Span() != wantSpan {
						t.Fatalf("policy expression = %#v", literal)
					}
					order = append(order, literal)
				}
			}
			checkVisitor(t, n, order)
			restoreString(t, n)
			fresh := mustParseOne(t, sql)
			if fresh == n {
				t.Fatal("policy root reused")
			}
			var freshTable *ast.RangeVar
			var freshRoles *ast.List
			if tc.alter {
				freshTable, freshRoles = fresh.(*ast.AlterPolicyStmt).Table, fresh.(*ast.AlterPolicyStmt).Roles
			} else {
				freshTable, freshRoles = fresh.(*ast.CreatePolicyStmt).Table, fresh.(*ast.CreatePolicyStmt).Roles
			}
			if freshTable == table || (roles != nil && (freshRoles == roles || freshRoles.Items[0] == roles.Items[0])) {
				t.Fatal("policy parses share table or role storage")
			}
			if roles != nil {
				freshRoles.Items[0] = &ast.String{Str: "detached"}
				if _, ok := roles.Items[0].(*ast.RoleSpec); !ok {
					t.Fatal("role backing slice shared")
				}
			}
		})
	}
	t.Run("policy rename relation encoding", func(t *testing.T) {
		body := `ALTER POLICY "Pé" ON "Sé".t RENAME TO "Né"`
		sql := prefix + body
		n := mustParseOne(t, sql).(*ast.RenameStmt)
		if n.RenameType != ast.OBJECT_POLICY || n.RelationType != 0 || n.Relation == nil || n.Object != nil || n.Subname != "Pé" || n.Newname != "Né" || n.Behavior != 0 || n.MissingOk || n.Relation.Span() != (loc.Span{}) || n.Relation.Relpersistence != 'p' || len(n.Relation.Name.Parts) != 2 || n.Relation.Name.Parts[0].Name != "Sé" || n.Relation.Name.Parts[0].Raw != "" || n.Relation.Name.Parts[0].Span != (loc.Span{}) || n.Relation.Name.Parts[1].Name != "t" || n.Span() != spanFor(sql, body) || n.Text() != sql {
			t.Fatalf("policy rename = %#v", n)
		}
		checkVisitor(t, n, []ast.Node{n, n.Relation})
		if got := restoreString(t, n); got != `ALTER POLICY "Pé" ON "Sé"."t" RENAME TO "Né"` {
			t.Fatalf("policy rename Restore = %q", got)
		}
		old, replacement := n.Relation, &ast.TableName{}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Relation != replacement || old.Name.Parts[0].Name != "Sé" {
			t.Fatal("rename relation writeback failed")
		}
	})
	t.Run("policy child writeback and rejection", func(t *testing.T) {
		for _, sql := range []string{"CREATE POLICY p ON t TO r USING (true) WITH CHECK (false)", "ALTER POLICY p ON t TO r USING (true) WITH CHECK (false)"} {
			n := mustParseOne(t, sql)
			var table *ast.RangeVar
			var roles *ast.List
			var qual, check ast.Node
			if root, ok := n.(*ast.CreatePolicyStmt); ok {
				table, roles, qual, check = root.Table, root.Roles, root.Qual, root.WithCheck
			} else {
				root := n.(*ast.AlterPolicyStmt)
				table, roles, qual, check = root.Table, root.Roles, root.Qual, root.WithCheck
			}
			for _, slot := range []ast.Node{table, roles, qual, check} {
				bad := []ast.Node{nil, reflect.Zero(reflect.TypeOf(slot)).Interface().(ast.Node)}
				if slot == table || slot == roles {
					bad = append(bad, &ast.Integer{Ival: 1})
				}
				for _, replacement := range bad {
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
						if node == slot {
							return replacement, true
						}
						return node, true
					}}); ok {
						t.Fatalf("invalid %T child accepted", slot)
					}
				}
			}
			newTable, newRoles := &ast.RangeVar{Relname: "other"}, &ast.List{Items: []ast.Node{&ast.RoleSpec{Roletype: int(ast.ROLESPEC_PUBLIC)}}}
			newQual, newCheck := &ast.Integer{Ival: 1}, &ast.String{Str: "check"}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				switch node {
				case table:
					return newTable, true
				case roles:
					return newRoles, true
				default:
					return node, false
				}
			}, leave: func(node ast.Node) (ast.Node, bool) {
				switch node {
				case qual:
					return newQual, true
				case check:
					return newCheck, true
				default:
					return node, true
				}
			}}); !ok {
				t.Fatal("policy writeback rejected")
			}
			if root, ok := n.(*ast.CreatePolicyStmt); ok {
				if root.Table != newTable || root.Roles != newRoles || root.Qual != newQual || root.WithCheck != newCheck {
					t.Fatal("create writeback failed")
				}
			} else {
				root := n.(*ast.AlterPolicyStmt)
				if root.Table != newTable || root.Roles != newRoles || root.Qual != newQual || root.WithCheck != newCheck {
					t.Fatal("alter writeback failed")
				}
			}
			if table.Relname != "t" || roles.Items[0].(*ast.RoleSpec).Rolename.Name != "r" || qual.(*ast.LiteralExpr).Value != "true" || check.(*ast.LiteralExpr).Value != "false" {
				t.Fatal("writeback changed detached children")
			}
		}
	})
	t.Run("exact malformed and mode diagnostics with parser reuse", func(t *testing.T) {
		p := pgparser.New()
		first, err := p.ParseOneStmt(prefix + "CREATE POLICY p ON t")
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.CreatePolicyStmt)
		span, text, roles, role := n.Span(), n.Text(), n.Roles, n.Roles.Items[0]
		for _, tc := range []struct{ body, message, raw string }{
			{"CREATE POLICY   ;", `syntax error at line 2 near "CREATE POLICY   ;"`, ";"},
			{"ALTER POLICY    ;", `syntax error at line 2 near "ALTER POLICY    ;"`, ";"},
			{"CREATE POLICY p ON t AS weird", `only PERMISSIVE or RESTRICTIVE policies are supported at line 2 near "POLICY p ON t AS weird"`, "weird"},
			{`CREATE POLICY p ON t AS "Permissive"`, `only PERMISSIVE or RESTRICTIVE policies are supported at line 2 near "t AS \"Permissive\""`, `"Permissive"`},
		} {
			sql := prefix + tc.body
			got, err := p.ParseOneStmt(sql)
			var pe *pgparser.ParseError
			if got != nil || !errors.As(err, &pe) {
				t.Fatalf("malformed policy accepted: %q", tc.body)
			}
			wantSpan := spanFor(sql, tc.raw)
			d := pgparser.ParseDiagnostics(err)
			if pe.Message != tc.message || pe.Position != len(sql) || pe.Span != wantSpan || len(d) != 1 || d[0].Message != tc.message || d[0].Span != wantSpan || d[0].Code != "42000" || d[0].Cause != pe {
				t.Fatalf("diagnostic = %#v/%#v", pe, d)
			}
			next, err := p.ParseOneStmt("ALTER POLICY p ON t")
			if err != nil || next == n || next.(*ast.AlterPolicyStmt).Roles != nil || n.Span() != span || n.Text() != text || n.Roles != roles || roles.Items[0] != role || !n.Permissive || n.CmdName != "all" {
				t.Fatal("parser reuse changed retained default policy")
			}
		}
	})
}
func TestPublicationConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		if start < 0 {
			t.Fatalf("missing source fragment %q", raw)
		}
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkVisitor := func(t *testing.T, root ast.Node, order []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != root || len(entered) != len(order) {
			t.Fatalf("Visitor order = %#v", entered)
		}
		for i, node := range entered {
			if node != order[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
		for _, skip := range []bool{false, true} {
			replacement := reflect.New(reflect.TypeOf(root).Elem()).Interface().(ast.Node)
			count := 0
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { count++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != replacement || count != 1 || replacement.Span() != loc.InvalidSpan() {
				t.Fatal("root replacement used old children or source metadata")
			}
		}
		for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node), &ast.Integer{Ival: 1}} {
			got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }})
			if ok || got != bad {
				t.Fatal("invalid root accepted")
			}
		}
		count := 0
		if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { count++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || count != 1 {
			t.Fatal("skip visited children")
		}
		for _, rejected := range order {
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != rejected }}); ok {
				t.Fatalf("rejection of %T lost", rejected)
			}
		}
	}
	unsupported := func(t *testing.T, node ast.Node, message string) {
		t.Helper()
		var out strings.Builder
		err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
		if !errors.Is(err, ast.ErrUnsupportedRestore) || err.Error() != message || out.Len() != 0 {
			t.Fatalf("Restore = %q/%v", out.String(), err)
		}
	}
	for _, tc := range []struct{ name, command, value, index, restored string }{
		{"identity default", "REPLICA IDENTITY DEFAULT", "DEFAULT", "", "REPLICA IDENTITY DEFAULT"},
		{"identity full", "REPLICA IDENTITY FULL", "FULL", "", "REPLICA IDENTITY FULL"},
		{"identity nothing", "REPLICA IDENTITY NOTHING", "NOTHING", "", "REPLICA IDENTITY NOTHING"},
		{"identity using quoted index", `REPLICA IDENTITY USING INDEX "Ié"`, "USING INDEX", "Ié", `REPLICA IDENTITY USING INDEX "Ié"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := `ALTER TABLE "Sé".t ` + tc.command
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			if n.Table == nil || len(n.Specs) != 1 || n.Objtype != "" || n.Only || n.MissingOk || n.Span() != spanFor(sql, body) || n.Text() != sql {
				t.Fatalf("replica envelope = %#v", n)
			}
			spec := n.Specs[0]
			want := &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, Name: tc.index, ReplicaIdentity: tc.value}
			want.SetSpan(spanFor(sql, tc.command))
			if !reflect.DeepEqual(spec, want) || restoreString(t, n) != `ALTER TABLE "Sé"."t" `+tc.restored {
				t.Fatalf("replica identity = %#v", spec)
			}
			checkVisitor(t, n, []ast.Node{n, n.Table, spec})
			checkVisitor(t, spec, []ast.Node{spec})
		})
	}
	t.Run("repeated replica commands and writeback", func(t *testing.T) {
		body := "ALTER TABLE t REPLICA IDENTITY FULL, REPLICA IDENTITY FULL"
		n := mustParseOne(t, prefix+body).(*ast.AlterTableStmt)
		if len(n.Specs) != 2 || n.Specs[0] == n.Specs[1] || n.Specs[0].Span() == n.Specs[1].Span() || restoreNode(t, n) != `ALTER TABLE "t" REPLICA IDENTITY FULL, REPLICA IDENTITY FULL` {
			t.Fatal("replica occurrences merged")
		}
		old, replacement := n.Specs[0], &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, ReplicaIdentity: "DEFAULT"}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Specs[0] != replacement || n.Specs[1].ReplicaIdentity != "FULL" || old.ReplicaIdentity != "FULL" {
			t.Fatal("replica writeback changed detached/repeated command")
		}
	})
	type objectCase struct {
		raw, name, where string
		kind             ast.PublicationObjSpecType
		table, columns   bool
	}
	for _, tc := range []struct {
		name, body string
		alter, all bool
		action     ast.DefElemAction
		options    bool
		objects    []objectCase
	}{
		{name: "create defaults", body: `CREATE PUBLICATION "Pé"`},
		{name: "create repeated definition", body: `CREATE PUBLICATION "Pé" WITH (x = 'é', x = 'é')`, options: true},
		{name: "create all tables", body: `CREATE PUBLICATION "Pé" FOR ALL TABLES WITH (x = 'é', x = 'é')`, all: true, options: true},
		{name: "explicit TABLE no where", body: `CREATE PUBLICATION "Pé" FOR TABLE "Sé".t`, objects: []objectCase{{raw: `TABLE "Sé".t`, kind: ast.PUBLICATIONOBJ_TABLE, table: true}}},
		{name: "explicit TABLE columns and where", body: `CREATE PUBLICATION "Pé" FOR TABLE "Sé".t (a, a) WHERE (true)`, objects: []objectCase{{raw: `TABLE "Sé".t (a, a) WHERE (true)`, kind: ast.PUBLICATIONOBJ_TABLE, table: true, columns: true, where: "true"}}},
		{name: "named schema", body: `CREATE PUBLICATION "Pé" FOR TABLES IN SCHEMA "Sé"`, objects: []objectCase{{raw: `TABLES IN SCHEMA "Sé"`, kind: ast.PUBLICATIONOBJ_TABLES_IN_SCHEMA, name: "Sé"}}},
		{name: "current schema", body: `CREATE PUBLICATION "Pé" FOR TABLES IN SCHEMA CURRENT_SCHEMA`, objects: []objectCase{{raw: "TABLES IN SCHEMA CURRENT_SCHEMA", kind: ast.PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA}}},
		{name: "mixed objects with options", body: `CREATE PUBLICATION "Pé" FOR TABLE "Sé".t, TABLES IN SCHEMA "Sé" WITH (x = 'é', x = 'é')`, options: true, objects: []objectCase{{raw: `TABLE "Sé".t`, kind: ast.PUBLICATIONOBJ_TABLE, table: true}, {raw: `TABLES IN SCHEMA "Sé"`, kind: ast.PUBLICATIONOBJ_TABLES_IN_SCHEMA, name: "Sé"}}},
		{name: "alter options", body: `ALTER PUBLICATION "Pé" SET (x = 'é', x = 'é')`, alter: true, options: true},
		{name: "alter add objects", body: `ALTER PUBLICATION "Pé" ADD TABLE "Sé".t`, alter: true, action: ast.DEFELEM_ADD, objects: []objectCase{{raw: `TABLE "Sé".t`, kind: ast.PUBLICATIONOBJ_TABLE, table: true}}},
		{name: "alter set objects", body: `ALTER PUBLICATION "Pé" SET TABLE "Sé".t`, alter: true, action: ast.DEFELEM_SET, objects: []objectCase{{raw: `TABLE "Sé".t`, kind: ast.PUBLICATIONOBJ_TABLE, table: true}}},
		{name: "alter drop objects", body: `ALTER PUBLICATION "Pé" DROP TABLE "Sé".t`, alter: true, action: ast.DEFELEM_DROP, objects: []objectCase{{raw: `TABLE "Sé".t`, kind: ast.PUBLICATIONOBJ_TABLE, table: true}}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			var options, objects *ast.List
			if tc.alter {
				root := n.(*ast.AlterPublicationStmt)
				if root.Pubname != "Pé" || root.Action != tc.action || root.ForAllTables {
					t.Fatalf("alter publication = %#v", root)
				}
				options, objects = root.Options, root.Pubobjects
			} else {
				root := n.(*ast.CreatePublicationStmt)
				if root.Pubname != "Pé" || root.ForAllTables != tc.all {
					t.Fatalf("create publication = %#v", root)
				}
				options, objects = root.Options, root.Pubobjects
			}
			if (options != nil) != tc.options || (objects == nil) != (tc.objects == nil) || n.Span() != spanFor(sql, tc.body) || n.Text() != sql {
				t.Fatalf("publication nilness/source = %#v", n)
			}
			order := []ast.Node{n}
			if options != nil {
				if len(options.Items) != 2 || options.Items[0] == options.Items[1] {
					t.Fatal("repeated definition options merged")
				}
				order = append(order, options)
				cursor := strings.Index(sql, "x = 'é'")
				for i, node := range options.Items {
					start := cursor
					if i > 0 {
						start = strings.LastIndex(sql, "x = 'é'")
					}
					def := node.(*ast.DefElem)
					wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len("x = 'é'"))}
					value := def.Arg.(*ast.String)
					valueSpan := loc.Span{Start: loc.ByteOffset(start + 4), End: wantSpan.End}
					if def.Defname != "x" || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != wantSpan || value.Str != "é" || value.Span() != valueSpan {
						t.Fatalf("definition option = %#v/%#v", def, value)
					}
					order = append(order, def, value)
				}
				if options.Span() != options.Items[0].Span() || options.Items[0].(*ast.DefElem).Arg == options.Items[1].(*ast.DefElem).Arg {
					t.Fatal("definition list span/ownership changed")
				}
			}
			if objects != nil {
				if len(objects.Items) != len(tc.objects) || objects.Span() != spanFor(sql, tc.objects[0].raw) {
					t.Fatalf("publication object list = %#v", objects)
				}
				order = append(order, objects)
				for i, want := range tc.objects {
					objectOrderStart := len(order)
					obj := objects.Items[i].(*ast.PublicationObjSpec)
					if obj.Pubobjtype != want.kind || obj.Name != want.name || obj.Location != 0 || (obj.Pubtable != nil) != want.table || obj.Span() != spanFor(sql, want.raw) {
						t.Fatalf("object %d = %#v", i, obj)
					}
					order = append(order, obj)
					unsupported(t, obj, "SQL restoration is unsupported for *ast.PublicationObjSpec")
					if obj.Pubtable == nil {
						checkVisitor(t, obj, []ast.Node{obj})
						continue
					}
					pt := obj.Pubtable
					if pt.Span() != loc.InvalidSpan() || pt.Relation == nil || pt.Relation.Span() != spanFor(sql, `"Sé".t`) || pt.Relation.Relpersistence != 0 || len(pt.Relation.Name.Parts) != 2 || pt.Relation.Name.Parts[0] != (lex.Ident{Name: "Sé", Raw: `"Sé"`, Quote: lex.QuoteDouble, Span: spanFor(sql, `"Sé"`)}) || pt.Relation.Name.Parts[1].Name != "t" || (pt.Columns != nil) != want.columns || (pt.WhereClause == nil) != (want.where == "") {
						t.Fatalf("publication table = %#v", pt)
					}
					order = append(order, pt, pt.Relation)
					unsupported(t, pt, "SQL restoration is unsupported for *ast.PublicationTable")
					if pt.WhereClause != nil {
						literal := pt.WhereClause.(*ast.LiteralExpr)
						kind, value := pkast.LiteralBoolean, "true"
						if want.where == "'é'" {
							kind, value = pkast.LiteralString, "é"
						}
						if literal.Kind != kind || literal.Raw != want.where || literal.Value != value || literal.Span() != spanFor(sql, want.where) {
							t.Fatalf("WHERE child = %#v", literal)
						}
						order = append(order, literal)
					}
					if pt.Columns != nil {
						cols := pt.Columns
						if len(cols.Items) != 2 || cols.Items[0] == cols.Items[1] {
							t.Fatal("repeated publication columns merged")
						}
						order = append(order, cols)
						start := strings.Index(sql, "(a, a)") + 1
						for j, item := range cols.Items {
							column := item.(*ast.String)
							offset := start + j*3
							if column.Str != "a" || column.Span() != (loc.Span{Start: loc.ByteOffset(offset), End: loc.ByteOffset(offset + 1)}) {
								t.Fatalf("column %d = %#v", j, column)
							}
							order = append(order, column)
						}
						if cols.Span() != loc.Cover(cols.Items[0].Span(), cols.Items[1].Span()) {
							t.Fatal("columns list does not cover both source members")
						}
					}
					checkVisitor(t, obj, order[objectOrderStart:])
					checkVisitor(t, pt, order[objectOrderStart+1:])
				}
			}
			checkVisitor(t, n, order)
			got := restoreString(t, n)
			if next := restoreString(t, mustParseOne(t, got)); next != got {
				t.Fatalf("unstable restore %q -> %q", got, next)
			}
			fresh := mustParseOne(t, sql)
			var newOptions, newObjects *ast.List
			if tc.alter {
				newOptions, newObjects = fresh.(*ast.AlterPublicationStmt).Options, fresh.(*ast.AlterPublicationStmt).Pubobjects
			} else {
				newOptions, newObjects = fresh.(*ast.CreatePublicationStmt).Options, fresh.(*ast.CreatePublicationStmt).Pubobjects
			}
			if fresh == n || (options != nil && (newOptions == options || newOptions.Items[0] == options.Items[0])) || (objects != nil && (newObjects == objects || newObjects.Items[0] == objects.Items[0])) {
				t.Fatal("publication parses share storage")
			}
			if objects != nil {
				newObjects.Items[0] = &ast.String{Str: "detached"}
				if _, ok := objects.Items[0].(*ast.PublicationObjSpec); !ok {
					t.Fatal("object backing slice shared")
				}
			}
		})
	}
	t.Run("publication rename", func(t *testing.T) {
		body := `ALTER PUBLICATION "Pé" RENAME TO "Né"`
		sql := prefix + body
		n := mustParseOne(t, sql).(*ast.RenameStmt)
		object := n.Object.(*ast.String)
		if n.RenameType != ast.OBJECT_PUBLICATION || n.RelationType != 0 || n.Relation != nil || n.Subname != "" || n.Newname != "Né" || n.Behavior != 0 || n.MissingOk || object.Str != "Pé" || object.Span() != loc.InvalidSpan() || n.Span() != spanFor(sql, body) || n.Text() != sql {
			t.Fatalf("publication rename = %#v", n)
		}
		checkVisitor(t, n, []ast.Node{n, object})
		if got := restoreString(t, n); got != body {
			t.Fatalf("publication rename Restore = %q, want %q", got, body)
		}
		replacement := &ast.Integer{Ival: 7}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == object {
				return replacement, true
			}
			return node, true
		}}); !ok || n.Object != replacement || object.Str != "Pé" {
			t.Fatal("rename Object Node contract narrowed")
		}
	})
	t.Run("publication child writeback and rejection", func(t *testing.T) {
		for _, sql := range []string{"CREATE PUBLICATION p FOR TABLE t (a) WHERE (true) WITH (x = 'é')", "ALTER PUBLICATION p ADD TABLE t (a) WHERE (true)"} {
			n := mustParseOne(t, sql)
			var objects *ast.List
			if root, ok := n.(*ast.CreatePublicationStmt); ok {
				objects = root.Pubobjects
			} else {
				objects = n.(*ast.AlterPublicationStmt).Pubobjects
			}
			obj := objects.Items[0].(*ast.PublicationObjSpec)
			pt := obj.Pubtable
			for _, slot := range []ast.Node{objects, pt, pt.Relation, pt.Columns, pt.WhereClause} {
				bad := []ast.Node{nil, reflect.Zero(reflect.TypeOf(slot)).Interface().(ast.Node)}
				if slot != pt.WhereClause {
					bad = append(bad, &ast.Integer{Ival: 1})
				}
				for _, replacement := range bad {
					if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
						if node == slot {
							return replacement, true
						}
						return node, true
					}}); ok {
						t.Fatalf("invalid %T child accepted", slot)
					}
				}
			}
			oldRelation, oldColumns, oldWhere := pt.Relation, pt.Columns, pt.WhereClause
			newRelation, newColumns, newWhere := &ast.TableName{}, &ast.List{Items: []ast.Node{&ast.String{Str: "b"}}}, &ast.Integer{Ival: 9}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				switch node {
				case oldRelation:
					return newRelation, true
				case oldColumns:
					return newColumns, true
				default:
					return node, false
				}
			}, leave: func(node ast.Node) (ast.Node, bool) {
				if node == oldWhere {
					return newWhere, true
				}
				return node, true
			}}); !ok || pt.Relation != newRelation || pt.Columns != newColumns || pt.WhereClause != newWhere || oldColumns.Items[0].(*ast.String).Str != "a" || oldWhere.(*ast.LiteralExpr).Value != "true" {
				t.Fatal("publication table child writeback failed")
			}
			newTable := &ast.PublicationTable{Relation: &ast.TableName{}}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == pt {
					return newTable, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || obj.Pubtable != newTable || pt.WhereClause != newWhere {
				t.Fatal("Pubtable writeback failed")
			}
			newObjects := &ast.List{Items: []ast.Node{&ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA}}}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == objects {
					return newObjects, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("Pubobjects replacement rejected")
			}
			if root, ok := n.(*ast.CreatePublicationStmt); ok {
				if root.Pubobjects != newObjects {
					t.Fatal("create Pubobjects not written")
				}
				oldOptions, newOptions := root.Options, &ast.List{}
				if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
					if node == oldOptions {
						return newOptions, true
					}
					return node, false
				}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || root.Options != newOptions {
					t.Fatal("Options replacement failed")
				}
			} else if n.(*ast.AlterPublicationStmt).Pubobjects != newObjects {
				t.Fatal("alter Pubobjects not written")
			}
		}
	})
	t.Run("alter options list writeback and rejection", func(t *testing.T) {
		n := mustParseOne(t, "ALTER PUBLICATION p SET (x = 'é')").(*ast.AlterPublicationStmt)
		old := n.Options
		for _, bad := range []ast.Node{nil, (*ast.List)(nil), &ast.String{}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == old {
					return bad, true
				}
				return node, true
			}}); ok || n.Options != old {
				t.Fatal("invalid ALTER Options accepted or written")
			}
		}
		replacement := &ast.List{}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Options != replacement || old.Items[0].(*ast.DefElem).Arg.(*ast.String).Str != "é" {
			t.Fatal("ALTER Options writeback changed detached list")
		}
	})
	t.Run("exact diagnostics ownership and parser reuse", func(t *testing.T) {
		p := pgparser.New()
		sql := prefix + "CREATE PUBLICATION p FOR TABLE t (a, a) WHERE (true)"
		first, err := p.ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.CreatePublicationStmt)
		objects, obj := n.Pubobjects, n.Pubobjects.Items[0].(*ast.PublicationObjSpec)
		pt, span, text := obj.Pubtable, n.Span(), n.Text()
		for _, body := range []string{"CREATE PUBLICATION ;", "ALTER PUBLICATION  ;", "ALTER TABLE t REPLICA IDENTITY ;"} {
			badSQL := prefix + body
			got, err := p.ParseOneStmt(badSQL)
			var pe *pgparser.ParseError
			if got != nil || !errors.As(err, &pe) {
				t.Fatalf("malformed publication accepted: %q", body)
			}
			near := body
			if body == "ALTER TABLE t REPLICA IDENTITY ;" {
				near = "REPLICA IDENTITY ;"
			}
			message := "syntax error at line 2 near \"" + near + "\""
			wantSpan := loc.Span{Start: loc.ByteOffset(len(badSQL) - 1), End: loc.ByteOffset(len(badSQL))}
			d := pgparser.ParseDiagnostics(err)
			if pe.Message != message || pe.Position != len(badSQL) || pe.Span != wantSpan || len(d) != 1 || d[0].Message != message || d[0].Span != wantSpan || d[0].Code != "42000" || d[0].Cause != pe {
				t.Fatalf("diagnostic = %#v/%#v", pe, d)
			}
			next, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			fresh := next.(*ast.CreatePublicationStmt).Pubobjects.Items[0].(*ast.PublicationObjSpec).Pubtable
			if fresh == pt || fresh.Relation == pt.Relation || fresh.Columns == pt.Columns || fresh.Columns.Items[0] == pt.Columns.Items[0] || fresh.WhereClause == pt.WhereClause {
				t.Fatal("publication parses share children")
			}
			fresh.Columns.Items[0] = &ast.String{Str: "detached"}
			fresh.Relation.Name.Parts[0].Name = "detached"
			if n.Span() != span || n.Text() != text || n.Pubobjects != objects || objects.Items[0] != obj || obj.Pubtable != pt || pt.Columns.Items[0].(*ast.String).Str != "a" || pt.Relation.Name.Parts[0].Name != "t" {
				t.Fatal("parser reuse changed retained publication")
			}
		}
	})
}
func TestSubscriptionConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string, after int) loc.Span {
		start := strings.Index(sql[after:], raw) + after
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	for _, tc := range []struct {
		name, body, conn string
		kind             ast.AlterSubscriptionType
		publication      bool
		options          bool
		enabled          bool
		missing          bool
		behavior         ast.DropBehavior
	}{
		{name: "rename", body: `ALTER SUBSCRIPTION "S""é" RENAME TO "Né"`},
		{name: "create omitted options", body: `CREATE SUBSCRIPTION "S""é" CONNECTION 'O''é' PUBLICATION "Pé", "Pé"`, conn: "O'é", publication: true},
		{name: "create duplicate options", body: `CREATE SUBSCRIPTION "S""é" CONNECTION '' PUBLICATION "Pé", "Pé" WITH (x=1, x=2)`, publication: true, options: true},
		{name: "alter options", body: `ALTER SUBSCRIPTION "S""é" SET (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_OPTIONS, options: true},
		{name: "alter connection", body: `ALTER SUBSCRIPTION "S""é" CONNECTION 'O''é'`, kind: ast.ALTER_SUBSCRIPTION_CONNECTION, conn: "O'é"},
		{name: "refresh omitted options", body: `ALTER SUBSCRIPTION "S""é" REFRESH PUBLICATION`, kind: ast.ALTER_SUBSCRIPTION_REFRESH},
		{name: "refresh options", body: `ALTER SUBSCRIPTION "S""é" REFRESH PUBLICATION WITH (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_REFRESH, options: true},
		{name: "add omitted options", body: `ALTER SUBSCRIPTION "S""é" ADD PUBLICATION "Pé", "Pé"`, kind: ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION, publication: true},
		{name: "add options", body: `ALTER SUBSCRIPTION "S""é" ADD PUBLICATION "Pé", "Pé" WITH (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION, publication: true, options: true},
		{name: "drop publication", body: `ALTER SUBSCRIPTION "S""é" DROP PUBLICATION "Pé", "Pé" WITH (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_DROP_PUBLICATION, publication: true, options: true},
		{name: "set publication", body: `ALTER SUBSCRIPTION "S""é" SET PUBLICATION "Pé", "Pé" WITH (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_SET_PUBLICATION, publication: true, options: true},
		{name: "enable synthetic bool", body: `ALTER SUBSCRIPTION "S""é" ENABLE`, kind: ast.ALTER_SUBSCRIPTION_ENABLED, options: true, enabled: true},
		{name: "disable synthetic bool", body: `ALTER SUBSCRIPTION "S""é" DISABLE`, kind: ast.ALTER_SUBSCRIPTION_ENABLED, options: true},
		{name: "skip", body: `ALTER SUBSCRIPTION "S""é" SKIP (x=1, x=2)`, kind: ast.ALTER_SUBSCRIPTION_SKIP, options: true},
		{name: "drop default", body: `DROP SUBSCRIPTION "S""é"`, behavior: ast.DROP_RESTRICT},
		{name: "drop cascade", body: `DROP SUBSCRIPTION "S""é" CASCADE`, behavior: ast.DROP_CASCADE},
		{name: "drop if exists", body: `DROP SUBSCRIPTION IF EXISTS "S""é"`, missing: true, behavior: ast.DROP_RESTRICT},
		{name: "drop if exists restrict", body: `DROP SUBSCRIPTION IF EXISTS "S""é" RESTRICT`, missing: true, behavior: ast.DROP_RESTRICT},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			rootSpan := loc.Span{Start: loc.ByteOffset(len(prefix)), End: loc.ByteOffset(len(sql))}
			if n.Span() != rootSpan || sql[n.Span().Start:n.Span().End] != tc.body {
				t.Fatalf("root/source span = %v", n.Span())
			}
			var publication, options *ast.List
			wantOrder := []ast.Node{n}
			switch stmt := n.(type) {
			case *ast.RenameStmt:
				object, ok := stmt.Object.(*ast.String)
				if !ok || stmt.RenameType != ast.OBJECT_SUBSCRIPTION || stmt.RelationType != 0 || stmt.Relation != nil || stmt.Subname != "" || stmt.Newname != "Né" || stmt.Behavior != 0 || stmt.MissingOk || object.Str != `S"é` || object.Span() != loc.InvalidSpan() {
					t.Fatalf("rename fields = %#v/%#v", stmt, stmt.Object)
				}
				wantOrder = append(wantOrder, object)
			case *ast.CreateSubscriptionStmt:
				if stmt.Subname != `S"é` || stmt.Conninfo != tc.conn {
					t.Fatalf("create fields = %#v", stmt)
				}
				publication, options = stmt.Publication, stmt.Options
			case *ast.AlterSubscriptionStmt:
				if stmt.Subname != `S"é` || stmt.Kind != tc.kind || stmt.Conninfo != tc.conn {
					t.Fatalf("alter fields = %#v", stmt)
				}
				publication, options = stmt.Publication, stmt.Options
			case *ast.DropSubscriptionStmt:
				if stmt.Subname != `S"é` || stmt.MissingOk != tc.missing || stmt.Behavior != tc.behavior {
					t.Fatalf("drop fields = %#v", stmt)
				}
			default:
				t.Fatalf("subscription root = %T", n)
			}
			if (publication != nil) != tc.publication || (options != nil) != tc.options {
				t.Fatalf("list nilness = %p/%p", publication, options)
			}
			if publication != nil {
				if len(publication.Items) != 2 || publication.Span() != spanFor(sql, `"Pé"`, 0) || publication.Items[0] == publication.Items[1] {
					t.Fatalf("publication list = %#v", publication)
				}
				wantOrder = append(wantOrder, publication)
				cursor := 0
				for _, item := range publication.Items {
					part, ok := item.(*ast.String)
					want := spanFor(sql, `"Pé"`, cursor)
					if !ok || part.Str != "Pé" || part.Span() != want {
						t.Fatalf("publication item = %#v", item)
					}
					cursor = int(want.End)
					wantOrder = append(wantOrder, part)
				}
			}
			if options != nil {
				wantOrder = append(wantOrder, options)
				if tc.kind == ast.ALTER_SUBSCRIPTION_ENABLED {
					if len(options.Items) != 1 || options.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic options = %#v", options)
					}
					def := options.Items[0].(*ast.DefElem)
					value, ok := def.Arg.(*ast.Boolean)
					if !ok || def.Defname != "enabled" || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != loc.InvalidSpan() || value.Boolval != tc.enabled || value.Span() != loc.InvalidSpan() {
						t.Fatalf("synthetic enabled = %#v/%#v", def, def.Arg)
					}
					wantOrder = append(wantOrder, def, value)
				} else {
					if len(options.Items) != 2 || options.Span() != spanFor(sql, "x=1", 0) || options.Items[0] == options.Items[1] {
						t.Fatalf("definition list = %#v", options)
					}
					for i, raw := range []string{"x=1", "x=2"} {
						def := options.Items[i].(*ast.DefElem)
						value, ok := def.Arg.(*ast.Integer)
						if !ok || def.Defname != "x" || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != spanFor(sql, raw, 0) || value.Ival != int64(i+1) || value.Span() != spanFor(sql, raw[2:], strings.Index(sql, raw)) {
							t.Fatalf("definition %d = %#v/%#v", i, def, def.Arg)
						}
						wantOrder = append(wantOrder, def, value)
					}
				}
			}
			var entered []ast.Node
			got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				entered = append(entered, node)
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
			if !ok || got != n || !reflect.DeepEqual(entered, wantOrder) {
				t.Fatalf("Visitor order = %#v, want %#v", entered, wantOrder)
			}
			for i := range wantOrder {
				if entered[i] != wantOrder[i] {
					t.Fatalf("Visitor pointer %d changed", i)
				}
			}
			restored := restoreString(t, n)
			if _, ok := n.(*ast.RenameStmt); ok && restored != tc.body {
				t.Fatalf("subscription rename Restore = %q, want %q", restored, tc.body)
			}
		})
	}
	t.Run("Visitor replacement rejection and skip", func(t *testing.T) {
		for _, body := range []string{"CREATE SUBSCRIPTION s CONNECTION '' PUBLICATION p", "ALTER SUBSCRIPTION s ENABLE", "DROP SUBSCRIPTION s", "ALTER SUBSCRIPTION s RENAME TO z"} {
			n := mustParseOne(t, prefix+body)
			span, text := n.Span(), n.Text()
			for _, skip := range []bool{false, true} {
				replacement := reflect.New(reflect.TypeOf(n).Elem()).Interface().(ast.Node)
				visits := 0
				got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { visits++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
				if !ok || got != replacement || visits != 1 || replacement.Span() != loc.InvalidSpan() || n.Span() != span || n.Text() != text {
					t.Fatal("concrete replacement changed retained root metadata")
				}
			}
			for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(n)).Interface().(ast.Node), &ast.Integer{}} {
				if got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }}); ok || got != bad {
					t.Fatalf("invalid root %T accepted", bad)
				}
			}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("Leave rejection lost")
			}
		}
	})
	t.Run("Visitor child writeback and rejection", func(t *testing.T) {
		for _, body := range []string{"CREATE SUBSCRIPTION s CONNECTION '' PUBLICATION p WITH (x=1)", "ALTER SUBSCRIPTION s ADD PUBLICATION p WITH (x=1)"} {
			n := mustParseOne(t, body)
			var publication, options *ast.List
			getLists := func() {
				switch stmt := n.(type) {
				case *ast.CreateSubscriptionStmt:
					publication, options = stmt.Publication, stmt.Options
				case *ast.AlterSubscriptionStmt:
					publication, options = stmt.Publication, stmt.Options
				}
			}
			getLists()
			oldPublication, oldOptions := publication, options
			newPublication, newOptions := &ast.List{Items: []ast.Node{&ast.String{Str: "q"}}}, &ast.List{}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				switch node {
				case oldPublication:
					return newPublication, true
				case oldOptions:
					return newOptions, true
				default:
					return node, false
				}
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok {
				t.Fatal("list replacement rejected")
			}
			getLists()
			if publication != newPublication || options != newOptions || oldPublication.Items[0].(*ast.String).Str != "p" || len(oldOptions.Items) != 1 {
				t.Fatal("list writeback changed detached children")
			}
			for _, bad := range []ast.Node{nil, (*ast.List)(nil), &ast.String{}} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
					if node == newPublication {
						return bad, true
					}
					return node, true
				}}); ok {
					t.Fatal("invalid list replacement accepted")
				}
			}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != newPublication }}); ok {
				t.Fatal("child rejection lost")
			}
		}
		rename := mustParseOne(t, "ALTER SUBSCRIPTION s RENAME TO z").(*ast.RenameStmt)
		old, replacement := rename.Object, &ast.Boolean{Boolval: true}
		if _, ok := rename.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); ok || rename.Object != old {
			t.Fatal("cross-type String Enter replacement accepted")
		}
		if _, ok := rename.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return replacement, true
			}
			return node, true
		}}); !ok || rename.Object != replacement || old.(*ast.String).Str != "s" {
			t.Fatal("broad Object writeback narrowed")
		}
		enabled := mustParseOne(t, "ALTER SUBSCRIPTION s ENABLE").(*ast.AlterSubscriptionStmt)
		def := enabled.Options.Items[0].(*ast.DefElem)
		oldValue, newValue := def.Arg, &ast.String{Str: "replacement"}
		if _, ok := enabled.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			if node == oldValue {
				return newValue, true
			}
			return node, true
		}}); !ok || def.Arg != newValue || !oldValue.(*ast.Boolean).Boolval {
			t.Fatal("enabled Arg broad Node writeback narrowed")
		}
		var out strings.Builder
		if err := enabled.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
			t.Fatalf("restored non-boolean enabled argument as %q", out.String())
		}
	})
	t.Run("exact diagnostics ownership and retained parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const body = "CREATE SUBSCRIPTION s CONNECTION 'é' PUBLICATION p, p WITH (x=1, x=2)"
		first, err := p.ParseOneStmt(prefix + body)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.CreateSubscriptionStmt)
		span, text, publication, options := n.Span(), n.Text(), n.Publication, n.Options
		for _, invalid := range []string{"CREATE SUBSCRIPTION s CONNECTION", "ALTER SUBSCRIPTION s SET", "ALTER SUBSCRIPTION s ADD PUBLICATION", "ALTER SUBSCRIPTION s SKIP", "DROP SUBSCRIPTION IF EXISTS", "ALTER SUBSCRIPTION s RENAME TO"} {
			sql := prefix + invalid + strings.Repeat(" ", 32) + ";"
			got, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if got != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid SQL = %T/%v", got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			const message = "syntax error at line 2 near \";\""
			if parseErr.Message != message || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != message || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			other := fresh.(*ast.CreateSubscriptionStmt)
			if other == n || other.Publication == publication || other.Options == options || other.Publication.Items[0] == publication.Items[0] || other.Options.Items[0] == options.Items[0] || other.Options.Items[0].(*ast.DefElem).Arg == options.Items[0].(*ast.DefElem).Arg {
				t.Fatal("independent parses share mutable children")
			}
			other.Publication.Items[0].(*ast.String).Str = "changed"
			other.Options.Items[0].(*ast.DefElem).Arg.(*ast.Integer).Ival = 99
			if n.Span() != span || n.Text() != text || n.Publication != publication || n.Options != options || publication.Items[0].(*ast.String).Str != "p" || options.Items[0].(*ast.DefElem).Arg.(*ast.Integer).Ival != 1 {
				t.Fatal("parser reuse changed retained fields/pointers/source")
			}
		}
	})
}
func TestObjectOwnerConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkOrder := func(t *testing.T, n ast.Node, want []ast.Node, wantOK bool) {
		t.Helper()
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if ok != wantOK || got != n || !reflect.DeepEqual(entered, want) {
			t.Fatalf("Visitor = %#v/%v, want %#v/%v", entered, ok, want, wantOK)
		}
		for i := range want {
			if entered[i] != want[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
	}
	for _, tc := range []struct {
		name, command, target, shape string
		kind                         ast.ObjectType
	}{
		{"aggregate", "AGGREGATE", `"Σ"."Fé"(*)`, "star", ast.OBJECT_AGGREGATE},
		{"collation", "COLLATION", `"Σ"."Oé"`, "list", ast.OBJECT_COLLATION},
		{"conversion", "CONVERSION", `"Σ"."Oé"`, "list", ast.OBJECT_CONVERSION},
		{"database", "DATABASE", `"Oé"`, "string", ast.OBJECT_DATABASE},
		{"domain", "DOMAIN", `"Σ"."Oé"`, "list", ast.OBJECT_DOMAIN},
		{"function", "FUNCTION", `"Fé"()`, "empty", ast.OBJECT_FUNCTION},
		{"procedural language", "PROCEDURAL LANGUAGE", `"Oé"`, "string", ast.OBJECT_LANGUAGE},
		{"large object", "LARGE OBJECT", "-42", "integer", ast.OBJECT_LARGEOBJECT},
		{"operator", "OPERATOR", "+ (NONE, integer)", "unary", ast.OBJECT_OPERATOR},
		{"operator class", "OPERATOR CLASS", `"Σ"."Oé" USING "Mé"`, "method", ast.OBJECT_OPCLASS},
		{"operator family", "OPERATOR FAMILY", `"Σ"."Oé" USING "Mé"`, "method", ast.OBJECT_OPFAMILY},
		{"procedure", "PROCEDURE", `"Fé"()`, "empty", ast.OBJECT_PROCEDURE},
		{"routine", "ROUTINE", `"Fé"()`, "empty", ast.OBJECT_ROUTINE},
		{"schema", "SCHEMA", `"Oé"`, "string", ast.OBJECT_SCHEMA},
		{"type", "TYPE", `"Σ"."Oé"`, "list", ast.OBJECT_TYPE},
		{"tablespace", "TABLESPACE", `"Oé"`, "string", ast.OBJECT_TABLESPACE},
		{"statistics", "STATISTICS", `"Σ"."Oé"`, "list", ast.OBJECT_STATISTIC_EXT},
		{"text search dictionary", "TEXT SEARCH DICTIONARY", `"Σ"."Oé"`, "list", ast.OBJECT_TSDICTIONARY},
		{"text search configuration", "TEXT SEARCH CONFIGURATION", `"Σ"."Oé"`, "list", ast.OBJECT_TSCONFIGURATION},
		{"foreign data wrapper", "FOREIGN DATA WRAPPER", `"Oé"`, "string", ast.OBJECT_FDW},
		{"server", "SERVER", `"Oé"`, "string", ast.OBJECT_FOREIGN_SERVER},
		{"event trigger", "EVENT TRIGGER", `"Oé"`, "string", ast.OBJECT_EVENT_TRIGGER},
		{"publication", "PUBLICATION", `"Oé"`, "string", ast.OBJECT_PUBLICATION},
		{"subscription", "SUBSCRIPTION", `"Oé"`, "string", ast.OBJECT_SUBSCRIPTION},
		{"language without procedural", "LANGUAGE", `"Oé"`, "string", ast.OBJECT_LANGUAGE},
		{"function unspecified", "FUNCTION", `"Fé"`, "unspecified", ast.OBJECT_FUNCTION},
		{"large float spelling", "LARGE OBJECT", "+1.50", "float", ast.OBJECT_LARGEOBJECT},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "ALTER " + tc.command + " " + tc.target + ` OWNER TO "R""é"`
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterOwnerStmt)
			role := n.Newowner
			roleSpan := spanFor(sql, `"R""é"`)
			if n.ObjectType != tc.kind || n.Relation != nil || n.Object == nil || role == nil || role.Roletype != int(ast.ROLESPEC_CSTRING) || role.Location != 0 || role.Rolename.Name != `R"é` || role.Rolename.Raw != `"R""é"` || role.Rolename.Quote != lex.QuoteDouble || role.Rolename.Span != roleSpan || role.Span() != roleSpan || n.Span() != spanFor(sql, body) {
				t.Fatalf("owner fields = %#v/%#v", n, role)
			}
			order := []ast.Node{n}
			switch tc.shape {
			case "string":
				object, ok := n.Object.(*ast.String)
				if !ok || object.Str != "Oé" || object.Span() != loc.InvalidSpan() {
					t.Fatalf("synthetic object = %#v", n.Object)
				}
				order = append(order, object)
			case "list", "method":
				list, ok := n.Object.(*ast.List)
				want := []string{"Σ", "Oé"}
				if tc.shape == "method" {
					want = []string{"Mé", "Σ", "Oé"}
				}
				if !ok || len(list.Items) != len(want) || list.Span() != spanFor(sql, `"Σ"."Oé"`) {
					t.Fatalf("qualified object = %#v", n.Object)
				}
				order = append(order, list)
				for i, value := range want {
					part := list.Items[i].(*ast.String)
					wantSpan := spanFor(sql, `"`+value+`"`)
					if tc.shape == "method" && i == 0 {
						wantSpan = loc.InvalidSpan()
					}
					if part.Str != value || part.Span() != wantSpan {
						t.Fatalf("name %d = %#v/%v", i, part, part.Span())
					}
					order = append(order, part)
				}
			case "integer":
				object, ok := n.Object.(*ast.Integer)
				if !ok || object.Ival != -42 || object.Span() != spanFor(sql, tc.target) {
					t.Fatalf("numeric object = %#v", n.Object)
				}
				order = append(order, object)
			case "float":
				object, ok := n.Object.(*ast.Float)
				if !ok || object.Fval != "1.50" || object.Span() != spanFor(sql, tc.target) {
					t.Fatalf("float object = %#v", n.Object)
				}
				order = append(order, object)
			default:
				object, ok := n.Object.(*ast.ObjectWithArgs)
				wantNames := 1
				if tc.shape == "star" {
					wantNames = 2
				}
				if !ok || object.ArgsUnspecified != (tc.shape == "unspecified") || object.Objname == nil || len(object.Objname.Items) != wantNames || object.Span() != spanFor(sql, tc.target) {
					t.Fatalf("signature object = %#v", n.Object)
				}
				part := object.Objname.Items[0].(*ast.String)
				name, nameSpan := "Fé", spanFor(sql, `"Fé"`)
				if tc.shape == "unary" {
					name, nameSpan = "+", spanFor(sql, "+")
				}
				if tc.shape == "unspecified" {
					nameSpan = loc.InvalidSpan()
				}
				if tc.shape == "star" {
					name, nameSpan = "Σ", spanFor(sql, `"Σ"."Fé"`)
				}
				partSpan := loc.InvalidSpan()
				if tc.shape == "unary" {
					partSpan = spanFor(sql, "+")
				}
				if part.Str != name || part.Span() != partSpan || object.Objname.Span() != nameSpan {
					t.Fatalf("signature name = %#v/%v", part, object.Objname.Span())
				}
				order = append(order, object, object.Objname, part)
				if tc.shape == "star" {
					function := object.Objname.Items[1].(*ast.String)
					if function.Str != "Fé" || function.Span() != spanFor(sql, `"Fé"`) {
						t.Fatalf("qualified function name = %#v/%v", function, function.Span())
					}
					order = append(order, function)
				}
				switch tc.shape {
				case "star":
					if object.Objargs == nil || len(object.Objargs.Items) != 1 || object.Objargs.Span() != loc.InvalidSpan() {
						t.Fatalf("star list = %#v", object.Objargs)
					}
					star, ok := object.Objargs.Items[0].(*ast.A_Star)
					if !ok || star.Span() != loc.InvalidSpan() {
						t.Fatalf("star = %#v", object.Objargs.Items[0])
					}
					order = append(order, object.Objargs, star)
				case "unary":
					if object.Objargs == nil || len(object.Objargs.Items) != 2 || object.Objargs.Items[0] != nil || object.Objargs.Span() != spanFor(sql, "(NONE, integer)") {
						t.Fatalf("unary slots = %#v", object.Objargs)
					}
					arg, ok := object.Objargs.Items[1].(*ast.DataType)
					if !ok || arg.Type == nil || arg.Span() != loc.InvalidSpan() {
						t.Fatalf("unary right type = %#v", object.Objargs.Items[1])
					}
					order = append(order, object.Objargs, arg, arg.Type)
				default:
					if object.Objargs != nil {
						t.Fatalf("empty/unspecified args = %#v", object.Objargs)
					}
				}
			}
			order = append(order, role)
			checkOrder(t, n, order, true)
			restoreString(t, n)
			other := mustParseOne(t, sql).(*ast.AlterOwnerStmt)
			if other == n || other.Object == n.Object || other.Newowner == role {
				t.Fatal("independent owner parses share mutable nodes")
			}
			other.Newowner.Rolename.Name = "changed"
			if role.Rolename.Name != `R"é` {
				t.Fatal("fresh owner mutation changed retained role")
			}
		})
	}
	for _, tc := range []struct {
		name, raw, restored, value string
		kind                       ast.RoleSpecType
	}{
		{"quoted role", `"R""é"`, `"R""é"`, `R"é`, ast.ROLESPEC_CSTRING},
		{"public sentinel", "public", "PUBLIC", "public", ast.ROLESPEC_PUBLIC},
		{"quoted public", `"public"`, `"public"`, "public", ast.ROLESPEC_CSTRING},
		{"current role", "CURRENT_ROLE", "CURRENT_ROLE", "", ast.ROLESPEC_CURRENT_ROLE},
		{"current user", "CURRENT_USER", "CURRENT_USER", "", ast.ROLESPEC_CURRENT_USER},
		{"session user", "SESSION_USER", "SESSION_USER", "", ast.ROLESPEC_SESSION_USER},
	} {
		t.Run("table owner "+tc.name, func(t *testing.T) {
			body := "ALTER TABLE t OWNER TO " + tc.raw
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterTableStmt)
			if len(n.Specs) != 1 || n.Span() != spanFor(sql, body) {
				t.Fatalf("table owner = %#v", n)
			}
			spec := n.Specs[0]
			role := spec.Owner
			if spec.Tp != ast.AlterTableOwner || role == nil || role.Roletype != int(tc.kind) || role.Rolename.Name != tc.value || role.Location != 0 || role.Span() != spanFor(sql, tc.raw) || spec.Span() != spanFor(sql, "OWNER TO "+tc.raw) {
				t.Fatalf("table owner spec = %#v/%#v", spec, role)
			}
			wantSpec := ast.AlterTableSpec{Tp: ast.AlterTableOwner, Owner: role}
			wantSpec.SetSpan(spec.Span())
			if !reflect.DeepEqual(*spec, wantSpec) {
				t.Fatalf("non-owner fields changed = %#v", spec)
			}
			if restoreString(t, n) != `ALTER TABLE "t" OWNER TO `+tc.restored {
				t.Fatalf("owner Restore = %q", restoreString(t, n))
			}
			checkOrder(t, spec, []ast.Node{spec, role}, true)
			replacement := &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CURRENT_USER)}
			if _, ok := spec.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == role {
					return replacement, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || spec.Owner != replacement || role.Rolename.Name != tc.value {
				t.Fatal("table owner pointer writeback changed detached role")
			}
		})
	}
	for _, tc := range []struct {
		name, body, restored string
		cascade, reassign    bool
	}{
		{"drop owned default", "DROP OWNED BY r, r", `DROP OWNED BY "r", "r"`, false, false},
		{"drop owned restrict", "DROP OWNED BY r, r RESTRICT", `DROP OWNED BY "r", "r"`, false, false},
		{"drop owned cascade", "DROP OWNED BY r, r CASCADE", `DROP OWNED BY "r", "r" CASCADE`, true, false},
		{"drop owned special identities lose kind", "DROP OWNED BY CURRENT_ROLE, public", `DROP OWNED BY "", "public"`, false, false},
		{"reassign owned duplicates", "REASSIGN OWNED BY r, r TO z", `REASSIGN OWNED BY "r", "r" TO "z"`, false, true},
		{"reassign special identity loses kind", "REASSIGN OWNED BY CURRENT_USER, SESSION_USER TO CURRENT_ROLE", `REASSIGN OWNED BY "", "" TO ""`, false, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			if n.Span() != spanFor(sql, tc.body) || restoreNode(t, n) != tc.restored {
				t.Fatalf("owned span/Restore = %v/%q", n.Span(), restoreNode(t, n))
			}
			switch stmt := n.(type) {
			case *ast.DropOwnedStmt:
				if tc.reassign || stmt.Cascade != tc.cascade || len(stmt.Roles) != 2 || stmt.Roles[0] == stmt.Roles[1] {
					t.Fatalf("drop identities = %#v", stmt)
				}
				want := []string{"r", "r"}
				if strings.Contains(tc.body, "CURRENT_ROLE") {
					want = []string{"", "public"}
				}
				for i, role := range stmt.Roles {
					if role == nil || role.Username != want[i] || role.Hostname != "" {
						t.Fatalf("identity %d = %#v", i, role)
					}
				}
				fresh := mustParseOne(t, sql).(*ast.DropOwnedStmt)
				if fresh.Roles[0] == stmt.Roles[0] || fresh.Roles[1] == stmt.Roles[1] {
					t.Fatal("shared identity pointers")
				}
			case *ast.ReassignOwnedStmt:
				if !tc.reassign || len(stmt.Roles) != 2 || stmt.Roles[0] == stmt.Roles[1] || stmt.NewRole == nil || stmt.NewRole.Hostname != "" {
					t.Fatalf("reassign identities = %#v", stmt)
				}
				want, target := "r", "z"
				if strings.Contains(tc.body, "CURRENT_USER") {
					want, target = "", ""
				}
				if stmt.NewRole.Username != target || stmt.Roles[0].Username != want || stmt.Roles[1].Username != want || stmt.Roles[0].Hostname != "" || stmt.Roles[1].Hostname != "" {
					t.Fatalf("reassign values = %#v", stmt)
				}
				fresh := mustParseOne(t, sql).(*ast.ReassignOwnedStmt)
				if fresh.NewRole == stmt.NewRole || fresh.Roles[0] == stmt.Roles[0] {
					t.Fatal("shared reassign identities")
				}
			}
			checkOrder(t, n, []ast.Node{n}, true)
		})
	}
	t.Run("Visitor owner writeback rejection and skip", func(t *testing.T) {
		n := mustParseOne(t, "ALTER DATABASE d OWNER TO r").(*ast.AlterOwnerStmt)
		oldObject, oldRole := n.Object, n.Newowner
		object, role := &ast.Boolean{Boolval: true}, &ast.RoleSpec{Roletype: int(ast.ROLESPEC_SESSION_USER)}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldObject:
				return object, true
			case oldRole:
				return role, true
			default:
				return node, true
			}
		}}); !ok || n.Object != object || n.Newowner != role || oldObject.(*ast.String).Str != "d" || oldRole.Rolename.Name != "r" {
			t.Fatal("owner writeback narrowed Object or changed detached nodes")
		}
		for _, bad := range []ast.Node{nil, (*ast.RoleSpec)(nil), &ast.String{}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
				if node == role {
					return bad, true
				}
				return node, true
			}}); ok || n.Newowner != role {
				t.Fatal("invalid Newowner written back")
			}
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != object }}); ok {
			t.Fatal("object rejection lost")
		}
		for _, root := range []ast.Node{n, &ast.AlterTableSpec{Tp: ast.AlterTableOwner, Owner: role}, &ast.DropOwnedStmt{}, &ast.ReassignOwnedStmt{}} {
			for _, skip := range []bool{false, true} {
				replacement := reflect.New(reflect.TypeOf(root).Elem()).Interface().(ast.Node)
				got, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
				if !ok || got != replacement || replacement.Span() != loc.InvalidSpan() {
					t.Fatal("concrete owner replacement rejected")
				}
			}
			visits := 0
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { visits++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || visits != 1 {
				t.Fatal("skip visited owner children")
			}
			for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(root)).Interface().(ast.Node), &ast.Integer{}} {
				if _, ok := root.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }}); ok {
					t.Fatal("invalid owner root accepted")
				}
			}
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("root Leave rejection lost")
			}
		}
	})
	t.Run("exact diagnostics and retained owner parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const body = `ALTER DATABASE "Oé" OWNER TO "Ré"`
		first, err := p.ParseOneStmt(prefix + body)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.AlterOwnerStmt)
		span, text, object, role := n.Span(), n.Text(), n.Object, n.Newowner
		for _, invalid := range []string{"ALTER DATABASE d OWNER TO", "ALTER TABLE t OWNER TO", "ALTER OPERATOR CLASS c USING", "DROP OWNED BY", "REASSIGN OWNED BY r TO"} {
			sql := prefix + invalid + strings.Repeat(" ", 32) + ";"
			got, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if got != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid owner = %T/%v", got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			const message = "syntax error at line 2 near \";\""
			if parseErr.Message != message || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != message || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("owner diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			other := fresh.(*ast.AlterOwnerStmt)
			if other == n || other.Object == object || other.Newowner == role || n.Span() != span || n.Text() != text || n.Object != object || n.Newowner != role || object.(*ast.String).Str != "Oé" || role.Rolename.Name != "Ré" {
				t.Fatal("success/failure/success changed retained owner")
			}
		}
	})
}
func TestDefaultPrivilegeConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkOrder := func(t *testing.T, n ast.Node, want []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || !reflect.DeepEqual(entered, want) {
			t.Fatalf("default privilege Visitor = %#v, want %#v", entered, want)
		}
		for i := range want {
			if entered[i] != want[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
	}
	t.Run("schema usage", func(t *testing.T) {
		n := mustParseOne(t, "ALTER DEFAULT PRIVILEGES GRANT USAGE ON SCHEMAS TO r").(*ast.AlterDefaultPrivilegesStmt)
		if uint32(n.Action.Privs[0].Priv) != 1<<22 {
			t.Fatalf("USAGE = %#v", n.Action.Privs[0])
		}
	})
	for target, kind := range map[string]ast.ObjectTypeType{"TABLES": ast.ObjectTypeTable, "FUNCTIONS": ast.ObjectTypeFunction, "ROUTINES": ast.ObjectTypeFunction, "SEQUENCES": ast.ObjectTypeSequence, "TYPES": ast.ObjectTypeUserType, "SCHEMAS": ast.ObjectTypeSchema} {
		t.Run("grant ALL target "+target, func(t *testing.T) {
			body := "ALTER DEFAULT PRIVILEGES GRANT ALL ON " + target + " TO r"
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterDefaultPrivilegesStmt)
			a := n.Action
			if n.Options != nil || n.Span() != spanFor(sql, body) || a == nil || a.Span() != spanFor(sql, "GRANT ALL ON "+target+" TO r") || !a.IsGrant || a.GrantOption || a.WithGrant || a.Grantor != nil || a.Behavior != 0 || a.ObjectType != kind || a.Level != nil || a.Objects != nil || a.TargetNodes != nil || len(a.Privs) != 1 || len(a.Users) != 1 {
				t.Fatalf("default grant fields = %#v/%#v", n, a)
			}
			priv, user := a.Privs[0], a.Users[0]
			if priv.Name != "all" || uint32(priv.Priv) != 1<<21 || priv.Cols != nil || priv.Span() != loc.InvalidSpan() || user.User == nil || user.User.Username != "r" || user.User.Hostname != "" || user.User.CurrentUser || user.User.AuthUsername != "" || user.User.AuthHostname != "" || user.AuthOpt != nil || !user.IsRole || user.Role == nil || user.Role.Rolename.Name != "r" || user.Role.Rolename.Quote != lex.QuoteUnquoted || user.Role.Rolename.Raw != "r" || user.Role.Location != 0 || user.Role.Span() != spanFor(sql, "r") {
				t.Fatalf("grant privilege/grantee = %#v/%#v", priv, user)
			}
			if restoreNode(t, a) != `GRANT ALL ON `+strings.TrimSuffix(strings.Replace(target, "ROUTINES", "FUNCTIONS", 1), "S")+`  TO "r"` {
				t.Fatalf("lossy inner Restore = %q", restoreNode(t, a))
			}
			checkOrder(t, n, []ast.Node{n, a, priv, user.Role})
			restoreString(t, n)
		})
	}
	for _, tc := range []struct {
		name, action, restored string
		option                 bool
		behavior               ast.DropBehavior
	}{
		{"grant option and grantor", "GRANT SELECT, SELECT ON TABLES TO r, r WITH GRANT OPTION GRANTED BY CURRENT_USER", `GRANT SELECT, SELECT ON TABLE  TO "r", "r" WITH GRANT OPTION GRANTED BY CURRENT_USER`, true, 0},
		{"revoke default", "REVOKE SELECT, SELECT ON TABLES FROM r, r GRANTED BY CURRENT_USER", `GRANT SELECT, SELECT ON TABLE  TO "r", "r" GRANTED BY CURRENT_USER`, false, ast.DROP_RESTRICT},
		{"revoke cascade", "REVOKE SELECT, SELECT ON TABLES FROM r, r GRANTED BY CURRENT_USER CASCADE", `GRANT SELECT, SELECT ON TABLE  TO "r", "r" GRANTED BY CURRENT_USER`, false, ast.DROP_CASCADE},
		{"revoke grant option", "REVOKE GRANT OPTION FOR SELECT, SELECT ON TABLES FROM r, r GRANTED BY CURRENT_USER RESTRICT", `GRANT SELECT, SELECT ON TABLE  TO "r", "r" WITH GRANT OPTION GRANTED BY CURRENT_USER`, true, ast.DROP_RESTRICT},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := "ALTER DEFAULT PRIVILEGES " + tc.action
			sql := prefix + body
			n := mustParseOne(t, sql).(*ast.AlterDefaultPrivilegesStmt)
			a := n.Action
			if n.Options != nil || n.Span() != spanFor(sql, body) || a == nil || a.Span() != spanFor(sql, tc.action) || a.IsGrant != strings.HasPrefix(tc.action, "GRANT ") || a.GrantOption != tc.option || a.WithGrant || a.Behavior != tc.behavior || a.ObjectType != ast.ObjectTypeTable || a.Level != nil || a.Objects != nil || a.TargetNodes != nil || len(a.Privs) != 2 || len(a.Users) != 2 || a.Privs[0] == a.Privs[1] || a.Users[0] == a.Users[1] || a.Users[0].User == a.Users[1].User || a.Users[0].Role == a.Users[1].Role {
				t.Fatalf("default action = %#v", a)
			}
			order := []ast.Node{n, a}
			for _, priv := range a.Privs {
				if priv.Name != "select" || uint32(priv.Priv) != 4 || priv.Cols != nil || priv.Span() != loc.InvalidSpan() {
					t.Fatalf("select privilege = %#v", priv)
				}
				order = append(order, priv)
			}
			for _, user := range a.Users {
				if !user.IsRole || user.AuthOpt != nil || user.User == nil || user.User.Username != "r" || user.User.Hostname != "" || user.User.CurrentUser || user.User.AuthUsername != "" || user.User.AuthHostname != "" || user.Role == nil || user.Role.Rolename.Name != "r" || user.Role.Roletype != int(ast.ROLESPEC_CSTRING) || user.Role.Location != 0 {
					t.Fatalf("grantee = %#v", user)
				}
				order = append(order, user.Role)
			}
			if a.Grantor == nil || a.Grantor.Roletype != int(ast.ROLESPEC_CURRENT_USER) || a.Grantor.Rolename != (lex.Ident{}) || a.Grantor.Location != 0 || a.Grantor.Span() != spanFor(sql, "CURRENT_USER") {
				t.Fatalf("grantor = %#v", a.Grantor)
			}
			order = append(order, a.Grantor)
			checkOrder(t, n, order)
			if restoreNode(t, a) != tc.restored {
				t.Fatalf("inner action Restore = %q", restoreNode(t, a))
			}
			restoreString(t, n)
		})
	}
	t.Run("ordered duplicate schema role and user options", func(t *testing.T) {
		const rawOptions = `IN SCHEMA "Σ", "Σ" FOR ROLE "Ré", "Ré" FOR USER CURRENT_ROLE FOR ROLE "Ré"`
		const action = "GRANT ALL ON TABLES TO public"
		body := "ALTER DEFAULT PRIVILEGES " + rawOptions + " " + action
		sql := prefix + body
		n := mustParseOne(t, sql).(*ast.AlterDefaultPrivilegesStmt)
		if n.Options == nil || len(n.Options.Items) != 4 || n.Action == nil || n.Span() != spanFor(sql, body) || n.Options.Span() != spanFor(sql, `IN SCHEMA "Σ", "Σ"`) || n.Action.Span() != spanFor(sql, action) {
			t.Fatalf("default options = %#v", n)
		}
		order := []ast.Node{n, n.Options}
		for i, tc := range []struct {
			raw, name, first string
			count            int
		}{
			{`IN SCHEMA "Σ", "Σ"`, "schemas", `"Σ"`, 2},
			{`FOR ROLE "Ré", "Ré"`, "roles", `"Ré"`, 2},
			{"FOR USER CURRENT_ROLE", "roles", "CURRENT_ROLE", 1},
			{`FOR ROLE "Ré"`, "roles", `"Ré"`, 1},
		} {
			def := n.Options.Items[i].(*ast.DefElem)
			list, ok := def.Arg.(*ast.List)
			start := strings.Index(sql, tc.raw)
			if i == 3 {
				start = strings.LastIndex(sql, tc.raw)
			}
			wantSpan := loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(tc.raw))}
			listStart := start + strings.Index(tc.raw, tc.first)
			if !ok || def.Defname != tc.name || def.Defnamespace != "" || def.Defaction != 0 || def.Location != -1 || def.Span() != wantSpan || len(list.Items) != tc.count || list.Span() != (loc.Span{Start: loc.ByteOffset(listStart), End: loc.ByteOffset(listStart + len(tc.first))}) {
				t.Fatalf("option %d = %#v/%#v", i, def, def.Arg)
			}
			order = append(order, def, list)
			cursor := listStart
			for j, item := range list.Items {
				if j > 0 && item == list.Items[0] {
					t.Fatal("duplicate occurrence shares a node")
				}
				offset := cursor + strings.Index(sql[cursor:], tc.first)
				itemSpan := loc.Span{Start: loc.ByteOffset(offset), End: loc.ByteOffset(offset + len(tc.first))}
				cursor = int(itemSpan.End)
				if item.Span() != itemSpan {
					t.Fatalf("option child span = %v, want %v", item.Span(), itemSpan)
				}
				if i == 0 {
					if item.(*ast.String).Str != "Σ" {
						t.Fatal("schema text changed")
					}
				} else {
					role := item.(*ast.RoleSpec)
					kind, value := ast.ROLESPEC_CSTRING, "Ré"
					if i == 2 {
						kind, value = ast.ROLESPEC_CURRENT_ROLE, ""
					}
					if role.Roletype != int(kind) || role.Rolename.Name != value || role.Location != 0 {
						t.Fatalf("role option = %#v", role)
					}
				}
				order = append(order, item)
			}
		}
		a := n.Action
		order = append(order, a, a.Privs[0], a.Users[0].Role)
		if a.Users[0].Role.Roletype != int(ast.ROLESPEC_PUBLIC) || a.Users[0].User.Username != "public" {
			t.Fatal("public grantee kind changed")
		}
		checkOrder(t, n, order)
		restoreString(t, n)
	})
	t.Run("Visitor writeback rejection and skip", func(t *testing.T) {
		n := mustParseOne(t, "ALTER DEFAULT PRIVILEGES IN SCHEMA s GRANT SELECT ON TABLES TO r GRANTED BY CURRENT_USER").(*ast.AlterDefaultPrivilegesStmt)
		options, action := n.Options, n.Action
		def := options.Items[0].(*ast.DefElem)
		oldArg, newArg := def.Arg, &ast.Boolean{Boolval: true}
		priv, role, grantor := action.Privs[0], action.Users[0].Role, action.Grantor
		newPriv := &ast.PrivElem{Name: "all"}
		newRole, newGrantor := &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CURRENT_ROLE)}, &ast.RoleSpec{Roletype: int(ast.ROLESPEC_SESSION_USER)}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
			switch node {
			case oldArg:
				return newArg, true
			case priv:
				return newPriv, true
			case role:
				return newRole, true
			case grantor:
				return newGrantor, true
			default:
				return node, true
			}
		}}); !ok || def.Arg != newArg || action.Privs[0] != newPriv || action.Users[0].Role != newRole || action.Grantor != newGrantor || priv.Name != "select" || role.Rolename.Name != "r" {
			t.Fatal("default child writeback changed detached nodes")
		}
		for _, slot := range []ast.Node{options, action} {
			badTyped := reflect.Zero(reflect.TypeOf(slot)).Interface().(ast.Node)
			for _, bad := range []ast.Node{nil, badTyped, &ast.String{}} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) {
					if node == slot {
						return bad, true
					}
					return node, true
				}}); ok || n.Options != options || n.Action != action {
					t.Fatal("invalid option/action replacement accepted")
				}
			}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != slot }}); ok {
				t.Fatal("child rejection lost")
			}
		}
		newOptions, newAction := &ast.List{}, &ast.GrantStmt{}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == options {
				return newOptions, true
			}
			if node == action {
				return newAction, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.Options != newOptions || n.Action != newAction {
			t.Fatal("option/action pointer writeback failed")
		}
		for _, skip := range []bool{false, true} {
			replacement := &ast.AlterDefaultPrivilegesStmt{}
			if got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || got != replacement || replacement.Span() != loc.InvalidSpan() {
				t.Fatal("concrete replacement failed")
			}
		}
		for _, bad := range []ast.Node{nil, (*ast.AlterDefaultPrivilegesStmt)(nil), &ast.String{}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) { t.Fatal("invalid root reached Leave"); return node, true }}); ok {
				t.Fatal("invalid default privilege root accepted")
			}
		}
		visits := 0
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { visits++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok || visits != 1 {
			t.Fatal("skip/Leave rejection changed")
		}
	})
	t.Run("exact diagnostics ownership and retained parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const body = "ALTER DEFAULT PRIVILEGES FOR ROLE r IN SCHEMA s GRANT SELECT ON TABLES TO r"
		first, err := p.ParseOneStmt(prefix + body)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.AlterDefaultPrivilegesStmt)
		span, text, options, action := n.Span(), n.Text(), n.Options, n.Action
		for _, invalid := range []string{"ALTER DEFAULT PRIVILEGES IN SCHEMA", "ALTER DEFAULT PRIVILEGES FOR ROLE", "ALTER DEFAULT PRIVILEGES FOR USER", "ALTER DEFAULT PRIVILEGES GRANT ALL ON TABLES TO", "ALTER DEFAULT PRIVILEGES REVOKE ALL ON TYPES FROM", "ALTER DEFAULT PRIVILEGES REVOKE GRANT OPTION FOR ALL ON SCHEMAS FROM"} {
			sql := prefix + invalid + strings.Repeat(" ", 32) + ";"
			got, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if got != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid default privilege = %T/%v", got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			const message = "syntax error at line 2 near \";\""
			if parseErr.Message != message || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != message || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("default privilege diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			other := fresh.(*ast.AlterDefaultPrivilegesStmt)
			if other == n || other.Options == options || other.Action == action || other.Options.Items[0] == options.Items[0] || other.Options.Items[0].(*ast.DefElem).Arg == options.Items[0].(*ast.DefElem).Arg || other.Action.Privs[0] == action.Privs[0] || other.Action.Users[0] == action.Users[0] || other.Action.Users[0].User == action.Users[0].User || other.Action.Users[0].Role == action.Users[0].Role {
				t.Fatal("independent default privilege parse shares owned children")
			}
			other.Action.Privs[0].Name = "changed"
			other.Action.Users[0].Role.Rolename.Name = "changed"
			if n.Span() != span || n.Text() != text || n.Options != options || n.Action != action || action.Privs[0].Name != "select" || action.Users[0].Role.Rolename.Name != "r" {
				t.Fatal("parser reuse changed retained default privileges")
			}
		}
	})
}
func TestResourceGroupConstructionAlignment(t *testing.T) {
	const prefix = "/*é*/\n"
	spanFor := func(sql, raw string) loc.Span {
		start := strings.Index(sql, raw)
		return loc.Span{Start: loc.ByteOffset(start), End: loc.ByteOffset(start + len(raw))}
	}
	checkOrder := func(t *testing.T, n ast.Node, want []ast.Node) {
		t.Helper()
		var entered []ast.Node
		got, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { entered = append(entered, node); return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
		if !ok || got != n || !reflect.DeepEqual(entered, want) {
			t.Fatalf("resource group Visitor = %#v, want %#v", entered, want)
		}
		for i := range want {
			if entered[i] != want[i] {
				t.Fatalf("Visitor pointer %d changed", i)
			}
		}
	}
	for _, tc := range []struct {
		name, body string
		system     bool
		alter      bool
		force      bool
		vcpu       []struct{ from, to uint64 }
		priority   *int
		state      int
	}{
		{"create user empty", "CREATE RESOURCE GROUP \"Gé\" TYPE = USER", false, false, false, nil, nil, ast.ResourceGroupStateNone},
		{"create system range priority enable", "CREATE RESOURCE GROUP \"Gé\" TYPE = SYSTEM VCPU = 1-3 VCPU = 4 THREAD_PRIORITY = 7 ENABLE", true, false, false, []struct{ from, to uint64 }{{1, 3}, {4, 4}}, func() *int { n := 7; return &n }(), ast.ResourceGroupStateEnable},
		{"create duplicate options first values", "CREATE RESOURCE GROUP \"Gé\" TYPE = USER VCPU = 1-3 VCPU = 9 THREAD_PRIORITY = 7 THREAD_PRIORITY = 8 ENABLE DISABLE", false, false, false, []struct{ from, to uint64 }{{1, 3}, {9, 9}}, func() *int { n := 7; return &n }(), ast.ResourceGroupStateEnable},
		{"zero descending range first disable", "CREATE RESOURCE GROUP \"Gé\" TYPE = USER VCPU = 0 VCPU = 5-2 THREAD_PRIORITY = 0 DISABLE ENABLE", false, false, false, []struct{ from, to uint64 }{{0, 0}, {5, 2}}, func() *int { n := 0; return &n }(), ast.ResourceGroupStateDisable},
		{"alter empty", "ALTER RESOURCE GROUP \"Gé\"", false, true, false, nil, nil, ast.ResourceGroupStateNone},
		{"alter range disable", "ALTER RESOURCE GROUP \"Gé\" VCPU = 2-5 THREAD_PRIORITY = 4 DISABLE", false, true, false, []struct{ from, to uint64 }{{2, 5}}, func() *int { n := 4; return &n }(), ast.ResourceGroupStateDisable},
		{"drop default", "DROP RESOURCE GROUP \"Gé\"", false, false, false, nil, nil, ast.ResourceGroupStateNone},
		{"drop force", "DROP RESOURCE GROUP \"Gé\" FORCE", false, false, true, nil, nil, ast.ResourceGroupStateNone},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := prefix + tc.body
			n := mustParseOne(t, sql)
			if n.Span() != spanFor(sql, tc.body) || sql[n.Span().Start:n.Span().End] != tc.body {
				t.Fatalf("root span = %v", n.Span())
			}
			want := []ast.Node{n}
			switch stmt := n.(type) {
			case *ast.CreateResourceGroupStmt:
				if tc.alter || stmt.Name != "Gé" || stmt.IsSystem != tc.system || stmt.State != tc.state || len(stmt.VCPU) != len(tc.vcpu) || (stmt.VCPU == nil) != (tc.vcpu == nil) || (stmt.ThreadPriority == nil) != (tc.priority == nil) || stmt.ThreadPriority != nil && *stmt.ThreadPriority != *tc.priority {
					t.Fatalf("create fields = %#v", stmt)
				}
				for i, wantRange := range tc.vcpu {
					v := stmt.VCPU[i]
					if v == nil || v.From != wantRange.from || v.To != wantRange.to || v.Span() != loc.InvalidSpan() {
						t.Fatalf("create VCPU %d = %#v", i, v)
					}
					want = append(want, v)
				}
			case *ast.AlterResourceGroupStmt:
				if !tc.alter || stmt.Name != "Gé" || stmt.State != tc.state || len(stmt.VCPU) != len(tc.vcpu) || (stmt.VCPU == nil) != (tc.vcpu == nil) || (stmt.ThreadPriority == nil) != (tc.priority == nil) || stmt.ThreadPriority != nil && *stmt.ThreadPriority != *tc.priority {
					t.Fatalf("alter fields = %#v", stmt)
				}
				for i, wantRange := range tc.vcpu {
					v := stmt.VCPU[i]
					if v == nil || v.From != wantRange.from || v.To != wantRange.to || v.Span() != loc.InvalidSpan() {
						t.Fatalf("alter VCPU %d = %#v", i, v)
					}
					want = append(want, v)
				}
			case *ast.DropResourceGroupStmt:
				if tc.alter || stmt.Name != "Gé" || stmt.Force != tc.force {
					t.Fatalf("drop fields = %#v", stmt)
				}
			default:
				t.Fatalf("resource group root = %T", n)
			}
			checkOrder(t, n, want)
			wantRestore := ""
			switch tc.name {
			case "create user empty":
				wantRestore = `CREATE RESOURCE GROUP "Gé" TYPE = USER`
			case "create system range priority enable":
				wantRestore = `CREATE RESOURCE GROUP "Gé" TYPE = SYSTEM VCPU = 1-3,4 THREAD_PRIORITY = 7 ENABLE`
			case "create duplicate options first values":
				wantRestore = `CREATE RESOURCE GROUP "Gé" TYPE = USER VCPU = 1-3,9 THREAD_PRIORITY = 7 ENABLE`
			case "zero descending range first disable":
				wantRestore = `CREATE RESOURCE GROUP "Gé" TYPE = USER VCPU = 0,5-2 THREAD_PRIORITY = 0 DISABLE`
			case "alter empty":
				wantRestore = `ALTER RESOURCE GROUP "Gé"`
			case "alter range disable":
				wantRestore = `ALTER RESOURCE GROUP "Gé" VCPU = 2-5 THREAD_PRIORITY = 4 DISABLE`
			case "drop default":
				wantRestore = `DROP RESOURCE GROUP "Gé"`
			case "drop force":
				wantRestore = `DROP RESOURCE GROUP "Gé" FORCE`
			}
			if restoreNode(t, n) != wantRestore {
				t.Fatalf("resource Restore = %q, want %q", restoreNode(t, n), wantRestore)
			}
			other := mustParseOne(t, sql)
			if other == n {
				t.Fatal("independent resource group parses share root")
			}
		})
	}
	t.Run("native option fields and duplicate occurrence ownership", func(t *testing.T) {
		n := mustParseOne(t, prefix+`CREATE RESOURCE GROUP "Gé" TYPE = SYSTEM VCPU = 1-3 VCPU = 4 THREAD_PRIORITY = 7 ENABLE`).(*ast.CreateResourceGroupStmt)
		if len(n.VCPU) != 2 || n.VCPU[0] == n.VCPU[1] || n.VCPU[0].From != 1 || n.VCPU[0].To != 3 || n.VCPU[1].From != 4 || n.VCPU[1].To != 4 || n.ThreadPriority == nil || *n.ThreadPriority != 7 || n.State != ast.ResourceGroupStateEnable || !n.IsSystem || n.Name != "Gé" {
			t.Fatalf("resource fields = %#v", n)
		}
		if restoreNode(t, n) != `CREATE RESOURCE GROUP "Gé" TYPE = SYSTEM VCPU = 1-3,4 THREAD_PRIORITY = 7 ENABLE` {
			t.Fatalf("resource Restore = %q", restoreNode(t, n))
		}
		newVCPU := &ast.ResourceGroupVCPU{From: 9, To: 9}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == n.VCPU[0] {
				return newVCPU, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || n.VCPU[0] != newVCPU || n.VCPU[1].From != 4 {
			t.Fatal("VCPU child writeback changed sibling")
		}
		for _, bad := range []ast.Node{nil, (*ast.ResourceGroupVCPU)(nil), &ast.String{}} {
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
				if node == newVCPU {
					return bad, true
				}
				return node, false
			}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); ok || n.VCPU[0] != newVCPU {
				t.Fatal("invalid VCPU Enter replacement accepted")
			}
		}
		if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, false }, leave: func(node ast.Node) (ast.Node, bool) { return node, node != newVCPU }}); ok {
			t.Fatal("VCPU rejection lost")
		}
		alter := mustParseOne(t, "ALTER RESOURCE GROUP g VCPU = 2-5").(*ast.AlterResourceGroupStmt)
		old := alter.VCPU[0]
		if _, ok := alter.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) {
			if node == old {
				return newVCPU, true
			}
			return node, false
		}, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || alter.VCPU[0] != newVCPU || old.From != 2 || old.To != 5 {
			t.Fatal("alter VCPU writeback changed detached range")
		}
		for _, root := range []ast.Node{n, alter} {
			visits := 0
			if _, ok := root.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { visits++; return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }}); !ok || visits != 1 {
				t.Fatal("root skip visited VCPU children")
			}
		}
	})
	t.Run("option roots Visitor replacement and skip", func(t *testing.T) {
		for _, sql := range []string{prefix + "CREATE RESOURCE GROUP g TYPE = USER", "ALTER RESOURCE GROUP g", "DROP RESOURCE GROUP g"} {
			n := mustParseOne(t, sql)
			for _, skip := range []bool{false, true} {
				replacement := reflect.New(reflect.TypeOf(n).Elem()).Interface().(ast.Node)
				visits := 0
				got, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { visits++; return replacement, skip }, leave: func(node ast.Node) (ast.Node, bool) { return node, true }})
				if !ok || got != replacement || visits != 1 || replacement.Span() != loc.InvalidSpan() {
					t.Fatal("resource concrete replacement failed")
				}
			}
			for _, bad := range []ast.Node{nil, reflect.Zero(reflect.TypeOf(n)).Interface().(ast.Node), &ast.String{}} {
				if _, ok := n.Accept(&projectionVisitor{enter: func(ast.Node) (ast.Node, bool) { return bad, true }, leave: func(node ast.Node) (ast.Node, bool) {
					t.Fatal("invalid resource root reached Leave")
					return node, true
				}}); ok {
					t.Fatal("invalid resource root accepted")
				}
			}
			if _, ok := n.Accept(&projectionVisitor{enter: func(node ast.Node) (ast.Node, bool) { return node, true }, leave: func(node ast.Node) (ast.Node, bool) { return node, false }}); ok {
				t.Fatal("resource Leave rejection lost")
			}
		}
	})
	t.Run("exact diagnostics and retained parser reuse", func(t *testing.T) {
		p := pgparser.New()
		const body = "CREATE RESOURCE GROUP g TYPE = SYSTEM VCPU = 1-3 VCPU = 4 THREAD_PRIORITY = 7 ENABLE"
		first, err := p.ParseOneStmt(prefix + body)
		if err != nil {
			t.Fatal(err)
		}
		n := first.(*ast.CreateResourceGroupStmt)
		span, text, vcpu, priority := n.Span(), n.Text(), n.VCPU, n.ThreadPriority
		for _, invalid := range []string{"CREATE RESOURCE GROUP", "CREATE RESOURCE GROUP g TYPE =", "ALTER RESOURCE GROUP", "DROP RESOURCE GROUP", "CREATE RESOURCE GROUP g TYPE = USER VCPU =", "CREATE RESOURCE GROUP g TYPE = USER VCPU = 1-", "ALTER RESOURCE GROUP g THREAD_PRIORITY ="} {
			sql := prefix + invalid + strings.Repeat(" ", 32) + ";"
			got, err := p.ParseOneStmt(sql)
			var parseErr *pgparser.ParseError
			if got != nil || !errors.As(err, &parseErr) {
				t.Fatalf("invalid resource = %T/%v", got, err)
			}
			diagnostics := pgparser.ParseDiagnostics(err)
			wantSpan := loc.Span{Start: loc.ByteOffset(len(sql) - 1), End: loc.ByteOffset(len(sql))}
			const message = "syntax error at line 2 near \";\""
			if parseErr.Message != message || parseErr.Position != len(sql) || parseErr.Span != wantSpan || len(diagnostics) != 1 || diagnostics[0].Code != "42000" || diagnostics[0].Message != message || diagnostics[0].Span != wantSpan || diagnostics[0].Cause != parseErr {
				t.Fatalf("resource diagnostic = %#v/%#v", parseErr, diagnostics)
			}
			fresh, err := p.ParseOneStmt(prefix + body)
			if err != nil {
				t.Fatal(err)
			}
			other := fresh.(*ast.CreateResourceGroupStmt)
			if other == n || len(other.VCPU) != 2 || &other.VCPU[0] == &vcpu[0] || other.VCPU[0] == vcpu[0] || other.VCPU[1] == vcpu[1] || other.ThreadPriority == priority {
				t.Fatal("independent resource group parse shares owned children")
			}
			other.VCPU[0].From, *other.ThreadPriority = 99, 99
			if n.Span() != span || n.Text() != text || &n.VCPU[0] != &vcpu[0] || n.VCPU[0] != vcpu[0] || n.ThreadPriority != priority || *priority != 7 || vcpu[0].From != 1 || vcpu[0].To != 3 || vcpu[1].From != 4 || n.State != ast.ResourceGroupStateEnable {
				t.Fatal("parser reuse changed retained resource group")
			}
		}
	})
}

func TestOperatorNameConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		parts     []string
	}{
		{name: "unqualified", raw: "##", parts: []string{"##"}},
		{name: "qualified", raw: "ns.##", parts: []string{"ns", "##"}},
		{name: "quoted unicode", raw: `"模式"."a""b".ns.##`, parts: []string{"模式", `a"b`, "ns", "##"}},
		{name: "builtin", raw: "ns.+", parts: []string{"ns", "+"}},
		{name: "normalized", raw: "ns.!=", parts: []string{"ns", "<>"}},
		{name: "separators", raw: `"模式" /*é*/ . ns . ##`, parts: []string{"模式", "ns", "##"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := pgparser.New()
			sql := "/*é*/ CREATE OPERATOR " + tc.raw + " (leftarg = integer, rightarg = NONE)"
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			n := node.(*ast.DefineStmt)
			name := n.Defnames
			text := n.Text()
			if n.Kind != ast.OBJECT_OPERATOR || n.Args != nil || len(name.Items) != len(tc.parts) {
				t.Fatalf("operator fields = %#v", n)
			}
			for i, want := range tc.parts {
				part, ok := name.Items[i].(*ast.String)
				if !ok || part.Str != want {
					t.Fatalf("part %d = %#v, want %q", i, name.Items[i], want)
				}
			}
			t.Logf("operator-contract restore %q %q", tc.name, restoreString(t, n))
			first := name.Items[0]
			replacement := &ast.String{Str: "changed"}
			replacement.SetSpan(first.Span())
			_, ok := n.Accept(&projectionVisitor{
				enter: func(node ast.Node) (ast.Node, bool) {
					if node == first {
						return replacement, false
					}
					return node, false
				},
				leave: func(node ast.Node) (ast.Node, bool) { return node, true },
			})
			if !ok || n.Defnames != name || name.Items[0] != replacement {
				t.Fatal("operator Visitor lost writeback or list identity")
			}
			for _, bad := range []string{
				"CREATE OPERATOR ns. (leftarg = integer)",
				"CREATE OPERATOR ns..## (leftarg = integer)",
				"SELECT 1 OPERATOR(ns.) 2", "SELECT OPERATOR(ns.ns.) 2",
			} {
				if got, err := p.ParseOneStmt(bad); err == nil || got != nil {
					t.Fatalf("accepted operator suffix %q", bad)
				} else {
					t.Logf("operator-contract error %q %q", bad, err.Error())
				}
			}
			if _, err := p.ParseOneStmt("SELECT $1"); err != nil {
				t.Fatal(err)
			}
			if n.Defnames != name || name.Items[0] != replacement || n.Text() != text || n.Kind != ast.OBJECT_OPERATOR {
				t.Fatal("parser reuse changed the retained operator")
			}
		})
	}
	t.Run("long qualifiers", func(t *testing.T) {
		const count = 2048
		raw := strings.Repeat("ns.", count) + "##"
		n := mustParseOne(t, "CREATE OPERATOR "+raw+" (leftarg = integer)").(*ast.DefineStmt)
		if len(n.Defnames.Items) != count+1 {
			t.Fatalf("long operator has %d segments", len(n.Defnames.Items))
		}
		for i, part := range n.Defnames.Items {
			want := "ns"
			if i == count {
				want = "##"
			}
			if part.(*ast.String).Str != want {
				t.Fatalf("long segment %d = %#v", i, part)
			}
		}
		restoreString(t, n)
	})
}

func TestOperatorNameSourceSpans(t *testing.T) {
	for _, tc := range []struct {
		name, raw string
		segments  []string
	}{
		{name: "unqualified", raw: "##", segments: []string{"##"}},
		{name: "qualified", raw: "ns.##", segments: []string{"ns", "##"}},
		{name: "unicode and escaped quotes", raw: `"模式"."a""b".ns.##`, segments: []string{`"模式"`, `"a""b"`, "ns", "##"}},
		{name: "normalized token", raw: "ns.!=", segments: []string{"ns", "!="}},
		{name: "comments and spaces", raw: `"模式" /*é*/ . ns . +`, segments: []string{`"模式"`, "ns", "+"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ CREATE OPERATOR " + tc.raw + " (leftarg = integer)"
			n := mustParseOne(t, sql).(*ast.DefineStmt)
			list := n.Defnames
			if raw, err := list.Span().Slice(sql); err != nil || raw != tc.raw {
				t.Errorf("complete operator span = %q/%v, want %q", raw, err, tc.raw)
			}
			if len(list.Items) != len(tc.segments) {
				t.Fatalf("operator segments = %d, want %d", len(list.Items), len(tc.segments))
			}
			previous := list.Span().Start
			for i, item := range list.Items {
				span := item.Span()
				if raw, err := span.Slice(sql); err != nil || raw != tc.segments[i] {
					t.Errorf("operator segment %d span = %q/%v, want %q", i, raw, err, tc.segments[i])
				}
				if span.Start < previous || span.End > list.Span().End {
					t.Errorf("operator segment %d is outside its ordered parent", i)
				}
				previous = span.End
			}
		})
	}
}
