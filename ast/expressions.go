package ast

import (
	"fmt"
	"io"
	"math"
	"regexp"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"

	"github.com/mia0x75/pgparser/errors"

	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/opcode"
)

var (
	_ ExprNode = &BetweenExpr{}
	_ ExprNode = &BinaryOperationExpr{}
	_ ExprNode = &CaseExpr{}
	_ ExprNode = &ColumnNameExpr{}
	_ ExprNode = &CompareSubqueryExpr{}
	_ ExprNode = &DefaultExpr{}
	_ ExprNode = &ExistsSubqueryExpr{}
	_ ExprNode = &IsNullExpr{}
	_ ExprNode = &IsTruthExpr{}
	_ ExprNode = &ParenthesesExpr{}
	_ ExprNode = &PatternInExpr{}
	_ ExprNode = &PatternLikeExpr{}
	_ ExprNode = &PatternRegexpExpr{}
	_ ExprNode = &PositionExpr{}
	_ ExprNode = &RowExpr{}
	_ ExprNode = &SubqueryExpr{}
	_ ExprNode = &UnaryOperationExpr{}
	_ ExprNode = &ValuesExpr{}
	_ ExprNode = &VariableExpr{}

	_ Node = &ColumnName{}
	_ Node = &WhenClause{}

	_ pkast.ColumnRefNode = (*ColumnNameExpr)(nil)
)

// ValueExpr is the accessor kept by syntax literals for legacy callers.
type ValueExpr interface {
	ExprNode
	GetValue() any
	GetString() string
}

// BetweenExpr is for "between and" or "not between and" expression.
type BetweenExpr struct {
	exprNode
	// Expr is the expression to be checked.
	Expr ExprNode
	// Left is the expression for minimal value in the range.
	Left ExprNode
	// Right is the expression for maximum value in the range.
	Right ExprNode
	// Not is true, the expression is "not between and".
	Not       bool
	Symmetric bool
}

// Restore implements Node interface.
func (n *BetweenExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore BetweenExpr.Expr")
	}
	if n.Not {
		ctx.WriteKeyword(" NOT BETWEEN ")
	} else {
		ctx.WriteKeyword(" BETWEEN ")
	}
	if n.Symmetric {
		ctx.WriteKeyword("SYMMETRIC ")
	}
	if err := n.Left.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore BetweenExpr.Left")
	}
	ctx.WriteKeyword(" AND ")
	if err := n.Right.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore BetweenExpr.Right ")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *BetweenExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	if n.Not {
		_, _ = fmt.Fprint(w, " NOT BETWEEN ")
	} else {
		_, _ = fmt.Fprint(w, " BETWEEN ")
	}
	if n.Symmetric {
		_, _ = fmt.Fprint(w, "SYMMETRIC ")
	}
	FormatExpr(n.Left, w)
	_, _ = fmt.Fprint(w, " AND ")
	FormatExpr(n.Right, w)
}

// Accept implements Node interface.
func (n *BetweenExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*BetweenExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}

	n = newNode.(*BetweenExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)

	node, ok = n.Left.Accept(v)
	if !ok {
		return n, false
	}
	n.Left = node.(ExprNode)

	node, ok = n.Right.Accept(v)
	if !ok {
		return n, false
	}
	n.Right = node.(ExprNode)

	return v.Leave(n)
}

// BinaryOperationExpr is for binary operation like `1 + 1`, `1 - 1`, etc.
type BinaryOperationExpr struct {
	pkast.BaseBinaryExpr
	// OpName overrides Op during formatting and restoration to preserve textual operators.
	OpName string
}

