package parser_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"

	"github.com/mia0x75/pgparser/ast"
	_ "github.com/mia0x75/pgparser/driver"
	"github.com/mia0x75/pgparser/format"
	parser "github.com/mia0x75/pgparser/parser"
	json "github.com/mia0x75/pgparser/types/json"
)

func TestJSONTablePathSourceContract(t *testing.T) {
	type pathSource struct{ wrapper, expr, name, value, raw string }
	for _, tc := range []struct {
		name, from string
		paths      []pathSource
	}{
		{name: "named regular", from: `JSON_TABLE('{}', '$' AS root COLUMNS(x int PATH '$.x' NULL ON EMPTY))`, paths: []pathSource{
			{`'$' AS root`, `'$' `, "root", "$", `'$' `}, {`PATH '$.x' `, `'$.x' `, "", "$.x", ""},
		}},
		{name: "absent paths", from: `JSON_TABLE('{}', '$' COLUMNS(o FOR ORDINALITY, x int, f text FORMAT JSON))`, paths: []pathSource{
			{`'$' `, `'$' `, "", "$", `'$' `},
		}},
		{name: "exists", from: `JSON_TABLE('{}', '$' COLUMNS(x int EXISTS PATH '$.x' FALSE ON ERROR))`, paths: []pathSource{
			{`'$' `, `'$' `, "", "$", `'$' `}, {`PATH '$.x' `, `'$.x' `, "", "$.x", ""},
		}},
		{name: "nested names", from: `JSON_TABLE('{}', '$' AS root COLUMNS(NESTED PATH '$.a' AS a COLUMNS(NESTED '$.b' COLUMNS(x int PATH '$'))))`, paths: []pathSource{
			{`'$' AS root`, `'$' `, "root", "$", `'$' `}, {`'$.a' AS a`, `'$.a' `, "a", "$.a", ""},
			{`'$.b' `, `'$.b' `, "", "$.b", ""}, {`PATH '$'`, `'$'`, "", "$", ""},
		}},
		{name: "utf8 comments", from: "JSON_TABLE('{}', '$' /*中*/ AS \"根\" COLUMNS(NESTED PATH '$.列' /*é*/ AS \"叶\" COLUMNS(x text PATH '$.值' )))", paths: []pathSource{
			{`'$' /*中*/ AS "根"`, `'$' `, "根", "$", `'$' `}, {`'$.列' /*é*/ AS "叶"`, `'$.列' `, "叶", "$.列", ""},
			{`PATH '$.值' `, `'$.值' `, "", "$.值", ""},
		}},
		{name: "dollar quoted", from: `JSON_TABLE('{}', $p$root$p$ COLUMNS(NESTED $n$items$n$ COLUMNS(x text PATH $v$item$v$)))`, paths: []pathSource{
			{`$p$root$p$`, `$p$root$p$`, "", "root", `$p$root$p$`}, {`$n$items$n$`, `$n$items$n$`, "", "items", ""},
			{`PATH $v$item$v$`, `$v$item$v$`, "", "item", ""},
		}},
		{name: "repeated", from: `JSON_TABLE('{}', '$' COLUMNS(x text PATH '$', y text PATH '$'))`, paths: []pathSource{
			{`'$' `, `'$' `, "", "$", `'$' `}, {`PATH '$'`, `'$'`, "", "$", ""}, {`PATH '$'`, `'$'`, "", "$", ""},
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "/*é*/ SELECT $1 FROM " + tc.from + " AS j"
			p := parser.New()
			stmt, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			paths := []*ast.JSONTablePathSpec{}
			if _, ok := stmt.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if path, ok := node.(*ast.JSONTablePathSpec); ok {
					paths = append(paths, path)
				}
				return node
			}}); !ok || len(paths) != len(tc.paths) {
				t.Fatalf("path traversal ok=%v paths=%d want=%d", ok, len(paths), len(tc.paths))
			}
			searchFrom := 0
			for i, path := range paths {
				want := tc.paths[i]
				start := strings.Index(sql[searchFrom:], want.wrapper)
				if start < 0 {
					t.Fatalf("fixture lacks path[%d] %q", i, want.wrapper)
				}
				start += searchFrom
				span := path.Span()
				if raw, err := span.Slice(sql); err != nil || raw != want.wrapper || int(span.Start) != start {
					t.Errorf("path wrapper[%d] span=%v raw=%q want=[%d,%d) %q error=%v", i, span, raw, start, start+len(want.wrapper), want.wrapper, err)
				}
				childStart := start + strings.Index(want.wrapper, want.expr)
				childSpan := path.Expr.Span()
				if raw, err := childSpan.Slice(sql); err != nil || raw != want.expr || int(childSpan.Start) != childStart {
					t.Errorf("path expression[%d] span=%v raw=%q want=[%d,%d) %q error=%v", i, childSpan, raw, childStart, childStart+len(want.expr), want.expr, err)
				}
				searchFrom = start + 1
				if path.Name != want.name || path.Expr == nil {
					t.Fatalf("path[%d]=%#v", i, path)
				}
				if literal, ok := path.Expr.(*ast.LiteralExpr); ok {
					if literal.Kind != pkast.LiteralString || literal.Value != want.value || literal.Raw != want.raw {
						t.Fatalf("path[%d] literal=%#v", i, literal)
					}
				} else if parameter, ok := path.Expr.(*ast.ParamMarkerExpr); !ok || parameter.Index != 0 {
					t.Fatalf("path[%d] expression=%#v", i, path.Expr)
				}
				child := path.Expr
				replacement := *path
				got, ok := path.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
					if node == path {
						return &replacement
					}
					return node
				}})
				if !ok || got != &replacement || replacement.Expr != child || path.Expr != child {
					t.Fatal("path Visitor replacement changed child ownership")
				}
			}
			var before strings.Builder
			restoreErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
			if restoreErr != nil && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
				t.Fatal(restoreErr)
			}
			t.Logf("path-contract restore %q error=%v", before.String(), restoreErr)
			if _, err := p.ParseOneStmt("SELECT * FROM " + tc.from[:len(tc.from)-1]); err == nil {
				t.Fatal("accepted malformed JSON_TABLE suffix")
			} else {
				t.Logf("path-contract parse error=%q", err.Error())
			}
			reused, err := p.ParseOneStmt("SELECT $1")
			if err != nil || reused.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("parser reuse=%#v error=%v", reused, err)
			}
			var after strings.Builder
			afterErr := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
			if fmt.Sprint(afterErr) != fmt.Sprint(restoreErr) || after.String() != before.String() {
				t.Fatal("parser reuse changed retained JSON_TABLE")
			}
		})
	}
}

