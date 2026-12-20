package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestRestoreAuthAndTransactions(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`SET CONSTRAINTS s.fk, "other.key" DEFERRED`, `SET CONSTRAINTS "s"."fk", "other.key" DEFERRED`},
		{`LOCK ONLY s.t, u IN SHARE ROW EXCLUSIVE MODE NOWAIT`, `LOCK TABLE ONLY "s"."t", "u" IN SHARE ROW EXCLUSIVE MODE NOWAIT`},
		{`PREPARE TRANSACTION $g$a'b$g$`, `PREPARE TRANSACTION 'a''b'`},
		{`CREATE POLICY p ON s.t AS RESTRICTIVE FOR UPDATE TO r, CURRENT_USER USING (true) WITH CHECK (false)`, `CREATE POLICY "p" ON "s"."t" AS RESTRICTIVE FOR UPDATE TO "r", CURRENT_USER USING (TRUE) WITH CHECK (FALSE)`},
		{`ALTER POLICY p ON t WITH CHECK (true)`, `ALTER POLICY "p" ON "t" WITH CHECK (TRUE)`},
		{`CREATE EVENT TRIGGER e ON sql_drop WHEN tag IN ('DROP VIEW', 'A''B') AND kind IN ('x') EXECUTE PROCEDURE s.f()`, `CREATE EVENT TRIGGER "e" ON "sql_drop" WHEN "tag" IN ('DROP VIEW', 'A''B') AND "kind" IN ('x') EXECUTE FUNCTION "s"."f"()`},
		{`ALTER EVENT TRIGGER e ENABLE REPLICA`, `ALTER EVENT TRIGGER "e" ENABLE REPLICA`},
		{`CREATE GROUP g WITH ADMIN a USER b, c`, `CREATE GROUP "g" ADMIN "a" ROLE "b", "c"`},
		{`ALTER GROUP g DROP USER a, b`, `ALTER GROUP "g" DROP USER "a", "b"`},
		{`ALTER ROLE ALL IN DATABASE db SET search_path = app`, `ALTER ROLE ALL IN DATABASE "db" SET "search_path" TO 'app'`},
		{`ALTER DATABASE db RESET TABLESPACE`, `ALTER DATABASE "db" RESET "tablespace"`},
		{`DROP DATABASE IF EXISTS db (FORCE)`, `DROP DATABASE IF EXISTS "db" WITH (FORCE)`},
		{`ALTER DEFAULT PRIVILEGES FOR USER a IN SCHEMA s, s REVOKE GRANT OPTION FOR EXECUTE ON ROUTINES FROM PUBLIC, b CASCADE`, `ALTER DEFAULT PRIVILEGES FOR ROLE "a" IN SCHEMA "s", "s" REVOKE GRANT OPTION FOR EXECUTE ON FUNCTIONS FROM PUBLIC, "b" CASCADE`},
		{`ALTER DEFAULT PRIVILEGES GRANT SELECT ON TABLES TO CURRENT_ROLE WITH GRANT OPTION`, `ALTER DEFAULT PRIVILEGES GRANT SELECT ON TABLES TO CURRENT_ROLE WITH GRANT OPTION`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestSetConstraintsVisitorRestore(t *testing.T) {
	n := mustParseOne(t, `SET CONSTRAINTS s.fk, fk IMMEDIATE`)
	_, ok := n.Accept(pgRewriteVisitor{rewrite: func(child ast.Node) ast.Node {
		if name, ok := child.(*ast.RangeVar); ok && name.Schemaname == "s" {
			return &ast.RangeVar{Schemaname: "new", Relname: "key"}
		}
		return child
	}})
	if !ok || restoreString(t, n) != `SET CONSTRAINTS "new"."key", "fk" IMMEDIATE` {
		t.Fatal("SET CONSTRAINTS lost the rewritten name")
	}
}

func TestRestoreAuthRejectsInvalidChildren(t *testing.T) {
	grant := mustParseOne(t, `ALTER DEFAULT PRIVILEGES GRANT ALL ON TABLES TO r`).(*ast.AlterDefaultPrivilegesStmt)
	grant.Action.Users[0].Role = nil
	policy := mustParseOne(t, `CREATE POLICY p ON t`).(*ast.CreatePolicyStmt)
	policy.Qual = (*ast.ColumnNameExpr)(nil)
	for _, stmt := range []ast.StmtNode{
		grant, policy,
		&ast.ConstraintsSetStmt{Names: &ast.List{Items: []ast.Node{&ast.String{Str: "fk"}}}},
		&ast.TransactionStmt{Kind: ast.TRANS_STMT_PREPARE, Chain: true},
		&ast.LockStmt{Mode: ast.ShareLock},
		&ast.AlterRoleSetStmt{Setstmt: &ast.String{Str: "RESET ALL"}},
	} {
		var out strings.Builder
		if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
			t.Errorf("invalid %T restored as %q", stmt, out.String())
		}
	}
}
