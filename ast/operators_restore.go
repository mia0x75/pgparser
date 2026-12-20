package ast

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

func restoreOpSymbol(ctx *format.RestoreCtx, name *List) error {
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

func restoreOperatorSignature(ctx *format.RestoreCtx, op *ObjectWithArgs) error {
	if op.ArgsUnspecified || op.ArgOptions != nil {
		return fmt.Errorf("invalid operator signature")
	}
	if err := restoreOpSymbol(ctx, op.Objname); err != nil || op.Objargs == nil {
		return err
	}
	args := op.Objargs.Items
	if len(args) != 2 || args[0] == nil && args[1] == nil {
		return fmt.Errorf("invalid operator operands")
	}
	ctx.WritePlain(" (")
	for i, arg := range args {
		if i != 0 {
			ctx.WritePlain(", ")
		}
		if arg == nil {
			ctx.WriteKeyword("NONE")
			continue
		}
		tp, ok := arg.(*DataType)
		if !ok {
			return fmt.Errorf("invalid operator operand %T", arg)
		}
		if err := tp.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAlterOperator(ctx *format.RestoreCtx, n *AlterOperatorStmt) error {
	defer preserveQuerySyntax(ctx)()
	if n.Opername == nil || n.Opername.Objargs == nil || n.Options == nil || len(n.Options.Items) == 0 {
		return fmt.Errorf("incomplete ALTER OPERATOR")
	}
	ctx.WriteKeyword("ALTER OPERATOR ")
	if err := restoreOperatorSignature(ctx, n.Opername); err != nil {
		return err
	}
	ctx.WriteKeyword(" SET (")
	for i, item := range n.Options.Items {
		opt, ok := item.(*DefElem)
		if !ok || opt == nil || opt.Defname == "" || opt.Defnamespace != "" || opt.Defaction != int(DEFELEM_UNSPEC) || opt.ExplicitNone && opt.Arg != nil {
			return fmt.Errorf("invalid operator option")
		}
		if i != 0 {
			ctx.WritePlain(", ")
		}
		if opt.ExplicitNone {
			ctx.WriteName(opt.Defname)
			ctx.WriteKeyword(" = NONE")
		} else if op, ok := opt.Arg.(*List); ok {
			ctx.WriteName(opt.Defname)
			ctx.WriteKeyword(" = OPERATOR(")
			if err := restoreOpSymbol(ctx, op); err != nil {
				return err
			}
			ctx.WritePlain(")")
		} else if err := opt.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreOpFamily(ctx *format.RestoreCtx, name *List, method string) error {
	if method == "" {
		return fmt.Errorf("operator family has no access method")
	}
	if err := restoreNameList(ctx, name); err != nil {
		return err
	}
	ctx.WriteKeyword(" USING ")
	ctx.WriteName(method)
	return ctx.Err()
}

func restoreOpClass(ctx *format.RestoreCtx, n *CreateOpClassStmt) error {
	defer preserveQuerySyntax(ctx)()
	if !nodePresent(n.Datatype) || n.Amname == "" {
		return fmt.Errorf("incomplete operator class")
	}
	ctx.WriteKeyword("CREATE OPERATOR CLASS ")
	if err := restoreNameList(ctx, n.Opclassname); err != nil {
		return err
	}
	if n.IsDefault {
		ctx.WriteKeyword(" DEFAULT")
	}
	ctx.WriteKeyword(" FOR TYPE ")
	if err := n.Datatype.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" USING ")
	ctx.WriteName(n.Amname)
	if n.Opfamilyname != nil {
		ctx.WriteKeyword(" FAMILY ")
		if err := restoreNameList(ctx, n.Opfamilyname); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" AS ")
	return restoreOpClassItems(ctx, n.Items, false)
}

func restoreOpClassItems(ctx *format.RestoreCtx, items *List, drop bool) error {
	if items == nil || len(items.Items) == 0 {
		return fmt.Errorf("missing operator class members")
	}
	for _, node := range items.Items {
		item, ok := node.(*CreateOpClassItem)
		if !ok || item == nil || drop != (item.Name == nil && item.Itemtype != OPCLASS_ITEM_STORAGETYPE) {
			return fmt.Errorf("invalid operator class member")
		}
	}
	return items.Restore(ctx)
}

func restoreOpClassItem(ctx *format.RestoreCtx, n *CreateOpClassItem) error {
	defer preserveQuerySyntax(ctx)()
	if n.Itemtype == OPCLASS_ITEM_STORAGETYPE {
		if !nodePresent(n.Storedtype) || n.Name != nil || n.ClassArgs != nil || n.OrderFamily != nil || n.Number != 0 {
			return fmt.Errorf("invalid operator class storage")
		}
		ctx.WriteKeyword("STORAGE ")
		return n.Storedtype.Restore(ctx)
	}
	if n.Storedtype != nil || n.Number < 0 || n.Name == nil && (n.ClassArgs == nil || n.OrderFamily != nil) {
		return fmt.Errorf("invalid operator class member")
	}
	switch n.Itemtype {
	case OPCLASS_ITEM_OPERATOR:
		if n.Name != nil && n.ClassArgs != nil {
			return fmt.Errorf("unexpected class arguments for operator")
		}
		ctx.WriteKeyword("OPERATOR ")
	case OPCLASS_ITEM_FUNCTION:
		if n.OrderFamily != nil {
			return fmt.Errorf("unexpected order family for function")
		}
		ctx.WriteKeyword("FUNCTION ")
	default:
		return fmt.Errorf("unknown operator class member %d", n.Itemtype)
	}
	ctx.WritePlainf("%d ", n.Number)
	if n.ClassArgs != nil {
		if len(n.ClassArgs.Items) == 0 {
			return fmt.Errorf("empty operator class arguments")
		}
		for _, arg := range n.ClassArgs.Items {
			if _, ok := arg.(TypeNode); !ok || !nodePresent(arg) {
				return fmt.Errorf("invalid operator class argument %T", arg)
			}
		}
		ctx.WritePlain("(")
		if err := n.ClassArgs.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
		if n.Name == nil {
			return ctx.Err()
		}
		ctx.WritePlain(" ")
	}
	if n.Itemtype == OPCLASS_ITEM_FUNCTION {
		return n.Name.Restore(ctx)
	}
	if err := restoreOperatorSignature(ctx, n.Name); err != nil {
		return err
	}
	if n.OrderFamily != nil {
		ctx.WriteKeyword(" FOR ORDER BY ")
		return restoreNameList(ctx, n.OrderFamily)
	}
	return ctx.Err()
}

func restoreCastTypes(ctx *format.RestoreCtx, source, target TypeNode) error {
	if !nodePresent(source) || !nodePresent(target) {
		return fmt.Errorf("missing cast type")
	}
	ctx.WritePlain("(")
	if err := source.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" AS ")
	if err := target.Restore(ctx); err != nil {
		return err
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreCreateCast(ctx *format.RestoreCtx, n *CreateCastStmt) error {
	defer preserveQuerySyntax(ctx)()
	if n.Inout && n.Func != nil {
		return fmt.Errorf("conflicting cast methods")
	}
	ctx.WriteKeyword("CREATE CAST ")
	if err := restoreCastTypes(ctx, n.Sourcetype, n.Targettype); err != nil {
		return err
	}
	switch {
	case n.Inout:
		ctx.WriteKeyword(" WITH INOUT")
	case n.Func != nil:
		ctx.WriteKeyword(" WITH FUNCTION ")
		if err := n.Func.Restore(ctx); err != nil {
			return err
		}
	default:
		ctx.WriteKeyword(" WITHOUT FUNCTION")
	}
	switch n.Context {
	case COERCION_IMPLICIT:
		ctx.WriteKeyword(" AS IMPLICIT")
	case COERCION_ASSIGNMENT:
		ctx.WriteKeyword(" AS ASSIGNMENT")
	case COERCION_EXPLICIT:
	default:
		return fmt.Errorf("invalid cast context %d", n.Context)
	}
	return ctx.Err()
}

func restoreTransformTarget(ctx *format.RestoreCtx, tp TypeNode, lang string) error {
	if !nodePresent(tp) || lang == "" {
		return fmt.Errorf("incomplete transform target")
	}
	ctx.WriteKeyword("FOR ")
	if err := tp.Restore(ctx); err != nil {
		return err
	}
	ctx.WriteKeyword(" LANGUAGE ")
	ctx.WriteName(lang)
	return ctx.Err()
}

func restoreCreateTransform(ctx *format.RestoreCtx, n *CreateTransformStmt) error {
	defer preserveQuerySyntax(ctx)()
	if n.Fromsql == nil && n.Tosql == nil {
		return fmt.Errorf("transform has no functions")
	}
	ctx.WriteKeyword("CREATE ")
	if n.Replace {
		ctx.WriteKeyword("OR REPLACE ")
	}
	ctx.WriteKeyword("TRANSFORM ")
	if err := restoreTransformTarget(ctx, n.TypeName, n.Lang); err != nil {
		return err
	}
	ctx.WritePlain(" (")
	if n.Fromsql != nil {
		ctx.WriteKeyword("FROM SQL WITH FUNCTION ")
		if err := n.Fromsql.Restore(ctx); err != nil {
			return err
		}
	}
	if n.Tosql != nil {
		if n.Fromsql != nil {
			ctx.WritePlain(", ")
		}
		ctx.WriteKeyword("TO SQL WITH FUNCTION ")
		if err := n.Tosql.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreTypedDrop(ctx *format.RestoreCtx, n *DropStmt) error {
	defer preserveQuerySyntax(ctx)()
	kind := ObjectType(n.RemoveType)
	switch kind {
	case OBJECT_OPCLASS, OBJECT_OPFAMILY:
		// The access method precedes the individual name components.
		if len(n.Objects) < 2 {
			return fmt.Errorf("missing operator class or family target")
		}
		for _, obj := range n.Objects {
			if obj == nil || len(obj.Name.Parts) != 1 || obj.Name.Parts[0].Name == "" {
				return fmt.Errorf("invalid operator class or family name")
			}
		}
		for i, obj := range n.Objects[1:] {
			if i > 0 {
				ctx.WritePlain(".")
			}
			ctx.WriteIdent(obj.Name.Parts[0])
		}
		ctx.WriteKeyword(" USING ")
		ctx.WriteIdent(n.Objects[0].Name.Parts[0])
	case OBJECT_CAST, OBJECT_TRANSFORM:
		if n.TargetNodes == nil || len(n.TargetNodes.Items) != 2 {
			return fmt.Errorf("missing cast or transform targets")
		}
		source, ok := n.TargetNodes.Items[0].(*DataType)
		if !ok || source == nil {
			return fmt.Errorf("invalid cast or transform source")
		}
		if kind == OBJECT_CAST {
			target, ok := n.TargetNodes.Items[1].(*DataType)
			if !ok || target == nil {
				return fmt.Errorf("invalid cast target")
			}
			if err := restoreCastTypes(ctx, source.Type, target.Type); err != nil {
				return err
			}
		} else {
			lang, ok := n.TargetNodes.Items[1].(*String)
			if !ok || lang == nil {
				return fmt.Errorf("invalid transform language")
			}
			if err := restoreTransformTarget(ctx, source.Type, lang.Str); err != nil {
				return err
			}
		}
	case OBJECT_AGGREGATE, OBJECT_ROUTINE, OBJECT_OPERATOR:
		if n.TargetNodes == nil || len(n.TargetNodes.Items) == 0 {
			return fmt.Errorf("missing DROP signatures")
		}
		for _, node := range n.TargetNodes.Items {
			obj, ok := node.(*ObjectWithArgs)
			if !ok || obj == nil || obj.IsOperator != (kind == OBJECT_OPERATOR) ||
				kind != OBJECT_ROUTINE && (obj.Objargs == nil || len(obj.Objargs.Items) == 0 || obj.ArgsUnspecified) {
				return fmt.Errorf("invalid DROP signature")
			}
		}
		if err := n.TargetNodes.Restore(ctx); err != nil {
			return err
		}
	}
	switch DropBehavior(n.Behavior) {
	case DROP_CASCADE:
		ctx.WriteKeyword(" CASCADE")
	case DROP_RESTRICT:
	default:
		return fmt.Errorf("invalid DROP behavior %d", n.Behavior)
	}
	return ctx.Err()
}
