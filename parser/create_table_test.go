package parser

import (
	"testing"

	"github.com/mia0x75/pgparser/ast"
)

func TestBuildCreateTable(t *testing.T) {
	ctas := createTableHead{table: &ast.TableName{}, persistence: 'u', temporary: true}
	query := &ast.SelectStmt{}
	stmt := buildCreateTable(ctas, createTableParts{query: query})
	if stmt.Table != ctas.table || stmt.Table.Relpersistence != 'u' || !stmt.Temporary || stmt.Select != query {
		t.Fatalf("unexpected CTAS: %#v", stmt)
	}
	if stmt.Span().Valid() {
		t.Fatalf("constructor set a span: %v", stmt.Span())
	}
}
