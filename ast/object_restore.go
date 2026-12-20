package ast

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

var alterObjectKeywords = map[ObjectType]string{
	OBJECT_AGGREGATE: "AGGREGATE", OBJECT_COLLATION: "COLLATION", OBJECT_CONVERSION: "CONVERSION",
	OBJECT_DATABASE: "DATABASE", OBJECT_DOMAIN: "DOMAIN", OBJECT_EVENT_TRIGGER: "EVENT TRIGGER",
	OBJECT_EXTENSION: "EXTENSION", OBJECT_FDW: "FOREIGN DATA WRAPPER", OBJECT_FOREIGN_SERVER: "SERVER",
	OBJECT_FOREIGN_TABLE: "FOREIGN TABLE", OBJECT_FUNCTION: "FUNCTION", OBJECT_INDEX: "INDEX",
	OBJECT_LANGUAGE: "LANGUAGE", OBJECT_LARGEOBJECT: "LARGE OBJECT", OBJECT_MATVIEW: "MATERIALIZED VIEW",
	OBJECT_OPCLASS: "OPERATOR CLASS", OBJECT_OPERATOR: "OPERATOR", OBJECT_OPFAMILY: "OPERATOR FAMILY",
	OBJECT_POLICY: "POLICY", OBJECT_PROCEDURE: "PROCEDURE", OBJECT_PUBLICATION: "PUBLICATION",
	OBJECT_ROLE: "ROLE", OBJECT_ROUTINE: "ROUTINE", OBJECT_RULE: "RULE", OBJECT_SCHEMA: "SCHEMA",
	OBJECT_SEQUENCE: "SEQUENCE", OBJECT_STATISTIC_EXT: "STATISTICS", OBJECT_SUBSCRIPTION: "SUBSCRIPTION",
	OBJECT_TABLE: "TABLE", OBJECT_TABLESPACE: "TABLESPACE", OBJECT_TRIGGER: "TRIGGER",
	OBJECT_TSCONFIGURATION: "TEXT SEARCH CONFIGURATION", OBJECT_TSDICTIONARY: "TEXT SEARCH DICTIONARY",
	OBJECT_TSPARSER: "TEXT SEARCH PARSER", OBJECT_TSTEMPLATE: "TEXT SEARCH TEMPLATE",
	OBJECT_TYPE: "TYPE", OBJECT_VIEW: "VIEW",
}