func TestJSONTablePathNameLocations(t *testing.T) {
	t.Run("typed literal", func(t *testing.T) {
		const sql = `SELECT * FROM JSON_TABLE(jsonb'"é"', '$.a' AS root COLUMNS (i int))`
		stmt := mustParseOne(t, sql)
		got := restoreNode(t, stmt)
		if strings.Index(got, `AS "root"`) != strings.Index(sql, "AS root") {
			t.Errorf("typed JSON path moved in %q", got)
		}
		if err := restoreTestdataStatement(stmt); err != nil {
			t.Fatal(err)
		}
	})
	for _, prefix := range []string{"", "CREATE VIEW example AS "} {
		sql := prefix + `SELECT t.* FROM documents d, JSON_TABLE(d.js, '$.é' AS root COLUMNS (i int DEFAULT 1 ON EMPTY, NESTED PATH '$.items' AS child COLUMNS (v int))) t`
		stmt := mustParseOne(t, sql)
		got := restoreNode(t, stmt)
		for _, anchor := range []struct{ source, restored string }{{"AS root", `AS "root"`}, {"child", `"child"`}} {
			if strings.Index(got, anchor.restored) != strings.Index(sql, anchor.source) {
				t.Errorf("path name location changed for %q in %q", anchor.source, got)
			}
		}
		if !strings.HasSuffix(got, `"child" COLUMNS ("v" INTEGER))) AS "t"`) {
			t.Errorf("formatting after final path changed in %q", got)
		}
		if err := restoreTestdataStatement(stmt); err != nil {
			t.Fatal(err)
		}
		script, err := parser.New().Parse("SELECT 'é'; " + sql)
		if err != nil || len(script) != 2 {
			t.Fatalf("parse script: %d statements, error %v", len(script), err)
		}
		if second := restoreNode(t, script[1]); second != got {
			t.Errorf("preceding statement changed JSON_TABLE formatting: %q", second)
		}
	}
}

func TestJSONXMLTableConstructionAndReuse(t *testing.T) {
	for _, tc := range []struct {
		name, from, kind string
		xml, unsupported bool
	}{
		{"xml typed", `XMLTABLE('/r' PASSING '<r/>' COLUMNS "列" int)`, "", true, false},
		{"xml ordinal", `XMLTABLE('/r' PASSING '<r/>' COLUMNS "列" FOR ORDINALITY)`, "", true, false},
		{"xml options", `XMLTABLE('/r' PASSING '<r/>' COLUMNS "列" int PATH '@a' DEFAULT 2 NOT NULL)`, "", true, false},
		{"xml null", `XMLTABLE('/r' PASSING '<r/>' COLUMNS "列" int NULL)`, "", true, false},
		{"xml unknown", `XMLTABLE('/r' PASSING '<r/>' COLUMNS "列" int mystery 2)`, "", true, false},
		{"xml namespaces", `XMLTABLE(XMLNAMESPACES('urn:test' AS p, DEFAULT 'urn:default'), '/r' PASSING '<r/>' COLUMNS "列" int)`, "", true, false},
		{"json ordinal", `JSON_TABLE('{}', '$' COLUMNS("列" FOR ORDINALITY))`, "ordinality", false, false},
		{"json regular", `JSON_TABLE('{}', '$' AS root COLUMNS("列" text PATH '$.a' WITH CONDITIONAL WRAPPER OMIT QUOTES NULL ON EMPTY ERROR ON ERROR) EMPTY ARRAY ON ERROR)`, "regular", false, false},
		{"json formatted", `JSON_TABLE('{}', '$' COLUMNS("列" text FORMAT JSON))`, "formatted", false, false},
		{"json exists", `JSON_TABLE('{}', '$' COLUMNS("列" int EXISTS PATH '$.a' FALSE ON ERROR))`, "exists", false, false},
		{"json nested", `JSON_TABLE('{}', '$' COLUMNS(NESTED PATH '$.items[*]' AS items COLUMNS("列" int PATH '$.a')))`, "nested", false, false},
		{"json passing", `JSON_TABLE('{}', '$' PASSING 1 AS x COLUMNS("列" int))`, "regular", false, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT $1 FROM " + tc.from + " AS j"
			p := parser.New()
			node, err := p.ParseOneStmt(sql)
			if err != nil {
				t.Fatal(err)
			}
			var before strings.Builder
			restoreErr := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &before))
			if (restoreErr != nil) != tc.unsupported || tc.unsupported && !errors.Is(restoreErr, ast.ErrUnsupportedRestore) {
				t.Fatalf("restore error=%v, unsupported=%v", restoreErr, tc.unsupported)
			}
			if _, err := p.ParseOneStmt("SELECT $1 FROM"); err == nil {
				t.Fatal("accepted missing table source")
			}
			recovered, err := p.ParseOneStmt("SELECT $1")
			if err != nil || recovered.(*ast.SelectStmt).Fields.Items[0].Expr.(*ast.ParamMarkerExpr).Index != 0 {
				t.Fatalf("parser did not recover with reset parameters: %v", err)
			}
			source := fromClause(t, node.(*ast.SelectStmt).From).Table.(*ast.TableSource)
			if raw, err := source.Source.Span().Slice(sql); err != nil || raw != tc.from {
				t.Fatalf("table raw=%q, want %q, error=%v", raw, tc.from, err)
			}
			if tc.xml {
				table := source.Source.(*ast.XMLTableExpr)
				if table.RowExpr == nil || table.DocExpr == nil || len(table.Columns) != 1 || table.Columns[0].Name != "列" {
					t.Fatalf("XML table=%#v", table)
				}
				column := table.Columns[0]
				if column.ForOrdinality != (tc.name == "xml ordinal") || column.IsNotNull != (tc.name == "xml options") {
					t.Fatalf("XML column=%#v", column)
				}
				if tc.name == "xml options" && (column.PathExpr == nil || column.DefaultExpr == nil) {
					t.Fatalf("XML options=%#v", column)
				}
				if tc.name == "xml unknown" && (column.PathExpr != nil || column.DefaultExpr != nil) {
					t.Fatalf("unknown XML option changed fields: %#v", column)
				}
				if tc.name == "xml namespaces" {
					if len(table.Namespaces) != 2 || table.Namespaces[0].Name != "p" || table.Namespaces[1].Name != "" || table.Namespaces[0].Expr == nil || table.Namespaces[1].Expr == nil {
						t.Fatalf("namespaces=%#v", table.Namespaces)
					}
					if raw, err := table.Namespaces[1].Span().Slice(sql); err != nil || raw != "DEFAULT 'urn:default'" {
						t.Fatalf("namespace raw=%q error=%v", raw, err)
					}
				}
				wantColumn := strings.Split(strings.Split(tc.from, " COLUMNS ")[1], ")")[0]
				if raw, err := column.Span().Slice(sql); err != nil || raw != wantColumn {
					t.Fatalf("XML column raw=%q, want %q, error=%v", raw, wantColumn, err)
				}
			} else {
				table := source.Source.(*ast.JSONTableExpr)
				if table.ContextItem == nil || table.PathSpec == nil || !table.PathSpec.Span().Valid() || len(table.Columns) != 1 {
					t.Fatalf("JSON table=%#v", table)
				}
				column := table.Columns[0]
				if column.ColType != tc.kind || !column.Span().Valid() {
					t.Fatalf("JSON column=%#v", column)
				}
				if tc.kind == "nested" {
					if column.PathSpec == nil || column.PathSpec.Name != "items" || !column.PathSpec.Span().Valid() || len(column.Columns) != 1 || column.Columns[0].Name != "列" {
						t.Fatalf("nested JSON column=%#v", column)
					}
				} else if column.Name != "列" {
					t.Fatalf("JSON column name=%q", column.Name)
				}
				if tc.name == "json regular" && (table.PathSpec.Name != "root" || table.OnError == nil || column.Wrapper != "conditional" || column.Quotes != "omit" || column.OnEmpty == nil || column.OnError == nil) {
					t.Fatalf("JSON options=%#v %#v", table, column)
				}
				if tc.name == "json regular" || tc.name == "json exists" {
					if column.PathSpec == nil {
						t.Fatal("missing explicit PATH")
					}
					if raw, err := column.PathSpec.Span().Slice(sql); err != nil || raw != "PATH '$.a' " {
						t.Fatalf("PATH raw=%q error=%v", raw, err)
					}
				}
				if tc.name == "json formatted" && column.Format == nil || tc.name == "json passing" && len(table.Passing) != 1 {
					t.Fatalf("JSON format/passing=%#v %#v", table, column)
				}
			}
			var after strings.Builder
			afterErr := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &after))
			if (afterErr != nil) != tc.unsupported || tc.unsupported && !errors.Is(afterErr, ast.ErrUnsupportedRestore) || before.String() != after.String() {
				t.Fatalf("retained table changed: %q -> %q, error=%v", before.String(), after.String(), afterErr)
			}
		})
	}
}

