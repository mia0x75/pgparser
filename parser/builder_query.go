package parser

import (
	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
)

// OnConflict action constants
const (
	ONCONFLICT_NONE    = 0
	ONCONFLICT_NOTHING = 1
	ONCONFLICT_UPDATE  = 2
)

// SelectLimit is an internal helper struct for passing LIMIT/OFFSET through grammar rules.
// It is not a Node type - just used during parsing.
type SelectLimit struct {
	LimitOffset ast.ExprNode
	LimitCount  ast.ExprNode
	LimitOption ast.LimitOption
	Span        loc.Span
}

func finishInsertStmt(stmt *ast.InsertStmt, target, conflict ast.Node, returning []*ast.SelectItem, with ast.Node, productionSpan loc.Span) *ast.InsertStmt {
	if source, ok := target.(*ast.TableSource); ok {
		name, _ := source.Source.(*ast.TableName)
		stmt.Table = name
		stmt.TargetAlias = source.Alias
	}
	if values, ok := stmt.Query.(*ast.ValuesStmt); ok {
		for _, row := range values.Rows {
			stmt.Values = append(stmt.Values, row.RowCore().Items)
		}
		stmt.Query = nil
	}
	if conflict != nil {
		stmt.OnConflict = conflict.(*ast.OnConflictClause)
	}
	stmt.Returning = returningFieldList(returning)
	if with != nil {
		stmt.With = with.(*ast.WithClause)
	}
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildInsertColumn(name ast.QualifiedName, indirection *ast.List, productionSpan loc.Span) ast.ExprNode {
	var expr ast.ExprNode = columnRef(name, name.Span)
	if indirection != nil {
		expr = &ast.A_Indirection{Arg: expr, Indirection: indirection}
	}
	setSyntaxSpan(expr, productionSpan)
	return expr
}

func buildAssignment(target, expr ast.ExprNode, productionSpan loc.Span) *ast.Assignment {
	assignment := &ast.Assignment{}
	assignment.Target = target
	assignment.Expr = expr
	setSyntaxSpan(assignment, productionSpan)
	return assignment
}

func buildUpdateStmt(target ast.Node, assignments []*ast.Assignment, from []ast.ResultSetNode, where ast.ExprNode, returning []*ast.SelectItem, with ast.Node, productionSpan loc.Span) *ast.UpdateStmt {
	stmt := &ast.UpdateStmt{}
	stmt.Table = target.(*ast.TableSource)
	stmt.Assignments = assignments
	if from != nil {
		stmt.From = fromClauseOfNodes(from)
	}
	if where != nil {
		stmt.Where = where
	}
	stmt.Returning = returningFieldList(returning)
	if with != nil {
		stmt.With = with.(*ast.WithClause)
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildDeleteStmt(target ast.Node, using []ast.ResultSetNode, where ast.ExprNode, returning []*ast.SelectItem, with ast.Node, productionSpan loc.Span) *ast.DeleteStmt {
	stmt := &ast.DeleteStmt{}
	stmt.Table = target.(*ast.TableSource)
	if using != nil {
		stmt.Using = fromRelationOfNodes(using)
	}
	if where != nil {
		stmt.Where = where
	}
	stmt.Returning = returningFieldList(returning)
	if with != nil {
		stmt.With = with.(*ast.WithClause)
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildMergeStmt(target, source ast.Node, on ast.ExprNode, whens *ast.List, returning []*ast.SelectItem, with ast.Node, productionSpan loc.Span) *ast.MergeStmt {
	stmt := &ast.MergeStmt{}
	targetRelation := resultSetNodeOf(target)
	stmt.Table = syntaxFromClause(targetRelation)
	sourceRelation := resultSetNodeOf(source)
	stmt.Source = syntaxFromClause(sourceRelation)
	stmt.On = on
	if whens != nil {
		for _, item := range whens.Items {
			if when, ok := item.(*ast.MergeWhenClause); ok {
				stmt.Whens = append(stmt.Whens, when)
			}
		}
	}
	stmt.Returning = returningFieldList(returning)
	if with != nil {
		stmt.With = with.(*ast.WithClause)
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishMergeWhen(clause *ast.MergeWhenClause, kind int64, condition ast.ExprNode, productionSpan loc.Span) *ast.MergeWhenClause {
	clause.Matched = ast.MergeMatchKind(kind) == ast.MERGE_WHEN_MATCHED
	clause.BySource = ast.MergeMatchKind(kind) == ast.MERGE_WHEN_NOT_MATCHED_BY_SOURCE
	clause.Condition = condition
	setSyntaxSpan(clause, productionSpan)
	return clause
}

func nameWindowSpec(spec *ast.WindowSpec, name lex.Ident, productionSpan loc.Span) *ast.WindowSpec {
	spec.Name = name
	setSyntaxSpan(spec, productionSpan)
	return spec
}

func buildWindowAlias(name lex.Ident, productionSpan loc.Span) *ast.WindowSpec {
	spec := &ast.WindowSpec{}
	spec.Name = name
	spec.OnlyAlias = true
	setSyntaxSpan(spec, productionSpan)
	return spec
}

func buildWindowSpec(
	ref lex.Ident,
	partition []ast.ExprNode,
	order, frame ast.Node,
	partitionSpan, productionSpan loc.Span,
) *ast.WindowSpec {
	spec := &ast.WindowSpec{}
	spec.Ref = ref
	if partition != nil {
		spec.PartitionBy = windowPartitionClauseFromExprs(partition, partitionSpan)
	}
	if order != nil {
		spec.OrderBy = order.(*ast.OrderByClause)
	}
	if frame != nil {
		spec.Frame = frame.(*ast.FrameClause)
	}
	setSyntaxSpan(spec, productionSpan)
	return spec
}

func buildWindowFrameClause(
	kind ast.FrameType,
	extent ast.FrameExtent,
	exclusion pkast.WindowFrameExclusion,
	productionSpan loc.Span,
) *ast.FrameClause {
	frame := &ast.FrameClause{}
	frame.Type = kind
	frame.Extent = extent
	frame.Exclusion = exclusion
	setSyntaxSpan(frame, productionSpan)
	return frame
}

func buildWindowFrameExtent(start, end *ast.FrameBound) ast.FrameExtent {
	if end == nil {
		end = &ast.FrameBound{}
		end.Type = ast.CurrentRow
	}
	return ast.FrameExtent{Start: start, End: end}
}

func buildWindowFrameBound(kind ast.BoundType, unbounded bool, expr ast.ExprNode, productionSpan loc.Span) *ast.FrameBound {
	bound := &ast.FrameBound{}
	bound.Type = kind
	bound.Unbounded = unbounded
	bound.Expr = expr
	setSyntaxSpan(bound, productionSpan)
	return bound
}

func buildWithClause(ctes []ast.CTENode, recursive bool, productionSpan loc.Span) *ast.WithClause {
	clause := &ast.WithClause{}
	clause.CTEs = ctes
	clause.IsRecursive = recursive
	setSyntaxSpan(clause, productionSpan)
	return clause
}

func buildCommonTableExpr(
	name lex.Ident,
	columns []lex.Ident,
	query ast.StmtNode,
	materialized int64,
	search, cycle ast.Node,
	productionSpan loc.Span,
) *ast.CommonTableExpression {
	cte := &ast.CommonTableExpression{}
	cte.Name = name
	cte.Columns = columns
	cte.Query = query
	cte.Materialized = ast.CTEMaterialize(materialized)
	cte.Search = cteSearchClause(search)
	cte.Cycle = cteCycleClause(cycle)
	setSyntaxSpan(cte, productionSpan)
	return cte
}

func buildCTESearchClause(columns *ast.List, breadth bool, sequence string, productionSpan loc.Span) *ast.CTESearchClause {
	clause := &ast.CTESearchClause{}
	clause.SearchColList = columns
	clause.SearchBreadthFirst = breadth
	clause.SearchSeqColumn = sequence
	clause.Location = -1
	setSyntaxSpan(clause, productionSpan)
	return clause
}

func buildCTECycleClause(
	columns *ast.List,
	mark string,
	value, defaultValue ast.ExprNode,
	path string,
	productionSpan loc.Span,
) *ast.CTECycleClause {
	clause := &ast.CTECycleClause{}
	clause.CycleColList = columns
	clause.CycleMarkColumn = mark
	clause.CycleMarkValue = value
	clause.CycleMarkDefault = defaultValue
	clause.CyclePathColumn = path
	clause.Location = -1
	setSyntaxSpan(clause, productionSpan)
	return clause
}

func attachQueryWith(query, withNode ast.Node) ast.Node {
	if withClause, ok := withNode.(*ast.WithClause); ok {
		query = selectClauseNode(query)
		switch stmt := query.(type) {
		case *ast.SelectStmt:
			stmt.With = withClause
		case *ast.SetOprStmt:
			stmt.With = withClause
		case *ast.QueryTailStmt:
			stmt.With = withClause
		}
	}
	return query
}

func buildSelectLimit(offset, count ast.ExprNode, option ast.LimitOption, productionSpan loc.Span) *SelectLimit {
	return &SelectLimit{LimitOffset: offset, LimitCount: count, LimitOption: option, Span: productionSpan}
}

func buildLockingClause(rels *ast.List, strength, wait int64, productionSpan loc.Span) *ast.LockingClause {
	clause := &ast.LockingClause{}
	clause.LockedRels = rels
	clause.Strength = int(strength)
	clause.WaitPolicy = int(wait)
	setSyntaxSpan(clause, productionSpan)
	return clause
}

// GroupClause is an internal helper struct for passing GROUP BY clause
// distinct flag and list through grammar rules (matches PostgreSQL's GroupClause).
type GroupClause struct {
	Distinct bool
	List     *ast.List
	Span     loc.Span
}

// SetQuantifier constants matching PostgreSQL's SetQuantifier enum.
const (
	SET_QUANTIFIER_DEFAULT  = int64(0)
	SET_QUANTIFIER_ALL      = int64(1)
	SET_QUANTIFIER_DISTINCT = int64(2)
)

func buildXMLTableColumn(name string, dataType ast.TypeNode, options *ast.List, productionSpan loc.Span) *ast.XMLTableColumn {
	column := &ast.XMLTableColumn{}
	column.Name = name
	column.TypeName = dataType
	applyXMLTableColumnOptions(column, options)
	setSyntaxSpan(column, productionSpan)
	return column
}

func buildXMLTableColumnOption(name string, arg ast.Node, productionSpan loc.Span) *ast.DefElem {
	option := &ast.DefElem{}
	option.Defname = name
	option.Arg = arg
	option.Location = -1
	setSyntaxSpan(option, productionSpan)
	return option
}

func newJSONTablePath(expr ast.ExprNode, name string, productionSpan loc.Span) *ast.JSONTablePathSpec {
	path := &ast.JSONTablePathSpec{}
	path.Expr = expr
	path.Name = name
	setSyntaxSpan(path, productionSpan)
	return path
}

func newJSONTableStringPath(value, name string, tokenSpan, productionSpan loc.Span) *ast.JSONTablePathSpec {
	expr := ast.NewValueExpr(value)
	setSyntaxSpan(expr, tokenSpan)
	return newJSONTablePath(expr, name, productionSpan)
}

func buildJSONTable(
	yylex yyLexer,
	context ast.Node,
	path ast.ExprNode,
	pathName string,
	passing, columns *ast.List,
	onError ast.Node,
	pathSpan, productionSpan loc.Span,
) *ast.JSONTableExpr {
	table := &ast.JSONTableExpr{}
	if literal, ok := path.(*ast.LiteralExpr); !ok || literal.Kind != pkast.LiteralString {
		syntaxErrorAt(yylex, "only string constants are supported in JSON_TABLE path specification", pathSpan)
	}
	table.ContextItem = exprOrNil(context)
	table.PathSpec = newJSONTablePath(path, pathName, pathSpan)
	table.Passing = nodesOfList(passing)
	table.Columns = jsonTableColumns(columns)
	table.OnError = asJsonBehavior(onError)
	setSyntaxSpan(table, productionSpan)
	return table
}

func finishJSONTableValueColumn(
	column *ast.JSONTableColumn,
	path ast.Node,
	wrapper, quotes int64,
	behavior ast.Node,
	productionSpan loc.Span,
) *ast.JSONTableColumn {
	column.PathSpec = jsonTablePathSpec(path)
	column.Wrapper = jsonWrapperName(wrapper)
	column.Quotes = jsonQuotesName(quotes)
	column.OnEmpty, column.OnError = splitJsonBehaviorClause(behavior)
	setSyntaxSpan(column, productionSpan)
	return column
}

func newTableSource(source ast.ResultSetNode, productionSpan loc.Span) *ast.TableSource {
	table := &ast.TableSource{}
	table.Source = source
	table.Alias = lex.Ident{Span: loc.InvalidSpan()}
	table.SetSpan(productionSpan)
	return table
}

func applySourceAlias(table *ast.TableSource, alias *sourceAlias) *ast.TableSource {
	if alias != nil {
		table.Alias = alias.name
		table.Columns = alias.columns
		table.ColDefs = alias.defs
	}
	return table
}

func finishTableSource(table *ast.TableSource, alias *sourceAlias, productionSpan loc.Span) *ast.TableSource {
	applySourceAlias(table, alias)
	table.SetSpan(productionSpan)
	return table
}

func finishSampledTableSource(
	table *ast.TableSource,
	alias *sourceAlias,
	sample ast.Node,
	productionSpan loc.Span,
) *ast.TableSource {
	applySourceAlias(table, alias)
	table.TableSample = sample.(*ast.TableSample)
	table.SetSpan(productionSpan)
	return table
}

func finishRelationAlias(table *ast.TableSource, alias lex.Ident, productionSpan loc.Span) *ast.TableSource {
	table.Alias = alias
	table.SetSpan(productionSpan)
	setSyntaxSpan(table, productionSpan)
	return table
}

func buildRowsFromItem(expr ast.ExprNode, defs *ast.List, productionSpan loc.Span) *ast.TableFunction {
	fn := &ast.TableFunction{}
	fn.Expr = expr
	if defs != nil {
		fn.ColDefs = tableFuncElementDefs(defs)
	}
	setSyntaxSpan(fn, productionSpan)
	return fn
}

func buildTableSample(
	method *ast.List,
	args []ast.ExprNode,
	repeatable ast.ExprNode,
	productionSpan loc.Span,
) *ast.TableSample {
	sample := &ast.TableSample{}
	sample.Method = funcNameString(method)
	sample.MethodParts = funcNameParts(method)
	sample.Args = exprsFromList(args)
	sample.Repeatable = repeatable
	setSyntaxSpan(sample, productionSpan)
	return sample
}

func buildJoin(left, right ast.Node, kind pkast.JoinType, qual *joinQualification, natural bool, productionSpan loc.Span) *ast.Join {
	join := &ast.Join{}
	join.Left = resultSetNodeOf(left)
	join.Right = resultSetNodeOf(right)
	join.Type = kind
	join.Natural = natural
	if qual != nil {
		join.On = qual.on
		join.Using = qual.using
		join.UsingAlias = qual.alias
	}
	setSyntaxSpan(join, productionSpan)
	return join
}

func buildJoinUsing(yylex yyLexer, columns *ast.List, alias *sourceAlias) *joinQualification {
	qual := &joinQualification{using: syntaxQualifiedNames(yylex, columns)}
	if alias != nil {
		if len(alias.columns) > 0 {
			yylex.Error("USING alias cannot have column aliases")
		}
		qual.alias = alias.name
	}
	return qual
}

func buildSelectCore(
	l yyLexer,
	items []*ast.SelectItem,
	fieldsSpan loc.Span,
	distinct bool,
	distinctOn []ast.ExprNode,
	from []ast.ResultSetNode,
	where ast.ExprNode,
	group *GroupClause,
	having ast.ExprNode,
	window, into ast.Node,
	fromSpan, productionSpan loc.Span,
) *ast.SelectStmt {
	stmt := &ast.SelectStmt{}
	stmt.Distinct = distinct
	stmt.SelectStmtOpts = &ast.SelectStmtOpts{}
	fields := &ast.FieldList{}
	fields.Items = items
	stmt.Fields = fields
	stmt.Fields.SetSpan(fieldsSpan)
	if distinct {
		stmt.DistinctOn = byItemsFromExprs(distinctOn)
	}
	if len(from) > 0 {
		stmt.From = fromClauseOfNodes(from)
	}
	if len(from) > 1 {
		state := yyGetParser(l)
		if state.fromListSizes == nil {
			state.fromListSizes = make(map[*ast.SelectStmt]int)
		}
		state.fromListSizes[stmt] = len(from)
	}
	if where != nil {
		stmt.Where = where
	}
	if group != nil && group.List != nil {
		groupBy := &ast.GroupByClause{}
		groupBy.Items = groupItemsFromList(group.List)
		groupBy.Distinct = group.Distinct
		groupBy.SetSpan(group.Span)
		stmt.GroupBy = groupBy
	}
	if having != nil {
		stmt.Having = having
	}
	if window != nil {
		stmt.WindowSpecs = windowSpecNodesFromList(window.(*ast.List))
	}
	if stmt.From != nil {
		stmt.From.SetSpan(fromSpan)
	}
	if into != nil {
		stmt.IntoTable = into.(*ast.IntoClause)
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildTableStmt(source ast.Node, productionSpan loc.Span) *ast.TableStmt {
	stmt := &ast.TableStmt{}
	stmt.Table = tableNameFromSource(source)
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildIntoClause(l yyLexer, source ast.Node, productionSpan loc.Span) *ast.IntoClause {
	clause := &ast.IntoClause{}
	clause.Rel = syntaxRelationName(l, source)
	clause.OnCommit = ast.ONCOMMIT_NOOP
	setSyntaxSpan(clause, productionSpan)
	return clause
}

func buildIntoTableName(l yyLexer, names *ast.List, persistence byte, productionSpan loc.Span) ast.Node {
	relation := syntaxRangeVar(l, names, productionSpan)
	relation.Relpersistence = persistence
	return relation
}

func buildSelectItem(expr ast.ExprNode, alias lex.Ident, productionSpan loc.Span) *ast.SelectItem {
	item := &ast.SelectItem{}
	item.Expr = expr
	item.Alias = alias
	item.SetSpan(productionSpan)
	setSyntaxSpan(item, productionSpan)
	return item
}

func buildWildcardSelectItem(qualifier ast.QualifiedName, productionSpan loc.Span) *ast.SelectItem {
	wildcard := &ast.WildcardExpr{}
	wildcard.Qualifier = qualifier
	wildcard.SetSpan(productionSpan)
	return buildSelectItem(wildcard, lex.Ident{Span: loc.InvalidSpan()}, productionSpan)
}

func buildGroupItem(expr ast.ExprNode, grouping *ast.GroupingSet, productionSpan loc.Span) *ast.GroupItem {
	item := &ast.GroupItem{}
	item.Expr = expr
	item.GroupingSet = grouping
	setSyntaxSpan(item, productionSpan)
	return item
}

func buildGroupingSet(kind ast.GroupingSetType, sets [][]ast.ExprNode, productionSpan loc.Span) *ast.GroupingSet {
	grouping := &ast.GroupingSet{}
	grouping.Type = kind
	grouping.Sets = sets
	setSyntaxSpan(grouping, productionSpan)
	return grouping
}

func buildOrderItem(expr ast.ExprNode, useOp string, direction, nulls int64, productionSpan loc.Span) *ast.OrderItem {
	item := &ast.OrderItem{}
	item.Expr = expr
	item.UseOp = useOp
	item.ExplicitAsc = direction == int64(ast.SORTBY_ASC)
	if direction == int64(ast.SORTBY_DESC) {
		item.Desc = true
	}
	switch nulls {
	case int64(ast.SORTBY_NULLS_FIRST):
		item.NullOrder = 1
	case int64(ast.SORTBY_NULLS_LAST):
		item.NullOrder = 2
	}
	setSyntaxSpan(item, productionSpan)
	return item
}

func buildValuesStmt(input ast.Node, items []ast.ExprNode, rowSpan, productionSpan loc.Span) *ast.ValuesStmt {
	var stmt *ast.ValuesStmt
	if input == nil {
		stmt = &ast.ValuesStmt{}
	} else {
		stmt = input.(*ast.ValuesStmt)
	}
	row := &ast.RowExpr{}
	row.Items = items
	row.SetSpan(rowSpan)
	stmt.Rows = append(stmt.Rows, row)
	stmt.SetSpan(productionSpan)
	return stmt
}

func buildSetOp(
	left, right ast.Node,
	operator ast.SetOprType,
	all bool,
	productionSpan loc.Span,
) *ast.SetOprStmt {
	if all {
		operator = allSetOprType(operator)
	}
	stmt := &ast.SetOprStmt{}
	stmt.Left = queryNodeOf(left)
	stmt.Right = queryNodeOf(right)
	stmt.Operator = operator
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}
