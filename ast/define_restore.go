package ast

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

func restoreDefine(ctx *format.RestoreCtx, n *DefineStmt) error {
	var keyword string
	switch n.Kind {
	case OBJECT_AGGREGATE, OBJECT_COLLATION, OBJECT_TYPE, OBJECT_TSPARSER, OBJECT_TSDICTIONARY, OBJECT_TSTEMPLATE, OBJECT_TSCONFIGURATION:
		keyword = dropKeywords[n.Kind]
	case OBJECT_OPERATOR:
		keyword = "OPERATOR"
	default:
		return fmt.Errorf("%w: definition kind %d", ErrUnsupportedRestore, n.Kind)
	}
	if (n.Oldstyle || n.Replace) && n.Kind != OBJECT_AGGREGATE || n.IfNotExists && n.Kind != OBJECT_COLLATION ||
		(n.Args != nil) != (n.Kind == OBJECT_AGGREGATE && !n.Oldstyle) {
		return fmt.Errorf("inconsistent %s definition", keyword)
	}
	ctx.WriteKeyword("CREATE ")
	if n.Replace {
		ctx.WriteKeyword("OR REPLACE ")
	}
	ctx.WriteKeyword(keyword + " ")
	if n.IfNotExists {
		ctx.WriteKeyword("IF NOT EXISTS ")
	}
	if n.Kind == OBJECT_OPERATOR {
		if err := restoreDefineOperator(ctx, n.Defnames); err != nil {
			return err
		}
	} else if err := restoreNameList(ctx, n.Defnames); err != nil {
		return err
	}
	if n.Args != nil {
		if err := restoreAggregateArgs(ctx, n.Args); err != nil {
			return err
		}
	}
	if n.Kind == OBJECT_TYPE && n.Definition == nil {
		return ctx.Err()
	}
	if n.Kind == OBJECT_COLLATION && n.Definition != nil && len(n.Definition.Items) == 1 {
		if d, ok := n.Definition.Items[0].(*DefElem); ok && d != nil && d.Defname == "from" && d.Defnamespace == "" && d.Defaction == 0 {
			if source, ok := d.Arg.(*List); ok {
				ctx.WriteKeyword(" FROM ")
				return restoreNameList(ctx, source)
			}
		}
	}
	return restoreDefinition(ctx, n.Definition)
}

