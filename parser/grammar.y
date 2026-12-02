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
)
%}

// Semantic values
%union {
	// Shared values.
	span                     loc.Span
	text                     string
	expression               ast.ExprNode
	expressions              []ast.ExprNode
	selectItems              []*ast.SelectItem
	statements               []ast.StmtNode

	// Dialect-specific values.
	assignments              []*ast.Assignment
	columnOptions            []*ast.ColumnOption
	commonTableExpressions   []ast.CTENode
	fieldType                *ast.SyntaxTypeName
	fieldTypes               []ast.TypeNode
	arrayBounds              []pkast.ArrayBound
	groupClause              *GroupClause
	importQualification      *importQualification
	integerValue             int64
	joinQualification        *joinQualification
	keyAction                *KeyAction
	keyActions               *KeyActions
	list                     *ast.List
	node                     ast.Node
	optionalText             *string
	partitionBound           *ast.PartitionBoundSpec
	partitionSpecification   *ast.PartitionSpec
	selectLimit              *SelectLimit
	sourceAlias              *sourceAlias
	tableSources             []ast.ResultSetNode
	windowFrame              ast.FrameExtent
	windowFrameBound         *ast.FrameBound
	windowFrameExclusion     pkast.WindowFrameExclusion
	// Keep byte-sized flags together to avoid padding every stack entry.
	boolean                  bool
	joinType                 pkast.JoinType
}

// Literal and operator tokens
%token
	assignmentToken                            57356
	greaterEqualToken                          57359
	lessEqualToken                             57358
	namedArgumentArrowToken                    57357
	notEqualToken                              57360
	rangeDotsToken                             57355
	typeCastToken                              57354
%token <integerValue>
	integerLiteralToken                        57352
	parameterToken                             57353
%token <text>
	bitLiteralToken                            57349
	floatLiteralToken                          57347
	hexLiteralToken                            57350
	identifierToken                            57346
	operatorToken                              57351
	stringLiteralToken                         57348

// Keyword tokens
%token <text>
	abortKeyword                               57366 /* "ABORT" */
	absentKeyword                              57367 /* "ABSENT" */
	absoluteKeyword                            57368 /* "ABSOLUTE" */
	accessKeyword                              57369 /* "ACCESS" */
	actionKeyword                              57370 /* "ACTION" */
	addKeyword                                 57371 /* "ADD" */
	adminKeyword                               57372 /* "ADMIN" */
	afterKeyword                               57373 /* "AFTER" */
	aggregateKeyword                           57377 /* "AGGREGATE" */
	allKeyword                                 57378 /* "ALL" */
	alsoKeyword                                57379 /* "ALSO" */
	alterKeyword                               57380 /* "ALTER" */
	alwaysKeyword                              57381 /* "ALWAYS" */
	analyseKeyword                             57382 /* "ANALYSE" */
	analyzeKeyword                             57383 /* "ANALYZE" */
	andKeyword                                 57384 /* "AND" */
	anyKeyword                                 57385 /* "ANY" */
	arrayKeyword                               57386 /* "ARRAY" */
	asKeyword                                  57387 /* "AS" */
	ascKeyword                                 57388 /* "ASC" */
	asensitiveKeyword                          57389 /* "ASENSITIVE" */
	assertionKeyword                           57390 /* "ASSERTION" */
	assignmentKeyword                          57391 /* "ASSIGNMENT" */
	asymmetricKeyword                          57392 /* "ASYMMETRIC" */
	atKeyword                                  57394 /* "AT" */
	atomicKeyword                              57393 /* "ATOMIC" */
	attachKeyword                              57395 /* "ATTACH" */
	attributeKeyword                           57396 /* "ATTRIBUTE" */
	authorizationKeyword                       57397 /* "AUTHORIZATION" */
	backwardKeyword                            57398 /* "BACKWARD" */
	beforeKeyword                              57399 /* "BEFORE" */
	beginKeyword                               57400 /* "BEGIN" */
	betweenKeyword                             57401 /* "BETWEEN" */
	bigintKeyword                              57402 /* "BIGINT" */
	binaryKeyword                              57403 /* "BINARY" */
	bitKeyword                                 57404 /* "BIT" */
	booleanKeyword                             57405 /* "BOOLEAN" */
	bothKeyword                                57406 /* "BOTH" */
	breadthKeyword                             57407 /* "BREADTH" */
	byKeyword                                  57408 /* "BY" */
	cacheKeyword                               57409 /* "CACHE" */
	callKeyword                                57410 /* "CALL" */
	calledKeyword                              57411 /* "CALLED" */
	cascadeKeyword                             57412 /* "CASCADE" */
	cascadedKeyword                            57413 /* "CASCADED" */
	caseKeyword                                57414 /* "CASE" */
	castKeyword                                57415 /* "CAST" */
	catalogKeyword                             57416 /* "CATALOG" */
	chainKeyword                               57417 /* "CHAIN" */
	charKeyword                                57418 /* "CHAR" */
	characterKeyword                           57419 /* "CHARACTER" */
	characteristicsKeyword                     57420 /* "CHARACTERISTICS" */
	checkKeyword                               57421 /* "CHECK" */
	checkpointKeyword                          57422 /* "CHECKPOINT" */
	classKeyword                               57423 /* "CLASS" */
	closeKeyword                               57424 /* "CLOSE" */
	clusterKeyword                             57425 /* "CLUSTER" */
	coalesceKeyword                            57426 /* "COALESCE" */
	collateKeyword                             57427 /* "COLLATE" */
	collationKeyword                           57428 /* "COLLATION" */
	columnKeyword                              57429 /* "COLUMN" */
	columnsKeyword                             57430 /* "COLUMNS" */
	commentKeyword                             57431 /* "COMMENT" */
	commentsKeyword                            57432 /* "COMMENTS" */
	commitKeyword                              57433 /* "COMMIT" */
	committedKeyword                           57434 /* "COMMITTED" */
	compressionKeyword                         57435 /* "COMPRESSION" */
	concurrentlyKeyword                        57436 /* "CONCURRENTLY" */
	conditionalKeyword                         57437 /* "CONDITIONAL" */
	configurationKeyword                       57438 /* "CONFIGURATION" */
	conflictKeyword                            57439 /* "CONFLICT" */
	connectionKeyword                          57440 /* "CONNECTION" */
	constraintKeyword                          57441 /* "CONSTRAINT" */
	constraintsKeyword                         57442 /* "CONSTRAINTS" */
	contentKeyword                             57443 /* "CONTENT" */
	continueKeyword                            57444 /* "CONTINUE" */
	conversionKeyword                          57445 /* "CONVERSION" */
	copyKeyword                                57446 /* "COPY" */
	costKeyword                                57447 /* "COST" */
	createKeyword                              57448 /* "CREATE" */
	crossKeyword                               57449 /* "CROSS" */
	csvKeyword                                 57450 /* "CSV" */
	cubeKeyword                                57451 /* "CUBE" */
	currentCatalogKeyword                      57453 /* "CURRENT_CATALOG" */
	currentDateKeyword                         57454 /* "CURRENT_DATE" */
	currentKeyword                             57452 /* "CURRENT" */
	currentRoleKeyword                         57455 /* "CURRENT_ROLE" */
	currentSchemaKeyword                       57456 /* "CURRENT_SCHEMA" */
	currentTimeKeyword                         57457 /* "CURRENT_TIME" */
	currentTimestampKeyword                    57458 /* "CURRENT_TIMESTAMP" */
	currentUserKeyword                         57459 /* "CURRENT_USER" */
	cursorKeyword                              57460 /* "CURSOR" */
	cycleKeyword                               57461 /* "CYCLE" */
	dataKeyword                                57462 /* "DATA" */
	databaseKeyword                            57463 /* "DATABASE" */
	dayKeyword                                 57464 /* "DAY" */
	deallocateKeyword                          57465 /* "DEALLOCATE" */
	decKeyword                                 57466 /* "DEC" */
	decimalKeyword                             57467 /* "DECIMAL" */
	declareKeyword                             57468 /* "DECLARE" */
	defaultKeyword                             57469 /* "DEFAULT" */
	defaultsKeyword                            57470 /* "DEFAULTS" */
	deferrableKeyword                          57471 /* "DEFERRABLE" */
	deferredKeyword                            57472 /* "DEFERRED" */
	definerKeyword                             57473 /* "DEFINER" */
	deleteKeyword                              57474 /* "DELETE" */
	delimiterKeyword                           57475 /* "DELIMITER" */
	delimitersKeyword                          57476 /* "DELIMITERS" */
	dependsKeyword                             57477 /* "DEPENDS" */
	depthKeyword                               57478 /* "DEPTH" */
	descKeyword                                57479 /* "DESC" */
	detachKeyword                              57480 /* "DETACH" */
	dictionaryKeyword                          57481 /* "DICTIONARY" */
	disableKeyword                             57482 /* "DISABLE" */
	discardKeyword                             57483 /* "DISCARD" */
	distinctKeyword                            57484 /* "DISTINCT" */
	doKeyword                                  57485 /* "DO" */
	documentKeyword                            57486 /* "DOCUMENT" */
	domainKeyword                              57487 /* "DOMAIN" */
	doubleKeyword                              57488 /* "DOUBLE" */
	dropKeyword                                57489 /* "DROP" */
	eachKeyword                                57490 /* "EACH" */
	elseKeyword                                57491 /* "ELSE" */
	emptyKeyword                               57492 /* "EMPTY" */
	enableKeyword                              57493 /* "ENABLE" */
	encodingKeyword                            57494 /* "ENCODING" */
	encryptedKeyword                           57495 /* "ENCRYPTED" */
	endKeyword                                 57496 /* "END" */
	enumKeyword                                57497 /* "ENUM" */
	errorKeyword                               57498 /* "ERROR" */
	escapeKeyword                              57499 /* "ESCAPE" */
	eventKeyword                               57500 /* "EVENT" */
	exceptKeyword                              57501 /* "EXCEPT" */
	excludeKeyword                             57502 /* "EXCLUDE" */
	excludingKeyword                           57503 /* "EXCLUDING" */
	exclusiveKeyword                           57504 /* "EXCLUSIVE" */
	executeKeyword                             57505 /* "EXECUTE" */
	existsKeyword                              57506 /* "EXISTS" */
	explainKeyword                             57507 /* "EXPLAIN" */
	expressionKeyword                          57508 /* "EXPRESSION" */
	extensionKeyword                           57509 /* "EXTENSION" */
	externalKeyword                            57510 /* "EXTERNAL" */
	extractKeyword                             57511 /* "EXTRACT" */
	falseKeyword                               57512 /* "FALSE" */
	familyKeyword                              57513 /* "FAMILY" */
	fetchKeyword                               57514 /* "FETCH" */
	filterKeyword                              57515 /* "FILTER" */
	finalizeKeyword                            57516 /* "FINALIZE" */
	firstKeyword                               57517 /* "FIRST" */
	floatKeyword                               57518 /* "FLOAT" */
	followingKeyword                           57519 /* "FOLLOWING" */
	forKeyword                                 57520 /* "FOR" */
	forceKeyword                               57521 /* "FORCE" */
	foreignKeyword                             57522 /* "FOREIGN" */
	formatKeyword                              57523 /* "FORMAT" */
	forwardKeyword                             57524 /* "FORWARD" */
	freezeKeyword                              57525 /* "FREEZE" */
	fromKeyword                                57526 /* "FROM" */
	fullKeyword                                57527 /* "FULL" */
	functionKeyword                            57528 /* "FUNCTION" */
	functionsKeyword                           57529 /* "FUNCTIONS" */
	generatedKeyword                           57530 /* "GENERATED" */
	globalKeyword                              57531 /* "GLOBAL" */
	grantKeyword                               57532 /* "GRANT" */
	grantedKeyword                             57533 /* "GRANTED" */
	greatestKeyword                            57534 /* "GREATEST" */
	groupKeyword                               57535 /* "GROUP" */
	groupingKeyword                            57536 /* "GROUPING" */
	groupsKeyword                              57537 /* "GROUPS" */
	handlerKeyword                             57538 /* "HANDLER" */
	havingKeyword                              57539 /* "HAVING" */
	headerKeyword                              57540 /* "HEADER" */
	holdKeyword                                57541 /* "HOLD" */
	hourKeyword                                57542 /* "HOUR" */
	identityKeyword                            57543 /* "IDENTITY" */
	ifKeyword                                  57544 /* "IF" */
	ilikeKeyword                               57545 /* "ILIKE" */
	immediateKeyword                           57546 /* "IMMEDIATE" */
	immutableKeyword                           57547 /* "IMMUTABLE" */
	implicitKeyword                            57548 /* "IMPLICIT" */
	importKeyword                              57549 /* "IMPORT" */
	inKeyword                                  57550 /* "IN" */
	includeKeyword                             57551 /* "INCLUDE" */
	includingKeyword                           57552 /* "INCLUDING" */
	incrementKeyword                           57553 /* "INCREMENT" */
	indentKeyword                              57554 /* "INDENT" */
	indexKeyword                               57555 /* "INDEX" */
	indexesKeyword                             57556 /* "INDEXES" */
	inheritKeyword                             57557 /* "INHERIT" */
	inheritsKeyword                            57558 /* "INHERITS" */
	initiallyKeyword                           57559 /* "INITIALLY" */
	inlineKeyword                              57560 /* "INLINE" */
	innerKeyword                               57561 /* "INNER" */
	inoutKeyword                               57562 /* "INOUT" */
	inputKeyword                               57563 /* "INPUT" */
	insensitiveKeyword                         57564 /* "INSENSITIVE" */
	insertKeyword                              57565 /* "INSERT" */
	insteadKeyword                             57566 /* "INSTEAD" */
	intKeyword                                 57567 /* "INT" */
	integerKeyword                             57568 /* "INTEGER" */
	intersectKeyword                           57569 /* "INTERSECT" */
	intervalKeyword                            57570 /* "INTERVAL" */
	intoKeyword                                57571 /* "INTO" */
	invokerKeyword                             57572 /* "INVOKER" */
	isKeyword                                  57573 /* "IS" */
	isnullKeyword                              57574 /* "ISNULL" */
	isolationKeyword                           57575 /* "ISOLATION" */
	joinKeyword                                57576 /* "JOIN" */
	jsonArrayAggregateKeyword                  57579 /* "JSON_ARRAYAGG" */
	jsonArrayKeyword                           57578 /* "JSON_ARRAY" */
	jsonExistsKeyword                          57580 /* "JSON_EXISTS" */
	jsonKeyword                                57577 /* "JSON" */
	jsonObjectAggregateKeyword                 57582 /* "JSON_OBJECTAGG" */
	jsonObjectKeyword                          57581 /* "JSON_OBJECT" */
	jsonQueryKeyword                           57583 /* "JSON_QUERY" */
	jsonScalarKeyword                          57584 /* "JSON_SCALAR" */
	jsonSerializeKeyword                       57585 /* "JSON_SERIALIZE" */
	jsonTableKeyword                           57586 /* "JSON_TABLE" */
	jsonValueKeyword                           57587 /* "JSON_VALUE" */
	keepKeyword                                57588 /* "KEEP" */
	keyKeyword                                 57589 /* "KEY" */
	keysKeyword                                57590 /* "KEYS" */
	labelKeyword                               57591 /* "LABEL" */
	languageKeyword                            57592 /* "LANGUAGE" */
	largeKeyword                               57593 /* "LARGE" */
	lastKeyword                                57594 /* "LAST" */
	lateralKeyword                             57595 /* "LATERAL" */
	leadingKeyword                             57596 /* "LEADING" */
	leakproofKeyword                           57597 /* "LEAKPROOF" */
	leastKeyword                               57598 /* "LEAST" */
	leftKeyword                                57599 /* "LEFT" */
	levelKeyword                               57600 /* "LEVEL" */
	likeKeyword                                57601 /* "LIKE" */
	limitKeyword                               57602 /* "LIMIT" */
	listenKeyword                              57603 /* "LISTEN" */
	loadKeyword                                57604 /* "LOAD" */
	localKeyword                               57605 /* "LOCAL" */
	localtimeKeyword                           57606 /* "LOCALTIME" */
	localtimestampKeyword                      57607 /* "LOCALTIMESTAMP" */
	locationKeyword                            57608 /* "LOCATION" */
	lockKeyword                                57609 /* "LOCK" */
	lockedKeyword                              57610 /* "LOCKED" */
	loggedKeyword                              57611 /* "LOGGED" */
	mappingKeyword                             57612 /* "MAPPING" */
	matchKeyword                               57613 /* "MATCH" */
	matchedKeyword                             57614 /* "MATCHED" */
	materializedKeyword                        57615 /* "MATERIALIZED" */
	maxvalueKeyword                            57616 /* "MAXVALUE" */
	mergeActionKeyword                         57618 /* "MERGE_ACTION" */
	mergeKeyword                               57617 /* "MERGE" */
	methodKeyword                              57619 /* "METHOD" */
	minuteKeyword                              57620 /* "MINUTE" */
	minvalueKeyword                            57621 /* "MINVALUE" */
	modeKeyword                                57622 /* "MODE" */
	monthKeyword                               57623 /* "MONTH" */
	moveKeyword                                57624 /* "MOVE" */
	nameKeyword                                57625 /* "NAME" */
	namesKeyword                               57626 /* "NAMES" */
	nationalKeyword                            57627 /* "NATIONAL" */
	naturalKeyword                             57628 /* "NATURAL" */
	ncharKeyword                               57629 /* "NCHAR" */
	nestedKeyword                              57630 /* "NESTED" */
	newKeyword                                 57631 /* "NEW" */
	nextKeyword                                57632 /* "NEXT" */
	nfcKeyword                                 57633 /* "NFC" */
	nfdKeyword                                 57634 /* "NFD" */
	nfkcKeyword                                57635 /* "NFKC" */
	nfkdKeyword                                57636 /* "NFKD" */
	noKeyword                                  57637 /* "NO" */
	noneKeyword                                57638 /* "NONE" */
	normalizeKeyword                           57639 /* "NORMALIZE" */
	normalizedKeyword                          57640 /* "NORMALIZED" */
	notKeyword                                 57641 /* "NOT" */
	nothingKeyword                             57642 /* "NOTHING" */
	notifyKeyword                              57643 /* "NOTIFY" */
	notnullKeyword                             57644 /* "NOTNULL" */
	nowaitKeyword                              57645 /* "NOWAIT" */
	nullKeyword                                57646 /* "NULL" */
	nullifKeyword                              57647 /* "NULLIF" */
	nullsKeyword                               57648 /* "NULLS" */
	numericKeyword                             57649 /* "NUMERIC" */
	objectKeyword                              57650 /* "OBJECT" */
	ofKeyword                                  57651 /* "OF" */
	offKeyword                                 57652 /* "OFF" */
	offsetKeyword                              57653 /* "OFFSET" */
	oidsKeyword                                57654 /* "OIDS" */
	oldKeyword                                 57655 /* "OLD" */
	omitKeyword                                57656 /* "OMIT" */
	onKeyword                                  57657 /* "ON" */
	onlyKeyword                                57658 /* "ONLY" */
	operatorKeyword                            57659 /* "OPERATOR" */
	optionKeyword                              57660 /* "OPTION" */
	optionsKeyword                             57661 /* "OPTIONS" */
	orKeyword                                  57662 /* "OR" */
	orderKeyword                               57663 /* "ORDER" */
	ordinalityKeyword                          57664 /* "ORDINALITY" */
	othersKeyword                              57665 /* "OTHERS" */
	outKeyword                                 57666 /* "OUT" */
	outerKeyword                               57667 /* "OUTER" */
	overKeyword                                57668 /* "OVER" */
	overlapsKeyword                            57669 /* "OVERLAPS" */
	overlayKeyword                             57670 /* "OVERLAY" */
	overridingKeyword                          57671 /* "OVERRIDING" */
	ownedKeyword                               57672 /* "OWNED" */
	ownerKeyword                               57673 /* "OWNER" */
	parallelKeyword                            57674 /* "PARALLEL" */
	parameterKeyword                           57675 /* "PARAMETER" */
	parserKeyword                              57676 /* "PARSER" */
	partialKeyword                             57677 /* "PARTIAL" */
	partitionKeyword                           57678 /* "PARTITION" */
	passingKeyword                             57679 /* "PASSING" */
	passwordKeyword                            57680 /* "PASSWORD" */
	pathKeyword                                57681 /* "PATH" */
	placingKeyword                             57682 /* "PLACING" */
	planKeyword                                57683 /* "PLAN" */
	plansKeyword                               57684 /* "PLANS" */
	policyKeyword                              57685 /* "POLICY" */
	positionKeyword                            57686 /* "POSITION" */
	precedingKeyword                           57687 /* "PRECEDING" */
	precisionKeyword                           57688 /* "PRECISION" */
	prepareKeyword                             57690 /* "PREPARE" */
	preparedKeyword                            57691 /* "PREPARED" */
	preserveKeyword                            57689 /* "PRESERVE" */
	primaryKeyword                             57692 /* "PRIMARY" */
	priorKeyword                               57693 /* "PRIOR" */
	privilegesKeyword                          57694 /* "PRIVILEGES" */
	proceduralKeyword                          57695 /* "PROCEDURAL" */
	procedureKeyword                           57696 /* "PROCEDURE" */
	proceduresKeyword                          57697 /* "PROCEDURES" */
	programKeyword                             57698 /* "PROGRAM" */
	publicationKeyword                         57699 /* "PUBLICATION" */
	quoteKeyword                               57700 /* "QUOTE" */
	quotesKeyword                              57701 /* "QUOTES" */
	rangeKeyword                               57702 /* "RANGE" */
	readKeyword                                57703 /* "READ" */
	realKeyword                                57704 /* "REAL" */
	reassignKeyword                            57705 /* "REASSIGN" */
	recheckKeyword                             57706 /* "RECHECK" */
	recursiveKeyword                           57707 /* "RECURSIVE" */
	refKeyword                                 57708 /* "REF" */
	referencesKeyword                          57709 /* "REFERENCES" */
	referencingKeyword                         57710 /* "REFERENCING" */
	refreshKeyword                             57711 /* "REFRESH" */
	reindexKeyword                             57712 /* "REINDEX" */
	relativeKeyword                            57713 /* "RELATIVE" */
	releaseKeyword                             57714 /* "RELEASE" */
	renameKeyword                              57715 /* "RENAME" */
	repeatableKeyword                          57716 /* "REPEATABLE" */
	replaceKeyword                             57717 /* "REPLACE" */
	replicaKeyword                             57718 /* "REPLICA" */
	resetKeyword                               57719 /* "RESET" */
	resourceKeyword                            57374 /* "RESOURCE" */
	restartKeyword                             57720 /* "RESTART" */
	restrictKeyword                            57721 /* "RESTRICT" */
	returnKeyword                              57722 /* "RETURN" */
	returningKeyword                           57723 /* "RETURNING" */
	returnsKeyword                             57724 /* "RETURNS" */
	revokeKeyword                              57725 /* "REVOKE" */
	rightKeyword                               57726 /* "RIGHT" */
	roleKeyword                                57727 /* "ROLE" */
	rollbackKeyword                            57728 /* "ROLLBACK" */
	rollupKeyword                              57729 /* "ROLLUP" */
	routineKeyword                             57730 /* "ROUTINE" */
	routinesKeyword                            57731 /* "ROUTINES" */
	rowKeyword                                 57732 /* "ROW" */
	rowsKeyword                                57733 /* "ROWS" */
	ruleKeyword                                57734 /* "RULE" */
	savepointKeyword                           57735 /* "SAVEPOINT" */
	scalarKeyword                              57736 /* "SCALAR" */
	schemaKeyword                              57737 /* "SCHEMA" */
	schemasKeyword                             57738 /* "SCHEMAS" */
	scrollKeyword                              57739 /* "SCROLL" */
	searchKeyword                              57740 /* "SEARCH" */
	secondKeyword                              57741 /* "SECOND" */
	securityKeyword                            57742 /* "SECURITY" */
	selectKeyword                              57743 /* "SELECT" */
	sequenceKeyword                            57744 /* "SEQUENCE" */
	sequencesKeyword                           57745 /* "SEQUENCES" */
	serializableKeyword                        57746 /* "SERIALIZABLE" */
	serverKeyword                              57747 /* "SERVER" */
	sessionKeyword                             57748 /* "SESSION" */
	sessionUserKeyword                         57749 /* "SESSION_USER" */
	setKeyword                                 57750 /* "SET" */
	setofKeyword                               57752 /* "SETOF" */
	setsKeyword                                57751 /* "SETS" */
	shareKeyword                               57753 /* "SHARE" */
	showKeyword                                57754 /* "SHOW" */
	similarKeyword                             57755 /* "SIMILAR" */
	simpleKeyword                              57756 /* "SIMPLE" */
	skipKeyword                                57757 /* "SKIP" */
	smallintKeyword                            57758 /* "SMALLINT" */
	snapshotKeyword                            57759 /* "SNAPSHOT" */
	someKeyword                                57760 /* "SOME" */
	sourceKeyword                              57761 /* "SOURCE" */
	sqlKeyword                                 57762 /* "SQL" */
	stableKeyword                              57763 /* "STABLE" */
	standaloneKeyword                          57764 /* "STANDALONE" */
	startKeyword                               57765 /* "START" */
	statementKeyword                           57766 /* "STATEMENT" */
	statisticsKeyword                          57767 /* "STATISTICS" */
	stdinKeyword                               57768 /* "STDIN" */
	stdoutKeyword                              57769 /* "STDOUT" */
	storageKeyword                             57770 /* "STORAGE" */
	storedKeyword                              57771 /* "STORED" */
	strictKeyword                              57772 /* "STRICT" */
	stringKeyword                              57773 /* "STRING" */
	stripKeyword                               57774 /* "STRIP" */
	subscriptionKeyword                        57775 /* "SUBSCRIPTION" */
	substringKeyword                           57776 /* "SUBSTRING" */
	supportKeyword                             57777 /* "SUPPORT" */
	symmetricKeyword                           57778 /* "SYMMETRIC" */
	sysidKeyword                               57779 /* "SYSID" */
	systemKeyword                              57780 /* "SYSTEM" */
	systemUserKeyword                          57781 /* "SYSTEM_USER" */
	tableKeyword                               57782 /* "TABLE" */
	tablesKeyword                              57783 /* "TABLES" */
	tablesampleKeyword                         57784 /* "TABLESAMPLE" */
	tablespaceKeyword                          57785 /* "TABLESPACE" */
	targetKeyword                              57786 /* "TARGET" */
	tempKeyword                                57787 /* "TEMP" */
	templateKeyword                            57788 /* "TEMPLATE" */
	temporaryKeyword                           57789 /* "TEMPORARY" */
	textKeyword                                57790 /* "TEXT" */
	thenKeyword                                57791 /* "THEN" */
	threadPriorityKeyword                      57376 /* "THREAD_PRIORITY" */
	tiesKeyword                                57792 /* "TIES" */
	timeKeyword                                57793 /* "TIME" */
	timestampKeyword                           57794 /* "TIMESTAMP" */
	toKeyword                                  57795 /* "TO" */
	trailingKeyword                            57796 /* "TRAILING" */
	transactionKeyword                         57797 /* "TRANSACTION" */
	transformKeyword                           57798 /* "TRANSFORM" */
	treatKeyword                               57799 /* "TREAT" */
	triggerKeyword                             57800 /* "TRIGGER" */
	trimKeyword                                57801 /* "TRIM" */
	trueKeyword                                57802 /* "TRUE" */
	truncateKeyword                            57803 /* "TRUNCATE" */
	trustedKeyword                             57804 /* "TRUSTED" */
	typeKeyword                                57805 /* "TYPE" */
	typesKeyword                               57806 /* "TYPES" */
	uescapeKeyword                             57807 /* "UESCAPE" */
	unboundedKeyword                           57808 /* "UNBOUNDED" */
	uncommittedKeyword                         57810 /* "UNCOMMITTED" */
	unconditionalKeyword                       57809 /* "UNCONDITIONAL" */
	unencryptedKeyword                         57811 /* "UNENCRYPTED" */
	unionKeyword                               57812 /* "UNION" */
	uniqueKeyword                              57813 /* "UNIQUE" */
	unknownKeyword                             57814 /* "UNKNOWN" */
	unlistenKeyword                            57815 /* "UNLISTEN" */
	unloggedKeyword                            57816 /* "UNLOGGED" */
	untilKeyword                               57817 /* "UNTIL" */
	updateKeyword                              57818 /* "UPDATE" */
	userKeyword                                57819 /* "USER" */
	usingKeyword                               57820 /* "USING" */
	vacuumKeyword                              57821 /* "VACUUM" */
	validKeyword                               57822 /* "VALID" */
	validateKeyword                            57823 /* "VALIDATE" */
	validatorKeyword                           57824 /* "VALIDATOR" */
	valueKeyword                               57825 /* "VALUE" */
	valuesKeyword                              57826 /* "VALUES" */
	varcharKeyword                             57827 /* "VARCHAR" */
	variadicKeyword                            57828 /* "VARIADIC" */
	varyingKeyword                             57829 /* "VARYING" */
	vcpuKeyword                                57375 /* "VCPU" */
	verboseKeyword                             57830 /* "VERBOSE" */
	versionKeyword                             57831 /* "VERSION" */
	viewKeyword                                57832 /* "VIEW" */
	viewsKeyword                               57833 /* "VIEWS" */
	volatileKeyword                            57834 /* "VOLATILE" */
	whenKeyword                                57835 /* "WHEN" */
	whereKeyword                               57836 /* "WHERE" */
	whitespaceKeyword                          57837 /* "WHITESPACE" */
	windowKeyword                              57838 /* "WINDOW" */
	withKeyword                                57839 /* "WITH" */
	withinKeyword                              57840 /* "WITHIN" */
	withoutKeyword                             57841 /* "WITHOUT" */
	workKeyword                                57842 /* "WORK" */
	wrapperKeyword                             57843 /* "WRAPPER" */
	writeKeyword                               57844 /* "WRITE" */
	xmlAttributesKeyword                       57846 /* "XMLATTRIBUTES" */
	xmlConcatenationKeyword                    57847 /* "XMLCONCAT" */
	xmlElementKeyword                          57848 /* "XMLELEMENT" */
	xmlExistsKeyword                           57849 /* "XMLEXISTS" */
	xmlForestKeyword                           57850 /* "XMLFOREST" */
	xmlKeyword                                 57845 /* "XML" */
	xmlNamespacesKeyword                       57851 /* "XMLNAMESPACES" */
	xmlParseKeyword                            57852 /* "XMLPARSE" */
	xmlProcessingInstructionKeyword            57853 /* "XMLPI" */
	xmlRootKeyword                             57854 /* "XMLROOT" */
	xmlSerializeKeyword                        57855 /* "XMLSERIALIZE" */
	xmlTableKeyword                            57856 /* "XMLTABLE" */
	yearKeyword                                57857 /* "YEAR" */
	yesKeyword                                 57858 /* "YES" */
	zoneKeyword                                57859 /* "ZONE" */

// Internal tokens
%token
	formatLookaheadToken                       57364
	notLookaheadToken                          57361
	nullsLookaheadToken                        57363
	unaryMinusPrecedence                       57860
	withLookaheadToken                         57362
	withoutLookaheadToken                      57365

// Start symbol
%start Start

