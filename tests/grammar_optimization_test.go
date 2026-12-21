package parser_test

import (
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
	pgparser "github.com/mia0x75/pgparser/parser"
)

func TestGrammarOptionalDDLFlags(t *testing.T) {
	for _, tc := range []struct{ name, prefix, option, suffix, field string }{
		{"drop_table", "DROP TABLE ", "IF EXISTS ", "public.t CASCADE", "IfExists"},
		{"drop_view", "DROP VIEW ", "IF EXISTS ", "public.v", "IfExists"},
		{"drop_type", "DROP TYPE ", "IF EXISTS ", "public.t CASCADE", "Missing_ok"},
		{"drop_domain", "DROP DOMAIN ", "IF EXISTS ", "public.d CASCADE", "Missing_ok"},
		{"drop_schema", "DROP SCHEMA ", "IF EXISTS ", "sample CASCADE", "Missing_ok"},
		{"drop_extension", "DROP EXTENSION ", "IF EXISTS ", "sample CASCADE", "Missing_ok"},
		{"drop_trigger", "DROP TRIGGER ", "IF EXISTS ", "tr ON public.t CASCADE", "IfExists"},
		{"drop_policy", "DROP POLICY ", "IF EXISTS ", "pol ON public.t CASCADE", "Missing_ok"},
		{"drop_rule", "DROP RULE ", "IF EXISTS ", "r ON public.t CASCADE", "Missing_ok"},
		{"drop_event_trigger", "DROP EVENT TRIGGER ", "IF EXISTS ", "tr CASCADE", "Missing_ok"},
		{"drop_language", "DROP LANGUAGE ", "IF EXISTS ", "sample CASCADE", "Missing_ok"},
		{"drop_publication", "DROP PUBLICATION ", "IF EXISTS ", "sample CASCADE", "Missing_ok"},
		{"drop_fdw", "DROP FOREIGN DATA WRAPPER ", "IF EXISTS ", "sample CASCADE", "Missing_ok"},
		{"drop_role", "DROP ROLE ", "IF EXISTS ", "analyst", "IfExists"},
		{"drop_group", "DROP GROUP ", "IF EXISTS ", "analyst", "IfExists"},
		{"alter_domain", "ALTER DOMAIN public.d DROP CONSTRAINT ", "IF EXISTS ", "positive CASCADE", "MissingOk"},
		{"drop_function", "DROP FUNCTION ", "IF EXISTS ", "public.f(int) CASCADE", "IfExists"},
		{"drop_procedure", "DROP PROCEDURE ", "IF EXISTS ", "public.p(int) CASCADE", "IfExists"},
		{"drop_routine", "DROP ROUTINE ", "IF EXISTS ", "public.r(int) CASCADE", "Missing_ok"},
		{"drop_aggregate", "DROP AGGREGATE ", "IF EXISTS ", "public.a(int) CASCADE", "Missing_ok"},
		{"create_user_mapping", "CREATE USER MAPPING ", "IF NOT EXISTS ", "FOR analyst SERVER sample OPTIONS (username 'mock_user')", "IfNotExists"},
		{"drop_user_mapping", "DROP USER MAPPING ", "IF EXISTS ", "FOR analyst SERVER sample", "MissingOk"},
		{"drop_server", "DROP SERVER ", "IF EXISTS ", "sample CASCADE", "IfExists"},
		{"drop_tablespace", "DROP TABLESPACE ", "IF EXISTS ", "sample", "IfExists"},
		{"drop_subscription", "DROP SUBSCRIPTION ", "IF EXISTS ", "sample CASCADE", "MissingOk"},
		{"alter_text_search", "ALTER TEXT SEARCH CONFIGURATION public.c DROP MAPPING ", "IF EXISTS ", "FOR asciiword, word", "MissingOk"},
		{"drop_opclass", "DROP OPERATOR CLASS ", "IF EXISTS ", "public.c USING btree CASCADE", "Missing_ok"},
		{"drop_opfamily", "DROP OPERATOR FAMILY ", "IF EXISTS ", "public.f USING btree CASCADE", "Missing_ok"},
		{"drop_database", "DROP DATABASE ", "IF EXISTS ", "sample", "MissingOk"},
		{"rename", "ALTER TABLE ", "IF EXISTS ", "public.t RENAME TO u", "MissingOk"},
		{"alter_sequence", "ALTER SEQUENCE ", "IF EXISTS ", "public.s RESTART WITH 3", "MissingOk"},
		{"create_table", "CREATE TABLE ", "IF NOT EXISTS ", "t (id INT)", "IfNotExists"},
		{"create_sequence", "CREATE SEQUENCE ", "IF NOT EXISTS ", "s START WITH 3", "IfNotExists"},
		{"create_extension", "CREATE EXTENSION ", "IF NOT EXISTS ", "sample", "IfNotExists"},
		{"create_view", "CREATE ", "OR REPLACE ", "VIEW v AS SELECT 1", "OrReplace"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			for _, flag := range []bool{false, true} {
				option := ""
				if flag {
					option = tc.option
				}
				sql := strings.TrimSpace(tc.prefix + option + tc.suffix)
				stmt, err := pgparser.New().ParseOneStmt(sql)
				if err != nil {
					t.Fatal(err)
				}
				field := reflect.ValueOf(stmt).Elem().FieldByName(tc.field)
				if !field.IsValid() || field.Kind() != reflect.Bool {
					t.Fatalf("%T has no boolean field %s", stmt, tc.field)
				}
				if field.Bool() != flag {
					t.Fatalf("%s: %s = %v, want %v", sql, tc.field, field.Bool(), flag)
				}
				if span := stmt.Span(); int(span.Start) != 0 || int(span.End) != len(sql) {
					t.Fatalf("%s: statement span = %v", sql, span)
				}
				if tc.name == "drop_view" {
					if !stmt.(*ast.DropTableStmt).IsView || strings.Contains(restoreString(t, stmt), "IF EXISTS") != flag {
						t.Fatal("DROP VIEW lost its view kind or optional clause during Restore")
					}
				}
			}
		})
	}
}

