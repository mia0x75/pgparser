package parser

import "github.com/mia0x75/pgparser/ast"

type createTableHead struct {
	table       *ast.TableName
	persistence byte
	temporary   bool
	ifNotExists bool
}

type createTableParts struct {
	query   ast.ResultSetNode
	execute string
}

func buildCreateTable(head createTableHead, parts createTableParts) *ast.CreateTableStmt {
	head.table.Relpersistence = head.persistence
	return &ast.CreateTableStmt{
		Temporary:   head.temporary,
		IfNotExists: head.ifNotExists,
		Table:       head.table,
		Select:      parts.query,
		Execute:     parts.execute,
	}
}
