package ast

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/errors"
	"github.com/mia0x75/pgparser/format"
)

// LabeledStmt is implemented by compound statements that may carry a label.
type LabeledStmt interface {
	StmtNode
	// SetLabel sets the label of the statement.
	SetLabel(label string)
}

func restoreStmtList(ctx *format.RestoreCtx, list []StmtNode) error {
	for _, s := range list {
		if err := s.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore statement list")
		}
		ctx.WritePlain(";")
	}
	return ctx.Err()
}

func acceptStmtList(v Visitor, list []StmtNode) ([]StmtNode, bool) {
	for i, s := range list {
		node, ok := s.Accept(v)
		if !ok {
			return list, false
		}
		list[i] = node.(StmtNode)
	}
	return list, true
}

// BeginEndStmt is a compound statement: `[label:] BEGIN ... END [label]`.
type BeginEndStmt struct {
	stmtNode

	Label string
	List  []StmtNode
}

// SetLabel implements LabeledStmt interface.
func (n *BeginEndStmt) SetLabel(label string) { n.Label = label }

// Restore implements Node interface.
func (n *BeginEndStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Label != "" {
		ctx.WriteName(n.Label)
		ctx.WritePlain(": ")
	}
	ctx.WriteKeyword("BEGIN")
	if len(n.List) > 0 {
		ctx.WritePlain("\n")
		for _, s := range n.List {
			ctx.WritePlain("  ")
			if err := s.Restore(ctx); err != nil {
				return errors.Annotate(err, "An error occurred while restore BeginEndStmt.List")
			}
			ctx.WritePlain(";")
			ctx.WritePlain("\n")
		}
	}
	ctx.WriteKeyword("END")
	if n.Label != "" {
		ctx.WritePlain(" ")
		ctx.WriteName(n.Label)
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *BeginEndStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*BeginEndStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*BeginEndStmt)
	list, ok := acceptStmtList(v, n.List)
	if !ok {
		return n, false
	}
	n.List = list
	return v.Leave(n)
}

// DeclareStmt is a variable declaration: `DECLARE var [, var]... type [DEFAULT expr]`.
type DeclareStmt struct {
	stmtNode

	Names   []string
	Type    TypeNode
	Default ExprNode
}

// Restore implements Node interface.
func (n *DeclareStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("DECLARE ")
	for i, name := range n.Names {
		if i > 0 {
			ctx.WritePlain(", ")
		}
		ctx.WriteName(name)
	}
	ctx.WritePlain(" ")
	if err := n.Type.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore DeclareStmt.Type")
	}
	if n.Default != nil {
		ctx.WriteKeyword(" DEFAULT ")
		if err := n.Default.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore DeclareStmt.Default")
		}
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *DeclareStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DeclareStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DeclareStmt)
	if n.Type != nil {
		tp, ok := acceptTypeNode(v, n.Type)
		if !ok {
			return n, false
		}
		n.Type = tp
	}
	if n.Default != nil {
		node, ok := n.Default.Accept(v)
		if !ok {
			return n, false
		}
		n.Default = node.(ExprNode)
	}
	return v.Leave(n)
}

// HandlerConditionType is the type of a condition used by a handler or SIGNAL.
type HandlerConditionType int

// The types of handler conditions.
const (
	HandlerConditionSQLState HandlerConditionType = iota
	HandlerConditionErrorCode
	HandlerConditionName
	HandlerConditionSQLWarning
	HandlerConditionNotFound
	HandlerConditionSQLException
)

// HandlerCondition is a condition value used by a handler, SIGNAL or RESIGNAL.
type HandlerCondition struct {
	Type  HandlerConditionType
	Value string
}

// Restore implements Node interface.
func (c *HandlerCondition) Restore(ctx *format.RestoreCtx) error {
	switch c.Type {
	case HandlerConditionSQLState:
		ctx.WriteKeyword("SQLSTATE VALUE ")
		ctx.WriteString(c.Value)
	case HandlerConditionErrorCode:
		ctx.WritePlain(c.Value)
	case HandlerConditionName:
		ctx.WriteName(c.Value)
	case HandlerConditionSQLWarning:
		ctx.WriteKeyword("SQLWARNING")
	case HandlerConditionNotFound:
		ctx.WriteKeyword("NOT FOUND")
	case HandlerConditionSQLException:
		ctx.WriteKeyword("SQLEXCEPTION")
	}
	return ctx.Err()
}

// NewErrnoHandlerCondition preserves numeric handler conditions for compatibility.
func NewErrnoHandlerCondition(v any) *HandlerCondition {
	return &HandlerCondition{Type: HandlerConditionErrorCode, Value: fmt.Sprintf("%v", v)}
}