func TestAuditRestoreRegression(t *testing.T) {
	cases := []struct{ name, sql, want string }{
		{"limit_all_offset", "SELECT 1 LIMIT ALL OFFSET 2", "SELECT 1 OFFSET 2"},
		{"braced_limit_offset", "(SELECT a FROM t LIMIT 3) OFFSET 2", `SELECT "a" FROM "t" LIMIT 3 OFFSET 2`},
		{"braced_offset_limit", "(SELECT a FROM t OFFSET 2) LIMIT 3", `SELECT "a" FROM "t" LIMIT 3 OFFSET 2`},
		{"braced_offset_all", "(SELECT a FROM t OFFSET 2) LIMIT ALL", `SELECT "a" FROM "t" OFFSET 2`},
		{"braced_ties_offset", "(SELECT a FROM t ORDER BY a FETCH FIRST 3 ROWS WITH TIES) OFFSET 2", `SELECT "a" FROM "t" ORDER BY "a" FETCH FIRST 3 ROWS WITH TIES OFFSET 2`},
		{"adjacent_comment", "SELECT 1+-- extension\n2", "SELECT 1+2"},
		{"parameters", "SELECT $2, $1, $2147483647", "SELECT $2,$1,$2147483647"},
		{"numeric", "SELECT 9007199254740993, 0.10000000000000000001, 1e1000", "SELECT 9007199254740993,0.10000000000000000001,1e1000"},
		{"cast", "SELECT CAST('12' AS numeric(12, -2)), 1::integer", `SELECT CAST('12' AS NUMERIC(12, -2)),CAST(1 AS INTEGER)`},
		{"cast_array", "SELECT CAST('{}' AS text[])", `SELECT CAST('{}' AS "text"[])`},
		{"qualified_cast", "SELECT '12'::app.money", `SELECT CAST('12' AS "app"."money")`},
		{"typed_name", "SELECT app.money '12'", `SELECT CAST('12' AS "app"."money")`},
		{"quoted_typed_name", `SELECT "app.schema"."Currency" '1.00'`, `SELECT CAST('1.00' AS "app.schema"."Currency")`},
		{"typed_modifiers", "SELECT app.vector(2, 3, 4) '1,2,3'", `SELECT CAST('1,2,3' AS "app"."vector"(2, 3, 4))`},
		{"typed_interval", "SELECT INTERVAL '1' DAY TO SECOND(3)", "SELECT CAST('1' AS INTERVAL DAY TO SECOND(3))"},
		{"typed_interval_precision", "SELECT INTERVAL(3) '1'", "SELECT CAST('1' AS INTERVAL(3))"},
		{"into", "SELECT * INTO TEMP saved FROM source", `SELECT * INTO TEMPORARY "saved" FROM "source"`},
		{"privilege", "GRANT MAINTAIN ON TABLE t TO reader", `GRANT MAINTAIN ON TABLE "t" TO "reader"`},
		{"role", "CREATE ROLE reader NOLOGIN NOSUPERUSER CONNECTION LIMIT 4", `CREATE ROLE "reader" NOLOGIN NOSUPERUSER CONNECTION LIMIT 4`},
		{"alter_role", "ALTER ROLE reader LOGIN BYPASSRLS", `ALTER ROLE "reader" LOGIN BYPASSRLS`},
		{"role_options", "CREATE ROLE reader PASSWORD 'MOCK_TOKEN' VALID UNTIL 'infinity' IN ROLE parent ADMIN manager", `CREATE ROLE "reader" PASSWORD 'MOCK_TOKEN' VALID UNTIL 'infinity' IN ROLE "parent" ADMIN "manager"`},
		{"alter_current", "ALTER ROLE CURRENT_USER LOGIN", "ALTER ROLE CURRENT_USER LOGIN"},
		{"alter_current_no_options", "ALTER ROLE CURRENT_USER", "ALTER ROLE CURRENT_USER"},
		{"role_member_current", "CREATE ROLE reader IN ROLE CURRENT_USER", `CREATE ROLE "reader" IN ROLE CURRENT_USER`},
		{"grant_options", "GRANT SELECT, UPDATE ON TABLE t TO PUBLIC WITH GRANT OPTION GRANTED BY CURRENT_USER", `GRANT SELECT, UPDATE ON TABLE "t" TO PUBLIC WITH GRANT OPTION GRANTED BY CURRENT_USER`},
		{"grant_all", "GRANT ALL PRIVILEGES ON TABLE t TO CURRENT_ROLE", `GRANT ALL ON TABLE "t" TO CURRENT_ROLE`},
		{"grant_all_columns", "GRANT ALL(a) ON TABLE t TO reader", `GRANT ALL ("a") ON TABLE "t" TO "reader"`},
		{"revoke_all", "REVOKE ALL ON TABLE t FROM PUBLIC CASCADE", `REVOKE ALL ON TABLE "t" FROM PUBLIC CASCADE`},
		{"revoke_all_columns", "REVOKE ALL PRIVILEGES(a) ON TABLE t FROM reader", `REVOKE ALL ("a") ON TABLE "t" FROM "reader" RESTRICT`},
		{"revoke_options", "REVOKE GRANT OPTION FOR SELECT ON TABLE t FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE", `REVOKE GRANT OPTION FOR SELECT ON TABLE "t" FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE`},
		{"grant_roles", `GRANT "Readers", writers TO member, CURRENT_USER WITH ADMIN OPTION, INHERIT TRUE, SET FALSE GRANTED BY SESSION_USER`, `GRANT "Readers", "writers" TO "member", CURRENT_USER WITH ADMIN TRUE, INHERIT TRUE, SET FALSE GRANTED BY SESSION_USER`},
		{"revoke_roles", "REVOKE ADMIN OPTION FOR readers FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE", `REVOKE ADMIN OPTION FOR "readers" FROM CURRENT_USER GRANTED BY SESSION_USER CASCADE`},
		{"revoke_inherit", "REVOKE INHERIT OPTION FOR readers FROM member", `REVOKE INHERIT OPTION FOR "readers" FROM "member" RESTRICT`},
		{"revoke_set", "REVOKE SET OPTION FOR readers FROM member", `REVOKE SET OPTION FOR "readers" FROM "member" RESTRICT`},
		{"public_case", `GRANT SELECT ON TABLE t TO "PUBLIC"`, `GRANT SELECT ON TABLE "t" TO "PUBLIC"`},
		{"large_object", "GRANT SELECT ON LARGE OBJECT 42, 43 TO reader", `GRANT SELECT ON LARGE OBJECT 42, 43 TO "reader"`},
		{"aggregate", "SELECT count(DISTINCT a ORDER BY b) FILTER (WHERE b > 0) FROM t", `SELECT COUNT(DISTINCT "a" ORDER BY "b") FILTER (WHERE "b">0) FROM "t"`},
		{"custom_star", "SELECT f(*)", "SELECT F(*)"},
		{"custom_star_filter", "SELECT f(*) FILTER (WHERE $1 > 0)", "SELECT F(*) FILTER (WHERE $1>0)"},
		{"custom_star_window", "SELECT f(*) OVER ()", "SELECT F(*) OVER ()"},
		{"window", "SELECT count(*) FILTER (WHERE a > 0) OVER () FROM t", `SELECT COUNT(*) FILTER (WHERE "a">0) OVER () FROM "t"`},
		{"values", "SELECT CURRENT_TIME(3), LOCALTIME(2), CURRENT_ROLE, USER", "SELECT CURRENT_TIME(3),LOCALTIME(2),CURRENT_ROLE,USER"},
		{"typmod", "SELECT CURRENT_TIME(2147483647)", "SELECT CURRENT_TIME(2147483647)"},
		{"values_table", "VALUES (1) UNION ALL TABLE t", `VALUES (1) UNION ALL TABLE "t"`},
		{"nested", "SELECT 1 UNION (SELECT 2 EXCEPT SELECT 3)", "SELECT 1 UNION (SELECT 2 EXCEPT SELECT 3)"},
		{"precedence", "SELECT 1 UNION SELECT 2 INTERSECT SELECT 3", "SELECT 1 UNION SELECT 2 INTERSECT SELECT 3"},
		{"braced_left", "(SELECT 1 UNION SELECT 2 LIMIT 1) EXCEPT SELECT 3", "(SELECT 1 UNION SELECT 2 LIMIT 1) EXCEPT SELECT 3"},
		{"braced_limit_offset", "(SELECT 1 UNION SELECT 2 LIMIT 3) OFFSET 2", "(SELECT 1 UNION SELECT 2 LIMIT 3 OFFSET 2)"},
		{"braced_offset_limit", "(SELECT 1 UNION SELECT 2 OFFSET 2) LIMIT 3", "(SELECT 1 UNION SELECT 2 LIMIT 3 OFFSET 2)"},
		{"braced_values_limit_offset", "(VALUES (1), (2) LIMIT 3) OFFSET 2", "(VALUES (1), (2) LIMIT 3 OFFSET 2)"},
		{"braced_table_offset_limit", "(TABLE t OFFSET 2) LIMIT 3", `(TABLE "t" LIMIT 3 OFFSET 2)`},
		{"values_options", "WITH c AS (SELECT 1) VALUES (1) ORDER BY 1 LIMIT 2", `WITH "c" AS (SELECT 1) VALUES (1) ORDER BY 1 LIMIT 2`},
		{"table_options", "TABLE t LIMIT 2", "TABLE \"t\" LIMIT 2"},
		{"table_with", "WITH c AS (SELECT 1) TABLE c OFFSET 1", `WITH "c" AS (SELECT 1) TABLE "c" OFFSET 1`},
		{"values_braced", "SELECT 1 UNION (VALUES (2) OFFSET 1)", "SELECT 1 UNION (VALUES (2) OFFSET 1)"},
		{"values_with_braced", "SELECT 1 UNION (WITH c AS (SELECT 2) VALUES (3) OFFSET 1)", `SELECT 1 UNION (WITH "c" AS (SELECT 2) VALUES (3) OFFSET 1)`},
		{"with_select", "WITH c AS (SELECT 1) SELECT 2", `WITH "c" AS (SELECT 1) SELECT 2`},
		{"with_insert", "WITH c AS (SELECT 1) INSERT INTO t VALUES (2)", `WITH "c" AS (SELECT 1) INSERT INTO "t" VALUES (2)`},
		{"with_update", "WITH c AS (SELECT 1) UPDATE t SET a = 2 WHERE a = 1", `WITH "c" AS (SELECT 1) UPDATE "t" SET "a"=2 WHERE "a"=1`},
		{"with_delete", "WITH c AS (SELECT 1) DELETE FROM t WHERE a = 1", `WITH "c" AS (SELECT 1) DELETE FROM "t" WHERE "a"=1`},
		{"distinct", "SELECT DISTINCT a FROM t OFFSET 2", `SELECT DISTINCT "a" FROM "t" OFFSET 2`},
		{"ties", "SELECT a FROM t ORDER BY a OFFSET 2 ROWS FETCH FIRST 3 ROWS WITH TIES", `SELECT "a" FROM "t" ORDER BY "a" FETCH FIRST 3 ROWS WITH TIES OFFSET 2`},
		{"default", "SELECT $1 WHERE TRUE LIMIT 3 OFFSET 2", "SELECT $1 WHERE TRUE LIMIT 3 OFFSET 2"},
		{"quotes", "SELECT 'a\"b` c', \"Case\", \"a\"\"b\" FROM \"Order\"", "SELECT 'a\"b` c',\"Case\",\"a\"\"b\" FROM \"Order\""},
		{"json", `SELECT * FROM JSON_TABLE('{"a":1}', '$' COLUMNS (a int PATH '$.a')) AS j`, `SELECT * FROM JSON_TABLE('{"a":1}', '$' COLUMNS("a" INTEGER PATH '$.a')) AS "j"`},
		{"xml", `SELECT * FROM XMLTABLE('/r' PASSING '<r/>' COLUMNS a int PATH '@a' DEFAULT 2 NOT NULL) AS x`, `SELECT * FROM XMLTABLE('/r' PASSING '<r/>' COLUMNS "a" INTEGER PATH '@a' DEFAULT 2 NOT NULL) AS "x"`},
		{"xml_preserve", `SELECT XMLPARSE(DOCUMENT '<r/>' PRESERVE WHITESPACE)`, `SELECT XMLPARSE(DOCUMENT '<r/>' PRESERVE WHITESPACE)`},
		{"xml_serialize_type", `SELECT XMLSERIALIZE(CONTENT $1 AS character varying(8)), XMLSERIALIZE(DOCUMENT $2 AS char(2) INDENT)`, `SELECT XMLSERIALIZE(CONTENT $1 AS VARCHAR(8)),XMLSERIALIZE(DOCUMENT $2 AS CHAR(2) INDENT)`},
		{"json_behavior", `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS (a int EXISTS PATH '$.a' FALSE ON ERROR)) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS("a" INTEGER EXISTS PATH '$.a' FALSE ON ERROR)) AS "j"`},
		{"json_query", `SELECT JSON_QUERY($1 FORMAT JSON, $2 PASSING $3 AS v RETURNING text FORMAT JSON WITH CONDITIONAL ARRAY WRAPPER OMIT QUOTES EMPTY OBJECT ON EMPTY ERROR ON ERROR)`, `SELECT JSON_QUERY($1 FORMAT JSON, $2 PASSING $3 AS "v" RETURNING "text" FORMAT JSON WITH CONDITIONAL WRAPPER OMIT QUOTES EMPTY OBJECT ON EMPTY ERROR ON ERROR)`},
		{"json_exists", `SELECT JSON_EXISTS($1, $2 PASSING $3 AS x UNKNOWN ON ERROR)`, `SELECT JSON_EXISTS($1, $2 PASSING $3 AS "x" UNKNOWN ON ERROR)`},
		{"json_value", `SELECT JSON_VALUE($1, $2 RETURNING int DEFAULT 1 ON EMPTY DEFAULT 2 ON ERROR)`, `SELECT JSON_VALUE($1, $2 RETURNING INTEGER DEFAULT 1 ON EMPTY DEFAULT 2 ON ERROR)`},
		{"json_arrayagg", `SELECT JSON_ARRAYAGG($1 ORDER BY $2 DESC, $3 NULLS LAST NULL ON NULL RETURNING jsonb) FILTER (WHERE $4) OVER (PARTITION BY $5)`, `SELECT JSON_ARRAYAGG($1 ORDER BY $2 DESC, $3 NULLS LAST NULL ON NULL RETURNING "jsonb") FILTER (WHERE $4) OVER (PARTITION BY $5)`},
		{"column_format", `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS(a text FORMAT JSON ENCODING UTF8 PATH '$.a' KEEP QUOTES)) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS("a" "text" FORMAT JSON ENCODING UTF8 PATH '$.a' KEEP QUOTES)) AS "j"`},
		{"default_empty", `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS(a int DEFAULT $1 ON EMPTY)) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS("a" INTEGER DEFAULT $1 ON EMPTY)) AS "j"`},
		{"default_error", `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS(a int DEFAULT $1 ON ERROR)) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS("a" INTEGER DEFAULT $1 ON ERROR)) AS "j"`},
		{"default_table_error", `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS(a int) DEFAULT $1 ON ERROR) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' COLUMNS("a" INTEGER) DEFAULT $1 ON ERROR) AS "j"`},
		{"rollup_child", `SELECT 1 GROUP BY ROLLUP (JSON_ARRAYAGG(1))`, `SELECT 1 GROUP BY ROLLUP (JSON_ARRAYAGG(1))`},
		{"cube_child", `SELECT 1 GROUP BY CUBE (JSON_ARRAYAGG(1))`, `SELECT 1 GROUP BY CUBE (JSON_ARRAYAGG(1))`},
		{"json_options", `SELECT * FROM JSON_TABLE('{}', '$' AS root COLUMNS (ord FOR ORDINALITY, a text PATH '$.a' WITH CONDITIONAL WRAPPER OMIT QUOTES NULL ON EMPTY ERROR ON ERROR, NESTED PATH '$.items[*]' AS items COLUMNS (b int PATH '$.b')) EMPTY ARRAY ON ERROR) AS j`, `SELECT * FROM JSON_TABLE('{}', '$' AS "root" COLUMNS("ord" FOR ORDINALITY, "a" "text" PATH '$.a' WITH CONDITIONAL WRAPPER OMIT QUOTES NULL ON EMPTY ERROR ON ERROR, NESTED PATH '$.items[*]' AS "items" COLUMNS ("b" INTEGER PATH '$.b')) EMPTY ARRAY ON ERROR) AS "j"`},
		{"xml_options", `SELECT * FROM XMLTABLE(XMLNAMESPACES('urn:test' AS p, DEFAULT 'urn:default'), '/r' PASSING '<r/>' COLUMNS ord FOR ORDINALITY, a text PATH '@a' DEFAULT 'MOCK_TEXT' NOT NULL) AS x`, `SELECT * FROM XMLTABLE(XMLNAMESPACES('urn:test' AS "p", DEFAULT 'urn:default'), '/r' PASSING '<r/>' COLUMNS "ord" FOR ORDINALITY, "a" "text" PATH '@a' DEFAULT 'MOCK_TEXT' NOT NULL) AS "x"`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			n, err := parser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			got := restoreNode(t, n)
			if got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
			again, err := parser.New().ParseOneStmt(got)
			if err != nil {
				t.Fatalf("reparse %q: %v", got, err)
			}
			if next := restoreNode(t, again); next != got {
				t.Fatalf("unstable restore: %q -> %q", got, next)
			}
		})
	}
}

