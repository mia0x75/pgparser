package parser

import (
	"github.com/mia0x75/pgparser/ast"
)

// mergeWhenClauses returns the when clauses of a merge statement.
func mergeWhenClauses(l *ast.List) []*ast.MergeWhenClause {
	if l == nil {
		return nil
	}
	var result []*ast.MergeWhenClause
	for _, item := range l.Items {
		if when, ok := item.(*ast.MergeWhenClause); ok {
			result = append(result, when)
		}
	}
	return result
}

// alterTableSpecs returns the alter table specs of a command list.
func alterTableSpecs(l *ast.List) []*ast.AlterTableSpec {
	if l == nil {
		return nil
	}
	var result []*ast.AlterTableSpec
	for _, item := range l.Items {
		if spec, ok := item.(*ast.AlterTableSpec); ok {
			result = append(result, spec)
		}
	}
	return result
}

// commentPtr returns the pointer of a comment text.
func commentPtr(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}

// exprList1 returns the list of a single expression.
func exprList1(e ast.ExprNode) *ast.List {
	if e == nil {
		return nil
	}
	return &ast.List{Items: []ast.Node{e}}
}

// exprList returns the list of the given expressions.
func exprList(exprs []ast.ExprNode) *ast.List {
	if exprs == nil {
		return nil
	}
	items := make([]ast.Node, 0, len(exprs))
	for _, e := range exprs {
		items = append(items, e)
	}
	return &ast.List{Items: items}
}

// defElems returns the definition elements of a list.
func defElems(l *ast.List) []*ast.DefElem {
	if l == nil {
		return nil
	}
	var result []*ast.DefElem
	for _, item := range l.Items {
		if def, ok := item.(*ast.DefElem); ok {
			result = append(result, def)
		}
	}
	return result
}

// nodeList returns the list of nodes of an expression list or a node list.
func nodeList(v any) *ast.List {
	switch x := v.(type) {
	case []ast.ExprNode:
		return exprList(x)
	case *ast.List:
		return x
	case ast.Node:
		return &ast.List{Items: []ast.Node{x}}
	}
	return nil
}

// jsonValueType returns the JSON value type of a JSON type code.
func jsonValueType(code int64) ast.JsonValueType {
	return ast.JsonValueType(code)
}

// databaseOptions returns the options of a database option list.
func databaseOptions(l *ast.List) []*ast.DatabaseOption {
	return defElemsToDatabaseOptions(l)
}

// indexIncludeNames returns the column names of an index include list.
func indexIncludeNames(l *ast.List) []*ast.ColumnName {
	if l == nil {
		return nil
	}
	var result []*ast.ColumnName
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.IndexElem:
			result = append(result, &ast.ColumnName{Name: v.Name})
		case *ast.String:
			result = append(result, &ast.ColumnName{Name: v.Str})
		}
	}
	return result
}

// serverOptions returns the server options of a generic option list.
func serverOptions(l *ast.List) []*ast.ServerOption {
	if l == nil {
		return nil
	}
	var result []*ast.ServerOption
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok {
			continue
		}
		opt := &ast.ServerOption{Name: def.Defname}
		if s, ok := def.Arg.(*ast.String); ok {
			opt.Value = s.Str
		}
		result = append(result, opt)
	}
	return result
}
