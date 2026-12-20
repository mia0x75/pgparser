package parser_test

import "testing"

func TestRestoreRegression(t *testing.T) {
	for _, tc := range []struct{ sql, want string }{
		{`BEGIN WORK READ ONLY`, `BEGIN READ ONLY`},
		{`COMMIT AND CHAIN`, `COMMIT AND CHAIN`},
		{`END WORK AND CHAIN`, `COMMIT AND CHAIN`},
		{`ABORT TRANSACTION AND CHAIN`, `ROLLBACK AND CHAIN`},
		{`CREATE INDEX i ON ONLY t (a ASC)`, `CREATE INDEX "i" ON ONLY "t" ("a" ASC)`},
		{`CREATE INDEX IF NOT EXISTS i ON ONLY (s.t) (a)`, `CREATE INDEX IF NOT EXISTS "i" ON ONLY "s"."t" ("a")`},
		{`CREATE TABLE t(a int CONSTRAINT "A.B" CHECK(a>0) NO INHERIT)`, `CREATE TABLE "t" ("a" INTEGER CONSTRAINT "A.B" CHECK ("a">0) NO INHERIT)`},
		{`ALTER TABLE ONLY t RENAME CONSTRAINT c TO d`, `ALTER TABLE ONLY "t" RENAME CONSTRAINT "c" TO "d"`},
		{`REINDEX (TABLESPACE ts, CONCURRENTLY) INDEX "s.a".i`, `REINDEX (TABLESPACE 'ts', CONCURRENTLY) INDEX "s.a"."i"`},
		{`COPY t FROM STDIN CSV HEADER WHERE a>0`, `COPY "t" FROM STDIN CSV HEADER WHERE "a">0`},
		{`COPY t FROM STDIN CSV FREEZE`, `COPY "t" FROM STDIN CSV FREEZE`},
		{`TRUNCATE TABLE ONLY a,b,ONLY c`, `TRUNCATE TABLE ONLY "a", "b", ONLY "c" RESTRICT`},
		{`SELECT f(1, VARIADIC $1)`, `SELECT F(1, VARIADIC $1)`},
		{`SELECT position('a' in x)`, `SELECT POSITION('a' IN "x")`},
		{`SELECT substring(x for 2)`, `SELECT SUBSTRING("x" FOR 2)`},
		{`SELECT trim(leading 'x' from a)`, `SELECT TRIM(LEADING 'x' FROM "a")`},
		{`DROP FUNCTION f(IN a int, OUT "A.B" text)`, `DROP FUNCTION "f"(IN "a" INTEGER, OUT "A.B" "text")`},
		{`INSERT INTO t(a) OVERRIDING SYSTEM VALUE VALUES (1)`, `INSERT INTO "t" ("a") OVERRIDING SYSTEM VALUE VALUES (1)`},
		{`INSERT INTO t OVERRIDING USER VALUE SELECT 1`, `INSERT INTO "t" OVERRIDING USER VALUE SELECT 1`},
		{`CREATE TABLE t(a time,b time(3) with time zone,c timestamp(2) with time zone,d bit varying(5),e bit(3),f "time",g timestamptz)`, `CREATE TABLE "t" ("a" TIME,"b" TIME(3) WITH TIME ZONE,"c" TIMESTAMP(2) WITH TIME ZONE,"d" BIT VARYING(5),"e" BIT(3),"f" "time","g" "timestamptz")`},
		{`UPDATE t SET a=1::int`, `UPDATE "t" SET "a"=CAST(1 AS INTEGER)`},
		{`UPDATE t SET (a[2])=ROW(1)`, `UPDATE "t" SET ("a"[2])=ROW(1)`},
		{`UPDATE t SET (a[2],b.c)=ROW(1,2)`, `UPDATE "t" SET ("a"[2],"b"."c")=ROW(1,2)`},
		{`CREATE SEQUENCE s AS smallint`, `CREATE SEQUENCE "s" AS SMALLINT`},
		{`SELECT dfunc(a =>+1)`, `SELECT DFUNC("a" => +1)`},
		{`DROP TYPE IF EXISTS s.t, u CASCADE`, `DROP TYPE IF EXISTS "s"."t", "u" CASCADE`},
		{`DROP POLICY IF EXISTS p ON s.t CASCADE`, `DROP POLICY IF EXISTS "p" ON "s"."t" CASCADE`},
		{`DROP RULE r ON t`, `DROP RULE "r" ON "t"`},
		{`SELECT f("A" := 1, b => 2)`, `SELECT F("A" => 1, "b" => 2)`},
		{`START TRANSACTION READ ONLY`, `START TRANSACTION READ ONLY`},
		{`DROP TABLE IF EXISTS a,b CASCADE`, `DROP TABLE IF EXISTS "a", "b" CASCADE`},
		{`DROP VIEW s.v CASCADE`, `DROP VIEW "s"."v" CASCADE`},
		{`DROP SEQUENCE s CASCADE`, `DROP SEQUENCE "s" CASCADE`},
		{`DROP SERVER IF EXISTS s CASCADE`, `DROP SERVER IF EXISTS "s" CASCADE`},
		{`CREATE TABLE t(a int,b "int4",c int4,d char)`, `CREATE TABLE "t" ("a" INTEGER,"b" "int4","c" "int4","d" CHAR)`},
		{`SELECT (a,b) FROM s,t ORDER BY a ASC`, `SELECT ("a","b") FROM "s", "t" ORDER BY "a" ASC`},
	} {
		t.Run(tc.sql, func(t *testing.T) {
			got := restoreString(t, mustParseOne(t, tc.sql))
			if got != tc.want {
				t.Fatalf("got %q, want %q", got, tc.want)
			}
			if next := restoreString(t, mustParseOne(t, got)); next != got {
				t.Fatalf("unstable restore %q -> %q", got, next)
			}
		})
	}
}