func TestGrammarOptionalSubcommandFlags(t *testing.T) {
	for _, tc := range []struct{ name, prefix, suffix string }{
		{"drop_column", "ALTER TABLE t DROP COLUMN ", "c CASCADE"},
		{"drop_short", "ALTER TABLE t DROP ", "c CASCADE"},
		{"drop_constraint", "ALTER TABLE t DROP CONSTRAINT ", "positive CASCADE"},
		{"drop_expression", "ALTER TABLE t ALTER COLUMN c DROP EXPRESSION ", ""},
		{"drop_identity", "ALTER TABLE t ALTER COLUMN c DROP IDENTITY ", ""},
		{"drop_attribute", "ALTER TYPE t DROP ATTRIBUTE ", "c CASCADE"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			for _, flag := range []bool{false, true} {
				option := ""
				if flag {
					option = "IF EXISTS "
				}
				sql := strings.TrimSpace(tc.prefix + option + tc.suffix)
				stmt := mustParseOne(t, sql).(*ast.AlterTableStmt)
				if len(stmt.Specs) != 1 || stmt.Specs[0].MissingOk != flag {
					t.Fatalf("%s: optional subcommand flag was lost", sql)
				}
				if span := stmt.Span(); int(span.Start) != 0 || int(span.End) != len(sql) {
					t.Fatalf("%s: statement span = %v", sql, span)
				}
			}
		})
	}
}

func TestGrammarOptionalDDLKeywordBoundaries(t *testing.T) {
	p := pgparser.New()
	for _, sql := range []string{"CREATE TABLE if (id INT)", "DROP TABLE if", "ALTER TABLE if RENAME TO t"} {
		t.Run(sql, func(t *testing.T) {
			if _, err := p.ParseOneStmt(sql); err != nil {
				t.Fatalf("unreserved IF identifier rejected: %v", err)
			}
		})
	}
	for _, sql := range []string{"CREATE TABLE IF EXISTS t (id INT)", "DROP TABLE IF NOT EXISTS t", "ALTER INDEX IF NOT EXISTS i RENAME TO j"} {
		t.Run(sql, func(t *testing.T) {
			if _, err := p.ParseOneStmt(sql); err == nil {
				t.Fatalf("invalid optional clause accepted: %s", sql)
			}
		})
	}
}

