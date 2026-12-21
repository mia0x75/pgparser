package parser

import (
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
)

// queryNodeOf returns the query node of a set operand.
func queryNodeOf(n ast.Node) ast.QueryNode {
	query, _ := n.(ast.QueryNode)
	return query
}

// allSetOprType returns the ALL variant of a set operation type.
func allSetOprType(op ast.SetOprType) ast.SetOprType {
	switch op {
	case ast.Union:
		return ast.UnionAll
	case ast.Except:
		return ast.ExceptAll
	case ast.Intersect:
		return ast.IntersectAll
	}
	return op
}

// currentLimit returns the dialect limit of a shared limit node.
func currentLimit(node ast.LimitNode) *ast.Limit {
	limit, _ := node.(*ast.Limit)
	return limit
}

// setSelectOptions sets the order by, locking and limit clauses of a select statement.
func setSelectOptions(l yyLexer, n ast.Node, orderBy ast.Node, locking ast.Node, limit *SelectLimit) ast.Node {
	n = selectClauseNode(n)
	switch v := n.(type) {
	case *ast.SelectStmt:
		if orderBy != nil {
			v.OrderBy = orderBy.(*ast.OrderByClause)
		}
		if limit != nil {
			if updated := limitClause(limit, currentLimit(v.Limit)); updated != nil {
				v.Limit = updated
			}
		}
		applyLocking(l, v, locking)
		checkWithTiesLocking(l, currentLimit(v.Limit), v.Locking)
	case *ast.SetOprStmt:
		if orderBy != nil {
			v.Tail.OrderBy = orderBy.(*ast.OrderByClause)
		}
		if limit != nil {
			if updated := limitClause(limit, currentLimit(v.Tail.Limit)); updated != nil {
				v.Tail.Limit = updated
			}
		}
		if list, ok := locking.(*ast.List); ok {
			v.Locking = concatLockingLists(v.Locking, list)
		}
		checkWithTiesLocking(l, currentLimit(v.Tail.Limit), v.Locking)
	case *ast.QueryTailStmt:
		if v.Parenthesized {
			v.Query = queryNodeOf(setSelectOptions(l, v.Query, orderBy, locking, limit))
			return v
		}
		if orderBy != nil {
			v.Tail.OrderBy = orderBy.(*ast.OrderByClause)
		}
		if limit != nil {
			if updated := limitClause(limit, currentLimit(v.Tail.Limit)); updated != nil {
				v.Tail.Limit = updated
			}
		}
	}
	return n
}

// selectClauseNode gives VALUES and TABLE operands a query tail container
// because ORDER, LIMIT and WITH are not fields of those statement nodes.
func selectClauseNode(n ast.Node) ast.Node {
	switch n.(type) {
	case *ast.ValuesStmt, *ast.TableStmt:
		return &ast.QueryTailStmt{BaseQueryTailStmt: pkast.BaseQueryTailStmt{Query: queryNodeOf(n)}}
	default:
		return n
	}
}

// LIMIT and OFFSET can arrive in separate reductions of a parenthesized query.
func limitClause(l *SelectLimit, current *ast.Limit) *ast.Limit {
	if l == nil || (l.LimitCount == nil && l.LimitOffset == nil) {
		return current
	}
	if current == nil {
		current = &ast.Limit{}
	}
	if l.LimitCount != nil {
		current.Count = l.LimitCount
		current.WithTies = l.LimitOption == ast.LIMIT_OPTION_WITH_TIES
	}
	if l.LimitOffset != nil {
		current.Offset = l.LimitOffset
	}
	current.SetSpan(loc.Cover(current.Span(), l.Span))
	return current
}

// checkWithTiesLocking rejects WITH TIES combined with SKIP LOCKED.
func checkWithTiesLocking(l yyLexer, limit *ast.Limit, locking *ast.List) {
	if limit == nil || !limit.WithTies || locking == nil {
		return
	}
	for _, item := range locking.Items {
		if clause, ok := item.(*ast.LockingClause); ok && clause != nil && ast.LockWaitPolicy(clause.WaitPolicy) == ast.LockWaitSkip {
			syntaxErrorAt(l, "SKIP LOCKED and WITH TIES options cannot be used together", clause.Span())
			return
		}
	}
}

