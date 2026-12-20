package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func restoreTypedList[T Node](ctx *format.RestoreCtx, list *List) error {
	if list == nil || len(list.Items) == 0 {
		return fmt.Errorf("missing list items")
	}
	for i, item := range list.Items {
		if _, ok := item.(T); !ok || !nodePresent(item) {
			return fmt.Errorf("invalid list item %d: %T", i, item)
		}
	}
	return list.Restore(ctx)
}

func restoreLockTable(ctx *format.RestoreCtx, n *LockStmt) error {
	mode := map[int]string{
		AccessShareLock: "ACCESS SHARE", RowShareLock: "ROW SHARE", RowExclusiveLock: "ROW EXCLUSIVE",
		ShareUpdateExclusiveLock: "SHARE UPDATE EXCLUSIVE", ShareLock: "SHARE",
		ShareRowExclusiveLock: "SHARE ROW EXCLUSIVE", ExclusiveLock: "EXCLUSIVE", AccessExclusiveLock: "ACCESS EXCLUSIVE",
	}[n.Mode]
	if mode == "" {
		return fmt.Errorf("invalid lock mode %d", n.Mode)
	}
	ctx.WriteKeyword("LOCK TABLE ")
	if err := restoreTypedList[*TableSource](ctx, n.Relations); err != nil {
		return err
	}
	ctx.WriteKeyword(" IN " + mode + " MODE")
	if n.Nowait {
		ctx.WriteKeyword(" NOWAIT")
	}
	return ctx.Err()
}

func restoreSetResetClause(ctx *format.RestoreCtx, node Node) error {
	set, ok := node.(*VariableSetStmt)
	if !ok || set == nil || set.IsLocal {
		return fmt.Errorf("invalid SET or RESET clause")
	}
	ctx.WritePlain(" ")
	return set.Restore(ctx)
}

