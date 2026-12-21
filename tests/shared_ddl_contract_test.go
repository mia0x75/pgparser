package parser_test

import (
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func TestParsedDDLExposesSharedStorage(t *testing.T) {
	node := mustParseOne(t, `CREATE TABLE t (id integer, parent integer, CONSTRAINT pk PRIMARY KEY (id), CONSTRAINT fk FOREIGN KEY (parent) REFERENCES p (id), CONSTRAINT ck CHECK (id > 0))`)
	stmt, ok := node.(interface {
		CreateTableStmtCore() *pkast.BaseCreateTableStmt
	})
	if !ok {
		t.Fatalf("CREATE TABLE has no shared role: %T", node)
	}
	core := stmt.CreateTableStmtCore()
	if len(core.Columns) != 2 || len(core.Constraints) != 3 {
		t.Fatalf("DDL core is incomplete: %#v", core)
	}
	column := core.Columns[0].ColumnDefCore()
	if column.Type == nil || len(column.Name.Parts) != 1 || column.Name.Parts[0].Name != "id" {
		t.Fatalf("column core = %#v", column)
	}
	column.Name.Parts[0] = lex.Ident{Name: "renamed"}
	primary := core.Constraints[0]
	if primary.ConstraintKind() != pkast.ConstraintKindPrimaryKey || len(primary.ConstraintCore().Keys) != 1 {
		t.Fatalf("primary key core = %#v", primary)
	}
	primary.ConstraintCore().Keys[0].IndexKeyPartCore().Column.Parts[0].Name = "renamed"
	ref := core.Constraints[1].ConstraintCore().Refer.ReferenceDefCore()
	if ref.Table == nil || len(ref.Columns) != 1 {
		t.Fatalf("reference core = %#v", ref)
	}
	ref.Table.TableRefCore().Name.Parts[0].Name = "other_parent"
	if core.Constraints[2].ConstraintKind() != pkast.ConstraintKindCheck || core.Constraints[2].ConstraintCore().Expr == nil {
		t.Fatal("CHECK expression is absent from shared core")
	}
	sql := restoreNode(t, node)
	if !strings.Contains(sql, `"renamed"`) || !strings.Contains(sql, `"other_parent"`) {
		t.Fatalf("shared mutations did not reach restoration: %s", sql)
	}
	if _, err := parser.New().ParseOneStmt(sql); err != nil {
		t.Fatal(err)
	}
}

type ddlRoleTable struct{ *ast.TableName }

func (n *ddlRoleTable) Accept(v ast.Visitor) (ast.Node, bool) {
	entered, _ := v.Enter(n)
	return v.Leave(entered)
}

type ddlRoleKey struct{ *ast.IndexColName }

func (n *ddlRoleKey) Accept(v ast.Visitor) (ast.Node, bool) {
	entered, _ := v.Enter(n)
	return v.Leave(entered)
}

func TestDDLVisitorAcceptsSharedRoles(t *testing.T) {
	stmt := mustParseOne(t, `CREATE TABLE t (x int, PRIMARY KEY (x))`).(*ast.CreateTableStmt)
	stmt.Table = &ddlRoleTable{stmt.Table.(*ast.TableName)}
	constraint := stmt.Constraints[0].(*ast.Constraint)
	constraint.Keys[0] = &ddlRoleKey{constraint.Keys[0].(*ast.IndexColName)}
	visitor := &projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) { return n, false },
		leave: func(n ast.Node) (ast.Node, bool) { return n, true },
	}
	if _, ok := stmt.Accept(visitor); !ok {
		t.Fatal("identity traversal rejected valid shared-role implementations")
	}
	if got := restoreNode(t, stmt); !strings.Contains(got, `PRIMARY KEY ("x")`) {
		t.Fatalf("shared-role children were not restored: %s", got)
	}
}