// Restore implements Node interface.
func (n *BinaryOperationExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Left.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred when restore BinaryOperationExpr.L")
	}
	// Word operators such as IS DISTINCT FROM need spaces even when the caller
	// asked for compact output: "FROM1" would lex as one identifier.
	pad := ctx.Flags.HasSpacesAroundBinaryOperationFlag() || wordOperator(n.OpName) || endsWithStar(n.Left)
	if pad {
		ctx.WritePlain(" ")
	}
	if n.OpName != "" {
		ctx.WritePlain(n.OpName)
	} else if err := opcode.Op(n.BaseBinaryExpr.Op).Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred when restore BinaryOperationExpr.Op")
	}
	if pad {
		ctx.WritePlain(" ")
	}
	// Adjacent operator characters can become a different token or a comment.
	if !pad && startsWithSymbol(n.Right) {
		ctx.WritePlain(" ")
	}
	// Subquery-style ANY/ALL/SOME comparisons require the right side in
	// parentheses, so keep the wrapping when the operator carries it.
	if strings.HasSuffix(n.OpName, "ANY") || strings.HasSuffix(n.OpName, "ALL") {
		ctx.WritePlain("(")
		if err := n.Right.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred when restore BinaryOperationExpr.R")
		}
		ctx.WritePlain(")")
	} else if err := n.Right.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred when restore BinaryOperationExpr.R")
	}

	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *BinaryOperationExpr) Format(w io.Writer) {
	FormatExpr(n.Left, w)
	_, _ = fmt.Fprint(w, " ")
	if n.OpName != "" {
		_, _ = fmt.Fprint(w, n.OpName)
	} else {
		opcode.Op(n.BaseBinaryExpr.Op).Format(w)
	}
	_, _ = fmt.Fprint(w, " ")
	if strings.HasSuffix(n.OpName, "ANY") || strings.HasSuffix(n.OpName, "ALL") {
		_, _ = fmt.Fprint(w, "(")
		FormatExpr(n.Right, w)
		_, _ = fmt.Fprint(w, ")")
	} else {
		FormatExpr(n.Right, w)
	}
}

// wordOperator reports whether an operator text starts with a letter, in which
// case it needs surrounding spaces to stay a separate token.
func wordOperator(name string) bool {
	if name == "" {
		return false
	}
	c := name[0]
	return c == '_' || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
}

func startsWithSymbol(expr ExprNode) bool {
	switch n := expr.(type) {
	case *BinaryOperationExpr:
		return startsWithSymbol(n.Left)
	case *BetweenExpr:
		return startsWithSymbol(n.Expr)
	case *CollateExpr:
		return startsWithSymbol(n.Expr)
	case *UnaryOperationExpr:
		return !wordOperator(n.OpName) && (n.OpName != "" || n.Op != pkast.OperatorNot)
	case *LiteralExpr:
		switch n.Kind {
		case pkast.LiteralInteger, pkast.LiteralFloat, pkast.LiteralDecimal:
			return strings.HasPrefix(n.Value, "-") || strings.HasPrefix(n.Value, "+")
		}
	case ValueExpr:
		switch value := n.GetValue().(type) {
		case int64:
			return value < 0
		case float64:
			return math.Signbit(value)
		}
	}
	return false
}

func endsWithStar(expr ExprNode) bool {
	switch n := expr.(type) {
	case *WildcardExpr:
		return true
	case *A_Indirection:
		if n.Indirection != nil && len(n.Indirection.Items) > 0 {
			_, star := n.Indirection.Items[len(n.Indirection.Items)-1].(*A_Star)
			return star
		}
	case *BinaryOperationExpr:
		return endsWithStar(n.Right)
	case *UnaryOperationExpr:
		return endsWithStar(n.Expr)
	}
	return false
}

// Accept implements Node interface.
func (n *BinaryOperationExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*BinaryOperationExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}

	n = newNode.(*BinaryOperationExpr)
	node, ok := n.Left.Accept(v)
	if !ok {
		return n, false
	}
	n.Left = node.(ExprNode)

	node, ok = n.Right.Accept(v)
	if !ok {
		return n, false
	}
	n.Right = node.(ExprNode)

	return v.Leave(n)
}

// WhenClause is the when clause in Case expression for "when condition then result".
type WhenClause struct {
	node
	// Expr is the condition expression in WhenClause.
	Expr ExprNode
	// Result is the result expression in WhenClause.
	Result ExprNode
}

// Restore implements Node interface.
func (n *WhenClause) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("WHEN ")
	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore WhenClauses.Expr")
	}
	ctx.WriteKeyword(" THEN ")
	if err := n.Result.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore WhenClauses.Result")
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *WhenClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*WhenClause)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}

	n = newNode.(*WhenClause)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)

	node, ok = n.Result.Accept(v)
	if !ok {
		return n, false
	}
	n.Result = node.(ExprNode)
	return v.Leave(n)
}

