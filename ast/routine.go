package ast

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

type CreateFunctionStmt struct {
	ddlNode
	Name        *TableName
	Params      *List
	Returns     TypeNode
	ReturnTable *List
	Options     []*DefElem
	Body        Node
	OrReplace   bool
	IsProcedure bool
}

func (n *CreateFunctionStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Name == nil {
		return fmt.Errorf("routine has no name")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE ")
	if n.OrReplace {
		ctx.WriteKeyword("OR REPLACE ")
	}
	if n.IsProcedure {
		ctx.WriteKeyword("PROCEDURE ")
	} else {
		ctx.WriteKeyword("FUNCTION ")
	}
	if err := n.Name.Restore(ctx); err != nil {
		return err
	}
	ctx.WritePlain("(")
	if n.Params != nil {
		if err := n.Params.Restore(ctx); err != nil {
			return fmt.Errorf("routine parameters: %w", err)
		}
	}
	ctx.WritePlain(")")
	if n.ReturnTable != nil {
		ctx.WriteKeyword(" RETURNS TABLE (")
		if err := n.ReturnTable.Restore(ctx); err != nil {
			return fmt.Errorf("routine return columns: %w", err)
		}
		ctx.WritePlain(")")
	} else if n.Returns != nil {
		if !nodePresent(n.Returns) || n.Returns.TypeCore() == nil {
			return fmt.Errorf("routine return type is invalid")
		}
		ctx.WriteKeyword(" RETURNS ")
		if err := n.Returns.Restore(ctx); err != nil {
			return fmt.Errorf("routine return type: %w", err)
		}
	}
	if err := restoreRoutineOptions(ctx, n.Options); err != nil {
		return err
	}
	if n.Body != nil {
		ctx.WritePlain(" ")
		if err := n.Body.Restore(ctx); err != nil {
			return fmt.Errorf("routine body: %w", err)
		}
	}
	return ctx.Err()
}

func (n *CreateFunctionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	updated, skip := v.Enter(n)

	enteredNode, enteredOK := updated.(*CreateFunctionStmt)
	if !enteredOK || enteredNode == nil {
		return updated, false
	}
	n = enteredNode
	if skip {
		return v.Leave(updated)
	}
	n = updated.(*CreateFunctionStmt)
	if n.Name != nil {
		child, ok := n.Name.Accept(v)
		if !ok {
			return n, false
		}
		n.Name = child.(*TableName)
	}
	if n.Params != nil {
		child, ok := n.Params.Accept(v)
		if !ok {
			return n, false
		}
		n.Params = child.(*List)
	}
	if n.ReturnTable != nil {
		child, ok := n.ReturnTable.Accept(v)
		if !ok {
			return n, false
		}
		n.ReturnTable = child.(*List)
	}
	if n.Returns != nil {
		child, ok := acceptTypeNode(v, n.Returns)
		if !ok {
			return n, false
		}
		n.Returns = child
	}
	for i, option := range n.Options {
		if option == nil {
			continue
		}
		child, ok := option.Accept(v)
		if !ok {
			return n, false
		}
		n.Options[i] = child.(*DefElem)
	}
	if n.Body != nil {
		child, ok := n.Body.Accept(v)
		if !ok {
			return n, false
		}
		n.Body = child
	}
	return v.Leave(n)
}

type AlterFunctionStmt struct {
	ddlNode
	Func    Node
	Actions []*DefElem
	Objtype string
}

func (n *AlterFunctionStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}
	defer preserveQuerySyntax(ctx)()

	if n.Func == nil {
		return fmt.Errorf("ALTER routine has no signature")
	}
	switch n.Objtype {
	case "FUNCTION", "PROCEDURE", "ROUTINE":
	default:
		return fmt.Errorf("invalid routine kind %q", n.Objtype)
	}
	ctx.WriteKeyword("ALTER " + n.Objtype + " ")
	if err := n.Func.Restore(ctx); err != nil {
		return fmt.Errorf("routine signature: %w", err)
	}
	return restoreRoutineOptions(ctx, n.Actions)
}

