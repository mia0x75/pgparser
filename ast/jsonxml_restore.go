package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func restoreSQLSyntaxCall(ctx *format.RestoreCtx, n *FuncCall) error {
	if len(n.Funcname.Items) != 2 || n.Args == nil {
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
	}
	schema, _ := n.Funcname.Items[0].(*String)
	name, _ := n.Funcname.Items[1].(*String)
	if schema == nil || schema.Str != "pg_catalog" || name == nil {
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
	}
	args := n.Args.Items
	if len(args) == 0 || !nodePresent(args[0]) {
		return fmt.Errorf("missing argument for %s", name.Str)
	}
	switch {
	case name.Str == "pg_collation_for" && len(args) == 1:
		return restoreListCall(ctx, "COLLATION FOR ", n.Args)
	case name.Str == "xmlexists" && len(args) == 2 && nodePresent(args[1]):
		ctx.WriteKeyword("XMLEXISTS(")
		if err := args[0].Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(" PASSING ")
		if err := args[1].Restore(ctx); err != nil {
			return err
		}
	case name.Str == "normalize" && len(args) <= 2:
		ctx.WriteKeyword("NORMALIZE(")
		if err := args[0].Restore(ctx); err != nil {
			return err
		}
		if len(args) == 2 {
			form, ok := args[1].(ValueExpr)
			if !ok || !nodePresent(form) {
				return fmt.Errorf("missing normalization form")
			}
			switch value := form.GetString(); value {
			case "NFC", "NFD", "NFKC", "NFKD":
				ctx.WriteKeyword(", " + value)
			default:
				return fmt.Errorf("%w: normalization form %q", ErrUnsupportedRestore, value)
			}
		}
	default:
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreXMLOption(ctx *format.RestoreCtx, option XmlOptionType) error {
	switch option {
	case XMLOPTION_DOCUMENT:
		ctx.WriteKeyword("DOCUMENT ")
	case XMLOPTION_CONTENT:
		ctx.WriteKeyword("CONTENT ")
	default:
		return fmt.Errorf("%w: XML option %d", ErrUnsupportedRestore, option)
	}
	return ctx.Err()
}

func restoreXMLSerialize(ctx *format.RestoreCtx, n *XmlSerialize) error {
	if !nodePresent(n.Expr) || !nodePresent(n.TypeName) {
		return fmt.Errorf("missing XMLSERIALIZE expression or type")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("XMLSERIALIZE(")
	if err := restoreXMLOption(ctx, n.Xmloption); err != nil {
		return err
	}
	if err := n.Expr.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" AS ")
	if err := n.TypeName.Restore(ctx); err != nil {
		return err
	}
	if n.Indent {
		ctx.WriteKeyword(" INDENT")
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreDocumentPredicate(ctx *format.RestoreCtx, n *XmlExpr, not bool) error {
	if n.Args == nil || len(n.Args.Items) != 1 || !nodePresent(n.Args.Items[0]) {
		return fmt.Errorf("invalid IS DOCUMENT argument")
	}
	if err := n.Args.Items[0].Restore(ctx); err != nil {
		return err
	}
	if not {
		ctx.WriteKeyword(" IS NOT DOCUMENT")
	} else {
		ctx.WriteKeyword(" IS DOCUMENT")
	}
	return ctx.Err()
}

func restoreXMLNamedArgs(ctx *format.RestoreCtx, args *List) error {
	if args == nil || len(args.Items) == 0 {
		return fmt.Errorf("missing XML attributes")
	}
	for i, item := range args.Items {
		target, ok := item.(*ResTarget)
		if !ok || target == nil || !nodePresent(target.Val) || target.Indirection != nil {
			return fmt.Errorf("invalid XML attribute %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		if err := target.Val.Restore(ctx); err != nil {
			return err
		}
		if target.Name != "" {
			ctx.WriteKeyword(" AS ")
			ctx.WriteName(target.Name)
		}
	}
	return ctx.Err()
}

func restoreXML(ctx *format.RestoreCtx, n *XmlExpr) error {
	defer preserveQuerySyntax(ctx)()
	var args []Node
	if n.Args != nil {
		args = n.Args.Items
		for i, arg := range args {
			if !nodePresent(arg) {
				return fmt.Errorf("missing XML argument %d", i)
			}
		}
	}
	switch n.Op {
	case IS_DOCUMENT:
		return restoreDocumentPredicate(ctx, n, false)
	case IS_XMLCONCAT:
		return restoreListCall(ctx, "XMLCONCAT", n.Args)
	case IS_XMLELEMENT, IS_XMLPI:
		if n.Name == "" {
			return fmt.Errorf("missing XML name")
		}
		if n.Op == IS_XMLPI {
			if len(args) > 1 || n.NamedArgs != nil {
				return fmt.Errorf("invalid XMLPI arguments")
			}
			ctx.WriteKeyword("XMLPI(NAME ")
		} else {
			ctx.WriteKeyword("XMLELEMENT(NAME ")
		}
		ctx.WriteName(n.Name)
		if n.NamedArgs != nil {
			ctx.WriteKeyword(", XMLATTRIBUTES(")
			if err := restoreXMLNamedArgs(ctx, n.NamedArgs); err != nil {
				return err
			}
			ctx.WritePlain(")")
		}
		if len(args) != 0 {
			ctx.WritePlain(", ")
			if err := n.Args.Restore(ctx); err != nil {
				return err
			}
		}
	case IS_XMLFOREST:
		ctx.WriteKeyword("XMLFOREST(")
		if err := restoreXMLNamedArgs(ctx, n.NamedArgs); err != nil {
			return err
		}
	case IS_XMLPARSE:
		if len(args) != 2 {
			return fmt.Errorf("invalid XMLPARSE arguments")
		}
		ctx.WriteKeyword("XMLPARSE(")
		if err := restoreXMLOption(ctx, n.Xmloption); err != nil {
			return err
		}
		if err := args[0].Restore(ctx); err != nil {
			return err
		}
		value, ok := args[1].(ValueExpr)
		if !ok {
			return fmt.Errorf("invalid XMLPARSE whitespace argument")
		}
		switch value.GetValue() {
		case true, int64(1):
			ctx.WriteKeyword(" PRESERVE WHITESPACE")
		case false, int64(0):
			ctx.WriteKeyword(" STRIP WHITESPACE")
		default:
			return fmt.Errorf("invalid XMLPARSE whitespace mode")
		}
	case IS_XMLROOT:
		if len(args) != 3 {
			return fmt.Errorf("invalid XMLROOT arguments")
		}
		ctx.WriteKeyword("XMLROOT(")
		if err := args[0].Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(", VERSION ")
		if version, ok := args[1].(ValueExpr); ok && version.GetValue() == nil {
			ctx.WriteKeyword("NO VALUE")
		} else if err := args[1].Restore(ctx); err != nil {
			return err
		}
		standalone, ok := args[2].(ValueExpr)
		if !ok {
			return fmt.Errorf("invalid XMLROOT standalone argument")
		}
		switch standalone.GetValue() {
		case int64(XML_STANDALONE_OMITTED):
		case int64(XML_STANDALONE_YES):
			ctx.WriteKeyword(", STANDALONE YES")
		case int64(XML_STANDALONE_NO):
			ctx.WriteKeyword(", STANDALONE NO")
		case int64(XML_STANDALONE_NO_VALUE):
			ctx.WriteKeyword(", STANDALONE NO VALUE")
		default:
			return fmt.Errorf("invalid XMLROOT standalone mode")
		}
	default:
		return fmt.Errorf("%w: XML operation %d", ErrUnsupportedRestore, n.Op)
	}
	ctx.WritePlain(")")
	return ctx.Err()
}
