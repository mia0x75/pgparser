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

func TestParseSharedCreateTableCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE TABLE alignment_t (id INT NOT NULL, name VARCHAR(20))").(*ast.CreateTableStmt)
	if stmt.Table == nil || len(stmt.Cols) != 2 {
		t.Fatalf("CREATE TABLE core = %#v", stmt)
	}
	if stmt.Cols[0].Name == nil || stmt.Cols[0].Name.Name != "id" || stmt.Cols[0].Tp == nil {
		t.Fatalf("first column = %#v", stmt.Cols[0])
	}
	if stmt.Cols[1].Name == nil || stmt.Cols[1].Name.Name != "name" || stmt.Cols[1].Tp == nil {
		t.Fatalf("second column = %#v", stmt.Cols[1])
	}
}

func TestParseSharedCreateTableAsCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE TABLE alignment_t AS SELECT 1 AS id").(*ast.CreateTableStmt)
	if stmt.Table == nil || stmt.Select == nil {
		t.Fatalf("CREATE TABLE AS core = %#v", stmt)
	}
}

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
			if stmt.IfNotExists != tc.ifNotExists || stmt.Temporary != tc.temporary || stmt.Table.Relpersistence != tc.persistence {
				t.Fatalf("unexpected CTAS flags: %#v", stmt)
			}
			if (stmt.Select != nil) != tc.query || stmt.Execute != tc.execute {
				t.Fatalf("unexpected CTAS source: %#v", stmt)
			}
			if stmt.Cols != nil || stmt.Constraints != nil || stmt.Inherits != nil || stmt.ReferTable != nil {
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
		if ctas.OnCommit != ast.ONCOMMIT_NOOP || ctas.Select == nil {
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
		if ordinary.Table.Relpersistence != 'u' || ctas.Table.Relpersistence != 'u' ||
			ordinary.Temporary || !ctas.Temporary || ctas.Select == nil {
			t.Fatalf("unexpected ordinary and CTAS persistence: %#v / %#v", ordinary, ctas)
		}
		if !ordinary.IfNotExists || len(ordinary.Cols) != 1 || len(ordinary.LikeClauses) != 1 || ordinary.ReferTable != nil {
			t.Fatalf("unexpected ordinary table definition: %#v", ordinary)
		}

		reparsed := mustParseOne(t, restoreString(t, ctas)).(*ast.CreateTableStmt)
		if !reparsed.Temporary || reparsed.Table.Relpersistence != 'u' || reparsed.Select == nil {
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
		if got, want := stmt.Table.Name.Span, (loc.Span{Start: 13, End: 18}); got != want {
			t.Fatalf("qualified table span = %v, want %v", got, want)
		}
		ctas := mustParseOne(t, "CREATE TABLE s.表 AS SELECT $2, $1, $2").(*ast.CreateTableStmt)
		if got := ctas.Table.Name.Span; got != (loc.Span{}) {
			t.Fatalf("qualified CTAS table span = %v, want the existing empty span", got)
		}
		fields := ctas.Select.(*ast.SelectStmt).Fields.Items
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

func TestParseSharedAlterTableAddColumnCore(t *testing.T) {
	stmt := mustParseOne(t, "ALTER TABLE alignment_t ADD COLUMN extra INT").(*ast.AlterTableStmt)
	if stmt.Table == nil || len(stmt.Specs) != 1 || len(stmt.Specs[0].NewColumns) != 1 {
		t.Fatalf("ALTER TABLE core = %#v", stmt)
	}
	column := stmt.Specs[0].NewColumns[0]
	if column.Name == nil || column.Name.Name != "extra" || column.Tp == nil {
		t.Fatalf("added column = %#v", column)
	}
}

func TestParseSharedTableConstraintCore(t *testing.T) {
	const sql = "CREATE TABLE align_child (id INT, parent_id INT, CONSTRAINT pk PRIMARY KEY (id), CONSTRAINT uq UNIQUE (parent_id), CONSTRAINT fk FOREIGN KEY (parent_id) REFERENCES align_parent (id) ON DELETE CASCADE, CONSTRAINT ck CHECK (id > 0))"
	stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
	if len(stmt.Constraints) != 4 {
		t.Fatalf("table constraints = %#v", stmt.Constraints)
	}
	wantTypes := []ast.ConstraintType{ast.ConstraintPrimaryKey, ast.ConstraintUniq, ast.ConstraintForeignKey, ast.ConstraintCheck}
	for i, want := range wantTypes {
		if stmt.Constraints[i].Tp != want {
			t.Fatalf("constraint %d type = %v, want %v", i, stmt.Constraints[i].Tp, want)
		}
	}
	if len(stmt.Constraints[0].Keys) != 1 || len(stmt.Constraints[1].Keys) != 1 {
		t.Fatalf("key constraints = %#v", stmt.Constraints[:2])
	}
	fk := stmt.Constraints[2]
	if fk.Refer == nil || fk.Refer.OnDelete == nil || fk.Refer.OnDelete.ReferOpt != ast.ReferOptionCascade {
		t.Fatalf("foreign key reference = %#v", fk.Refer)
	}
	if stmt.Constraints[3].Expr == nil {
		t.Fatalf("check constraint = %#v", stmt.Constraints[3])
	}
}

func TestParseSharedCreateIndexCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE UNIQUE INDEX align_idx ON align_child (parent_id)").(*ast.CreateIndexStmt)
	if !stmt.Unique || len(stmt.IndexName.Parts) != 1 || stmt.IndexName.Parts[0].Name != "align_idx" ||
		stmt.Table == nil || len(stmt.IndexColNames) != 1 || stmt.IndexColNames[0].Column == nil || stmt.IndexColNames[0].Column.Name != "parent_id" {
		t.Fatalf("CREATE INDEX core = %#v", stmt)
	}
}

func TestParseSharedCreateDatabaseCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE DATABASE IF NOT EXISTS alignment_db").(*ast.CreateDatabaseStmt)
	if !stmt.IfNotExists || stmt.Name.Name != "alignment_db" {
		t.Fatalf("CREATE DATABASE core = %#v", stmt)
	}
}

func TestParseSharedCreateViewCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE VIEW alignment_view AS SELECT 1 AS id").(*ast.CreateViewStmt)
	_, isSelect := stmt.Select.(*ast.SelectStmt)
	if stmt.ViewName == nil || stmt.Select == nil || len(stmt.ViewName.TableRefCore().Name.Parts) != 1 ||
		stmt.ViewName.TableRefCore().Name.Parts[0].Name != "alignment_view" || !isSelect {
		t.Fatalf("CREATE VIEW core = %#v", stmt)
	}
}

func TestParseSharedCreateSequenceCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE SEQUENCE alignment_seq START WITH 1 INCREMENT BY 2").(*ast.CreateSequenceStmt)
	if stmt.Name == nil || len(stmt.Name.TableRefCore().Name.Parts) != 1 ||
		stmt.Name.TableRefCore().Name.Parts[0].Name != "alignment_seq" || stmt.Options == nil || len(stmt.Options.Items) != 2 {
		t.Fatalf("CREATE SEQUENCE core = %#v", stmt)
	}
}

func TestParseSharedCreateFunctionCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE FUNCTION alignment_fn() RETURNS INT RETURN 1").(*ast.CreateFunctionStmt)
	if stmt.Name == nil || len(stmt.Name.TableRefCore().Name.Parts) != 1 ||
		stmt.Name.TableRefCore().Name.Parts[0].Name != "alignment_fn" || stmt.Returns == nil || stmt.Body == nil {
		t.Fatalf("CREATE FUNCTION core = %#v", stmt)
	}
}
