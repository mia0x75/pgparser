package parser

import (
	"github.com/mia0x75/pgparser/ast"
)

// makeIndexColNameList returns the index column names of a column list.
func makeIndexColNameList(l *ast.List) []*ast.IndexColName {
	if l == nil {
		return nil
	}
	result := make([]*ast.IndexColName, 0, len(l.Items))
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.String:
			result = append(result, &ast.IndexColName{
				Column: &ast.ColumnName{Name: v.Str},
				Length: -1,
			})
		case *ast.IndexElem:
			result = append(result, &ast.IndexColName{
				Column: &ast.ColumnName{Name: v.Name},
				Length: -1,
			})
		}
	}
	return result
}

// tableElements returns the columns and the constraints of a table element list.
func tableElements(l *ast.List) ([]*ast.ColumnDef, []*ast.Constraint, []*ast.TableLikeClause) {
	if l == nil {
		return nil, nil, nil
	}
	var cols []*ast.ColumnDef
	var constraints []*ast.Constraint
	var likes []*ast.TableLikeClause
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.ColumnDef:
			cols = append(cols, v)
		case *ast.Constraint:
			constraints = append(constraints, v)
		case *ast.TableLikeClause:
			likes = append(likes, v)
		}
	}
	return cols, constraints, likes
}