func TestAuditTimePrecisionRegression(t *testing.T) {
	for _, name := range []string{"CURRENT_TIME", "CURRENT_TIMESTAMP", "LOCALTIME", "LOCALTIMESTAMP"} {
		t.Run(name, func(t *testing.T) {
			for _, precision := range []string{"0", "2147483647"} {
				t.Run(precision, func(t *testing.T) {
					sql := fmt.Sprintf("SELECT %s(%s)", name, precision)
					n, err := parser.New().ParseOneStmt(sql)
					if err != nil {
						t.Fatal(err)
					}
					if got := restoreNode(t, n); got != sql {
						t.Fatalf("restore = %q, want %q", got, sql)
					}
				})
			}
			for _, precision := range []string{"-1", "2147483648", "4294967295", "4294967296", "999999999999999999999"} {
				t.Run(precision, func(t *testing.T) {
					sql := fmt.Sprintf("SELECT %s(%s)", name, precision)
					if _, err := parser.New().ParseOneStmt(sql); err == nil {
						t.Fatalf("accepted %q", sql)
					}
				})
			}
		})
	}
}

func TestAuditLexerRegression(t *testing.T) {
	for _, sql := range []string{"SELECT $0", "SELECT $2147483648", "SELECT $999999999999999999999", "SELECT 1; /*", "SELECT 1; '", "SELECT 1; E'", "SELECT 1; $$", `SELECT 1; "`, "SELECT 1; B'", "SELECT 1; U&'"} {
		if _, err := parser.New().Parse(sql); err == nil {
			t.Errorf("accepted %q", sql)
		}
	}
	for _, tc := range []struct{ sql, value string }{
		{"SELECT 'abc   \nxyz'", "abc   \nxyz"},
		{`SELECT E'it\'s // data'`, "it's // data"},
		{"SELECT $$// preserved$$ /* // block */ -- comment\n", "// preserved"},
	} {
		n, err := parser.New().ParseOneStmt(tc.sql)
		if err != nil {
			t.Fatal(err)
		}
		if got := n.(*ast.SelectStmt).Fields.Items[0].Expr.(ast.ValueExpr).GetValue(); got != tc.value {
			t.Errorf("%q = %q, want %q", tc.sql, got, tc.value)
		}
	}
}

