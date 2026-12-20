package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestOperatorDDLRestore(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"operator", `ALTER OPERATOR "S".!! (NONE, int) SET (JOIN = NONE, COMMUTATOR = OPERATOR(s.===), hashes, merges = false)`,
			`ALTER OPERATOR "S".!! (NONE, INTEGER) SET ("join" = NONE, "commutator" = OPERATOR("s".===), "hashes", "merges" = 'false')`},
		{"class", `CREATE OPERATOR CLASS s.c DEFAULT FOR TYPE int USING btree FAMILY s.f AS OPERATOR 1 s.< (int, int) FOR ORDER BY s.ord, FUNCTION 2 (int, text[]) s.cmp(int, text), STORAGE bigint`,
			`CREATE OPERATOR CLASS "s"."c" DEFAULT FOR TYPE INTEGER USING "btree" FAMILY "s"."f" AS OPERATOR 1 "s".< (INTEGER, INTEGER) FOR ORDER BY "s"."ord", FUNCTION 2 (INTEGER, "text"[]) "s"."cmp"(INTEGER, "text"), STORAGE BIGINT`},
		{"family", `CREATE OPERATOR FAMILY "a.b".f USING hash`, `CREATE OPERATOR FAMILY "a.b"."f" USING "hash"`},
		{"add", `ALTER OPERATOR FAMILY f USING hash ADD OPERATOR 1 =, FUNCTION 2 h`, `ALTER OPERATOR FAMILY "f" USING "hash" ADD OPERATOR 1 =, FUNCTION 2 "h"`},
		{"remove", `ALTER OPERATOR FAMILY f USING hash DROP OPERATOR 0 (int, text), FUNCTION 4 (int[])`,
			`ALTER OPERATOR FAMILY "f" USING "hash" DROP OPERATOR 0 (INTEGER, "text"), FUNCTION 4 (INTEGER[])`},
		{"cast", `CREATE CAST (int AS s.t) WITH FUNCTION s.f(int) AS ASSIGNMENT`, `CREATE CAST (INTEGER AS "s"."t") WITH FUNCTION "s"."f"(INTEGER) AS ASSIGNMENT`},
		{"cast inout", `CREATE CAST (s.t AS text) WITH INOUT AS IMPLICIT`, `CREATE CAST ("s"."t" AS "text") WITH INOUT AS IMPLICIT`},
		{"cast binary", `CREATE CAST (int4 AS s.t) WITHOUT FUNCTION`, `CREATE CAST ("int4" AS "s"."t") WITHOUT FUNCTION`},
		{"transform", `CREATE OR REPLACE TRANSFORM FOR int LANGUAGE SQL (TO SQL WITH FUNCTION f(internal), FROM SQL WITH FUNCTION g())`,
			`CREATE OR REPLACE TRANSFORM FOR INTEGER LANGUAGE "sql" (FROM SQL WITH FUNCTION "g"(), TO SQL WITH FUNCTION "f"("internal"))`},
		{"drop transform", `DROP TRANSFORM IF EXISTS FOR s.t[] LANGUAGE "l.g" CASCADE`, `DROP TRANSFORM IF EXISTS FOR "s"."t"[] LANGUAGE "l.g" CASCADE`},
		{"drop cast", `DROP CAST IF EXISTS (integer AS s.t[2]) CASCADE`, `DROP CAST IF EXISTS (INTEGER AS "s"."t"[2]) CASCADE`},
		{"drop family", `DROP OPERATOR FAMILY s.f USING btree`, `DROP OPERATOR FAMILY "s"."f" USING "btree"`},
		{"drop class", `DROP OPERATOR CLASS IF EXISTS "s.x".c USING gist CASCADE`, `DROP OPERATOR CLASS IF EXISTS "s.x"."c" USING "gist" CASCADE`},
		{"drop operator", `DROP OPERATOR IF EXISTS s.!!! (NONE, int), < (bigint, NONE) CASCADE`, `DROP OPERATOR IF EXISTS "s".!!! (NONE, INTEGER), < (BIGINT, NONE) CASCADE`},
		{"drop aggregate", `DROP AGGREGATE a(*), s.b(int ORDER BY text), c(ORDER BY int)`, `DROP AGGREGATE "a"(*), "s"."b"(INTEGER ORDER BY "text"), "c"(ORDER BY INTEGER)`},
		{"named ordered arguments", `DROP AGGREGATE a(IN x int ORDER BY y text)`, `DROP AGGREGATE "a"(IN "x" INTEGER ORDER BY "y" "text")`},
		{"drop routine", `DROP ROUTINE IF EXISTS s.f(int), g(), h CASCADE`, `DROP ROUTINE IF EXISTS "s"."f"(INTEGER), "g"(), "h" CASCADE`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			if got := restoreString(t, stmt); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestOperatorDDLVisitor(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`DROP OPERATOR + (NONE, int)`, `DROP OPERATOR + (NONE, BIGINT)`},
		{`DROP CAST (int AS int)`, `DROP CAST (BIGINT AS BIGINT)`},
		{`ALTER OPERATOR FAMILY f USING hash DROP FUNCTION 1 (int)`, `ALTER OPERATOR FAMILY "f" USING "hash" DROP FUNCTION 1 (BIGINT)`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
				if _, ok := node.(ast.TypeNode); ok {
					return mustParseOne(t, "CREATE CAST (bigint AS int) WITHOUT FUNCTION").(*ast.CreateCastStmt).Sourcetype
				}
				return node
			}}
			if _, ok := stmt.Accept(v); !ok {
				t.Fatal("Visitor failed")
			}
			if got := restoreString(t, stmt); got != tc.want {
				t.Fatalf("Restore after Visitor = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestOperatorDDLInvalidRestore(t *testing.T) {
	cast := mustParseOne(t, "CREATE CAST (text AS int) WITH FUNCTION f(text)").(*ast.CreateCastStmt)
	cast.Inout = true
	family := mustParseOne(t, "ALTER OPERATOR FAMILY f USING hash DROP FUNCTION 1 (int)").(*ast.AlterOpFamilyStmt)
	family.IsDrop = false
	op := mustParseOne(t, "ALTER OPERATOR + (NONE, int) SET (hashes)").(*ast.AlterOperatorStmt)
	op.Opername.Objargs.Items[1] = nil
	for _, node := range []ast.Node{cast, family, op, &ast.CreateTransformStmt{}, &ast.CreateOpClassStmt{}, &ast.DropStmt{RemoveType: int(ast.OBJECT_CAST)}} {
		if err := node.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); err == nil {
			t.Errorf("%T accepted invalid fields", node)
		}
	}
}
