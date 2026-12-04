package parser_test

import (
	"errors"
	"reflect"
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func TestDMLSharedCore(t *testing.T) {
	insert := mustParseOne(t, `INSERT INTO "S"."T" AS x ("a") VALUES (1) RETURNING a;`).(*ast.InsertStmt)
	if insert.Table == nil || insert.Table.TableRefCore() == nil {
		t.Fatalf("insert table = %#v", insert.Table)
	}
	if insert.TargetAlias.Name != "x" || insert.TargetAlias.Quote != lex.QuoteUnquoted {
		t.Fatalf("insert alias = %#v", insert.TargetAlias)
	}
	if len(insert.Columns) != 1 || len(insert.Values) != 1 || len(insert.Values[0]) != 1 {
		t.Fatalf("insert columns/values = %#v %#v", insert.Columns, insert.Values)
	}
	if insert.Returning == nil || len(insert.Returning.Items) != 1 {
		t.Fatalf("insert returning = %#v", insert.Returning)
	}

	update := mustParseOne(t, `UPDATE t SET a = 1 WHERE b = 2 RETURNING a;`).(*ast.UpdateStmt)
	if update.Table == nil || len(update.Assignments) != 1 || update.Where == nil {
		t.Fatalf("update = %#v", update)
	}
	if update.Assignments[0].Target == nil || update.Assignments[0].Expr == nil {
		t.Fatalf("assignment = %#v", update.Assignments[0])
	}

	del := mustParseOne(t, `DELETE FROM t USING u WHERE t.id = u.id RETURNING a;`).(*ast.DeleteStmt)
	if del.Table == nil || del.Using == nil || del.Where == nil {
		t.Fatalf("delete = %#v", del)
	}
}

func TestAssignmentTargets(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"column", `UPDATE t SET a = 1;`, `UPDATE "t" SET "a"=1`},
		{"row", `UPDATE t SET (a, b) = ROW(1, 2);`, `UPDATE "t" SET ("a", "b")=ROW(1,2)`},
		{"subscript", `UPDATE t SET a[1] = 1;`, `UPDATE "t" SET "a"[1]=1`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			stmt := mustParseOne(t, tt.sql).(*ast.UpdateStmt)
			if len(stmt.Assignments) != 1 {
				t.Fatalf("assignments = %d", len(stmt.Assignments))
			}
			target := stmt.Assignments[0].Target
			if target == nil {
				t.Fatal("assignment has no target")
			}
			switch tt.name {
			case "row":
				row, ok := target.(*ast.RowTarget)
				if !ok || len(row.Columns) != 2 {
					t.Fatalf("row target = %#v", target)
				}
			case "subscript":
				if _, ok := target.(*ast.A_Indirection); !ok {
					t.Fatalf("subscript target = %T", target)
				}
			default:
				if _, ok := target.(*ast.ColumnNameExpr); !ok {
					t.Fatalf("column target = %T", target)
				}
			}
			if got := restoreString(t, stmt); got != tt.want {
				t.Fatalf("restore = %q, want %q", got, tt.want)
			}
		})
	}
}

func TestLimitRestore(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"limit", `SELECT 1 LIMIT 10;`, `SELECT 1 LIMIT 10`},
		{"offset", `SELECT 1 OFFSET 5;`, `SELECT 1 OFFSET 5`},
		{"limit offset", `SELECT 1 LIMIT 10 OFFSET 5;`, `SELECT 1 LIMIT 10 OFFSET 5`},
		{"fetch only", `SELECT 1 FETCH FIRST 3 ROWS ONLY;`, `SELECT 1 LIMIT 3`},
		{"fetch with ties", `SELECT 1 FETCH FIRST 3 ROWS WITH TIES;`, `SELECT 1 FETCH FIRST 3 ROWS WITH TIES`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			stmt := mustParseSelect(t, tt.sql)
			if stmt.Limit == nil || stmt.Limit.LimitCore() == nil {
				t.Fatalf("limit = %#v", stmt.Limit)
			}
			if got := restoreString(t, stmt); got != tt.want {
				t.Fatalf("restore = %q, want %q", got, tt.want)
			}
		})
	}
}

func TestQueryLimitPartsAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, suffix, count, offset string
		ties                        bool
	}{
		{"count", "LIMIT $2", "$2", "", false},
		{"comma", "LIMIT $2,$3", "$3", "$2", false},
		{"fetch count", "FETCH FIRST $2 ROWS ONLY", "$2", "", false},
		{"fetch ties", "FETCH NEXT $2 ROWS WITH TIES", "$2", "", true},
		{"implicit count", "FETCH FIRST ROW ONLY", "1", "", false},
		{"implicit ties", "FETCH NEXT ROW WITH TIES", "1", "", true},
		{"offset", "OFFSET $2", "", "$2", false},
		{"all", "LIMIT ALL", "", "", false},
		{"all offset", "LIMIT ALL OFFSET $2", "", "$2", false},
		{"offset before count", "OFFSET $2 LIMIT $3", "$3", "$2", false},
		{"offset after count", "LIMIT $2 OFFSET $3", "$2", "$3", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const head = "SELECT $1 + \"名\" "
			sql := head + tc.suffix
			p := parser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			before := restoreNode(t, stmt)
			if _, err := p.ParseOneStmt(sql + " OFFSET"); err == nil {
				t.Fatal("accepted incomplete offset")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("parameter state after failure: %v", err)
			}
			var limits []*ast.Limit
			names := 0
			_, ok := stmt.Accept(&projectionVisitor{
				enter: func(n ast.Node) (ast.Node, bool) {
					switch n := n.(type) {
					case *ast.Limit:
						limits = append(limits, n)
					case *ast.ColumnNameExpr:
						name := n.Name.Parts[0]
						raw, err := name.Span.Slice(sql)
						if err != nil || raw != "\"名\"" || name.Raw != raw || name.Name != "名" {
							t.Fatalf("column name=%#v raw=%q error=%v", name, raw, err)
						}
						names++
					}
					return n, false
				},
				leave: func(n ast.Node) (ast.Node, bool) { return n, true },
			})
			wantLimits := 1
			if tc.count == "" && tc.offset == "" {
				wantLimits = 0
			}
			if !ok || names != 1 || len(limits) != wantLimits {
				t.Fatalf("visitor ok=%v names=%d limits=%d, want %d", ok, names, len(limits), wantLimits)
			}
			if wantLimits != 0 {
				limit := limits[0]
				if limit.WithTies != tc.ties || limit.Span().Valid() {
					t.Fatalf("limit ties=%v span=%v", limit.WithTies, limit.Span())
				}
				for _, slot := range []struct {
					name string
					expr ast.ExprNode
					want string
				}{{"count", limit.Count, tc.count}, {"offset", limit.Offset, tc.offset}} {
					if slot.want == "" {
						if slot.expr != nil {
							t.Fatalf("unexpected %s: %T", slot.name, slot.expr)
						}
						continue
					}
					if slot.want == "1" {
						literal, ok := slot.expr.(*ast.LiteralExpr)
						if !ok || literal.Value != "1" || literal.Span().Valid() {
							t.Fatalf("synthetic count=%#v", slot.expr)
						}
						continue
					}
					param, ok := slot.expr.(*ast.ParamMarkerExpr)
					if !ok || param.Index != int(slot.want[1]-'1') {
						t.Fatalf("%s=%#v, want %s", slot.name, slot.expr, slot.want)
					}
					if raw, err := param.Span().Slice(sql); err != nil || raw != slot.want {
						t.Fatalf("%s raw=%q, want %q, error=%v", slot.name, raw, slot.want, err)
					}
				}
			}
			if got := restoreNode(t, stmt); got != before {
				t.Fatalf("retained query changed: %q, want %q", got, before)
			}
		})
	}
}

