package parser

import (
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/pgparser/ast"
)

// makeIndexColNameList returns the index column names of a column list.
func makeIndexColNameList(l *ast.List) []pkast.IndexKeyPartNode {
	if l == nil {
		return nil
	}
	result := make([]pkast.IndexKeyPartNode, 0, len(l.Items))
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.String:
			result = append(result, &ast.IndexColName{
				BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: nameFromString(v.Str), PrefixLength: -1},
			})
		case *ast.IndexElem:
			result = append(result, &ast.IndexColName{
				BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: nameFromString(v.Name), PrefixLength: -1},
			})
		}
	}
	return result
}

// tableElements returns the columns and the constraints of a table element list.
func tableElements(l *ast.List) ([]pkast.ColumnDefNode, []pkast.ConstraintNode, []*ast.TableLikeClause) {
	if l == nil {
		return nil, nil, nil
	}
	var cols []pkast.ColumnDefNode
	var constraints []pkast.ConstraintNode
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
