package parser

import (
	"math"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/opcode"
)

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

func buildBinaryExpr(op opcode.Op, left, right ast.ExprNode, productionSpan loc.Span) *ast.BinaryOperationExpr {
	expr := &ast.BinaryOperationExpr{BaseBinaryExpr: pkast.BaseBinaryExpr{
		Op:    pkast.Operator(op),
		Left:  left,
		Right: right,
	}}
	expr.SetSpan(productionSpan)
	return expr
}

func buildQualifiedOperatorExpr(name string, left, right ast.ExprNode) ast.ExprNode {
	switch name {
	case "~~":
		return &ast.PatternLikeExpr{Expr: left, Pattern: right}
	case "!~~":
		return &ast.PatternLikeExpr{Expr: left, Pattern: right, Not: true}
	case "~~*":
		return &ast.PatternLikeExpr{Expr: left, Pattern: right, ILike: true}
	case "!~~*":
		return &ast.PatternLikeExpr{Expr: left, Pattern: right, Not: true, ILike: true}
	default:
		return &ast.BinaryOperationExpr{OpName: name, BaseBinaryExpr: pkast.BaseBinaryExpr{Left: left, Right: right}}
	}
}

func buildNormalizedExpr(operand ast.ExprNode, form string, productionSpan loc.Span) *ast.FuncCallExpr {
	args := []ast.ExprNode{operand, ast.NewValueExpr(form)}
	expr := &ast.FuncCallExpr{BaseCallExpr: pkast.BaseCallExpr{
		Name: ast.QualifiedName{Parts: []lex.Ident{{Name: "pg_catalog"}, {Name: "is_normalized"}}},
		Args: args,
	}}
	setSyntaxSpan(expr, productionSpan)
	return expr
}

func buildParenthesizedExpr(operand ast.ExprNode, indirection *ast.List, parenthesesSpan, productionSpan loc.Span) ast.ExprNode {
	paren := &ast.ParenthesesExpr{Expr: operand}
	paren.SetSpan(parenthesesSpan)
	result := withIndirection(paren, indirection)
	setSyntaxSpan(result, productionSpan)
	return result
}

func buildNumericOnlyFloat(value string, negate bool, productionSpan loc.Span) *ast.Float {
	f := &ast.Float{Fval: value}
	if negate {
		doNegateFloat(f)
	}
	setSyntaxSpan(f, productionSpan)
	return f
}

func buildSQLValueFunction(yylex yyLexer, op ast.SVFOp, typmod int64, productionSpan loc.Span) *ast.SQLValueFunction {
	if typmod > math.MaxInt32 {
		yylex.Error("time precision is out of range")
		typmod = math.MaxInt32
	}
	value := &ast.SQLValueFunction{Op: op, Typmod: int32(typmod), Location: -1}
	setSyntaxSpan(value, productionSpan)
	return value
}

func buildCollationForExpr(expr ast.ExprNode, productionSpan loc.Span) *ast.FuncCall {
	call := &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "pg_collation_for"), FuncFormat: int(ast.COERCE_SQL_SYNTAX), Location: -1}
	if expr != nil {
		call.Args = &ast.List{Items: []ast.Node{expr}}
	}
	setSyntaxSpan(call, productionSpan)
	return call
}

func buildCollatedCastExpr(expr ast.ExprNode, tp ast.TypeNode, collation *ast.List, productionSpan loc.Span) *ast.FuncCastExpr {
	cast := ast.NewTypeCastExpr(expr, tp)
	if collation != nil {
		cast.Collate = collationName(collation)
	}
	setSyntaxSpan(cast, productionSpan)
	return cast
}

func buildGroupingFunc(expressions []ast.ExprNode, productionSpan loc.Span) *ast.GroupingFunc {
	grouping := &ast.GroupingFunc{Location: -1}
	if expressions != nil {
		items := make([]ast.Node, 0, len(expressions))
		for _, expression := range expressions {
			items = append(items, expression)
		}
		grouping.Args = &ast.List{Items: items}
	}
	setSyntaxSpan(grouping, productionSpan)
	return grouping
}

func nodeListFromExprs(expressions []ast.ExprNode) *ast.List {
	if expressions == nil {
		return nil
	}
	items := make([]ast.Node, 0, len(expressions))
	for _, expression := range expressions {
		items = append(items, expression)
	}
	return &ast.List{Items: items}
}

