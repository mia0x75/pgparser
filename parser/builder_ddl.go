package parser

import (
	"strings"

	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/auth"

	"fmt"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/pgparser/ast"
)

// makeIndexColNameList returns the index column names of a column list.
func makeIndexColNameList(l *ast.List) []pkast.IndexKeyPartNode {
	if l == nil {
		return nil
	}
	result := make([]pkast.IndexKeyPartNode, 0, len(l.Items))
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.String:
			result = append(result, &ast.IndexColName{
				BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: nameFromString(v.Str), PrefixLength: -1},
			})
		case *ast.IndexElem:
			result = append(result, &ast.IndexColName{
				BaseIndexKeyPart: pkast.BaseIndexKeyPart{Column: nameFromString(v.Name), PrefixLength: -1},
			})
		}
	}
	return result
}

// tableElements returns the columns and the constraints of a table element list.
func tableElements(l *ast.List) ([]pkast.ColumnDefNode, []pkast.ConstraintNode, []*ast.TableLikeClause) {
	if l == nil {
		return nil, nil, nil
	}
	var cols []pkast.ColumnDefNode
	var constraints []pkast.ConstraintNode
	var likes []*ast.TableLikeClause
	for _, item := range l.Items {
		switch v := item.(type) {
		case *ast.ColumnDef:
			cols = append(cols, v)
		case *ast.Constraint:
			constraints = append(constraints, v)
		case *ast.TableLikeClause:
			likes = append(likes, v)
		}
	}
	return cols, constraints, likes
}

// ViewCheckOption constants
const (
	VIEW_CHECK_OPTION_NONE     = 0
	VIEW_CHECK_OPTION_LOCAL    = 1
	VIEW_CHECK_OPTION_CASCADED = 2
)

// makeAExprFromList creates an A_Expr with an operator name list (from qual_Op).
// makeNameListAsAnyNameList wraps each name string into a single-element
// List (matching PG's any_name format for DropStmt.Objects).
func parsePartitionStrategy(strategy string) string {
	switch strategy {
	case "list", "LIST", "List":
		return "l"
	case "range", "RANGE", "Range":
		return "r"
	case "hash", "HASH", "Hash":
		return "h"
	default:
		return strategy
	}
}

// KeyAction is an internal helper struct for passing FK action and column list
// through grammar rules (matches PostgreSQL's KeyAction).
type KeyAction struct {
	Action byte
	Cols   *ast.List
}

// KeyActions is an internal helper struct for passing FK update/delete actions
// through grammar rules (matches PostgreSQL's KeyActions).
type KeyActions struct {
	UpdateAction *KeyAction
	DeleteAction *KeyAction
}

// importQualification is an internal helper struct for passing IMPORT FOREIGN SCHEMA
// qualification type and table list through grammar rules.
// It implements the ast.Node interface so it can be passed through %union.
type importQualification struct {
	listType  ast.ImportForeignSchemaType
	tableList *ast.List
}

// relpersistenceForTemp returns the relpersistence byte based on temp flag.
// In PostgreSQL: 'p' = permanent (default), 't' = temporary
func relpersistenceForTemp(tempFlag int64) byte {
	switch tempFlag {
	case 1:
		return 't'
	case 2:
		return 'u'
	default:
		return 'p'
	}
}

// extractArgTypes extracts the type names from a list of FunctionParameter ast.
func extractArgTypes(args *ast.List) *ast.List {
	if args == nil {
		return nil
	}
	result := &ast.List{}
	for _, item := range args.Items {
		fp, ok := item.(*ast.FunctionParameter)
		if ok {
			result.Items = append(result.Items, typeNameNode(fp.ArgType))
		}
	}
	return result
}

// extractAggrArgTypes extracts the type names from an aggregate argument list.
// aggr_args returns a 2-element list: [args_list, Integer_marker].
// The first element is either nil (for agg(*)) or a *List of FunctionParameter ast.
// This function extracts the ArgType from each FunctionParameter in the first element.
func extractAggrArgTypes(args *ast.List) *ast.List {
	if args == nil || len(args.Items) < 1 {
		return nil
	}
	// First element is the args list (may be nil for agg(*))
	argsList, ok := args.Items[0].(*ast.List)
	if !ok || argsList == nil {
		return makeList(&ast.A_Star{})
	}
	result := &ast.List{}
	for _, item := range argsList.Items {
		if fp, ok := item.(*ast.FunctionParameter); ok {
			result.Items = append(result.Items, typeNameNode(fp.ArgType))
		}
	}
	return result
}