// RestoreSignature writes the parenthesized argument types of a routine or operator.
func (n *ObjectWithArgs) RestoreSignature(ctx *format.RestoreCtx) error {
	if n.ArgsUnspecified {
		return ctx.Err()
	}
	defer preserveQuerySyntax(ctx)()
	if n.ArgOptions != nil {
		return restoreRoutineArguments(ctx, n, true)
	}
	ctx.WritePlain("(")
	if n.Objargs != nil {
		for i, arg := range n.Objargs.Items {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if arg == nil {
				ctx.WriteKeyword("NONE")
			} else if err := arg.Restore(ctx); err != nil {
				return err
			}
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func (n *AlterFunctionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	updated, skip := v.Enter(n)

	enteredNode, enteredOK := updated.(*AlterFunctionStmt)
	if !enteredOK || enteredNode == nil {
		return updated, false
	}
	n = enteredNode
	if skip {
		return v.Leave(updated)
	}
	n = updated.(*AlterFunctionStmt)
	if n.Func != nil {
		child, ok := n.Func.Accept(v)
		if !ok {
			return n, false
		}
		n.Func = child
	}
	for i, option := range n.Actions {
		if option == nil {
			continue
		}
		child, ok := option.Accept(v)
		if !ok {
			return n, false
		}
		n.Actions[i] = child.(*DefElem)
	}
	return v.Leave(n)
}

func restoreRoutineOptions(ctx *format.RestoreCtx, options []*DefElem) error {
	for _, option := range options {
		if option == nil {
			return fmt.Errorf("routine has a nil option")
		}
		ctx.WritePlain(" ")
		if err := restoreRoutineOption(ctx, option); err != nil {
			return fmt.Errorf("routine option %q: %w", option.Defname, err)
		}
	}
	return ctx.Err()
}

func restoreRoutineOption(ctx *format.RestoreCtx, option *DefElem) error {
	name := strings.ToLower(option.Defname)
	if option.Defnamespace != "" || option.Defaction != int(DEFELEM_UNSPEC) {
		return fmt.Errorf("invalid routine option metadata")
	}
	switch name {
	case "as", "transform":
		list, ok := option.Arg.(*List)
		if !ok || list == nil || len(list.Items) == 0 {
			return fmt.Errorf("option has no arguments")
		}
		ctx.WriteKeyword(option.Defname + " ")
		for i, item := range list.Items {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if item == nil {
				return fmt.Errorf("option has a nil argument")
			}
			if name == "transform" {
				ctx.WriteKeyword("FOR TYPE ")
			}
			if err := item.Restore(ctx); err != nil {
				return err
			}
		}
	case "language", "volatility", "parallel":
		arg, ok := option.Arg.(*String)
		if !ok || arg == nil || arg.Str == "" {
			return fmt.Errorf("option has no name")
		}
		switch name {
		case "language":
			ctx.WriteKeyword("LANGUAGE ")
			ctx.WriteName(arg.Str)
		case "volatility":
			switch strings.ToLower(arg.Str) {
			case "immutable", "stable", "volatile":
				ctx.WriteKeyword(arg.Str)
			default:
				return fmt.Errorf("invalid volatility %q", arg.Str)
			}
		case "parallel":
			switch strings.ToLower(arg.Str) {
			case "safe", "restricted", "unsafe":
				ctx.WriteKeyword("PARALLEL " + arg.Str)
			default:
				return fmt.Errorf("invalid parallel mode %q", arg.Str)
			}
		}
	case "strict", "security", "leakproof":
		arg, ok := option.Arg.(*Integer)
		if !ok || arg == nil || (arg.Ival != 0 && arg.Ival != 1) {
			return fmt.Errorf("option is not boolean")
		}
		on, off := "STRICT", "CALLED ON NULL INPUT"
		if name == "security" {
			on, off = "SECURITY DEFINER", "SECURITY INVOKER"
		}
		if name == "leakproof" {
			on, off = "LEAKPROOF", "NOT LEAKPROOF"
		}
		if arg.Ival == 1 {
			ctx.WriteKeyword(on)
		} else {
			ctx.WriteKeyword(off)
		}
	case "cost", "rows":
		if option.Arg == nil {
			return fmt.Errorf("option has no value")
		}
		ctx.WriteKeyword(option.Defname + " ")
		return option.Arg.Restore(ctx)
	case "window":
		arg, ok := option.Arg.(*Integer)
		if !ok || arg == nil || arg.Ival != 1 {
			return fmt.Errorf("WINDOW option is not enabled")
		}
		ctx.WriteKeyword("WINDOW")
	case "support":
		list, ok := option.Arg.(*List)
		if !ok {
			return fmt.Errorf("SUPPORT has no function name")
		}
		ctx.WriteKeyword("SUPPORT ")
		return restoreNameList(ctx, list)
	case "set":
		stmt, ok := option.Arg.(*VariableSetStmt)
		if !ok || stmt == nil {
			return fmt.Errorf("SET has no statement")
		}
		return stmt.Restore(ctx)
	default:
		return fmt.Errorf("%w: routine option %q", ErrUnsupportedRestore, option.Defname)
	}
	return ctx.Err()
}

type ReturnStmt struct {
	stmtNode
	Expr ExprNode
}

func (n *ReturnStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.Expr == nil {
		return fmt.Errorf("RETURN has no expression")
	}
	ctx.WriteKeyword("RETURN ")
	return n.Expr.Restore(ctx)
}

func (n *ReturnStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	updated, skip := v.Enter(n)

	enteredNode, enteredOK := updated.(*ReturnStmt)
	if !enteredOK || enteredNode == nil {
		return updated, false
	}
	n = enteredNode
	if skip {
		return v.Leave(updated)
	}
	n = updated.(*ReturnStmt)
	if n.Expr != nil {
		child, ok := n.Expr.Accept(v)
		if !ok {
			return n, false
		}
		n.Expr = child.(ExprNode)
	}
	return v.Leave(n)
}