// CaseExpr is the case expression.
type CaseExpr struct {
	exprNode
	// Value is the compare value expression.
	Value ExprNode
	// WhenClauses is the condition check expression.
	WhenClauses []*WhenClause
	// ElseClause is the else result expression.
	ElseClause ExprNode
}

// Restore implements Node interface.
func (n *CaseExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("CASE")
	if n.Value != nil {
		ctx.WritePlain(" ")
		if err := n.Value.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore CaseExpr.Value")
		}
	}
	for _, clause := range n.WhenClauses {
		ctx.WritePlain(" ")
		if err := clause.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore CaseExpr.WhenClauses")
		}
	}
	if n.ElseClause != nil {
		ctx.WriteKeyword(" ELSE ")
		if err := n.ElseClause.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore CaseExpr.ElseClause")
		}
	}
	ctx.WriteKeyword(" END")

	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *CaseExpr) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, "CASE")
	// Because the presence of `case when` syntax, `Value` could be nil and we need check this.
	if n.Value != nil {
		_, _ = fmt.Fprint(w, " ")
		FormatExpr(n.Value, w)
	}
	for _, clause := range n.WhenClauses {
		_, _ = fmt.Fprint(w, " ")
		_, _ = fmt.Fprint(w, "WHEN ")
		FormatExpr(clause.Expr, w)
		_, _ = fmt.Fprint(w, " THEN ")
		FormatExpr(clause.Result, w)
	}
	if n.ElseClause != nil {
		_, _ = fmt.Fprint(w, " ELSE ")
		FormatExpr(n.ElseClause, w)
	}
	_, _ = fmt.Fprint(w, " END")
}

// Accept implements Node Accept interface.
func (n *CaseExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*CaseExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}

	n = newNode.(*CaseExpr)
	if n.Value != nil {
		node, ok := n.Value.Accept(v)
		if !ok {
			return n, false
		}
		n.Value = node.(ExprNode)
	}
	for i, val := range n.WhenClauses {
		node, ok := val.Accept(v)
		if !ok {
			return n, false
		}
		n.WhenClauses[i] = node.(*WhenClause)
	}
	if n.ElseClause != nil {
		node, ok := n.ElseClause.Accept(v)
		if !ok {
			return n, false
		}
		n.ElseClause = node.(ExprNode)
	}
	return v.Leave(n)
}

// SubqueryExpr represents a subquery.
type SubqueryExpr struct {
	pkast.BaseQueryExpr
	// Query is the query SelectNode.
	Query      ResultSetNode
	Evaluated  bool
	Correlated bool
	MultiRows  bool
	Exists     bool
	Array      bool
}

// Restore implements Node interface.
func (n *SubqueryExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Array {
		ctx.WriteKeyword("ARRAY")
	}
	if query, ok := n.Query.(*QueryTailStmt); ok && query != nil && query.Parenthesized && query.Tail.OrderBy == nil && query.Tail.Limit == nil && query.With == nil {
		return query.Restore(ctx)
	}
	ctx.WritePlain("(")
	if err := n.Query.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore SubqueryExpr.Query")
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *SubqueryExpr) Format(w io.Writer) {
	if n.Array {
		_, _ = fmt.Fprint(w, "ARRAY")
	}
	_, _ = fmt.Fprint(w, "(SELECT ...)")
}

// Accept implements Node Accept interface.
func (n *SubqueryExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*SubqueryExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*SubqueryExpr)
	node, ok := n.Query.Accept(v)
	if !ok {
		return n, false
	}
	n.Query = node.(ResultSetNode)
	return v.Leave(n)
}

// CompareSubqueryExpr is the expression for "expr cmp (select ...)".
type CompareSubqueryExpr struct {
	exprNode
	// L is the left expression
	L ExprNode
	// Op is the comparison opcode.
	Op     opcode.Op
	OpName string
	// R is the subquery for right expression, may be rewritten to other type of expression.
	R ExprNode
	// All is true, we should compare all records in subquery.
	All bool
}