func TestAuditTypeRegression(t *testing.T) {
	n, err := parser.New().ParseOneStmt("CREATE TABLE t (id uuid, at timestamptz(3), tags text[][4], d app.money, n numeric(12, -2), i interval DAY TO SECOND(3), g app.vector(2,3,4), b bit(2+1))")
	if err != nil {
		t.Fatal(err)
	}
	stmt := n.(*ast.CreateTableStmt)
	wants := []string{`"uuid"`, `"timestamptz"(3)`, `"text"[][4]`, `"app"."money"`, `"numeric"(12, -2)`, `INTERVAL DAY TO SECOND(3)`, `"app"."vector"(2, 3, 4)`, `"bit"(2+1)`}
	for i, col := range stmt.Columns {
		typeName, ok := col.ColumnDefCore().Type.(*ast.SyntaxTypeName)
		if !ok || typeName.FieldType == nil {
			t.Fatalf("type %d = %#v", i, col.ColumnDefCore().Type)
		}
		if got := typeName.FieldType.String(); got != wants[i] {
			t.Errorf("type %d = %q, want %q", i, got, wants[i])
		}
		clone := typeName.FieldType.Clone()
		if !typeName.FieldType.Equal(clone) {
			t.Fatal("clone differs")
		}
		clone.PGName[0] = "different"
		if typeName.FieldType.Equal(clone) || typeName.FieldType.PGName[0] == "different" {
			t.Fatal("type metadata ignored or aliased")
		}
	}
	if _, err := parser.New().ParseOneStmt(restoreNode(t, n)); err != nil {
		t.Fatal(err)
	}
}

