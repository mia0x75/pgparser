package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestRestoreDefinitions(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`CREATE OR REPLACE AGGREGATE s.a(float8 ORDER BY x integer, y bigint) (sfunc = s.f, stype = integer[], initcond = '{}')`,
			`CREATE OR REPLACE AGGREGATE "s"."a"("float8" ORDER BY "x" INTEGER, "y" BIGINT) ("sfunc" = "s"."f", "stype" = INTEGER[], "initcond" = '{}')`},
		{`CREATE AGGREGATE a(*) (sfunc = f, stype = int8)`, `CREATE AGGREGATE "a"(*) ("sfunc" = "f", "stype" = "int8")`},
		{`CREATE AGGREGATE a (basetype = 'any', sfunc = f, stype = bigint)`, `CREATE AGGREGATE "a" ("basetype" = 'any', "sfunc" = "f", "stype" = BIGINT)`},
		{`CREATE OPERATOR "S".## (leftarg = int, commutator = ##, hashes)`, `CREATE OPERATOR "S".## ("leftarg" = INTEGER, "commutator" = ##, "hashes")`},
		{`CREATE COLLATION IF NOT EXISTS c FROM s."C"`, `CREATE COLLATION IF NOT EXISTS "c" FROM "s"."C"`},
		{`ALTER COLLATION s.c REFRESH VERSION`, `ALTER COLLATION "s"."c" REFRESH VERSION`},
		{`CREATE TYPE s.shell`, `CREATE TYPE "s"."shell"`},
		{`ALTER TYPE t SET (storage = extended, send = s.f)`, `ALTER TYPE "t" SET ("storage" = "extended", "send" = "s"."f")`},
		{`ALTER TEXT SEARCH DICTIONARY s.d (a = 'O''Neil', b = -2, c)`, `ALTER TEXT SEARCH DICTIONARY "s"."d" ("a" = 'O''Neil', "b" = -2, "c")`},
		{`ALTER TEXT SEARCH CONFIGURATION c ADD MAPPING FOR word, numword WITH s.d, d`, `ALTER TEXT SEARCH CONFIGURATION "c" ADD MAPPING FOR "word", "numword" WITH "s"."d", "d"`},
		{`ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING REPLACE old WITH s.new`, `ALTER TEXT SEARCH CONFIGURATION "c" ALTER MAPPING REPLACE "old" WITH "s"."new"`},
		{`ALTER TEXT SEARCH CONFIGURATION c DROP MAPPING IF EXISTS FOR word`, `ALTER TEXT SEARCH CONFIGURATION "c" DROP MAPPING IF EXISTS FOR "word"`},
		{`CREATE ACCESS METHOD a TYPE TABLE HANDLER s.h`, `CREATE ACCESS METHOD "a" TYPE TABLE HANDLER "s"."h"`},
		{`CREATE DEFAULT CONVERSION c FOR 'A''B' TO 'UTF8' FROM s.f`, `CREATE DEFAULT CONVERSION "c" FOR 'A''B' TO 'UTF8' FROM "s"."f"`},
		{`CREATE OR REPLACE TRUSTED PROCEDURAL LANGUAGE l HANDLER s.h INLINE i VALIDATOR v`, `CREATE OR REPLACE TRUSTED LANGUAGE "l" HANDLER "s"."h" INLINE "i" VALIDATOR "v"`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestDefinitionOperatorVisitor(t *testing.T) {
	n := mustParseOne(t, `CREATE OPERATOR @> (commutator = OPERATOR(other.<@))`)
	if _, ok := n.Accept(pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
		if part, ok := node.(*ast.String); ok && part.Str == "other" {
			return &ast.String{Str: `new"schema`}
		}
		return node
	}}); !ok {
		t.Fatal("operator rewrite failed")
	}
	if got := restoreString(t, n); got != `CREATE OPERATOR @> ("commutator" = OPERATOR("new""schema".<@))` {
		t.Fatalf("rewritten operator = %q", got)
	}
}

func TestDefinitionStarVisitor(t *testing.T) {
	n := mustParseOne(t, `CREATE AGGREGATE a(*) (initcond = 'old')`).(*ast.DefineStmt)
	v := pgRewriteVisitor{rewrite: func(node ast.Node) ast.Node {
		if node == nil {
			t.Fatal("visitor received the empty argument slot")
		}
		if str, ok := node.(*ast.String); ok && str.Str == "old" {
			return &ast.String{Str: "new"}
		}
		return node
	}}
	if _, ok := n.Accept(v); !ok {
		t.Fatal("star aggregate traversal stopped")
	}
	if got := restoreString(t, n); got != `CREATE AGGREGATE "a"(*) ("initcond" = 'new')` {
		t.Fatalf("rewritten aggregate = %q", got)
	}
	if _, ok := n.Args.Accept(v); ok {
		t.Fatal("ordinary list accepted a missing child")
	}
}

func TestRestoreRejectsInvalidDefinitions(t *testing.T) {
	agg := mustParseOne(t, `CREATE AGGREGATE a(int) (sfunc = f)`).(*ast.DefineStmt)
	agg.Args.Items[1] = &ast.Integer{Ival: 1}
	op := mustParseOne(t, `CREATE OPERATOR + (rightarg = integer)`).(*ast.DefineStmt)
	op.Defnames.Items[0] = &ast.String{Str: "bad token"}
	cfg := mustParseOne(t, `ALTER TEXT SEARCH CONFIGURATION c ALTER MAPPING REPLACE a WITH b`).(*ast.AlterTSConfigurationStmt)
	cfg.Dicts.Items = cfg.Dicts.Items[:1]
	for _, stmt := range []ast.StmtNode{agg, op, cfg} {
		if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &strings.Builder{})); err == nil {
			t.Errorf("accepted malformed %T", stmt)
		}
	}
}