// Restore implements Node interface.
func (n *CompareSubqueryExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.L.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore CompareSubqueryExpr.L")
	}
	pad := ctx.Flags.HasSpacesAroundBinaryOperationFlag() || wordOperator(n.OpName) || endsWithStar(n.L)
	if pad {
		ctx.WritePlain(" ")
	}
	if n.OpName != "" {
		ctx.WritePlain(n.OpName)
	} else if err := n.Op.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore CompareSubqueryExpr.Op")
	}
	if pad {
		ctx.WritePlain(" ")
	}
	if n.All {
		ctx.WriteKeyword("ALL ")
	} else {
		ctx.WriteKeyword("ANY ")
	}
	if err := n.R.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore CompareSubqueryExpr.R")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *CompareSubqueryExpr) Format(w io.Writer) {
	FormatExpr(n.L, w)
	_, _ = fmt.Fprint(w, " ")
	if n.OpName != "" {
		_, _ = fmt.Fprint(w, n.OpName)
	} else {
		n.Op.Format(w)
	}
	if n.All {
		_, _ = fmt.Fprint(w, " ALL ")
	} else {
		_, _ = fmt.Fprint(w, " ANY ")
	}
	FormatExpr(n.R, w)
}

// Accept implements Node Accept interface.
func (n *CompareSubqueryExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*CompareSubqueryExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*CompareSubqueryExpr)
	node, ok := n.L.Accept(v)
	if !ok {
		return n, false
	}
	n.L = node.(ExprNode)
	node, ok = n.R.Accept(v)
	if !ok {
		return n, false
	}
	n.R = node.(ExprNode)
	return v.Leave(n)
}

// ColumnName represents column name.
type ColumnName struct {
	node
	Name string
}

// Restore implements Node interface.
func (n *ColumnName) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteName(n.Name)
	return ctx.Err()
}

// Format formats the ColumnName into a Writer.
func (n *ColumnName) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, n.Name)
}

// Accept implements Node Accept interface.
func (n *ColumnName) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ColumnName)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ColumnName)
	return v.Leave(n)
}

// String implements Stringer interface.
func (n *ColumnName) String() string {
	return strings.ToLower(n.Name)
}

// OrigColName preserves the original case rather than folding like String.
func (n *ColumnName) OrigColName() string {
	return n.Name
}

// ColumnNameExpr represents a column name expression.
type ColumnNameExpr struct {
	pkast.BaseColumnRef

	// Refer is the result field the column name refers to.
	// The value of Refer.Expr is used as the value of the expression.
	Refer *ResultField
}

// Restore implements Node interface.
func (n *ColumnNameExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n == nil || len(n.Name.Parts) == 0 {
		return errors.New("column reference has no name")
	}
	if ctx.Flags&compactJSONPaths != 0 {
		return restoreReferenceName(ctx, n.Name)
	}
	for i, part := range n.Name.Parts {
		if i > 0 {
			ctx.WritePlain(".")
		}
		ctx.WriteName(part.Name)
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *ColumnNameExpr) Format(w io.Writer) {
	name := strings.ReplaceAll(strings.ToLower(qualifiedNameString(n.Name)), ".", "`.`")
	_, _ = fmt.Fprintf(w, "`%s`", name)
}

// Accept implements Node Accept interface.
func (n *ColumnNameExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ColumnNameExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ColumnNameExpr)
	return v.Leave(n)
}

// DefaultExpr is the default expression using default value for a column.
type DefaultExpr struct {
	exprNode
	// Name is the column name.
	Name *ColumnName
}

// Restore implements Node interface.
func (n *DefaultExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("DEFAULT")
	if n.Name != nil {
		ctx.WritePlain("(")
		if err := n.Name.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore DefaultExpr.Name")
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *DefaultExpr) Format(w io.Writer) {
	if n.Name != nil {
		n.Name.Format(w)
	} else {
		_, _ = fmt.Fprint(w, "DEFAULT")
	}
}

// Accept implements Node Accept interface.
func (n *DefaultExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DefaultExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DefaultExpr)
	if n.Name != nil {
		node, ok := n.Name.Accept(v)
		if !ok {
			return n, false
		}
		n.Name = node.(*ColumnName)
	}
	return v.Leave(n)
}

// ExistsSubqueryExpr is the expression for "exists (select ...)".
type ExistsSubqueryExpr struct {
	exprNode
	// Sel is the subquery, may be rewritten to other type of expression.
	Sel ExprNode
	// Not is true, the expression is "not exists".
	Not bool
}

