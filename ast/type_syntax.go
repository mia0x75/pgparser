package ast

import (
	"fmt"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/types"
)

// SyntaxTypeName owns written syntax; FieldType retains dialect metadata only.
type SyntaxTypeName struct {
	pkast.BaseTypeName
	FieldType            *types.FieldType
	SetOf                bool
	PercentType          bool
	IntervalFields       string
	ModifiersAfterFields bool
}

func (n *SyntaxTypeName) TypeCore() *pkast.BaseTypeName {
	if n == nil {
		return nil
	}
	return &n.BaseTypeName
}

func (n *SyntaxTypeName) validate() error {
	if n == nil {
		return fmt.Errorf("type name is nil")
	}
	if (len(n.Name.Parts) == 0) == (len(n.Keywords) == 0) {
		return fmt.Errorf("type requires either a name or keywords")
	}
	for i, expr := range n.Modifiers {
		if !nodePresent(expr) {
			return fmt.Errorf("type modifier %d is nil", i)
		}
	}
	for i, bound := range n.ArrayBounds {
		if bound.Size != nil && !nodePresent(bound.Size) {
			return fmt.Errorf("type array bound %d has a nil size", i)
		}
	}
	return nil
}

func (n *SyntaxTypeName) Restore(ctx *format.RestoreCtx) error {
	if err := n.validate(); err != nil {
		return err
	}
	if n.SetOf {
		ctx.WriteKeyword("SETOF ")
	}
	if len(n.Keywords) != 0 {
		ctx.WriteKeyword(strings.Join(n.Keywords, " "))
	} else if err := restoreQualifiedName(ctx, n.Name); err != nil {
		return err
	}
	if n.PercentType {
		ctx.WriteKeyword("%TYPE")
	}
	if n.ModifiersAfterFields && n.IntervalFields != "" {
		ctx.WriteKeyword(" " + n.IntervalFields)
	}
	if len(n.Modifiers) != 0 {
		ctx.WritePlain("(")
		for i, expr := range n.Modifiers {
			if i != 0 {
				ctx.WritePlain(", ")
			}
			if err := expr.Restore(ctx); err != nil {
				return fmt.Errorf("type modifier %d: %w", i, err)
			}
		}
		ctx.WritePlain(")")
	}
	if !n.ModifiersAfterFields && n.IntervalFields != "" {
		ctx.WriteKeyword(" " + n.IntervalFields)
	}
	for i, bound := range n.ArrayBounds {
		ctx.WritePlain("[")
		if bound.Size != nil {
			if err := bound.Size.Restore(ctx); err != nil {
				return fmt.Errorf("type array bound %d: %w", i, err)
			}
		}
		ctx.WritePlain("]")
	}
	return ctx.Err()
}

func (n *SyntaxTypeName) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	entered, skip := v.Enter(n)
	outer, ok := entered.(*SyntaxTypeName)
	if !ok || outer == nil {
		return entered, false
	}
	if skip {
		return v.Leave(outer)
	}
	if outer.validate() != nil {
		return outer, false
	}
	for i, expr := range outer.Modifiers {
		updated, ok := expr.Accept(v)
		if !ok {
			return outer, false
		}
		replacement, ok := updated.(ExprNode)
		if !ok || !nodePresent(replacement) {
			return outer, false
		}
		outer.Modifiers[i] = replacement
	}
	for i, bound := range outer.ArrayBounds {
		if bound.Size == nil {
			continue
		}
		updated, ok := bound.Size.Accept(v)
		if !ok {
			return outer, false
		}
		replacement, ok := updated.(ExprNode)
		if !ok || !nodePresent(replacement) {
			return outer, false
		}
		outer.ArrayBounds[i].Size = replacement
	}
	return v.Leave(outer)
}

func acceptTypeNode(v Visitor, n TypeNode) (TypeNode, bool) {
	if !nodePresent(n) || n.TypeCore() == nil {
		return n, false
	}
	updated, ok := n.Accept(v)
	if !ok {
		return n, false
	}
	replacement, ok := updated.(TypeNode)
	if !ok || !nodePresent(replacement) || replacement.TypeCore() == nil {
		return n, false
	}
	return replacement, true
}

// NewSyntaxTypeName initializes canonical syntax; parser reductions retain the
// original identifiers, expression trees, and bounds before metadata conversion.
func NewSyntaxTypeName(tp *types.FieldType) *SyntaxTypeName {
	n := &SyntaxTypeName{FieldType: tp}
	if tp == nil {
		return n
	}
	n.SetOf, n.PercentType = tp.PGSetOf, tp.PGPercentType
	for _, part := range tp.PGName {
		n.Name.Parts = append(n.Name.Parts, lex.Ident{Name: part, Span: loc.InvalidSpan()})
	}
	n.Name.Span = loc.InvalidSpan()
	if len(tp.PGName) == 1 && tp.PGName[0] == "interval" {
		n.Name.Parts = nil
		n.Keywords = []string{"INTERVAL"}
	}
	for _, mod := range tp.PGModifiers {
		n.Modifiers = append(n.Modifiers, &LiteralExpr{BaseLiteralExpr: pkast.BaseLiteralExpr{Kind: pkast.LiteralInteger, Raw: mod, Value: mod}})
	}
	for _, size := range tp.PGArrayBounds {
		bound := pkast.ArrayBound{Span: loc.InvalidSpan()}
		if size >= 0 {
			bound.Size = NewValueExpr(size)
		}
		n.ArrayBounds = append(n.ArrayBounds, bound)
	}
	return n
}

var _ TypeNode = (*SyntaxTypeName)(nil)
