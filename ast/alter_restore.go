package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func (n *AlterTableMoveAllStmt) restore(ctx *format.RestoreCtx) error {
	var kind string
	switch ObjectType(n.ObjType) {
	case OBJECT_TABLE:
		kind = "TABLE"
	case OBJECT_INDEX:
		kind = "INDEX"
	case OBJECT_MATVIEW:
		kind = "MATERIALIZED VIEW"
	default:
		return fmt.Errorf("%w: MOVE ALL object type %d", ErrUnsupportedRestore, n.ObjType)
	}
	if n.OrigTablespacename == "" || n.NewTablespacename == "" {
		return fmt.Errorf("MOVE ALL requires both tablespaces")
	}
	ctx.WriteKeyword("ALTER " + kind + " ALL IN TABLESPACE ")
	ctx.WriteName(n.OrigTablespacename)
	if n.Roles != nil {
		if len(n.Roles.Items) == 0 {
			return fmt.Errorf("OWNED BY requires roles")
		}
		ctx.WriteKeyword(" OWNED BY ")
		if err := n.Roles.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" SET TABLESPACE ")
	ctx.WriteName(n.NewTablespacename)
	if n.Nowait {
		ctx.WriteKeyword(" NOWAIT")
	}
	return ctx.Err()
}

func (n *AlterTableSpec) restorePGCommand(ctx *format.RestoreCtx) error {
	switch n.Subtype {
	case AT_DropConstraint:
		if n.Name == "" {
			return fmt.Errorf("DROP CONSTRAINT has no name")
		}
		ctx.WriteKeyword("DROP CONSTRAINT ")
		if n.MissingOk {
			ctx.WriteKeyword("IF EXISTS ")
		}
		ctx.WriteName(n.Name)
		return ctx.Err()
	case AT_SetAccessMethod:
		ctx.WriteKeyword("SET ACCESS METHOD ")
		if n.Name == "" {
			ctx.WriteKeyword("DEFAULT")
		} else {
			ctx.WriteName(n.Name)
		}
		return ctx.Err()
	case AT_SetCompression, AT_SetExpression, AT_DropExpression, AT_AddIdentity, AT_SetIdentity, AT_DropIdentity:
		if n.OldColumnName == nil || n.OldColumnName.Name == "" {
			return fmt.Errorf("ALTER command has no column name")
		}
		ctx.WriteKeyword("ALTER COLUMN ")
		ctx.WriteName(n.OldColumnName.Name)
	default:
		return fmt.Errorf("%w: ALTER operation %d", ErrUnsupportedRestore, n.Subtype)
	}
	switch n.Subtype {
	case AT_SetCompression:
		method, ok := n.Def.(*String)
		if !ok || method == nil || method.Str == "" {
			return fmt.Errorf("SET COMPRESSION has no method")
		}
		ctx.WriteKeyword(" SET COMPRESSION ")
		if method.Str == "default" {
			ctx.WriteKeyword("DEFAULT")
		} else {
			ctx.WriteName(method.Str)
		}
	case AT_SetExpression:
		expr, ok := n.Def.(ExprNode)
		if !ok || !nodePresent(expr) {
			return fmt.Errorf("SET EXPRESSION has no expression")
		}
		ctx.WriteKeyword(" SET EXPRESSION AS (")
		if err := expr.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	case AT_DropExpression, AT_DropIdentity:
		if n.Subtype == AT_DropExpression {
			ctx.WriteKeyword(" DROP EXPRESSION")
		} else {
			ctx.WriteKeyword(" DROP IDENTITY")
		}
		if n.MissingOk {
			ctx.WriteKeyword(" IF EXISTS")
		}
	case AT_AddIdentity:
		c, ok := n.Def.(*Constraint)
		if !ok || c == nil || c.Tp != ConstraintNoConstraint || c.GeneratedWhen != 'a' && c.GeneratedWhen != 'd' {
			return fmt.Errorf("ADD IDENTITY requires a generation mode")
		}
		ctx.WriteKeyword(" ADD ")
		return (&ColumnOption{Tp: ColumnOptionIdentity, GeneratedWhen: c.GeneratedWhen, SequenceOptions: c.SequenceOptions}).Restore(ctx)
	case AT_SetIdentity:
		options, ok := n.Def.(*List)
		if !ok || options == nil || len(options.Items) == 0 {
			return fmt.Errorf("ALTER IDENTITY requires options")
		}
		return restoreSequenceOptions(ctx, options, true)
	}
	return ctx.Err()
}