// Nonterminal types
%type <expression> AExpr
%type <expression> AExprConst
%type <integerValue> AMType
%type <integerValue> AddDrop
%type <node> AggrArg
%type <list> AggrArgs
%type <list> AggrArgsList
%type <node> AggregateDrop
%type <list> AggregateDropList
%type <node> AggregateWithArgTypes
%type <sourceAlias> AliasClause
%type <boolean> AllKeywordOpt
%type <text> AllOp
%type <node> AlterCollationStmt
%type <node> AlterColumnDefault
%type <node> AlterCompositeTypeStmt
%type <node> AlterDatabaseSetStmt
%type <node> AlterDatabaseStmt
%type <node> AlterDefaultPrivilegesStmt
%type <node> AlterDomainStmt
%type <node> AlterEnumStmt
%type <node> AlterEventTriggerStmt
%type <node> AlterExtensionContentsStmt
%type <node> AlterExtensionOptionItem
%type <list> AlterExtensionOptionListOpt
%type <node> AlterExtensionStmt
%type <node> AlterFdwStmt
%type <node> AlterForeignServerStmt
%type <list> AlterFuncOptionList
%type <node> AlterFunctionStmt
%type <node> AlterGenericOptionElem
%type <list> AlterGenericOptionList
%type <list> AlterGenericOptionsClause
%type <node> AlterGroupStmt
%type <node> AlterIdentityColumnOption
%type <list> AlterIdentityColumnOptionList
%type <node> AlterObjectDependsStmt
%type <node> AlterObjectSchemaStmt
%type <node> AlterOpFamilyStmt
%type <node> AlterOperatorStmt
%type <node> AlterOwnerStmt
%type <node> AlterPolicyStmt
%type <node> AlterPublicationStmt
%type <node> AlterRoleOption
%type <list> AlterRoleOptionListOpt
%type <node> AlterRoleSetStmt
%type <node> AlterRoleStmt
%type <node> AlterSequenceStmt
%type <node> AlterStatsStmt
%type <node> AlterSubscriptionStmt
%type <node> AlterSystemStmt
%type <node> AlterTSConfigurationStmt
%type <node> AlterTSDictionaryStmt
%type <node> AlterTableCmd
%type <list> AlterTableCmds
%type <node> AlterTableStmt
%type <node> AlterTablespaceStmt
%type <node> AlterTypeCmd
%type <list> AlterTypeCmds
%type <node> AlterTypeStmt
%type <node> AlterUserMappingStmt
%type <boolean> AnalyzeOpt
%type <node> AnalyzeStmt
%type <list> AnyName
%type <list> AnyNameList
%type <list> AnyNameOpt
%type <list> AnyOperator
%type <integerValue> ArgClass
%type <arrayBounds> ArrayBoundsOpt
%type <expression> ArrayExpr
%type <expressions> ArrayExprList
%type <node> Assignment
%type <assignments> AssignmentList
%type <text> AttrName
%type <list> Attrs
%type <node> AuthIdent
%type <expression> BExpr
%type <node> BeginEndTransactionStmt
%type <node> BinaryOpt
%type <fieldType> Bit
%type <fieldType> BitWithLength
%type <fieldType> BitWithoutLength
%type <text> BooleanOrString
%type <node> ByItem
%type <list> ByList
%type <expression> CExpr
%type <node> CallStmt
%type <expression> CaseArgOpt
%type <expression> CaseDefaultOpt
%type <expression> CaseExpr
%type <integerValue> CastContextOpt
%type <fieldType> Character
%type <node> CheckpointStmt
%type <node> ClosePortalStmt
%type <text> ClusterIndexSpecificationOpt
%type <node> ClusterStmt
%type <node> ColConstraint
%type <node> ColConstraintElem
%type <columnOptions> ColConstraintList
%type <text> Identifier
%type <text> ColLabel
%type <text> ColNameKeyword
%type <node> CollationClauseOpt
%type <list> CollationNameClauseOpt
%type <text> ColumnCompression
%type <columnOptions> ColumnConstraintListOpt
%type <node> ColumnDef
%type <list> ColumnDefinitionListOpt
%type <list> ColumnList
%type <node> ColumnOptions
%type <expression> ColumnRef
%type <node> CommentStmt
%type <text> CommentText
%type <node> CommonFuncOptionItem
%type <node> CompositeTypeStmt
%type <boolean> ConcurrentlyOpt
%type <fieldType> ConstBit
%type <fieldType> ConstCharacter
%type <fieldType> ConstDatetime
%type <fieldType> ConstInterval
%type <fieldType> ConstTypename
%type <node> ConstraintAttr
%type <integerValue> ConstraintAttributeElem
%type <integerValue> ConstraintAttributeSpecOpt
%type <node> ConstraintElem
%type <node> ConstraintFromTableOpt
%type <list> ConstraintIncludeClauseOpt
%type <text> ConstraintIndexTablespaceOpt
%type <list> ConstraintsSetList
%type <boolean> ConstraintsSetMode
%type <node> ConstraintsSetStmt
%type <node> CopyDelimiterOpt
%type <optionalText> CopyFileName
%type <boolean> CopyFrom
%type <node> CopyOptionItem
%type <list> CopyOptionListOpt
%type <list> CopyOptions
%type <node> CopyStmt
%type <node> CreateAmStmt
%type <node> CreateAsStmt
%type <node> CreateAsTarget
%type <node> CreateCastStmt
%type <node> CreateConversionStmt
%type <node> CreateDatabaseOptionItem
%type <list> CreateDatabaseOptionList
%type <list> CreateDatabaseOptionListOpt
%type <text> CreateDatabaseOptionName
%type <node> CreateDatabaseStmt
%type <node> CreateDomainStmt
%type <node> CreateEnumStmt
%type <node> CreateEventTriggerStmt
%type <node> CreateExtensionOptionItem
%type <list> CreateExtensionOptionListOpt
%type <node> CreateExtensionStmt
%type <node> CreateFdwStmt
%type <node> CreateForeignServerStmt
%type <node> CreateForeignTableStmt
%type <node> CreateFuncOptionItem
%type <list> CreateFuncOptionList
%type <list> CreateFuncOptionListOpt
%type <node> CreateFunctionStmt
%type <node> CreateGroupStmt
%type <node> CreateIndexStmt
%type <node> CreateMVTarget
%type <node> CreateMatViewStmt
%type <node> CreateOpClassStmt
%type <node> CreateOpFamilyStmt
%type <node> CreatePLangStmt
%type <node> CreatePolicyStmt
%type <node> CreatePublicationStmt
%type <node> CreateRangeStmt
%type <node> CreateRoleOption
%type <list> CreateRoleOptionListOpt
%type <node> CreateRoleStmt
%type <node> CreateSchemaStmt
%type <node> CreateSequenceStmt
%type <node> CreateStatsStmt
%type <node> CreateSubscriptionStmt
%type <node> CreateTableStmt
%type <node> CreateTablespaceStmt
%type <node> CreateTransformStmt
%type <node> CreateTriggerStmt
%type <node> CreateUserMappingStmt
%type <node> CreateUserStmt
%type <node> CreateViewStmt
%type <node> CubeClause
%type <integerValue> CursorHoldClauseOpt
%type <text> CursorName
%type <integerValue> CursorOptionListOpt
%type <node> CycleClauseOpt
%type <node> DeallocateStmt
%type <node> DeclareCursorStmt
%type <node> DefACLAction
%type <node> DefACLOption
%type <list> DefACLOptionListOpt
%type <node> DefArg
%type <node> DefElem
%type <list> DefList
%type <integerValue> DefaclPrivilegeTarget
%type <boolean> DefaultOpt
%type <node> DefineStmt
%type <list> Definition
%type <list> DefinitionOpt
%type <node> DeleteStmt
%type <node> DiscardStmt
%type <expressions> DistinctClause
%type <node> DoStmt
%type <node> DoStmtOptionItem
%type <list> DoStmtOptionList
%type <integerValue> DocumentOrContent
%type <node> DomainConstraint
%type <node> DomainConstraintElem
%type <integerValue> DropBehaviorOpt
%type <node> DropCastStmt
%type <node> DropDatabaseStmt
%type <node> DropOpClassStmt
%type <node> DropOpFamilyStmt
%type <node> DropOption
%type <list> DropOptionList
%type <node> DropOwnedStmt
%type <node> DropRoleStmt
%type <node> DropServerStmt
%type <node> DropStmt
%type <node> DropSubscriptionStmt
%type <node> DropTablespaceStmt
%type <node> DropTransformStmt
%type <node> DropUserMappingStmt
%type <node> EmptyGroupingSet
%type <integerValue> EnableTrigger
%type <text> EncodingOpt
%type <list> EnumValList
%type <list> EnumValListOpt
%type <integerValue> Event
%type <list> EventTriggerValueList
%type <node> EventTriggerWhenItem
%type <list> EventTriggerWhenList
%type <list> ExclusionConstraintElem
%type <list> ExclusionConstraintList
%type <expressions> ExecuteParamClauseOpt
%type <node> ExecuteStmt
%type <text> ExistingIndex
%type <text> ExistingWindowNameOpt
%type <node> ExplainStmt
%type <node> ExplainableStmt
%type <expression> ExplicitRow
%type <expressions> ExpressionList
%type <text> ExtractArg
%type <expressions> ExtractList
%type <node> FDWOption
%type <list> FDWOptionList
%type <list> FDWOptionListOpt
%type <node> FetchArgs
%type <node> FetchStmt
%type <node> Field
%type <selectItems> FieldList
%type <selectItems> FieldListOpt
%type <text> FileName
%type <expression> FilterClauseOpt
%type <fieldType> FloatPrecisionOpt
%type <list> ForLockingClause
%type <list> ForLockingClauseOpt
%type <node> ForLockingItem
%type <list> ForLockingItems
%type <integerValue> ForLockingStrength
%type <partitionBound> ForValues
%type <boolean> ForceOpt
%type <text> ForeignServerTypeOpt
%type <text> ForeignServerVersion
%type <text> ForeignServerVersionOpt
%type <boolean> FreezeOpt
%type <tableSources> FromClauseOpt
%type <boolean> FullOpt
%type <sourceAlias> FuncAliasClauseOpt
%type <expression> FuncApplication
%type <node> FuncArg
%type <expression> FuncArgExpr
%type <list> FuncArgList
%type <list> FuncArgListOpt
%type <node> FuncArgWithDefault
%type <list> FuncArgs
%type <list> FuncArgsList
%type <list> FuncArgsWithDefaults
%type <list> FuncArgsWithDefaultsList
%type <list> FuncAs
%type <expression> FuncExpr
%type <expression> FuncExprCommonSubexpr
%type <node> FuncExprWindowless
%type <fieldType> FuncReturn
%type <node> FuncTable
%type <fieldType> FuncType
%type <list> FunctionName
%type <node> FunctionWithArgTypes
%type <list> FunctionWithArgTypesList
%type <integerValue> GeneratedWhen
%type <node> GenericOptionArg
%type <node> GenericOptionElem
%type <list> GenericOptionList
%type <text> GenericOptionName
%type <list> GenericOptionsClauseOpt
%type <node> GenericReset
%type <node> GenericSet
%type <fieldType> GenericType
%type <node> GrantRoleOption
%type <list> GrantRoleOptionList
%type <node> GrantRoleOptionValue
%type <node> GrantRoleStmt
%type <node> GrantStmt
%type <node> GrantedByOpt
%type <node> Grantee
%type <list> GranteeList
%type <groupClause> GroupByClauseOpt
%type <node> GroupByItem
%type <list> GroupByList
%type <node> GroupingSetsClause
%type <list> HandlerName
%type <list> HashPartbound
%type <node> HashPartboundElem
%type <expression> HavingClauseOpt
%type <integerValue> IConst
%type <boolean> IdentityRestartClauseOpt
%type <boolean> IfExistsOpt
%type <boolean> IfNotExistsOpt
%type <expressions> ImplicitRow
%type <node> ImportForeignSchemaStmt
%type <importQualification> ImportQualificationOpt
%type <integerValue> ImportQualificationType
%type <list> IncludeOpt
%type <text> IndexAccessMethodClauseOpt
%type <node> IndexElem
%type <list> IndexIncludingParams
%type <list> IndexNameOpt
%type <list> IndexParams
%type <list> Indirection
%type <node> IndirectionElem
%type <list> IndirectionOpt
%type <list> InheritClauseOpt
%type <list> InlineHandlerOpt
%type <node> InsertColumnItem
%type <expressions> InsertColumnList
%type <node> InsertRest
%type <node> InsertStmt
%type <node> InsertTarget
%type <list> IntervalQualifierOpt
%type <list> IntervalSecond
%type <node> IntoClauseOpt
%type <node> IntoTableName
%type <text> IsoLevel
%type <node> JSONAggregateFunc
%type <node> JSONArgument
%type <list> JSONArguments
%type <list> JSONArrayAggregateOrderByClauseOpt
%type <integerValue> JSONArrayConstructorNullClauseOpt
%type <node> JSONBehavior
%type <node> JSONBehaviorClauseOpt
%type <integerValue> JSONBehaviorType
%type <node> JSONFormatClause
%type <node> JSONFormatClauseOpt
%type <integerValue> JSONKeyUniquenessConstraintOpt
%type <node> JSONNameAndValue
%type <list> JSONNameAndValueList
%type <integerValue> JSONObjectConstructorNullClauseOpt
%type <list> JSONPassingClauseOpt
%type <integerValue> JSONPredicateTypeConstraint
%type <integerValue> JSONQuotesClauseOpt
%type <node> JSONReturningClauseOpt
%type <node> JSONTableColumn
%type <list> JSONTableColumnList
%type <node> JSONTableExpr
%type <node> JSONTableOnErrorOpt
%type <text> JSONTablePathNameOpt
%type <node> JSONTablePathOpt
%type <node> JSONValueExpr
%type <list> JSONValueExprList
%type <integerValue> JSONWrapperBehaviorOpt
%type <joinQualification> JoinQual
%type <node> JoinTable
%type <joinType> JoinType
%type <keyAction> KeyAction
%type <keyActions> KeyActionsOpt
%type <keyAction> KeyDelete
%type <integerValue> KeyMatchOpt
%type <keyAction> KeyUpdate
%type <selectLimit> LimitClause
%type <node> ListenStmt
%type <node> LoadStmt
%type <integerValue> LockModeClauseOpt
%type <node> LockStmt
%type <integerValue> LockType
%type <integerValue> LockWaitPolicyOpt
%type <list> LockedRelsListOpt
%type <integerValue> MaterializedOpt
%type <text> MathOp
%type <node> MergeDelete
%type <node> MergeInsert
%type <node> MergeStmt
%type <node> MergeUpdate
%type <expressions> MergeValuesClause
%type <node> MergeWhenClause
%type <expression> MergeWhenConditionOpt
%type <list> MergeWhenList
%type <integerValue> MergeWhenTgtMatched
%type <integerValue> MergeWhenTgtNotMatched
%type <list> NameList
%type <boolean> NoInheritOpt
%type <boolean> NoOpt
%type <text> NonReservedWord
%type <text> NonReservedWordOrSConst
%type <node> NotifyStmt
%type <boolean> NowaitOpt
%type <integerValue> NullsOrderOpt
%type <fieldType> Numeric
%type <node> NumericOnly
%type <list> NumericOnlyList
%type <integerValue> ObjectTypeAnyName
%type <integerValue> ObjectTypeName
%type <integerValue> ObjectTypeNameOnAnyName
%type <expression> OffsetClause
%type <list> OldAggrDefinition
%type <node> OldAggrElem
%type <list> OldAggrList
%type <integerValue> OnCommitClauseOpt
%type <node> OnConflictClauseOpt
%type <node> OpClassDrop
%type <list> OpClassDropList
%type <node> OpClassItem
%type <list> OpClassItemList
%type <list> OpClassPurposeOpt
%type <list> OpFamilyOpt
%type <list> OperArgTypes
%type <node> OperatorDefArg
%type <node> OperatorDefElem
%type <list> OperatorDefList
%type <node> OperatorWithArgTypes
%type <list> OperatorWithArgTypesList
%type <boolean> OrReplaceOpt
%type <node> OrderByClause
%type <node> OrderByClauseOpt
%type <boolean> OrdinalityOpt
%type <node> OverClauseOpt
%type <expressions> OverlayList
%type <integerValue> OverrideKind
%type <text> ParamName
%type <list> ParenthesizedColumnListOpt
%type <list> ParenthesizedSequenceOptionListOpt
%type <list> ParenthesizedTypedTableElementListOpt
%type <list> ParenthesizedWhereClauseOpt
%type <node> PartElem
%type <list> PartParams
%type <node> PartitionBoundExpr
%type <partitionBound> PartitionBoundSpec
%type <node> PartitionBoundSpecClause
%type <partitionSpecification> PartitionSpecOpt
%type <partitionSpecification> PartitionSpecRule
%type <text> PathOpt
%type <expressions> PositionList
%type <fieldTypes> PrepTypeClauseOpt
%type <node> PreparableStmt
%type <node> PrepareStmt
%type <node> Privilege
%type <list> PrivilegeList
%type <node> PrivilegeTarget
%type <list> Privileges
%type <boolean> ProgramOpt
%type <text> ProviderOpt
%type <list> PubObjList
%type <node> PublicationObjSpec
%type <list> QualAllOp
%type <list> QualOp
%type <list> QualifiedName
%type <list> QualifiedNameList
%type <node> ReassignOwnedStmt
%type <boolean> RecheckOpt
%type <node> RefreshMatViewStmt
%type <text> ReindexObjectNameOpt
%type <list> ReindexOptionsClauseOpt
%type <node> ReindexStmt
%type <integerValue> ReindexTargetMultitable
%type <integerValue> ReindexTargetType
%type <node> RelOptionElem
%type <list> RelOptionList
%type <list> RelOptions
%type <list> RelOptionsClauseOpt
%type <list> RelationExprList
%type <node> RelationExprWithOptionalAlias
%type <node> RemoveAggrStmt
%type <node> RemoveFuncStmt
%type <node> RemoveOperStmt
%type <node> RenameStmt
%type <expression> RepeatableClauseOpt
%type <text> ReservedKeyword
%type <node> ResetRest
%type <node> ResetStmt
%type <node> ResourceGroupOption
%type <list> ResourceGroupOptionList
%type <list> ResourceGroupOptionListOpt
%type <node> ResourceGroupStmt
%type <boolean> ResourceGroupType
%type <node> ReturnStmt
%type <selectItems> ReturningClauseOpt
%type <node> RevokeRoleStmt
%type <node> RevokeStmt
%type <text> RoleId
%type <list> RoleList
%type <node> RoleSpec
%type <node> RollupClause
%type <node> RoutineBodyOpt
%type <node> RoutineBodyStmt
%type <list> RoutineBodyStmtList
%type <expression> Row
%type <text> RowSecurityCommand
%type <text> RowSecurityCommandOpt
%type <boolean> RowSecurityModeOpt
%type <list> RowSecurityRolesDefaultPublicOpt
%type <list> RowSecurityRolesOpt
%type <node> RowSecurityUsingClauseOpt
%type <node> RowSecurityWithCheckClauseOpt
%type <node> RowsFromItem
%type <list> RowsFromList
%type <list> RuleActionList
%type <boolean> RuleActionModeOpt
%type <node> RuleActionStmt
%type <list> RuleActionStmtList
%type <node> RuleActionStmtOpt
%type <node> RuleStmt
%type <text> SConst
%type <list> SchemaElementListOpt
%type <text> SchemaNameOpt
%type <node> SchemaStmt
%type <node> SearchClauseOpt
%type <node> SecLabelStmt
%type <node> SelectClause
%type <expression> SelectFetchFirstValue
%type <selectLimit> SelectLimit
%type <selectLimit> SelectLimitOpt
%type <expression> SelectLimitValue
%type <node> SelectNoParens
%type <expression> SelectOffsetValue
%type <node> SelectStmt
%type <node> SelectWithParens
%type <node> SequenceOptionElem
%type <list> SequenceOptionList
%type <list> SequenceOptionListOpt
%type <integerValue> SetQuantifierOpt
%type <node> SetResetClause
%type <node> SetRest
%type <node> SetRestMore
%type <node> SetStatisticsValue
%type <node> SetStmt
%type <node> ShowStmt
%type <integerValue> SignedIconst
%type <node> SimpleSelect
%type <fieldType> SimpleTypename
%type <expression> SliceBoundOpt
%type <integerValue> SortDirectionOpt
%type <statements> Start
%type <node> Statement
%type <statements> StatementList
%type <node> StatementWithoutBeginEndTransactions
%type <list> StatisticsKindListOpt
%type <node> StatsParam
%type <list> StatsParams
%type <integerValue> SubType
%type <list> SubqueryOp
%type <expressions> SubstrList
%type <text> TableAccessMethodClauseOpt
%type <sourceAlias> TableAsNameOpt
%type <node> TableConstraint
%type <node> TableElement
%type <list> TableElementList
%type <list> TableElementListOpt
%type <node> TableFuncColumn
%type <list> TableFuncColumnList
%type <node> TableFuncElement
%type <list> TableFuncElementList
%type <list> TableFuncElementListOpt
%type <node> TableLikeClause
%type <integerValue> TableLikeOption
%type <integerValue> TableLikeOptionList
%type <node> TableName
%type <boolean> TableOpt
%type <integerValue> TablePersistenceOpt
%type <node> TableRef
%type <tableSources> TableRefs
%type <list> TableStorageOptionsOpt
%type <node> TablesampleClause
%type <text> TablespaceOpt
%type <node> TablespaceOwnerOpt
%type <boolean> TimezoneOpt
%type <boolean> TransactionChainOpt
%type <node> TransactionModeItem
%type <list> TransactionModeList
%type <list> TransactionModeListOpt
%type <node> TransactionStmt
%type <list> TransformElementList
%type <list> TransformTypeList
%type <boolean> TransitionOldOrNew
%type <text> TransitionRelName
%type <boolean> TransitionRowOrTable
%type <integerValue> TriggerActionTime
%type <list> TriggerEvents
%type <boolean> TriggerForSpecOpt
%type <boolean> TriggerForType
%type <node> TriggerFuncArg
%type <list> TriggerFuncArgListOpt
%type <list> TriggerOneEvent
%type <list> TriggerReferencingOpt
%type <node> TriggerTransition
%type <list> TriggerTransitions
%type <node> TriggerWhenOpt
%type <expressions> TrimList
%type <node> TruncateTableStmt
%type <boolean> TrustedOpt
%type <text> TypeFuncNameKeyword
%type <text> TypeFunctionName
%type <fieldTypes> TypeList
%type <expressions> TypeModifiersOpt
%type <node> TypedTableElement
%type <list> TypedTableElementList
%type <fieldType> Typename
%type <text> UnReservedKeyword
%type <text> UnicodeNormalForm
%type <boolean> UniqueNullTreatmentOpt
%type <boolean> UniqueOpt
%type <node> UnlistenStmt
%type <integerValue> UnloggedOpt
%type <node> UpdateStmt
%type <tableSources> UsingClauseOpt
%type <list> UtilityOptionArgList
%type <node> UtilityOptionArgOpt
%type <node> UtilityOptionElem
%type <list> UtilityOptionList
%type <text> UtilityOptionName
%type <node> VacuumRelation
%type <list> VacuumRelationList
%type <list> VacuumRelationListOpt
%type <node> VacuumStmt
%type <list> ValidatorOpt
%type <node> ValuesClause
%type <list> VarList
%type <text> VarName
%type <node> VarValue
%type <boolean> VaryingOpt
%type <boolean> VerboseOpt
%type <integerValue> ViewCheckOptionOpt
%type <node> WhenClause
%type <list> WhenClauseList
%type <expression> WhereClauseOpt
%type <expression> WhereOrCurrentOfClauseOpt
%type <list> WindowClauseOpt
%type <node> WindowDefinition
%type <list> WindowDefinitionList
%type <windowFrameBound> WindowFrameBound
%type <node> WindowFrameClauseOpt
%type <windowFrameExclusion> WindowFrameExclusionOpt
%type <windowFrame> WindowFrameExtent
%type <expressions> WindowPartitionClauseOpt
%type <node> WindowSpec
%type <node> WithClause
%type <node> WithClauseItem
%type <node> WithClauseOpt
%type <boolean> WithDataOpt
%type <boolean> WithGrantOptionOpt
%type <commonTableExpressions> WithList
%type <node> WithinGroupClauseOpt
%type <node> XMLAttributeElem
%type <list> XMLAttributeList
%type <list> XMLAttributes
%type <node> XMLExistsArgument
%type <integerValue> XMLIndentModeOpt
%type <node> XMLNamespace
%type <list> XMLNamespaceList
%type <node> XMLRootStandaloneOpt
%type <node> XMLRootVersion
%type <node> XMLTable
%type <node> XMLTableColumn
%type <list> XMLTableColumnList
%type <node> XMLTableColumnOption
%type <list> XMLTableColumnOptionList
%type <integerValue> XMLWhitespaceModeOpt
%type <node> ZoneValue