func TestAuditInvalidTypeLiteralModifiers(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"order", "SELECT app.vector(2 ORDER BY 1) '1,2'"},
		{"named_argument", "SELECT app.vector(size => 2) '1,2'"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := parser.New().ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %q", tc.sql)
			}
		})
	}
}

type auditVisitor struct {
	replace bool
	seen    int
	formats []ast.JsonEncoding
}

func (v *auditVisitor) Enter(n ast.Node) (ast.Node, bool) {
	if f, ok := n.(*ast.JsonFormat); ok {
		v.formats = append(v.formats, f.Encoding)
	}
	if role, ok := n.(*ast.RoleSpec); ok && role.Rolename.Name == "reader" {
		v.seen++
		if v.replace {
			copy := *role
			copy.Rolename.Name = "renamed"
			copy.Rolename.Raw = ""
			return &copy, false
		}
	}
	if col, ok := n.(*ast.ColumnName); ok && col.Name == "source" {
		v.seen++
	}
	if ref, ok := n.(*ast.TableName); ok && ref.Name.Parts[0].Name == "saved" {
		v.seen++
		if v.replace {
			copy := *ref
			copy.Name = pkast.QualifiedName{Parts: []pkast.Ident{{Name: "renamed"}}}
			return &copy, false
		}
	}
	if _, ok := n.(*ast.LiteralExpr); ok {
		v.seen++
		if v.replace {
			return &ast.LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralFloat, Value: "2.5"}}, false
		}
	}
	return n, false
}

