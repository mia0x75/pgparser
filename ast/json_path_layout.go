package ast

import (
	"strings"

	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/pgparser/format"
)

// PostgreSQL exposes JSON_TABLE path name offsets in the raw tree. Use
// compact spellings before a named path so its token can retain its position.
const compactJSONPaths format.RestoreFlags = 1 << 62

type jsonPathLayout struct {
	strings.Builder
	start    int
	last     *JSONTablePathSpec
	overflow bool
}

type positionedJSONTable struct {
	*JSONTableExpr
	out *jsonPathLayout
}

func (n *positionedJSONTable) Restore(ctx *format.RestoreCtx) error {
	return n.restore(ctx, n.out)
}

func lastNamedPath(path *JSONTablePathSpec, columns []*JSONTableColumn) *JSONTablePathSpec {
	for i := len(columns) - 1; i >= 0; i-- {
		if col := columns[i]; col != nil {
			if last := lastNamedPath(col.PathSpec, col.Columns); last != nil {
				return last
			}
		}
	}
	if path != nil && path.Name != "" && path.NameLocation > 0 {
		return path
	}
	return nil
}

// Copy only branches leading to a named path. The original tree stays usable
// by visitors and by concurrent restorations with different formatting flags.
func positionJSONTables(node ResultSetNode, out *jsonPathLayout) (ResultSetNode, bool) {
	switch n := node.(type) {
	case *TableSource:
		if n == nil {
			break
		}
		if table, ok := n.Source.(*JSONTableExpr); ok && table != nil {
			last := lastNamedPath(table.PathSpec, table.Columns)
			if last == nil {
				break
			}
			out.last = last
			source := *n
			source.Source = &positionedJSONTable{table, out}
			return &source, true
		}
	case *Join:
		if n == nil {
			break
		}
		left, l := positionJSONTables(n.Left, out)
		right, r := positionJSONTables(n.Right, out)
		if l || r {
			join := *n
			join.Left, join.Right = left, right
			return &join, true
		}
	}
	return node, false
}

func restorePositionedPaths(ctx *format.RestoreCtx, query *SelectStmt, view *CreateViewStmt) (bool, error) {
	if query == nil || ctx.Flags != format.DefaultRestoreFlags {
		return false, nil
	}
	from, ok := query.From.(*FromClause)
	if !ok || from == nil {
		return false, nil
	}
	var out jsonPathLayout
	table, ok := positionJSONTables(from.Table, &out)
	if !ok {
		return false, nil
	}
	f, q := *from, *query
	f.Table = table
	q.From = &f
	var stmt StmtNode = &q
	if view != nil {
		v := *view
		v.Select = &q
		stmt = &v
	}
	// Path locations include preceding statements, but Restore emits only this one.
	out.start = int(stmt.Span().Start)
	// Prefer canonical SQL. Only shorten the prefix if all names can fit.
	var canonical string
	for _, flags := range []format.RestoreFlags{ctx.Flags, ctx.Flags | compactJSONPaths} {
		out.Reset()
		out.overflow = false
		inner := format.NewRestoreCtx(flags, &out)
		inner.Dialect, inner.JoinLevel = ctx.Dialect, ctx.JoinLevel
		if err := stmt.Restore(inner); err != nil {
			return true, err
		}
		if !out.overflow {
			ctx.WritePlain(out.String())
			return true, ctx.Err()
		}
		if flags == ctx.Flags {
			canonical = out.String()
		}
	}
	ctx.WritePlain(canonical)
	return true, ctx.Err()
}

func compactIdent(ctx *format.RestoreCtx, ident lex.Ident) bool {
	return ctx.Flags&compactJSONPaths != 0 && ident.Quote == lex.QuoteUnquoted && ident.Raw == ident.Name && !NeedsQuotedFuncName(ident.Name)
}

func restoreReferenceName(ctx *format.RestoreCtx, name QualifiedName) error {
	for _, part := range name.Parts {
		if !compactIdent(ctx, part) {
			return restoreQualifiedName(ctx, name)
		}
	}
	ctx.WritePlain(qualifiedNameString(name))
	return ctx.Err()
}