// Restore implements Node interface.
func (n *ExistsSubqueryExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Not {
		ctx.WriteKeyword("NOT EXISTS ")
	} else {
		ctx.WriteKeyword("EXISTS ")
	}
	if err := n.Sel.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore ExistsSubqueryExpr.Sel")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *ExistsSubqueryExpr) Format(w io.Writer) {
	if n.Not {
		_, _ = fmt.Fprint(w, "NOT EXISTS ")
	} else {
		_, _ = fmt.Fprint(w, "EXISTS ")
	}
	if n.Sel != nil {
		FormatExpr(n.Sel, w)
	}
}

// Accept implements Node Accept interface.
func (n *ExistsSubqueryExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ExistsSubqueryExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ExistsSubqueryExpr)
	node, ok := n.Sel.Accept(v)
	if !ok {
		return n, false
	}
	n.Sel = node.(ExprNode)
	return v.Leave(n)
}

// PatternInExpr is the expression for in operator, like "expr in (1, 2, 3)" or "expr in (select c from t)".
type PatternInExpr struct {
	exprNode
	// Expr is the value expression to be compared.
	Expr ExprNode
	// List is the list expression in compare list.
	List []ExprNode
	// Not is true, the expression is "not in".
	Not bool
	// Sel is the subquery, may be rewritten to other type of expression.
	Sel ExprNode
}

// Restore implements Node interface.
func (n *PatternInExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore PatternInExpr.Expr")
	}
	if n.Not {
		ctx.WriteKeyword(" NOT IN ")
	} else {
		ctx.WriteKeyword(" IN ")
	}
	if n.Sel != nil {
		if err := n.Sel.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore PatternInExpr.Sel")
		}
	} else {
		ctx.WritePlain("(")
		for i, expr := range n.List {
			if i != 0 {
				ctx.WritePlain(",")
			}
			if err := expr.Restore(ctx); err != nil {
				return errors.Annotatef(err, "An error occurred while restore PatternInExpr.List[%d]", i)
			}
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *PatternInExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	if n.Not {
		_, _ = fmt.Fprint(w, " NOT IN (")
	} else {
		_, _ = fmt.Fprint(w, " IN (")
	}
	for i, expr := range n.List {
		if i != 0 {
			_, _ = fmt.Fprint(w, ",")
		}
		FormatExpr(expr, w)
	}
	_, _ = fmt.Fprint(w, ")")
}

// Accept implements Node Accept interface.
func (n *PatternInExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*PatternInExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*PatternInExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)
	for i, val := range n.List {
		node, ok = val.Accept(v)
		if !ok {
			return n, false
		}
		n.List[i] = node.(ExprNode)
	}
	if n.Sel != nil {
		node, ok = n.Sel.Accept(v)
		if !ok {
			return n, false
		}
		n.Sel = node.(ExprNode)
	}
	return v.Leave(n)
}

// IsNullExpr is the expression for null check.
type IsNullExpr struct {
	exprNode
	// Expr is the expression to be checked.
	Expr ExprNode
	// Not is true, the expression is "is not null".
	Not bool
}

// Restore implements Node interface.
func (n *IsNullExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Trace(err)
	}
	if n.Not {
		ctx.WriteKeyword(" IS NOT NULL")
	} else {
		ctx.WriteKeyword(" IS NULL")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *IsNullExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	if n.Not {
		_, _ = fmt.Fprint(w, " IS NOT NULL")
		return
	}
	_, _ = fmt.Fprint(w, " IS NULL")
}

// Accept implements Node Accept interface.
func (n *IsNullExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*IsNullExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*IsNullExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)
	return v.Leave(n)
}

// IsTruthExpr represents a TRUE, FALSE or UNKNOWN check.
type IsTruthExpr struct {
	exprNode
	// Expr is the expression to be checked.
	Expr ExprNode
	// Not is true, the expression is "is not true/false".
	Not bool
	// True indicates checking true or false.
	True int64
}

func (n *IsTruthExpr) predicate() string {
	text := n.Text()
	if len(text) >= len("unknown") && strings.EqualFold(text[len(text)-len("unknown"):], "unknown") {
		// The legacy UNKNOWN encoding uses the opposite polarity for Not.
		if n.Not {
			return " IS UNKNOWN"
		}
		return " IS NOT UNKNOWN"
	}
	if n.Not {
		if n.True > 0 {
			return " IS NOT TRUE"
		}
		return " IS NOT FALSE"
	}
	if n.True > 0 {
		return " IS TRUE"
	}
	return " IS FALSE"
}

