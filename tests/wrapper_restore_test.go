package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/format"
)

func TestWrapperRestore(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"object_window", `SELECT JSON_OBJECTAGG(k:v) OVER (ORDER BY k) FROM t`, ` OVER (ORDER BY "k")`},
		{"json_returning", `SELECT JSON_SERIALIZE('{}' RETURNING varchar(2))`, `RETURNING VARCHAR(2)`},
		{"cursor_comma", `DECLARE c CURSOR FOR SELECT * FROM t a, t b`, `FROM "t" AS "a", "t" AS "b"`},
		{"comma", `EXPLAIN SELECT * FROM a CROSS JOIN b, c LEFT JOIN d USING(id)`, `"a" CROSS JOIN "b", "c" LEFT JOIN "d"`},
		{"row", `EXPLAIN SELECT (a,b),ROW(a,b) FROM t`, `SELECT ("a","b"),ROW("a","b")`},
		{"asc", `EXPLAIN SELECT a FROM t ORDER BY a ASC NULLS FIRST`, `"a" ASC NULLS FIRST`},
		{"types", `PREPARE p(integer, bigint, numeric(4,2), float, json, "int4", int4) AS SELECT 1`, `INTEGER, BIGINT, NUMERIC(4, 2), DOUBLE PRECISION, JSON, "int4", "int4"`},
		{"legacy_header", `COPY (SELECT t FROM test1) TO STDOUT CSV HEADER FORCE QUOTE t`, `CSV HEADER FORCE QUOTE "t"`},
		{"input_format", `EXPLAIN SELECT * FROM JSON_TABLE('{}' FORMAT JSON, '$' COLUMNS(a int)) AS j`, `JSON_TABLE('{}' FORMAT JSON,`},
		{"cursor", `DECLARE c INSENSITIVE CURSOR FOR SELECT 1`, ` INSENSITIVE CURSOR`},
		{"asensitive", `DECLARE c ASENSITIVE CURSOR FOR SELECT 1`, ` ASENSITIVE CURSOR`},
		{"merge", `EXPLAIN MERGE INTO t USING s ON true WHEN NOT MATCHED BY SOURCE THEN DELETE`, `BY SOURCE THEN DELETE`},
		{"merge_with", `EXPLAIN WITH a AS MATERIALIZED (SELECT 1) MERGE INTO t USING a ON true WHEN MATCHED THEN DO NOTHING`, `WITH "a" AS MATERIALIZED`},
		{"ctas", `EXPLAIN CREATE TABLE t (a) AS SELECT 1 WITH NO DATA`, `("a") AS SELECT 1 WITH NO DATA`},
		{"execute", `EXPLAIN CREATE TABLE t (a) AS EXECUTE p(1) WITH NO DATA`, `("a") AS EXECUTE "p"(1) WITH NO DATA`},
		{"materialized", `EXPLAIN CREATE MATERIALIZED VIEW IF NOT EXISTS v (a) AS SELECT 1 WITH NO DATA`, `MATERIALIZED VIEW IF NOT EXISTS "v" ("a") AS SELECT 1 WITH NO DATA`},
		{"grouping", `EXPLAIN SELECT grouping(a,b) FROM t GROUP BY cube(a,b)`, `GROUPING("a", "b")`},
		{"current", `EXPLAIN UPDATE t SET a=1 WHERE CURRENT OF c`, `CURRENT OF "c"`},
		{"xml", `PREPARE p(xml) AS SELECT xmlconcat('<a/>',$1)`, `XMLCONCAT('<a/>', $1)`},
		{"json", `EXPLAIN SELECT JSON('123' FORMAT JSON WITH UNIQUE KEYS)`, `FORMAT JSON WITH UNIQUE KEYS`},
		{"serialize", `EXPLAIN SELECT JSON_SERIALIZE('{}' RETURNING bytea)`, `JSON_SERIALIZE('{}' RETURNING`},
		{"object", `EXPLAIN SELECT JSON_OBJECT('a': JSON_OBJECTAGG('b':1 RETURNING text) FORMAT JSON)`, `JSON_OBJECTAGG(`},
		{"array", `EXPLAIN SELECT JSON_ARRAY(1,2 NULL ON NULL RETURNING json)`, `NULL ON NULL RETURNING`},
		{"array_query", `EXPLAIN SELECT JSON_ARRAY(SELECT 1 RETURNING jsonb)`, `JSON_ARRAY(SELECT 1 RETURNING`},
		{"predicate", `EXPLAIN SELECT '{}' IS JSON OBJECT WITH UNIQUE KEYS`, `IS JSON OBJECT WITH UNIQUE KEYS`},
		{"passing", `EXPLAIN SELECT * FROM JSON_TABLE(jsonb 'null', '$' PASSING 1 AS "a b" COLUMNS (id FOR ORDINALITY)) jt`, `PASSING 1 AS "a b"`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := tc.sql
			for pass := range 2 {
				var out strings.Builder
				if err := mustParseOne(t, sql).Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
					t.Fatal(err)
				}
				if !strings.Contains(out.String(), tc.want) {
					t.Fatalf("got %s, missing %s", out.String(), tc.want)
				}
				if pass == 1 && sql != out.String() {
					t.Fatalf("unstable Restore: %s -> %s", sql, out.String())
				}
				sql = out.String()
			}
		})
	}
}
