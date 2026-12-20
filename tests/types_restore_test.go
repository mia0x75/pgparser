package parser_test

import "testing"

func TestTypeAndStatisticsRestore(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`create type app.pair as (a int[], b text collate app."a.b")`, `CREATE TYPE "app"."pair" AS ("a" INTEGER[], "b" "text" COLLATE "app"."a.b")`},
		{`create type app.mood as enum ('', 'it''s')`, `CREATE TYPE "app"."mood" AS ENUM ('', 'it''s')`},
		{`alter type mood add value if not exists 'ok' after ''`, `ALTER TYPE "mood" ADD VALUE IF NOT EXISTS 'ok' AFTER ''`},
		{`alter type mood rename value '' to 'new'`, `ALTER TYPE "mood" RENAME VALUE '' TO 'new'`},
		{`create type span as range (subtype=int, subtype_diff=app.diff)`, `CREATE TYPE "span" AS RANGE ("subtype" = INTEGER, "subtype_diff" = "app"."diff")`},
		{`create domain app.d int default 3 constraint "C" check (true) no inherit`, `CREATE DOMAIN "app"."d" AS INTEGER DEFAULT 3 CONSTRAINT "C" CHECK (TRUE) NO INHERIT`},
		{`create domain d text collate "a.b"."C"`, `CREATE DOMAIN "d" AS "text" COLLATE "a.b"."C"`},
		{`alter domain d add constraint c not null`, `ALTER DOMAIN "d" ADD CONSTRAINT "c" NOT NULL`},
		{`alter domain d add check (true) not valid`, `ALTER DOMAIN "d" ADD CHECK (TRUE) NOT VALID`},
		{`alter domain d drop constraint if exists c cascade`, `ALTER DOMAIN "d" DROP CONSTRAINT IF EXISTS "c" CASCADE`},
		{`create statistics if not exists app.st (mcv, dependencies) on a, (b) from app.t`, `CREATE STATISTICS IF NOT EXISTS "app"."st" ("mcv", "dependencies") ON "a", ("b") FROM "app"."t"`},
		{`alter statistics if exists st set statistics default`, `ALTER STATISTICS IF EXISTS "st" SET STATISTICS DEFAULT`},
		{`alter statistics st set statistics 0`, `ALTER STATISTICS "st" SET STATISTICS 0`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("Restore = %q, want %q", got, tc.want)
			}
		})
	}
}