// Restore implements Node interface.
func (n *IsTruthExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Trace(err)
	}
	ctx.WriteKeyword(n.predicate())
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *IsTruthExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	_, _ = fmt.Fprint(w, n.predicate())
}

// Accept implements Node Accept interface.
func (n *IsTruthExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*IsTruthExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*IsTruthExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)
	return v.Leave(n)
}

// PatternLikeExpr is the expression for like operator, e.g, expr like "%123%"
type PatternLikeExpr struct {
	exprNode
	// Expr is the expression to be checked.
	Expr ExprNode
	// Pattern is the like expression.
	Pattern ExprNode
	// Not is true, the expression is "not like".
	Not bool

	Escape ExprNode

	PatChars []byte
	PatTypes []byte

	// ILike is true for PostgreSQL `ILIKE` (case insensitive) patterns.
	ILike bool
}

// Restore implements Node interface.
func (n *PatternLikeExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore PatternLikeExpr.Expr")
	}

	switch {
	case n.Not && n.ILike:
		ctx.WriteKeyword(" NOT ILIKE ")
	case n.ILike:
		ctx.WriteKeyword(" ILIKE ")
	case n.Not:
		ctx.WriteKeyword(" NOT LIKE ")
	default:
		ctx.WriteKeyword(" LIKE ")
	}

	if err := n.Pattern.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore PatternLikeExpr.Pattern")
	}

	if n.Escape != nil {
		ctx.WriteKeyword(" ESCAPE ")
		if err := n.Escape.Restore(ctx); err != nil {
			return errors.Annotate(err, "LIKE escape")
		}
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *PatternLikeExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	switch {
	case n.Not && n.ILike:
		_, _ = fmt.Fprint(w, " NOT ILIKE ")
	case n.ILike:
		_, _ = fmt.Fprint(w, " ILIKE ")
	case n.Not:
		_, _ = fmt.Fprint(w, " NOT LIKE ")
	default:
		_, _ = fmt.Fprint(w, " LIKE ")
	}
	FormatExpr(n.Pattern, w)
	if n.Escape != nil {
		_, _ = fmt.Fprint(w, " ESCAPE ")
		FormatExpr(n.Escape, w)
	}
}

// Accept implements Node Accept interface.
func (n *PatternLikeExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*PatternLikeExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*PatternLikeExpr)
	if n.Expr != nil {
		node, ok := n.Expr.Accept(v)
		if !ok {
			return n, false
		}
		n.Expr = node.(ExprNode)
	}
	if n.Pattern != nil {
		node, ok := n.Pattern.Accept(v)
		if !ok {
			return n, false
		}
		n.Pattern = node.(ExprNode)
	}
	if n.Escape != nil {
		child, ok := n.Escape.Accept(v)
		if !ok {
			return n, false
		}
		n.Escape = child.(ExprNode)
	}
	return v.Leave(n)
}

// ParenthesesExpr is the parentheses expression.
type ParenthesesExpr struct {
	exprNode
	// Expr is the expression in parentheses.
	Expr ExprNode
}

// Restore implements Node interface.
func (n *ParenthesesExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WritePlain("(")
	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred when restore ParenthesesExpr.Expr")
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *ParenthesesExpr) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, "(")
	FormatExpr(n.Expr, w)
	_, _ = fmt.Fprint(w, ")")
}

// Accept implements Node Accept interface.
func (n *ParenthesesExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ParenthesesExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ParenthesesExpr)
	if n.Expr != nil {
		node, ok := n.Expr.Accept(v)
		if !ok {
			return n, false
		}
		n.Expr = node.(ExprNode)
	}
	return v.Leave(n)
}

// PositionExpr preserves one-based output-column references in ORDER BY and GROUP BY.
type PositionExpr struct {
	exprNode
	N int
	// P is the parameterized position.
	P ExprNode
	// Refer is the result field the position refers to.
	Refer *ResultField
}

// Restore implements Node interface.
func (n *PositionExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WritePlainf("%d", n.N)
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *PositionExpr) Format(w io.Writer) {
	_, _ = fmt.Fprintf(w, "%d", n.N)
}

// Accept implements Node Accept interface.
func (n *PositionExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*PositionExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*PositionExpr)
	if n.P != nil {
		node, ok := n.P.Accept(v)
		if !ok {
			return n, false
		}
		n.P = node.(ExprNode)
	}
	return v.Leave(n)
}

