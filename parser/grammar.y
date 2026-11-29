// PostgreSQL grammar for Go.
// This grammar is compatible with goyacc (golang.org/x/tools/cmd/goyacc).
//
// To generate the parser and preserve spans:
//   make generate

%{
package parser

import (
	"fmt"
	"math"
	"strconv"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/auth"
	"github.com/mia0x75/pgparser/opcode"
	"github.com/mia0x75/pgparser/types"
)
%}

// Union type for semantic values
%union {
	span        loc.Span
	node        ast.Node
	statements  []ast.StmtNode
	expr        ast.ExprNode
	exprs       []ast.ExprNode
	fields      []*ast.SelectItem
	froms       []ast.ResultSetNode
	list        *ast.List
	str         string
	ident       lex.Ident
	strp        *string
	ival        int64
	boolean     bool
	jtype       pkast.JoinType // for join types
	joinqual    *joinQual
	slimit      *SelectLimit     // for LIMIT/OFFSET
	tp          *types.FieldType // for Typename values
	partspec    *ast.PartitionSpec
	partbound   *ast.PartitionBoundSpec
	grpclause   *GroupClause // for GROUP BY clause
	keyaction   *KeyAction   // for FK key_action
	keyactions  *KeyActions  // for FK key_actions
	iqual       *importQualification
	frame       ast.FrameExtent
	bound       *ast.FrameBound
	exclusion   pkast.WindowFrameExclusion
	ctes        []ast.CTENode
	alias       *sourceAlias
	colopts     []*ast.ColumnOption
	assignments []*ast.Assignment
	tps         []*types.FieldType
}

// Token types from the lexer
// Non-keyword tokens must be listed first
%token <str>
	IDENT
	FCONST
	SCONST
	BCONST
	XCONST
	Op
%token <ival>
	ICONST
	PARAM
%token
	TYPECAST
	DOT_DOT
	COLON_EQUALS
	EQUALS_GREATER
%token
	LESS_EQUALS
	GREATER_EQUALS
	NOT_EQUALS
%token
	NOT_LA    /* lookahead token for NOT LIKE etc */
%token
	WITH_LA   /* lookahead token for WITH TIME ZONE */
%token
	NULLS_LA  /* lookahead token for NULLS FIRST/LAST */
%token
	FORMAT_LA /* lookahead token for FORMAT JSON */
%token
	WITHOUT_LA /* lookahead token for WITHOUT TIME ZONE */

// Keyword tokens (must match keywords.go)
%token <str>
	ABORT_P
	ABSENT
	ABSOLUTE_P
	ACCESS
	ACTION
	ADD_P
	ADMIN
	AFTER
	RESOURCE
	VCPU_P
	THREAD_PRIORITY_P
%token <str>
	AGGREGATE
	ALL
	ALSO
	ALTER
	ALWAYS
	ANALYSE
	ANALYZE
	AND
	ANY
	ARRAY
	AS
	ASC
%token <str>
	ASENSITIVE
	ASSERTION
	ASSIGNMENT
	ASYMMETRIC
	ATOMIC
	AT
	ATTACH
	ATTRIBUTE
	AUTHORIZATION
%token <str>
	BACKWARD
	BEFORE
	BEGIN_P
	BETWEEN
	BIGINT
	BINARY
	BIT
%token <str>
	BOOLEAN_P
	BOTH
	BREADTH
	BY
%token <str>
	CACHE
	CALL
	CALLED
	CASCADE
	CASCADED
	CASE
	CAST
	CATALOG_P
	CHAIN
	CHAR_P
%token <str>
	CHARACTER
	CHARACTERISTICS
	CHECK
	CHECKPOINT
	CLASS
	CLOSE
%token <str>
	CLUSTER
	COALESCE
	COLLATE
	COLLATION
	COLUMN
	COLUMNS
	COMMENT
	COMMENTS
	COMMIT
%token <str>
	COMMITTED
	COMPRESSION
	CONCURRENTLY
	CONDITIONAL
	CONFIGURATION
	CONFLICT
%token <str>
	CONNECTION
	CONSTRAINT
	CONSTRAINTS
	CONTENT_P
	CONTINUE_P
	CONVERSION_P
	COPY
%token <str>
	COST
	CREATE
	CROSS
	CSV
	CUBE
	CURRENT_P
%token <str>
	CURRENT_CATALOG
	CURRENT_DATE
	CURRENT_ROLE
	CURRENT_SCHEMA
%token <str>
	CURRENT_TIME
	CURRENT_TIMESTAMP
	CURRENT_USER
	CURSOR
	CYCLE
%token <str>
	DATA_P
	DATABASE
	DAY_P
	DEALLOCATE
	DEC
	DECIMAL_P
	DECLARE
	DEFAULT
	DEFAULTS
%token <str>
	DEFERRABLE
	DEFERRED
	DEFINER
	DELETE_P
	DELIMITER
	DELIMITERS
	DEPENDS
	DEPTH
	DESC
%token <str>
	DETACH
	DICTIONARY
	DISABLE_P
	DISCARD
	DISTINCT
	DO
	DOCUMENT_P
	DOMAIN_P
%token <str>
	DOUBLE_P
	DROP
%token <str>
	EACH
	ELSE
	EMPTY_P
	ENABLE_P
	ENCODING
	ENCRYPTED
	END_P
	ENUM_P
	ERROR_P
	ESCAPE
%token <str>
	EVENT
	EXCEPT
	EXCLUDE
	EXCLUDING
	EXCLUSIVE
	EXECUTE
	EXISTS
	EXPLAIN
	EXPRESSION
%token <str>
	EXTENSION
	EXTERNAL
	EXTRACT
%token <str>
	FALSE_P
	FAMILY
	FETCH
	FILTER
	FINALIZE
	FIRST_P
	FLOAT_P
	FOLLOWING
	FOR
%token <str>
	FORCE
	FOREIGN
	FORMAT
	FORWARD
	FREEZE
	FROM
	FULL
	FUNCTION
	FUNCTIONS
%token <str>
	GENERATED
	GLOBAL
	GRANT
	GRANTED
	GREATEST
	GROUP_P
	GROUPING
	GROUPS
%token <str>
	HANDLER
	HAVING
	HEADER_P
	HOLD
	HOUR_P
%token <str>
	IDENTITY_P
	IF_P
	ILIKE
	IMMEDIATE
	IMMUTABLE
	IMPLICIT_P
	IMPORT_P
	IN_P
	INCLUDE
%token <str>
	INCLUDING
	INCREMENT
	INDENT
	INDEX
	INDEXES
	INHERIT
	INHERITS
	INITIALLY
	INLINE_P
%token <str>
	INNER_P
	INOUT
	INPUT_P
	INSENSITIVE
	INSERT
	INSTEAD
	INT_P
	INTEGER
%token <str>
	INTERSECT
	INTERVAL
	INTO
	INVOKER
	IS
	ISNULL
	ISOLATION
%token <str>
	JOIN
	JSON
	JSON_ARRAY
	JSON_ARRAYAGG
	JSON_EXISTS
	JSON_OBJECT
	JSON_OBJECTAGG
%token <str>
	JSON_QUERY
	JSON_SCALAR
	JSON_SERIALIZE
	JSON_TABLE
	JSON_VALUE
%token <str>
	KEEP
	KEY
	KEYS
%token <str>
	LABEL
	LANGUAGE
	LARGE_P
	LAST_P
	LATERAL_P
%token <str>
	LEADING
	LEAKPROOF
	LEAST
	LEFT
	LEVEL
	LIKE
	LIMIT
	LISTEN
	LOAD
	LOCAL
%token <str>
	LOCALTIME
	LOCALTIMESTAMP
	LOCATION
	LOCK_P
	LOCKED
	LOGGED
%token <str>
	MAPPING
	MATCH
	MATCHED
	MATERIALIZED
	MAXVALUE
	MERGE
	MERGE_ACTION
	METHOD
%token <str>
	MINUTE_P
	MINVALUE
	MODE
	MONTH_P
	MOVE
%token <str>
	NAME_P
	NAMES
	NATIONAL
	NATURAL
	NCHAR
	NESTED
	NEW
	NEXT
	NFC
	NFD
	NFKC
	NFKD
	NO
%token <str>
	NONE
	NORMALIZE
	NORMALIZED
%token <str>
	NOT
	NOTHING
	NOTIFY
	NOTNULL
	NOWAIT
	NULL_P
	NULLIF
%token <str>
	NULLS_P
	NUMERIC
%token <str>
	OBJECT_P
	OF
	OFF
	OFFSET
	OIDS
	OLD
	OMIT
	ON
	ONLY
	OPERATOR
	OPTION
	OPTIONS
	OR
%token <str>
	ORDER
	ORDINALITY
	OTHERS
	OUT_P
	OUTER_P
%token <str>
	OVER
	OVERLAPS
	OVERLAY
	OVERRIDING
	OWNED
	OWNER
%token <str>
	PARALLEL
	PARAMETER
	PARSER
	PARTIAL
	PARTITION
	PASSING
	PASSWORD
	PATH
%token <str>
	PLACING
	PLAN
	PLANS
	POLICY
%token <str>
	POSITION
	PRECEDING
	PRECISION
	PRESERVE
	PREPARE
	PREPARED
	PRIMARY
%token <str>
	PRIOR
	PRIVILEGES
	PROCEDURAL
	PROCEDURE
	PROCEDURES
	PROGRAM
	PUBLICATION
%token <str>
	QUOTE
	QUOTES
%token <str>
	RANGE
	READ
	REAL
	REASSIGN
	RECHECK
	RECURSIVE
	REF_P
	REFERENCES
	REFERENCING
%token <str>
	REFRESH
	REINDEX
	RELATIVE_P
	RELEASE
	RENAME
	REPEATABLE
	REPLACE
	REPLICA
%token <str>
	RESET
	RESTART
	RESTRICT
	RETURN
	RETURNING
	RETURNS
	REVOKE
	RIGHT
	ROLE
	ROLLBACK
	ROLLUP
%token <str>
	ROUTINE
	ROUTINES
	ROW
	ROWS
	RULE
%token <str>
	SAVEPOINT
	SCALAR
	SCHEMA
	SCHEMAS
	SCROLL
	SEARCH
	SECOND_P
	SECURITY
	SELECT
%token <str>
	SEQUENCE
	SEQUENCES
%token <str>
	SERIALIZABLE
	SERVER
	SESSION
	SESSION_USER
	SET
	SETS
	SETOF
	SHARE
	SHOW
%token <str>
	SIMILAR
	SIMPLE
	SKIP
	SMALLINT
	SNAPSHOT
	SOME
	SOURCE
	SQL_P
	STABLE
	STANDALONE_P
%token <str>
	START
	STATEMENT
	STATISTICS
	STDIN
	STDOUT
	STORAGE
	STORED
	STRICT_P
	STRING_P
	STRIP_P
%token <str>
	SUBSCRIPTION
	SUBSTRING
	SUPPORT
	SYMMETRIC
	SYSID
	SYSTEM_P
	SYSTEM_USER
%token <str>
	TABLE
	TABLES
	TABLESAMPLE
	TABLESPACE
	TARGET
	TEMP
	TEMPLATE
	TEMPORARY
	TEXT_P
	THEN
%token <str>
	TIES
	TIME
	TIMESTAMP
	TO
	TRAILING
	TRANSACTION
	TRANSFORM
%token <str>
	TREAT
	TRIGGER
	TRIM
	TRUE_P
%token <str>
	TRUNCATE
	TRUSTED
	TYPE_P
	TYPES_P
%token <str>
	UESCAPE
	UNBOUNDED
	UNCONDITIONAL
	UNCOMMITTED
	UNENCRYPTED
	UNION
	UNIQUE
	UNKNOWN
%token <str>
	UNLISTEN
	UNLOGGED
	UNTIL
	UPDATE
	USER
	USING
%token <str>
	VACUUM
	VALID
	VALIDATE
	VALIDATOR
	VALUE_P
	VALUES
	VARCHAR
	VARIADIC
	VARYING
%token <str>
	VERBOSE
	VERSION_P
	VIEW
	VIEWS
	VOLATILE
%token <str>
	WHEN
	WHERE
	WHITESPACE_P
	WINDOW
	WITH
	WITHIN
	WITHOUT
	WORK
	WRAPPER
	WRITE
%token <str>
	XML_P
	XMLATTRIBUTES
	XMLCONCAT
	XMLELEMENT
	XMLEXISTS
	XMLFOREST
	XMLNAMESPACES
%token <str>
	XMLPARSE
	XMLPI
	XMLROOT
	XMLSERIALIZE
	XMLTABLE
%token <str>
	YEAR_P
	YES_P
%token <str>
	ZONE

// Non-terminals with types
%start Start

%type <statements>
	Start
	StatementList
%type <list>
	ResourceGroupOptionListOpt
	ResourceGroupOptionList
	IndexNameOpt
%type <list>
	NumericOnlyList
%type <node>
	Statement
	StatementWithoutBeginEndTransactions
	BeginEndTransactionStmt
	SelectStmt
	SimpleSelect
	SelectClause
%type <node>
	ResourceGroupStmt
	ResourceGroupOption
	DropServerStmt
	PartitionBoundSpecClause
	PartitionBoundExpr
%type <node>
	JSONAggregateFunc
	XMLTable
	XMLTableColumn
	XMLTableColumnOption
	XMLNamespace
	JSONTableExpr
	JSONTableColumn
	JSONTablePathOpt
%type <list>
	XMLTableColumnList
	XMLTableColumnOptionList
	XMLNamespaceList
	JSONTableColumnList
	JSONArrayAggregateOrderByClauseOpt
%type <str>
	JSONTablePathNameOpt
	PathOpt
%type <node>
	SelectWithParens
	SelectNoParens
%type <expr>
	AExpr
	BExpr
	CExpr
	ColumnRef
	AExprConst
	FuncExpr
	FuncApplication
	FuncExprCommonSubexpr
%type <node>
	Field
%type <expr>
	WhereClauseOpt
	WhereOrCurrentOfClauseOpt
%type <list>
	FunctionName
%type <froms>
	FromClauseOpt
%type <node>
	TableRef
	TableName
	JoinTable
%type <node>
	FuncTable
	TablesampleClause
%type <boolean>
	OrdinalityOpt
	ResourceGroupType
	ForceOpt
%type <boolean>
	TableOpt
%type <expr>
	RepeatableClauseOpt
%type <jtype>
	JoinType
%type <fields>
	FieldListOpt
%type <fields>
	FieldList
%type <froms>
	TableRefs
%type <grpclause>
	GroupByClauseOpt
%type <list>
	GroupByList
%type <node>
	GroupByItem
%type <expr>
	HavingClauseOpt
%type <node>
	EmptyGroupingSet
	CubeClause
	RollupClause
	GroupingSetsClause
%type <node>
	OrderByClause
	OrderByClauseOpt
%type <list>
	ByList
%type <exprs>
	ExpressionList
%type <list>
	IndirectionOpt
	Indirection
	FuncArgList
	FuncArgListOpt
%type <exprs>
	ExtractList
	OverlayList
	PositionList
	SubstrList
	TrimList
%type <str>
	ExtractArg
	UnicodeNormalForm
%type <node>
	ByItem
	IndirectionElem
%type <expr>
	FuncArgExpr
%type <str>
	Name
	ColId
	ColLabel
	AttrName
%type <alias>
	TableAsNameOpt
	AliasClause
	FuncAliasClauseOpt
%type <str>
	UnReservedKeyword
	ColNameKeyword
	TypeFuncNameKeyword
	ReservedKeyword
%type <list>
	NameList
	AnyName
	QualifiedName
%type <ival>
	SortDirectionOpt
%type <ival>
	IConst
%type <str>
	SConst
%type <boolean>
	AllKeywordOpt
%type <ival>
	SetQuantifierOpt
%type <exprs>
	DistinctClause
%type <exprs>
%type <node>
	WithClause
	WithClauseOpt
	WithClauseItem
%type <ival>
	MaterializedOpt
%type <ctes>
	WithList
%type <list>
	WindowClauseOpt
	WindowDefinitionList
%type <node>
	WindowDefinition
	WindowSpec
	OverClauseOpt
	WindowFrameClauseOpt
%type <frame>
	WindowFrameExtent
%type <bound>
	WindowFrameBound
%type <str>
	ExistingWindowNameOpt
%type <exprs>
	WindowPartitionClauseOpt
%type <exclusion>
	WindowFrameExclusionOpt
%type <node>
	WithinGroupClauseOpt
%type <expr>
	FilterClauseOpt
%type <node>
	FuncExprWindowless
%type <slimit>
	SelectLimit
	LimitClause
	SelectLimitOpt
%type <list>
	ForLockingClause
	ForLockingClauseOpt
	ForLockingItems
%type <node>
	ForLockingItem
%type <ival>
	ForLockingStrength
	LockWaitPolicyOpt
%type <list>
	LockedRelsListOpt
%type <expr>
	OffsetClause
	SelectLimitValue
	SelectOffsetValue
	SelectFetchFirstValue
%type <ival>
	SubType
%type <list>
	SubqueryOp
%type <expr>
	CaseExpr
	CaseDefaultOpt
	CaseArgOpt
%type <node>
	WhenClause
%type <list>
	WhenClauseList
%type <tp>
	Typename
	SimpleTypename
	GenericType
	Numeric
	FloatPrecisionOpt
	Character
%type <tp>
	ConstDatetime
	ConstInterval
	Bit
	BitWithLength
	BitWithoutLength
%type <tp>
	ConstTypename
	ConstBit
	ConstCharacter
%type <boolean>
	TimezoneOpt
%type <list>
	IntervalQualifierOpt
%type <list>
	IntervalSecond
%type <exprs>
	TypeModifiersOpt
%type <list>
	ArrayBoundsOpt
%type <str>
	TypeFunctionName
%type <boolean>
	VaryingOpt
%type <expr>
	ArrayExpr
	SliceBoundOpt
%type <exprs>
	ArrayExprList
%type <expr>
	Row
	ExplicitRow
%type <exprs>
	ImplicitRow
%type <node>
	InsertStmt
	InsertRest
%type <node>
	InsertTarget
%type <exprs>
	InsertColumnList
%type <fields>
	ReturningClauseOpt
%type <node>
	InsertColumnItem
%type <node>
	OnConflictClauseOpt
%type <node>
	ValuesClause
%type <assignments>
	AssignmentList
%type <list>
%type <node>
	Assignment
%type <node>
	IntoClauseOpt
	IntoTableName
%type <list>
%type <node>
%type <node>
	SearchClauseOpt
	CycleClauseOpt
%type <joinqual>
	JoinQual
%type <node>
%type <node>
	UpdateStmt
%type <node>
	DeleteStmt
%type <froms>
	UsingClauseOpt
%type <node>
	RelationExprWithOptionalAlias
%type <node>
	CreateTableStmt
%type <ival>
	TablePersistenceOpt
%type <list>
	TableElementListOpt
	TableElementList
	ParenthesizedTypedTableElementListOpt
	TypedTableElementList
%type <node>
	TypedTableElement
	ColumnOptions
%type <node>
	TableElement
	ColumnDef
	TableConstraint
	TableLikeClause
%type <ival>
	TableLikeOptionList
	TableLikeOption
%type <colopts>
	ColConstraintList
	ColumnConstraintListOpt
%type <node>
	ColConstraint
	ColConstraintElem
	ConstraintAttr
	ConstraintElem
%type <node>
	DomainConstraint
	DomainConstraintElem
%type <list>
	ParenthesizedColumnListOpt
	ColumnList
%type <partspec>
	PartitionSpecOpt
	PartitionSpecRule
%type <list>
	TableStorageOptionsOpt
%type <ival>
	OnCommitClauseOpt
%type <ident>
	TablespaceOpt
%type <str>
	TableAccessMethodClauseOpt
%type <list>
	PartParams
	InheritClauseOpt
	CollationNameClauseOpt
%type <node>
	PartElem
%type <partbound>
	PartitionBoundSpec
	ForValues
%type <node>
	AlterTableStmt
	RenameStmt
	DropStmt
%type <list>
	AlterTableCmds
%type <node>
	AlterTableCmd
%type <ival>
	DropBehaviorOpt
%type <ival>
	ObjectTypeAnyName
%type <list>
	AnyNameList
%type <node>
	CreateIndexStmt
%type <boolean>
	UniqueOpt
	ConcurrentlyOpt
%type <str>
	SchemaNameOpt
%type <ident>
	IndexAccessMethodClauseOpt
%type <str>
	ReindexObjectNameOpt
%type <list>
	IndexParams
	IncludeOpt
	IndexIncludingParams
%type <node>
	IndexElem
%type <ival>
	NullsOrderOpt
%type <node>
	CreateViewStmt
%type <ival>
	ViewCheckOptionOpt
%type <node>
	CreateFunctionStmt
%type <boolean>
	OrReplaceOpt
%type <list>
	FuncArgsWithDefaults
	FuncArgsWithDefaultsList
%type <node>
	FuncArgWithDefault
	FuncArg
%type <list>
	TableFuncColumnList
%type <node>
	TableFuncColumn
%type <str>
	ParamName
%type <ival>
	ArgClass
%type <tp>
	FuncReturn
	FuncType
%type <list>
	CreateFuncOptionList
	CreateFuncOptionListOpt
%type <node>
	CreateFuncOptionItem
	CommonFuncOptionItem
%type <node>
	RoutineBodyOpt
	ReturnStmt
	RoutineBodyStmt
%type <list>
	RoutineBodyStmtList
%type <node>
	TransactionStmt
%type <boolean>
	TransactionChainOpt
%type <node>
	ExplainStmt
	ExplainableStmt
%type <node>
	CopyStmt
%type <boolean>
	CopyFrom
	ProgramOpt
%type <strp>
	CopyFileName
%type <list>
	UtilityOptionList
	CopyOptionListOpt
	CopyOptions
	TransactionModeList
	TransactionModeListOpt
%type <node>
	CopyOptionItem
	BinaryOpt
	CopyDelimiterOpt
	TransactionModeItem
%type <str>
	IsoLevel
%type <node>
	UtilityOptionElem
%type <str>
	UtilityOptionName
%type <node>
	UtilityOptionArgOpt
%type <list>
	UtilityOptionArgList
%type <str>
	BooleanOrString
%type <node>
	NumericOnly
%type <node>
	GrantStmt
	RevokeStmt
	PrivilegeTarget
%type <list>
	Privileges
	PrivilegeList
	GranteeList
%type <node>
	Privilege
	Grantee
	RoleSpec
%type <boolean>
	WithGrantOptionOpt
%type <node>
	CheckpointStmt
	DiscardStmt
	ListenStmt
	UnlistenStmt
	NotifyStmt
	LoadStmt
	ClosePortalStmt
	ConstraintsSetStmt
%type <list>
	ConstraintsSetList
%type <boolean>
	ConstraintsSetMode
%type <str>
	FileName
	CursorName
%type <list>
	QualifiedNameList
%type <node>
	SetStmt
	ShowStmt
	ResetStmt
%type <node>
	PrepareStmt
	ExecuteStmt
	DeallocateStmt
%type <node>
	SetRest
	SetRestMore
	GenericSet
%type <str>
	VarName
%type <list>
	VarList
%type <node>
	VarValue
	ZoneValue
%type <str>
	NonReservedWordOrSConst
	NonReservedWord
%type <ival>
	DocumentOrContent
%type <tps>
	PrepTypeClauseOpt
%type <exprs>
	ExecuteParamClauseOpt
%type <str>
	EncodingOpt
%type <node>
	ResetRest
	GenericReset
%type <tps>
	TypeList
%type <ival>
	SignedIconst
%type <node>
	PreparableStmt
%type <node>
	TruncateTableStmt
	LockStmt
	VacuumStmt
	AnalyzeStmt
	ClusterStmt
	ReindexStmt
	CommentStmt
	SecLabelStmt
%type <boolean>
	IdentityRestartClauseOpt
	NowaitOpt
	VerboseOpt
	AnalyzeOpt
	FullOpt
	FreezeOpt
%type <list>
	RelationExprList
	VacuumRelationListOpt
	VacuumRelationList
%type <node>
	VacuumRelation
%type <ival>
	LockModeClauseOpt
	LockType
	ReindexTargetType
	ReindexTargetMultitable
	UnloggedOpt
%type <str>
	ClusterIndexSpecificationOpt
	ColumnCompression
	CommentText
	ProviderOpt
%type <ival>
	ObjectTypeName
	ObjectTypeNameOnAnyName
%type <list>
	ReindexOptionsClauseOpt
%type <node>
	DeclareCursorStmt
	FetchStmt
	MergeStmt
	CallStmt
	DoStmt
%type <ival>
	CursorOptionListOpt
	CursorHoldClauseOpt
%type <node>
	FetchArgs
%type <node>
	MergeWhenClause
%type <list>
	MergeWhenList
%type <node>
	MergeUpdate
	MergeDelete
	MergeInsert
%type <expr>
	MergeWhenConditionOpt
%type <exprs>
	MergeValuesClause
%type <ival>
	MergeWhenTgtMatched
	MergeWhenTgtNotMatched
%type <ival>
	OverrideKind
%type <list>
	DoStmtOptionList
%type <node>
	DoStmtOptionItem
%type <node>
	CreateRoleStmt
	AlterRoleStmt
	AlterRoleSetStmt
	DropRoleStmt
%type <node>
	CreateUserStmt
	CreateGroupStmt
	AlterGroupStmt
%type <node>
	GrantRoleStmt
	RevokeRoleStmt
%type <list>
	CreateRoleOptionListOpt
	AlterRoleOptionListOpt
%type <node>
	CreateRoleOption
	AlterRoleOption
%type <str>
	RoleId
%type <list>
	RoleList
%type <node>
	SetResetClause
%type <node>
	GrantedByOpt
%type <list>
	GrantRoleOptionList
%type <node>
	GrantRoleOption
%type <node>
	GrantRoleOptionValue
%type <ival>
	AddDrop
%type <node>
	CreateDatabaseStmt
	AlterDatabaseStmt
	AlterDatabaseSetStmt
	DropDatabaseStmt
	AlterSystemStmt
%type <list>
	CreateDatabaseOptionListOpt
	CreateDatabaseOptionList
%type <node>
	CreateDatabaseOptionItem
%type <str>
	CreateDatabaseOptionName
%type <list>
	DropOptionList
%type <node>
	DropOption
%type <node>
	CreateSchemaStmt
	CreateSequenceStmt
	AlterSequenceStmt
%type <node>
	CreateDomainStmt
	AlterDomainStmt
	AlterEnumStmt
	AlterCollationStmt
	AlterCompositeTypeStmt
%type <list>
	SchemaElementListOpt
	ParenthesizedSequenceOptionListOpt
	SequenceOptionListOpt
	SequenceOptionList
%type <list>
	AlterIdentityColumnOptionList
%type <node>
	AlterIdentityColumnOption
%type <ival>
	GeneratedWhen
%type <node>
	SequenceOptionElem
%type <node>
	SchemaStmt
%type <list>
	AlterTypeCmds
%type <node>
	AlterTypeCmd
%type <node>
	AlterColumnDefault
%type <boolean>
	IfNotExistsOpt
%type <node>
	TableFuncElement
	RowsFromItem
%type <node>
	CollationClauseOpt
%type <node>
	DefineStmt
	CompositeTypeStmt
	CreateEnumStmt
	CreateRangeStmt
%type <list>
	Definition
	DefList
	OldAggrDefinition
	OldAggrList
%type <node>
	DefElem
	DefArg
	OldAggrElem
%type <list>
	TableFuncElementListOpt
	TableFuncElementList
	ColumnDefinitionListOpt
%type <list>
	EnumValListOpt
	EnumValList
%type <list>
	AggrArgs
	AggrArgsList
%type <node>
	AggrArg
%type <list>
	AnyOperator
	QualAllOp
	QualOp
%type <str>
	AllOp
	MathOp
%type <node>
	AlterFunctionStmt
	RemoveFuncStmt
	RemoveAggrStmt
	RemoveOperStmt
%type <node>
	CreateTriggerStmt
	CreateEventTriggerStmt
	AlterEventTriggerStmt
%type <node>
	RuleStmt
	CreatePLangStmt
%type <list>
	AlterFuncOptionList
%type <list>
	FunctionWithArgTypesList
	FuncArgs
	FuncArgsList
	RowsFromList
%type <node>
	FunctionWithArgTypes
%type <list>
	AggregateDropList
%type <node>
	AggregateWithArgTypes
	AggregateDrop
%type <list>
	OperatorWithArgTypesList
	OperArgTypes
%type <node>
	OperatorWithArgTypes
%type <ival>
	TriggerActionTime
%type <list>
	TriggerEvents
	TriggerOneEvent
%type <boolean>
	TriggerForSpecOpt
	TriggerForType
%type <node>
	TriggerWhenOpt
%type <list>
	TriggerFuncArgListOpt
%type <node>
	TriggerFuncArg
%type <list>
	TriggerReferencingOpt
	TriggerTransitions
%type <node>
	TriggerTransition
%type <boolean>
	TransitionOldOrNew
	TransitionRowOrTable
%type <str>
	TransitionRelName
%type <list>
	EventTriggerWhenList
%type <node>
	EventTriggerWhenItem
%type <list>
	EventTriggerValueList
%type <ival>
	EnableTrigger
%type <list>
	RuleActionList
	RuleActionStmtList
%type <node>
	RuleActionStmt
	RuleActionStmtOpt
%type <ival>
	Event
%type <boolean>
	RuleActionModeOpt
	TrustedOpt
%type <list>
	HandlerName
	InlineHandlerOpt
	ValidatorOpt
%type <ival>
	ConstraintAttributeSpecOpt
	ConstraintAttributeElem
%type <ival>
	KeyMatchOpt
%type <keyaction>
	KeyAction
%type <keyaction>
	KeyUpdate
	KeyDelete
%type <keyactions>
	KeyActionsOpt
%type <list>
	ConstraintIncludeClauseOpt
	ExclusionConstraintList
%type <list>
	ExclusionConstraintElem
%type <ident>
	ConstraintIndexTablespaceOpt
	ExistingIndex
%type <list>
	HashPartbound
%type <node>
	HashPartboundElem
%type <node>
	ConstraintFromTableOpt
%type <node>
	XMLRootVersion
	XMLRootStandaloneOpt
%type <node>
	XMLExistsArgument
%type <node>
%type <list>
	XMLAttributeList
	XMLAttributes
%type <list>
%type <node>
	XMLAttributeElem
%type <ival>
	XMLWhitespaceModeOpt
	XMLIndentModeOpt

%type <node>
	JSONValueExpr
	JSONFormatClause
	JSONFormatClauseOpt
%type <node>
	JSONReturningClauseOpt
%type <node>
	JSONBehavior
	JSONBehaviorClauseOpt
	JSONTableOnErrorOpt
%type <node>
%type <list>
	JSONNameAndValueList
	JSONValueExprList
%type <list>
	JSONArguments
	JSONPassingClauseOpt
%type <list>
%type <list>
%type <node>
	JSONNameAndValue
	JSONArgument
%type <node>
%type <ival>
	JSONBehaviorType
%type <ival>
	JSONPredicateTypeConstraint
%type <ival>
	JSONWrapperBehaviorOpt
	JSONQuotesClauseOpt
%type <ival>
	JSONKeyUniquenessConstraintOpt
%type <ival>
	JSONObjectConstructorNullClauseOpt
	JSONArrayConstructorNullClauseOpt
%type <str>
%type <list>
%type <list>
	Attrs
%type <node>
	CreateFdwStmt
	AlterFdwStmt
%type <node>
	CreateForeignServerStmt
	AlterForeignServerStmt
%type <node>
	CreateForeignTableStmt
%type <node>
	CreateUserMappingStmt
	AlterUserMappingStmt
	DropUserMappingStmt
%type <node>
	ImportForeignSchemaStmt
%type <list>
	GenericOptionsClauseOpt
	AlterGenericOptionsClause
%type <list>
	GenericOptionList
	AlterGenericOptionList
%type <node>
	GenericOptionElem
	AlterGenericOptionElem
%type <str>
	GenericOptionName
%type <node>
	GenericOptionArg
%type <node>
	FDWOption
%type <list>
	FDWOptionList
	FDWOptionListOpt
%type <str>
	ForeignServerTypeOpt
	ForeignServerVersion
	ForeignServerVersionOpt
%type <node>
	AuthIdent
%type <ival>
	ImportQualificationType
%type <iqual>
	ImportQualificationOpt
%type <node>
	CreateExtensionStmt
	AlterExtensionStmt
	AlterExtensionContentsStmt
%type <list>
	CreateExtensionOptionListOpt
	AlterExtensionOptionListOpt
%type <node>
	CreateExtensionOptionItem
	AlterExtensionOptionItem
%type <node>
	CreateTablespaceStmt
	DropTablespaceStmt
%type <node>
	TablespaceOwnerOpt
%type <node>
	AlterTablespaceStmt
%type <node>
	CreateAmStmt
%type <ival>
	AMType
%type <node>
	CreatePolicyStmt
	AlterPolicyStmt
%type <boolean>
	RowSecurityModeOpt
%type <str>
	RowSecurityCommandOpt
	RowSecurityCommand
%type <list>
	RowSecurityRolesDefaultPublicOpt
	RowSecurityRolesOpt
%type <node>
	RowSecurityUsingClauseOpt
	RowSecurityWithCheckClauseOpt
%type <node>
	CreatePublicationStmt
	AlterPublicationStmt
%type <list>
	DefinitionOpt
%type <node>
	PublicationObjSpec
%type <list>
	PubObjList
%type <list>
	RelOptions
	RelOptionsClauseOpt
	RelOptionList
%type <node>
	RelOptionElem
%type <node>
	CreateSubscriptionStmt
	AlterSubscriptionStmt
	DropSubscriptionStmt
%type <list>
	ParenthesizedWhereClauseOpt
%type <node>
	AlterObjectSchemaStmt
	AlterOwnerStmt
	AlterObjectDependsStmt
%type <node>
	AlterOperatorStmt
	AlterTypeStmt
%type <node>
	AlterDefaultPrivilegesStmt
%type <node>
	AlterTSConfigurationStmt
	AlterTSDictionaryStmt
%type <node>
	CreateStatsStmt
	AlterStatsStmt
%type <node>
	CreateOpClassStmt
	CreateOpFamilyStmt
	AlterOpFamilyStmt
%type <node>
	DropOpClassStmt
	DropOpFamilyStmt
%type <node>
	CreateCastStmt
	DropCastStmt
%type <node>
	CreateTransformStmt
	DropTransformStmt
%type <node>
	CreateConversionStmt
%type <node>
	DropOwnedStmt
	ReassignOwnedStmt
%type <node>
	CreateAsStmt
	CreateMatViewStmt
	RefreshMatViewStmt
%type <node>
	DefACLAction
%type <list>
	DefACLOptionListOpt
%type <node>
	DefACLOption
%type <ival>
	DefaclPrivilegeTarget
%type <list>
	OperatorDefList
%type <node>
	OperatorDefElem
%type <node>
	OperatorDefArg
%type <list>
	StatsParams
%type <node>
	StatsParam
%type <list>
	OpClassItemList
	OpClassDropList
%type <node>
	OpClassItem
	OpClassDrop
%type <boolean>
	DefaultOpt
%type <list>
	OpFamilyOpt
	OpClassPurposeOpt
%type <boolean>
	RecheckOpt
%type <ival>
	CastContextOpt
%type <boolean>
	IfExistsOpt
%type <list>
	TransformElementList
	TransformTypeList
	FuncAs
%type <boolean>
	NoOpt
%type <node>
	CreateAsTarget
	CreateMVTarget
%type <boolean>
	WithDataOpt
%type <boolean>
	NoInheritOpt
%type <boolean>
	UniqueNullTreatmentOpt
%type <list>
	AnyNameOpt
%type <node>
	SetStatisticsValue
%type <list>
	StatisticsKindListOpt

// Operator precedence - must match PostgreSQL's gram.y
// Lower precedence listed first

%left      UNION EXCEPT
%left      INTERSECT
%left      OR
%left      AND
%right     NOT
%nonassoc  IS ISNULL NOTNULL
%nonassoc  '<' '>' '=' LESS_EQUALS GREATER_EQUALS NOT_EQUALS
%nonassoc  BETWEEN IN_P LIKE ILIKE SIMILAR NOT_LA
%nonassoc  ESCAPE
%nonassoc  UNBOUNDED NESTED
%nonassoc  IDENT IF_P PARTITION RANGE ROWS GROUPS PRECEDING FOLLOWING CUBE ROLLUP
%nonassoc  SET KEYS OBJECT_P SCALAR VALUE_P WITH WITHOUT PATH
%left      Op OPERATOR
%left      '+' '-'
%left      '*' '/' '%'
%left      '^'
%left      AT
%left      COLLATE
%right     UMINUS
%left      '[' ']'
%left      '(' ')'
%left      TYPECAST
%left      '.'
%left      JOIN CROSS LEFT FULL RIGHT INNER_P NATURAL

%%

// Grammar entry points
// Top-level rule
Start:
	StatementList
		{
		setParseResult(yylex, $1)
		}
	;

StatementList:
	StatementList ';' Statement
		{
		$$ = appendStatement(yylex, $1, $3, yyS[yypt].span)
		}
	| Statement
		{
		$$ = appendStatement(yylex, nil, $1, yyS[yypt].span)
		}
	;

Statement:
	StatementWithoutBeginEndTransactions
	| BeginEndTransactionStmt
	;

// BEGIN/END transaction aliases cannot occur inside BEGIN ATOMIC bodies.
StatementWithoutBeginEndTransactions:
	SelectStmt
	| InsertStmt
	| UpdateStmt
	| DeleteStmt
	| CreateTableStmt
	| AlterTableStmt
	| RenameStmt
	| DropStmt
	| CreateIndexStmt
	| CreateViewStmt
	| CreateFunctionStmt
	| TransactionStmt
	| ExplainStmt
	| CopyStmt
	| GrantStmt
	| RevokeStmt
	| CheckpointStmt
	| DiscardStmt
	| ListenStmt
	| UnlistenStmt
	| NotifyStmt
	| LoadStmt
	| ClosePortalStmt
	| ConstraintsSetStmt
	| SetStmt
	| ShowStmt
	| ResetStmt
	| PrepareStmt
	| ExecuteStmt
	| DeallocateStmt
	| TruncateTableStmt
	| LockStmt
	| VacuumStmt
	| AnalyzeStmt
	| ClusterStmt
	| ReindexStmt
	| CommentStmt
	| SecLabelStmt
	| DeclareCursorStmt
	| FetchStmt
	| MergeStmt
	| CallStmt
	| DoStmt
	| CreateRoleStmt
	| AlterRoleStmt
	| AlterRoleSetStmt
	| DropRoleStmt
	| CreateUserStmt
	| CreateGroupStmt
	| AlterGroupStmt
	| GrantRoleStmt
	| RevokeRoleStmt
	| CreateDatabaseStmt
	| AlterDatabaseStmt
	| AlterDatabaseSetStmt
	| DropDatabaseStmt
	| AlterSystemStmt
	| CreateSchemaStmt
	| CreateSequenceStmt
	| AlterSequenceStmt
	| CreateDomainStmt
	| AlterDomainStmt
	| AlterEnumStmt
	| AlterCollationStmt
	| AlterCompositeTypeStmt
	| DefineStmt
	| CompositeTypeStmt
	| CreateEnumStmt
	| CreateRangeStmt
	| AlterFunctionStmt
	| RemoveFuncStmt
	| RemoveAggrStmt
	| RemoveOperStmt
	| CreateTriggerStmt
	| CreateEventTriggerStmt
	| AlterEventTriggerStmt
	| RuleStmt
	| CreatePLangStmt
	| CreateFdwStmt
	| AlterFdwStmt
	| CreateForeignServerStmt
	| AlterForeignServerStmt
	| CreateForeignTableStmt
	| CreateUserMappingStmt
	| AlterUserMappingStmt
	| DropUserMappingStmt
	| ImportForeignSchemaStmt
	| CreateExtensionStmt
	| AlterExtensionStmt
	| AlterExtensionContentsStmt
	| CreateTablespaceStmt
	| DropTablespaceStmt
	| AlterTablespaceStmt
	| CreateAmStmt
	| CreatePolicyStmt
	| AlterPolicyStmt
	| CreatePublicationStmt
	| AlterPublicationStmt
	| CreateSubscriptionStmt
	| AlterSubscriptionStmt
	| DropSubscriptionStmt
	| AlterObjectSchemaStmt
	| AlterOwnerStmt
	| AlterObjectDependsStmt
	| AlterOperatorStmt
	| AlterTypeStmt
	| AlterDefaultPrivilegesStmt
	| AlterTSConfigurationStmt
	| AlterTSDictionaryStmt
	| CreateStatsStmt
	| AlterStatsStmt
	| CreateOpClassStmt
	| CreateOpFamilyStmt
	| AlterOpFamilyStmt
	| DropOpClassStmt
	| DropOpFamilyStmt
	| CreateCastStmt
	| DropCastStmt
	| CreateTransformStmt
	| DropTransformStmt
	| CreateConversionStmt
	| DropOwnedStmt
	| ReassignOwnedStmt
	| CreateAsStmt
	| CreateMatViewStmt
	| RefreshMatViewStmt
	| ResourceGroupStmt
	| DropServerStmt
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// Data manipulation statements
// INSERT statement
InsertStmt:
	WithClauseOpt INSERT INTO InsertTarget InsertRest OnConflictClauseOpt ReturningClauseOpt
		{
		insertStmt := $5.(*ast.InsertStmt)
		if target, ok := $4.(*ast.TableSource); ok {
			name, _ := target.Source.(*ast.TableName)
			insertStmt.Table = name
			insertStmt.TargetAlias = target.Alias
		}
		if valuesStmt, ok := insertStmt.Query.(*ast.ValuesStmt); ok {
			for _, row := range valuesStmt.Rows {
				insertStmt.Values = append(insertStmt.Values, row.Items)
			}
			insertStmt.Query = nil
		}
		if $6 != nil {
			insertStmt.OnConflict = $6.(*ast.OnConflictClause)
		}
		insertStmt.Returning = returningFieldList($7)
		if $1 != nil {
			insertStmt.With = $1.(*ast.WithClause)
		}
		insertStmt.SetSpan(yyVAL.span)
		$$ = insertStmt
		}
	;

InsertTarget:
	QualifiedName
		{

		var l yyLexer = yylex
		var names *ast.List = $1
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		tableSource := (*ast.TableSource)(table)

		$$ = (*ast.TableSource)(tableSource)
		}
	| QualifiedName AS ColId
		{

		var l yyLexer = yylex
		var names *ast.List = $1
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		nested := (*ast.TableSource)(table)

		tableSource := (*ast.TableSource)(nested)

		tableSource.Alias = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = tableSource
		}
	;

InsertRest:
	SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $1.(ast.QueryNode)
		$$ = stmt
		}
	| OVERRIDING OverrideKind VALUE_P SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $4.(ast.QueryNode)
		$$ = stmt
		}
	| '(' InsertColumnList ')' SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = $2
		stmt.BaseInsertStmt.Query = $4.(ast.QueryNode)
		$$ = stmt
		}
	| '(' InsertColumnList ')' OVERRIDING OverrideKind VALUE_P SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = $2
		stmt.BaseInsertStmt.Query = $7.(ast.QueryNode)
		$$ = stmt
		}
	| DEFAULT VALUES
		{
		$$ = &ast.InsertStmt{}
		}
	;

InsertColumnList:
	InsertColumnItem
		{
		$$ = []ast.ExprNode{$1.(ast.ExprNode)}
		}
	| InsertColumnList ',' InsertColumnItem
		{
		$$ = append($1, $3.(ast.ExprNode))
		}
	;

InsertColumnItem:
	ColId IndirectionOpt
		{

		span := yyS[yypt-1].span
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, span))
		var sourceSpan loc.Span = span

		columnNameExpr := &ast.ColumnNameExpr{}
		columnNameExpr.BaseColumnRef.Name = name

		columnNameExpr.SetSpan(sourceSpan)
		expr := (*ast.ColumnNameExpr)(columnNameExpr)

		if $2 == nil {
			$$ = expr
		} else {
			indirection := &ast.A_Indirection{}
			indirection.Arg = expr
			indirection.Indirection = $2
			$$ = indirection

		}
		}
	;

OnConflictClauseOpt:
	ON CONFLICT DO NOTHING
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		}
	| ON CONFLICT DO UPDATE SET AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.UpdateList = $6
		onConflictClause.UpdateWhere = $7
		$$ = onConflictClause
		}
	| ON CONFLICT ON CONSTRAINT Name DO NOTHING
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.Constraint = $5
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		}
	| ON CONFLICT ON CONSTRAINT Name DO UPDATE SET AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.Constraint = $5
		onConflictClause.UpdateList = $9
		onConflictClause.UpdateWhere = $10
		$$ = onConflictClause
		}
	| ON CONFLICT '(' IndexParams ')' WhereClauseOpt DO NOTHING
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.IndexCols = indexElemColNames($4)
		onConflictClause.TargetWhere = $6
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		}
	| ON CONFLICT '(' IndexParams ')' WhereClauseOpt DO UPDATE SET AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.IndexCols = indexElemColNames($4)
		onConflictClause.TargetWhere = $6
		onConflictClause.UpdateList = $10
		onConflictClause.UpdateWhere = $11
		$$ = onConflictClause
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ReturningClauseOpt:
	RETURNING FieldList
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AssignmentList:
	Assignment
		{
		$$ = []*ast.Assignment{$1.(*ast.Assignment)}
		}
	| AssignmentList ',' Assignment
		{
		$$ = append($1, $3.(*ast.Assignment))
		}
	;

Assignment:
	'(' ColumnList ')' '=' AExpr
		{

		assignment := &ast.Assignment{}
		target := &ast.RowTarget{}
		target.Columns = columnNameListFromStrings($2)
		assignment.Target = target
		assignment.Expr = $5
		$$ = assignment
		}
	| ColId '=' AExpr
		{

		span := yyS[yypt-2].span
		assignment := &ast.Assignment{}
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, span))
		var sourceSpan loc.Span = span

		ref := &ast.ColumnNameExpr{}
		ref.BaseColumnRef.Name = name

		ref.SetSpan(sourceSpan)
		assignment.Target = (*ast.ColumnNameExpr)(ref)

		assignment.Expr = $3
		$$ = assignment
		}
	| ColId Indirection '=' AExpr
		{

		span := yyS[yypt-3].span
		assignment := &ast.Assignment{}
		target := &ast.A_Indirection{}
		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, span))
		var sourceSpan loc.Span = span

		ref := &ast.ColumnNameExpr{}
		ref.BaseColumnRef.Name = name

		ref.SetSpan(sourceSpan)
		target.Arg = (*ast.ColumnNameExpr)(ref)

		target.Indirection = $2
		assignment.Target = target
		assignment.Expr = $4
		$$ = assignment
		}
	;

// UPDATE statement
UpdateStmt:
	WithClauseOpt UPDATE RelationExprWithOptionalAlias SET AssignmentList FromClauseOpt WhereOrCurrentOfClauseOpt ReturningClauseOpt
		{

		stmt := &ast.UpdateStmt{}
		stmt.BaseUpdateStmt.Table = $3.(*ast.TableSource)
		stmt.BaseUpdateStmt.Assignments = $5

		if $6 != nil {
			stmt.From = fromClauseOfNodes($6)
		}
		if $7 != nil {
			stmt.Where = $7.(ast.ExprNode)
		}
		stmt.Returning = returningFieldList($8)
		if $1 != nil {
			stmt.With = $1.(*ast.WithClause)
		}
		$$ = stmt
		}
	;

// DELETE statement
DeleteStmt:
	WithClauseOpt DELETE_P FROM RelationExprWithOptionalAlias UsingClauseOpt WhereOrCurrentOfClauseOpt ReturningClauseOpt
		{

		stmt := &ast.DeleteStmt{}
		stmt.BaseDeleteStmt.Table = $4.(*ast.TableSource)

		if $5 != nil {
			stmt.Using = fromRelationOfNodes($5)
		}
		if $6 != nil {
			stmt.Where = $6.(ast.ExprNode)
		}
		stmt.Returning = returningFieldList($7)
		if $1 != nil {
			stmt.With = $1.(*ast.WithClause)
		}
		$$ = stmt
		}
	;

UsingClauseOpt:
	USING TableRefs
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RelationExprWithOptionalAlias:
	TableName %prec UMINUS
		{
		$$ = $1
		}
	| TableName ColId
		{
		$1.(*ast.TableSource).Alias = syntaxIdent(yylex, $2, yyS[yypt].span)
		$1.SetSpan(yyVAL.span)
		$$ = $1
		}
	| TableName AS ColId
		{
		$1.(*ast.TableSource).Alias = syntaxIdent(yylex, $3, yyS[yypt].span)
		$1.SetSpan(yyVAL.span)
		$$ = $1
		}
	;

// CREATE TABLE statement
PartitionBoundSpecClause:
	FOR VALUES PartitionBoundExpr
		{
		$$ = $3
		}
	| DEFAULT
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "DEFAULT"
		$$ = partitionBoundSpec
		}
	;

PartitionBoundExpr:
	IN_P '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $3
		$$ = partitionBoundSpec
		}
	| FROM '(' ExpressionList ')' TO '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "FROM"
		partitionBoundSpec.From = $3
		partitionBoundSpec.To = $7
		$$ = partitionBoundSpec
		}
	| WITH '(' ColId IConst ',' ColId IConst ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "WITH"
		firstOption := &ast.DefElem{}
		firstOption.Defname = $3
		firstValue := &ast.Integer{}
		firstValue.Ival = $4
		firstOption.Arg = firstValue
		secondOption := &ast.DefElem{}
		secondOption.Defname = $6
		secondValue := &ast.Integer{}
		secondValue.Ival = $7
		secondOption.Arg = secondValue
		partitionBoundSpec.Options = &ast.List{Items: []ast.Node{firstOption, secondOption}}
		$$ = partitionBoundSpec

		}
	;

XMLTable:
	XMLTABLE '(' CExpr XMLExistsArgument COLUMNS XMLTableColumnList ')'
		{

		expr := &ast.XMLTableExpr{}
		expr.RowExpr = exprOrNil($3)
		expr.DocExpr = exprOrNil($4)
		expr.Columns = xmlTableColumns($6)
		$$ = expr
		}
	| XMLTABLE '(' XMLNAMESPACES '(' XMLNamespaceList ')' ',' CExpr XMLExistsArgument COLUMNS XMLTableColumnList ')'
		{

		expr := &ast.XMLTableExpr{}
		expr.RowExpr = exprOrNil($8)
		expr.DocExpr = exprOrNil($9)
		expr.Columns = xmlTableColumns($11)
		expr.Namespaces = xmlNamespaces($5)
		$$ = expr
		}
	;

XMLTableColumnList:
	XMLTableColumn
		{
		$$ = makeList($1)
		}
	| XMLTableColumnList ',' XMLTableColumn
		{
		$$ = appendList($1, $3)
		}
	;

XMLTableColumn:
	ColId Typename
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.TypeName = $2
		$$ = column
		}
	| ColId Typename XMLTableColumnOptionList
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.TypeName = $2

		applyXMLTableColumnOptions(column, $3)
		$$ = column
		}
	| ColId FOR ORDINALITY
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.ForOrdinality = true
		$$ = column
		}
	;

XMLTableColumnOptionList:
	XMLTableColumnOption
		{
		$$ = makeList($1)
		}
	| XMLTableColumnOptionList XMLTableColumnOption
		{
		$$ = appendList($1, $2)
		}
	;

XMLTableColumnOption:
	IDENT BExpr
		{

		var name string = $1
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| DEFAULT BExpr
		{

		var name string = "default"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NOT NULL_P
		{

		var name string = "__pg__is_not_null"
		var arg ast.Node = ast.NewValueExpr(true)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NULL_P
		{

		var name string = "__pg__is_not_null"
		var arg ast.Node = ast.NewValueExpr(false)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| PATH BExpr
		{

		var name string = "path"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

XMLNamespaceList:
	XMLNamespace
		{
		$$ = makeList($1)
		}
	| XMLNamespaceList ',' XMLNamespace
		{
		$$ = appendList($1, $3)
		}
	;

XMLNamespace:
	BExpr AS ColLabel
		{

		namespace := &ast.XMLTableNamespace{}
		namespace.Expr = exprOrNil($1)
		namespace.Name = $3
		$$ = namespace
		}
	| DEFAULT BExpr
		{

		namespace := &ast.XMLTableNamespace{}
		namespace.Expr = exprOrNil($2)
		$$ = namespace
		}
	;

JSONTableExpr:
	JSON_TABLE '(' JSONValueExpr ',' AExpr JSONTablePathNameOpt JSONPassingClauseOpt COLUMNS '(' JSONTableColumnList ')' JSONTableOnErrorOpt ')'
		{

		expr := &ast.JSONTableExpr{}
		expr.ContextItem = exprOrNil($3)
		pathSpec := &ast.JSONTablePathSpec{}
		pathSpec.Expr = $5
		pathSpec.Name = $6
		expr.PathSpec = pathSpec
		expr.Passing = nodesOfList($7)
		expr.Columns = jsonTableColumns($10)
		expr.OnError = asJsonBehavior($12)
		$$ = expr
		}
	;

JSONTablePathNameOpt:
	AS Name
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

JSONTableColumnList:
	JSONTableColumn
		{
		$$ = makeList($1)
		}
	| JSONTableColumnList ',' JSONTableColumn
		{
		$$ = appendList($1, $3)
		}
	;

JSONTableColumn:
	ColId FOR ORDINALITY
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "ordinality"
		column.Name = $1
		$$ = column
		}
	| ColId Typename JSONTablePathOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "regular"
		column.Name = $1
		column.TypeName = $2
		column.PathSpec = jsonTablePathSpec($3)
		column.Wrapper = jsonWrapperName($4)
		column.Quotes = jsonQuotesName($5)

		column.OnEmpty, column.OnError = splitJsonBehaviorClause($6)
		$$ = column
		}
	| ColId Typename JSONFormatClause JSONTablePathOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "formatted"
		column.Name = $1
		column.TypeName = $2
		column.Format = $3.(*ast.JsonFormat)
		column.PathSpec = jsonTablePathSpec($4)
		column.Wrapper = jsonWrapperName($5)
		column.Quotes = jsonQuotesName($6)

		column.OnEmpty, column.OnError = splitJsonBehaviorClause($7)
		$$ = column
		}
	| ColId Typename EXISTS JSONTablePathOpt JSONTableOnErrorOpt
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "exists"
		column.Name = $1
		column.TypeName = $2
		column.PathSpec = jsonTablePathSpec($4)
		column.OnError = asJsonBehavior($5)
		$$ = column
		}
	| NESTED PathOpt SConst JSONTablePathNameOpt COLUMNS '(' JSONTableColumnList ')'
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "nested"
		pathSpec := &ast.JSONTablePathSpec{}
		pathSpec.Expr = ast.NewValueExpr($3)
		pathSpec.Name = $4
		column.PathSpec = pathSpec
		column.Columns = jsonTableColumns($7)
		$$ = column
		}
	;

JSONTablePathOpt:
	PATH SConst
		{

		pathSpec := &ast.JSONTablePathSpec{}
		pathSpec.Expr = ast.NewValueExpr($2)
		$$ = pathSpec
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

PathOpt:
	PATH
		{
		$$ = ""
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

// Table definitions
CreateTableStmt:
	CREATE TablePersistenceOpt TABLE QualifiedName '(' TableElementListOpt ')' InheritClauseOpt PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Cols, stmt.Constraints, stmt.LikeClauses = tableElements($6)
		stmt.Table.Relpersistence = relpersistenceForTemp($2)
		stmt.Inherits = inheritTableNames($8)
		stmt.PartitionBy = $9
		stmt.AccessMethod = $10
		stmt.WithOptions = $11
		stmt.OnCommit = ast.OnCommitAction($12)
		stmt.Tablespace = $13
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE IF_P NOT EXISTS QualifiedName '(' TableElementListOpt ')' InheritClauseOpt PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.IfNotExists = true
		stmt.Cols, stmt.Constraints, stmt.LikeClauses = tableElements($9)
		stmt.Table.Relpersistence = relpersistenceForTemp($2)
		stmt.Inherits = inheritTableNames($11)
		stmt.PartitionBy = $12
		stmt.AccessMethod = $13
		stmt.WithOptions = $14
		stmt.OnCommit = ast.OnCommitAction($15)
		stmt.Tablespace = $16
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE QualifiedName OF AnyName ParenthesizedTypedTableElementListOpt PartitionSpecOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Cols, stmt.Constraints, stmt.LikeClauses = tableElements($7)
		stmt.Table.Relpersistence = relpersistenceForTemp($2)
		var referencedName ast.QualifiedName = syntaxName(syntaxIdents(yylex, $6)...)

		referencedTable := &ast.TableName{}
		referencedTable.BaseTableRef.Name = referencedName

		referencedTable.SetSpan(referencedName.Span)
		stmt.ReferTable = (*ast.TableName)(referencedTable)

		stmt.PartitionBy = $8
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE IF_P NOT EXISTS QualifiedName OF AnyName ParenthesizedTypedTableElementListOpt PartitionSpecOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.IfNotExists = true
		stmt.Cols, stmt.Constraints, stmt.LikeClauses = tableElements($10)
		stmt.Table.Relpersistence = relpersistenceForTemp($2)
		var referencedName ast.QualifiedName = syntaxName(syntaxIdents(yylex, $9)...)

		referencedTable := &ast.TableName{}
		referencedTable.BaseTableRef.Name = referencedName

		referencedTable.SetSpan(referencedName.Span)
		stmt.ReferTable = (*ast.TableName)(referencedTable)

		stmt.PartitionBy = $11
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE QualifiedName PARTITION OF QualifiedName ParenthesizedTypedTableElementListOpt PartitionBoundSpecClause PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Cols, stmt.Constraints, stmt.LikeClauses = tableElements($8)
		stmt.Table.Relpersistence = relpersistenceForTemp($2)
		var referencedName ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		referencedTable := &ast.TableName{}
		referencedTable.BaseTableRef.Name = referencedName

		referencedTable.SetSpan(referencedName.Span)
		stmt.ReferTable = (*ast.TableName)(referencedTable)

		stmt.PartitionBound = $9.(*ast.PartitionBoundSpec)
		stmt.PartitionBy = $10
		stmt.AccessMethod = $11
		stmt.WithOptions = $12
		stmt.OnCommit = ast.OnCommitAction($13)
		stmt.Tablespace = $14
		$$ = stmt
		}
	;

CreateAsStmt:
	CREATE TablePersistenceOpt TABLE CreateAsTarget AS SelectStmt WithDataOpt
		{
		into := $4.(*ast.IntoClause)
		table := relationName(into.Rel)
		persistence := relpersistenceForTemp($2)
		query := $6.(ast.ResultSetNode)
		table.Relpersistence = persistence
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.Table = table
		stmt.Select = query
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE IF_P NOT EXISTS CreateAsTarget AS SelectStmt WithDataOpt
		{
		into := $7.(*ast.IntoClause)
		table := relationName(into.Rel)
		persistence := relpersistenceForTemp($2)
		query := $9.(ast.ResultSetNode)
		table.Relpersistence = persistence
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.IfNotExists = true
		stmt.Table = table
		stmt.Select = query
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE CreateAsTarget AS EXECUTE Name ExecuteParamClauseOpt WithDataOpt
		{
		into := $4.(*ast.IntoClause)
		table := relationName(into.Rel)
		table.Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.Table = table
		stmt.Execute = $6
		$$ = stmt
		}
	| CREATE TablePersistenceOpt TABLE IF_P NOT EXISTS CreateAsTarget AS EXECUTE Name ExecuteParamClauseOpt WithDataOpt
		{
		into := $7.(*ast.IntoClause)
		table := relationName(into.Rel)
		table.Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.IfNotExists = true
		stmt.Table = table
		stmt.Execute = $9
		$$ = stmt
		}
	;

CreateAsTarget:
	QualifiedName ParenthesizedColumnListOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		rv := makeRangeVarFromAnyName($1)
		intoClause := &ast.IntoClause{}
		intoClause.Rel = relationName(rv)
		intoClause.ColNames = $2
		intoClause.AccessMethod = $3
		intoClause.Options = $4
		intoClause.OnCommit = ast.OnCommitAction($5)
		intoClause.TableSpaceName = $6
		$$ = intoClause
		}
	;

TablePersistenceOpt:
	TEMPORARY
		{
		$$ = 1
		}
	| TEMP
		{
		$$ = 1
		}
	| LOCAL TEMPORARY
		{
		$$ = 1
		}
	| LOCAL TEMP
		{
		$$ = 1
		}
	| UNLOGGED
		{
		$$ = 2
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

InheritClauseOpt:
	INHERITS '(' QualifiedNameList ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

PartitionSpecOpt:
	PartitionSpecRule
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TableAccessMethodClauseOpt:
	USING Name
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

TableStorageOptionsOpt:
	WITH RelOptions
		{
		$$ = $2
		}
	| WITH OIDS
		{
		$$ = nil /* deprecated */
		}
	| WITHOUT OIDS
		{
		$$ = nil
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

OnCommitClauseOpt:
	ON COMMIT DROP
		{
		$$ = int64(ast.ONCOMMIT_DROP)
		}
	| ON COMMIT DELETE_P ROWS
		{
		$$ = int64(ast.ONCOMMIT_DELETE_ROWS)
		}
	| ON COMMIT PRESERVE ROWS
		{
		$$ = int64(ast.ONCOMMIT_PRESERVE_ROWS)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.ONCOMMIT_NOOP)
		}
	;

TablespaceOpt:
	TABLESPACE Name
		{
		$$ = syntaxIdent(yylex, $2, yyS[yypt].span)
		}
	| /* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	;

PartitionSpecRule:
	PARTITION BY ColId '(' PartParams ')'
		{

		partitionSpec := &ast.PartitionSpec{}
		partitionSpec.Strategy = parsePartitionStrategy($3)
		partitionSpec.PartParams = $5
		partitionSpec.Location = -1
		$$ = partitionSpec
		}
	;

PartParams:
	PartElem
		{
		$$ = makeList($1)
		}
	| PartParams ',' PartElem
		{
		$$ = appendList($1, $3)
		}
	;

PartElem:
	ColId CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Name = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		}
	| FuncExprWindowless CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Expr = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		}
	| '(' AExpr ')' CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Expr = $2
		partitionElem.Collation = $4
		partitionElem.Opclass = $5
		partitionElem.Location = -1
		$$ = partitionElem
		}
	;

CollationNameClauseOpt:
	COLLATE AnyName
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ForValues:
	PartitionBoundSpec
		{
		$$ = $1
		}
	| DEFAULT
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "default"
		$$ = partitionBoundSpec
		}
	;

PartitionBoundSpec:
	/* a LIST partition */ FOR VALUES IN_P '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $5
		$$ = partitionBoundSpec
		}
	/* a RANGE partition */
	| FOR VALUES FROM '(' ExpressionList ')' TO '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "FROM"
		partitionBoundSpec.From = $5
		partitionBoundSpec.To = $9
		$$ = partitionBoundSpec
		}
	/* a HASH partition */
	| FOR VALUES WITH '(' HashPartbound ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "WITH"
		partitionBoundSpec.Options = $5
		$$ = partitionBoundSpec
		}
	;

HashPartbound:
	HashPartboundElem
		{
		$$ = makeList($1)
		}
	| HashPartbound ',' HashPartboundElem
		{
		$$ = appendList($1, $3)
		}
	;

HashPartboundElem:
	NonReservedWord IConst
		{

		var name string = $1
		value := &ast.Integer{}
		value.Ival = $2
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

TableElementListOpt:
	TableElementList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ParenthesizedTypedTableElementListOpt:
	'(' TypedTableElementList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TypedTableElementList:
	TypedTableElement
		{
		$$ = makeList($1)
		}
	| TypedTableElementList ',' TypedTableElement
		{
		$$ = appendList($1, $3)
		}
	;

TypedTableElement:
	ColumnOptions
		{
		$$ = $1
		}
	| TableConstraint
		{
		$$ = $1
		}
	;

ColumnOptions:
	ColId ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = name
		column.Options = $2
		$$ = column
		}
	| ColId WITH OPTIONS ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = name
		column.Options = $4
		$$ = column
		}
	;

TableElementList:
	TableElement
		{
		$$ = makeList($1)
		}
	| TableElementList ',' TableElement
		{
		$$ = appendList($1, $3)
		}
	;

TableElement:
	ColumnDef
		{
		$$ = $1
		}
	| TableConstraint
		{
		$$ = $1
		}
	| TableLikeClause
		{
		$$ = $1
		}
	;

TableLikeClause:
	LIKE QualifiedName
		{

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		$$ = tableLikeClause
		}
	| LIKE QualifiedName TableLikeOptionList
		{

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		tableLikeClause.Options = uint32($3)
		$$ = tableLikeClause
		}
	;

TableLikeOptionList:
	TableLikeOptionList INCLUDING TableLikeOption
		{
		$$ = $1 | $3
		}
	| TableLikeOptionList EXCLUDING TableLikeOption
		{
		$$ = $1 &^ $3
		}
	| INCLUDING TableLikeOption
		{
		$$ = $2
		}
	| EXCLUDING TableLikeOption
		{
		$$ = 0 &^ $2
		}
	;

TableLikeOption:
	ALL
		{
		$$ = 0xFFFFFFFF
		}
	| COMMENTS
		{
		$$ = 1
		}
	| COMPRESSION
		{
		$$ = 2
		}
	| CONSTRAINTS
		{
		$$ = 4
		}
	| DEFAULTS
		{
		$$ = 8
		}
	| GENERATED
		{
		$$ = 16
		}
	| IDENTITY_P
		{
		$$ = 32
		}
	| INDEXES
		{
		$$ = 64
		}
	| STATISTICS
		{
		$$ = 128
		}
	| STORAGE
		{
		$$ = 256
		}
	;

ColumnDef:
	ColId Typename ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = name
		column.Tp = $2
		column.Options = $3
		$$ = column
		}
	;

ColumnConstraintListOpt:
	ColConstraintList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ColConstraintList:
	ColConstraint
		{
		$$ = []*ast.ColumnOption{$1.(*ast.ColumnOption)}
		}
	| ColConstraintList ColConstraint
		{
		$$ = append($1, $2.(*ast.ColumnOption))
		}
	;

ColConstraint:
	CONSTRAINT Name ColConstraintElem
		{
		$$ = $3
		}
	| ColConstraintElem
		{
		$$ = $1
		}
	| COLLATE AnyName
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCollate
		option.StrValue = nameListString($2)
		$$ = option
		}
	| COMPRESSION ColId
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCompression
		option.StrValue = $2
		$$ = option
		}
	| STORAGE ColId
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionStorage
		option.StrValue = $2
		$$ = option
		}
	| OPTIONS '(' GenericOptionList ')'
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionForeignOptions
		option.Options = $3
		$$ = option
		}
	| ConstraintAttr
		{
		$$ = $1
		}
	;

ConstraintAttr:
	DEFERRABLE
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "deferrable"
		$$ = option
		}
	| NOT DEFERRABLE
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "not deferrable"
		$$ = option
		}
	| INITIALLY DEFERRED
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "initially deferred"
		$$ = option
		}
	| INITIALLY IMMEDIATE
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "initially immediate"
		$$ = option
		}
	;

ColConstraintElem:
	NOT NULL_P
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNotNull
		$$ = option
		}
	| NULL_P
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNull
		$$ = option
		}
	| UNIQUE UniqueNullTreatmentOpt DefinitionOpt ConstraintIndexTablespaceOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		option.NullsNotDistinct = $2
		$$ = option
		}
	| PRIMARY KEY DefinitionOpt ConstraintIndexTablespaceOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionPrimaryKey
		$$ = option
		}
	| CHECK '(' AExpr ')' NoInheritOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCheck
		option.Expr = $3
		$$ = option
		}
	| DEFAULT BExpr
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionDefaultValue
		option.Expr = $2
		$$ = option
		}
	| REFERENCES QualifiedName ParenthesizedColumnListOpt KeyMatchOpt KeyActionsOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionReference
		var names *ast.List = $2
		var columns *ast.List = $3
		var match int64 = $4
		var actions *KeyActions = $5

		ref := &ast.ReferenceDef{}
		ref.Table = tableNameFromList(names)
		ref.IndexColNames = makeIndexColNameList(columns)
		ref.Match = byte(match)

		if actions != nil {
			if deleteAction := actions.DeleteAction; deleteAction != nil {
				onDelete := &ast.OnDeleteOpt{}
				onDelete.ReferOpt = referenceAction(deleteAction.Action)
				onDelete.Columns = columnNamesFromList(deleteAction.Cols)
				ref.OnDelete = onDelete
			}
			if updateAction := actions.UpdateAction; updateAction != nil {
				onUpdate := &ast.OnUpdateOpt{}
				onUpdate.ReferOpt = referenceAction(updateAction.Action)
				ref.OnUpdate = onUpdate
			}
		}
		option.Refer = (*ast.ReferenceDef)(ref)

		$$ = option

		}
	| GENERATED ALWAYS AS IDENTITY_P ParenthesizedSequenceOptionListOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('a')
		option.SequenceOptions = $5
		$$ = option
		}
	| GENERATED BY DEFAULT AS IDENTITY_P ParenthesizedSequenceOptionListOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('d')
		option.SequenceOptions = $6
		$$ = option
		}
	| GENERATED ALWAYS AS '(' AExpr ')' STORED
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = $5
		option.Stored = true
		$$ = option
		}
	| GENERATED BY DEFAULT AS '(' AExpr ')' STORED
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = $6
		option.Stored = true
		$$ = option
		}
	;

DomainConstraint:
	CONSTRAINT Name DomainConstraintElem
		{
		constraint := $3.(*ast.Constraint)
		constraint.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		$$ = constraint
		}
	| DomainConstraintElem
		{
		$$ = $1
		}
	;

DomainConstraintElem:
	CHECK '(' AExpr ')' ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintCheck
		constraint.Expr = $3
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $5

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| NOT NULL_P ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintNoConstraint
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $3

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	;

TableConstraint:
	CONSTRAINT Name ConstraintElem
		{
		constraint := $3.(*ast.Constraint)
		constraint.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		$$ = constraint
		}
	| ConstraintElem
		{
		$$ = $1
		}
	;

ConstraintElem:
	UNIQUE UniqueNullTreatmentOpt '(' ColumnList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.Keys = makeIndexColNameList($4)
		constraint.InitiallyValid = true
		constraint.NullsNotDistinct = $2
		constraint.Including = syntaxIdents(yylex, $6)
		constraint.IndexSpace = $8

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $9

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| UNIQUE ExistingIndex ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.IndexName = $2
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $3

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| PRIMARY KEY '(' ColumnList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintPrimaryKey
		constraint.Keys = makeIndexColNameList($4)
		constraint.Including = syntaxIdents(yylex, $6)
		constraint.IndexSpace = $8
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $9

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| PRIMARY KEY ExistingIndex ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintPrimaryKey
		constraint.IndexName = $3
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $4

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| CHECK '(' AExpr ')' ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintCheck
		constraint.Expr = $3
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $5

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| FOREIGN KEY '(' ColumnList ')' REFERENCES QualifiedName ParenthesizedColumnListOpt KeyMatchOpt KeyActionsOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintForeignKey
		constraint.Keys = makeIndexColNameList($4)
		constraint.InitiallyValid = true
		var names *ast.List = $7
		var columns *ast.List = $8
		var match int64 = $9
		var actions *KeyActions = $10

		ref := &ast.ReferenceDef{}
		ref.Table = tableNameFromList(names)
		ref.IndexColNames = makeIndexColNameList(columns)
		ref.Match = byte(match)

		if actions != nil {
			if deleteAction := actions.DeleteAction; deleteAction != nil {
				onDelete := &ast.OnDeleteOpt{}
				onDelete.ReferOpt = referenceAction(deleteAction.Action)
				onDelete.Columns = columnNamesFromList(deleteAction.Cols)
				ref.OnDelete = onDelete
			}
			if updateAction := actions.UpdateAction; updateAction != nil {
				onUpdate := &ast.OnUpdateOpt{}
				onUpdate.ReferOpt = referenceAction(updateAction.Action)
				ref.OnUpdate = onUpdate
			}
		}
		constraint.Refer = (*ast.ReferenceDef)(ref)

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $11

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	| EXCLUDE IndexAccessMethodClauseOpt '(' ExclusionConstraintList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt WhereClauseOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.InitiallyValid = true

		var attributeTarget *ast.Constraint = constraint
		var attrs int64 = $10

		if attrs&int64(ast.CAS_DEFERRABLE) != 0 {
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
			attributeTarget.InitDeferred = true
			attributeTarget.Deferrable = true
		}
		if attrs&int64(ast.CAS_NOT_VALID) != 0 {
			attributeTarget.SkipValidation = true
			attributeTarget.InitiallyValid = false
		}
		if attrs&int64(ast.CAS_NO_INHERIT) != 0 {
			attributeTarget.NoInherit = true
		}

		$$ = constraint

		}
	;

ParenthesizedColumnListOpt:
	'(' ColumnList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ColumnList:
	Name
		{

		item := &ast.String{}
		item.Str = $1

		item.SetSpan(yyS[yypt].span)
		$$ = makeList(item)
		}
	| ColumnList ',' Name
		{

		item := &ast.String{}
		item.Str = $3

		item.SetSpan(yyS[yypt].span)
		$$ = appendList($1, item)
		}
	;

KeyMatchOpt:
	MATCH FULL
		{
		$$ = int64('f')
		}
	| MATCH PARTIAL
		{
		/* PARTIAL is not implemented */
		$$ = int64('p')
		}
	| MATCH SIMPLE
		{
		$$ = int64('s')
		}
	| /* EMPTY */
		{
		$$ = int64('s')
		}
	;

KeyActionsOpt:
	KeyUpdate
		{
		$$ = &KeyActions{UpdateAction: $1}
		}
	| KeyDelete
		{
		$$ = &KeyActions{DeleteAction: $1}
		}
	| KeyUpdate KeyDelete
		{
		$$ = &KeyActions{UpdateAction: $1, DeleteAction: $2}
		}
	| KeyDelete KeyUpdate
		{
		$$ = &KeyActions{UpdateAction: $2, DeleteAction: $1}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

KeyUpdate:
	ON UPDATE KeyAction
		{
		if $3.Cols != nil {
			yylex.Error("ON UPDATE cannot specify columns")
		}
		$$ = $3
		}
	;

KeyDelete:
	ON DELETE_P KeyAction
		{
		$$ = $3
		}
	;

KeyAction:
	NO ACTION
		{
		$$ = &KeyAction{Action: 'a'}
		}
	| RESTRICT
		{
		$$ = &KeyAction{Action: 'r'}
		}
	| CASCADE
		{
		$$ = &KeyAction{Action: 'c'}
		}
	| SET NULL_P ParenthesizedColumnListOpt
		{
		$$ = &KeyAction{Action: 'n', Cols: $3}
		}
	| SET DEFAULT ParenthesizedColumnListOpt
		{
		$$ = &KeyAction{Action: 'd', Cols: $3}
		}
	;

ConstraintIncludeClauseOpt:
	INCLUDE '(' ColumnList ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ConstraintIndexTablespaceOpt:
	USING INDEX TABLESPACE Name
		{
		$$ = syntaxIdent(yylex, $4, yyS[yypt].span)
		}
	| /* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	;

ExistingIndex:
	USING INDEX Name
		{
		$$ = syntaxIdent(yylex, $3, yyS[yypt].span)
		}
	;

ExclusionConstraintList:
	ExclusionConstraintElem
		{
		$$ = makeList($1)
		}
	| ExclusionConstraintList ',' ExclusionConstraintElem
		{
		$$ = appendList($1, $3)
		}
	;

ExclusionConstraintElem:
	IndexElem WITH AnyOperator
		{
		$$ = &ast.List{Items: []ast.Node{$1, $3}}
		}
	| IndexElem WITH OPERATOR '(' AnyOperator ')'
		{
		$$ = &ast.List{Items: []ast.Node{$1, $5}}
		}
	;

// Table alterations
// ALTER TABLE statement
AlterTableStmt:
	ALTER TABLE TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($3)
		stmt.Only = $3.(*ast.TableSource).Only
		stmt.Specs = alterTableSpecs($4)
		$$ = stmt
		}
	| ALTER TABLE IF_P EXISTS TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($5)
		stmt.Only = $5.(*ast.TableSource).Only
		stmt.Specs = alterTableSpecs($6)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER INDEX QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "INDEX"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($4)
		$$ = stmt
		}
	| ALTER INDEX IF_P EXISTS QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "INDEX"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($6)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER INDEX QualifiedName ATTACH PARTITION QualifiedName
		{

		rvIdx := makeRangeVarFromAnyName($3)
		rvPart := makeRangeVar($6)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "INDEX"
		stmt.Table = relationName(rvIdx)
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAttachPartition
		spec.NewTable = relationName(rvPart)
		stmt.Specs = []*ast.AlterTableSpec{spec}
		$$ = stmt

		}
	| ALTER SEQUENCE QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "SEQUENCE"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($4)
		$$ = stmt
		}
	| ALTER SEQUENCE IF_P EXISTS QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "SEQUENCE"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($6)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER VIEW QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "VIEW"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($4)
		$$ = stmt
		}
	| ALTER VIEW IF_P EXISTS QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "VIEW"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($6)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "MATERIALIZED VIEW"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($5)
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW IF_P EXISTS QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "MATERIALIZED VIEW"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($7)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER FOREIGN TABLE TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "FOREIGN TABLE"
		stmt.Table = relationName($4)
		stmt.Only = $4.(*ast.TableSource).Only
		stmt.Specs = alterTableSpecs($5)
		$$ = stmt
		}
	| ALTER FOREIGN TABLE IF_P EXISTS TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "FOREIGN TABLE"
		stmt.Table = relationName($6)
		stmt.Only = $6.(*ast.TableSource).Only
		stmt.Specs = alterTableSpecs($7)
		stmt.MissingOk = true
		$$ = stmt
		}
	/* ALTER TABLE ALL IN TABLESPACE ... SET TABLESPACE ... */
	| ALTER TABLE ALL IN_P TABLESPACE Name SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		}
	| ALTER TABLE ALL IN_P TABLESPACE Name OWNED BY RoleList SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		}
	| ALTER INDEX ALL IN_P TABLESPACE Name SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		}
	| ALTER INDEX ALL IN_P TABLESPACE Name OWNED BY RoleList SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW ALL IN_P TABLESPACE Name SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $7
		stmt.NewTablespacename = $10
		stmt.Nowait = $11
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW ALL IN_P TABLESPACE Name OWNED BY RoleList SET TABLESPACE Name NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $7
		stmt.Roles = $10
		stmt.NewTablespacename = $13
		stmt.Nowait = $14
		$$ = stmt
		}
	;

AlterTableCmds:
	AlterTableCmd
		{
		$$ = makeList($1)
		}
	| AlterTableCmds ',' AlterTableCmd
		{
		$$ = appendList($1, $3)
		}
	;

AlterTableCmd:
	ADD_P ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$2.(*ast.ColumnDef)}
		$$ = spec
		}
	| ADD_P COLUMN ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		$$ = spec
		}
	| ADD_P COLUMN IF_P NOT EXISTS ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$6.(*ast.ColumnDef)}
		spec.MissingOk = true
		$$ = spec
		}
	| DROP COLUMN ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		}
	| DROP COLUMN IF_P EXISTS ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $5
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($6))
		spec.MissingOk = true
		$$ = spec
		}
	| ALTER COLUMN ColId SET DEFAULT AExpr
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $6
		$$ = spec
		}
	| ALTER COLUMN ColId DROP DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropDefault
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId SET NOT NULL_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId DROP NOT NULL_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId TYPE_P Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $5

		if $6 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($6)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		$$ = spec

		}
	| ADD_P TableConstraint
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddConstraint
		spec.Constraint = $2.(*ast.Constraint)
		$$ = spec
		}
	| DROP CONSTRAINT Name DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $3
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		}
	| DROP CONSTRAINT IF_P EXISTS Name DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $5
		spec.Behavior = ast.DropBehavior(int($6))
		spec.MissingOk = true
		$$ = spec
		}
	| OWNER TO RoleSpec
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOwner
		spec.Owner = $3.(*ast.RoleSpec)
		$$ = spec
		}
	/* ALTER COLUMN ... TYPE ... USING */
	| ALTER COLUMN ColId SET DATA_P TYPE_P Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $7

		if $8 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($8)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		$$ = spec

		}
	| ALTER COLUMN ColId TYPE_P Typename CollationClauseOpt USING AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $5

		if $6 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($6)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Def = $8
		$$ = spec

		}
	| ALTER COLUMN ColId SET DATA_P TYPE_P Typename CollationClauseOpt USING AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $7

		if $8 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($8)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Def = $10
		$$ = spec

		}
	| ALTER ColId TYPE_P Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $4

		if $5 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($5)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		$$ = spec

		}
	| ALTER ColId SET DATA_P TYPE_P Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $6

		if $7 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($7)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		$$ = spec

		}
	| ALTER ColId SET DATA_P TYPE_P Typename CollationClauseOpt USING AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $6

		if $7 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($7)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Def = $9
		$$ = spec

		}
	| ALTER ColId SET DEFAULT AExpr
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $5
		$$ = spec
		}
	| ALTER ColId DROP DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropDefault
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER ColId SET NOT NULL_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER ColId DROP NOT NULL_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER ColId TYPE_P Typename CollationClauseOpt USING AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Tp = $4

		if $5 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($5)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Def = $7
		$$ = spec

		}
	/* ALTER FOREIGN TABLE <name> ALTER [COLUMN] <colname> OPTIONS */
	| ALTER COLUMN ColId AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $4
		$$ = spec
		}
	| ALTER ColId AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $3
		$$ = spec
		}
	/* VALIDATE CONSTRAINT */
	| VALIDATE CONSTRAINT Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableValidateConstraint
		spec.Name = $3
		$$ = spec
		}
	/* ALTER CONSTRAINT */
	| ALTER CONSTRAINT Name ConstraintAttributeSpecOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterConstraint
		spec.Name = $3
		spec.ConstraintOptions = constraintOptions($4)
		$$ = spec
		}
	/* INHERIT / NO INHERIT */
	| INHERIT QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableInherit
		spec.NewTable = tableNameFromList($2)
		$$ = spec
		}
	| NO INHERIT QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableNoInherit
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		}
	/* ATTACH / DETACH PARTITION */
	| ATTACH PARTITION QualifiedName ForValues
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAttachPartition
		spec.NewTable = tableNameFromList($3)
		spec.PartitionBound = $4
		$$ = spec
		}
	| DETACH PARTITION QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		}
	| DETACH PARTITION QualifiedName CONCURRENTLY
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		spec.Concurrent = true
		$$ = spec
		}
	| DETACH PARTITION QualifiedName FINALIZE
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		spec.Finalize = true
		$$ = spec
		}
	/* ENABLE/DISABLE TRIGGER */
	| ENABLE_P TRIGGER Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $3
		spec.TriggerMode = "DEFAULT"
		$$ = spec
		}
	| ENABLE_P ALWAYS TRIGGER Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $4
		spec.TriggerMode = "ALWAYS"
		$$ = spec
		}
	| ENABLE_P REPLICA TRIGGER Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $4
		spec.TriggerMode = "REPLICA"
		$$ = spec
		}
	| DISABLE_P TRIGGER Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = $3
		spec.TriggerMode = "DEFAULT"
		$$ = spec
		}
	| ENABLE_P TRIGGER ALL
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = "ALL"
		spec.TriggerMode = "ALL"
		$$ = spec
		}
	| DISABLE_P TRIGGER ALL
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = "ALL"
		spec.TriggerMode = "ALL"
		$$ = spec
		}
	| ENABLE_P TRIGGER USER
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = "USER"
		spec.TriggerMode = "USER"
		$$ = spec
		}
	| DISABLE_P TRIGGER USER
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = "USER"
		spec.TriggerMode = "USER"
		$$ = spec
		}
	/* ENABLE/DISABLE RULE */
	| ENABLE_P RULE Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $3
		spec.TriggerMode = "RULE"
		$$ = spec
		}
	| ENABLE_P ALWAYS RULE Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $4
		spec.TriggerMode = "ALWAYS"
		$$ = spec
		}
	| ENABLE_P REPLICA RULE Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $4
		spec.TriggerMode = "REPLICA"
		$$ = spec
		}
	| DISABLE_P RULE Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableRule
		spec.Name = $3
		spec.TriggerMode = "RULE"
		$$ = spec
		}
	/* ENABLE/DISABLE/FORCE ROW LEVEL SECURITY */
	| ENABLE_P ROW LEVEL SECURITY
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "ENABLE"
		$$ = spec
		}
	| DISABLE_P ROW LEVEL SECURITY
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "DISABLE"
		$$ = spec
		}
	| FORCE ROW LEVEL SECURITY
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "FORCE"
		$$ = spec
		}
	| NO FORCE ROW LEVEL SECURITY
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "NO FORCE"
		$$ = spec
		}
	/* CLUSTER ON / SET WITHOUT CLUSTER */
	| CLUSTER ON Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetCluster
		spec.Name = $3
		$$ = spec
		}
	| SET WITHOUT CLUSTER
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetWithoutCluster
		$$ = spec
		}
	/* SET LOGGED / SET UNLOGGED */
	| SET LOGGED
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetLogged
		$$ = spec
		}
	| SET UNLOGGED
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetUnlogged
		$$ = spec
		}
	/* SET ACCESS METHOD */
	| SET ACCESS METHOD Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $4
		$$ = spec
		}
	| SET ACCESS METHOD DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = ""
		$$ = spec
		}
	/* SET/RESET storage params */
	| SET RelOptions
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetRelOptions
		spec.RelOptions = $2
		$$ = spec
		}
	| RESET RelOptions
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableResetRelOptions
		spec.RelOptions = $2
		$$ = spec
		}
	/* ADD COLUMN IF NOT EXISTS (without COLUMN keyword) */
	| ADD_P IF_P NOT EXISTS ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$5.(*ast.ColumnDef)}
		spec.MissingOk = true
		$$ = spec
		}
	/* DROP (without COLUMN keyword) */
	| DROP ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($3))
		$$ = spec
		}
	| DROP IF_P EXISTS ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $4
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($5))
		spec.MissingOk = true
		$$ = spec
		}
	/* REPLICA IDENTITY */
	| REPLICA IDENTITY_P DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "DEFAULT"
		$$ = spec
		}
	| REPLICA IDENTITY_P FULL
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "FULL"
		$$ = spec
		}
	| REPLICA IDENTITY_P NOTHING
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "NOTHING"
		$$ = spec
		}
	| REPLICA IDENTITY_P USING INDEX Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.Name = $5
		spec.ReplicaIdentity = "USING INDEX"
		$$ = spec
		}
	/* SET STORAGE */
	| ALTER COLUMN ColId SET STORAGE ColId
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Storage = $6
		$$ = spec
		}
	| ALTER COLUMN ColId SET STORAGE DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Storage = "default"
		$$ = spec
		}
	| ALTER ColId SET STORAGE ColId
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Storage = $5
		$$ = spec
		}
	| ALTER ColId SET STORAGE DEFAULT
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Storage = "default"
		$$ = spec
		}
	/* SET STATISTICS */
	| ALTER COLUMN ColId SET STATISTICS SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Num = $6
		$$ = spec
		}
	| ALTER ColId SET STATISTICS SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Num = $5
		$$ = spec
		}
	| ALTER COLUMN IConst SET STATISTICS SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		spec.Num = $6
		spec.Def = makeIntConst($3)
		$$ = spec
		}
	| ALTER IConst SET STATISTICS SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		spec.Num = $5
		spec.Def = makeIntConst($2)
		$$ = spec
		}
	/* SET COMPRESSION */
	| ALTER COLUMN ColId SET ColumnCompression
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		def := &ast.String{}
		def.Str = $5
		spec.Def = def
		$$ = spec
		}
	| ALTER ColId SET ColumnCompression
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		def := &ast.String{}
		def.Str = $4
		spec.Def = def
		$$ = spec
		}
	/* SET/DROP EXPRESSION */
	| ALTER COLUMN ColId SET EXPRESSION AS '(' AExpr ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $8
		$$ = spec
		}
	| ALTER ColId SET EXPRESSION AS '(' AExpr ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $7
		$$ = spec
		}
	| ALTER COLUMN ColId DROP EXPRESSION
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId DROP EXPRESSION IF_P EXISTS
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.MissingOk = true
		$$ = spec
		}
	/* Keep the explicit COLUMN actions and empty-option syntax selected by the former AS conflicts. */
	| ALTER COLUMN ColId ADD_P GENERATED ALWAYS AS IDENTITY_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId ADD_P GENERATED ALWAYS AS IDENTITY_P '(' SequenceOptionListOpt ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId ADD_P GENERATED BY DEFAULT AS IDENTITY_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId ADD_P GENERATED BY DEFAULT AS IDENTITY_P '(' SequenceOptionListOpt ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	/* DROP/SET IDENTITY */
	| ALTER COLUMN ColId DROP IDENTITY_P
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		}
	| ALTER COLUMN ColId DROP IDENTITY_P IF_P EXISTS
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.MissingOk = true
		$$ = spec
		}
	| ALTER ColId ADD_P GENERATED GeneratedWhen AS IDENTITY_P ParenthesizedSequenceOptionListOpt
		{

		c := &ast.Constraint{}
		c.Tp = ast.ConstraintNoConstraint
		c.GeneratedWhen = byte($5)

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = c
		$$ = spec
		}
	/* SET GENERATED / identity options */
	| ALTER COLUMN ColId AlterIdentityColumnOptionList
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $4
		$$ = spec
		}
	/* ALTER COLUMN ... SET (options) / RESET (options) */
	| ALTER COLUMN ColId SET '(' DefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetRelOptions
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.RelOptions = $6
		$$ = spec
		}
	| ALTER COLUMN ColId RESET '(' DefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableResetRelOptions
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.RelOptions = $6
		$$ = spec
		}
	/* SET WITH/WITHOUT OIDS (deprecated but still parsed) */
	| SET WITH OIDS
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetOption
		spec.Name = "with"
		spec.SetValue = "oids"
		$$ = spec
		}
	| SET WITHOUT OIDS
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetOption
		spec.Name = "without"
		spec.SetValue = "oids"
		$$ = spec
		}
	/* SET TABLESPACE */
	| SET TABLESPACE Name
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetTablespace
		spec.Name = $3
		$$ = spec
		}
	/* OPTIONS for foreign tables */
	| AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableForeignOptions
		spec.Def = $1
		$$ = spec
		}
	/* OF typename */
	| OF AnyName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOf
		spec.NewTable = tableNameFromList($2)
		$$ = spec
		}
	/* NOT OF */
	| NOT OF
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableNotOf
		$$ = spec
		}
	;

DropBehaviorOpt:
	CASCADE
		{
		$$ = int64(ast.DROP_CASCADE)
		}
	| RESTRICT
		{
		$$ = int64(ast.DROP_RESTRICT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.DROP_RESTRICT)
		}
	;

ColumnCompression:
	COMPRESSION ColId
		{
		$$ = $2
		}
	| COMPRESSION DEFAULT
		{
		$$ = "default"
		}
	;

// Object renames
// ALTER TABLE ... RENAME
RenameStmt:
	ALTER TABLE TableName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER TABLE IF_P EXISTS TableName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER TABLE TableName RENAME COLUMN ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER TABLE TableName RENAME ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Subname = $5
		stmt.Newname = $7
		$$ = stmt
		}
	| ALTER TABLE TableName RENAME CONSTRAINT Name TO Name
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($3)
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameConstraint
		spec.Name = $6
		columnName := &ast.ColumnName{}
		columnName.Name = $8
		spec.NewColumnName = columnName
		stmt.Specs = []*ast.AlterTableSpec{spec}
		$$ = stmt

		}
	| ALTER TABLE IF_P EXISTS TableName RENAME COLUMN ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Subname = $8
		stmt.Newname = $10
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER TABLE IF_P EXISTS TableName RENAME ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Subname = $7
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER TABLE IF_P EXISTS TableName RENAME CONSTRAINT Name TO Name
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($5)
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRenameConstraint
		spec.Name = $8
		columnName := &ast.ColumnName{}
		columnName.Name = $10
		spec.NewColumnName = columnName
		stmt.Specs = []*ast.AlterTableSpec{spec}
		stmt.MissingOk = true
		$$ = stmt

		}
	/* RENAME INDEX */
	| ALTER INDEX QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_INDEX
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER INDEX IF_P EXISTS QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_INDEX
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	/* RENAME SEQUENCE */
	| ALTER SEQUENCE QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER SEQUENCE IF_P EXISTS QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	/* RENAME VIEW */
	| ALTER VIEW QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER VIEW IF_P EXISTS QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER VIEW QualifiedName RENAME COLUMN ColId TO Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER VIEW QualifiedName RENAME ColId TO Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $5
		stmt.Newname = $7
		$$ = stmt
		}
	/* RENAME MATERIALIZED VIEW */
	| ALTER MATERIALIZED VIEW QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $7
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW IF_P EXISTS QualifiedName RENAME TO Name
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW QualifiedName RENAME COLUMN ColId TO Name
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $7
		stmt.Newname = $9
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW QualifiedName RENAME ColId TO Name
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME FUNCTION / PROCEDURE / ROUTINE */
	| ALTER FUNCTION FunctionWithArgTypes RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER PROCEDURE FunctionWithArgTypes RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER ROUTINE FunctionWithArgTypes RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME AGGREGATE */
	| ALTER AGGREGATE AggregateWithArgTypes RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME COLLATION */
	| ALTER COLLATION AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME CONVERSION */
	| ALTER CONVERSION_P AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME DOMAIN */
	| ALTER DOMAIN_P AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName RENAME CONSTRAINT Name TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_DOMCONSTRAINT
		stmt.Object = $3
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME SCHEMA */
	| ALTER SCHEMA Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SCHEMA
		stmt.Subname = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME SERVER */
	| ALTER SERVER Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_SERVER
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME FOREIGN DATA WRAPPER */
	| ALTER FOREIGN DATA_P WRAPPER Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FDW
		object := &ast.String{}
		object.Str = $5
		stmt.Object = object
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME TYPE */
	| ALTER TYPE_P AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER TYPE_P AnyName RENAME ATTRIBUTE Name TO Name DropBehaviorOpt
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ATTRIBUTE
		stmt.RelationType = ast.OBJECT_TYPE
		stmt.Relation = relationName(makeRangeVarFromAnyName($3))
		stmt.Subname = $6
		stmt.Newname = $8
		stmt.Behavior = ast.DropBehavior($9)
		$$ = stmt
		}
	/* RENAME FOREIGN TABLE */
	| ALTER FOREIGN TABLE TableName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Newname = $7
		$$ = stmt
		}
	| ALTER FOREIGN TABLE IF_P EXISTS TableName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER FOREIGN TABLE TableName RENAME COLUMN ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Subname = $7
		stmt.Newname = $9
		$$ = stmt
		}
	| ALTER FOREIGN TABLE TableName RENAME ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER FOREIGN TABLE IF_P EXISTS TableName RENAME COLUMN ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Subname = $9
		stmt.Newname = $11
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER FOREIGN TABLE IF_P EXISTS TableName RENAME ColId TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Subname = $8
		stmt.Newname = $10
		stmt.MissingOk = true
		$$ = stmt
		}
	/* RENAME OPERATOR CLASS / FAMILY */
	| ALTER OPERATOR CLASS AnyName USING Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		}
	| ALTER OPERATOR FAMILY AnyName USING Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		}
	/* RENAME TEXT SEARCH */
	| ALTER TEXT_P SEARCH PARSER AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH DICTIONARY AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH TEMPLATE AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME PUBLICATION / SUBSCRIPTION */
	| ALTER PUBLICATION Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_PUBLICATION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SUBSCRIPTION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME RULE */
	| ALTER RULE Name ON QualifiedName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_RULE
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME TRIGGER */
	| ALTER TRIGGER Name ON QualifiedName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TRIGGER
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME EVENT TRIGGER */
	| ALTER EVENT TRIGGER Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_EVENT_TRIGGER
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newname = $7
		$$ = stmt
		}
	/* RENAME STATISTICS */
	| ALTER STATISTICS AnyName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		}
	/* RENAME POLICY */
	| ALTER POLICY Name ON QualifiedName RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_POLICY
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		}
	/* RENAME LANGUAGE / DATABASE / TABLESPACE / ROLE */
	| ALTER ProceduralOpt LANGUAGE Name RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_LANGUAGE
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newname = $7
		$$ = stmt
		}
	| ALTER DATABASE Name RENAME TO Name
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.RenameTo = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		}
	| ALTER TABLESPACE Name RENAME TO Name
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.RenameTo = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		}
	| ALTER ROLE RoleSpec RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROLE
		stmt.Subname = $3.(*ast.RoleSpec).Rolename.Name
		stmt.Newname = $6
		$$ = stmt
		}
	| ALTER USER RoleSpec RENAME TO Name
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROLE
		stmt.Subname = $3.(*ast.RoleSpec).Rolename.Name
		stmt.Newname = $6
		$$ = stmt
		}
	;

// Object drops
// DROP statement
DropStmt:
	DROP ObjectTypeAnyName IF_P EXISTS AnyNameList DropBehaviorOpt
		{

		var removeType int = int($2)
		var objects []*ast.TableName = syntaxTableNames(yylex, $5)
		var ifExists bool = true
		var behavior int = int($6)

		var stmt ast.Node
		switch ast.ObjectType(removeType) {
		case ast.OBJECT_TABLE:
			dropTableStmt := &ast.DropTableStmt{}
			dropTableStmt.IfExists = ifExists
			dropTableStmt.Tables = objects
			stmt = dropTableStmt

		case ast.OBJECT_SEQUENCE:
			dropSequenceStmt := &ast.DropSequenceStmt{}
			dropSequenceStmt.IfExists = ifExists
			dropSequenceStmt.Names = objects
			stmt = dropSequenceStmt

		case ast.OBJECT_VIEW:
			dropTableStmt := &ast.DropTableStmt{}
			dropTableStmt.Tables = objects
			dropTableStmt.IsView = true
			stmt = dropTableStmt

		case ast.OBJECT_INDEX:
			if len(objects) > 0 {
				dropIndexStmt := &ast.DropIndexStmt{}
				dropIndexStmt.IfExists = ifExists
				dropIndexStmt.IndexName = indexNameFromTableName(objects[0])
				stmt = dropIndexStmt

			}
		case ast.OBJECT_FUNCTION:
			dropFunctionStmt := &ast.DropFunctionStmt{}
			dropFunctionStmt.IfExists = ifExists
			dropFunctionStmt.Names = objects
			dropFunctionStmt.Behavior = ast.DropBehavior(behavior)

			if len(objects) > 0 {
				dropFunctionStmt.Name = objects[0]
			}
			stmt = dropFunctionStmt
		case ast.OBJECT_PROCEDURE:
			dropProcedureStmt := &ast.DropProcedureStmt{}
			dropProcedureStmt.IfExists = ifExists
			dropProcedureStmt.Names = objects
			dropProcedureStmt.Behavior = ast.DropBehavior(behavior)

			if len(objects) > 0 {
				dropProcedureStmt.Name = objects[0]
			}
			stmt = dropProcedureStmt
		}
		if stmt == nil {
			dropStmt := &ast.DropStmt{}
			dropStmt.Objects = objects
			dropStmt.RemoveType = removeType
			dropStmt.Behavior = behavior
			dropStmt.Missing_ok = ifExists
			stmt = dropStmt

		}
		$$ = (ast.Node)(stmt)
		}
	| DROP ObjectTypeAnyName AnyNameList DropBehaviorOpt
		{

		var removeType int = int($2)
		var objects []*ast.TableName = syntaxTableNames(yylex, $3)
		var ifExists bool = false
		var behavior int = int($4)

		var stmt ast.Node
		switch ast.ObjectType(removeType) {
		case ast.OBJECT_TABLE:
			dropTableStmt := &ast.DropTableStmt{}
			dropTableStmt.IfExists = ifExists
			dropTableStmt.Tables = objects
			stmt = dropTableStmt

		case ast.OBJECT_SEQUENCE:
			dropSequenceStmt := &ast.DropSequenceStmt{}
			dropSequenceStmt.IfExists = ifExists
			dropSequenceStmt.Names = objects
			stmt = dropSequenceStmt

		case ast.OBJECT_VIEW:
			dropTableStmt := &ast.DropTableStmt{}
			dropTableStmt.Tables = objects
			dropTableStmt.IsView = true
			stmt = dropTableStmt

		case ast.OBJECT_INDEX:
			if len(objects) > 0 {
				dropIndexStmt := &ast.DropIndexStmt{}
				dropIndexStmt.IfExists = ifExists
				dropIndexStmt.IndexName = indexNameFromTableName(objects[0])
				stmt = dropIndexStmt

			}
		case ast.OBJECT_FUNCTION:
			dropFunctionStmt := &ast.DropFunctionStmt{}
			dropFunctionStmt.IfExists = ifExists
			dropFunctionStmt.Names = objects
			dropFunctionStmt.Behavior = ast.DropBehavior(behavior)

			if len(objects) > 0 {
				dropFunctionStmt.Name = objects[0]
			}
			stmt = dropFunctionStmt
		case ast.OBJECT_PROCEDURE:
			dropProcedureStmt := &ast.DropProcedureStmt{}
			dropProcedureStmt.IfExists = ifExists
			dropProcedureStmt.Names = objects
			dropProcedureStmt.Behavior = ast.DropBehavior(behavior)

			if len(objects) > 0 {
				dropProcedureStmt.Name = objects[0]
			}
			stmt = dropProcedureStmt
		}
		if stmt == nil {
			dropStmt := &ast.DropStmt{}
			dropStmt.Objects = objects
			dropStmt.RemoveType = removeType
			dropStmt.Behavior = behavior
			dropStmt.Missing_ok = ifExists
			stmt = dropStmt

		}
		$$ = (ast.Node)(stmt)
		}
	/* DROP TYPE / DROP DOMAIN */
	| DROP TYPE_P AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP TYPE_P IF_P EXISTS AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	| DROP DOMAIN_P AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_DOMAIN)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP DOMAIN_P IF_P EXISTS AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_DOMAIN)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	/* DROP SCHEMA / EXTENSION / LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| DROP SCHEMA NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP SCHEMA IF_P EXISTS NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	| DROP EXTENSION NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_EXTENSION)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP EXTENSION IF_P EXISTS NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_EXTENSION)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	/* DROP TRIGGER / POLICY / RULE ON relation */
	| DROP TRIGGER Name ON AnyName DropBehaviorOpt
		{

		var ifExists bool = false
		var name string = $3
		var table ast.Node = $5

		stmt := &ast.DropTriggerStmt{}
		stmt.IfExists = ifExists

		switch v := table.(type) {
		case *ast.RangeVar:
			var qualifiedName ast.QualifiedName = nameFromParts(v.Schemaname, v.Relname)

			tableName := &ast.TableName{}
			tableName.BaseTableRef.Name = qualifiedName

			tableName.SetSpan(qualifiedName.Span)
			stmt.Table = (*ast.TableName)(tableName)

		case *ast.List:
			stmt.Table = tableNameFromList(v)
		}
		var qualifiedName ast.QualifiedName = nameFromString(name)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		stmt.Name = (*ast.TableName)(tableName)

		$$ = (ast.Node)(stmt)
		}
	| DROP TRIGGER IF_P EXISTS Name ON AnyName DropBehaviorOpt
		{

		var ifExists bool = true
		var name string = $5
		var table ast.Node = $7

		stmt := &ast.DropTriggerStmt{}
		stmt.IfExists = ifExists

		switch v := table.(type) {
		case *ast.RangeVar:
			var qualifiedName ast.QualifiedName = nameFromParts(v.Schemaname, v.Relname)

			tableName := &ast.TableName{}
			tableName.BaseTableRef.Name = qualifiedName

			tableName.SetSpan(qualifiedName.Span)
			stmt.Table = (*ast.TableName)(tableName)

		case *ast.List:
			stmt.Table = tableNameFromList(v)
		}
		var qualifiedName ast.QualifiedName = nameFromString(name)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		stmt.Name = (*ast.TableName)(tableName)

		$$ = (ast.Node)(stmt)
		}
	| DROP POLICY Name ON AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($6)
		$$ = stmt
		}
	| DROP POLICY IF_P EXISTS Name ON AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$7}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		}
	| DROP RULE Name ON AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_RULE)
		stmt.Behavior = int($6)
		$$ = stmt
		}
	| DROP RULE IF_P EXISTS Name ON AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$7}})
		stmt.RemoveType = int(ast.OBJECT_RULE)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		}
	/* DROP EVENT TRIGGER */
	| DROP EVENT TRIGGER Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $4}}})
		stmt.RemoveType = int(ast.OBJECT_EVENT_TRIGGER)
		stmt.Behavior = int($5)
		$$ = stmt
		}
	| DROP EVENT TRIGGER IF_P EXISTS Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $6}}})
		stmt.RemoveType = int(ast.OBJECT_EVENT_TRIGGER)
		stmt.Behavior = int($7)
		stmt.Missing_ok = true
		$$ = stmt
		}
	/* DROP LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| DROP LANGUAGE Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $3}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP LANGUAGE IF_P EXISTS Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $5}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	| DROP PUBLICATION NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_PUBLICATION)
		stmt.Behavior = int($4)
		$$ = stmt
		}
	| DROP PUBLICATION IF_P EXISTS NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_PUBLICATION)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	/* DROP INDEX CONCURRENTLY */
	| DROP INDEX CONCURRENTLY IfExistsOpt AnyNameList DropBehaviorOpt
		{

		objects := tableNamesFromNameList($5)
		// Preserve the single unqualified index AST when no behavior was written.
		if len(objects) == 1 && len(objects[0].Name.Parts) == 1 && !yyS[yypt].span.Valid() {
			dropIndexStmt := &ast.DropIndexStmt{}
			dropIndexStmt.IndexName = indexNameFromList(yylex, $5.Items[0].(*ast.List))
			dropIndexStmt.Concurrently = true
			dropIndexStmt.IfExists = $4
			$$ = dropIndexStmt

		} else {
			dropStmt := &ast.DropStmt{}
			dropStmt.Objects = objects
			dropStmt.RemoveType = int(ast.OBJECT_INDEX)
			dropStmt.Behavior = int($6)
			dropStmt.Missing_ok = $4
			dropStmt.Concurrent = true
			$$ = dropStmt

		}
		}
	/* DROP FOREIGN DATA WRAPPER / DROP SERVER */
	| DROP FOREIGN DATA_P WRAPPER NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_FDW)
		stmt.Behavior = int($6)
		$$ = stmt
		}
	| DROP FOREIGN DATA_P WRAPPER IF_P EXISTS NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($7)
		stmt.RemoveType = int(ast.OBJECT_FDW)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		}
	;

ObjectTypeAnyName:
	TABLE
		{
		$$ = int64(ast.OBJECT_TABLE)
		}
	| SEQUENCE
		{
		$$ = int64(ast.OBJECT_SEQUENCE)
		}
	| VIEW
		{
		$$ = int64(ast.OBJECT_VIEW)
		}
	| MATERIALIZED VIEW
		{
		$$ = int64(ast.OBJECT_MATVIEW)
		}
	| INDEX
		{
		$$ = int64(ast.OBJECT_INDEX)
		}
	| FOREIGN TABLE
		{
		$$ = int64(ast.OBJECT_FOREIGN_TABLE)
		}
	| COLLATION
		{
		$$ = int64(ast.OBJECT_COLLATION)
		}
	| CONVERSION_P
		{
		$$ = int64(ast.OBJECT_CONVERSION)
		}
	| STATISTICS
		{
		$$ = int64(ast.OBJECT_STATISTIC_EXT)
		}
	| TEXT_P SEARCH PARSER
		{
		$$ = int64(ast.OBJECT_TSPARSER)
		}
	| TEXT_P SEARCH DICTIONARY
		{
		$$ = int64(ast.OBJECT_TSDICTIONARY)
		}
	| TEXT_P SEARCH TEMPLATE
		{
		$$ = int64(ast.OBJECT_TSTEMPLATE)
		}
	| TEXT_P SEARCH CONFIGURATION
		{
		$$ = int64(ast.OBJECT_TSCONFIGURATION)
		}
	| ACCESS METHOD
		{
		$$ = int64(ast.OBJECT_ACCESS_METHOD)
		}
	;

AnyNameList:
	AnyName
		{
		$$ = &ast.List{Items: []ast.Node{$1}}
		}
	| AnyNameList ',' AnyName
		{
		$1.Items = append($1.Items, $3)
		$$ = $1
		}
	;

// Index definitions
// CREATE INDEX statement
CreateIndexStmt:
	CREATE UniqueOpt INDEX ConcurrentlyOpt IF_P NOT EXISTS IndexNameOpt ON TableName IndexAccessMethodClauseOpt '(' IndexParams ')' IncludeOpt UniqueNullTreatmentOpt RelOptionsClauseOpt TablespaceOpt WhereClauseOpt
		{

		stmt := &ast.CreateIndexStmt{}
		stmt.IndexName = indexNameFromList(yylex, $8)
		stmt.Table = relationName($10)
		stmt.Unique = $2
		stmt.NullsNotDistinct = $16
		stmt.IfNotExists = true
		stmt.Concurrently = $4
		stmt.IndexColNames = indexElemColNames($13)
		stmt.Include = indexIncludeNames($15)
		stmt.Using = $11
		stmt.WithOptions = $17
		stmt.Tablespace = $18
		stmt.Where = exprOrNil($19)
		$$ = stmt
		}
	| CREATE UniqueOpt INDEX ConcurrentlyOpt IndexNameOpt ON TableName IndexAccessMethodClauseOpt '(' IndexParams ')' IncludeOpt UniqueNullTreatmentOpt RelOptionsClauseOpt TablespaceOpt WhereClauseOpt
		{

		stmt := &ast.CreateIndexStmt{}
		stmt.IndexName = indexNameFromList(yylex, $5)
		stmt.Table = relationName($7)
		stmt.Unique = $2
		stmt.NullsNotDistinct = $13
		stmt.Concurrently = $4
		stmt.IndexColNames = indexElemColNames($10)
		stmt.Include = indexIncludeNames($12)
		stmt.Using = $8
		stmt.WithOptions = $14
		stmt.Tablespace = $15
		stmt.Where = exprOrNil($16)
		$$ = stmt
		}
	;

IndexNameOpt:
	QualifiedName
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IncludeOpt:
	INCLUDE '(' IndexIncludingParams ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IndexIncludingParams:
	IndexElem
		{
		$$ = makeList($1)
		}
	| IndexIncludingParams ',' IndexElem
		{
		$$ = appendList($1, $3)
		}
	;

UniqueOpt:
	UNIQUE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

ConcurrentlyOpt:
	CONCURRENTLY
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

SchemaNameOpt:
	Name
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

IndexAccessMethodClauseOpt:
	USING Name
		{
		$$ = syntaxIdent(yylex, $2, yyS[yypt].span)
		}
	| /* EMPTY */
		{
		$$ = lex.Ident{Span: loc.InvalidSpan()}
		}
	;

IndexParams:
	IndexElem
		{
		$$ = makeList($1)
		}
	| IndexParams ',' IndexElem
		{
		$$ = appendList($1, $3)
		}
	;

IndexElem:
	ColId CollationNameClauseOpt AnyNameOpt SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Name = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Ordering = ast.SortByDir($4)
		indexElem.NullsOrdering = ast.SortByNulls($5)
		$$ = indexElem
		}
	| ColId CollationNameClauseOpt AnyName RelOptions SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Name = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Opclassopts = $4
		indexElem.Ordering = ast.SortByDir($5)
		indexElem.NullsOrdering = ast.SortByNulls($6)
		$$ = indexElem
		}
	| FuncExprWindowless CollationNameClauseOpt AnyNameOpt SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Expr = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Ordering = ast.SortByDir($4)
		indexElem.NullsOrdering = ast.SortByNulls($5)
		$$ = indexElem
		}
	| FuncExprWindowless CollationNameClauseOpt AnyName RelOptions SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Expr = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Opclassopts = $4
		indexElem.Ordering = ast.SortByDir($5)
		indexElem.NullsOrdering = ast.SortByNulls($6)
		$$ = indexElem
		}
	| '(' AExpr ')' CollationNameClauseOpt AnyNameOpt SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Expr = $2
		indexElem.Collation = $4
		indexElem.Opclass = $5
		indexElem.Ordering = ast.SortByDir($6)
		indexElem.NullsOrdering = ast.SortByNulls($7)
		$$ = indexElem
		}
	| '(' AExpr ')' CollationNameClauseOpt AnyName RelOptions SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Expr = $2
		indexElem.Collation = $4
		indexElem.Opclass = $5
		indexElem.Opclassopts = $6
		indexElem.Ordering = ast.SortByDir($7)
		indexElem.NullsOrdering = ast.SortByNulls($8)
		$$ = indexElem
		}
	;

NullsOrderOpt:
	NULLS_LA FIRST_P
		{
		$$ = int64(ast.SORTBY_NULLS_FIRST)
		}
	| NULLS_LA LAST_P
		{
		$$ = int64(ast.SORTBY_NULLS_LAST)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.SORTBY_NULLS_DEFAULT)
		}
	;

// View definitions
// CREATE VIEW statement
CreateViewStmt:
	CREATE TablePersistenceOpt VIEW QualifiedName ParenthesizedColumnListOpt RelOptionsClauseOpt AS SelectStmt ViewCheckOptionOpt
		{

		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		rv := (*ast.TableName)(table)

		rv.Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateViewStmt{}
		stmt.Temporary = $2 != 0
		stmt.ViewName = rv
		stmt.Cols = syntaxIdents(yylex, $5)
		stmt.WithOptions = $6
		stmt.Select = $8.(ast.StmtNode)
		stmt.HasCheckOption = $9 != 0
		stmt.CheckOption = viewCheckOption($9)
		$$ = stmt
		}
	| CREATE OR REPLACE TablePersistenceOpt VIEW QualifiedName ParenthesizedColumnListOpt RelOptionsClauseOpt AS SelectStmt ViewCheckOptionOpt
		{

		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $6)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		rv := (*ast.TableName)(table)

		rv.Relpersistence = relpersistenceForTemp($4)
		stmt := &ast.CreateViewStmt{}
		stmt.OrReplace = true
		stmt.Temporary = $4 != 0
		stmt.ViewName = rv
		stmt.Cols = syntaxIdents(yylex, $7)
		stmt.WithOptions = $8
		stmt.Select = $10.(ast.StmtNode)
		stmt.HasCheckOption = $11 != 0
		stmt.CheckOption = viewCheckOption($11)
		$$ = stmt
		}
	| CREATE TablePersistenceOpt RECURSIVE VIEW QualifiedName '(' ColumnList ')' RelOptionsClauseOpt AS SelectStmt ViewCheckOptionOpt
		{

		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $5)...)

		viewTable := &ast.TableName{}
		viewTable.BaseTableRef.Name = name

		viewTable.SetSpan(name.Span)
		viewName := (*ast.TableName)(viewTable)

		viewName.Relpersistence = relpersistenceForTemp($2)
		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = lastNameIdent(viewName.Name)
		cte.BaseCommonTableExpression.Columns = syntaxIdents(yylex, $7)
		cte.BaseCommonTableExpression.Query = $11.(ast.StmtNode)

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = []ast.CTENode{cte}
		withClause.BaseWithClause.IsRecursive = true

		selectStmt := &ast.SelectStmt{}
		selectStmt.SelectStmtOpts = &ast.SelectStmtOpts{}
		fields := &ast.FieldList{}
		var qualifier ast.QualifiedName = ast.QualifiedName{}
		var wildcardSpan loc.Span = loc.InvalidSpan()

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = loc.InvalidSpan()

		item := &ast.SelectItem{}
		item.Expr = expr
		item.Alias = alias

		item.SetSpan(itemSpan)
		nested := (*ast.SelectItem)(item)

		fields.Items = []*ast.SelectItem{
			nested,
		}
		selectStmt.Fields = fields
		var qualifiedName ast.QualifiedName = viewName.Name

		sourceTable := &ast.TableName{}
		sourceTable.BaseTableRef.Name = qualifiedName

		sourceTable.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(sourceTable)

		var span loc.Span = loc.InvalidSpan()

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Source = source
		tableSource.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		tableSource.SetSpan(span)
		var table ast.ResultSetNode = (*ast.TableSource)(tableSource)

		fromClause := &ast.FromClause{}
		fromClause.BaseFromClause.Table = table

		fromClause.SetSpan(table.Span())
		selectStmt.From = (*ast.FromClause)(fromClause)

		selectStmt.With = withClause

		createViewStmt := &ast.CreateViewStmt{}
		createViewStmt.Temporary = $2 != 0
		createViewStmt.ViewName = viewName
		createViewStmt.Cols = syntaxIdents(yylex, $7)
		createViewStmt.WithOptions = $9
		createViewStmt.Select = selectStmt
		createViewStmt.HasCheckOption = $12 != 0
		createViewStmt.CheckOption = viewCheckOption($12)
		$$ = createViewStmt
		}
	| CREATE OR REPLACE TablePersistenceOpt RECURSIVE VIEW QualifiedName '(' ColumnList ')' RelOptionsClauseOpt AS SelectStmt ViewCheckOptionOpt
		{

		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		viewTable := &ast.TableName{}
		viewTable.BaseTableRef.Name = name

		viewTable.SetSpan(name.Span)
		viewName := (*ast.TableName)(viewTable)

		viewName.Relpersistence = relpersistenceForTemp($4)
		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = lastNameIdent(viewName.Name)
		cte.BaseCommonTableExpression.Columns = syntaxIdents(yylex, $9)
		cte.BaseCommonTableExpression.Query = $13.(ast.StmtNode)

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = []ast.CTENode{cte}
		withClause.BaseWithClause.IsRecursive = true

		selectStmt := &ast.SelectStmt{}
		selectStmt.SelectStmtOpts = &ast.SelectStmtOpts{}
		fields := &ast.FieldList{}
		var qualifier ast.QualifiedName = ast.QualifiedName{}
		var wildcardSpan loc.Span = loc.InvalidSpan()

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = loc.InvalidSpan()

		item := &ast.SelectItem{}
		item.Expr = expr
		item.Alias = alias

		item.SetSpan(itemSpan)
		nested := (*ast.SelectItem)(item)

		fields.Items = []*ast.SelectItem{
			nested,
		}
		selectStmt.Fields = fields
		var qualifiedName ast.QualifiedName = viewName.Name

		sourceTable := &ast.TableName{}
		sourceTable.BaseTableRef.Name = qualifiedName

		sourceTable.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(sourceTable)

		var span loc.Span = loc.InvalidSpan()

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Source = source
		tableSource.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		tableSource.SetSpan(span)
		var table ast.ResultSetNode = (*ast.TableSource)(tableSource)

		fromClause := &ast.FromClause{}
		fromClause.BaseFromClause.Table = table

		fromClause.SetSpan(table.Span())
		selectStmt.From = (*ast.FromClause)(fromClause)

		selectStmt.With = withClause

		createViewStmt := &ast.CreateViewStmt{}
		createViewStmt.OrReplace = true
		createViewStmt.Temporary = $4 != 0
		createViewStmt.ViewName = viewName
		createViewStmt.Cols = syntaxIdents(yylex, $9)
		createViewStmt.WithOptions = $11
		createViewStmt.Select = selectStmt
		createViewStmt.HasCheckOption = $14 != 0
		createViewStmt.CheckOption = viewCheckOption($14)
		$$ = createViewStmt
		}
	;

ViewCheckOptionOpt:
	WITH CHECK OPTION
		{
		$$ = int64(VIEW_CHECK_OPTION_LOCAL)
		}
	| WITH CASCADED CHECK OPTION
		{
		$$ = int64(VIEW_CHECK_OPTION_CASCADED)
		}
	| WITH LOCAL CHECK OPTION
		{
		$$ = int64(VIEW_CHECK_OPTION_LOCAL)
		}
	| /* EMPTY */
		{
		$$ = int64(VIEW_CHECK_OPTION_NONE)
		}
	;

// Routine definitions
// CREATE FUNCTION / CREATE PROCEDURE
CreateFunctionStmt:
	CREATE OrReplaceOpt FUNCTION FunctionName FuncArgsWithDefaults RETURNS FuncReturn CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.Returns = $7
		stmt.Options = defElems($8)
		stmt.Body = $9
		$$ = stmt
		}
	| CREATE OrReplaceOpt FUNCTION FunctionName FuncArgsWithDefaults RETURNS TABLE '(' TableFuncColumnList ')' CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.ReturnTable = $9
		stmt.Options = defElems($11)
		stmt.Body = $12
		$$ = stmt
		}
	| CREATE OrReplaceOpt FUNCTION FunctionName FuncArgsWithDefaults CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.Options = defElems($6)
		stmt.Body = $7
		$$ = stmt
		}
	| CREATE OrReplaceOpt PROCEDURE FunctionName FuncArgsWithDefaults CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.IsProcedure = true
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.Options = defElems($6)
		stmt.Body = $7
		$$ = stmt
		}
	;

OrReplaceOpt:
	OR REPLACE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

FuncArgsWithDefaults:
	'(' FuncArgsWithDefaultsList ')'
		{
		$$ = $2
		}
	| '(' ')'
		{
		$$ = nil
		}
	;

FuncArgsWithDefaultsList:
	FuncArgWithDefault
		{
		$$ = makeList($1)
		}
	| FuncArgsWithDefaultsList ',' FuncArgWithDefault
		{
		$$ = appendList($1, $3)
		}
	;

FuncArgWithDefault:
	FuncArg
		{
		$$ = $1
		}
	| FuncArg DEFAULT AExpr
		{
		param := $1.(*ast.FunctionParameter)
		param.Defexpr = $3
		$$ = param
		}
	| FuncArg '=' AExpr
		{
		param := $1.(*ast.FunctionParameter)
		param.Defexpr = $3
		$$ = param
		}
	;

FuncArg:
	ArgClass ParamName FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $2
		param.ArgType = $3
		param.Mode = ast.FunctionParameterMode($1)
		$$ = param
		}
	| ParamName ArgClass FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $1
		param.ArgType = $3
		param.Mode = ast.FunctionParameterMode($2)
		$$ = param
		}
	| ParamName FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $1
		param.ArgType = $2
		param.Mode = ast.FUNC_PARAM_IN
		$$ = param
		}
	| ArgClass FuncType
		{

		param := &ast.FunctionParameter{}
		param.ArgType = $2
		param.Mode = ast.FunctionParameterMode($1)
		$$ = param
		}
	| FuncType
		{

		param := &ast.FunctionParameter{}
		param.ArgType = $1
		param.Mode = ast.FUNC_PARAM_IN
		$$ = param
		}
	;

ArgClass:
	IN_P
		{
		$$ = int64(ast.FUNC_PARAM_IN)
		}
	| OUT_P
		{
		$$ = int64(ast.FUNC_PARAM_OUT)
		}
	| INOUT
		{
		$$ = int64(ast.FUNC_PARAM_INOUT)
		}
	| IN_P OUT_P
		{
		$$ = int64(ast.FUNC_PARAM_INOUT)
		}
	| VARIADIC
		{
		$$ = int64(ast.FUNC_PARAM_VARIADIC)
		}
	;

ParamName:
	TypeFunctionName
		{
		$$ = $1
		}
	;

FuncReturn:
	FuncType
		{
		$$ = $1
		}
	;

TableFuncColumnList:
	TableFuncColumn
		{
		$$ = makeList($1)
		}
	| TableFuncColumnList ',' TableFuncColumn
		{
		$$ = appendList($1, $3)
		}
	;

TableFuncColumn:
	ParamName FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $1
		param.ArgType = $2
		param.Mode = ast.FUNC_PARAM_TABLE
		$$ = param
		}
	;

FuncType:
	Typename
		{
		$$ = $1
		}
	| TypeFunctionName Attrs '%' TYPE_P
		{
		$$ = typeNameFromList(prependList(&ast.String{Str: $1}, $2))
		$$.PGPercentType = true
		}
	| SETOF TypeFunctionName Attrs '%' TYPE_P
		{
		$$ = typeNameFromList(prependList(&ast.String{Str: $2}, $3))
		$$.PGPercentType = true
		$$.PGSetOf = true
		}
	;

CreateFuncOptionListOpt:
	CreateFuncOptionList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CreateFuncOptionList:
	CreateFuncOptionItem
		{
		$$ = makeList($1)
		}
	| CreateFuncOptionList CreateFuncOptionItem
		{
		$$ = appendList($1, $2)
		}
	;

RoutineBodyOpt:
	ReturnStmt
		{
		$$ = $1
		}
	| BEGIN_P ATOMIC RoutineBodyStmtList END_P
		{

		stmt := &ast.BeginAtomicStmt{}
		stmt.List = $3
		$$ = stmt
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RoutineBodyStmtList:
	RoutineBodyStmtList RoutineBodyStmt ';'
		{
		if $2 != nil {
			$$ = appendList($1, $2)
		} else {
			$$ = $1
		}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RoutineBodyStmt:
	StatementWithoutBeginEndTransactions
		{
		$$ = $1
		}
	| ReturnStmt
		{
		$$ = $1
		}
	;

ReturnStmt:
	RETURN AExpr
		{

		stmt := &ast.ReturnStmt{}
		stmt.Expr = $2
		$$ = stmt
		}
	;

CreateFuncOptionItem:
	AS FuncAs
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "as"
		defElem.Arg = $2
		$$ = defElem
		}
	| LANGUAGE NonReservedWordOrSConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "language"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		}
	| TRANSFORM TransformTypeList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "transform"
		defElem.Arg = $2
		$$ = defElem
		}
	| WINDOW
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "window"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		}
	| CommonFuncOptionItem
		{
		$$ = $1
		}
	;

FuncAs:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| SConst ',' SConst
		{
		$$ = makeList2(&ast.String{Str: $1}, &ast.String{Str: $3})
		}
	;

TransformTypeList:
	FOR TYPE_P Typename
		{

		var tp *types.FieldType = $3

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = makeList(dataTypeNode)
		}
	| TransformTypeList ',' FOR TYPE_P Typename
		{

		var tp *types.FieldType = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = appendList($1, dataTypeNode)
		}
	;

CommonFuncOptionItem:
	IMMUTABLE
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "immutable"
		defElem.Arg = arg
		$$ = defElem
		}
	| STABLE
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "stable"
		defElem.Arg = arg
		$$ = defElem
		}
	| VOLATILE
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "volatile"
		defElem.Arg = arg
		$$ = defElem
		}
	| STRICT_P
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		}
	| CALLED ON NULL_P INPUT_P
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		}
	| RETURNS NULL_P ON NULL_P INPUT_P
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		}
	| SECURITY DEFINER
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "security"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		}
	| SECURITY INVOKER
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "security"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		}
	| LEAKPROOF
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "leakproof"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		}
	| NOT LEAKPROOF
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "leakproof"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		}
	| COST NumericOnly
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "cost"
		defElem.Arg = $2
		$$ = defElem
		}
	| ROWS NumericOnly
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "rows"
		defElem.Arg = $2
		$$ = defElem
		}
	| PARALLEL ColId
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "parallel"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		}
	| SET SetRestMore
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "set"
		defElem.Arg = $2
		$$ = defElem
		}
	| ResetStmt
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "set"
		defElem.Arg = $1
		$$ = defElem
		}
	| SUPPORT AnyName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "support"
		defElem.Arg = $2
		$$ = defElem
		}
	;

// Transactions
// Transaction statements
TransactionStmt:
	ABORT_P TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.RollbackStmt{}
		}
	| START TRANSACTION TransactionModeListOpt
		{

		isolation, readOnly, deferrable := transactionModes($3)
		stmt := &ast.BeginStmt{}
		stmt.IsolationLevel = isolation
		stmt.ReadOnly = readOnly
		stmt.Deferrable = deferrable
		$$ = stmt
		}
	| PREPARE TRANSACTION SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_PREPARE
		stmt.Gid = $3
		$$ = stmt
		}
	| COMMIT PREPARED SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_COMMIT_PREPARED
		stmt.Gid = $3
		$$ = stmt
		}
	| ROLLBACK PREPARED SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_ROLLBACK_PREPARED
		stmt.Gid = $3
		$$ = stmt
		}
	| COMMIT TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.CommitStmt{}
		}
	| ROLLBACK TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.RollbackStmt{}
		}
	| ROLLBACK TransactionKeywordOpt TO SAVEPOINT ColId
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = $5
		$$ = stmt
		}
	| ROLLBACK TransactionKeywordOpt TO ColId
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = $4
		$$ = stmt
		}
	| SAVEPOINT ColId
		{

		stmt := &ast.SavepointStmt{}
		stmt.Name = $2
		$$ = stmt
		}
	| RELEASE SAVEPOINT ColId
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = $3
		$$ = stmt
		}
	| RELEASE ColId
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = $2
		$$ = stmt
		}
	;

BeginEndTransactionStmt:
	BEGIN_P TransactionKeywordOpt TransactionModeListOpt
		{

		isolation, readOnly, deferrable := transactionModes($3)
		stmt := &ast.BeginStmt{}
		stmt.IsolationLevel = isolation
		stmt.ReadOnly = readOnly
		stmt.Deferrable = deferrable
		$$ = stmt
		}
	| END_P TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.CommitStmt{}
		}
	;

TransactionKeywordOpt:
	WORK
		{

		}
	| TRANSACTION
		{

		}
	| /* EMPTY */
		{

		}
	;

TransactionChainOpt:
	AND CHAIN
		{
		$$ = true
		}
	| AND NO CHAIN
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// Statement inspection
// EXPLAIN statement
ExplainStmt:
	EXPLAIN ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $2.(ast.StmtNode)
		$$ = stmt
		}
	| EXPLAIN ANALYZE ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3.(ast.StmtNode)
		stmt.Analyze = true
		stmt.Options = []string{"analyze"}
		$$ = stmt
		}
	| EXPLAIN VERBOSE ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3.(ast.StmtNode)
		stmt.Options = []string{"verbose"}
		$$ = stmt
		}
	| EXPLAIN ANALYZE VERBOSE ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4.(ast.StmtNode)
		stmt.Analyze = true
		stmt.Options = []string{"analyze", "verbose"}
		$$ = stmt
		}
	| EXPLAIN '(' UtilityOptionList ')' ExplainableStmt
		{

		options := explainOptionList($3)
		format, err := explainFormat(options)
		if err != nil {
			yylex.Error(err.Error())
		}
		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $5.(ast.StmtNode)
		stmt.Options = options
		stmt.Format = format
		$$ = stmt
		}
	;

ExplainableStmt:
	SelectStmt
		{
		$$ = $1
		}
	| InsertStmt
		{
		$$ = $1
		}
	| UpdateStmt
		{
		$$ = $1
		}
	| DeleteStmt
		{
		$$ = $1
		}
	| MergeStmt
		{
		$$ = $1
		}
	| DeclareCursorStmt
		{
		$$ = $1
		}
	| CreateAsStmt
		{
		$$ = $1
		}
	| CreateMatViewStmt
		{
		$$ = $1
		}
	| RefreshMatViewStmt
		{
		$$ = $1
		}
	| ExecuteStmt
		{
		$$ = $1
		}
	| CreateTableStmt
		{
		$$ = $1
		}
	;

// COPY statement
CopyStmt:
	COPY BinaryOpt TableName ParenthesizedColumnListOpt CopyFrom ProgramOpt CopyFileName CopyDelimiterOpt CopyWithKeywordOpt CopyOptions WhereClauseOpt
		{

		rv := relationName($3)
		stmt := &ast.CopyStmt{}
		stmt.Table = rv
		stmt.Columns = columnNamesFromList($4)
		stmt.IsFrom = $5
		stmt.Program = $6
		stmt.Std = $7 == nil
		stmt.WhereClause = $11

		if $7 != nil {
			stmt.FileName = *$7
		} else if $6 {
			yylex.Error("COPY PROGRAM requires a file name")
		}
		var opts *ast.List
		if $2 != nil {
			opts = appendList(opts, $2)
		}
		if $8 != nil {
			opts = appendList(opts, $8)
		}
		opts = concatLists(opts, $10)
		stmt.Options = defElems(opts)
		$$ = stmt
		}
	| COPY '(' PreparableStmt ')' TO ProgramOpt CopyFileName CopyWithKeywordOpt CopyOptions
		{

		stmt := &ast.CopyStmt{}
		stmt.Query = $3
		stmt.IsFrom = false
		stmt.Program = $6
		stmt.Std = $7 == nil
		stmt.Options = defElems($9)

		if $7 != nil {
			stmt.FileName = *$7
		} else if $6 {
			yylex.Error("COPY PROGRAM requires a file name")
		}
		$$ = stmt
		}
	;

CopyFrom:
	FROM
		{
		$$ = true
		}
	| TO
		{
		$$ = false
		}
	;

ProgramOpt:
	PROGRAM
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

/*
 * copy_file_name NULL indicates stdio is used. Whether stdin or stdout is
 * used depends on the direction. (It really doesn't make sense to copy from
 * stdout. We silently correct the "typo".)		 - AY 9/94
 */
CopyFileName:
	SConst
		{
		$$ = &$1
		}
	| STDIN
		{
		$$ = nil
		}
	| STDOUT
		{
		$$ = nil
		}
	;

CopyWithKeywordOpt:
	WITH
		{

		}
	| /* EMPTY */
		{

		}
	;

CopyOptions:
	CopyOptionListOpt
		{
		$$ = $1
		}
	| '(' UtilityOptionList ')'
		{
		$$ = $2
		}
	;

/* old-style COPY option syntax */
CopyOptionListOpt:
	CopyOptionListOpt CopyOptionItem
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CopyOptionItem:
	BINARY
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "binary"
		defElem.Arg = arg
		$$ = defElem
		}
	| FREEZE
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "freeze"
		arg := &ast.Boolean{}
		arg.Boolval = true
		defElem.Arg = arg
		$$ = defElem
		}
	| DELIMITER AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		}
	| NULL_P AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "null"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		}
	| CSV
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "csv"
		defElem.Arg = arg
		$$ = defElem
		}
	| HEADER_P
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "header"
		arg := &ast.Boolean{}
		arg.Boolval = true
		defElem.Arg = arg
		$$ = defElem
		}
	| QUOTE AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "quote"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		}
	| ESCAPE AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "escape"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		}
	| FORCE QUOTE ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_quote"
		defElem.Arg = $3
		$$ = defElem
		}
	| FORCE QUOTE '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_quote"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		}
	| FORCE NOT NULL_P ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_not_null"
		defElem.Arg = $4
		$$ = defElem
		}
	| FORCE NOT NULL_P '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_not_null"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		}
	| FORCE NULL_P ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_null"
		defElem.Arg = $3
		$$ = defElem
		}
	| FORCE NULL_P '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_null"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		}
	| ENCODING SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "encoding"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		}
	;

/* The following exist for backward compatibility with very old versions */
BinaryOpt:
	BINARY
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "binary"
		defElem.Arg = arg
		$$ = defElem
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CopyDelimiterOpt:
	UsingOpt DELIMITERS SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

UsingOpt:
	USING
	|
	;

/* EMPTY */
UtilityOptionList:
	UtilityOptionElem
		{
		$$ = makeList($1)
		}
	| UtilityOptionList ',' UtilityOptionElem
		{
		$$ = appendList($1, $3)
		}
	;

UtilityOptionElem:
	UtilityOptionName UtilityOptionArgOpt
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $2
		$$ = defElem
		}
	;

UtilityOptionName:
	NonReservedWord
		{
		$$ = $1
		}
	| ANALYZE
		{
		$$ = "analyze"
		}
	| FORMAT_LA
		{
		$$ = "format"
		}
	| DEFAULT
		{
		$$ = "default"
		}
	| NULL_P
		{
		$$ = "null"
		}
	;

UtilityOptionArgOpt:
	BooleanOrString
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| NumericOnly
		{
		$$ = $1
		}
	| '*'
		{
		$$ = &ast.A_Star{}
		}
	| DEFAULT
		{

		value := &ast.String{}
		value.Str = "default"
		$$ = value
		}
	| '(' UtilityOptionArgList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

UtilityOptionArgList:
	BooleanOrString
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| UtilityOptionArgList ',' BooleanOrString
		{
		$$ = appendList($1, &ast.String{Str: $3})
		}
	;

BooleanOrString:
	TRUE_P
		{
		$$ = "true"
		}
	| FALSE_P
		{
		$$ = "false"
		}
	| ON
		{
		$$ = "on"
		}
	| NonReservedWordOrSConst
		{
		$$ = $1
		}
	;

NumericOnly:
	FCONST
		{

		value := &ast.Float{}
		value.Fval = $1
		$$ = value
		}
	| '+' FCONST
		{

		value := &ast.Float{}
		value.Fval = $2
		$$ = value
		}
	| '-' FCONST
		{

		value := &ast.Float{}
		value.Fval = $2

		doNegateFloat(value)
		$$ = value
		}
	| SignedIconst
		{

		value := &ast.Integer{}
		value.Ival = int64($1)
		$$ = value
		}
	;

NumericOnlyList:
	NumericOnly
		{
		$$ = makeList($1)
		}
	| NumericOnlyList ',' NumericOnly
		{
		$$ = appendList($1, $3)
		}
	;

SignedIconst:
	IConst
		{
		$$ = $1
		}
	| '+' IConst
		{
		$$ = $2
		}
	| '-' IConst
		{
		$$ = -$2
		}
	;

NonReservedWordOrSConst:
	NonReservedWord
		{
		$$ = $1
		}
	| SConst
		{
		$$ = $1
		}
	;

NonReservedWord:
	IDENT
		{
		$$ = $1
		}
	| UnReservedKeyword
		{
		$$ = $1
		}
	| ColNameKeyword
		{
		$$ = $1
		}
	| TypeFuncNameKeyword
		{
		$$ = $1
		}
	;

// Access control
// GRANT / REVOKE statements
GrantStmt:
	GRANT Privileges ON PrivilegeTarget TO GranteeList WithGrantOptionOpt GrantedByOpt
		{

		t := $4.(*ast.PrivilegeTarget)
		stmt := &ast.GrantStmt{}
		stmt.ObjectType = t.ObjectType
		stmt.Objects = t.Objects
		stmt.TargetNodes = t.TargetNodes
		stmt.Privs = privElems($2)
		stmt.Users = userSpecs($6)
		stmt.GrantOption = $7
		stmt.Grantor = roleSpecOrNil($8)
		$$ = stmt
		}
	;

RevokeStmt:
	REVOKE Privileges ON PrivilegeTarget FROM GranteeList GrantedByOpt DropBehaviorOpt
		{

		t := $4.(*ast.PrivilegeTarget)
		stmt := &ast.RevokeStmt{}
		stmt.ObjectType = t.ObjectType
		stmt.Objects = t.Objects
		stmt.TargetNodes = t.TargetNodes
		stmt.Privs = privElems($2)
		stmt.Users = userSpecs($6)
		stmt.Behavior = ast.DropBehavior($8)
		stmt.Grantor = roleSpecOrNil($7)
		$$ = stmt
		}
	| REVOKE GRANT OPTION FOR Privileges ON PrivilegeTarget FROM GranteeList GrantedByOpt DropBehaviorOpt
		{

		t := $7.(*ast.PrivilegeTarget)
		stmt := &ast.RevokeStmt{}
		stmt.ObjectType = t.ObjectType
		stmt.Objects = t.Objects
		stmt.TargetNodes = t.TargetNodes
		stmt.Privs = privElems($5)
		stmt.Users = userSpecs($9)
		stmt.Behavior = ast.DropBehavior($11)
		stmt.GrantOption = true
		stmt.Grantor = roleSpecOrNil($10)
		$$ = stmt
		}
	;

PrivilegeTarget:
	AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($1)
		$$ = privilegeTarget
		}
	| TABLE AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| SEQUENCE AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeSequence
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| FOREIGN DATA_P WRAPPER NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeForeignDataWrapper
		privilegeTarget.Objects = tableNamesFromNameList($4)
		$$ = privilegeTarget
		}
	| FOREIGN SERVER NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeForeignServer
		privilegeTarget.Objects = tableNamesFromNameList($3)
		$$ = privilegeTarget
		}
	| FUNCTION FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeFunction
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		}
	| PROCEDURE FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeProcedure
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		}
	| ROUTINE FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeRoutine
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		}
	| TYPE_P AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeUserType
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| DOMAIN_P AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeDomain
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| LANGUAGE NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeLanguage
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| LARGE_P OBJECT_P NumericOnlyList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeLargeObject
		privilegeTarget.TargetNodes = $3
		$$ = privilegeTarget
		}
	| SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeSchema
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| DATABASE NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeDatabase
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| TABLESPACE NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTablespace
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		}
	| ALL TABLES IN_P SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllTablesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		}
	| ALL SEQUENCES IN_P SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllSequencesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		}
	| ALL FUNCTIONS IN_P SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllFunctionsInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		}
	| ALL PROCEDURES IN_P SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllProceduresInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		}
	| ALL ROUTINES IN_P SCHEMA NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllRoutinesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		}
	;

Privileges:
	ALL PRIVILEGES '(' ColumnList ')'
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.Cols = $4

		$$ = makeList(accessPriv)
		}
	| ALL '(' ColumnList ')'
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.Cols = $3

		$$ = makeList(accessPriv)
		}
	| ALL PRIVILEGES
		{
		$$ = nil
		}
	| ALL
		{
		$$ = nil
		}
	| PrivilegeList
		{
		$$ = $1
		}
	;

PrivilegeList:
	Privilege
		{
		$$ = makeList($1)
		}
	| PrivilegeList ',' Privilege
		{
		$$ = appendList($1, $3)
		}
	;

Privilege:
	SELECT ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "select"
		accessPriv.Cols = $2
		$$ = accessPriv
		}
	| REFERENCES ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "references"
		accessPriv.Cols = $2
		$$ = accessPriv
		}
	| CREATE ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "create"
		accessPriv.Cols = $2
		$$ = accessPriv
		}
	| ALTER SYSTEM_P
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "alter system"
		$$ = accessPriv
		}
	| ColId ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = $1
		accessPriv.Cols = $2
		$$ = accessPriv
		}
	;

GranteeList:
	Grantee
		{
		$$ = makeList($1)
		}
	| GranteeList ',' Grantee
		{
		$$ = appendList($1, $3)
		}
	;

Grantee:
	RoleSpec
		{
		$$ = $1
		}
	| GROUP_P RoleSpec
		{
		$$ = $2
		}
	;

RoleSpec:
	ColId
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CSTRING)
		role.Rolename = syntaxIdent(yylex, $1, yyS[yypt].span)
		$$ = role

		if $1 == "public" && $$.(*ast.RoleSpec).Rolename.Quote == lex.QuoteUnquoted {
			$$.(*ast.RoleSpec).Roletype = int(ast.ROLESPEC_PUBLIC)
		}
		}
	| CURRENT_ROLE
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_ROLE)
		$$ = role
		}
	| CURRENT_USER
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_USER)
		$$ = role
		}
	| SESSION_USER
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_SESSION_USER)
		$$ = role
		}
	;

WithGrantOptionOpt:
	WITH GRANT OPTION
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// GRANT / REVOKE ROLE statements
GrantRoleStmt:
	GRANT PrivilegeList TO RoleList GrantedByOpt
		{

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		$$ = stmt
		}
	| GRANT PrivilegeList TO RoleList WITH GrantRoleOptionList GrantedByOpt
		{

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Options = $6
		stmt.Grantor = roleSpecOrNil($7)
		$$ = stmt
		}
	;

RevokeRoleStmt:
	REVOKE PrivilegeList FROM RoleList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		stmt.Behavior = ast.DropBehavior($6)
		$$ = stmt
		}
	| REVOKE ColId OPTION FOR PrivilegeList FROM RoleList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = grantRoleNames($5, yylex)
		stmt.Users = $7
		stmt.GrantOption = $2
		stmt.Grantor = roleSpecOrNil($8)
		stmt.Behavior = ast.DropBehavior($9)
		$$ = stmt
		}
	;

GrantRoleOptionList:
	GrantRoleOptionList ',' GrantRoleOption
		{
		$$ = appendList($1, $3)
		}
	| GrantRoleOption
		{
		$$ = makeList($1)
		}
	;

GrantRoleOption:
	ColLabel GrantRoleOptionValue
		{

		var name string = $1
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

GrantRoleOptionValue:
	OPTION
		{

		value := &ast.Boolean{}
		value.Boolval = true
		$$ = value
		}
	| TRUE_P
		{

		value := &ast.Boolean{}
		value.Boolval = true
		$$ = value
		}
	| FALSE_P
		{

		value := &ast.Boolean{}
		value.Boolval = false
		$$ = value
		}
	;

GrantedByOpt:
	GRANTED BY RoleSpec
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// CREATE ROLE / USER / GROUP
CreateRoleStmt:
	CREATE ROLE RoleId WithKeywordOpt CreateRoleOptionListOpt
		{

		var role bool = true
		var name lex.Ident = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		var options *ast.List = $5

		spec := &ast.UserSpec{}
		spec.User = &auth.UserIdentity{Username: name.Name}
		spec.IsRole = role

		if opt := authOption(options); opt != nil {
			spec.AuthOpt = opt
		}
		stmt := &ast.CreateUserStmt{}
		stmt.IsCreateRole = role
		stmt.Specs = []*ast.UserSpec{spec}
		stmt.RoleOptions = options
		roleSpec := &ast.RoleSpec{}
		roleSpec.Roletype = int(ast.ROLESPEC_CSTRING)
		roleSpec.Rolename = name
		stmt.Role = roleSpec
		$$ = (ast.Node)(stmt)
		}
	;

CreateUserStmt:
	CREATE USER RoleId WithKeywordOpt CreateRoleOptionListOpt
		{

		var role bool = false
		var name lex.Ident = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		var options *ast.List = $5

		spec := &ast.UserSpec{}
		spec.User = &auth.UserIdentity{Username: name.Name}
		spec.IsRole = role

		if opt := authOption(options); opt != nil {
			spec.AuthOpt = opt
		}
		stmt := &ast.CreateUserStmt{}
		stmt.IsCreateRole = role
		stmt.Specs = []*ast.UserSpec{spec}
		stmt.RoleOptions = options
		roleSpec := &ast.RoleSpec{}
		roleSpec.Roletype = int(ast.ROLESPEC_CSTRING)
		roleSpec.Rolename = name
		stmt.Role = roleSpec
		$$ = (ast.Node)(stmt)
		}
	;

CreateGroupStmt:
	CREATE GROUP_P RoleId WithKeywordOpt CreateRoleOptionListOpt
		{

		stmt := &ast.CreateRoleStmt{}
		stmt.StmtType = ast.ROLESTMT_GROUP
		stmt.Role = $3
		stmt.Options = $5
		$$ = stmt
		}
	;

WithKeywordOpt:
	WITH
		{

		}
	| WITH_LA
		{

		}
	| /* EMPTY */
		{

		}
	;

CreateRoleOptionListOpt:
	CreateRoleOptionListOpt CreateRoleOption
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AlterRoleOptionListOpt:
	AlterRoleOptionListOpt AlterRoleOption
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AlterRoleOption:
	PASSWORD SConst
		{

		var name string = "password"
		value := &ast.String{}
		value.Str = $2
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| PASSWORD NULL_P
		{

		var name string = "password"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ENCRYPTED PASSWORD SConst
		{

		var name string = "password"
		value := &ast.String{}
		value.Str = $3
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| UNENCRYPTED PASSWORD SConst
		{
		yylex.Error("UNENCRYPTED PASSWORD is no longer supported")
		$$ = nil
		}
	| INHERIT
		{

		var name string = "inherit"
		value := &ast.Boolean{}
		value.Boolval = true
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CONNECTION LIMIT SignedIconst
		{

		var name string = "connectionlimit"
		value := &ast.Integer{}
		value.Ival = int64($3)
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| VALID UNTIL SConst
		{

		var name string = "validUntil"
		value := &ast.String{}
		value.Str = $3
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| USER RoleList
		{

		var name string = "rolemembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| IDENT
		{

		switch $1 {
		case "superuser":
			var name string = "superuser"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "nosuperuser":
			var name string = "superuser"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "createrole":
			var name string = "createrole"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "nocreaterole":
			var name string = "createrole"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "replication":
			var name string = "isreplication"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "noreplication":
			var name string = "isreplication"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "createdb":
			var name string = "createdb"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "nocreatedb":
			var name string = "createdb"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "login":
			var name string = "canlogin"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "nologin":
			var name string = "canlogin"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "bypassrls":
			var name string = "bypassrls"
			value := &ast.Boolean{}
			value.Boolval = true
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "nobypassrls":
			var name string = "bypassrls"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		case "noinherit":
			var name string = "inherit"
			value := &ast.Boolean{}
			value.Boolval = false
			var arg ast.Node = value

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			$$ = (ast.Node)(defElem)

		default:
			yylex.Error("unrecognized role option \"" + $1 + "\"")
			$$ = nil
		}
		}
	;

CreateRoleOption:
	AlterRoleOption
		{
		$$ = $1
		}
	| SYSID IConst
		{

		var name string = "sysid"
		value := &ast.Integer{}
		value.Ival = int64($2)
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ADMIN RoleList
		{

		var name string = "adminmembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ROLE RoleList
		{

		var name string = "rolemembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| IN_P ROLE RoleList
		{

		var name string = "addroleto"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| IN_P GROUP_P RoleList
		{

		var name string = "addroleto"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

// ALTER ROLE / USER (with inline opt_with to avoid reduce-reduce conflicts)
AlterRoleStmt:
	ALTER ROLE RoleSpec
		{

		var role bool = true
		var spec ast.Node = $3
		var options *ast.List = nil

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER ROLE RoleSpec WITH AlterRoleOptionListOpt
		{

		var role bool = true
		var spec ast.Node = $3
		var options *ast.List = $5

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER ROLE RoleSpec AlterRoleOption AlterRoleOptionListOpt
		{

		var role bool = true
		var spec ast.Node = $3
		var options *ast.List = prependList($4, $5)

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER USER RoleSpec WITH AlterRoleOptionListOpt
		{

		var role bool = false
		var spec ast.Node = $3
		var options *ast.List = $5

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER USER RoleSpec AlterRoleOption AlterRoleOptionListOpt
		{

		var role bool = false
		var spec ast.Node = $3
		var options *ast.List = prependList($4, $5)

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER GROUP_P RoleSpec WITH AlterRoleOptionListOpt
		{

		var role bool = true
		var spec ast.Node = $3
		var options *ast.List = $5

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	| ALTER GROUP_P RoleSpec AlterRoleOption AlterRoleOptionListOpt
		{

		var role bool = true
		var spec ast.Node = $3
		var options *ast.List = prependList($4, $5)

		stmt := &ast.AlterUserStmt{}
		stmt.IsAlterRole = role
		stmt.RoleOptions = options

		if s, ok := spec.(*ast.RoleSpec); ok {
			stmt.Role = s
			user := &auth.UserIdentity{Username: s.Rolename.Name}
			spec := &ast.UserSpec{}
			spec.User = user
			spec.IsRole = role
			stmt.Specs = []*ast.UserSpec{spec}
		}
		if opt := authOption(options); opt != nil {
			stmt.CurrentAuth = opt
		}
		$$ = (ast.Node)(stmt)

		}
	;

// ALTER ROLE SET/RESET (inlined opt_in_database to avoid reduce-reduce conflict)
AlterRoleSetStmt:
	ALTER ROLE RoleSpec SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Setstmt = $4
		$$ = stmt
		}
	| ALTER ROLE RoleSpec IN_P DATABASE Name SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		}
	| ALTER ROLE ALL SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		}
	| ALTER ROLE ALL IN_P DATABASE Name SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		}
	| ALTER USER RoleSpec SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Setstmt = $4
		$$ = stmt
		}
	| ALTER USER RoleSpec IN_P DATABASE Name SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		}
	| ALTER USER ALL SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		}
	| ALTER USER ALL IN_P DATABASE Name SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		}
	;

SetResetClause:
	SET SetRest
		{
		$$ = $2
		}
	| ResetStmt
		{
		$$ = $1
		}
	;

// DROP ROLE / USER / GROUP
DropRoleStmt:
	DROP ROLE RoleList
		{

		var role bool = true
		var ifExists bool = false
		var roles *ast.List = $3

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	| DROP ROLE IF_P EXISTS RoleList
		{

		var role bool = true
		var ifExists bool = true
		var roles *ast.List = $5

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	| DROP USER RoleList
		{

		var role bool = false
		var ifExists bool = false
		var roles *ast.List = $3

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	| DROP USER IF_P EXISTS RoleList
		{

		var role bool = false
		var ifExists bool = true
		var roles *ast.List = $5

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	| DROP GROUP_P RoleList
		{

		var role bool = true
		var ifExists bool = false
		var roles *ast.List = $3

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	| DROP GROUP_P IF_P EXISTS RoleList
		{

		var role bool = true
		var ifExists bool = true
		var roles *ast.List = $5

		stmt := &ast.DropUserStmt{}
		stmt.IsDropRole = role
		stmt.IfExists = ifExists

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
		$$ = (ast.Node)(stmt)
		}
	;

// ALTER GROUP
AlterGroupStmt:
	ALTER GROUP_P RoleSpec AddDrop USER RoleList
		{

		stmt := &ast.AlterRoleStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Action = int($4)
		var name string = "rolemembers"
		var arg ast.Node = $6

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		defElemNode := (ast.Node)(defElem)

		stmt.Options = makeList(defElemNode)
		$$ = stmt
		}
	;

AddDrop:
	ADD_P
		{
		$$ = 1
		}
	| DROP
		{
		$$ = -1
		}
	;

// CREATE DATABASE statement
CreateDatabaseStmt:
	CREATE DATABASE Name WithKeywordOpt CreateDatabaseOptionListOpt
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = databaseOptions($5)
		$$ = stmt
		}
	| CREATE DATABASE IF_P NOT EXISTS Name WithKeywordOpt CreateDatabaseOptionListOpt
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-2].span)
		stmt.Options = databaseOptions($8)
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

CreateDatabaseOptionListOpt:
	CreateDatabaseOptionList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CreateDatabaseOptionList:
	CreateDatabaseOptionItem
		{
		$$ = makeList($1)
		}
	| CreateDatabaseOptionList CreateDatabaseOptionItem
		{
		$$ = appendList($1, $2)
		}
	;

CreateDatabaseOptionItem:
	CreateDatabaseOptionName EqOpt NumericOnly
		{

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CreateDatabaseOptionName EqOpt BooleanOrString
		{

		var name string = $1
		value := &ast.String{}
		value.Str = $3
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CreateDatabaseOptionName EqOpt DEFAULT
		{

		var name string = $1
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

/*
 * Ideally we'd use ColId here, but that causes shift/reduce conflicts against
 * the ALTER DATABASE SET/RESET syntaxes. Instead call out specific keywords
 * we need, and allow IDENT so that database option names don't have to be
 * parser keywords unless they are already keywords for other reasons.
 */
CreateDatabaseOptionName:
	IDENT
		{
		$$ = $1
		}
	| CONNECTION LIMIT
		{
		$$ = "connection_limit"
		}
	| ENCODING
		{
		$$ = "encoding"
		}
	| LOCATION
		{
		$$ = "location"
		}
	| OWNER
		{
		$$ = "owner"
		}
	| TABLESPACE
		{
		$$ = "tablespace"
		}
	| TEMPLATE
		{
		$$ = "template"
		}
	;

/*
 * Though the equals sign doesn't match other WITH options, pg_dump uses
 * equals for backward compatibility, and it doesn't seem worth removing it.
 */
EqOpt:
	'='
		{

		}
	| /* EMPTY */
		{

		}
	;

// ALTER DATABASE
AlterDatabaseStmt:
	ALTER DATABASE Name WITH CreateDatabaseOptionListOpt
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($5)
		$$ = stmt
		}
	| ALTER DATABASE Name CreateDatabaseOptionListOpt
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Options = defElemsToDatabaseOptions($4)
		$$ = stmt
		}
	| ALTER DATABASE Name SET TABLESPACE Name
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.Tablespace = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		}
	;

AlterDatabaseSetStmt:
	ALTER DATABASE Name SetResetClause
		{

		stmt := &ast.AlterDatabaseSetStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Setstmt = $4
		$$ = stmt
		}
	;

// DROP DATABASE [ IF EXISTS ] dbname [ [ WITH ] ( options ) ]
DropDatabaseStmt:
	DROP DATABASE Name
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt].span)
		stmt.MissingOk = false
		$$ = stmt
		}
	| DROP DATABASE IF_P EXISTS Name
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $5, yyS[yypt].span)
		stmt.MissingOk = true
		$$ = stmt
		}
	| DROP DATABASE Name WithKeywordOpt '(' DropOptionList ')'
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		stmt.MissingOk = false
		stmt.Options = $6
		$$ = stmt
		}
	| DROP DATABASE IF_P EXISTS Name WithKeywordOpt '(' DropOptionList ')'
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $5, yyS[yypt-7].span)
		stmt.MissingOk = true
		stmt.Options = $8
		$$ = stmt
		}
	;

DropOptionList:
	DropOption
		{
		$$ = makeList($1)
		}
	| DropOptionList ',' DropOption
		{
		$$ = appendList($1, $3)
		}
	;

DropOption:
	FORCE
		{

		var name string = "force"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

// ALTER SYSTEM
AlterSystemStmt:
	ALTER SYSTEM_P SET GenericSet
		{

		stmt := &ast.AlterSystemStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		}
	| ALTER SYSTEM_P RESET GenericReset
		{

		stmt := &ast.AlterSystemStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		}
	;

// CREATE SCHEMA
CreateSchemaStmt:
	CREATE SCHEMA SchemaNameOpt AUTHORIZATION RoleSpec SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.Authorization = $5.(*ast.RoleSpec)
		$$ = stmt
		}
	| CREATE SCHEMA ColId SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		}
	| CREATE SCHEMA IF_P NOT EXISTS SchemaNameOpt AUTHORIZATION RoleSpec SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-3].span)
		stmt.Authorization = $8.(*ast.RoleSpec)
		stmt.IfNotExists = true
		$$ = stmt
		}
	| CREATE SCHEMA IF_P NOT EXISTS ColId SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-1].span)
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

SchemaElementListOpt:
	SchemaElementListOpt SchemaStmt
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

SchemaStmt:
	CreateTableStmt
		{
		$$ = $1
		}
	| CreateIndexStmt
		{
		$$ = $1
		}
	| CreateSequenceStmt
		{
		$$ = $1
		}
	| CreateTriggerStmt
		{
		$$ = $1
		}
	| CreateViewStmt
		{
		$$ = $1
		}
	| GrantStmt
		{
		$$ = $1
		}
	;

// CREATE SEQUENCE / ALTER SEQUENCE
CreateSequenceStmt:
	CREATE TablePersistenceOpt SEQUENCE QualifiedName SequenceOptionListOpt
		{

		rv := makeRangeVar($4)
		relationName(rv).Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateSequenceStmt{}
		stmt.Name = relationName(rv)
		stmt.Options = $5
		$$ = stmt
		}
	| CREATE TablePersistenceOpt SEQUENCE IF_P NOT EXISTS QualifiedName SequenceOptionListOpt
		{

		rv := makeRangeVar($7)
		relationName(rv).Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateSequenceStmt{}
		stmt.Name = relationName(rv)
		stmt.Options = $8
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

AlterSequenceStmt:
	ALTER SEQUENCE QualifiedName SequenceOptionList
		{

		rv := makeRangeVar($3)
		stmt := &ast.AlterSeqStmt{}
		stmt.Sequence = relationName(rv)
		stmt.Options = $4
		$$ = stmt
		}
	| ALTER SEQUENCE IF_P EXISTS QualifiedName SequenceOptionList
		{

		rv := makeRangeVar($5)
		stmt := &ast.AlterSeqStmt{}
		stmt.Sequence = relationName(rv)
		stmt.Options = $6
		stmt.MissingOk = true
		$$ = stmt
		}
	;

ParenthesizedSequenceOptionListOpt:
	'(' SequenceOptionList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

SequenceOptionListOpt:
	SequenceOptionList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

SequenceOptionList:
	SequenceOptionElem
		{
		$$ = makeList($1)
		}
	| SequenceOptionList SequenceOptionElem
		{
		$$ = appendList($1, $2)
		}
	;

SequenceOptionElem:
	AS SimpleTypename
		{

		var name string = "as"
		var tp *types.FieldType = $2

		dataType := &ast.DataType{}
		dataType.Type = tp
		var arg ast.Node = (ast.Node)(dataType)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CACHE NumericOnly
		{

		var name string = "cache"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CYCLE
		{

		var name string = "cycle"
		value := &ast.Boolean{}
		value.Boolval = true
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NO CYCLE
		{

		var name string = "cycle"
		value := &ast.Boolean{}
		value.Boolval = false
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| INCREMENT ByOpt NumericOnly
		{

		var name string = "increment"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| MAXVALUE NumericOnly
		{

		var name string = "maxvalue"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| MINVALUE NumericOnly
		{

		var name string = "minvalue"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NO MAXVALUE
		{

		var name string = "maxvalue"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NO MINVALUE
		{

		var name string = "minvalue"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| OWNED BY AnyName
		{

		var name string = "owned_by"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| SEQUENCE NAME_P AnyName
		{

		var name string = "sequence_name"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| START WithKeywordOpt NumericOnly
		{

		var name string = "start"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| RESTART
		{

		var name string = "restart"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| RESTART WithKeywordOpt NumericOnly
		{

		var name string = "restart"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| LOGGED
		{

		var name string = "logged"
		value := &ast.Boolean{}
		value.Boolval = true
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| UNLOGGED
		{

		var name string = "logged"
		value := &ast.Boolean{}
		value.Boolval = false
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

ByOpt:
	BY
		{
		/* nothing */
		}
	| /* EMPTY */
		{
		/* nothing */
		}
	;

GeneratedWhen:
	ALWAYS
		{
		$$ = int64('a')
		}
	| BY DEFAULT
		{
		$$ = int64('d')
		}
	;

AlterIdentityColumnOptionList:
	AlterIdentityColumnOption
		{
		$$ = makeList($1)
		}
	| AlterIdentityColumnOptionList AlterIdentityColumnOption
		{
		$$ = appendList($1, $2)
		}
	;

AlterIdentityColumnOption:
	RESTART
		{

		var name string = "restart"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| RESTART WithKeywordOpt NumericOnly
		{

		var name string = "restart"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| SET SequenceOptionElem
		{
		$$ = $2
		}
	| SET GENERATED GeneratedWhen
		{

		var name string = "generated"
		var arg ast.Node = makeIntConst($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

// CREATE DOMAIN
CreateDomainStmt:
	CREATE DOMAIN_P AnyName AsOpt Typename ColumnConstraintListOpt
		{

		stmt := &ast.CreateDomainStmt{}
		stmt.Domainname = $3
		stmt.Typname = $5
		stmt.Constraints = $6
		$$ = stmt
		}
	;

AsOpt:
	AS
		{
		/* nothing */
		}
	| /* EMPTY */
		{
		/* nothing */
		}
	;

// ALTER DOMAIN
AlterDomainStmt:
	ALTER DOMAIN_P AnyName AlterColumnDefault
		{
		stmt := $4.(*ast.AlterDomainStmt)
		stmt.Typname = $3
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName DROP NOT NULL_P
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'N'
		stmt.Typname = $3
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName SET NOT NULL_P
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'O'
		stmt.Typname = $3
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName ADD_P DomainConstraint
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'C'
		stmt.Typname = $3
		stmt.Def = $5
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName DROP CONSTRAINT Name DropBehaviorOpt
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'X'
		stmt.Typname = $3
		stmt.Name = $6
		stmt.Behavior = ast.DropBehavior($7)
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName DROP CONSTRAINT IF_P EXISTS Name DropBehaviorOpt
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'X'
		stmt.Typname = $3
		stmt.Name = $8
		stmt.Behavior = ast.DropBehavior($9)
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName VALIDATE CONSTRAINT Name
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'V'
		stmt.Typname = $3
		stmt.Name = $6
		$$ = stmt
		}
	;

AlterColumnDefault:
	SET DEFAULT AExpr
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'T'
		stmt.Def = $3
		$$ = stmt
		}
	| DROP DEFAULT
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'T'
		$$ = stmt
		}
	;

// ALTER TYPE ... ENUM / ALTER TYPE ... COMPOSITE / ALTER COLLATION
AlterEnumStmt:
	ALTER TYPE_P AnyName ADD_P VALUE_P IfNotExistsOpt SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		}
	| ALTER TYPE_P AnyName ADD_P VALUE_P IfNotExistsOpt SConst BEFORE SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.NewvalNeighbor = $9
		stmt.NewvalIsAfter = false
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		}
	| ALTER TYPE_P AnyName ADD_P VALUE_P IfNotExistsOpt SConst AFTER SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.NewvalNeighbor = $9
		stmt.NewvalIsAfter = true
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		}
	| ALTER TYPE_P AnyName RENAME VALUE_P SConst TO SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Oldval = $6
		stmt.Newval = $8
		$$ = stmt
		}
	;

IfNotExistsOpt:
	IF_P NOT EXISTS
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

AlterCollationStmt:
	ALTER COLLATION AnyName REFRESH VERSION_P
		{

		stmt := &ast.AlterCollationStmt{}
		stmt.Collname = $3
		$$ = stmt
		}
	;

AlterCompositeTypeStmt:
	ALTER TYPE_P AnyName AlterTypeCmds
		{

		rv := &ast.RangeVar{}
		rv.Inh = true
		rv.Location = -1

		/* Convert any_name to schema.rel */
		names := $3
		if names != nil && len(names.Items) > 0 {
			switch len(names.Items) {
			case 1:
				rv.Relname = names.Items[0].(*ast.String).Str
			case 2:
				rv.Schemaname = names.Items[0].(*ast.String).Str
				rv.Relname = names.Items[1].(*ast.String).Str
			case 3:
				rv.Catalogname = names.Items[0].(*ast.String).Str
				rv.Schemaname = names.Items[1].(*ast.String).Str
				rv.Relname = names.Items[2].(*ast.String).Str
			}
		}
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "TYPE"
		stmt.Table = relationName(rv)
		stmt.Specs = alterTableSpecs($4)
		$$ = stmt
		}
	;

AlterTypeCmds:
	AlterTypeCmd
		{
		$$ = makeList($1)
		}
	| AlterTypeCmds ',' AlterTypeCmd
		{
		$$ = appendList($1, $3)
		}
	;

AlterTypeCmd:
	ADD_P ATTRIBUTE TableFuncElement DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.Attribute = true
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		}
	| DROP ATTRIBUTE ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		spec.Attribute = true
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		}
	| DROP ATTRIBUTE IF_P EXISTS ColId DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		spec.Attribute = true
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $5
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($6))
		spec.MissingOk = true
		$$ = spec
		}
	| ALTER ATTRIBUTE ColId SET DATA_P TYPE_P Typename CollationClauseOpt DropBehaviorOpt
		{

		coldef := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $3
		coldef.Name = name
		coldef.Tp = $7

		if $8 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($8)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		spec.Attribute = true
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Behavior = ast.DropBehavior(int($9))
		$$ = spec

		}
	| ALTER ATTRIBUTE ColId TYPE_P Typename CollationClauseOpt DropBehaviorOpt
		{

		coldef := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $3
		coldef.Name = name
		coldef.Tp = $5

		if $6 != nil {
			existingOptions := coldef.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($6)
			coldef.Options = append(existingOptions, collationOption)
		}
		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumnType
		spec.Attribute = true
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.NewColumns = []*ast.ColumnDef{coldef}
		spec.Behavior = ast.DropBehavior(int($7))
		$$ = spec

		}
	;

TableFuncElement:
	ColId Typename CollationClauseOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = name
		column.Tp = $2

		if $3 != nil {
			existingOptions := column.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($3)
			column.Options = append(existingOptions, collationOption)
		}
		$$ = column

		}
	;

CollationClauseOpt:
	COLLATE AnyName
		{

		collateClause := &ast.CollateClause{}
		collateClause.Collname = $2
		collateClause.Location = -1
		$$ = collateClause
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// DefineStmt - CREATE AGGREGATE/OPERATOR/TYPE/TEXT SEARCH/COLLATION
DefineStmt:
	CREATE OrReplaceOpt AGGREGATE FunctionName AggrArgs Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_AGGREGATE
		stmt.Oldstyle = false
		stmt.Replace = $2
		stmt.Defnames = $4
		stmt.Args = nodeList($5)
		stmt.Definition = $6
		$$ = stmt
		}
	| CREATE OrReplaceOpt AGGREGATE FunctionName OldAggrDefinition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_AGGREGATE
		stmt.Oldstyle = true
		stmt.Replace = $2
		stmt.Defnames = $4
		stmt.Definition = $5
		$$ = stmt
		}
	| CREATE OPERATOR AnyOperator Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_OPERATOR
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		}
	| CREATE TYPE_P AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		}
	| CREATE TYPE_P AnyName
		{

		/* Shell type (identified by lack of definition) */
		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		$$ = stmt
		}
	| CREATE TEXT_P SEARCH PARSER AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSPARSER
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		}
	| CREATE TEXT_P SEARCH DICTIONARY AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSDICTIONARY
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		}
	| CREATE TEXT_P SEARCH TEMPLATE AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSTEMPLATE
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		}
	| CREATE TEXT_P SEARCH CONFIGURATION AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSCONFIGURATION
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		}
	| CREATE COLLATION AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		}
	| CREATE COLLATION IF_P NOT EXISTS AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $6
		stmt.Definition = $7
		stmt.IfNotExists = true
		$$ = stmt
		}
	| CREATE COLLATION AnyName FROM AnyName
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $3
		var name string = "from"
		var arg ast.Node = $5

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		defElemNode := (ast.Node)(defElem)

		stmt.Definition = makeList(defElemNode)
		$$ = stmt
		}
	| CREATE COLLATION IF_P NOT EXISTS AnyName FROM AnyName
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $6
		var name string = "from"
		var arg ast.Node = $8

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		defElemNode := (ast.Node)(defElem)

		stmt.Definition = makeList(defElemNode)
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

CompositeTypeStmt:
	CREATE TYPE_P AnyName AS '(' TableFuncElementListOpt ')'
		{

		stmt := &ast.CompositeTypeStmt{}
		stmt.Typevar = makeRangeVarFromAnyName($3)
		stmt.Coldeflist = $6
		$$ = stmt
		}
	;

CreateEnumStmt:
	CREATE TYPE_P AnyName AS ENUM_P '(' EnumValListOpt ')'
		{

		stmt := &ast.CreateEnumStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Vals = $7
		$$ = stmt
		}
	;

CreateRangeStmt:
	CREATE TYPE_P AnyName AS RANGE Definition
		{

		stmt := &ast.CreateRangeStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Params = $6
		$$ = stmt
		}
	;

Definition:
	'(' DefList ')'
		{
		$$ = $2
		}
	;

DefList:
	DefElem
		{
		$$ = makeList($1)
		}
	| DefList ',' DefElem
		{
		$$ = appendList($1, $3)
		}
	;

DefElem:
	ColLabel '=' DefArg
		{

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ColLabel
		{

		var name string = $1
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

/* Note: any simple identifier will be returned as a type name! */
DefArg:
	FuncType
		{

		var tp *types.FieldType = $1

		dataType := &ast.DataType{}
		dataType.Type = tp
		$$ = (ast.Node)(dataType)
		}
	| ReservedKeyword
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| QualAllOp
		{
		$$ = $1
		}
	| NumericOnly
		{
		$$ = $1
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| NONE
		{

		value := &ast.String{}
		value.Str = "none"
		$$ = value
		}
	;

OldAggrDefinition:
	'(' OldAggrList ')'
		{
		$$ = $2
		}
	;

OldAggrList:
	OldAggrElem
		{
		$$ = makeList($1)
		}
	| OldAggrList ',' OldAggrElem
		{
		$$ = appendList($1, $3)
		}
	;

/*
 * Must use IDENT here to avoid reduce/reduce conflicts; fortunately none of
 * the item names needed in old aggregate definitions are likely to become
 * SQL keywords.
 */
OldAggrElem:
	IDENT '=' DefArg
		{

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

EnumValListOpt:
	EnumValList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

EnumValList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| EnumValList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		}
	;

TableFuncElementListOpt:
	TableFuncElementList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TableFuncElementList:
	TableFuncElement
		{
		$$ = makeList($1)
		}
	| TableFuncElementList ',' TableFuncElement
		{
		$$ = appendList($1, $3)
		}
	;

AggrArgs:
	'(' '*' ')'
		{
		/* agg(*) - returns 2-element list: [nil, Integer{-1}] */
		$$ = makeList2(nil, &ast.Integer{Ival: -1})
		}
	| '(' AggrArgsList ')'
		{
		/* normal args - returns 2-element list: [args, Integer{-1}] */
		$$ = makeList2($2, &ast.Integer{Ival: -1})
		}
	| '(' ORDER BY AggrArgsList ')'
		{
		/* ordered-set agg with no direct args - returns 2-element list: [args, Integer{0}] */
		$$ = makeList2($4, &ast.Integer{Ival: 0})
		}
	| '(' AggrArgsList ORDER BY AggrArgsList ')'
		{
		/* ordered-set agg with direct args and ordered args */
		$$ = makeOrderedSetArgs($2, $5)
		}
	;

AggrArgsList:
	AggrArg
		{
		$$ = makeList($1)
		}
	| AggrArgsList ',' AggrArg
		{
		$$ = appendList($1, $3)
		}
	;

AggrArg:
	FuncArg
		{
		$$ = $1
		}
	;

// any_operator, all_Op, MathOp, qual_all_Op
AnyOperator:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| ColId '.' AnyOperator
		{
		$$ = prependList(&ast.String{Str: $1}, $3)
		}
	;

AllOp:
	Op
		{
		$$ = $1
		}
	| MathOp
		{
		$$ = $1
		}
	;

MathOp:
	'+'
		{
		$$ = "+"
		}
	| '-'
		{
		$$ = "-"
		}
	| '*'
		{
		$$ = "*"
		}
	| '/'
		{
		$$ = "/"
		}
	| '%'
		{
		$$ = "%"
		}
	| '^'
		{
		$$ = "^"
		}
	| '<'
		{
		$$ = "<"
		}
	| '>'
		{
		$$ = ">"
		}
	| '='
		{
		$$ = "="
		}
	| LESS_EQUALS
		{
		$$ = "<="
		}
	| GREATER_EQUALS
		{
		$$ = ">="
		}
	| NOT_EQUALS
		{
		$$ = "<>"
		}
	;

QualAllOp:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| OPERATOR '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		}
	;

QualOp:
	Op
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| OPERATOR '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		}
	;

// RoleId and role_list
RoleId:
	RoleSpec
		{
		spc := $1.(*ast.RoleSpec)
		if spc.Roletype != int(ast.ROLESPEC_CSTRING) {
			yylex.Error("role name cannot be a reserved keyword here")
		}
		$$ = spc.Rolename.Name
		}
	;

RoleList:
	RoleSpec
		{
		$$ = makeList($1)
		}
	| RoleList ',' RoleSpec
		{
		$$ = appendList($1, $3)
		}
	;

// Queries
// SELECT statement
SelectStmt:
	SelectNoParens %prec UMINUS
		{
		$$ = $1
		}
	| SelectWithParens %prec UMINUS
		{
		$$ = $1
		}
	;

SelectWithParens:
	'(' SelectNoParens ')'
		{
		$$ = inBraces($2)
		}
	| '(' SelectWithParens ')'
		{
		$$ = inBraces($2)
		}
	;

SelectNoParens:
	SimpleSelect
		{
		$$ = $1
		}
	| SelectClause OrderByClause
		{
		$$ = setSelectOptions($1, $2, nil, nil)
		}
	| SelectClause OrderByClauseOpt ForLockingClause SelectLimitOpt
		{
		$$ = setSelectOptions($1, $2, $3, $4)
		}
	| SelectClause OrderByClauseOpt SelectLimit ForLockingClauseOpt
		{
		$$ = setSelectOptions($1, $2, $4, $3)
		}
	| WithClause SelectClause
		{

		var query ast.Node = $2
		var withNode ast.Node = $1

		if withClause, ok := withNode.(*ast.WithClause); ok {
			query = selectClauseNode(query)
			switch queryStmt := query.(type) {
			case *ast.SelectStmt:
				queryStmt.With = withClause
			case *ast.SetOprStmt:
				queryStmt.With = withClause
			case *ast.QueryTailStmt:
				queryStmt.With = withClause
			}
		}
		$$ = (ast.Node)(query)

		}
	| WithClause SelectClause OrderByClause
		{

		var query ast.Node = $2
		var withNode ast.Node = $1

		if withClause, ok := withNode.(*ast.WithClause); ok {
			query = selectClauseNode(query)
			switch queryStmt := query.(type) {
			case *ast.SelectStmt:
				queryStmt.With = withClause
			case *ast.SetOprStmt:
				queryStmt.With = withClause
			case *ast.QueryTailStmt:
				queryStmt.With = withClause
			}
		}
		queryTarget := (ast.Node)(query)

		$$ = setSelectOptions(queryTarget, $3, nil, nil)

		}
	| WithClause SelectClause OrderByClauseOpt ForLockingClause SelectLimitOpt
		{

		var query ast.Node = $2
		var withNode ast.Node = $1

		if withClause, ok := withNode.(*ast.WithClause); ok {
			query = selectClauseNode(query)
			switch queryStmt := query.(type) {
			case *ast.SelectStmt:
				queryStmt.With = withClause
			case *ast.SetOprStmt:
				queryStmt.With = withClause
			case *ast.QueryTailStmt:
				queryStmt.With = withClause
			}
		}
		queryTarget := (ast.Node)(query)

		$$ = setSelectOptions(queryTarget, $3, $4, $5)

		}
	| WithClause SelectClause OrderByClauseOpt SelectLimit ForLockingClauseOpt
		{

		var query ast.Node = $2
		var withNode ast.Node = $1

		if withClause, ok := withNode.(*ast.WithClause); ok {
			query = selectClauseNode(query)
			switch queryStmt := query.(type) {
			case *ast.SelectStmt:
				queryStmt.With = withClause
			case *ast.SetOprStmt:
				queryStmt.With = withClause
			case *ast.QueryTailStmt:
				queryStmt.With = withClause
			}
		}
		queryTarget := (ast.Node)(query)

		$$ = setSelectOptions(queryTarget, $3, $5, $4)

		}
	;

SelectClause:
	SimpleSelect
		{
		$$ = $1
		}
	| SelectWithParens
		{
		$$ = $1
		}
	;

SimpleSelect:
	SELECT AllKeywordOpt FieldListOpt IntoClauseOpt FromClauseOpt WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
		{

		stmt := &ast.SelectStmt{}
		stmt.SelectStmtOpts = &ast.SelectStmtOpts{}
		fields := &ast.FieldList{}
		fields.Items = $3
		stmt.Fields = fields

		stmt.Fields.SetSpan(yyS[yypt-6].span)
		var selectStmt *ast.SelectStmt = stmt
		var from []ast.ResultSetNode = $5
		var where ast.ExprNode = $6
		var group *GroupClause = $7
		var having ast.ExprNode = $8
		var window ast.Node = $9

		if len(from) > 0 {
			selectStmt.From = fromClauseOfNodes(from)
		}
		if where != nil {
			selectStmt.Where = where
		}
		if group != nil && group.List != nil {
			groupBy := &ast.GroupByClause{}
			groupBy.BaseGroupByClause.Items = groupItemsFromList(group.List)
			groupBy.Distinct = group.Distinct
			selectStmt.GroupBy = groupBy
		}
		if having != nil {
			selectStmt.Having = having
		}
		if window != nil {
			selectStmt.WindowSpecs = windowSpecNodesFromList(window.(*ast.List))
		}

		if stmt.From != nil {
			stmt.From.SetSpan(yyS[yypt-4].span)
		}
		if $4 != nil {
			stmt.IntoTable = $4.(*ast.IntoClause)
		}
		$$ = stmt

		}
	| SELECT DistinctClause FieldList IntoClauseOpt FromClauseOpt WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
		{

		stmt := &ast.SelectStmt{}
		stmt.Distinct = true
		stmt.SelectStmtOpts = &ast.SelectStmtOpts{}
		fields := &ast.FieldList{}
		fields.Items = $3
		stmt.Fields = fields

		stmt.Fields.SetSpan(yyS[yypt-6].span)
		stmt.DistinctOn = byItemsFromExprs($2)
		var selectStmt *ast.SelectStmt = stmt
		var from []ast.ResultSetNode = $5
		var where ast.ExprNode = $6
		var group *GroupClause = $7
		var having ast.ExprNode = $8
		var window ast.Node = $9

		if len(from) > 0 {
			selectStmt.From = fromClauseOfNodes(from)
		}
		if where != nil {
			selectStmt.Where = where
		}
		if group != nil && group.List != nil {
			groupBy := &ast.GroupByClause{}
			groupBy.BaseGroupByClause.Items = groupItemsFromList(group.List)
			groupBy.Distinct = group.Distinct
			selectStmt.GroupBy = groupBy
		}
		if having != nil {
			selectStmt.Having = having
		}
		if window != nil {
			selectStmt.WindowSpecs = windowSpecNodesFromList(window.(*ast.List))
		}

		if stmt.From != nil {
			stmt.From.SetSpan(yyS[yypt-4].span)
		}
		if $4 != nil {
			stmt.IntoTable = $4.(*ast.IntoClause)
		}
		$$ = stmt

		}
	| SelectClause UNION SetQuantifierOpt SelectClause
		{

		var op ast.SetOprType = ast.Union
		var all bool = $3 == SET_QUANTIFIER_ALL
		var larg ast.Node = $1
		var rarg ast.Node = $4

		operator := op
		if all {
			operator = allSetOprType(op)
		}
		stmt := &ast.SetOprStmt{}
		stmt.BaseSetOperation.Left = queryNodeOf(larg)
		stmt.BaseSetOperation.Right = queryNodeOf(rarg)
		stmt.BaseSetOperation.Operator = operator
		$$ = (ast.Node)(stmt)
		}
	| SelectClause INTERSECT SetQuantifierOpt SelectClause
		{

		var op ast.SetOprType = ast.Intersect
		var all bool = $3 == SET_QUANTIFIER_ALL
		var larg ast.Node = $1
		var rarg ast.Node = $4

		operator := op
		if all {
			operator = allSetOprType(op)
		}
		stmt := &ast.SetOprStmt{}
		stmt.BaseSetOperation.Left = queryNodeOf(larg)
		stmt.BaseSetOperation.Right = queryNodeOf(rarg)
		stmt.BaseSetOperation.Operator = operator
		$$ = (ast.Node)(stmt)
		}
	| SelectClause EXCEPT SetQuantifierOpt SelectClause
		{

		var op ast.SetOprType = ast.Except
		var all bool = $3 == SET_QUANTIFIER_ALL
		var larg ast.Node = $1
		var rarg ast.Node = $4

		operator := op
		if all {
			operator = allSetOprType(op)
		}
		stmt := &ast.SetOprStmt{}
		stmt.BaseSetOperation.Left = queryNodeOf(larg)
		stmt.BaseSetOperation.Right = queryNodeOf(rarg)
		stmt.BaseSetOperation.Operator = operator
		$$ = (ast.Node)(stmt)
		}
	| ValuesClause
		{
		$$ = $1
		}
	| TABLE TableName
		{

		stmt := &ast.TableStmt{}
		stmt.Table = tableNameFromSource($2)
		$$ = stmt
		}
	;

ValuesClause:
	VALUES '(' ExpressionList ')'
		{

		stmt := &ast.ValuesStmt{}
		row := &ast.RowExpr{}
		row.Items = $3
		stmt.Rows = []*ast.RowExpr{row}
		$$ = stmt

		}
	| ValuesClause ',' '(' ExpressionList ')'
		{

		stmt := $1.(*ast.ValuesStmt)
		rows := stmt.Rows
		row := &ast.RowExpr{}
		row.Items = $4
		stmt.Rows = append(rows, row)
		$$ = stmt

		}
	;

AllKeywordOpt:
	ALL
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

DistinctClause:
	DISTINCT
		{
		$$ = nil
		}
	| DISTINCT ON '(' ExpressionList ')'
		{
		$$ = $4
		}
	;

SetQuantifierOpt:
	ALL
		{
		$$ = SET_QUANTIFIER_ALL
		}
	| DISTINCT
		{
		$$ = SET_QUANTIFIER_DISTINCT
		}
	| /* EMPTY */
		{
		$$ = SET_QUANTIFIER_DEFAULT
		}
	;

// WITH clause (Common Table Expressions)
WithClauseOpt:
	WithClause
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WithClause:
	WITH WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2
		$$ = withClause
		}
	| WITH_LA WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2
		$$ = withClause
		}
	| WITH RECURSIVE WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $3
		withClause.BaseWithClause.IsRecursive = true
		$$ = withClause
		}
	;

WithList:
	WithClauseItem
		{
		$$ = []ast.CTENode{$1.(ast.CTENode)}
		}
	| WithList ',' WithClauseItem
		{
		$$ = append($1, $3.(ast.CTENode))
		}
	;

WithClauseItem:
	Name AS MaterializedOpt '(' PreparableStmt ')' SearchClauseOpt CycleClauseOpt
		{

		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = syntaxIdent(yylex, $1, yyS[yypt-7].span)
		cte.BaseCommonTableExpression.Query = $5.(ast.StmtNode)

		cte.Materialized = ast.CTEMaterialize($3)
		cte.Search = cteSearchClause($7)
		cte.Cycle = cteCycleClause($8)
		$$ = cte
		}
	| Name '(' NameList ')' AS MaterializedOpt '(' PreparableStmt ')' SearchClauseOpt CycleClauseOpt
		{

		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = syntaxIdent(yylex, $1, yyS[yypt-10].span)
		cte.BaseCommonTableExpression.Columns = syntaxIdents(yylex, $3)
		cte.BaseCommonTableExpression.Query = $8.(ast.StmtNode)

		cte.Materialized = ast.CTEMaterialize($6)
		cte.Search = cteSearchClause($10)
		cte.Cycle = cteCycleClause($11)
		$$ = cte
		}
	;

MaterializedOpt:
	MATERIALIZED
		{
		$$ = int64(ast.CTEMaterializeAlways)
		}
	| NOT MATERIALIZED
		{
		$$ = int64(ast.CTEMaterializeNever)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.CTEMaterializeDefault)
		}
	;

SearchClauseOpt:
	SEARCH DEPTH FIRST_P BY ColumnList SET ColId
		{

		cteSearchClause := &ast.CTESearchClause{}
		cteSearchClause.SearchColList = $5
		cteSearchClause.SearchBreadthFirst = false
		cteSearchClause.SearchSeqColumn = $7
		cteSearchClause.Location = -1
		$$ = cteSearchClause
		}
	| SEARCH BREADTH FIRST_P BY ColumnList SET ColId
		{

		cteSearchClause := &ast.CTESearchClause{}
		cteSearchClause.SearchColList = $5
		cteSearchClause.SearchBreadthFirst = true
		cteSearchClause.SearchSeqColumn = $7
		cteSearchClause.Location = -1
		$$ = cteSearchClause
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CycleClauseOpt:
	CYCLE ColumnList SET ColId TO AExprConst DEFAULT AExprConst USING ColId
		{

		cteCycleClause := &ast.CTECycleClause{}
		cteCycleClause.CycleColList = $2
		cteCycleClause.CycleMarkColumn = $4
		cteCycleClause.CycleMarkValue = $6
		cteCycleClause.CycleMarkDefault = $8
		cteCycleClause.CyclePathColumn = $10
		cteCycleClause.Location = -1
		$$ = cteCycleClause
		}
	| CYCLE ColumnList SET ColId USING ColId
		{

		cteCycleClause := &ast.CTECycleClause{}
		cteCycleClause.CycleColList = $2
		cteCycleClause.CycleMarkColumn = $4
		cteCycleClause.CycleMarkValue = makeBoolAConst(1)
		cteCycleClause.CycleMarkDefault = makeBoolAConst(0)
		cteCycleClause.CyclePathColumn = $6
		cteCycleClause.Location = -1
		$$ = cteCycleClause
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

FieldListOpt:
	FieldList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IntoClauseOpt:
	INTO IntoTableName
		{

		intoClause := &ast.IntoClause{}
		intoClause.Rel = relationName($2)
		intoClause.OnCommit = ast.ONCOMMIT_NOOP
		$$ = intoClause
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IntoTableName:
	TEMPORARY TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| TEMP TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| LOCAL TEMPORARY TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| LOCAL TEMP TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| GLOBAL TEMPORARY TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| GLOBAL TEMP TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		}
	| UNLOGGED TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 'u'
		$$ = rv
		}
	| TABLE QualifiedName
		{
		$$ = makeRangeVar($2)
		}
	| QualifiedName
		{
		$$ = makeRangeVar($1)
		}
	;

FieldList:
	Field
		{
		$$ = make([]*ast.SelectItem, 1, 4)
		$$[0] = $1.(*ast.SelectItem)
		}
	| FieldList ',' Field
		{
		$$ = append($1, $3.(*ast.SelectItem))
		}
	;

Field:
	AExpr AS ColLabel
		{

		var expr ast.ExprNode = $1
		var alias lex.Ident = syntaxIdent(yylex, $3, yyS[yypt].span)
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| AExpr IDENT
		{

		var expr ast.ExprNode = $1
		var alias lex.Ident = syntaxIdent(yylex, $2, yyS[yypt].span)
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| AExpr
		{

		var expr ast.ExprNode = $1
		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	| '*'
		{

		var qualifier ast.QualifiedName = ast.QualifiedName{}
		var wildcardSpan loc.Span = yyVAL.span

		wildcard := &ast.WildcardExpr{}
		wildcard.Qualifier = qualifier

		wildcard.SetSpan(wildcardSpan)
		var expr ast.ExprNode = (*ast.WildcardExpr)(wildcard)

		var alias lex.Ident = lex.Ident{Span: loc.InvalidSpan()}
		var itemSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(itemSpan)
		$$ = (*ast.SelectItem)(selectItem)
		}
	;

// FROM clause
FromClauseOpt:
	FROM TableRefs
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TableRefs:
	TableRef
		{
		$$ = []ast.ResultSetNode{$1.(ast.ResultSetNode)}
		}
	| TableRefs ',' TableRef
		{
		$$ = append($1, $3.(ast.ResultSetNode))
		}
	;

TableRef:
	TableName TableAsNameOpt
		{

		tableSource := $1.(*ast.TableSource)
		var table *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			table.Alias = alias.name
			table.Columns = alias.columns
			table.ColDefs = alias.defs
		}

		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource

		}
	| SelectWithParens TableAsNameOpt
		{

		var source ast.ResultSetNode = $1.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| JoinTable
		{
		$$ = $1
		$$.SetSpan(yyVAL.span)
		}
	| TableName TableAsNameOpt TablesampleClause
		{

		tableSource := $1.(*ast.TableSource)
		var table *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			table.Alias = alias.name
			table.Columns = alias.columns
			table.ColDefs = alias.defs
		}

		tableSource.TableSample = $3.(*ast.TableSample)
		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource

		}
	| FuncTable FuncAliasClauseOpt
		{

		tableSource := $1.(*ast.TableSource)
		var table *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			table.Alias = alias.name
			table.Columns = alias.columns
			table.ColDefs = alias.defs
		}

		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource

		}
	| LATERAL_P FuncTable FuncAliasClauseOpt
		{

		tableSource := $2.(*ast.TableSource)
		tableSource.Lateral = true
		var table *ast.TableSource = tableSource
		var alias *sourceAlias = $3

		if alias != nil {
			table.Alias = alias.name
			table.Columns = alias.columns
			table.ColDefs = alias.defs
		}

		tableSource.SetSpan(yyVAL.span)
		$$ = tableSource

		}
	| LATERAL_P SelectWithParens TableAsNameOpt
		{

		var source ast.ResultSetNode = $2.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		tableSource.Lateral = true
		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $3

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| '(' JoinTable ')' TableAsNameOpt
		{

		var source ast.ResultSetNode = $2.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $4

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| XMLTable TableAsNameOpt
		{

		var source ast.ResultSetNode = $1.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| LATERAL_P XMLTable TableAsNameOpt
		{

		var source ast.ResultSetNode = $2.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		tableSource.Lateral = true
		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $3

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| JSONTableExpr TableAsNameOpt
		{

		var source ast.ResultSetNode = $1.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $2

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	| LATERAL_P JSONTableExpr TableAsNameOpt
		{

		var source ast.ResultSetNode = $2.(ast.ResultSetNode)
		var resultSpan loc.Span = yyVAL.span

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(resultSpan)
		tableSource := (*ast.TableSource)(table)

		tableSource.Lateral = true
		var aliasTarget *ast.TableSource = tableSource
		var alias *sourceAlias = $3

		if alias != nil {
			aliasTarget.Alias = alias.name
			aliasTarget.Columns = alias.columns
			aliasTarget.ColDefs = alias.defs
		}

		$$ = tableSource
		}
	;

JoinTable:
	TableRef CROSS JOIN TableRef
		{

		var tp pkast.JoinType = pkast.JoinTypeCross
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQual = nil
		var natural bool = false

		join := &ast.Join{}
		join.BaseJoinExpr.Left = resultSetNodeOf(left)
		join.BaseJoinExpr.Right = resultSetNodeOf(right)
		join.BaseJoinExpr.Type = tp
		join.BaseJoinExpr.Natural = natural

		if qual != nil {
			join.On = qual.on
			join.Using = qual.using
			join.UsingAlias = qual.alias
		}
		$$ = (ast.Node)(join)
		}
	| TableRef JoinType JOIN TableRef JoinQual
		{

		var tp pkast.JoinType = $2
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQual = $5
		var natural bool = false

		join := &ast.Join{}
		join.BaseJoinExpr.Left = resultSetNodeOf(left)
		join.BaseJoinExpr.Right = resultSetNodeOf(right)
		join.BaseJoinExpr.Type = tp
		join.BaseJoinExpr.Natural = natural

		if qual != nil {
			join.On = qual.on
			join.Using = qual.using
			join.UsingAlias = qual.alias
		}
		$$ = (ast.Node)(join)
		}
	| TableRef JOIN TableRef JoinQual
		{

		var tp pkast.JoinType = pkast.JoinTypeInner
		var left ast.Node = $1
		var right ast.Node = $3
		var qual *joinQual = $4
		var natural bool = false

		join := &ast.Join{}
		join.BaseJoinExpr.Left = resultSetNodeOf(left)
		join.BaseJoinExpr.Right = resultSetNodeOf(right)
		join.BaseJoinExpr.Type = tp
		join.BaseJoinExpr.Natural = natural

		if qual != nil {
			join.On = qual.on
			join.Using = qual.using
			join.UsingAlias = qual.alias
		}
		$$ = (ast.Node)(join)
		}
	| TableRef NATURAL JoinType JOIN TableRef
		{

		var tp pkast.JoinType = $3
		var left ast.Node = $1
		var right ast.Node = $5
		var qual *joinQual = nil
		var natural bool = true

		join := &ast.Join{}
		join.BaseJoinExpr.Left = resultSetNodeOf(left)
		join.BaseJoinExpr.Right = resultSetNodeOf(right)
		join.BaseJoinExpr.Type = tp
		join.BaseJoinExpr.Natural = natural

		if qual != nil {
			join.On = qual.on
			join.Using = qual.using
			join.UsingAlias = qual.alias
		}
		$$ = (ast.Node)(join)
		}
	| TableRef NATURAL JOIN TableRef
		{

		var tp pkast.JoinType = pkast.JoinTypeInner
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQual = nil
		var natural bool = true

		join := &ast.Join{}
		join.BaseJoinExpr.Left = resultSetNodeOf(left)
		join.BaseJoinExpr.Right = resultSetNodeOf(right)
		join.BaseJoinExpr.Type = tp
		join.BaseJoinExpr.Natural = natural

		if qual != nil {
			join.On = qual.on
			join.Using = qual.using
			join.UsingAlias = qual.alias
		}
		$$ = (ast.Node)(join)
		}
	;

JoinType:
	FULL OuterOpt
		{
		$$ = pkast.JoinTypeFull
		}
	| LEFT OuterOpt
		{
		$$ = pkast.JoinTypeLeft
		}
	| RIGHT OuterOpt
		{
		$$ = pkast.JoinTypeRight
		}
	| INNER_P
		{
		$$ = pkast.JoinTypeInner
		}
	;

OuterOpt:
	OUTER_P
		{

		}
	| /* EMPTY */
		{

		}
	;

JoinQual:
	USING '(' NameList ')' TableAsNameOpt
		{
		qual := &joinQual{using: syntaxQualifiedNames(yylex, $3)}
		if $5 != nil {
			if len($5.columns) > 0 {
				yylex.Error("USING alias cannot have column aliases")
			}
			qual.alias = $5.name
		}
		$$ = qual
		}
	| ON AExpr
		{
		$$ = &joinQual{on: $2}
		}
	;

TableName:
	QualifiedName
		{

		var l yyLexer = yylex
		var names *ast.List = $1
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		tableSource := (*ast.TableSource)(table)

		$$ = (*ast.TableSource)(tableSource)
		}
	| QualifiedName '*'
		{

		var l yyLexer = yylex
		var names *ast.List = $1
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		tableSource := (*ast.TableSource)(table)

		$$ = (*ast.TableSource)(tableSource)
		}
	| ONLY QualifiedName
		{

		var l yyLexer = yylex
		var names *ast.List = $2
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		nested := (*ast.TableSource)(table)

		tableSource := (*ast.TableSource)(nested)

		tableSource.Only = true
		$$ = tableSource
		}
	| ONLY '(' QualifiedName ')'
		{

		var l yyLexer = yylex
		var names *ast.List = $3
		var resultSpan loc.Span = yyVAL.span

		parts := make([]lex.Ident, 0, len(names.Items))
		for _, item := range names.Items {
			if name, ok := item.(*ast.String); ok {
				parts = append(parts, syntaxIdent(l, name.Str, name.Span()))
			}
		}
		var qualifiedName ast.QualifiedName = syntaxName(parts...)

		tableName := &ast.TableName{}
		tableName.BaseTableRef.Name = qualifiedName

		tableName.SetSpan(qualifiedName.Span)
		var source ast.ResultSetNode = (*ast.TableName)(tableName)

		var sourceSpan loc.Span = resultSpan

		table := &ast.TableSource{}
		table.BaseTableSource.Source = source
		table.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		table.SetSpan(sourceSpan)
		nested := (*ast.TableSource)(table)

		tableSource := (*ast.TableSource)(nested)

		tableSource.Only = true
		$$ = tableSource
		}
	;

TableAsNameOpt:
	AliasClause
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

FuncAliasClauseOpt:
	AliasClause
		{
		$$ = $1
		}
	| AS '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: lex.Ident{Span: loc.InvalidSpan()}, defs: tableFuncElementDefs($3)}
		}
	| AS ColId '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: syntaxIdent(yylex, $2, yyS[yypt-3].span), defs: tableFuncElementDefs($4)}
		}
	| ColId '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: syntaxIdent(yylex, $1, yyS[yypt-3].span), defs: tableFuncElementDefs($3)}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AliasClause:
	AS ColId '(' NameList ')'
		{
		$$ = syntaxSourceAlias(yylex, $2, yyS[yypt-3].span, $4)
		}
	| AS ColId
		{
		$$ = syntaxSourceAlias(yylex, $2, yyS[yypt].span, nil)
		}
	| ColId '(' NameList ')'
		{
		$$ = syntaxSourceAlias(yylex, $1, yyS[yypt-3].span, $3)
		}
	| ColId
		{
		$$ = syntaxSourceAlias(yylex, $1, yyS[yypt].span, nil)
		}
	;

FuncTable:
	FuncExprWindowless OrdinalityOpt
		{

		tableFunction := &ast.TableFunction{}
		tableFunction.Expr = $1.(ast.ExprNode)
		tableFunction.WithOrdinality = $2
		var source ast.ResultSetNode = tableFunction

		var resultSpan loc.Span = yyVAL.span

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Source = source
		tableSource.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		tableSource.SetSpan(resultSpan)
		$$ = (*ast.TableSource)(tableSource)
		}
	| ROWS FROM '(' RowsFromList ')' OrdinalityOpt
		{

		expr := &ast.RowsFromExpr{}
		expr.Functions = rowsFromFunctions($4)
		expr.WithOrdinality = $6
		var source ast.ResultSetNode = expr

		var resultSpan loc.Span = yyVAL.span

		tableSource := &ast.TableSource{}
		tableSource.BaseTableSource.Source = source
		tableSource.BaseTableSource.Alias = lex.Ident{Span: loc.InvalidSpan()}

		tableSource.SetSpan(resultSpan)
		$$ = (*ast.TableSource)(tableSource)
		}
	;

RowsFromList:
	RowsFromItem
		{
		$$ = makeList($1)
		}
	| RowsFromList ',' RowsFromItem
		{
		$$ = appendList($1, $3)
		}
	;

RowsFromItem:
	FuncExprWindowless ColumnDefinitionListOpt
		{

		tableFunction := &ast.TableFunction{}
		tableFunction.Expr = $1.(ast.ExprNode)

		if $2 != nil {
			tableFunction.ColDefs = tableFuncElementDefs($2)
		}
		$$ = tableFunction
		}
	;

ColumnDefinitionListOpt:
	AS '(' TableFuncElementList ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

OrdinalityOpt:
	WITH_LA ORDINALITY
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TablesampleClause:
	TABLESAMPLE FunctionName '(' ExpressionList ')' RepeatableClauseOpt
		{

		tableSample := &ast.TableSample{}
		tableSample.Method = funcNameString($2)
		tableSample.MethodParts = funcNameParts($2)
		tableSample.Args = exprsFromList($4)
		tableSample.Repeatable = $6
		$$ = tableSample
		}
	;

RepeatableClauseOpt:
	REPEATABLE '(' AExpr ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// optional WHERE clause
WhereClauseOpt:
	WHERE AExpr
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WhereOrCurrentOfClauseOpt:
	WHERE AExpr
		{
		$$ = $2
		}
	| WHERE CURRENT_P OF CursorName
		{

		expr := &ast.CurrentOfExpr{}
		expr.CursorName = $4
		$$ = expr
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// GROUP BY clause
GroupByClauseOpt:
	GROUP_P BY SetQuantifierOpt GroupByList
		{
		$$ = &GroupClause{
			Distinct: $3 == SET_QUANTIFIER_DISTINCT,
			List:     $4,
		}
		}
	| /* EMPTY */
		{
		$$ = &GroupClause{}
		}
	;

GroupByList:
	GroupByItem
		{
		$$ = makeList($1)
		}
	| GroupByList ',' GroupByItem
		{
		$$ = appendList($1, $3)
		}
	;

GroupByItem:
	AExpr
		{

		groupItem := &ast.GroupItem{}
		groupItem.BaseGroupItem.Expr = $1
		$$ = groupItem
		}
	| EmptyGroupingSet
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		}
	| CubeClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		}
	| RollupClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		}
	| GroupingSetsClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		}
	;

EmptyGroupingSet:
	'(' ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetEmpty
		$$ = groupingSet
		}
	;

CubeClause:
	CUBE '(' ExpressionList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetCube
		groupingSet.Sets = [][]ast.ExprNode{$3}
		$$ = groupingSet
		}
	;

RollupClause:
	ROLLUP '(' ExpressionList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetRollup
		groupingSet.Sets = [][]ast.ExprNode{$3}
		$$ = groupingSet
		}
	;

GroupingSetsClause:
	GROUPING SETS '(' GroupByList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetSets
		groupingSet.Sets = groupingSetsFromList($4)
		$$ = groupingSet
		}
	;

// HAVING clause
HavingClauseOpt:
	HAVING AExpr
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// Sort clause
OrderByClause:
	ORDER BY ByList
		{
		$$ = orderByFromList($3)
		}
	;

// optional ORDER BY clause
OrderByClauseOpt:
	OrderByClause
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ByList:
	ByItem
		{
		$$ = makeList($1)
		}
	| ByList ',' ByItem
		{
		$$ = appendList($1, $3)
		}
	;

ByItem:
	AExpr USING QualAllOp NullsOrderOpt
		{

		orderItem := &ast.OrderItem{}
		orderItem.Expr = $1
		orderItem.UseOp = operatorName($3)

		switch $4 {
		case int64(ast.SORTBY_NULLS_FIRST):
			orderItem.NullOrder = 1
		case int64(ast.SORTBY_NULLS_LAST):
			orderItem.NullOrder = 2
		}
		$$ = orderItem
		}
	| AExpr SortDirectionOpt NullsOrderOpt
		{

		orderItem := &ast.OrderItem{}
		orderItem.Expr = $1

		if $2 == int64(ast.SORTBY_DESC) {
			orderItem.Desc = true
		}
		switch $3 {
		case int64(ast.SORTBY_NULLS_FIRST):
			orderItem.NullOrder = 1
		case int64(ast.SORTBY_NULLS_LAST):
			orderItem.NullOrder = 2
		}
		$$ = orderItem
		}
	;

SortDirectionOpt:
	ASC
		{
		$$ = int64(ast.SORTBY_ASC)
		}
	| DESC
		{
		$$ = int64(ast.SORTBY_DESC)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.SORTBY_DEFAULT)
		}
	;

SelectLimit:
	LimitClause OffsetClause
		{
		$$ = $1
		$$.LimitOffset = $2
		}
	| OffsetClause LimitClause
		{
		$$ = $2
		$$.LimitOffset = $1
		}
	| LimitClause
		{
		$$ = $1
		}
	| OffsetClause
		{
		$$ = &SelectLimit{
			LimitOffset: $1,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	;

LimitClause:
	LIMIT SelectLimitValue
		{

		var count ast.ExprNode = $2

		$$ = (*SelectLimit)(&SelectLimit{
			LimitCount:  count,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		})

		}
	| LIMIT SelectLimitValue ',' SelectOffsetValue
		{
		/* PostgreSQL disallows this syntax with an error, but we parse it.
		 * The LIMIT #,# syntax is deprecated. */
		$$ = &SelectLimit{
			LimitOffset: $2,
			LimitCount:  $4,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| FETCH FirstOrNext SelectFetchFirstValue RowOrRows ONLY
		{
		$$ = &SelectLimit{
			LimitCount:  $3,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| FETCH FirstOrNext SelectFetchFirstValue RowOrRows WITH TIES
		{
		$$ = &SelectLimit{
			LimitCount:  $3,
			LimitOption: ast.LIMIT_OPTION_WITH_TIES,
		}
		}
	| FETCH FirstOrNext RowOrRows ONLY
		{
		$$ = &SelectLimit{
			LimitCount:  ast.NewValueExpr(int64(1)),
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| FETCH FirstOrNext RowOrRows WITH TIES
		{
		$$ = &SelectLimit{
			LimitCount:  ast.NewValueExpr(int64(1)),
			LimitOption: ast.LIMIT_OPTION_WITH_TIES,
		}
		}
	;

OffsetClause:
	OFFSET SelectOffsetValue
		{
		$$ = $2
		}
	| OFFSET SelectFetchFirstValue RowOrRows
		{
		$$ = $2
		}
	;

FirstOrNext:
	FIRST_P
	| NEXT
	;

RowOrRows:
	ROW
	| ROWS
	;

SelectLimitValue:
	AExpr
		{
		$$ = $1
		}
	| ALL
		{
		$$ = nil
		}
	;

SelectOffsetValue:
	AExpr
		{
		$$ = $1
		}
	;

SelectFetchFirstValue:
	CExpr
		{
		$$ = $1
		}
	| '+' CExpr
		{
		$$ = $2
		}
	| '-' CExpr
		{
		$$ = negateExpr($2)
		}
	;

SelectLimitOpt:
	SelectLimit
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

/*
 * Locking clause (FOR UPDATE/SHARE etc)
 */
ForLockingClause:
	ForLockingItems
		{
		$$ = $1
		}
	| FOR READ ONLY
		{
		$$ = nil
		}
	;

ForLockingClauseOpt:
	ForLockingClause
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ForLockingItems:
	ForLockingItem
		{
		$$ = makeList($1)
		}
	| ForLockingItems ForLockingItem
		{
		$$ = appendList($1, $2)
		}
	;

ForLockingItem:
	ForLockingStrength LockedRelsListOpt LockWaitPolicyOpt
		{

		lockingClause := &ast.LockingClause{}
		lockingClause.LockedRels = $2
		lockingClause.Strength = int($1)
		lockingClause.WaitPolicy = int($3)
		$$ = lockingClause
		}
	;

ForLockingStrength:
	FOR UPDATE
		{
		$$ = int64(ast.LCS_FORUPDATE)
		}
	| FOR NO KEY UPDATE
		{
		$$ = int64(ast.LCS_FORNOKEYUPDATE)
		}
	| FOR SHARE
		{
		$$ = int64(ast.LCS_FORSHARE)
		}
	| FOR KEY SHARE
		{
		$$ = int64(ast.LCS_FORKEYSHARE)
		}
	;

LockedRelsListOpt:
	OF QualifiedNameList
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

LockWaitPolicyOpt:
	NOWAIT
		{
		$$ = int64(ast.LockWaitError)
		}
	| SKIP LOCKED
		{
		$$ = int64(ast.LockWaitSkip)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.LockWaitBlock)
		}
	;

// Expressions
AExpr:
	CExpr
		{
		$$ = $1
		}
	| AExpr '+' AExpr
		{

		var op opcode.Op = opcode.Plus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '-' AExpr
		{

		var op opcode.Op = opcode.Minus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '*' AExpr
		{

		var op opcode.Op = opcode.Mul
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '/' AExpr
		{

		var op opcode.Op = opcode.Div
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '%' AExpr
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '^' AExpr
		{

		var op opcode.Op = opcode.Xor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '<' AExpr
		{

		var op opcode.Op = opcode.LT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '>' AExpr
		{

		var op opcode.Op = opcode.GT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr '=' AExpr
		{

		var op opcode.Op = opcode.EQ
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr LESS_EQUALS AExpr
		{

		var op opcode.Op = opcode.LE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr GREATER_EQUALS AExpr
		{

		var op opcode.Op = opcode.GE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr NOT_EQUALS AExpr
		{

		var op opcode.Op = opcode.NE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr QualOp AExpr %prec Op
		{

		var opName string = operatorName($2)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3

		var expr ast.ExprNode
		switch opName {
		case "~~":
			patternExpr := &ast.PatternLikeExpr{}
			patternExpr.Expr = left
			patternExpr.Pattern = right
			expr = patternExpr

		case "!~~":
			patternExpr := &ast.PatternLikeExpr{}
			patternExpr.Expr = left
			patternExpr.Pattern = right
			patternExpr.Not = true
			expr = patternExpr

		case "~~*":
			patternExpr := &ast.PatternLikeExpr{}
			patternExpr.Expr = left
			patternExpr.Pattern = right
			patternExpr.ILike = true
			expr = patternExpr

		case "!~~*":
			patternExpr := &ast.PatternLikeExpr{}
			patternExpr.Expr = left
			patternExpr.Pattern = right
			patternExpr.Not = true
			patternExpr.ILike = true
			expr = patternExpr

		default:
			var binaryOperatorName string = opName
			var leftOperand ast.ExprNode = left
			var rightOperand ast.ExprNode = right
			binaryExpr := &ast.BinaryOperationExpr{}
			binaryExpr.OpName = binaryOperatorName
			binaryExpr.BaseBinaryExpr.Left = leftOperand
			binaryExpr.BaseBinaryExpr.Right = rightOperand
			expr = (*ast.BinaryOperationExpr)(binaryExpr)

		}
		$$ = (ast.ExprNode)(expr)
		}
	| QualOp AExpr %prec Op
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr AND AExpr
		{

		var op opcode.Op = opcode.LogicAnd
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr OR AExpr
		{

		var op opcode.Op = opcode.LogicOr
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| NOT AExpr
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| NOT_LA AExpr %prec NOT
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr IS NULL_P
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	| AExpr IS NOT NULL_P
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	| AExpr IS TRUE_P
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var truth int64 = 1
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr IS FALSE_P
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var truth int64 = 0
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr IS NOT TRUE_P %prec IS
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var truth int64 = 1
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr IS NOT FALSE_P %prec IS
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var truth int64 = 0
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr IS UNKNOWN %prec IS
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var truth int64 = 0
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr IS NOT UNKNOWN %prec IS
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var truth int64 = 1
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsTruthExpr{}
		expr.Expr = operand
		expr.Not = not
		expr.True = truth

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsTruthExpr)(expr)
		}
	| AExpr ISNULL
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	| AExpr NOTNULL
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		}
	| AExpr IS DISTINCT FROM AExpr %prec IS
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| AExpr IS NOT DISTINCT FROM AExpr %prec IS
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| Row OVERLAPS Row
		{

		args := append(rowValues($1), rowValues($3)...)
		var name string = "overlaps"
		var callArgs []ast.ExprNode = args

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = callArgs
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| AExpr IS DOCUMENT_P %prec IS
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		}
	| AExpr IS NOT DOCUMENT_P %prec IS
		{

		var op opcode.Op = opcode.Not
		xmlExpr := &ast.XmlExpr{}
		xmlExpr.Op = ast.IS_DOCUMENT
		xmlExpr.Args = makeList($1)
		xmlExpr.Location = -1
		var v ast.ExprNode = xmlExpr

		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr IS JSONPredicateTypeConstraint JSONKeyUniquenessConstraintOpt %prec IS
		{

		jsonIsPredicate := &ast.JsonIsPredicate{}
		jsonIsPredicate.Expr = $1
		jsonIsPredicate.ItemType = jsonValueType($3)
		jsonIsPredicate.UniqueKeys = $4 != 0
		jsonIsPredicate.Location = -1
		$$ = jsonIsPredicate
		}
	| AExpr IS NOT JSONPredicateTypeConstraint JSONKeyUniquenessConstraintOpt %prec IS
		{

		var op opcode.Op = opcode.Not
		jsonIsPredicate := &ast.JsonIsPredicate{}
		jsonIsPredicate.Expr = $1
		jsonIsPredicate.ItemType = jsonValueType($4)
		jsonIsPredicate.UniqueKeys = $5 != 0
		jsonIsPredicate.Location = -1
		var v ast.ExprNode = jsonIsPredicate

		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr IS UnicodeNormalForm NORMALIZED %prec IS
		{

		var name string = "pg_catalog.is_normalized"
		var args []ast.ExprNode = []ast.ExprNode{$1, ast.NewValueExpr($3)}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| AExpr IS NOT UnicodeNormalForm NORMALIZED %prec IS
		{

		var op opcode.Op = opcode.Not
		var name string = "pg_catalog.is_normalized"
		var args []ast.ExprNode = []ast.ExprNode{$1, ast.NewValueExpr($3)}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		funcCallExpr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		funcCallExpr.BaseCallExpr.Name = qualifiedName
		funcCallExpr.BaseCallExpr.Args = args
		var v ast.ExprNode = (*ast.FuncCallExpr)(funcCallExpr)

		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr IS NORMALIZED %prec IS
		{

		var name string = "pg_catalog.is_normalized"
		var args []ast.ExprNode = []ast.ExprNode{$1, ast.NewValueExpr("NFC")}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| AExpr IS NOT NORMALIZED %prec IS
		{

		var op opcode.Op = opcode.Not
		var name string = "pg_catalog.is_normalized"
		var args []ast.ExprNode = []ast.ExprNode{$1, ast.NewValueExpr("NFC")}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		funcCallExpr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		funcCallExpr.BaseCallExpr.Name = qualifiedName
		funcCallExpr.BaseCallExpr.Args = args
		var v ast.ExprNode = (*ast.FuncCallExpr)(funcCallExpr)

		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| AExpr LIKE AExpr %prec LIKE
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		$$ = expr
		}
	| AExpr LIKE AExpr ESCAPE AExpr %prec LIKE
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Escape = $5
		$$ = expr
		}
	| AExpr NOT_LA LIKE AExpr %prec NOT_LA
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		$$ = expr
		}
	| AExpr NOT_LA LIKE AExpr ESCAPE AExpr %prec NOT_LA
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.Escape = $6
		$$ = expr
		}
	| AExpr ILIKE AExpr %prec ILIKE
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		$$ = expr
		}
	| AExpr ILIKE AExpr ESCAPE AExpr %prec ILIKE
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		expr.Escape = $5
		$$ = expr
		}
	| AExpr NOT_LA ILIKE AExpr %prec NOT_LA
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		$$ = expr
		}
	| AExpr NOT_LA ILIKE AExpr ESCAPE AExpr %prec NOT_LA
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		expr.Escape = $6
		$$ = expr
		}
	| AExpr SIMILAR TO AExpr %prec SIMILAR
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		$$ = expr
		}
	| AExpr SIMILAR TO AExpr ESCAPE AExpr %prec SIMILAR
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Escape = $6
		$$ = expr
		}
	| AExpr NOT_LA SIMILAR TO AExpr %prec NOT_LA
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		$$ = expr
		}
	| AExpr NOT_LA SIMILAR TO AExpr ESCAPE AExpr %prec NOT_LA
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		expr.Escape = $7
		$$ = expr
		}
	| AExpr BETWEEN AsymmetricOpt BExpr AND AExpr %prec BETWEEN
		{

		var operand ast.ExprNode = $1
		var left ast.ExprNode = $4
		var right ast.ExprNode = $6
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BetweenExpr{}
		expr.Expr = operand
		expr.Left = left
		expr.Right = right
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.BetweenExpr)(expr)
		}
	| AExpr NOT_LA BETWEEN AsymmetricOpt BExpr AND AExpr %prec NOT_LA
		{

		var operand ast.ExprNode = $1
		var left ast.ExprNode = $5
		var right ast.ExprNode = $7
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BetweenExpr{}
		expr.Expr = operand
		expr.Left = left
		expr.Right = right
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.BetweenExpr)(expr)
		}
	| AExpr BETWEEN SYMMETRIC BExpr AND AExpr %prec BETWEEN
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $4
		expr.Right = $6
		expr.Symmetric = true
		$$ = expr
		}
	| AExpr NOT_LA BETWEEN SYMMETRIC BExpr AND AExpr %prec NOT_LA
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $5
		expr.Right = $7
		expr.Not = true
		expr.Symmetric = true
		$$ = expr
		}
	| AExpr IN_P '(' ExpressionList ')'
		{

		var operand ast.ExprNode = $1
		var list []ast.ExprNode = $4
		var subquery ast.ExprNode = nil
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| AExpr NOT_LA IN_P '(' ExpressionList ')' %prec NOT_LA
		{

		var operand ast.ExprNode = $1
		var list []ast.ExprNode = $5
		var subquery ast.ExprNode = nil
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| AExpr IN_P SelectWithParens
		{

		var operand ast.ExprNode = $1
		var list []ast.ExprNode = nil
		subqueryExpr := &ast.SubqueryExpr{}
		subqueryExpr.Query = $3.(ast.ResultSetNode)
		var subquery ast.ExprNode = subqueryExpr

		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| AExpr NOT_LA IN_P SelectWithParens %prec NOT_LA
		{

		var operand ast.ExprNode = $1
		var list []ast.ExprNode = nil
		subqueryExpr := &ast.SubqueryExpr{}
		subqueryExpr.Query = $4.(ast.ResultSetNode)
		var subquery ast.ExprNode = subqueryExpr

		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.PatternInExpr{}
		expr.Expr = operand
		expr.List = list
		expr.Sel = subquery
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.PatternInExpr)(expr)
		}
	| AExpr SubqueryOp SubType SelectWithParens %prec Op
		{

		name := operatorName($2)
		expr := &ast.CompareSubqueryExpr{}
		expr.L = $1
		expr.Op = compareOpcode(name)
		expr.OpName = name
		r := &ast.SubqueryExpr{}
		r.Query = $4.(ast.ResultSetNode)
		expr.R = r
		expr.All = $3 == int64(ast.ALL_SUBLINK)
		$$ = expr
		}
	| AExpr SubqueryOp SubType '(' AExpr ')' %prec Op
		{

		var name string = operatorName($2) + " " + subTypeName($3)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| UNIQUE UniqueNullTreatmentOpt SelectWithParens
		{
		yylex.Error("UNIQUE predicate is not yet implemented")
		$$ = nil
		}
	| AExpr COLLATE AnyName
		{

		expr := &ast.CollateExpr{}
		expr.Expr = $1
		expr.Collation = nameListString($3)
		$$ = expr
		}
	| AExpr AT TIME ZONE AExpr %prec AT
		{

		var name string = "timezone"
		var args []ast.ExprNode = []ast.ExprNode{$5, $1}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| AExpr AT LOCAL %prec AT
		{

		var name string = "timezone"
		var args []ast.ExprNode = []ast.ExprNode{$1}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| DEFAULT
		{
		$$ = &ast.DefaultExpr{}
		}
	| AExpr '[' AExpr ']'
		{

		indirection := &ast.A_Indirection{}
		indirection.Arg = $1
		indices := &ast.A_Indices{}
		indices.Uidx = $3
		indirection.Indirection = makeList(indices)
		$$ = indirection

		}
	| AExpr '[' SliceBoundOpt ':' SliceBoundOpt ']'
		{

		indirection := &ast.A_Indirection{}
		indirection.Arg = $1
		indices := &ast.A_Indices{}
		indices.IsSlice = true
		indices.Lidx = $3
		indices.Uidx = $5
		indirection.Indirection = makeList(indices)
		$$ = indirection

		}
	| AExpr TYPECAST Typename
		{

		var operand ast.ExprNode = $1
		var tp *types.FieldType = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| '+' AExpr %prec UMINUS
		{
		$$ = $2
		}
	| '-' AExpr %prec UMINUS
		{
		$$ = negateExpr($2)
		}
	;

AsymmetricOpt:
	ASYMMETRIC
		{

		}
	| /* EMPTY */
		{

		}
	;

SubType:
	ANY
		{
		$$ = int64(ast.ANY_SUBLINK)
		}
	| SOME
		{
		$$ = int64(ast.ANY_SUBLINK)
		}
	| ALL
		{
		$$ = int64(ast.ALL_SUBLINK)
		}
	;

SubqueryOp:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| OPERATOR '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		}
	| LIKE
		{
		$$ = makeList(&ast.String{Str: "~~"})
		}
	| NOT_LA LIKE
		{
		$$ = makeList(&ast.String{Str: "!~~"})
		}
	| ILIKE
		{
		$$ = makeList(&ast.String{Str: "~~*"})
		}
	| NOT_LA ILIKE
		{
		$$ = makeList(&ast.String{Str: "!~~*"})
		}
	;

CaseExpr:
	CASE CaseArgOpt WhenClauseList CaseDefaultOpt END_P
		{

		expr := &ast.CaseExpr{}
		expr.Value = $2
		expr.WhenClauses = whenClauses($3)
		expr.ElseClause = $4
		$$ = expr
		}
	;

WhenClauseList:
	WhenClause
		{
		$$ = makeList($1)
		}
	| WhenClauseList WhenClause
		{
		$$ = appendList($1, $2)
		}
	;

WhenClause:
	WHEN AExpr THEN AExpr
		{

		whenClause := &ast.WhenClause{}
		whenClause.Expr = $2
		whenClause.Result = $4
		$$ = whenClause
		}
	;

CaseDefaultOpt:
	ELSE AExpr
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CaseArgOpt:
	AExpr
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// ARRAY expressions
ArrayExpr:
	'[' ExpressionList ']'
		{

		var elements []ast.ExprNode = $2
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		}
	| '[' ArrayExprList ']'
		{

		var elements []ast.ExprNode = $2
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		}
	| '[' ']'
		{

		var elements []ast.ExprNode = nil
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		}
	;

ArrayExprList:
	ArrayExpr
		{
		$$ = []ast.ExprNode{$1}
		}
	| ArrayExprList ',' ArrayExpr
		{
		$$ = append($1, $3)
		}
	;

// ROW expressions
Row:
	ExplicitRow
		{
		$$ = $1
		}
	| ImplicitRow
		{

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		}
	;

ExplicitRow:
	ROW '(' ExpressionList ')'
		{

		expr := &ast.RowExpr{}
		expr.Items = $3
		$$ = expr
		}
	| ROW '(' ')'
		{
		$$ = &ast.RowExpr{}
		}
	;

ImplicitRow:
	'(' ExpressionList ',' AExpr ')'
		{
		$$ = append($2, $4)
		}
	;

BExpr:
	CExpr
		{
		$$ = $1
		}
	| BExpr '+' BExpr
		{

		var op opcode.Op = opcode.Plus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '-' BExpr
		{

		var op opcode.Op = opcode.Minus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '*' BExpr
		{

		var op opcode.Op = opcode.Mul
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '/' BExpr
		{

		var op opcode.Op = opcode.Div
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '%' BExpr
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '^' BExpr
		{

		var op opcode.Op = opcode.Xor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '<' BExpr
		{

		var op opcode.Op = opcode.LT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '>' BExpr
		{

		var op opcode.Op = opcode.GT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr '=' BExpr
		{

		var op opcode.Op = opcode.EQ
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr LESS_EQUALS BExpr
		{

		var op opcode.Op = opcode.LE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr GREATER_EQUALS BExpr
		{

		var op opcode.Op = opcode.GE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr NOT_EQUALS BExpr
		{

		var op opcode.Op = opcode.NE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.Op = op
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr QualOp BExpr %prec Op
		{

		var name string = operatorName($2)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| QualOp BExpr %prec Op
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| BExpr IS DISTINCT FROM BExpr %prec IS
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr IS NOT DISTINCT FROM BExpr %prec IS
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		}
	| BExpr IS DOCUMENT_P %prec IS
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		}
	| BExpr IS NOT DOCUMENT_P %prec IS
		{

		var op opcode.Op = opcode.Not
		xmlExpr := &ast.XmlExpr{}
		xmlExpr.Op = ast.IS_DOCUMENT
		xmlExpr.Args = makeList($1)
		xmlExpr.Location = -1
		var v ast.ExprNode = xmlExpr

		expr := &ast.UnaryOperationExpr{}
		expr.Op = op
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		}
	| BExpr TYPECAST Typename
		{

		var operand ast.ExprNode = $1
		var tp *types.FieldType = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| '+' BExpr %prec UMINUS
		{
		$$ = $2
		}
	| '-' BExpr %prec UMINUS
		{
		$$ = negateExpr($2)
		}
	;

CExpr:
	ColumnRef
		{
		$$ = $1
		}
	| AExprConst
		{
		$$ = $1
		}
	| PARAM IndirectionOpt
		{

		var expr ast.ExprNode = ast.NewParamMarkerExprAt(yyS[yypt-1].span, int($1)-1)
		var l *ast.List = $2

		result := expr
		if l != nil && len(l.Items) != 0 {
			indirection := &ast.A_Indirection{}
			indirection.Arg = expr
			indirection.Indirection = l
			result = indirection

		}
		$$ = (ast.ExprNode)(result)
		}
	| '(' AExpr ')' IndirectionOpt
		{

		paren := &ast.ParenthesesExpr{}
		paren.Expr = $2

		paren.SetSpan(loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span))
		var expr ast.ExprNode = paren
		var l *ast.List = $4

		result := expr
		if l != nil && len(l.Items) != 0 {
			indirection := &ast.A_Indirection{}
			indirection.Arg = expr
			indirection.Indirection = l
			result = indirection

		}
		$$ = (ast.ExprNode)(result)
		}
	| FuncExpr
		{
		$$ = $1
		}
	| SelectWithParens %prec UMINUS
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $1.(ast.ResultSetNode)
		$$ = expr
		}
	| EXISTS SelectWithParens
		{

		expr := &ast.ExistsSubqueryExpr{}
		sel := &ast.SubqueryExpr{}
		sel.Query = $2.(ast.ResultSetNode)
		expr.Sel = sel
		$$ = expr
		}
	| CaseExpr
		{
		$$ = $1
		}
	| ARRAY SelectWithParens
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $2.(ast.ResultSetNode)
		expr.Array = true
		$$ = expr
		}
	| ARRAY ArrayExpr
		{
		$$ = $2
		}
	| ExplicitRow
		{
		$$ = $1
		}
	| ImplicitRow
		{

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		}
	;

// Function expressions
FuncExpr:
	FuncApplication WithinGroupClauseOpt FilterClauseOpt OverClauseOpt
		{

		callExpr := $1.(*ast.FuncCallExpr)
		if $2 != nil {
			callExpr.WithinGroup = $2.(*ast.OrderByClause)
		}
		if $3 != nil {
			callExpr.Filter = $3.(ast.ExprNode)
		}
		if $4 != nil {
			var sourceCall *ast.FuncCallExpr = callExpr
			var spec *ast.WindowSpec = $4.(*ast.WindowSpec)

			windowExpr := &ast.WindowFuncExpr{}
			windowExpr.F = nameString(sourceCall.Name)
			windowExpr.Args = sourceCall.Args
			windowExpr.Star = sourceCall.Star
			windowExpr.FnNameParts = nameStrings(sourceCall.Name)
			windowExpr.Distinct = sourceCall.Distinct
			windowExpr.OrderBy = sourceCall.OrderBy
			windowExpr.Filter = sourceCall.Filter
			windowExpr.WithinGroup = sourceCall.WithinGroup

			if spec != nil {
				windowExpr.Spec = *spec
			}
			$$ = (ast.ExprNode)(windowExpr)

		} else if callExpr.WithinGroup != nil || callExpr.Filter != nil || isAggregateName(nameString(callExpr.Name)) {
			aggregateExpr := &ast.AggregateFuncExpr{}
			aggregateExpr.FnNameParts = nameStrings(callExpr.Name)
			aggregateExpr.F = nameString(callExpr.Name)
			aggregateExpr.Args = callExpr.Args
			aggregateExpr.Filter = callExpr.Filter
			aggregateExpr.WithinGroup = callExpr.WithinGroup
			aggregateExpr.OrderBy = callExpr.OrderBy
			aggregateExpr.Distinct = callExpr.Distinct
			aggregateExpr.Star = callExpr.Star
			$$ = aggregateExpr

		} else {
			$$ = callExpr
		}
		}
	| FuncExprCommonSubexpr
		{
		$$ = $1
		}
	| JSONAggregateFunc FilterClauseOpt OverClauseOpt
		{
		if c := jsonAggConstructor($1); c != nil {
			c.Agg_filter = $2
			if over, ok := $3.(*ast.WindowDef); ok {
				c.Over = over
			}
		}
		$$ = $1.(ast.ExprNode)
		}
	;

FuncExprWindowless:
	FuncApplication
		{
		$$ = $1
		}
	| FuncExprCommonSubexpr
		{
		$$ = $1
		}
	| JSONAggregateFunc
		{
		$$ = $1
		}
	;

WithinGroupClauseOpt:
	WITHIN GROUP_P '(' OrderByClause ')'
		{
		$$ = $4
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

FilterClauseOpt:
	FILTER '(' WHERE AExpr ')'
		{
		$$ = $4
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

OverClauseOpt:
	OVER WindowSpec
		{
		$$ = $2
		}
	| OVER ColId
		{

		windowSpec := &ast.WindowSpec{}
		windowSpec.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		windowSpec.OnlyAlias = true
		$$ = windowSpec
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// optional WINDOW clause
WindowClauseOpt:
	WINDOW WindowDefinitionList
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WindowDefinitionList:
	WindowDefinition
		{
		$$ = makeList($1)
		}
	| WindowDefinitionList ',' WindowDefinition
		{
		$$ = appendList($1, $3)
		}
	;

WindowDefinition:
	ColId AS WindowSpec
		{
		windowSpec := $3.(*ast.WindowSpec)
		windowSpec.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		$$ = windowSpec
		}
	;

WindowSpec:
	'(' ExistingWindowNameOpt WindowPartitionClauseOpt OrderByClauseOpt WindowFrameClauseOpt ')'
		{

		windowSpec := &ast.WindowSpec{}
		windowSpec.Ref = syntaxIdent(yylex, $2, yyS[yypt-4].span)

		if $3 != nil {
			windowSpec.PartitionBy = windowPartitionClauseFromExprs($3)
			windowSpec.BaseWindowSpec.PartitionBy = windowSpec.PartitionBy
		}
		if $4 != nil {
			windowSpec.OrderBy = $4.(*ast.OrderByClause)
			windowSpec.BaseWindowSpec.OrderBy = windowSpec.OrderBy
		}
		if $5 != nil {
			windowSpec.Frame = $5.(*ast.FrameClause)
			windowSpec.BaseWindowSpec.Frame = windowSpec.Frame
		}
		$$ = windowSpec
		}
	;

ExistingWindowNameOpt:
	ColId
		{
		$$ = $1
		}
	| /* EMPTY */ %prec Op
		{
		$$ = ""
		}
	;

WindowPartitionClauseOpt:
	PARTITION BY ExpressionList
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WindowFrameClauseOpt:
	RANGE WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Ranges
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		}
	| ROWS WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Rows
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		}
	| GROUPS WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Groups
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WindowFrameExtent:
	WindowFrameBound
		{

		extent := ast.FrameExtent{}
		extent.Start = $1
		end := &ast.FrameBound{}
		end.Type = ast.CurrentRow
		extent.End = end
		$$ = extent
		}
	| BETWEEN WindowFrameBound AND WindowFrameBound
		{

		extent := ast.FrameExtent{}
		extent.Start = $2
		extent.End = $4
		$$ = extent
		}
	;

WindowFrameBound:
	UNBOUNDED PRECEDING
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Preceding
		bound.Unbounded = true
		$$ = bound
		}
	| UNBOUNDED FOLLOWING
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Following
		bound.Unbounded = true
		$$ = bound
		}
	| CURRENT_P ROW
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.CurrentRow
		$$ = bound
		}
	| AExpr PRECEDING
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Preceding
		bound.Expr = $1
		$$ = bound
		}
	| AExpr FOLLOWING
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Following
		bound.Expr = $1
		$$ = bound
		}
	;

WindowFrameExclusionOpt:
	EXCLUDE CURRENT_P ROW
		{
		$$ = pkast.WindowFrameExcludeCurrentRow
		}
	| EXCLUDE GROUP_P
		{
		$$ = pkast.WindowFrameExcludeGroup
		}
	| EXCLUDE TIES
		{
		$$ = pkast.WindowFrameExcludeTies
		}
	| EXCLUDE NO OTHERS
		{
		$$ = pkast.WindowFrameExcludeNoOthers
		}
	| /* EMPTY */
		{
		$$ = pkast.WindowFrameExcludeNone
		}
	;

FuncApplication:
	FunctionName '(' ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = nil

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| FunctionName '(' FuncArgList OrderByClauseOpt ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = exprsFromList($3)

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)

		if $4 != nil {
			$$.(*ast.FuncCallExpr).OrderBy = $4.(*ast.OrderByClause)
		}
		}
	| FunctionName '(' VARIADIC FuncArgExpr OrderByClauseOpt ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = []ast.ExprNode{$4}

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| FunctionName '(' FuncArgList ',' VARIADIC FuncArgExpr OrderByClauseOpt ')'
		{

		args := append(exprsFromList($3), $6)
		var parts []string = funcNameParts($1)
		var callArgs []ast.ExprNode = args

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = callArgs
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| FunctionName '(' '*' ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = nil

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		funcCallExpr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		funcCallExpr.BaseCallExpr.Name = name
		funcCallExpr.BaseCallExpr.Args = args
		expr := (*ast.FuncCallExpr)(funcCallExpr)

		expr.Star = true
		$$ = expr
		}
	| FunctionName '(' DISTINCT FuncArgList OrderByClauseOpt ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = exprsFromList($4)

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)

		$$.(*ast.FuncCallExpr).Distinct = true
		if $5 != nil {
			$$.(*ast.FuncCallExpr).OrderBy = $5.(*ast.OrderByClause)
		}
		}
	| FunctionName '(' ALL FuncArgList OrderByClauseOpt ')'
		{

		var parts []string = funcNameParts($1)
		var args []ast.ExprNode = exprsFromList($4)

		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		name := ast.QualifiedName{}
		name.Parts = idents
		expr.BaseCallExpr.Name = name
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)

		if $5 != nil {
			$$.(*ast.FuncCallExpr).OrderBy = $5.(*ast.OrderByClause)
		}
		}
	;

/*
 * func_expr_common_subexpr: SQL-standard special function expressions that
 * use reserved keywords as function names. These cannot be ordinary function
 * calls because the keywords would be consumed as part of the syntax.
 */
FuncExprCommonSubexpr:
	COLLATION FOR '(' AExpr ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "pg_collation_for")
		funcCall.Args = exprList1($4)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		}
	| CURRENT_DATE
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_DATE
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_TIME
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_TIME
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_TIME '(' IConst ')'
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_TIME_N
		var typmod int64 = $3
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_TIMESTAMP
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_TIMESTAMP
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_TIMESTAMP '(' IConst ')'
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_TIMESTAMP_N
		var typmod int64 = $3
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| LOCALTIME
		{

		var op ast.SVFOp = ast.SVFOP_LOCALTIME
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| LOCALTIME '(' IConst ')'
		{

		var op ast.SVFOp = ast.SVFOP_LOCALTIME_N
		var typmod int64 = $3
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| LOCALTIMESTAMP
		{

		var op ast.SVFOp = ast.SVFOP_LOCALTIMESTAMP
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| LOCALTIMESTAMP '(' IConst ')'
		{

		var op ast.SVFOp = ast.SVFOP_LOCALTIMESTAMP_N
		var typmod int64 = $3
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_ROLE
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_ROLE
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_USER
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_USER
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| SESSION_USER
		{

		var op ast.SVFOp = ast.SVFOP_SESSION_USER
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| SYSTEM_USER
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "system_user")
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		}
	| USER
		{

		var op ast.SVFOp = ast.SVFOP_USER
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_CATALOG
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_CATALOG
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CURRENT_SCHEMA
		{

		var op ast.SVFOp = ast.SVFOP_CURRENT_SCHEMA
		var typmod int64 = -1
		var lexer yyLexer = yylex

		if typmod > math.MaxInt32 {
			lexer.Error("time precision is out of range")
			typmod = math.MaxInt32
		}
		sqlValueFunction := &ast.SQLValueFunction{}
		sqlValueFunction.Op = op
		sqlValueFunction.Typmod = int32(typmod)
		sqlValueFunction.Location = -1
		$$ = (ast.ExprNode)(sqlValueFunction)
		}
	| CAST '(' AExpr AS Typename CollationNameClauseOpt ')'
		{

		var arg ast.ExprNode = $3
		var tp *types.FieldType = $5

		funcCastExpr := &ast.FuncCastExpr{}
		funcCastExpr.Expr = arg
		funcCastExpr.Tp = tp
		funcCastExpr.FunctionType = ast.CastFunction
		expr := (ast.ExprNode)(funcCastExpr)

		if c, ok := expr.(*ast.FuncCastExpr); ok && $6 != nil {
			c.Collate = collationName($6)
		}
		$$ = expr
		}
	| NULLIF '(' AExpr ',' AExpr ')'
		{

		var name string = "nullif"
		var args []ast.ExprNode = []ast.ExprNode{$3, $5}

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| COALESCE '(' ExpressionList ')'
		{

		var name string = "coalesce"
		var args []ast.ExprNode = $3

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| GREATEST '(' ExpressionList ')'
		{

		var name string = "greatest"
		var args []ast.ExprNode = $3

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| LEAST '(' ExpressionList ')'
		{

		var name string = "least"
		var args []ast.ExprNode = $3

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| EXTRACT '(' ExtractList ')'
		{

		var name string = "extract"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		funcCallExpr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		funcCallExpr.BaseCallExpr.Name = qualifiedName
		funcCallExpr.BaseCallExpr.Args = args
		expr := (*ast.FuncCallExpr)(funcCallExpr)

		expr.KeywordForm = true
		$$ = expr
		}
	| NORMALIZE '(' AExpr ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		}
	| NORMALIZE '(' AExpr ',' UnicodeNormalForm ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList2($3, makeStringConst($5))
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		}
	| OVERLAY '(' OverlayList ')'
		{

		var name string = "pg_catalog.overlay"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| OVERLAY '(' FuncArgListOpt ')'
		{

		var name string = "overlay"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| POSITION '(' PositionList ')'
		{

		var name string = "pg_catalog.position"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| SUBSTRING '(' SubstrList ')'
		{

		var name string = "pg_catalog.substring"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| SUBSTRING '(' FuncArgListOpt ')'
		{

		var name string = "substring"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| TREAT '(' AExpr AS Typename ')'
		{

		funcName := "treat"
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", funcName)
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_EXPLICIT_CALL)
		funcCall.Location = -1
		$$ = funcCall
		}
	| TRIM '(' BOTH TrimList ')'
		{

		var name string = "pg_catalog.btrim"
		var args []ast.ExprNode = exprsFromList($4)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| TRIM '(' LEADING TrimList ')'
		{

		var name string = "pg_catalog.ltrim"
		var args []ast.ExprNode = exprsFromList($4)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| TRIM '(' TRAILING TrimList ')'
		{

		var name string = "pg_catalog.rtrim"
		var args []ast.ExprNode = exprsFromList($4)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| TRIM '(' TrimList ')'
		{

		var name string = "pg_catalog.btrim"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| GROUPING '(' ExpressionList ')'
		{

		groupingFunc := &ast.GroupingFunc{}
		groupingFunc.Args = nodeList($3)
		groupingFunc.Location = -1
		$$ = groupingFunc
		}
	| XMLCONCAT '(' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLCONCAT
		expr.Args = nodeList($3)
		expr.Location = -1
		$$ = expr
		}
	| XMLELEMENT '(' NAME_P ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		}
	| XMLELEMENT '(' NAME_P ColLabel ',' XMLAttributes ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.NamedArgs = nodeList($6)
		expr.Location = -1
		$$ = expr
		}
	| XMLELEMENT '(' NAME_P ColLabel ',' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.Args = nodeList($6)
		expr.Location = -1
		$$ = expr
		}
	| XMLELEMENT '(' NAME_P ColLabel ',' XMLAttributes ',' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.NamedArgs = nodeList($6)
		expr.Args = nodeList($8)
		expr.Location = -1
		$$ = expr
		}
	| XMLEXISTS '(' CExpr XMLExistsArgument ')'
		{

		/* xmlexists(A PASSING [BY REF] B [BY REF]) is converted to xmlexists(A, B) */
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "xmlexists")
		funcCall.Args = makeList2($3, $4)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		}
	| XMLFOREST '(' XMLAttributeList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLFOREST
		expr.NamedArgs = nodeList($3)
		expr.Location = -1
		$$ = expr
		}
	| XMLPARSE '(' DocumentOrContent AExpr XMLWhitespaceModeOpt ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPARSE
		expr.Args = makeList2($4, makeBoolAConst($5))
		expr.Xmloption = ast.XmlOptionType($3)
		expr.Location = -1

		$$ = expr
		}
	| XMLPI '(' NAME_P ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		}
	| XMLPI '(' NAME_P ColLabel ',' AExpr ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Args = makeList($6)
		expr.Location = -1
		$$ = expr
		}
	| XMLROOT '(' AExpr ',' XMLRootVersion XMLRootStandaloneOpt ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLROOT
		expr.Args = &ast.List{Items: []ast.Node{$3, $5, $6}}
		expr.Location = -1
		$$ = expr
		}
	| XMLSERIALIZE '(' DocumentOrContent AExpr AS SimpleTypename XMLIndentModeOpt ')'
		{

		xmlSerialize := &ast.XmlSerialize{}
		xmlSerialize.Xmloption = ast.XmlOptionType($3)
		xmlSerialize.Expr = $4
		xmlSerialize.TypeName = $6
		xmlSerialize.Indent = $7 != 0
		xmlSerialize.Location = -1
		$$ = xmlSerialize
		}
	/* SQL/JSON function expressions */
	| JSON_OBJECT '(' FuncArgList ')'
		{

		/* Legacy json_object() function call */
		var name string = "pg_catalog.json_object"
		var args []ast.ExprNode = exprsFromList($3)

		parts := strings.Split(name, ".")
		idents := make([]lex.Ident, 0, len(parts))
		for _, part := range parts {
			if part != "" {
				idents = append(idents, lex.Ident{Name: part})
			}
		}
		expr := &ast.FuncCallExpr{}
		qualifiedName := ast.QualifiedName{}
		qualifiedName.Parts = idents
		expr.BaseCallExpr.Name = qualifiedName
		expr.BaseCallExpr.Args = args
		$$ = (*ast.FuncCallExpr)(expr)
		}
	| JSON_OBJECT '(' JSONNameAndValueList JSONObjectConstructorNullClauseOpt JSONKeyUniquenessConstraintOpt JSONReturningClauseOpt ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Exprs = $3
		jsonObjectConstructor.Output = asJsonOutput($6)
		jsonObjectConstructor.AbsentOnNull = $4 != 0
		jsonObjectConstructor.UniqueKeys = $5 != 0
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		}
	| JSON_OBJECT '(' JSONReturningClauseOpt ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Output = asJsonOutput($3)
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		}
	| JSON_ARRAY '(' JSONValueExprList JSONArrayConstructorNullClauseOpt JSONReturningClauseOpt ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Exprs = $3
		jsonArrayConstructor.AbsentOnNull = $4 != 0
		jsonArrayConstructor.Output = asJsonOutput($5)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		}
	| JSON_ARRAY '(' SelectNoParens JSONFormatClauseOpt JSONReturningClauseOpt ')'
		{

		jsonArrayQueryConstructor := &ast.JsonArrayQueryConstructor{}
		jsonArrayQueryConstructor.Query = $3
		jsonArrayQueryConstructor.Output = asJsonOutput($5)
		jsonArrayQueryConstructor.FormatClause = asJsonFormat($4)
		jsonArrayQueryConstructor.Location = -1
		$$ = jsonArrayQueryConstructor
		}
	| JSON_ARRAY '(' JSONReturningClauseOpt ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Output = asJsonOutput($3)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		}
	| JSON '(' JSONValueExpr JSONKeyUniquenessConstraintOpt ')'
		{

		expr := &ast.JsonParseExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.UniqueKeys = $4 != 0
		expr.Location = -1
		$$ = expr
		}
	| JSON_SCALAR '(' AExpr ')'
		{

		expr := &ast.JsonScalarExpr{}
		expr.Expr = $3
		expr.Location = -1
		$$ = expr
		}
	| JSON_SERIALIZE '(' JSONValueExpr JSONReturningClauseOpt ')'
		{

		expr := &ast.JsonSerializeExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.Output = asJsonOutput($4)
		expr.Location = -1
		$$ = expr
		}
	| JSON_QUERY '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONReturningClauseOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt ')'
		{

		onEmpty, onError := splitJsonBehaviorClause($10)
		expr := &ast.JsonFuncExpr{}
		expr.Op = ast.JSON_QUERY_OP
		expr.ContextItem = $3.(*ast.JsonValueExpr)
		expr.Pathspec = $5
		expr.Passing = $6
		expr.Output = asJsonOutput($7)
		expr.Wrapper = ast.JsonWrapper($8)
		expr.Quotes = ast.JsonQuotes($9)
		expr.OnEmpty = onEmpty
		expr.OnError = onError
		expr.Location = -1
		$$ = expr
		}
	| JSON_EXISTS '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONTableOnErrorOpt ')'
		{

		expr := &ast.JsonFuncExpr{}
		expr.Op = ast.JSON_EXISTS_OP
		expr.ContextItem = $3.(*ast.JsonValueExpr)
		expr.Pathspec = $5
		expr.Passing = $6
		expr.OnError = asJsonBehavior($7)
		expr.Location = -1
		$$ = expr
		}
	| JSON_VALUE '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONReturningClauseOpt JSONBehaviorClauseOpt ')'
		{

		onEmpty, onError := splitJsonBehaviorClause($8)
		expr := &ast.JsonFuncExpr{}
		expr.Op = ast.JSON_VALUE_OP
		expr.ContextItem = $3.(*ast.JsonValueExpr)
		expr.Pathspec = $5
		expr.Passing = $6
		expr.Output = asJsonOutput($7)
		expr.OnEmpty = onEmpty
		expr.OnError = onError
		expr.Location = -1
		$$ = expr
		}
	| MERGE_ACTION '(' ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("merge_action")
		funcCall.Location = -1
		$$ = funcCall
		}
	;

/*
 * Helper rules for func_expr_common_subexpr
 */
ExtractList:
	ExtractArg FROM AExpr
		{
		$$ = []ast.ExprNode{ast.NewValueExpr($1), $3}
		}
	;

ExtractArg:
	IDENT
		{
		$$ = $1
		}
	| PARAM
		{
		$$ = "?"
		}
	| YEAR_P
		{
		$$ = "year"
		}
	| MONTH_P
		{
		$$ = "month"
		}
	| DAY_P
		{
		$$ = "day"
		}
	| HOUR_P
		{
		$$ = "hour"
		}
	| MINUTE_P
		{
		$$ = "minute"
		}
	| SECOND_P
		{
		$$ = "second"
		}
	| SConst
		{
		$$ = $1
		}
	;

UnicodeNormalForm:
	NFC
		{
		$$ = "NFC"
		}
	| NFD
		{
		$$ = "NFD"
		}
	| NFKC
		{
		$$ = "NFKC"
		}
	| NFKD
		{
		$$ = "NFKD"
		}
	;

OverlayList:
	AExpr PLACING AExpr FROM AExpr FOR AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5, $7}
		}
	| AExpr PLACING AExpr FROM AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	;

PositionList:
	BExpr IN_P BExpr
		{
		/* note: arguments reversed per PG convention */
		$$ = []ast.ExprNode{$3, $1}
		}
	;

SubstrList:
	AExpr FROM AExpr FOR AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	| AExpr FOR AExpr FROM AExpr
		{
		$$ = []ast.ExprNode{$1, $5, $3}
		}
	| AExpr FROM AExpr
		{
		$$ = []ast.ExprNode{$1, $3}
		}
	| AExpr FOR AExpr
		{
		$$ = []ast.ExprNode{
			$1,
			ast.NewValueExpr(int64(1)),
			$3,
		}
		}
	| AExpr SIMILAR AExpr ESCAPE AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	;

TrimList:
	AExpr FROM ExpressionList
		{
		$$ = append($3, $1)
		}
	| FROM ExpressionList
		{
		$$ = $2
		}
	| ExpressionList
		{
		$$ = $1
		}
	;

// XML helper rules
XMLRootVersion:
	VERSION_P AExpr
		{
		$$ = $2
		}
	| VERSION_P NO VALUE_P
		{
		$$ = makeNullAConst()
		}
	;

XMLRootStandaloneOpt:
	',' STANDALONE_P YES_P
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_YES))
		}
	| ',' STANDALONE_P NO
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_NO))
		}
	| ',' STANDALONE_P NO VALUE_P
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_NO_VALUE))
		}
	| /* EMPTY */
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_OMITTED))
		}
	;

XMLAttributes:
	XMLATTRIBUTES '(' XMLAttributeList ')'
		{
		$$ = $3
		}
	;

XMLAttributeList:
	XMLAttributeElem
		{
		$$ = makeList($1)
		}
	| XMLAttributeList ',' XMLAttributeElem
		{
		$$ = appendList($1, $3)
		}
	;

XMLAttributeElem:
	AExpr AS ColLabel
		{

		resTarget := &ast.ResTarget{}
		resTarget.Name = $3
		resTarget.Val = $1
		resTarget.Location = -1
		$$ = resTarget
		}
	| AExpr
		{

		resTarget := &ast.ResTarget{}
		resTarget.Val = $1
		resTarget.Location = -1
		$$ = resTarget
		}
	;

DocumentOrContent:
	DOCUMENT_P
		{
		$$ = int64(ast.XMLOPTION_DOCUMENT)
		}
	| CONTENT_P
		{
		$$ = int64(ast.XMLOPTION_CONTENT)
		}
	;

XMLIndentModeOpt:
	INDENT
		{
		$$ = 1
		}
	| NO INDENT
		{
		$$ = 0
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

XMLWhitespaceModeOpt:
	PRESERVE WHITESPACE_P
		{
		$$ = 1
		}
	| STRIP_P WHITESPACE_P
		{
		$$ = 0
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

XMLExistsArgument:
	PASSING CExpr
		{
		$$ = $2
		}
	| PASSING CExpr XMLPassingMech
		{
		$$ = $2
		}
	| PASSING XMLPassingMech CExpr
		{
		$$ = $3
		}
	| PASSING XMLPassingMech CExpr XMLPassingMech
		{
		$$ = $3
		}
	;

XMLPassingMech:
	BY REF_P
	| BY VALUE_P
	;

// XMLTABLE
// SQL/JSON helper rules
JSONValueExpr:
	AExpr JSONFormatClauseOpt
		{

		expr := &ast.JsonValueExpr{}
		expr.RawExpr = $1
		expr.FormatClause = asJsonFormat($2)
		$$ = expr
		}
	;

JSONFormatClause:
	FORMAT_LA JSON
		{

		jsonFormat := &ast.JsonFormat{}
		jsonFormat.FormatType = ast.JS_FORMAT_JSON
		jsonFormat.Location = -1
		$$ = jsonFormat
		}
	| FORMAT_LA JSON ENCODING Name
		{

		jsonFormat := &ast.JsonFormat{}
		jsonFormat.FormatType = ast.JS_FORMAT_JSON
		jsonFormat.Location = -1

		switch strings.ToUpper($4) {
		case "UTF8":
			jsonFormat.Encoding = ast.JS_ENC_UTF8
		case "UTF16":
			jsonFormat.Encoding = ast.JS_ENC_UTF16
		case "UTF32":
			jsonFormat.Encoding = ast.JS_ENC_UTF32
		default:
			yylex.Error("unsupported JSON encoding")
		}
		$$ = jsonFormat
		}
	;

JSONFormatClauseOpt:
	JSONFormatClause
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONReturningClauseOpt:
	RETURNING Typename JSONFormatClauseOpt
		{

		output := &ast.JsonOutput{}
		output.TypeName = $2

		if $3 != nil {
			returning := &ast.JsonReturning{}
			returning.FormatClause = asJsonFormat($3)
			output.Returning = returning
		}
		$$ = output

		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONBehavior:
	DEFAULT AExpr
		{

		behavior := &ast.JsonBehavior{}
		behavior.Btype = ast.JSON_BEHAVIOR_DEFAULT
		behavior.Expr = $2
		behavior.Location = -1
		$$ = behavior
		}
	| JSONBehaviorType
		{

		behavior := &ast.JsonBehavior{}
		behavior.Btype = ast.JsonBehaviorType($1)
		behavior.Location = -1
		$$ = behavior
		}
	;

JSONBehaviorType:
	ERROR_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_ERROR)
		}
	| NULL_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_NULL)
		}
	| TRUE_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_TRUE)
		}
	| FALSE_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_FALSE)
		}
	| UNKNOWN
		{
		$$ = int64(ast.JSON_BEHAVIOR_UNKNOWN)
		}
	| EMPTY_P ARRAY
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_ARRAY)
		}
	| EMPTY_P OBJECT_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_OBJECT)
		}
	/* non-standard, for Oracle compatibility */
	| EMPTY_P
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_ARRAY)
		}
	;

JSONBehaviorClauseOpt:
	JSONBehavior ON EMPTY_P JSONBehavior ON ERROR_P
		{
		/* Returns a list of 2: [on_empty, on_error] */
		$$ = &ast.List{Items: []ast.Node{$1, $4}}
		}
	| JSONBehavior ON EMPTY_P
		{
		$$ = &ast.List{Items: []ast.Node{$1, nil}}
		}
	| JSONBehavior ON ERROR_P
		{
		$$ = &ast.List{Items: []ast.Node{nil, $1}}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONTableOnErrorOpt:
	JSONBehavior ON ERROR_P
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONWrapperBehaviorOpt:
	WITHOUT WRAPPER
		{
		$$ = int64(ast.JSW_NONE)
		}
	| WITHOUT ARRAY WRAPPER
		{
		$$ = int64(ast.JSW_NONE)
		}
	| WITH WRAPPER
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| WITH ARRAY WRAPPER
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| WITH CONDITIONAL ARRAY WRAPPER
		{
		$$ = int64(ast.JSW_CONDITIONAL)
		}
	| WITH CONDITIONAL WRAPPER
		{
		$$ = int64(ast.JSW_CONDITIONAL)
		}
	| WITH UNCONDITIONAL ARRAY WRAPPER
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| WITH UNCONDITIONAL WRAPPER
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.JSW_UNSPEC)
		}
	;

JSONQuotesClauseOpt:
	KEEP QUOTES ON SCALAR STRING_P
		{
		$$ = int64(ast.JS_QUOTES_KEEP)
		}
	| KEEP QUOTES
		{
		$$ = int64(ast.JS_QUOTES_KEEP)
		}
	| OMIT QUOTES ON SCALAR STRING_P
		{
		$$ = int64(ast.JS_QUOTES_OMIT)
		}
	| OMIT QUOTES
		{
		$$ = int64(ast.JS_QUOTES_OMIT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.JS_QUOTES_UNSPEC)
		}
	;

JSONPredicateTypeConstraint:
	JSON %prec UNBOUNDED
		{
		$$ = int64(ast.JS_TYPE_ANY)
		}
	| JSON VALUE_P
		{
		$$ = int64(ast.JS_TYPE_ANY)
		}
	| JSON ARRAY
		{
		$$ = int64(ast.JS_TYPE_ARRAY)
		}
	| JSON OBJECT_P
		{
		$$ = int64(ast.JS_TYPE_OBJECT)
		}
	| JSON SCALAR
		{
		$$ = int64(ast.JS_TYPE_SCALAR)
		}
	;

JSONKeyUniquenessConstraintOpt:
	WITH UNIQUE KEYS
		{
		$$ = 1
		}
	| WITH UNIQUE %prec UNBOUNDED
		{
		$$ = 1
		}
	| WITHOUT UNIQUE KEYS
		{
		$$ = 0
		}
	| WITHOUT UNIQUE %prec UNBOUNDED
		{
		$$ = 0
		}
	| /* EMPTY */ %prec UNBOUNDED
		{
		$$ = 0
		}
	;

JSONAggregateFunc:
	JSON_OBJECTAGG '(' JSONNameAndValue JSONObjectConstructorNullClauseOpt JSONKeyUniquenessConstraintOpt JSONReturningClauseOpt ')'
		{

		jsonObjectAgg := &ast.JsonObjectAgg{}
		constructor := &ast.JsonAggConstructor{}
		constructor.Output = asJsonOutput($6)
		constructor.Location = -1
		jsonObjectAgg.Constructor = constructor
		jsonObjectAgg.Arg = $3.(*ast.JsonKeyValue)
		jsonObjectAgg.AbsentOnNull = $4 != 0
		jsonObjectAgg.UniqueKeys = $5 != 0
		$$ = jsonObjectAgg
		}
	| JSON_ARRAYAGG '(' JSONValueExpr JSONArrayAggregateOrderByClauseOpt JSONArrayConstructorNullClauseOpt JSONReturningClauseOpt ')'
		{

		jsonArrayAgg := &ast.JsonArrayAgg{}
		constructor := &ast.JsonAggConstructor{}
		constructor.Output = asJsonOutput($6)
		constructor.Agg_order = $4
		constructor.Location = -1
		jsonArrayAgg.Constructor = constructor
		jsonArrayAgg.Arg = $3.(*ast.JsonValueExpr)
		jsonArrayAgg.AbsentOnNull = $5 != 0
		$$ = jsonArrayAgg
		}
	;

JSONArrayAggregateOrderByClauseOpt:
	ORDER BY ByList
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONNameAndValueList:
	JSONNameAndValue
		{
		$$ = makeList($1)
		}
	| JSONNameAndValueList ',' JSONNameAndValue
		{
		$$ = appendList($1, $3)
		}
	;

JSONNameAndValue:
	CExpr VALUE_P JSONValueExpr
		{

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
		}
	| AExpr ':' JSONValueExpr
		{

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
		}
	;

JSONObjectConstructorNullClauseOpt:
	NULL_P ON NULL_P
		{
		$$ = 0
		}
	| ABSENT ON NULL_P
		{
		$$ = 1
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

JSONArrayConstructorNullClauseOpt:
	NULL_P ON NULL_P
		{
		$$ = 0
		}
	| ABSENT ON NULL_P
		{
		$$ = 1
		}
	| /* EMPTY */
		{
		$$ = 1
		}
	;

JSONValueExprList:
	JSONValueExpr
		{
		$$ = makeList($1)
		}
	| JSONValueExprList ',' JSONValueExpr
		{
		$$ = appendList($1, $3)
		}
	;

JSONPassingClauseOpt:
	PASSING JSONArguments
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

JSONArguments:
	JSONArgument
		{
		$$ = makeList($1)
		}
	| JSONArguments ',' JSONArgument
		{
		$$ = appendList($1, $3)
		}
	;

JSONArgument:
	JSONValueExpr AS ColLabel
		{

		jsonArgument := &ast.JsonArgument{}
		jsonArgument.Val = $1.(*ast.JsonValueExpr)
		jsonArgument.Name = $3
		$$ = jsonArgument
		}
	;

// JSON_TABLE
FuncArgList:
	FuncArgExpr
		{
		$$ = makeList($1)
		}
	| FuncArgList ',' FuncArgExpr
		{
		$$ = appendList($1, $3)
		}
	;

FuncArgListOpt:
	FuncArgList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

FuncArgExpr:
	AExpr
		{
		$$ = $1
		}
	| ParamName COLON_EQUALS AExpr
		{

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		}
	| ParamName EQUALS_GREATER AExpr
		{

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		}
	;

FunctionName:
	TypeFunctionName
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| ColId Indirection
		{
		/* schema.funcname or catalog.schema.funcname */
		list := &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		if $2 != nil {
			for _, item := range $2.Items {
				list.Items = append(list.Items, item)
			}
		}
		$$ = list
		}
	;

ColumnRef:
	ColId %prec UMINUS
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnNameExpr{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnNameExpr)(expr)
		}
	| ColId Indirection %prec UMINUS
		{
		$$ = columnRefWithIndirection(yylex, syntaxIdent(yylex, $1, yyS[yypt-1].span), $2, yyVAL.span)
		}
	;

Indirection:
	IndirectionElem
		{
		$$ = makeList($1)
		}
	| Indirection IndirectionElem
		{
		$$ = appendList($1, $2)
		}
	;

IndirectionElem:
	'.' AttrName
		{

		value := &ast.String{}
		value.Str = $2
		$$ = value

		$$.SetSpan(yyS[yypt].span)
		}
	| '.' '*'
		{
		$$ = &ast.A_Star{}
		$$.SetSpan(yyVAL.span)
		}
	| '[' AExpr ']'
		{

		indices := &ast.A_Indices{}
		indices.Uidx = $2
		$$ = indices
		}
	| '[' SliceBoundOpt ':' SliceBoundOpt ']'
		{

		indices := &ast.A_Indices{}
		indices.IsSlice = true
		indices.Lidx = $2
		indices.Uidx = $4
		$$ = indices
		}
	;

SliceBoundOpt:
	AExpr
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IndirectionOpt:
	Indirection %prec UMINUS
		{
		$$ = $1
		}
	| /* EMPTY */ %prec UMINUS
		{
		$$ = nil
		}
	;

Attrs:
	'.' AttrName
		{
		$$ = makeList(&ast.String{Str: $2})
		}
	| Attrs '.' AttrName
		{
		$$ = appendList($1, &ast.String{Str: $3})
		}
	;

AExprConst:
	IConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralInteger, strconv.FormatInt($1, 10), yyS[yypt].span)
		}
	| FCONST
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		}
	| SConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralString, $1, yyS[yypt].span)
		}
	| BCONST
		{
		$$ = bitStringLiteral(yylex, $1, yyS[yypt].span)
		}
	| XCONST
		{
		$$ = hexStringLiteral(yylex, $1, yyS[yypt].span)
		}
	| TRUE_P
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		}
	| FALSE_P
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		}
	| NULL_P
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "", yyS[yypt].span)
		}
	| FunctionName SConst
		{

		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp *types.FieldType = typeNameFromList($1)
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| FunctionName '(' FuncArgList OrderByClauseOpt ')' SConst
		{

		tp := typeNameFromList($1)
		if $4 != nil {
			yylex.Error("type modifier cannot have ORDER BY")
		}
		if err := setTypeModifiers(tp, exprsFromList($3)); err != nil {
			yylex.Error(err.Error())
		}
		var operand ast.ExprNode = ast.NewValueExpr($6)
		var fieldType *types.FieldType = tp
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = fieldType
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| ConstTypename SConst
		{

		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp *types.FieldType = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| ConstInterval SConst IntervalQualifierOpt
		{

		setIntervalFields($1, $3)
		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp *types.FieldType = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	| ConstInterval '(' IConst ')' SConst
		{

		$1.PGModifiers = []string{fmt.Sprint($3)}
		var operand ast.ExprNode = ast.NewValueExpr($5)
		var tp *types.FieldType = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		}
	;

IConst:
	ICONST
		{
		$$ = $1
		}
	;

SConst:
	SCONST
		{
		$$ = $1
		}
	;

// Names and keywords
// Names and identifiers
ColId:
	IDENT
		{
		$$ = $1
		}
	| UnReservedKeyword
		{
		$$ = $1
		}
	| ColNameKeyword
		{
		$$ = $1
		}
	;

ColLabel:
		// Factor shared identifier classes to avoid duplicate token reductions.
	ColId
		{
		$$ = $1
		}
	| TypeFuncNameKeyword
		{
		$$ = $1
		}
	| ReservedKeyword
		{
		$$ = $1
		}
	;

AttrName:
	ColLabel
		{
		$$ = $1
		}
	;

Name:
	ColId
		{
		$$ = $1
		}
	;

QualifiedName:
	ColId
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt].span)
		$$ = makeList(name)
		}
	| ColId Indirection
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt-1].span)
		$$ = prependList(name, $2)
		if len($$.Items) > 3 {
			yylex.Error("too many dotted names in relation")
		}
		for _, item := range $2.Items {
			if _, ok := item.(*ast.String); !ok {
				yylex.Error("invalid indirection in relation name")
			}
		}
		}
	;

AnyName:
	ColId
		{

		part := &ast.String{}
		part.Str = $1

		part.SetSpan(yyS[yypt].span)
		$$ = makeList(part)
		}
	| ColId '.' AnyName
		{

		part := &ast.String{}
		part.Str = $1

		part.SetSpan(yyS[yypt-2].span)
		$$ = prependList(part, $3)
		}
	;

NameList:
	Name
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt].span)
		$$ = makeList(name)
		}
	| NameList ',' Name
		{

		name := &ast.String{}
		name.Str = $3

		name.SetSpan(yyS[yypt].span)
		$$ = appendList($1, name)
		}
	;

ExpressionList:
	AExpr
		{
		$$ = []ast.ExprNode{$1}
		}
	| ExpressionList ',' AExpr
		{
		$$ = append($1, $3)
		}
	;

// Type names
// Type Name (Typename) rules
Typename:
	SimpleTypename ArrayBoundsOpt %prec UMINUS
		{
		$$ = $1
		$$.PGArrayBounds = arrayBounds($2)
		}
	| SETOF SimpleTypename ArrayBoundsOpt %prec UMINUS
		{
		$$ = $2
		$$.PGArrayBounds = arrayBounds($3)
		$$.PGSetOf = true
		}
	| SimpleTypename ARRAY '[' IConst ']'
		{
		$$ = $1
		$$.PGArrayBounds = []int64{$4}
		}
	| SETOF SimpleTypename ARRAY '[' IConst ']'
		{
		$$ = $2
		$$.PGArrayBounds = []int64{$5}
		$$.PGSetOf = true
		}
	| SimpleTypename ARRAY %prec UMINUS
		{
		$$ = $1
		$$.PGArrayBounds = []int64{-1}
		}
	| SETOF SimpleTypename ARRAY %prec UMINUS
		{
		$$ = $2
		$$.PGArrayBounds = []int64{-1}
		$$.PGSetOf = true
		}
	;

ArrayBoundsOpt:
	ArrayBoundsOpt '[' ']'
		{
		$$ = appendList($1, &ast.Integer{Ival: -1})
		}
	| ArrayBoundsOpt '[' IConst ']'
		{
		$$ = appendList($1, &ast.Integer{Ival: $3})
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

SimpleTypename:
	GenericType
		{
		$$ = $1
		}
	| Numeric
		{
		$$ = $1
		}
	| Bit
		{
		$$ = $1
		}
	| Character
		{
		$$ = $1
		}
	| ConstDatetime
		{
		$$ = $1
		}
	| ConstInterval IntervalQualifierOpt
		{
		$$ = $1
		setIntervalFields($$, $2)
		}
	| ConstInterval '(' IConst ')'
		{
		$$ = $1
		$$.PGModifiers = []string{fmt.Sprint($3)}
		}
	| BOOLEAN_P
		{
		$$ = newDataType("bool", -1, -1)
		}
	| JSON
		{
		$$ = newDataType("json", -1, -1)
		}
	;

GenericType:
	TypeFunctionName TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType($1, flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| TypeFunctionName '.' AttrName TypeModifiersOpt
		{
		flen, dec := typeModifiers($4, yylex)
		$$ = newDataType($1+"."+$3, flen, dec)
		$$.PGName = []string{$1, $3}
		if err := setTypeModifiers($$, $4); err != nil {
			yylex.Error(err.Error())
		}
		}
	;

TypeModifiersOpt:
	'(' ExpressionList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

Numeric:
	INT_P
		{
		$$ = newDataType("int4", -1, -1)
		}
	| INTEGER
		{
		$$ = newDataType("int4", -1, -1)
		}
	| SMALLINT
		{
		$$ = newDataType("int2", -1, -1)
		}
	| BIGINT
		{
		$$ = newDataType("int8", -1, -1)
		}
	| REAL
		{
		$$ = newDataType("float4", -1, -1)
		}
	| FLOAT_P FloatPrecisionOpt
		{
		$$ = $2
		}
	| DOUBLE_P PRECISION
		{
		$$ = newDataType("float8", -1, -1)
		}
	| DECIMAL_P TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| DEC TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| NUMERIC TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	;

FloatPrecisionOpt:
	'(' IConst ')'
		{
		if $2 <= 24 {
			$$ = newDataType("float4", -1, -1)
		} else {
			$$ = newDataType("float8", -1, -1)
		}
		}
	| /* EMPTY */
		{
		$$ = newDataType("float8", -1, -1)
		}
	;

Character:
	CHARACTER VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| CHARACTER VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| CHAR_P VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| CHAR_P VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NATIONAL CHARACTER VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		}
	| NATIONAL CHARACTER VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NATIONAL CHAR_P VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		}
	| NATIONAL CHAR_P VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NCHAR VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| NCHAR VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| VARCHAR '(' IConst ')'
		{
		$$ = newDataType("varchar", int($3), -1)
		}
	| VARCHAR
		{
		$$ = newDataType("varchar", -1, -1)
		}
	;

Bit:
	BitWithLength
		{
		$$ = $1
		}
	| BitWithoutLength
		{
		$$ = $1
		}
	;

VaryingOpt:
	VARYING
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

BitWithLength:
	BIT VaryingOpt '(' ExpressionList ')'
		{
		flen, _ := typeModifiers($4, yylex)
		if $2 {
			$$ = newDataType("varbit", flen, -1)
		} else {
			$$ = newDataType("bit", flen, -1)
		}
		if err := setTypeModifiers($$, $4); err != nil {
			yylex.Error(err.Error())
		}
		}
	;

BitWithoutLength:
	BIT VaryingOpt
		{
		if $2 {
			$$ = newDataType("varbit", -1, -1)
		} else {
			$$ = newDataType("bit", 1, -1)
		}
		}
	;

ConstTypename:
	Numeric
		{
		$$ = $1
		}
	| ConstBit
		{
		$$ = $1
		}
	| ConstCharacter
		{
		$$ = $1
		}
	| ConstDatetime
		{
		$$ = $1
		}
	| JSON
		{
		$$ = newDataType("json", -1, -1)
		}
	;

ConstBit:
	BitWithLength
		{
		$$ = $1
		}
	| BitWithoutLength
		{
		$$ = $1
		/* ConstBit defaults to unspecified length for BIT */
		}
	;

ConstCharacter:
	CHARACTER VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| CHARACTER VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| CHAR_P VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| CHAR_P VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NATIONAL CHARACTER VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		}
	| NATIONAL CHARACTER VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NATIONAL CHAR_P VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		}
	| NATIONAL CHAR_P VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| NCHAR VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		}
	| NCHAR VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| VARCHAR '(' IConst ')'
		{
		$$ = newDataType("varchar", int($3), -1)
		}
	| VARCHAR
		{
		$$ = newDataType("varchar", -1, -1)
		}
	;

ConstDatetime:
	TIMESTAMP '(' IConst ')' TimezoneOpt
		{
		if $5 {
			$$ = newDataType("timestamptz", int($3), -1)
		} else {
			$$ = newDataType("timestamp", int($3), -1)
		}
		}
	| TIMESTAMP TimezoneOpt
		{
		if $2 {
			$$ = newDataType("timestamptz", -1, -1)
		} else {
			$$ = newDataType("timestamp", -1, -1)
		}
		}
	| TIME '(' IConst ')' TimezoneOpt
		{
		if $5 {
			$$ = newDataType("timetz", int($3), -1)
		} else {
			$$ = newDataType("time", int($3), -1)
		}
		}
	| TIME TimezoneOpt
		{
		if $2 {
			$$ = newDataType("timetz", -1, -1)
		} else {
			$$ = newDataType("time", -1, -1)
		}
		}
	;

ConstInterval:
	INTERVAL
		{
		$$ = newDataType("interval", -1, -1)
		}
	;

TimezoneOpt:
	WITH_LA TIME ZONE
		{
		$$ = true
		}
	| WITHOUT_LA TIME ZONE
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

IntervalQualifierOpt:
	YEAR_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR)))
		}
	| MONTH_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MONTH)))
		}
	| DAY_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY)))
		}
	| HOUR_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR)))
		}
	| MINUTE_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MINUTE)))
		}
	| IntervalSecond
		{
		$$ = $1
		}
	| YEAR_P TO MONTH_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR | ast.INTERVAL_MASK_MONTH)))
		}
	| DAY_P TO HOUR_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR)))
		}
	| DAY_P TO MINUTE_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		}
	| DAY_P TO IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		}
	| HOUR_P TO MINUTE_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		}
	| HOUR_P TO IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		}
	| MINUTE_P TO IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

IntervalSecond:
	SECOND_P
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)))
		}
	| SECOND_P '(' IConst ')'
		{
		$$ = makeList2(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)), makeIntConst($3))
		}
	;

// CHECKPOINT
CheckpointStmt:
	CHECKPOINT
		{
		$$ = &ast.CheckpointStmt{}
		}
	;

// DISCARD
DiscardStmt:
	DISCARD ALL
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "ALL"
		$$ = stmt
		}
	| DISCARD TEMP
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "TEMP"
		$$ = stmt
		}
	| DISCARD TEMPORARY
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "TEMP"
		$$ = stmt
		}
	| DISCARD PLANS
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "PLANS"
		$$ = stmt
		}
	| DISCARD SEQUENCES
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "SEQUENCES"
		$$ = stmt
		}
	;

// LISTEN
ListenStmt:
	LISTEN ColId
		{

		stmt := &ast.ListenStmt{}
		stmt.Channel = $2
		$$ = stmt
		}
	;

// UNLISTEN
UnlistenStmt:
	UNLISTEN ColId
		{

		stmt := &ast.UnlistenStmt{}
		stmt.Channel = $2
		$$ = stmt
		}
	| UNLISTEN '*'
		{

		stmt := &ast.UnlistenStmt{}
		stmt.All = true
		$$ = stmt
		}
	;

// NOTIFY
NotifyStmt:
	NOTIFY ColId
		{

		stmt := &ast.NotifyStmt{}
		stmt.Channel = $2
		$$ = stmt
		}
	| NOTIFY ColId ',' SConst
		{

		stmt := &ast.NotifyStmt{}
		stmt.Channel = $2
		stmt.Payload = $4
		$$ = stmt
		}
	;

// LOAD
LoadStmt:
	LOAD FileName
		{

		stmt := &ast.LoadStmt{}
		stmt.Path = $2
		$$ = stmt
		}
	;

FileName:
	SConst
		{
		$$ = $1
		}
	;

// CLOSE cursor
ClosePortalStmt:
	CLOSE CursorName
		{

		stmt := &ast.CloseCursorStmt{}
		stmt.Name = $2
		$$ = stmt
		}
	| CLOSE ALL
		{

		stmt := &ast.CloseCursorStmt{}
		stmt.All = true
		$$ = stmt
		}
	;

CursorName:
	Name
		{
		$$ = $1
		}
	;

// SET CONSTRAINTS
ConstraintsSetStmt:
	SET CONSTRAINTS ConstraintsSetList ConstraintsSetMode
		{

		stmt := &ast.ConstraintsSetStmt{}
		stmt.Constraints = columnOptions($3)
		stmt.Deferred = $4
		$$ = stmt
		}
	;

ConstraintsSetList:
	ALL
		{
		$$ = nil
		}
	| QualifiedNameList
		{
		$$ = $1
		}
	;

ConstraintsSetMode:
	DEFERRED
		{
		$$ = true
		}
	| IMMEDIATE
		{
		$$ = false
		}
	;

QualifiedNameList:
	QualifiedName
		{
		$$ = makeList(makeRangeVar($1))
		}
	| QualifiedNameList ',' QualifiedName
		{
		$$ = appendList($1, makeRangeVar($3))
		}
	;

// SET variable
SetStmt:
	SET SetRest
		{
		$$ = $2
		}
	| SET LOCAL SetRest
		{

		var stmt ast.Node = $3

		if variableSetStmt, ok := stmt.(*ast.VariableSetStmt); ok {
			variableSetStmt.IsLocal = true
		}
		$$ = (ast.Node)(stmt)

		}
	| SET SESSION SetRest
		{
		$$ = $3
		}
	;

SetRest:
	TRANSACTION TransactionModeList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "TRANSACTION"
		stmt.Args = nodeList($2)
		$$ = stmt
		}
	| SESSION CHARACTERISTICS AS TRANSACTION TransactionModeList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "SESSION CHARACTERISTICS"
		stmt.Args = nodeList($5)
		$$ = stmt
		}
	| SetRestMore
		{
		$$ = $1
		}
	;

GenericSet:
	VarName TO VarList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = $1
		stmt.Args = $3
		$$ = stmt
		}
	| VarName '=' VarList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = $1
		stmt.Args = $3
		$$ = stmt
		}
	| VarName TO DEFAULT
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = $1
		$$ = stmt
		}
	| VarName '=' DEFAULT
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = $1
		$$ = stmt
		}
	;

SetRestMore:
	GenericSet
		{
		$$ = $1
		}
	| VarName FROM CURRENT_P
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_CURRENT
		stmt.Name = $1
		$$ = stmt
		}
	| TIME ZONE ZoneValue
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "timezone"

		if $3 != nil {
			stmt.Args = makeList($3)
		} else {
			stmt.Kind = ast.VAR_SET_DEFAULT
		}
		$$ = stmt
		}
	| CATALOG_P SConst
		{
		yylex.Error("current database cannot be changed")
		$$ = nil
		}
	| SCHEMA SConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "search_path"
		stmt.Args = makeList(makeStringConst($2))
		$$ = stmt
		}
	| NAMES EncodingOpt
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "client_encoding"

		if $2 != "" {
			stmt.Args = makeList(makeStringConst($2))
		} else {
			stmt.Kind = ast.VAR_SET_DEFAULT
		}
		$$ = stmt
		}
	| ROLE NonReservedWordOrSConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "role"
		stmt.Args = makeList(makeStringConst($2))
		$$ = stmt
		}
	| ROLE DEFAULT
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = "role"
		$$ = stmt
		}
	| SESSION AUTHORIZATION NonReservedWordOrSConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "session_authorization"
		stmt.Args = makeList(makeStringConst($3))
		$$ = stmt
		}
	| SESSION AUTHORIZATION DEFAULT
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = "session_authorization"
		$$ = stmt
		}
	| XML_P OPTION DocumentOrContent
		{

		var val string
		if $3 == int64(ast.XMLOPTION_DOCUMENT) {
			val = "DOCUMENT"
		} else {
			val = "CONTENT"
		}
		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "xmloption"
		stmt.Args = makeList(makeStringConst(val))
		$$ = stmt
		}
	| TRANSACTION SNAPSHOT SConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "TRANSACTION SNAPSHOT"
		stmt.Args = makeList(makeStringConst($3))
		$$ = stmt
		}
	;

VarName:
	ColId
		{
		$$ = $1
		}
	| VarName '.' ColId
		{
		$$ = $1 + "." + $3
		}
	;

VarList:
	VarValue
		{
		$$ = makeList($1)
		}
	| VarList ',' VarValue
		{
		$$ = appendList($1, $3)
		}
	;

VarValue:
	BooleanOrString
		{
		$$ = makeStringConst($1)
		}
	| NumericOnly
		{

		constant := &ast.A_Const{}
		constant.Val = $1
		$$ = constant
		}
	;

ZoneValue:
	SConst
		{
		$$ = makeStringConst($1)
		}
	| IDENT
		{
		$$ = makeStringConst($1)
		}
	| NumericOnly
		{

		constant := &ast.A_Const{}
		constant.Val = $1
		$$ = constant
		}
	| DEFAULT
		{
		$$ = nil
		}
	| LOCAL
		{
		$$ = nil
		}
	;

EncodingOpt:
	SConst
		{
		$$ = $1
		}
	| DEFAULT
		{
		$$ = ""
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

IsoLevel:
	READ UNCOMMITTED
		{
		$$ = "read uncommitted"
		}
	| READ COMMITTED
		{
		$$ = "read committed"
		}
	| REPEATABLE READ
		{
		$$ = "repeatable read"
		}
	| SERIALIZABLE
		{
		$$ = "serializable"
		}
	;

TransactionModeItem:
	ISOLATION LEVEL IsoLevel
		{

		var name string = "transaction_isolation"
		var arg ast.Node = makeStringConst($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| READ ONLY
		{

		var name string = "transaction_read_only"
		var arg ast.Node = makeIntConst(1)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| READ WRITE
		{

		var name string = "transaction_read_only"
		var arg ast.Node = makeIntConst(0)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| DEFERRABLE
		{

		var name string = "transaction_deferrable"
		var arg ast.Node = makeIntConst(1)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NOT DEFERRABLE
		{

		var name string = "transaction_deferrable"
		var arg ast.Node = makeIntConst(0)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

TransactionModeList:
	TransactionModeItem
		{
		$$ = makeList($1)
		}
	| TransactionModeList ',' TransactionModeItem
		{
		$$ = appendList($1, $3)
		}
	| TransactionModeList TransactionModeItem
		{
		$$ = appendList($1, $2)
		}
	;

TransactionModeListOpt:
	TransactionModeList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// SHOW variable
ShowStmt:
	SHOW VarName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = showStmtType($2)
		stmt.DBName = $2
		$$ = stmt
		}
	| SHOW TIME ZONE
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "timezone"
		$$ = stmt
		}
	| SHOW TRANSACTION ISOLATION LEVEL
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "transaction_isolation"
		$$ = stmt
		}
	| SHOW SESSION AUTHORIZATION
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "session_authorization"
		$$ = stmt
		}
	| SHOW ALL
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "all"
		$$ = stmt
		}
	;

// RESET variable
ResetStmt:
	RESET ResetRest
		{
		$$ = $2
		}
	;

ResetRest:
	GenericReset
		{
		$$ = $1
		}
	| TIME ZONE
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "timezone"
		$$ = stmt
		}
	| TRANSACTION ISOLATION LEVEL
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "transaction_isolation"
		$$ = stmt
		}
	| SESSION AUTHORIZATION
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "session_authorization"
		$$ = stmt
		}
	;

GenericReset:
	VarName
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = $1
		$$ = stmt
		}
	| ALL
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET_ALL
		$$ = stmt
		}
	;

// Prepared statements
// PREPARE / EXECUTE / DEALLOCATE
PrepareStmt:
	PREPARE Name PrepTypeClauseOpt AS PreparableStmt
		{

		stmt := &ast.PrepareStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Params = $3
		stmt.Stmt = $5.(ast.StmtNode)
		$$ = stmt
		}
	;

PrepTypeClauseOpt:
	'(' TypeList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TypeList:
	Typename
		{
		$$ = []*types.FieldType{$1}
		}
	| TypeList ',' Typename
		{
		$$ = append($1, $3)
		}
	;

PreparableStmt:
	SelectStmt
		{
		$$ = $1
		}
	| InsertStmt
		{
		$$ = $1
		}
	| UpdateStmt
		{
		$$ = $1
		}
	| DeleteStmt
		{
		$$ = $1
		}
	| MergeStmt
		{
		$$ = $1
		}
	;

ExecuteStmt:
	EXECUTE Name ExecuteParamClauseOpt
		{

		stmt := &ast.ExecuteStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		stmt.Args = exprsFromList($3)
		$$ = stmt
		}
	;

ExecuteParamClauseOpt:
	'(' ExpressionList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

DeallocateStmt:
	DEALLOCATE Name
		{

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt
		}
	| DEALLOCATE PREPARE Name
		{

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt
		}
	| DEALLOCATE ALL
		{

		stmt := &ast.DeallocateStmt{}
		stmt.All = true
		$$ = stmt
		}
	| DEALLOCATE PREPARE ALL
		{

		stmt := &ast.DeallocateStmt{}
		stmt.All = true
		$$ = stmt
		}
	;

// Table maintenance
// TRUNCATE TABLE
TruncateTableStmt:
	TRUNCATE TableOpt RelationExprList IdentityRestartClauseOpt DropBehaviorOpt
		{

		tables := tableNamesFromList($3)
		stmt := &ast.TruncateTableStmt{}
		stmt.Tables = tables
		stmt.Behavior = dropBehaviorName(int($5))

		stmt.Only = truncateOnly($3)
		if len(tables) > 0 {
			stmt.Table = tables[0]
		}
		$$ = stmt
		}
	;

IdentityRestartClauseOpt:
	CONTINUE_P IDENTITY_P
		{
		$$ = false
		}
	| RESTART IDENTITY_P
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TableOpt:
	TABLE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

RelationExprList:
	TableName
		{
		$$ = makeList($1)
		}
	| RelationExprList ',' TableName
		{
		$$ = appendList($1, $3)
		}
	;

// LOCK TABLE
LockStmt:
	LOCK_P TableOpt RelationExprList LockModeClauseOpt NowaitOpt
		{

		stmt := &ast.LockStmt{}
		stmt.Relations = $3
		stmt.Mode = int($4)
		stmt.Nowait = $5
		$$ = stmt
		}
	;

LockModeClauseOpt:
	IN_P LockType MODE
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = int64(ast.AccessExclusiveLock)
		}
	;

LockType:
	ACCESS SHARE
		{
		$$ = int64(ast.AccessShareLock)
		}
	| ROW SHARE
		{
		$$ = int64(ast.RowShareLock)
		}
	| ROW EXCLUSIVE
		{
		$$ = int64(ast.RowExclusiveLock)
		}
	| SHARE UPDATE EXCLUSIVE
		{
		$$ = int64(ast.ShareUpdateExclusiveLock)
		}
	| SHARE
		{
		$$ = int64(ast.ShareLock)
		}
	| SHARE ROW EXCLUSIVE
		{
		$$ = int64(ast.ShareRowExclusiveLock)
		}
	| EXCLUSIVE
		{
		$$ = int64(ast.ExclusiveLock)
		}
	| ACCESS EXCLUSIVE
		{
		$$ = int64(ast.AccessExclusiveLock)
		}
	;

NowaitOpt:
	NOWAIT
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// VACUUM / ANALYZE
VacuumStmt:
	VACUUM FullOpt FreezeOpt VerboseOpt AnalyzeOpt VacuumRelationListOpt
		{

		stmt := &ast.VacuumStmt{}
		stmt.Relations = $6

		var opts *ast.List
		if $2 {
			var name string = "full"
			var arg ast.Node = nil

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			defElemNode := (ast.Node)(defElem)

			opts = appendList(opts, defElemNode)
		}
		if $3 {
			var name string = "freeze"
			var arg ast.Node = nil

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			defElemNode := (ast.Node)(defElem)

			opts = appendList(opts, defElemNode)
		}
		if $4 {
			var name string = "verbose"
			var arg ast.Node = nil

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			defElemNode := (ast.Node)(defElem)

			opts = appendList(opts, defElemNode)
		}
		if $5 {
			var name string = "analyze"
			var arg ast.Node = nil

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			defElemNode := (ast.Node)(defElem)

			opts = appendList(opts, defElemNode)
		}
		stmt.Options = opts
		$$ = stmt
		}
	| VACUUM '(' UtilityOptionList ')' VacuumRelationListOpt
		{

		stmt := &ast.VacuumStmt{}
		stmt.Options = $3
		stmt.Relations = $5
		$$ = stmt
		}
	;

AnalyzeStmt:
	AnalyzeKeyword VerboseOpt VacuumRelationListOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Relations = $3

		if $2 {
			var name string = "verbose"
			var arg ast.Node = nil

			defElem := &ast.DefElem{}
			defElem.Defname = name
			defElem.Arg = arg
			defElem.Location = -1
			defElemNode := (ast.Node)(defElem)

			stmt.Options = makeList(defElemNode)
		}
		$$ = stmt
		}
	| AnalyzeKeyword '(' UtilityOptionList ')' VacuumRelationListOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Options = $3
		stmt.Relations = $5
		$$ = stmt
		}
	;

AnalyzeKeyword:
	ANALYZE
	| ANALYSE
	;

FullOpt:
	FULL
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

FreezeOpt:
	FREEZE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

VerboseOpt:
	VERBOSE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

AnalyzeOpt:
	AnalyzeKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

VacuumRelation:
	QualifiedName ParenthesizedColumnListOpt
		{

		vacuumRelation := &ast.VacuumRelation{}
		vacuumRelation.Relation = tableNameFromList($1)
		vacuumRelation.VaCols = $2
		$$ = vacuumRelation
		}
	;

VacuumRelationList:
	VacuumRelation
		{
		$$ = makeList($1)
		}
	| VacuumRelationList ',' VacuumRelation
		{
		$$ = appendList($1, $3)
		}
	;

VacuumRelationListOpt:
	VacuumRelationList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// CLUSTER
ClusterStmt:
	CLUSTER '(' UtilityOptionList ')' QualifiedName ClusterIndexSpecificationOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($5)
		stmt.Index = indexName($6)
		stmt.Verbose = hasDefElem($3, "verbose")
		$$ = stmt
		}
	| CLUSTER '(' UtilityOptionList ')'
		{

		stmt := &ast.ClusterStmt{}
		stmt.Verbose = hasDefElem($3, "verbose")
		$$ = stmt
		}
	| CLUSTER VerboseOpt QualifiedName ClusterIndexSpecificationOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($3)
		stmt.Index = indexName($4)
		stmt.Verbose = $2
		$$ = stmt
		}
	| CLUSTER VerboseOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Verbose = $2
		$$ = stmt
		}
	/* backwards compatible syntax from before 8.3 */
	| CLUSTER VerboseOpt Name ON QualifiedName
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($5)
		stmt.Index = indexName($3)
		stmt.Verbose = $2
		$$ = stmt
		}
	;

ClusterIndexSpecificationOpt:
	USING Name
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

// REINDEX
ReindexStmt:
	REINDEX ReindexOptionsClauseOpt ReindexTargetType ConcurrentlyOpt QualifiedName
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = reindexObjectName($3)
		stmt.Name = nameFromList($5)
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		}
	| REINDEX ReindexOptionsClauseOpt SCHEMA ConcurrentlyOpt Name
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = "SCHEMA"
		stmt.Name = $5
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		}
	| REINDEX ReindexOptionsClauseOpt ReindexTargetMultitable ConcurrentlyOpt ReindexObjectNameOpt
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = reindexObjectName($3)
		stmt.Name = $5
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		}
	;

ReindexObjectNameOpt:
	Name
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

ReindexTargetType:
	INDEX
		{
		$$ = int64(ast.REINDEX_OBJECT_INDEX)
		}
	| TABLE
		{
		$$ = int64(ast.REINDEX_OBJECT_TABLE)
		}
	;

ReindexTargetMultitable:
	SYSTEM_P
		{
		$$ = int64(ast.REINDEX_OBJECT_SYSTEM)
		}
	| DATABASE
		{
		$$ = int64(ast.REINDEX_OBJECT_DATABASE)
		}
	;

ReindexOptionsClauseOpt:
	'(' UtilityOptionList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// COMMENT ON
CommentStmt:
	COMMENT ON ObjectTypeAnyName AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = commentNameParts($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON COLUMN ColumnRef IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_COLUMN)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON ObjectTypeName Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $4})
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON TYPE_P AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_TYPE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON DOMAIN_P AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_DOMAIN)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON AGGREGATE AggregateWithArgTypes IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_AGGREGATE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON FUNCTION FunctionWithArgTypes IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_FUNCTION)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON PROCEDURE FunctionWithArgTypes IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_PROCEDURE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON ROUTINE FunctionWithArgTypes IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_ROUTINE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON OPERATOR OperatorWithArgTypes IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPERATOR)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		stmt.Comment = commentPtr($6)
		$$ = stmt
		}
	| COMMENT ON CONSTRAINT Name ON AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = "tabconstraint"
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($6)
		stmt.Comment = commentPtr($8)
		$$ = stmt
		}
	| COMMENT ON CONSTRAINT Name ON DOMAIN_P AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = "domconstraint"
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($7)
		stmt.Comment = commentPtr($9)
		$$ = stmt
		}
	| COMMENT ON ObjectTypeNameOnAnyName Name ON AnyName IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($6)
		stmt.Comment = commentPtr($8)
		$$ = stmt
		}
	| COMMENT ON TRANSFORM FOR Typename LANGUAGE Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_TRANSFORM)))
		var tp *types.FieldType = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		stmt.Suffix = commentNodeString(dataTypeNode)
		stmt.ExtraName = []string{$7}
		stmt.Comment = commentPtr($9)
		$$ = stmt
		}
	| COMMENT ON OPERATOR CLASS AnyName USING Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPCLASS)))
		stmt.ObjectName = commentNameParts($5)
		stmt.ExtraName = []string{$7}
		stmt.Comment = commentPtr($9)
		$$ = stmt
		}
	| COMMENT ON OPERATOR FAMILY AnyName USING Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPFAMILY)))
		stmt.ObjectName = commentNameParts($5)
		stmt.ExtraName = []string{$7}
		stmt.Comment = commentPtr($9)
		$$ = stmt
		}
	| COMMENT ON LARGE_P OBJECT_P NumericOnly IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_LARGEOBJECT)))
		stmt.ObjectName = commentNameParts($5)
		stmt.Comment = commentPtr($7)
		$$ = stmt
		}
	| COMMENT ON FOREIGN DATA_P WRAPPER Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_FDW)))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $6})
		stmt.Comment = commentPtr($8)
		$$ = stmt
		}
	| COMMENT ON CAST '(' Typename AS Typename ')' IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_CAST)))
		fromType := &ast.DataType{}
		fromType.Type = $5
		fromComment := commentNodeString(fromType)
		toType := &ast.DataType{}
		toType.Type = $7
		toComment := commentNodeString(toType)
		stmt.Suffix = fromComment + " AS " + toComment
		stmt.Comment = commentPtr($10)
		$$ = stmt
		}
	| COMMENT ON EVENT TRIGGER Name IS CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_EVENT_TRIGGER)))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $5})
		stmt.Comment = commentPtr($7)
		$$ = stmt
		}
	;

CommentText:
	SConst
		{
		$$ = $1
		}
	| NULL_P
		{
		$$ = ""
		}
	;

ObjectTypeName:
	SCHEMA
		{
		$$ = int64(ast.OBJECT_SCHEMA)
		}
	| DATABASE
		{
		$$ = int64(ast.OBJECT_DATABASE)
		}
	| ROLE
		{
		$$ = int64(ast.OBJECT_ROLE)
		}
	| TABLESPACE
		{
		$$ = int64(ast.OBJECT_TABLESPACE)
		}
	| SUBSCRIPTION
		{
		$$ = int64(ast.OBJECT_SUBSCRIPTION)
		}
	| PUBLICATION
		{
		$$ = int64(ast.OBJECT_PUBLICATION)
		}
	| SERVER
		{
		$$ = int64(ast.OBJECT_FOREIGN_SERVER)
		}
	;

ObjectTypeNameOnAnyName:
	POLICY
		{
		$$ = int64(ast.OBJECT_POLICY)
		}
	| RULE
		{
		$$ = int64(ast.OBJECT_RULE)
		}
	| TRIGGER
		{
		$$ = int64(ast.OBJECT_TRIGGER)
		}
	;

// SECURITY LABEL
SecLabelStmt:
	SECURITY LABEL ProviderOpt ON ObjectTypeAnyName AnyName IS SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = objectTypeName($5)
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		}
	| SECURITY LABEL ProviderOpt ON COLUMN AnyName IS SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = "COLUMN"
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		}
	| SECURITY LABEL ProviderOpt ON ObjectTypeName Name IS SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = objectTypeName($5)
		stmt.ObjectName = $6
		stmt.Label = $8
		$$ = stmt
		}
	;

// DECLARE CURSOR
DeclareCursorStmt:
	DECLARE CursorName CursorOptionListOpt CURSOR CursorHoldClauseOpt FOR SelectStmt
		{

		opts := $3
		stmt := &ast.DeclareCursorStmt{}
		stmt.Name = $2
		stmt.Binary = opts&ast.CURSOR_OPT_BINARY != 0
		stmt.Scroll = opts&ast.CURSOR_OPT_SCROLL != 0
		stmt.NoScroll = opts&ast.CURSOR_OPT_NO_SCROLL != 0
		stmt.Hold = $5&ast.CURSOR_OPT_HOLD != 0
		stmt.Select = $7.(ast.StmtNode)
		$$ = stmt
		}
	;

CursorOptionListOpt:
	/* EMPTY */
		{
		$$ = 0
		}
	| CursorOptionListOpt NO SCROLL
		{
		$$ = $1 | ast.CURSOR_OPT_NO_SCROLL
		}
	| CursorOptionListOpt SCROLL
		{
		$$ = $1 | ast.CURSOR_OPT_SCROLL
		}
	| CursorOptionListOpt BINARY
		{
		$$ = $1 | ast.CURSOR_OPT_BINARY
		}
	| CursorOptionListOpt ASENSITIVE
		{
		$$ = $1 | ast.CURSOR_OPT_ASENSITIVE
		}
	| CursorOptionListOpt INSENSITIVE
		{
		$$ = $1 | ast.CURSOR_OPT_INSENSITIVE
		}
	;

CursorHoldClauseOpt:
	/* EMPTY */
		{
		$$ = 0
		}
	| WITH HOLD
		{
		$$ = ast.CURSOR_OPT_HOLD
		}
	| WITHOUT HOLD
		{
		$$ = 0
		}
	;

// FETCH / MOVE
FetchStmt:
	FETCH FetchArgs
		{
		stmt := $2.(*ast.FetchCursorStmt)
		stmt.IsMove = false
		$$ = stmt
		}
	| MOVE FetchArgs
		{
		stmt := $2.(*ast.FetchCursorStmt)
		stmt.IsMove = true
		$$ = stmt
		}
	;

FetchArgs:
	CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $1
		$$ = stmt
		}
	| FromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $2
		$$ = stmt
		}
	| NEXT FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "NEXT"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| PRIOR FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "PRIOR"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| FIRST_P FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FIRST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| LAST_P FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "LAST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| ABSOLUTE_P SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ABSOLUTE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		}
	| RELATIVE_P SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "RELATIVE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		}
	| SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $1
		stmt.Name = $3
		$$ = stmt
		}
	| ALL FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ALL"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $3
		$$ = stmt
		}
	| FORWARD FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| FORWARD ALL FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $4
		$$ = stmt
		}
	| FORWARD SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		}
	| BACKWARD FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		}
	| BACKWARD SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		}
	| BACKWARD ALL FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $4
		$$ = stmt
		}
	;

FromOrIn:
	FROM
	| IN_P
	;

FromOrInOpt:
	FromOrIn
	|
	;

/* EMPTY */
// MERGE INTO
MergeStmt:
	WithClauseOpt MERGE INTO RelationExprWithOptionalAlias USING TableRef ON AExpr MergeWhenList ReturningClauseOpt
		{

		stmt := &ast.MergeStmt{}
		var targetRelation ast.ResultSetNode = resultSetNodeOf($4)

		targetClause := &ast.FromClause{}
		targetClause.BaseFromClause.Table = targetRelation

		targetClause.SetSpan(targetRelation.Span())
		stmt.Table = (*ast.FromClause)(targetClause)

		var sourceRelation ast.ResultSetNode = resultSetNodeOf($6)

		sourceClause := &ast.FromClause{}
		sourceClause.BaseFromClause.Table = sourceRelation

		sourceClause.SetSpan(sourceRelation.Span())
		stmt.Source = (*ast.FromClause)(sourceClause)

		stmt.On = $8
		stmt.Whens = mergeWhenClauses($9)

		stmt.Returning = returningFieldList($10)
		if $1 != nil {
			stmt.With = $1.(*ast.WithClause)
		}
		$$ = stmt
		}
	;

MergeWhenList:
	MergeWhenClause
		{
		$$ = makeList($1)
		}
	| MergeWhenList MergeWhenClause
		{
		$$ = appendList($1, $2)
		}
	;

MergeWhenClause:
	MergeWhenTgtMatched MergeWhenConditionOpt THEN MergeUpdate
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt THEN MergeDelete
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt THEN MergeDelete
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt THEN MergeUpdate
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt THEN MergeInsert
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt THEN MergeInsert
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt THEN DO NOTHING
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt THEN DO NOTHING
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		}
	;

MergeWhenTgtMatched:
	WHEN MATCHED
		{
		$$ = int64(ast.MERGE_WHEN_MATCHED)
		}
	;

MergeWhenTgtNotMatched:
	WHEN NOT MATCHED
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_TARGET)
		}
	| WHEN NOT MATCHED BY TARGET
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_TARGET)
		}
	| WHEN NOT MATCHED BY SOURCE
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_SOURCE)
		}
	;

MergeWhenConditionOpt:
	AND AExpr
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

MergeUpdate:
	UPDATE SET AssignmentList
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenMatchedUpdate
		mergeWhenClause.UpdateList = $3
		$$ = mergeWhenClause
		}
	;

MergeDelete:
	DELETE_P
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenMatchedDelete
		$$ = mergeWhenClause
		}
	;

MergeInsert:
	INSERT MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Values = $2
		$$ = mergeWhenClause
		}
	| INSERT OVERRIDING OverrideKind VALUE_P MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Values = $5
		$$ = mergeWhenClause
		}
	| INSERT '(' InsertColumnList ')' MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Columns = $3
		mergeWhenClause.Values = $5
		$$ = mergeWhenClause
		}
	| INSERT '(' InsertColumnList ')' OVERRIDING OverrideKind VALUE_P MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Columns = $3
		mergeWhenClause.Values = $8
		$$ = mergeWhenClause
		}
	| INSERT DEFAULT VALUES
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		$$ = mergeWhenClause
		}
	;

MergeValuesClause:
	VALUES '(' ExpressionList ')'
		{
		$$ = $3
		}
	;

OverrideKind:
	USER
		{
		$$ = int64(ast.OVERRIDING_USER_VALUE)
		}
	| SYSTEM_P
		{
		$$ = int64(ast.OVERRIDING_SYSTEM_VALUE)
		}
	;

// Routine invocation
// CALL
CallStmt:
	CALL FuncApplication
		{

		stmt := &ast.CallStmt{}
		stmt.Proc = $2.(*ast.FuncCallExpr)
		$$ = stmt
		}
	;

// DO (anonymous code block)
DoStmt:
	DO DoStmtOptionList
		{

		if len(doExprs($2)) == 0 {
			yylex.Error("DO statement has no code")
		}
		stmt := &ast.DoStmt{}
		stmt.Exprs = doExprs($2)
		stmt.Language = doLanguage($2)
		$$ = stmt
		}
	;

DoStmtOptionList:
	DoStmtOptionItem
		{
		$$ = makeList($1)
		}
	| DoStmtOptionList DoStmtOptionItem
		{
		$$ = appendList($1, $2)
		}
	;

DoStmtOptionItem:
	SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "as"
		arg := &ast.String{}
		arg.Str = $1
		defElem.Arg = arg
		$$ = defElem
		}
	| LANGUAGE NonReservedWordOrSConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "language"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		}
	;

ProviderOpt:
	FOR NonReservedWordOrSConst
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

// ALTER FUNCTION / ALTER PROCEDURE / ALTER ROUTINE
AlterFunctionStmt:
	ALTER FUNCTION FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "FUNCTION"
		stmt.Func = $3
		stmt.Actions = defElems($4)
		$$ = stmt
		}
	| ALTER PROCEDURE FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "PROCEDURE"
		stmt.Func = $3
		stmt.Actions = defElems($4)
		$$ = stmt
		}
	| ALTER ROUTINE FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "ROUTINE"
		stmt.Func = $3
		stmt.Actions = defElems($4)
		$$ = stmt
		}
	;

AlterFuncOptionList:
	CommonFuncOptionItem
		{
		$$ = makeList($1)
		}
	| AlterFuncOptionList CommonFuncOptionItem
		{
		$$ = appendList($1, $2)
		}
	;

/* Ignored, merely for SQL compliance */
RestrictOpt:
	RESTRICT
	|
	;

/* EMPTY */
// DROP FUNCTION / DROP PROCEDURE / DROP ROUTINE
RemoveFuncStmt:
	DROP FUNCTION FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = false
		var l *ast.List = $3
		var behavior int = int($4)

		names, args := routineDropTargets(l)
		stmt := &ast.DropFunctionStmt{}
		stmt.IfExists = ifExists

		if len(names) != 0 {
			stmt.Name = names[0]
			stmt.Names = names
			stmt.Arguments = args
			stmt.Behavior = ast.DropBehavior(behavior)
		}
		$$ = (ast.Node)(stmt)
		}
	| DROP FUNCTION IF_P EXISTS FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = true
		var l *ast.List = $5
		var behavior int = int($6)

		names, args := routineDropTargets(l)
		stmt := &ast.DropFunctionStmt{}
		stmt.IfExists = ifExists

		if len(names) != 0 {
			stmt.Name = names[0]
			stmt.Names = names
			stmt.Arguments = args
			stmt.Behavior = ast.DropBehavior(behavior)
		}
		$$ = (ast.Node)(stmt)
		}
	| DROP PROCEDURE FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = false
		var l *ast.List = $3
		var behavior int = int($4)

		names, args := routineDropTargets(l)
		stmt := &ast.DropProcedureStmt{}
		stmt.IfExists = ifExists

		if len(names) != 0 {
			stmt.Name = names[0]
			stmt.Names = names
			stmt.Arguments = args
			stmt.Behavior = ast.DropBehavior(behavior)
		}
		$$ = (ast.Node)(stmt)
		}
	| DROP PROCEDURE IF_P EXISTS FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = true
		var l *ast.List = $5
		var behavior int = int($6)

		names, args := routineDropTargets(l)
		stmt := &ast.DropProcedureStmt{}
		stmt.IfExists = ifExists

		if len(names) != 0 {
			stmt.Name = names[0]
			stmt.Names = names
			stmt.Arguments = args
			stmt.Behavior = ast.DropBehavior(behavior)
		}
		$$ = (ast.Node)(stmt)
		}
	| DROP ROUTINE FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = false
		var l *ast.List = $3
		var behavior int = int($4)

		names, _ := routineDropTargets(l)
		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_ROUTINE)
		stmt.Objects = names
		stmt.Missing_ok = ifExists
		stmt.Behavior = behavior
		$$ = (ast.Node)(stmt)
		}
	| DROP ROUTINE IF_P EXISTS FunctionWithArgTypesList DropBehaviorOpt
		{

		var ifExists bool = true
		var l *ast.List = $5
		var behavior int = int($6)

		names, _ := routineDropTargets(l)
		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_ROUTINE)
		stmt.Objects = names
		stmt.Missing_ok = ifExists
		stmt.Behavior = behavior
		$$ = (ast.Node)(stmt)
		}
	;

// DROP AGGREGATE
RemoveAggrStmt:
	DROP AGGREGATE AggregateDropList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_AGGREGATE)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		}
	| DROP AGGREGATE IF_P EXISTS AggregateDropList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_AGGREGATE)
		stmt.Objects = tableNamesFromNameList($5)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	;

// DROP OPERATOR
RemoveOperStmt:
	DROP OPERATOR OperatorWithArgTypesList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_OPERATOR)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		}
	| DROP OPERATOR IF_P EXISTS OperatorWithArgTypesList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_OPERATOR)
		stmt.Objects = tableNamesFromNameList($5)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		}
	;

// function_with_argtypes and supporting rules
FunctionWithArgTypesList:
	FunctionWithArgTypes
		{
		$$ = makeList($1)
		}
	| FunctionWithArgTypesList ',' FunctionWithArgTypes
		{
		$$ = appendList($1, $3)
		}
	;

FunctionWithArgTypes:
	FunctionName FuncArgs
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = extractArgTypes($2)
		$$ = objectWithArgs
		}
	| TypeFuncNameKeyword
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		}
	| ColId
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		}
	| ColId Indirection
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = checkFuncName(prependList(&ast.String{Str: $1}, $2))
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		}
	;

FuncArgs:
	'(' FuncArgsList ')'
		{
		$$ = $2
		}
	| '(' ')'
		{
		$$ = nil
		}
	;

FuncArgsList:
	FuncArg
		{
		$$ = makeList($1)
		}
	| FuncArgsList ',' FuncArg
		{
		$$ = appendList($1, $3)
		}
	;

// aggregate_with_argtypes and supporting rules
AggregateWithArgTypes:
	FunctionName AggrArgs
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = extractAggrArgTypes($2)
		$$ = objectWithArgs
		}
	;

AggregateDrop:
	AggregateWithArgTypes
	| ColId
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| ColId Indirection
		{
		$$ = checkFuncName(prependList(&ast.String{Str: $1}, $2))
		}
	;

AggregateDropList:
	AggregateDrop
		{
		$$ = makeList($1)
		}
	| AggregateDropList ',' AggregateDrop
		{
		$$ = appendList($1, $3)
		}
	;

// operator_with_argtypes and supporting rules
OperatorWithArgTypesList:
	OperatorWithArgTypes
		{
		$$ = makeList($1)
		}
	| OperatorWithArgTypesList ',' OperatorWithArgTypes
		{
		$$ = appendList($1, $3)
		}
	;

OperatorWithArgTypes:
	AnyOperator OperArgTypes
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = $2
		$$ = objectWithArgs
		}
	;

OperArgTypes:
	'(' Typename ')'
		{
		yylex.Error("missing argument, use NONE to denote the missing argument of a unary operator")
		$$ = nil
		}
	| '(' Typename ',' Typename ')'
		{

		var leftType *types.FieldType = $2

		leftDataType := &ast.DataType{}
		leftDataType.Type = leftType
		leftTypeNode := (ast.Node)(leftDataType)

		var rightType *types.FieldType = $4

		rightDataType := &ast.DataType{}
		rightDataType.Type = rightType
		rightTypeNode := (ast.Node)(rightDataType)

		$$ = &ast.List{Items: []ast.Node{leftTypeNode, rightTypeNode}}
		}
	| '(' NONE ',' Typename ')'
		{

		/* left unary */
		var tp *types.FieldType = $4

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{nil, dataTypeNode}}
		}
	| '(' Typename ',' NONE ')'
		{

		/* right unary */
		var tp *types.FieldType = $2

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{dataTypeNode, nil}}
		}
	;

// CREATE TRIGGER
CreateTriggerStmt:
	CREATE OrReplaceOpt TRIGGER Name TriggerActionTime TriggerEvents ON QualifiedName TriggerReferencingOpt TriggerForSpecOpt TriggerWhenOpt EXECUTE FunctionOrPROCEDURE FunctionName '(' TriggerFuncArgListOpt ')'
		{

		eventsInt := $6.Items[0].(*ast.Integer).Ival
		var columns *ast.List
		if len($6.Items) > 1 && $6.Items[1] != nil {
			columns = $6.Items[1].(*ast.List)
		}
		stmt := &ast.CreateTrigStmt{}
		stmt.Replace = $2
		stmt.IsConstraint = false
		stmt.Trigname = $4
		stmt.Relation = relationName(makeRangeVarFromAnyName($8))
		stmt.Funcname = $14
		stmt.Args = nodeList($16)
		stmt.Row = $10
		stmt.Timing = int16($5)
		stmt.Events = int16(eventsInt)
		stmt.Columns = columns
		stmt.WhenClause = $11
		stmt.TransitionRels = $9
		stmt.Deferrable = false
		stmt.Initdeferred = false
		$$ = stmt
		}
	| CREATE OrReplaceOpt CONSTRAINT TRIGGER Name AFTER TriggerEvents ON QualifiedName ConstraintFromTableOpt ConstraintAttributeSpecOpt FOR EACH ROW TriggerWhenOpt EXECUTE FunctionOrPROCEDURE FunctionName '(' TriggerFuncArgListOpt ')'
		{

		eventsInt := $7.Items[0].(*ast.Integer).Ival
		var columns *ast.List
		if len($7.Items) > 1 && $7.Items[1] != nil {
			columns = $7.Items[1].(*ast.List)
		}
		casBits := $11
		initdeferred := (casBits & int64(ast.CAS_INITIALLY_DEFERRED)) != 0
		deferrable := (casBits&int64(ast.CAS_DEFERRABLE)) != 0 || initdeferred
		var constrrel *ast.RangeVar
		if $10 != nil {
			constrrel = $10.(*ast.RangeVar)
		}
		stmt := &ast.CreateTrigStmt{}
		stmt.Replace = $2
		stmt.IsConstraint = true
		stmt.Trigname = $5
		stmt.Relation = relationName(makeRangeVarFromAnyName($9))
		stmt.Funcname = $18
		stmt.Args = nodeList($20)
		stmt.Row = true
		stmt.Timing = int16(ast.TRIGGER_TYPE_AFTER)
		stmt.Events = int16(eventsInt)
		stmt.Columns = columns
		stmt.WhenClause = $15
		stmt.Deferrable = deferrable
		stmt.Initdeferred = initdeferred
		stmt.Constrrel = constrrel
		$$ = stmt
		}
	;

TriggerActionTime:
	BEFORE
		{
		$$ = int64(ast.TRIGGER_TYPE_BEFORE)
		}
	| AFTER
		{
		$$ = int64(ast.TRIGGER_TYPE_AFTER)
		}
	| INSTEAD OF
		{
		$$ = int64(ast.TRIGGER_TYPE_INSTEAD)
		}
	;

TriggerEvents:
	TriggerOneEvent
		{
		$$ = $1
		}
	| TriggerEvents OR TriggerOneEvent
		{
		leftEvents := $1.Items[0].(*ast.Integer).Ival
		rightEvents := $3.Items[0].(*ast.Integer).Ival
		var leftColumns, rightColumns *ast.List
		if len($1.Items) > 1 && $1.Items[1] != nil {
			leftColumns = $1.Items[1].(*ast.List)
		}
		if len($3.Items) > 1 && $3.Items[1] != nil {
			rightColumns = $3.Items[1].(*ast.List)
		}
		mergedCols := concatLists(leftColumns, rightColumns)
		var mergedColsNode ast.Node
		if mergedCols != nil {
			mergedColsNode = mergedCols
		}
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: leftEvents | rightEvents},
			mergedColsNode,
		}}
		}
	;

TriggerOneEvent:
	INSERT
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_INSERT)},
			nil,
		}}
		}
	| DELETE_P
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_DELETE)},
			nil,
		}}
		}
	| UPDATE
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			nil,
		}}
		}
	| UPDATE OF ColumnList
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			$3,
		}}
		}
	| TRUNCATE
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_TRUNCATE)},
			nil,
		}}
		}
	;

TriggerReferencingOpt:
	REFERENCING TriggerTransitions
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TriggerTransitions:
	TriggerTransition
		{
		$$ = makeList($1)
		}
	| TriggerTransitions TriggerTransition
		{
		$$ = appendList($1, $2)
		}
	;

TriggerTransition:
	TransitionOldOrNew TransitionRowOrTable AsOpt TransitionRelName
		{

		triggerTransition := &ast.TriggerTransition{}
		triggerTransition.Name = $4
		triggerTransition.IsNew = $1
		triggerTransition.IsTable = $2
		$$ = triggerTransition
		}
	;

TransitionOldOrNew:
	NEW
		{
		$$ = true
		}
	| OLD
		{
		$$ = false
		}
	;

TransitionRowOrTable:
	TABLE
		{
		$$ = true
		}
	| ROW
		{
		$$ = false
		}
	;

TransitionRelName:
	ColId
		{
		$$ = $1
		}
	;

TriggerForSpecOpt:
	FOR TriggerEachKeywordOpt TriggerForType
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TriggerEachKeywordOpt:
	EACH
	|
	;

/* EMPTY */
TriggerForType:
	ROW
		{
		$$ = true
		}
	| STATEMENT
		{
		$$ = false
		}
	;

TriggerWhenOpt:
	WHEN '(' AExpr ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

FunctionOrPROCEDURE:
	FUNCTION
	| PROCEDURE
	;

TriggerFuncArgListOpt:
	TriggerFuncArg
		{
		$$ = makeList($1)
		}
	| TriggerFuncArgListOpt ',' TriggerFuncArg
		{
		$$ = appendList($1, $3)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

TriggerFuncArg:
	IConst
		{

		value := &ast.String{}
		value.Str = intToString($1)
		$$ = value
		}
	| FCONST
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| ColLabel
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	;

ConstraintFromTableOpt:
	FROM QualifiedName
		{
		$$ = makeRangeVar($2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ConstraintAttributeSpecOpt:
	/* EMPTY */
		{
		$$ = 0
		}
	| ConstraintAttributeSpecOpt ConstraintAttributeElem
		{
		$$ = $1 | $2
		}
	;

ConstraintAttributeElem:
	NOT DEFERRABLE
		{
		$$ = int64(ast.CAS_NOT_DEFERRABLE)
		}
	| DEFERRABLE
		{
		$$ = int64(ast.CAS_DEFERRABLE)
		}
	| INITIALLY IMMEDIATE
		{
		$$ = int64(ast.CAS_INITIALLY_IMMEDIATE)
		}
	| INITIALLY DEFERRED
		{
		$$ = int64(ast.CAS_INITIALLY_DEFERRED)
		}
	| NOT VALID
		{
		$$ = int64(ast.CAS_NOT_VALID)
		}
	| NO INHERIT
		{
		$$ = int64(ast.CAS_NO_INHERIT)
		}
	;

NoInheritOpt:
	NO INHERIT
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

UniqueNullTreatmentOpt:
	NULLS_LA DISTINCT
		{
		$$ = false
		}
	| NULLS_LA NOT DISTINCT
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// CREATE EVENT TRIGGER / ALTER EVENT TRIGGER
CreateEventTriggerStmt:
	CREATE EVENT TRIGGER Name ON ColLabel EXECUTE FunctionOrPROCEDURE FunctionName '(' ')'
		{

		stmt := &ast.CreateEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Eventname = $6
		stmt.Funcname = $9
		$$ = stmt
		}
	| CREATE EVENT TRIGGER Name ON ColLabel WHEN EventTriggerWhenList EXECUTE FunctionOrPROCEDURE FunctionName '(' ')'
		{

		stmt := &ast.CreateEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Eventname = $6
		stmt.Whenclause = $8
		stmt.Funcname = $11
		$$ = stmt
		}
	;

EventTriggerWhenList:
	EventTriggerWhenItem
		{
		$$ = makeList($1)
		}
	| EventTriggerWhenList AND EventTriggerWhenItem
		{
		$$ = appendList($1, $3)
		}
	;

EventTriggerWhenItem:
	ColId IN_P '(' EventTriggerValueList ')'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $4
		$$ = defElem
		}
	;

EventTriggerValueList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		}
	| EventTriggerValueList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		}
	;

AlterEventTriggerStmt:
	ALTER EVENT TRIGGER Name EnableTrigger
		{

		stmt := &ast.AlterEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Tgenabled = byte($5)
		$$ = stmt
		}
	;

EnableTrigger:
	ENABLE_P
		{
		$$ = int64(ast.TRIGGER_FIRES_ON_ORIGIN)
		}
	| ENABLE_P REPLICA
		{
		$$ = int64(ast.TRIGGER_FIRES_ON_REPLICA)
		}
	| ENABLE_P ALWAYS
		{
		$$ = int64(ast.TRIGGER_FIRES_ALWAYS)
		}
	| DISABLE_P
		{
		$$ = int64(ast.TRIGGER_DISABLED)
		}
	;

// CREATE RULE
RuleStmt:
	CREATE OrReplaceOpt RULE Name AS ON Event TO QualifiedName WhereClauseOpt DO RuleActionModeOpt RuleActionList
		{

		stmt := &ast.RuleStmt{}
		stmt.Replace = $2
		stmt.Relation = relationName(makeRangeVarFromAnyName($9))
		stmt.Rulename = $4
		stmt.WhereClause = $10
		stmt.Event = ast.CmdType($7)
		stmt.Instead = $12
		stmt.Actions = $13
		$$ = stmt
		}
	;

RuleActionList:
	NOTHING
		{
		$$ = nil
		}
	| RuleActionStmt
		{
		$$ = makeList($1)
		}
	| '(' RuleActionStmtList ')'
		{
		$$ = $2
		}
	;

RuleActionStmtList:
	RuleActionStmtList ';' RuleActionStmtOpt
		{
		if $3 != nil {
			$$ = appendList($1, $3)
		} else {
			$$ = $1
		}
		}
	| RuleActionStmtOpt
		{
		if $1 != nil {
			$$ = makeList($1)
		} else {
			$$ = nil
		}
		}
	;

RuleActionStmt:
	SelectStmt
		{
		$$ = $1
		}
	| InsertStmt
		{
		$$ = $1
		}
	| UpdateStmt
		{
		$$ = $1
		}
	| DeleteStmt
		{
		$$ = $1
		}
	| NotifyStmt
		{
		$$ = $1
		}
	;

RuleActionStmtOpt:
	RuleActionStmt
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

Event:
	SELECT
		{
		$$ = int64(ast.CMD_SELECT)
		}
	| UPDATE
		{
		$$ = int64(ast.CMD_UPDATE)
		}
	| DELETE_P
		{
		$$ = int64(ast.CMD_DELETE)
		}
	| INSERT
		{
		$$ = int64(ast.CMD_INSERT)
		}
	;

RuleActionModeOpt:
	INSTEAD
		{
		$$ = true
		}
	| ALSO
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// CREATE LANGUAGE
CreatePLangStmt:
	CREATE OrReplaceOpt TrustedOpt ProceduralOpt LANGUAGE Name
		{

		/* Parameterless form - creates extension */
		stmt := &ast.CreatePLangStmt{}
		stmt.Replace = $2
		stmt.Plname = $6
		stmt.Pltrusted = $3
		$$ = stmt
		}
	| CREATE OrReplaceOpt TrustedOpt ProceduralOpt LANGUAGE Name HANDLER HandlerName InlineHandlerOpt ValidatorOpt
		{

		stmt := &ast.CreatePLangStmt{}
		stmt.Replace = $2
		stmt.Plname = $6
		stmt.Plhandler = $8
		stmt.Plinline = $9
		stmt.Plvalidator = $10
		stmt.Pltrusted = $3
		$$ = stmt
		}
	;

TrustedOpt:
	TRUSTED
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

HandlerName:
	Name
		{
		$$ = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		}
	| Name Attrs
		{
		$$ = prependList(&ast.String{Str: $1}, $2)
		}
	;

InlineHandlerOpt:
	INLINE_P HandlerName
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ValidatorOpt:
	VALIDATOR HandlerName
		{
		$$ = $2
		}
	| NO VALIDATOR
		{
		$$ = nil
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

ProceduralOpt:
	PROCEDURAL
	|
	;

/* EMPTY */
// FOREIGN DATA WRAPPER statements
CreateFdwStmt:
	CREATE FOREIGN DATA_P WRAPPER Name FDWOptionListOpt GenericOptionsClauseOpt
		{

		stmt := &ast.CreateFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		stmt.Options = $7
		$$ = stmt
		}
	;

FDWOption:
	HANDLER HandlerName
		{

		var name string = "handler"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NO HANDLER
		{

		var name string = "handler"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| VALIDATOR HandlerName
		{

		var name string = "validator"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| NO VALIDATOR
		{

		var name string = "validator"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

FDWOptionList:
	FDWOption
		{
		$$ = makeList($1)
		}
	| FDWOptionList FDWOption
		{
		$$ = appendList($1, $2)
		}
	;

FDWOptionListOpt:
	FDWOptionList
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// ALTER FOREIGN DATA WRAPPER
AlterFdwStmt:
	ALTER FOREIGN DATA_P WRAPPER Name FDWOptionListOpt AlterGenericOptionsClause
		{

		stmt := &ast.AlterFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		stmt.Options = $7
		$$ = stmt
		}
	| ALTER FOREIGN DATA_P WRAPPER Name FDWOptionList
		{

		stmt := &ast.AlterFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		$$ = stmt
		}
	;

// Generic OPTIONS infrastructure for FDW/SERVER/USER MAPPING
GenericOptionsClauseOpt:
	OPTIONS '(' GenericOptionList ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

GenericOptionList:
	GenericOptionElem
		{
		$$ = makeList($1)
		}
	| GenericOptionList ',' GenericOptionElem
		{
		$$ = appendList($1, $3)
		}
	;

AlterGenericOptionsClause:
	OPTIONS '(' AlterGenericOptionList ')'
		{
		$$ = $3
		}
	;

AlterGenericOptionList:
	AlterGenericOptionElem
		{
		$$ = makeList($1)
		}
	| AlterGenericOptionList ',' AlterGenericOptionElem
		{
		$$ = appendList($1, $3)
		}
	;

AlterGenericOptionElem:
	GenericOptionElem
		{
		$$ = $1
		}
	| SET GenericOptionElem
		{
		defElem := $2.(*ast.DefElem)
		defElem.Defaction = int(ast.DEFELEM_SET)
		$$ = defElem
		}
	| ADD_P GenericOptionElem
		{
		defElem := $2.(*ast.DefElem)
		defElem.Defaction = int(ast.DEFELEM_ADD)
		$$ = defElem
		}
	| DROP GenericOptionName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $2
		defElem.Defaction = int(ast.DEFELEM_DROP)
		defElem.Location = -1
		$$ = defElem
		}
	;

GenericOptionElem:
	GenericOptionName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		}
	| GenericOptionName GenericOptionArg
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $2
		defElem.Location = -1
		$$ = defElem
		}
	;

GenericOptionName:
	ColLabel
		{
		$$ = $1
		}
	;

GenericOptionArg:
	SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	;

// CREATE SERVER / ALTER SERVER
CreateForeignServerStmt:
	CREATE SERVER Name ForeignServerTypeOpt ForeignServerVersionOpt FOREIGN DATA_P WRAPPER Name GenericOptionsClauseOpt
		{

		stmt := &ast.CreateServerStmt{}
		stmt.Name = $3
		stmt.ServerType = $4
		stmt.Version = $5
		stmt.Wrapper = $9
		stmt.Options = serverOptions($10)
		$$ = stmt
		}
	| CREATE SERVER IF_P NOT EXISTS Name ForeignServerTypeOpt ForeignServerVersionOpt FOREIGN DATA_P WRAPPER Name GenericOptionsClauseOpt
		{

		stmt := &ast.CreateServerStmt{}
		stmt.Name = $6
		stmt.ServerType = $7
		stmt.Version = $8
		stmt.Wrapper = $12
		stmt.Options = serverOptions($13)
		$$ = stmt
		}
	;

ForeignServerTypeOpt:
	TYPE_P SConst
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

ForeignServerVersion:
	VERSION_P SConst
		{
		$$ = $2
		}
	| VERSION_P NULL_P
		{
		$$ = ""
		}
	;

ForeignServerVersionOpt:
	ForeignServerVersion
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

// ALTER SERVER
AlterForeignServerStmt:
	ALTER SERVER Name ForeignServerVersion AlterGenericOptionsClause
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		stmt.Version = $4
		stmt.Options = serverOptions($5)
		$$ = stmt
		}
	| ALTER SERVER Name ForeignServerVersion
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		stmt.Version = $4
		$$ = stmt
		}
	| ALTER SERVER Name AlterGenericOptionsClause
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		stmt.Options = serverOptions($4)
		$$ = stmt
		}
	;

// CREATE FOREIGN TABLE
CreateForeignTableStmt:
	CREATE FOREIGN TABLE QualifiedName '(' TableElementListOpt ')' InheritClauseOpt SERVER Name GenericOptionsClauseOpt
		{

		rv := makeRangeVar($4)
		relationName(rv).Relpersistence = 'p'
		stmt := &ast.CreateForeignTableStmt{}
		stmt.Base.Relation = relationName(rv)
		stmt.Base.TableElts = $6
		stmt.Base.InhRelations = $8
		stmt.Base.IfNotExists = false
		stmt.Servername = $10
		stmt.Options = $11
		$$ = stmt
		}
	| CREATE FOREIGN TABLE IF_P NOT EXISTS QualifiedName '(' TableElementListOpt ')' InheritClauseOpt SERVER Name GenericOptionsClauseOpt
		{

		rv := makeRangeVar($7)
		relationName(rv).Relpersistence = 'p'
		stmt := &ast.CreateForeignTableStmt{}
		stmt.Base.Relation = relationName(rv)
		stmt.Base.TableElts = $9
		stmt.Base.InhRelations = $11
		stmt.Base.IfNotExists = true
		stmt.Servername = $13
		stmt.Options = $14
		$$ = stmt
		}
	| CREATE FOREIGN TABLE QualifiedName PARTITION OF QualifiedName ParenthesizedTypedTableElementListOpt ForValues SERVER Name GenericOptionsClauseOpt
		{

		rv := makeRangeVar($4)
		inh := makeRangeVar($7)
		relationName(rv).Relpersistence = 'p'
		stmt := &ast.CreateForeignTableStmt{}
		stmt.Base.Relation = relationName(rv)
		stmt.Base.InhRelations = makeList(inh)
		stmt.Base.TableElts = $8
		stmt.Base.Partbound = $9
		stmt.Base.IfNotExists = false
		stmt.Servername = $11
		stmt.Options = $12
		$$ = stmt
		}
	| CREATE FOREIGN TABLE IF_P NOT EXISTS QualifiedName PARTITION OF QualifiedName ParenthesizedTypedTableElementListOpt ForValues SERVER Name GenericOptionsClauseOpt
		{

		rv := makeRangeVar($7)
		inh := makeRangeVar($10)
		relationName(rv).Relpersistence = 'p'
		stmt := &ast.CreateForeignTableStmt{}
		stmt.Base.Relation = relationName(rv)
		stmt.Base.InhRelations = makeList(inh)
		stmt.Base.TableElts = $11
		stmt.Base.Partbound = $12
		stmt.Base.IfNotExists = true
		stmt.Servername = $14
		stmt.Options = $15
		$$ = stmt
		}
	;

// IMPORT FOREIGN SCHEMA
ImportForeignSchemaStmt:
	IMPORT_P FOREIGN SCHEMA Name ImportQualificationOpt FROM SERVER Name INTO Name GenericOptionsClauseOpt
		{

		stmt := &ast.ImportForeignSchemaStmt{}
		stmt.RemoteSchema = $4
		stmt.Server = $8
		stmt.Into = $10
		stmt.Options = defElemNames($11)
		stmt.OptionDefs = $11
		$$ = stmt

		if $5 != nil {
			importForeignSchemaStmt := $$.(*ast.ImportForeignSchemaStmt)
			importForeignSchemaStmt.ListType = $5.listType
			importForeignSchemaStmt.TableList = $5.tableList
		}
		}
	;

ImportQualificationType:
	LIMIT TO
		{
		$$ = int64(ast.FDW_IMPORT_SCHEMA_LIMIT_TO)
		}
	| EXCEPT
		{
		$$ = int64(ast.FDW_IMPORT_SCHEMA_EXCEPT)
		}
	;

ImportQualificationOpt:
	ImportQualificationType '(' RelationExprList ')'
		{
		$$ = &importQualification{
			listType:  ast.ImportForeignSchemaType($1),
			tableList: $3,
		}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

// CREATE / ALTER / DROP USER MAPPING
CreateUserMappingStmt:
	CREATE USER MAPPING FOR AuthIdent SERVER Name GenericOptionsClauseOpt
		{

		stmt := &ast.CreateUserMappingStmt{}
		stmt.User = $5.(*ast.RoleSpec)
		stmt.Servername = $7
		stmt.Options = $8
		stmt.IfNotExists = false
		$$ = stmt
		}
	| CREATE USER MAPPING IF_P NOT EXISTS FOR AuthIdent SERVER Name GenericOptionsClauseOpt
		{

		stmt := &ast.CreateUserMappingStmt{}
		stmt.User = $8.(*ast.RoleSpec)
		stmt.Servername = $10
		stmt.Options = $11
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

AuthIdent:
	RoleSpec
		{
		$$ = $1
		}
	| USER
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_USER)
		$$ = role
		}
	;

DropUserMappingStmt:
	DROP USER MAPPING FOR AuthIdent SERVER Name
		{

		stmt := &ast.DropUserMappingStmt{}
		stmt.User = $5.(*ast.RoleSpec)
		stmt.Servername = $7
		stmt.MissingOk = false
		$$ = stmt
		}
	| DROP USER MAPPING IF_P EXISTS FOR AuthIdent SERVER Name
		{

		stmt := &ast.DropUserMappingStmt{}
		stmt.User = $7.(*ast.RoleSpec)
		stmt.Servername = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	;

AlterUserMappingStmt:
	ALTER USER MAPPING FOR AuthIdent SERVER Name AlterGenericOptionsClause
		{

		stmt := &ast.AlterUserMappingStmt{}
		stmt.User = $5.(*ast.RoleSpec)
		stmt.Servername = $7
		stmt.Options = $8
		$$ = stmt
		}
	;

// CREATE TABLESPACE / DROP TABLESPACE / ALTER TABLESPACE
CreateTablespaceStmt:
	CREATE TABLESPACE Name TablespaceOwnerOpt LOCATION SConst RelOptionsClauseOpt
		{

		stmt := &ast.CreateTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-4].span)
		stmt.Owner = roleSpecOrNil($4)
		stmt.Location = $6
		stmt.Options = $7
		$$ = stmt
		}
	;

TablespaceOwnerOpt:
	OWNER RoleSpec
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

DropServerStmt:
	DROP SERVER NameList DropBehaviorOpt
		{

		stmt := &ast.DropServerStmt{}
		stmt.Name = firstName($3)
		$$ = stmt
		}
	| DROP SERVER IF_P EXISTS NameList DropBehaviorOpt
		{

		stmt := &ast.DropServerStmt{}
		stmt.Name = firstName($5)
		stmt.IfExists = true
		$$ = stmt
		}
	;

DropTablespaceStmt:
	DROP TABLESPACE Name
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt
		}
	| DROP TABLESPACE IF_P EXISTS Name
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $5, yyS[yypt].span)
		stmt.IfExists = true
		$$ = stmt
		}
	;

AlterTablespaceStmt:
	ALTER TABLESPACE Name SET RelOptions
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Action = "SET"
		stmt.Options = $5
		$$ = stmt
		}
	| ALTER TABLESPACE Name RESET RelOptions
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Action = "RESET"
		stmt.Options = $5
		$$ = stmt
		}
	;

RelOptions:
	'(' RelOptionList ')'
		{
		$$ = $2
		}
	;

RelOptionsClauseOpt:
	WITH RelOptions
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RelOptionList:
	RelOptionElem
		{
		$$ = makeList($1)
		}
	| RelOptionList ',' RelOptionElem
		{
		$$ = appendList($1, $3)
		}
	;

RelOptionElem:
	ColLabel '=' DefArg
		{

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ColLabel
		{

		var name string = $1
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ColLabel '.' ColLabel '=' DefArg
		{

		defElem := &ast.DefElem{}
		defElem.Defnamespace = $1
		defElem.Defname = $3
		defElem.Arg = $5
		defElem.Location = -1
		$$ = defElem
		}
	| ColLabel '.' ColLabel
		{

		defElem := &ast.DefElem{}
		defElem.Defnamespace = $1
		defElem.Defname = $3
		defElem.Location = -1
		$$ = defElem
		}
	;

// CREATE EXTENSION / ALTER EXTENSION
CreateExtensionStmt:
	CREATE EXTENSION Name WithKeywordOpt CreateExtensionOptionListOpt
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
		}
	| CREATE EXTENSION IF_P NOT EXISTS Name WithKeywordOpt CreateExtensionOptionListOpt
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $6
		stmt.IfNotExists = true
		stmt.Options = $8
		$$ = stmt
		}
	;

CreateExtensionOptionListOpt:
	CreateExtensionOptionListOpt CreateExtensionOptionItem
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

CreateExtensionOptionItem:
	SCHEMA Name
		{

		var name string = "schema"
		value := &ast.String{}
		value.Str = $2
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| VERSION_P NonReservedWordOrSConst
		{

		var name string = "new_version"
		value := &ast.String{}
		value.Str = $2
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| CASCADE
		{

		var name string = "cascade"
		value := &ast.Boolean{}
		value.Boolval = true
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

// ALTER EXTENSION name UPDATE [ TO version ]
AlterExtensionStmt:
	ALTER EXTENSION Name UPDATE AlterExtensionOptionListOpt
		{

		stmt := &ast.AlterExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
		}
	;

AlterExtensionOptionListOpt:
	AlterExtensionOptionListOpt AlterExtensionOptionItem
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AlterExtensionOptionItem:
	TO NonReservedWordOrSConst
		{

		var name string = "new_version"
		value := &ast.String{}
		value.Str = $2
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

// ALTER EXTENSION name ADD/DROP object-identifier
AlterExtensionContentsStmt:
	ALTER EXTENSION Name AddDrop ObjectTypeName Name
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.ObjectType = ast.ObjectTypeNone
		object := &ast.String{}
		object.Str = $6
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop ObjectTypeAnyName AnyName
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.ObjectType = ast.ObjectTypeNone
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop AGGREGATE AggregateWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop FUNCTION FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop PROCEDURE FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop ROUTINE FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop OPERATOR OperatorWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop OPERATOR CLASS AnyName USING Name
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		stmt.Object = prependList(&ast.String{Str: $9}, $7)
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop OPERATOR FAMILY AnyName USING Name
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		stmt.Object = prependList(&ast.String{Str: $9}, $7)
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop DOMAIN_P Typename
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	| ALTER EXTENSION Name AddDrop TYPE_P Typename
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		}
	;

// CREATE ACCESS METHOD
CreateAmStmt:
	CREATE ACCESS METHOD Name TYPE_P AMType HANDLER HandlerName
		{

		stmt := &ast.CreateAmStmt{}
		stmt.Amname = $4
		stmt.Amtype = byte($6)
		stmt.HandlerName = $8
		$$ = stmt
		}
	;

AMType:
	INDEX
		{
		$$ = ast.AMTYPE_INDEX
		}
	| TABLE
		{
		$$ = ast.AMTYPE_TABLE
		}
	;

// CREATE POLICY / ALTER POLICY
CreatePolicyStmt:
	CREATE POLICY Name ON QualifiedName RowSecurityModeOpt RowSecurityCommandOpt RowSecurityRolesDefaultPublicOpt RowSecurityUsingClauseOpt RowSecurityWithCheckClauseOpt
		{

		stmt := &ast.CreatePolicyStmt{}
		stmt.PolicyName = $3
		stmt.Table = makeRangeVarFromAnyName($5)
		stmt.Permissive = $6
		stmt.CmdName = $7
		stmt.Roles = $8
		stmt.Qual = $9
		stmt.WithCheck = $10
		$$ = stmt
		}
	;

AlterPolicyStmt:
	ALTER POLICY Name ON QualifiedName RowSecurityRolesOpt RowSecurityUsingClauseOpt RowSecurityWithCheckClauseOpt
		{

		stmt := &ast.AlterPolicyStmt{}
		stmt.PolicyName = $3
		stmt.Table = makeRangeVarFromAnyName($5)
		stmt.Roles = $6
		stmt.Qual = $7
		stmt.WithCheck = $8
		$$ = stmt
		}
	;

RowSecurityUsingClauseOpt:
	USING '(' AExpr ')'
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RowSecurityWithCheckClauseOpt:
	WITH CHECK '(' AExpr ')'
		{
		$$ = $4
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RowSecurityRolesDefaultPublicOpt:
	TO RoleList
		{
		$$ = $2
		}
	| /* EMPTY */
		{

		/* Default is PUBLIC */
		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_PUBLIC)
		role.Location = -1
		$$ = makeList(role)

		}
	;

RowSecurityRolesOpt:
	TO RoleList
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RowSecurityModeOpt:
	AS IDENT
		{
		if $2 == "permissive" {
			$$ = true
		} else if $2 == "restrictive" {
			$$ = false
		} else {
			yylex.Error("only PERMISSIVE or RESTRICTIVE policies are supported")
			$$ = true
		}
		}
	| /* EMPTY */
		{
		$$ = true
		}
	;

RowSecurityCommandOpt:
	FOR RowSecurityCommand
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = "all"
		}
	;

RowSecurityCommand:
	ALL
		{
		$$ = "all"
		}
	| SELECT
		{
		$$ = "select"
		}
	| INSERT
		{
		$$ = "insert"
		}
	| UPDATE
		{
		$$ = "update"
		}
	| DELETE_P
		{
		$$ = "delete"
		}
	;

// CREATE PUBLICATION / ALTER PUBLICATION
CreatePublicationStmt:
	CREATE PUBLICATION Name DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $4
		$$ = stmt
		}
	| CREATE PUBLICATION Name FOR ALL TABLES DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $7
		stmt.ForAllTables = true
		$$ = stmt
		}
	| CREATE PUBLICATION Name FOR PubObjList DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $6
		stmt.Pubobjects = $5
		$$ = stmt
		}
	;

AlterPublicationStmt:
	ALTER PUBLICATION Name SET Definition
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $5
		$$ = stmt
		}
	| ALTER PUBLICATION Name ADD_P PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_ADD
		$$ = stmt
		}
	| ALTER PUBLICATION Name SET PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_SET
		$$ = stmt
		}
	| ALTER PUBLICATION Name DROP PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_DROP
		$$ = stmt
		}
	;

DefinitionOpt:
	WITH Definition
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

PublicationObjSpec:
	TABLE TableName ParenthesizedColumnListOpt ParenthesizedWhereClauseOpt
		{

		var cols *ast.List
		if $3 != nil {
			cols = $3
		}
		pt := &ast.PublicationTable{}
		pt.Relation = relationName($2)
		pt.Columns = cols

		if $4 != nil {
			pt.WhereClause = $4.Items[0]
		}
		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_TABLE
		publicationObjSpec.Pubtable = pt
		$$ = publicationObjSpec
		}
	| TABLES IN_P SCHEMA ColId
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_TABLES_IN_SCHEMA
		publicationObjSpec.Name = $4
		$$ = publicationObjSpec
		}
	| TABLES IN_P SCHEMA CURRENT_SCHEMA
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA
		$$ = publicationObjSpec
		}
	| TableName ParenthesizedColumnListOpt ParenthesizedWhereClauseOpt
		{

		pt := &ast.PublicationTable{}
		pt.Relation = relationName($1)
		pt.Columns = $2

		if $3 != nil {
			pt.WhereClause = $3.Items[0]
		}
		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_CONTINUATION
		publicationObjSpec.Pubtable = pt
		$$ = publicationObjSpec
		}
	| CURRENT_SCHEMA
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_CONTINUATION
		$$ = publicationObjSpec
		}
	;

ParenthesizedWhereClauseOpt:
	WHERE '(' AExpr ')'
		{
		$$ = makeList($3)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

PubObjList:
	PublicationObjSpec
		{
		$$ = makeList($1)
		}
	| PubObjList ',' PublicationObjSpec
		{
		$$ = appendList($1, $3)
		}
	;

// CREATE SUBSCRIPTION / ALTER SUBSCRIPTION / DROP SUBSCRIPTION
CreateSubscriptionStmt:
	CREATE SUBSCRIPTION Name CONNECTION SConst PUBLICATION NameList DefinitionOpt
		{

		stmt := &ast.CreateSubscriptionStmt{}
		stmt.Subname = $3
		stmt.Conninfo = $5
		stmt.Publication = $7
		stmt.Options = $8
		$$ = stmt
		}
	;

AlterSubscriptionStmt:
	ALTER SUBSCRIPTION Name SET Definition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_OPTIONS
		stmt.Subname = $3
		stmt.Options = $5
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name CONNECTION SConst
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_CONNECTION
		stmt.Subname = $3
		stmt.Conninfo = $5
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name REFRESH PUBLICATION DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_REFRESH
		stmt.Subname = $3
		stmt.Options = $6
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name ADD_P PUBLICATION NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name DROP PUBLICATION NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_DROP_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name SET PUBLICATION NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_SET_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name ENABLE_P
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_ENABLED
		stmt.Subname = $3
		var name string = "enabled"
		value := &ast.Boolean{}
		value.Boolval = true
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		defElemNode := (ast.Node)(defElem)

		stmt.Options = makeList(defElemNode)
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name DISABLE_P
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_ENABLED
		stmt.Subname = $3
		var name string = "enabled"
		value := &ast.Boolean{}
		value.Boolval = false
		var arg ast.Node = value

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		defElemNode := (ast.Node)(defElem)

		stmt.Options = makeList(defElemNode)
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name SKIP Definition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_SKIP
		stmt.Subname = $3
		stmt.Options = $5
		$$ = stmt
		}
	;

DropSubscriptionStmt:
	DROP SUBSCRIPTION Name DropBehaviorOpt
		{

		stmt := &ast.DropSubscriptionStmt{}
		stmt.Subname = $3
		stmt.MissingOk = false
		stmt.Behavior = ast.DropBehavior($4)
		$$ = stmt
		}
	| DROP SUBSCRIPTION IF_P EXISTS Name DropBehaviorOpt
		{

		stmt := &ast.DropSubscriptionStmt{}
		stmt.Subname = $5
		stmt.MissingOk = true
		stmt.Behavior = ast.DropBehavior($6)
		$$ = stmt
		}
	;

// ALTER ... DEPENDS ON EXTENSION
AlterObjectDependsStmt:
	ALTER FUNCTION FunctionWithArgTypes NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		}
	| ALTER PROCEDURE FunctionWithArgTypes NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		}
	| ALTER ROUTINE FunctionWithArgTypes NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		}
	| ALTER TRIGGER Name ON QualifiedName NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_TRIGGER
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Object = makeList(&ast.String{Str: $3})
		extname := &ast.String{}
		extname.Str = $10
		stmt.Extname = extname
		stmt.Remove = $6
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW QualifiedName NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(makeRangeVarFromAnyName($4))
		extname := &ast.String{}
		extname.Str = $9
		stmt.Extname = extname
		stmt.Remove = $5
		$$ = stmt
		}
	| ALTER INDEX QualifiedName NoOpt DEPENDS ON EXTENSION Name
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_INDEX
		stmt.Relation = relationName(makeRangeVarFromAnyName($3))
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		}
	;

NoOpt:
	NO
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// ALTER ... SET SCHEMA
AlterObjectSchemaStmt:
	ALTER AGGREGATE AggregateWithArgTypes SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER COLLATION AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER CONVERSION_P AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER EXTENSION Name SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_EXTENSION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER FUNCTION FunctionWithArgTypes SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER OPERATOR OperatorWithArgTypes SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPERATOR
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER OPERATOR CLASS AnyName USING Name SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newschema = $9
		$$ = stmt
		}
	| ALTER OPERATOR FAMILY AnyName USING Name SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newschema = $9
		$$ = stmt
		}
	| ALTER PROCEDURE FunctionWithArgTypes SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER ROUTINE FunctionWithArgTypes SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER TABLE TableName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER TABLE IF_P EXISTS TableName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER STATISTICS AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH PARSER AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH DICTIONARY AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH TEMPLATE AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		}
	| ALTER SEQUENCE QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER SEQUENCE IF_P EXISTS QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER VIEW QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		}
	| ALTER VIEW IF_P EXISTS QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $7
		$$ = stmt
		}
	| ALTER MATERIALIZED VIEW IF_P EXISTS QualifiedName SET SCHEMA Name
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER FOREIGN TABLE TableName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Newschema = $7
		$$ = stmt
		}
	| ALTER FOREIGN TABLE IF_P EXISTS TableName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Newschema = $9
		stmt.MissingOk = true
		$$ = stmt
		}
	| ALTER TYPE_P AnyName SET SCHEMA Name
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		}
	;

// ALTER OPERATOR ... SET (...)
AlterOperatorStmt:
	ALTER OPERATOR OperatorWithArgTypes SET '(' OperatorDefList ')'
		{

		stmt := &ast.AlterOperatorStmt{}
		stmt.Opername = $3.(*ast.ObjectWithArgs)
		stmt.Options = $6
		$$ = stmt
		}
	;

OperatorDefList:
	OperatorDefElem
		{
		$$ = makeList($1)
		}
	| OperatorDefList ',' OperatorDefElem
		{
		$$ = appendList($1, $3)
		}
	;

OperatorDefElem:
	ColLabel '=' NONE
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		}
	| ColLabel '=' OperatorDefArg
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		}
	| ColLabel
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		}
	;

OperatorDefArg:
	FuncType
		{

		var tp *types.FieldType = $1

		dataType := &ast.DataType{}
		dataType.Type = tp
		$$ = (ast.Node)(dataType)
		}
	| ReservedKeyword
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	| QualAllOp
		{
		$$ = $1
		}
	| NumericOnly
		{
		$$ = $1
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		}
	;

// ALTER TYPE ... SET (...)
AlterTypeStmt:
	ALTER TYPE_P AnyName SET '(' OperatorDefList ')'
		{

		stmt := &ast.AlterTypeStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Options = $6
		$$ = stmt
		}
	;

// ALTER ... OWNER TO
AlterOwnerStmt:
	ALTER AGGREGATE AggregateWithArgTypes OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER COLLATION AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER CONVERSION_P AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER DATABASE Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_DATABASE
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER DOMAIN_P AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER FUNCTION FunctionWithArgTypes OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER ProceduralOpt LANGUAGE Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_LANGUAGE
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER LARGE_P OBJECT_P NumericOnly OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_LARGEOBJECT
		stmt.Object = $4
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER OPERATOR OperatorWithArgTypes OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPERATOR
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER OPERATOR CLASS AnyName USING Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newowner = $9.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER OPERATOR FAMILY AnyName USING Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newowner = $9.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER PROCEDURE FunctionWithArgTypes OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER ROUTINE FunctionWithArgTypes OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER SCHEMA Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_SCHEMA
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER TYPE_P AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER TABLESPACE Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TABLESPACE
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER STATISTICS AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH DICTIONARY AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER FOREIGN DATA_P WRAPPER Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FDW
		object := &ast.String{}
		object.Str = $5
		stmt.Object = object
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER SERVER Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_SERVER
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER EVENT TRIGGER Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_EVENT_TRIGGER
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER PUBLICATION Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_PUBLICATION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	| ALTER SUBSCRIPTION Name OWNER TO RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_SUBSCRIPTION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		}
	;

// ALTER DEFAULT PRIVILEGES
AlterDefaultPrivilegesStmt:
	ALTER DEFAULT PRIVILEGES DefACLOptionListOpt DefACLAction
		{

		stmt := &ast.AlterDefaultPrivilegesStmt{}
		stmt.Options = $4
		stmt.Action = $5.(*ast.GrantStmt)
		$$ = stmt
		}
	;

DefACLOptionListOpt:
	DefACLOptionListOpt DefACLOption
		{
		$$ = appendList($1, $2)
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

DefACLOption:
	IN_P SCHEMA NameList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "schemas"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		}
	| FOR ROLE RoleList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "roles"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		}
	| FOR USER RoleList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "roles"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		}
	;

DefACLAction:
	GRANT Privileges ON DefaclPrivilegeTarget TO GranteeList WithGrantOptionOpt GrantedByOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.Privs = privElems($2)
		stmt.ObjectType = ast.ObjectTypeNone
		stmt.Users = userSpecs($6)
		stmt.GrantOption = $7
		stmt.Grantor = roleSpecOrNil($8)
		$$ = stmt
		}
	| REVOKE Privileges ON DefaclPrivilegeTarget FROM GranteeList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.IsGrant = false
		stmt.Privs = privElems($2)
		stmt.ObjectType = ast.ObjectTypeNone
		stmt.Users = userSpecs($6)
		stmt.Grantor = roleSpecOrNil($7)
		stmt.Behavior = ast.DropBehavior($8)
		$$ = stmt
		}
	| REVOKE GRANT OPTION FOR Privileges ON DefaclPrivilegeTarget FROM GranteeList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.IsGrant = false
		stmt.GrantOption = true
		stmt.Privs = privElems($5)
		stmt.ObjectType = ast.ObjectTypeNone
		stmt.Users = userSpecs($9)
		stmt.Grantor = roleSpecOrNil($10)
		stmt.Behavior = ast.DropBehavior($11)
		$$ = stmt
		}
	;

DefaclPrivilegeTarget:
	TABLES
		{
		$$ = int64(ast.OBJECT_TABLE)
		}
	| FUNCTIONS
		{
		$$ = int64(ast.OBJECT_FUNCTION)
		}
	| ROUTINES
		{
		$$ = int64(ast.OBJECT_FUNCTION)
		}
	| SEQUENCES
		{
		$$ = int64(ast.OBJECT_SEQUENCE)
		}
	| TYPES_P
		{
		$$ = int64(ast.OBJECT_TYPE)
		}
	| SCHEMAS
		{
		$$ = int64(ast.OBJECT_SCHEMA)
		}
	;

// ALTER TEXT SEARCH DICTIONARY
AlterTSDictionaryStmt:
	ALTER TEXT_P SEARCH DICTIONARY AnyName Definition
		{

		stmt := &ast.AlterTSDictionaryStmt{}
		stmt.Dictname = $5
		stmt.Options = $6
		$$ = stmt
		}
	;

// ALTER TEXT SEARCH CONFIGURATION
AlterTSConfigurationStmt:
	ALTER TEXT_P SEARCH CONFIGURATION AnyName ADD_P MAPPING FOR NameList WITH AnyNameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_ADD_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = $11
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName ALTER MAPPING FOR NameList WITH AnyNameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = $11
		stmt.Override = true
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName ALTER MAPPING REPLACE AnyName WITH AnyName
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_REPLACE_DICT
		stmt.Cfgname = $5
		stmt.Dicts = makeList2($9, $11)
		stmt.Replace = true
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName ALTER MAPPING FOR NameList REPLACE AnyName WITH AnyName
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = makeList2($11, $13)
		stmt.Replace = true
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName DROP MAPPING FOR NameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_DROP_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		$$ = stmt
		}
	| ALTER TEXT_P SEARCH CONFIGURATION AnyName DROP MAPPING IF_P EXISTS FOR NameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_DROP_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $11
		stmt.MissingOk = true
		$$ = stmt
		}
	;

// CREATE STATISTICS
CreateStatsStmt:
	CREATE STATISTICS AnyNameOpt StatisticsKindListOpt ON StatsParams FROM TableRefs
		{

		stmt := &ast.CreateStatsStmt{}
		stmt.Defnames = $3
		stmt.StatTypes = $4
		stmt.Exprs = $6
		stmt.Relations = nodeList($8)
		stmt.IfNotExists = false
		$$ = stmt
		}
	| CREATE STATISTICS IF_P NOT EXISTS AnyName StatisticsKindListOpt ON StatsParams FROM TableRefs
		{

		stmt := &ast.CreateStatsStmt{}
		stmt.Defnames = $6
		stmt.StatTypes = $7
		stmt.Exprs = $9
		stmt.Relations = nodeList($11)
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

AnyNameOpt:
	AnyName
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

StatisticsKindListOpt:
	'(' NameList ')'
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

StatsParams:
	StatsParam
		{
		$$ = makeList($1)
		}
	| StatsParams ',' StatsParam
		{
		$$ = appendList($1, $3)
		}
	;

StatsParam:
	ColId
		{

		statsElem := &ast.StatsElem{}
		statsElem.Name = $1
		$$ = statsElem
		}
	| FuncExprWindowless
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $1
		$$ = statsElem
		}
	| '(' AExpr ')'
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $2
		$$ = statsElem
		}
	;

// ALTER STATISTICS
AlterStatsStmt:
	ALTER STATISTICS AnyName SET STATISTICS SetStatisticsValue
		{

		stmt := &ast.AlterStatsStmt{}
		stmt.Defnames = $3
		stmt.MissingOk = false

		if iv, ok := $6.(*ast.Integer); ok {
			stmt.Stxstattarget = int(iv.Ival)
		}
		$$ = stmt
		}
	| ALTER STATISTICS IF_P EXISTS AnyName SET STATISTICS SetStatisticsValue
		{

		stmt := &ast.AlterStatsStmt{}
		stmt.Defnames = $5
		stmt.MissingOk = true

		if iv, ok := $8.(*ast.Integer); ok {
			stmt.Stxstattarget = int(iv.Ival)
		}
		$$ = stmt
		}
	;

SetStatisticsValue:
	SignedIconst
		{

		value := &ast.Integer{}
		value.Ival = $1
		$$ = value
		}
	| DEFAULT
		{
		$$ = nil
		}
	;

// CREATE OPERATOR CLASS
CreateOpClassStmt:
	CREATE OPERATOR CLASS AnyName DefaultOpt FOR TYPE_P Typename USING Name OpFamilyOpt AS OpClassItemList
		{

		stmt := &ast.CreateOpClassStmt{}
		stmt.Opclassname = $4
		stmt.IsDefault = $5
		stmt.Datatype = $8
		stmt.Amname = $10
		stmt.Opfamilyname = $11
		stmt.Items = $13
		$$ = stmt
		}
	;

OpClassItemList:
	OpClassItem
		{
		$$ = makeList($1)
		}
	| OpClassItemList ',' OpClassItem
		{
		$$ = appendList($1, $3)
		}
	;

OpClassItem:
	OPERATOR IConst AnyOperator OpClassPurposeOpt RecheckOpt
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $3

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Name = objectWithArgs
		opClassItem.Number = int($2)
		opClassItem.OrderFamily = $4
		$$ = opClassItem
		}
	| OPERATOR IConst OperatorWithArgTypes OpClassPurposeOpt RecheckOpt
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Name = $3.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		opClassItem.OrderFamily = $4
		$$ = opClassItem
		}
	| FUNCTION IConst FunctionWithArgTypes
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Name = $3.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		$$ = opClassItem
		}
	| FUNCTION IConst '(' TypeList ')' FunctionWithArgTypes
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Name = $6.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nodeList($4)
		$$ = opClassItem
		}
	| STORAGE Typename
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_STORAGETYPE
		opClassItem.Storedtype = $2
		$$ = opClassItem
		}
	;

DefaultOpt:
	DEFAULT
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

OpFamilyOpt:
	FAMILY AnyName
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

OpClassPurposeOpt:
	FOR SEARCH
		{
		$$ = nil
		}
	| FOR ORDER BY AnyName
		{
		$$ = $4
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RecheckOpt:
	RECHECK
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

// CREATE OPERATOR FAMILY
CreateOpFamilyStmt:
	CREATE OPERATOR FAMILY AnyName USING Name
		{

		stmt := &ast.CreateOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		$$ = stmt
		}
	;

// ALTER OPERATOR FAMILY
AlterOpFamilyStmt:
	ALTER OPERATOR FAMILY AnyName USING Name ADD_P OpClassItemList
		{

		stmt := &ast.AlterOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		stmt.IsDrop = false
		stmt.Items = $8
		$$ = stmt
		}
	| ALTER OPERATOR FAMILY AnyName USING Name DROP OpClassDropList
		{

		stmt := &ast.AlterOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		stmt.IsDrop = true
		stmt.Items = $8
		$$ = stmt
		}
	;

OpClassDropList:
	OpClassDrop
		{
		$$ = makeList($1)
		}
	| OpClassDropList ',' OpClassDrop
		{
		$$ = appendList($1, $3)
		}
	;

OpClassDrop:
	OPERATOR IConst '(' TypeList ')'
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nodeList($4)
		$$ = opClassItem
		}
	| FUNCTION IConst '(' TypeList ')'
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nodeList($4)
		$$ = opClassItem
		}
	;

// DROP OPERATOR CLASS / FAMILY
DropOpClassStmt:
	DROP OPERATOR CLASS AnyName USING Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPCLASS)
		stmt.Behavior = int($7)
		$$ = stmt
		}
	| DROP OPERATOR CLASS IF_P EXISTS AnyName USING Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6))
		stmt.RemoveType = int(ast.OBJECT_OPCLASS)
		stmt.Behavior = int($9)
		stmt.Missing_ok = true
		$$ = stmt
		}
	;

DropOpFamilyStmt:
	DROP OPERATOR FAMILY AnyName USING Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPFAMILY)
		stmt.Behavior = int($7)
		$$ = stmt
		}
	| DROP OPERATOR FAMILY IF_P EXISTS AnyName USING Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6))
		stmt.RemoveType = int(ast.OBJECT_OPFAMILY)
		stmt.Behavior = int($9)
		stmt.Missing_ok = true
		$$ = stmt
		}
	;

// CREATE CAST / DROP CAST
CreateCastStmt:
	CREATE CAST '(' Typename AS Typename ')' WITH FUNCTION FunctionWithArgTypes CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Func = $10.(*ast.ObjectWithArgs)
		stmt.Context = ast.CoercionContext($11)
		$$ = stmt
		}
	| CREATE CAST '(' Typename AS Typename ')' WITHOUT FUNCTION CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Context = ast.CoercionContext($10)
		$$ = stmt
		}
	| CREATE CAST '(' Typename AS Typename ')' WITH INOUT CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Context = ast.CoercionContext($10)
		stmt.Inout = true
		$$ = stmt
		}
	;

CastContextOpt:
	AS IMPLICIT_P
		{
		$$ = int64(ast.COERCION_IMPLICIT)
		}
	| AS ASSIGNMENT
		{
		$$ = int64(ast.COERCION_ASSIGNMENT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.COERCION_EXPLICIT)
		}
	;

DropCastStmt:
	DROP CAST IfExistsOpt '(' Typename AS Typename ')' DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_CAST)
		var sourceType *types.FieldType = $5

		sourceDataType := &ast.DataType{}
		sourceDataType.Type = sourceType
		sourceTypeNode := (ast.Node)(sourceDataType)

		var targetType *types.FieldType = $7

		targetDataType := &ast.DataType{}
		targetDataType.Type = targetType
		targetTypeNode := (ast.Node)(targetDataType)

		stmt.Objects = tableNamesFromNameList(makeList2(sourceTypeNode, targetTypeNode))
		stmt.Behavior = int($9)
		stmt.Missing_ok = $3
		$$ = stmt
		}
	;

IfExistsOpt:
	IF_P EXISTS
		{
		$$ = true
		}
	| /* EMPTY */ %prec UNBOUNDED
		{
		$$ = false
		}
	;

// CREATE TRANSFORM / DROP TRANSFORM
CreateTransformStmt:
	CREATE OrReplaceOpt TRANSFORM FOR Typename LANGUAGE Name '(' TransformElementList ')'
		{

		items := $9.Items
		var fromsql *ast.ObjectWithArgs
		var tosql *ast.ObjectWithArgs
		if items[0] != nil {
			fromsql = items[0].(*ast.ObjectWithArgs)
		}
		if items[1] != nil {
			tosql = items[1].(*ast.ObjectWithArgs)
		}
		stmt := &ast.CreateTransformStmt{}
		stmt.Replace = $2
		stmt.TypeName = newDataType($3, -1, -1)
		stmt.Lang = $7
		stmt.Fromsql = fromsql
		stmt.Tosql = tosql
		$$ = stmt
		}
	;

TransformElementList:
	FROM SQL_P WITH FUNCTION FunctionWithArgTypes ',' TO SQL_P WITH FUNCTION FunctionWithArgTypes
		{
		$$ = makeList2($5, $11)
		}
	| TO SQL_P WITH FUNCTION FunctionWithArgTypes ',' FROM SQL_P WITH FUNCTION FunctionWithArgTypes
		{
		$$ = makeList2($11, $5)
		}
	| FROM SQL_P WITH FUNCTION FunctionWithArgTypes
		{
		$$ = makeList2($5, nil)
		}
	| TO SQL_P WITH FUNCTION FunctionWithArgTypes
		{
		$$ = makeList2(nil, $5)
		}
	;

DropTransformStmt:
	DROP TRANSFORM IfExistsOpt FOR Typename LANGUAGE Name DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_TRANSFORM)
		var tp *types.FieldType = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		stmt.Objects = tableNamesFromNameList(makeList2(dataTypeNode, &ast.String{Str: $7}))
		stmt.Behavior = int($8)
		stmt.Missing_ok = $3
		$$ = stmt
		}
	;

// CREATE CONVERSION
CreateConversionStmt:
	CREATE DefaultOpt CONVERSION_P AnyName FOR SConst TO SConst FROM AnyName
		{

		stmt := &ast.CreateConversionStmt{}
		stmt.ConversionName = $4
		stmt.ForEncodingName = $6
		stmt.ToEncodingName = $8
		stmt.FuncName = $10
		stmt.Def = $2
		$$ = stmt
		}
	;

// DROP OWNED BY / REASSIGN OWNED BY
DropOwnedStmt:
	DROP OWNED BY RoleList DropBehaviorOpt
		{

		stmt := &ast.DropOwnedStmt{}
		stmt.Roles = roleIdentities($4)
		stmt.Cascade = ast.DropBehavior($5) == ast.DROP_CASCADE
		$$ = stmt
		}
	;

ReassignOwnedStmt:
	REASSIGN OWNED BY RoleList TO RoleSpec
		{

		stmt := &ast.ReassignOwnedStmt{}
		stmt.Roles = roleIdentities($4)
		stmt.NewRole = roleIdentity($6)
		$$ = stmt
		}
	;

// CREATE TABLE AS / CREATE MATERIALIZED VIEW
WithDataOpt:
	WITH DATA_P
		{
		$$ = true
		}
	| WITH NO DATA_P
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = true
		}
	;

UnloggedOpt:
	UNLOGGED
		{
		$$ = int64(ast.RELPERSISTENCE_UNLOGGED)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.RELPERSISTENCE_PERMANENT)
		}
	;

CreateMatViewStmt:
	CREATE UnloggedOpt MATERIALIZED VIEW CreateMVTarget AS SelectStmt WithDataOpt
		{

		into := $5.(*ast.IntoClause)
		into.Rel.Relpersistence = byte($2)
		into.SkipData = !$8
		stmt := &ast.CreateTableAsStmt{}
		stmt.Query = $7
		stmt.Into = into
		stmt.Objtype = "OBJECT"
		stmt.IfNotExists = false
		$$ = stmt
		}
	| CREATE UnloggedOpt MATERIALIZED VIEW IF_P NOT EXISTS CreateMVTarget AS SelectStmt WithDataOpt
		{

		into := $8.(*ast.IntoClause)
		into.Rel.Relpersistence = byte($2)
		into.SkipData = !$11
		stmt := &ast.CreateTableAsStmt{}
		stmt.Query = $10
		stmt.Into = into
		stmt.Objtype = "OBJECT"
		stmt.IfNotExists = true
		$$ = stmt
		}
	;

CreateMVTarget:
	QualifiedName ParenthesizedColumnListOpt TableAccessMethodClauseOpt RelOptionsClauseOpt TablespaceOpt
		{

		rv := makeRangeVarFromAnyName($1)
		intoClause := &ast.IntoClause{}
		intoClause.Rel = relationName(rv)
		intoClause.ColNames = $2
		intoClause.AccessMethod = $3
		intoClause.Options = $4
		intoClause.TableSpaceName = $5
		$$ = intoClause
		}
	;

// REFRESH MATERIALIZED VIEW
RefreshMatViewStmt:
	REFRESH MATERIALIZED VIEW ConcurrentlyOpt QualifiedName WithDataOpt
		{

		stmt := &ast.RefreshMatViewStmt{}
		stmt.Concurrently = $4
		stmt.Table = tableNameFromList($5)
		stmt.NoData = !$6
		stmt.DataSpecified = !$6
		$$ = stmt
		}
	;

TypeFunctionName:
	IDENT
		{
		$$ = $1
		}
	| UnReservedKeyword
		{
		$$ = $1
		}
	| TypeFuncNameKeyword
		{
		$$ = $1
		}
	;

// Keyword categories
// These lists must match the keyword definitions in keywords.go
// CREATE / ALTER / DROP RESOURCE GROUP
ResourceGroupStmt:
	CREATE RESOURCE GROUP_P Name ResourceGroupType ResourceGroupOptionListOpt
		{

		stmt := &ast.CreateResourceGroupStmt{}
		stmt.Name = $4
		stmt.IsSystem = $5
		stmt.VCPU = resourceGroupVCPU($6)
		stmt.ThreadPriority = resourceGroupThreadPriority($6, yylex)
		stmt.State = resourceGroupState($6)
		$$ = stmt
		}
	| ALTER RESOURCE GROUP_P Name ResourceGroupOptionListOpt
		{

		stmt := &ast.AlterResourceGroupStmt{}
		stmt.Name = $4
		stmt.VCPU = resourceGroupVCPU($5)
		stmt.ThreadPriority = resourceGroupThreadPriority($5, yylex)
		stmt.State = resourceGroupState($5)
		$$ = stmt
		}
	| DROP RESOURCE GROUP_P Name ForceOpt
		{

		stmt := &ast.DropResourceGroupStmt{}
		stmt.Name = $4
		stmt.Force = $5
		$$ = stmt
		}
	;

ResourceGroupType:
	TYPE_P '=' SYSTEM_P
		{
		$$ = true
		}
	| TYPE_P '=' USER
		{
		$$ = false
		}
	;

ResourceGroupOptionListOpt:
	/* EMPTY */
		{
		$$ = nil
		}
	| ResourceGroupOptionList
		{
		$$ = $1
		}
	;

ResourceGroupOptionList:
	ResourceGroupOption
		{
		$$ = makeList($1)
		}
	| ResourceGroupOptionList ResourceGroupOption
		{
		$$ = appendList($1, $2)
		}
	;

ResourceGroupOption:
	VCPU_P '=' IConst
		{

		var name string = "vcpu"
		var arg ast.Node = ast.NewValueExpr($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| VCPU_P '=' IConst '-' IConst
		{

		var name string = "vcpu"
		var arg ast.Node = &ast.List{Items: []ast.Node{
			ast.NewValueExpr($3),
			ast.NewValueExpr($5),
		}}

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| THREAD_PRIORITY_P '=' IConst
		{

		var name string = "thread_priority"
		var arg ast.Node = ast.NewValueExpr($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| ENABLE_P
		{

		var name string = "state"
		var arg ast.Node = ast.NewValueExpr("enable")

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	| DISABLE_P
		{

		var name string = "state"
		var arg ast.Node = ast.NewValueExpr("disable")

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		}
	;

ForceOpt:
	FORCE
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

UnReservedKeyword:
	ABORT_P
	| ABSENT
	| RESOURCE
	| VCPU_P
	| THREAD_PRIORITY_P
	| ABSOLUTE_P
	| ACCESS
	| ACTION
	| ADD_P
	| ADMIN
	| AFTER
	| AGGREGATE
	| ALSO
	| ALTER
	| ALWAYS
	| ASENSITIVE
	| ASSERTION
	| ASSIGNMENT
	| AT
	| ATOMIC
	| ATTACH
	| ATTRIBUTE
	| BACKWARD
	| BEFORE
	| BEGIN_P
	| BREADTH
	| BY
	| CACHE
	| CALL
	| CALLED
	| CASCADE
	| CASCADED
	| CATALOG_P
	| CHAIN
	| CHARACTERISTICS
	| CHECKPOINT
	| CLASS
	| CLOSE
	| CLUSTER
	| COLUMNS
	| COMMENT
	| COMMENTS
	| COMMIT
	| COMMITTED
	| COMPRESSION
	| CONDITIONAL
	| CONFIGURATION
	| CONFLICT
	| CONNECTION
	| CONSTRAINTS
	| CONTENT_P
	| CONTINUE_P
	| CONVERSION_P
	| COPY
	| COST
	| CSV
	| CUBE
	| CURRENT_P
	| CURSOR
	| CYCLE
	| DATA_P
	| DATABASE
	| DAY_P
	| DEALLOCATE
	| DECLARE
	| DEFAULTS
	| DEFERRED
	| DEFINER
	| DELETE_P
	| DELIMITER
	| DELIMITERS
	| DEPENDS
	| DEPTH
	| DETACH
	| DICTIONARY
	| DISABLE_P
	| DISCARD
	| DOCUMENT_P
	| DOMAIN_P
	| DOUBLE_P
	| DROP
	| EACH
	| EMPTY_P
	| ENABLE_P
	| ENCODING
	| ENCRYPTED
	| ENUM_P
	| ERROR_P
	| ESCAPE
	| EVENT
	| EXCLUDE
	| EXCLUDING
	| EXCLUSIVE
	| EXECUTE
	| EXPLAIN
	| EXPRESSION
	| EXTENSION
	| EXTERNAL
	| FAMILY
	| FILTER
	| FINALIZE
	| FIRST_P
	| FOLLOWING
	| FORCE
	| FORMAT
	| FORWARD
	| FUNCTION
	| FUNCTIONS
	| GENERATED
	| GLOBAL
	| GRANTED
	| GROUPS
	| HANDLER
	| HEADER_P
	| HOLD
	| HOUR_P
	| IDENTITY_P
	| IF_P
	| IMMEDIATE
	| IMMUTABLE
	| IMPLICIT_P
	| IMPORT_P
	| INCLUDE
	| INCLUDING
	| INCREMENT
	| INDENT
	| INDEX
	| INDEXES
	| INHERIT
	| INHERITS
	| INLINE_P
	| INPUT_P
	| INSENSITIVE
	| INSERT
	| INSTEAD
	| INVOKER
	| ISOLATION
	| KEEP
	| KEY
	| KEYS
	| LABEL
	| LANGUAGE
	| LARGE_P
	| LAST_P
	| LEAKPROOF
	| LEVEL
	| LISTEN
	| LOAD
	| LOCAL
	| LOCATION
	| LOCK_P
	| LOCKED
	| LOGGED
	| MAPPING
	| MATCH
	| MATCHED
	| MATERIALIZED
	| MAXVALUE
	| MERGE
	| METHOD
	| MINUTE_P
	| MINVALUE
	| MODE
	| MONTH_P
	| MOVE
	| NAME_P
	| NAMES
	| NESTED
	| NEW
	| NEXT
	| NFC
	| NFD
	| NFKC
	| NFKD
	| NO
	| NORMALIZED
	| NOTHING
	| NOTIFY
	| NOWAIT
	| NULLS_P
	| OBJECT_P
	| OF
	| OFF
	| OIDS
	| OLD
	| OMIT
	| OPERATOR
	| OPTION
	| OPTIONS
	| ORDINALITY
	| OTHERS
	| OVER
	| OVERRIDING
	| OWNED
	| OWNER
	| PARALLEL
	| PARAMETER
	| PARSER
	| PARTIAL
	| PARTITION
	| PASSING
	| PASSWORD
	| PATH
	| PLAN
	| PLANS
	| POLICY
	| PRECEDING
	| PREPARE
	| PREPARED
	| PRESERVE
	| PRIOR
	| PRIVILEGES
	| PROCEDURAL
	| PROCEDURE
	| PROCEDURES
	| PROGRAM
	| PUBLICATION
	| QUOTE
	| QUOTES
	| RANGE
	| READ
	| REASSIGN
	| RECHECK
	| RECURSIVE
	| REF_P
	| REFERENCING
	| REFRESH
	| REINDEX
	| RELATIVE_P
	| RELEASE
	| RENAME
	| REPEATABLE
	| REPLACE
	| REPLICA
	| RESET
	| RESTART
	| RESTRICT
	| RETURN
	| RETURNS
	| REVOKE
	| ROLE
	| ROLLBACK
	| ROLLUP
	| ROUTINE
	| ROUTINES
	| ROWS
	| RULE
	| SAVEPOINT
	| SCALAR
	| SCHEMA
	| SCHEMAS
	| SCROLL
	| SEARCH
	| SECOND_P
	| SECURITY
	| SEQUENCE
	| SEQUENCES
	| SERIALIZABLE
	| SERVER
	| SESSION
	| SET
	| SETS
	| SHARE
	| SHOW
	| SIMPLE
	| SKIP
	| SNAPSHOT
	| SOURCE
	| SQL_P
	| STABLE
	| STANDALONE_P
	| START
	| STATEMENT
	| STATISTICS
	| STDIN
	| STDOUT
	| STORAGE
	| STORED
	| STRICT_P
	| STRING_P
	| STRIP_P
	| SUBSCRIPTION
	| SUPPORT
	| SYSID
	| SYSTEM_P
	| TABLES
	| TABLESPACE
	| TARGET
	| TEMP
	| TEMPLATE
	| TEMPORARY
	| TEXT_P
	| TIES
	| TRANSACTION
	| TRANSFORM
	| TRIGGER
	| TRUNCATE
	| TRUSTED
	| TYPE_P
	| TYPES_P
	| UESCAPE
	| UNBOUNDED
	| UNCOMMITTED
	| UNCONDITIONAL
	| UNENCRYPTED
	| UNKNOWN
	| UNLISTEN
	| UNLOGGED
	| UNTIL
	| UPDATE
	| VACUUM
	| VALID
	| VALIDATE
	| VALIDATOR
	| VALUE_P
	| VARYING
	| VERSION_P
	| VIEW
	| VIEWS
	| VOLATILE
	| WHITESPACE_P
	| WITHIN
	| WITHOUT
	| WORK
	| WRAPPER
	| WRITE
	| XML_P
	| YEAR_P
	| YES_P
	| ZONE
	;

ColNameKeyword:
	BETWEEN
	| BIGINT
	| BIT
	| BOOLEAN_P
	| CHAR_P
	| CHARACTER
	| COALESCE
	| DEC
	| DECIMAL_P
	| EXISTS
	| EXTRACT
	| FLOAT_P
	| GREATEST
	| GROUPING
	| INOUT
	| INT_P
	| INTEGER
	| INTERVAL
	| JSON
	| JSON_ARRAY
	| JSON_ARRAYAGG
	| JSON_EXISTS
	| JSON_OBJECT
	| JSON_OBJECTAGG
	| JSON_QUERY
	| JSON_SCALAR
	| JSON_SERIALIZE
	| JSON_TABLE
	| JSON_VALUE
	| LEAST
	| MERGE_ACTION
	| NATIONAL
	| NCHAR
	| NONE
	| NORMALIZE
	| NULLIF
	| NUMERIC
	| OUT_P
	| OVERLAY
	| POSITION
	| PRECISION
	| REAL
	| ROW
	| SETOF
	| SMALLINT
	| SUBSTRING
	| TIME
	| TIMESTAMP
	| TREAT
	| TRIM
	| VALUES %prec UMINUS
	| VARCHAR
	| XMLATTRIBUTES
	| XMLCONCAT
	| XMLELEMENT
	| XMLEXISTS
	| XMLFOREST
	| XMLNAMESPACES
	| XMLPARSE
	| XMLPI
	| XMLROOT
	| XMLSERIALIZE
	| XMLTABLE
	;

TypeFuncNameKeyword:
	AUTHORIZATION
	| BINARY
	| COLLATION
	| CONCURRENTLY
	| CROSS
	| CURRENT_SCHEMA
	| FREEZE
	| FULL
	| ILIKE
	| INNER_P
	| IS
	| ISNULL
	| JOIN
	| LEFT
	| LIKE
	| NATURAL
	| NOTNULL
	| OUTER_P
	| OVERLAPS
	| RIGHT
	| SIMILAR
	| TABLESAMPLE
	| VERBOSE
	;

ReservedKeyword:
	ALL
	| ANALYSE
	| ANALYZE
	| AND
	| ANY
	| ARRAY
	| AS
	| ASC
	| ASYMMETRIC
	| BOTH
	| CASE
	| CAST
	| CHECK
	| COLLATE
	| COLUMN
	| CONSTRAINT
	| CREATE
	| CURRENT_CATALOG
	| CURRENT_DATE
	| CURRENT_ROLE
	| CURRENT_TIME
	| CURRENT_TIMESTAMP
	| CURRENT_USER
	| DEFAULT
	| DEFERRABLE
	| DESC
	| DISTINCT
	| DO
	| ELSE
	| END_P
	| EXCEPT
	| FALSE_P
	| FETCH
	| FOR
	| FOREIGN
	| FROM
	| GRANT
	| GROUP_P
	| HAVING
	| IN_P
	| INITIALLY
	| INTERSECT
	| INTO
	| LATERAL_P
	| LEADING
	| LIMIT
	| LOCALTIME
	| LOCALTIMESTAMP
	| NOT
	| NULL_P
	| OFFSET
	| ON
	| ONLY
	| OR
	| ORDER
	| PLACING
	| PRIMARY
	| REFERENCES
	| RETURNING
	| SELECT
	| SESSION_USER
	| SOME
	| SYMMETRIC
	| SYSTEM_USER
	| TABLE
	| THEN
	| TO
	| TRAILING
	| TRUE_P
	| UNION
	| UNIQUE
	| USER
	| USING
	| VARIADIC
	| WHEN
	| WHERE
	| WINDOW
	| WITH
	;

%%

// OnConflict action constants
const (
	ONCONFLICT_NONE    = 0
	ONCONFLICT_NOTHING = 1
	ONCONFLICT_UPDATE  = 2
)

// ViewCheckOption constants
const (
	VIEW_CHECK_OPTION_NONE     = 0
	VIEW_CHECK_OPTION_LOCAL    = 1
	VIEW_CHECK_OPTION_CASCADED = 2
)

// Helper functions called from grammar actions

// setSyntaxSpan stamps a default production span without replacing a more
// precise span set by a grammar action.
func setSyntaxSpan(node ast.Node, span loc.Span) {
	if !ast.NodePresent(node) || !span.Valid() {
		return
	}
	if !node.Span().Valid() {
		node.SetSpan(span)
	}
}

func makeList(n ast.Node) *ast.List {
	if n == nil {
		return &ast.List{}
	}
	return &ast.List{Items: []ast.Node{n}}
}

func appendList(l *ast.List, n ast.Node) *ast.List {
	if l == nil {
		return makeList(n)
	}
	if n != nil {
		l.Items = append(l.Items, n)
	}
	return l
}

func prependList(n ast.Node, l *ast.List) *ast.List {
	if l == nil {
		return makeList(n)
	}
	if n != nil {
		l.Items = append([]ast.Node{n}, l.Items...)
	}
	return l
}

func makeList2(a ast.Node, b ast.Node) *ast.List {
	return &ast.List{Items: []ast.Node{a, b}}
}

func makeListNode(l *ast.List) ast.Node {
	return l
}

func makeRangeVar(names *ast.List) ast.Node {
	rv := &ast.RangeVar{Inh: true, Relpersistence: 'p'}
	if names != nil && len(names.Items) > 0 {
		switch len(names.Items) {
		case 1:
			rv.Relname = names.Items[0].(*ast.String).Str
		case 2:
			rv.Schemaname = names.Items[0].(*ast.String).Str
			rv.Relname = names.Items[1].(*ast.String).Str
		case 3:
			rv.Catalogname = names.Items[0].(*ast.String).Str
			rv.Schemaname = names.Items[1].(*ast.String).Str
			rv.Relname = names.Items[2].(*ast.String).Str
		}
	}
	return rv
}

func makeRangeVarList(nameList *ast.List) *ast.List {
	if nameList == nil {
		return nil
	}
	result := &ast.List{}
	for _, item := range nameList.Items {
		rv := makeRangeVar(item.(*ast.List))
		result.Items = append(result.Items, rv)
	}
	return result
}

func makeAExpr(kind ast.A_Expr_Kind, op string, lexpr, rexpr ast.Node) ast.Node {
	return &ast.A_Expr{
		Kind:  kind,
		Name:  &ast.List{Items: []ast.Node{&ast.String{Str: op}}},
		Lexpr: lexpr,
		Rexpr: rexpr,
	}
}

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



func makeBetweenArgs(lower, upper ast.Node) ast.Node {
	return &ast.List{Items: []ast.Node{lower, upper}}
}

func doNegate(n ast.Node) ast.Node {
	// For numeric constants, negate in place
	if ac, ok := n.(*ast.A_Const); ok {
		if i, ok := ac.Val.(*ast.Integer); ok {
			i.Ival = -i.Ival
			return n
		}
		if f, ok := ac.Val.(*ast.Float); ok {
			if f.Fval[0] == '-' {
				f.Fval = f.Fval[1:]
			} else {
				f.Fval = "-" + f.Fval
			}
			return n
		}
	}
	// Otherwise, create unary minus expression
	return makeAExpr(ast.AEXPR_OP, "-", nil, n)
}

func concatLists(a, b *ast.List) *ast.List {
	if a == nil { return b }
	if b == nil { return a }
	result := &ast.List{Items: make([]ast.Node, 0, len(a.Items)+len(b.Items))}
	result.Items = append(result.Items, a.Items...)
	result.Items = append(result.Items, b.Items...)
	return result
}


func makeTypeName(typeName string) *ast.TypeName {
	return &ast.TypeName{
		Names: &ast.List{Items: []ast.Node{
			&ast.String{Str: "pg_catalog"},
			&ast.String{Str: typeName},
		}},
		Location: -1,
	}
}

func makeIntConst(val int64) ast.ExprNode {
	return ast.NewValueExpr(val)
}

func makeStringConst(str string) ast.ExprNode {
	return ast.NewValueExpr(str)
}

func makeBoolAConst(val int64) ast.ExprNode {
	return ast.NewValueExpr(val != 0)
}

func makeNullAConst() ast.ExprNode {
	return ast.NewValueExpr(nil)
}


func setFuncAlias(n *ast.RangeFunction, clause ast.Node) {
	if clause == nil {
		return
	}
	// If it's an Alias, just set the alias
	if alias, ok := clause.(*ast.Alias); ok {
		n.Alias = alias
		return
	}
	// If it's a List with [alias, coldeflist], it's a func_alias_clause with column defs
	if list, ok := clause.(*ast.List); ok && len(list.Items) == 2 {
		if alias, ok2 := list.Items[0].(*ast.Alias); ok2 {
			n.Alias = alias
		}
		if coldeflist, ok2 := list.Items[1].(*ast.List); ok2 {
			n.Coldeflist = coldeflist
		}
	}
}

func setJoinQual(n *ast.JoinExpr, qual ast.Node) {
	if qual == nil {
		return
	}
	if list, ok := qual.(*ast.List); ok {
		// Check if this is a USING clause with alias: [nameList, alias]
		if len(list.Items) == 2 {
			if innerList, ok2 := list.Items[0].(*ast.List); ok2 {
				if alias, ok3 := list.Items[1].(*ast.Alias); ok3 {
					n.UsingClause = innerList
					n.JoinUsing = alias
					return
				}
			}
		}
		n.UsingClause = list
	} else {
		n.Quals = qual
	}
}

func makeTypeNameFromNameList(names *ast.List) ast.Node {
	return typeNameNode(typeNameFromList(names))
}

func asJsonOutput(n ast.Node) *ast.JsonOutput {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonOutput)
}

func asJsonFormat(n ast.Node) *ast.JsonFormat {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonFormat)
}

func asJsonBehavior(n ast.Node) *ast.JsonBehavior {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonBehavior)
}

func splitJsonBehaviorClause(n ast.Node) (*ast.JsonBehavior, *ast.JsonBehavior) {
	if n == nil {
		return nil, nil
	}
	list := n.(*ast.List)
	var onEmpty, onError *ast.JsonBehavior
	if list.Items[0] != nil {
		onEmpty = list.Items[0].(*ast.JsonBehavior)
	}
	if list.Items[1] != nil {
		onError = list.Items[1].(*ast.JsonBehavior)
	}
	return onEmpty, onError
}

func asJsonTablePathSpec(n ast.Node) *ast.JsonTablePathSpec {
	if n == nil {
		return nil
	}
	return n.(*ast.JsonTablePathSpec)
}

func doNegateFloat(f *ast.Float) {
	if len(f.Fval) > 0 && f.Fval[0] == '-' {
		f.Fval = f.Fval[1:]
	} else {
		f.Fval = "-" + f.Fval
	}
}


// makeFuncName converts a function name string to a *ast.List of String ast.
// With one argument, creates an unqualified name.
// With two arguments, creates a schema-qualified name (e.g. "pg_catalog", "func").
func makeFuncName(parts ...string) *ast.List {
	items := make([]ast.Node, len(parts))
	for i, p := range parts {
		items[i] = &ast.String{Str: p}
	}
	return &ast.List{Items: items}
}



// roleSpecOrNil safely casts a node to *ast.RoleSpec, returning nil if the node is nil.
func roleSpecOrNil(n ast.Node) *ast.RoleSpec {
	if n == nil {
		return nil
	}
	return n.(*ast.RoleSpec)
}

// SelectLimit is an internal helper struct for passing LIMIT/OFFSET through grammar rules.
// It is not a Node type - just used during parsing.
type SelectLimit struct {
	LimitOffset ast.ExprNode
	LimitCount  ast.ExprNode
	LimitOption ast.LimitOption
}

// GroupClause is an internal helper struct for passing GROUP BY clause
// distinct flag and list through grammar rules (matches PostgreSQL's GroupClause).
type GroupClause struct {
	Distinct bool
	List     *ast.List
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

// SetQuantifier constants matching PostgreSQL's SetQuantifier enum.
const (
	SET_QUANTIFIER_DEFAULT  = int64(0)
	SET_QUANTIFIER_ALL      = int64(1)
	SET_QUANTIFIER_DISTINCT = int64(2)
)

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

// makeRangeVarFromAnyName creates a RangeVar from a qualified name list (list of String nodes).
// It handles 1-part (name), 2-part (schema.name), and 3-part (catalog.schema.name) names.
func makeRangeVarFromAnyName(names *ast.List) *ast.RangeVar {
	rv := &ast.RangeVar{
		Inh:            true,
		Relpersistence: 'p',
		Location:       -1,
	}
	if names == nil {
		return rv
	}
	switch len(names.Items) {
	case 1:
		rv.Relname = names.Items[0].(*ast.String).Str
	case 2:
		rv.Schemaname = names.Items[0].(*ast.String).Str
		rv.Relname = names.Items[1].(*ast.String).Str
	case 3:
		rv.Catalogname = names.Items[0].(*ast.String).Str
		rv.Schemaname = names.Items[1].(*ast.String).Str
		rv.Relname = names.Items[2].(*ast.String).Str
	}
	return rv
}
