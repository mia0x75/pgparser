package parser

import (
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
)

// Helper functions called from grammar actions

// setSyntaxSpan stamps a default production span without replacing a more
// precise span set by a grammar action.
func setSyntaxSpan(node ast.Node, span loc.Span) {
	if !ast.NodePresent(node) || !span.Valid() {
		return
	}
	if !node.Span().Valid() {
		node.SetSpan(span)
	}
}

func makeList(n ast.Node) *ast.List {
	if n == nil {
		return &ast.List{}
	}
	return &ast.List{Items: []ast.Node{n}}
}

func appendList(l *ast.List, n ast.Node) *ast.List {
	if l == nil {
		return makeList(n)
	}
	if n != nil {
		l.Items = append(l.Items, n)
	}
	return l
}

func prependList(n ast.Node, l *ast.List) *ast.List {
	if l == nil {
		return makeList(n)
	}
	if n != nil {
		l.Items = append([]ast.Node{n}, l.Items...)
	}
	return l
}

func makeList2(a ast.Node, b ast.Node) *ast.List {
	return &ast.List{Items: []ast.Node{a, b}}
}

func makeRangeVar(names *ast.List) ast.Node {
	rv := &ast.RangeVar{Inh: true, Relpersistence: 'p'}
	if names != nil && len(names.Items) > 0 {
		switch len(names.Items) {
		case 1:
			rv.Relname = names.Items[0].(*ast.String).Str
		case 2:
			rv.Schemaname = names.Items[0].(*ast.String).Str
			rv.Relname = names.Items[1].(*ast.String).Str
		case 3:
			rv.Catalogname = names.Items[0].(*ast.String).Str
			rv.Schemaname = names.Items[1].(*ast.String).Str
			rv.Relname = names.Items[2].(*ast.String).Str
		}
	}
	return rv
}

func concatLists(a, b *ast.List) *ast.List {
	if a == nil {
		return b
	}
	if b == nil {
		return a
	}
	result := &ast.List{Items: make([]ast.Node, 0, len(a.Items)+len(b.Items))}
	result.Items = append(result.Items, a.Items...)
	result.Items = append(result.Items, b.Items...)
	return result
}

// roleSpecOrNil safely casts a node to *ast.RoleSpec, returning nil if the node is nil.
func roleSpecOrNil(n ast.Node) *ast.RoleSpec {
	if n == nil {
		return nil
	}
	return n.(*ast.RoleSpec)
}

// makeRangeVarFromAnyName creates a RangeVar from a qualified name list (list of String nodes).
// It handles 1-part (name), 2-part (schema.name), and 3-part (catalog.schema.name) names.
func makeRangeVarFromAnyName(names *ast.List) *ast.RangeVar {
	rv := &ast.RangeVar{
		Inh:            true,
		Relpersistence: 'p',
		Location:       -1,
	}
	if names == nil {
		return rv
	}
	switch len(names.Items) {
	case 1:
		rv.Relname = names.Items[0].(*ast.String).Str
	case 2:
		rv.Schemaname = names.Items[0].(*ast.String).Str
		rv.Relname = names.Items[1].(*ast.String).Str
	case 3:
		rv.Catalogname = names.Items[0].(*ast.String).Str
		rv.Schemaname = names.Items[1].(*ast.String).Str
		rv.Relname = names.Items[2].(*ast.String).Str
	}
	return rv
}
