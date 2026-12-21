package ast

import (
	"errors"
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

var ErrUnsupportedRestore = errors.New("SQL restoration is unsupported")

// Preserve SQL type keywords in statements while retaining standalone type projections.
const wrappedQuery format.RestoreFlags = 1 << 63

func preserveQuerySyntax(ctx *format.RestoreCtx) func() {
	flags := ctx.Flags
	ctx.Flags |= wrappedQuery
	return func() { ctx.Flags = flags }
}

var dropKeywords = map[ObjectType]string{
	OBJECT_ACCESS_METHOD: "ACCESS METHOD", OBJECT_AGGREGATE: "AGGREGATE",
	OBJECT_COLLATION: "COLLATION", OBJECT_CONVERSION: "CONVERSION",
	OBJECT_DOMAIN: "DOMAIN", OBJECT_EVENT_TRIGGER: "EVENT TRIGGER",
	OBJECT_EXTENSION: "EXTENSION", OBJECT_FDW: "FOREIGN DATA WRAPPER",
	OBJECT_FOREIGN_TABLE: "FOREIGN TABLE", OBJECT_INDEX: "INDEX",
	OBJECT_LANGUAGE: "LANGUAGE", OBJECT_MATVIEW: "MATERIALIZED VIEW",
	OBJECT_CAST: "CAST", OBJECT_TRANSFORM: "TRANSFORM", OBJECT_ROUTINE: "ROUTINE",
	OBJECT_OPCLASS: "OPERATOR CLASS", OBJECT_OPFAMILY: "OPERATOR FAMILY", OBJECT_OPERATOR: "OPERATOR",
	OBJECT_POLICY: "POLICY", OBJECT_PUBLICATION: "PUBLICATION",
	OBJECT_RULE: "RULE", OBJECT_SCHEMA: "SCHEMA", OBJECT_STATISTIC_EXT: "STATISTICS",
	OBJECT_TSCONFIGURATION: "TEXT SEARCH CONFIGURATION",
	OBJECT_TSDICTIONARY:    "TEXT SEARCH DICTIONARY",
	OBJECT_TSPARSER:        "TEXT SEARCH PARSER", OBJECT_TSTEMPLATE: "TEXT SEARCH TEMPLATE",
	OBJECT_TYPE: "TYPE",
}

func restoreNode(ctx *format.RestoreCtx, node Node) error {
	if !nodePresent(node) {
		return fmt.Errorf("restore PostgreSQL node: nil node")
	}
	if ctx == nil {
		return fmt.Errorf("restore PostgreSQL node: nil restore context")
	}
	if err := ctx.Err(); err != nil {
		return err
	}
	switch n := node.(type) {
	case *CreateTableAsStmt:
		if n.Objtype != "OBJECT_MATVIEW" || n.Into == nil || n.Into.Rel == nil || !nodePresent(n.Query) {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		into := n.Into
		ctx.WriteKeyword("CREATE ")
		if into.Rel.Relpersistence == 'u' {
			ctx.WriteKeyword("UNLOGGED ")
		}
		ctx.WriteKeyword("MATERIALIZED VIEW ")
		if n.IfNotExists {
			ctx.WriteKeyword("IF NOT EXISTS ")
		}
		if err := into.Rel.Restore(ctx); err != nil {
			return err
		}
		if err := restoreAsColumns(ctx, into.ColNames); err != nil {
			return err
		}
		if into.AccessMethod != "" {
			ctx.WriteKeyword(" USING ")
			ctx.WriteName(into.AccessMethod)
		}
		if into.Options != nil {
			ctx.WriteKeyword(" WITH ")
			if err := restoreRelOptions(ctx, into.Options); err != nil {
				return err
			}
		}
		if into.TableSpaceName.Present() {
			ctx.WriteKeyword(" TABLESPACE ")
			ctx.WriteIdent(into.TableSpaceName)
		}
		ctx.WriteKeyword(" AS ")
		if err := n.Query.Restore(ctx); err != nil {
			return err
		}
		if into.SkipData {
			ctx.WriteKeyword(" WITH NO DATA")
		}
	case *CurrentOfExpr:
		if n.CursorName == "" || n.CursorParam != 0 {
			return fmt.Errorf("%w: CURRENT OF parameter", ErrUnsupportedRestore)
		}
		ctx.WriteKeyword("CURRENT OF ")
		ctx.WriteName(n.CursorName)
	case *GroupingFunc:
		return restoreListCall(ctx, "GROUPING", n.Args)
	case *CreateDomainStmt:
		return restoreCreateDomain(ctx, n)
	case *AlterDomainStmt:
		return restoreAlterDomain(ctx, n)
	case *CompositeTypeStmt, *CreateEnumStmt, *CreateRangeStmt:
		return restoreCreateType(ctx, n)
	case *AlterEnumStmt:
		return restoreAlterEnum(ctx, n)
	case *CreateStatsStmt:
		return restoreCreateStats(ctx, n)
	case *StatsElem:
		return restoreStatsElem(ctx, n)
	case *AlterStatsStmt:
		return restoreAlterStats(ctx, n)
	case *CreateExtensionStmt:
		return restoreCreateExtension(ctx, n)
	case *CreateForeignTableStmt:
		return restoreCreateForeignTable(ctx, n)
	case *CreateFdwStmt:
		ctx.WriteKeyword("CREATE FOREIGN DATA WRAPPER ")
		return restoreFdw(ctx, n.Fdwname, n.FuncOptions, n.Options, false)
	case *AlterFdwStmt:
		ctx.WriteKeyword("ALTER FOREIGN DATA WRAPPER ")
		return restoreFdw(ctx, n.Fdwname, n.FuncOptions, n.Options, true)
	case *CreateUserMappingStmt:
		ctx.WriteKeyword("CREATE USER MAPPING ")
		if n.IfNotExists {
			ctx.WriteKeyword("IF NOT EXISTS ")
		}
		return restoreUserMapping(ctx, n.User, n.Servername, n.Options, false)
	case *AlterUserMappingStmt:
		ctx.WriteKeyword("ALTER USER MAPPING ")
		return restoreUserMapping(ctx, n.User, n.Servername, n.Options, true)
	case *DropUserMappingStmt:
		ctx.WriteKeyword("DROP USER MAPPING ")
		if n.MissingOk {
			ctx.WriteKeyword("IF EXISTS ")
		}
		return restoreUserMapping(ctx, n.User, n.Servername, nil, false)
	case *CreateSubscriptionStmt:
		if n.Subname == "" {
			return fmt.Errorf("CREATE SUBSCRIPTION has no name")
		}
		ctx.WriteKeyword("CREATE SUBSCRIPTION ")
		ctx.WriteName(n.Subname)
		ctx.WriteKeyword(" CONNECTION ")
		ctx.WriteString(n.Conninfo)
		return restoreSubscriptionPublications(ctx, n.Publication, n.Options)
	case *AlterSubscriptionStmt:
		return restoreAlterSubscription(ctx, n)
	case *DropSubscriptionStmt:
		if n.Subname == "" || n.Behavior != DROP_RESTRICT && n.Behavior != DROP_CASCADE {
			return fmt.Errorf("invalid DROP SUBSCRIPTION")
		}
		ctx.WriteKeyword("DROP SUBSCRIPTION ")
		if n.MissingOk {
			ctx.WriteKeyword("IF EXISTS ")
		}
		ctx.WriteName(n.Subname)
		if n.Behavior == DROP_CASCADE {
			ctx.WriteKeyword(" CASCADE")
		}
	case *RenameStmt:
		return restoreRename(ctx, n)
	case *AlterObjectSchemaStmt:
		if n.Newschema == "" {
			return fmt.Errorf("SET SCHEMA has no destination")
		}
		if err := restoreAlterTarget(ctx, n.ObjectType, n.Relation, n.Object, n.MissingOk, n.Only); err != nil {
			return err
		}
		ctx.WriteKeyword(" SET SCHEMA ")
		ctx.WriteName(n.Newschema)
	case *AlterOwnerStmt:
		if n.Newowner == nil || n.Relation != nil || RoleSpecType(n.Newowner.Roletype) == ROLESPEC_CSTRING && !n.Newowner.Rolename.Present() {
			return fmt.Errorf("invalid OWNER TO target")
		}
		if err := restoreAlterTarget(ctx, n.ObjectType, nil, n.Object, false, false); err != nil {
			return err
		}
		ctx.WriteKeyword(" OWNER TO ")
		return n.Newowner.Restore(ctx)
	case *NamedArgExpr:
		if n.Name == "" || !nodePresent(n.Arg) {
			return fmt.Errorf("incomplete named argument")
		}
		ctx.WriteName(n.Name)
		ctx.WritePlain(" => ")
		return n.Arg.Restore(ctx)
	case *DropStmt:
		kind := ObjectType(n.RemoveType)
		keyword := dropKeywords[kind]
		onRelation := kind == OBJECT_POLICY || kind == OBJECT_RULE
		if keyword == "" || n.Concurrent && kind != OBJECT_INDEX ||
			onRelation && (n.ObjectName == "" || len(n.Objects) != 1) {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		ctx.WriteKeyword("DROP " + keyword + " ")
		if n.Concurrent {
			ctx.WriteKeyword("CONCURRENTLY ")
		}
		if n.Missing_ok {
			ctx.WriteKeyword("IF EXISTS ")
		}
		switch kind {
		case OBJECT_AGGREGATE, OBJECT_ROUTINE, OBJECT_OPERATOR, OBJECT_OPCLASS, OBJECT_OPFAMILY, OBJECT_CAST, OBJECT_TRANSFORM:
			return restoreTypedDrop(ctx, n)
		}
		if onRelation {
			ctx.WriteName(n.ObjectName)
			ctx.WriteKeyword(" ON ")
		}
		if err := restoreRoutineTargets(ctx, n.Objects, nil, DropBehavior(n.Behavior)); err != nil {
			return err
		}
		// Omitting RESTRICT here would reparse as a specialized DropIndexStmt.
		if n.Concurrent && n.Behavior == int(DROP_RESTRICT) && len(n.Objects) == 1 && len(n.Objects[0].Name.Parts) == 1 {
			ctx.WriteKeyword(" RESTRICT")
		}
		return ctx.Err()
	case *CreatePublicationStmt:
		ctx.WriteKeyword("CREATE PUBLICATION ")
		ctx.WriteName(n.Pubname)
		if n.ForAllTables {
			if n.Pubobjects != nil {
				return fmt.Errorf("conflicting publication targets")
			}
			ctx.WriteKeyword(" FOR ALL TABLES")
		} else if n.Pubobjects != nil {
			ctx.WriteKeyword(" FOR ")
			if err := restorePublicationObjects(ctx, n.Pubobjects); err != nil {
				return err
			}
		}
		if n.Options != nil {
			ctx.WriteKeyword(" WITH ")
			return restoreRelOptions(ctx, n.Options)
		}
	case *AlterPublicationStmt:
		if n.ForAllTables {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		ctx.WriteKeyword("ALTER PUBLICATION ")
		ctx.WriteName(n.Pubname)
		if n.Options != nil && n.Action == DEFELEM_UNSPEC && n.Pubobjects == nil {
			ctx.WriteKeyword(" SET ")
			return restoreRelOptions(ctx, n.Options)
		}
		action := map[DefElemAction]string{DEFELEM_ADD: " ADD ", DEFELEM_SET: " SET ", DEFELEM_DROP: " DROP "}[n.Action]
		if action == "" || n.Options != nil {
			return fmt.Errorf("invalid publication action")
		}
		ctx.WriteKeyword(action)
		return restorePublicationObjects(ctx, n.Pubobjects)
	case *RuleStmt:
		return restoreRule(ctx, n)
	case *TableLikeClause:
		if n.Relation == nil || n.Columns != nil || n.AncillaryData != nil || n.RelationOid != 0 {
			return fmt.Errorf("%w for CREATE TABLE LIKE", ErrUnsupportedRestore)
		}
		ctx.WriteKeyword("LIKE ")
		if err := n.Relation.Restore(ctx); err != nil {
			return err
		}
		options := n.Options
		prefix := " INCLUDING "
		if options&^511 != 0 {
			ctx.WriteKeyword(" INCLUDING ALL")
			prefix = " EXCLUDING "
			options = ^options
		}
		if options&^511 != 0 {
			return fmt.Errorf("%w for unknown LIKE options", ErrUnsupportedRestore)
		}
		for i, word := range []string{"COMMENTS", "COMPRESSION", "CONSTRAINTS", "DEFAULTS", "GENERATED", "IDENTITY", "INDEXES", "STATISTICS", "STORAGE"} {
			if options&(1<<i) != 0 {
				ctx.WriteKeyword(prefix + word)
			}
		}
	case *FuncCall:
		if n.Funcname == nil || n.AggOrder != nil || n.AggFilter != nil || n.Over != nil || n.AggWithinGroup || n.AggStar || n.AggDistinct || n.FuncVariadic {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		if n.FuncFormat == int(COERCE_SQL_SYNTAX) {
			return restoreSQLSyntaxCall(ctx, n)
		}
		if len(n.Funcname.Items) != 1 || n.Args != nil {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		name, ok := n.Funcname.Items[0].(*String)
		if !ok || name == nil || name.Str != "merge_action" {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		ctx.WriteKeyword("MERGE_ACTION()")
	case *String:
		ctx.WriteString(n.Str)
	case *Integer:
		ctx.WritePlainf("%d", n.Ival)
	case *Float:
		ctx.WritePlain(n.Fval)
	case *Boolean:
		if n.Boolval {
			ctx.WriteKeyword("TRUE")
		} else {
			ctx.WriteKeyword("FALSE")
		}
	case *A_Star:
		ctx.WritePlain("*")
	case *DefineStmt:
		return restoreDefine(ctx, n)
	case *AlterCollationStmt:
		ctx.WriteKeyword("ALTER COLLATION ")
		if err := restoreNameList(ctx, n.Collname); err != nil {
			return err
		}
		ctx.WriteKeyword(" REFRESH VERSION")
	case *AlterTypeStmt:
		if n.TypeName == nil || len(n.TypeName.Name.Parts) == 0 {
			return fmt.Errorf("missing ALTER TYPE name")
		}
		ctx.WriteKeyword("ALTER TYPE ")
		if err := n.TypeName.Restore(ctx); err != nil {
			return err
		}
		ctx.WriteKeyword(" SET")
		return restoreDefinition(ctx, n.Options)
	case *AlterTSDictionaryStmt:
		ctx.WriteKeyword("ALTER TEXT SEARCH DICTIONARY ")
		if err := restoreNameList(ctx, n.Dictname); err != nil {
			return err
		}
		return restoreDefinition(ctx, n.Options)
	case *AlterTSConfigurationStmt:
		return restoreTSConfiguration(ctx, n)
	case *CreateConversionStmt:
		ctx.WriteKeyword("CREATE ")
		if n.Def {
			ctx.WriteKeyword("DEFAULT ")
		}
		ctx.WriteKeyword("CONVERSION ")
		if err := restoreNameList(ctx, n.ConversionName); err != nil {
			return err
		}
		ctx.WriteKeyword(" FOR ")
		ctx.WriteString(n.ForEncodingName)
		ctx.WriteKeyword(" TO ")
		ctx.WriteString(n.ToEncodingName)
		ctx.WriteKeyword(" FROM ")
		return restoreNameList(ctx, n.FuncName)
	case *CreateAmStmt:
		if n.Amname == "" {
			return fmt.Errorf("missing access method name")
		}
		ctx.WriteKeyword("CREATE ACCESS METHOD ")
		ctx.WriteName(n.Amname)
		switch n.Amtype {
		case AMTYPE_INDEX:
			ctx.WriteKeyword(" TYPE INDEX HANDLER ")
		case AMTYPE_TABLE:
			ctx.WriteKeyword(" TYPE TABLE HANDLER ")
		default:
			return fmt.Errorf("invalid access method type %d", n.Amtype)
		}
		return restoreNameList(ctx, n.HandlerName)
	case *CreatePLangStmt:
		return restorePLang(ctx, n)
	case *A_Indirection:
		arg, ok := n.Arg.(ExprNode)
		if !ok || arg == nil {
			return fmt.Errorf("indirection has no expression")
		}
		if err := arg.Restore(ctx); err != nil {
			return err
		}
		if n.Indirection == nil {
			return ctx.Err()
		}
		for _, item := range n.Indirection.Items {
			switch v := item.(type) {
			case *String:
				ctx.WritePlain(".")
				ctx.WriteName(v.Str)
			case *A_Star:
				ctx.WritePlain(".*")
			case *A_Indices:
				if err := restoreIndices(ctx, v); err != nil {
					return err
				}
			default:
				return fmt.Errorf("%w: indirection element %T", ErrUnsupportedRestore, item)
			}
		}
	case *A_Const:
		if n.Isnull {
			ctx.WriteKeyword("NULL")
		} else {
			if n.Val == nil {
				return fmt.Errorf("constant has no value")
			}
			return n.Val.Restore(ctx)
		}
	case *DefElem:
		if n.Defname == "" || n.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid relation option")
		}
		if n.Defnamespace != "" {
			ctx.WriteName(n.Defnamespace)
			ctx.WritePlain(".")
		}
		ctx.WriteName(n.Defname)
		if n.Arg != nil {
			ctx.WritePlain(" = ")
			return n.Arg.Restore(ctx)
		}
	case *RoleSpec:
		switch RoleSpecType(n.Roletype) {
		case ROLESPEC_CSTRING:
			ctx.WriteIdent(n.Rolename)
		case ROLESPEC_CURRENT_ROLE:
			ctx.WriteKeyword("CURRENT_ROLE")
		case ROLESPEC_CURRENT_USER:
			ctx.WriteKeyword("CURRENT_USER")
		case ROLESPEC_SESSION_USER:
			ctx.WriteKeyword("SESSION_USER")
		case ROLESPEC_PUBLIC:
			ctx.WriteKeyword("PUBLIC")
		default:
			return fmt.Errorf("unsupported role target %d", n.Roletype)
		}
	case *List:
		for i, child := range n.Items {
			if i > 0 {
				ctx.WritePlain(", ")
			}
			if child == nil {
				return fmt.Errorf("list has a nil child at index %d", i)
			}
			if err := child.Restore(ctx); err != nil {
				return err
			}
		}
	case *FunctionParameter:
		if n.ArgType == nil {
			return fmt.Errorf("routine parameter has no type")
		}
		switch n.Mode {
		case FUNC_PARAM_IN, FUNC_PARAM_TABLE:
			if n.ExplicitIn && n.Mode == FUNC_PARAM_IN {
				ctx.WriteKeyword("IN ")
			}
		case FUNC_PARAM_OUT:
			ctx.WriteKeyword("OUT ")
		case FUNC_PARAM_INOUT:
			ctx.WriteKeyword("INOUT ")
		case FUNC_PARAM_VARIADIC:
			ctx.WriteKeyword("VARIADIC ")
		default:
			return fmt.Errorf("invalid parameter mode %d", n.Mode)
		}
		if n.Name != "" {
			ctx.WriteName(n.Name)
			ctx.WritePlain(" ")
		}
		if err := n.ArgType.Restore(ctx); err != nil {
			return err
		}
		if n.Defexpr != nil {
			ctx.WriteKeyword(" DEFAULT ")
			return n.Defexpr.Restore(ctx)
		}
	case *VacuumRelation:
		if n.Relation == nil {
			return fmt.Errorf("maintenance relation has no name")
		}
		if n.Oid != 0 {
			return fmt.Errorf("%w: maintenance relation OID", ErrUnsupportedRestore)
		}
		if err := n.Relation.Restore(ctx); err != nil {
			return err
		}
		if n.VaCols != nil {
			ctx.WritePlain(" (")
			for i, item := range n.VaCols.Items {
				name, ok := item.(*String)
				if !ok || name == nil {
					return fmt.Errorf("invalid maintenance column")
				}
				if i > 0 {
					ctx.WritePlain(", ")
				}
				ctx.WriteName(name.Str)
			}
			ctx.WritePlain(")")
		}
	case *PartitionSpec:
		switch strings.ToLower(n.Strategy) {
		case "r", "range":
			ctx.WriteKeyword("RANGE")
		case "l", "list":
			ctx.WriteKeyword("LIST")
		case "h", "hash":
			ctx.WriteKeyword("HASH")
		default:
			if n.Strategy == "" {
				return fmt.Errorf("partition strategy is missing")
			}
			ctx.WriteName(n.Strategy)
		}
		if n.PartParams == nil || len(n.PartParams.Items) == 0 {
			return fmt.Errorf("partition has no keys")
		}
		ctx.WritePlain(" (")
		if err := n.PartParams.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	case *PartitionElem:
		switch {
		case n.Name != "":
			ctx.WriteName(n.Name)
		case n.Expr != nil:
			ctx.WritePlain("(")
			if err := n.Expr.Restore(ctx); err != nil {
				return err
			}
			ctx.WritePlain(")")
		default:
			return fmt.Errorf("partition key has no expression")
		}
		if n.Collation != nil {
			ctx.WriteKeyword(" COLLATE ")
			if err := restoreNameList(ctx, n.Collation); err != nil {
				return err
			}
		}
		if n.Opclass != nil {
			ctx.WritePlain(" ")
			if err := restoreNameList(ctx, n.Opclass); err != nil {
				return err
			}
		}
	case *CreateOpClassStmt:
		return restoreOpClass(ctx, n)
	case *CreateOpClassItem:
		return restoreOpClassItem(ctx, n)
	case *CreateOpFamilyStmt:
		ctx.WriteKeyword("CREATE OPERATOR FAMILY ")
		return restoreOpFamily(ctx, n.Opfamilyname, n.Amname)
	case *AlterOpFamilyStmt:
		ctx.WriteKeyword("ALTER OPERATOR FAMILY ")
		if err := restoreOpFamily(ctx, n.Opfamilyname, n.Amname); err != nil {
			return err
		}
		if n.IsDrop {
			ctx.WriteKeyword(" DROP ")
		} else {
			ctx.WriteKeyword(" ADD ")
		}
		return restoreOpClassItems(ctx, n.Items, n.IsDrop)
	case *AlterOperatorStmt:
		return restoreAlterOperator(ctx, n)
	case *CreateCastStmt:
		return restoreCreateCast(ctx, n)
	case *CreateTransformStmt:
		return restoreCreateTransform(ctx, n)
	case *ObjectWithArgs:
		if n.IsOperator {
			return restoreOperatorSignature(ctx, n)
		}
		if err := restoreNameList(ctx, n.Objname); err != nil {
			return err
		}
		if !n.ArgsUnspecified {
			if n.ArgOptions != nil {
				return restoreRoutineArguments(ctx, n, true)
			}
			ctx.WritePlain("(")
			if n.Objargs != nil {
				if err := n.Objargs.Restore(ctx); err != nil {
					return err
				}
			}
			ctx.WritePlain(")")
		}
	case *VariableSetStmt:
		return restoreVariableSet(ctx, n)
	case *AlterSeqStmt:
		ctx.WriteKeyword("ALTER SEQUENCE ")
		if n.MissingOk {
			ctx.WriteKeyword("IF EXISTS ")
		}
		if n.Sequence == nil {
			return fmt.Errorf("ALTER SEQUENCE has no target")
		}
		if err := n.Sequence.Restore(ctx); err != nil {
			return err
		}
		return restoreSeqOptions(ctx, n.Options)
	case *CreateTrigStmt:
		return restoreTrigger(ctx, n)
	case *TriggerTransition:
		if n.Name == "" {
			return fmt.Errorf("trigger transition has no name")
		}
		if n.IsNew {
			ctx.WriteKeyword("NEW ")
		} else {
			ctx.WriteKeyword("OLD ")
		}
		if n.IsTable {
			ctx.WriteKeyword("TABLE AS ")
		} else {
			ctx.WriteKeyword("ROW AS ")
		}
		ctx.WriteName(n.Name)
	case *LockingClause:
		switch LockClauseStrength(n.Strength) {
		case LCS_FORKEYSHARE:
			ctx.WriteKeyword("FOR KEY SHARE")
		case LCS_FORSHARE:
			ctx.WriteKeyword("FOR SHARE")
		case LCS_FORNOKEYUPDATE:
			ctx.WriteKeyword("FOR NO KEY UPDATE")
		case LCS_FORUPDATE:
			ctx.WriteKeyword("FOR UPDATE")
		default:
			return fmt.Errorf("invalid lock strength %d", n.Strength)
		}
		if n.LockedRels != nil {
			ctx.WriteKeyword(" OF ")
			for i, rel := range n.LockedRels.Items {
				if i > 0 {
					ctx.WritePlain(", ")
				}
				if rel == nil {
					return fmt.Errorf("lock has a nil relation")
				}
				if err := rel.Restore(ctx); err != nil {
					return err
				}
			}
		}
		switch LockWaitPolicy(n.WaitPolicy) {
		case LockWaitBlock:
		case LockWaitError:
			ctx.WriteKeyword(" NOWAIT")
		case LockWaitSkip:
			ctx.WriteKeyword(" SKIP LOCKED")
		default:
			return fmt.Errorf("invalid lock wait policy %d", n.WaitPolicy)
		}
	case *TransactionStmt:
		command := map[TransactionStmtKind]string{
			TRANS_STMT_PREPARE: "PREPARE TRANSACTION ", TRANS_STMT_COMMIT_PREPARED: "COMMIT PREPARED ",
			TRANS_STMT_ROLLBACK_PREPARED: "ROLLBACK PREPARED ",
		}[n.Kind]
		if command == "" || n.Options != nil || n.Savepoint != "" || n.Chain {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		ctx.WriteKeyword(command)
		ctx.WriteString(n.Gid)
	case *LockStmt:
		return restoreLockTable(ctx, n)
	case *ConstraintsSetStmt:
		if n.Constraints != nil {
			return fmt.Errorf("%w for SET CONSTRAINTS column options", ErrUnsupportedRestore)
		}
		ctx.WriteKeyword("SET CONSTRAINTS ")
		if n.Names == nil {
			ctx.WriteKeyword("ALL")
		} else if err := restoreTypedList[*RangeVar](ctx, n.Names); err != nil {
			return err
		}
		if n.Deferred {
			ctx.WriteKeyword(" DEFERRED")
		} else {
			ctx.WriteKeyword(" IMMEDIATE")
		}
	case *CreatePolicyStmt:
		if err := restorePolicyTarget(ctx, "CREATE POLICY ", n.PolicyName, n.Table); err != nil {
			return err
		}
		if !n.Permissive {
			ctx.WriteKeyword(" AS RESTRICTIVE")
		}
		switch n.CmdName {
		case "all":
		case "select", "insert", "update", "delete":
			ctx.WriteKeyword(" FOR " + n.CmdName)
		default:
			return fmt.Errorf("invalid policy command %q", n.CmdName)
		}
		return restorePolicyClauses(ctx, n.Roles, n.Qual, n.WithCheck)
	case *AlterPolicyStmt:
		if err := restorePolicyTarget(ctx, "ALTER POLICY ", n.PolicyName, n.Table); err != nil {
			return err
		}
		return restorePolicyClauses(ctx, n.Roles, n.Qual, n.WithCheck)
	case *CreateEventTrigStmt:
		return restoreEventTrigger(ctx, n)
	case *AlterEventTrigStmt:
		mode := map[byte]string{
			TRIGGER_FIRES_ON_ORIGIN: " ENABLE", TRIGGER_FIRES_ON_REPLICA: " ENABLE REPLICA",
			TRIGGER_FIRES_ALWAYS: " ENABLE ALWAYS", TRIGGER_DISABLED: " DISABLE",
		}[n.Tgenabled]
		if n.Trigname == "" || mode == "" {
			return fmt.Errorf("invalid ALTER EVENT TRIGGER")
		}
		ctx.WriteKeyword("ALTER EVENT TRIGGER ")
		ctx.WriteName(n.Trigname)
		ctx.WriteKeyword(mode)
	case *CreateRoleStmt:
		if n.StmtType != ROLESTMT_GROUP || n.Role == "" {
			return fmt.Errorf("%w for %T", ErrUnsupportedRestore, n)
		}
		ctx.WriteKeyword("CREATE GROUP ")
		ctx.WriteName(n.Role)
		return restoreRoleOptions(ctx, n.Options)
	case *AlterRoleStmt:
		return restoreAlterGroup(ctx, n)
	case *AlterRoleSetStmt:
		ctx.WriteKeyword("ALTER ROLE ")
		if n.Role == nil {
			ctx.WriteKeyword("ALL")
		} else if err := n.Role.Restore(ctx); err != nil {
			return err
		}
		if n.Database != "" {
			ctx.WriteKeyword(" IN DATABASE ")
			ctx.WriteName(n.Database)
		}
		return restoreSetResetClause(ctx, n.Setstmt)
	case *AlterDatabaseSetStmt:
		if !n.Dbname.Present() {
			return fmt.Errorf("ALTER DATABASE has no name")
		}
		ctx.WriteKeyword("ALTER DATABASE ")
		ctx.WriteIdent(n.Dbname)
		return restoreSetResetClause(ctx, n.Setstmt)
	case *DropdbStmt:
		return restoreDropDatabase(ctx, n)
	case *AlterDefaultPrivilegesStmt:
		return restoreDefaultPrivileges(ctx, n)
	case *RangeVar:
		if n.Catalogname != "" {
			ctx.WriteName(n.Catalogname)
			ctx.WritePlain(".")
		}
		if n.Schemaname != "" {
			ctx.WriteName(n.Schemaname)
			ctx.WritePlain(".")
		}
		if n.Relname == "" {
			return fmt.Errorf("relation has no name")
		}
		ctx.WriteName(n.Relname)
	case *IntoClause:
		if n.Rel == nil {
			return fmt.Errorf("SELECT INTO has no target")
		}
		if n.Rel.Relpersistence == 't' {
			ctx.WriteKeyword("TEMPORARY ")
		}
		if n.Rel.Relpersistence == 'u' {
			ctx.WriteKeyword("UNLOGGED ")
		}
		if err := n.Rel.Restore(ctx); err != nil {
			return err
		}
		return ctx.Err()
	case *SQLValueFunction:
		return restoreSQLValue(ctx, n)
	case *JsonScalarExpr:
		if n.Output != nil {
			return fmt.Errorf("%w: JSON_SCALAR output", ErrUnsupportedRestore)
		}
		ctx.WriteKeyword("JSON_SCALAR(")
		if err := n.Expr.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	case *JsonValueExpr, *JsonParseExpr, *JsonSerializeExpr, *JsonObjectConstructor,
		*JsonArrayConstructor, *JsonArrayQueryConstructor, *JsonKeyValue, *JsonObjectAgg,
		*JsonArgument, *JsonIsPredicate, *JsonFuncExpr, *JsonArrayAgg:
		return restoreJSON(ctx, n)
	case *JsonBehavior:
		switch n.Btype {
		case JSON_BEHAVIOR_ERROR:
			ctx.WriteKeyword("ERROR")
		case JSON_BEHAVIOR_NULL:
			ctx.WriteKeyword("NULL")
		case JSON_BEHAVIOR_TRUE:
			ctx.WriteKeyword("TRUE")
		case JSON_BEHAVIOR_FALSE:
			ctx.WriteKeyword("FALSE")
		case JSON_BEHAVIOR_UNKNOWN:
			ctx.WriteKeyword("UNKNOWN")
		case JSON_BEHAVIOR_EMPTY_ARRAY:
			ctx.WriteKeyword("EMPTY ARRAY")
		case JSON_BEHAVIOR_EMPTY_OBJECT:
			ctx.WriteKeyword("EMPTY OBJECT")
		case JSON_BEHAVIOR_DEFAULT:
			if !nodePresent(n.Expr) {
				return fmt.Errorf("JSON DEFAULT has no expression")
			}
			ctx.WriteKeyword("DEFAULT ")
			return n.Expr.Restore(ctx)
		default:
			return fmt.Errorf("unsupported JSON behavior %d", n.Btype)
		}
	case *XmlExpr:
		return restoreXML(ctx, n)
	case *XmlSerialize:
		return restoreXMLSerialize(ctx, n)
	case *CTESearchClause:
		return restoreCTESearch(ctx, n)
	case *CTECycleClause:
		return restoreCTECycle(ctx, n)
	default:
		return fmt.Errorf("%w for %T", ErrUnsupportedRestore, node)
	}
	return ctx.Err()
}

func restoreCreateExtension(ctx *format.RestoreCtx, n *CreateExtensionStmt) error {
	if n == nil || n.Extname == "" {
		return fmt.Errorf("CREATE EXTENSION has no name")
	}
	var items []Node
	if n.Options != nil {
		items = n.Options.Items
	}
	for i, item := range items {
		option, ok := item.(*DefElem)
		if !ok || option == nil || option.Defnamespace != "" || option.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid CREATE EXTENSION option %d", i)
		}
		switch option.Defname {
		case "schema", "new_version":
			if value, ok := option.Arg.(*String); !ok || value == nil || value.Str == "" {
				return fmt.Errorf("invalid CREATE EXTENSION %s option", option.Defname)
			}
		case "cascade":
			if value, ok := option.Arg.(*Boolean); !ok || value == nil || !value.Boolval {
				return fmt.Errorf("invalid CREATE EXTENSION CASCADE option")
			}
		default:
			return fmt.Errorf("%w: CREATE EXTENSION option %q", ErrUnsupportedRestore, option.Defname)
		}
	}

	ctx.WriteKeyword("CREATE EXTENSION ")
	if n.IfNotExists {
		ctx.WriteKeyword("IF NOT EXISTS ")
	}
	ctx.WriteName(n.Extname)
	if len(items) == 0 {
		return ctx.Err()
	}
	ctx.WriteKeyword(" WITH ")
	for i, item := range items {
		if i > 0 {
			ctx.WritePlain(" ")
		}
		option := item.(*DefElem)
		switch option.Defname {
		case "schema":
			ctx.WriteKeyword("SCHEMA ")
			ctx.WriteName(option.Arg.(*String).Str)
		case "new_version":
			ctx.WriteKeyword("VERSION ")
			ctx.WriteString(option.Arg.(*String).Str)
		case "cascade":
			ctx.WriteKeyword("CASCADE")
		}
	}
	return ctx.Err()
}

func restoreCreateForeignTable(ctx *format.RestoreCtx, n *CreateForeignTableStmt) error {
	base := &n.Base
	if base.Relation == nil || n.Servername == "" {
		return fmt.Errorf("CREATE FOREIGN TABLE requires a table and server")
	}
	if base.InhRelations != nil {
		for _, item := range base.InhRelations.Items {
			if parent, ok := item.(*RangeVar); !ok || parent == nil || parent.Relname == "" {
				return fmt.Errorf("CREATE FOREIGN TABLE has an invalid parent")
			}
		}
	}
	if base.Partbound != nil {
		if base.InhRelations == nil || len(base.InhRelations.Items) != 1 {
			return fmt.Errorf("CREATE FOREIGN TABLE PARTITION OF requires one parent")
		}
		if bound, ok := base.Partbound.(*PartitionBoundSpec); !ok || bound == nil {
			return fmt.Errorf("CREATE FOREIGN TABLE PARTITION OF has an invalid bound")
		}
		if !canRestoreForeignPartitionElements(base.TableElts) {
			return fmt.Errorf("%w for CREATE FOREIGN TABLE PARTITION OF table elements", ErrUnsupportedRestore)
		}
	}
	if n.Options != nil {
		for i, item := range n.Options.Items {
			option, ok := item.(*DefElem)
			if !ok || option == nil || option.Defaction != int(DEFELEM_UNSPEC) {
				return fmt.Errorf("invalid foreign table option %d", i)
			}
			if value, ok := option.Arg.(*String); !ok || value == nil {
				return fmt.Errorf("foreign table option %d requires a string value", i)
			}
		}
	}

	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE FOREIGN TABLE ")
	if base.IfNotExists {
		ctx.WriteKeyword("IF NOT EXISTS ")
	}
	if err := base.Relation.Restore(ctx); err != nil {
		return err
	}
	if base.Partbound != nil {
		ctx.WriteKeyword(" PARTITION OF ")
		if err := base.InhRelations.Restore(ctx); err != nil {
			return err
		}
	}
	if base.Partbound == nil || base.TableElts != nil && len(base.TableElts.Items) > 0 {
		ctx.WritePlain(" (")
		if base.TableElts != nil {
			if err := base.TableElts.Restore(ctx); err != nil {
				return err
			}
		}
		ctx.WritePlain(")")
	}
	if base.Partbound != nil {
		ctx.WritePlain(" ")
		if err := base.Partbound.Restore(ctx); err != nil {
			return err
		}
	} else if base.InhRelations != nil {
		ctx.WriteKeyword(" INHERITS ")
		if err := restoreRelOptions(ctx, base.InhRelations); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" SERVER ")
	ctx.WriteName(n.Servername)
	if n.Options != nil {
		ctx.WritePlain(" ")
		return restoreAlterOptions(ctx, n.Options)
	}
	return ctx.Err()
}

func canRestoreForeignPartitionElements(elements *List) bool {
	if elements == nil {
		return true
	}
	// shortcut: support bare columns and anonymous nullability until other partition elements round-trip losslessly.
	for _, item := range elements.Items {
		column, ok := item.(*ColumnDef)
		if !ok || column == nil || column.Type != nil {
			return false
		}
		for _, option := range column.Options {
			if option == nil || option.ConName.Present() {
				return false
			}
			if option.Tp != ColumnOptionNull && option.Tp != ColumnOptionNotNull {
				return false
			}
		}
	}
	return true
}

// restoreCTESearch writes the SEARCH clause of a recursive CTE.
func restoreCTESearch(ctx *format.RestoreCtx, search *CTESearchClause) error {
	if search == nil || search.SearchColList == nil {
		return fmt.Errorf("invalid CTE search clause")
	}
	ctx.WriteKeyword("SEARCH ")
	if search.SearchBreadthFirst {
		ctx.WriteKeyword("BREADTH ")
	} else {
		ctx.WriteKeyword("DEPTH ")
	}
	ctx.WriteKeyword("FIRST BY ")
	for i, item := range search.SearchColList.Items {
		name, ok := item.(*String)
		if !ok || name == nil || name.Str == "" {
			return fmt.Errorf("invalid CTE search column %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		ctx.WriteName(name.Str)
	}
	ctx.WriteKeyword(" SET ")
	if search.SearchSeqColumn == "" {
		return fmt.Errorf("invalid CTE search sequence column")
	}
	ctx.WriteName(search.SearchSeqColumn)
	return ctx.Err()
}

// restoreCTECycle writes the CYCLE clause of a recursive CTE.
func restoreCTECycle(ctx *format.RestoreCtx, cycle *CTECycleClause) error {
	if cycle == nil || cycle.CycleColList == nil {
		return fmt.Errorf("invalid CTE cycle clause")
	}
	ctx.WriteKeyword("CYCLE ")
	for i, item := range cycle.CycleColList.Items {
		name, ok := item.(*String)
		if !ok || name == nil || name.Str == "" {
			return fmt.Errorf("invalid CTE cycle column %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		ctx.WriteName(name.Str)
	}
	ctx.WriteKeyword(" SET ")
	if cycle.CycleMarkColumn == "" {
		return fmt.Errorf("invalid CTE cycle mark column")
	}
	ctx.WriteName(cycle.CycleMarkColumn)
	ctx.WriteKeyword(" TO ")
	if err := restoreCTEConstant(ctx, cycle.CycleMarkValue); err != nil {
		return err
	}
	ctx.WriteKeyword(" DEFAULT ")
	if err := restoreCTEConstant(ctx, cycle.CycleMarkDefault); err != nil {
		return err
	}
	ctx.WriteKeyword(" USING ")
	if cycle.CyclePathColumn == "" {
		return fmt.Errorf("invalid CTE cycle path column")
	}
	ctx.WriteName(cycle.CyclePathColumn)
	return ctx.Err()
}

// restoreCTEConstant writes a CYCLE mark value, which PostgreSQL only accepts
// as a literal or a typed literal.
func restoreCTEConstant(ctx *format.RestoreCtx, value Node) error {
	switch v := value.(type) {
	case *FuncCastExpr:
		if v.FunctionType != CastFunction || v.Tp == nil {
			return fmt.Errorf("%w: CTE cycle value", ErrUnsupportedRestore)
		}
		if !nodePresent(v.Tp) || v.Tp.TypeCore() == nil {
			return fmt.Errorf("invalid CTE cycle value type")
		}
		if err := v.Tp.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(" ")
		return v.Expr.Restore(ctx)
	case ValueExpr:
		return value.Restore(ctx)
	case nil:
		return fmt.Errorf("invalid CTE cycle value")
	default:
		return fmt.Errorf("%w: CTE cycle value %T", ErrUnsupportedRestore, value)
	}
}

func restoreLocking(ctx *format.RestoreCtx, locks *List) error {
	for _, item := range locks.Items {
		lock, ok := item.(*LockingClause)
		if !ok || lock == nil {
			return fmt.Errorf("invalid locking clause %T", item)
		}
		ctx.WritePlain(" ")
		if err := lock.Restore(ctx); err != nil {
			return err
		}
	}
	return ctx.Err()
}

func restorePublicationObjects(ctx *format.RestoreCtx, objects *List) error {
	if objects == nil || len(objects.Items) == 0 {
		return fmt.Errorf("missing publication objects")
	}
	defer preserveQuerySyntax(ctx)()
	for i, item := range objects.Items {
		obj, ok := item.(*PublicationObjSpec)
		if !ok || obj == nil {
			return fmt.Errorf("invalid publication object %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		t := obj.Pubtable
		switch obj.Pubobjtype {
		case PUBLICATIONOBJ_TABLES_IN_SCHEMA:
			ctx.WriteKeyword("TABLES IN SCHEMA ")
			ctx.WriteName(obj.Name)
			continue
		case PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA:
			ctx.WriteKeyword("TABLES IN SCHEMA CURRENT_SCHEMA")
			continue
		case PUBLICATIONOBJ_TABLE:
			ctx.WriteKeyword("TABLE ")
		case PUBLICATIONOBJ_CONTINUATION:
			if t == nil {
				ctx.WriteKeyword("CURRENT_SCHEMA")
				continue
			}
		default:
			return fmt.Errorf("invalid publication object type %d", obj.Pubobjtype)
		}
		if t == nil || t.Relation == nil {
			return fmt.Errorf("missing publication table")
		}
		if t.Only {
			ctx.WriteKeyword("ONLY ")
		}
		if err := t.Relation.Restore(ctx); err != nil {
			return err
		}
		if t.Columns != nil {
			ctx.WritePlain(" (")
			if err := restoreColumnNames(ctx, t.Columns); err != nil {
				return err
			}
			ctx.WritePlain(")")
		}
		if t.WhereClause != nil {
			ctx.WriteKeyword(" WHERE (")
			if err := t.WhereClause.Restore(ctx); err != nil {
				return err
			}
			ctx.WritePlain(")")
		}
	}
	return ctx.Err()
}

func restoreRule(ctx *format.RestoreCtx, n *RuleStmt) error {
	event := map[CmdType]string{CMD_SELECT: "SELECT", CMD_INSERT: "INSERT", CMD_UPDATE: "UPDATE", CMD_DELETE: "DELETE"}[n.Event]
	if event == "" || n.Relation == nil || n.Rulename == "" {
		return fmt.Errorf("invalid rule definition")
	}
	defer preserveQuerySyntax(ctx)()
	ctx.WriteKeyword("CREATE ")
	if n.Replace {
		ctx.WriteKeyword("OR REPLACE ")
	}
	ctx.WriteKeyword("RULE ")
	ctx.WriteName(n.Rulename)
	ctx.WriteKeyword(" AS ON " + event + " TO ")
	if err := n.Relation.Restore(ctx); err != nil {
		return err
	}
	if n.WhereClause != nil {
		ctx.WriteKeyword(" WHERE ")
		if err := n.WhereClause.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(" DO ")
	if n.Instead {
		ctx.WriteKeyword("INSTEAD ")
	}
	if n.Actions == nil || len(n.Actions.Items) == 0 {
		ctx.WriteKeyword("NOTHING")
		return ctx.Err()
	}
	if len(n.Actions.Items) > 1 {
		ctx.WritePlain("(")
	}
	for i, action := range n.Actions.Items {
		if !nodePresent(action) {
			return fmt.Errorf("invalid rule action %d", i)
		}
		if i > 0 {
			ctx.WritePlain("; ")
		}
		if err := action.Restore(ctx); err != nil {
			return fmt.Errorf("rule action %d: %w", i, err)
		}
	}
	if len(n.Actions.Items) > 1 {
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

func restoreRelOptions(ctx *format.RestoreCtx, options *List) error {
	if options == nil || len(options.Items) == 0 {
		return fmt.Errorf("relation options are missing")
	}
	ctx.WritePlain("(")
	if err := options.Restore(ctx); err != nil {
		return err
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAlterOptions(ctx *format.RestoreCtx, options *List) error {
	if options == nil || len(options.Items) == 0 {
		return fmt.Errorf("foreign options are missing")
	}
	ctx.WriteKeyword("OPTIONS (")
	for i, item := range options.Items {
		option, ok := item.(*DefElem)
		if !ok || option == nil || option.Defname == "" || option.Defnamespace != "" {
			return fmt.Errorf("invalid foreign option %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		switch DefElemAction(option.Defaction) {
		case DEFELEM_UNSPEC:
		case DEFELEM_ADD:
			ctx.WriteKeyword("ADD ")
		case DEFELEM_SET:
			ctx.WriteKeyword("SET ")
		case DEFELEM_DROP:
			if option.Arg != nil {
				return fmt.Errorf("DROP option has a value")
			}
			ctx.WriteKeyword("DROP ")
		default:
			return fmt.Errorf("invalid option action %d", option.Defaction)
		}
		ctx.WriteName(option.Defname)
		if option.Arg != nil {
			ctx.WritePlain(" ")
			if err := option.Arg.Restore(ctx); err != nil {
				return err
			}
		}
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreNameList(ctx *format.RestoreCtx, names *List) error {
	if names == nil || len(names.Items) == 0 {
		return fmt.Errorf("qualified name is missing")
	}
	for i, item := range names.Items {
		name, ok := item.(*String)
		if !ok || name == nil || name.Str == "" {
			return fmt.Errorf("invalid name component %T", item)
		}
		if i > 0 {
			ctx.WritePlain(".")
		}
		ctx.WriteName(name.Str)
	}
	return ctx.Err()
}

// restoreSeqOptions writes a sequence option list back in keyword form,
// because the grammar only accepts `INCREMENT`, `AS`, `OWNED BY`, ...
func restoreSeqOptions(ctx *format.RestoreCtx, options *List) error {
	return restoreSequenceOptions(ctx, options, false)
}

func restoreSequenceOptions(ctx *format.RestoreCtx, options *List, alterIdentity bool) error {
	if options == nil {
		return ctx.Err()
	}
	for _, item := range options.Items {
		option, ok := item.(*DefElem)
		if !ok || option == nil || option.Defaction != int(DEFELEM_UNSPEC) || option.Defnamespace != "" || option.Arg != nil && !nodePresent(option.Arg) {
			return fmt.Errorf("%w: sequence option %T", ErrUnsupportedRestore, item)
		}
		if alterIdentity && option.Defname != "restart" {
			ctx.WriteKeyword(" SET")
			switch option.Defname {
			case "as", "owned_by":
				return fmt.Errorf("invalid ALTER IDENTITY option %q", option.Defname)
			case "generated":
				mode, ok := option.Arg.(ValueExpr)
				if !ok {
					return fmt.Errorf("missing identity generation mode")
				}
				switch mode.GetValue() {
				case int64('a'):
					ctx.WriteKeyword(" GENERATED ALWAYS")
				case int64('d'):
					ctx.WriteKeyword(" GENERATED BY DEFAULT")
				default:
					return fmt.Errorf("invalid identity generation mode")
				}
				continue
			}
		}
		var value string
		switch arg := option.Arg.(type) {
		case nil:
		case *Float:
			value = arg.Fval
		case *Integer:
			value = fmt.Sprint(arg.Ival)
		case *Boolean:
			value = fmt.Sprint(arg.Boolval)
		case *DataType:
			var out strings.Builder
			if err := arg.Restore(format.NewRestoreCtx(ctx.Flags|wrappedQuery, &out)); err != nil {
				return err
			}
			value = out.String()
		case *List:
			var out strings.Builder
			if err := restoreNameList(format.NewRestoreCtx(format.DefaultRestoreFlags, &out), arg); err != nil {
				return err
			}
			value = out.String()
		default:
			return fmt.Errorf("%w: sequence option argument %T", ErrUnsupportedRestore, option.Arg)
		}
		ctx.WritePlain(" ")
		switch option.Defname {
		case "as":
			ctx.WriteKeyword("AS ")
			ctx.WritePlain(value)
		case "cache":
			ctx.WriteKeyword("CACHE ")
			ctx.WritePlain(value)
		case "cycle":
			if value == "true" {
				ctx.WriteKeyword("CYCLE")
			} else {
				ctx.WriteKeyword("NO CYCLE")
			}
		case "increment":
			ctx.WriteKeyword("INCREMENT ")
			ctx.WritePlain(value)
		case "minvalue":
			if value == "" {
				ctx.WriteKeyword("NO MINVALUE")
			} else {
				ctx.WriteKeyword("MINVALUE ")
				ctx.WritePlain(value)
			}
		case "maxvalue":
			if value == "" {
				ctx.WriteKeyword("NO MAXVALUE")
			} else {
				ctx.WriteKeyword("MAXVALUE ")
				ctx.WritePlain(value)
			}
		case "owned_by":
			ctx.WriteKeyword("OWNED BY ")
			ctx.WritePlain(value)
		case "sequence_name":
			ctx.WriteKeyword("SEQUENCE NAME ")
			ctx.WritePlain(value)
		case "start":
			ctx.WriteKeyword("START ")
			ctx.WritePlain(value)
		case "restart":
			ctx.WriteKeyword("RESTART")
			if value != "" {
				ctx.WritePlain(" ")
				ctx.WritePlain(value)
			}
		case "logged":
			if value == "true" {
				ctx.WriteKeyword("LOGGED")
			} else {
				ctx.WriteKeyword("UNLOGGED")
			}
		default:
			return fmt.Errorf("%w: sequence option %q", ErrUnsupportedRestore, option.Defname)
		}
	}
	return ctx.Err()
}

func restoreVariableSet(ctx *format.RestoreCtx, n *VariableSetStmt) error {
	if n.Kind == VAR_RESET_ALL {
		ctx.WriteKeyword("RESET ALL")
		return ctx.Err()
	}
	if n.Name == "" {
		return fmt.Errorf("SET has no parameter name")
	}
	switch n.Kind {
	case VAR_RESET:
		ctx.WriteKeyword("RESET ")
		ctx.WriteName(n.Name)
		return ctx.Err()
	case VAR_SET_VALUE, VAR_SET_DEFAULT, VAR_SET_CURRENT:
		ctx.WriteKeyword("SET ")
		if n.IsLocal {
			ctx.WriteKeyword("LOCAL ")
		}
		ctx.WriteName(n.Name)
	case VAR_SET_MULTI:
		if n.Args == nil || len(n.Args.Items) == 0 {
			return fmt.Errorf("SET has no transaction values")
		}
		ctx.WriteKeyword("SET ")
		if n.IsLocal {
			ctx.WriteKeyword("LOCAL ")
		}
		switch n.Name {
		case "TRANSACTION SNAPSHOT":
			if len(n.Args.Items) != 1 {
				return fmt.Errorf("SET TRANSACTION SNAPSHOT requires one value")
			}
			ctx.WriteKeyword("TRANSACTION SNAPSHOT ")
			return n.Args.Restore(ctx)
		case "TRANSACTION":
			ctx.WriteKeyword("TRANSACTION ")
		case "SESSION CHARACTERISTICS":
			ctx.WriteKeyword("SESSION CHARACTERISTICS AS TRANSACTION ")
		default:
			return fmt.Errorf("invalid transaction SET name %q", n.Name)
		}
		return restoreTransactionModes(ctx, n.Args)
	default:
		return fmt.Errorf("%w: SET kind %d", ErrUnsupportedRestore, n.Kind)
	}
	switch n.Kind {
	case VAR_SET_CURRENT:
		ctx.WriteKeyword(" FROM CURRENT")
	case VAR_SET_DEFAULT:
		ctx.WriteKeyword(" TO DEFAULT")
	case VAR_SET_VALUE:
		if n.Args == nil || len(n.Args.Items) == 0 {
			return fmt.Errorf("SET has no values")
		}
		ctx.WriteKeyword(" TO ")
		return n.Args.Restore(ctx)
	}
	return ctx.Err()
}

func restoreTransactionModes(ctx *format.RestoreCtx, modes *List) error {
	for i, item := range modes.Items {
		option, ok := item.(*DefElem)
		if !ok || option == nil || option.Defnamespace != "" || option.Defaction != int(DEFELEM_UNSPEC) {
			return fmt.Errorf("invalid transaction mode")
		}
		value, ok := option.Arg.(ValueExpr)
		if !ok {
			return fmt.Errorf("transaction mode has no value")
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		switch option.Defname {
		case "transaction_isolation":
			level, ok := value.GetValue().(string)
			if !ok {
				return fmt.Errorf("invalid isolation level")
			}
			switch strings.ToUpper(level) {
			case "READ UNCOMMITTED", "READ COMMITTED", "REPEATABLE READ", "SERIALIZABLE":
				ctx.WriteKeyword("ISOLATION LEVEL " + level)
			default:
				return fmt.Errorf("invalid isolation level")
			}
		case "transaction_read_only", "transaction_deferrable":
			flag, ok := value.GetValue().(int64)
			if !ok || (flag != 0 && flag != 1) {
				return fmt.Errorf("invalid transaction mode flag")
			}
			on, off := "READ ONLY", "READ WRITE"
			if option.Defname == "transaction_deferrable" {
				on, off = "DEFERRABLE", "NOT DEFERRABLE"
			}
			if flag == 1 {
				ctx.WriteKeyword(on)
			} else {
				ctx.WriteKeyword(off)
			}
		default:
			return fmt.Errorf("invalid transaction mode %q", option.Defname)
		}
	}
	return ctx.Err()
}

func restoreSQLValue(ctx *format.RestoreCtx, n *SQLValueFunction) error {
	var name string
	switch n.Op {
	case SVFOP_CURRENT_DATE:
		name = "CURRENT_DATE"
	case SVFOP_CURRENT_TIME, SVFOP_CURRENT_TIME_N:
		name = "CURRENT_TIME"
	case SVFOP_CURRENT_TIMESTAMP, SVFOP_CURRENT_TIMESTAMP_N:
		name = "CURRENT_TIMESTAMP"
	case SVFOP_LOCALTIME, SVFOP_LOCALTIME_N:
		name = "LOCALTIME"
	case SVFOP_LOCALTIMESTAMP, SVFOP_LOCALTIMESTAMP_N:
		name = "LOCALTIMESTAMP"
	case SVFOP_CURRENT_ROLE:
		name = "CURRENT_ROLE"
	case SVFOP_CURRENT_USER:
		name = "CURRENT_USER"
	case SVFOP_SESSION_USER:
		name = "SESSION_USER"
	case SVFOP_USER:
		name = "USER"
	case SVFOP_CURRENT_CATALOG:
		name = "CURRENT_CATALOG"
	case SVFOP_CURRENT_SCHEMA:
		name = "CURRENT_SCHEMA"
	default:
		return fmt.Errorf("unsupported SQL value operation %d", n.Op)
	}
	ctx.WriteKeyword(name)
	if n.Typmod >= 0 {
		ctx.WritePlainf("(%d)", n.Typmod)
	}
	return ctx.Err()
}

// restoreIndices writes one array subscript, `[x]`, `[x:y]`, `[:y]` or `[x:]`.
func restoreIndices(ctx *format.RestoreCtx, n *A_Indices) error {
	ctx.WritePlain("[")
	if n.IsSlice {
		if n.Lidx != nil {
			if err := n.Lidx.Restore(ctx); err != nil {
				return err
			}
		}
		ctx.WritePlain(":")
		if n.Uidx != nil {
			if err := n.Uidx.Restore(ctx); err != nil {
				return err
			}
		}
	} else if n.Uidx != nil {
		if err := n.Uidx.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain("]")
	return ctx.Err()
}

func restoreListCall(ctx *format.RestoreCtx, name string, args *List) error {
	if args == nil || len(args.Items) == 0 {
		return fmt.Errorf("%s has no arguments", name)
	}
	ctx.WriteKeyword(name + "(")
	if err := args.Restore(ctx); err != nil {
		return err
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreAsColumns(ctx *format.RestoreCtx, names *List) error {
	if names == nil {
		return nil
	}
	ctx.WritePlain(" (")
	if err := restoreColumnNames(ctx, names); err != nil {
		return err
	}
	ctx.WritePlain(")")
	return ctx.Err()
}

func restoreColumnNames(ctx *format.RestoreCtx, names *List) error {
	if len(names.Items) == 0 {
		return fmt.Errorf("empty column list")
	}
	for i, item := range names.Items {
		name, ok := item.(*String)
		if !ok || name == nil || name.Str == "" {
			return fmt.Errorf("invalid column %d", i)
		}
		if i > 0 {
			ctx.WritePlain(", ")
		}
		ctx.WriteName(name.Str)
	}
	return ctx.Err()
}
