package parser

import (
	"math"

	"github.com/mia0x75/pgparser/ast"
)

// resourceGroupVCPU returns the vcpu ranges of a resource group option list.
func resourceGroupVCPU(l *ast.List) []*ast.ResourceGroupVCPU {
	if l == nil {
		return nil
	}
	var result []*ast.ResourceGroupVCPU
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok || def.Defname != "vcpu" {
			continue
		}
		switch v := def.Arg.(type) {
		case *ast.List:
			if len(v.Items) < 2 {
				continue
			}
			from, ok1 := v.Items[0].(ast.ExprNode)
			to, ok2 := v.Items[1].(ast.ExprNode)
			if !ok1 || !ok2 {
				continue
			}
			result = append(result, &ast.ResourceGroupVCPU{
				From: uint64(exprIntValue(from)),
				To:   uint64(exprIntValue(to)),
			})
		case ast.ExprNode:
			result = append(result, &ast.ResourceGroupVCPU{
				From: uint64(exprIntValue(v)),
				To:   uint64(exprIntValue(v)),
			})
		}
	}
	return result
}

// resourceGroupThreadPriority returns the thread priority of a resource group option list.
func resourceGroupThreadPriority(l *ast.List, lexer yyLexer) *int {
	if l == nil {
		return nil
	}
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok || def.Defname != "thread_priority" {
			continue
		}
		value, ok := def.Arg.(ast.ExprNode)
		if !ok {
			continue
		}
		n := exprIntValue(value)
		if n < math.MinInt || n > math.MaxInt {
			lexer.Error("thread priority is out of range")
			return nil
		}
		priority := int(n)
		return &priority
	}
	return nil
}

// resourceGroupState returns the state of a resource group option list.
func resourceGroupState(l *ast.List) int {
	if l == nil {
		return ast.ResourceGroupStateNone
	}
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok || def.Defname != "state" {
			continue
		}
		value, ok := def.Arg.(ast.ExprNode)
		if !ok {
			continue
		}
		if s, ok := value.(ast.ValueExpr); ok {
			if v, ok := s.GetValue().(string); ok && v == "disable" {
				return ast.ResourceGroupStateDisable
			}
		}
		return ast.ResourceGroupStateEnable
	}
	return ast.ResourceGroupStateNone
}