// DeclareConditionStmt is a condition declaration:
// `DECLARE name CONDITION FOR condition_value`.
type DeclareConditionStmt struct {
	stmtNode

	Name      string
	Condition *HandlerCondition
}

// Restore implements Node interface.
func (n *DeclareConditionStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("DECLARE ")
	ctx.WriteName(n.Name)
	ctx.WriteKeyword(" CONDITION FOR ")
	return n.Condition.Restore(ctx)
}

// Accept implements Node Accept interface.
func (n *DeclareConditionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DeclareConditionStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DeclareConditionStmt)
	return v.Leave(n)
}

// DeclareCursorStmt is a cursor declaration: `DECLARE name CURSOR FOR select`.
type DeclareCursorStmt struct {
	stmtNode

	Name        string
	Binary      bool
	Scroll      bool
	NoScroll    bool
	Hold        bool
	Asensitive  bool `json:",omitempty"`
	Insensitive bool `json:",omitempty"`
	Select      StmtNode
}

// Restore implements Node interface.
func (n *DeclareCursorStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("DECLARE ")
	ctx.WriteName(n.Name)
	if n.Binary {
		ctx.WriteKeyword(" BINARY")
	}
	if n.Asensitive {
		ctx.WriteKeyword(" ASENSITIVE")
	}
	if n.Insensitive {
		ctx.WriteKeyword(" INSENSITIVE")
	}
	if n.Scroll {
		ctx.WriteKeyword(" SCROLL")
	}
	if n.NoScroll {
		ctx.WriteKeyword(" NO SCROLL")
	}
	ctx.WriteKeyword(" CURSOR")
	if n.Hold {
		ctx.WriteKeyword(" WITH HOLD")
	}
	ctx.WriteKeyword(" FOR ")
	return n.Select.Restore(ctx)
}

// Accept implements Node Accept interface.
func (n *DeclareCursorStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DeclareCursorStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DeclareCursorStmt)
	node, ok := n.Select.Accept(v)
	if !ok {
		return n, false
	}
	n.Select = node.(StmtNode)
	return v.Leave(n)
}

// HandlerType is the action of a handler declaration.
type HandlerType int

// The handler actions.
const (
	HandlerContinue HandlerType = iota
	HandlerExit
	HandlerUndo
)

// HandlerTypeString returns the SQL keyword of the handler action.
func HandlerTypeString(t HandlerType) string {
	switch t {
	case HandlerExit:
		return "EXIT"
	case HandlerUndo:
		return "UNDO"
	default:
		return "CONTINUE"
	}
}

// DeclareHandlerStmt is a handler declaration:
// `DECLARE {CONTINUE|EXIT|UNDO} HANDLER FOR condition [, condition]... stmt`.
type DeclareHandlerStmt struct {
	stmtNode

	Action     HandlerType
	Conditions []*HandlerCondition
	Stmt       StmtNode
}

// Restore implements Node interface.
func (n *DeclareHandlerStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("DECLARE ")
	ctx.WriteKeyword(HandlerTypeString(n.Action))
	ctx.WriteKeyword(" HANDLER FOR ")
	for i, c := range n.Conditions {
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if err := c.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore DeclareHandlerStmt.Conditions")
		}
	}
	ctx.WritePlain(" ")
	return n.Stmt.Restore(ctx)
}

// Accept implements Node Accept interface.
func (n *DeclareHandlerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DeclareHandlerStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DeclareHandlerStmt)
	node, ok := n.Stmt.Accept(v)
	if !ok {
		return n, false
	}
	n.Stmt = node.(StmtNode)
	return v.Leave(n)
}

// IfClause is a single branch of an IfStmt.
type IfClause struct {
	Condition ExprNode
	List      []StmtNode
}

// IfStmt is an `IF ... THEN ... [ELSEIF ...] [ELSE ...] END IF` statement.
type IfStmt struct {
	stmtNode

	Conditions []*IfClause
	ElseList   []StmtNode
}

// Restore implements Node interface.
func (n *IfStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	for i, c := range n.Conditions {
		if i == 0 {
			ctx.WriteKeyword("IF ")
		} else {
			ctx.WriteKeyword(" ELSEIF ")
		}
		if err := c.Condition.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore IfStmt.Conditions")
		}
		ctx.WriteKeyword(" THEN ")
		if err := restoreStmtList(ctx, c.List); err != nil {
			return err
		}
	}
	if n.ElseList != nil {
		ctx.WriteKeyword(" ELSE ")
		if err := restoreStmtList(ctx, n.ElseList); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" END IF")
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *IfStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*IfStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*IfStmt)
	for _, c := range n.Conditions {
		node, ok := c.Condition.Accept(v)
		if !ok {
			return n, false
		}
		c.Condition = node.(ExprNode)
		list, ok := acceptStmtList(v, c.List)
		if !ok {
			return n, false
		}
		c.List = list
	}
	if n.ElseList != nil {
		list, ok := acceptStmtList(v, n.ElseList)
		if !ok {
			return n, false
		}
		n.ElseList = list
	}
	return v.Leave(n)
}

