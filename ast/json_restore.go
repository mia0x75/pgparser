package ast

import (
	"fmt"

	"github.com/mia0x75/pgparser/format"
)

func restoreJSONFormat(ctx *format.RestoreCtx, f *JsonFormat) error {
	if f == nil {
		return ctx.Err()
	}
	if f.FormatType != JS_FORMAT_JSON {
		return fmt.Errorf("%w: JSON format %d", ErrUnsupportedRestore, f.FormatType)
	}
	ctx.WriteKeyword(" FORMAT JSON")
	switch f.Encoding {
	case JS_ENC_DEFAULT:
	case JS_ENC_UTF8:
		ctx.WriteKeyword(" ENCODING UTF8")
	case JS_ENC_UTF16:
		ctx.WriteKeyword(" ENCODING UTF16")
	case JS_ENC_UTF32:
		ctx.WriteKeyword(" ENCODING UTF32")
	default:
		return fmt.Errorf("%w: JSON encoding %d", ErrUnsupportedRestore, f.Encoding)
	}
	return ctx.Err()
}

func restoreJSONBehaviors(ctx *format.RestoreCtx, onEmpty, onError *JsonBehavior) error {
	if onEmpty != nil {
		ctx.WritePlain(" ")
		if err := onEmpty.Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(" ON EMPTY")
	}
	if onError != nil {
		ctx.WritePlain(" ")
		if err := onError.Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(" ON ERROR")
	}
	return ctx.Err()
}

func restoreJSONFunctionOptions(ctx *format.RestoreCtx, n *JsonFuncExpr) error {
	switch n.Wrapper {
	case JSW_UNSPEC:
	case JSW_NONE:
		ctx.WriteKeyword(" WITHOUT WRAPPER")
	case JSW_CONDITIONAL:
		ctx.WriteKeyword(" WITH CONDITIONAL WRAPPER")
	case JSW_UNCONDITIONAL:
		ctx.WriteKeyword(" WITH UNCONDITIONAL WRAPPER")
	default:
		return fmt.Errorf("%w: JSON wrapper %d", ErrUnsupportedRestore, n.Wrapper)
	}
	switch n.Quotes {
	case JS_QUOTES_UNSPEC:
	case JS_QUOTES_KEEP:
		ctx.WriteKeyword(" KEEP QUOTES")
	case JS_QUOTES_OMIT:
		ctx.WriteKeyword(" OMIT QUOTES")
	default:
		return fmt.Errorf("%w: JSON quotes %d", ErrUnsupportedRestore, n.Quotes)
	}
	return restoreJSONBehaviors(ctx, n.OnEmpty, n.OnError)
}

