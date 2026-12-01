package parser_test

import (
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/pgparser/ast"
)

func TestParseSharedCreateTableCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE TABLE alignment_t (id INT NOT NULL, name VARCHAR(20))").(*ast.CreateTableStmt)
	if stmt.Table == nil || len(stmt.Columns) != 2 {
		t.Fatalf("CREATE TABLE core = %#v", stmt)
	}
	first := stmt.Columns[0].ColumnDefCore()
	if len(first.Name.Parts) != 1 || first.Name.Parts[0].Name != "id" || first.Type == nil {
		t.Fatalf("first column = %#v", first)
	}
	second := stmt.Columns[1].ColumnDefCore()
	if len(second.Name.Parts) != 1 || second.Name.Parts[0].Name != "name" || second.Type == nil {
		t.Fatalf("second column = %#v", second)
	}
}

func TestParseSharedCreateTableAsCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE TABLE alignment_t AS SELECT 1 AS id").(*ast.CreateTableStmt)
	if stmt.Table == nil || stmt.Query == nil {
		t.Fatalf("CREATE TABLE AS core = %#v", stmt)
	}
}

func TestParseSharedAlterTableAddColumnCore(t *testing.T) {
	stmt := mustParseOne(t, "ALTER TABLE alignment_t ADD COLUMN extra INT").(*ast.AlterTableStmt)
	if stmt.Table == nil || len(stmt.Specs) != 1 || len(stmt.Specs[0].NewColumns) != 1 {
		t.Fatalf("ALTER TABLE core = %#v", stmt)
	}
	column := stmt.Specs[0].NewColumns[0]
	core := column.ColumnDefCore()
	if len(core.Name.Parts) != 1 || core.Name.Parts[0].Name != "extra" || core.Type == nil {
		t.Fatalf("added column = %#v", column)
	}
}

func TestParseSharedTableConstraintCore(t *testing.T) {
	const sql = "CREATE TABLE align_child (id INT, parent_id INT, CONSTRAINT pk PRIMARY KEY (id), CONSTRAINT uq UNIQUE (parent_id), CONSTRAINT fk FOREIGN KEY (parent_id) REFERENCES align_parent (id) ON DELETE CASCADE, CONSTRAINT ck CHECK (id > 0))"
	stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
	if len(stmt.Constraints) != 4 {
		t.Fatalf("table constraints = %#v", stmt.Constraints)
	}
	wantTypes := []pkast.ConstraintKind{pkast.ConstraintKindPrimaryKey, pkast.ConstraintKindUnique, pkast.ConstraintKindForeignKey, pkast.ConstraintKindCheck}
	for i, want := range wantTypes {
		if stmt.Constraints[i].ConstraintKind() != want {
			t.Fatalf("constraint %d type = %v, want %v", i, stmt.Constraints[i].ConstraintKind(), want)
		}
	}
	if len(stmt.Constraints[0].ConstraintCore().Keys) != 1 || len(stmt.Constraints[1].ConstraintCore().Keys) != 1 {
		t.Fatalf("key constraints = %#v", stmt.Constraints[:2])
	}
	fk := stmt.Constraints[2]
	ref, ok := fk.ConstraintCore().Refer.(*ast.ReferenceDef)
	if !ok || ref.ReferenceDefCore() == nil || ref.OnDelete == nil || ref.OnDelete.ReferOpt != ast.ReferOptionCascade {
		t.Fatalf("foreign key reference = %#v", fk.ConstraintCore().Refer)
	}
	if stmt.Constraints[3].ConstraintCore().Expr == nil {
		t.Fatalf("check constraint = %#v", stmt.Constraints[3])
	}
}

func TestParseSharedCreateIndexCore(t *testing.T) {
	stmt := mustParseOne(t, "CREATE UNIQUE INDEX align_idx ON align_child (parent_id)").(*ast.CreateIndexStmt)
	if !stmt.Unique || len(stmt.IndexName.Parts) != 1 || stmt.IndexName.Parts[0].Name != "align_idx" ||
		stmt.Table == nil || len(stmt.IndexColNames) != 1 || len(stmt.IndexColNames[0].Column.Parts) != 1 || stmt.IndexColNames[0].Column.Parts[0].Name != "parent_id" {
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