func restoreDropDatabase(ctx *format.RestoreCtx, n *DropdbStmt) error {
	if !n.Dbname.Present() {
		return fmt.Errorf("DROP DATABASE has no name")
	}
	ctx.WriteKeyword("DROP DATABASE ")
	if n.MissingOk {
		ctx.WriteKeyword("IF EXISTS ")
	}
	ctx.WriteIdent(n.Dbname)
	if n.Options == nil {
		return ctx.Err()
	}
	if len(n.Options.Items) == 0 {
		return fmt.Errorf("empty DROP DATABASE options")
	}
	ctx.WriteKeyword(" WITH (")
	for i, item := range n.Options.Items {
		opt, ok := item.(*DefElem)
		if !ok || opt == nil || opt.Defnamespace != "" || opt.Defaction != int(DEFELEM_UNSPEC) || opt.Defname != "force" || opt.Arg != nil {
			return fmt.Errorf("invalid DROP DATABASE option")
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		ctx.WriteKeyword("FORCE")
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restorePolicyTarget(ctx *format.RestoreCtx, command, name string, table *RangeVar) error {
	if name == "" || table == nil {
		return fmt.Errorf("missing policy name or table")
	}
	ctx.WriteKeyword(command)
	ctx.WriteName(name)
	ctx.WriteKeyword(" ON ")
	return table.Restore(ctx)
}

func restorePolicyClauses(ctx *format.RestoreCtx, roles *List, qual, check Node) error {
	defer preserveQuerySyntax(ctx)()
	if roles != nil {
		ctx.WriteKeyword(" TO ")
		if err := restoreTypedList[*RoleSpec](ctx, roles); err != nil {
			return err
		}
	}
	for _, clause := range []struct {
		keyword string
		expr    Node
	}{{" USING (", qual}, {" WITH CHECK (", check}} {
		if clause.expr == nil {
			continue
		}
		if _, ok := clause.expr.(ExprNode); !ok || !nodePresent(clause.expr) {
			return fmt.Errorf("invalid policy expression %T", clause.expr)
		}
		ctx.WriteKeyword(clause.keyword)
		if err := clause.expr.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

func listOption(item Node) (string, *List, error) {
	opt, ok := item.(*DefElem)
	if !ok || opt == nil || opt.Defname == "" || opt.Defnamespace != "" || opt.Defaction != int(DEFELEM_UNSPEC) {
		return "", nil, fmt.Errorf("invalid list option %T", item)
	}
	list, ok := opt.Arg.(*List)
	if !ok || list == nil || len(list.Items) == 0 {
		return "", nil, fmt.Errorf("invalid list for %s", opt.Defname)
	}
	return opt.Defname, list, nil
}

func restoreEventTrigger(ctx *format.RestoreCtx, n *CreateEventTrigStmt) error {
	if n.Trigname == "" || n.Eventname == "" || n.Whenclause != nil && len(n.Whenclause.Items) == 0 {
		return fmt.Errorf("invalid CREATE EVENT TRIGGER")
	}
	ctx.WriteKeyword("CREATE EVENT TRIGGER ")
	ctx.WriteName(n.Trigname)
	ctx.WriteKeyword(" ON ")
	ctx.WriteName(n.Eventname)
	if n.Whenclause != nil {
		ctx.WriteKeyword(" WHEN ")
		for i, item := range n.Whenclause.Items {
			name, values, err := listOption(item)
			if err != nil {
				return err
			}
			if i > 0 {
				ctx.WriteKeyword(" AND ")
			}
			ctx.WriteName(name)
			ctx.WriteKeyword(" IN (")
			if err := restoreTypedList[*String](ctx, values); err != nil {
				return err
			}
			ctx.WritePlain(")")
		}
	}
	ctx.WriteKeyword(" EXECUTE FUNCTION ")
	if err := restoreNameList(ctx, n.Funcname); err != nil {
		return err
	}
	ctx.WritePlain("()")
	return ctx.Err()
}

func restoreAlterGroup(ctx *format.RestoreCtx, n *AlterRoleStmt) error {
	if n.Role == nil || n.Options == nil || len(n.Options.Items) != 1 || n.Action != 1 && n.Action != -1 {
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
	}
	name, members, err := listOption(n.Options.Items[0])
	if err != nil {
		return err
	}
	if name != "rolemembers" {
		return fmt.Errorf("invalid ALTER GROUP option %q", name)
	}
	ctx.WriteKeyword("ALTER GROUP ")
	if err := n.Role.Restore(ctx); err != nil {
		return err
	}
	if n.Action == 1 {
		ctx.WriteKeyword(" ADD USER ")
	} else {
		ctx.WriteKeyword(" DROP USER ")
	}
	return restoreTypedList[*RoleSpec](ctx, members)
}

func restoreDefaultPrivileges(ctx *format.RestoreCtx, n *AlterDefaultPrivilegesStmt) error {
	a := n.Action
	if a == nil || len(a.Privs) == 0 || len(a.Users) == 0 || a.Objects != nil || a.TargetNodes != nil || a.Level != nil || a.WithGrant {
		return fmt.Errorf("invalid default privilege action")
	}
	target := map[ObjectTypeType]string{
		ObjectTypeTable: "TABLES", ObjectTypeFunction: "FUNCTIONS", ObjectTypeSequence: "SEQUENCES",
		ObjectTypeUserType: "TYPES", ObjectTypeSchema: "SCHEMAS",
	}[a.ObjectType]
	if target == "" || a.Behavior != DROP_RESTRICT && (a.IsGrant || a.Behavior != DROP_CASCADE) {
		return fmt.Errorf("invalid default privilege target or behavior")
	}
	ctx.WriteKeyword("ALTER DEFAULT PRIVILEGES ")
	if n.Options != nil {
		for _, item := range n.Options.Items {
			name, values, err := listOption(item)
			if err != nil {
				return err
			}
			switch name {
			case "schemas":
				ctx.WriteKeyword("IN SCHEMA ")
				err = restoreColumnNames(ctx, values)
			case "roles":
				ctx.WriteKeyword("FOR ROLE ")
				err = restoreTypedList[*RoleSpec](ctx, values)
			default:
				return fmt.Errorf("invalid default privilege option %q", name)
			}
			if err != nil {
				return err
			}
			ctx.WritePlain(" ")
		}
	}
	if a.IsGrant {
		ctx.WriteKeyword("GRANT ")
	} else {
		ctx.WriteKeyword("REVOKE ")
		if a.GrantOption {
			ctx.WriteKeyword("GRANT OPTION FOR ")
		}
	}
	for i, priv := range a.Privs {
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if err := priv.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" ON " + target)
	if a.IsGrant {
		ctx.WriteKeyword(" TO ")
	} else {
		ctx.WriteKeyword(" FROM ")
	}
	for i, user := range a.Users {
		if user == nil || user.Role == nil || user.AuthOpt != nil {
			return fmt.Errorf("invalid default privilege grantee")
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if err := user.Role.Restore(ctx); err != nil {
			return err
		}
	}
	if a.IsGrant && a.GrantOption {
		ctx.WriteKeyword(" WITH GRANT OPTION")
	}
	if a.Grantor != nil {
		ctx.WriteKeyword(" GRANTED BY ")
		if err := a.Grantor.Restore(ctx); err != nil {
			return err
		}
	}
	if a.Behavior == DROP_CASCADE {
		ctx.WriteKeyword(" CASCADE")
	}
	return ctx.Err()
}
