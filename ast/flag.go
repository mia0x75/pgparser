package ast

import pkast "github.com/mia0x75/parserkit/ast"

// HasAggFlag checks if the expr contains FlagHasAggregateFunc.
func HasAggFlag(expr ExprNode) bool {
	return ExprFlag(expr)&FlagHasAggregateFunc > 0
}

// HasWindowFlag checks if the expr contains FlagHasWindowFunc.
func HasWindowFlag(expr ExprNode) bool {
	return ExprFlag(expr)&FlagHasWindowFunc > 0
}

func expressionFlags(nodes ...Node) uint64 {
	var flag uint64
	for _, n := range nodes {
		if expr, ok := n.(ExprNode); ok && expr != nil {
			flag |= ExprFlag(expr)
		}
	}
	return flag
}

func functionOptionFlags(filter ExprNode, orderBy, withinGroup pkast.OrderByClauseNode) uint64 {
	var flag uint64
	if filter != nil {
		flag |= ExprFlag(filter)
	}
	for _, order := range []pkast.OrderByClauseNode{orderBy, withinGroup} {
		if nodePresent(order) && order.OrderByClauseCore() != nil {
			for _, item := range order.OrderByClauseCore().Items {
				if nodePresent(item) && item.OrderItemCore() != nil {
					core := item.OrderItemCore()
					flag |= ExprFlag(core.Expr)
				}
			}
		}
	}
	return flag
}
