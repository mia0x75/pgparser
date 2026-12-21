package parser_test

import (
	"errors"
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestForeignPartitionRelationSpans(t *testing.T) {
	const sql = `/*é*/ CREATE FOREIGN TABLE IF NOT EXISTS "db"."Σ" . child PARTITION OF pg.app.parent ` +
		`FOR VALUES IN (1) SERVER remote OPTIONS (delimiter ',')`
	stmt := mustParseOne(t, sql).(*ast.CreateForeignTableStmt)
	for _, tc := range []struct {
		node ast.Node
		want string
	}{
		{node: stmt.Base.Relation, want: `"db"."Σ" . child`},
		{node: stmt.Base.InhRelations.Items[0], want: "pg.app.parent"},
		{node: stmt.Base.Partbound, want: "FOR VALUES IN (1)"},
	} {
		if got, err := tc.node.Span().Slice(sql); err != nil || got != tc.want {
			t.Errorf("%T source = %q, %v; want %q", tc.node, got, err, tc.want)
		}
	}
}

func TestLockingFromKeepsJoinBinding(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{
			name: "right join after a comma list",
			sql:  `SELECT * FROM a, b, c RIGHT JOIN d USING (id) FOR UPDATE OF a`,
			want: `SELECT * FROM "a", "b", "c" RIGHT JOIN "d" USING ("id") FOR UPDATE OF "a"`,
		},
		{
			name: "explicit cross join before a comma",
			sql:  `SELECT * FROM a CROSS JOIN b, c FOR SHARE OF a`,
			want: `SELECT * FROM "a" CROSS JOIN "b", "c" FOR SHARE OF "a"`,
		},
		{
			name: "aliased join inside cursor",
			sql:  `DECLARE cur CURSOR FOR SELECT * FROM a, (b CROSS JOIN c) AS bc FOR UPDATE OF a`,
			want: `DECLARE "cur" CURSOR FOR SELECT * FROM "a", ("b" CROSS JOIN "c") AS "bc" FOR UPDATE OF "a"`,
		},
		{
			name: "unlocked from list",
			sql:  `SELECT * FROM a, b`,
			want: `SELECT * FROM "a", "b"`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestForeignPartitionRestoreOptions(t *testing.T) {
	const sql = `CREATE FOREIGN TABLE IF NOT EXISTS "Σ".child PARTITION OF "Σ".parent (x NOT NULL) ` +
		`FOR VALUES IN (1) SERVER "FDW" OPTIONS (delimiter ',', quote 'O''Brien')`
	const want = `CREATE FOREIGN TABLE IF NOT EXISTS "Σ"."child" PARTITION OF "Σ"."parent" ("x" NOT NULL) ` +
		`FOR VALUES IN (1) SERVER "FDW" OPTIONS ("delimiter" ',', "quote" 'O''Brien')`
	got := restoreString(t, mustParseOne(t, sql))
	if got != want {
		t.Fatalf("restore = %q, want %q", got, want)
	}
	if reparsed := restoreString(t, mustParseOne(t, got)); reparsed != got {
		t.Fatalf("second restore = %q, want %q", reparsed, got)
	}
}

func TestForeignPartitionRestoreRejectsUnmodeledColumnOptions(t *testing.T) {
	for _, tc := range []struct{ name, column string }{
		{name: "qualified collation", column: `id COLLATE pg_catalog."C"`},
		{name: "named check", column: `id CONSTRAINT positive CHECK (id > 0)`},
		{name: "check no inherit", column: `id CHECK (id > 0) NO INHERIT`},
		{name: "named not null", column: `id CONSTRAINT required NOT NULL`},
		{name: "foreign column options", column: `id OPTIONS (column_name 'mapped')`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, `CREATE FOREIGN TABLE c PARTITION OF p (`+tc.column+`) DEFAULT SERVER s`)
			var out strings.Builder
			err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out))
			if !errors.Is(err, ast.ErrUnsupportedRestore) || out.Len() != 0 {
				t.Fatalf("restore = %q, %v; want unsupported error and empty output", out.String(), err)
			}
		})
	}
}

func TestRestoreCreateForeignTable(t *testing.T) {
	for _, tc := range []struct{ name, sql, want string }{
		{"foreign inherits", `CREATE FOREIGN TABLE c () INHERITS (p, s.q) SERVER remote`,
			`CREATE FOREIGN TABLE "c" () INHERITS ("p", "s"."q") SERVER "remote"`},
		{"plain foreign table", `CREATE FOREIGN TABLE c (x integer) SERVER remote`,
			`CREATE FOREIGN TABLE "c" ("x" INTEGER) SERVER "remote"`},
		{"column and server options", `CREATE FOREIGN TABLE IF NOT EXISTS s.c (x int OPTIONS (col 'x1') NOT NULL, UNIQUE (x)) SERVER "R" OPTIONS (quote 'O''Brien')`,
			`CREATE FOREIGN TABLE IF NOT EXISTS "s"."c" ("x" INTEGER OPTIONS ("col" 'x1') NOT NULL, UNIQUE ("x")) SERVER "R" OPTIONS ("quote" 'O''Brien')`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := restoreString(t, mustParseOne(t, tc.sql)); got != tc.want {
				t.Fatalf("restore = %q, want %q", got, tc.want)
			}
		})
	}
}