// CaseWhenStmt is a single WHEN branch of a CaseStmt.
type CaseWhenStmt struct {
	Expr ExprNode
	List []StmtNode
}

// CaseStmt is a `CASE ... WHEN ... THEN ... [ELSE ...] END CASE` statement.
type CaseStmt struct {
	stmtNode

	Value    ExprNode
	Whens    []*CaseWhenStmt
	ElseList []StmtNode
}

// Restore implements Node interface.
func (n *CaseStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("CASE")
	if n.Value != nil {
		ctx.WritePlain(" ")
		if err := n.Value.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore CaseStmt.Value")
		}
	}
	for _, w := range n.Whens {
		ctx.WriteKeyword(" WHEN ")
		if err := w.Expr.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore CaseStmt.Whens")
		}
		ctx.WriteKeyword(" THEN ")
		if err := restoreStmtList(ctx, w.List); err != nil {
			return err
		}
	}
	if n.ElseList != nil {
		ctx.WriteKeyword(" ELSE ")
		if err := restoreStmtList(ctx, n.ElseList); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" END CASE")
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *CaseStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*CaseStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*CaseStmt)
	if n.Value != nil {
		node, ok := n.Value.Accept(v)
		if !ok {
			return n, false
		}
		n.Value = node.(ExprNode)
	}
	for _, w := range n.Whens {
		node, ok := w.Expr.Accept(v)
		if !ok {
			return n, false
		}
		w.Expr = node.(ExprNode)
		list, ok := acceptStmtList(v, w.List)
		if !ok {
			return n, false
		}
		w.List = list
	}
	if n.ElseList != nil {
		list, ok := acceptStmtList(v, n.ElseList)
		if !ok {
			return n, false
		}
		n.ElseList = list
	}
	return v.Leave(n)
}

// WhileStmt is a `[label:] WHILE cond DO ... END WHILE [label]` statement.
type WhileStmt struct {
	stmtNode

	Label     string
	Condition ExprNode
	List      []StmtNode
}

// SetLabel implements LabeledStmt interface.
func (n *WhileStmt) SetLabel(label string) { n.Label = label }

// Restore implements Node interface.
func (n *WhileStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Label != "" {
		ctx.WriteName(n.Label)
		ctx.WritePlain(": ")
	}
	ctx.WriteKeyword("WHILE ")
	if err := n.Condition.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore WhileStmt.Condition")
	}
	ctx.WriteKeyword(" DO ")
	if err := restoreStmtList(ctx, n.List); err != nil {
		return err
	}
	ctx.WriteKeyword(" END WHILE")
	if n.Label != "" {
		ctx.WritePlain(" ")
		ctx.WriteName(n.Label)
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *WhileStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*WhileStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*WhileStmt)
	node, ok := n.Condition.Accept(v)
	if !ok {
		return n, false
	}
	n.Condition = node.(ExprNode)
	list, ok := acceptStmtList(v, n.List)
	if !ok {
		return n, false
	}
	n.List = list
	return v.Leave(n)
}

// RepeatStmt is a `[label:] REPEAT ... UNTIL cond END REPEAT [label]` statement.
type RepeatStmt struct {
	stmtNode

	Label     string
	Condition ExprNode
	List      []StmtNode
}

// SetLabel implements LabeledStmt interface.
func (n *RepeatStmt) SetLabel(label string) { n.Label = label }

// Restore implements Node interface.
func (n *RepeatStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Label != "" {
		ctx.WriteName(n.Label)
		ctx.WritePlain(": ")
	}
	ctx.WriteKeyword("REPEAT ")
	if err := restoreStmtList(ctx, n.List); err != nil {
		return err
	}
	ctx.WriteKeyword(" UNTIL ")
	if err := n.Condition.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore RepeatStmt.Condition")
	}
	ctx.WriteKeyword(" END REPEAT")
	if n.Label != "" {
		ctx.WritePlain(" ")
		ctx.WriteName(n.Label)
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *RepeatStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*RepeatStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*RepeatStmt)
	list, ok := acceptStmtList(v, n.List)
	if !ok {
		return n, false
	}
	n.List = list
	node, ok := n.Condition.Accept(v)
	if !ok {
		return n, false
	}
	n.Condition = node.(ExprNode)
	return v.Leave(n)
}

// LoopStmt is a `[label:] LOOP ... END LOOP [label]` statement.
type LoopStmt struct {
	stmtNode

	Label string
	List  []StmtNode
}

// SetLabel implements LabeledStmt interface.
func (n *LoopStmt) SetLabel(label string) { n.Label = label }