func restoreJSON(ctx *format.RestoreCtx, node Node) error {
	defer preserveQuerySyntax(ctx)()
	var output *JsonOutput
	var agg *JsonAggConstructor
	var unique bool
	switch n := node.(type) {
	case *JsonValueExpr:
		if !nodePresent(n.RawExpr) {
			return fmt.Errorf("JSON value has no expression")
		}
		if err := n.RawExpr.Restore(ctx); err != nil {
			return err
		}
		return restoreJSONFormat(ctx, n.FormatClause)
	case *JsonArgument:
		if n.Name == "" {
			return fmt.Errorf("missing JSON argument name")
		}
		if err := n.Val.Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(" AS ")
		ctx.WriteName(n.Name)
		return ctx.Err()
	case *JsonKeyValue:
		if !nodePresent(n.Key) {
			return fmt.Errorf("missing JSON key")
		}
		if err := n.Key.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(" : ")
		return n.Value.Restore(ctx)
	case *JsonIsPredicate:
		if !nodePresent(n.Expr) {
			return fmt.Errorf("missing IS JSON operand")
		}
		if err := n.Expr.Restore(ctx); err != nil {
			return err
		}
		if err := restoreJSONFormat(ctx, n.FormatClause); err != nil {
			return err
		}
		ctx.WriteKeyword(" IS JSON")
		switch n.ItemType {
		case JS_TYPE_ANY:
		case JS_TYPE_OBJECT:
			ctx.WriteKeyword(" OBJECT")
		case JS_TYPE_ARRAY:
			ctx.WriteKeyword(" ARRAY")
		case JS_TYPE_SCALAR:
			ctx.WriteKeyword(" SCALAR")
		default:
			return fmt.Errorf("%w: JSON predicate %d", ErrUnsupportedRestore, n.ItemType)
		}
		if n.UniqueKeys {
			ctx.WriteKeyword(" WITH UNIQUE KEYS")
		}
		return ctx.Err()
	case *JsonFuncExpr:
		if !nodePresent(n.Pathspec) || n.ContextItem == nil {
			return fmt.Errorf("missing JSON context item or path")
		}
		if n.Op != JSON_QUERY_OP && (n.Wrapper != JSW_UNSPEC || n.Quotes != JS_QUOTES_UNSPEC) {
			return fmt.Errorf("%w: wrapper or quotes outside JSON_QUERY", ErrUnsupportedRestore)
		}
		switch n.Op {
		case JSON_QUERY_OP:
			ctx.WriteKeyword("JSON_QUERY(")
		case JSON_EXISTS_OP:
			if n.Output != nil || n.OnEmpty != nil {
				return fmt.Errorf("%w: JSON_EXISTS clauses", ErrUnsupportedRestore)
			}
			ctx.WriteKeyword("JSON_EXISTS(")
		case JSON_VALUE_OP:
			ctx.WriteKeyword("JSON_VALUE(")
		default:
			return fmt.Errorf("%w: JSON operation %d", ErrUnsupportedRestore, n.Op)
		}
		if err := n.ContextItem.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(", ")
		if err := n.Pathspec.Restore(ctx); err != nil {
			return err
		}
		if n.Passing != nil {
			ctx.WriteKeyword(" PASSING ")
			if err := n.Passing.Restore(ctx); err != nil {
				return err
			}
		}
		output = n.Output
	case *JsonParseExpr:
		ctx.WriteKeyword("JSON(")
		if err := n.Expr.Restore(ctx); err != nil {
			return err
		}
		unique, output = n.UniqueKeys, n.Output
	case *JsonSerializeExpr:
		ctx.WriteKeyword("JSON_SERIALIZE(")
		if err := n.Expr.Restore(ctx); err != nil {
			return err
		}
		output = n.Output
	case *JsonArrayQueryConstructor:
		if !nodePresent(n.Query) {
			return fmt.Errorf("missing JSON_ARRAY query")
		}
		ctx.WriteKeyword("JSON_ARRAY(")
		if err := n.Query.Restore(ctx); err != nil {
			return err
		}
		if err := restoreJSONFormat(ctx, n.FormatClause); err != nil {
			return err
		}
		output = n.Output
	case *JsonArrayConstructor:
		ctx.WriteKeyword("JSON_ARRAY(")
		if n.Exprs != nil {
			if err := n.Exprs.Restore(ctx); err != nil {
				return err
			}
			if !n.AbsentOnNull {
				ctx.WriteKeyword(" NULL ON NULL")
			}
		}
		output = n.Output
	case *JsonObjectConstructor:
		ctx.WriteKeyword("JSON_OBJECT(")
		if n.Exprs != nil {
			if err := n.Exprs.Restore(ctx); err != nil {
				return err
			}
		}
		if n.AbsentOnNull {
			ctx.WriteKeyword(" ABSENT ON NULL")
		}
		unique, output = n.UniqueKeys, n.Output
	case *JsonArrayAgg:
		agg = n.Constructor
		if agg == nil || agg.Over != nil {
			return fmt.Errorf("%w: JSON_ARRAYAGG clauses", ErrUnsupportedRestore)
		}
		ctx.WriteKeyword("JSON_ARRAYAGG(")
		if err := n.Arg.Restore(ctx); err != nil {
			return err
		}
		if agg.Agg_order != nil {
			ctx.WriteKeyword(" ORDER BY ")
			if err := agg.Agg_order.Restore(ctx); err != nil {
				return err
			}
		}
		if !n.AbsentOnNull {
			ctx.WriteKeyword(" NULL ON NULL")
		}
		output = agg.Output
	case *JsonObjectAgg:
		c := n.Constructor
		if c == nil || c.Agg_order != nil || c.Over != nil {
			return fmt.Errorf("%w: JSON_OBJECTAGG clauses", ErrUnsupportedRestore)
		}
		agg = c
		ctx.WriteKeyword("JSON_OBJECTAGG(")
		if err := n.Arg.Restore(ctx); err != nil {
			return err
		}
		if n.AbsentOnNull {
			ctx.WriteKeyword(" ABSENT ON NULL")
		}
		unique, output = n.UniqueKeys, c.Output
	default:
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, node)
	}
	if unique {
		ctx.WriteKeyword(" WITH UNIQUE KEYS")
	}
	if output != nil {
		if !nodePresent(output.TypeName) {
			return fmt.Errorf("missing JSON RETURNING type")
		}
		ctx.WriteKeyword(" RETURNING ")
		if err := output.TypeName.Restore(ctx); err != nil {
			return err
		}
		if output.Returning != nil {
			if err := restoreJSONFormat(ctx, output.Returning.FormatClause); err != nil {
				return err
			}
		}
	}
	if n, ok := node.(*JsonFuncExpr); ok {
		if err := restoreJSONFunctionOptions(ctx, n); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	if agg != nil && agg.Agg_filter != nil {
		ctx.WriteKeyword(" FILTER (WHERE ")
		if err := agg.Agg_filter.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	if agg != nil && agg.Window != nil {
		ctx.WriteKeyword(" OVER ")
		return agg.Window.Restore(ctx)
	}
	return ctx.Err()
}