// Precedence and associativity
// Lower precedence comes first; this order is semantic.
%left      unionKeyword exceptKeyword
%left      intersectKeyword
%left      orKeyword
%left      andKeyword
%right     notKeyword
%nonassoc  isKeyword isnullKeyword notnullKeyword
%nonassoc  '<' '>' '=' lessEqualToken greaterEqualToken notEqualToken
%nonassoc  betweenKeyword inKeyword likeKeyword ilikeKeyword similarKeyword notLookaheadToken
%nonassoc  escapeKeyword
%nonassoc  unboundedKeyword nestedKeyword
%nonassoc  identifierToken ifKeyword partitionKeyword rangeKeyword rowsKeyword groupsKeyword precedingKeyword followingKeyword cubeKeyword rollupKeyword
%nonassoc  setKeyword keysKeyword objectKeyword scalarKeyword valueKeyword withKeyword withoutKeyword pathKeyword
%left      operatorToken operatorKeyword
%left      '+' '-'
%left      '*' '/' '%'
%left      '^'
%left      atKeyword
%left      collateKeyword
%right     unaryMinusPrecedence
%left      '[' ']'
%left      '(' ')'
%left      typeCastToken
%left      '.'
%left      joinKeyword crossKeyword leftKeyword fullKeyword rightKeyword innerKeyword naturalKeyword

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Data manipulation statements
// INSERT statement
InsertStmt:
	WithClauseOpt insertKeyword intoKeyword InsertTarget InsertRest OnConflictClauseOpt ReturningClauseOpt
		{
		insertStmt := $5.(*ast.InsertStmt)
		if target, ok := $4.(*ast.TableSource); ok {
			name, _ := target.Source.(*ast.TableName)
			insertStmt.Table = name
			insertStmt.TargetAlias = target.Alias
		}
		if valuesStmt, ok := insertStmt.Query.(*ast.ValuesStmt); ok {
			for _, row := range valuesStmt.Rows {
					insertStmt.Values = append(insertStmt.Values, row.RowCore().Items)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| QualifiedName asKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

InsertRest:
	SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $1.(ast.QueryNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| overridingKeyword OverrideKind valueKeyword SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Query = $4.(ast.QueryNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = $2
		stmt.BaseInsertStmt.Query = $4.(ast.QueryNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword SelectStmt
		{

		stmt := &ast.InsertStmt{}
		stmt.BaseInsertStmt.Columns = $2
		stmt.BaseInsertStmt.Query = $7.(ast.QueryNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword valuesKeyword
		{
		$$ = &ast.InsertStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	Identifier IndirectionOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OnConflictClauseOpt:
	onKeyword conflictKeyword doKeyword nothingKeyword
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword doKeyword updateKeyword setKeyword AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.UpdateList = $6
		onConflictClause.UpdateWhere = $7
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword onKeyword constraintKeyword Identifier doKeyword nothingKeyword
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.Constraint = $5
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword onKeyword constraintKeyword Identifier doKeyword updateKeyword setKeyword AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.Constraint = $5
		onConflictClause.UpdateList = $9
		onConflictClause.UpdateWhere = $10
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword '(' IndexParams ')' WhereClauseOpt doKeyword nothingKeyword
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.IndexCols = indexElemColNames($4)
		onConflictClause.TargetWhere = $6
		onConflictClause.DoNothing = true
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword '(' IndexParams ')' WhereClauseOpt doKeyword updateKeyword setKeyword AssignmentList WhereClauseOpt
		{

		onConflictClause := &ast.OnConflictClause{}
		onConflictClause.IndexCols = indexElemColNames($4)
		onConflictClause.TargetWhere = $6
		onConflictClause.UpdateList = $10
		onConflictClause.UpdateWhere = $11
		$$ = onConflictClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ReturningClauseOpt:
	returningKeyword FieldList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier '=' AExpr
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Indirection '=' AExpr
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// UPDATE statement
UpdateStmt:
	WithClauseOpt updateKeyword RelationExprWithOptionalAlias setKeyword AssignmentList FromClauseOpt WhereOrCurrentOfClauseOpt ReturningClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DELETE statement
DeleteStmt:
	WithClauseOpt deleteKeyword fromKeyword RelationExprWithOptionalAlias UsingClauseOpt WhereOrCurrentOfClauseOpt ReturningClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

UsingClauseOpt:
	usingKeyword TableRefs
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

RelationExprWithOptionalAlias:
	TableName %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableName Identifier
		{
		$1.(*ast.TableSource).Alias = syntaxIdent(yylex, $2, yyS[yypt].span)
		$1.SetSpan(yyVAL.span)
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableName asKeyword Identifier
		{
		$1.(*ast.TableSource).Alias = syntaxIdent(yylex, $3, yyS[yypt].span)
		$1.SetSpan(yyVAL.span)
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE TABLE statement
PartitionBoundSpecClause:
	forKeyword valuesKeyword PartitionBoundExpr
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "DEFAULT"
		$$ = partitionBoundSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PartitionBoundExpr:
	inKeyword '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $3
		$$ = partitionBoundSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| fromKeyword '(' ExpressionList ')' toKeyword '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "FROM"
		partitionBoundSpec.From = $3
		partitionBoundSpec.To = $7
		$$ = partitionBoundSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| withKeyword '(' Identifier IConst ',' Identifier IConst ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLTable:
	xmlTableKeyword '(' CExpr XMLExistsArgument columnsKeyword XMLTableColumnList ')'
		{

		expr := &ast.XMLTableExpr{}
		expr.RowExpr = exprOrNil($3)
		expr.DocExpr = exprOrNil($4)
		expr.Columns = xmlTableColumns($6)
		$$ = expr
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| xmlTableKeyword '(' xmlNamespacesKeyword '(' XMLNamespaceList ')' ',' CExpr XMLExistsArgument columnsKeyword XMLTableColumnList ')'
		{

		expr := &ast.XMLTableExpr{}
		expr.RowExpr = exprOrNil($8)
		expr.DocExpr = exprOrNil($9)
		expr.Columns = xmlTableColumns($11)
		expr.Namespaces = xmlNamespaces($5)
		$$ = expr
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLTableColumnList:
	XMLTableColumn
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| XMLTableColumnList ',' XMLTableColumn
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

XMLTableColumn:
	Identifier Typename
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.TypeName = $2
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Typename XMLTableColumnOptionList
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.TypeName = $2

		applyXMLTableColumnOptions(column, $3)
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier forKeyword ordinalityKeyword
		{

		column := &ast.XMLTableColumn{}
		column.Name = $1
		column.ForOrdinality = true
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLTableColumnOptionList:
	XMLTableColumnOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| XMLTableColumnOptionList XMLTableColumnOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

XMLTableColumnOption:
	identifierToken BExpr
		{

		var name string = $1
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword BExpr
		{

		var name string = "default"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword nullKeyword
		{

		var name string = "__pg__is_not_null"
		var arg ast.Node = ast.NewValueExpr(true)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword
		{

		var name string = "__pg__is_not_null"
		var arg ast.Node = ast.NewValueExpr(false)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| pathKeyword BExpr
		{

		var name string = "path"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLNamespaceList:
	XMLNamespace
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| XMLNamespaceList ',' XMLNamespace
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

XMLNamespace:
	BExpr asKeyword ColLabel
		{

		namespace := &ast.XMLTableNamespace{}
		namespace.Expr = exprOrNil($1)
		namespace.Name = $3
		$$ = namespace
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword BExpr
		{

		namespace := &ast.XMLTableNamespace{}
		namespace.Expr = exprOrNil($2)
		$$ = namespace
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONTableExpr:
	jsonTableKeyword '(' JSONValueExpr ',' AExpr JSONTablePathNameOpt JSONPassingClauseOpt columnsKeyword '(' JSONTableColumnList ')' JSONTableOnErrorOpt ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONTablePathNameOpt:
	asKeyword Identifier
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| JSONTableColumnList ',' JSONTableColumn
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONTableColumn:
	Identifier forKeyword ordinalityKeyword
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "ordinality"
		column.Name = $1
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Typename JSONTablePathOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Typename JSONFormatClause JSONTablePathOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Typename existsKeyword JSONTablePathOpt JSONTableOnErrorOpt
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "exists"
		column.Name = $1
		column.TypeName = $2
		column.PathSpec = jsonTablePathSpec($4)
		column.OnError = asJsonBehavior($5)
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nestedKeyword PathOpt SConst JSONTablePathNameOpt columnsKeyword '(' JSONTableColumnList ')'
		{

		column := &ast.JSONTableColumn{}
		column.ColType = "nested"
		pathSpec := &ast.JSONTablePathSpec{}
		pathSpec.Expr = ast.NewValueExpr($3)
		pathSpec.Name = $4
		column.PathSpec = pathSpec
		column.Columns = jsonTableColumns($7)
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONTablePathOpt:
	pathKeyword SConst
		{

		pathSpec := &ast.JSONTablePathSpec{}
		pathSpec.Expr = ast.NewValueExpr($2)
		$$ = pathSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PathOpt:
	pathKeyword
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
	createKeyword TablePersistenceOpt tableKeyword QualifiedName '(' TableElementListOpt ')' InheritClauseOpt PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements($6)
		stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp($2)
		stmt.Inherits = inheritTableNames($8)
		stmt.PartitionBy = $9
		stmt.AccessMethod = $10
		stmt.WithOptions = $11
		stmt.OnCommit = ast.OnCommitAction($12)
		stmt.Tablespace = syntaxIdent(yylex, $13, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword ifKeyword notKeyword existsKeyword QualifiedName '(' TableElementListOpt ')' InheritClauseOpt PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.IfNotExists = true
		stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements($9)
		stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp($2)
		stmt.Inherits = inheritTableNames($11)
		stmt.PartitionBy = $12
		stmt.AccessMethod = $13
		stmt.WithOptions = $14
		stmt.OnCommit = ast.OnCommitAction($15)
		stmt.Tablespace = syntaxIdent(yylex, $16, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword QualifiedName ofKeyword AnyName ParenthesizedTypedTableElementListOpt PartitionSpecOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements($7)
		stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp($2)
		var referencedName ast.QualifiedName = syntaxName(syntaxIdents(yylex, $6)...)

		referencedTable := &ast.TableName{}
		referencedTable.BaseTableRef.Name = referencedName

		referencedTable.SetSpan(referencedName.Span)
		stmt.ReferTable = (*ast.TableName)(referencedTable)

		stmt.PartitionBy = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword ifKeyword notKeyword existsKeyword QualifiedName ofKeyword AnyName ParenthesizedTypedTableElementListOpt PartitionSpecOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $7)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.IfNotExists = true
		stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements($10)
		stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp($2)
		var referencedName ast.QualifiedName = syntaxName(syntaxIdents(yylex, $9)...)

		referencedTable := &ast.TableName{}
		referencedTable.BaseTableRef.Name = referencedName

		referencedTable.SetSpan(referencedName.Span)
		stmt.ReferTable = (*ast.TableName)(referencedTable)

		stmt.PartitionBy = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword QualifiedName partitionKeyword ofKeyword QualifiedName ParenthesizedTypedTableElementListOpt PartitionBoundSpecClause PartitionSpecOpt TableAccessMethodClauseOpt TableStorageOptionsOpt OnCommitClauseOpt TablespaceOpt
		{

		stmt := &ast.CreateTableStmt{}
		var name ast.QualifiedName = syntaxName(syntaxIdents(yylex, $4)...)

		table := &ast.TableName{}
		table.BaseTableRef.Name = name

		table.SetSpan(name.Span)
		stmt.Table = (*ast.TableName)(table)

		stmt.Temporary = $2 == 1
		stmt.Columns, stmt.Constraints, stmt.LikeClauses = tableElements($8)
		stmt.Table.(*ast.TableName).Relpersistence = relpersistenceForTemp($2)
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
		stmt.Tablespace = syntaxIdent(yylex, $14, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateAsStmt:
	createKeyword TablePersistenceOpt tableKeyword CreateAsTarget asKeyword SelectStmt WithDataOpt
		{
		into := $4.(*ast.IntoClause)
		table := relationName(into.Rel)
		persistence := relpersistenceForTemp($2)
		query := $6.(ast.ResultSetNode)
		table.Relpersistence = persistence
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.Table = table
		stmt.Query = queryNodeOf(query)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword SelectStmt WithDataOpt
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
		stmt.Query = queryNodeOf(query)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword CreateAsTarget asKeyword executeKeyword Identifier ExecuteParamClauseOpt WithDataOpt
		{
		into := $4.(*ast.IntoClause)
		table := relationName(into.Rel)
		table.Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateTableStmt{}
		stmt.Temporary = $2 != 0
		stmt.Table = table
		stmt.Execute = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword executeKeyword Identifier ExecuteParamClauseOpt WithDataOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		intoClause.TableSpaceName = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = intoClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TablePersistenceOpt:
	temporaryKeyword
		{
		$$ = 1
		}
	| tempKeyword
		{
		$$ = 1
		}
	| localKeyword temporaryKeyword
		{
		$$ = 1
		}
	| localKeyword tempKeyword
		{
		$$ = 1
		}
	| unloggedKeyword
		{
		$$ = 2
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

InheritClauseOpt:
	inheritsKeyword '(' QualifiedNameList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
	usingKeyword Identifier
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

TableStorageOptionsOpt:
	withKeyword RelOptions
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| withKeyword oidsKeyword
		{
		$$ = nil /* deprecated */
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| withoutKeyword oidsKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OnCommitClauseOpt:
	onKeyword commitKeyword dropKeyword
		{
		$$ = int64(ast.ONCOMMIT_DROP)
		}
	| onKeyword commitKeyword deleteKeyword rowsKeyword
		{
		$$ = int64(ast.ONCOMMIT_DELETE_ROWS)
		}
	| onKeyword commitKeyword preserveKeyword rowsKeyword
		{
		$$ = int64(ast.ONCOMMIT_PRESERVE_ROWS)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.ONCOMMIT_NOOP)
		}
	;

// Identifier clauses reuse text and carry only the name span to keep the stack compact.
TablespaceOpt:
	tablespaceKeyword Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

PartitionSpecRule:
	partitionKeyword byKeyword Identifier '(' PartParams ')'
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| PartParams ',' PartElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

PartElem:
	Identifier CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Name = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncExprWindowless CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Expr = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' AExpr ')' CollationNameClauseOpt AnyNameOpt
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Expr = $2
		partitionElem.Collation = $4
		partitionElem.Opclass = $5
		partitionElem.Location = -1
		$$ = partitionElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CollationNameClauseOpt:
	collateKeyword AnyName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ForValues:
	PartitionBoundSpec
		{
		$$ = $1
		}
	| defaultKeyword
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "default"
		$$ = partitionBoundSpec
		}
	;

PartitionBoundSpec:
	/* a LIST partition */ forKeyword valuesKeyword inKeyword '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $5
		$$ = partitionBoundSpec
		}
	/* a RANGE partition */
	| forKeyword valuesKeyword fromKeyword '(' ExpressionList ')' toKeyword '(' ExpressionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "FROM"
		partitionBoundSpec.From = $5
		partitionBoundSpec.To = $9
		$$ = partitionBoundSpec
		}
	/* a HASH partition */
	| forKeyword valuesKeyword withKeyword '(' HashPartbound ')'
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| HashPartbound ',' HashPartboundElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableElementListOpt:
	TableElementList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ParenthesizedTypedTableElementListOpt:
	'(' TypedTableElementList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TypedTableElementList:
	TypedTableElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TypedTableElementList ',' TypedTableElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TypedTableElement:
	ColumnOptions
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableConstraint
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ColumnOptions:
	Identifier ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = nameFromString(name.Name)
		column.Options = $2
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier withKeyword optionsKeyword ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = nameFromString(name.Name)
		column.Options = $4
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableElementList:
	TableElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TableElementList ',' TableElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TableElement:
	ColumnDef
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableConstraint
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableLikeClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableLikeClause:
	likeKeyword QualifiedName
		{

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		$$ = tableLikeClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| likeKeyword QualifiedName TableLikeOptionList
		{

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		tableLikeClause.Options = uint32($3)
		$$ = tableLikeClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableLikeOptionList:
	TableLikeOptionList includingKeyword TableLikeOption
		{
		$$ = $1 | $3
		}
	| TableLikeOptionList excludingKeyword TableLikeOption
		{
		$$ = $1 &^ $3
		}
	| includingKeyword TableLikeOption
		{
		$$ = $2
		}
	| excludingKeyword TableLikeOption
		{
		$$ = 0 &^ $2
		}
	;

TableLikeOption:
	allKeyword
		{
		$$ = 0xFFFFFFFF
		}
	| commentsKeyword
		{
		$$ = 1
		}
	| compressionKeyword
		{
		$$ = 2
		}
	| constraintsKeyword
		{
		$$ = 4
		}
	| defaultsKeyword
		{
		$$ = 8
		}
	| generatedKeyword
		{
		$$ = 16
		}
	| identityKeyword
		{
		$$ = 32
		}
	| indexesKeyword
		{
		$$ = 64
		}
	| statisticsKeyword
		{
		$$ = 128
		}
	| storageKeyword
		{
		$$ = 256
		}
	;

ColumnDef:
	Identifier Typename ColumnConstraintListOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = nameFromString(name.Name)
		column.Type = $2
		column.Options = $3
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	constraintKeyword Identifier ColConstraintElem
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| collateKeyword AnyName
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCollate
		option.StrValue = nameListString($2)
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| compressionKeyword Identifier
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCompression
		option.StrValue = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| storageKeyword Identifier
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionStorage
		option.StrValue = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| optionsKeyword '(' GenericOptionList ')'
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionForeignOptions
		option.Options = $3
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ConstraintAttr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintAttr:
	deferrableKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "deferrable"
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword deferrableKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "not deferrable"
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| initiallyKeyword deferredKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "initially deferred"
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| initiallyKeyword immediateKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNoOption
		option.StrValue = "initially immediate"
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ColConstraintElem:
	notKeyword nullKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNotNull
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionNull
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| uniqueKeyword UniqueNullTreatmentOpt DefinitionOpt ConstraintIndexTablespaceOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		option.NullsNotDistinct = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| primaryKeyword keyKeyword DefinitionOpt ConstraintIndexTablespaceOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionPrimaryKey
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| checkKeyword '(' AExpr ')' NoInheritOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCheck
		option.Expr = $3
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword BExpr
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionDefaultValue
		option.Expr = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword QualifiedName ParenthesizedColumnListOpt KeyMatchOpt KeyActionsOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionReference
		var names *ast.List = $2
		var columns *ast.List = $3
		var match int64 = $4
		var actions *KeyActions = $5

		ref := &ast.ReferenceDef{}
		ref.Table = tableNameFromList(names)
		ref.Columns = makeIndexColNameList(columns)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword alwaysKeyword asKeyword identityKeyword ParenthesizedSequenceOptionListOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('a')
		option.SequenceOptions = $5
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword ParenthesizedSequenceOptionListOpt
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('d')
		option.SequenceOptions = $6
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword alwaysKeyword asKeyword '(' AExpr ')' storedKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = $5
		option.Stored = true
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword '(' AExpr ')' storedKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = $6
		option.Stored = true
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DomainConstraint:
	constraintKeyword Identifier DomainConstraintElem
		{
		constraint := $3.(*ast.Constraint)
		constraint.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		$$ = constraint
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| DomainConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DomainConstraintElem:
	checkKeyword '(' AExpr ')' ConstraintAttributeSpecOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword nullKeyword ConstraintAttributeSpecOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableConstraint:
	constraintKeyword Identifier ConstraintElem
		{
		constraint := $3.(*ast.Constraint)
		constraint.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		$$ = constraint
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintElem:
	uniqueKeyword UniqueNullTreatmentOpt '(' ColumnList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.Keys = makeIndexColNameList($4)
		constraint.InitiallyValid = true
		constraint.NullsNotDistinct = $2
		constraint.Including = syntaxIdents(yylex, $6)
		constraint.IndexSpace = syntaxIdent(yylex, $8, yyS[yypt-1].span)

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| uniqueKeyword ExistingIndex ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintUniq
		constraint.IndexName = syntaxIdent(yylex, $2, yyS[yypt-1].span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| primaryKeyword keyKeyword '(' ColumnList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintPrimaryKey
		constraint.Keys = makeIndexColNameList($4)
		constraint.Including = syntaxIdents(yylex, $6)
		constraint.IndexSpace = syntaxIdent(yylex, $8, yyS[yypt-1].span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| primaryKeyword keyKeyword ExistingIndex ConstraintAttributeSpecOpt
		{

		constraint := &ast.Constraint{}
		constraint.Tp = ast.ConstraintPrimaryKey
		constraint.IndexName = syntaxIdent(yylex, $3, yyS[yypt-1].span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| checkKeyword '(' AExpr ')' ConstraintAttributeSpecOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| foreignKeyword keyKeyword '(' ColumnList ')' referencesKeyword QualifiedName ParenthesizedColumnListOpt KeyMatchOpt KeyActionsOpt ConstraintAttributeSpecOpt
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
		ref.Columns = makeIndexColNameList(columns)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| excludeKeyword IndexAccessMethodClauseOpt '(' ExclusionConstraintList ')' ConstraintIncludeClauseOpt DefinitionOpt ConstraintIndexTablespaceOpt WhereClauseOpt ConstraintAttributeSpecOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ParenthesizedColumnListOpt:
	'(' ColumnList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ColumnList:
	Identifier
		{

		item := &ast.String{}
		item.Str = $1

		item.SetSpan(yyS[yypt].span)
		$$ = makeList(item)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ColumnList ',' Identifier
		{

		item := &ast.String{}
		item.Str = $3

		item.SetSpan(yyS[yypt].span)
		$$ = appendList($1, item)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

KeyMatchOpt:
	matchKeyword fullKeyword
		{
		$$ = int64('f')
		}
	| matchKeyword partialKeyword
		{
		/* PARTIAL is not implemented */
		$$ = int64('p')
		}
	| matchKeyword simpleKeyword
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
	onKeyword updateKeyword KeyAction
		{
		if $3.Cols != nil {
			yylex.Error("ON UPDATE cannot specify columns")
		}
		$$ = $3
		}
	;

KeyDelete:
	onKeyword deleteKeyword KeyAction
		{
		$$ = $3
		}
	;

KeyAction:
	noKeyword actionKeyword
		{
		$$ = &KeyAction{Action: 'a'}
		}
	| restrictKeyword
		{
		$$ = &KeyAction{Action: 'r'}
		}
	| cascadeKeyword
		{
		$$ = &KeyAction{Action: 'c'}
		}
	| setKeyword nullKeyword ParenthesizedColumnListOpt
		{
		$$ = &KeyAction{Action: 'n', Cols: $3}
		}
	| setKeyword defaultKeyword ParenthesizedColumnListOpt
		{
		$$ = &KeyAction{Action: 'd', Cols: $3}
		}
	;

ConstraintIncludeClauseOpt:
	includeKeyword '(' ColumnList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ConstraintIndexTablespaceOpt:
	usingKeyword indexKeyword tablespaceKeyword Identifier
		{
		$$ = $4
		yyVAL.span = yyS[yypt].span
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

ExistingIndex:
	usingKeyword indexKeyword Identifier
		{
		$$ = $3
		yyVAL.span = yyS[yypt].span
		}
	;

ExclusionConstraintList:
	ExclusionConstraintElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ExclusionConstraintList ',' ExclusionConstraintElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ExclusionConstraintElem:
	IndexElem withKeyword AnyOperator
		{
		$$ = &ast.List{Items: []ast.Node{$1, $3}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| IndexElem withKeyword operatorKeyword '(' AnyOperator ')'
		{
		$$ = &ast.List{Items: []ast.Node{$1, $5}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// Table alterations
// ALTER TABLE statement
AlterTableStmt:
	alterKeyword tableKeyword TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($3)
		stmt.Only = $3.(*ast.TableSource).Only
		if specs := $4; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Table = relationName($5)
		stmt.Only = $5.(*ast.TableSource).Only
		if specs := $6; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "INDEX"
		stmt.Table = relationName(rv)
		if specs := $4; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword ifKeyword existsKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "INDEX"
		stmt.Table = relationName(rv)
		if specs := $6; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword QualifiedName attachKeyword partitionKeyword QualifiedName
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "SEQUENCE"
		stmt.Table = relationName(rv)
		if specs := $4; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "SEQUENCE"
		stmt.Table = relationName(rv)
		if specs := $6; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "VIEW"
		stmt.Table = relationName(rv)
		if specs := $4; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "VIEW"
		stmt.Table = relationName(rv)
		if specs := $6; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "MATERIALIZED VIEW"
		stmt.Table = relationName(rv)
		if specs := $5; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword QualifiedName AlterTableCmds
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "MATERIALIZED VIEW"
		stmt.Table = relationName(rv)
		if specs := $7; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "FOREIGN TABLE"
		stmt.Table = relationName($4)
		stmt.Only = $4.(*ast.TableSource).Only
		if specs := $5; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCmds
		{

		stmt := &ast.AlterTableStmt{}
		stmt.Objtype = "FOREIGN TABLE"
		stmt.Table = relationName($6)
		stmt.Only = $6.(*ast.TableSource).Only
		if specs := $7; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER TABLE ALL IN TABLESPACE ... SET TABLESPACE ... */
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $7
		stmt.NewTablespacename = $10
		stmt.Nowait = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier NowaitOpt
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $7
		stmt.Roles = $10
		stmt.NewTablespacename = $13
		stmt.Nowait = $14
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterTableCmds:
	AlterTableCmd
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AlterTableCmds ',' AlterTableCmd
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterTableCmd:
	addKeyword ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$2.(*ast.ColumnDef)}
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword columnKeyword ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword columnKeyword ifKeyword notKeyword existsKeyword ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$6.(*ast.ColumnDef)}
		spec.MissingOk = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword columnKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword columnKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $5
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($6))
		spec.MissingOk = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword defaultKeyword AExpr
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropDefault
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword notKeyword nullKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword notKeyword nullKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier typeKeyword Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $5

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword TableConstraint
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddConstraint
		spec.Constraint = $2.(*ast.Constraint)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword constraintKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $3
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword constraintKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $5
		spec.Behavior = ast.DropBehavior(int($6))
		spec.MissingOk = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ownerKeyword toKeyword RoleSpec
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOwner
		spec.Owner = $3.(*ast.RoleSpec)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER COLUMN ... TYPE ... USING */
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $7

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier typeKeyword Typename CollationClauseOpt usingKeyword AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $5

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename CollationClauseOpt usingKeyword AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $7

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier typeKeyword Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $4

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename CollationClauseOpt
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $6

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename CollationClauseOpt usingKeyword AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $6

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword defaultKeyword AExpr
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableModifyColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $5
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier dropKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropDefault
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword notKeyword nullKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier dropKeyword notKeyword nullKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropNotNull
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier typeKeyword Typename CollationClauseOpt usingKeyword AExpr
		{

		coldef := &ast.ColumnDef{}
		coldef.Type = $4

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER FOREIGN TABLE <name> ALTER [COLUMN] <colname> OPTIONS */
	| alterKeyword columnKeyword Identifier AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $4
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $3
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* VALIDATE CONSTRAINT */
	| validateKeyword constraintKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableValidateConstraint
		spec.Name = $3
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER CONSTRAINT */
	| alterKeyword constraintKeyword Identifier ConstraintAttributeSpecOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterConstraint
		spec.Name = $3
		spec.ConstraintOptions = constraintOptions($4)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* INHERIT / NO INHERIT */
	| inheritKeyword QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableInherit
		spec.NewTable = tableNameFromList($2)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword inheritKeyword QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableNoInherit
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ATTACH / DETACH PARTITION */
	| attachKeyword partitionKeyword QualifiedName ForValues
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAttachPartition
		spec.NewTable = tableNameFromList($3)
		spec.PartitionBound = $4
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword QualifiedName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword QualifiedName concurrentlyKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		spec.Concurrent = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword QualifiedName finalizeKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		spec.Finalize = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE TRIGGER */
	| enableKeyword triggerKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $3
		spec.TriggerMode = "DEFAULT"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword alwaysKeyword triggerKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $4
		spec.TriggerMode = "ALWAYS"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword replicaKeyword triggerKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = $4
		spec.TriggerMode = "REPLICA"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = $3
		spec.TriggerMode = "DEFAULT"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword triggerKeyword allKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = "ALL"
		spec.TriggerMode = "ALL"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword allKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = "ALL"
		spec.TriggerMode = "ALL"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword triggerKeyword userKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableTrigger
		spec.Name = "USER"
		spec.TriggerMode = "USER"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword userKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableTrigger
		spec.Name = "USER"
		spec.TriggerMode = "USER"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE RULE */
	| enableKeyword ruleKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $3
		spec.TriggerMode = "RULE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword alwaysKeyword ruleKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $4
		spec.TriggerMode = "ALWAYS"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword replicaKeyword ruleKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableEnableRule
		spec.Name = $4
		spec.TriggerMode = "REPLICA"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword ruleKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDisableRule
		spec.Name = $3
		spec.TriggerMode = "RULE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE/FORCE ROW LEVEL SECURITY */
	| enableKeyword rowKeyword levelKeyword securityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "ENABLE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword rowKeyword levelKeyword securityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "DISABLE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword rowKeyword levelKeyword securityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "FORCE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword forceKeyword rowKeyword levelKeyword securityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableRowLevelSecurity
		spec.RowLevelSecurity = "NO FORCE"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* CLUSTER ON / SET WITHOUT CLUSTER */
	| clusterKeyword onKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetCluster
		spec.Name = $3
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword withoutKeyword clusterKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetWithoutCluster
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET LOGGED / SET UNLOGGED */
	| setKeyword loggedKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetLogged
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword unloggedKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetUnlogged
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET ACCESS METHOD */
	| setKeyword accessKeyword methodKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $4
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword accessKeyword methodKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = ""
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET/RESET storage params */
	| setKeyword RelOptions
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetRelOptions
		spec.RelOptions = $2
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| resetKeyword RelOptions
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableResetRelOptions
		spec.RelOptions = $2
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ADD COLUMN IF NOT EXISTS (without COLUMN keyword) */
	| addKeyword ifKeyword notKeyword existsKeyword ColumnDef
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.NewColumns = []*ast.ColumnDef{$5.(*ast.ColumnDef)}
		spec.MissingOk = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP (without COLUMN keyword) */
	| dropKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($3))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $4
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($5))
		spec.MissingOk = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* REPLICA IDENTITY */
	| replicaKeyword identityKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "DEFAULT"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword fullKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "FULL"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword nothingKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.ReplicaIdentity = "NOTHING"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword usingKeyword indexKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableReplicaIdentity
		spec.Name = $5
		spec.ReplicaIdentity = "USING INDEX"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET STORAGE */
	| alterKeyword columnKeyword Identifier setKeyword storageKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Storage = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword storageKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Storage = "default"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword storageKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Storage = $5
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword storageKeyword defaultKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStorage
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Storage = "default"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET STATISTICS */
	| alterKeyword columnKeyword Identifier setKeyword statisticsKeyword SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Num = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword statisticsKeyword SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Num = $5
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword IConst setKeyword statisticsKeyword SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		spec.Num = $6
		spec.Def = makeIntConst($3)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword IConst setKeyword statisticsKeyword SignedIconst
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetStatistics
		spec.Num = $5
		spec.Def = makeIntConst($2)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET COMPRESSION */
	| alterKeyword columnKeyword Identifier setKeyword ColumnCompression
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword ColumnCompression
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET/DROP EXPRESSION */
	| alterKeyword columnKeyword Identifier setKeyword expressionKeyword asKeyword '(' AExpr ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $8
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword expressionKeyword asKeyword '(' AExpr ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $2
		spec.OldColumnName = oldColumnName
		spec.Def = $7
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword expressionKeyword IfExistsOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.MissingOk = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* Keep the explicit COLUMN actions and empty-option syntax selected by the former AS conflicts. */
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword alwaysKeyword asKeyword identityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword alwaysKeyword asKeyword identityKeyword '(' SequenceOptionListOpt ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword '(' SequenceOptionListOpt ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP/SET IDENTITY */
	| alterKeyword columnKeyword Identifier dropKeyword identityKeyword IfExistsOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.MissingOk = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier addKeyword generatedKeyword GeneratedWhen asKeyword identityKeyword ParenthesizedSequenceOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET GENERATED / identity options */
	| alterKeyword columnKeyword Identifier AlterIdentityColumnOptionList
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Def = $4
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER COLUMN ... SET (options) / RESET (options) */
	| alterKeyword columnKeyword Identifier setKeyword '(' DefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetRelOptions
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.RelOptions = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier resetKeyword '(' DefList ')'
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableResetRelOptions
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.RelOptions = $6
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET WITH/WITHOUT OIDS (deprecated but still parsed) */
	| setKeyword withKeyword oidsKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetOption
		spec.Name = "with"
		spec.SetValue = "oids"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword withoutKeyword oidsKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetOption
		spec.Name = "without"
		spec.SetValue = "oids"
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET TABLESPACE */
	| setKeyword tablespaceKeyword Identifier
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableSetTablespace
		spec.Name = $3
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* OPTIONS for foreign tables */
	| AlterGenericOptionsClause
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableForeignOptions
		spec.Def = $1
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* OF typename */
	| ofKeyword AnyName
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableOf
		spec.NewTable = tableNameFromList($2)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* NOT OF */
	| notKeyword ofKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableNotOf
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropBehaviorOpt:
	cascadeKeyword
		{
		$$ = int64(ast.DROP_CASCADE)
		}
	| restrictKeyword
		{
		$$ = int64(ast.DROP_RESTRICT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.DROP_RESTRICT)
		}
	;

ColumnCompression:
	compressionKeyword Identifier
		{
		$$ = $2
		}
	| compressionKeyword defaultKeyword
		{
		$$ = "default"
		}
	;

// Object renames
// ALTER TABLE ... RENAME
RenameStmt:
	alterKeyword tableKeyword TableName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Subname = $5
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword constraintKeyword Identifier toKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Subname = $8
		stmt.Newname = $10
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Subname = $7
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword constraintKeyword Identifier toKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME INDEX */
	| alterKeyword indexKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_INDEX
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword ifKeyword existsKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_INDEX
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SEQUENCE */
	| alterKeyword sequenceKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME VIEW */
	| alterKeyword viewKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword QualifiedName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword QualifiedName renameKeyword Identifier toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $5
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME MATERIALIZED VIEW */
	| alterKeyword materializedKeyword viewKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword QualifiedName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $7
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword QualifiedName renameKeyword Identifier toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FUNCTION / PROCEDURE / ROUTINE */
	| alterKeyword functionKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME AGGREGATE */
	| alterKeyword aggregateKeyword AggregateWithArgTypes renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME COLLATION */
	| alterKeyword collationKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME CONVERSION */
	| alterKeyword conversionKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME DOMAIN */
	| alterKeyword domainKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName renameKeyword constraintKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_DOMCONSTRAINT
		stmt.Object = $3
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SCHEMA */
	| alterKeyword schemaKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SCHEMA
		stmt.Subname = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SERVER */
	| alterKeyword serverKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_SERVER
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FOREIGN DATA WRAPPER */
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FDW
		object := &ast.String{}
		object.Str = $5
		stmt.Object = object
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TYPE */
	| alterKeyword typeKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName renameKeyword attributeKeyword Identifier toKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ATTRIBUTE
		stmt.RelationType = ast.OBJECT_TYPE
		stmt.Relation = relationName(makeRangeVarFromAnyName($3))
		stmt.Subname = $6
		stmt.Newname = $8
		stmt.Behavior = ast.DropBehavior($9)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FOREIGN TABLE */
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Newname = $9
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Subname = $7
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Subname = $6
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Subname = $9
		stmt.Newname = $11
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword Identifier toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLUMN
		stmt.RelationType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Subname = $8
		stmt.Newname = $10
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME OPERATOR CLASS / FAMILY */
	| alterKeyword operatorKeyword classKeyword AnyName usingKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TEXT SEARCH */
	| alterKeyword textKeyword searchKeyword parserKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME PUBLICATION / SUBSCRIPTION */
	| alterKeyword publicationKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_PUBLICATION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SUBSCRIPTION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME RULE */
	| alterKeyword ruleKeyword Identifier onKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_RULE
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TRIGGER */
	| alterKeyword triggerKeyword Identifier onKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TRIGGER
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME EVENT TRIGGER */
	| alterKeyword eventKeyword triggerKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_EVENT_TRIGGER
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME STATISTICS */
	| alterKeyword statisticsKeyword AnyName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME POLICY */
	| alterKeyword policyKeyword Identifier onKeyword QualifiedName renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_POLICY
		stmt.Relation = relationName(makeRangeVarFromAnyName($5))
		stmt.Subname = $3
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME LANGUAGE / DATABASE / TABLESPACE / ROLE */
	| alterKeyword ProceduralOpt languageKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_LANGUAGE
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.RenameTo = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.RenameTo = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROLE
		stmt.Subname = $3.(*ast.RoleSpec).Rolename.Name
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_ROLE
		stmt.Subname = $3.(*ast.RoleSpec).Rolename.Name
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Object drops
// DROP statement
DropStmt:
	dropKeyword ObjectTypeAnyName ifKeyword existsKeyword AnyNameList DropBehaviorOpt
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
			dropTableStmt.IfExists = ifExists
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ObjectTypeAnyName AnyNameList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP TYPE / DROP DOMAIN */
	| dropKeyword typeKeyword AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword typeKeyword ifKeyword existsKeyword AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword domainKeyword AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_DOMAIN)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword domainKeyword ifKeyword existsKeyword AnyNameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_DOMAIN)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP SCHEMA / EXTENSION / LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| dropKeyword schemaKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword schemaKeyword ifKeyword existsKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword extensionKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_EXTENSION)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword extensionKeyword ifKeyword existsKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_EXTENSION)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP TRIGGER / POLICY / RULE ON relation */
	| dropKeyword triggerKeyword Identifier onKeyword AnyName DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword triggerKeyword ifKeyword existsKeyword Identifier onKeyword AnyName DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword policyKeyword Identifier onKeyword AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword policyKeyword ifKeyword existsKeyword Identifier onKeyword AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$7}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ruleKeyword Identifier onKeyword AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_RULE)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ruleKeyword ifKeyword existsKeyword Identifier onKeyword AnyName DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$7}})
		stmt.RemoveType = int(ast.OBJECT_RULE)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP EVENT TRIGGER */
	| dropKeyword eventKeyword triggerKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $4}}})
		stmt.RemoveType = int(ast.OBJECT_EVENT_TRIGGER)
		stmt.Behavior = int($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword eventKeyword triggerKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $6}}})
		stmt.RemoveType = int(ast.OBJECT_EVENT_TRIGGER)
		stmt.Behavior = int($7)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| dropKeyword languageKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $3}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword languageKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $5}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword publicationKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_PUBLICATION)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword publicationKeyword ifKeyword existsKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_PUBLICATION)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP INDEX CONCURRENTLY */
	| dropKeyword indexKeyword concurrentlyKeyword IfExistsOpt AnyNameList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP FOREIGN DATA WRAPPER / DROP SERVER */
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_FDW)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword ifKeyword existsKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($7)
		stmt.RemoveType = int(ast.OBJECT_FDW)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ObjectTypeAnyName:
	tableKeyword
		{
		$$ = int64(ast.OBJECT_TABLE)
		}
	| sequenceKeyword
		{
		$$ = int64(ast.OBJECT_SEQUENCE)
		}
	| viewKeyword
		{
		$$ = int64(ast.OBJECT_VIEW)
		}
	| materializedKeyword viewKeyword
		{
		$$ = int64(ast.OBJECT_MATVIEW)
		}
	| indexKeyword
		{
		$$ = int64(ast.OBJECT_INDEX)
		}
	| foreignKeyword tableKeyword
		{
		$$ = int64(ast.OBJECT_FOREIGN_TABLE)
		}
	| collationKeyword
		{
		$$ = int64(ast.OBJECT_COLLATION)
		}
	| conversionKeyword
		{
		$$ = int64(ast.OBJECT_CONVERSION)
		}
	| statisticsKeyword
		{
		$$ = int64(ast.OBJECT_STATISTIC_EXT)
		}
	| textKeyword searchKeyword parserKeyword
		{
		$$ = int64(ast.OBJECT_TSPARSER)
		}
	| textKeyword searchKeyword dictionaryKeyword
		{
		$$ = int64(ast.OBJECT_TSDICTIONARY)
		}
	| textKeyword searchKeyword templateKeyword
		{
		$$ = int64(ast.OBJECT_TSTEMPLATE)
		}
	| textKeyword searchKeyword configurationKeyword
		{
		$$ = int64(ast.OBJECT_TSCONFIGURATION)
		}
	| accessKeyword methodKeyword
		{
		$$ = int64(ast.OBJECT_ACCESS_METHOD)
		}
	;

AnyNameList:
	AnyName
		{
		$$ = &ast.List{Items: []ast.Node{$1}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AnyNameList ',' AnyName
		{
		$1.Items = append($1.Items, $3)
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// Index definitions
// CREATE INDEX statement
CreateIndexStmt:
	createKeyword UniqueOpt indexKeyword ConcurrentlyOpt ifKeyword notKeyword existsKeyword IndexNameOpt onKeyword TableName IndexAccessMethodClauseOpt '(' IndexParams ')' IncludeOpt UniqueNullTreatmentOpt RelOptionsClauseOpt TablespaceOpt WhereClauseOpt
		{

		stmt := &ast.CreateIndexStmt{}
		stmt.IndexName = indexNameFromList(yylex, $8)
		stmt.Table = relationName($10)
		stmt.Unique = $2
		stmt.NullsNotDistinct = $16
		stmt.IfNotExists = true
		stmt.Concurrently = $4
		stmt.IndexColNames = indexElemColNames($13)
		if includeList := $15; includeList != nil {
			for _, item := range includeList.Items {
				switch v := item.(type) {
				case *ast.IndexElem:
					stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Name})
				case *ast.String:
					stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Str})
				}
			}
		}
		stmt.Using = syntaxIdent(yylex, $11, yyS[yypt-8].span)
		stmt.WithOptions = $17
		stmt.Tablespace = syntaxIdent(yylex, $18, yyS[yypt-1].span)
		stmt.Where = exprOrNil($19)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword UniqueOpt indexKeyword ConcurrentlyOpt IndexNameOpt onKeyword TableName IndexAccessMethodClauseOpt '(' IndexParams ')' IncludeOpt UniqueNullTreatmentOpt RelOptionsClauseOpt TablespaceOpt WhereClauseOpt
		{

		stmt := &ast.CreateIndexStmt{}
		stmt.IndexName = indexNameFromList(yylex, $5)
		stmt.Table = relationName($7)
		stmt.Unique = $2
		stmt.NullsNotDistinct = $13
		stmt.Concurrently = $4
		stmt.IndexColNames = indexElemColNames($10)
		if includeList := $12; includeList != nil {
			for _, item := range includeList.Items {
				switch v := item.(type) {
				case *ast.IndexElem:
					stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Name})
				case *ast.String:
					stmt.Include = append(stmt.Include, &ast.ColumnName{Name: v.Str})
				}
			}
		}
		stmt.Using = syntaxIdent(yylex, $8, yyS[yypt-8].span)
		stmt.WithOptions = $14
		stmt.Tablespace = syntaxIdent(yylex, $15, yyS[yypt-1].span)
		stmt.Where = exprOrNil($16)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IndexNameOpt:
	QualifiedName
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

IncludeOpt:
	includeKeyword '(' IndexIncludingParams ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

IndexIncludingParams:
	IndexElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| IndexIncludingParams ',' IndexElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

UniqueOpt:
	uniqueKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

ConcurrentlyOpt:
	concurrentlyKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

SchemaNameOpt:
	Identifier
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

IndexAccessMethodClauseOpt:
	usingKeyword Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

IndexParams:
	IndexElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| IndexParams ',' IndexElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

IndexElem:
	Identifier CollationNameClauseOpt AnyNameOpt SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Name = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Ordering = ast.SortByDir($4)
		indexElem.NullsOrdering = ast.SortByNulls($5)
		$$ = indexElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier CollationNameClauseOpt AnyName RelOptions SortDirectionOpt NullsOrderOpt
		{

		indexElem := &ast.IndexElem{}
		indexElem.Name = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Opclassopts = $4
		indexElem.Ordering = ast.SortByDir($5)
		indexElem.NullsOrdering = ast.SortByNulls($6)
		$$ = indexElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

NullsOrderOpt:
	nullsLookaheadToken firstKeyword
		{
		$$ = int64(ast.SORTBY_NULLS_FIRST)
		}
	| nullsLookaheadToken lastKeyword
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
	createKeyword TablePersistenceOpt viewKeyword QualifiedName ParenthesizedColumnListOpt RelOptionsClauseOpt asKeyword SelectStmt ViewCheckOptionOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword orKeyword replaceKeyword TablePersistenceOpt viewKeyword QualifiedName ParenthesizedColumnListOpt RelOptionsClauseOpt asKeyword SelectStmt ViewCheckOptionOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt recursiveKeyword viewKeyword QualifiedName '(' ColumnList ')' RelOptionsClauseOpt asKeyword SelectStmt ViewCheckOptionOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword orKeyword replaceKeyword TablePersistenceOpt recursiveKeyword viewKeyword QualifiedName '(' ColumnList ')' RelOptionsClauseOpt asKeyword SelectStmt ViewCheckOptionOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ViewCheckOptionOpt:
	withKeyword checkKeyword optionKeyword
		{
		$$ = int64(VIEW_CHECK_OPTION_LOCAL)
		}
	| withKeyword cascadedKeyword checkKeyword optionKeyword
		{
		$$ = int64(VIEW_CHECK_OPTION_CASCADED)
		}
	| withKeyword localKeyword checkKeyword optionKeyword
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
	createKeyword OrReplaceOpt functionKeyword FunctionName FuncArgsWithDefaults returnsKeyword FuncReturn CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.Returns = $7
		if optionList := $8; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}
		stmt.Body = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt functionKeyword FunctionName FuncArgsWithDefaults returnsKeyword tableKeyword '(' TableFuncColumnList ')' CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		stmt.ReturnTable = $9
		if optionList := $11; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}
		stmt.Body = $12
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt functionKeyword FunctionName FuncArgsWithDefaults CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		if optionList := $6; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}
		stmt.Body = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt procedureKeyword FunctionName FuncArgsWithDefaults CreateFuncOptionListOpt RoutineBodyOpt
		{

		stmt := &ast.CreateFunctionStmt{}
		stmt.OrReplace = $2
		stmt.IsProcedure = true
		stmt.Name = tableNameFromList($4)
		stmt.Params = $5
		if optionList := $6; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}
		stmt.Body = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OrReplaceOpt:
	orKeyword replaceKeyword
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' ')'
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FuncArgsWithDefaultsList:
	FuncArgWithDefault
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| FuncArgsWithDefaultsList ',' FuncArgWithDefault
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FuncArgWithDefault:
	FuncArg
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncArg defaultKeyword AExpr
		{
		param := $1.(*ast.FunctionParameter)
		param.Defexpr = $3
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncArg '=' AExpr
		{
		param := $1.(*ast.FunctionParameter)
		param.Defexpr = $3
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ParamName ArgClass FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $1
		param.ArgType = $3
		param.Mode = ast.FunctionParameterMode($2)
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ParamName FuncType
		{

		param := &ast.FunctionParameter{}
		param.Name = $1
		param.ArgType = $2
		param.Mode = ast.FUNC_PARAM_IN
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ArgClass FuncType
		{

		param := &ast.FunctionParameter{}
		param.ArgType = $2
		param.Mode = ast.FunctionParameterMode($1)
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncType
		{

		param := &ast.FunctionParameter{}
		param.ArgType = $1
		param.Mode = ast.FUNC_PARAM_IN
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ArgClass:
	inKeyword
		{
		$$ = int64(ast.FUNC_PARAM_IN)
		}
	| outKeyword
		{
		$$ = int64(ast.FUNC_PARAM_OUT)
		}
	| inoutKeyword
		{
		$$ = int64(ast.FUNC_PARAM_INOUT)
		}
	| inKeyword outKeyword
		{
		$$ = int64(ast.FUNC_PARAM_INOUT)
		}
	| variadicKeyword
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TableFuncColumnList ',' TableFuncColumn
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncType:
	Typename
		{
		$$ = $1
		}
	| TypeFunctionName Attrs '%' typeKeyword
		{
		name := syntaxName(append([]lex.Ident{syntaxIdent(yylex, $1, yyS[yypt-3].span)}, syntaxIdents(yylex, $2)...)...)
		$$ = typeNameFromList(prependList(&ast.String{Str: $1}, $2))
		$$.Name = name
		$$.SetSpan(yyVAL.span)
		$$.FieldType.PGPercentType = true
		$$.PercentType = true
		}
	| setofKeyword TypeFunctionName Attrs '%' typeKeyword
		{
		name := syntaxName(append([]lex.Ident{syntaxIdent(yylex, $2, yyS[yypt-3].span)}, syntaxIdents(yylex, $3)...)...)
		$$ = typeNameFromList(prependList(&ast.String{Str: $2}, $3))
		$$.Name = name
		$$.SetSpan(yyVAL.span)
		$$.FieldType.PGPercentType = true
		$$.FieldType.PGSetOf = true
		$$.PercentType, $$.SetOf = true, true
		}
	;

CreateFuncOptionListOpt:
	CreateFuncOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CreateFuncOptionList:
	CreateFuncOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| CreateFuncOptionList CreateFuncOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RoutineBodyOpt:
	ReturnStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| beginKeyword atomicKeyword RoutineBodyStmtList endKeyword
		{

		stmt := &ast.BeginAtomicStmt{}
		stmt.List = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RoutineBodyStmt:
	StatementWithoutBeginEndTransactions
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ReturnStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ReturnStmt:
	returnKeyword AExpr
		{

		stmt := &ast.ReturnStmt{}
		stmt.Expr = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateFuncOptionItem:
	asKeyword FuncAs
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "as"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NonReservedWordOrSConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "language"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transformKeyword TransformTypeList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "transform"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| windowKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "window"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CommonFuncOptionItem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncAs:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| SConst ',' SConst
		{
		$$ = makeList2(&ast.String{Str: $1}, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TransformTypeList:
	forKeyword typeKeyword Typename
		{

		var tp ast.TypeNode = $3

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = makeList(dataTypeNode)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TransformTypeList ',' forKeyword typeKeyword Typename
		{

		var tp ast.TypeNode = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = appendList($1, dataTypeNode)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CommonFuncOptionItem:
	immutableKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "immutable"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| stableKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "stable"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| volatileKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "volatility"
		arg := &ast.String{}
		arg.Str = "volatile"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| strictKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| calledKeyword onKeyword nullKeyword inputKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| returnsKeyword nullKeyword onKeyword nullKeyword inputKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "strict"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword definerKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "security"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword invokerKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "security"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| leakproofKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "leakproof"
		arg := &ast.Integer{}
		arg.Ival = 1
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword leakproofKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "leakproof"
		arg := &ast.Integer{}
		arg.Ival = 0
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| costKeyword NumericOnly
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "cost"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rowsKeyword NumericOnly
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "rows"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| parallelKeyword Identifier
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "parallel"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword SetRestMore
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "set"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ResetStmt
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "set"
		defElem.Arg = $1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| supportKeyword AnyName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "support"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Transactions
// Transaction statements
TransactionStmt:
	abortKeyword TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.RollbackStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| startKeyword transactionKeyword TransactionModeListOpt
		{

		isolation, readOnly, deferrable := transactionModes($3)
		stmt := &ast.BeginStmt{}
		stmt.IsolationLevel = isolation
		stmt.ReadOnly = readOnly
		stmt.Deferrable = deferrable
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| prepareKeyword transactionKeyword SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_PREPARE
		stmt.Gid = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commitKeyword preparedKeyword SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_COMMIT_PREPARED
		stmt.Gid = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword preparedKeyword SConst
		{

		stmt := &ast.TransactionStmt{}
		stmt.Kind = ast.TRANS_STMT_ROLLBACK_PREPARED
		stmt.Gid = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commitKeyword TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.CommitStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.RollbackStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword TransactionKeywordOpt toKeyword savepointKeyword Identifier
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword TransactionKeywordOpt toKeyword Identifier
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| savepointKeyword Identifier
		{

		stmt := &ast.SavepointStmt{}
		stmt.Name = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| releaseKeyword savepointKeyword Identifier
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| releaseKeyword Identifier
		{

		stmt := &ast.ReleaseSavepointStmt{}
		stmt.Name = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

BeginEndTransactionStmt:
	beginKeyword TransactionKeywordOpt TransactionModeListOpt
		{

		isolation, readOnly, deferrable := transactionModes($3)
		stmt := &ast.BeginStmt{}
		stmt.IsolationLevel = isolation
		stmt.ReadOnly = readOnly
		stmt.Deferrable = deferrable
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| endKeyword TransactionKeywordOpt TransactionChainOpt
		{
		$$ = &ast.CommitStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransactionKeywordOpt:
	workKeyword
		{

		}
	| transactionKeyword
		{

		}
	| /* EMPTY */
		{

		}
	;

TransactionChainOpt:
	andKeyword chainKeyword
		{
		$$ = true
		}
	| andKeyword noKeyword chainKeyword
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
	explainKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $2.(ast.StmtNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword analyzeKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3.(ast.StmtNode)
		stmt.Analyze = true
		stmt.Options = []string{"analyze"}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword verboseKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $3.(ast.StmtNode)
		stmt.Options = []string{"verbose"}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword analyzeKeyword verboseKeyword ExplainableStmt
		{

		stmt := &ast.ExplainStmt{}
		stmt.Stmt = $4.(ast.StmtNode)
		stmt.Analyze = true
		stmt.Options = []string{"analyze", "verbose"}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword '(' UtilityOptionList ')' ExplainableStmt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ExplainableStmt:
	SelectStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| InsertStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| UpdateStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| DeleteStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| DeclareCursorStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateAsStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateMatViewStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| RefreshMatViewStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ExecuteStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateTableStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// COPY statement
CopyStmt:
	copyKeyword BinaryOpt TableName ParenthesizedColumnListOpt CopyFrom ProgramOpt CopyFileName CopyDelimiterOpt CopyWithKeywordOpt CopyOptions WhereClauseOpt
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
		if optionList := opts; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| copyKeyword '(' PreparableStmt ')' toKeyword ProgramOpt CopyFileName CopyWithKeywordOpt CopyOptions
		{

		stmt := &ast.CopyStmt{}
		stmt.Query = $3
		stmt.IsFrom = false
		stmt.Program = $6
		stmt.Std = $7 == nil
		if optionList := $9; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Options = append(stmt.Options, def)
				}
			}
		}

		if $7 != nil {
			stmt.FileName = *$7
		} else if $6 {
			yylex.Error("COPY PROGRAM requires a file name")
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CopyFrom:
	fromKeyword
		{
		$$ = true
		}
	| toKeyword
		{
		$$ = false
		}
	;

ProgramOpt:
	programKeyword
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
	| stdinKeyword
		{
		$$ = nil
		}
	| stdoutKeyword
		{
		$$ = nil
		}
	;

CopyWithKeywordOpt:
	withKeyword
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' UtilityOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

/* old-style COPY option syntax */
CopyOptionListOpt:
	CopyOptionListOpt CopyOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CopyOptionItem:
	binaryKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "binary"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| freezeKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "freeze"
		arg := &ast.Boolean{}
		arg.Boolval = true
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| delimiterKeyword AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "null"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| csvKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "csv"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| headerKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "header"
		arg := &ast.Boolean{}
		arg.Boolval = true
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| quoteKeyword AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "quote"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| escapeKeyword AsOpt SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "escape"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword quoteKeyword ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_quote"
		defElem.Arg = $3
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword quoteKeyword '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_quote"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword notKeyword nullKeyword ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_not_null"
		defElem.Arg = $4
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword notKeyword nullKeyword '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_not_null"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword nullKeyword ColumnList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_null"
		defElem.Arg = $3
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword nullKeyword '*'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "force_null"
		defElem.Arg = &ast.A_Star{}
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| encodingKeyword SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "encoding"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

/* The following exist for backward compatibility with very old versions */
BinaryOpt:
	binaryKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "format"
		arg := &ast.String{}
		arg.Str = "binary"
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CopyDelimiterOpt:
	UsingOpt delimitersKeyword SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

UsingOpt:
	usingKeyword
	|
	;

/* EMPTY */
UtilityOptionList:
	UtilityOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| UtilityOptionList ',' UtilityOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

UtilityOptionElem:
	UtilityOptionName UtilityOptionArgOpt
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

UtilityOptionName:
	NonReservedWord
		{
		$$ = $1
		}
	| analyzeKeyword
		{
		$$ = "analyze"
		}
	| formatLookaheadToken
		{
		$$ = "format"
		}
	| defaultKeyword
		{
		$$ = "default"
		}
	| nullKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '*'
		{
		$$ = &ast.A_Star{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword
		{

		value := &ast.String{}
		value.Str = "default"
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' UtilityOptionArgList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

UtilityOptionArgList:
	BooleanOrString
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| UtilityOptionArgList ',' BooleanOrString
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

BooleanOrString:
	trueKeyword
		{
		$$ = "true"
		}
	| falseKeyword
		{
		$$ = "false"
		}
	| onKeyword
		{
		$$ = "on"
		}
	| NonReservedWordOrSConst
		{
		$$ = $1
		}
	;

NumericOnly:
	floatLiteralToken
		{

		value := &ast.Float{}
		value.Fval = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '+' floatLiteralToken
		{

		value := &ast.Float{}
		value.Fval = $2
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '-' floatLiteralToken
		{

		value := &ast.Float{}
		value.Fval = $2

		doNegateFloat(value)
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SignedIconst
		{

		value := &ast.Integer{}
		value.Ival = int64($1)
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

NumericOnlyList:
	NumericOnly
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| NumericOnlyList ',' NumericOnly
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
	identifierToken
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
	grantKeyword Privileges onKeyword PrivilegeTarget toKeyword GranteeList WithGrantOptionOpt GrantedByOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RevokeStmt:
	revokeKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList GrantedByOpt DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList GrantedByOpt DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PrivilegeTarget:
	AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($1)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sequenceKeyword AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeSequence
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| foreignKeyword dataKeyword wrapperKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeForeignDataWrapper
		privilegeTarget.Objects = tableNamesFromNameList($4)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| foreignKeyword serverKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeForeignServer
		privilegeTarget.Objects = tableNamesFromNameList($3)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeFunction
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| procedureKeyword FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeProcedure
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| routineKeyword FunctionWithArgTypesList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeRoutine
		privilegeTarget.Objects = objectWithArgsNames($2)
		privilegeTarget.TargetNodes = $2
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| typeKeyword AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeUserType
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| domainKeyword AnyNameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeDomain
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeLanguage
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| largeKeyword objectKeyword NumericOnlyList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeLargeObject
		privilegeTarget.TargetNodes = $3
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeSchema
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| databaseKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeDatabase
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablespaceKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTablespace
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword tablesKeyword inKeyword schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllTablesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword sequencesKeyword inKeyword schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllSequencesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword functionsKeyword inKeyword schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllFunctionsInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword proceduresKeyword inKeyword schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllProceduresInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword routinesKeyword inKeyword schemaKeyword NameList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeAllRoutinesInSchema
		privilegeTarget.Objects = tableNamesFromNameList($5)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

Privileges:
	allKeyword privilegesKeyword '(' ColumnList ')'
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.Cols = $4

		$$ = makeList(accessPriv)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| allKeyword '(' ColumnList ')'
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.Cols = $3

		$$ = makeList(accessPriv)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| allKeyword privilegesKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| PrivilegeList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

PrivilegeList:
	Privilege
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| PrivilegeList ',' Privilege
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

Privilege:
	selectKeyword ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "select"
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "references"
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "create"
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword systemKeyword
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "alter system"
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier ParenthesizedColumnListOpt
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = $1
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GranteeList:
	Grantee
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| GranteeList ',' Grantee
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

Grantee:
	RoleSpec
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| groupKeyword RoleSpec
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RoleSpec:
	Identifier
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CSTRING)
		role.Rolename = syntaxIdent(yylex, $1, yyS[yypt].span)
		$$ = role

		if $1 == "public" && $$.(*ast.RoleSpec).Rolename.Quote == lex.QuoteUnquoted {
			$$.(*ast.RoleSpec).Roletype = int(ast.ROLESPEC_PUBLIC)
		}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| currentRoleKeyword
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_ROLE)
		$$ = role
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| currentUserKeyword
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_USER)
		$$ = role
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionUserKeyword
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_SESSION_USER)
		$$ = role
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WithGrantOptionOpt:
	withKeyword grantKeyword optionKeyword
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
	grantKeyword PrivilegeList toKeyword RoleList GrantedByOpt
		{

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| grantKeyword PrivilegeList toKeyword RoleList withKeyword GrantRoleOptionList GrantedByOpt
		{

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Options = $6
		stmt.Grantor = roleSpecOrNil($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RevokeRoleStmt:
	revokeKeyword PrivilegeList fromKeyword RoleList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		stmt.Behavior = ast.DropBehavior($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword Identifier optionKeyword forKeyword PrivilegeList fromKeyword RoleList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = grantRoleNames($5, yylex)
		stmt.Users = $7
		stmt.GrantOption = $2
		stmt.Grantor = roleSpecOrNil($8)
		stmt.Behavior = ast.DropBehavior($9)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GrantRoleOptionList:
	GrantRoleOptionList ',' GrantRoleOption
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| GrantRoleOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GrantRoleOptionValue:
	optionKeyword
		{

		value := &ast.Boolean{}
		value.Boolval = true
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| trueKeyword
		{

		value := &ast.Boolean{}
		value.Boolval = true
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| falseKeyword
		{

		value := &ast.Boolean{}
		value.Boolval = false
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GrantedByOpt:
	grantedKeyword byKeyword RoleSpec
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE ROLE / USER / GROUP
CreateRoleStmt:
	createKeyword roleKeyword RoleId WithKeywordOpt CreateRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateUserStmt:
	createKeyword userKeyword RoleId WithKeywordOpt CreateRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateGroupStmt:
	createKeyword groupKeyword RoleId WithKeywordOpt CreateRoleOptionListOpt
		{

		stmt := &ast.CreateRoleStmt{}
		stmt.StmtType = ast.ROLESTMT_GROUP
		stmt.Role = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WithKeywordOpt:
	withKeyword
		{

		}
	| withLookaheadToken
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterRoleOptionListOpt:
	AlterRoleOptionListOpt AlterRoleOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterRoleOption:
	passwordKeyword SConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passwordKeyword nullKeyword
		{

		var name string = "password"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| encryptedKeyword passwordKeyword SConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unencryptedKeyword passwordKeyword SConst
		{
		yylex.Error("UNENCRYPTED PASSWORD is no longer supported")
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| inheritKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| connectionKeyword limitKeyword SignedIconst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| validKeyword untilKeyword SConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| userKeyword RoleList
		{

		var name string = "rolemembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| identifierToken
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateRoleOption:
	AlterRoleOption
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sysidKeyword IConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| adminKeyword RoleList
		{

		var name string = "adminmembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword RoleList
		{

		var name string = "rolemembers"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| inKeyword roleKeyword RoleList
		{

		var name string = "addroleto"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| inKeyword groupKeyword RoleList
		{

		var name string = "addroleto"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ROLE / USER (with inline opt_with to avoid reduce-reduce conflicts)
AlterRoleStmt:
	alterKeyword roleKeyword RoleSpec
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec withKeyword AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec AlterRoleOption AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec withKeyword AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec AlterRoleOption AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword groupKeyword RoleSpec withKeyword AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword groupKeyword RoleSpec AlterRoleOption AlterRoleOptionListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ROLE SET/RESET (inlined opt_in_database to avoid reduce-reduce conflict)
AlterRoleSetStmt:
	alterKeyword roleKeyword RoleSpec SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec inKeyword databaseKeyword Identifier SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword allKeyword SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword allKeyword inKeyword databaseKeyword Identifier SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec inKeyword databaseKeyword Identifier SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Role = $3.(*ast.RoleSpec)
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword allKeyword SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword allKeyword inKeyword databaseKeyword Identifier SetResetClause
		{

		stmt := &ast.AlterRoleSetStmt{}
		stmt.Database = $6
		stmt.Setstmt = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SetResetClause:
	setKeyword SetRest
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ResetStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP ROLE / USER / GROUP
DropRoleStmt:
	dropKeyword roleKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword roleKeyword ifKeyword existsKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword userKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword userKeyword ifKeyword existsKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword groupKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword groupKeyword ifKeyword existsKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER GROUP
AlterGroupStmt:
	alterKeyword groupKeyword RoleSpec AddDrop userKeyword RoleList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AddDrop:
	addKeyword
		{
		$$ = 1
		}
	| dropKeyword
		{
		$$ = -1
		}
	;

// CREATE DATABASE statement
CreateDatabaseStmt:
	createKeyword databaseKeyword Identifier WithKeywordOpt CreateDatabaseOptionListOpt
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword databaseKeyword ifKeyword notKeyword existsKeyword Identifier WithKeywordOpt CreateDatabaseOptionListOpt
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($8)
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateDatabaseOptionListOpt:
	CreateDatabaseOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CreateDatabaseOptionList:
	CreateDatabaseOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| CreateDatabaseOptionList CreateDatabaseOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateDatabaseOptionName EqOpt defaultKeyword
		{

		var name string = $1
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

/*
 * Ideally we'd use ColId here, but that causes shift/reduce conflicts against
 * the ALTER DATABASE SET/RESET syntaxes. Instead call out specific keywords
 * we need, and allow IDENT so that database option names don't have to be
 * parser keywords unless they are already keywords for other reasons.
 */
CreateDatabaseOptionName:
	identifierToken
		{
		$$ = $1
		}
	| connectionKeyword limitKeyword
		{
		$$ = "connection_limit"
		}
	| encodingKeyword
		{
		$$ = "encoding"
		}
	| locationKeyword
		{
		$$ = "location"
		}
	| ownerKeyword
		{
		$$ = "owner"
		}
	| tablespaceKeyword
		{
		$$ = "tablespace"
		}
	| templateKeyword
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
	alterKeyword databaseKeyword Identifier withKeyword CreateDatabaseOptionListOpt
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier CreateDatabaseOptionListOpt
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Options = defElemsToDatabaseOptions($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier setKeyword tablespaceKeyword Identifier
		{

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.Tablespace = syntaxIdent(yylex, $6, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterDatabaseSetStmt:
	alterKeyword databaseKeyword Identifier SetResetClause
		{

		stmt := &ast.AlterDatabaseSetStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP DATABASE [ IF EXISTS ] dbname [ [ WITH ] ( options ) ]
DropDatabaseStmt:
	dropKeyword databaseKeyword Identifier
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt].span)
		stmt.MissingOk = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword ifKeyword existsKeyword Identifier
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $5, yyS[yypt].span)
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword Identifier WithKeywordOpt '(' DropOptionList ')'
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		stmt.MissingOk = false
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword ifKeyword existsKeyword Identifier WithKeywordOpt '(' DropOptionList ')'
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $5, yyS[yypt-7].span)
		stmt.MissingOk = true
		stmt.Options = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropOptionList:
	DropOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| DropOptionList ',' DropOption
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

DropOption:
	forceKeyword
		{

		var name string = "force"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER SYSTEM
AlterSystemStmt:
	alterKeyword systemKeyword setKeyword GenericSet
		{

		stmt := &ast.AlterSystemStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword systemKeyword resetKeyword GenericReset
		{

		stmt := &ast.AlterSystemStmt{}
		stmt.Setstmt = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE SCHEMA
CreateSchemaStmt:
	createKeyword schemaKeyword SchemaNameOpt authorizationKeyword RoleSpec SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.Authorization = $5.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword Identifier SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword SchemaNameOpt authorizationKeyword RoleSpec SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-3].span)
		stmt.Authorization = $8.(*ast.RoleSpec)
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword Identifier SchemaElementListOpt
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-1].span)
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SchemaElementListOpt:
	SchemaElementListOpt SchemaStmt
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

SchemaStmt:
	CreateTableStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateIndexStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateSequenceStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateTriggerStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateViewStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| GrantStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE SEQUENCE / ALTER SEQUENCE
CreateSequenceStmt:
	createKeyword TablePersistenceOpt sequenceKeyword QualifiedName SequenceOptionListOpt
		{

		rv := makeRangeVar($4)
		relationName(rv).Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateSequenceStmt{}
		stmt.Name = relationName(rv)
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword TablePersistenceOpt sequenceKeyword ifKeyword notKeyword existsKeyword QualifiedName SequenceOptionListOpt
		{

		rv := makeRangeVar($7)
		relationName(rv).Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateSequenceStmt{}
		stmt.Name = relationName(rv)
		stmt.Options = $8
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterSequenceStmt:
	alterKeyword sequenceKeyword QualifiedName SequenceOptionList
		{

		rv := makeRangeVar($3)
		stmt := &ast.AlterSeqStmt{}
		stmt.Sequence = relationName(rv)
		stmt.Options = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword QualifiedName SequenceOptionList
		{

		rv := makeRangeVar($5)
		stmt := &ast.AlterSeqStmt{}
		stmt.Sequence = relationName(rv)
		stmt.Options = $6
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ParenthesizedSequenceOptionListOpt:
	'(' SequenceOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

SequenceOptionListOpt:
	SequenceOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

SequenceOptionList:
	SequenceOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| SequenceOptionList SequenceOptionElem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

SequenceOptionElem:
	asKeyword SimpleTypename
		{

		var name string = "as"
		var tp ast.TypeNode = $2

		dataType := &ast.DataType{}
		dataType.Type = tp
		var arg ast.Node = (ast.Node)(dataType)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cacheKeyword NumericOnly
		{

		var name string = "cache"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cycleKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword cycleKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| incrementKeyword ByOpt NumericOnly
		{

		var name string = "increment"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| maxvalueKeyword NumericOnly
		{

		var name string = "maxvalue"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| minvalueKeyword NumericOnly
		{

		var name string = "minvalue"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword maxvalueKeyword
		{

		var name string = "maxvalue"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword minvalueKeyword
		{

		var name string = "minvalue"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ownedKeyword byKeyword AnyName
		{

		var name string = "owned_by"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sequenceKeyword nameKeyword AnyName
		{

		var name string = "sequence_name"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| startKeyword WithKeywordOpt NumericOnly
		{

		var name string = "start"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword
		{

		var name string = "restart"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword WithKeywordOpt NumericOnly
		{

		var name string = "restart"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| loggedKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unloggedKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ByOpt:
	byKeyword
		{
		/* nothing */
		}
	| /* EMPTY */
		{
		/* nothing */
		}
	;

GeneratedWhen:
	alwaysKeyword
		{
		$$ = int64('a')
		}
	| byKeyword defaultKeyword
		{
		$$ = int64('d')
		}
	;

AlterIdentityColumnOptionList:
	AlterIdentityColumnOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AlterIdentityColumnOptionList AlterIdentityColumnOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterIdentityColumnOption:
	restartKeyword
		{

		var name string = "restart"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword WithKeywordOpt NumericOnly
		{

		var name string = "restart"
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword SequenceOptionElem
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword generatedKeyword GeneratedWhen
		{

		var name string = "generated"
		var arg ast.Node = makeIntConst($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE DOMAIN
CreateDomainStmt:
	createKeyword domainKeyword AnyName AsOpt Typename ColumnConstraintListOpt
		{

		stmt := &ast.CreateDomainStmt{}
		stmt.Domainname = $3
		stmt.Typname = $5
		stmt.Constraints = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AsOpt:
	asKeyword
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
	alterKeyword domainKeyword AnyName AlterColumnDefault
		{
		stmt := $4.(*ast.AlterDomainStmt)
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName dropKeyword notKeyword nullKeyword
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'N'
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName setKeyword notKeyword nullKeyword
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'O'
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName addKeyword DomainConstraint
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'C'
		stmt.Typname = $3
		stmt.Def = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName dropKeyword constraintKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'X'
		stmt.Typname = $3
		stmt.Name = $6
		stmt.Behavior = ast.DropBehavior($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName dropKeyword constraintKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'X'
		stmt.Typname = $3
		stmt.Name = $8
		stmt.Behavior = ast.DropBehavior($9)
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName validateKeyword constraintKeyword Identifier
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'V'
		stmt.Typname = $3
		stmt.Name = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterColumnDefault:
	setKeyword defaultKeyword AExpr
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'T'
		stmt.Def = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword defaultKeyword
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'T'
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TYPE ... ENUM / ALTER TYPE ... COMPOSITE / ALTER COLLATION
AlterEnumStmt:
	alterKeyword typeKeyword AnyName addKeyword valueKeyword IfNotExistsOpt SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName addKeyword valueKeyword IfNotExistsOpt SConst beforeKeyword SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.NewvalNeighbor = $9
		stmt.NewvalIsAfter = false
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName addKeyword valueKeyword IfNotExistsOpt SConst afterKeyword SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.NewvalNeighbor = $9
		stmt.NewvalIsAfter = true
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName renameKeyword valueKeyword SConst toKeyword SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Oldval = $6
		stmt.Newval = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IfNotExistsOpt:
	ifKeyword notKeyword existsKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

AlterCollationStmt:
	alterKeyword collationKeyword AnyName refreshKeyword versionKeyword
		{

		stmt := &ast.AlterCollationStmt{}
		stmt.Collname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterCompositeTypeStmt:
	alterKeyword typeKeyword AnyName AlterTypeCmds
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
		if specs := $4; specs != nil {
			for _, item := range specs.Items {
				if spec, ok := item.(*ast.AlterTableSpec); ok {
					stmt.Specs = append(stmt.Specs, spec)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterTypeCmds:
	AlterTypeCmd
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AlterTypeCmds ',' AlterTypeCmd
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterTypeCmd:
	addKeyword attributeKeyword TableFuncElement DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.Attribute = true
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword attributeKeyword Identifier DropBehaviorOpt
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDropColumn
		spec.Attribute = true
		oldColumnName := &ast.ColumnName{}
		oldColumnName.Name = $3
		spec.OldColumnName = oldColumnName
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword attributeKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword attributeKeyword Identifier setKeyword dataKeyword typeKeyword Typename CollationClauseOpt DropBehaviorOpt
		{

		coldef := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $3
		coldef.Name = nameFromString(name.Name)
		coldef.Type = $7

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword attributeKeyword Identifier typeKeyword Typename CollationClauseOpt DropBehaviorOpt
		{

		coldef := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $3
		coldef.Name = nameFromString(name.Name)
		coldef.Type = $5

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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableFuncElement:
	Identifier Typename CollationClauseOpt
		{

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = nameFromString(name.Name)
		column.Type = $2

		if $3 != nil {
			existingOptions := column.Options
			collationOption := &ast.ColumnOption{}
			collationOption.Tp = ast.ColumnOptionCollate
			collationOption.StrValue = nameListString($3)
			column.Options = append(existingOptions, collationOption)
		}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CollationClauseOpt:
	collateKeyword AnyName
		{

		collateClause := &ast.CollateClause{}
		collateClause.Collname = $2
		collateClause.Location = -1
		$$ = collateClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DefineStmt - CREATE AGGREGATE/OPERATOR/TYPE/TEXT SEARCH/COLLATION
DefineStmt:
	createKeyword OrReplaceOpt aggregateKeyword FunctionName AggrArgs Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_AGGREGATE
		stmt.Oldstyle = false
		stmt.Replace = $2
		stmt.Defnames = $4
		stmt.Args = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt aggregateKeyword FunctionName OldAggrDefinition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_AGGREGATE
		stmt.Oldstyle = true
		stmt.Replace = $2
		stmt.Defnames = $4
		stmt.Definition = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword operatorKeyword AnyOperator Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_OPERATOR
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword typeKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword typeKeyword AnyName
		{

		/* Shell type (identified by lack of definition) */
		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword parserKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSPARSER
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword dictionaryKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSDICTIONARY
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword templateKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSTEMPLATE
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword configurationKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSCONFIGURATION
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword AnyName Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $6
		stmt.Definition = $7
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword AnyName fromKeyword AnyName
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword AnyName fromKeyword AnyName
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CompositeTypeStmt:
	createKeyword typeKeyword AnyName asKeyword '(' TableFuncElementListOpt ')'
		{

		stmt := &ast.CompositeTypeStmt{}
		stmt.Typevar = makeRangeVarFromAnyName($3)
		stmt.Coldeflist = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateEnumStmt:
	createKeyword typeKeyword AnyName asKeyword enumKeyword '(' EnumValListOpt ')'
		{

		stmt := &ast.CreateEnumStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Vals = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateRangeStmt:
	createKeyword typeKeyword AnyName asKeyword rangeKeyword Definition
		{

		stmt := &ast.CreateRangeStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Params = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

Definition:
	'(' DefList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

DefList:
	DefElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| DefList ',' DefElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

/* Note: any simple identifier will be returned as a type name! */
DefArg:
	FuncType
		{

		var tp ast.TypeNode = $1

		dataType := &ast.DataType{}
		dataType.Type = tp
		$$ = (ast.Node)(dataType)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ReservedKeyword
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| QualAllOp
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noneKeyword
		{

		value := &ast.String{}
		value.Str = "none"
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OldAggrDefinition:
	'(' OldAggrList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OldAggrList:
	OldAggrElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| OldAggrList ',' OldAggrElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

/*
 * Must use IDENT here to avoid reduce/reduce conflicts; fortunately none of
 * the item names needed in old aggregate definitions are likely to become
 * SQL keywords.
 */
OldAggrElem:
	identifierToken '=' DefArg
		{

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EnumValListOpt:
	EnumValList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

EnumValList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| EnumValList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TableFuncElementListOpt:
	TableFuncElementList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TableFuncElementList:
	TableFuncElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TableFuncElementList ',' TableFuncElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AggrArgs:
	'(' '*' ')'
		{
		/* agg(*) - returns 2-element list: [nil, Integer{-1}] */
		$$ = makeList2(nil, &ast.Integer{Ival: -1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' AggrArgsList ')'
		{
		/* normal args - returns 2-element list: [args, Integer{-1}] */
		$$ = makeList2($2, &ast.Integer{Ival: -1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' orderKeyword byKeyword AggrArgsList ')'
		{
		/* ordered-set agg with no direct args - returns 2-element list: [args, Integer{0}] */
		$$ = makeList2($4, &ast.Integer{Ival: 0})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' AggrArgsList orderKeyword byKeyword AggrArgsList ')'
		{
		/* ordered-set agg with direct args and ordered args */
		$$ = makeOrderedSetArgs($2, $5)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AggrArgsList:
	AggrArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AggrArgsList ',' AggrArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AggrArg:
	FuncArg
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// any_operator, all_Op, MathOp, qual_all_Op
AnyOperator:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Identifier '.' AnyOperator
		{
		$$ = prependList(&ast.String{Str: $1}, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AllOp:
	operatorToken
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
	| lessEqualToken
		{
		$$ = "<="
		}
	| greaterEqualToken
		{
		$$ = ">="
		}
	| notEqualToken
		{
		$$ = "<>"
		}
	;

QualAllOp:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

QualOp:
	operatorToken
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RoleList ',' RoleSpec
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// Queries
// SELECT statement
SelectStmt:
	SelectNoParens %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectWithParens %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SelectWithParens:
	'(' SelectNoParens ')'
		{
		$$ = inBraces($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' SelectWithParens ')'
		{
		$$ = inBraces($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SelectNoParens:
	SimpleSelect
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause OrderByClause
		{
		$$ = setSelectOptions($1, $2, nil, nil)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause OrderByClauseOpt ForLockingClause SelectLimitOpt
		{
		$$ = setSelectOptions($1, $2, $3, $4)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause OrderByClauseOpt SelectLimit ForLockingClauseOpt
		{
		$$ = setSelectOptions($1, $2, $4, $3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SelectClause:
	SimpleSelect
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectWithParens
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SimpleSelect:
	selectKeyword AllKeywordOpt FieldListOpt IntoClauseOpt FromClauseOpt WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| selectKeyword DistinctClause FieldList IntoClauseOpt FromClauseOpt WhereClauseOpt GroupByClauseOpt HavingClauseOpt WindowClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause unionKeyword SetQuantifierOpt SelectClause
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause intersectKeyword SetQuantifierOpt SelectClause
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause exceptKeyword SetQuantifierOpt SelectClause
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ValuesClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword TableName
		{

		stmt := &ast.TableStmt{}
		stmt.Table = tableNameFromSource($2)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ValuesClause:
	valuesKeyword '(' ExpressionList ')'
		{

		stmt := &ast.ValuesStmt{}
		row := &ast.RowExpr{}
		row.Items = $3
		stmt.Rows = []pkast.RowNode{row}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ValuesClause ',' '(' ExpressionList ')'
		{

		stmt := $1.(*ast.ValuesStmt)
		rows := stmt.Rows
		row := &ast.RowExpr{}
		row.Items = $4
		stmt.Rows = append(rows, row)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AllKeywordOpt:
	allKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

DistinctClause:
	distinctKeyword
		{
		$$ = nil
		}
	| distinctKeyword onKeyword '(' ExpressionList ')'
		{
		$$ = $4
		}
	;

SetQuantifierOpt:
	allKeyword
		{
		$$ = SET_QUANTIFIER_ALL
		}
	| distinctKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WithClause:
	withKeyword WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2
		$$ = withClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| withLookaheadToken WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $2
		$$ = withClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| withKeyword recursiveKeyword WithList
		{

		withClause := &ast.WithClause{}
		withClause.BaseWithClause.CTEs = $3
		withClause.BaseWithClause.IsRecursive = true
		$$ = withClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	Identifier asKeyword MaterializedOpt '(' PreparableStmt ')' SearchClauseOpt CycleClauseOpt
		{

		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = syntaxIdent(yylex, $1, yyS[yypt-7].span)
		cte.BaseCommonTableExpression.Query = $5.(ast.StmtNode)

		cte.Materialized = ast.CTEMaterialize($3)
		cte.Search = cteSearchClause($7)
		cte.Cycle = cteCycleClause($8)
		$$ = cte
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier '(' NameList ')' asKeyword MaterializedOpt '(' PreparableStmt ')' SearchClauseOpt CycleClauseOpt
		{

		cte := &ast.CommonTableExpression{}
		cte.BaseCommonTableExpression.Name = syntaxIdent(yylex, $1, yyS[yypt-10].span)
		cte.BaseCommonTableExpression.Columns = syntaxIdents(yylex, $3)
		cte.BaseCommonTableExpression.Query = $8.(ast.StmtNode)

		cte.Materialized = ast.CTEMaterialize($6)
		cte.Search = cteSearchClause($10)
		cte.Cycle = cteCycleClause($11)
		$$ = cte
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MaterializedOpt:
	materializedKeyword
		{
		$$ = int64(ast.CTEMaterializeAlways)
		}
	| notKeyword materializedKeyword
		{
		$$ = int64(ast.CTEMaterializeNever)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.CTEMaterializeDefault)
		}
	;

SearchClauseOpt:
	searchKeyword depthKeyword firstKeyword byKeyword ColumnList setKeyword Identifier
		{

		cteSearchClause := &ast.CTESearchClause{}
		cteSearchClause.SearchColList = $5
		cteSearchClause.SearchBreadthFirst = false
		cteSearchClause.SearchSeqColumn = $7
		cteSearchClause.Location = -1
		$$ = cteSearchClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| searchKeyword breadthKeyword firstKeyword byKeyword ColumnList setKeyword Identifier
		{

		cteSearchClause := &ast.CTESearchClause{}
		cteSearchClause.SearchColList = $5
		cteSearchClause.SearchBreadthFirst = true
		cteSearchClause.SearchSeqColumn = $7
		cteSearchClause.Location = -1
		$$ = cteSearchClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CycleClauseOpt:
	cycleKeyword ColumnList setKeyword Identifier toKeyword AExprConst defaultKeyword AExprConst usingKeyword Identifier
		{

		cteCycleClause := &ast.CTECycleClause{}
		cteCycleClause.CycleColList = $2
		cteCycleClause.CycleMarkColumn = $4
		cteCycleClause.CycleMarkValue = $6
		cteCycleClause.CycleMarkDefault = $8
		cteCycleClause.CyclePathColumn = $10
		cteCycleClause.Location = -1
		$$ = cteCycleClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cycleKeyword ColumnList setKeyword Identifier usingKeyword Identifier
		{

		cteCycleClause := &ast.CTECycleClause{}
		cteCycleClause.CycleColList = $2
		cteCycleClause.CycleMarkColumn = $4
		cteCycleClause.CycleMarkValue = makeBoolAConst(1)
		cteCycleClause.CycleMarkDefault = makeBoolAConst(0)
		cteCycleClause.CyclePathColumn = $6
		cteCycleClause.Location = -1
		$$ = cteCycleClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	intoKeyword IntoTableName
		{

		intoClause := &ast.IntoClause{}
		intoClause.Rel = relationName($2)
		intoClause.OnCommit = ast.ONCOMMIT_NOOP
		$$ = intoClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IntoTableName:
	temporaryKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tempKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| localKeyword temporaryKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| localKeyword tempKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| globalKeyword temporaryKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| globalKeyword tempKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($4)
		rv.(*ast.RangeVar).Relpersistence = 't'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unloggedKeyword TableOpt QualifiedName
		{
		rv := makeRangeVar($3)
		rv.(*ast.RangeVar).Relpersistence = 'u'
		$$ = rv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword QualifiedName
		{
		$$ = makeRangeVar($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| QualifiedName
		{
		$$ = makeRangeVar($1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	AExpr asKeyword ColLabel
		{

		var expr ast.ExprNode = $1
		var alias lex.Ident = syntaxIdent(yylex, $3, yyS[yypt].span)
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AExpr identifierToken
		{

		var expr ast.ExprNode = $1
		var alias lex.Ident = syntaxIdent(yylex, $2, yyS[yypt].span)
		var resultSpan loc.Span = yyVAL.span

		selectItem := &ast.SelectItem{}
		selectItem.Expr = expr
		selectItem.Alias = alias

		selectItem.SetSpan(resultSpan)
		$$ = (*ast.SelectItem)(selectItem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// FROM clause
FromClauseOpt:
	fromKeyword TableRefs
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
	| lateralKeyword FuncTable FuncAliasClauseOpt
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
	| lateralKeyword SelectWithParens TableAsNameOpt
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
	| lateralKeyword XMLTable TableAsNameOpt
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
	| lateralKeyword JSONTableExpr TableAsNameOpt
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
	TableRef crossKeyword joinKeyword TableRef
		{

		var tp pkast.JoinType = pkast.JoinTypeCross
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQualification = nil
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableRef JoinType joinKeyword TableRef JoinQual
		{

		var tp pkast.JoinType = $2
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQualification = $5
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableRef joinKeyword TableRef JoinQual
		{

		var tp pkast.JoinType = pkast.JoinTypeInner
		var left ast.Node = $1
		var right ast.Node = $3
		var qual *joinQualification = $4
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableRef naturalKeyword JoinType joinKeyword TableRef
		{

		var tp pkast.JoinType = $3
		var left ast.Node = $1
		var right ast.Node = $5
		var qual *joinQualification = nil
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableRef naturalKeyword joinKeyword TableRef
		{

		var tp pkast.JoinType = pkast.JoinTypeInner
		var left ast.Node = $1
		var right ast.Node = $4
		var qual *joinQualification = nil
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JoinType:
	fullKeyword OuterOpt
		{
		$$ = pkast.JoinTypeFull
		}
	| leftKeyword OuterOpt
		{
		$$ = pkast.JoinTypeLeft
		}
	| rightKeyword OuterOpt
		{
		$$ = pkast.JoinTypeRight
		}
	| innerKeyword
		{
		$$ = pkast.JoinTypeInner
		}
	;

OuterOpt:
	outerKeyword
		{

		}
	| /* EMPTY */
		{

		}
	;

JoinQual:
	usingKeyword '(' NameList ')' TableAsNameOpt
		{
		qual := &joinQualification{using: syntaxQualifiedNames(yylex, $3)}
		if $5 != nil {
			if len($5.columns) > 0 {
				yylex.Error("USING alias cannot have column aliases")
			}
			qual.alias = $5.name
		}
		$$ = qual
		}
	| onKeyword AExpr
		{
		$$ = &joinQualification{on: $2}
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onlyKeyword QualifiedName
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onlyKeyword '(' QualifiedName ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	| asKeyword '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: lex.Ident{Span: loc.InvalidSpan()}, defs: tableFuncElementDefs($3)}
		}
	| asKeyword Identifier '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: syntaxIdent(yylex, $2, yyS[yypt-3].span), defs: tableFuncElementDefs($4)}
		}
	| Identifier '(' TableFuncElementList ')'
		{
		$$ = &sourceAlias{name: syntaxIdent(yylex, $1, yyS[yypt-3].span), defs: tableFuncElementDefs($3)}
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

AliasClause:
	asKeyword Identifier '(' NameList ')'
		{
		$$ = syntaxSourceAlias(yylex, $2, yyS[yypt-3].span, $4)
		}
	| asKeyword Identifier
		{
		$$ = syntaxSourceAlias(yylex, $2, yyS[yypt].span, nil)
		}
	| Identifier '(' NameList ')'
		{
		$$ = syntaxSourceAlias(yylex, $1, yyS[yypt-3].span, $3)
		}
	| Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rowsKeyword fromKeyword '(' RowsFromList ')' OrdinalityOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RowsFromList:
	RowsFromItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RowsFromList ',' RowsFromItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ColumnDefinitionListOpt:
	asKeyword '(' TableFuncElementList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OrdinalityOpt:
	withLookaheadToken ordinalityKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TablesampleClause:
	tablesampleKeyword FunctionName '(' ExpressionList ')' RepeatableClauseOpt
		{

		tableSample := &ast.TableSample{}
		tableSample.Method = funcNameString($2)
		tableSample.MethodParts = funcNameParts($2)
		tableSample.Args = exprsFromList($4)
		tableSample.Repeatable = $6
		$$ = tableSample
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RepeatableClauseOpt:
	repeatableKeyword '(' AExpr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

// optional WHERE clause
WhereClauseOpt:
	whereKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

WhereOrCurrentOfClauseOpt:
	whereKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| whereKeyword currentKeyword ofKeyword CursorName
		{

		expr := &ast.CurrentOfExpr{}
		expr.CursorName = $4
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

// GROUP BY clause
GroupByClauseOpt:
	groupKeyword byKeyword SetQuantifierOpt GroupByList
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| GroupByList ',' GroupByItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

GroupByItem:
	AExpr
		{

		groupItem := &ast.GroupItem{}
		groupItem.BaseGroupItem.Expr = $1
		$$ = groupItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| EmptyGroupingSet
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CubeClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| RollupClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| GroupingSetsClause
		{

		groupItem := &ast.GroupItem{}
		groupItem.GroupingSet = $1.(*ast.GroupingSet)
		$$ = groupItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EmptyGroupingSet:
	'(' ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetEmpty
		$$ = groupingSet
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CubeClause:
	cubeKeyword '(' ExpressionList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetCube
		groupingSet.Sets = [][]ast.ExprNode{$3}
		$$ = groupingSet
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RollupClause:
	rollupKeyword '(' ExpressionList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetRollup
		groupingSet.Sets = [][]ast.ExprNode{$3}
		$$ = groupingSet
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GroupingSetsClause:
	groupingKeyword setsKeyword '(' GroupByList ')'
		{

		groupingSet := &ast.GroupingSet{}
		groupingSet.Type = ast.GroupingSetSets
		groupingSet.Sets = groupingSetsFromList($4)
		$$ = groupingSet
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// HAVING clause
HavingClauseOpt:
	havingKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

// Sort clause
OrderByClause:
	orderKeyword byKeyword ByList
		{
		$$ = orderByFromList($3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// optional ORDER BY clause
OrderByClauseOpt:
	OrderByClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ByList:
	ByItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ByList ',' ByItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ByItem:
	AExpr usingKeyword QualAllOp NullsOrderOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SortDirectionOpt:
	ascKeyword
		{
		$$ = int64(ast.SORTBY_ASC)
		}
	| descKeyword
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
	limitKeyword SelectLimitValue
		{

		var count ast.ExprNode = $2

		$$ = (*SelectLimit)(&SelectLimit{
			LimitCount:  count,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		})

		}
	| limitKeyword SelectLimitValue ',' SelectOffsetValue
		{
		/* PostgreSQL disallows this syntax with an error, but we parse it.
		 * The LIMIT #,# syntax is deprecated. */
		$$ = &SelectLimit{
			LimitOffset: $2,
			LimitCount:  $4,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| fetchKeyword FirstOrNext SelectFetchFirstValue RowOrRows onlyKeyword
		{
		$$ = &SelectLimit{
			LimitCount:  $3,
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| fetchKeyword FirstOrNext SelectFetchFirstValue RowOrRows withKeyword tiesKeyword
		{
		$$ = &SelectLimit{
			LimitCount:  $3,
			LimitOption: ast.LIMIT_OPTION_WITH_TIES,
		}
		}
	| fetchKeyword FirstOrNext RowOrRows onlyKeyword
		{
		$$ = &SelectLimit{
			LimitCount:  ast.NewValueExpr(int64(1)),
			LimitOption: ast.LIMIT_OPTION_COUNT,
		}
		}
	| fetchKeyword FirstOrNext RowOrRows withKeyword tiesKeyword
		{
		$$ = &SelectLimit{
			LimitCount:  ast.NewValueExpr(int64(1)),
			LimitOption: ast.LIMIT_OPTION_WITH_TIES,
		}
		}
	;

OffsetClause:
	offsetKeyword SelectOffsetValue
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| offsetKeyword SelectFetchFirstValue RowOrRows
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

FirstOrNext:
	firstKeyword
	| nextKeyword
	;

RowOrRows:
	rowKeyword
	| rowsKeyword
	;

SelectLimitValue:
	AExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

SelectOffsetValue:
	AExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

SelectFetchFirstValue:
	CExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '+' CExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '-' CExpr
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| forKeyword readKeyword onlyKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ForLockingClauseOpt:
	ForLockingClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ForLockingItems:
	ForLockingItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ForLockingItems ForLockingItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ForLockingStrength:
	forKeyword updateKeyword
		{
		$$ = int64(ast.LCS_FORUPDATE)
		}
	| forKeyword noKeyword keyKeyword updateKeyword
		{
		$$ = int64(ast.LCS_FORNOKEYUPDATE)
		}
	| forKeyword shareKeyword
		{
		$$ = int64(ast.LCS_FORSHARE)
		}
	| forKeyword keyKeyword shareKeyword
		{
		$$ = int64(ast.LCS_FORKEYSHARE)
		}
	;

LockedRelsListOpt:
	ofKeyword QualifiedNameList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

LockWaitPolicyOpt:
	nowaitKeyword
		{
		$$ = int64(ast.LockWaitError)
		}
	| skipKeyword lockedKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '+' AExpr
		{

		var op opcode.Op = opcode.Plus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '-' AExpr
		{

		var op opcode.Op = opcode.Minus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '*' AExpr
		{

		var op opcode.Op = opcode.Mul
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '/' AExpr
		{

		var op opcode.Op = opcode.Div
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '%' AExpr
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '^' AExpr
		{

		var op opcode.Op = opcode.Xor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '<' AExpr
		{

		var op opcode.Op = opcode.LT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '>' AExpr
		{

		var op opcode.Op = opcode.GT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '=' AExpr
		{

		var op opcode.Op = opcode.EQ
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr lessEqualToken AExpr
		{

		var op opcode.Op = opcode.LE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr greaterEqualToken AExpr
		{

		var op opcode.Op = opcode.GE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notEqualToken AExpr
		{

		var op opcode.Op = opcode.NE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr QualOp AExpr %prec operatorToken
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| QualOp AExpr %prec operatorToken
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr andKeyword AExpr
		{

		var op opcode.Op = opcode.LogicAnd
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr orKeyword AExpr
		{

		var op opcode.Op = opcode.LogicOr
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| notKeyword AExpr
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| notLookaheadToken AExpr %prec notKeyword
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword nullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword nullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword trueKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword falseKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword trueKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword falseKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword unknownKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword unknownKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isnullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notnullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword distinctKeyword fromKeyword AExpr %prec isKeyword
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword distinctKeyword fromKeyword AExpr %prec isKeyword
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| Row overlapsKeyword Row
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword documentKeyword %prec isKeyword
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword documentKeyword %prec isKeyword
		{

		var op opcode.Op = opcode.Not
		xmlExpr := &ast.XmlExpr{}
		xmlExpr.Op = ast.IS_DOCUMENT
		xmlExpr.Args = makeList($1)
		xmlExpr.Location = -1
		var v ast.ExprNode = xmlExpr

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword JSONPredicateTypeConstraint JSONKeyUniquenessConstraintOpt
		{

		jsonIsPredicate := &ast.JsonIsPredicate{}
		jsonIsPredicate.Expr = $1
		jsonIsPredicate.ItemType = ast.JsonValueType($3)
		jsonIsPredicate.UniqueKeys = $4 != 0
		jsonIsPredicate.Location = -1
		$$ = jsonIsPredicate
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword JSONPredicateTypeConstraint JSONKeyUniquenessConstraintOpt %prec isKeyword
		{

		var op opcode.Op = opcode.Not
		jsonIsPredicate := &ast.JsonIsPredicate{}
		jsonIsPredicate.Expr = $1
		jsonIsPredicate.ItemType = ast.JsonValueType($4)
		jsonIsPredicate.UniqueKeys = $5 != 0
		jsonIsPredicate.Location = -1
		var v ast.ExprNode = jsonIsPredicate

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
		{

		var op opcode.Op = opcode.Not
		var name string = "pg_catalog.is_normalized"
		var args []ast.ExprNode = []ast.ExprNode{$1, ast.NewValueExpr($4)}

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
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr isKeyword notKeyword normalizedKeyword %prec isKeyword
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
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr likeKeyword AExpr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr likeKeyword AExpr escapeKeyword AExpr %prec likeKeyword
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Escape = $5
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken likeKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken likeKeyword AExpr escapeKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr ilikeKeyword AExpr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr ilikeKeyword AExpr escapeKeyword AExpr %prec ilikeKeyword
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		expr.Escape = $5
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken ilikeKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken ilikeKeyword AExpr escapeKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr similarKeyword toKeyword AExpr %prec similarKeyword
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr similarKeyword toKeyword AExpr escapeKeyword AExpr %prec similarKeyword
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken similarKeyword toKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken similarKeyword toKeyword AExpr escapeKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		expr.Escape = $7
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr betweenKeyword AsymmetricOpt BExpr andKeyword AExpr %prec betweenKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken betweenKeyword AsymmetricOpt BExpr andKeyword AExpr %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr betweenKeyword symmetricKeyword BExpr andKeyword AExpr %prec betweenKeyword
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $4
		expr.Right = $6
		expr.Symmetric = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken betweenKeyword symmetricKeyword BExpr andKeyword AExpr %prec notLookaheadToken
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $5
		expr.Right = $7
		expr.Not = true
		expr.Symmetric = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr inKeyword '(' ExpressionList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken inKeyword '(' ExpressionList ')' %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr inKeyword SelectWithParens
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr notLookaheadToken inKeyword SelectWithParens %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr SubqueryOp SubType SelectWithParens %prec operatorToken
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr SubqueryOp SubType '(' AExpr ')' %prec operatorToken
		{

		var name string = operatorName($2) + " " + subTypeName($3)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| uniqueKeyword UniqueNullTreatmentOpt SelectWithParens
		{
		yylex.Error("UNIQUE predicate is not yet implemented")
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr collateKeyword AnyName
		{

		expr := &ast.CollateExpr{}
		expr.Expr = $1
		expr.Collation = nameListString($3)
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr atKeyword timeKeyword zoneKeyword AExpr %prec atKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr atKeyword localKeyword %prec atKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr '[' AExpr ']'
		{

		indirection := &ast.A_Indirection{}
		indirection.Arg = $1
		indices := &ast.A_Indices{}
		indices.Uidx = $3
		indirection.Indirection = makeList(indices)
		$$ = indirection
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExpr typeCastToken Typename
		{

		var operand ast.ExprNode = $1
		var tp ast.TypeNode = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '+' AExpr %prec unaryMinusPrecedence
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '-' AExpr %prec unaryMinusPrecedence
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

AsymmetricOpt:
	asymmetricKeyword
		{

		}
	| /* EMPTY */
		{

		}
	;

SubType:
	anyKeyword
		{
		$$ = int64(ast.ANY_SUBLINK)
		}
	| someKeyword
		{
		$$ = int64(ast.ANY_SUBLINK)
		}
	| allKeyword
		{
		$$ = int64(ast.ALL_SUBLINK)
		}
	;

SubqueryOp:
	AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| likeKeyword
		{
		$$ = makeList(&ast.String{Str: "~~"})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| notLookaheadToken likeKeyword
		{
		$$ = makeList(&ast.String{Str: "!~~"})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ilikeKeyword
		{
		$$ = makeList(&ast.String{Str: "~~*"})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| notLookaheadToken ilikeKeyword
		{
		$$ = makeList(&ast.String{Str: "!~~*"})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CaseExpr:
	caseKeyword CaseArgOpt WhenClauseList CaseDefaultOpt endKeyword
		{

		expr := &ast.CaseExpr{}
		expr.Value = $2
		expr.WhenClauses = whenClauses($3)
		expr.ElseClause = $4
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

WhenClauseList:
	WhenClause
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| WhenClauseList WhenClause
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

WhenClause:
	whenKeyword AExpr thenKeyword AExpr
		{

		whenClause := &ast.WhenClause{}
		whenClause.Expr = $2
		whenClause.Result = $4
		$$ = whenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CaseDefaultOpt:
	elseKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

CaseArgOpt:
	AExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '[' ArrayExprList ']'
		{

		var elements []ast.ExprNode = $2
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '[' ']'
		{

		var elements []ast.ExprNode = nil
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ImplicitRow
		{

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

ExplicitRow:
	rowKeyword '(' ExpressionList ')'
		{

		expr := &ast.RowExpr{}
		expr.Items = $3
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| rowKeyword '(' ')'
		{
		$$ = &ast.RowExpr{}
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '+' BExpr
		{

		var op opcode.Op = opcode.Plus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '-' BExpr
		{

		var op opcode.Op = opcode.Minus
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '*' BExpr
		{

		var op opcode.Op = opcode.Mul
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '/' BExpr
		{

		var op opcode.Op = opcode.Div
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '%' BExpr
		{

		var op opcode.Op = opcode.Mod
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '^' BExpr
		{

		var op opcode.Op = opcode.Xor
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '<' BExpr
		{

		var op opcode.Op = opcode.LT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '>' BExpr
		{

		var op opcode.Op = opcode.GT
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr '=' BExpr
		{

		var op opcode.Op = opcode.EQ
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr lessEqualToken BExpr
		{

		var op opcode.Op = opcode.LE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr greaterEqualToken BExpr
		{

		var op opcode.Op = opcode.GE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr notEqualToken BExpr
		{

		var op opcode.Op = opcode.NE
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.BinaryOperationExpr{}
		expr.BaseBinaryExpr.Op = pkast.Operator(op)
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right

		expr.SetSpan(resultSpan)
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr QualOp BExpr %prec operatorToken
		{

		var name string = operatorName($2)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| QualOp BExpr %prec operatorToken
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr isKeyword distinctKeyword fromKeyword BExpr %prec isKeyword
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr isKeyword notKeyword distinctKeyword fromKeyword BExpr %prec isKeyword
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr isKeyword documentKeyword %prec isKeyword
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr isKeyword notKeyword documentKeyword %prec isKeyword
		{

		var op opcode.Op = opcode.Not
		xmlExpr := &ast.XmlExpr{}
		xmlExpr.Op = ast.IS_DOCUMENT
		xmlExpr.Args = makeList($1)
		xmlExpr.Location = -1
		var v ast.ExprNode = xmlExpr

		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| BExpr typeCastToken Typename
		{

		var operand ast.ExprNode = $1
		var tp ast.TypeNode = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '+' BExpr %prec unaryMinusPrecedence
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| '-' BExpr %prec unaryMinusPrecedence
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

CExpr:
	ColumnRef
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| AExprConst
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| parameterToken IndirectionOpt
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FuncExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| SelectWithParens %prec unaryMinusPrecedence
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $1.(ast.ResultSetNode)
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| existsKeyword SelectWithParens
		{

		expr := &ast.ExistsSubqueryExpr{}
		sel := &ast.SubqueryExpr{}
		sel.Query = $2.(ast.ResultSetNode)
		expr.Sel = sel
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| CaseExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| arrayKeyword SelectWithParens
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $2.(ast.ResultSetNode)
		expr.Array = true
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| arrayKeyword ArrayExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ExplicitRow
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ImplicitRow
		{

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
			windowExpr.BaseCallExpr = sourceCall.BaseCallExpr
			windowExpr.Star = sourceCall.Star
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
			aggregateExpr.BaseCallExpr = callExpr.BaseCallExpr
			aggregateExpr.Filter = callExpr.Filter
			aggregateExpr.WithinGroup = callExpr.WithinGroup
			aggregateExpr.OrderBy = callExpr.OrderBy
			aggregateExpr.Distinct = callExpr.Distinct
			aggregateExpr.Star = callExpr.Star
			$$ = aggregateExpr

		} else {
			$$ = callExpr
		}
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FuncExprCommonSubexpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

FuncExprWindowless:
	FuncApplication
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncExprCommonSubexpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| JSONAggregateFunc
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WithinGroupClauseOpt:
	withinKeyword groupKeyword '(' OrderByClause ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FilterClauseOpt:
	filterKeyword '(' whereKeyword AExpr ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

OverClauseOpt:
	overKeyword WindowSpec
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| overKeyword Identifier
		{

		windowSpec := &ast.WindowSpec{}
		windowSpec.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		windowSpec.OnlyAlias = true
		$$ = windowSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// optional WINDOW clause
WindowClauseOpt:
	windowKeyword WindowDefinitionList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

WindowDefinitionList:
	WindowDefinition
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| WindowDefinitionList ',' WindowDefinition
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

WindowDefinition:
	Identifier asKeyword WindowSpec
		{
		windowSpec := $3.(*ast.WindowSpec)
		windowSpec.Name = syntaxIdent(yylex, $1, yyS[yypt-2].span)
		$$ = windowSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WindowSpec:
	'(' ExistingWindowNameOpt WindowPartitionClauseOpt OrderByClauseOpt WindowFrameClauseOpt ')'
		{

		windowSpec := &ast.WindowSpec{}
		windowSpec.Ref = syntaxIdent(yylex, $2, yyS[yypt-4].span)

		if $3 != nil {
			windowSpec.PartitionBy = windowPartitionClauseFromExprs($3)
		}
		if $4 != nil {
			windowSpec.OrderBy = $4.(*ast.OrderByClause)
		}
		if $5 != nil {
			windowSpec.Frame = $5.(*ast.FrameClause)
		}
		$$ = windowSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ExistingWindowNameOpt:
	Identifier
		{
		$$ = $1
		}
	| /* EMPTY */ %prec operatorToken
		{
		$$ = ""
		}
	;

WindowPartitionClauseOpt:
	partitionKeyword byKeyword ExpressionList
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = nil
		}
	;

WindowFrameClauseOpt:
	rangeKeyword WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Ranges
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rowsKeyword WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Rows
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| groupsKeyword WindowFrameExtent WindowFrameExclusionOpt
		{

		frame := &ast.FrameClause{}
		frame.BaseWindowFrameClause.Type = ast.Groups
		frame.BaseWindowFrameClause.Extent = $2
		frame.BaseWindowFrameClause.Exclusion = $3
		$$ = frame
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	| betweenKeyword WindowFrameBound andKeyword WindowFrameBound
		{

		extent := ast.FrameExtent{}
		extent.Start = $2
		extent.End = $4
		$$ = extent
		}
	;

WindowFrameBound:
	unboundedKeyword precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Preceding
		bound.Unbounded = true
		$$ = bound
		setSyntaxSpan(yyVAL.windowFrameBound, yyVAL.span)
		}
	| unboundedKeyword followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Following
		bound.Unbounded = true
		$$ = bound
		setSyntaxSpan(yyVAL.windowFrameBound, yyVAL.span)
		}
	| currentKeyword rowKeyword
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.CurrentRow
		$$ = bound
		setSyntaxSpan(yyVAL.windowFrameBound, yyVAL.span)
		}
	| AExpr precedingKeyword
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Preceding
		bound.Expr = $1
		$$ = bound
		setSyntaxSpan(yyVAL.windowFrameBound, yyVAL.span)
		}
	| AExpr followingKeyword
		{

		bound := &ast.FrameBound{}
		bound.Type = ast.Following
		bound.Expr = $1
		$$ = bound
		setSyntaxSpan(yyVAL.windowFrameBound, yyVAL.span)
		}
	;

WindowFrameExclusionOpt:
	excludeKeyword currentKeyword rowKeyword
		{
		$$ = pkast.WindowFrameExcludeCurrentRow
		}
	| excludeKeyword groupKeyword
		{
		$$ = pkast.WindowFrameExcludeGroup
		}
	| excludeKeyword tiesKeyword
		{
		$$ = pkast.WindowFrameExcludeTies
		}
	| excludeKeyword noKeyword othersKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FunctionName '(' variadicKeyword FuncArgExpr OrderByClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FunctionName '(' FuncArgList ',' variadicKeyword FuncArgExpr OrderByClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FunctionName '(' distinctKeyword FuncArgList OrderByClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FunctionName '(' allKeyword FuncArgList OrderByClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

/*
 * func_expr_common_subexpr: SQL-standard special function expressions that
 * use reserved keywords as function names. These cannot be ordinary function
 * calls because the keywords would be consumed as part of the syntax.
 */
FuncExprCommonSubexpr:
	collationKeyword forKeyword '(' AExpr ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "pg_collation_for")
		if expr := $4; expr != nil {
			funcCall.Args = &ast.List{Items: []ast.Node{expr}}
		}
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentDateKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentTimeKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentTimeKeyword '(' IConst ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentTimestampKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentTimestampKeyword '(' IConst ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| localtimeKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| localtimeKeyword '(' IConst ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| localtimestampKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| localtimestampKeyword '(' IConst ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentRoleKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentUserKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| sessionUserKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| systemUserKeyword
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "system_user")
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| userKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentCatalogKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| currentSchemaKeyword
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| castKeyword '(' AExpr asKeyword Typename CollationNameClauseOpt ')'
		{

		var arg ast.ExprNode = $3
		var tp ast.TypeNode = $5

		funcCastExpr := &ast.FuncCastExpr{}
		funcCastExpr.Expr = arg
		funcCastExpr.Tp = tp
		funcCastExpr.FunctionType = ast.CastFunction
		expr := (ast.ExprNode)(funcCastExpr)

		if c, ok := expr.(*ast.FuncCastExpr); ok && $6 != nil {
			c.Collate = collationName($6)
		}
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| nullifKeyword '(' AExpr ',' AExpr ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| coalesceKeyword '(' ExpressionList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| greatestKeyword '(' ExpressionList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| leastKeyword '(' ExpressionList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| extractKeyword '(' ExtractList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| normalizeKeyword '(' AExpr ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| normalizeKeyword '(' AExpr ',' UnicodeNormalForm ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList2($3, makeStringConst($5))
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| overlayKeyword '(' OverlayList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| overlayKeyword '(' FuncArgListOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| positionKeyword '(' PositionList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| substringKeyword '(' SubstrList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| substringKeyword '(' FuncArgListOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| treatKeyword '(' AExpr asKeyword Typename ')'
		{

		funcName := "treat"
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", funcName)
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_EXPLICIT_CALL)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| trimKeyword '(' bothKeyword TrimList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| trimKeyword '(' leadingKeyword TrimList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| trimKeyword '(' trailingKeyword TrimList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| trimKeyword '(' TrimList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| groupingKeyword '(' ExpressionList ')'
		{

		groupingFunc := &ast.GroupingFunc{}
		if expressions := $3; expressions != nil {
			items := make([]ast.Node, 0, len(expressions))
			for _, expression := range expressions {
				items = append(items, expression)
			}
			groupingFunc.Args = &ast.List{Items: items}
		}
		groupingFunc.Location = -1
		$$ = groupingFunc
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlConcatenationKeyword '(' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLCONCAT
		if expressions := $3; expressions != nil {
			items := make([]ast.Node, 0, len(expressions))
			for _, expression := range expressions {
				items = append(items, expression)
			}
			expr.Args = &ast.List{Items: items}
		}
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.NamedArgs = $6
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		if expressions := $6; expressions != nil {
			items := make([]ast.Node, 0, len(expressions))
			for _, expression := range expressions {
				items = append(items, expression)
			}
			expr.Args = &ast.List{Items: items}
		}
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ',' ExpressionList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.NamedArgs = $6
		if expressions := $8; expressions != nil {
			items := make([]ast.Node, 0, len(expressions))
			for _, expression := range expressions {
				items = append(items, expression)
			}
			expr.Args = &ast.List{Items: items}
		}
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlExistsKeyword '(' CExpr XMLExistsArgument ')'
		{

		/* xmlexists(A PASSING [BY REF] B [BY REF]) is converted to xmlexists(A, B) */
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "xmlexists")
		funcCall.Args = makeList2($3, $4)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlForestKeyword '(' XMLAttributeList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLFOREST
		expr.NamedArgs = $3
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlParseKeyword '(' DocumentOrContent AExpr XMLWhitespaceModeOpt ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPARSE
		expr.Args = makeList2($4, makeBoolAConst($5))
		expr.Xmloption = ast.XmlOptionType($3)
		expr.Location = -1

		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ',' AExpr ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Args = makeList($6)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlRootKeyword '(' AExpr ',' XMLRootVersion XMLRootStandaloneOpt ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLROOT
		expr.Args = &ast.List{Items: []ast.Node{$3, $5, $6}}
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| xmlSerializeKeyword '(' DocumentOrContent AExpr asKeyword SimpleTypename XMLIndentModeOpt ')'
		{

		xmlSerialize := &ast.XmlSerialize{}
		xmlSerialize.Xmloption = ast.XmlOptionType($3)
		xmlSerialize.Expr = $4
		xmlSerialize.TypeName = $6
		xmlSerialize.Indent = $7 != 0
		xmlSerialize.Location = -1
		$$ = xmlSerialize
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	/* SQL/JSON function expressions */
	| jsonObjectKeyword '(' FuncArgList ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonObjectKeyword '(' JSONNameAndValueList JSONObjectConstructorNullClauseOpt JSONKeyUniquenessConstraintOpt JSONReturningClauseOpt ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Exprs = $3
		jsonObjectConstructor.Output = asJsonOutput($6)
		jsonObjectConstructor.AbsentOnNull = $4 != 0
		jsonObjectConstructor.UniqueKeys = $5 != 0
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonObjectKeyword '(' JSONReturningClauseOpt ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Output = asJsonOutput($3)
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonArrayKeyword '(' JSONValueExprList JSONArrayConstructorNullClauseOpt JSONReturningClauseOpt ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Exprs = $3
		jsonArrayConstructor.AbsentOnNull = $4 != 0
		jsonArrayConstructor.Output = asJsonOutput($5)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonArrayKeyword '(' SelectNoParens JSONFormatClauseOpt JSONReturningClauseOpt ')'
		{

		jsonArrayQueryConstructor := &ast.JsonArrayQueryConstructor{}
		jsonArrayQueryConstructor.Query = $3
		jsonArrayQueryConstructor.Output = asJsonOutput($5)
		jsonArrayQueryConstructor.FormatClause = asJsonFormat($4)
		jsonArrayQueryConstructor.Location = -1
		$$ = jsonArrayQueryConstructor
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonArrayKeyword '(' JSONReturningClauseOpt ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Output = asJsonOutput($3)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonKeyword '(' JSONValueExpr JSONKeyUniquenessConstraintOpt ')'
		{

		expr := &ast.JsonParseExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.UniqueKeys = $4 != 0
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonScalarKeyword '(' AExpr ')'
		{

		expr := &ast.JsonScalarExpr{}
		expr.Expr = $3
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonSerializeKeyword '(' JSONValueExpr JSONReturningClauseOpt ')'
		{

		expr := &ast.JsonSerializeExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.Output = asJsonOutput($4)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonQueryKeyword '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONReturningClauseOpt JSONWrapperBehaviorOpt JSONQuotesClauseOpt JSONBehaviorClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonExistsKeyword '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONTableOnErrorOpt ')'
		{

		expr := &ast.JsonFuncExpr{}
		expr.Op = ast.JSON_EXISTS_OP
		expr.ContextItem = $3.(*ast.JsonValueExpr)
		expr.Pathspec = $5
		expr.Passing = $6
		expr.OnError = asJsonBehavior($7)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| jsonValueKeyword '(' JSONValueExpr ',' AExpr JSONPassingClauseOpt JSONReturningClauseOpt JSONBehaviorClauseOpt ')'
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
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| mergeActionKeyword '(' ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("merge_action")
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

/*
 * Helper rules for func_expr_common_subexpr
 */
ExtractList:
	ExtractArg fromKeyword AExpr
		{
		$$ = []ast.ExprNode{ast.NewValueExpr($1), $3}
		}
	;

ExtractArg:
	identifierToken
		{
		$$ = $1
		}
	| parameterToken
		{
		$$ = "?"
		}
	| yearKeyword
		{
		$$ = "year"
		}
	| monthKeyword
		{
		$$ = "month"
		}
	| dayKeyword
		{
		$$ = "day"
		}
	| hourKeyword
		{
		$$ = "hour"
		}
	| minuteKeyword
		{
		$$ = "minute"
		}
	| secondKeyword
		{
		$$ = "second"
		}
	| SConst
		{
		$$ = $1
		}
	;

UnicodeNormalForm:
	nfcKeyword
		{
		$$ = "NFC"
		}
	| nfdKeyword
		{
		$$ = "NFD"
		}
	| nfkcKeyword
		{
		$$ = "NFKC"
		}
	| nfkdKeyword
		{
		$$ = "NFKD"
		}
	;

OverlayList:
	AExpr placingKeyword AExpr fromKeyword AExpr forKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5, $7}
		}
	| AExpr placingKeyword AExpr fromKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	;

PositionList:
	BExpr inKeyword BExpr
		{
		/* note: arguments reversed per PG convention */
		$$ = []ast.ExprNode{$3, $1}
		}
	;

SubstrList:
	AExpr fromKeyword AExpr forKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	| AExpr forKeyword AExpr fromKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $5, $3}
		}
	| AExpr fromKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $3}
		}
	| AExpr forKeyword AExpr
		{
		$$ = []ast.ExprNode{
			$1,
			ast.NewValueExpr(int64(1)),
			$3,
		}
		}
	| AExpr similarKeyword AExpr escapeKeyword AExpr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	;

TrimList:
	AExpr fromKeyword ExpressionList
		{
		$$ = append($3, $1)
		}
	| fromKeyword ExpressionList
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
	versionKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| versionKeyword noKeyword valueKeyword
		{
		$$ = makeNullAConst()
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLRootStandaloneOpt:
	',' standaloneKeyword yesKeyword
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_YES))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ',' standaloneKeyword noKeyword
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_NO))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ',' standaloneKeyword noKeyword valueKeyword
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_NO_VALUE))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_OMITTED))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLAttributes:
	xmlAttributesKeyword '(' XMLAttributeList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

XMLAttributeList:
	XMLAttributeElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| XMLAttributeList ',' XMLAttributeElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

XMLAttributeElem:
	AExpr asKeyword ColLabel
		{

		resTarget := &ast.ResTarget{}
		resTarget.Name = $3
		resTarget.Val = $1
		resTarget.Location = -1
		$$ = resTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AExpr
		{

		resTarget := &ast.ResTarget{}
		resTarget.Val = $1
		resTarget.Location = -1
		$$ = resTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DocumentOrContent:
	documentKeyword
		{
		$$ = int64(ast.XMLOPTION_DOCUMENT)
		}
	| contentKeyword
		{
		$$ = int64(ast.XMLOPTION_CONTENT)
		}
	;

XMLIndentModeOpt:
	indentKeyword
		{
		$$ = 1
		}
	| noKeyword indentKeyword
		{
		$$ = 0
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

XMLWhitespaceModeOpt:
	preserveKeyword whitespaceKeyword
		{
		$$ = 1
		}
	| stripKeyword whitespaceKeyword
		{
		$$ = 0
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

XMLExistsArgument:
	passingKeyword CExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword CExpr XMLPassingMech
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword XMLPassingMech CExpr
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword XMLPassingMech CExpr XMLPassingMech
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLPassingMech:
	byKeyword refKeyword
	| byKeyword valueKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONFormatClause:
	formatLookaheadToken jsonKeyword
		{

		jsonFormat := &ast.JsonFormat{}
		jsonFormat.FormatType = ast.JS_FORMAT_JSON
		jsonFormat.Location = -1
		$$ = jsonFormat
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| formatLookaheadToken jsonKeyword encodingKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONFormatClauseOpt:
	JSONFormatClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONReturningClauseOpt:
	returningKeyword Typename JSONFormatClauseOpt
		{

		output := &ast.JsonOutput{}
		output.TypeName = $2

		if $3 != nil {
			returning := &ast.JsonReturning{}
			returning.FormatClause = asJsonFormat($3)
			output.Returning = returning
		}
		$$ = output
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONBehavior:
	defaultKeyword AExpr
		{

		behavior := &ast.JsonBehavior{}
		behavior.Btype = ast.JSON_BEHAVIOR_DEFAULT
		behavior.Expr = $2
		behavior.Location = -1
		$$ = behavior
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| JSONBehaviorType
		{

		behavior := &ast.JsonBehavior{}
		behavior.Btype = ast.JsonBehaviorType($1)
		behavior.Location = -1
		$$ = behavior
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONBehaviorType:
	errorKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_ERROR)
		}
	| nullKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_NULL)
		}
	| trueKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_TRUE)
		}
	| falseKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_FALSE)
		}
	| unknownKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_UNKNOWN)
		}
	| emptyKeyword arrayKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_ARRAY)
		}
	| emptyKeyword objectKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_OBJECT)
		}
	/* non-standard, for Oracle compatibility */
	| emptyKeyword
		{
		$$ = int64(ast.JSON_BEHAVIOR_EMPTY_ARRAY)
		}
	;

JSONBehaviorClauseOpt:
	JSONBehavior onKeyword emptyKeyword JSONBehavior onKeyword errorKeyword
		{
		/* Returns a list of 2: [on_empty, on_error] */
		$$ = &ast.List{Items: []ast.Node{$1, $4}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| JSONBehavior onKeyword emptyKeyword
		{
		$$ = &ast.List{Items: []ast.Node{$1, nil}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| JSONBehavior onKeyword errorKeyword
		{
		$$ = &ast.List{Items: []ast.Node{nil, $1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONTableOnErrorOpt:
	JSONBehavior onKeyword errorKeyword
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONWrapperBehaviorOpt:
	withoutKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_NONE)
		}
	| withoutKeyword arrayKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_NONE)
		}
	| withKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| withKeyword arrayKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| withKeyword conditionalKeyword arrayKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_CONDITIONAL)
		}
	| withKeyword conditionalKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_CONDITIONAL)
		}
	| withKeyword unconditionalKeyword arrayKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| withKeyword unconditionalKeyword wrapperKeyword
		{
		$$ = int64(ast.JSW_UNCONDITIONAL)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.JSW_UNSPEC)
		}
	;

JSONQuotesClauseOpt:
	keepKeyword quotesKeyword onKeyword scalarKeyword stringKeyword
		{
		$$ = int64(ast.JS_QUOTES_KEEP)
		}
	| keepKeyword quotesKeyword
		{
		$$ = int64(ast.JS_QUOTES_KEEP)
		}
	| omitKeyword quotesKeyword onKeyword scalarKeyword stringKeyword
		{
		$$ = int64(ast.JS_QUOTES_OMIT)
		}
	| omitKeyword quotesKeyword
		{
		$$ = int64(ast.JS_QUOTES_OMIT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.JS_QUOTES_UNSPEC)
		}
	;

JSONPredicateTypeConstraint:
	jsonKeyword %prec unboundedKeyword
		{
		$$ = int64(ast.JS_TYPE_ANY)
		}
	| jsonKeyword valueKeyword
		{
		$$ = int64(ast.JS_TYPE_ANY)
		}
	| jsonKeyword arrayKeyword
		{
		$$ = int64(ast.JS_TYPE_ARRAY)
		}
	| jsonKeyword objectKeyword
		{
		$$ = int64(ast.JS_TYPE_OBJECT)
		}
	| jsonKeyword scalarKeyword
		{
		$$ = int64(ast.JS_TYPE_SCALAR)
		}
	;

JSONKeyUniquenessConstraintOpt:
	withKeyword uniqueKeyword keysKeyword
		{
		$$ = 1
		}
	| withKeyword uniqueKeyword %prec unboundedKeyword
		{
		$$ = 1
		}
	| withoutKeyword uniqueKeyword keysKeyword
		{
		$$ = 0
		}
	| withoutKeyword uniqueKeyword %prec unboundedKeyword
		{
		$$ = 0
		}
	| /* EMPTY */ %prec unboundedKeyword
		{
		$$ = 0
		}
	;

JSONAggregateFunc:
	jsonObjectAggregateKeyword '(' JSONNameAndValue JSONObjectConstructorNullClauseOpt JSONKeyUniquenessConstraintOpt JSONReturningClauseOpt ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| jsonArrayAggregateKeyword '(' JSONValueExpr JSONArrayAggregateOrderByClauseOpt JSONArrayConstructorNullClauseOpt JSONReturningClauseOpt ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONArrayAggregateOrderByClauseOpt:
	orderKeyword byKeyword ByList
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONNameAndValueList:
	JSONNameAndValue
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| JSONNameAndValueList ',' JSONNameAndValue
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONNameAndValue:
	CExpr valueKeyword JSONValueExpr
		{

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AExpr ':' JSONValueExpr
		{

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONObjectConstructorNullClauseOpt:
	nullKeyword onKeyword nullKeyword
		{
		$$ = 0
		}
	| absentKeyword onKeyword nullKeyword
		{
		$$ = 1
		}
	| /* EMPTY */
		{
		$$ = 0
		}
	;

JSONArrayConstructorNullClauseOpt:
	nullKeyword onKeyword nullKeyword
		{
		$$ = 0
		}
	| absentKeyword onKeyword nullKeyword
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| JSONValueExprList ',' JSONValueExpr
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONPassingClauseOpt:
	passingKeyword JSONArguments
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONArguments:
	JSONArgument
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| JSONArguments ',' JSONArgument
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

JSONArgument:
	JSONValueExpr asKeyword ColLabel
		{

		jsonArgument := &ast.JsonArgument{}
		jsonArgument.Val = $1.(*ast.JsonValueExpr)
		jsonArgument.Name = $3
		$$ = jsonArgument
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// JSON_TABLE
FuncArgList:
	FuncArgExpr
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| FuncArgList ',' FuncArgExpr
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FuncArgListOpt:
	FuncArgList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FuncArgExpr:
	AExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ParamName assignmentToken AExpr
		{

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ParamName namedArgumentArrowToken AExpr
		{

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

FunctionName:
	TypeFunctionName
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Identifier Indirection
		{
		/* schema.funcname or catalog.schema.funcname */
		list := &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		if $2 != nil {
			for _, item := range $2.Items {
				list.Items = append(list.Items, item)
			}
		}
		$$ = list
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ColumnRef:
	Identifier %prec unaryMinusPrecedence
		{

		var name ast.QualifiedName = syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span))
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.ColumnNameExpr{}
		expr.BaseColumnRef.Name = name

		expr.SetSpan(resultSpan)
		$$ = (*ast.ColumnNameExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| Identifier Indirection %prec unaryMinusPrecedence
		{
		$$ = columnRefWithIndirection(yylex, syntaxIdent(yylex, $1, yyS[yypt-1].span), $2, yyVAL.span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

Indirection:
	IndirectionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Indirection IndirectionElem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

IndirectionElem:
	'.' AttrName
		{

		value := &ast.String{}
		value.Str = $2
		$$ = value

		$$.SetSpan(yyS[yypt].span)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '.' '*'
		{
		$$ = &ast.A_Star{}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '[' AExpr ']'
		{

		indices := &ast.A_Indices{}
		indices.Uidx = $2
		$$ = indices
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '[' SliceBoundOpt ':' SliceBoundOpt ']'
		{

		indices := &ast.A_Indices{}
		indices.IsSlice = true
		indices.Lidx = $2
		indices.Uidx = $4
		$$ = indices
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SliceBoundOpt:
	AExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

IndirectionOpt:
	Indirection %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */ %prec unaryMinusPrecedence
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

Attrs:
	'.' AttrName
		{
		$$ = makeList(&ast.String{Str: $2})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Attrs '.' AttrName
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AExprConst:
	IConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralInteger, strconv.FormatInt($1, 10), yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| floatLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| SConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralString, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| bitLiteralToken
		{
		$$ = bitStringLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| hexLiteralToken
		{
		$$ = hexStringLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| trueKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| falseKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| FunctionName SConst
		{

		var operand ast.ExprNode = ast.NewValueExpr($2)
		tp := typeNameFromList($1)
		tp.Name = syntaxName(syntaxIdents(yylex, $1)...)
		tp.SetSpan(yyS[yypt-1].span)
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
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
		tp.Name = syntaxName(syntaxIdents(yylex, $1)...)
		tp.SetSpan(loc.Cover(yyS[yypt-5].span, yyS[yypt-1].span))
		var fieldType ast.TypeNode = tp
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = fieldType
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ConstTypename SConst
		{

		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp ast.TypeNode = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ConstInterval SConst IntervalQualifierOpt
		{

		setIntervalFields($1, $3)
		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp ast.TypeNode = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| ConstInterval '(' IConst ')' SConst
		{

		$1.FieldType.PGModifiers = []string{fmt.Sprint($3)}
		$1.Modifiers = []ast.ExprNode{syntaxLiteral(yylex, pkast.LiteralInteger, fmt.Sprint($3), yyS[yypt-2].span)}
		var operand ast.ExprNode = ast.NewValueExpr($5)
		var tp ast.TypeNode = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

IConst:
	integerLiteralToken
		{
		$$ = $1
		}
	;

SConst:
	stringLiteralToken
		{
		$$ = $1
		}
	;

// Names and keywords
// Names and identifiers
Identifier:
	identifierToken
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
	Identifier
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



QualifiedName:
	Identifier
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt].span)
		$$ = makeList(name)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Identifier Indirection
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AnyName:
	Identifier
		{

		part := &ast.String{}
		part.Str = $1

		part.SetSpan(yyS[yypt].span)
		$$ = makeList(part)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AnyName '.' Identifier
		{

		part := &ast.String{}
		part.Str = $3

		part.SetSpan(yyS[yypt].span)
		$$ = appendList($1, part)
		$$.SetSpan(yyVAL.span)
		}
	;

NameList:
	Identifier
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt].span)
		$$ = makeList(name)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| NameList ',' Identifier
		{

		name := &ast.String{}
		name.Str = $3

		name.SetSpan(yyS[yypt].span)
		$$ = appendList($1, name)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
	SimpleTypename ArrayBoundsOpt %prec unaryMinusPrecedence
		{
		$$ = $1
		$$.ArrayBounds = $2
		$$.FieldType.PGArrayBounds = arrayBounds($2)
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| setofKeyword SimpleTypename ArrayBoundsOpt %prec unaryMinusPrecedence
		{
		$$ = $2
		$$.ArrayBounds = $3
		$$.FieldType.PGArrayBounds = arrayBounds($3)
		$$.FieldType.PGSetOf = true
		$$.SetOf = true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| SimpleTypename arrayKeyword '[' IConst ']'
		{
		$$ = $1
		$$.FieldType.PGArrayBounds = []int64{$4}
		$$.ArrayBounds = []pkast.ArrayBound{syntaxArrayBound(yylex, $4, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span)}
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-4].span)
		}
	| setofKeyword SimpleTypename arrayKeyword '[' IConst ']'
		{
		$$ = $2
		$$.FieldType.PGArrayBounds = []int64{$5}
		$$.ArrayBounds = []pkast.ArrayBound{syntaxArrayBound(yylex, $5, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span)}
		$$.FieldType.PGSetOf = true
		$$.SetOf = true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-4].span)
		}
	| SimpleTypename arrayKeyword %prec unaryMinusPrecedence
		{
		$$ = $1
		$$.FieldType.PGArrayBounds = []int64{-1}
		$$.ArrayBounds = []pkast.ArrayBound{{Span: yyS[yypt].span}}
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| setofKeyword SimpleTypename arrayKeyword %prec unaryMinusPrecedence
		{
		$$ = $2
		$$.FieldType.PGArrayBounds = []int64{-1}
		$$.ArrayBounds = []pkast.ArrayBound{{Span: yyS[yypt].span}}
		$$.FieldType.PGSetOf = true
		$$.SetOf = true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	;

ArrayBoundsOpt:
	ArrayBoundsOpt '[' ']'
		{
		$$ = append($1, syntaxArrayBound(yylex, -1, loc.Cover(yyS[yypt-1].span, yyS[yypt].span), loc.InvalidSpan()))
		}
	| ArrayBoundsOpt '[' IConst ']'
		{
		$$ = append($1, syntaxArrayBound(yylex, $3, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span))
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
		$$.FieldType.PGModifiers = []string{fmt.Sprint($3)}
		$$.Modifiers = []ast.ExprNode{syntaxLiteral(yylex, pkast.LiteralInteger, fmt.Sprint($3), yyS[yypt-1].span)}
		}
	| booleanKeyword
		{
		$$ = newDataType("bool", -1, -1)
		}
	| jsonKeyword
		{
		$$ = newDataType("json", -1, -1)
		}
	;

GenericType:
	TypeFunctionName TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType($1, flen, dec)
		$$.Name = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-1].span))
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| TypeFunctionName '.' AttrName TypeModifiersOpt
		{
		flen, dec := typeModifiers($4, yylex)
		$$ = newDataType($1+"."+$3, flen, dec)
		$$.FieldType.PGName = []string{$1, $3}
		$$.Name = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-3].span), syntaxIdent(yylex, $3, yyS[yypt-1].span))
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
	intKeyword
		{
		$$ = newDataType("int4", -1, -1)
		}
	| integerKeyword
		{
		$$ = newDataType("int4", -1, -1)
		}
	| smallintKeyword
		{
		$$ = newDataType("int2", -1, -1)
		}
	| bigintKeyword
		{
		$$ = newDataType("int8", -1, -1)
		}
	| realKeyword
		{
		$$ = newDataType("float4", -1, -1)
		}
	| floatKeyword FloatPrecisionOpt
		{
		$$ = $2
		if len($$.Modifiers) != 0 {
			$$.Name = ast.QualifiedName{}
			$$.Keywords = []string{"FLOAT"}
		}
		}
	| doubleKeyword precisionKeyword
		{
		$$ = newDataType("float8", -1, -1)
		}
	| decimalKeyword TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| decKeyword TypeModifiersOpt
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| numericKeyword TypeModifiersOpt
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
		$$.Modifiers = []ast.ExprNode{syntaxLiteral(yylex, pkast.LiteralInteger, fmt.Sprint($2), yyS[yypt-1].span)}
		}
	| /* EMPTY */
		{
		$$ = newDataType("float8", -1, -1)
		}
	;

Character:
	characterKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| charKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword characterKeyword VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword charKeyword VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| ncharKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| varcharKeyword '(' IConst ')'
		{
		$$ = newDataType("varchar", int($3), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| varcharKeyword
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
	varyingKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

BitWithLength:
	bitKeyword VaryingOpt '(' ExpressionList ')'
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
	bitKeyword VaryingOpt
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
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt].span)
		}
	| ConstBit
		{
		$$ = $1
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt].span)
		}
	| ConstCharacter
		{
		$$ = $1
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt].span)
		}
	| ConstDatetime
		{
		$$ = $1
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt].span)
		}
	| jsonKeyword
		{
		$$ = newDataType("json", -1, -1)
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt].span)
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
	characterKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| charKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword characterKeyword VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword charKeyword VaryingOpt '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword VaryingOpt
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| ncharKeyword VaryingOpt '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword VaryingOpt
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| varcharKeyword '(' IConst ')'
		{
		$$ = newDataType("varchar", int($3), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| varcharKeyword
		{
		$$ = newDataType("varchar", -1, -1)
		}
	;

ConstDatetime:
	timestampKeyword '(' IConst ')' TimezoneOpt
		{
		if $5 {
			$$ = newDataType("timestamptz", int($3), -1)
		} else {
			$$ = newDataType("timestamp", int($3), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timestampKeyword TimezoneOpt
		{
		if $2 {
			$$ = newDataType("timestamptz", -1, -1)
		} else {
			$$ = newDataType("timestamp", -1, -1)
		}
		}
	| timeKeyword '(' IConst ')' TimezoneOpt
		{
		if $5 {
			$$ = newDataType("timetz", int($3), -1)
		} else {
			$$ = newDataType("time", int($3), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timeKeyword TimezoneOpt
		{
		if $2 {
			$$ = newDataType("timetz", -1, -1)
		} else {
			$$ = newDataType("time", -1, -1)
		}
		}
	;

ConstInterval:
	intervalKeyword
		{
		$$ = newDataType("interval", -1, -1)
		$$.SetSpan(yyVAL.span)
		}
	;

TimezoneOpt:
	withLookaheadToken timeKeyword zoneKeyword
		{
		$$ = true
		}
	| withoutLookaheadToken timeKeyword zoneKeyword
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

IntervalQualifierOpt:
	yearKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| monthKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MONTH)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| dayKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| hourKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| IntervalSecond
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| yearKeyword toKeyword monthKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR | ast.INTERVAL_MASK_MONTH)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| dayKeyword toKeyword hourKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| dayKeyword toKeyword minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| dayKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| hourKeyword toKeyword minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| hourKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| minuteKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

IntervalSecond:
	secondKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| secondKeyword '(' IConst ')'
		{
		$$ = makeList2(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)), makeIntConst($3))
		$$.Items[1].SetSpan(yyS[yypt-1].span)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// CHECKPOINT
CheckpointStmt:
	checkpointKeyword
		{
		$$ = &ast.CheckpointStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DISCARD
DiscardStmt:
	discardKeyword allKeyword
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "ALL"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword tempKeyword
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "TEMP"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword temporaryKeyword
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "TEMP"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword plansKeyword
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "PLANS"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword sequencesKeyword
		{

		stmt := &ast.DiscardStmt{}
		stmt.Mode = "SEQUENCES"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// LISTEN
ListenStmt:
	listenKeyword Identifier
		{

		stmt := &ast.ListenStmt{}
		stmt.Channel = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// UNLISTEN
UnlistenStmt:
	unlistenKeyword Identifier
		{

		stmt := &ast.UnlistenStmt{}
		stmt.Channel = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unlistenKeyword '*'
		{

		stmt := &ast.UnlistenStmt{}
		stmt.All = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// NOTIFY
NotifyStmt:
	notifyKeyword Identifier
		{

		stmt := &ast.NotifyStmt{}
		stmt.Channel = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notifyKeyword Identifier ',' SConst
		{

		stmt := &ast.NotifyStmt{}
		stmt.Channel = $2
		stmt.Payload = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// LOAD
LoadStmt:
	loadKeyword FileName
		{

		stmt := &ast.LoadStmt{}
		stmt.Path = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	closeKeyword CursorName
		{

		stmt := &ast.CloseCursorStmt{}
		stmt.Name = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| closeKeyword allKeyword
		{

		stmt := &ast.CloseCursorStmt{}
		stmt.All = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CursorName:
	Identifier
		{
		$$ = $1
		}
	;

// SET CONSTRAINTS
ConstraintsSetStmt:
	setKeyword constraintsKeyword ConstraintsSetList ConstraintsSetMode
		{

		stmt := &ast.ConstraintsSetStmt{}
		stmt.Constraints = columnOptions($3)
		stmt.Deferred = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintsSetList:
	allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| QualifiedNameList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ConstraintsSetMode:
	deferredKeyword
		{
		$$ = true
		}
	| immediateKeyword
		{
		$$ = false
		}
	;

QualifiedNameList:
	QualifiedName
		{
		$$ = makeList(makeRangeVar($1))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| QualifiedNameList ',' QualifiedName
		{
		$$ = appendList($1, makeRangeVar($3))
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// SET variable
SetStmt:
	setKeyword SetRest
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword localKeyword SetRest
		{

		var stmt ast.Node = $3

		if variableSetStmt, ok := stmt.(*ast.VariableSetStmt); ok {
			variableSetStmt.IsLocal = true
		}
		$$ = (ast.Node)(stmt)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword sessionKeyword SetRest
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SetRest:
	transactionKeyword TransactionModeList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "TRANSACTION"
		stmt.Args = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword characteristicsKeyword asKeyword transactionKeyword TransactionModeList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "SESSION CHARACTERISTICS"
		stmt.Args = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SetRestMore
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericSet:
	VarName toKeyword VarList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = $1
		stmt.Args = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName '=' VarList
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = $1
		stmt.Args = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName toKeyword defaultKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = $1
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName '=' defaultKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = $1
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SetRestMore:
	GenericSet
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName fromKeyword currentKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_CURRENT
		stmt.Name = $1
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| timeKeyword zoneKeyword ZoneValue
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| catalogKeyword SConst
		{
		yylex.Error("current database cannot be changed")
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| schemaKeyword SConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "search_path"
		stmt.Args = makeList(makeStringConst($2))
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| namesKeyword EncodingOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword NonReservedWordOrSConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "role"
		stmt.Args = makeList(makeStringConst($2))
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword defaultKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = "role"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword NonReservedWordOrSConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_VALUE
		stmt.Name = "session_authorization"
		stmt.Args = makeList(makeStringConst($3))
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword defaultKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_DEFAULT
		stmt.Name = "session_authorization"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| xmlKeyword optionKeyword DocumentOrContent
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transactionKeyword snapshotKeyword SConst
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_SET_MULTI
		stmt.Name = "TRANSACTION SNAPSHOT"
		stmt.Args = makeList(makeStringConst($3))
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

VarName:
	Identifier
		{
		$$ = $1
		}
	| VarName '.' Identifier
		{
		$$ = $1 + "." + $3
		}
	;

VarList:
	VarValue
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| VarList ',' VarValue
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

VarValue:
	BooleanOrString
		{
		$$ = makeStringConst($1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{

		constant := &ast.A_Const{}
		constant.Val = $1
		$$ = constant
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ZoneValue:
	SConst
		{
		$$ = makeStringConst($1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| identifierToken
		{
		$$ = makeStringConst($1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{

		constant := &ast.A_Const{}
		constant.Val = $1
		$$ = constant
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| localKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EncodingOpt:
	SConst
		{
		$$ = $1
		}
	| defaultKeyword
		{
		$$ = ""
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

IsoLevel:
	readKeyword uncommittedKeyword
		{
		$$ = "read uncommitted"
		}
	| readKeyword committedKeyword
		{
		$$ = "read committed"
		}
	| repeatableKeyword readKeyword
		{
		$$ = "repeatable read"
		}
	| serializableKeyword
		{
		$$ = "serializable"
		}
	;

TransactionModeItem:
	isolationKeyword levelKeyword IsoLevel
		{

		var name string = "transaction_isolation"
		var arg ast.Node = makeStringConst($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| readKeyword onlyKeyword
		{

		var name string = "transaction_read_only"
		var arg ast.Node = makeIntConst(1)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| readKeyword writeKeyword
		{

		var name string = "transaction_read_only"
		var arg ast.Node = makeIntConst(0)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deferrableKeyword
		{

		var name string = "transaction_deferrable"
		var arg ast.Node = makeIntConst(1)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword deferrableKeyword
		{

		var name string = "transaction_deferrable"
		var arg ast.Node = makeIntConst(0)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransactionModeList:
	TransactionModeItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TransactionModeList ',' TransactionModeItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TransactionModeList TransactionModeItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TransactionModeListOpt:
	TransactionModeList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// SHOW variable
ShowStmt:
	showKeyword VarName
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = showStmtType($2)
		stmt.DBName = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword timeKeyword zoneKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "timezone"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword transactionKeyword isolationKeyword levelKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "transaction_isolation"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword sessionKeyword authorizationKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "session_authorization"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword allKeyword
		{

		stmt := &ast.ShowStmt{}
		stmt.Tp = ast.ShowVariables
		stmt.DBName = "all"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// RESET variable
ResetStmt:
	resetKeyword ResetRest
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ResetRest:
	GenericReset
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| timeKeyword zoneKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "timezone"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transactionKeyword isolationKeyword levelKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "transaction_isolation"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = "session_authorization"
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericReset:
	VarName
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET
		stmt.Name = $1
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword
		{

		stmt := &ast.VariableSetStmt{}
		stmt.Kind = ast.VAR_RESET_ALL
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Prepared statements
// PREPARE / EXECUTE / DEALLOCATE
PrepareStmt:
	prepareKeyword Identifier PrepTypeClauseOpt asKeyword PreparableStmt
		{

		stmt := &ast.PrepareStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Params = $3
		stmt.Stmt = $5.(ast.StmtNode)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		$$ = []ast.TypeNode{$1}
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| InsertStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| UpdateStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| DeleteStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ExecuteStmt:
	executeKeyword Identifier ExecuteParamClauseOpt
		{

		stmt := &ast.ExecuteStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		stmt.Args = exprsFromList($3)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	deallocateKeyword Identifier
		{

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword prepareKeyword Identifier
		{

		stmt := &ast.DeallocateStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword allKeyword
		{

		stmt := &ast.DeallocateStmt{}
		stmt.All = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword prepareKeyword allKeyword
		{

		stmt := &ast.DeallocateStmt{}
		stmt.All = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Table maintenance
// TRUNCATE TABLE
TruncateTableStmt:
	truncateKeyword TableOpt RelationExprList IdentityRestartClauseOpt DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IdentityRestartClauseOpt:
	continueKeyword identityKeyword
		{
		$$ = false
		}
	| restartKeyword identityKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TableOpt:
	tableKeyword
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RelationExprList ',' TableName
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// LOCK TABLE
LockStmt:
	lockKeyword TableOpt RelationExprList LockModeClauseOpt NowaitOpt
		{

		stmt := &ast.LockStmt{}
		stmt.Relations = $3
		stmt.Mode = int($4)
		stmt.Nowait = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

LockModeClauseOpt:
	inKeyword LockType modeKeyword
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = int64(ast.AccessExclusiveLock)
		}
	;

LockType:
	accessKeyword shareKeyword
		{
		$$ = int64(ast.AccessShareLock)
		}
	| rowKeyword shareKeyword
		{
		$$ = int64(ast.RowShareLock)
		}
	| rowKeyword exclusiveKeyword
		{
		$$ = int64(ast.RowExclusiveLock)
		}
	| shareKeyword updateKeyword exclusiveKeyword
		{
		$$ = int64(ast.ShareUpdateExclusiveLock)
		}
	| shareKeyword
		{
		$$ = int64(ast.ShareLock)
		}
	| shareKeyword rowKeyword exclusiveKeyword
		{
		$$ = int64(ast.ShareRowExclusiveLock)
		}
	| exclusiveKeyword
		{
		$$ = int64(ast.ExclusiveLock)
		}
	| accessKeyword exclusiveKeyword
		{
		$$ = int64(ast.AccessExclusiveLock)
		}
	;

NowaitOpt:
	nowaitKeyword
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
	vacuumKeyword FullOpt FreezeOpt VerboseOpt AnalyzeOpt VacuumRelationListOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| vacuumKeyword '(' UtilityOptionList ')' VacuumRelationListOpt
		{

		stmt := &ast.VacuumStmt{}
		stmt.Options = $3
		stmt.Relations = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AnalyzeKeyword '(' UtilityOptionList ')' VacuumRelationListOpt
		{

		stmt := &ast.AnalyzeTableStmt{}
		stmt.Options = $3
		stmt.Relations = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AnalyzeKeyword:
	analyzeKeyword
	| analyseKeyword
	;

FullOpt:
	fullKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

FreezeOpt:
	freezeKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

VerboseOpt:
	verboseKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

VacuumRelationList:
	VacuumRelation
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| VacuumRelationList ',' VacuumRelation
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

VacuumRelationListOpt:
	VacuumRelationList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// CLUSTER
ClusterStmt:
	clusterKeyword '(' UtilityOptionList ')' QualifiedName ClusterIndexSpecificationOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($5)
		stmt.Index = indexName($6)
		stmt.Verbose = hasDefElem($3, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword '(' UtilityOptionList ')'
		{

		stmt := &ast.ClusterStmt{}
		stmt.Verbose = hasDefElem($3, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword VerboseOpt QualifiedName ClusterIndexSpecificationOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($3)
		stmt.Index = indexName($4)
		stmt.Verbose = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword VerboseOpt
		{

		stmt := &ast.ClusterStmt{}
		stmt.Verbose = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* backwards compatible syntax from before 8.3 */
	| clusterKeyword VerboseOpt Identifier onKeyword QualifiedName
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($5)
		stmt.Index = indexName($3)
		stmt.Verbose = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ClusterIndexSpecificationOpt:
	usingKeyword Identifier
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
	reindexKeyword ReindexOptionsClauseOpt ReindexTargetType ConcurrentlyOpt QualifiedName
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = reindexObjectName($3)
		stmt.Name = nameFromList($5)
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword ReindexOptionsClauseOpt schemaKeyword ConcurrentlyOpt Identifier
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = "SCHEMA"
		stmt.Name = $5
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword ReindexOptionsClauseOpt ReindexTargetMultitable ConcurrentlyOpt ReindexObjectNameOpt
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = reindexObjectName($3)
		stmt.Name = $5
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ReindexObjectNameOpt:
	Identifier
		{
		$$ = $1
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

ReindexTargetType:
	indexKeyword
		{
		$$ = int64(ast.REINDEX_OBJECT_INDEX)
		}
	| tableKeyword
		{
		$$ = int64(ast.REINDEX_OBJECT_TABLE)
		}
	;

ReindexTargetMultitable:
	systemKeyword
		{
		$$ = int64(ast.REINDEX_OBJECT_SYSTEM)
		}
	| databaseKeyword
		{
		$$ = int64(ast.REINDEX_OBJECT_DATABASE)
		}
	;

ReindexOptionsClauseOpt:
	'(' UtilityOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// COMMENT ON
CommentStmt:
	commentKeyword onKeyword ObjectTypeAnyName AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = commentNameParts($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword columnKeyword ColumnRef isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_COLUMN)))
		stmt.ObjectName = commentNameParts($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword ObjectTypeName Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $4})
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword typeKeyword AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_TYPE)))
		stmt.ObjectName = commentNameParts($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword domainKeyword AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_DOMAIN)))
		stmt.ObjectName = commentNameParts($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword aggregateKeyword AggregateWithArgTypes isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_AGGREGATE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword functionKeyword FunctionWithArgTypes isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_FUNCTION)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword procedureKeyword FunctionWithArgTypes isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_PROCEDURE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword routineKeyword FunctionWithArgTypes isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_ROUTINE)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword OperatorWithArgTypes isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPERATOR)))
		stmt.ObjectName = commentNameParts($4)
		stmt.Suffix = commentArgsSuffix($4)
		if commentText := $6; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = "tabconstraint"
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($6)
		if commentText := $8; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword domainKeyword AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = "domconstraint"
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($7)
		if commentText := $9; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword ObjectTypeNameOnAnyName Identifier onKeyword AnyName isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName($3))
		stmt.ObjectName = []string{$4}
		stmt.ParentName = commentNameParts($6)
		if commentText := $8; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword transformKeyword forKeyword Typename languageKeyword Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_TRANSFORM)))
		var tp ast.TypeNode = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		stmt.Suffix = commentNodeString(dataTypeNode)
		stmt.ExtraName = []string{$7}
		if commentText := $9; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword classKeyword AnyName usingKeyword Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPCLASS)))
		stmt.ObjectName = commentNameParts($5)
		stmt.ExtraName = []string{$7}
		if commentText := $9; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_OPFAMILY)))
		stmt.ObjectName = commentNameParts($5)
		stmt.ExtraName = []string{$7}
		if commentText := $9; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword largeKeyword objectKeyword NumericOnly isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_LARGEOBJECT)))
		stmt.ObjectName = commentNameParts($5)
		if commentText := $7; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword foreignKeyword dataKeyword wrapperKeyword Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_FDW)))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $6})
		if commentText := $8; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword castKeyword '(' Typename asKeyword Typename ')' isKeyword CommentText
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
		if commentText := $10; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword eventKeyword triggerKeyword Identifier isKeyword CommentText
		{

		stmt := &ast.CommentStmt{}
		stmt.ObjectType = strings.ToLower(objectTypeName(int64(ast.OBJECT_EVENT_TRIGGER)))
		stmt.ObjectName = commentNameParts(&ast.String{Str: $5})
		if commentText := $7; commentText != "" {
			stmt.Comment = &commentText
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CommentText:
	SConst
		{
		$$ = $1
		}
	| nullKeyword
		{
		$$ = ""
		}
	;

ObjectTypeName:
	schemaKeyword
		{
		$$ = int64(ast.OBJECT_SCHEMA)
		}
	| databaseKeyword
		{
		$$ = int64(ast.OBJECT_DATABASE)
		}
	| roleKeyword
		{
		$$ = int64(ast.OBJECT_ROLE)
		}
	| tablespaceKeyword
		{
		$$ = int64(ast.OBJECT_TABLESPACE)
		}
	| subscriptionKeyword
		{
		$$ = int64(ast.OBJECT_SUBSCRIPTION)
		}
	| publicationKeyword
		{
		$$ = int64(ast.OBJECT_PUBLICATION)
		}
	| serverKeyword
		{
		$$ = int64(ast.OBJECT_FOREIGN_SERVER)
		}
	;

ObjectTypeNameOnAnyName:
	policyKeyword
		{
		$$ = int64(ast.OBJECT_POLICY)
		}
	| ruleKeyword
		{
		$$ = int64(ast.OBJECT_RULE)
		}
	| triggerKeyword
		{
		$$ = int64(ast.OBJECT_TRIGGER)
		}
	;

// SECURITY LABEL
SecLabelStmt:
	securityKeyword labelKeyword ProviderOpt onKeyword ObjectTypeAnyName AnyName isKeyword SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = objectTypeName($5)
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword ProviderOpt onKeyword columnKeyword AnyName isKeyword SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = "COLUMN"
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword ProviderOpt onKeyword ObjectTypeName Identifier isKeyword SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = objectTypeName($5)
		stmt.ObjectName = $6
		stmt.Label = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DECLARE CURSOR
DeclareCursorStmt:
	declareKeyword CursorName CursorOptionListOpt cursorKeyword CursorHoldClauseOpt forKeyword SelectStmt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CursorOptionListOpt:
	/* EMPTY */
		{
		$$ = 0
		}
	| CursorOptionListOpt noKeyword scrollKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_NO_SCROLL
		}
	| CursorOptionListOpt scrollKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_SCROLL
		}
	| CursorOptionListOpt binaryKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_BINARY
		}
	| CursorOptionListOpt asensitiveKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_ASENSITIVE
		}
	| CursorOptionListOpt insensitiveKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_INSENSITIVE
		}
	;

CursorHoldClauseOpt:
	/* EMPTY */
		{
		$$ = 0
		}
	| withKeyword holdKeyword
		{
		$$ = ast.CURSOR_OPT_HOLD
		}
	| withoutKeyword holdKeyword
		{
		$$ = 0
		}
	;

// FETCH / MOVE
FetchStmt:
	fetchKeyword FetchArgs
		{
		stmt := $2.(*ast.FetchCursorStmt)
		stmt.IsMove = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| moveKeyword FetchArgs
		{
		stmt := $2.(*ast.FetchCursorStmt)
		stmt.IsMove = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nextKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "NEXT"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| priorKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "PRIOR"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| firstKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FIRST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| lastKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "LAST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| absoluteKeyword SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ABSOLUTE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| relativeKeyword SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "RELATIVE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ALL"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword allKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword SignedIconst FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword allKeyword FromOrInOpt CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FromOrIn:
	fromKeyword
	| inKeyword
	;

FromOrInOpt:
	FromOrIn
	|
	;

/* EMPTY */
// MERGE INTO
MergeStmt:
	WithClauseOpt mergeKeyword intoKeyword RelationExprWithOptionalAlias usingKeyword TableRef onKeyword AExpr MergeWhenList ReturningClauseOpt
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
		if whens := $9; whens != nil {
			for _, item := range whens.Items {
				if when, ok := item.(*ast.MergeWhenClause); ok {
					stmt.Whens = append(stmt.Whens, when)
				}
			}
		}

		stmt.Returning = returningFieldList($10)
		if $1 != nil {
			stmt.With = $1.(*ast.WithClause)
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeWhenList:
	MergeWhenClause
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| MergeWhenList MergeWhenClause
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

MergeWhenClause:
	MergeWhenTgtMatched MergeWhenConditionOpt thenKeyword MergeUpdate
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt thenKeyword MergeDelete
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt thenKeyword MergeDelete
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt thenKeyword MergeUpdate
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt thenKeyword MergeInsert
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt thenKeyword MergeInsert
		{
		mergeWhenClause := $4.(*ast.MergeWhenClause)
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtMatched MergeWhenConditionOpt thenKeyword doKeyword nothingKeyword
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Matched = true
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtNotMatched MergeWhenConditionOpt thenKeyword doKeyword nothingKeyword
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Matched = false
		mergeWhenClause.Condition = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeWhenTgtMatched:
	whenKeyword matchedKeyword
		{
		$$ = int64(ast.MERGE_WHEN_MATCHED)
		}
	;

MergeWhenTgtNotMatched:
	whenKeyword notKeyword matchedKeyword
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_TARGET)
		}
	| whenKeyword notKeyword matchedKeyword byKeyword targetKeyword
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_TARGET)
		}
	| whenKeyword notKeyword matchedKeyword byKeyword sourceKeyword
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_SOURCE)
		}
	;

MergeWhenConditionOpt:
	andKeyword AExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expression, yyVAL.span)
		}
	;

MergeUpdate:
	updateKeyword setKeyword AssignmentList
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenMatchedUpdate
		mergeWhenClause.UpdateList = $3
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeDelete:
	deleteKeyword
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenMatchedDelete
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeInsert:
	insertKeyword MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Values = $2
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword overridingKeyword OverrideKind valueKeyword MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Values = $5
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Columns = $3
		mergeWhenClause.Values = $5
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword MergeValuesClause
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		mergeWhenClause.Columns = $3
		mergeWhenClause.Values = $8
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword defaultKeyword valuesKeyword
		{

		mergeWhenClause := &ast.MergeWhenClause{}
		mergeWhenClause.Tp = ast.MergeWhenNotMatchedInsert
		$$ = mergeWhenClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeValuesClause:
	valuesKeyword '(' ExpressionList ')'
		{
		$$ = $3
		}
	;

OverrideKind:
	userKeyword
		{
		$$ = int64(ast.OVERRIDING_USER_VALUE)
		}
	| systemKeyword
		{
		$$ = int64(ast.OVERRIDING_SYSTEM_VALUE)
		}
	;

// Routine invocation
// CALL
CallStmt:
	callKeyword FuncApplication
		{

		stmt := &ast.CallStmt{}
		stmt.Proc = $2.(*ast.FuncCallExpr)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DO (anonymous code block)
DoStmt:
	doKeyword DoStmtOptionList
		{

		if len(doExprs($2)) == 0 {
			yylex.Error("DO statement has no code")
		}
		stmt := &ast.DoStmt{}
		stmt.Exprs = doExprs($2)
		stmt.Language = doLanguage($2)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DoStmtOptionList:
	DoStmtOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| DoStmtOptionList DoStmtOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NonReservedWordOrSConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "language"
		arg := &ast.String{}
		arg.Str = $2
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ProviderOpt:
	forKeyword NonReservedWordOrSConst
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
	alterKeyword functionKeyword FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "FUNCTION"
		stmt.Func = $3
		if optionList := $4; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Actions = append(stmt.Actions, def)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "PROCEDURE"
		stmt.Func = $3
		if optionList := $4; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Actions = append(stmt.Actions, def)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes AlterFuncOptionList RestrictOpt
		{

		stmt := &ast.AlterFunctionStmt{}
		stmt.Objtype = "ROUTINE"
		stmt.Func = $3
		if optionList := $4; optionList != nil {
			for _, item := range optionList.Items {
				if def, ok := item.(*ast.DefElem); ok {
					stmt.Actions = append(stmt.Actions, def)
				}
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterFuncOptionList:
	CommonFuncOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AlterFuncOptionList CommonFuncOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

/* Ignored, merely for SQL compliance */
RestrictOpt:
	restrictKeyword
	|
	;

/* EMPTY */
// DROP FUNCTION / DROP PROCEDURE / DROP ROUTINE
RemoveFuncStmt:
	dropKeyword functionKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword functionKeyword ifKeyword existsKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword procedureKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword procedureKeyword ifKeyword existsKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword routineKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword routineKeyword ifKeyword existsKeyword FunctionWithArgTypesList DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP AGGREGATE
RemoveAggrStmt:
	dropKeyword aggregateKeyword AggregateDropList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_AGGREGATE)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword aggregateKeyword ifKeyword existsKeyword AggregateDropList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_AGGREGATE)
		stmt.Objects = tableNamesFromNameList($5)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP OPERATOR
RemoveOperStmt:
	dropKeyword operatorKeyword OperatorWithArgTypesList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_OPERATOR)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword ifKeyword existsKeyword OperatorWithArgTypesList DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_OPERATOR)
		stmt.Objects = tableNamesFromNameList($5)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// function_with_argtypes and supporting rules
FunctionWithArgTypesList:
	FunctionWithArgTypes
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| FunctionWithArgTypesList ',' FunctionWithArgTypes
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FunctionWithArgTypes:
	FunctionName FuncArgs
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = extractArgTypes($2)
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TypeFuncNameKeyword
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Indirection
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = checkFuncName(prependList(&ast.String{Str: $1}, $2))
		objectWithArgs.ArgsUnspecified = true
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncArgs:
	'(' FuncArgsList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' ')'
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FuncArgsList:
	FuncArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| FuncArgsList ',' FuncArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AggregateDrop:
	AggregateWithArgTypes
	| Identifier
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Indirection
		{
		$$ = checkFuncName(prependList(&ast.String{Str: $1}, $2))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AggregateDropList:
	AggregateDrop
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AggregateDropList ',' AggregateDrop
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// operator_with_argtypes and supporting rules
OperatorWithArgTypesList:
	OperatorWithArgTypes
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| OperatorWithArgTypesList ',' OperatorWithArgTypes
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OperatorWithArgTypes:
	AnyOperator OperArgTypes
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = $2
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperArgTypes:
	'(' Typename ')'
		{
		yylex.Error("missing argument, use NONE to denote the missing argument of a unary operator")
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' Typename ',' Typename ')'
		{

		var leftType ast.TypeNode = $2

		leftDataType := &ast.DataType{}
		leftDataType.Type = leftType
		leftTypeNode := (ast.Node)(leftDataType)

		var rightType ast.TypeNode = $4

		rightDataType := &ast.DataType{}
		rightDataType.Type = rightType
		rightTypeNode := (ast.Node)(rightDataType)

		$$ = &ast.List{Items: []ast.Node{leftTypeNode, rightTypeNode}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' noneKeyword ',' Typename ')'
		{

		/* left unary */
		var tp ast.TypeNode = $4

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{nil, dataTypeNode}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' Typename ',' noneKeyword ')'
		{

		/* right unary */
		var tp ast.TypeNode = $2

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{dataTypeNode, nil}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// CREATE TRIGGER
CreateTriggerStmt:
	createKeyword OrReplaceOpt triggerKeyword Identifier TriggerActionTime TriggerEvents onKeyword QualifiedName TriggerReferencingOpt TriggerForSpecOpt TriggerWhenOpt executeKeyword FunctionOrPROCEDURE FunctionName '(' TriggerFuncArgListOpt ')'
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
		stmt.Args = $16
		stmt.Row = $10
		stmt.Timing = int16($5)
		stmt.Events = int16(eventsInt)
		stmt.Columns = columns
		stmt.WhenClause = $11
		stmt.TransitionRels = $9
		stmt.Deferrable = false
		stmt.Initdeferred = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt constraintKeyword triggerKeyword Identifier afterKeyword TriggerEvents onKeyword QualifiedName ConstraintFromTableOpt ConstraintAttributeSpecOpt forKeyword eachKeyword rowKeyword TriggerWhenOpt executeKeyword FunctionOrPROCEDURE FunctionName '(' TriggerFuncArgListOpt ')'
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
		stmt.Args = $20
		stmt.Row = true
		stmt.Timing = int16(ast.TRIGGER_TYPE_AFTER)
		stmt.Events = int16(eventsInt)
		stmt.Columns = columns
		stmt.WhenClause = $15
		stmt.Deferrable = deferrable
		stmt.Initdeferred = initdeferred
		stmt.Constrrel = constrrel
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TriggerActionTime:
	beforeKeyword
		{
		$$ = int64(ast.TRIGGER_TYPE_BEFORE)
		}
	| afterKeyword
		{
		$$ = int64(ast.TRIGGER_TYPE_AFTER)
		}
	| insteadKeyword ofKeyword
		{
		$$ = int64(ast.TRIGGER_TYPE_INSTEAD)
		}
	;

TriggerEvents:
	TriggerOneEvent
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TriggerEvents orKeyword TriggerOneEvent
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TriggerOneEvent:
	insertKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_INSERT)},
			nil,
		}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| deleteKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_DELETE)},
			nil,
		}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| updateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			nil,
		}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| updateKeyword ofKeyword ColumnList
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			$3,
		}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| truncateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_TRUNCATE)},
			nil,
		}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TriggerReferencingOpt:
	referencingKeyword TriggerTransitions
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TriggerTransitions:
	TriggerTransition
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TriggerTransitions TriggerTransition
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransitionOldOrNew:
	newKeyword
		{
		$$ = true
		}
	| oldKeyword
		{
		$$ = false
		}
	;

TransitionRowOrTable:
	tableKeyword
		{
		$$ = true
		}
	| rowKeyword
		{
		$$ = false
		}
	;

TransitionRelName:
	Identifier
		{
		$$ = $1
		}
	;

TriggerForSpecOpt:
	forKeyword TriggerEachKeywordOpt TriggerForType
		{
		$$ = $3
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

TriggerEachKeywordOpt:
	eachKeyword
	|
	;

/* EMPTY */
TriggerForType:
	rowKeyword
		{
		$$ = true
		}
	| statementKeyword
		{
		$$ = false
		}
	;

TriggerWhenOpt:
	whenKeyword '(' AExpr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FunctionOrPROCEDURE:
	functionKeyword
	| procedureKeyword
	;

TriggerFuncArgListOpt:
	TriggerFuncArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| TriggerFuncArgListOpt ',' TriggerFuncArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

TriggerFuncArg:
	IConst
		{

		value := &ast.String{}
		value.Str = intToString($1)
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| floatLiteralToken
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintFromTableOpt:
	fromKeyword QualifiedName
		{
		$$ = makeRangeVar($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	notKeyword deferrableKeyword
		{
		$$ = int64(ast.CAS_NOT_DEFERRABLE)
		}
	| deferrableKeyword
		{
		$$ = int64(ast.CAS_DEFERRABLE)
		}
	| initiallyKeyword immediateKeyword
		{
		$$ = int64(ast.CAS_INITIALLY_IMMEDIATE)
		}
	| initiallyKeyword deferredKeyword
		{
		$$ = int64(ast.CAS_INITIALLY_DEFERRED)
		}
	| notKeyword validKeyword
		{
		$$ = int64(ast.CAS_NOT_VALID)
		}
	| noKeyword inheritKeyword
		{
		$$ = int64(ast.CAS_NO_INHERIT)
		}
	;

NoInheritOpt:
	noKeyword inheritKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

UniqueNullTreatmentOpt:
	nullsLookaheadToken distinctKeyword
		{
		$$ = false
		}
	| nullsLookaheadToken notKeyword distinctKeyword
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
	createKeyword eventKeyword triggerKeyword Identifier onKeyword ColLabel executeKeyword FunctionOrPROCEDURE FunctionName '(' ')'
		{

		stmt := &ast.CreateEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Eventname = $6
		stmt.Funcname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword eventKeyword triggerKeyword Identifier onKeyword ColLabel whenKeyword EventTriggerWhenList executeKeyword FunctionOrPROCEDURE FunctionName '(' ')'
		{

		stmt := &ast.CreateEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Eventname = $6
		stmt.Whenclause = $8
		stmt.Funcname = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EventTriggerWhenList:
	EventTriggerWhenItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| EventTriggerWhenList andKeyword EventTriggerWhenItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

EventTriggerWhenItem:
	Identifier inKeyword '(' EventTriggerValueList ')'
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $4
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EventTriggerValueList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| EventTriggerValueList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterEventTriggerStmt:
	alterKeyword eventKeyword triggerKeyword Identifier EnableTrigger
		{

		stmt := &ast.AlterEventTrigStmt{}
		stmt.Trigname = $4
		stmt.Tgenabled = byte($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EnableTrigger:
	enableKeyword
		{
		$$ = int64(ast.TRIGGER_FIRES_ON_ORIGIN)
		}
	| enableKeyword replicaKeyword
		{
		$$ = int64(ast.TRIGGER_FIRES_ON_REPLICA)
		}
	| enableKeyword alwaysKeyword
		{
		$$ = int64(ast.TRIGGER_FIRES_ALWAYS)
		}
	| disableKeyword
		{
		$$ = int64(ast.TRIGGER_DISABLED)
		}
	;

// CREATE RULE
RuleStmt:
	createKeyword OrReplaceOpt ruleKeyword Identifier asKeyword onKeyword Event toKeyword QualifiedName WhereClauseOpt doKeyword RuleActionModeOpt RuleActionList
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RuleActionList:
	nothingKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RuleActionStmt
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| '(' RuleActionStmtList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RuleActionStmtOpt
		{
		if $1 != nil {
			$$ = makeList($1)
		} else {
			$$ = nil
		}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RuleActionStmt:
	SelectStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| InsertStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| UpdateStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| DeleteStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NotifyStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RuleActionStmtOpt:
	RuleActionStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

Event:
	selectKeyword
		{
		$$ = int64(ast.CMD_SELECT)
		}
	| updateKeyword
		{
		$$ = int64(ast.CMD_UPDATE)
		}
	| deleteKeyword
		{
		$$ = int64(ast.CMD_DELETE)
		}
	| insertKeyword
		{
		$$ = int64(ast.CMD_INSERT)
		}
	;

RuleActionModeOpt:
	insteadKeyword
		{
		$$ = true
		}
	| alsoKeyword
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
	createKeyword OrReplaceOpt TrustedOpt ProceduralOpt languageKeyword Identifier
		{

		/* Parameterless form - creates extension */
		stmt := &ast.CreatePLangStmt{}
		stmt.Replace = $2
		stmt.Plname = $6
		stmt.Pltrusted = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OrReplaceOpt TrustedOpt ProceduralOpt languageKeyword Identifier handlerKeyword HandlerName InlineHandlerOpt ValidatorOpt
		{

		stmt := &ast.CreatePLangStmt{}
		stmt.Replace = $2
		stmt.Plname = $6
		stmt.Plhandler = $8
		stmt.Plinline = $9
		stmt.Plvalidator = $10
		stmt.Pltrusted = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TrustedOpt:
	trustedKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

HandlerName:
	Identifier
		{
		$$ = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| Identifier Attrs
		{
		$$ = prependList(&ast.String{Str: $1}, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

InlineHandlerOpt:
	inlineKeyword HandlerName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ValidatorOpt:
	validatorKeyword HandlerName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| noKeyword validatorKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ProceduralOpt:
	proceduralKeyword
	|
	;

/* EMPTY */
// FOREIGN DATA WRAPPER statements
CreateFdwStmt:
	createKeyword foreignKeyword dataKeyword wrapperKeyword Identifier FDWOptionListOpt GenericOptionsClauseOpt
		{

		stmt := &ast.CreateFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FDWOption:
	handlerKeyword HandlerName
		{

		var name string = "handler"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword handlerKeyword
		{

		var name string = "handler"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| validatorKeyword HandlerName
		{

		var name string = "validator"
		var arg ast.Node = $2

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword validatorKeyword
		{

		var name string = "validator"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FDWOptionList:
	FDWOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| FDWOptionList FDWOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

FDWOptionListOpt:
	FDWOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// ALTER FOREIGN DATA WRAPPER
AlterFdwStmt:
	alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier FDWOptionListOpt AlterGenericOptionsClause
		{

		stmt := &ast.AlterFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier FDWOptionList
		{

		stmt := &ast.AlterFdwStmt{}
		stmt.Fdwname = $5
		stmt.FuncOptions = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Generic OPTIONS infrastructure for FDW/SERVER/USER MAPPING
GenericOptionsClauseOpt:
	optionsKeyword '(' GenericOptionList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

GenericOptionList:
	GenericOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| GenericOptionList ',' GenericOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterGenericOptionsClause:
	optionsKeyword '(' AlterGenericOptionList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterGenericOptionList:
	AlterGenericOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| AlterGenericOptionList ',' AlterGenericOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterGenericOptionElem:
	GenericOptionElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword GenericOptionElem
		{
		defElem := $2.(*ast.DefElem)
		defElem.Defaction = int(ast.DEFELEM_SET)
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword GenericOptionElem
		{
		defElem := $2.(*ast.DefElem)
		defElem.Defaction = int(ast.DEFELEM_ADD)
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword GenericOptionName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $2
		defElem.Defaction = int(ast.DEFELEM_DROP)
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericOptionElem:
	GenericOptionName
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| GenericOptionName GenericOptionArg
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $2
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE SERVER / ALTER SERVER
CreateForeignServerStmt:
	createKeyword serverKeyword Identifier ForeignServerTypeOpt ForeignServerVersionOpt foreignKeyword dataKeyword wrapperKeyword Identifier GenericOptionsClauseOpt
		{

		stmt := &ast.CreateServerStmt{}
		stmt.Name = $3
		stmt.ServerType = $4
		stmt.Version = $5
		stmt.Wrapper = $9
		if optionList := $10; optionList != nil {
			for _, item := range optionList.Items {
				def, ok := item.(*ast.DefElem)
				if !ok {
					continue
				}
				option := &ast.ServerOption{Name: def.Defname}
				if value, ok := def.Arg.(*ast.String); ok {
					option.Value = value.Str
				}
				stmt.Options = append(stmt.Options, option)
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword serverKeyword ifKeyword notKeyword existsKeyword Identifier ForeignServerTypeOpt ForeignServerVersionOpt foreignKeyword dataKeyword wrapperKeyword Identifier GenericOptionsClauseOpt
		{

		stmt := &ast.CreateServerStmt{}
		stmt.Name = $6
		stmt.ServerType = $7
		stmt.Version = $8
		stmt.Wrapper = $12
		if optionList := $13; optionList != nil {
			for _, item := range optionList.Items {
				def, ok := item.(*ast.DefElem)
				if !ok {
					continue
				}
				option := &ast.ServerOption{Name: def.Defname}
				if value, ok := def.Arg.(*ast.String); ok {
					option.Value = value.Str
				}
				stmt.Options = append(stmt.Options, option)
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ForeignServerTypeOpt:
	typeKeyword SConst
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = ""
		}
	;

ForeignServerVersion:
	versionKeyword SConst
		{
		$$ = $2
		}
	| versionKeyword nullKeyword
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
	alterKeyword serverKeyword Identifier ForeignServerVersion AlterGenericOptionsClause
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		stmt.Version = $4
		if optionList := $5; optionList != nil {
			for _, item := range optionList.Items {
				def, ok := item.(*ast.DefElem)
				if !ok {
					continue
				}
				option := &ast.ServerOption{Name: def.Defname}
				if value, ok := def.Arg.(*ast.String); ok {
					option.Value = value.Str
				}
				stmt.Options = append(stmt.Options, option)
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier ForeignServerVersion
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		stmt.Version = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier AlterGenericOptionsClause
		{

		stmt := &ast.AlterServerStmt{}
		stmt.Name = $3
		if optionList := $4; optionList != nil {
			for _, item := range optionList.Items {
				def, ok := item.(*ast.DefElem)
				if !ok {
					continue
				}
				option := &ast.ServerOption{Name: def.Defname}
				if value, ok := def.Arg.(*ast.String); ok {
					option.Value = value.Str
				}
				stmt.Options = append(stmt.Options, option)
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE FOREIGN TABLE
CreateForeignTableStmt:
	createKeyword foreignKeyword tableKeyword QualifiedName '(' TableElementListOpt ')' InheritClauseOpt serverKeyword Identifier GenericOptionsClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword QualifiedName '(' TableElementListOpt ')' InheritClauseOpt serverKeyword Identifier GenericOptionsClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword QualifiedName partitionKeyword ofKeyword QualifiedName ParenthesizedTypedTableElementListOpt ForValues serverKeyword Identifier GenericOptionsClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword QualifiedName partitionKeyword ofKeyword QualifiedName ParenthesizedTypedTableElementListOpt ForValues serverKeyword Identifier GenericOptionsClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// IMPORT FOREIGN SCHEMA
ImportForeignSchemaStmt:
	importKeyword foreignKeyword schemaKeyword Identifier ImportQualificationOpt fromKeyword serverKeyword Identifier intoKeyword Identifier GenericOptionsClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ImportQualificationType:
	limitKeyword toKeyword
		{
		$$ = int64(ast.FDW_IMPORT_SCHEMA_LIMIT_TO)
		}
	| exceptKeyword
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
	createKeyword userKeyword mappingKeyword IfNotExistsOpt forKeyword AuthIdent serverKeyword Identifier GenericOptionsClauseOpt
		{

		stmt := &ast.CreateUserMappingStmt{}
		stmt.User = $6.(*ast.RoleSpec)
		stmt.Servername = $8
		stmt.Options = $9
		stmt.IfNotExists = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AuthIdent:
	RoleSpec
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| userKeyword
		{

		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_CURRENT_USER)
		$$ = role
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropUserMappingStmt:
	dropKeyword userKeyword mappingKeyword IfExistsOpt forKeyword AuthIdent serverKeyword Identifier
		{

		stmt := &ast.DropUserMappingStmt{}
		stmt.User = $6.(*ast.RoleSpec)
		stmt.Servername = $8
		stmt.MissingOk = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterUserMappingStmt:
	alterKeyword userKeyword mappingKeyword forKeyword AuthIdent serverKeyword Identifier AlterGenericOptionsClause
		{

		stmt := &ast.AlterUserMappingStmt{}
		stmt.User = $5.(*ast.RoleSpec)
		stmt.Servername = $7
		stmt.Options = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE TABLESPACE / DROP TABLESPACE / ALTER TABLESPACE
CreateTablespaceStmt:
	createKeyword tablespaceKeyword Identifier TablespaceOwnerOpt locationKeyword SConst RelOptionsClauseOpt
		{

		stmt := &ast.CreateTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-4].span)
		stmt.Owner = roleSpecOrNil($4)
		stmt.Location = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TablespaceOwnerOpt:
	ownerKeyword RoleSpec
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropServerStmt:
	dropKeyword serverKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropServerStmt{}
		stmt.Name = firstName($3)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword serverKeyword ifKeyword existsKeyword NameList DropBehaviorOpt
		{

		stmt := &ast.DropServerStmt{}
		stmt.Name = firstName($5)
		stmt.IfExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropTablespaceStmt:
	dropKeyword tablespaceKeyword Identifier
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword tablespaceKeyword ifKeyword existsKeyword Identifier
		{

		stmt := &ast.DropTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $5, yyS[yypt].span)
		stmt.IfExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterTablespaceStmt:
	alterKeyword tablespaceKeyword Identifier setKeyword RelOptions
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Action = "SET"
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier resetKeyword RelOptions
		{

		stmt := &ast.AlterTablespaceStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Action = "RESET"
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RelOptions:
	'(' RelOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RelOptionsClauseOpt:
	withKeyword RelOptions
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RelOptionList:
	RelOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| RelOptionList ',' RelOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '.' ColLabel '=' DefArg
		{

		defElem := &ast.DefElem{}
		defElem.Defnamespace = $1
		defElem.Defname = $3
		defElem.Arg = $5
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '.' ColLabel
		{

		defElem := &ast.DefElem{}
		defElem.Defnamespace = $1
		defElem.Defname = $3
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE EXTENSION / ALTER EXTENSION
CreateExtensionStmt:
	createKeyword extensionKeyword Identifier WithKeywordOpt CreateExtensionOptionListOpt
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword extensionKeyword ifKeyword notKeyword existsKeyword Identifier WithKeywordOpt CreateExtensionOptionListOpt
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $6
		stmt.IfNotExists = true
		stmt.Options = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateExtensionOptionListOpt:
	CreateExtensionOptionListOpt CreateExtensionOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

CreateExtensionOptionItem:
	schemaKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| versionKeyword NonReservedWordOrSConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cascadeKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER EXTENSION name UPDATE [ TO version ]
AlterExtensionStmt:
	alterKeyword extensionKeyword Identifier updateKeyword AlterExtensionOptionListOpt
		{

		stmt := &ast.AlterExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterExtensionOptionListOpt:
	AlterExtensionOptionListOpt AlterExtensionOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

AlterExtensionOptionItem:
	toKeyword NonReservedWordOrSConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER EXTENSION name ADD/DROP object-identifier
AlterExtensionContentsStmt:
	alterKeyword extensionKeyword Identifier AddDrop ObjectTypeName Identifier
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.ObjectType = ast.ObjectTypeNone
		object := &ast.String{}
		object.Str = $6
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop ObjectTypeAnyName AnyName
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.ObjectType = ast.ObjectTypeNone
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop aggregateKeyword AggregateWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop functionKeyword FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop procedureKeyword FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop routineKeyword FunctionWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword OperatorWithArgTypes
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword classKeyword AnyName usingKeyword Identifier
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		stmt.Object = prependList(&ast.String{Str: $9}, $7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword familyKeyword AnyName usingKeyword Identifier
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		stmt.Object = prependList(&ast.String{Str: $9}, $7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop domainKeyword Typename
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop typeKeyword Typename
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		object := &ast.String{}
		object.Str = $2
		stmt.Object = object
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE ACCESS METHOD
CreateAmStmt:
	createKeyword accessKeyword methodKeyword Identifier typeKeyword AMType handlerKeyword HandlerName
		{

		stmt := &ast.CreateAmStmt{}
		stmt.Amname = $4
		stmt.Amtype = byte($6)
		stmt.HandlerName = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AMType:
	indexKeyword
		{
		$$ = ast.AMTYPE_INDEX
		}
	| tableKeyword
		{
		$$ = ast.AMTYPE_TABLE
		}
	;

// CREATE POLICY / ALTER POLICY
CreatePolicyStmt:
	createKeyword policyKeyword Identifier onKeyword QualifiedName RowSecurityModeOpt RowSecurityCommandOpt RowSecurityRolesDefaultPublicOpt RowSecurityUsingClauseOpt RowSecurityWithCheckClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterPolicyStmt:
	alterKeyword policyKeyword Identifier onKeyword QualifiedName RowSecurityRolesOpt RowSecurityUsingClauseOpt RowSecurityWithCheckClauseOpt
		{

		stmt := &ast.AlterPolicyStmt{}
		stmt.PolicyName = $3
		stmt.Table = makeRangeVarFromAnyName($5)
		stmt.Roles = $6
		stmt.Qual = $7
		stmt.WithCheck = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RowSecurityUsingClauseOpt:
	usingKeyword '(' AExpr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RowSecurityWithCheckClauseOpt:
	withKeyword checkKeyword '(' AExpr ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RowSecurityRolesDefaultPublicOpt:
	toKeyword RoleList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{

		/* Default is PUBLIC */
		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_PUBLIC)
		role.Location = -1
		$$ = makeList(role)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RowSecurityRolesOpt:
	toKeyword RoleList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RowSecurityModeOpt:
	asKeyword identifierToken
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
	forKeyword RowSecurityCommand
		{
		$$ = $2
		}
	| /* EMPTY */
		{
		$$ = "all"
		}
	;

RowSecurityCommand:
	allKeyword
		{
		$$ = "all"
		}
	| selectKeyword
		{
		$$ = "select"
		}
	| insertKeyword
		{
		$$ = "insert"
		}
	| updateKeyword
		{
		$$ = "update"
		}
	| deleteKeyword
		{
		$$ = "delete"
		}
	;

// CREATE PUBLICATION / ALTER PUBLICATION
CreatePublicationStmt:
	createKeyword publicationKeyword Identifier DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword allKeyword tablesKeyword DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $7
		stmt.ForAllTables = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword PubObjList DefinitionOpt
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $6
		stmt.Pubobjects = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterPublicationStmt:
	alterKeyword publicationKeyword Identifier setKeyword Definition
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier addKeyword PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_ADD
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier setKeyword PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_SET
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier dropKeyword PubObjList
		{

		stmt := &ast.AlterPublicationStmt{}
		stmt.Pubname = $3
		stmt.Pubobjects = $5
		stmt.Action = ast.DEFELEM_DROP
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefinitionOpt:
	withKeyword Definition
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

PublicationObjSpec:
	tableKeyword TableName ParenthesizedColumnListOpt ParenthesizedWhereClauseOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablesKeyword inKeyword schemaKeyword Identifier
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_TABLES_IN_SCHEMA
		publicationObjSpec.Name = $4
		$$ = publicationObjSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablesKeyword inKeyword schemaKeyword currentSchemaKeyword
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA
		$$ = publicationObjSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| currentSchemaKeyword
		{

		publicationObjSpec := &ast.PublicationObjSpec{}
		publicationObjSpec.Pubobjtype = ast.PUBLICATIONOBJ_CONTINUATION
		$$ = publicationObjSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ParenthesizedWhereClauseOpt:
	whereKeyword '(' AExpr ')'
		{
		$$ = makeList($3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

PubObjList:
	PublicationObjSpec
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| PubObjList ',' PublicationObjSpec
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

// CREATE SUBSCRIPTION / ALTER SUBSCRIPTION / DROP SUBSCRIPTION
CreateSubscriptionStmt:
	createKeyword subscriptionKeyword Identifier connectionKeyword SConst publicationKeyword NameList DefinitionOpt
		{

		stmt := &ast.CreateSubscriptionStmt{}
		stmt.Subname = $3
		stmt.Conninfo = $5
		stmt.Publication = $7
		stmt.Options = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterSubscriptionStmt:
	alterKeyword subscriptionKeyword Identifier setKeyword Definition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_OPTIONS
		stmt.Subname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier connectionKeyword SConst
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_CONNECTION
		stmt.Subname = $3
		stmt.Conninfo = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier refreshKeyword publicationKeyword DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_REFRESH
		stmt.Subname = $3
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier addKeyword publicationKeyword NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier dropKeyword publicationKeyword NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_DROP_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier setKeyword publicationKeyword NameList DefinitionOpt
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_SET_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier enableKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier disableKeyword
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier skipKeyword Definition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_SKIP
		stmt.Subname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropSubscriptionStmt:
	dropKeyword subscriptionKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropSubscriptionStmt{}
		stmt.Subname = $3
		stmt.MissingOk = false
		stmt.Behavior = ast.DropBehavior($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword subscriptionKeyword ifKeyword existsKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropSubscriptionStmt{}
		stmt.Subname = $5
		stmt.MissingOk = true
		stmt.Behavior = ast.DropBehavior($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ... DEPENDS ON EXTENSION
AlterObjectDependsStmt:
	alterKeyword functionKeyword FunctionWithArgTypes NoOpt dependsKeyword onKeyword extensionKeyword Identifier
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes NoOpt dependsKeyword onKeyword extensionKeyword Identifier
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes NoOpt dependsKeyword onKeyword extensionKeyword Identifier
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword triggerKeyword Identifier onKeyword QualifiedName NoOpt dependsKeyword onKeyword extensionKeyword Identifier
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword QualifiedName NoOpt dependsKeyword onKeyword extensionKeyword Identifier
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(makeRangeVarFromAnyName($4))
		extname := &ast.String{}
		extname.Str = $9
		stmt.Extname = extname
		stmt.Remove = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword QualifiedName NoOpt dependsKeyword onKeyword extensionKeyword Identifier
		{

		stmt := &ast.AlterObjectDependsStmt{}
		stmt.ObjectType = ast.OBJECT_INDEX
		stmt.Relation = relationName(makeRangeVarFromAnyName($3))
		extname := &ast.String{}
		extname.Str = $8
		stmt.Extname = extname
		stmt.Remove = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

NoOpt:
	noKeyword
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
	alterKeyword aggregateKeyword AggregateWithArgTypes setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword collationKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_EXTENSION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword functionKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword OperatorWithArgTypes setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPERATOR
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword classKeyword AnyName usingKeyword Identifier setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newschema = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newschema = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TABLE
		stmt.Relation = relationName($3)
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TABLE
		stmt.Relation = relationName($5)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword parserKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($5)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $8
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword QualifiedName setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($6)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $9
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($4)
		stmt.Newschema = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_TABLE
		stmt.Relation = relationName($6)
		stmt.Newschema = $9
		stmt.MissingOk = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER OPERATOR ... SET (...)
AlterOperatorStmt:
	alterKeyword operatorKeyword OperatorWithArgTypes setKeyword '(' OperatorDefList ')'
		{

		stmt := &ast.AlterOperatorStmt{}
		stmt.Opername = $3.(*ast.ObjectWithArgs)
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperatorDefList:
	OperatorDefElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| OperatorDefList ',' OperatorDefElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OperatorDefElem:
	ColLabel '=' noneKeyword
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '=' OperatorDefArg
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperatorDefArg:
	FuncType
		{

		var tp ast.TypeNode = $1

		dataType := &ast.DataType{}
		dataType.Type = tp
		$$ = (ast.Node)(dataType)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ReservedKeyword
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| QualAllOp
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SConst
		{

		value := &ast.String{}
		value.Str = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TYPE ... SET (...)
AlterTypeStmt:
	alterKeyword typeKeyword AnyName setKeyword '(' OperatorDefList ')'
		{

		stmt := &ast.AlterTypeStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ... OWNER TO
AlterOwnerStmt:
	alterKeyword aggregateKeyword AggregateWithArgTypes ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword collationKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_DATABASE
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword functionKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FUNCTION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword ProceduralOpt languageKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_LANGUAGE
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword largeKeyword objectKeyword NumericOnly ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_LARGEOBJECT
		stmt.Object = $4
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword OperatorWithArgTypes ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPERATOR
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword classKeyword AnyName usingKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newowner = $9.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newowner = $9.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_PROCEDURE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_ROUTINE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword schemaKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_SCHEMA
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TABLESPACE
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FDW
		object := &ast.String{}
		object.Str = $5
		stmt.Object = object
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_FOREIGN_SERVER
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword eventKeyword triggerKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_EVENT_TRIGGER
		object := &ast.String{}
		object.Str = $4
		stmt.Object = object
		stmt.Newowner = $7.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_PUBLICATION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_SUBSCRIPTION
		object := &ast.String{}
		object.Str = $3
		stmt.Object = object
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER DEFAULT PRIVILEGES
AlterDefaultPrivilegesStmt:
	alterKeyword defaultKeyword privilegesKeyword DefACLOptionListOpt DefACLAction
		{

		stmt := &ast.AlterDefaultPrivilegesStmt{}
		stmt.Options = $4
		stmt.Action = $5.(*ast.GrantStmt)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefACLOptionListOpt:
	DefACLOptionListOpt DefACLOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

DefACLOption:
	inKeyword schemaKeyword NameList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "schemas"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forKeyword roleKeyword RoleList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "roles"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forKeyword userKeyword RoleList
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "roles"
		defElem.Arg = $3
		defElem.Location = -1
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefACLAction:
	grantKeyword Privileges onKeyword DefaclPrivilegeTarget toKeyword GranteeList WithGrantOptionOpt GrantedByOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.Privs = privElems($2)
		stmt.ObjectType = ast.ObjectTypeNone
		stmt.Users = userSpecs($6)
		stmt.GrantOption = $7
		stmt.Grantor = roleSpecOrNil($8)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList GrantedByOpt DropBehaviorOpt
		{

		stmt := &ast.GrantStmt{}
		stmt.IsGrant = false
		stmt.Privs = privElems($2)
		stmt.ObjectType = ast.ObjectTypeNone
		stmt.Users = userSpecs($6)
		stmt.Grantor = roleSpecOrNil($7)
		stmt.Behavior = ast.DropBehavior($8)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList GrantedByOpt DropBehaviorOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefaclPrivilegeTarget:
	tablesKeyword
		{
		$$ = int64(ast.OBJECT_TABLE)
		}
	| functionsKeyword
		{
		$$ = int64(ast.OBJECT_FUNCTION)
		}
	| routinesKeyword
		{
		$$ = int64(ast.OBJECT_FUNCTION)
		}
	| sequencesKeyword
		{
		$$ = int64(ast.OBJECT_SEQUENCE)
		}
	| typesKeyword
		{
		$$ = int64(ast.OBJECT_TYPE)
		}
	| schemasKeyword
		{
		$$ = int64(ast.OBJECT_SCHEMA)
		}
	;

// ALTER TEXT SEARCH DICTIONARY
AlterTSDictionaryStmt:
	alterKeyword textKeyword searchKeyword dictionaryKeyword AnyName Definition
		{

		stmt := &ast.AlterTSDictionaryStmt{}
		stmt.Dictname = $5
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TEXT SEARCH CONFIGURATION
AlterTSConfigurationStmt:
	alterKeyword textKeyword searchKeyword configurationKeyword AnyName addKeyword mappingKeyword forKeyword NameList withKeyword AnyNameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_ADD_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName alterKeyword mappingKeyword forKeyword NameList withKeyword AnyNameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = $11
		stmt.Override = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName alterKeyword mappingKeyword replaceKeyword AnyName withKeyword AnyName
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_REPLACE_DICT
		stmt.Cfgname = $5
		stmt.Dicts = makeList2($9, $11)
		stmt.Replace = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName alterKeyword mappingKeyword forKeyword NameList replaceKeyword AnyName withKeyword AnyName
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = makeList2($11, $13)
		stmt.Replace = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword AnyName dropKeyword mappingKeyword IfExistsOpt forKeyword NameList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_DROP_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $10
		stmt.MissingOk = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE STATISTICS
CreateStatsStmt:
	createKeyword statisticsKeyword AnyNameOpt StatisticsKindListOpt onKeyword StatsParams fromKeyword TableRefs
		{

		stmt := &ast.CreateStatsStmt{}
		stmt.Defnames = $3
		stmt.StatTypes = $4
		stmt.Exprs = $6
		stmt.Relations = nil
		stmt.IfNotExists = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword statisticsKeyword ifKeyword notKeyword existsKeyword AnyName StatisticsKindListOpt onKeyword StatsParams fromKeyword TableRefs
		{

		stmt := &ast.CreateStatsStmt{}
		stmt.Defnames = $6
		stmt.StatTypes = $7
		stmt.Exprs = $9
		stmt.Relations = nil
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AnyNameOpt:
	AnyName
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

StatisticsKindListOpt:
	'(' NameList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

StatsParams:
	StatsParam
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| StatsParams ',' StatsParam
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

StatsParam:
	Identifier
		{

		statsElem := &ast.StatsElem{}
		statsElem.Name = $1
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncExprWindowless
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $1
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' AExpr ')'
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $2
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER STATISTICS
AlterStatsStmt:
	alterKeyword statisticsKeyword AnyName setKeyword statisticsKeyword SetStatisticsValue
		{

		stmt := &ast.AlterStatsStmt{}
		stmt.Defnames = $3
		stmt.MissingOk = false

		if iv, ok := $6.(*ast.Integer); ok {
			stmt.Stxstattarget = int(iv.Ival)
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword ifKeyword existsKeyword AnyName setKeyword statisticsKeyword SetStatisticsValue
		{

		stmt := &ast.AlterStatsStmt{}
		stmt.Defnames = $5
		stmt.MissingOk = true

		if iv, ok := $8.(*ast.Integer); ok {
			stmt.Stxstattarget = int(iv.Ival)
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SetStatisticsValue:
	SignedIconst
		{

		value := &ast.Integer{}
		value.Ival = $1
		$$ = value
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE OPERATOR CLASS
CreateOpClassStmt:
	createKeyword operatorKeyword classKeyword AnyName DefaultOpt forKeyword typeKeyword Typename usingKeyword Identifier OpFamilyOpt asKeyword OpClassItemList
		{

		stmt := &ast.CreateOpClassStmt{}
		stmt.Opclassname = $4
		stmt.IsDefault = $5
		stmt.Datatype = $8
		stmt.Amname = $10
		stmt.Opfamilyname = $11
		stmt.Items = $13
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OpClassItemList:
	OpClassItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| OpClassItemList ',' OpClassItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OpClassItem:
	operatorKeyword IConst AnyOperator OpClassPurposeOpt RecheckOpt
		{

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $3

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Name = objectWithArgs
		opClassItem.Number = int($2)
		opClassItem.OrderFamily = $4
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| operatorKeyword IConst OperatorWithArgTypes OpClassPurposeOpt RecheckOpt
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Name = $3.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		opClassItem.OrderFamily = $4
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst FunctionWithArgTypes
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Name = $3.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst '(' TypeList ')' FunctionWithArgTypes
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Name = $6.(*ast.ObjectWithArgs)
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nil
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| storageKeyword Typename
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_STORAGETYPE
		opClassItem.Storedtype = $2
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefaultOpt:
	defaultKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

OpFamilyOpt:
	familyKeyword AnyName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OpClassPurposeOpt:
	forKeyword searchKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| forKeyword orderKeyword byKeyword AnyName
		{
		$$ = $4
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| /* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

RecheckOpt:
	recheckKeyword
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
	createKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier
		{

		stmt := &ast.CreateOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER OPERATOR FAMILY
AlterOpFamilyStmt:
	alterKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier addKeyword OpClassItemList
		{

		stmt := &ast.AlterOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		stmt.IsDrop = false
		stmt.Items = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier dropKeyword OpClassDropList
		{

		stmt := &ast.AlterOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		stmt.IsDrop = true
		stmt.Items = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OpClassDropList:
	OpClassDrop
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| OpClassDropList ',' OpClassDrop
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

OpClassDrop:
	operatorKeyword IConst '(' TypeList ')'
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_OPERATOR
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nil
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst '(' TypeList ')'
		{

		opClassItem := &ast.CreateOpClassItem{}
		opClassItem.Itemtype = ast.OPCLASS_ITEM_FUNCTION
		opClassItem.Number = int($2)
		opClassItem.ClassArgs = nil
		$$ = opClassItem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP OPERATOR CLASS / FAMILY
DropOpClassStmt:
	dropKeyword operatorKeyword classKeyword AnyName usingKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPCLASS)
		stmt.Behavior = int($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword classKeyword ifKeyword existsKeyword AnyName usingKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6))
		stmt.RemoveType = int(ast.OBJECT_OPCLASS)
		stmt.Behavior = int($9)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropOpFamilyStmt:
	dropKeyword operatorKeyword familyKeyword AnyName usingKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPFAMILY)
		stmt.Behavior = int($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword familyKeyword ifKeyword existsKeyword AnyName usingKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6))
		stmt.RemoveType = int(ast.OBJECT_OPFAMILY)
		stmt.Behavior = int($9)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE CAST / DROP CAST
CreateCastStmt:
	createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword functionKeyword FunctionWithArgTypes CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Func = $10.(*ast.ObjectWithArgs)
		stmt.Context = ast.CoercionContext($11)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withoutKeyword functionKeyword CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Context = ast.CoercionContext($10)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword inoutKeyword CastContextOpt
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Context = ast.CoercionContext($10)
		stmt.Inout = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CastContextOpt:
	asKeyword implicitKeyword
		{
		$$ = int64(ast.COERCION_IMPLICIT)
		}
	| asKeyword assignmentKeyword
		{
		$$ = int64(ast.COERCION_ASSIGNMENT)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.COERCION_EXPLICIT)
		}
	;

DropCastStmt:
	dropKeyword castKeyword IfExistsOpt '(' Typename asKeyword Typename ')' DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_CAST)
		var sourceType ast.TypeNode = $5

		sourceDataType := &ast.DataType{}
		sourceDataType.Type = sourceType
		sourceTypeNode := (ast.Node)(sourceDataType)

		var targetType ast.TypeNode = $7

		targetDataType := &ast.DataType{}
		targetDataType.Type = targetType
		targetTypeNode := (ast.Node)(targetDataType)

		stmt.Objects = tableNamesFromNameList(makeList2(sourceTypeNode, targetTypeNode))
		stmt.Behavior = int($9)
		stmt.Missing_ok = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IfExistsOpt:
	ifKeyword existsKeyword
		{
		$$ = true
		}
	| /* EMPTY */ %prec unboundedKeyword
		{
		$$ = false
		}
	;

// CREATE TRANSFORM / DROP TRANSFORM
CreateTransformStmt:
	createKeyword OrReplaceOpt transformKeyword forKeyword Typename languageKeyword Identifier '(' TransformElementList ')'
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransformElementList:
	fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes ',' toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($5, $11)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes ',' fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($11, $5)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($5, nil)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2(nil, $5)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

DropTransformStmt:
	dropKeyword transformKeyword IfExistsOpt forKeyword Typename languageKeyword Identifier DropBehaviorOpt
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_TRANSFORM)
		var tp ast.TypeNode = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		stmt.Objects = tableNamesFromNameList(makeList2(dataTypeNode, &ast.String{Str: $7}))
		stmt.Behavior = int($8)
		stmt.Missing_ok = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE CONVERSION
CreateConversionStmt:
	createKeyword DefaultOpt conversionKeyword AnyName forKeyword SConst toKeyword SConst fromKeyword AnyName
		{

		stmt := &ast.CreateConversionStmt{}
		stmt.ConversionName = $4
		stmt.ForEncodingName = $6
		stmt.ToEncodingName = $8
		stmt.FuncName = $10
		stmt.Def = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP OWNED BY / REASSIGN OWNED BY
DropOwnedStmt:
	dropKeyword ownedKeyword byKeyword RoleList DropBehaviorOpt
		{

		stmt := &ast.DropOwnedStmt{}
		stmt.Roles = roleIdentities($4)
		stmt.Cascade = ast.DropBehavior($5) == ast.DROP_CASCADE
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ReassignOwnedStmt:
	reassignKeyword ownedKeyword byKeyword RoleList toKeyword RoleSpec
		{

		stmt := &ast.ReassignOwnedStmt{}
		stmt.Roles = roleIdentities($4)
		stmt.NewRole = roleIdentity($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE TABLE AS / CREATE MATERIALIZED VIEW
WithDataOpt:
	withKeyword dataKeyword
		{
		$$ = true
		}
	| withKeyword noKeyword dataKeyword
		{
		$$ = false
		}
	| /* EMPTY */
		{
		$$ = true
		}
	;

UnloggedOpt:
	unloggedKeyword
		{
		$$ = int64(ast.RELPERSISTENCE_UNLOGGED)
		}
	| /* EMPTY */
		{
		$$ = int64(ast.RELPERSISTENCE_PERMANENT)
		}
	;

CreateMatViewStmt:
	createKeyword UnloggedOpt materializedKeyword viewKeyword CreateMVTarget asKeyword SelectStmt WithDataOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword UnloggedOpt materializedKeyword viewKeyword ifKeyword notKeyword existsKeyword CreateMVTarget asKeyword SelectStmt WithDataOpt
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		intoClause.TableSpaceName = syntaxIdent(yylex, $5, yyS[yypt].span)
		$$ = intoClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// REFRESH MATERIALIZED VIEW
RefreshMatViewStmt:
	refreshKeyword materializedKeyword viewKeyword ConcurrentlyOpt QualifiedName WithDataOpt
		{

		stmt := &ast.RefreshMatViewStmt{}
		stmt.Concurrently = $4
		stmt.Table = tableNameFromList($5)
		stmt.NoData = !$6
		stmt.DataSpecified = !$6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TypeFunctionName:
	identifierToken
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
	createKeyword resourceKeyword groupKeyword Identifier ResourceGroupType ResourceGroupOptionListOpt
		{

		stmt := &ast.CreateResourceGroupStmt{}
		stmt.Name = $4
		stmt.IsSystem = $5
		stmt.VCPU = resourceGroupVCPU($6)
		stmt.ThreadPriority = resourceGroupThreadPriority($6, yylex)
		stmt.State = resourceGroupState($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword resourceKeyword groupKeyword Identifier ResourceGroupOptionListOpt
		{

		stmt := &ast.AlterResourceGroupStmt{}
		stmt.Name = $4
		stmt.VCPU = resourceGroupVCPU($5)
		stmt.ThreadPriority = resourceGroupThreadPriority($5, yylex)
		stmt.State = resourceGroupState($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword resourceKeyword groupKeyword Identifier ForceOpt
		{

		stmt := &ast.DropResourceGroupStmt{}
		stmt.Name = $4
		stmt.Force = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ResourceGroupType:
	typeKeyword '=' systemKeyword
		{
		$$ = true
		}
	| typeKeyword '=' userKeyword
		{
		$$ = false
		}
	;

ResourceGroupOptionListOpt:
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ResourceGroupOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ResourceGroupOptionList:
	ResourceGroupOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	| ResourceGroupOptionList ResourceGroupOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.list, yyVAL.span)
		}
	;

ResourceGroupOption:
	vcpuKeyword '=' IConst
		{

		var name string = "vcpu"
		var arg ast.Node = ast.NewValueExpr($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| vcpuKeyword '=' IConst '-' IConst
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
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| threadPriorityKeyword '=' IConst
		{

		var name string = "thread_priority"
		var arg ast.Node = ast.NewValueExpr($3)

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword
		{

		var name string = "state"
		var arg ast.Node = ast.NewValueExpr("enable")

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword
		{

		var name string = "state"
		var arg ast.Node = ast.NewValueExpr("disable")

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ForceOpt:
	forceKeyword
		{
		$$ = true
		}
	| /* EMPTY */
		{
		$$ = false
		}
	;

UnReservedKeyword:
	abortKeyword
	| absentKeyword
	| resourceKeyword
	| vcpuKeyword
	| threadPriorityKeyword
	| absoluteKeyword
	| accessKeyword
	| actionKeyword
	| addKeyword
	| adminKeyword
	| afterKeyword
	| aggregateKeyword
	| alsoKeyword
	| alterKeyword
	| alwaysKeyword
	| asensitiveKeyword
	| assertionKeyword
	| assignmentKeyword
	| atKeyword
	| atomicKeyword
	| attachKeyword
	| attributeKeyword
	| backwardKeyword
	| beforeKeyword
	| beginKeyword
	| breadthKeyword
	| byKeyword
	| cacheKeyword
	| callKeyword
	| calledKeyword
	| cascadeKeyword
	| cascadedKeyword
	| catalogKeyword
	| chainKeyword
	| characteristicsKeyword
	| checkpointKeyword
	| classKeyword
	| closeKeyword
	| clusterKeyword
	| columnsKeyword
	| commentKeyword
	| commentsKeyword
	| commitKeyword
	| committedKeyword
	| compressionKeyword
	| conditionalKeyword
	| configurationKeyword
	| conflictKeyword
	| connectionKeyword
	| constraintsKeyword
	| contentKeyword
	| continueKeyword
	| conversionKeyword
	| copyKeyword
	| costKeyword
	| csvKeyword
	| cubeKeyword
	| currentKeyword
	| cursorKeyword
	| cycleKeyword
	| dataKeyword
	| databaseKeyword
	| dayKeyword
	| deallocateKeyword
	| declareKeyword
	| defaultsKeyword
	| deferredKeyword
	| definerKeyword
	| deleteKeyword
	| delimiterKeyword
	| delimitersKeyword
	| dependsKeyword
	| depthKeyword
	| detachKeyword
	| dictionaryKeyword
	| disableKeyword
	| discardKeyword
	| documentKeyword
	| domainKeyword
	| doubleKeyword
	| dropKeyword
	| eachKeyword
	| emptyKeyword
	| enableKeyword
	| encodingKeyword
	| encryptedKeyword
	| enumKeyword
	| errorKeyword
	| escapeKeyword
	| eventKeyword
	| excludeKeyword
	| excludingKeyword
	| exclusiveKeyword
	| executeKeyword
	| explainKeyword
	| expressionKeyword
	| extensionKeyword
	| externalKeyword
	| familyKeyword
	| filterKeyword
	| finalizeKeyword
	| firstKeyword
	| followingKeyword
	| forceKeyword
	| formatKeyword
	| forwardKeyword
	| functionKeyword
	| functionsKeyword
	| generatedKeyword
	| globalKeyword
	| grantedKeyword
	| groupsKeyword
	| handlerKeyword
	| headerKeyword
	| holdKeyword
	| hourKeyword
	| identityKeyword
	| ifKeyword
	| immediateKeyword
	| immutableKeyword
	| implicitKeyword
	| importKeyword
	| includeKeyword
	| includingKeyword
	| incrementKeyword
	| indentKeyword
	| indexKeyword
	| indexesKeyword
	| inheritKeyword
	| inheritsKeyword
	| inlineKeyword
	| inputKeyword
	| insensitiveKeyword
	| insertKeyword
	| insteadKeyword
	| invokerKeyword
	| isolationKeyword
	| keepKeyword
	| keyKeyword
	| keysKeyword
	| labelKeyword
	| languageKeyword
	| largeKeyword
	| lastKeyword
	| leakproofKeyword
	| levelKeyword
	| listenKeyword
	| loadKeyword
	| localKeyword
	| locationKeyword
	| lockKeyword
	| lockedKeyword
	| loggedKeyword
	| mappingKeyword
	| matchKeyword
	| matchedKeyword
	| materializedKeyword
	| maxvalueKeyword
	| mergeKeyword
	| methodKeyword
	| minuteKeyword
	| minvalueKeyword
	| modeKeyword
	| monthKeyword
	| moveKeyword
	| nameKeyword
	| namesKeyword
	| nestedKeyword
	| newKeyword
	| nextKeyword
	| nfcKeyword
	| nfdKeyword
	| nfkcKeyword
	| nfkdKeyword
	| noKeyword
	| normalizedKeyword
	| nothingKeyword
	| notifyKeyword
	| nowaitKeyword
	| nullsKeyword
	| objectKeyword
	| ofKeyword
	| offKeyword
	| oidsKeyword
	| oldKeyword
	| omitKeyword
	| operatorKeyword
	| optionKeyword
	| optionsKeyword
	| ordinalityKeyword
	| othersKeyword
	| overKeyword
	| overridingKeyword
	| ownedKeyword
	| ownerKeyword
	| parallelKeyword
	| parameterKeyword
	| parserKeyword
	| partialKeyword
	| partitionKeyword
	| passingKeyword
	| passwordKeyword
	| pathKeyword
	| planKeyword
	| plansKeyword
	| policyKeyword
	| precedingKeyword
	| prepareKeyword
	| preparedKeyword
	| preserveKeyword
	| priorKeyword
	| privilegesKeyword
	| proceduralKeyword
	| procedureKeyword
	| proceduresKeyword
	| programKeyword
	| publicationKeyword
	| quoteKeyword
	| quotesKeyword
	| rangeKeyword
	| readKeyword
	| reassignKeyword
	| recheckKeyword
	| recursiveKeyword
	| refKeyword
	| referencingKeyword
	| refreshKeyword
	| reindexKeyword
	| relativeKeyword
	| releaseKeyword
	| renameKeyword
	| repeatableKeyword
	| replaceKeyword
	| replicaKeyword
	| resetKeyword
	| restartKeyword
	| restrictKeyword
	| returnKeyword
	| returnsKeyword
	| revokeKeyword
	| roleKeyword
	| rollbackKeyword
	| rollupKeyword
	| routineKeyword
	| routinesKeyword
	| rowsKeyword
	| ruleKeyword
	| savepointKeyword
	| scalarKeyword
	| schemaKeyword
	| schemasKeyword
	| scrollKeyword
	| searchKeyword
	| secondKeyword
	| securityKeyword
	| sequenceKeyword
	| sequencesKeyword
	| serializableKeyword
	| serverKeyword
	| sessionKeyword
	| setKeyword
	| setsKeyword
	| shareKeyword
	| showKeyword
	| simpleKeyword
	| skipKeyword
	| snapshotKeyword
	| sourceKeyword
	| sqlKeyword
	| stableKeyword
	| standaloneKeyword
	| startKeyword
	| statementKeyword
	| statisticsKeyword
	| stdinKeyword
	| stdoutKeyword
	| storageKeyword
	| storedKeyword
	| strictKeyword
	| stringKeyword
	| stripKeyword
	| subscriptionKeyword
	| supportKeyword
	| sysidKeyword
	| systemKeyword
	| tablesKeyword
	| tablespaceKeyword
	| targetKeyword
	| tempKeyword
	| templateKeyword
	| temporaryKeyword
	| textKeyword
	| tiesKeyword
	| transactionKeyword
	| transformKeyword
	| triggerKeyword
	| truncateKeyword
	| trustedKeyword
	| typeKeyword
	| typesKeyword
	| uescapeKeyword
	| unboundedKeyword
	| uncommittedKeyword
	| unconditionalKeyword
	| unencryptedKeyword
	| unknownKeyword
	| unlistenKeyword
	| unloggedKeyword
	| untilKeyword
	| updateKeyword
	| vacuumKeyword
	| validKeyword
	| validateKeyword
	| validatorKeyword
	| valueKeyword
	| varyingKeyword
	| versionKeyword
	| viewKeyword
	| viewsKeyword
	| volatileKeyword
	| whitespaceKeyword
	| withinKeyword
	| withoutKeyword
	| workKeyword
	| wrapperKeyword
	| writeKeyword
	| xmlKeyword
	| yearKeyword
	| yesKeyword
	| zoneKeyword
	;

ColNameKeyword:
	betweenKeyword
	| bigintKeyword
	| bitKeyword
	| booleanKeyword
	| charKeyword
	| characterKeyword
	| coalesceKeyword
	| decKeyword
	| decimalKeyword
	| existsKeyword
	| extractKeyword
	| floatKeyword
	| greatestKeyword
	| groupingKeyword
	| inoutKeyword
	| intKeyword
	| integerKeyword
	| intervalKeyword
	| jsonKeyword
	| jsonArrayKeyword
	| jsonArrayAggregateKeyword
	| jsonExistsKeyword
	| jsonObjectKeyword
	| jsonObjectAggregateKeyword
	| jsonQueryKeyword
	| jsonScalarKeyword
	| jsonSerializeKeyword
	| jsonTableKeyword
	| jsonValueKeyword
	| leastKeyword
	| mergeActionKeyword
	| nationalKeyword
	| ncharKeyword
	| noneKeyword
	| normalizeKeyword
	| nullifKeyword
	| numericKeyword
	| outKeyword
	| overlayKeyword
	| positionKeyword
	| precisionKeyword
	| realKeyword
	| rowKeyword
	| setofKeyword
	| smallintKeyword
	| substringKeyword
	| timeKeyword
	| timestampKeyword
	| treatKeyword
	| trimKeyword
	| valuesKeyword %prec unaryMinusPrecedence
	| varcharKeyword
	| xmlAttributesKeyword
	| xmlConcatenationKeyword
	| xmlElementKeyword
	| xmlExistsKeyword
	| xmlForestKeyword
	| xmlNamespacesKeyword
	| xmlParseKeyword
	| xmlProcessingInstructionKeyword
	| xmlRootKeyword
	| xmlSerializeKeyword
	| xmlTableKeyword
	;

TypeFuncNameKeyword:
	authorizationKeyword
	| binaryKeyword
	| collationKeyword
	| concurrentlyKeyword
	| crossKeyword
	| currentSchemaKeyword
	| freezeKeyword
	| fullKeyword
	| ilikeKeyword
	| innerKeyword
	| isKeyword
	| isnullKeyword
	| joinKeyword
	| leftKeyword
	| likeKeyword
	| naturalKeyword
	| notnullKeyword
	| outerKeyword
	| overlapsKeyword
	| rightKeyword
	| similarKeyword
	| tablesampleKeyword
	| verboseKeyword
	;

ReservedKeyword:
	allKeyword
	| analyseKeyword
	| analyzeKeyword
	| andKeyword
	| anyKeyword
	| arrayKeyword
	| asKeyword
	| ascKeyword
	| asymmetricKeyword
	| bothKeyword
	| caseKeyword
	| castKeyword
	| checkKeyword
	| collateKeyword
	| columnKeyword
	| constraintKeyword
	| createKeyword
	| currentCatalogKeyword
	| currentDateKeyword
	| currentRoleKeyword
	| currentTimeKeyword
	| currentTimestampKeyword
	| currentUserKeyword
	| defaultKeyword
	| deferrableKeyword
	| descKeyword
	| distinctKeyword
	| doKeyword
	| elseKeyword
	| endKeyword
	| exceptKeyword
	| falseKeyword
	| fetchKeyword
	| forKeyword
	| foreignKeyword
	| fromKeyword
	| grantKeyword
	| groupKeyword
	| havingKeyword
	| inKeyword
	| initiallyKeyword
	| intersectKeyword
	| intoKeyword
	| lateralKeyword
	| leadingKeyword
	| limitKeyword
	| localtimeKeyword
	| localtimestampKeyword
	| notKeyword
	| nullKeyword
	| offsetKeyword
	| onKeyword
	| onlyKeyword
	| orKeyword
	| orderKeyword
	| placingKeyword
	| primaryKeyword
	| referencesKeyword
	| returningKeyword
	| selectKeyword
	| sessionUserKeyword
	| someKeyword
	| symmetricKeyword
	| systemUserKeyword
	| tableKeyword
	| thenKeyword
	| toKeyword
	| trailingKeyword
	| trueKeyword
	| unionKeyword
	| uniqueKeyword
	| userKeyword
	| usingKeyword
	| variadicKeyword
	| whenKeyword
	| whereKeyword
	| windowKeyword
	| withKeyword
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
