package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func restoreFdw(ctx *format.RestoreCtx, name string, functions, options *List, alter bool) error {
	if name == "" || alter && functions == nil && options == nil {
		return fmt.Errorf("incomplete foreign data wrapper statement")
	}
	ctx.WriteName(name)
	if functions != nil {
		if len(functions.Items) == 0 {
			return fmt.Errorf("empty foreign data wrapper function list")
		}
		for i, item := range functions.Items {
			def, ok := item.(*DefElem)
			if !ok || def == nil || def.Defnamespace != "" || def.Defaction != int(DEFELEM_UNSPEC) ||
				(def.Defname != "handler" && def.Defname != "validator") {
				return fmt.Errorf("invalid foreign data wrapper function %d", i)
			}
			if def.Arg == nil {
				ctx.WriteKeyword(" NO " + def.Defname)
				continue
			}
			parts, ok := def.Arg.(*List)
			if !ok {
				return fmt.Errorf("invalid %s name %T", def.Defname, def.Arg)
			}
			ctx.WriteKeyword(" " + def.Defname + " ")
			if err := restoreNameList(ctx, parts); err != nil {
				return err
			}
		}
	}
	return restoreForeignOptions(ctx, options, alter)
}

func restoreUserMapping(ctx *format.RestoreCtx, user *RoleSpec, server string, options *List, alter bool) error {
	if user == nil || user.Roletype == int(ROLESPEC_CSTRING) && user.Rolename.Name == "" ||
		server == "" || alter && options == nil {
		return fmt.Errorf("incomplete user mapping")
	}
	ctx.WriteKeyword("FOR ")
	if err := user.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" SERVER ")
	ctx.WriteName(server)
	return restoreForeignOptions(ctx, options, alter)
}

func restoreForeignOptions(ctx *format.RestoreCtx, options *List, alter bool) error {
	if options == nil {
		return ctx.Err()
	}
	for i, item := range options.Items {
		def, ok := item.(*DefElem)
		if !ok || def == nil || !alter && def.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid foreign option %d", i)
		}
		if def.Arg != nil {
			if value, ok := def.Arg.(*String); !ok || value == nil {
				return fmt.Errorf("invalid foreign option value %d", i)
			}
		}
	}
	ctx.WritePlain(" ")
	return restoreAlterOptions(ctx, options)
}

func restoreSubscriptionPublications(ctx *format.RestoreCtx, publications, options *List) error {
	if publications == nil {
		return fmt.Errorf("missing subscription publications")
	}
	ctx.WriteKeyword(" PUBLICATION ")
	if err := restoreColumnNames(ctx, publications); err != nil {
		return err
	}
	return restoreSubscriptionOptions(ctx, "WITH", options)
}

func restoreSubscriptionOptions(ctx *format.RestoreCtx, clause string, options *List) error {
	if options == nil {
		if clause != "WITH" {
			return fmt.Errorf("missing subscription %s options", clause)
		}
		return ctx.Err()
	}
	for i, item := range options.Items {
		def, ok := item.(*DefElem)
		if !ok || def == nil || def.Defnamespace != "" {
			return fmt.Errorf("invalid subscription option %d", i)
		}
		switch def.Arg.(type) {
		case nil, *String, *Integer, *Float, *DataType:
		default:
			return fmt.Errorf("%w: subscription option argument %T", ErrUnsupportedRestore, def.Arg)
		}
	}
	ctx.WriteKeyword(" " + clause + " ")
	defer preserveQuerySyntax(ctx)()
	return restoreRelOptions(ctx, options)
}

func restoreAlterSubscription(ctx *format.RestoreCtx, n *AlterSubscriptionStmt) error {
	if n.Subname == "" || n.Kind != ALTER_SUBSCRIPTION_CONNECTION && n.Conninfo != "" {
		return fmt.Errorf("invalid ALTER SUBSCRIPTION")
	}
	ctx.WriteKeyword("ALTER SUBSCRIPTION ")
	ctx.WriteName(n.Subname)
	action := map[AlterSubscriptionType]string{
		ALTER_SUBSCRIPTION_SET_PUBLICATION:  " SET",
		ALTER_SUBSCRIPTION_ADD_PUBLICATION:  " ADD",
		ALTER_SUBSCRIPTION_DROP_PUBLICATION: " DROP",
	}[n.Kind]
	if action != "" {
		ctx.WriteKeyword(action)
		return restoreSubscriptionPublications(ctx, n.Publication, n.Options)
	}
	if n.Publication != nil {
		return fmt.Errorf("unexpected subscription publication list")
	}
	switch n.Kind {
	case ALTER_SUBSCRIPTION_OPTIONS:
		return restoreSubscriptionOptions(ctx, "SET", n.Options)
	case ALTER_SUBSCRIPTION_SKIP:
		return restoreSubscriptionOptions(ctx, "SKIP", n.Options)
	case ALTER_SUBSCRIPTION_CONNECTION:
		if n.Options != nil {
			return fmt.Errorf("unexpected subscription connection options")
		}
		ctx.WriteKeyword(" CONNECTION ")
		ctx.WriteString(n.Conninfo)
	case ALTER_SUBSCRIPTION_REFRESH:
		ctx.WriteKeyword(" REFRESH PUBLICATION")
		return restoreSubscriptionOptions(ctx, "WITH", n.Options)
	case ALTER_SUBSCRIPTION_ENABLED:
		if n.Options == nil || len(n.Options.Items) != 1 {
			return fmt.Errorf("missing subscription enabled option")
		}
		def, ok := n.Options.Items[0].(*DefElem)
		if !ok || def == nil || def.Defname != "enabled" || def.Defnamespace != "" || def.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid subscription enabled option")
		}
		value, ok := def.Arg.(*Boolean)
		if !ok || value == nil {
			return fmt.Errorf("invalid subscription enabled value")
		}
		if value.Boolval {
			ctx.WriteKeyword(" ENABLE")
		} else {
			ctx.WriteKeyword(" DISABLE")
		}
	default:
		return fmt.Errorf("invalid subscription action %d", n.Kind)
	}
	return ctx.Err()
}