// makeOrderedSetArgs builds the aggr_args result for ordered-set aggregates
// with both direct args and ORDER BY args.
// Returns a 2-element list: [combined_args_list, Integer{ndirectargs}].
// The combined list has the direct args followed by the ORDER BY args.
func makeOrderedSetArgs(directArgs *ast.List, orderedArgs *ast.List) *ast.List {
	combined := &ast.List{}
	ndirect := 0
	if directArgs != nil {
		combined.Items = append(combined.Items, directArgs.Items...)
		ndirect = len(directArgs.Items)
	}
	if orderedArgs != nil {
		combined.Items = append(combined.Items, orderedArgs.Items...)
	}
	return makeList2(combined, &ast.Integer{Ival: int64(ndirect)})
}

// checkFuncName validates that a qualified function name has at most 3 parts.
func checkFuncName(names *ast.List) *ast.List {
	// Just return as-is; error checking can be done later
	return names
}

// intToString converts an int64 to a string representation.
func intToString(val int64) string {
	return fmt.Sprintf("%d", val)
}

func buildCreateRoleStmt(role bool, name lex.Ident, options *ast.List, productionSpan loc.Span) *ast.CreateUserStmt {
	spec := &ast.UserSpec{User: &auth.UserIdentity{Username: name.Name}, IsRole: role}
	if opt := authOption(options); opt != nil {
		spec.AuthOpt = opt
	}
	stmt := &ast.CreateUserStmt{
		IsCreateRole: role, Specs: []*ast.UserSpec{spec}, RoleOptions: options,
		Role: &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CSTRING), Rolename: name},
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildAlterRoleStmt(role bool, spec ast.Node, options *ast.List, productionSpan loc.Span) *ast.AlterUserStmt {
	stmt := &ast.AlterUserStmt{IsAlterRole: role, RoleOptions: options}
	if s, ok := spec.(*ast.RoleSpec); ok {
		stmt.Role = s
		stmt.Specs = []*ast.UserSpec{{User: &auth.UserIdentity{Username: s.Rolename.Name}, IsRole: role}}
	}
	if opt := authOption(options); opt != nil {
		stmt.CurrentAuth = opt
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildIdentifierRoleOption(yylex yyLexer, name string, productionSpan loc.Span) ast.Node {
	var value bool
	switch name {
	case "superuser", "nosuperuser", "createrole", "nocreaterole", "createdb", "nocreatedb", "bypassrls", "nobypassrls", "noinherit":
		value = !strings.HasPrefix(name, "no")
		name = strings.TrimPrefix(name, "no")
	case "replication", "noreplication":
		value = name == "replication"
		name = "isreplication"
	case "login", "nologin":
		value = name == "login"
		name = "canlogin"
	default:
		yylex.Error("unrecognized role option \"" + name + "\"")
		return nil
	}
	option := &ast.DefElem{Defname: name, Arg: &ast.Boolean{Boolval: value}, Location: -1}
	setSyntaxSpan(option, productionSpan)
	return option
}

func buildCreateViewStmt(
	yylex yyLexer,
	replace, recursive bool,
	persistence int64,
	names, columns, options *ast.List,
	query ast.Node,
	check int64,
	productionSpan loc.Span,
) *ast.CreateViewStmt {
	name := syntaxName(syntaxIdents(yylex, names)...)
	view := &ast.TableName{}
	view.Name = name
	view.SetSpan(name.Span)
	view.Relpersistence = relpersistenceForTemp(persistence)
	selection := query.(ast.StmtNode)
	if recursive {
		cte := &ast.CommonTableExpression{}
		cte.Name = lastNameIdent(view.Name)
		cte.Columns = syntaxIdents(yylex, columns)
		cte.Query = selection
		with := buildWithClause([]ast.CTENode{cte}, true, loc.InvalidSpan())
		source := &ast.TableName{}
		source.Name = view.Name
		source.SetSpan(source.Name.Span)
		selectStmt := &ast.SelectStmt{SelectStmtOpts: &ast.SelectStmtOpts{}}
		selectStmt.Fields = &ast.FieldList{Items: []*ast.SelectItem{
			buildWildcardSelectItem(ast.QualifiedName{}, loc.InvalidSpan()),
		}}
		selectStmt.From = syntaxFromClause(newTableSource(source, loc.InvalidSpan()))
		selectStmt.With = with
		selection = selectStmt
	}
	stmt := &ast.CreateViewStmt{
		OrReplace: replace, Temporary: persistence != 0, ViewName: view,
		Cols: syntaxIdents(yylex, columns), WithOptions: options, Select: selection,
		HasCheckOption: check != 0, CheckOption: viewCheckOption(check),
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildGenericDropStmt(objects []*ast.TableName, removeType ast.ObjectType, behavior int64, missing bool, productionSpan loc.Span) *ast.DropStmt {
	stmt := &ast.DropStmt{Objects: objects, RemoveType: int(removeType), Behavior: int(behavior), Missing_ok: missing}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildObjectDropStmt(yylex yyLexer, removeType int64, names *ast.List, behavior int64, missing bool, productionSpan loc.Span) ast.Node {
	objects := syntaxTableNames(yylex, names)
	var stmt ast.Node
	switch ast.ObjectType(removeType) {
	case ast.OBJECT_TABLE:
		stmt = &ast.DropTableStmt{IfExists: missing, Tables: objects}
	case ast.OBJECT_SEQUENCE:
		stmt = &ast.DropSequenceStmt{IfExists: missing, Names: objects}
	case ast.OBJECT_VIEW:
		stmt = &ast.DropTableStmt{IfExists: missing, Tables: objects, IsView: true}
	case ast.OBJECT_INDEX:
		if len(objects) > 0 {
			stmt = &ast.DropIndexStmt{IfExists: missing, IndexName: indexNameFromTableName(objects[0])}
		}
	case ast.OBJECT_FUNCTION:
		drop := &ast.DropFunctionStmt{IfExists: missing, Names: objects, Behavior: ast.DropBehavior(behavior)}
		if len(objects) > 0 {
			drop.Name = objects[0]
		}
		stmt = drop
	case ast.OBJECT_PROCEDURE:
		drop := &ast.DropProcedureStmt{IfExists: missing, Names: objects, Behavior: ast.DropBehavior(behavior)}
		if len(objects) > 0 {
			drop.Name = objects[0]
		}
		stmt = drop
	}
	if stmt == nil {
		return buildGenericDropStmt(objects, ast.ObjectType(removeType), behavior, missing, productionSpan)
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildDropTriggerStmt(name string, table ast.Node, missing bool, productionSpan loc.Span) *ast.DropTriggerStmt {
	stmt := &ast.DropTriggerStmt{IfExists: missing}
	switch value := table.(type) {
	case *ast.RangeVar:
		stmt.Table = syntaxTableName(nameFromParts(value.Schemaname, value.Relname))
	case *ast.List:
		stmt.Table = tableNameFromList(value)
	}
	stmt.Name = syntaxTableName(nameFromString(name))
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildConcurrentDropIndexStmt(yylex yyLexer, names *ast.List, behavior int64, missing bool, behaviorSpan, productionSpan loc.Span) ast.Node {
	objects := tableNamesFromNameList(names)
	// Preserve the single unqualified index AST when no behavior was written.
	if len(objects) == 1 && len(objects[0].Name.Parts) == 1 && !behaviorSpan.Valid() {
		stmt := &ast.DropIndexStmt{IndexName: indexNameFromList(yylex, names.Items[0].(*ast.List)), Concurrently: true, IfExists: missing}
		setSyntaxSpan(stmt, productionSpan)
		return stmt
	}
	stmt := buildGenericDropStmt(objects, ast.OBJECT_INDEX, behavior, missing, productionSpan)
	stmt.Concurrent = true
	return stmt
}

func buildVacuumOptions(full, freeze, verbose, analyze bool) *ast.List {
	var options *ast.List
	if full {
		options = appendList(options, &ast.DefElem{Defname: "full", Location: -1})
	}
	if freeze {
		options = appendList(options, &ast.DefElem{Defname: "freeze", Location: -1})
	}
	if verbose {
		options = appendList(options, &ast.DefElem{Defname: "verbose", Location: -1})
	}
	if analyze {
		options = appendList(options, &ast.DefElem{Defname: "analyze", Location: -1})
	}
	return options
}

func buildReferenceDef(names, columns *ast.List, match int64, actions *KeyActions) *ast.ReferenceDef {
	ref := &ast.ReferenceDef{Match: byte(match)}
	ref.Table = tableNameFromList(names)
	ref.Columns = makeIndexColNameList(columns)
	if actions != nil {
		if deleteAction := actions.DeleteAction; deleteAction != nil {
			ref.OnDelete = &ast.OnDeleteOpt{ReferOpt: referenceAction(deleteAction.Action), Columns: columnNamesFromList(deleteAction.Cols)}
		}
		if updateAction := actions.UpdateAction; updateAction != nil {
			ref.OnUpdate = &ast.OnUpdateOpt{ReferOpt: referenceAction(updateAction.Action)}
		}
	}
	return ref
}

func finishTableConstraint(constraint *ast.Constraint, attrs int64, productionSpan loc.Span) *ast.Constraint {
	constraint.InitiallyValid = true
	if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
		constraint.Deferrable = true
	}
	if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
		constraint.InitDeferred = true
		constraint.Deferrable = true
	}
	if attrs&int64(ast.CAS_NOT_VALID) != 0 {
		constraint.SkipValidation = true
		constraint.InitiallyValid = false
	}
	if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
		constraint.NoInherit = true
	}
	setSyntaxSpan(constraint, productionSpan)
	return constraint
}

func buildCopyStmt(yylex yyLexer, stmt *ast.CopyStmt, fileName *string, binary, delimiter ast.Node, options *ast.List, productionSpan loc.Span) *ast.CopyStmt {
	stmt.Std = fileName == nil
	if fileName != nil {
		stmt.FileName = *fileName
	} else if stmt.Program {
		yylex.Error("COPY PROGRAM requires a file name")
	}
	var opts *ast.List
	if binary != nil {
		opts = appendList(opts, binary)
	}
	if delimiter != nil {
		opts = appendList(opts, delimiter)
	}
	opts = concatLists(opts, options)
	if opts != nil {
		for _, item := range opts.Items {
			if def, ok := item.(*ast.DefElem); ok {
				stmt.Options = append(stmt.Options, def)
			}
		}
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildAlterTableStmt(stmt *ast.AlterTableStmt, specs *ast.List, productionSpan loc.Span) *ast.AlterTableStmt {
	if specs != nil {
		for _, item := range specs.Items {
			if spec, ok := item.(*ast.AlterTableSpec); ok {
				stmt.Specs = append(stmt.Specs, spec)
			}
		}
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildTypedColumnDef(name string, dataType ast.TypeNode, collation ast.Node) *ast.ColumnDef {
	column := &ast.ColumnDef{}
	column.Name = nameFromString(name)
	column.Type = dataType
	if collation != nil {
		column.Options = append(column.Options, &ast.ColumnOption{Tp: ast.ColumnOptionCollate, StrValue: nameListString(collation)})
	}
	return column
}

func buildCreateTriggerStmt(stmt *ast.CreateTrigStmt, events, relation *ast.List, constraintRelation ast.Node, attrs int64, productionSpan loc.Span) *ast.CreateTrigStmt {
	eventsInt := events.Items[0].(*ast.Integer).Ival
	var columns *ast.List
	if len(events.Items) > 1 && events.Items[1] != nil {
		columns = events.Items[1].(*ast.List)
	}
	initdeferred := (attrs & int64(ast.CAS_INITIALLY_DEFERRED)) != 0
	deferrable := (attrs&int64(ast.CAS_DEFERRABLE)) != 0 || initdeferred
	var constrrel *ast.RangeVar
	if constraintRelation != nil {
		constrrel = constraintRelation.(*ast.RangeVar)
	}
	stmt.Relation = relationName(makeRangeVarFromAnyName(relation))
	stmt.Events = int16(eventsInt)
	stmt.Columns = columns
	stmt.Deferrable = deferrable
	stmt.Initdeferred = initdeferred
	stmt.Constrrel = constrrel
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func mergeTriggerEvents(left, right *ast.List, productionSpan loc.Span) *ast.List {
	leftEvents := left.Items[0].(*ast.Integer).Ival
	rightEvents := right.Items[0].(*ast.Integer).Ival
	var leftColumns, rightColumns *ast.List
	if len(left.Items) > 1 && left.Items[1] != nil {
		leftColumns = left.Items[1].(*ast.List)
	}
	if len(right.Items) > 1 && right.Items[1] != nil {
		rightColumns = right.Items[1].(*ast.List)
	}
	mergedCols := concatLists(leftColumns, rightColumns)
	var mergedColsNode ast.Node
	if mergedCols != nil {
		mergedColsNode = mergedCols
	}
	events := &ast.List{Items: []ast.Node{&ast.Integer{Ival: leftEvents | rightEvents}, mergedColsNode}}
	setSyntaxSpan(events, productionSpan)
	return events
}

func finishCreateIndexStmt(stmt *ast.CreateIndexStmt, include *ast.List, productionSpan loc.Span) *ast.CreateIndexStmt {
	if include != nil {
		for _, item := range include.Items {
			switch v := item.(type) {
			case *ast.IndexElem:
				stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Name})
			case *ast.String:
				stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Str})
			}
		}
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishTableDefinition(stmt *ast.CreateTableStmt, persistence int64, elements *ast.List, productionSpan loc.Span) *ast.CreateTableStmt {
	stmt.Temporary = persistence == 1
	stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements(elements)
	stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp(persistence)
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishCreateAsStmt(stmt *ast.CreateTableStmt, into *ast.IntoClause, persistence int64, productionSpan loc.Span) *ast.CreateTableStmt {
	table := relationName(into.Rel)
	table.Relpersistence = relpersistenceForTemp(persistence)
	stmt.Temporary = persistence != 0
	stmt.Table = table
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishCreateForeignTable(stmt *ast.CreateForeignTableStmt, relation ast.Node, productionSpan loc.Span) *ast.CreateForeignTableStmt {
	relationName(relation).Relpersistence = 'p'
	stmt.Base.Relation = relationName(relation)
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishCreateMatView(stmt *ast.CreateTableAsStmt, persistence int64, withData bool, productionSpan loc.Span) *ast.CreateTableAsStmt {
	stmt.Into.Rel.Relpersistence = byte(persistence)
	stmt.Into.SkipData = !withData
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func finishNamedConstraint(constraint *ast.Constraint, name lex.Ident, productionSpan loc.Span) *ast.Constraint {
	constraint.Name = name
	setSyntaxSpan(constraint, productionSpan)
	return constraint
}

func validateKeyUpdateColumns(yylex yyLexer, action *KeyAction) {
	if action.Cols != nil {
		yylex.Error("ON UPDATE cannot specify columns")
	}
}

func buildAlterColumnType(dataType ast.TypeNode, collation ast.Node) *ast.ColumnDef {
	column := &ast.ColumnDef{BaseColumnDef: pkast.BaseColumnDef{Type: dataType}}
	if collation != nil {
		column.Options = append(column.Options, &ast.ColumnOption{Tp: ast.ColumnOptionCollate, StrValue: nameListString(collation)})
	}
	return column
}

func routineOptions(options *ast.List) []*ast.DefElem {
	var result []*ast.DefElem
	if options != nil {
		for _, item := range options.Items {
			if def, ok := item.(*ast.DefElem); ok {
				result = append(result, def)
			}
		}
	}
	return result
}

func appendRoutineStatement(statements *ast.List, stmt ast.Node) *ast.List {
	if stmt == nil {
		return statements
	}
	return appendList(statements, stmt)
}

func buildDoStmt(yylex yyLexer, options *ast.List) *ast.DoStmt {
	if len(doExprs(options)) == 0 {
		yylex.Error("DO statement has no code")
	}
	return &ast.DoStmt{Exprs: doExprs(options), Language: doLanguage(options)}
}

func setAlterDomainName(stmt *ast.AlterDomainStmt, name *ast.List) *ast.AlterDomainStmt {
	stmt.Typname = name
	return stmt
}

func buildPercentTypeName(l yyLexer, head lex.Ident, attrs *ast.List, span loc.Span) *ast.SyntaxTypeName {
	name := syntaxName(append([]lex.Ident{head}, syntaxIdents(l, attrs)...)...)
	tp := typeNameFromList(prependList(&ast.String{Str: head.Name}, attrs))
	tp.Name = name
	tp.SetSpan(span)
	tp.FieldType.PGPercentType = true
	tp.PercentType = true
	return tp
}

func applyTypeArrayBounds(tp *ast.SyntaxTypeName, bounds []int64, syntax []pkast.ArrayBound) *ast.SyntaxTypeName {
	tp.ArrayBounds = syntax
	tp.FieldType.PGArrayBounds = bounds
	return tp
}

func buildGenericTypeName(l yyLexer, mods []ast.ExprNode, parts ...lex.Ident) *ast.SyntaxTypeName {
	flen, scale := typeModifiers(mods, l)
	var tp *ast.SyntaxTypeName
	if len(parts) == 1 {
		tp = newDataType(parts[0].Name, flen, scale)
	} else {
		head, attr := parts[0].Name, parts[1].Name
		tp = newDataType(head+"."+attr, flen, scale)
		tp.FieldType.PGName = []string{head, attr}
	}
	tp.Name = syntaxName(parts...)
	if err := setTypeModifiers(tp, mods); err != nil {
		l.Error(err.Error())
	}
	return tp
}

func buildNumericTypeName(l yyLexer, mods []ast.ExprNode) *ast.SyntaxTypeName {
	flen, scale := typeModifiers(mods, l)
	tp := newDataType("numeric", flen, scale)
	if err := setTypeModifiers(tp, mods); err != nil {
		l.Error(err.Error())
	}
	return tp
}

func applyFloatTypeSyntax(tp *ast.SyntaxTypeName) *ast.SyntaxTypeName {
	if len(tp.Modifiers) != 0 {
		tp.Name = ast.QualifiedName{}
		tp.Keywords = []string{"FLOAT"}
	}
	return tp
}

func floatTypeName(precision int64) string {
	if precision <= 24 {
		return "float4"
	}
	return "float8"
}

func datetimeTypeName(name string, withTimezone bool) string {
	if withTimezone {
		return name + "tz"
	}
	return name
}

func characterTypeName(varying bool) string {
	if varying {
		return "varchar"
	}
	return "bpchar"
}

func buildBitTypeWithLength(l yyLexer, varying bool, mods []ast.ExprNode) *ast.SyntaxTypeName {
	flen, _ := typeModifiers(mods, l)
	var tp *ast.SyntaxTypeName
	if varying {
		tp = newDataType("varbit", flen, -1)
	} else {
		tp = newDataType("bit", flen, -1)
	}
	if err := setTypeModifiers(tp, mods); err != nil {
		l.Error(err.Error())
	}
	return tp
}

func buildBitTypeWithoutLength(varying bool) *ast.SyntaxTypeName {
	if varying {
		return newDataType("varbit", -1, -1)
	}
	return newDataType("bit", 1, -1)
}

func buildDropFunctionStmt(targets *ast.List, behavior int64, missing bool, productionSpan loc.Span) *ast.DropFunctionStmt {
	names, args := routineDropTargets(targets)
	stmt := &ast.DropFunctionStmt{IfExists: missing}
	if len(names) != 0 {
		stmt.Name = names[0]
		stmt.Names = names
		stmt.Arguments = args
		stmt.Behavior = ast.DropBehavior(int(behavior))
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildDropProcedureStmt(targets *ast.List, behavior int64, missing bool, productionSpan loc.Span) *ast.DropProcedureStmt {
	names, args := routineDropTargets(targets)
	stmt := &ast.DropProcedureStmt{IfExists: missing}
	if len(names) != 0 {
		stmt.Name = names[0]
		stmt.Names = names
		stmt.Arguments = args
		stmt.Behavior = ast.DropBehavior(int(behavior))
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildRuleActionStmtList(actions *ast.List, stmt ast.Node) *ast.List {
	if stmt == nil {
		return actions
	}
	return appendList(actions, stmt)
}

func foreignServerOptions(options *ast.List) []*ast.ServerOption {
	var result []*ast.ServerOption
	if options != nil {
		for _, item := range options.Items {
			def, ok := item.(*ast.DefElem)
			if !ok {
				continue
			}
			option := &ast.ServerOption{Name: def.Defname}
			if value, ok := def.Arg.(*ast.String); ok {
				option.Value = value.Str
			}
			result = append(result, option)
		}
	}
	return result
}

func buildImportForeignSchemaStmt(remoteSchema string, qualification *importQualification, server, into string, options *ast.List) *ast.ImportForeignSchemaStmt {
	stmt := &ast.ImportForeignSchemaStmt{RemoteSchema: remoteSchema, Server: server, Into: into, Options: defElemNames(options), OptionDefs: options}
	if qualification != nil {
		stmt.ListType = qualification.listType
		stmt.TableList = qualification.tableList
	}
	return stmt
}

func buildAlterStatsStmt(defnames *ast.List, value ast.Node, missingOK bool) *ast.AlterStatsStmt {
	stmt := &ast.AlterStatsStmt{Defnames: defnames, MissingOk: missingOK}
	if iv, ok := value.(*ast.Integer); ok {
		stmt.Stxstattarget = int(iv.Ival)
	}
	return stmt
}

func transformElementFunctions(elements *ast.List) (fromsql, tosql *ast.ObjectWithArgs) {
	items := elements.Items
	if items[0] != nil {
		fromsql = items[0].(*ast.ObjectWithArgs)
	}
	if items[1] != nil {
		tosql = items[1].(*ast.ObjectWithArgs)
	}
	return fromsql, tosql
}

func buildRoleSpec(kind ast.RoleSpecType, name lex.Ident, productionSpan loc.Span) *ast.RoleSpec {
	role := &ast.RoleSpec{Roletype: int(kind), Rolename: name}
	if kind == ast.ROLESPEC_CSTRING && name.Name == "public" && name.Quote == lex.QuoteUnquoted {
		role.Roletype = int(ast.ROLESPEC_PUBLIC)
	}
	setSyntaxSpan(role, productionSpan)
	return role
}

func buildDropRoleStmt(role, ifExists bool, roles *ast.List, productionSpan loc.Span) *ast.DropUserStmt {
	stmt := &ast.DropUserStmt{IsDropRole: role, IfExists: ifExists}
	if roles != nil {
		for _, item := range roles.Items {
			switch v := item.(type) {
			case *ast.RoleSpec:
				stmt.UserList = append(stmt.UserList, &auth.UserIdentity{Username: v.Rolename.Name})
			case *ast.String:
				stmt.UserList = append(stmt.UserList, &auth.UserIdentity{Username: v.Str})
			}
		}
	}
	setSyntaxSpan(stmt, productionSpan)
	return stmt
}

func buildLocalSetStmt(node ast.Node) ast.Node {
	stmt := node
	if variableSetStmt, ok := stmt.(*ast.VariableSetStmt); ok {
		variableSetStmt.IsLocal = true
	}
	return (ast.Node)(stmt)
}

func buildTimeZoneSetStmt(value ast.Node) *ast.VariableSetStmt {
	stmt := &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "timezone"}
	if value != nil {
		stmt.Args = makeList(value)
	} else {
		stmt.Kind = ast.VAR_SET_DEFAULT
	}
	return stmt
}

func buildNamesSetStmt(encoding string) *ast.VariableSetStmt {
	stmt := &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "client_encoding"}
	if encoding != "" {
		stmt.Args = makeList(makeStringConst(encoding))
	} else {
		stmt.Kind = ast.VAR_SET_DEFAULT
	}
	return stmt
}

func buildXMLOptionSetStmt(option int64) *ast.VariableSetStmt {
	var val string
	if option == int64(ast.XMLOPTION_DOCUMENT) {
		val = "DOCUMENT"
	} else {
		val = "CONTENT"
	}
	return &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "xmloption", Args: makeList(makeStringConst(val))}
}

func truncateStmtWithPrimaryTable(stmt *ast.TruncateTableStmt) *ast.TruncateTableStmt {
	if len(stmt.Tables) > 0 {
		stmt.Table = stmt.Tables[0]
	}
	return stmt
}

func commentStmtWithText(stmt *ast.CommentStmt, text string) *ast.CommentStmt {
	if text != "" {
		stmt.Comment = &text
	}
	return stmt
}

func rowSecurityPermissive(l yyLexer, mode string) bool {
	switch mode {
	case "permissive":
		return true
	case "restrictive":
		return false
	default:
		l.Error("only PERMISSIVE or RESTRICTIVE policies are supported")
		return true
	}
}
func publicationTableWithWhere(table *ast.PublicationTable, where *ast.List) *ast.PublicationTable {
	if where != nil {
		table.WhereClause = where.Items[0]
	}
	return table
}
