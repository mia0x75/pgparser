package parser

import "github.com/mia0x75/pgparser/ast"

func makeIntConst(val int64) ast.ExprNode {
	return ast.NewValueExpr(val)
}

func makeStringConst(str string) ast.ExprNode {
	return ast.NewValueExpr(str)
}

func makeBoolAConst(val int64) ast.ExprNode {
	return ast.NewValueExpr(val != 0)
}

func makeNullAConst() ast.ExprNode {
	return ast.NewValueExpr(nil)
}

func asJsonOutput(n ast.Node) *ast.JsonOutput {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonOutput)
}

func asJsonFormat(n ast.Node) *ast.JsonFormat {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonFormat)
}

func asJsonBehavior(n ast.Node) *ast.JsonBehavior {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonBehavior)
}

func splitJsonBehaviorClause(n ast.Node) (*ast.JsonBehavior, *ast.JsonBehavior) {
	if n == nil {
		return nil, nil
	}
	list := n.(*ast.List)
	var onEmpty, onError *ast.JsonBehavior
	if list.Items[0] != nil {
		onEmpty = list.Items[0].(*ast.JsonBehavior)
	}
	if list.Items[1] != nil {
		onError = list.Items[1].(*ast.JsonBehavior)
	}
	return onEmpty, onError
}

func doNegateFloat(f *ast.Float) {
	if len(f.Fval) > 0 && f.Fval[0] == '-' {
		f.Fval = f.Fval[1:]
	} else {
		f.Fval = "-" + f.Fval
	}
}

// makeFuncName converts a function name string to a *ast.List of String ast.
// With one argument, creates an unqualified name.
// With two arguments, creates a schema-qualified name (e.g. "pg_catalog", "func").
func makeFuncName(parts ...string) *ast.List {
	items := make([]ast.Node, len(parts))
	for i, p := range parts {
		items[i] = &ast.String{Str: p}
	}
	return &ast.List{Items: items}
}
