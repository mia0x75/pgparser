package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

type DataType struct {
	node
	Type TypeNode
}

func (n *DataType) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if !nodePresent(n.Type) || n.Type.TypeCore() == nil {
		return fmt.Errorf("data type is missing")
	}
	return n.Type.Restore(ctx)
}

func (n *DataType) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	updated, skip := v.Enter(n)
	outer, ok := updated.(*DataType)
	if !ok || outer == nil {
		return updated, false
	}
	if skip {
		return v.Leave(outer)
	}
	tp, ok := acceptTypeNode(v, outer.Type)
	if !ok {
		return outer, false
	}
	outer.Type = tp
	return v.Leave(outer)
}