func (*auditVisitor) Leave(n ast.Node) (ast.Node, bool) { return n, true }

func TestAuditVisitorRegression(t *testing.T) {
	for _, sql := range []string{"SELECT 1.5 INTO saved", "SELECT (1.5)[1]", "SELECT JSON_SCALAR(1.5)", "GRANT SELECT ON TABLE t TO reader", "REVOKE SELECT ON TABLE t FROM reader", "GRANT readers TO reader", "REVOKE readers FROM reader"} {
		n, err := parser.New().ParseOneStmt(sql)
		if err != nil {
			t.Fatal(err)
		}
		v := &auditVisitor{replace: true}
		if _, ok := n.Accept(v); !ok || v.seen == 0 {
			t.Fatalf("visitor missed %q", sql)
		}
		if sql == "SELECT 1.5 INTO saved" && restoreNode(t, n) != `SELECT 2.5 INTO "renamed"` {
			t.Fatal(restoreNode(t, n))
		}
		if strings.HasPrefix(sql, "GRANT") || strings.HasPrefix(sql, "REVOKE") {
			if got := restoreNode(t, n); !strings.Contains(got, `"renamed"`) {
				t.Fatalf("role replacement discarded: %q", got)
			}
		}
	}
}

func TestAuditExpressionFlags(t *testing.T) {
	for _, tc := range []struct {
		name, sql string
		flag      uint64
	}{
		{"sql_value", "SELECT CURRENT_TIMESTAMP", ast.FlagHasFunc},
		{"function_order", "SELECT f(1 ORDER BY $1)", ast.FlagHasFunc | ast.FlagHasParamMarker},
		{"aggregate_order", "SELECT count(1 ORDER BY $1)", ast.FlagHasAggregateFunc | ast.FlagHasParamMarker},
		{"aggregate_filter", "SELECT count(*) FILTER (WHERE $1 > 0)", ast.FlagHasAggregateFunc | ast.FlagHasParamMarker},
		{"aggregate_within_group", "SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY $1)", ast.FlagHasAggregateFunc | ast.FlagHasParamMarker},
		{"window_filter", "SELECT count(*) FILTER (WHERE $1 > 0) OVER ()", ast.FlagHasWindowFunc | ast.FlagHasParamMarker},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n := mustParseSelect(t, tc.sql)
			if got := ast.ExprFlag(n.Fields.Items[0].Expr); got != tc.flag {
				t.Fatalf("expression flags = %d, want %d", got, tc.flag)
			}
		})
	}
}

func TestAuditUnsupportedRestore(t *testing.T) {
	for _, n := range []ast.Node{&ast.A_ArrayExpr{}, &ast.JsonArrayAgg{}, &ast.XmlExpr{Op: ast.IS_XMLELEMENT}, &ast.PrivElem{}} {
		var out strings.Builder
		if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
			t.Fatalf("silently restored unsupported %T: %q", n, out.String())
		}
	}
}

func TestAuditJSONTableExpressionChildren(t *testing.T) {
	n, err := parser.New().ParseOneStmt(`SELECT * FROM JSON_TABLE('{}', '$' AS root PASSING $2 AS value COLUMNS(a int DEFAULT $3 ON EMPTY DEFAULT $4 ON ERROR)) AS j`)
	if err != nil {
		t.Fatal(err)
	}
	if got := countParams(n); got != 3 {
		t.Fatalf("parameters = %d, want 3", got)
	}
}