func concatLockingLists(a, b *ast.List) *ast.List {
	result := concatLists(a, b)
	if a != nil && b != nil {
		result.SetSpan(loc.Cover(a.Span(), b.Span()))
	}
	return result
}

// applyLocking sets the lock clauses of a select statement.
func applyLocking(l yyLexer, n *ast.SelectStmt, locking ast.Node) {
	if locking == nil {
		return
	}
	list, ok := locking.(*ast.List)
	if !ok || list == nil {
		return
	}
	n.Locking = concatLockingLists(n.Locking, list)
	state := yyGetParser(l)
	fromSize := state.fromListSizes[n]
	for _, item := range list.Items {
		lock, ok := item.(*ast.LockingClause)
		if !ok || lock == nil {
			continue
		}
		if fromSize > 1 {
			lock.RecordFromList(n.From, fromSize)
			delete(state.fromListSizes, n)
			fromSize = 0
		}
		switch ast.LockClauseStrength(lock.Strength) {
		case ast.LCS_FORKEYSHARE:
			n.LockTp = ast.SelectLockKeyShare
		case ast.LCS_FORSHARE:
			n.LockTp = ast.SelectLockForShare
		case ast.LCS_FORNOKEYUPDATE:
			n.LockTp = ast.SelectLockNoKeyUpdate
		case ast.LCS_FORUPDATE:
			n.LockTp = ast.SelectLockForUpdate
		}
		switch ast.LockWaitPolicy(lock.WaitPolicy) {
		case ast.LockWaitError:
			n.LockWaitPolicy = ast.SelectLockWaitNoWait
		case ast.LockWaitSkip:
			n.LockWaitPolicy = ast.SelectLockWaitSkipLocked
		}
		if lock.LockedRels != nil {
			for _, rel := range lock.LockedRels.Items {
				switch v := rel.(type) {
				case *ast.String:
					n.LockedTables = append(n.LockedTables, syntaxTableName(nameFromString(v.Str)))
				case *ast.List:
					for _, item := range v.Items {
						if s, ok := item.(*ast.String); ok {
							n.LockedTables = append(n.LockedTables, syntaxTableName(nameFromString(s.Str)))
						}
					}
				case *ast.RangeVar:
					n.LockedTables = append(n.LockedTables, syntaxLockedTable(l, v))
				}
			}
		}
	}
}

// fromRelationOfNodes returns the relation tree of a from list.
func fromRelationOfNodes(list []ast.ResultSetNode) ast.ResultSetNode {
	var table ast.ResultSetNode
	for _, right := range list {
		if right == nil {
			continue
		}
		if table == nil {
			table = right
			continue
		}
		join := &ast.Join{BaseJoinExpr: pkast.BaseJoinExpr{
			Left:  table,
			Right: right,
			Type:  pkast.JoinTypeCross,
		}, Comma: true}
		join.SetSpan(loc.Cover(table.Span(), right.Span()))
		table = join
	}
	return table
}

// fromClauseOfNodes returns the table references clause of a from list.
func fromClauseOfNodes(list []ast.ResultSetNode) *ast.FromClause {
	table := fromRelationOfNodes(list)
	if table == nil {
		return nil
	}
	return syntaxFromClause(table)
}

// joinQualification holds the join condition of a joined table.
type joinQualification struct {
	on    ast.ExprNode
	using []ast.QualifiedName
	alias lex.Ident
}

// cteSearchClause returns the SEARCH clause of a recursive CTE.
func cteSearchClause(n ast.Node) *ast.CTESearchClause {
	search, ok := n.(*ast.CTESearchClause)
	if !ok || search == nil {
		return nil
	}
	return search
}

// cteCycleClause returns the CYCLE clause of a recursive CTE.
func cteCycleClause(n ast.Node) *ast.CTECycleClause {
	cycle, ok := n.(*ast.CTECycleClause)
	if !ok || cycle == nil {
		return nil
	}
	return cycle
}

