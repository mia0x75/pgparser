package parser_test

import (
	"strings"
	"testing"

	pgparser "github.com/mia0x75/pgparser/parser"
)

func BenchmarkGrammar(b *testing.B) {
	for _, tc := range []struct{ name, sql string }{
		{"select", "SELECT a + b * c FROM t WHERE id IN (1, 2, 3) ORDER BY a LIMIT 10"},
		{"create_table", "CREATE TABLE IF NOT EXISTS t (id BIGINT PRIMARY KEY, name TEXT NOT NULL)"},
		{"drop_table", "DROP TABLE IF EXISTS public.t CASCADE"},
		{"rename", "ALTER TABLE IF EXISTS public.t RENAME TO u"},
		{"select_items_long", "SELECT " + strings.Repeat("a + 1 AS x, ", 256) + "z FROM t"},
		{"nested_expression", "SELECT " + strings.Repeat("(", 128) + "a + b * c" + strings.Repeat(")", 128) + " FROM t"},
		{"identifier_clauses", `CREATE INDEX "Index" ON public.t USING "btree" (c) TABLESPACE "Space"`},
		{"user_mapping", "CREATE USER MAPPING IF NOT EXISTS FOR analyst SERVER sample"},
		{"drop_expression", "ALTER TABLE t ALTER COLUMN c DROP EXPRESSION IF EXISTS"},
		{"qualified_name", "ALTER DOMAIN db.schema.d SET NOT NULL"},
		{"qualified_name_long", "ALTER DOMAIN " + strings.Repeat("a.b.", 512) + "z SET NOT NULL"},
	} {
		b.Run(tc.name, func(b *testing.B) {
			p := pgparser.New()
			b.ReportAllocs()
			for b.Loop() {
				if _, err := p.ParseOneStmt(tc.sql); err != nil {
					b.Fatal(err)
				}
			}
		})
	}
}
