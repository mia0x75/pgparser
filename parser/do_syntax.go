package parser

import (
	"github.com/mia0x75/pgparser/ast"
)

// doExprs returns the body expressions of a do statement.
func doExprs(l *ast.List) []ast.ExprNode {
	if l == nil {
		return nil
	}
	var result []ast.ExprNode
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok {
			continue
		}
		if def.Defname != "as" {
			continue
		}
		if s, ok := def.Arg.(*ast.String); ok {
			result = append(result, ast.NewValueExpr(s.Str))
		}
	}
	return result
}

// doLanguage returns the LANGUAGE option of a DO statement.
func doLanguage(l *ast.List) string {
	if l == nil {
		return ""
	}
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok || def.Defname != "language" {
			continue
		}
		if s, ok := def.Arg.(*ast.String); ok {
			return s.Str
		}
	}
	return ""
}