func TestAuditJSONFormatAST(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"table", `SELECT * FROM JSON_TABLE('{}' FORMAT JSON ENCODING UTF16, '$' COLUMNS(a text FORMAT JSON ENCODING UTF8)) AS j`},
		{"serialize", `SELECT JSON_SERIALIZE('{}' FORMAT JSON ENCODING UTF16 RETURNING text FORMAT JSON ENCODING UTF8)`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n, err := parser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			v := &auditVisitor{}
			if _, ok := n.Accept(v); !ok || len(v.formats) != 2 || v.formats[0] != ast.JS_ENC_UTF16 || v.formats[1] != ast.JS_ENC_UTF8 {
				t.Fatalf("JSON format encodings = %v, want UTF16 and UTF8", v.formats)
			}
		})
	}
}

func TestAuditJSONEncodingRegression(t *testing.T) {
	for _, tc := range []struct {
		name, clause string
		encoding     ast.JsonEncoding
		wantErr      bool
	}{
		{"default", "", ast.JS_ENC_DEFAULT, false},
		{"utf8", "ENCODING utf8", ast.JS_ENC_UTF8, false},
		{"utf16", "ENCODING UTF16", ast.JS_ENC_UTF16, false},
		{"utf32", "ENCODING UTF32", ast.JS_ENC_UTF32, false},
		{"invalid", "ENCODING invalid", ast.JS_ENC_DEFAULT, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n, err := parser.New().ParseOneStmt(fmt.Sprintf("SELECT JSON('[]' FORMAT JSON %s)", tc.clause))
			if tc.wantErr {
				if err == nil {
					t.Fatal("accepted unknown JSON encoding")
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			v := &auditVisitor{}
			if _, ok := n.Accept(v); !ok || len(v.formats) != 1 || v.formats[0] != tc.encoding {
				t.Fatalf("JSON format encodings = %v, want %d", v.formats, tc.encoding)
			}
		})
	}
}

func TestAuditInvalidRoleNames(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"grant_columns", "GRANT readers(a) TO member"},
		{"revoke_columns", "REVOKE readers(a) FROM member"},
		{"public_role", "CREATE ROLE public"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := parser.New().ParseOneStmt(tc.sql); err == nil {
				t.Fatalf("accepted %q", tc.sql)
			}
		})
	}
}

func TestAuditGrantRestoreNameValidation(t *testing.T) {
	for _, tc := range []struct{ name, sql string }{
		{"privilege", `GRANT "SELECT ON TABLE t TO reader; DROP TABLE t; --" ON TABLE t TO reader`},
		{"grant_option", `GRANT readers TO member WITH "ADMIN TRUE; DROP TABLE t; --" TRUE`},
		{"revoke_option", `REVOKE "ADMIN OPTION FOR readers FROM member; DROP TABLE t; --" OPTION FOR readers FROM member`},
		{"unknown_privilege", "GRANT unknown_privilege ON TABLE t TO reader"},
		{"unknown_grant_option", "GRANT readers TO member WITH unknown_option TRUE"},
		{"unknown_revoke_option", "REVOKE unknown_option OPTION FOR readers FROM member"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			n, err := parser.New().ParseOneStmt(tc.sql)
			if err != nil {
				t.Fatal(err)
			}
			var out strings.Builder
			if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
				t.Fatalf("restored unsafe name: %q", out.String())
			}
			if strings.Contains(out.String(), ";") {
				t.Fatalf("unsafe name reached output: %q", out.String())
			}
		})
	}
}

func TestAuditPrivilegeRestoreNames(t *testing.T) {
	for _, name := range []string{
		"all", "select", "insert", "update", "delete", "truncate", "references", "trigger", "maintain",
		"usage", "create", "connect", "temporary", "temp", "execute", "set", "alter system",
	} {
		t.Run(name, func(t *testing.T) {
			var out strings.Builder
			n := &ast.PrivElem{Name: name}
			if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
				t.Fatal(err)
			}
			if got := out.String(); got != strings.ToUpper(name) {
				t.Fatalf("privilege = %q, want %q", got, strings.ToUpper(name))
			}
		})
	}
}

func TestAuditParserReuse(t *testing.T) {
	p := parser.New()
	first, err := p.Parse("SELECT 1")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := p.Parse("DELETE FROM t"); err != nil {
		t.Fatal(err)
	}
	if _, ok := first[0].(*ast.SelectStmt); !ok {
		t.Fatalf("old result replaced by %T", first[0])
	}
}

func TestAuditJSONTrailingInput(t *testing.T) {
	for _, text := range []string{`{} {}`, `{} garbage`, `1 2`} {
		if _, err := json.ParseBinaryFromString(text); err == nil {
			t.Errorf("accepted %q", text)
		}
	}
	if _, err := json.ParseBinaryFromString("{} \n\t"); err != nil {
		t.Fatal(err)
	}
}

var parserSink *parser.Parser

func BenchmarkParserNew(b *testing.B) {
	b.ReportAllocs()
	for b.Loop() {
		parserSink = parser.New()
	}
}

func BenchmarkLexerOperator(b *testing.B) {
	for _, size := range []int{8192, 16384, 32768} {
		b.Run(fmt.Sprint(size), func(b *testing.B) {
			input := strings.Repeat("+", size)
			b.SetBytes(int64(size))
			b.ReportAllocs()
			for b.Loop() {
				_ = parser.NewLexer(input).NextToken()
			}
		})
	}
}

// BenchmarkParse measures a full parse, which BenchmarkParserNew does not
// (parser.New only returns an empty Parser).
func BenchmarkParse(b *testing.B) {
	statements := map[string]string{
		"small":  `SELECT a, b FROM t WHERE a = 1 AND b < 2 ORDER BY a LIMIT 10`,
		"medium": `SELECT u.id, count(o.id) AS c FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE u.active AND o.created_at > $1 GROUP BY u.id HAVING count(o.id) > 1 ORDER BY c DESC LIMIT 50`,
		"wide":   "SELECT " + strings.Repeat("col, ", 200) + "last_col FROM wide_table WHERE a = 1 AND b = 2",
	}
	for name, sql := range statements {
		sql := sql
		b.Run(name, func(b *testing.B) {
			b.ReportAllocs()
			b.SetBytes(int64(len(sql)))
			for b.Loop() {
				if _, err := parser.New().Parse(sql); err != nil {
					b.Fatal(err)
				}
			}
		})
	}
}
