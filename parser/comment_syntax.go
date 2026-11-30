package parser

import (
	"strconv"
	"strings"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

// commentNameParts returns the unquoted name parts of a commented object.
func commentNameParts(n ast.Node) []string {
	switch v := n.(type) {
	case *ast.List:
		parts := make([]string, 0, len(v.Items))
		for _, item := range v.Items {
			parts = append(parts, commentNameParts(item)...)
		}
		return parts
	case *ast.ColumnRef:
		return commentNameParts(v.Fields)
	case *ast.ColumnNameExpr:
		idents := v.Name.Parts
		// Keep the legacy COMMENT target without its catalog qualifier.
		if len(idents) == maxColumnRefParts {
			idents = idents[1:]
		}
		parts := make([]string, 0, len(idents))
		for _, part := range idents {
			parts = append(parts, part.Name)
		}
		return parts
	case *ast.String:
		return []string{v.Str}
	case *ast.TableName:
		parts := []string{}
		for _, part := range v.Name.Parts {
			parts = append(parts, part.Name)
		}
		return parts
	case *ast.Integer:
		return []string{strconv.FormatInt(v.Ival, 10)}
	case *ast.Float:
		return []string{v.Fval}
	case *ast.ObjectWithArgs:
		return commentNameParts(v.Objname)
	}
	return nil
}

// commentArgsSuffix returns the restored argument list of a routine reference.
func commentArgsSuffix(n ast.Node) string {
	obj, ok := n.(*ast.ObjectWithArgs)
	if !ok || obj.ArgsUnspecified {
		return ""
	}
	var sb strings.Builder
	ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, &sb)
	ctx.WritePlain("(")
	if obj.Objargs != nil {
		for i, arg := range obj.Objargs.Items {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if arg == nil {
				ctx.WriteKeyword("NONE")
			} else if err := arg.Restore(ctx); err != nil {
				return ""
			}
		}
	}
	ctx.WritePlain(")")
	return sb.String()
}

// commentNodeString rewrites a node as plain SQL, for the type parts of
// transform and cast comments.
func commentNodeString(n ast.Node) string {
	var sb strings.Builder
	if err := n.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sb)); err != nil {
		return ""
	}
	return sb.String()
}
