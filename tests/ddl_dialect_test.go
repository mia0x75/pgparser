package parser_test

import (
	"errors"
	"strings"
	"testing"

	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func TestCreateAsInlineBranches(t *testing.T) {
	for _, tc := range []struct {
		name, sql   string
		ifNotExists bool
		temporary   bool
		persistence byte
		query       bool
		execute     string
	}{
		{name: "select", sql: "CREATE TABLE t AS SELECT 1", persistence: 'p', query: true},
		{name: "select if not exists", sql: "CREATE UNLOGGED TABLE IF NOT EXISTS t AS SELECT 1", ifNotExists: true, temporary: true, persistence: 'u', query: true},
		{name: "execute", sql: "CREATE TEMPORARY TABLE t AS EXECUTE q(1)", temporary: true, persistence: 't', execute: "execute"},
		{name: "execute if not exists", sql: "CREATE UNLOGGED TABLE IF NOT EXISTS t AS EXECUTE q(1)", ifNotExists: true, temporary: true, persistence: 'u', execute: "execute"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql).(*ast.CreateTableStmt)
			table := stmt.Table.(*ast.TableName)
			if stmt.IfNotExists != tc.ifNotExists || stmt.Temporary != tc.temporary || table.Relpersistence != tc.persistence {
				t.Fatalf("unexpected CTAS flags: %#v", stmt)
			}
			if (stmt.Query != nil) != tc.query || stmt.Execute != tc.execute {
				t.Fatalf("unexpected CTAS source: %#v", stmt)
			}
			if stmt.Columns != nil || stmt.Constraints != nil || stmt.Inherits != nil || stmt.ReferTable != nil {
				t.Fatalf("CTAS gained ordinary table fields: %#v", stmt)
			}
			if got, want := stmt.Span(), (loc.Span{Start: 0, End: loc.ByteOffset(len(tc.sql))}); got != want {
				t.Fatalf("CTAS span = %v, want %v", got, want)
			}
		})
	}
}