func restoreRename(ctx *format.RestoreCtx, n *RenameStmt) error {
	kind, object := n.RenameType, n.Object
	var member string
	switch kind {
	case OBJECT_COLUMN:
		kind, member = n.RelationType, "COLUMN"
	case OBJECT_ATTRIBUTE:
		kind, member = n.RelationType, "ATTRIBUTE"
	case OBJECT_DOMCONSTRAINT:
		kind, member = OBJECT_DOMAIN, "CONSTRAINT"
	case OBJECT_ROLE, OBJECT_SCHEMA, OBJECT_RULE, OBJECT_TRIGGER, OBJECT_POLICY:
		if n.Subname == "" || object != nil {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		object = &String{Str: n.Subname}
	default:
		if n.Subname != "" {
			return fmt.Errorf("unexpected RENAME subname")
		}
	}
	if n.Newname == "" || member != "" && n.Subname == "" {
		return fmt.Errorf("RENAME requires a name")
	}
	if n.Behavior != DROP_RESTRICT && (n.Behavior != DROP_CASCADE || n.RenameType != OBJECT_ATTRIBUTE) {
		return fmt.Errorf("invalid RENAME behavior %d", n.Behavior)
	}
	if err := restoreAlterTarget(ctx, kind, n.Relation, object, n.MissingOk, n.Only); err != nil {
		return err
	}
	ctx.WriteKeyword(" RENAME ")
	if member != "" {
		ctx.WriteKeyword(member + " ")
		ctx.WriteName(n.Subname)
		ctx.WritePlain(" ")
	}
	ctx.WriteKeyword("TO ")
	ctx.WriteName(n.Newname)
	if n.Behavior == DROP_CASCADE {
		ctx.WriteKeyword(" CASCADE")
	}
	return ctx.Err()
}

func restoreAlterTarget(ctx *format.RestoreCtx, kind ObjectType, relation *TableName, object Node, missing, only bool) error {
	keyword := alterObjectKeywords[kind]
	if keyword == "" {
		return fmt.Errorf("%w for ALTER object type %d", ErrUnsupportedRestore, kind)
	}
	ctx.WriteKeyword("ALTER " + keyword + " ")
	if relation != nil {
		if len(relation.Name.Parts) == 0 || only && kind != OBJECT_TABLE && kind != OBJECT_FOREIGN_TABLE {
			return fmt.Errorf("invalid ALTER %s relation", keyword)
		}
		switch kind {
		case OBJECT_RULE, OBJECT_POLICY, OBJECT_TRIGGER:
			name, ok := object.(*String)
			if !ok || name == nil || name.Str == "" || missing {
				return fmt.Errorf("invalid ALTER %s target", keyword)
			}
			ctx.WriteName(name.Str)
			ctx.WriteKeyword(" ON ")
		case OBJECT_TABLE, OBJECT_FOREIGN_TABLE, OBJECT_INDEX, OBJECT_SEQUENCE, OBJECT_VIEW, OBJECT_MATVIEW, OBJECT_TYPE:
			if object != nil {
				return fmt.Errorf("conflicting ALTER %s targets", keyword)
			}
			if missing {
				ctx.WriteKeyword("IF EXISTS ")
			}
			if only {
				ctx.WriteKeyword("ONLY ")
			}
		default:
			return fmt.Errorf("unexpected ALTER %s relation", keyword)
		}
		return relation.Restore(ctx)
	}
	if !nodePresent(object) || missing || only {
		return fmt.Errorf("invalid ALTER %s target", keyword)
	}
	switch kind {
	case OBJECT_AGGREGATE, OBJECT_FUNCTION, OBJECT_PROCEDURE, OBJECT_ROUTINE, OBJECT_OPERATOR:
		signature, ok := object.(*ObjectWithArgs)
		if !ok {
			return fmt.Errorf("invalid ALTER %s signature", keyword)
		}
		defer preserveQuerySyntax(ctx)()
		if kind == OBJECT_OPERATOR {
			return restoreAlterOperatorSignature(ctx, signature)
		}
		return restoreAlterRoutineSignature(ctx, signature, kind == OBJECT_AGGREGATE)
	case OBJECT_OPCLASS, OBJECT_OPFAMILY:
		list, ok := object.(*List)
		if !ok || len(list.Items) < 2 {
			return fmt.Errorf("invalid ALTER %s name", keyword)
		}
		method, ok := list.Items[0].(*String)
		if !ok || method == nil || method.Str == "" {
			return fmt.Errorf("invalid ALTER %s access method", keyword)
		}
		if err := restoreNameList(ctx, &List{Items: list.Items[1:]}); err != nil {
			return err
		}
		ctx.WriteKeyword(" USING ")
		ctx.WriteName(method.Str)
	case OBJECT_COLLATION, OBJECT_CONVERSION, OBJECT_DOMAIN, OBJECT_STATISTIC_EXT, OBJECT_TYPE,
		OBJECT_TSPARSER, OBJECT_TSDICTIONARY, OBJECT_TSTEMPLATE, OBJECT_TSCONFIGURATION:
		list, _ := object.(*List)
		return restoreNameList(ctx, list)
	case OBJECT_LARGEOBJECT:
		switch object.(type) {
		case *Integer, *Float:
			return object.Restore(ctx)
		default:
			return fmt.Errorf("invalid large object identifier")
		}
	case OBJECT_DATABASE, OBJECT_EVENT_TRIGGER, OBJECT_EXTENSION, OBJECT_FDW, OBJECT_FOREIGN_SERVER,
		OBJECT_LANGUAGE, OBJECT_PUBLICATION, OBJECT_ROLE, OBJECT_SCHEMA, OBJECT_SUBSCRIPTION, OBJECT_TABLESPACE:
		name, ok := object.(*String)
		if !ok || name.Str == "" {
			return fmt.Errorf("invalid ALTER %s name", keyword)
		}
		ctx.WriteName(name.Str)
	default:
		return fmt.Errorf("missing ALTER %s relation", keyword)
	}
	return ctx.Err()
}

func restoreAlterRoutineSignature(ctx *format.RestoreCtx, n *ObjectWithArgs, aggregate bool) error {
	if n.Objargs == nil {
		if aggregate || n.ArgOptions != nil {
			return fmt.Errorf("missing routine arguments")
		}
		return n.Restore(ctx)
	}
	if n.ArgsUnspecified || n.ArgOptions != nil && len(n.ArgOptions) != len(n.Objargs.Items) {
		return fmt.Errorf("inconsistent routine signature")
	}
	if err := restoreNameList(ctx, n.Objname); err != nil {
		return err
	}
	return restoreRoutineArguments(ctx, n, aggregate)
}

func restoreRoutineArguments(ctx *format.RestoreCtx, n *ObjectWithArgs, aggregate bool) error {
	if n.Objargs == nil || n.ArgOptions != nil && len(n.ArgOptions) != len(n.Objargs.Items) {
		return fmt.Errorf("inconsistent routine signature")
	}
	ctx.WritePlain("(")
	for i, item := range n.Objargs.Items {
		if _, star := item.(*A_Star); star && aggregate && len(n.Objargs.Items) == 1 && n.ArgOptions == nil {
			if err := item.Restore(ctx); err != nil {
				return err
			}
			continue
		}
		var opt SignatureArg
		if n.ArgOptions != nil {
			opt = n.ArgOptions[i]
		}
		if opt.OrderBy {
			if !aggregate {
				return fmt.Errorf("unexpected ORDER BY in routine signature")
			}
			if i > 0 {
				ctx.WritePlain(" ")
			}
			ctx.WriteKeyword("ORDER BY ")
		} else if i > 0 {
			ctx.WritePlain(", ")
		}
		tp, ok := item.(TypeNode)
		if !ok || !nodePresent(tp) {
			return fmt.Errorf("invalid routine argument %d", i)
		}
		if opt.Mode == 0 {
			opt.Mode = FUNC_PARAM_IN
		}
		arg := FunctionParameter{Name: opt.Name, Mode: opt.Mode, ExplicitIn: opt.ExplicitIn, ArgType: tp}
		if err := arg.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAlterOperatorSignature(ctx *format.RestoreCtx, n *ObjectWithArgs) error {
	if n.Objname == nil || len(n.Objname.Items) == 0 || n.ArgsUnspecified || n.Objargs == nil || len(n.Objargs.Items) != 2 ||
		n.Objargs.Items[0] == nil && n.Objargs.Items[1] == nil {
		return fmt.Errorf("invalid operator signature")
	}
	parts := n.Objname.Items
	op, ok := parts[len(parts)-1].(*String)
	if !ok || op == nil || op.Str == "" || strings.Trim(op.Str, "~!@#^&|`?+-*/%<>=") != "" || strings.Contains(op.Str, "--") || strings.Contains(op.Str, "/*") {
		return fmt.Errorf("invalid operator name")
	}
	if len(parts) > 1 {
		if err := restoreNameList(ctx, &List{Items: parts[:len(parts)-1]}); err != nil {
			return err
		}
		ctx.WritePlain(".")
	}
	ctx.WritePlain(op.Str + " (")
	for i, arg := range n.Objargs.Items {
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if arg == nil {
			ctx.WriteKeyword("NONE")
			continue
		}
		tp, ok := arg.(*DataType)
		if !ok {
			return fmt.Errorf("invalid operator argument %d", i)
		}
		if err := tp.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}