func TestDDLVisitorRejectsInvalidRoleChildren(t *testing.T) {
	for _, slot := range []struct {
		name string
		sql  string
		get  func(*ast.CreateTableStmt) ast.Node
		set  func(*ast.CreateTableStmt, ast.Node)
		nil  ast.Node
	}{
		{"table", `CREATE TABLE t (x int)`, func(s *ast.CreateTableStmt) ast.Node { return s.Table }, func(s *ast.CreateTableStmt, n ast.Node) { s.Table, _ = n.(pkast.TableRefNode) }, (*ast.TableName)(nil)},
		{"column", `CREATE TABLE t (x int)`, func(s *ast.CreateTableStmt) ast.Node { return s.Columns[0] }, func(s *ast.CreateTableStmt, n ast.Node) { s.Columns[0], _ = n.(pkast.ColumnDefNode) }, (*ast.ColumnDef)(nil)},
		{"constraint", `CREATE TABLE t (x int, PRIMARY KEY (x))`, func(s *ast.CreateTableStmt) ast.Node { return s.Constraints[0] }, func(s *ast.CreateTableStmt, n ast.Node) { s.Constraints[0], _ = n.(pkast.ConstraintNode) }, (*ast.Constraint)(nil)},
		{"key", `CREATE TABLE t (x int, PRIMARY KEY (x))`, func(s *ast.CreateTableStmt) ast.Node { return s.Constraints[0].ConstraintCore().Keys[0] }, func(s *ast.CreateTableStmt, n ast.Node) {
			s.Constraints[0].ConstraintCore().Keys[0], _ = n.(pkast.IndexKeyPartNode)
		}, (*ast.IndexColName)(nil)},
		{"reference", `CREATE TABLE t (x int, FOREIGN KEY (x) REFERENCES p (x))`, func(s *ast.CreateTableStmt) ast.Node { return s.Constraints[0].ConstraintCore().Refer }, func(s *ast.CreateTableStmt, n ast.Node) {
			s.Constraints[0].ConstraintCore().Refer, _ = n.(pkast.ReferenceDefNode)
		}, (*ast.ReferenceDef)(nil)},
		{"query", `CREATE TABLE t AS SELECT 1`, func(s *ast.CreateTableStmt) ast.Node { return s.Query }, func(s *ast.CreateTableStmt, n ast.Node) { s.Query, _ = n.(pkast.QueryNode) }, (*ast.SelectStmt)(nil)},
		{"type", `CREATE TABLE t (x int)`, func(s *ast.CreateTableStmt) ast.Node { return s.Columns[0].ColumnDefCore().Type }, func(s *ast.CreateTableStmt, n ast.Node) { s.Columns[0].ColumnDefCore().Type, _ = n.(pkast.TypeNode) }, (*ast.SyntaxTypeName)(nil)},
	} {
		t.Run(slot.name, func(t *testing.T) {
			for _, replacement := range []struct {
				name string
				node ast.Node
			}{{"nil", nil}, {"typed nil", slot.nil}, {"wrong role", &ast.FieldList{}}} {
				t.Run(replacement.name, func(t *testing.T) {
					defer func() {
						if p := recover(); p != nil {
							t.Errorf("invalid replacement panicked: %v", p)
						}
					}()
					stmt := mustParseOne(t, slot.sql).(*ast.CreateTableStmt)
					original := slot.get(stmt)
					_, ok := stmt.Accept(&projectionVisitor{
						enter: func(n ast.Node) (ast.Node, bool) { return n, false },
						leave: func(n ast.Node) (ast.Node, bool) {
							if n == original {
								return replacement.node, true
							}
							return n, true
						},
					})
					if ok || slot.get(stmt) != original {
						t.Fatal("invalid role replacement must stop without assignment")
					}
				})
			}
			t.Run("incoming typed nil", func(t *testing.T) {
				defer func() {
					if p := recover(); p != nil {
						t.Errorf("incoming typed nil panicked: %v", p)
					}
				}()
				stmt := mustParseOne(t, slot.sql).(*ast.CreateTableStmt)
				slot.set(stmt, slot.nil)
				if _, ok := stmt.Accept(&projectionVisitor{
					enter: func(n ast.Node) (ast.Node, bool) { return n, false },
					leave: func(n ast.Node) (ast.Node, bool) { return n, true },
				}); ok {
					t.Fatal("incoming typed nil must stop before child dispatch")
				}
				var out strings.Builder
				if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil {
					t.Fatal("incoming typed nil must fail restoration")
				}
			})
		})
	}
}

func TestDDLSharedFlagsAndMetadataAreLive(t *testing.T) {
	t.Run("table flags", func(t *testing.T) {
		stmt := mustParseOne(t, `CREATE TEMP TABLE IF NOT EXISTS t (x int)`).(*ast.CreateTableStmt)
		core := stmt.CreateTableStmtCore()
		if !core.Temporary || !core.IfNotExists {
			t.Fatalf("parsed flags are absent from shared storage: %#v", core)
		}
		core.Temporary, core.IfNotExists = false, false
		if got := restoreNode(t, stmt); strings.Contains(got, "TEMPORARY") || strings.Contains(got, "IF NOT EXISTS") {
			t.Fatalf("shared table flags do not control Restore: %s", got)
		}
	})
	t.Run("index direction", func(t *testing.T) {
		stmt := mustParseOne(t, `CREATE INDEX i ON t (x DESC)`).(*ast.CreateIndexStmt)
		core := stmt.IndexColNames[0].IndexKeyPartCore()
		if !core.Desc {
			t.Fatal("parsed DESC is absent from shared index storage")
		}
		core.Desc = false
		if got := restoreNode(t, stmt); strings.Contains(got, "DESC") {
			t.Fatalf("shared index direction does not control Restore: %s", got)
		}
	})
	t.Run("metadata", func(t *testing.T) {
		stmt := mustParseOne(t, `CREATE TABLE t (x int, CONSTRAINT p PRIMARY KEY (x))`).(*ast.CreateTableStmt)
		for _, pair := range []struct {
			outer pkast.Node
			core  *pkast.BaseNode
		}{
			{stmt, &stmt.CreateTableStmtCore().BaseNode},
			{stmt.Columns[0], &stmt.Columns[0].ColumnDefCore().BaseNode},
			{stmt.Constraints[0], &stmt.Constraints[0].ConstraintCore().BaseNode},
		} {
			if !pair.outer.Span().Valid() || pair.core.Span() != pair.outer.Span() {
				t.Errorf("%T has split span storage: outer=%v shared=%v", pair.outer, pair.outer.Span(), pair.core.Span())
			}
			pair.core.SetText("live metadata")
			if pair.outer.Text() != "live metadata" {
				t.Errorf("%T has split text storage", pair.outer)
			}
		}
	})
}