func TestCreateTablePilotPostgreSQL(t *testing.T) {
	p := parser.New()
	for _, tc := range []struct {
		name, sql string
		accept    bool
	}{
		{name: "schema definition", sql: "CREATE SCHEMA s CREATE TABLE t (id INT)", accept: true},
		{name: "schema query", sql: "CREATE SCHEMA s CREATE TABLE t AS SELECT 1"},
		{name: "explain definition", sql: "EXPLAIN CREATE TABLE t (id INT)", accept: true},
		{name: "explain query", sql: "EXPLAIN CREATE TABLE t AS SELECT 1", accept: true},
		{name: "typed partitioning", sql: "CREATE TABLE t OF typ PARTITION BY RANGE (id)", accept: true},
		{name: "typed tablespace", sql: "CREATE TABLE t OF typ TABLESPACE ts"},
		{name: "partition if not exists", sql: "CREATE TABLE IF NOT EXISTS t PARTITION OF p DEFAULT"},
		{name: "partition requires bound", sql: "CREATE TABLE t PARTITION OF p TABLESPACE ts"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := p.ParseOneStmt(tc.sql); (err == nil) != tc.accept {
				t.Fatalf("ParseOneStmt(%q) error = %v, want acceptance %v", tc.sql, err, tc.accept)
			}
		})
	}
	t.Run("ordinary and CTAS tail options", func(t *testing.T) {
		stmt := mustParseOne(t, "CREATE TEMPORARY TABLE t (id INT) INHERITS (p) ON COMMIT DROP").(*ast.CreateTableStmt)
		if len(stmt.Inherits) != 1 || len(stmt.Inherits[0].Name.Parts) != 1 ||
			stmt.Inherits[0].Name.Parts[0].Name != "p" || stmt.OnCommit != ast.ONCOMMIT_DROP {
			t.Fatalf("unexpected definition tail: %#v", stmt)
		}
		reparsed := mustParseOne(t, restoreString(t, stmt)).(*ast.CreateTableStmt)
		if len(reparsed.Inherits) != 1 || reparsed.OnCommit != ast.ONCOMMIT_DROP {
			t.Fatalf("definition tail changed after Restore: %#v", reparsed)
		}
		ctas := mustParseOne(t, "CREATE TEMPORARY TABLE t (x) ON COMMIT DROP AS SELECT 1").(*ast.CreateTableStmt)
		if ctas.OnCommit != ast.ONCOMMIT_NOOP || ctas.Query == nil {
			t.Fatalf("unexpected CTAS tail: %#v", ctas)
		}
	})
	t.Run("partition bound and storage tail", func(t *testing.T) {
		stmt := mustParseOne(t, "CREATE TABLE t PARTITION OF p DEFAULT USING heap TABLESPACE ts").(*ast.CreateTableStmt)
		if stmt.PartitionBound == nil || stmt.PartitionBound.BoundType != "DEFAULT" ||
			stmt.AccessMethod != "heap" || stmt.Tablespace.Name != "ts" {
			t.Fatalf("unexpected partition tail: %#v", stmt)
		}
	})
	t.Run("ordinary and CTAS persistence", func(t *testing.T) {
		ordinary := mustParseOne(t, "CREATE UNLOGGED TABLE IF NOT EXISTS t (id INT, LIKE src)").(*ast.CreateTableStmt)
		ctas := mustParseOne(t, "CREATE UNLOGGED TABLE t AS SELECT 1").(*ast.CreateTableStmt)
		if ordinary.Table.(*ast.TableName).Relpersistence != 'u' || ctas.Table.(*ast.TableName).Relpersistence != 'u' ||
			ordinary.Temporary || !ctas.Temporary || ctas.Query == nil {
			t.Fatalf("unexpected ordinary and CTAS persistence: %#v / %#v", ordinary, ctas)
		}
		if !ordinary.IfNotExists || len(ordinary.Columns) != 1 || len(ordinary.LikeClauses) != 1 || ordinary.ReferTable != nil {
			t.Fatalf("unexpected ordinary table definition: %#v", ordinary)
		}

		reparsed := mustParseOne(t, restoreString(t, ctas)).(*ast.CreateTableStmt)
		if !reparsed.Temporary || reparsed.Table.(*ast.TableName).Relpersistence != 'u' || reparsed.Query == nil {
			t.Fatalf("CTAS changed after Restore: %#v", reparsed)
		}
	})
	t.Run("execute and like restore classification", func(t *testing.T) {
		ctas := mustParseOne(t, "CREATE TABLE t AS EXECUTE q(1) WITH NO DATA").(*ast.CreateTableStmt)
		like := mustParseOne(t, "CREATE TABLE t (LIKE src INCLUDING DEFAULTS)").(*ast.CreateTableStmt)
		if ctas.Execute != "execute" || len(like.LikeClauses) != 1 || like.ReferTable != nil {
			t.Fatalf("unexpected execute and LIKE nodes: %#v / %#v", ctas, like)
		}

		for _, stmt := range []*ast.CreateTableStmt{ctas, like} {
			var out strings.Builder
			if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); !errors.Is(err, ast.ErrUnsupportedRestore) {
				t.Fatalf("unexpected Restore result: %v", err)
			}
		}
	})
	t.Run("qualified name spans and repeated parameters", func(t *testing.T) {
		stmt := mustParseOne(t, "CREATE TABLE s.表 (id INT)").(*ast.CreateTableStmt)
		table := stmt.Table.(*ast.TableName)
		if got, want := table.Name.Span, (loc.Span{Start: 13, End: 18}); got != want {
			t.Fatalf("qualified table span = %v, want %v", got, want)
		}
		ctas := mustParseOne(t, "CREATE TABLE s.表 AS SELECT $2, $1, $2").(*ast.CreateTableStmt)
		if got := ctas.Table.(*ast.TableName).Name.Span; got != (loc.Span{}) {
			t.Fatalf("qualified CTAS table span = %v, want the existing empty span", got)
		}
		fields := ctas.Query.(*ast.SelectStmt).Fields.Items
		want := []int{1, 0, 1}
		if len(fields) != len(want) {
			t.Fatalf("CTAS selected %d fields, want %d", len(fields), len(want))
		}
		for i, field := range fields {
			if param, ok := field.Expr.(*ast.ParamMarkerExpr); !ok || param.Index != want[i] {
				t.Errorf("field %d = %#v, want parameter index %d", i, field.Expr, want[i])
			}
		}
	})
	t.Run("materialized view remains separate", func(t *testing.T) {
		n := mustParseOne(t, "CREATE MATERIALIZED VIEW v AS SELECT 1 WITH NO DATA")
		if _, ok := n.(*ast.CreateTableAsStmt); !ok {
			t.Fatalf("materialized view = %T, want *ast.CreateTableAsStmt", n)
		}
	})
	t.Run("diagnostic and reuse", func(t *testing.T) {
		const sql = "SELECT 1; CREATE TABLE t (id INT,); SELECT 2"
		stmts, err := p.Parse(sql)
		parseErr, ok := errors.AsType[*parser.ParseError](err)
		const want = `syntax error at line 1 near "TABLE t (id INT,); SELECT 2" at byte 34`
		if stmts != nil || !ok || parseErr.Position != 34 || err.Error() != want {
			t.Fatalf("unexpected invalid batch result: %v, %v", stmts, err)
		}
		if got := parseErr.Diagnostic().Code; got != "42000" {
			t.Fatalf("invalid batch diagnostic code = %q, want 42000", got)
		}
		if _, err := p.ParseOneStmt("SELECT 1"); err != nil {
			t.Fatal(err)
		}
	})
}
