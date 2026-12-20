package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestForeignRestore(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE FOREIGN DATA WRAPPER w HANDLER "Lib".h NO VALIDATOR OPTIONS (k 'a', k 'b')`,
			`CREATE FOREIGN DATA WRAPPER "w" HANDLER "Lib"."h" NO VALIDATOR OPTIONS ("k" 'a', "k" 'b')`},
		{`ALTER FOREIGN DATA WRAPPER w NO HANDLER VALIDATOR v OPTIONS (SET a '', ADD b 'b', DROP c)`,
			`ALTER FOREIGN DATA WRAPPER "w" NO HANDLER VALIDATOR "v" OPTIONS (SET "a" '', ADD "b" 'b', DROP "c")`},
		{`CREATE USER MAPPING IF NOT EXISTS FOR USER SERVER s OPTIONS (user 'O''Neil')`,
			`CREATE USER MAPPING IF NOT EXISTS FOR CURRENT_USER SERVER "s" OPTIONS ("user" 'O''Neil')`},
		{`ALTER USER MAPPING FOR "public" SERVER s OPTIONS (DROP user)`,
			`ALTER USER MAPPING FOR "public" SERVER "s" OPTIONS (DROP "user")`},
		{`DROP USER MAPPING IF EXISTS FOR PUBLIC SERVER s`, `DROP USER MAPPING IF EXISTS FOR PUBLIC SERVER "s"`},
		{`CREATE SUBSCRIPTION s CONNECTION '' PUBLICATION p, "P", p WITH (connect = false, slot_name = NONE, create_slot)`,
			`CREATE SUBSCRIPTION "s" CONNECTION '' PUBLICATION "p", "P", "p" WITH ("connect" = 'false', "slot_name" = 'none', "create_slot")`},
		{`ALTER SUBSCRIPTION s ADD PUBLICATION p, q WITH (refresh = false)`,
			`ALTER SUBSCRIPTION "s" ADD PUBLICATION "p", "q" WITH ("refresh" = 'false')`},
		{`ALTER SUBSCRIPTION s SET (streaming = parallel, slot_name = 'a')`,
			`ALTER SUBSCRIPTION "s" SET ("streaming" = "parallel", "slot_name" = 'a')`},
		{`ALTER SUBSCRIPTION s SKIP (lsn = '0/123')`, `ALTER SUBSCRIPTION "s" SKIP ("lsn" = '0/123')`},
		{`ALTER SUBSCRIPTION s ENABLE`, `ALTER SUBSCRIPTION "s" ENABLE`},
		{`ALTER SUBSCRIPTION s DISABLE`, `ALTER SUBSCRIPTION "s" DISABLE`},
		{`DROP SUBSCRIPTION IF EXISTS s CASCADE`, `DROP SUBSCRIPTION IF EXISTS "s" CASCADE`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestForeignRestoreRejectsInvalidChildren(t *testing.T) {
	for _, tc := range []struct {
		name string
		stmt ast.StmtNode
	}{
		{"handler name", &ast.CreateFdwStmt{Fdwname: "w", FuncOptions: &ast.List{Items: []ast.Node{
			&ast.DefElem{Defname: "handler", Arg: &ast.String{Str: "h"}},
		}}}},
		{"missing role name", &ast.DropUserMappingStmt{Servername: "s", User: &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CSTRING)}}},
		{"invalid option", &ast.AlterSubscriptionStmt{Subname: "s", Kind: ast.ALTER_SUBSCRIPTION_OPTIONS,
			Options: &ast.List{Items: []ast.Node{&ast.String{Str: "not a definition"}}}}},
		{"missing publications", &ast.AlterSubscriptionStmt{Subname: "s", Kind: ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var out strings.Builder
			if err := tc.stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
				t.Fatalf("restored malformed statement as %q", out.String())
			}
		})
	}
}