// columnNamesFromList returns the column names of a name list.
func columnNamesFromList(l *ast.List) []*ast.ColumnName {
	if l == nil {
		return nil
	}
	var result []*ast.ColumnName
	for _, item := range l.Items {
		if s, ok := item.(*ast.String); ok {
			result = append(result, &ast.ColumnName{Name: s.Str})
		}
	}
	return result
}

// indexElemColNames returns the index columns of an index parameter list.
func indexElemColNames(l *ast.List) []*ast.IndexColName {
	if l == nil {
		return nil
	}
	var result []*ast.IndexColName
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.IndexElem:
			col := &ast.IndexColName{BaseIndexKeyPart: pkast.BaseIndexKeyPart{PrefixLength: -1}}
			if v.Name != "" {
				col.Column = nameFromString(v.Name)
			} else if expr, ok := v.Expr.(ast.ExprNode); ok {
				col.Expr = expr
			}
			col.Desc = v.Ordering == ast.SORTBY_DESC
			col.Asc = v.Ordering == ast.SORTBY_ASC
			switch v.NullsOrdering {
			case ast.SORTBY_NULLS_FIRST:
				col.NullsOrder = 1
			case ast.SORTBY_NULLS_LAST:
				col.NullsOrder = 2
			}
			col.Collation = v.Collation
			col.Opclass = v.Opclass
			col.OpclassOptions = v.Opclassopts
			result = append(result, col)
		case *ast.String:
			result = append(result, &ast.IndexColName{
				BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: nameFromString(v.Str), PrefixLength: -1},
			})
		}
	}
	return result
}

// byItemsFromList returns the group by items of a group by list.
func byItemsFromList(l *ast.List) []*ast.GroupItem {
	if l == nil {
		return nil
	}
	var items []*ast.GroupItem
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.GroupItem:
			items = append(items, v)
		case *ast.GroupingSet:
			items = append(items, &ast.GroupItem{GroupingSet: v})
		}
	}
	return items
}

// groupItemsFromList returns the grouping items of a group by list.
func groupItemsFromList(l *ast.List) []ast.GroupItemNode {
	items := byItemsFromList(l)
	if items == nil {
		return nil
	}
	result := make([]ast.GroupItemNode, 0, len(items))
	for _, item := range items {
		result = append(result, item)
	}
	return result
}

// windowSpecNodesFromList returns the window specifications of a window list.
func windowSpecNodesFromList(l *ast.List) []ast.WindowSpecNode {
	specs := windowSpecsFromList(l)
	if specs == nil {
		return nil
	}
	nodes := make([]ast.WindowSpecNode, 0, len(specs))
	for i := range specs {
		nodes = append(nodes, &specs[i])
	}
	return nodes
}

// returningFieldList returns the field list of a returning clause.
func returningFieldList(fields []*ast.SelectItem) *ast.FieldList {
	if fields == nil {
		return nil
	}
	list := &ast.FieldList{Items: fields}
	span := loc.InvalidSpan()
	for _, field := range fields {
		span = loc.Cover(span, field.Span())
	}
	list.SetSpan(span)
	return list
}

// inBraces marks a query as written in braces.
func inBraces(n ast.Node) ast.Node {
	switch v := n.(type) {
	case *ast.SelectStmt:
		v.IsInBraces = true
		return v
	case *ast.QueryTailStmt:
		if v.Parenthesized {
			return v
		}
		return &ast.QueryTailStmt{BaseQueryTailStmt: pkast.BaseQueryTailStmt{Query: v, Parenthesized: true}}
	case *ast.SetOprStmt:
		return &ast.QueryTailStmt{BaseQueryTailStmt: pkast.BaseQueryTailStmt{Query: v, Parenthesized: true}}
	case *ast.ValuesStmt, *ast.TableStmt:
		return &ast.QueryTailStmt{BaseQueryTailStmt: pkast.BaseQueryTailStmt{Query: queryNodeOf(v), Parenthesized: true}}
	default:
		return n
	}
}

// resultSetNodeOf returns the result set node of a table reference.
func resultSetNodeOf(n ast.Node) ast.ResultSetNode {
	switch v := n.(type) {
	case *ast.TableSource:
		return v
	case *ast.Join:
		return v
	}
	return nil
}