// The second slot holds the direct-argument count, or -1 without ORDER BY.
func restoreAggregateArgs(ctx *format.RestoreCtx, args *List) error {
	if len(args.Items) != 2 {
		return fmt.Errorf("invalid aggregate argument pair")
	}
	direct, ok := args.Items[1].(*Integer)
	if !ok || direct == nil || direct.Ival < -1 {
		return fmt.Errorf("invalid aggregate direct argument count")
	}
	if args.Items[0] == nil && direct.Ival == -1 {
		ctx.WritePlain("(*)")
		return ctx.Err()
	}
	params, ok := args.Items[0].(*List)
	if !ok || params == nil || len(params.Items) == 0 || direct.Ival >= int64(len(params.Items)) {
		return fmt.Errorf("invalid aggregate arguments")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WritePlain("(")
	for i, item := range params.Items {
		param, ok := item.(*FunctionParameter)
		if !ok || param == nil || param.Defexpr != nil || param.Mode == FUNC_PARAM_TABLE {
			return fmt.Errorf("invalid aggregate argument %d", i)
		}
		if int64(i) == direct.Ival {
			if i > 0 {
				ctx.WritePlain(" ")
			}
			ctx.WriteKeyword("ORDER BY ")
		} else if i > 0 {
			ctx.WritePlain(", ")
		}
		if err := param.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreDefineOperator(ctx *format.RestoreCtx, name *List) error {
	if name == nil || len(name.Items) == 0 {
		return fmt.Errorf("missing operator name")
	}
	last := len(name.Items) - 1
	op, ok := name.Items[last].(*String)
	if !ok || op == nil || op.Str == "" || strings.Trim(op.Str, "~!@#^&|`?+-*/%<>=") != "" ||
		strings.Contains(op.Str, "--") || strings.Contains(op.Str, "/*") {
		return fmt.Errorf("invalid operator symbol")
	}
	if last > 0 {
		if err := restoreNameList(ctx, &List{Items: name.Items[:last]}); err != nil {
			return err
		}
		ctx.WritePlain(".")
	}
	ctx.WritePlain(op.Str)
	return ctx.Err()
}

func restoreDefinition(ctx *format.RestoreCtx, options *List) error {
	if options == nil || len(options.Items) == 0 {
		return fmt.Errorf("missing definition options")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WritePlain(" (")
	for i, item := range options.Items {
		d, ok := item.(*DefElem)
		if !ok || d == nil || d.Defname == "" || d.Defnamespace != "" || d.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid definition option %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		switch arg := d.Arg.(type) {
		case *List:
			ctx.WriteName(d.Defname)
			ctx.WritePlain(" = ")
			qualified := arg != nil && len(arg.Items) > 1
			if qualified {
				ctx.WriteKeyword("OPERATOR(")
			}
			if err := restoreDefineOperator(ctx, arg); err != nil {
				return err
			}
			if qualified {
				ctx.WritePlain(")")
			}
		case nil, *String, *Integer, *Float, *DataType:
			if err := d.Restore(ctx); err != nil {
				return err
			}
		default:
			return fmt.Errorf("invalid definition argument %T", arg)
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreTSConfiguration(ctx *format.RestoreCtx, n *AlterTSConfigurationStmt) error {
	replace := n.Kind == ALTER_TSCONFIG_REPLACE_DICT || n.Kind == ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN
	drop := n.Kind == ALTER_TSCONFIG_DROP_MAPPING
	if n.Replace != replace || n.Override != (n.Kind == ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN) || n.MissingOk && !drop {
		return fmt.Errorf("inconsistent text search mapping flags")
	}
	if (n.Tokentype == nil) != (n.Kind == ALTER_TSCONFIG_REPLACE_DICT) || (n.Dicts == nil) != drop {
		return fmt.Errorf("inconsistent text search mapping targets")
	}
	if !drop && (len(n.Dicts.Items) == 0 || replace && len(n.Dicts.Items) != 2) {
		return fmt.Errorf("invalid text search dictionary count")
	}
	ctx.WriteKeyword("ALTER TEXT SEARCH CONFIGURATION ")
	if err := restoreNameList(ctx, n.Cfgname); err != nil {
		return err
	}
	switch n.Kind {
	case ALTER_TSCONFIG_ADD_MAPPING:
		ctx.WriteKeyword(" ADD MAPPING")
	case ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN, ALTER_TSCONFIG_REPLACE_DICT, ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN:
		ctx.WriteKeyword(" ALTER MAPPING")
	case ALTER_TSCONFIG_DROP_MAPPING:
		ctx.WriteKeyword(" DROP MAPPING")
		if n.MissingOk {
			ctx.WriteKeyword(" IF EXISTS")
		}
	default:
		return fmt.Errorf("invalid text search configuration action %d", n.Kind)
	}
	if n.Tokentype != nil {
		ctx.WriteKeyword(" FOR ")
		if err := restoreColumnNames(ctx, n.Tokentype); err != nil {
			return err
		}
	}
	if drop {
		return ctx.Err()
	}
	for i, item := range n.Dicts.Items {
		switch {
		case replace && i == 0:
			ctx.WriteKeyword(" REPLACE ")
		case replace || i == 0:
			ctx.WriteKeyword(" WITH ")
		default:
			ctx.WritePlain(", ")
		}
		dict, _ := item.(*List)
		if err := restoreNameList(ctx, dict); err != nil {
			return err
		}
	}
	return ctx.Err()
}

func restorePLang(ctx *format.RestoreCtx, n *CreatePLangStmt) error {
	if n.Plname == "" || n.Plhandler == nil && (n.Plinline != nil || n.Plvalidator != nil) {
		return fmt.Errorf("invalid language definition")
	}
	ctx.WriteKeyword("CREATE ")
	if n.Replace {
		ctx.WriteKeyword("OR REPLACE ")
	}
	if n.Pltrusted {
		ctx.WriteKeyword("TRUSTED ")
	}
	ctx.WriteKeyword("LANGUAGE ")
	ctx.WriteName(n.Plname)
	for _, h := range []struct {
		keyword string
		name    *List
	}{{" HANDLER ", n.Plhandler}, {" INLINE ", n.Plinline}, {" VALIDATOR ", n.Plvalidator}} {
		if h.name != nil {
			ctx.WriteKeyword(h.keyword)
			if err := restoreNameList(ctx, h.name); err != nil {
				return err
			}
		}
	}
	return ctx.Err()
}