func buildJSONEncodingFormat(yylex yyLexer, encoding string, productionSpan loc.Span) *ast.JsonFormat {
	format := &ast.JsonFormat{FormatType: ast.JS_FORMAT_JSON, Location: -1}
	switch encoding {
	case "UTF8":
		format.Encoding = ast.JS_ENC_UTF8
	case "UTF16":
		format.Encoding = ast.JS_ENC_UTF16
	case "UTF32":
		format.Encoding = ast.JS_ENC_UTF32
	default:
		yylex.Error("unsupported JSON encoding")
	}
	setSyntaxSpan(format, productionSpan)
	return format
}

func buildJSONOutput(tp ast.TypeNode, format ast.Node, productionSpan loc.Span) *ast.JsonOutput {
	output := &ast.JsonOutput{TypeName: tp}
	if format != nil {
		output.Returning = &ast.JsonReturning{FormatClause: asJsonFormat(format)}
	}
	setSyntaxSpan(output, productionSpan)
	return output
}

func buildTypeCastExpr(operand ast.ExprNode, tp ast.TypeNode, productionSpan loc.Span) *ast.FuncCastExpr {
	cast := ast.NewTypeCastExpr(operand, tp)
	setSyntaxSpan(cast, productionSpan)
	return cast
}

func buildNamedStringCast(yylex yyLexer, name *ast.List, value string, typeSpan, productionSpan loc.Span) *ast.FuncCastExpr {
	tp := typeNameFromList(name)
	tp.Name = syntaxName(syntaxIdents(yylex, name)...)
	tp.SetSpan(typeSpan)
	return buildTypeCastExpr(ast.NewValueExpr(value), tp, productionSpan)
}

func buildModifiedStringCast(yylex yyLexer, name, modifiers *ast.List, order ast.Node, value string, typeSpan, productionSpan loc.Span) *ast.FuncCastExpr {
	tp := typeNameFromList(name)
	if order != nil {
		yylex.Error("type modifier cannot have ORDER BY")
	}
	if err := setTypeModifiers(tp, exprsFromList(modifiers)); err != nil {
		yylex.Error(err.Error())
	}
	tp.Name = syntaxName(syntaxIdents(yylex, name)...)
	tp.SetSpan(typeSpan)
	return buildTypeCastExpr(ast.NewValueExpr(value), tp, productionSpan)
}

func buildOrderedFunctionApplication(name *ast.List, args []ast.ExprNode, order ast.Node, distinct bool, productionSpan loc.Span) *ast.FuncCallExpr {
	call := ast.NewFuncCallExprParts(funcNameParts(name), args...)
	call.Distinct = distinct
	if order != nil {
		call.OrderBy = order.(*ast.OrderByClause)
	}
	setSyntaxSpan(call, productionSpan)
	return call
}

func buildFunctionExpr(call *ast.FuncCallExpr, within, filter, over ast.Node, productionSpan loc.Span) ast.ExprNode {
	if within != nil {
		call.WithinGroup = within.(*ast.OrderByClause)
	}
	if filter != nil {
		call.Filter = filter.(ast.ExprNode)
	}
	var expr ast.ExprNode
	switch {
	case over != nil:
		spec := over.(*ast.WindowSpec)
		window := &ast.WindowFuncExpr{
			BaseCallExpr: call.BaseCallExpr, Star: call.Star, Distinct: call.Distinct,
			OrderBy: call.OrderBy, Filter: call.Filter, WithinGroup: call.WithinGroup,
		}
		if spec != nil {
			window.Spec = *spec
		}
		expr = window
	case call.WithinGroup != nil || call.Filter != nil || isAggregateName(nameString(call.Name)):
		expr = &ast.AggregateFuncExpr{
			BaseCallExpr: call.BaseCallExpr, Filter: call.Filter, WithinGroup: call.WithinGroup,
			OrderBy: call.OrderBy, Distinct: call.Distinct, Star: call.Star,
		}
	default:
		expr = call
	}
	setSyntaxSpan(expr, productionSpan)
	return expr
}

func buildJSONAggregateExpr(node, filter, over ast.Node, productionSpan loc.Span) ast.ExprNode {
	if constructor := jsonAggConstructor(node); constructor != nil {
		constructor.Agg_filter = filter
		if spec, ok := over.(*ast.WindowDef); ok {
			constructor.Over = spec
		}
	}
	expr := node.(ast.ExprNode)
	setSyntaxSpan(expr, productionSpan)
	return expr
}
