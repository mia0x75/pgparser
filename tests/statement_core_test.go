package parser_test

import (
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

type statementWithClause struct{ pkast.BaseWithClause }

func (n *statementWithClause) Accept(v ast.Visitor) (ast.Node, bool) {
	entered, _ := v.Enter(n)
	return v.Leave(entered)
}

func (n *statementWithClause) Restore(ctx *format.RestoreCtx) error {
	return (&ast.WithClause{BaseWithClause: n.BaseWithClause}).Restore(ctx)
}

func TestStatementCoreNilReceivers(t *testing.T) {
	for _, tc := range []struct {
		name    string
		nilCore func() bool
	}{
		{"select", func() bool { return (*ast.SelectStmt)(nil).SelectStmtCore() == nil }},
		{"insert", func() bool { return (*ast.InsertStmt)(nil).InsertStmtCore() == nil }},
		{"update", func() bool { return (*ast.UpdateStmt)(nil).UpdateStmtCore() == nil }},
		{"delete", func() bool { return (*ast.DeleteStmt)(nil).DeleteStmtCore() == nil }},
	} {
		t.Run(tc.name, func(t *testing.T) {
			defer func() {
				if p := recover(); p != nil {
					t.Fatalf("nil statement core panicked: %v", p)
				}
			}()
			if !tc.nilCore() {
				t.Fatal("nil statement must return nil core")
			}
		})
	}
}

func TestParsedStatementsExposeSharedRoles(t *testing.T) {
	selectStmt, ok := mustParseOne(t, "SELECT a FROM t").(pkast.SelectStmtNode)
	if !ok || selectStmt.SelectStmtCore().Fields == nil || selectStmt.SelectStmtCore().From == nil {
		t.Fatalf("SELECT role = %#v", selectStmt)
	}
	selectStmt.SelectStmtCore().Distinct = true
	if got := restoreNode(t, selectStmt); !strings.HasPrefix(got, "SELECT DISTINCT ") {
		t.Fatalf("core mutation did not reach SELECT restore: %q", got)
	}
	insert, ok := mustParseOne(t, "INSERT INTO t (a) VALUES (1)").(pkast.InsertStmtNode)
	if !ok || insert.InsertStmtCore().Table == nil || len(insert.InsertStmtCore().Values) != 1 {
		t.Fatalf("INSERT role = %#v", insert)
	}
	update, ok := mustParseOne(t, "UPDATE t SET a = 1 WHERE a = 2").(pkast.UpdateStmtNode)
	if !ok || len(update.UpdateStmtCore().Assignments) != 1 || update.UpdateStmtCore().Where == nil {
		t.Fatalf("UPDATE role = %#v", update)
	}
	deleteStmt, ok := mustParseOne(t, "DELETE FROM t WHERE a = 2").(pkast.DeleteStmtNode)
	if !ok || deleteStmt.DeleteStmtCore().Table == nil || deleteStmt.DeleteStmtCore().Where == nil {
		t.Fatalf("DELETE role = %#v", deleteStmt)
	}
}

func TestSelectCoreWithIsLive(t *testing.T) {
	stmt, ok := mustParseOne(t, "WITH c AS (SELECT 1) SELECT * FROM c").(pkast.SelectStmtNode)
	if !ok || stmt.SelectStmtCore().With == nil || len(stmt.SelectStmtCore().With.WithClauseCore().CTEs) != 1 {
		t.Fatalf("shared SELECT core lost WITH: %#v", stmt)
	}
	stmt.SelectStmtCore().With = nil
	if got := restoreNode(t, stmt); strings.HasPrefix(got, "WITH ") {
		t.Fatalf("core WITH mutation did not reach outer restore: %q", got)
	}
}

func TestSelectWithAcceptsRoleReplacement(t *testing.T) {
	stmt := mustParseSelect(t, "WITH c AS (SELECT 1) SELECT * FROM c")
	original := stmt.With
	replacement := &statementWithClause{BaseWithClause: *original.WithClauseCore()}
	visited := false
	_, ok := stmt.Accept(&projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) { return n, false },
		leave: func(n ast.Node) (ast.Node, bool) {
			if n == original {
				visited = true
				return replacement, true
			}
			return n, true
		},
	})
	if !ok || !visited || stmt.SelectStmtCore().With != replacement {
		t.Fatal("visitor must retain a replacement implementing the shared WITH role")
	}
	if got := restoreNode(t, stmt); !strings.HasPrefix(got, "WITH ") {
		t.Fatalf("replacement WITH was not restored: %q", got)
	}
}

func TestSelectWithRejectsInvalidRole(t *testing.T) {
	for _, tc := range []struct {
		name        string
		replacement ast.Node
	}{
		{"nil", nil},
		{"typed nil", (*ast.WithClause)(nil)},
		{"wrong role", &ast.FieldList{}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseSelect(t, "WITH c AS (SELECT 1) SELECT * FROM c")
			original := stmt.With
			_, ok := stmt.Accept(&projectionVisitor{
				enter: func(n ast.Node) (ast.Node, bool) { return n, false },
				leave: func(n ast.Node) (ast.Node, bool) {
					if n == original {
						return tc.replacement, true
					}
					return n, true
				},
			})
			if ok || stmt.With != original {
				t.Fatal("invalid WITH replacement must stop without assignment")
			}
		})
	}
	stmt := mustParseSelect(t, "WITH c AS (SELECT 1) SELECT * FROM c")
	stmt.SelectStmtCore().With = (*ast.WithClause)(nil)
	if _, ok := stmt.Accept(&projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) { return n, false },
		leave: func(n ast.Node) (ast.Node, bool) { return n, true },
	}); ok {
		t.Fatal("typed-nil WITH must stop before child dispatch")
	}
	var out strings.Builder
	if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil || out.Len() != 0 {
		t.Fatalf("typed-nil WITH must fail before output: error=%v SQL=%q", err, out.String())
	}
}
