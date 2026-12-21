package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func restoreCreateDomain(ctx *format.RestoreCtx, n *CreateDomainStmt) error {
	if !nodePresent(n.Typname) || n.Typname.TypeCore() == nil {
		return fmt.Errorf("CREATE DOMAIN has no base type")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE DOMAIN ")
	if err := restoreNameList(ctx, n.Domainname); err != nil {
		return err
	}
	ctx.WriteKeyword(" AS ")
	if err := n.Typname.Restore(ctx); err != nil {
		return err
	}
	if n.CollClause != nil {
		if n.CollClause.Arg != nil {
			return fmt.Errorf("unexpected expression in domain collation")
		}
		ctx.WriteKeyword(" COLLATE ")
		if err := restoreNameList(ctx, n.CollClause.Collname); err != nil {
			return err
		}
	}
	for _, option := range n.Constraints {
		if option == nil || (option.Tp == ColumnOptionCheck || option.Tp == ColumnOptionDefaultValue) && !nodePresent(option.Expr) {
			return fmt.Errorf("invalid domain constraint")
		}
		ctx.WritePlain(" ")
		if err := option.Restore(ctx); err != nil {
			return err
		}
	}
	return ctx.Err()
}

func restoreAlterDomain(ctx *format.RestoreCtx, n *AlterDomainStmt) error {
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("ALTER DOMAIN ")
	if err := restoreNameList(ctx, n.Typname); err != nil {
		return err
	}
	switch n.Subtype {
	case 'T':
		if n.Def == nil {
			ctx.WriteKeyword(" DROP DEFAULT")
			break
		}
		if _, ok := n.Def.(ExprNode); !ok || !nodePresent(n.Def) {
			return fmt.Errorf("invalid domain default")
		}
		ctx.WriteKeyword(" SET DEFAULT ")
		return n.Def.Restore(ctx)
	case 'N':
		ctx.WriteKeyword(" DROP NOT NULL")
	case 'O':
		ctx.WriteKeyword(" SET NOT NULL")
	case 'C':
		c, ok := n.Def.(*Constraint)
		if !ok || c == nil || c.Tp != ConstraintCheck && c.Tp != ConstraintNotNull {
			return fmt.Errorf("invalid ALTER DOMAIN constraint")
		}
		ctx.WriteKeyword(" ADD ")
		return c.Restore(ctx)
	case 'X', 'V':
		if n.Name == "" {
			return fmt.Errorf("missing domain constraint name")
		}
		if n.Subtype == 'V' {
			ctx.WriteKeyword(" VALIDATE CONSTRAINT ")
		} else {
			ctx.WriteKeyword(" DROP CONSTRAINT ")
			if n.MissingOk {
				ctx.WriteKeyword("IF EXISTS ")
			}
		}
		ctx.WriteName(n.Name)
		if n.Subtype == 'X' && n.Behavior == DROP_CASCADE {
			ctx.WriteKeyword(" CASCADE")
		} else if n.Behavior != DROP_RESTRICT {
			return fmt.Errorf("invalid domain drop behavior %d", n.Behavior)
		}
	default:
		return fmt.Errorf("%w: ALTER DOMAIN subtype %q", ErrUnsupportedRestore, n.Subtype)
	}
	return ctx.Err()
}

func restoreCreateType(ctx *format.RestoreCtx, stmt Node) error {
	var name Node
	var clause string
	var items *List
	switch n := stmt.(type) {
	case *CompositeTypeStmt:
		if n.Typevar == nil || n.Typevar.Relname == "" {
			return fmt.Errorf("%w: missing composite type name", ErrUnsupportedRestore)
		}
		name, clause, items = n.Typevar, " AS ", n.Coldeflist
	case *CreateEnumStmt:
		name, clause, items = n.TypeName, " AS ENUM ", n.Vals
	case *CreateRangeStmt:
		if n.Params == nil || len(n.Params.Items) == 0 {
			return fmt.Errorf("missing range parameters")
		}
		name, clause, items = n.TypeName, " AS RANGE ", n.Params
	default:
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
	}
	if table, ok := name.(*TableName); ok && (table == nil || len(table.Name.Parts) == 0) {
		return fmt.Errorf("missing type name")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE TYPE ")
	if err := name.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(clause)
	ctx.WritePlain("(")
	if items != nil {
		for i, item := range items.Items {
			var valid bool
			switch stmt.(type) {
			case *CompositeTypeStmt:
				column, ok := item.(*ColumnDef)
				valid = ok && column != nil && nodePresent(column.Type)
			case *CreateEnumStmt:
				_, valid = item.(*String)
			case *CreateRangeStmt:
				option, ok := item.(*DefElem)
				valid = ok && option != nil && option.Defnamespace == ""
			}
			if !valid || !nodePresent(item) {
				return fmt.Errorf("invalid CREATE TYPE element %d", i)
			}
		}
		if err := items.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAlterEnum(ctx *format.RestoreCtx, n *AlterEnumStmt) error {
	ctx.WriteKeyword("ALTER TYPE ")
	if err := restoreNameList(ctx, n.Typname); err != nil {
		return err
	}
	if n.HasOldval || n.Oldval != "" {
		if n.HasNeighbor || n.NewvalNeighbor != "" || n.SkipIfNewvalExists {
			return fmt.Errorf("conflicting ALTER TYPE enum actions")
		}
		ctx.WriteKeyword(" RENAME VALUE ")
		ctx.WriteString(n.Oldval)
		ctx.WriteKeyword(" TO ")
		ctx.WriteString(n.Newval)
		return ctx.Err()
	}
	ctx.WriteKeyword(" ADD VALUE ")
	if n.SkipIfNewvalExists {
		ctx.WriteKeyword("IF NOT EXISTS ")
	}
	ctx.WriteString(n.Newval)
	if n.HasNeighbor || n.NewvalNeighbor != "" {
		if n.NewvalIsAfter {
			ctx.WriteKeyword(" AFTER ")
		} else {
			ctx.WriteKeyword(" BEFORE ")
		}
		ctx.WriteString(n.NewvalNeighbor)
	}
	return ctx.Err()
}

func restoreCreateStats(ctx *format.RestoreCtx, n *CreateStatsStmt) error {
	if n.IfNotExists && n.Defnames == nil || n.Exprs == nil || len(n.Exprs.Items) == 0 || n.Relations == nil || len(n.Relations.Items) == 0 {
		return fmt.Errorf("incomplete CREATE STATISTICS")
	}
	if n.Stxcomment != "" {
		return fmt.Errorf("%w: inline statistics comment", ErrUnsupportedRestore)
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE STATISTICS")
	if n.IfNotExists {
		ctx.WriteKeyword(" IF NOT EXISTS")
	}
	if n.Defnames != nil {
		ctx.WritePlain(" ")
		if err := restoreNameList(ctx, n.Defnames); err != nil {
			return err
		}
	}
	if err := restoreAsColumns(ctx, n.StatTypes); err != nil {
		return err
	}
	ctx.WriteKeyword(" ON ")
	for _, item := range n.Exprs.Items {
		if _, ok := item.(*StatsElem); !ok {
			return fmt.Errorf("invalid statistics element %T", item)
		}
	}
	if err := n.Exprs.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" FROM ")
	for _, item := range n.Relations.Items {
		if _, ok := item.(ResultSetNode); !ok || !nodePresent(item) {
			return fmt.Errorf("invalid statistics relation %T", item)
		}
	}
	return n.Relations.Restore(ctx)
}

func restoreStatsElem(ctx *format.RestoreCtx, n *StatsElem) error {
	if n.Name != "" && n.Expr == nil {
		ctx.WriteName(n.Name)
		return ctx.Err()
	}
	if n.Name != "" || !nodePresent(n.Expr) {
		return fmt.Errorf("invalid statistics expression")
	}
	ctx.WritePlain("(")
	if err := n.Expr.Restore(ctx); err != nil {
		return err
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAlterStats(ctx *format.RestoreCtx, n *AlterStatsStmt) error {
	ctx.WriteKeyword("ALTER STATISTICS ")
	if n.MissingOk {
		ctx.WriteKeyword("IF EXISTS ")
	}
	if err := restoreNameList(ctx, n.Defnames); err != nil {
		return err
	}
	ctx.WriteKeyword(" SET STATISTICS ")
	if n.Default {
		ctx.WriteKeyword("DEFAULT")
	} else {
		ctx.WritePlainf("%d", n.Stxstattarget)
	}
	return ctx.Err()
}