func TestDMLRestore(t *testing.T) {
	tests := []struct {
		name string
		sql  string
		want string
	}{
		{"insert values", `INSERT INTO t (a, b) VALUES (1, 2);`, `INSERT INTO "t" ("a","b") VALUES (1,2)`},
		{"insert default values", `INSERT INTO t DEFAULT VALUES;`, `INSERT INTO "t" DEFAULT VALUES`},
		{"insert select", `INSERT INTO t SELECT 1;`, `INSERT INTO "t" SELECT 1`},
		{"insert alias", `INSERT INTO t AS x VALUES (1);`, `INSERT INTO "t" AS "x" VALUES (1)`},
		{"insert on conflict", `INSERT INTO t VALUES (1) ON CONFLICT DO NOTHING;`, `INSERT INTO "t" VALUES (1) ON CONFLICT DO NOTHING`},
		{"update", `UPDATE t SET a = 1 WHERE b = 2;`, `UPDATE "t" SET "a"=1 WHERE "b"=2`},
		{"update from", `UPDATE t SET a = 1 FROM u WHERE t.id = u.id;`, `UPDATE "t" SET "a"=1 FROM "u" WHERE "t"."id"="u"."id"`},
		{"delete", `DELETE FROM t WHERE a = 1;`, `DELETE FROM "t" WHERE "a"=1`},
		{"delete using", `DELETE FROM t USING u WHERE t.id = u.id;`, `DELETE FROM "t" USING "u" WHERE "t"."id"="u"."id"`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			stmt := mustParseOne(t, tt.sql)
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

func TestDMLInvalidRestore(t *testing.T) {
	tests := []struct {
		name string
		node ast.Node
	}{
		{"nil insert", (*ast.InsertStmt)(nil)},
		{"insert without table", &ast.InsertStmt{}},
		{"nil update", (*ast.UpdateStmt)(nil)},
		{"update without table", &ast.UpdateStmt{}},
		{"update without assignments", &ast.UpdateStmt{Table: &ast.TableSource{}}},
		{"nil delete", (*ast.DeleteStmt)(nil)},
		{"delete without table", &ast.DeleteStmt{}},
		{"nil limit", (*ast.Limit)(nil)},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var out strings.Builder
			ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, &out)
			if err := tt.node.Restore(ctx); err == nil {
				t.Fatal("invalid statement restored without error")
			}
		})
	}
}

func TestSharedTypeIdentity(t *testing.T) {
	if reflect.TypeFor[ast.Assignment]() != reflect.TypeFor[pkast.Assignment]() {
		t.Error("Assignment is not the shared type")
	}
	if reflect.TypeFor[ast.LimitNode]() != reflect.TypeFor[pkast.LimitNode]() {
		t.Error("LimitNode is not the shared type")
	}
	if reflect.TypeFor[ast.OrderItemNode]() != reflect.TypeFor[pkast.OrderItemNode]() {
		t.Error("OrderItemNode is not the shared type")
	}
	if reflect.TypeFor[ast.GroupItemNode]() != reflect.TypeFor[pkast.GroupItemNode]() {
		t.Error("GroupItemNode is not the shared type")
	}
}

func TestDMLConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"conflict_nothing", `INSERT INTO "表" AS x ("列") VALUES ($1),($2) ON CONFLICT DO NOTHING RETURNING "列"`},
		{"conflict_update", `INSERT INTO t VALUES ($1) ON CONFLICT DO UPDATE SET a=$2 WHERE a>0 RETURNING a`},
		{"constraint_nothing", `INSERT INTO t VALUES ($1) ON CONFLICT ON CONSTRAINT uq DO NOTHING`},
		{"constraint_update", `INSERT INTO t VALUES ($1) ON CONFLICT ON CONSTRAINT uq DO UPDATE SET a=$2 WHERE a>0`},
		{"index_nothing", `INSERT INTO t VALUES ($1) ON CONFLICT (a,b) WHERE a>0 DO NOTHING`},
		{"index_update", `INSERT INTO t VALUES ($1) ON CONFLICT (a,b) WHERE a>0 DO UPDATE SET a=$2 WHERE b>0`},
		{"insert_select", `INSERT INTO t SELECT $1`},
		{"insert_override", `INSERT INTO t OVERRIDING SYSTEM VALUE SELECT $1`},
		{"insert_columns", `INSERT INTO t (a) SELECT $1`},
		{"insert_columns_override", `INSERT INTO t (a[1]) OVERRIDING USER VALUE SELECT $1`},
		{"insert_default", `INSERT INTO t DEFAULT VALUES`},
		{"insert_with", `WITH c AS (SELECT $1) INSERT INTO t SELECT * FROM c RETURNING a`},
		{"update_from", `WITH c AS (SELECT $1) UPDATE t AS x SET "列"=$2 FROM c WHERE x.a=$3 RETURNING x.a`},
		{"update_current", `UPDATE t SET a=$1 WHERE CURRENT OF cur RETURNING a`},
		{"update_row", `UPDATE t SET (a,b)=ROW($1,$2)`},
		{"update_indirection", `UPDATE t SET "列"[1]=$1`},
		{"delete_using", `WITH c AS (SELECT $1) DELETE FROM t AS x USING c WHERE x.a=$2 RETURNING x.a`},
		{"delete_current", `DELETE FROM t WHERE CURRENT OF cur RETURNING a`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := parser.New()
			n, err := p.ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			if raw, err := n.Span().Slice(tc.sql); err != nil || raw != tc.sql {
				t.Fatalf("statement raw=%q error=%v", raw, err)
			}
			switch stmt := n.(type) {
			case *ast.InsertStmt:
				if stmt.Table == nil {
					t.Fatal("INSERT target lost")
				}
				switch {
				case strings.Contains(tc.name, "conflict") || strings.Contains(tc.name, "constraint") || strings.Contains(tc.name, "index"):
					c := stmt.OnConflict
					if c == nil || stmt.Query != nil || len(stmt.Values) == 0 || c.DoNothing != strings.Contains(tc.name, "nothing") {
						t.Fatalf("VALUES folding or conflict=%#v", stmt)
					}
					if strings.Contains(tc.name, "constraint") && c.Constraint != "uq" {
						t.Fatal("constraint target lost")
					}
					if strings.Contains(tc.name, "index") && (len(c.IndexCols) != 2 || c.TargetWhere == nil) {
						t.Fatal("index target/predicate lost")
					}
					if strings.Contains(tc.name, "update") && (len(c.UpdateList) != 1 || c.UpdateWhere == nil) {
						t.Fatal("conflict assignments/predicate lost")
					}
					if tc.name == "conflict_nothing" && (stmt.TargetAlias.Name != "x" || len(stmt.Values) != 2 || len(stmt.Columns) != 1 || stmt.Returning == nil) {
						t.Fatal("INSERT alias/rows/columns/returning lost")
					}
				case tc.name == "insert_default":
					if stmt.Query != nil || stmt.Values != nil || stmt.Columns != nil {
						t.Fatal("DEFAULT VALUES source slots changed")
					}
				case stmt.Query == nil || stmt.Values != nil:
					t.Fatal("SELECT source changed")
				}
				if tc.name == "insert_columns_override" {
					if len(stmt.Columns) != 1 {
						t.Fatal("indirection column lost")
					}
					if _, ok := stmt.Columns[0].(*ast.A_Indirection); !ok {
						t.Fatalf("column=%T", stmt.Columns[0])
					}
				}
				if tc.name == "insert_with" && (stmt.With == nil || stmt.Returning == nil) {
					t.Fatal("INSERT WITH/RETURNING lost")
				}
			case *ast.UpdateStmt:
				if stmt.Table == nil || len(stmt.Assignments) != 1 {
					t.Fatal("UPDATE target/assignment lost")
				}
				if tc.name == "update_from" && (stmt.With == nil || stmt.From == nil || stmt.Where == nil || stmt.Returning == nil) {
					t.Fatal("UPDATE clauses lost")
				}
				if tc.name == "update_current" {
					if cur, ok := stmt.Where.(*ast.CurrentOfExpr); !ok || cur.CursorName != "cur" {
						t.Fatalf("CURRENT OF=%#v", stmt.Where)
					}
				}
				if tc.name == "update_row" {
					if row, ok := stmt.Assignments[0].Target.(*ast.RowTarget); !ok || len(row.Columns) != 2 || row.Span().Valid() {
						t.Fatalf("row target=%#v", stmt.Assignments[0].Target)
					}
				}
				if tc.name == "update_indirection" {
					if target, ok := stmt.Assignments[0].Target.(*ast.A_Indirection); !ok || target.Span().Valid() {
						t.Fatalf("indirection target=%#v", stmt.Assignments[0].Target)
					}
				}
			case *ast.DeleteStmt:
				if stmt.Table == nil || stmt.Where == nil || stmt.Returning == nil {
					t.Fatal("DELETE clauses lost")
				}
				if tc.name == "delete_using" && (stmt.Using == nil || stmt.With == nil) {
					t.Fatal("DELETE USING/WITH lost")
				}
				if tc.name == "delete_current" {
					if cur, ok := stmt.Where.(*ast.CurrentOfExpr); !ok || cur.CursorName != "cur" {
						t.Fatalf("CURRENT OF=%#v", stmt.Where)
					}
				}
			default:
				t.Fatalf("statement=%T", n)
			}
			var before strings.Builder
			restoreErr := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
			unsupported := strings.HasSuffix(tc.name, "_current")
			if (restoreErr != nil) != unsupported || unsupported && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
				t.Fatalf("restore error=%v unsupported=%v", restoreErr, unsupported)
			}
			if _, err := p.ParseOneStmt("INSERT INTO"); err == nil {
				t.Fatal("accepted missing INSERT target")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("reuse parameter reset: %v", err)
			}
			var after strings.Builder
			afterErr := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
			if (afterErr != nil) != unsupported || unsupported && !errors.Is(afterErr, ast.ErrUnsupportedRestore) || after.String() != before.String() {
				t.Fatal("reuse changed retained DML")
			}
		})
	}
}

func TestMergeConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, when, action string
		matched            bool
		kind               ast.MergeWhenType
		columns, values    int
	}{
		{"matched_update", "WHEN MATCHED", "UPDATE SET a=$2", true, ast.MergeWhenMatchedUpdate, 0, 0},
		{"matched_delete", "WHEN MATCHED", "DELETE", true, ast.MergeWhenMatchedDelete, 0, 0},
		{"unmatched_delete", "WHEN NOT MATCHED", "DELETE", false, ast.MergeWhenMatchedDelete, 0, 0},
		{"unmatched_update", "WHEN NOT MATCHED", "UPDATE SET a=$2", false, ast.MergeWhenMatchedUpdate, 0, 0},
		{"matched_insert", "WHEN MATCHED", "INSERT VALUES ($2)", true, ast.MergeWhenNotMatchedInsert, 0, 1},
		{"unmatched_insert", "WHEN NOT MATCHED", "INSERT VALUES ($2)", false, ast.MergeWhenNotMatchedInsert, 0, 1},
		{"matched_nothing", "WHEN MATCHED", "DO NOTHING", true, 0, 0, 0},
		{"unmatched_nothing", "WHEN NOT MATCHED", "DO NOTHING", false, 0, 0, 0},
		{"insert_override", "WHEN NOT MATCHED", "INSERT OVERRIDING SYSTEM VALUE VALUES ($2)", false, ast.MergeWhenNotMatchedInsert, 0, 1},
		{"insert_columns", "WHEN NOT MATCHED", "INSERT (a) VALUES ($2)", false, ast.MergeWhenNotMatchedInsert, 1, 1},
		{"insert_columns_override", "WHEN NOT MATCHED", "INSERT (a) OVERRIDING USER VALUE VALUES ($2)", false, ast.MergeWhenNotMatchedInsert, 1, 1},
		{"insert_default", "WHEN NOT MATCHED", "INSERT DEFAULT VALUES", false, ast.MergeWhenNotMatchedInsert, 0, 0},
	} {
		t.Run(tc.name, func(t *testing.T) {
			const head = `WITH c AS (SELECT 1) MERGE INTO "表" AS t USING s AS u ON t.a=u.a `
			when := tc.when + " AND $1 THEN " + tc.action
			sql := head + when + " RETURNING t.a"
			p := parser.New()
			n, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			stmt := n.(*ast.MergeStmt)
			if stmt.With == nil || stmt.Returning == nil || stmt.On == nil || len(stmt.Whens) != 1 || stmt.Table == nil || stmt.Source == nil {
				t.Fatalf("MERGE construction=%#v", stmt)
			}
			for _, slot := range []struct {
				node ast.Node
				raw  string
			}{{stmt, sql}, {stmt.Table, `"表" AS t`}, {stmt.Source, "s AS u"}} {
				if raw, err := slot.node.Span().Slice(sql); err != nil || raw != slot.raw {
					t.Fatalf("%T raw=%q want=%q error=%v", slot.node, raw, slot.raw, err)
				}
			}
			clause := stmt.Whens[0]
			if clause.Matched != tc.matched || clause.Tp != tc.kind || clause.Condition == nil || len(clause.Columns) != tc.columns || len(clause.Values) != tc.values {
				t.Fatalf("WHEN=%#v", clause)
			}
			if (len(clause.UpdateList) == 1) != (tc.kind == ast.MergeWhenMatchedUpdate) {
				t.Fatal("WHEN assignments changed")
			}
			wantSpan := tc.action
			if tc.kind == 0 {
				wantSpan = when
			}
			if raw, err := clause.Span().Slice(sql); err != nil || raw != wantSpan {
				t.Fatalf("WHEN raw=%q want=%q error=%v", raw, wantSpan, err)
			}
			before := restoreNode(t, stmt)
			if _, err := p.ParseOneStmt("MERGE INTO"); err == nil {
				t.Fatal("accepted missing MERGE target")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 || restoreNode(t, stmt) != before {
				t.Fatalf("MERGE reuse changed state: %v", err)
			}
		})
	}
}
