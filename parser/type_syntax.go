package parser

import (
	"fmt"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

// typeNameNode returns the node of a field type.
func typeNameNode(tp ast.TypeNode) ast.Node {
	return tp
}

// typeNameFromList returns the field type of a name list.
func typeNameFromList(l *ast.List) *ast.SyntaxTypeName {
	if l == nil {
		return newDataType("text", -1, -1)
	}
	var parts []string
	for _, item := range l.Items {
		if s, ok := item.(*ast.String); ok {
			parts = append(parts, s.Str)
		}
	}
	tp := newDataType(strings.Join(parts, "."), -1, -1)
	tp.FieldType.PGName = parts
	tp.Name = nameFromParts(parts...)
	return tp
}

// collationName returns the name of a collation clause.
func collationName(n ast.Node) string {
	if n == nil {
		return ""
	}
	list, ok := n.(*ast.List)
	if !ok {
		return ""
	}
	var parts []string
	for _, item := range list.Items {
		s, ok := item.(*ast.String)
		if !ok {
			continue
		}
		parts = append(parts, s.Str)
	}
	return strings.Join(parts, ".")
}

func setTypeModifiers(tp *ast.SyntaxTypeName, mods []ast.ExprNode) error {
	tp.Modifiers = mods
	tp.FieldType.PGModifiers = nil
	for _, mod := range mods {
		var out strings.Builder
		if err := mod.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err != nil {
			return err
		}
		tp.FieldType.PGModifiers = append(tp.FieldType.PGModifiers, out.String())
	}
	return nil
}

func setIntervalFields(tp *ast.SyntaxTypeName, fields *ast.List) {
	if fields == nil || len(fields.Items) == 0 {
		return
	}
	value, ok := fields.Items[0].(ast.ValueExpr)
	if !ok {
		return
	}
	mask, ok := value.GetValue().(int64)
	if !ok {
		return
	}
	units := []struct {
		mask int64
		name string
	}{
		{int64(ast.INTERVAL_MASK_YEAR), "YEAR"}, {int64(ast.INTERVAL_MASK_MONTH), "MONTH"},
		{int64(ast.INTERVAL_MASK_DAY), "DAY"}, {int64(ast.INTERVAL_MASK_HOUR), "HOUR"},
		{int64(ast.INTERVAL_MASK_MINUTE), "MINUTE"}, {int64(ast.INTERVAL_MASK_SECOND), "SECOND"},
	}
	var first, last string
	for _, unit := range units {
		if mask&unit.mask != 0 {
			if first == "" {
				first = unit.name
			}
			last = unit.name
		}
	}
	tp.FieldType.PGInterval = first
	if first != last {
		tp.FieldType.PGInterval += " TO " + last
	}
	tp.IntervalFields = tp.FieldType.PGInterval
	if len(fields.Items) > 1 {
		if precision, ok := fields.Items[1].(ast.ValueExpr); ok {
			tp.FieldType.PGInterval += fmt.Sprintf("(%v)", precision.GetValue())
			tp.Modifiers = []ast.ExprNode{precision}
			tp.ModifiersAfterFields = true
		}
	}
}

func setTypeSyntax(l yyLexer, tp *ast.SyntaxTypeName, span, nameSpan loc.Span) {
	if tp == nil {
		return
	}
	tp.SetSpan(span)
	if len(tp.Name.Parts) == 1 && !tp.Name.Parts[0].Span.Valid() {
		tp.Name = syntaxName(syntaxIdent(l, tp.Name.Parts[0].Name, nameSpan))
	}
}

func syntaxArrayBound(l yyLexer, size int64, span, sizeSpan loc.Span) pkast.ArrayBound {
	bound := pkast.ArrayBound{Span: span}
	if size >= 0 {
		bound.Size = syntaxLiteral(l, pkast.LiteralInteger, fmt.Sprint(size), sizeSpan)
	}
	return bound
}

func arrayBounds(syntax []pkast.ArrayBound) []int64 {
	if syntax == nil {
		return nil
	}
	bounds := make([]int64, 0, len(syntax))
	for _, bound := range syntax {
		size := int64(-1)
		if value, ok := bound.Size.(*ast.LiteralExpr); ok {
			_, _ = fmt.Sscan(value.Value, &size)
		}
		bounds = append(bounds, size)
	}
	return bounds
}