// PatternRegexpExpr is the pattern expression for pattern match.
type PatternRegexpExpr struct {
	exprNode

	// Escape is the escape character of the pattern.
	Escape ExprNode
	// Expr is the expression to be checked.
	Expr ExprNode
	// Pattern is the expression for pattern.
	Pattern ExprNode
	// Not is true, the expression is "not rlike",
	Not bool

	// Re is the compiled regexp.
	Re *regexp.Regexp
	// Sexpr is the string for Expr expression.
	Sexpr *string
}

// Restore implements Node interface.
func (n *PatternRegexpExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore PatternRegexpExpr.Expr")
	}

	if n.Not {
		ctx.WriteKeyword(" NOT SIMILAR TO ")
	} else {
		ctx.WriteKeyword(" SIMILAR TO ")
	}

	if err := n.Pattern.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore PatternRegexpExpr.Pattern")
	}
	if n.Escape != nil {
		ctx.WriteKeyword(" ESCAPE ")
		if err := n.Escape.Restore(ctx); err != nil {
			return errors.Annotate(err, "SIMILAR TO escape")
		}
	}

	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *PatternRegexpExpr) Format(w io.Writer) {
	FormatExpr(n.Expr, w)
	if n.Not {
		_, _ = fmt.Fprint(w, " NOT SIMILAR TO ")
	} else {
		_, _ = fmt.Fprint(w, " SIMILAR TO ")
	}
	FormatExpr(n.Pattern, w)
	if n.Escape != nil {
		_, _ = fmt.Fprint(w, " ESCAPE ")
		FormatExpr(n.Escape, w)
	}
}

// Accept implements Node Accept interface.
func (n *PatternRegexpExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*PatternRegexpExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*PatternRegexpExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)
	node, ok = n.Pattern.Accept(v)
	if !ok {
		return n, false
	}
	n.Pattern = node.(ExprNode)
	if n.Escape != nil {
		child, ok := n.Escape.Accept(v)
		if !ok {
			return n, false
		}
		n.Escape = child.(ExprNode)
	}
	return v.Leave(n)
}

// RowExpr is the expression for row constructor.
type RowExpr struct {
	pkast.BaseRowExpr
	Implicit bool `json:",omitempty"`
}

// RowCore lets role-based parents check for a missing row before dispatch.
func (n *RowExpr) RowCore() *pkast.BaseRowExpr {
	if n == nil {
		return nil
	}
	return &n.BaseRowExpr
}

// Restore implements Node interface.
func (n *RowExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if !n.Implicit || len(n.Items) < 2 {
		ctx.WriteKeyword("ROW")
	}
	ctx.WritePlain("(")
	for i, v := range n.Items {
		if i != 0 {
			ctx.WritePlain(",")
		}
		if err := v.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred when restore RowExpr.Items[%v]", i)
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *RowExpr) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, "(")
	for i, val := range n.Items {
		if i != 0 {
			_, _ = fmt.Fprint(w, ", ")
		}
		FormatExpr(val, w)
	}
	_, _ = fmt.Fprint(w, ")")
}

// Accept implements Node Accept interface.
func (n *RowExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*RowExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*RowExpr)
	for i, val := range n.Items {
		node, ok := val.Accept(v)
		if !ok {
			return n, false
		}
		n.Items[i] = node.(ExprNode)
	}
	return v.Leave(n)
}

// UnaryOperationExpr is the expression for unary operator.
type UnaryOperationExpr struct {
	pkast.BaseUnaryExpr
	// OpName overrides Op during formatting and restoration to preserve textual operators.
	OpName string
}

