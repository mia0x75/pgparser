package ast

import (
	"github.com/mia0x75/pgparser/errors"
	"github.com/mia0x75/pgparser/format"
)

var (
	_ DDLNode = &CreateServerStmt{}
	_ DDLNode = &AlterServerStmt{}
	_ DDLNode = &DropServerStmt{}
	_ Node    = &ServerOption{}
)

// ServerOption represents a single option of a foreign server definition.
type ServerOption struct {
	node

	Name   string
	Value  string
	Action int `json:",omitempty"`
}

// Restore implements Node interface.
func (n *ServerOption) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	switch n.Action {
	case int(DEFELEM_ADD):
		ctx.WriteKeyword("ADD ")
	case int(DEFELEM_SET):
		ctx.WriteKeyword("SET ")
	case int(DEFELEM_DROP):
		ctx.WriteKeyword("DROP ")
	case int(DEFELEM_UNSPEC):
	default:
		return errors.New("invalid server option action")
	}
	ctx.WriteName(n.Name)
	if n.Action == int(DEFELEM_DROP) {
		return ctx.Err()
	}
	ctx.WritePlain(" ")
	ctx.WriteString(n.Value)
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *ServerOption) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*ServerOption)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*ServerOption)
	return v.Leave(n)
}

// CreateServerStmt is a statement to create a foreign server.
type CreateServerStmt struct {
	ddlNode
	IfNotExists bool `json:",omitempty"`

	Name    string
	Wrapper string
	// ServerType is the optional TYPE clause; empty when absent.
	ServerType string
	// Version is the optional VERSION clause; empty when absent.
	Version string
	Options []*ServerOption
}

// Restore implements Node interface.
func (n *CreateServerStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("CREATE SERVER ")
	if n.IfNotExists {
		ctx.WriteKeyword("IF NOT EXISTS ")
	}
	ctx.WriteName(n.Name)
	if n.ServerType != "" {
		ctx.WriteKeyword(" TYPE ")
		ctx.WriteString(n.ServerType)
	}
	if n.Version != "" {
		ctx.WriteKeyword(" VERSION ")
		ctx.WriteString(n.Version)
	}
	ctx.WriteKeyword(" FOREIGN DATA WRAPPER ")
	ctx.WriteName(n.Wrapper)
	if len(n.Options) > 0 {
		ctx.WriteKeyword(" OPTIONS(")
		for i, opt := range n.Options {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if err := opt.Restore(ctx); err != nil {
				return errors.Annotate(err, "An error occurred while splicing CreateServerStmt")
			}
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *CreateServerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*CreateServerStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*CreateServerStmt)
	for i, opt := range n.Options {
		node, ok := opt.Accept(v)
		if !ok {
			return n, false
		}
		n.Options[i] = node.(*ServerOption)
	}
	return v.Leave(n)
}

// AlterServerStmt is a statement to alter a foreign server.
type AlterServerStmt struct {
	ddlNode

	Name string
	// Version is the optional VERSION clause; empty when absent.
	Version string
	Options []*ServerOption
}

// Restore implements Node interface.
func (n *AlterServerStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("ALTER SERVER ")
	ctx.WriteName(n.Name)
	if n.Version != "" {
		ctx.WriteKeyword(" VERSION ")
		ctx.WriteString(n.Version)
	}
	if len(n.Options) > 0 {
		ctx.WriteKeyword(" OPTIONS(")
		for i, opt := range n.Options {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if err := opt.Restore(ctx); err != nil {
				return errors.Annotate(err, "An error occurred while splicing AlterServerStmt")
			}
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *AlterServerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*AlterServerStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*AlterServerStmt)
	for i, opt := range n.Options {
		node, ok := opt.Accept(v)
		if !ok {
			return n, false
		}
		n.Options[i] = node.(*ServerOption)
	}
	return v.Leave(n)
}

// DropServerStmt is a statement to drop a foreign server.
type DropServerStmt struct {
	ddlNode
	AdditionalNames []string `json:",omitempty"`
	Cascade         bool     `json:",omitempty"`

	IfExists bool
	Name     string
}

// Restore implements Node interface.
func (n *DropServerStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	ctx.WriteKeyword("DROP SERVER ")
	if n.IfExists {
		ctx.WriteKeyword("IF EXISTS ")
	}
	ctx.WriteName(n.Name)
	for _, name := range n.AdditionalNames {
		ctx.WritePlain(", ")
		ctx.WriteName(name)
	}
	if n.Cascade {
		ctx.WriteKeyword(" CASCADE")
	}
	return ctx.Err()
}

// Accept implements Node Accept interface.
func (n *DropServerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*DropServerStmt)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*DropServerStmt)
	return v.Leave(n)
}