// Restore implements Node interface.
func (n *LoopStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Label != "" {
		ctx.WriteName(n.Label)
		ctx.WritePlain(": ")
	}
	ctx.WriteKeyword("LOOP ")
	if err := restoreStmtList(ctx, n.List); err != nil {
		return err
	}
	ctx.WriteKeyword(" END LOOP")
	if n.Label != "" {
		ctx.WritePlain(" ")
		ctx.WriteName(n.Label)
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *LoopStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*LoopStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*LoopStmt)
	list, ok := acceptStmtList(v, n.List)
	if !ok {
		return n, false
	}
	n.List = list
	return v.Leave(n)
}

// LeaveStmt is a `LEAVE label` statement.
type LeaveStmt struct {
	stmtNode

	Label string
}

// Restore implements Node interface.
func (n *LeaveStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("LEAVE ")
	ctx.WriteName(n.Label)
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *LeaveStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*LeaveStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(newNode)
}

// IterateStmt is an `ITERATE label` statement.
type IterateStmt struct {
	stmtNode

	Label string
}

// Restore implements Node interface.
func (n *IterateStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("ITERATE ")
	ctx.WriteName(n.Label)
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *IterateStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*IterateStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(newNode)
}

// OpenStmt is an `OPEN cursor_name` statement.
type OpenStmt struct {
	stmtNode

	Name string
}

// Restore implements Node interface.
func (n *OpenStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("OPEN ")
	ctx.WriteName(n.Name)
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *OpenStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*OpenStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(newNode)
}

// CloseStmt is a `CLOSE cursor_name` statement.
type CloseStmt struct {
	stmtNode

	Name string
}

// Restore implements Node interface.
func (n *CloseStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("CLOSE ")
	ctx.WriteName(n.Name)
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *CloseStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*CloseStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(newNode)
}

// FetchStmt is a `FETCH cursor_name INTO var [, var]...` statement.
type FetchStmt struct {
	stmtNode

	Name string
	Vars []string
}

// Restore implements Node interface.
func (n *FetchStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("FETCH ")
	ctx.WriteName(n.Name)
	ctx.WriteKeyword(" INTO ")
	for i, v := range n.Vars {
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if strings.HasPrefix(v, "@") {
			ctx.WritePlain(v)
		} else {
			ctx.WriteName(v)
		}
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *FetchStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*FetchStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	return v.Leave(newNode)
}

// SignalInfoItem is a `name = expr` item of a SIGNAL or RESIGNAL statement.
type SignalInfoItem struct {
	Name  string
	Value ExprNode
}

// SignalStmt is a `SIGNAL condition [SET item = expr, ...]` statement.
type SignalStmt struct {
	stmtNode

	Condition *HandlerCondition
	InfoItems []*SignalInfoItem
}

// Restore implements Node interface.
func (n *SignalStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("SIGNAL ")
	if err := n.Condition.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore SignalStmt.Condition")
	}
	if len(n.InfoItems) > 0 {
		ctx.WriteKeyword(" SET ")
		for i, item := range n.InfoItems {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			ctx.WriteName(item.Name)
			ctx.WritePlain(" = ")
			if err := item.Value.Restore(ctx); err != nil {
				return errors.Annotate(err, "An error occurred while restore SignalStmt.InfoItems")
			}
		}
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *SignalStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*SignalStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*SignalStmt)
	for _, item := range n.InfoItems {
		node, ok := item.Value.Accept(v)
		if !ok {
			return n, false
		}
		item.Value = node.(ExprNode)
	}
	return v.Leave(n)
}

// ResignalStmt is a `RESIGNAL [condition] [SET item = expr, ...]` statement.
type ResignalStmt struct {
	stmtNode

	Condition *HandlerCondition
	InfoItems []*SignalInfoItem
}

// Restore implements Node interface.
func (n *ResignalStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("RESIGNAL")
	if n.Condition != nil {
		ctx.WritePlain(" ")
		if err := n.Condition.Restore(ctx); err != nil {
			return errors.Annotate(err, "An error occurred while restore ResignalStmt.Condition")
		}
	}
	if len(n.InfoItems) > 0 {
		ctx.WriteKeyword(" SET ")
		for i, item := range n.InfoItems {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			ctx.WriteName(item.Name)
			ctx.WritePlain(" = ")
			if err := item.Value.Restore(ctx); err != nil {
				return errors.Annotate(err, "An error occurred while restore ResignalStmt.InfoItems")
			}
		}
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *ResignalStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ResignalStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ResignalStmt)
	for _, item := range n.InfoItems {
		node, ok := item.Value.Accept(v)
		if !ok {
			return n, false
		}
		item.Value = node.(ExprNode)
	}
	return v.Leave(n)
}