// Restore implements Node interface.
func (n *UnaryOperationExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	switch {
	case n.OpName != "":
		ctx.WritePlain(n.OpName)
		if wordOperator(n.OpName) {
			ctx.WritePlain(" ")
		}
	case n.Op == pkast.OperatorNot:
		if xml, ok := n.Expr.(*XmlExpr); ok && xml != nil && xml.Op == IS_DOCUMENT {
			return restoreDocumentPredicate(ctx, xml, true)
		}
		ctx.WriteKeyword("NOT ")
	default:
		if err := opcode.Op(n.BaseUnaryExpr.Op).Restore(ctx); err != nil {
			return errors.Trace(err)
		}
	}
	if startsWithSymbol(n) && startsWithSymbol(n.Expr) {
		ctx.WritePlain(" ")
	}
	if err := n.Expr.Restore(ctx); err != nil {
		return errors.Trace(err)
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *UnaryOperationExpr) Format(w io.Writer) {
	switch {
	case n.OpName != "":
		_, _ = fmt.Fprint(w, n.OpName)
		if wordOperator(n.OpName) {
			_, _ = fmt.Fprint(w, " ")
		}
	case n.Op == pkast.OperatorNot:
		_, _ = fmt.Fprint(w, "NOT ")
	default:
		opcode.Op(n.BaseUnaryExpr.Op).Format(w)
	}
	if startsWithSymbol(n) && startsWithSymbol(n.Expr) {
		_, _ = fmt.Fprint(w, " ")
	}
	FormatExpr(n.Expr, w)
}

// Accept implements Node Accept interface.
func (n *UnaryOperationExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*UnaryOperationExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*UnaryOperationExpr)
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	n.Expr = node.(ExprNode)
	return v.Leave(n)
}

// ValuesExpr is the expression used in INSERT VALUES.
type ValuesExpr struct {
	exprNode
	// Column is column name.
	Column *ColumnNameExpr
}

// Restore implements Node interface.
func (n *ValuesExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("VALUES")
	ctx.WritePlain("(")
	if err := n.Column.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore ValuesExpr.Column")
	}
	ctx.WritePlain(")")

	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *ValuesExpr) Format(w io.Writer) {
	if n.Column != nil {
		n.Column.Format(w)
	}
}

// Accept implements Node Accept interface.
func (n *ValuesExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ValuesExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ValuesExpr)
	node, ok := n.Column.Accept(v)
	if !ok {
		return n, false
	}
	if col, isColumn := node.(*ColumnNameExpr); isColumn {
		n.Column = col
	}
	return v.Leave(n)
}

// VariableExpr is the expression for variable.
type VariableExpr struct {
	exprNode
	// Name is the variable name.
	Name string
	// IsGlobal indicates whether this variable is global.
	IsGlobal bool
	// IsSystem indicates whether this variable is a system variable in current session.
	IsSystem bool
	// ExplicitScope indicates whether this variable scope is set explicitly.
	ExplicitScope bool
	// Value is the variable value.
	Value ExprNode
}

// Restore implements Node interface.
func (n *VariableExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.IsSystem {
		ctx.WritePlain("@@")
		if n.ExplicitScope {
			if n.IsGlobal {
				ctx.WriteKeyword("GLOBAL")
			} else {
				ctx.WriteKeyword("SESSION")
			}
			ctx.WritePlain(".")
		}
	} else {
		ctx.WritePlain("@")
	}
	ctx.WriteName(n.Name)

	if n.Value != nil {
		ctx.WritePlain(":=")
		if err := n.Value.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore VariableExpr.Value")
		}
	}

	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *VariableExpr) Format(w io.Writer) {
	if n.IsSystem {
		_, _ = fmt.Fprint(w, "@@")
		if n.ExplicitScope {
			if n.IsGlobal {
				_, _ = fmt.Fprint(w, "GLOBAL.")
			} else {
				_, _ = fmt.Fprint(w, "SESSION.")
			}
		}
	} else {
		_, _ = fmt.Fprint(w, "@")
	}
	_, _ = fmt.Fprint(w, n.Name)
	if n.Value != nil {
		_, _ = fmt.Fprint(w, ":=")
		FormatExpr(n.Value, w)
	}
}

// Accept implements Node Accept interface.
func (n *VariableExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*VariableExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*VariableExpr)
	if n.Value == nil {
		return v.Leave(n)
	}

	node, ok := n.Value.Accept(v)
	if !ok {
		return n, false
	}
	n.Value = node.(ExprNode)
	return v.Leave(n)
}

// MaxValueExpr is the expression for "maxvalue" used in partition.
type MaxValueExpr struct {
	exprNode
}

// Restore implements Node interface.
func (n *MaxValueExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("MAXVALUE")
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *MaxValueExpr) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, "MAXVALUE")
}

// Accept implements Node Accept interface.
func (n *MaxValueExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*MaxValueExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(n)
}
