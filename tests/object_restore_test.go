package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestAlterObjectRestore(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`ALTER TABLE IF EXISTS ONLY (s.t) RENAME a TO "B.c"`, `ALTER TABLE IF EXISTS ONLY "s"."t" RENAME COLUMN "a" TO "B.c"`},
		{`ALTER FOREIGN TABLE ONLY s.t SET SCHEMA "S"`, `ALTER FOREIGN TABLE ONLY "s"."t" SET SCHEMA "S"`},
		{`ALTER TYPE s.t RENAME ATTRIBUTE x TO y CASCADE`, `ALTER TYPE "s"."t" RENAME ATTRIBUTE "x" TO "y" CASCADE`},
		{`ALTER DOMAIN d RENAME CONSTRAINT old TO new`, `ALTER DOMAIN "d" RENAME CONSTRAINT "old" TO "new"`},
		{`ALTER RULE r ON s.t RENAME TO r2`, `ALTER RULE "r" ON "s"."t" RENAME TO "r2"`},
		{`ALTER USER "a""b" RENAME TO u`, `ALTER ROLE "a""b" RENAME TO "u"`},
		{`ALTER OPERATOR CLASS s.c USING btree SET SCHEMA d`, `ALTER OPERATOR CLASS "s"."c" USING "btree" SET SCHEMA "d"`},
		{`ALTER OPERATOR s.+ (NONE, int) OWNER TO CURRENT_USER`, `ALTER OPERATOR "s".+ (NONE, INTEGER) OWNER TO CURRENT_USER`},
		{`ALTER LARGE OBJECT 42 OWNER TO u`, `ALTER LARGE OBJECT 42 OWNER TO "u"`},
		{`ALTER ROUTINE s.r RENAME TO r2`, `ALTER ROUTINE "s"."r" RENAME TO "r2"`},
		{`ALTER FUNCTION f() OWNER TO u`, `ALTER FUNCTION "f"() OWNER TO "u"`},
		{`ALTER FUNCTION f(IN a int, OUT "B" text) SET SCHEMA s`, `ALTER FUNCTION "f"(IN "a" INTEGER, OUT "B" "text") SET SCHEMA "s"`},
		{`ALTER AGGREGATE a(*) RENAME TO b`, `ALTER AGGREGATE "a"(*) RENAME TO "b"`},
		{`ALTER AGGREGATE a(ORDER BY int) SET SCHEMA s`, `ALTER AGGREGATE "a"(ORDER BY INTEGER) SET SCHEMA "s"`},
		{`ALTER AGGREGATE a(VARIADIC "any" ORDER BY VARIADIC "any") OWNER TO r`, `ALTER AGGREGATE "a"(VARIADIC "any" ORDER BY VARIADIC "any") OWNER TO "r"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("got %q, want %q", got, tc.want)
			}
		})
	}
}

func TestAlterObjectRestoreRewrittenArguments(t *testing.T) {
	n := mustParseOne(t, `ALTER FUNCTION f(IN a int) RENAME TO g`).(*ast.RenameStmt)
	args := n.Object.(*ast.ObjectWithArgs).Objargs
	other := mustParseOne(t, `ALTER FUNCTION f(text) RENAME TO g`).(*ast.RenameStmt)
	replacement := other.Object.(*ast.ObjectWithArgs).Objargs.Items[0]
	if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
		if node == args.Items[0] {
			return replacement
		}
		return node
	}}); !ok {
		t.Fatal("argument replacement rejected")
	}
	if got := restoreString(t, n); got != `ALTER FUNCTION "f"(IN "a" "text") RENAME TO "g"` {
		t.Fatalf("rewritten signature = %q", got)
	}
	for _, stmt := range []*ast.RenameStmt{n, other} {
		stmt.Object.(*ast.ObjectWithArgs).Objargs.Items[0] = &ast.String{Str: "invalid type"}
		if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); err == nil {
			t.Fatal("invalid argument restored")
		}
	}
}