func TestGrammarOptionalDDLIfIdentifier(t *testing.T) {
	for _, sql := range []string{
		"ALTER TABLE t DROP COLUMN if",
		"ALTER TABLE t DROP CONSTRAINT if",
		"ALTER TABLE t DROP if",
		"DROP TABLE if",
		"DROP TYPE if",
		"DROP DOMAIN if",
		"DROP SCHEMA if",
		"DROP EXTENSION if",
		"DROP TRIGGER if ON t",
		"DROP POLICY if ON t",
		"DROP RULE if ON t",
		"DROP EVENT TRIGGER if",
		"DROP LANGUAGE if",
		"DROP PUBLICATION if",
		"DROP FOREIGN DATA WRAPPER if",
		"DROP ROLE if",
		"DROP GROUP if",
		"ALTER DOMAIN d DROP CONSTRAINT if",
		"ALTER TYPE t DROP ATTRIBUTE if",
		"DROP FUNCTION if(int)",
		"DROP PROCEDURE if(int)",
		"DROP ROUTINE if(int)",
		"DROP AGGREGATE if(int)",
		"DROP SERVER if",
		"DROP TABLESPACE if",
		"DROP SUBSCRIPTION if",
		"DROP OPERATOR CLASS if USING btree",
		"DROP OPERATOR FAMILY if USING btree",
	} {
		t.Run(sql, func(t *testing.T) {
			if _, err := pgparser.New().ParseOneStmt(sql); err != nil {
				t.Fatalf("IF identifier rejected: %v", err)
			}
		})
	}
}

func TestGrammarQualifiedNameSpanAndOrder(t *testing.T) {
	for _, tc := range []struct {
		name  string
		parts []string
		want  []string
	}{
		{"single", []string{"d"}, []string{"d"}},
		{"qualified", []string{"db", "schema", "domain"}, []string{"db", "schema", "domain"}},
		{"quoted", []string{`"Db"`, `"Sch""ema"`, `"Döm"`}, []string{"Db", `Sch"ema`, "Döm"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			name := strings.Join(tc.parts, ".")
			sql := "ALTER DOMAIN " + name + " SET NOT NULL"
			stmt := mustParseOne(t, sql).(*ast.AlterDomainStmt)
			list := stmt.Typname
			if len(list.Items) != len(tc.want) {
				t.Fatalf("name parts = %d, want %d", len(list.Items), len(tc.want))
			}
			start := len("ALTER DOMAIN ")
			if span := list.Span(); int(span.Start) != start || int(span.End) != start+len(name) {
				t.Fatalf("qualified name span = %v, want [%d,%d)", span, start, start+len(name))
			}
			for i, raw := range tc.parts {
				part := list.Items[i].(*ast.String)
				span := part.Span()
				if part.Str != tc.want[i] || int(span.Start) != start || int(span.End) != start+len(raw) {
					t.Fatalf("name part %d = %q at %v", i, part.Str, span)
				}
				start += len(raw) + 1
			}
		})
	}
}

func TestGrammarQualifiedNameLongList(t *testing.T) {
	const pairs = 512
	name := strings.Repeat("a.b.", pairs) + "z"
	p := pgparser.New()
	stmt, err := p.ParseOneStmt("ALTER DOMAIN " + name + " SET NOT NULL")
	if err != nil {
		t.Fatal(err)
	}
	list := stmt.(*ast.AlterDomainStmt).Typname
	if len(list.Items) != pairs*2+1 {
		t.Fatalf("name parts = %d", len(list.Items))
	}
	for i, item := range list.Items {
		want := "a"
		if i == pairs*2 {
			want = "z"
		} else if i%2 == 1 {
			want = "b"
		}
		if item.(*ast.String).Str != want {
			t.Fatalf("name part %d = %q, want %q", i, item.(*ast.String).Str, want)
		}
	}
	if _, err := p.ParseOneStmt("ALTER DOMAIN " + name + ". SET NOT NULL"); err == nil {
		t.Fatal("unfinished qualified name accepted")
	}
	if _, err := p.ParseOneStmt("SELECT 1"); err != nil {
		t.Fatalf("parser could not be reused after an unfinished name: %v", err)
	}
	if list.Items[pairs*2].(*ast.String).Str != "z" {
		t.Fatal("parser reuse changed the retained name")
	}
}

func TestGrammarIdentifierKeywordClasses(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
		fail bool
	}{
		{"column_keyword", "SELECT between FROM t", false},
		{"function_keyword", "SELECT authorization(1)", false},
		{"column_as_function", "SELECT between(1)", true},
		{"function_as_column", "SELECT authorization FROM t", true},
		{"reserved_alias", "SELECT 1 AS select", false},
		{"reserved_column", "SELECT select FROM t", true},
		{"unreserved_name", "DROP TABLE if", false},
		{"column_keyword_name", "DROP TABLE between", false},
		{"quoted_function_keyword", `DROP TABLE "authorization"`, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := pgparser.New().ParseOneStmt(tc.sql)
			if (err != nil) != tc.fail {
				t.Fatalf("ParseOneStmt(%q) error = %v, want failure %v", tc.sql, err, tc.fail)
			}
		})
	}
}
