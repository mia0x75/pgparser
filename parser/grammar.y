// PostgreSQL grammar for Go.
// This grammar is compatible with goyacc (golang.org/x/tools/cmd/goyacc).
//
// Regenerate from the module root with goyacc v0.52.0 and yaccspan:
//   go generate ./parser

%{
package parser

import (
	"fmt"
	"strconv"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/opcode"
)
%}

// Semantic values
%union {
	// Shared values.
	span                     loc.Span
	text                     string
	expr               ast.ExprNode
	exprList              []ast.ExprNode
	selectItemList              []*ast.SelectItem
	stmtList               []ast.StmtNode

	// Dialect-specific values.
	assignmentList              []*ast.Assignment
	columnOptionList            []*ast.ColumnOption
	commonTableExprList   []ast.CTENode
	typeName                *ast.SyntaxTypeName
	typeNameList               []ast.TypeNode
	arrayBoundList              []pkast.ArrayBound
	groupClause              *GroupClause
	importQualification      *importQualification
	int64Value             int64
	joinQualification        *joinQualification
	keyAction                *KeyAction
	keyActions               *KeyActions
	nodeList                     *ast.List
	node                     ast.Node
	optText             *string
	partitionBound           *ast.PartitionBoundSpec
	partitionSpec   *ast.PartitionSpec
	queryLimitParts              *SelectLimit
	sourceAlias              *sourceAlias
	tableSourceList             []ast.ResultSetNode
	frameExtent              ast.FrameExtent
	frameBound         *ast.FrameBound
	frameExclusion     pkast.WindowFrameExclusion
	// Keep byte-sized flags together to avoid padding every stack entry.
	flag                  bool
	joinType                 pkast.JoinType
}

// Start symbol
%start Start

// Literals
%token <int64Value> integerLiteralToken                        57352
%token <int64Value> parameterToken                             57353
%token <text> bitLiteralToken                            57349
%token <text> floatLiteralToken                          57347
%token <text> hexLiteralToken                            57350
%token <text> identifierToken                            57346
%token <text> stringLiteralToken                         57348

// Operators and Punctuation

// Literal and operator tokens
%token assignmentToken                            57356
%token greaterEqualToken                          57359
%token lessEqualToken                             57358
%token namedArgumentArrowToken                    57357
%token notEqualToken                              57360
%token rangeDotsToken                             57355
%token typeCastToken                              57354
%token <text> operatorToken                              57351

// Reserved Keywords
%token <text> allKeyword                                 57378 /* "ALL" */
%token <text> analyseKeyword                             57382 /* "ANALYSE" */
%token <text> analyzeKeyword                             57383 /* "ANALYZE" */
%token <text> andKeyword                                 57384 /* "AND" */
%token <text> anyKeyword                                 57385 /* "ANY" */
%token <text> arrayKeyword                               57386 /* "ARRAY" */
%token <text> asKeyword                                  57387 /* "AS" */
%token <text> ascKeyword                                 57388 /* "ASC" */
%token <text> asymmetricKeyword                          57392 /* "ASYMMETRIC" */
%token <text> bothKeyword                                57406 /* "BOTH" */
%token <text> caseKeyword                                57414 /* "CASE" */
%token <text> castKeyword                                57415 /* "CAST" */
%token <text> checkKeyword                               57421 /* "CHECK" */
%token <text> collateKeyword                             57427 /* "COLLATE" */
%token <text> columnKeyword                              57429 /* "COLUMN" */
%token <text> constraintKeyword                          57441 /* "CONSTRAINT" */
%token <text> createKeyword                              57448 /* "CREATE" */
%token <text> currentCatalogKeyword                      57453 /* "CURRENT_CATALOG" */
%token <text> currentDateKeyword                         57454 /* "CURRENT_DATE" */
%token <text> currentRoleKeyword                         57455 /* "CURRENT_ROLE" */
%token <text> currentTimeKeyword                         57457 /* "CURRENT_TIME" */
%token <text> currentTimestampKeyword                    57458 /* "CURRENT_TIMESTAMP" */
%token <text> currentUserKeyword                         57459 /* "CURRENT_USER" */
%token <text> defaultKeyword                             57469 /* "DEFAULT" */
%token <text> deferrableKeyword                          57471 /* "DEFERRABLE" */
%token <text> descKeyword                                57479 /* "DESC" */
%token <text> distinctKeyword                            57484 /* "DISTINCT" */
%token <text> doKeyword                                  57485 /* "DO" */
%token <text> elseKeyword                                57491 /* "ELSE" */
%token <text> endKeyword                                 57496 /* "END" */
%token <text> exceptKeyword                              57501 /* "EXCEPT" */
%token <text> falseKeyword                               57512 /* "FALSE" */
%token <text> fetchKeyword                               57514 /* "FETCH" */
%token <text> forKeyword                                 57520 /* "FOR" */
%token <text> foreignKeyword                             57522 /* "FOREIGN" */
%token <text> fromKeyword                                57526 /* "FROM" */
%token <text> grantKeyword                               57532 /* "GRANT" */
%token <text> groupKeyword                               57535 /* "GROUP" */
%token <text> havingKeyword                              57539 /* "HAVING" */
%token <text> inKeyword                                  57550 /* "IN" */
%token <text> initiallyKeyword                           57559 /* "INITIALLY" */
%token <text> intersectKeyword                           57569 /* "INTERSECT" */
%token <text> intoKeyword                                57571 /* "INTO" */
%token <text> lateralKeyword                             57595 /* "LATERAL" */
%token <text> leadingKeyword                             57596 /* "LEADING" */
%token <text> limitKeyword                               57602 /* "LIMIT" */
%token <text> localtimeKeyword                           57606 /* "LOCALTIME" */
%token <text> localtimestampKeyword                      57607 /* "LOCALTIMESTAMP" */
%token <text> notKeyword                                 57641 /* "NOT" */
%token <text> nullKeyword                                57646 /* "NULL" */
%token <text> offsetKeyword                              57653 /* "OFFSET" */
%token <text> onKeyword                                  57657 /* "ON" */
%token <text> onlyKeyword                                57658 /* "ONLY" */
%token <text> orKeyword                                  57662 /* "OR" */
%token <text> orderKeyword                               57663 /* "ORDER" */
%token <text> placingKeyword                             57682 /* "PLACING" */
%token <text> primaryKeyword                             57692 /* "PRIMARY" */
%token <text> referencesKeyword                          57709 /* "REFERENCES" */
%token <text> returningKeyword                           57723 /* "RETURNING" */
%token <text> selectKeyword                              57743 /* "SELECT" */
%token <text> sessionUserKeyword                         57749 /* "SESSION_USER" */
%token <text> someKeyword                                57760 /* "SOME" */
%token <text> symmetricKeyword                           57778 /* "SYMMETRIC" */
%token <text> systemUserKeyword                          57781 /* "SYSTEM_USER" */
%token <text> tableKeyword                               57782 /* "TABLE" */
%token <text> thenKeyword                                57791 /* "THEN" */
%token <text> toKeyword                                  57795 /* "TO" */
%token <text> trailingKeyword                            57796 /* "TRAILING" */
%token <text> trueKeyword                                57802 /* "TRUE" */
%token <text> unionKeyword                               57812 /* "UNION" */
%token <text> uniqueKeyword                              57813 /* "UNIQUE" */
%token <text> userKeyword                                57819 /* "USER" */
%token <text> usingKeyword                               57820 /* "USING" */
%token <text> variadicKeyword                            57828 /* "VARIADIC" */
%token <text> whenKeyword                                57835 /* "WHEN" */
%token <text> whereKeyword                               57836 /* "WHERE" */
%token <text> windowKeyword                              57838 /* "WINDOW" */
%token <text> withKeyword                                57839 /* "WITH" */

// Nonreserved Keywords

// Nonreserved: Unreserved

// Keyword tokens
%token <text> abortKeyword                               57366 /* "ABORT" */
%token <text> absentKeyword                              57367 /* "ABSENT" */
%token <text> absoluteKeyword                            57368 /* "ABSOLUTE" */
%token <text> accessKeyword                              57369 /* "ACCESS" */
%token <text> actionKeyword                              57370 /* "ACTION" */
%token <text> addKeyword                                 57371 /* "ADD" */
%token <text> adminKeyword                               57372 /* "ADMIN" */
%token <text> afterKeyword                               57373 /* "AFTER" */
%token <text> aggregateKeyword                           57377 /* "AGGREGATE" */
%token <text> alsoKeyword                                57379 /* "ALSO" */
%token <text> alterKeyword                               57380 /* "ALTER" */
%token <text> alwaysKeyword                              57381 /* "ALWAYS" */
%token <text> asensitiveKeyword                          57389 /* "ASENSITIVE" */
%token <text> assertionKeyword                           57390 /* "ASSERTION" */
%token <text> assignmentKeyword                          57391 /* "ASSIGNMENT" */
%token <text> atKeyword                                  57394 /* "AT" */
%token <text> atomicKeyword                              57393 /* "ATOMIC" */
%token <text> attachKeyword                              57395 /* "ATTACH" */
%token <text> attributeKeyword                           57396 /* "ATTRIBUTE" */
%token <text> backwardKeyword                            57398 /* "BACKWARD" */
%token <text> beforeKeyword                              57399 /* "BEFORE" */
%token <text> beginKeyword                               57400 /* "BEGIN" */
%token <text> breadthKeyword                             57407 /* "BREADTH" */
%token <text> byKeyword                                  57408 /* "BY" */
%token <text> cacheKeyword                               57409 /* "CACHE" */
%token <text> callKeyword                                57410 /* "CALL" */
%token <text> calledKeyword                              57411 /* "CALLED" */
%token <text> cascadeKeyword                             57412 /* "CASCADE" */
%token <text> cascadedKeyword                            57413 /* "CASCADED" */
%token <text> catalogKeyword                             57416 /* "CATALOG" */
%token <text> chainKeyword                               57417 /* "CHAIN" */
%token <text> characteristicsKeyword                     57420 /* "CHARACTERISTICS" */
%token <text> checkpointKeyword                          57422 /* "CHECKPOINT" */
%token <text> classKeyword                               57423 /* "CLASS" */
%token <text> closeKeyword                               57424 /* "CLOSE" */
%token <text> clusterKeyword                             57425 /* "CLUSTER" */
%token <text> columnsKeyword                             57430 /* "COLUMNS" */
%token <text> commentKeyword                             57431 /* "COMMENT" */
%token <text> commentsKeyword                            57432 /* "COMMENTS" */
%token <text> commitKeyword                              57433 /* "COMMIT" */
%token <text> committedKeyword                           57434 /* "COMMITTED" */
%token <text> compressionKeyword                         57435 /* "COMPRESSION" */
%token <text> conditionalKeyword                         57437 /* "CONDITIONAL" */
%token <text> configurationKeyword                       57438 /* "CONFIGURATION" */
%token <text> conflictKeyword                            57439 /* "CONFLICT" */
%token <text> connectionKeyword                          57440 /* "CONNECTION" */
%token <text> constraintsKeyword                         57442 /* "CONSTRAINTS" */
%token <text> contentKeyword                             57443 /* "CONTENT" */
%token <text> continueKeyword                            57444 /* "CONTINUE" */
%token <text> conversionKeyword                          57445 /* "CONVERSION" */
%token <text> copyKeyword                                57446 /* "COPY" */
%token <text> costKeyword                                57447 /* "COST" */
%token <text> csvKeyword                                 57450 /* "CSV" */
%token <text> cubeKeyword                                57451 /* "CUBE" */
%token <text> currentKeyword                             57452 /* "CURRENT" */
%token <text> cursorKeyword                              57460 /* "CURSOR" */
%token <text> cycleKeyword                               57461 /* "CYCLE" */
%token <text> dataKeyword                                57462 /* "DATA" */
%token <text> databaseKeyword                            57463 /* "DATABASE" */
%token <text> dayKeyword                                 57464 /* "DAY" */
%token <text> deallocateKeyword                          57465 /* "DEALLOCATE" */
%token <text> declareKeyword                             57468 /* "DECLARE" */
%token <text> defaultsKeyword                            57470 /* "DEFAULTS" */
%token <text> deferredKeyword                            57472 /* "DEFERRED" */
%token <text> definerKeyword                             57473 /* "DEFINER" */
%token <text> deleteKeyword                              57474 /* "DELETE" */
%token <text> delimiterKeyword                           57475 /* "DELIMITER" */
%token <text> delimitersKeyword                          57476 /* "DELIMITERS" */
%token <text> dependsKeyword                             57477 /* "DEPENDS" */
%token <text> depthKeyword                               57478 /* "DEPTH" */
%token <text> detachKeyword                              57480 /* "DETACH" */
%token <text> dictionaryKeyword                          57481 /* "DICTIONARY" */
%token <text> disableKeyword                             57482 /* "DISABLE" */
%token <text> discardKeyword                             57483 /* "DISCARD" */
%token <text> documentKeyword                            57486 /* "DOCUMENT" */
%token <text> domainKeyword                              57487 /* "DOMAIN" */
%token <text> doubleKeyword                              57488 /* "DOUBLE" */
%token <text> dropKeyword                                57489 /* "DROP" */
%token <text> eachKeyword                                57490 /* "EACH" */
%token <text> emptyKeyword                               57492 /* "EMPTY" */
%token <text> enableKeyword                              57493 /* "ENABLE" */
%token <text> encodingKeyword                            57494 /* "ENCODING" */
%token <text> encryptedKeyword                           57495 /* "ENCRYPTED" */
%token <text> enumKeyword                                57497 /* "ENUM" */
%token <text> errorKeyword                               57498 /* "ERROR" */
%token <text> escapeKeyword                              57499 /* "ESCAPE" */
%token <text> eventKeyword                               57500 /* "EVENT" */
%token <text> excludeKeyword                             57502 /* "EXCLUDE" */
%token <text> excludingKeyword                           57503 /* "EXCLUDING" */
%token <text> exclusiveKeyword                           57504 /* "EXCLUSIVE" */
%token <text> executeKeyword                             57505 /* "EXECUTE" */
%token <text> explainKeyword                             57507 /* "EXPLAIN" */
%token <text> expressionKeyword                          57508 /* "EXPRESSION" */
%token <text> extensionKeyword                           57509 /* "EXTENSION" */
%token <text> externalKeyword                            57510 /* "EXTERNAL" */
%token <text> familyKeyword                              57513 /* "FAMILY" */
%token <text> filterKeyword                              57515 /* "FILTER" */
%token <text> finalizeKeyword                            57516 /* "FINALIZE" */
%token <text> firstKeyword                               57517 /* "FIRST" */
%token <text> followingKeyword                           57519 /* "FOLLOWING" */
%token <text> forceKeyword                               57521 /* "FORCE" */
%token <text> formatKeyword                              57523 /* "FORMAT" */
%token <text> forwardKeyword                             57524 /* "FORWARD" */
%token <text> functionKeyword                            57528 /* "FUNCTION" */
%token <text> functionsKeyword                           57529 /* "FUNCTIONS" */
%token <text> generatedKeyword                           57530 /* "GENERATED" */
%token <text> globalKeyword                              57531 /* "GLOBAL" */
%token <text> grantedKeyword                             57533 /* "GRANTED" */
%token <text> groupsKeyword                              57537 /* "GROUPS" */
%token <text> handlerKeyword                             57538 /* "HANDLER" */
%token <text> headerKeyword                              57540 /* "HEADER" */
%token <text> holdKeyword                                57541 /* "HOLD" */
%token <text> hourKeyword                                57542 /* "HOUR" */
%token <text> identityKeyword                            57543 /* "IDENTITY" */
%token <text> ifKeyword                                  57544 /* "IF" */
%token <text> immediateKeyword                           57546 /* "IMMEDIATE" */
%token <text> immutableKeyword                           57547 /* "IMMUTABLE" */
%token <text> implicitKeyword                            57548 /* "IMPLICIT" */
%token <text> importKeyword                              57549 /* "IMPORT" */
%token <text> includeKeyword                             57551 /* "INCLUDE" */
%token <text> includingKeyword                           57552 /* "INCLUDING" */
%token <text> incrementKeyword                           57553 /* "INCREMENT" */
%token <text> indentKeyword                              57554 /* "INDENT" */
%token <text> indexKeyword                               57555 /* "INDEX" */
%token <text> indexesKeyword                             57556 /* "INDEXES" */
%token <text> inheritKeyword                             57557 /* "INHERIT" */
%token <text> inheritsKeyword                            57558 /* "INHERITS" */
%token <text> inlineKeyword                              57560 /* "INLINE" */
%token <text> inputKeyword                               57563 /* "INPUT" */
%token <text> insensitiveKeyword                         57564 /* "INSENSITIVE" */
%token <text> insertKeyword                              57565 /* "INSERT" */
%token <text> insteadKeyword                             57566 /* "INSTEAD" */
%token <text> invokerKeyword                             57572 /* "INVOKER" */
%token <text> isolationKeyword                           57575 /* "ISOLATION" */
%token <text> keepKeyword                                57588 /* "KEEP" */
%token <text> keyKeyword                                 57589 /* "KEY" */
%token <text> keysKeyword                                57590 /* "KEYS" */
%token <text> labelKeyword                               57591 /* "LABEL" */
%token <text> languageKeyword                            57592 /* "LANGUAGE" */
%token <text> largeKeyword                               57593 /* "LARGE" */
%token <text> lastKeyword                                57594 /* "LAST" */
%token <text> leakproofKeyword                           57597 /* "LEAKPROOF" */
%token <text> levelKeyword                               57600 /* "LEVEL" */
%token <text> listenKeyword                              57603 /* "LISTEN" */
%token <text> loadKeyword                                57604 /* "LOAD" */
%token <text> localKeyword                               57605 /* "LOCAL" */
%token <text> locationKeyword                            57608 /* "LOCATION" */
%token <text> lockKeyword                                57609 /* "LOCK" */
%token <text> lockedKeyword                              57610 /* "LOCKED" */
%token <text> loggedKeyword                              57611 /* "LOGGED" */
%token <text> mappingKeyword                             57612 /* "MAPPING" */
%token <text> matchKeyword                               57613 /* "MATCH" */
%token <text> matchedKeyword                             57614 /* "MATCHED" */
%token <text> materializedKeyword                        57615 /* "MATERIALIZED" */
%token <text> maxvalueKeyword                            57616 /* "MAXVALUE" */
%token <text> mergeKeyword                               57617 /* "MERGE" */
%token <text> methodKeyword                              57619 /* "METHOD" */
%token <text> minuteKeyword                              57620 /* "MINUTE" */
%token <text> minvalueKeyword                            57621 /* "MINVALUE" */
%token <text> modeKeyword                                57622 /* "MODE" */
%token <text> monthKeyword                               57623 /* "MONTH" */
%token <text> moveKeyword                                57624 /* "MOVE" */
%token <text> nameKeyword                                57625 /* "NAME" */
%token <text> namesKeyword                               57626 /* "NAMES" */
%token <text> nestedKeyword                              57630 /* "NESTED" */
%token <text> newKeyword                                 57631 /* "NEW" */
%token <text> nextKeyword                                57632 /* "NEXT" */
%token <text> nfcKeyword                                 57633 /* "NFC" */
%token <text> nfdKeyword                                 57634 /* "NFD" */
%token <text> nfkcKeyword                                57635 /* "NFKC" */
%token <text> nfkdKeyword                                57636 /* "NFKD" */
%token <text> noKeyword                                  57637 /* "NO" */
%token <text> normalizedKeyword                          57640 /* "NORMALIZED" */
%token <text> nothingKeyword                             57642 /* "NOTHING" */
%token <text> notifyKeyword                              57643 /* "NOTIFY" */
%token <text> nowaitKeyword                              57645 /* "NOWAIT" */
%token <text> nullsKeyword                               57648 /* "NULLS" */
%token <text> objectKeyword                              57650 /* "OBJECT" */
%token <text> ofKeyword                                  57651 /* "OF" */
%token <text> offKeyword                                 57652 /* "OFF" */
%token <text> oidsKeyword                                57654 /* "OIDS" */
%token <text> oldKeyword                                 57655 /* "OLD" */
%token <text> omitKeyword                                57656 /* "OMIT" */
%token <text> operatorKeyword                            57659 /* "OPERATOR" */
%token <text> optionKeyword                              57660 /* "OPTION" */
%token <text> optionsKeyword                             57661 /* "OPTIONS" */
%token <text> ordinalityKeyword                          57664 /* "ORDINALITY" */
%token <text> othersKeyword                              57665 /* "OTHERS" */
%token <text> overKeyword                                57668 /* "OVER" */
%token <text> overridingKeyword                          57671 /* "OVERRIDING" */
%token <text> ownedKeyword                               57672 /* "OWNED" */
%token <text> ownerKeyword                               57673 /* "OWNER" */
%token <text> parallelKeyword                            57674 /* "PARALLEL" */
%token <text> parameterKeyword                           57675 /* "PARAMETER" */
%token <text> parserKeyword                              57676 /* "PARSER" */
%token <text> partialKeyword                             57677 /* "PARTIAL" */
%token <text> partitionKeyword                           57678 /* "PARTITION" */
%token <text> passingKeyword                             57679 /* "PASSING" */
%token <text> passwordKeyword                            57680 /* "PASSWORD" */
%token <text> pathKeyword                                57681 /* "PATH" */
%token <text> planKeyword                                57683 /* "PLAN" */
%token <text> plansKeyword                               57684 /* "PLANS" */
%token <text> policyKeyword                              57685 /* "POLICY" */
%token <text> precedingKeyword                           57687 /* "PRECEDING" */
%token <text> prepareKeyword                             57690 /* "PREPARE" */
%token <text> preparedKeyword                            57691 /* "PREPARED" */
%token <text> preserveKeyword                            57689 /* "PRESERVE" */
%token <text> priorKeyword                               57693 /* "PRIOR" */
%token <text> privilegesKeyword                          57694 /* "PRIVILEGES" */
%token <text> proceduralKeyword                          57695 /* "PROCEDURAL" */
%token <text> procedureKeyword                           57696 /* "PROCEDURE" */
%token <text> proceduresKeyword                          57697 /* "PROCEDURES" */
%token <text> programKeyword                             57698 /* "PROGRAM" */
%token <text> publicationKeyword                         57699 /* "PUBLICATION" */
%token <text> quoteKeyword                               57700 /* "QUOTE" */
%token <text> quotesKeyword                              57701 /* "QUOTES" */
%token <text> rangeKeyword                               57702 /* "RANGE" */
%token <text> readKeyword                                57703 /* "READ" */
%token <text> reassignKeyword                            57705 /* "REASSIGN" */
%token <text> recheckKeyword                             57706 /* "RECHECK" */
%token <text> recursiveKeyword                           57707 /* "RECURSIVE" */
%token <text> refKeyword                                 57708 /* "REF" */
%token <text> referencingKeyword                         57710 /* "REFERENCING" */
%token <text> refreshKeyword                             57711 /* "REFRESH" */
%token <text> reindexKeyword                             57712 /* "REINDEX" */
%token <text> relativeKeyword                            57713 /* "RELATIVE" */
%token <text> releaseKeyword                             57714 /* "RELEASE" */
%token <text> renameKeyword                              57715 /* "RENAME" */
%token <text> repeatableKeyword                          57716 /* "REPEATABLE" */
%token <text> replaceKeyword                             57717 /* "REPLACE" */
%token <text> replicaKeyword                             57718 /* "REPLICA" */
%token <text> resetKeyword                               57719 /* "RESET" */
%token <text> resourceKeyword                            57374 /* "RESOURCE" */
%token <text> restartKeyword                             57720 /* "RESTART" */
%token <text> restrictKeyword                            57721 /* "RESTRICT" */
%token <text> returnKeyword                              57722 /* "RETURN" */
%token <text> returnsKeyword                             57724 /* "RETURNS" */
%token <text> revokeKeyword                              57725 /* "REVOKE" */
%token <text> roleKeyword                                57727 /* "ROLE" */
%token <text> rollbackKeyword                            57728 /* "ROLLBACK" */
%token <text> rollupKeyword                              57729 /* "ROLLUP" */
%token <text> routineKeyword                             57730 /* "ROUTINE" */
%token <text> routinesKeyword                            57731 /* "ROUTINES" */
%token <text> rowsKeyword                                57733 /* "ROWS" */
%token <text> ruleKeyword                                57734 /* "RULE" */
%token <text> savepointKeyword                           57735 /* "SAVEPOINT" */
%token <text> scalarKeyword                              57736 /* "SCALAR" */
%token <text> schemaKeyword                              57737 /* "SCHEMA" */
%token <text> schemasKeyword                             57738 /* "SCHEMAS" */
%token <text> scrollKeyword                              57739 /* "SCROLL" */
%token <text> searchKeyword                              57740 /* "SEARCH" */
%token <text> secondKeyword                              57741 /* "SECOND" */
%token <text> securityKeyword                            57742 /* "SECURITY" */
%token <text> sequenceKeyword                            57744 /* "SEQUENCE" */
%token <text> sequencesKeyword                           57745 /* "SEQUENCES" */
%token <text> serializableKeyword                        57746 /* "SERIALIZABLE" */
%token <text> serverKeyword                              57747 /* "SERVER" */
%token <text> sessionKeyword                             57748 /* "SESSION" */
%token <text> setKeyword                                 57750 /* "SET" */
%token <text> setsKeyword                                57751 /* "SETS" */
%token <text> shareKeyword                               57753 /* "SHARE" */
%token <text> showKeyword                                57754 /* "SHOW" */
%token <text> simpleKeyword                              57756 /* "SIMPLE" */
%token <text> skipKeyword                                57757 /* "SKIP" */
%token <text> snapshotKeyword                            57759 /* "SNAPSHOT" */
%token <text> sourceKeyword                              57761 /* "SOURCE" */
%token <text> sqlKeyword                                 57762 /* "SQL" */
%token <text> stableKeyword                              57763 /* "STABLE" */
%token <text> standaloneKeyword                          57764 /* "STANDALONE" */
%token <text> startKeyword                               57765 /* "START" */
%token <text> statementKeyword                           57766 /* "STATEMENT" */
%token <text> statisticsKeyword                          57767 /* "STATISTICS" */
%token <text> stdinKeyword                               57768 /* "STDIN" */
%token <text> stdoutKeyword                              57769 /* "STDOUT" */
%token <text> storageKeyword                             57770 /* "STORAGE" */
%token <text> storedKeyword                              57771 /* "STORED" */
%token <text> strictKeyword                              57772 /* "STRICT" */
%token <text> stringKeyword                              57773 /* "STRING" */
%token <text> stripKeyword                               57774 /* "STRIP" */
%token <text> subscriptionKeyword                        57775 /* "SUBSCRIPTION" */
%token <text> supportKeyword                             57777 /* "SUPPORT" */
%token <text> sysidKeyword                               57779 /* "SYSID" */
%token <text> systemKeyword                              57780 /* "SYSTEM" */
%token <text> tablesKeyword                              57783 /* "TABLES" */
%token <text> tablespaceKeyword                          57785 /* "TABLESPACE" */
%token <text> targetKeyword                              57786 /* "TARGET" */
%token <text> tempKeyword                                57787 /* "TEMP" */
%token <text> templateKeyword                            57788 /* "TEMPLATE" */
%token <text> temporaryKeyword                           57789 /* "TEMPORARY" */
%token <text> textKeyword                                57790 /* "TEXT" */
%token <text> threadPriorityKeyword                      57376 /* "THREAD_PRIORITY" */
%token <text> tiesKeyword                                57792 /* "TIES" */
%token <text> transactionKeyword                         57797 /* "TRANSACTION" */
%token <text> transformKeyword                           57798 /* "TRANSFORM" */
%token <text> triggerKeyword                             57800 /* "TRIGGER" */
%token <text> truncateKeyword                            57803 /* "TRUNCATE" */
%token <text> trustedKeyword                             57804 /* "TRUSTED" */
%token <text> typeKeyword                                57805 /* "TYPE" */
%token <text> typesKeyword                               57806 /* "TYPES" */
%token <text> uescapeKeyword                             57807 /* "UESCAPE" */
%token <text> unboundedKeyword                           57808 /* "UNBOUNDED" */
%token <text> uncommittedKeyword                         57810 /* "UNCOMMITTED" */
%token <text> unconditionalKeyword                       57809 /* "UNCONDITIONAL" */
%token <text> unencryptedKeyword                         57811 /* "UNENCRYPTED" */
%token <text> unknownKeyword                             57814 /* "UNKNOWN" */
%token <text> unlistenKeyword                            57815 /* "UNLISTEN" */
%token <text> unloggedKeyword                            57816 /* "UNLOGGED" */
%token <text> untilKeyword                               57817 /* "UNTIL" */
%token <text> updateKeyword                              57818 /* "UPDATE" */
%token <text> vacuumKeyword                              57821 /* "VACUUM" */
%token <text> validKeyword                               57822 /* "VALID" */
%token <text> validateKeyword                            57823 /* "VALIDATE" */
%token <text> validatorKeyword                           57824 /* "VALIDATOR" */
%token <text> valueKeyword                               57825 /* "VALUE" */
%token <text> varyingKeyword                             57829 /* "VARYING" */
%token <text> vcpuKeyword                                57375 /* "VCPU" */
%token <text> versionKeyword                             57831 /* "VERSION" */
%token <text> viewKeyword                                57832 /* "VIEW" */
%token <text> viewsKeyword                               57833 /* "VIEWS" */
%token <text> volatileKeyword                            57834 /* "VOLATILE" */
%token <text> whitespaceKeyword                          57837 /* "WHITESPACE" */
%token <text> withinKeyword                              57840 /* "WITHIN" */
%token <text> withoutKeyword                             57841 /* "WITHOUT" */
%token <text> workKeyword                                57842 /* "WORK" */
%token <text> wrapperKeyword                             57843 /* "WRAPPER" */
%token <text> writeKeyword                               57844 /* "WRITE" */
%token <text> xmlKeyword                                 57845 /* "XML" */
%token <text> yearKeyword                                57857 /* "YEAR" */
%token <text> yesKeyword                                 57858 /* "YES" */
%token <text> zoneKeyword                                57859 /* "ZONE" */

// Nonreserved: Column-name
%token <text> betweenKeyword                             57401 /* "BETWEEN" */
%token <text> bigintKeyword                              57402 /* "BIGINT" */
%token <text> bitKeyword                                 57404 /* "BIT" */
%token <text> booleanKeyword                             57405 /* "BOOLEAN" */
%token <text> charKeyword                                57418 /* "CHAR" */
%token <text> characterKeyword                           57419 /* "CHARACTER" */
%token <text> coalesceKeyword                            57426 /* "COALESCE" */
%token <text> decKeyword                                 57466 /* "DEC" */
%token <text> decimalKeyword                             57467 /* "DECIMAL" */
%token <text> existsKeyword                              57506 /* "EXISTS" */
%token <text> extractKeyword                             57511 /* "EXTRACT" */
%token <text> floatKeyword                               57518 /* "FLOAT" */
%token <text> greatestKeyword                            57534 /* "GREATEST" */
%token <text> groupingKeyword                            57536 /* "GROUPING" */
%token <text> inoutKeyword                               57562 /* "INOUT" */
%token <text> intKeyword                                 57567 /* "INT" */
%token <text> integerKeyword                             57568 /* "INTEGER" */
%token <text> intervalKeyword                            57570 /* "INTERVAL" */
%token <text> jsonArrayAggregateKeyword                  57579 /* "JSON_ARRAYAGG" */
%token <text> jsonArrayKeyword                           57578 /* "JSON_ARRAY" */
%token <text> jsonExistsKeyword                          57580 /* "JSON_EXISTS" */
%token <text> jsonKeyword                                57577 /* "JSON" */
%token <text> jsonObjectAggregateKeyword                 57582 /* "JSON_OBJECTAGG" */
%token <text> jsonObjectKeyword                          57581 /* "JSON_OBJECT" */
%token <text> jsonQueryKeyword                           57583 /* "JSON_QUERY" */
%token <text> jsonScalarKeyword                          57584 /* "JSON_SCALAR" */
%token <text> jsonSerializeKeyword                       57585 /* "JSON_SERIALIZE" */
%token <text> jsonTableKeyword                           57586 /* "JSON_TABLE" */
%token <text> jsonValueKeyword                           57587 /* "JSON_VALUE" */
%token <text> leastKeyword                               57598 /* "LEAST" */
%token <text> mergeActionKeyword                         57618 /* "MERGE_ACTION" */
%token <text> nationalKeyword                            57627 /* "NATIONAL" */
%token <text> ncharKeyword                               57629 /* "NCHAR" */
%token <text> noneKeyword                                57638 /* "NONE" */
%token <text> normalizeKeyword                           57639 /* "NORMALIZE" */
%token <text> nullifKeyword                              57647 /* "NULLIF" */
%token <text> numericKeyword                             57649 /* "NUMERIC" */
%token <text> outKeyword                                 57666 /* "OUT" */
%token <text> overlayKeyword                             57670 /* "OVERLAY" */
%token <text> positionKeyword                            57686 /* "POSITION" */
%token <text> precisionKeyword                           57688 /* "PRECISION" */
%token <text> realKeyword                                57704 /* "REAL" */
%token <text> rowKeyword                                 57732 /* "ROW" */
%token <text> setofKeyword                               57752 /* "SETOF" */
%token <text> smallintKeyword                            57758 /* "SMALLINT" */
%token <text> substringKeyword                           57776 /* "SUBSTRING" */
%token <text> timeKeyword                                57793 /* "TIME" */
%token <text> timestampKeyword                           57794 /* "TIMESTAMP" */
%token <text> treatKeyword                               57799 /* "TREAT" */
%token <text> trimKeyword                                57801 /* "TRIM" */
%token <text> valuesKeyword                              57826 /* "VALUES" */
%token <text> varcharKeyword                             57827 /* "VARCHAR" */
%token <text> xmlAttributesKeyword                       57846 /* "XMLATTRIBUTES" */
%token <text> xmlConcatenationKeyword                    57847 /* "XMLCONCAT" */
%token <text> xmlElementKeyword                          57848 /* "XMLELEMENT" */
%token <text> xmlExistsKeyword                           57849 /* "XMLEXISTS" */
%token <text> xmlForestKeyword                           57850 /* "XMLFOREST" */
%token <text> xmlNamespacesKeyword                       57851 /* "XMLNAMESPACES" */
%token <text> xmlParseKeyword                            57852 /* "XMLPARSE" */
%token <text> xmlProcessingInstructionKeyword            57853 /* "XMLPI" */
%token <text> xmlRootKeyword                             57854 /* "XMLROOT" */
%token <text> xmlSerializeKeyword                        57855 /* "XMLSERIALIZE" */
%token <text> xmlTableKeyword                            57856 /* "XMLTABLE" */

// Nonreserved: Type/function-name
%token <text> authorizationKeyword                       57397 /* "AUTHORIZATION" */
%token <text> binaryKeyword                              57403 /* "BINARY" */
%token <text> collationKeyword                           57428 /* "COLLATION" */
%token <text> concurrentlyKeyword                        57436 /* "CONCURRENTLY" */
%token <text> crossKeyword                               57449 /* "CROSS" */
%token <text> currentSchemaKeyword                       57456 /* "CURRENT_SCHEMA" */
%token <text> freezeKeyword                              57525 /* "FREEZE" */
%token <text> fullKeyword                                57527 /* "FULL" */
%token <text> ilikeKeyword                               57545 /* "ILIKE" */
%token <text> innerKeyword                               57561 /* "INNER" */
%token <text> isKeyword                                  57573 /* "IS" */
%token <text> isnullKeyword                              57574 /* "ISNULL" */
%token <text> joinKeyword                                57576 /* "JOIN" */
%token <text> leftKeyword                                57599 /* "LEFT" */
%token <text> likeKeyword                                57601 /* "LIKE" */
%token <text> naturalKeyword                             57628 /* "NATURAL" */
%token <text> notnullKeyword                             57644 /* "NOTNULL" */
%token <text> outerKeyword                               57667 /* "OUTER" */
%token <text> overlapsKeyword                            57669 /* "OVERLAPS" */
%token <text> rightKeyword                               57726 /* "RIGHT" */
%token <text> similarKeyword                             57755 /* "SIMILAR" */
%token <text> tablesampleKeyword                         57784 /* "TABLESAMPLE" */
%token <text> verboseKeyword                             57830 /* "VERBOSE" */

// Virtual Tokens

// Virtual: Lookahead

// Internal tokens
%token formatLookaheadToken                       57364
%token notLookaheadToken                          57361
%token nullsLookaheadToken                        57363
%token withLookaheadToken                         57362
%token withoutLookaheadToken                      57365

// Virtual: Precedence Marker
%token unaryMinusPrecedence                       57860

// Precedence and associativity (lowest first)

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

// Semantic type: text
%type <text> AllOp
%type <text> AttrName
%type <text> BooleanOrString
%type <text> ColLabel
%type <text> ColumnCompression
%type <text> ColumnNameKeyword
%type <text> CommentText
%type <text> CreateDatabaseOptionName
%type <text> CursorName
%type <text> ExistingIndex
%type <text> ExtractArg
%type <text> FileName
%type <text> ForeignServerVersion
%type <text> GenericOptionName
%type <text> Identifier
%type <text> IsoLevel
%type <text> MathOp
%type <text> NonReservedWord
%type <text> NonReservedWordOrSConst
%type <text> OptClusterIndexSpecification
%type <text> OptConstraintIndexTablespace
%type <text> OptEncoding
%type <text> OptExistingWindowName
%type <text> OptForeignServerType
%type <text> OptForeignServerVersion
%type <text> OptIndexAccessMethodClause
%type <text> OptJSONTablePathName
%type <text> OptPath
%type <text> OptProvider
%type <text> OptReindexObjectName
%type <text> OptRowSecurityCommand
%type <text> OptSchemaName
%type <text> OptTableAccessMethodClause
%type <text> OptTablespace
%type <text> ParamName
%type <text> ReservedKeyword
%type <text> RoleId
%type <text> RowSecurityCommand
%type <text> SConst
%type <text> TransitionRelName
%type <text> TypeFunctionName
%type <text> TypeFunctionNameKeyword
%type <text> UnicodeNormalForm
%type <text> UnreservedKeyword
%type <text> UtilityOptionName
%type <text> VarName

// Semantic type: expression

// Nonterminal types
%type <expr> ArrayExpr
%type <expr> CaseExpr
%type <expr> ColumnRef
%type <expr> ExplicitRow
%type <expr> Expr
%type <expr> ExprConst
%type <expr> FuncApplication
%type <expr> FuncArgExpr
%type <expr> FunctionExpr
%type <expr> FunctionExprCommonSubexpr
%type <expr> OptCaseArg
%type <expr> OptCaseDefault
%type <expr> OptFilterClause
%type <expr> OptHavingClause
%type <expr> OptMergeWhenCondition
%type <expr> OptRepeatableClause
%type <expr> OptSliceBound
%type <expr> OptWhereClause
%type <expr> OptWhereOrCurrentOfClause
%type <expr> PrimaryExpr
%type <expr> QueryFetchFirstValue
%type <expr> QueryLimitValue
%type <expr> QueryOffsetClause
%type <expr> QueryOffsetValue
%type <expr> RestrictedExpr
%type <expr> Row

// Semantic type: expressions
%type <exprList> ArrayExprList
%type <exprList> DistinctClause
%type <exprList> ExprList
%type <exprList> ExtractList
%type <exprList> ImplicitRow
%type <exprList> InsertColumnList
%type <exprList> MergeValuesClause
%type <exprList> OptExecuteParamClause
%type <exprList> OptTypeModifiers
%type <exprList> OptWindowPartitionClause
%type <exprList> OverlayList
%type <exprList> PositionList
%type <expr> SubstrList
%type <exprList> TrimList

// Semantic type: selectItems
%type <selectItemList> FieldList
%type <selectItemList> OptFieldList
%type <selectItemList> OptReturningClause

// Semantic type: statements
%type <stmtList> Start
%type <stmtList> StatementList

// Semantic type: assignments
%type <assignmentList> AssignmentList

// Semantic type: columnOptions
%type <columnOptionList> ColConstraintList
%type <columnOptionList> OptColumnConstraintList

// Semantic type: commonTableExpressions
%type <commonTableExprList> CommonTableExprList

// Semantic type: fieldType
%type <typeName> Bit
%type <typeName> BitWithLength
%type <typeName> BitWithoutLength
%type <typeName> Character
%type <typeName> ConstBit
%type <typeName> ConstCharacter
%type <typeName> ConstDatetime
%type <typeName> ConstInterval
%type <typeName> ConstTypename
%type <typeName> FuncReturn
%type <typeName> FuncType
%type <typeName> GenericType
%type <typeName> Numeric
%type <typeName> OptFloatPrecision
%type <typeName> SimpleTypename
%type <typeName> Typename

// Semantic type: fieldTypes
%type <typeNameList> OptPrepTypeClause
%type <typeNameList> TypeList

// Semantic type: arrayBounds
%type <arrayBoundList> OptArrayBoundList

// Semantic type: groupClause
%type <groupClause> OptGroupByClause

// Semantic type: importQualification
%type <importQualification> OptImportQualification

// Semantic type: integerValue
%type <int64Value> AMType
%type <int64Value> AddDrop
%type <int64Value> ArgClass
%type <int64Value> ConstraintAttributeElem
%type <int64Value> DefaclPrivilegeTarget
%type <int64Value> DocumentOrContent
%type <int64Value> EnableTrigger
%type <int64Value> Event
%type <int64Value> ForLockingStrength
%type <int64Value> GeneratedWhen
%type <int64Value> IConst
%type <int64Value> ImportQualificationType
%type <int64Value> JSONBehaviorType
%type <int64Value> JSONPredicateTypeConstraint
%type <int64Value> LockType
%type <int64Value> MergeWhenTgtMatched
%type <int64Value> MergeWhenTgtNotMatched
%type <int64Value> ObjectTypeAnyName
%type <int64Value> ObjectTypeName
%type <int64Value> ObjectTypeNameOnAnyName
%type <int64Value> OptCastContext
%type <int64Value> OptConstraintAttributeSpec
%type <int64Value> OptCursorHoldClause
%type <int64Value> OptCursorOptions
%type <int64Value> OptDropBehavior
%type <int64Value> OptJSONArrayConstructorNullClause
%type <int64Value> OptJSONKeyUniquenessConstraint
%type <int64Value> OptJSONObjectConstructorNullClause
%type <int64Value> OptJSONQuotesClause
%type <int64Value> OptJSONWrapperBehavior
%type <int64Value> OptKeyMatch
%type <int64Value> OptLockModeClause
%type <int64Value> OptLockWaitPolicy
%type <int64Value> OptMaterialized
%type <int64Value> OptNullsOrder
%type <int64Value> OptOnCommitClause
%type <int64Value> OptSetQuantifier
%type <int64Value> OptSortDirection
%type <int64Value> OptTablePersistence
%type <int64Value> OptUnlogged
%type <int64Value> OptViewCheckOption
%type <int64Value> OptXMLIndentMode
%type <int64Value> OptXMLWhitespaceMode
%type <int64Value> OverrideKind
%type <int64Value> ReindexTargetMultitable
%type <int64Value> ReindexTargetType
%type <int64Value> SignedIconst
%type <int64Value> SubType
%type <int64Value> TableLikeOption
%type <int64Value> TableLikeOptions
%type <int64Value> TriggerActionTime

// Semantic type: joinQualification
%type <joinQualification> JoinQual

// Semantic type: keyAction
%type <keyAction> KeyAction
%type <keyAction> KeyDelete
%type <keyAction> KeyUpdate

// Semantic type: keyActions
%type <keyActions> OptKeyActions

// Semantic type: list
%type <nodeList> AggrArgs
%type <nodeList> AggrArgsList
%type <nodeList> AggregateDropList
%type <nodeList> AlterFuncOptionList
%type <nodeList> AlterGenericOptionList
%type <nodeList> AlterGenericOptionsClause
%type <nodeList> AlterIdentityColumnOptionList
%type <nodeList> AlterTableCommandList
%type <nodeList> AlterTypeCommandList
%type <nodeList> AnyOperator
%type <nodeList> AttributeNameList
%type <nodeList> ByItemList
%type <nodeList> ColumnList
%type <nodeList> ConstraintsSetList
%type <nodeList> CopyOptions
%type <nodeList> CreateDatabaseOptionList
%type <nodeList> CreateFuncOptionList
%type <nodeList> DefList
%type <nodeList> Definition
%type <nodeList> DoStmtOptionList
%type <nodeList> DropOptionList
%type <nodeList> EnumValList
%type <nodeList> EventTriggerValueList
%type <nodeList> EventTriggerWhenList
%type <nodeList> ExclusionConstraintElem
%type <nodeList> ExclusionConstraintList
%type <nodeList> FDWOptionList
%type <nodeList> ForLockingClause
%type <nodeList> ForLockingItemList
%type <nodeList> FuncArgList
%type <nodeList> FuncArgs
%type <nodeList> FuncArgsList
%type <nodeList> FuncArgsWithDefaults
%type <nodeList> FuncArgsWithDefaultsList
%type <nodeList> FuncAs
%type <nodeList> FunctionName
%type <nodeList> FunctionWithArgTypesList
%type <nodeList> GenericOptionList
%type <nodeList> GrantRoleOptionList
%type <nodeList> GranteeList
%type <nodeList> GroupByList
%type <nodeList> HandlerName
%type <nodeList> HashPartitionBoundOptionList
%type <nodeList> IndexIncludingParamList
%type <nodeList> IndexParamList
%type <nodeList> IndirectionList
%type <nodeList> IntervalSecond
%type <nodeList> JSONArgumentList
%type <nodeList> JSONNameAndValueList
%type <nodeList> JSONTableColumnList
%type <nodeList> JSONValueExprList
%type <nodeList> MergeWhenList
%type <nodeList> NameList
%type <nodeList> NumericOnlyList
%type <nodeList> OldAggrDefinition
%type <nodeList> OldAggrList
%type <nodeList> OpClassDropList
%type <nodeList> OpClassItemList
%type <nodeList> OperArgTypes
%type <nodeList> OperatorDefList
%type <nodeList> OperatorWithArgTypesList
%type <nodeList> OptAlterExtensionOptionList
%type <nodeList> OptAlterRoleOptionList
%type <nodeList> OptCollationNameClause
%type <nodeList> OptColumnDefinitionList
%type <nodeList> OptConstraintIncludeClause
%type <nodeList> OptCopyOptionList
%type <nodeList> OptCreateDatabaseOptionList
%type <nodeList> OptCreateExtensionOptionList
%type <nodeList> OptCreateFuncOptionList
%type <nodeList> OptCreateRoleOptionList
%type <nodeList> OptDefACLOptionList
%type <nodeList> OptDefinition
%type <nodeList> OptEnumValList
%type <nodeList> OptFDWOptionList
%type <nodeList> OptForLockingClause
%type <nodeList> OptFuncArgList
%type <nodeList> OptGenericOptionsClause
%type <nodeList> OptInclude
%type <nodeList> OptIndexName
%type <nodeList> OptIndirectionList
%type <nodeList> OptInheritClause
%type <nodeList> OptInlineHandler
%type <nodeList> OptIntervalQualifier
%type <nodeList> OptJSONArrayAggregateOrderByClause
%type <nodeList> OptJSONPassingClause
%type <nodeList> OptLockedRelsList
%type <nodeList> OptOpClassPurpose
%type <nodeList> OptOpFamily
%type <nodeList> OptParenthesizedColumnList
%type <nodeList> OptParenthesizedSequenceOptionList
%type <nodeList> OptParenthesizedTypedTableElementList
%type <nodeList> OptParenthesizedWhereClause
%type <nodeList> OptQualifiedNameParts
%type <nodeList> OptReindexOptionsClause
%type <nodeList> OptRelOptionsClause
%type <nodeList> OptResourceGroupOptionList
%type <nodeList> OptRowSecurityRoles
%type <nodeList> OptRowSecurityRolesDefaultPublic
%type <nodeList> OptSchemaElementList
%type <nodeList> OptSequenceOptionList
%type <nodeList> OptStatisticsKindList
%type <nodeList> OptTableElementList
%type <nodeList> OptTableFuncElementList
%type <nodeList> OptTableStorageOptions
%type <nodeList> OptTransactionModeList
%type <nodeList> OptTriggerFuncArgList
%type <nodeList> OptTriggerReferencing
%type <nodeList> OptVacuumRelationList
%type <nodeList> OptValidator
%type <nodeList> OptWindowClause
%type <nodeList> PartitionParamList
%type <nodeList> PrivilegeList
%type <nodeList> Privileges
%type <nodeList> PubObjList
%type <nodeList> QualAllOp
%type <nodeList> QualOp
%type <nodeList> QualifiedNameParts
%type <nodeList> QualifiedNamePartsList
%type <nodeList> RelOptionList
%type <nodeList> RelOptions
%type <nodeList> RelationExprList
%type <nodeList> RelationNameList
%type <nodeList> RelationNameParts
%type <nodeList> ResourceGroupOptionList
%type <nodeList> RoleList
%type <nodeList> RoutineBodyStmtList
%type <nodeList> RowsFromList
%type <nodeList> RuleActionList
%type <nodeList> RuleActionStmtList
%type <nodeList> SequenceOptionList
%type <nodeList> StatisticsParamList
%type <nodeList> SubqueryOp
%type <nodeList> TableElementList
%type <nodeList> TableFuncColumnList
%type <nodeList> TableFuncElementList
%type <nodeList> TransactionModeList
%type <nodeList> TransformElementList
%type <nodeList> TransformTypeList
%type <nodeList> TriggerEventSpec
%type <nodeList> TriggerOneEvent
%type <nodeList> TriggerTransitionList
%type <nodeList> TypedTableElementList
%type <nodeList> UtilityOptionArgList
%type <nodeList> UtilityOptionList
%type <nodeList> VacuumRelationList
%type <nodeList> VarList
%type <nodeList> WhenClauseList
%type <nodeList> WindowDefinitionList
%type <nodeList> XMLAttributeList
%type <nodeList> XMLAttributes
%type <nodeList> XMLNamespaceList
%type <nodeList> XMLTableColumnList
%type <nodeList> XMLTableColumnOptionList

// Semantic type: node
%type <node> AggrArg
%type <node> AggregateDrop
%type <node> AggregateWithArgTypes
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
%type <node> AlterExtensionStmt
%type <node> AlterFdwStmt
%type <node> AlterForeignServerStmt
%type <node> AlterFunctionStmt
%type <node> AlterGenericOptionElem
%type <node> AlterGroupStmt
%type <node> AlterIdentityColumnOption
%type <node> AlterObjectDependsStmt
%type <node> AlterObjectSchemaStmt
%type <node> AlterOpFamilyStmt
%type <node> AlterOperatorStmt
%type <node> AlterOwnerStmt
%type <node> AlterPolicyStmt
%type <node> AlterPublicationStmt
%type <node> AlterRoleOption
%type <node> AlterRoleSetStmt
%type <node> AlterRoleStmt
%type <node> AlterSequenceStmt
%type <node> AlterStatsStmt
%type <node> AlterSubscriptionStmt
%type <node> AlterSystemStmt
%type <node> AlterTSConfigurationStmt
%type <node> AlterTSDictionaryStmt
%type <node> AlterTableCmd
%type <node> AlterTableStmt
%type <node> AlterTablespaceStmt
%type <node> AlterTypeCmd
%type <node> AlterTypeStmt
%type <node> AlterUserMappingStmt
%type <node> AnalyzeStmt
%type <node> Assignment
%type <node> AuthIdent
%type <node> BeginEndTransactionStmt
%type <node> ByItem
%type <node> CallStmt
%type <node> CheckpointStmt
%type <node> ClosePortalStmt
%type <node> ClusterStmt
%type <node> ColConstraint
%type <node> ColConstraintElem
%type <node> ColumnDef
%type <node> ColumnOptions
%type <node> CommentStmt
%type <node> CommonFuncOptionItem
%type <node> CommonTableExpr
%type <node> CompositeTypeStmt
%type <node> ConstraintAttr
%type <node> ConstraintElem
%type <node> ConstraintsSetStmt
%type <node> CopyOptionItem
%type <node> CopyStmt
%type <node> CreateAmStmt
%type <node> CreateAsStmt
%type <node> CreateAsTarget
%type <node> CreateCastStmt
%type <node> CreateConversionStmt
%type <node> CreateDatabaseOptionItem
%type <node> CreateDatabaseStmt
%type <node> CreateDomainStmt
%type <node> CreateEnumStmt
%type <node> CreateEventTriggerStmt
%type <node> CreateExtensionOptionItem
%type <node> CreateExtensionStmt
%type <node> CreateFdwStmt
%type <node> CreateForeignServerStmt
%type <node> CreateForeignTableStmt
%type <node> CreateFuncOptionItem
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
%type <node> DeallocateStmt
%type <node> DeclareCursorStmt
%type <node> DefACLAction
%type <node> DefACLOption
%type <node> DefArg
%type <node> DefElem
%type <node> DefineStmt
%type <node> DeleteStmt
%type <node> DiscardStmt
%type <node> DoStmt
%type <node> DoStmtOptionItem
%type <node> DomainConstraint
%type <node> DomainConstraintElem
%type <node> DropCastStmt
%type <node> DropDatabaseStmt
%type <node> DropOpClassStmt
%type <node> DropOpFamilyStmt
%type <node> DropOption
%type <node> DropOwnedStmt
%type <node> DropRoleStmt
%type <node> DropServerStmt
%type <node> DropStmt
%type <node> DropSubscriptionStmt
%type <node> DropTablespaceStmt
%type <node> DropTransformStmt
%type <node> DropUserMappingStmt
%type <node> EmptyGroupingSet
%type <node> EventTriggerWhenItem
%type <node> ExecuteStmt
%type <node> ExplainStmt
%type <node> ExplainableStmt
%type <node> FDWOption
%type <node> FetchArgs
%type <node> FetchStmt
%type <node> Field
%type <node> ForLockingItem
%type <node> FuncArg
%type <node> FuncArgWithDefault
%type <node> FuncTable
%type <node> FunctionExprWindowless
%type <node> FunctionWithArgTypes
%type <node> GenericOptionArg
%type <node> GenericOptionElem
%type <node> GenericReset
%type <node> GenericSet
%type <node> GrantRoleOption
%type <node> GrantRoleOptionValue
%type <node> GrantRoleStmt
%type <node> GrantStmt
%type <node> Grantee
%type <node> GroupByItem
%type <node> GroupingSetsClause
%type <node> HashPartitionBoundOption
%type <node> ImportForeignSchemaStmt
%type <node> IndexElem
%type <node> IndirectionElem
%type <node> InsertColumnItem
%type <node> InsertRest
%type <node> InsertStmt
%type <node> InsertTarget
%type <node> IntoTableName
%type <node> JSONAggregateFunc
%type <node> JSONArgument
%type <node> JSONBehavior
%type <node> JSONFormatClause
%type <node> JSONNameAndValue
%type <node> JSONTableColumn
%type <node> JSONTableExpr
%type <node> JSONValueExpr
%type <node> JoinTable
%type <node> ListenStmt
%type <node> LoadStmt
%type <node> LockStmt
%type <node> MergeDelete
%type <node> MergeInsert
%type <node> MergeStmt
%type <node> MergeUpdate
%type <node> MergeWhenClause
%type <node> NotifyStmt
%type <node> NumericOnly
%type <node> OldAggrElem
%type <node> OpClassDrop
%type <node> OpClassItem
%type <node> OperatorDefArg
%type <node> OperatorDefElem
%type <node> OperatorWithArgTypes
%type <node> OptBinary
%type <node> OptCollationClause
%type <node> OptConstraintFromTable
%type <node> OptCopyDelimiter
%type <node> OptCycleClause
%type <node> OptGrantedBy
%type <node> OptIntoClause
%type <node> OptJSONBehaviorClause
%type <node> OptJSONFormatClause
%type <node> OptJSONReturningClause
%type <node> OptJSONTableOnError
%type <node> OptJSONTablePath
%type <node> OptOnConflictClause
%type <node> OptOrderByClause
%type <node> OptOverClause
%type <node> OptRoutineBody
%type <node> OptRowSecurityUsingClause
%type <node> OptRowSecurityWithCheckClause
%type <node> OptRuleActionStmt
%type <node> OptSearchClause
%type <node> OptTablespaceOwner
%type <node> OptTriggerWhen
%type <node> OptUtilityOptionArg
%type <node> OptWindowFrameClause
%type <node> OptWithClause
%type <node> OptWithinGroupClause
%type <node> OptXMLRootStandalone
%type <node> OrderByClause
%type <node> PartElem
%type <node> PartitionBoundExpr
%type <node> PartitionBoundSpecClause
%type <node> PreparableStmt
%type <node> PrepareStmt
%type <node> Privilege
%type <node> PrivilegeTarget
%type <node> PublicationObjSpec
%type <node> ReassignOwnedStmt
%type <node> RefreshMatViewStmt
%type <node> ReindexStmt
%type <node> RelOptionElem
%type <node> RelationExprWithOptionalAlias
%type <node> RemoveAggrStmt
%type <node> RemoveFuncStmt
%type <node> RemoveOperStmt
%type <node> RenameStmt
%type <node> ResetRest
%type <node> ResetStmt
%type <node> ResourceGroupOption
%type <node> ResourceGroupStmt
%type <node> ReturnStmt
%type <node> RevokeRoleStmt
%type <node> RevokeStmt
%type <node> RoleSpec
%type <node> RollupClause
%type <node> RoutineBodyStmt
%type <node> RowsFromItem
%type <node> RuleActionStmt
%type <node> RuleStmt
%type <node> SchemaStmt
%type <node> SecLabelStmt
%type <node> SelectClause
%type <node> SelectNoParens
%type <node> SelectStmt
%type <node> SelectWithParens
%type <node> SequenceOptionElem
%type <node> SetResetClause
%type <node> SetRest
%type <node> SetRestMore
%type <node> SetStatisticsValue
%type <node> SetStmt
%type <node> ShowStmt
%type <node> SimpleSelect
%type <node> Statement
%type <node> StatementWithoutBeginEndTransactions
%type <node> StatsParam
%type <node> TableConstraint
%type <node> TableElement
%type <node> TableFuncColumn
%type <node> TableFuncElement
%type <node> TableLikeClause
%type <node> TableName
%type <node> TableRef
%type <node> TablesampleClause
%type <node> TransactionModeItem
%type <node> TransactionStmt
%type <node> TriggerFuncArg
%type <node> TriggerTransition
%type <node> TruncateTableStmt
%type <node> TypedTableElement
%type <node> UnlistenStmt
%type <node> UpdateStmt
%type <node> UtilityOptionElem
%type <node> VacuumRelation
%type <node> VacuumStmt
%type <node> ValuesClause
%type <node> VarValue
%type <node> WhenClause
%type <node> WindowDefinition
%type <node> WindowSpec
%type <node> WithClause
%type <node> XMLAttributeElem
%type <node> XMLExistsArgument
%type <node> XMLNamespace
%type <node> XMLRootVersion
%type <node> XMLTable
%type <node> XMLTableColumn
%type <node> XMLTableColumnOption
%type <node> ZoneValue

// Semantic type: optionalText
%type <optText> CopyFileName

// Semantic type: partitionBound
%type <partitionBound> ForValues
%type <partitionBound> PartitionBoundSpec

// Semantic type: partitionSpecification
%type <partitionSpec> OptPartitionSpec
%type <partitionSpec> PartitionSpecRule

// Semantic type: selectLimit
%type <queryLimitParts> OptQueryLimitClause
%type <queryLimitParts> QueryLimitClause
%type <queryLimitParts> QueryLimitCountClause

// Semantic type: sourceAlias
%type <sourceAlias> AliasClause
%type <sourceAlias> OptFuncAliasClause
%type <sourceAlias> OptTableAsName

// Semantic type: tableSources
%type <tableSourceList> OptFromClause
%type <tableSourceList> OptUsingClause
%type <tableSourceList> TableRefList

// Semantic type: windowFrame
%type <frameExtent> WindowFrameExtent

// Semantic type: windowFrameBound
%type <frameBound> WindowFrameBound

// Semantic type: windowFrameExclusion
%type <frameExclusion> OptWindowFrameExclusion

// Semantic type: boolean
%type <flag> ConstraintsSetMode
%type <flag> CopyFrom
%type <flag> OptAllKeyword
%type <flag> OptAnalyze
%type <flag> OptConcurrently
%type <flag> OptDefault
%type <flag> OptForce
%type <flag> OptFreeze
%type <flag> OptFull
%type <flag> OptIdentityRestartClause
%type <flag> OptIfExists
%type <flag> OptIfNotExists
%type <flag> OptNo
%type <flag> OptNoInherit
%type <flag> OptNowait
%type <flag> OptOrReplace
%type <flag> OptOrdinality
%type <flag> OptProgram
%type <flag> OptRecheck
%type <flag> OptRowSecurityMode
%type <flag> OptRuleActionMode
%type <flag> OptTable
%type <flag> OptTimezone
%type <flag> OptTransactionChain
%type <flag> OptTriggerForSpec
%type <flag> OptTrusted
%type <flag> OptUnique
%type <flag> OptUniqueNullTreatment
%type <flag> OptVarying
%type <flag> OptVerbose
%type <flag> OptWithData
%type <flag> OptWithGrantOption
%type <flag> ResourceGroupType
%type <flag> TransitionOldOrNew
%type <flag> TransitionRowOrTable
%type <flag> TriggerForType

// Semantic type: joinType
%type <joinType> JoinType


%%

// Top-Level Entry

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
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Query / SELECT / SetOps / CTE / Window

RelationExprWithOptionalAlias:
	TableName %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableName Identifier
		{
		$$ = finishRelationAlias($1.(*ast.TableSource), syntaxIdent(yylex, $2, yyS[yypt].span), yyVAL.span)
		}
	| TableName asKeyword Identifier
		{
		$$ = finishRelationAlias($1.(*ast.TableSource), syntaxIdent(yylex, $3, yyS[yypt].span), yyVAL.span)
		}
	;

XMLTable:
	xmlTableKeyword '(' PrimaryExpr XMLExistsArgument columnsKeyword XMLTableColumnList ')'
		{
		table := &ast.XMLTableExpr{RowExpr: exprOrNil($3), DocExpr: exprOrNil($4), Columns: xmlTableColumns($6)}
		$$ = table
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| xmlTableKeyword '(' xmlNamespacesKeyword '(' XMLNamespaceList ')' ',' PrimaryExpr XMLExistsArgument columnsKeyword XMLTableColumnList ')'
		{
		table := &ast.XMLTableExpr{RowExpr: exprOrNil($8), DocExpr: exprOrNil($9), Columns: xmlTableColumns($11), Namespaces: xmlNamespaces($5)}
		$$ = table
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLTableColumnList:
	XMLTableColumn
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| XMLTableColumnList ',' XMLTableColumn
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

XMLTableColumn:
	Identifier Typename
		{
		$$ = buildXMLTableColumn($1, $2, nil, yyVAL.span)
		}
	| Identifier Typename XMLTableColumnOptionList
		{
		$$ = buildXMLTableColumn($1, $2, $3, yyVAL.span)
		}
	| Identifier forKeyword ordinalityKeyword
		{
		column := &ast.XMLTableColumn{Name: $1, ForOrdinality: true}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLTableColumnOptionList:
	XMLTableColumnOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| XMLTableColumnOptionList XMLTableColumnOption
		{
		$$ = appendList($1, $2)
		$$.SetSpan(yyVAL.span)
		}
	;

XMLTableColumnOption:
	identifierToken RestrictedExpr
		{
		if $1 == "__pg__is_not_null" {
			syntaxErrorAt(yylex, fmt.Sprintf("option name \"%s\" cannot be used in XMLTABLE", $1), yyS[yypt-1].span)
		}
		$$ = buildXMLTableColumnOption($1, $2, yyVAL.span)
		}
	| defaultKeyword RestrictedExpr
		{
		$$ = buildXMLTableColumnOption("default", $2, yyVAL.span)
		}
	| notKeyword nullKeyword
		{
		$$ = buildXMLTableColumnOption("not null", ast.NewValueExpr(true), yyVAL.span)
		}
	| nullKeyword
		{
		$$ = buildXMLTableColumnOption("not null", ast.NewValueExpr(false), yyVAL.span)
		}
	| pathKeyword RestrictedExpr
		{
		$$ = buildXMLTableColumnOption("path", $2, yyVAL.span)
		}
	;

XMLNamespaceList:
	XMLNamespace
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| XMLNamespaceList ',' XMLNamespace
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

XMLNamespace:
	RestrictedExpr asKeyword ColLabel
		{
		namespace := &ast.XMLTableNamespace{Expr: exprOrNil($1), Name: $3}
		$$ = namespace
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword RestrictedExpr
		{
		namespace := &ast.XMLTableNamespace{Expr: exprOrNil($2)}
		$$ = namespace
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONTableExpr:
	jsonTableKeyword '(' JSONValueExpr ',' Expr OptJSONTablePathName OptJSONPassingClause columnsKeyword '(' JSONTableColumnList ')' OptJSONTableOnError ')'
		{
		$$ = buildJSONTable(yylex, $3, $5, $6, $7, $10, $12, loc.Cover(yyS[yypt-8].span, yyS[yypt-7].span), yyVAL.span)
		if $6 != "" {
			$$.(*ast.JSONTableExpr).PathSpec.NameLocation = ast.ParseLoc(yyS[yypt-7].span.Start)
		}
		}
	;

OptJSONTablePathName:
	asKeyword Identifier
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

JSONTableColumnList:
	JSONTableColumn
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| JSONTableColumnList ',' JSONTableColumn
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

JSONTableColumn:
	Identifier forKeyword ordinalityKeyword
		{
		column := &ast.JSONTableColumn{ColType: "ordinality", Name: $1}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier Typename OptJSONTablePath OptJSONWrapperBehavior OptJSONQuotesClause OptJSONBehaviorClause
		{
		$$ = finishJSONTableValueColumn(&ast.JSONTableColumn{ColType: "regular", Name: $1, TypeName: $2}, $3, $4, $5, $6, yyVAL.span)
		}
	| Identifier Typename JSONFormatClause OptJSONTablePath OptJSONWrapperBehavior OptJSONQuotesClause OptJSONBehaviorClause
		{
		$$ = finishJSONTableValueColumn(&ast.JSONTableColumn{ColType: "formatted", Name: $1, TypeName: $2, Format: $3.(*ast.JsonFormat)}, $4, $5, $6, $7, yyVAL.span)
		}
	| Identifier Typename existsKeyword OptJSONTablePath OptJSONTableOnError
		{
		column := &ast.JSONTableColumn{ColType: "exists", Name: $1, TypeName: $2, PathSpec: jsonTablePathSpec($4), OnError: asJsonBehavior($5)}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nestedKeyword OptPath SConst columnsKeyword '(' JSONTableColumnList ')'
		{
		column := &ast.JSONTableColumn{ColType: "nested", PathSpec: newJSONTableStringPath($3, "", yyS[yypt-4].span, yyS[yypt-4].span), Columns: jsonTableColumns($6)}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nestedKeyword OptPath SConst asKeyword Identifier columnsKeyword '(' JSONTableColumnList ')'
		{
		path := newJSONTableStringPath($3, $5, yyS[yypt-6].span, loc.Cover(yyS[yypt-6].span, yyS[yypt-4].span))
		path.NameLocation = ast.ParseLoc(yyS[yypt-4].span.Start)
		column := &ast.JSONTableColumn{ColType: "nested", PathSpec: path, Columns: jsonTableColumns($8)}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONTablePath:
	pathKeyword SConst
		{
		$$ = newJSONTableStringPath($2, "", yyS[yypt].span, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptPath:
	pathKeyword
		{
		$$ = ""
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

OptNullsOrder:
	nullsLookaheadToken firstKeyword
		{
		$$ = int64(ast.SORTBY_NULLS_FIRST)
		}
	| nullsLookaheadToken lastKeyword
		{
		$$ = int64(ast.SORTBY_NULLS_LAST)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.SORTBY_NULLS_DEFAULT)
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
		$$ = setSelectOptions(yylex, $1, $2, nil, nil)
		$$.SetSpan(yyVAL.span)
		}
	| SelectClause OptOrderByClause ForLockingClause OptQueryLimitClause
		{
		$$ = setSelectOptions(yylex, $1, $2, $3, $4)
		$$.SetSpan(yyVAL.span)
		}
	| SelectClause OptOrderByClause QueryLimitClause OptForLockingClause
		{
		$$ = setSelectOptions(yylex, $1, $2, $4, $3)
		$$.SetSpan(yyVAL.span)
		}
	| WithClause SelectClause
		{
		$$ = attachQueryWith($2, $1)
		$$.SetSpan(yyVAL.span)
		}
	| WithClause SelectClause OrderByClause
		{
		$$ = setSelectOptions(yylex, attachQueryWith($2, $1), $3, nil, nil)
		$$.SetSpan(yyVAL.span)
		}
	| WithClause SelectClause OptOrderByClause ForLockingClause OptQueryLimitClause
		{
		$$ = setSelectOptions(yylex, attachQueryWith($2, $1), $3, $4, $5)
		$$.SetSpan(yyVAL.span)
		}
	| WithClause SelectClause OptOrderByClause QueryLimitClause OptForLockingClause
		{
		$$ = setSelectOptions(yylex, attachQueryWith($2, $1), $3, $5, $4)
		$$.SetSpan(yyVAL.span)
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
	selectKeyword OptAllKeyword OptFieldList OptIntoClause OptFromClause OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = buildSelectCore(yylex, $3, yyS[yypt-6].span, false, nil, $5, $6, $7, $8, $9, $4, yyS[yypt-4].span, yyVAL.span)
		}
	| selectKeyword DistinctClause FieldList OptIntoClause OptFromClause OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = buildSelectCore(yylex, $3, yyS[yypt-6].span, true, $2, $5, $6, $7, $8, $9, $4, yyS[yypt-4].span, yyVAL.span)
		}
	| SelectClause unionKeyword OptSetQuantifier SelectClause
		{
		$$ = buildSetOp($1, $4, ast.Union, $3 == SET_QUANTIFIER_ALL, yyVAL.span)
		}
	| SelectClause intersectKeyword OptSetQuantifier SelectClause
		{
		$$ = buildSetOp($1, $4, ast.Intersect, $3 == SET_QUANTIFIER_ALL, yyVAL.span)
		}
	| SelectClause exceptKeyword OptSetQuantifier SelectClause
		{
		$$ = buildSetOp($1, $4, ast.Except, $3 == SET_QUANTIFIER_ALL, yyVAL.span)
		}
	| ValuesClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword TableName
		{
		$$ = buildTableStmt($2, yyVAL.span)
		}
	;

ValuesClause:
	valuesKeyword '(' ExprList ')'
		{
		$$ = buildValuesStmt(nil, $3, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyVAL.span)
		}
	| ValuesClause ',' '(' ExprList ')'
		{
		$$ = buildValuesStmt($1, $4, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyVAL.span)
		}
	;

OptAllKeyword:
	allKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

DistinctClause:
	distinctKeyword
		{
		$$ = nil
		}
	| distinctKeyword onKeyword '(' ExprList ')'
		{
		$$ = $4
		}
	;

OptSetQuantifier:
	allKeyword
		{
		$$ = SET_QUANTIFIER_ALL
		}
	| distinctKeyword
		{
		$$ = SET_QUANTIFIER_DISTINCT
		}
	|
	/* EMPTY */
		{
		$$ = SET_QUANTIFIER_DEFAULT
		}
	;

// WITH clause (Common Table Expressions)
OptWithClause:
	WithClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WithClause:
	withKeyword CommonTableExprList
		{
		$$ = buildWithClause($2, false, yyVAL.span)
		}
	| withLookaheadToken CommonTableExprList
		{
		$$ = buildWithClause($2, false, yyVAL.span)
		}
	| withKeyword recursiveKeyword CommonTableExprList
		{
		$$ = buildWithClause($3, true, yyVAL.span)
		}
	;

CommonTableExprList:
	CommonTableExpr
		{
		$$ = []ast.CTENode{$1.(ast.CTENode)}
		}
	| CommonTableExprList ',' CommonTableExpr
		{
		$$ = append($1, $3.(ast.CTENode))
		}
	;

CommonTableExpr:
	Identifier asKeyword OptMaterialized '(' PreparableStmt ')' OptSearchClause OptCycleClause
		{
		$$ = buildCommonTableExpr(syntaxIdent(yylex, $1, yyS[yypt-7].span), nil, $5.(ast.StmtNode), $3, $7, $8, yyVAL.span)
		}
	| Identifier '(' NameList ')' asKeyword OptMaterialized '(' PreparableStmt ')' OptSearchClause OptCycleClause
		{
		$$ = buildCommonTableExpr(syntaxIdent(yylex, $1, yyS[yypt-10].span), syntaxIdents(yylex, $3), $8.(ast.StmtNode), $6, $10, $11, yyVAL.span)
		}
	;

OptMaterialized:
	materializedKeyword
		{
		$$ = int64(ast.CTEMaterializeAlways)
		}
	| notKeyword materializedKeyword
		{
		$$ = int64(ast.CTEMaterializeNever)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.CTEMaterializeDefault)
		}
	;

OptSearchClause:
	searchKeyword depthKeyword firstKeyword byKeyword ColumnList setKeyword Identifier
		{
		$$ = buildCTESearchClause($5, false, $7, yyVAL.span)
		}
	| searchKeyword breadthKeyword firstKeyword byKeyword ColumnList setKeyword Identifier
		{
		$$ = buildCTESearchClause($5, true, $7, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCycleClause:
	cycleKeyword ColumnList setKeyword Identifier toKeyword ExprConst defaultKeyword ExprConst usingKeyword Identifier
		{
		$$ = buildCTECycleClause($2, $4, $6, $8, $10, yyVAL.span)
		}
	| cycleKeyword ColumnList setKeyword Identifier usingKeyword Identifier
		{
		$$ = buildCTECycleClause($2, $4, makeBoolAConst(1), makeBoolAConst(0), $6, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptFieldList:
	FieldList
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

OptIntoClause:
	intoKeyword IntoTableName
		{
		$$ = buildIntoClause(yylex, $2, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

IntoTableName:
	temporaryKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $3, 't', yyVAL.span)
		}
	| tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $3, 't', yyVAL.span)
		}
	| localKeyword temporaryKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $4, 't', yyVAL.span)
		}
	| localKeyword tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $4, 't', yyVAL.span)
		}
	| globalKeyword temporaryKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $4, 't', yyVAL.span)
		}
	| globalKeyword tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $4, 't', yyVAL.span)
		}
	| unloggedKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $3, 'u', yyVAL.span)
		}
	| tableKeyword RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $2, 'p', yyVAL.span)
		}
	| RelationNameParts
		{
		$$ = buildIntoTableName(yylex, $1, 'p', yyVAL.span)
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
	Expr asKeyword ColLabel
		{
		$$ = buildSelectItem($1, syntaxIdent(yylex, $3, yyS[yypt].span), yyVAL.span)
		}
	| Expr identifierToken
		{
		$$ = buildSelectItem($1, syntaxIdent(yylex, $2, yyS[yypt].span), yyVAL.span)
		}
	| Expr
		{
		$$ = buildSelectItem($1, lex.Ident{Span: loc.InvalidSpan()}, yyVAL.span)
		}
	| '*'
		{
		$$ = buildWildcardSelectItem(ast.QualifiedName{}, yyVAL.span)
		}
	;

// FROM clause
OptFromClause:
	fromKeyword TableRefList
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

TableRefList:
	TableRef
		{
		$$ = []ast.ResultSetNode{$1.(ast.ResultSetNode)}
		}
	| TableRefList ',' TableRef
		{
		$$ = append($1, $3.(ast.ResultSetNode))
		}
	;

TableRef:
	TableName OptTableAsName
		{
		$$ = finishTableSource($1.(*ast.TableSource), $2, yyVAL.span)
		}
	| SelectWithParens OptTableAsName
		{
		$$ = applySourceAlias(newTableSource($1.(ast.ResultSetNode), yyVAL.span), $2)
		}
	| JoinTable
		{
		$$ = $1
		$$.SetSpan(yyVAL.span)
		}
	| TableName OptTableAsName TablesampleClause
		{
		$$ = finishSampledTableSource($1.(*ast.TableSource), $2, $3, yyVAL.span)
		}
	| FuncTable OptFuncAliasClause
		{
		$$ = finishTableSource($1.(*ast.TableSource), $2, yyVAL.span)
		}
	| lateralKeyword FuncTable OptFuncAliasClause
		{
		table := $2.(*ast.TableSource)
		table.Lateral = true
		$$ = finishTableSource(table, $3, yyVAL.span)
		}
	| lateralKeyword SelectWithParens OptTableAsName
		{
		table := newTableSource($2.(ast.ResultSetNode), yyVAL.span)
		table.Lateral = true
		$$ = applySourceAlias(table, $3)
		}
	| '(' JoinTable ')' OptTableAsName
		{
		$$ = applySourceAlias(newTableSource($2.(ast.ResultSetNode), yyVAL.span), $4)
		}
	| XMLTable OptTableAsName
		{
		$$ = applySourceAlias(newTableSource($1.(ast.ResultSetNode), yyVAL.span), $2)
		}
	| lateralKeyword XMLTable OptTableAsName
		{
		table := newTableSource($2.(ast.ResultSetNode), yyVAL.span)
		table.Lateral = true
		$$ = applySourceAlias(table, $3)
		}
	| JSONTableExpr OptTableAsName
		{
		$$ = applySourceAlias(newTableSource($1.(ast.ResultSetNode), yyVAL.span), $2)
		}
	| lateralKeyword JSONTableExpr OptTableAsName
		{
		table := newTableSource($2.(ast.ResultSetNode), yyVAL.span)
		table.Lateral = true
		$$ = applySourceAlias(table, $3)
		}
	;

JoinTable:
	TableRef crossKeyword joinKeyword TableRef
		{
		$$ = buildJoin($1, $4, pkast.JoinTypeCross, nil, false, yyVAL.span)
		}
	| TableRef JoinType joinKeyword TableRef JoinQual
		{
		$$ = buildJoin($1, $4, $2, $5, false, yyVAL.span)
		}
	| TableRef joinKeyword TableRef JoinQual
		{
		$$ = buildJoin($1, $3, pkast.JoinTypeInner, $4, false, yyVAL.span)
		}
	| TableRef naturalKeyword JoinType joinKeyword TableRef
		{
		$$ = buildJoin($1, $5, $3, nil, true, yyVAL.span)
		}
	| TableRef naturalKeyword joinKeyword TableRef
		{
		$$ = buildJoin($1, $4, pkast.JoinTypeInner, nil, true, yyVAL.span)
		}
	;

JoinType:
	fullKeyword OptOuter
		{
		$$ = pkast.JoinTypeFull
		}
	| leftKeyword OptOuter
		{
		$$ = pkast.JoinTypeLeft
		}
	| rightKeyword OptOuter
		{
		$$ = pkast.JoinTypeRight
		}
	| innerKeyword
		{
		$$ = pkast.JoinTypeInner
		}
	;

OptOuter:
	outerKeyword
		{

		}
	|
	/* EMPTY */
		{

		}
	;

JoinQual:
	usingKeyword '(' NameList ')' OptTableAsName
		{
		$$ = buildJoinUsing(yylex, $3, $5)
		}
	| onKeyword Expr
		{
		$$ = &joinQualification{on: $2}
		}
	;

TableName:
	RelationNameParts
		{
		$$ = newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $1)...)), yyVAL.span)
		}
	| RelationNameParts '*'
		{
		$$ = newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $1)...)), yyVAL.span)
		}
	| onlyKeyword RelationNameParts
		{
		table := newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $2)...)), yyVAL.span)
		table.Only = true
		$$ = table
		}
	| onlyKeyword '(' RelationNameParts ')'
		{
		table := newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $3)...)), yyVAL.span)
		table.Only = true
		$$ = table
		}
	;

OptTableAsName:
	AliasClause
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

OptFuncAliasClause:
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
	|
	/* EMPTY */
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
	FunctionExprWindowless OptOrdinality
		{
		$$ = newTableSource(&ast.TableFunction{Expr: $1.(ast.ExprNode), WithOrdinality: $2}, yyVAL.span)
		}
	| rowsKeyword fromKeyword '(' RowsFromList ')' OptOrdinality
		{
		$$ = newTableSource(&ast.RowsFromExpr{Functions: rowsFromFunctions($4), WithOrdinality: $6}, yyVAL.span)
		}
	;

RowsFromList:
	RowsFromItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RowsFromList ',' RowsFromItem
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

RowsFromItem:
	FunctionExprWindowless OptColumnDefinitionList
		{
		$$ = buildRowsFromItem($1.(ast.ExprNode), $2, yyVAL.span)
		}
	;

OptColumnDefinitionList:
	asKeyword '(' TableFuncElementList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptOrdinality:
	withLookaheadToken ordinalityKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

TablesampleClause:
	tablesampleKeyword FunctionName '(' ExprList ')' OptRepeatableClause
		{
		$$ = buildTableSample($2, $4, $6, yyVAL.span)
		}
	;

OptRepeatableClause:
	repeatableKeyword '(' Expr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// optional WHERE clause
OptWhereClause:
	whereKeyword Expr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

OptWhereOrCurrentOfClause:
	whereKeyword Expr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| whereKeyword currentKeyword ofKeyword CursorName
		{
		$$ = &ast.CurrentOfExpr{CursorName: $4}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// GROUP BY clause
OptGroupByClause:
	groupKeyword byKeyword OptSetQuantifier GroupByList
		{
		$$ = &GroupClause{Distinct: $3 == SET_QUANTIFIER_DISTINCT, List: $4, Span: yyVAL.span}
		}
	|
	/* EMPTY */
		{
		$$ = &GroupClause{}
		}
	;

GroupByList:
	GroupByItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| GroupByList ',' GroupByItem
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

GroupByItem:
	Expr
		{
		$$ = buildGroupItem($1, nil, yyVAL.span)
		}
	| EmptyGroupingSet
		{
		$$ = buildGroupItem(nil, $1.(*ast.GroupingSet), yyVAL.span)
		}
	| CubeClause
		{
		$$ = buildGroupItem(nil, $1.(*ast.GroupingSet), yyVAL.span)
		}
	| RollupClause
		{
		$$ = buildGroupItem(nil, $1.(*ast.GroupingSet), yyVAL.span)
		}
	| GroupingSetsClause
		{
		$$ = buildGroupItem(nil, $1.(*ast.GroupingSet), yyVAL.span)
		}
	;

EmptyGroupingSet:
	'(' ')'
		{
		$$ = buildGroupingSet(ast.GroupingSetEmpty, nil, yyVAL.span)
		}
	;

CubeClause:
	cubeKeyword '(' ExprList ')'
		{
		$$ = buildGroupingSet(ast.GroupingSetCube, [][]ast.ExprNode{$3}, yyVAL.span)
		}
	;

RollupClause:
	rollupKeyword '(' ExprList ')'
		{
		$$ = buildGroupingSet(ast.GroupingSetRollup, [][]ast.ExprNode{$3}, yyVAL.span)
		}
	;

GroupingSetsClause:
	groupingKeyword setsKeyword '(' GroupByList ')'
		{
		$$ = groupingSetsFromList($4, yyVAL.span)
		}
	;

// HAVING clause
OptHavingClause:
	havingKeyword Expr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// Sort clause
OrderByClause:
	orderKeyword byKeyword ByItemList
		{
		$$ = orderByFromList($3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// optional ORDER BY clause
OptOrderByClause:
	OrderByClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ByItemList:
	ByItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ByItemList ',' ByItem
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

ByItem:
	Expr usingKeyword QualAllOp OptNullsOrder
		{
		$$ = buildOrderItem($1, operatorName($3), int64(ast.SORTBY_DEFAULT), $4, yyVAL.span)
		}
	| Expr OptSortDirection OptNullsOrder
		{
		$$ = buildOrderItem($1, "", $2, $3, yyVAL.span)
		}
	;

OptSortDirection:
	ascKeyword
		{
		$$ = int64(ast.SORTBY_ASC)
		}
	| descKeyword
		{
		$$ = int64(ast.SORTBY_DESC)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.SORTBY_DEFAULT)
		}
	;

QueryLimitClause:
	QueryLimitCountClause QueryOffsetClause
		{
		$$ = $1
		$$.LimitOffset = $2
		$$.Span = yyVAL.span
		}
	| QueryOffsetClause QueryLimitCountClause
		{
		$$ = $2
		$$.LimitOffset = $1
		$$.Span = yyVAL.span
		}
	| QueryLimitCountClause
		{
		$$ = $1
		}
	| QueryOffsetClause
		{
		$$ = buildSelectLimit($1, nil, ast.LIMIT_OPTION_COUNT, yyVAL.span)
		}
	;

QueryLimitCountClause:
	limitKeyword QueryLimitValue
		{
		$$ = buildSelectLimit(nil, $2, ast.LIMIT_OPTION_COUNT, yyVAL.span)
		}
	| limitKeyword QueryLimitValue ',' QueryOffsetValue
		{
		/* PostgreSQL disallows this syntax with an error, but we parse it.
		 * The LIMIT #,# syntax is deprecated. */
		$$ = buildSelectLimit($2, $4, ast.LIMIT_OPTION_COUNT, yyVAL.span)
		}
	| fetchKeyword FirstOrNext QueryFetchFirstValue RowOrRows onlyKeyword
		{
		$$ = buildSelectLimit(nil, $3, ast.LIMIT_OPTION_COUNT, yyVAL.span)
		}
	| fetchKeyword FirstOrNext QueryFetchFirstValue RowOrRows withKeyword tiesKeyword
		{
		$$ = buildSelectLimit(nil, $3, ast.LIMIT_OPTION_WITH_TIES, yyVAL.span)
		}
	| fetchKeyword FirstOrNext RowOrRows onlyKeyword
		{
		$$ = buildSelectLimit(nil, ast.NewValueExpr(int64(1)), ast.LIMIT_OPTION_COUNT, yyVAL.span)
		}
	| fetchKeyword FirstOrNext RowOrRows withKeyword tiesKeyword
		{
		$$ = buildSelectLimit(nil, ast.NewValueExpr(int64(1)), ast.LIMIT_OPTION_WITH_TIES, yyVAL.span)
		}
	;

QueryOffsetClause:
	offsetKeyword QueryOffsetValue
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| offsetKeyword QueryFetchFirstValue RowOrRows
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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

QueryLimitValue:
	Expr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

QueryOffsetValue:
	Expr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

QueryFetchFirstValue:
	PrimaryExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '+' PrimaryExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '-' PrimaryExpr
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

OptQueryLimitClause:
	QueryLimitClause
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

/*
 * Locking clause (FOR UPDATE/SHARE etc)
 */
ForLockingClause:
	ForLockingItemList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| forKeyword readKeyword onlyKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptForLockingClause:
	ForLockingClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ForLockingItemList:
	ForLockingItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ForLockingItemList ForLockingItem
		{
		$$ = appendList($1, $2)
		$$.SetSpan(yyVAL.span)
		}
	;

ForLockingItem:
	ForLockingStrength OptLockedRelsList OptLockWaitPolicy
		{
		$$ = buildLockingClause($2, $1, $3, yyVAL.span)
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

OptLockedRelsList:
	ofKeyword RelationNameList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptLockWaitPolicy:
	nowaitKeyword
		{
		$$ = int64(ast.LockWaitError)
		}
	| skipKeyword lockedKeyword
		{
		$$ = int64(ast.LockWaitSkip)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.LockWaitBlock)
		}
	;

OptWithinGroupClause:
	withinKeyword groupKeyword '(' OrderByClause ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptOverClause:
	overKeyword WindowSpec
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| overKeyword Identifier
		{
		$$ = buildWindowAlias(syntaxIdent(yylex, $2, yyS[yypt].span), yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// optional WINDOW clause
OptWindowClause:
	windowKeyword WindowDefinitionList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

WindowDefinitionList:
	WindowDefinition
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| WindowDefinitionList ',' WindowDefinition
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

WindowDefinition:
	Identifier asKeyword WindowSpec
		{
		$$ = nameWindowSpec($3.(*ast.WindowSpec), syntaxIdent(yylex, $1, yyS[yypt-2].span), yyVAL.span)
		}
	;

WindowSpec:
	'(' OptExistingWindowName OptWindowPartitionClause OptOrderByClause OptWindowFrameClause ')'
		{
		$$ = buildWindowSpec(syntaxIdent(yylex, $2, yyS[yypt-4].span), $3, $4, $5, yyS[yypt-3].span, yyVAL.span)
		}
	;

OptExistingWindowName:
	Identifier
		{
		$$ = $1
		}
	|
	/* EMPTY */             %prec operatorToken
		{
		$$ = ""
		}
	;

OptWindowPartitionClause:
	partitionKeyword byKeyword ExprList
		{
		$$ = $3
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

OptWindowFrameClause:
	rangeKeyword WindowFrameExtent OptWindowFrameExclusion
		{
		$$ = buildWindowFrameClause(ast.Ranges, $2, $3, yyVAL.span)
		}
	| rowsKeyword WindowFrameExtent OptWindowFrameExclusion
		{
		$$ = buildWindowFrameClause(ast.Rows, $2, $3, yyVAL.span)
		}
	| groupsKeyword WindowFrameExtent OptWindowFrameExclusion
		{
		$$ = buildWindowFrameClause(ast.Groups, $2, $3, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

WindowFrameExtent:
	WindowFrameBound
		{
		$$ = buildWindowFrameExtent($1, nil)
		}
	| betweenKeyword WindowFrameBound andKeyword WindowFrameBound
		{
		$$ = buildWindowFrameExtent($2, $4)
		}
	;

WindowFrameBound:
	unboundedKeyword precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, true, nil, yyVAL.span)
		}
	| unboundedKeyword followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, true, nil, yyVAL.span)
		}
	| currentKeyword rowKeyword
		{
		$$ = buildWindowFrameBound(ast.CurrentRow, false, nil, yyVAL.span)
		}
	| Expr precedingKeyword
		{
		$$ = buildWindowFrameBound(ast.Preceding, false, $1, yyVAL.span)
		}
	| Expr followingKeyword
		{
		$$ = buildWindowFrameBound(ast.Following, false, $1, yyVAL.span)
		}
	;

OptWindowFrameExclusion:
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
	|
	/* EMPTY */
		{
		$$ = pkast.WindowFrameExcludeNone
		}
	;

RelationExprList:
	TableName
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RelationExprList ',' TableName
		{
		$$ = appendList($1, $3)
		$$.SetSpan(yyVAL.span)
		}
	;

// DML (INSERT/UPDATE/DELETE)

// Data manipulation statements
// INSERT statement
InsertStmt:
	OptWithClause insertKeyword intoKeyword InsertTarget InsertRest OptOnConflictClause OptReturningClause
		{
		$$ = finishInsertStmt($5.(*ast.InsertStmt), $4, $6, $7, $1, yyVAL.span)
		}
	;

InsertTarget:
	RelationNameParts
		{
		$$ = newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $1)...)), yyVAL.span)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| RelationNameParts asKeyword Identifier
		{
		target := newTableSource(syntaxTableName(syntaxName(syntaxIdents(yylex, $1)...)), yyVAL.span)
		target.Alias = syntaxIdent(yylex, $3, yyS[yypt].span)
		$$ = target
		}
	;

InsertRest:
	SelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Query: $1.(ast.QueryNode)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| overridingKeyword OverrideKind valueKeyword SelectStmt
		{
		$$ = &ast.InsertStmt{Override: ast.OverridingKind($2), BaseInsertStmt: pkast.BaseInsertStmt{Query: $4.(ast.QueryNode)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' SelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: $2, Query: $4.(ast.QueryNode)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword SelectStmt
		{
		$$ = &ast.InsertStmt{Override: ast.OverridingKind($5), BaseInsertStmt: pkast.BaseInsertStmt{Columns: $2, Query: $7.(ast.QueryNode)}}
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
	Identifier OptIndirectionList
		{
		$$ = buildInsertColumn(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-1].span)), $2, yyVAL.span)
		}
	;

OptOnConflictClause:
	onKeyword conflictKeyword doKeyword nothingKeyword
		{
		$$ = &ast.OnConflictClause{DoNothing: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword doKeyword updateKeyword setKeyword AssignmentList OptWhereClause
		{
		$$ = &ast.OnConflictClause{UpdateList: $6, UpdateWhere: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword onKeyword constraintKeyword Identifier doKeyword nothingKeyword
		{
		$$ = &ast.OnConflictClause{Constraint: $5, DoNothing: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword onKeyword constraintKeyword Identifier doKeyword updateKeyword setKeyword AssignmentList OptWhereClause
		{
		$$ = &ast.OnConflictClause{Constraint: $5, UpdateList: $9, UpdateWhere: $10}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword '(' IndexParamList ')' OptWhereClause doKeyword nothingKeyword
		{
		$$ = &ast.OnConflictClause{IndexCols: indexElemColNames($4), TargetWhere: $6, DoNothing: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| onKeyword conflictKeyword '(' IndexParamList ')' OptWhereClause doKeyword updateKeyword setKeyword AssignmentList OptWhereClause
		{
		$$ = &ast.OnConflictClause{IndexCols: indexElemColNames($4), TargetWhere: $6, UpdateList: $10, UpdateWhere: $11}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptReturningClause:
	returningKeyword FieldList
		{
		$$ = $2
		}
	|
	/* EMPTY */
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
	'(' InsertColumnList ')' '=' Expr
		{
		$$ = buildAssignment(rowAssignmentTarget($2), $5, yyVAL.span)
		}
	| Identifier '=' Expr
		{
		$$ = buildAssignment(columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-2].span)), yyS[yypt-2].span), $3, yyVAL.span)
		}
	| Identifier IndirectionList '=' Expr
		{
		$$ = buildAssignment(&ast.A_Indirection{Arg: columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt-3].span)), yyS[yypt-3].span), Indirection: $2}, $4, yyVAL.span)
		}
	;

// UPDATE statement
UpdateStmt:
	OptWithClause updateKeyword RelationExprWithOptionalAlias setKeyword AssignmentList OptFromClause OptWhereOrCurrentOfClause OptReturningClause
		{
		$$ = buildUpdateStmt($3, $5, $6, $7, $8, $1, yyVAL.span)
		}
	;

// DELETE statement
DeleteStmt:
	OptWithClause deleteKeyword fromKeyword RelationExprWithOptionalAlias OptUsingClause OptWhereOrCurrentOfClause OptReturningClause
		{
		$$ = buildDeleteStmt($4, $5, $6, $7, $1, yyVAL.span)
		}
	;

OptUsingClause:
	usingKeyword TableRefList
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

// MERGE INTO
MergeStmt:
	OptWithClause mergeKeyword intoKeyword RelationExprWithOptionalAlias usingKeyword TableRef onKeyword Expr MergeWhenList OptReturningClause
		{
		$$ = buildMergeStmt($4, $6, $8, $9, $10, $1, yyVAL.span)
		}
	;

MergeWhenList:
	MergeWhenClause
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| MergeWhenList MergeWhenClause
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

MergeWhenClause:
	MergeWhenTgtMatched OptMergeWhenCondition thenKeyword MergeUpdate
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), $1, $2, yyVAL.span)
		}
	| MergeWhenTgtMatched OptMergeWhenCondition thenKeyword MergeDelete
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), $1, $2, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword MergeInsert
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), $1, $2, yyVAL.span)
		}
	| MergeWhenTgtMatched OptMergeWhenCondition thenKeyword doKeyword nothingKeyword
		{
		$$ = finishMergeWhen(&ast.MergeWhenClause{}, $1, $2, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword doKeyword nothingKeyword
		{
		$$ = finishMergeWhen(&ast.MergeWhenClause{}, $1, $2, yyVAL.span)
		}
	;

MergeWhenTgtMatched:
	whenKeyword matchedKeyword
		{
		$$ = int64(ast.MERGE_WHEN_MATCHED)
		}
	| whenKeyword notKeyword matchedKeyword byKeyword sourceKeyword
		{
		$$ = int64(ast.MERGE_WHEN_NOT_MATCHED_BY_SOURCE)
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
	;

OptMergeWhenCondition:
	andKeyword Expr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

MergeUpdate:
	updateKeyword setKeyword AssignmentList
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenMatchedUpdate, UpdateList: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeDelete:
	deleteKeyword
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenMatchedDelete}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeInsert:
	insertKeyword MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Values: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword overridingKeyword OverrideKind valueKeyword MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Override: ast.OverridingKind($3), Values: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Columns: $3, Values: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Override: ast.OverridingKind($6), Columns: $3, Values: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword defaultKeyword valuesKeyword
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

MergeValuesClause:
	valuesKeyword '(' ExprList ')'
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

// Expressions & Predicates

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
		$$ = buildNumericOnlyFloat($1, false, yyVAL.span)
		}
	| '+' floatLiteralToken
		{
		$$ = buildNumericOnlyFloat($2, false, yyVAL.span)
		}
	| '-' floatLiteralToken
		{
		$$ = buildNumericOnlyFloat($2, true, yyVAL.span)
		}
	| SignedIconst
		{
		$$ = &ast.Integer{Ival: int64($1)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

NumericOnlyList:
	NumericOnly
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| NumericOnlyList ',' NumericOnly
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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

// any_operator, all_Op, MathOp, qual_all_Op
AnyOperator:
	AllOp
		{
		$$ = buildOperatorName(nil, $1, yyS[yypt].span, yyVAL.span)
		}
	| QualifiedNameParts '.' AllOp
		{
		$$ = buildOperatorName($1, $3, yyS[yypt].span, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

QualOp:
	operatorToken
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// Expressions
Expr:
	PrimaryExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '+' Expr
		{
		$$ = buildBinaryExpr(opcode.Plus, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '-' Expr
		{
		$$ = buildBinaryExpr(opcode.Minus, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '*' Expr
		{
		$$ = buildBinaryExpr(opcode.Mul, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '/' Expr
		{
		$$ = buildBinaryExpr(opcode.Div, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '%' Expr
		{
		$$ = buildBinaryExpr(opcode.Mod, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '^' Expr
		{
		$$ = buildBinaryExpr(opcode.Power, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '<' Expr
		{
		$$ = buildBinaryExpr(opcode.LT, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '>' Expr
		{
		$$ = buildBinaryExpr(opcode.GT, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '=' Expr
		{
		$$ = buildBinaryExpr(opcode.EQ, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr lessEqualToken Expr
		{
		$$ = buildBinaryExpr(opcode.LE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr greaterEqualToken Expr
		{
		$$ = buildBinaryExpr(opcode.GE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notEqualToken Expr
		{
		$$ = buildBinaryExpr(opcode.NE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr QualOp Expr %prec operatorToken
		{
		$$ = buildQualifiedOperatorExpr(operatorName($2), $1, $3)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| QualOp Expr %prec operatorToken
		{
		$$ = &ast.UnaryOperationExpr{OpName: operatorName($1), BaseUnaryExpr: pkast.BaseUnaryExpr{Expr: $2}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr andKeyword Expr
		{
		$$ = buildBinaryExpr(opcode.LogicAnd, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr orKeyword Expr
		{
		$$ = buildBinaryExpr(opcode.LogicOr, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| notKeyword Expr
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: $2}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| notLookaheadToken Expr %prec notKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: $2}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword nullKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: false}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword nullKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: true}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword trueKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: false, True: 1}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword falseKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: false, True: 0}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword trueKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: true, True: 1}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword falseKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: true, True: 0}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword unknownKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: true, True: 0}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword unknownKeyword %prec isKeyword
		{
		$$ = &ast.IsTruthExpr{Expr: $1, Not: false, True: 1}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isnullKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: false}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notnullKeyword
		{
		$$ = &ast.IsNullExpr{Expr: $1, Not: true}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword distinctKeyword fromKeyword Expr %prec isKeyword
		{
		$$ = &ast.BinaryOperationExpr{OpName: "IS DISTINCT FROM", BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $5}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword distinctKeyword fromKeyword Expr %prec isKeyword
		{
		$$ = &ast.BinaryOperationExpr{OpName: "IS NOT DISTINCT FROM", BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $6}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Row overlapsKeyword Row
		{
		$$ = sqlFunction("overlaps", append(rowValues($1), rowValues($3)...)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword documentKeyword %prec isKeyword
		{
		$$ = &ast.XmlExpr{Op: ast.IS_DOCUMENT, Args: makeList($1), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword documentKeyword %prec isKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: &ast.XmlExpr{Op: ast.IS_DOCUMENT, Args: makeList($1), Location: -1}}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword JSONPredicateTypeConstraint OptJSONKeyUniquenessConstraint
		{
		$$ = &ast.JsonIsPredicate{Expr: $1, ItemType: ast.JsonValueType($3), UniqueKeys: $4 != 0, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword JSONPredicateTypeConstraint OptJSONKeyUniquenessConstraint %prec isKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: &ast.JsonIsPredicate{Expr: $1, ItemType: ast.JsonValueType($4), UniqueKeys: $5 != 0, Location: -1}}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
		{
		$$ = buildNormalizedExpr($1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: buildNormalizedExpr($1, $4, loc.InvalidSpan())}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword normalizedKeyword %prec isKeyword
		{
		$$ = buildNormalizedExpr($1, "", yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword normalizedKeyword %prec isKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: buildNormalizedExpr($1, "", loc.InvalidSpan())}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr likeKeyword Expr
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $3}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr likeKeyword Expr escapeKeyword Expr %prec likeKeyword
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $3, Escape: $5}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken likeKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $4, Not: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken likeKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $4, Not: true, Escape: $6}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr ilikeKeyword Expr
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $3, ILike: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr ilikeKeyword Expr escapeKeyword Expr %prec ilikeKeyword
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $3, ILike: true, Escape: $5}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken ilikeKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $4, Not: true, ILike: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken ilikeKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternLikeExpr{Expr: $1, Pattern: $4, Not: true, ILike: true, Escape: $6}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr similarKeyword toKeyword Expr %prec similarKeyword
		{
		$$ = &ast.PatternRegexpExpr{Expr: $1, Pattern: $4}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr similarKeyword toKeyword Expr escapeKeyword Expr %prec similarKeyword
		{
		$$ = &ast.PatternRegexpExpr{Expr: $1, Pattern: $4, Escape: $6}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken similarKeyword toKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternRegexpExpr{Expr: $1, Pattern: $5, Not: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken similarKeyword toKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.PatternRegexpExpr{Expr: $1, Pattern: $5, Not: true, Escape: $7}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr betweenKeyword OptAsymmetric RestrictedExpr andKeyword Expr %prec betweenKeyword
		{
		$$ = &ast.BetweenExpr{Expr: $1, Left: $4, Right: $6, Not: false}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken betweenKeyword OptAsymmetric RestrictedExpr andKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.BetweenExpr{Expr: $1, Left: $5, Right: $7, Not: true}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr betweenKeyword symmetricKeyword RestrictedExpr andKeyword Expr %prec betweenKeyword
		{
		$$ = &ast.BetweenExpr{Expr: $1, Left: $4, Right: $6, Symmetric: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken betweenKeyword symmetricKeyword RestrictedExpr andKeyword Expr %prec notLookaheadToken
		{
		$$ = &ast.BetweenExpr{Expr: $1, Left: $5, Right: $7, Not: true, Symmetric: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr inKeyword '(' ExprList ')'
		{
		$$ = &ast.PatternInExpr{Expr: $1, List: $4, Not: false}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken inKeyword '(' ExprList ')' %prec notLookaheadToken
		{
		$$ = &ast.PatternInExpr{Expr: $1, List: $5, Not: true}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr inKeyword SelectWithParens
		{
		subquery := &ast.SubqueryExpr{Query: $3.(ast.ResultSetNode)}
		subquery.SetSpan(yyS[yypt].span)
		$$ = &ast.PatternInExpr{Expr: $1, Sel: subquery, Not: false}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken inKeyword SelectWithParens %prec notLookaheadToken
		{
		subquery := &ast.SubqueryExpr{Query: $4.(ast.ResultSetNode)}
		subquery.SetSpan(yyS[yypt].span)
		$$ = &ast.PatternInExpr{Expr: $1, Sel: subquery, Not: true}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr SubqueryOp SubType SelectWithParens %prec operatorToken
		{
		name := operatorName($2)
		subquery := &ast.SubqueryExpr{Query: $4.(ast.ResultSetNode)}
		subquery.SetSpan(yyS[yypt].span)
		$$ = &ast.CompareSubqueryExpr{L: $1, Op: compareOpcode(name), OpName: name, R: subquery, All: $3 == int64(ast.ALL_SUBLINK)}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr SubqueryOp SubType '(' Expr ')' %prec operatorToken
		{
		$$ = &ast.BinaryOperationExpr{OpName: operatorName($2) + " " + subTypeName($3), BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $5}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| uniqueKeyword OptUniqueNullTreatment SelectWithParens
		{
		yylex.Error("UNIQUE predicate is not yet implemented")
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr collateKeyword QualifiedNameParts
		{
		$$ = &ast.CollateExpr{Expr: $1, Collation: nameListString($3)}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr atKeyword timeKeyword zoneKeyword Expr %prec atKeyword
		{
		$$ = sqlFunction("pg_catalog.timezone", $5, $1)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr atKeyword localKeyword %prec atKeyword
		{
		$$ = sqlFunction("pg_catalog.timezone", $1)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '[' Expr ']'
		{
		$$ = &ast.A_Indirection{Arg: $1, Indirection: makeList(&ast.A_Indices{Uidx: $3})}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '[' OptSliceBound ':' OptSliceBound ']'
		{
		$$ = &ast.A_Indirection{Arg: $1, Indirection: makeList(&ast.A_Indices{IsSlice: true, Lidx: $3, Uidx: $5})}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr typeCastToken Typename
		{
		$$ = buildTypeCastExpr($1, $3, yyVAL.span)
		}
	| '+' Expr %prec unaryMinusPrecedence
		{
		$$ = ast.NewUnaryOperationExpr(opcode.Plus, $2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '-' Expr %prec unaryMinusPrecedence
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

OptAsymmetric:
	asymmetricKeyword
		{

		}
	|
	/* EMPTY */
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| likeKeyword
		{
		$$ = makeList(&ast.String{Str: "~~"})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| notLookaheadToken likeKeyword
		{
		$$ = makeList(&ast.String{Str: "!~~"})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ilikeKeyword
		{
		$$ = makeList(&ast.String{Str: "~~*"})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| notLookaheadToken ilikeKeyword
		{
		$$ = makeList(&ast.String{Str: "!~~*"})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CaseExpr:
	caseKeyword OptCaseArg WhenClauseList OptCaseDefault endKeyword
		{
		$$ = &ast.CaseExpr{Value: $2, WhenClauses: whenClauses($3), ElseClause: $4}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

WhenClauseList:
	WhenClause
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| WhenClauseList WhenClause
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

WhenClause:
	whenKeyword Expr thenKeyword Expr
		{
		$$ = &ast.WhenClause{Expr: $2, Result: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCaseDefault:
	elseKeyword Expr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

OptCaseArg:
	Expr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// ARRAY expressions
ArrayExpr:
	'[' ExprList ']'
		{
		$$ = &ast.ArrayExpr{Elements: $2}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '[' ArrayExprList ']'
		{
		$$ = &ast.ArrayExpr{Elements: $2}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '[' ']'
		{
		$$ = &ast.ArrayExpr{}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ImplicitRow
		{
		$$ = &ast.RowExpr{BaseRowExpr: pkast.BaseRowExpr{Items: $1}, Implicit: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

ExplicitRow:
	rowKeyword '(' ExprList ')'
		{
		$$ = &ast.RowExpr{BaseRowExpr: pkast.BaseRowExpr{Items: $3}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| rowKeyword '(' ')'
		{
		$$ = &ast.RowExpr{}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

ImplicitRow:
	'(' ExprList ',' Expr ')'
		{
		$$ = append($2, $4)
		}
	;

RestrictedExpr:
	PrimaryExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '+' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Plus, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '-' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Minus, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '*' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Mul, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '/' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Div, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '%' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Mod, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '^' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.Power, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '<' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.LT, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '>' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.GT, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '=' RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.EQ, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr lessEqualToken RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.LE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr greaterEqualToken RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.GE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr notEqualToken RestrictedExpr
		{
		$$ = buildBinaryExpr(opcode.NE, $1, $3, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr QualOp RestrictedExpr %prec operatorToken
		{
		$$ = &ast.BinaryOperationExpr{OpName: operatorName($2), BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $3}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| QualOp RestrictedExpr %prec operatorToken
		{
		$$ = &ast.UnaryOperationExpr{OpName: operatorName($1), BaseUnaryExpr: pkast.BaseUnaryExpr{Expr: $2}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword distinctKeyword fromKeyword RestrictedExpr %prec isKeyword
		{
		$$ = &ast.BinaryOperationExpr{OpName: "IS DISTINCT FROM", BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $5}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword notKeyword distinctKeyword fromKeyword RestrictedExpr %prec isKeyword
		{
		$$ = &ast.BinaryOperationExpr{OpName: "IS NOT DISTINCT FROM", BaseBinaryExpr: pkast.BaseBinaryExpr{Left: $1, Right: $6}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword documentKeyword %prec isKeyword
		{
		$$ = &ast.XmlExpr{Op: ast.IS_DOCUMENT, Args: makeList($1), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword notKeyword documentKeyword %prec isKeyword
		{
		$$ = &ast.UnaryOperationExpr{BaseUnaryExpr: pkast.BaseUnaryExpr{Op: pkast.Operator(opcode.Not), Expr: &ast.XmlExpr{Op: ast.IS_DOCUMENT, Args: makeList($1), Location: -1}}}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr typeCastToken Typename
		{
		$$ = buildTypeCastExpr($1, $3, yyVAL.span)
		}
	| '+' RestrictedExpr %prec unaryMinusPrecedence
		{
		$$ = ast.NewUnaryOperationExpr(opcode.Plus, $2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '-' RestrictedExpr %prec unaryMinusPrecedence
		{
		$$ = negateExpr($2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

PrimaryExpr:
	ColumnRef
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ExprConst
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| parameterToken OptIndirectionList
		{
		$$ = withIndirection(ast.NewParamMarkerExprAt(yyS[yypt-1].span, int($1)-1), $2)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '(' Expr ')' OptIndirectionList
		{
		$$ = buildParenthesizedExpr($2, $4, loc.Cover(yyS[yypt-3].span, yyS[yypt-1].span), yyVAL.span)
		}
	| FunctionExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| SelectWithParens %prec unaryMinusPrecedence
		{
		$$ = &ast.SubqueryExpr{Query: $1.(ast.ResultSetNode)}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| existsKeyword SelectWithParens
		{
		subquery := &ast.SubqueryExpr{Query: $2.(ast.ResultSetNode)}
		subquery.SetSpan(yyS[yypt].span)
		$$ = &ast.ExistsSubqueryExpr{Sel: subquery}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| CaseExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| arrayKeyword SelectWithParens
		{
		$$ = &ast.SubqueryExpr{Query: $2.(ast.ResultSetNode), Array: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| arrayKeyword ArrayExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ExplicitRow
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ImplicitRow
		{
		$$ = &ast.RowExpr{BaseRowExpr: pkast.BaseRowExpr{Items: $1}, Implicit: true}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// Function expressions
FunctionExpr:
	FuncApplication OptWithinGroupClause OptFilterClause OptOverClause
		{
		$$ = buildFunctionExpr($1.(*ast.FuncCallExpr), $2, $3, $4, yyVAL.span)
		}
	| FunctionExprCommonSubexpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| JSONAggregateFunc OptFilterClause OptOverClause
		{
		$$ = buildJSONAggregateExpr($1, $2, $3, yyVAL.span)
		}
	;

FunctionExprWindowless:
	FuncApplication
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprCommonSubexpr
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

OptFilterClause:
	filterKeyword '(' whereKeyword Expr ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

FuncApplication:
	FunctionName '(' ')'
		{
		$$ = buildFunctionApplication(yylex, $1)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' FuncArgList OptOrderByClause ')'
		{
		$$ = buildOrderedFunctionApplication(yylex, $1, exprsFromList($3), $4, false, yyVAL.span)
		}
	| FunctionName '(' variadicKeyword FuncArgExpr OptOrderByClause ')'
		{
		$$ = buildOrderedFunctionApplication(yylex, $1, []ast.ExprNode{$4}, $5, false, yyVAL.span)
		$$.(*ast.FuncCallExpr).Variadic = true
		}
	| FunctionName '(' FuncArgList ',' variadicKeyword FuncArgExpr OptOrderByClause ')'
		{
		$$ = buildOrderedFunctionApplication(yylex, $1, append(exprsFromList($3), $6), $7, false, yyVAL.span)
		$$.(*ast.FuncCallExpr).Variadic = true
		}
	| FunctionName '(' '*' ')'
		{
		$$ = buildFunctionApplication(yylex, $1)
		$$.(*ast.FuncCallExpr).Star = true
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' distinctKeyword FuncArgList OptOrderByClause ')'
		{
		$$ = buildOrderedFunctionApplication(yylex, $1, exprsFromList($4), $5, true, yyVAL.span)
		}
	| FunctionName '(' allKeyword FuncArgList OptOrderByClause ')'
		{
		$$ = buildOrderedFunctionApplication(yylex, $1, exprsFromList($4), $5, false, yyVAL.span)
		}
	;

/*
 * func_expr_common_subexpr: SQL-standard special function expressions that
 * use reserved keywords as function names. These cannot be ordinary function
 * calls because the keywords would be consumed as part of the syntax.
 */
FunctionExprCommonSubexpr:
	collationKeyword forKeyword '(' Expr ')'
		{
		$$ = buildCollationForExpr($4, yyVAL.span)
		}
	| currentDateKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_DATE, -1, yyVAL.span)
		}
	| currentTimeKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_TIME, -1, yyVAL.span)
		}
	| currentTimeKeyword '(' IConst ')'
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_TIME_N, $3, yyVAL.span)
		}
	| currentTimestampKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_TIMESTAMP, -1, yyVAL.span)
		}
	| currentTimestampKeyword '(' IConst ')'
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_TIMESTAMP_N, $3, yyVAL.span)
		}
	| localtimeKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_LOCALTIME, -1, yyVAL.span)
		}
	| localtimeKeyword '(' IConst ')'
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_LOCALTIME_N, $3, yyVAL.span)
		}
	| localtimestampKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_LOCALTIMESTAMP, -1, yyVAL.span)
		}
	| localtimestampKeyword '(' IConst ')'
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_LOCALTIMESTAMP_N, $3, yyVAL.span)
		}
	| currentRoleKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_ROLE, -1, yyVAL.span)
		}
	| currentUserKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_USER, -1, yyVAL.span)
		}
	| sessionUserKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_SESSION_USER, -1, yyVAL.span)
		}
	| systemUserKeyword
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "system_user"), FuncFormat: int(ast.COERCE_SQL_SYNTAX), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| userKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_USER, -1, yyVAL.span)
		}
	| currentCatalogKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_CATALOG, -1, yyVAL.span)
		}
	| currentSchemaKeyword
		{
		$$ = buildSQLValueFunction(yylex, ast.SVFOP_CURRENT_SCHEMA, -1, yyVAL.span)
		}
	| castKeyword '(' Expr asKeyword Typename ')'
		{
		$$ = ast.NewTypeCastExpr($3, $5)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| nullifKeyword '(' Expr ',' Expr ')'
		{
		$$ = ast.NewFuncCallExpr("nullif", []ast.ExprNode{$3, $5}...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| coalesceKeyword '(' ExprList ')'
		{
		$$ = ast.NewFuncCallExpr("coalesce", $3...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| greatestKeyword '(' ExprList ')'
		{
		$$ = ast.NewFuncCallExpr("greatest", $3...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| leastKeyword '(' ExprList ')'
		{
		$$ = ast.NewFuncCallExpr("least", $3...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| extractKeyword '(' ExtractList ')'
		{
		$$ = ast.NewFuncCallExpr("extract", exprsFromList($3)...)
		$$.(*ast.FuncCallExpr).KeywordForm = true
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| normalizeKeyword '(' Expr ')'
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "normalize"), Args: makeList($3), FuncFormat: int(ast.COERCE_SQL_SYNTAX), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| normalizeKeyword '(' Expr ',' UnicodeNormalForm ')'
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "normalize"), Args: makeList2($3, makeStringConst($5)), FuncFormat: int(ast.COERCE_SQL_SYNTAX), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| overlayKeyword '(' OverlayList ')'
		{
		$$ = sqlFunction("pg_catalog.overlay", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| overlayKeyword '(' OptFuncArgList ')'
		{
		$$ = ast.NewFuncCallExpr("overlay", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| positionKeyword '(' PositionList ')'
		{
		$$ = sqlFunction("pg_catalog.position", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| substringKeyword '(' SubstrList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| substringKeyword '(' OptFuncArgList ')'
		{
		$$ = ast.NewFuncCallExpr("substring", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| treatKeyword '(' Expr asKeyword Typename ')'
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "treat"), Args: makeList($3), FuncFormat: int(ast.COERCE_EXPLICIT_CALL), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| trimKeyword '(' bothKeyword TrimList ')'
		{
		$$ = sqlFunction("pg_catalog.btrim", exprsFromList($4)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| trimKeyword '(' leadingKeyword TrimList ')'
		{
		$$ = sqlFunction("pg_catalog.ltrim", exprsFromList($4)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| trimKeyword '(' trailingKeyword TrimList ')'
		{
		$$ = sqlFunction("pg_catalog.rtrim", exprsFromList($4)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| trimKeyword '(' TrimList ')'
		{
		$$ = sqlFunction("pg_catalog.btrim", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| groupingKeyword '(' ExprList ')'
		{
		$$ = buildGroupingFunc($3, yyVAL.span)
		}
	| xmlConcatenationKeyword '(' ExprList ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLCONCAT, Args: nodeListFromExprs($3), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLELEMENT, Name: $4, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLELEMENT, Name: $4, NamedArgs: $6, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' ExprList ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLELEMENT, Name: $4, Args: nodeListFromExprs($6), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ',' ExprList ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLELEMENT, Name: $4, NamedArgs: $6, Args: nodeListFromExprs($8), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlExistsKeyword '(' PrimaryExpr XMLExistsArgument ')'
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("pg_catalog", "xmlexists"), Args: makeList2($3, $4), FuncFormat: int(ast.COERCE_SQL_SYNTAX), Location: ast.ParseLoc(yyS[yypt-4].span.Start)}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlForestKeyword '(' XMLAttributeList ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLFOREST, NamedArgs: $3, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlParseKeyword '(' DocumentOrContent Expr OptXMLWhitespaceMode ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLPARSE, Args: makeList2($4, makeBoolAConst($5)), Xmloption: ast.XmlOptionType($3), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLPI, Name: $4, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ',' Expr ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLPI, Name: $4, Args: makeList($6), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlRootKeyword '(' Expr ',' XMLRootVersion OptXMLRootStandalone ')'
		{
		$$ = &ast.XmlExpr{Op: ast.IS_XMLROOT, Args: &ast.List{Items: []ast.Node{$3, $5, $6}}, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlSerializeKeyword '(' DocumentOrContent Expr asKeyword SimpleTypename OptXMLIndentMode ')'
		{
		setTypeSyntax(yylex, $6, yyS[yypt-2].span, yyS[yypt-2].span)
		$$ = &ast.XmlSerialize{Xmloption: ast.XmlOptionType($3), Expr: $4, TypeName: $6, Indent: $7 != 0, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	/* SQL/JSON function expressions */
	| jsonObjectKeyword '(' FuncArgList ')'
		{
		$$ = ast.NewFuncCallExpr("pg_catalog.json_object", exprsFromList($3)...)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonObjectKeyword '(' JSONNameAndValueList OptJSONObjectConstructorNullClause OptJSONKeyUniquenessConstraint OptJSONReturningClause ')'
		{
		$$ = &ast.JsonObjectConstructor{Exprs: $3, Output: asJsonOutput($6), AbsentOnNull: $4 != 0, UniqueKeys: $5 != 0, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonObjectKeyword '(' OptJSONReturningClause ')'
		{
		$$ = &ast.JsonObjectConstructor{Output: asJsonOutput($3), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' JSONValueExprList OptJSONArrayConstructorNullClause OptJSONReturningClause ')'
		{
		$$ = &ast.JsonArrayConstructor{Exprs: $3, AbsentOnNull: $4 != 0, Output: asJsonOutput($5), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' SelectNoParens OptJSONFormatClause OptJSONReturningClause ')'
		{
		$$ = &ast.JsonArrayQueryConstructor{Query: $3, Output: asJsonOutput($5), FormatClause: asJsonFormat($4), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' OptJSONReturningClause ')'
		{
		$$ = &ast.JsonArrayConstructor{Output: asJsonOutput($3), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonKeyword '(' JSONValueExpr OptJSONKeyUniquenessConstraint ')'
		{
		$$ = &ast.JsonParseExpr{Expr: $3.(*ast.JsonValueExpr), UniqueKeys: $4 != 0, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonScalarKeyword '(' Expr ')'
		{
		$$ = &ast.JsonScalarExpr{Expr: $3, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonSerializeKeyword '(' JSONValueExpr OptJSONReturningClause ')'
		{
		$$ = &ast.JsonSerializeExpr{Expr: $3.(*ast.JsonValueExpr), Output: asJsonOutput($4), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonQueryKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONReturningClause OptJSONWrapperBehavior OptJSONQuotesClause OptJSONBehaviorClause ')'
		{
		onEmpty, onError := splitJsonBehaviorClause($10)
		$$ = &ast.JsonFuncExpr{Op: ast.JSON_QUERY_OP, ContextItem: $3.(*ast.JsonValueExpr), Pathspec: $5, Passing: $6, Output: asJsonOutput($7), Wrapper: ast.JsonWrapper($8), Quotes: ast.JsonQuotes($9), OnEmpty: onEmpty, OnError: onError, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonExistsKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONTableOnError ')'
		{
		$$ = &ast.JsonFuncExpr{Op: ast.JSON_EXISTS_OP, ContextItem: $3.(*ast.JsonValueExpr), Pathspec: $5, Passing: $6, OnError: asJsonBehavior($7), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonValueKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONReturningClause OptJSONBehaviorClause ')'
		{
		onEmpty, onError := splitJsonBehaviorClause($8)
		$$ = &ast.JsonFuncExpr{Op: ast.JSON_VALUE_OP, ContextItem: $3.(*ast.JsonValueExpr), Pathspec: $5, Passing: $6, Output: asJsonOutput($7), OnEmpty: onEmpty, OnError: onError, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| mergeActionKeyword '(' ')'
		{
		$$ = &ast.FuncCall{Funcname: makeFuncName("merge_action"), Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

/*
 * Helper rules for func_expr_common_subexpr
 */
ExtractList:
	ExtractArg fromKeyword Expr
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
	Expr placingKeyword Expr fromKeyword Expr forKeyword Expr
		{
		$$ = []ast.ExprNode{$1, $3, $5, $7}
		}
	| Expr placingKeyword Expr fromKeyword Expr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	;

PositionList:
	RestrictedExpr inKeyword RestrictedExpr
		{
		/* note: arguments reversed per PG convention */
		$$ = []ast.ExprNode{$3, $1}
		}
	;

SubstrList:
	Expr fromKeyword Expr forKeyword Expr
		{
		$$ = sqlFunction("pg_catalog.substring", $1, $3, $5)
		}
	| Expr forKeyword Expr fromKeyword Expr
		{
		$$ = sqlFunction("pg_catalog.substring", $1, $5, $3)
		}
	| Expr fromKeyword Expr
		{
		$$ = sqlFunction("pg_catalog.substring", $1, $3)
		}
	| Expr forKeyword Expr
		{
		$$ = sqlFunction("pg_catalog.substring", $1, $3)
		$$.(*ast.FuncCallExpr).ForOnly = true
		}
	| Expr similarKeyword Expr escapeKeyword Expr
		{
		$$ = sqlFunction("pg_catalog.substring", $1, $3, $5)
		$$.(*ast.FuncCallExpr).Similar = true
		}
	;

TrimList:
	Expr fromKeyword ExprList
		{
		$$ = append($3, $1)
		}
	| fromKeyword ExprList
		{
		$$ = $2
		}
	| ExprList
		{
		$$ = $1
		}
	;

// XML helper rules
XMLRootVersion:
	versionKeyword Expr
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

OptXMLRootStandalone:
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
	|
	/* EMPTY */
		{
		$$ = makeIntConst(int64(ast.XML_STANDALONE_OMITTED))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

XMLAttributes:
	xmlAttributesKeyword '(' XMLAttributeList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

XMLAttributeList:
	XMLAttributeElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| XMLAttributeList ',' XMLAttributeElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

XMLAttributeElem:
	Expr asKeyword ColLabel
		{
		$$ = &ast.ResTarget{Name: $3, Val: $1, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Expr
		{
		$$ = &ast.ResTarget{Val: $1, Location: -1}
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

OptXMLIndentMode:
	indentKeyword
		{
		$$ = 1
		}
	| noKeyword indentKeyword
		{
		$$ = 0
		}
	|
	/* EMPTY */
		{
		$$ = 0
		}
	;

OptXMLWhitespaceMode:
	preserveKeyword whitespaceKeyword
		{
		$$ = 1
		}
	| stripKeyword whitespaceKeyword
		{
		$$ = 0
		}
	|
	/* EMPTY */
		{
		$$ = 0
		}
	;

XMLExistsArgument:
	passingKeyword PrimaryExpr
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword PrimaryExpr XMLPassingMech
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword XMLPassingMech PrimaryExpr
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passingKeyword XMLPassingMech PrimaryExpr XMLPassingMech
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
	Expr OptJSONFormatClause
		{
		$$ = &ast.JsonValueExpr{RawExpr: $1, FormatClause: asJsonFormat($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONFormatClause:
	formatLookaheadToken jsonKeyword
		{
		$$ = &ast.JsonFormat{FormatType: ast.JS_FORMAT_JSON, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| formatLookaheadToken jsonKeyword encodingKeyword Identifier
		{
		$$ = buildJSONEncodingFormat(yylex, strings.ToUpper($4), yyVAL.span)
		}
	;

OptJSONFormatClause:
	JSONFormatClause
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONReturningClause:
	returningKeyword Typename OptJSONFormatClause
		{
		$$ = buildJSONOutput($2, $3, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

JSONBehavior:
	defaultKeyword Expr
		{
		$$ = &ast.JsonBehavior{Btype: ast.JSON_BEHAVIOR_DEFAULT, Expr: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| JSONBehaviorType
		{
		$$ = &ast.JsonBehavior{Btype: ast.JsonBehaviorType($1), Location: -1}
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

OptJSONBehaviorClause:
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
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONTableOnError:
	JSONBehavior onKeyword errorKeyword
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONWrapperBehavior:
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
	|
	/* EMPTY */
		{
		$$ = int64(ast.JSW_UNSPEC)
		}
	;

OptJSONQuotesClause:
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
	|
	/* EMPTY */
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

OptJSONKeyUniquenessConstraint:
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
	|
	/* EMPTY */             %prec unboundedKeyword
		{
		$$ = 0
		}
	;

JSONAggregateFunc:
	jsonObjectAggregateKeyword '(' JSONNameAndValue OptJSONObjectConstructorNullClause OptJSONKeyUniquenessConstraint OptJSONReturningClause ')'
		{
		$$ = &ast.JsonObjectAgg{Constructor: &ast.JsonAggConstructor{Output: asJsonOutput($6), Location: -1}, Arg: $3.(*ast.JsonKeyValue), AbsentOnNull: $4 != 0, UniqueKeys: $5 != 0}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| jsonArrayAggregateKeyword '(' JSONValueExpr OptJSONArrayAggregateOrderByClause OptJSONArrayConstructorNullClause OptJSONReturningClause ')'
		{
		$$ = &ast.JsonArrayAgg{Constructor: &ast.JsonAggConstructor{Output: asJsonOutput($6), Agg_order: $4, Location: -1}, Arg: $3.(*ast.JsonValueExpr), AbsentOnNull: $5 != 0}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONArrayAggregateOrderByClause:
	orderKeyword byKeyword ByItemList
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

JSONNameAndValueList:
	JSONNameAndValue
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| JSONNameAndValueList ',' JSONNameAndValue
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

JSONNameAndValue:
	PrimaryExpr valueKeyword JSONValueExpr
		{
		$$ = &ast.JsonKeyValue{Key: $1, Value: $3.(*ast.JsonValueExpr)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Expr ':' JSONValueExpr
		{
		$$ = &ast.JsonKeyValue{Key: $1, Value: $3.(*ast.JsonValueExpr)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONObjectConstructorNullClause:
	nullKeyword onKeyword nullKeyword
		{
		$$ = 0
		}
	| absentKeyword onKeyword nullKeyword
		{
		$$ = 1
		}
	|
	/* EMPTY */
		{
		$$ = 0
		}
	;

OptJSONArrayConstructorNullClause:
	nullKeyword onKeyword nullKeyword
		{
		$$ = 0
		}
	| absentKeyword onKeyword nullKeyword
		{
		$$ = 1
		}
	|
	/* EMPTY */
		{
		$$ = 1
		}
	;

JSONValueExprList:
	JSONValueExpr
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| JSONValueExprList ',' JSONValueExpr
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptJSONPassingClause:
	passingKeyword JSONArgumentList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

JSONArgumentList:
	JSONArgument
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| JSONArgumentList ',' JSONArgument
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

JSONArgument:
	JSONValueExpr asKeyword ColLabel
		{
		$$ = &ast.JsonArgument{Val: $1.(*ast.JsonValueExpr), Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// JSON_TABLE
FuncArgList:
	FuncArgExpr
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| FuncArgList ',' FuncArgExpr
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptFuncArgList:
	FuncArgList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

FuncArgExpr:
	Expr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ParamName assignmentToken Expr
		{
		$$ = &ast.NamedArgExpr{Name: $1, Arg: $3, Argnumber: -1, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ParamName namedArgumentArrowToken Expr
		{
		$$ = &ast.NamedArgExpr{Name: $1, Arg: $3, Argnumber: -1, Location: -1}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

ColumnRef:
	Identifier %prec unaryMinusPrecedence
		{
		$$ = columnRef(syntaxName(syntaxIdent(yylex, $1, yyS[yypt].span)), yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Identifier IndirectionList %prec unaryMinusPrecedence
		{
		$$ = columnRefWithIndirection(yylex, syntaxIdent(yylex, $1, yyS[yypt-1].span), $2, yyVAL.span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

IndirectionList:
	IndirectionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| IndirectionList IndirectionElem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

IndirectionElem:
	'.' AttrName
		{
		$$ = &ast.String{Str: $2}
		$$.SetSpan(yyS[yypt].span)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '.' '*'
		{
		$$ = &ast.A_Star{}
		$$.SetSpan(yyVAL.span)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '[' Expr ']'
		{
		$$ = &ast.A_Indices{Uidx: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '[' OptSliceBound ':' OptSliceBound ']'
		{
		$$ = &ast.A_Indices{IsSlice: true, Lidx: $2, Uidx: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptSliceBound:
	Expr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

OptIndirectionList:
	IndirectionList %prec unaryMinusPrecedence
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */             %prec unaryMinusPrecedence
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ExprConst:
	IConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralInteger, strconv.FormatInt($1, 10), yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| floatLiteralToken
		{
		$$ = numericLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| SConst
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralString, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| bitLiteralToken
		{
		$$ = bitStringLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| hexLiteralToken
		{
		$$ = hexStringLiteral(yylex, $1, yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| trueKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "true", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| falseKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralBoolean, "false", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| nullKeyword
		{
		$$ = syntaxLiteral(yylex, pkast.LiteralNull, "", yyS[yypt].span)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName SConst
		{
		$$ = buildNamedStringCast(yylex, $1, $2, yyS[yypt-1].span, yyVAL.span)
		$$.(*ast.FuncCastExpr).Expr = sourceStringExpr($2, yyS[yypt].span)
		}
	| FunctionName '(' FuncArgList OptOrderByClause ')' SConst
		{
		$$ = buildModifiedStringCast(yylex, $1, $3, $4, $6, loc.Cover(yyS[yypt-5].span, yyS[yypt-1].span), yyVAL.span)
		$$.(*ast.FuncCastExpr).Expr = sourceStringExpr($6, yyS[yypt].span)
		}
	| ConstTypename SConst
		{
		$$ = buildTypeCastExpr(sourceStringExpr($2, yyS[yypt].span), $1, yyVAL.span)
		$$.(*ast.FuncCastExpr).TypedLiteral = true
		}
	| ConstInterval SConst OptIntervalQualifier
		{
		setIntervalFields($1, $3)
		$$ = buildTypeCastExpr(sourceStringExpr($2, yyS[yypt-1].span), $1, yyVAL.span)
		}
	| ConstInterval '(' IConst ')' SConst
		{
		$1.FieldType.PGModifiers = []string{fmt.Sprint($3)}
		$1.Modifiers = []ast.ExprNode{syntaxLiteral(yylex, pkast.LiteralInteger, fmt.Sprint($3), yyS[yypt-2].span)}
		$$ = buildTypeCastExpr(sourceStringExpr($5, yyS[yypt].span), $1, yyVAL.span)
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

ExprList:
	Expr
		{
		$$ = []ast.ExprNode{$1}
		}
	| ExprList ',' Expr
		{
		$$ = append($1, $3)
		}
	;

// DDL (Table/Index/View/Type)

// CREATE TABLE statement
PartitionBoundSpecClause:
	forKeyword valuesKeyword PartitionBoundExpr
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "DEFAULT"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PartitionBoundExpr:
	inKeyword '(' ExprList ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "IN", In: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| fromKeyword '(' ExprList ')' toKeyword '(' ExprList ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "FROM", From: $3, To: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| withKeyword '(' Identifier IConst ',' Identifier IConst ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "WITH", Options: &ast.List{Items: []ast.Node{&ast.DefElem{Defname: $3, Arg: &ast.Integer{Ival: $4}}, &ast.DefElem{Defname: $6, Arg: &ast.Integer{Ival: $7}}}}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Table definitions
CreateTableStmt:
	createKeyword OptTablePersistence tableKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
		{
		stmt := &ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Table: syntaxTableName(syntaxName(syntaxIdents(yylex, $4)...))}, Inherits: inheritTableNames(yylex, $8), PartitionBy: $9, AccessMethod: $10, WithOptions: $11, OnCommit: ast.OnCommitAction($12), Tablespace: syntaxIdent(yylex, $13, yyS[yypt].span)}
		$$ = finishTableDefinition(stmt, $2, $6, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
		{
		stmt := &ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Table: syntaxTableName(syntaxName(syntaxIdents(yylex, $7)...)), IfNotExists: true}, Inherits: inheritTableNames(yylex, $11), PartitionBy: $12, AccessMethod: $13, WithOptions: $14, OnCommit: ast.OnCommitAction($15), Tablespace: syntaxIdent(yylex, $16, yyS[yypt].span)}
		$$ = finishTableDefinition(stmt, $2, $9, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword RelationNameParts ofKeyword QualifiedNameParts OptParenthesizedTypedTableElementList OptPartitionSpec
		{
		stmt := &ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Table: syntaxTableName(syntaxName(syntaxIdents(yylex, $4)...))}, ReferTable: syntaxTableName(syntaxName(syntaxIdents(yylex, $6)...)), PartitionBy: $8}
		$$ = finishTableDefinition(stmt, $2, $7, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts ofKeyword QualifiedNameParts OptParenthesizedTypedTableElementList OptPartitionSpec
		{
		stmt := &ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Table: syntaxTableName(syntaxName(syntaxIdents(yylex, $7)...)), IfNotExists: true}, ReferTable: syntaxTableName(syntaxName(syntaxIdents(yylex, $9)...)), PartitionBy: $11}
		$$ = finishTableDefinition(stmt, $2, $10, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList PartitionBoundSpecClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
		{
		stmt := &ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Table: syntaxTableName(syntaxName(syntaxIdents(yylex, $4)...))}, ReferTable: syntaxTableName(syntaxName(syntaxIdents(yylex, $7)...)), PartitionBound: $9.(*ast.PartitionBoundSpec), PartitionBy: $10, AccessMethod: $11, WithOptions: $12, OnCommit: ast.OnCommitAction($13), Tablespace: syntaxIdent(yylex, $14, yyS[yypt].span)}
		$$ = finishTableDefinition(stmt, $2, $8, yyVAL.span)
		}
	;

CreateAsStmt:
	createKeyword OptTablePersistence tableKeyword CreateAsTarget asKeyword SelectStmt OptWithData
		{
		into := $4.(*ast.IntoClause)
		$$ = finishCreateAsStmt(&ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Query: queryNodeOf($6.(ast.ResultSetNode))}}, into, $2, $7, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword SelectStmt OptWithData
		{
		into := $7.(*ast.IntoClause)
		$$ = finishCreateAsStmt(&ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{Query: queryNodeOf($9.(ast.ResultSetNode)), IfNotExists: true}}, into, $2, $10, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword CreateAsTarget asKeyword executeKeyword Identifier OptExecuteParamClause OptWithData
		{
		into := $4.(*ast.IntoClause)
		$$ = finishCreateAsStmt(&ast.CreateTableStmt{Execute: $7, ExecuteParams: $8}, into, $2, $9, yyVAL.span)
		}
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword executeKeyword Identifier OptExecuteParamClause OptWithData
		{
		into := $7.(*ast.IntoClause)
		$$ = finishCreateAsStmt(&ast.CreateTableStmt{BaseCreateTableStmt: pkast.BaseCreateTableStmt{IfNotExists: true}, Execute: $10, ExecuteParams: $11}, into, $2, $12, yyVAL.span)
		}
	;

CreateAsTarget:
	RelationNameParts OptParenthesizedColumnList OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
		{
		$$ = &ast.IntoClause{Rel: relationName(makeRangeVarFromAnyName($1)), ColNames: $2, AccessMethod: $3, Options: $4, OnCommit: ast.OnCommitAction($5), TableSpaceName: syntaxIdent(yylex, $6, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptTablePersistence:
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
	|
	/* EMPTY */
		{
		$$ = 0
		}
	;

OptInheritClause:
	inheritsKeyword '(' RelationNameList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptPartitionSpec:
	PartitionSpecRule
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

OptTableAccessMethodClause:
	usingKeyword Identifier
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

OptTableStorageOptions:
	withKeyword RelOptions
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| withoutKeyword oidsKeyword
		{
		$$ = nil /* deprecated */
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptOnCommitClause:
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
	|
	/* EMPTY */
		{
		$$ = int64(ast.ONCOMMIT_NOOP)
		}
	;

// Identifier clauses reuse text and carry only the name span to keep the stack compact.
OptTablespace:
	tablespaceKeyword Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

PartitionSpecRule:
	partitionKeyword byKeyword Identifier '(' PartitionParamList ')'
		{
		$$ = &ast.PartitionSpec{Strategy: parsePartitionStrategy(yylex, $3, yyS[yypt-3].span), PartParams: $5, Location: -1}
		}
	;

PartitionParamList:
	PartElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| PartitionParamList ',' PartElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

PartElem:
	Identifier OptCollationNameClause OptQualifiedNameParts
		{
		$$ = &ast.PartitionElem{Name: $1, Collation: $2, Opclass: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless OptCollationNameClause OptQualifiedNameParts
		{
		$$ = &ast.PartitionElem{Expr: $1, Collation: $2, Opclass: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')' OptCollationNameClause OptQualifiedNameParts
		{
		$$ = &ast.PartitionElem{Expr: $2, Collation: $4, Opclass: $5, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCollationNameClause:
	collateKeyword QualifiedNameParts
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	/* a LIST partition */
	forKeyword valuesKeyword inKeyword '(' ExprList ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "IN", In: $5}
		}
	/* a RANGE partition */
	| forKeyword valuesKeyword fromKeyword '(' ExprList ')' toKeyword '(' ExprList ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "FROM", From: $5, To: $9}
		}
	/* a HASH partition */
	| forKeyword valuesKeyword withKeyword '(' HashPartitionBoundOptionList ')'
		{
		$$ = &ast.PartitionBoundSpec{BoundType: "WITH", Options: $5}
		}
	;

HashPartitionBoundOptionList:
	HashPartitionBoundOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| HashPartitionBoundOptionList ',' HashPartitionBoundOption
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

HashPartitionBoundOption:
	NonReservedWord IConst
		{
		$$ = &ast.DefElem{Defname: $1, Arg: &ast.Integer{Ival: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptTableElementList:
	TableElementList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptParenthesizedTypedTableElementList:
	'(' TypedTableElementList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TypedTableElementList:
	TypedTableElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TypedTableElementList ',' TypedTableElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	Identifier OptColumnConstraintList
		{
		$$ = &ast.ColumnDef{BaseColumnDef: pkast.BaseColumnDef{Name: nameFromString($1)}, Options: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier withKeyword optionsKeyword OptColumnConstraintList
		{
		$$ = &ast.ColumnDef{BaseColumnDef: pkast.BaseColumnDef{Name: nameFromString($1)}, Options: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableElementList:
	TableElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TableElementList ',' TableElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	likeKeyword RelationNameParts
		{
		$$ = &ast.TableLikeClause{Relation: relationName(makeRangeVar($2))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| likeKeyword RelationNameParts TableLikeOptions
		{
		$$ = &ast.TableLikeClause{Relation: relationName(makeRangeVar($2)), Options: uint32($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableLikeOptions:
	TableLikeOptions includingKeyword TableLikeOption
		{
		$$ = $1 | $3
		}
	| TableLikeOptions excludingKeyword TableLikeOption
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
	Identifier Typename OptColumnConstraintList
		{
		$$ = &ast.ColumnDef{BaseColumnDef: pkast.BaseColumnDef{Name: nameFromString($1), Type: $2}, Options: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptColumnConstraintList:
	ColConstraintList
		{
		$$ = $1
		}
	|
	/* EMPTY */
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
		option := $3.(*ast.ColumnOption)
		option.MarkNamedConstraint()
		option.ConName = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| collateKeyword QualifiedNameParts
		{
		$$ = buildColumnCollation($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| compressionKeyword Identifier
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionCompression, StrValue: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| storageKeyword Identifier
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionStorage, StrValue: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| optionsKeyword '(' GenericOptionList ')'
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionForeignOptions, Options: $3}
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
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNoOption, StrValue: "deferrable"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword deferrableKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNoOption, StrValue: "not deferrable"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| initiallyKeyword deferredKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNoOption, StrValue: "initially deferred"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| initiallyKeyword immediateKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNoOption, StrValue: "initially immediate"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ColConstraintElem:
	notKeyword nullKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNotNull}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionNull}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| uniqueKeyword OptUniqueNullTreatment OptDefinition OptConstraintIndexTablespace
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionUniqKey, NullsNotDistinct: $2, StrValue: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| primaryKeyword keyKeyword OptDefinition OptConstraintIndexTablespace
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionPrimaryKey, StrValue: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| checkKeyword '(' Expr ')' OptNoInherit
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionCheck, Expr: $3, NoInherit: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword RestrictedExpr
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionDefaultValue, Expr: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword RelationNameParts OptParenthesizedColumnList OptKeyMatch OptKeyActions
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionReference, Refer: buildReferenceDef($2, $3, $4, $5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword alwaysKeyword asKeyword identityKeyword OptParenthesizedSequenceOptionList
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionIdentity, GeneratedWhen: byte('a'), SequenceOptions: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword OptParenthesizedSequenceOptionList
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionIdentity, GeneratedWhen: byte('d'), SequenceOptions: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword alwaysKeyword asKeyword '(' Expr ')' storedKeyword
		{
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionGenerated, Expr: $5, Stored: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword '(' Expr ')' storedKeyword
		{
		syntaxErrorAt(yylex, "for a generated column, GENERATED ALWAYS must be specified", loc.Cover(yyS[yypt-6].span, yyS[yypt-5].span))
		$$ = &ast.ColumnOption{Tp: ast.ColumnOptionGenerated, Expr: $6, Stored: true, GeneratedWhen: 'd'}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DomainConstraint:
	constraintKeyword Identifier DomainConstraintElem
		{
		$$ = finishNamedConstraint($3.(*ast.Constraint), syntaxIdent(yylex, $2, yyS[yypt-1].span), yyVAL.span)
		}
	| DomainConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DomainConstraintElem:
	checkKeyword '(' Expr ')' OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintCheck}
		constraint.Expr = $3
		$$ = finishTableConstraint(constraint, $5, yyVAL.span)
		}
	| notKeyword nullKeyword OptConstraintAttributeSpec
		{
		$$ = finishTableConstraint(&ast.Constraint{Tp: ast.ConstraintNotNull}, $3, yyVAL.span)
		}
	;

TableConstraint:
	constraintKeyword Identifier ConstraintElem
		{
		$$ = finishNamedConstraint($3.(*ast.Constraint), syntaxIdent(yylex, $2, yyS[yypt-1].span), yyVAL.span)
		}
	| ConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintElem:
	uniqueKeyword OptUniqueNullTreatment '(' ColumnList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintUniq, NullsNotDistinct: $2}
		constraint.Keys, constraint.Including, constraint.IndexSpace = makeIndexColNameList($4), syntaxIdents(yylex, $6), syntaxIdent(yylex, $8, yyS[yypt-1].span)
		$$ = finishTableConstraint(constraint, $9, yyVAL.span)
		}
	| uniqueKeyword ExistingIndex OptConstraintAttributeSpec
		{
		$$ = finishTableConstraint(&ast.Constraint{Tp: ast.ConstraintUniq, IndexName: syntaxIdent(yylex, $2, yyS[yypt-1].span)}, $3, yyVAL.span)
		}
	| primaryKeyword keyKeyword '(' ColumnList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintPrimaryKey}
		constraint.Keys, constraint.Including, constraint.IndexSpace = makeIndexColNameList($4), syntaxIdents(yylex, $6), syntaxIdent(yylex, $8, yyS[yypt-1].span)
		$$ = finishTableConstraint(constraint, $9, yyVAL.span)
		}
	| primaryKeyword keyKeyword ExistingIndex OptConstraintAttributeSpec
		{
		$$ = finishTableConstraint(&ast.Constraint{Tp: ast.ConstraintPrimaryKey, IndexName: syntaxIdent(yylex, $3, yyS[yypt-1].span)}, $4, yyVAL.span)
		}
	| checkKeyword '(' Expr ')' OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintCheck}
		constraint.Expr = $3
		$$ = finishTableConstraint(constraint, $5, yyVAL.span)
		}
	| foreignKeyword keyKeyword '(' ColumnList ')' referencesKeyword RelationNameParts OptParenthesizedColumnList OptKeyMatch OptKeyActions OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintForeignKey}
		constraint.Keys, constraint.Refer = makeIndexColNameList($4), buildReferenceDef($7, $8, $9, $10)
		$$ = finishTableConstraint(constraint, $11, yyVAL.span)
		}
	| excludeKeyword OptIndexAccessMethodClause '(' ExclusionConstraintList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptWhereClause OptConstraintAttributeSpec
		{
		constraint := &ast.Constraint{Tp: ast.ConstraintExclude, AccessMethod: $2, ExclusionOptions: $7, WhereClause: $9}
		for _, item := range $4.Items {
			pair := item.(*ast.List).Items
			constraint.Keys = append(constraint.Keys, indexElemColNames(makeList(pair[0]))[0])
			constraint.ExclusionOps = append(constraint.ExclusionOps, operatorName(pair[1].(*ast.List)))
		}
		constraint.Including, constraint.IndexSpace = syntaxIdents(yylex, $6), syntaxIdent(yylex, $8, yyS[yypt-2].span)
		$$ = finishTableConstraint(constraint, $10, yyVAL.span)
		}
	;

OptKeyMatch:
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
	|
	/* EMPTY */
		{
		$$ = int64('s')
		}
	;

OptKeyActions:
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
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

KeyUpdate:
	onKeyword updateKeyword KeyAction
		{
		validateKeyUpdateColumns(yylex, $3, yyVAL.span)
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
	| setKeyword nullKeyword OptParenthesizedColumnList
		{
		$$ = &KeyAction{Action: 'n', Cols: $3}
		}
	| setKeyword defaultKeyword OptParenthesizedColumnList
		{
		$$ = &KeyAction{Action: 'd', Cols: $3}
		}
	;

OptConstraintIncludeClause:
	includeKeyword '(' ColumnList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptConstraintIndexTablespace:
	usingKeyword indexKeyword tablespaceKeyword Identifier
		{
		$$ = $4
		yyVAL.span = yyS[yypt].span
		}
	|
	/* EMPTY */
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ExclusionConstraintList ',' ExclusionConstraintElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ExclusionConstraintElem:
	IndexElem withKeyword AnyOperator
		{
		$$ = &ast.List{Items: []ast.Node{$1, $3}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| IndexElem withKeyword operatorKeyword '(' AnyOperator ')'
		{
		$$ = &ast.List{Items: []ast.Node{$1, $5}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// Table alterations
// ALTER TABLE statement
AlterTableStmt:
	alterKeyword tableKeyword TableName AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Table: relationName($3), Only: $3.(*ast.TableSource).Only}, $4, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Table: relationName($5), Only: $5.(*ast.TableSource).Only, MissingOk: true}, $6, yyVAL.span)
		}
	| alterKeyword indexKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "INDEX", Table: relationName(makeRangeVarFromAnyName($3))}, $4, yyVAL.span)
		}
	| alterKeyword indexKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "INDEX", Table: relationName(makeRangeVarFromAnyName($5)), MissingOk: true}, $6, yyVAL.span)
		}
	| alterKeyword indexKeyword RelationNameParts attachKeyword partitionKeyword RelationNameParts
		{
		$$ = &ast.AlterTableStmt{Objtype: "INDEX", Table: relationName(makeRangeVarFromAnyName($3)), Specs: []*ast.AlterTableSpec{{Tp: ast.AlterTableAttachPartition, NewTable: relationName(makeRangeVar($6))}}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "SEQUENCE", Table: relationName(makeRangeVarFromAnyName($3))}, $4, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "SEQUENCE", Table: relationName(makeRangeVarFromAnyName($5)), MissingOk: true}, $6, yyVAL.span)
		}
	| alterKeyword viewKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "VIEW", Table: relationName(makeRangeVarFromAnyName($3))}, $4, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "VIEW", Table: relationName(makeRangeVarFromAnyName($5)), MissingOk: true}, $6, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "MATERIALIZED VIEW", Table: relationName(makeRangeVarFromAnyName($4))}, $5, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "MATERIALIZED VIEW", Table: relationName(makeRangeVarFromAnyName($6)), MissingOk: true}, $7, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "FOREIGN TABLE", Table: relationName($4), Only: $4.(*ast.TableSource).Only}, $5, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCommandList
		{
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "FOREIGN TABLE", Table: relationName($6), Only: $6.(*ast.TableSource).Only, MissingOk: true}, $7, yyVAL.span)
		}
	/* ALTER TABLE ALL IN TABLESPACE ... SET TABLESPACE ... */
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_TABLE), OrigTablespacename: $6, NewTablespacename: $9, Nowait: $10}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_TABLE), OrigTablespacename: $6, Roles: $9, NewTablespacename: $12, Nowait: $13}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_INDEX), OrigTablespacename: $6, NewTablespacename: $9, Nowait: $10}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_INDEX), OrigTablespacename: $6, Roles: $9, NewTablespacename: $12, Nowait: $13}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_MATVIEW), OrigTablespacename: $7, NewTablespacename: $10, Nowait: $11}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
		{
		$$ = &ast.AlterTableMoveAllStmt{ObjType: int(ast.OBJECT_MATVIEW), OrigTablespacename: $7, Roles: $10, NewTablespacename: $13, Nowait: $14}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterTableCommandList:
	AlterTableCmd
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AlterTableCommandList ',' AlterTableCmd
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterTableCmd:
	addKeyword ColumnDef
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: []*ast.ColumnDef{$2.(*ast.ColumnDef)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword columnKeyword ColumnDef
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: []*ast.ColumnDef{$3.(*ast.ColumnDef)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword columnKeyword ifKeyword notKeyword existsKeyword ColumnDef
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: []*ast.ColumnDef{$6.(*ast.ColumnDef)}, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword columnKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, OldColumnName: &ast.ColumnName{Name: $3}, Behavior: ast.DropBehavior(int($4))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword columnKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, OldColumnName: &ast.ColumnName{Name: $5}, Behavior: ast.DropBehavior(int($6)), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword defaultKeyword Expr
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableModifyColumn, OldColumnName: &ast.ColumnName{Name: $3}, Def: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropDefault, OldColumnName: &ast.ColumnName{Name: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetNotNull, OldColumnName: &ast.ColumnName{Name: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropNotNull, OldColumnName: &ast.ColumnName{Name: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier typeKeyword Typename OptCollationClause
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($5, $6)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword TableConstraint
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddConstraint, Constraint: $2.(*ast.Constraint)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword constraintKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_DropConstraint, Name: $3, Behavior: ast.DropBehavior(int($4))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword constraintKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_DropConstraint, Name: $5, Behavior: ast.DropBehavior(int($6)), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableOwner, Owner: $3.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER COLUMN ... TYPE ... USING */
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($7, $8)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier typeKeyword Typename OptCollationClause usingKeyword Expr
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($5, $6)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $3}, Def: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause usingKeyword Expr
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($7, $8)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $3}, Def: $10}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier typeKeyword Typename OptCollationClause
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($4, $5)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($6, $7)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause usingKeyword Expr
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($6, $7)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $2}, Def: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword defaultKeyword Expr
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableModifyColumn, OldColumnName: &ast.ColumnName{Name: $2}, Def: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier dropKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropDefault, OldColumnName: &ast.ColumnName{Name: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetNotNull, OldColumnName: &ast.ColumnName{Name: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier dropKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropNotNull, OldColumnName: &ast.ColumnName{Name: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier typeKeyword Typename OptCollationClause usingKeyword Expr
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildAlterColumnType($4, $5)}, Tp: ast.AlterTableAlterColumnType, OldColumnName: &ast.ColumnName{Name: $2}, Def: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER FOREIGN TABLE <name> ALTER [COLUMN] <colname> OPTIONS */
	| alterKeyword columnKeyword Identifier AlterGenericOptionsClause
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAlterColumn, OldColumnName: &ast.ColumnName{Name: $3}, Def: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier AlterGenericOptionsClause
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAlterColumn, OldColumnName: &ast.ColumnName{Name: $2}, Def: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* VALIDATE CONSTRAINT */
	| validateKeyword constraintKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableValidateConstraint, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER CONSTRAINT */
	| alterKeyword constraintKeyword Identifier OptConstraintAttributeSpec
		{
		if $4&ast.CAS_NOT_VALID != 0 {
			syntaxErrorAt(yylex, "FOREIGN KEY constraints cannot be marked NOT VALID", yyS[yypt].span)
		}
		if $4&ast.CAS_NO_INHERIT != 0 {
			syntaxErrorAt(yylex, "FOREIGN KEY constraints cannot be marked NO INHERIT", yyS[yypt].span)
		}
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAlterConstraint, Name: $3, ConstraintOptions: constraintOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* INHERIT / NO INHERIT */
	| inheritKeyword RelationNameParts
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableInherit, NewTable: tableNameFromList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword inheritKeyword RelationNameParts
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableNoInherit, NewTable: tableNameFromList($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ATTACH / DETACH PARTITION */
	| attachKeyword partitionKeyword RelationNameParts ForValues
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAttachPartition, NewTable: tableNameFromList($3), PartitionBound: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDetachPartition, NewTable: tableNameFromList($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts concurrentlyKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDetachPartition, NewTable: tableNameFromList($3), Concurrent: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts finalizeKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDetachPartition, NewTable: tableNameFromList($3), Finalize: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE TRIGGER */
	| enableKeyword triggerKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableTrigger, Name: $3, TriggerMode: "DEFAULT"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword alwaysKeyword triggerKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableTrigger, Name: $4, TriggerMode: "ALWAYS"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword replicaKeyword triggerKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableTrigger, Name: $4, TriggerMode: "REPLICA"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDisableTrigger, Name: $3, TriggerMode: "DEFAULT"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword triggerKeyword allKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableTrigger, Name: "ALL", TriggerMode: "ALL"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword allKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDisableTrigger, Name: "ALL", TriggerMode: "ALL"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword triggerKeyword userKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableTrigger, Name: "USER", TriggerMode: "USER"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword triggerKeyword userKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDisableTrigger, Name: "USER", TriggerMode: "USER"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE RULE */
	| enableKeyword ruleKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableRule, Name: $3, TriggerMode: "RULE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword alwaysKeyword ruleKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableRule, Name: $4, TriggerMode: "ALWAYS"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword replicaKeyword ruleKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableEnableRule, Name: $4, TriggerMode: "REPLICA"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword ruleKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDisableRule, Name: $3, TriggerMode: "RULE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ENABLE/DISABLE/FORCE ROW LEVEL SECURITY */
	| enableKeyword rowKeyword levelKeyword securityKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: "ENABLE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword rowKeyword levelKeyword securityKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: "DISABLE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword rowKeyword levelKeyword securityKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: "FORCE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword forceKeyword rowKeyword levelKeyword securityKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableRowLevelSecurity, RowLevelSecurity: "NO FORCE"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* CLUSTER ON / SET WITHOUT CLUSTER */
	| clusterKeyword onKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetCluster, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword withoutKeyword clusterKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetWithoutCluster}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET LOGGED / SET UNLOGGED */
	| setKeyword loggedKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetLogged}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword unloggedKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetUnlogged}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET ACCESS METHOD */
	| setKeyword accessKeyword methodKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetAccessMethod, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword accessKeyword methodKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetAccessMethod}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET/RESET storage params */
	| setKeyword RelOptions
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetRelOptions, RelOptions: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| resetKeyword RelOptions
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableResetRelOptions, RelOptions: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ADD COLUMN IF NOT EXISTS (without COLUMN keyword) */
	| addKeyword ifKeyword notKeyword existsKeyword ColumnDef
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, NewColumns: []*ast.ColumnDef{$5.(*ast.ColumnDef)}, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP (without COLUMN keyword) */
	| dropKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, OldColumnName: &ast.ColumnName{Name: $2}, Behavior: ast.DropBehavior(int($3))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, OldColumnName: &ast.ColumnName{Name: $4}, Behavior: ast.DropBehavior(int($5)), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* REPLICA IDENTITY */
	| replicaKeyword identityKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, ReplicaIdentity: "DEFAULT"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword fullKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, ReplicaIdentity: "FULL"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword nothingKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, ReplicaIdentity: "NOTHING"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| replicaKeyword identityKeyword usingKeyword indexKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableReplicaIdentity, Name: $5, ReplicaIdentity: "USING INDEX"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET STORAGE */
	| alterKeyword columnKeyword Identifier setKeyword storageKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStorage, OldColumnName: &ast.ColumnName{Name: $3}, Storage: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier setKeyword storageKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStorage, OldColumnName: &ast.ColumnName{Name: $3}, Storage: "default"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword storageKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStorage, OldColumnName: &ast.ColumnName{Name: $2}, Storage: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword storageKeyword defaultKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStorage, OldColumnName: &ast.ColumnName{Name: $2}, Storage: "default"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET STATISTICS */
	| alterKeyword columnKeyword Identifier setKeyword statisticsKeyword SignedIconst
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStatistics, OldColumnName: &ast.ColumnName{Name: $3}, Num: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword statisticsKeyword SignedIconst
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStatistics, OldColumnName: &ast.ColumnName{Name: $2}, Num: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword IConst setKeyword statisticsKeyword SignedIconst
		{
		checkColumnNumber(yylex, $3, yyS[yypt-3].span)
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStatistics, Num: $6, Def: makeIntConst($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword IConst setKeyword statisticsKeyword SignedIconst
		{
		checkColumnNumber(yylex, $2, yyS[yypt-3].span)
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetStatistics, Num: $5, Def: makeIntConst($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET COMPRESSION */
	| alterKeyword columnKeyword Identifier setKeyword ColumnCompression
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetCompression, OldColumnName: &ast.ColumnName{Name: $3}, Def: &ast.String{Str: $5}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword ColumnCompression
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetCompression, OldColumnName: &ast.ColumnName{Name: $2}, Def: &ast.String{Str: $4}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET/DROP EXPRESSION */
	| alterKeyword columnKeyword Identifier setKeyword expressionKeyword asKeyword '(' Expr ')'
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetExpression, OldColumnName: &ast.ColumnName{Name: $3}, Def: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier setKeyword expressionKeyword asKeyword '(' Expr ')'
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetExpression, OldColumnName: &ast.ColumnName{Name: $2}, Def: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier dropKeyword expressionKeyword OptIfExists
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_DropExpression, OldColumnName: &ast.ColumnName{Name: $3}, MissingOk: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* The explicit COLUMN spelling also accepts an empty option list. */
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword GeneratedWhen asKeyword identityKeyword
		{
		$$ = buildAddIdentity($3, $6, nil)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword GeneratedWhen asKeyword identityKeyword '(' OptSequenceOptionList ')'
		{
		$$ = buildAddIdentity($3, $6, $10)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword Identifier addKeyword generatedKeyword GeneratedWhen asKeyword identityKeyword OptParenthesizedSequenceOptionList
		{
		$$ = buildAddIdentity($2, $5, $8)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* DROP/SET IDENTITY */
	| alterKeyword columnKeyword Identifier dropKeyword identityKeyword OptIfExists
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_DropIdentity, OldColumnName: &ast.ColumnName{Name: $3}, MissingOk: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET GENERATED / identity options */
	| alterKeyword columnKeyword Identifier AlterIdentityColumnOptionList
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableGeneric, Subtype: ast.AT_SetIdentity, OldColumnName: &ast.ColumnName{Name: $3}, Def: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ALTER COLUMN ... SET (options) / RESET (options) */
	| alterKeyword columnKeyword Identifier setKeyword '(' DefList ')'
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetRelOptions, OldColumnName: &ast.ColumnName{Name: $3}, RelOptions: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword columnKeyword Identifier resetKeyword '(' DefList ')'
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableResetRelOptions, OldColumnName: &ast.ColumnName{Name: $3}, RelOptions: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET WITHOUT OIDS (deprecated but still parsed) */
	| setKeyword withoutKeyword oidsKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetOption, Name: "without", SetValue: "oids"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* SET TABLESPACE */
	| setKeyword tablespaceKeyword Identifier
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableSetTablespace, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* OPTIONS for foreign tables */
	| AlterGenericOptionsClause
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableForeignOptions, Def: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* OF typename */
	| ofKeyword QualifiedNameParts
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableOf, NewTable: tableNameFromList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* NOT OF */
	| notKeyword ofKeyword
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableNotOf}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptDropBehavior:
	cascadeKeyword
		{
		$$ = int64(ast.DROP_CASCADE)
		}
	| restrictKeyword
		{
		$$ = int64(ast.DROP_RESTRICT)
		}
	|
	/* EMPTY */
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
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TABLE, Relation: relationName($3), Only: $3.(*ast.TableSource).Only, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TABLE, Relation: relationName($5), Only: $5.(*ast.TableSource).Only, Newname: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_TABLE, Relation: relationName($3), Only: $3.(*ast.TableSource).Only, Subname: $6, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_TABLE, Relation: relationName($3), Only: $3.(*ast.TableSource).Only, Subname: $5, Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName renameKeyword constraintKeyword Identifier toKeyword Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameConstraint, Name: $6, NewColumnName: &ast.ColumnName{Name: $8}}
		$$ = &ast.AlterTableStmt{Table: relationName($3), Only: $3.(*ast.TableSource).Only, Specs: []*ast.AlterTableSpec{spec}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_TABLE, Relation: relationName($5), Only: $5.(*ast.TableSource).Only, Subname: $8, Newname: $10, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_TABLE, Relation: relationName($5), Only: $5.(*ast.TableSource).Only, Subname: $7, Newname: $9, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword constraintKeyword Identifier toKeyword Identifier
		{
		spec := &ast.AlterTableSpec{Tp: ast.AlterTableRenameConstraint, Name: $8, NewColumnName: &ast.ColumnName{Name: $10}}
		$$ = &ast.AlterTableStmt{Table: relationName($5), Only: $5.(*ast.TableSource).Only, Specs: []*ast.AlterTableSpec{spec}, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME INDEX */
	| alterKeyword indexKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_INDEX, Relation: relationName(makeRangeVarFromAnyName($3)), Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_INDEX, Relation: relationName(makeRangeVarFromAnyName($5)), Newname: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SEQUENCE */
	| alterKeyword sequenceKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_SEQUENCE, Relation: relationName(makeRangeVarFromAnyName($3)), Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_SEQUENCE, Relation: relationName(makeRangeVarFromAnyName($5)), Newname: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME VIEW */
	| alterKeyword viewKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($3)), Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($5)), Newname: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword RelationNameParts renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($3)), Subname: $6, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword RelationNameParts renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($3)), Subname: $5, Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME MATERIALIZED VIEW */
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($4)), Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($6)), Newname: $9, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($4)), Subname: $7, Newname: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($4)), Subname: $6, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FUNCTION / PROCEDURE / ROUTINE */
	| alterKeyword functionKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_FUNCTION, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_PROCEDURE, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_ROUTINE, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME AGGREGATE */
	| alterKeyword aggregateKeyword AggregateWithArgTypes renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_AGGREGATE, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME COLLATION */
	| alterKeyword collationKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLLATION, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME CONVERSION */
	| alterKeyword conversionKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_CONVERSION, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME DOMAIN */
	| alterKeyword domainKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_DOMAIN, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts renameKeyword constraintKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_DOMCONSTRAINT, Object: $3, Subname: $6, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SCHEMA */
	| alterKeyword schemaKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_SCHEMA, Subname: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME SERVER */
	| alterKeyword serverKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_FOREIGN_SERVER, Object: &ast.String{Str: $3}, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FOREIGN DATA WRAPPER */
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_FDW, Object: &ast.String{Str: $5}, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TYPE */
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TYPE, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword attributeKeyword Identifier toKeyword Identifier OptDropBehavior
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_ATTRIBUTE, RelationType: ast.OBJECT_TYPE, Relation: relationName(makeRangeVarFromAnyName($3)), Subname: $6, Newname: $8, Behavior: ast.DropBehavior($9)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME FOREIGN TABLE */
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($4), Only: $4.(*ast.TableSource).Only, Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($6), Only: $6.(*ast.TableSource).Only, Newname: $9, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($4), Only: $4.(*ast.TableSource).Only, Subname: $7, Newname: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($4), Only: $4.(*ast.TableSource).Only, Subname: $6, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword columnKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($6), Only: $6.(*ast.TableSource).Only, Subname: $9, Newname: $11, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName renameKeyword Identifier toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_COLUMN, RelationType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($6), Only: $6.(*ast.TableSource).Only, Subname: $8, Newname: $10, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME OPERATOR CLASS / FAMILY */
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_OPCLASS, Object: prependList(&ast.String{Str: $6}, $4), Newname: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_OPFAMILY, Object: prependList(&ast.String{Str: $6}, $4), Newname: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TEXT SEARCH */
	| alterKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TSPARSER, Object: $5, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TSDICTIONARY, Object: $5, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TSTEMPLATE, Object: $5, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TSCONFIGURATION, Object: $5, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME PUBLICATION / SUBSCRIPTION */
	| alterKeyword publicationKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_PUBLICATION, Object: &ast.String{Str: $3}, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_SUBSCRIPTION, Object: &ast.String{Str: $3}, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME RULE */
	| alterKeyword ruleKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_RULE, Relation: relationName(makeRangeVarFromAnyName($5)), Subname: $3, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TRIGGER */
	| alterKeyword triggerKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_TRIGGER, Relation: relationName(makeRangeVarFromAnyName($5)), Subname: $3, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME EVENT TRIGGER */
	| alterKeyword eventKeyword triggerKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_EVENT_TRIGGER, Object: &ast.String{Str: $4}, Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME STATISTICS */
	| alterKeyword statisticsKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_STATISTIC_EXT, Object: $3, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME POLICY */
	| alterKeyword policyKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_POLICY, Relation: relationName(makeRangeVarFromAnyName($5)), Subname: $3, Newname: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME LANGUAGE / DATABASE / TABLESPACE / ROLE */
	| alterKeyword OptProcedural languageKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_LANGUAGE, Object: &ast.String{Str: $4}, Newname: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.AlterDatabaseStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-3].span), RenameTo: syntaxIdent(yylex, $6, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier renameKeyword toKeyword Identifier
		{
		$$ = &ast.AlterTablespaceStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-3].span), RenameTo: syntaxIdent(yylex, $6, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_ROLE, Subname: $3.(*ast.RoleSpec).Rolename.Name, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec renameKeyword toKeyword Identifier
		{
		$$ = &ast.RenameStmt{RenameType: ast.OBJECT_ROLE, Subname: $3.(*ast.RoleSpec).Rolename.Name, Newname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Object drops
// DROP statement
DropStmt:
	dropKeyword ObjectTypeAnyName ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildObjectDropStmt(yylex, $2, $5, $6, true, yyVAL.span)
		}
	| dropKeyword ObjectTypeAnyName QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildObjectDropStmt(yylex, $2, $3, $4, false, yyVAL.span)
		}
	/* DROP TYPE / DROP DOMAIN */
	| dropKeyword typeKeyword QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($3), ast.OBJECT_TYPE, $4, false, yyVAL.span)
		}
	| dropKeyword typeKeyword ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_TYPE, $6, true, yyVAL.span)
		}
	| dropKeyword domainKeyword QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($3), ast.OBJECT_DOMAIN, $4, false, yyVAL.span)
		}
	| dropKeyword domainKeyword ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_DOMAIN, $6, true, yyVAL.span)
		}
	/* DROP SCHEMA / EXTENSION / LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| dropKeyword schemaKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($3), ast.OBJECT_SCHEMA, $4, false, yyVAL.span)
		}
	| dropKeyword schemaKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_SCHEMA, $6, true, yyVAL.span)
		}
	| dropKeyword extensionKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($3), ast.OBJECT_EXTENSION, $4, false, yyVAL.span)
		}
	| dropKeyword extensionKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_EXTENSION, $6, true, yyVAL.span)
		}
	/* DROP TRIGGER / POLICY / RULE ON relation */
	| dropKeyword triggerKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildDropTriggerStmt($3, $5, $6, false, yyVAL.span)
		}
	| dropKeyword triggerKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildDropTriggerStmt($5, $7, $8, true, yyVAL.span)
		}
	| dropKeyword policyKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildRelationDropStmt($3, $5, ast.OBJECT_POLICY, $6, false, yyVAL.span)
		}
	| dropKeyword policyKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildRelationDropStmt($5, $7, ast.OBJECT_POLICY, $8, true, yyVAL.span)
		}
	| dropKeyword ruleKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildRelationDropStmt($3, $5, ast.OBJECT_RULE, $6, false, yyVAL.span)
		}
	| dropKeyword ruleKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{
		$$ = buildRelationDropStmt($5, $7, ast.OBJECT_RULE, $8, true, yyVAL.span)
		}
	/* DROP EVENT TRIGGER */
	| dropKeyword eventKeyword triggerKeyword Identifier OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $4}}}), ast.OBJECT_EVENT_TRIGGER, $5, false, yyVAL.span)
		}
	| dropKeyword eventKeyword triggerKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $6}}}), ast.OBJECT_EVENT_TRIGGER, $7, true, yyVAL.span)
		}
	/* DROP LANGUAGE / PUBLICATION / SUBSCRIPTION */
	| dropKeyword languageKeyword Identifier OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $3}}}), ast.OBJECT_LANGUAGE, $4, false, yyVAL.span)
		}
	| dropKeyword languageKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $5}}}), ast.OBJECT_LANGUAGE, $6, true, yyVAL.span)
		}
	| dropKeyword publicationKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($3), ast.OBJECT_PUBLICATION, $4, false, yyVAL.span)
		}
	| dropKeyword publicationKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_PUBLICATION, $6, true, yyVAL.span)
		}
	/* DROP INDEX CONCURRENTLY */
	| dropKeyword indexKeyword concurrentlyKeyword OptIfExists QualifiedNamePartsList OptDropBehavior
		{
		$$ = buildConcurrentDropIndexStmt(yylex, $5, $6, $4, yyS[yypt].span, yyVAL.span)
		}
	/* DROP FOREIGN DATA WRAPPER / DROP SERVER */
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($5), ast.OBJECT_FDW, $6, false, yyVAL.span)
		}
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{
		$$ = buildGenericDropStmt(tableNamesFromNameList($7), ast.OBJECT_FDW, $8, true, yyVAL.span)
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

// Index definitions
// CREATE INDEX statement
CreateIndexStmt:
	createKeyword OptUnique indexKeyword OptConcurrently ifKeyword notKeyword existsKeyword RelationNameParts onKeyword TableName OptIndexAccessMethodClause '(' IndexParamList ')' OptInclude OptUniqueNullTreatment OptRelOptionsClause OptTablespace OptWhereClause
		{
		$$ = finishCreateIndexStmt(&ast.CreateIndexStmt{IndexName: indexNameFromList(yylex, $8), Table: relationName($10), Only: $10.(*ast.TableSource).Only, Unique: $2, NullsNotDistinct: $16, IfNotExists: true, Concurrently: $4, IndexColNames: indexElemColNames($13), Using: syntaxIdent(yylex, $11, yyS[yypt-8].span), WithOptions: $17, Tablespace: syntaxIdent(yylex, $18, yyS[yypt-1].span), Where: exprOrNil($19)}, $15, yyVAL.span)
		}
	| createKeyword OptUnique indexKeyword OptConcurrently OptIndexName onKeyword TableName OptIndexAccessMethodClause '(' IndexParamList ')' OptInclude OptUniqueNullTreatment OptRelOptionsClause OptTablespace OptWhereClause
		{
		$$ = finishCreateIndexStmt(&ast.CreateIndexStmt{IndexName: indexNameFromList(yylex, $5), Table: relationName($7), Only: $7.(*ast.TableSource).Only, Unique: $2, NullsNotDistinct: $13, Concurrently: $4, IndexColNames: indexElemColNames($10), Using: syntaxIdent(yylex, $8, yyS[yypt-8].span), WithOptions: $14, Tablespace: syntaxIdent(yylex, $15, yyS[yypt-1].span), Where: exprOrNil($16)}, $12, yyVAL.span)
		}
	;

OptInclude:
	includeKeyword '(' IndexIncludingParamList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

IndexIncludingParamList:
	IndexElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| IndexIncludingParamList ',' IndexElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptUnique:
	uniqueKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptConcurrently:
	concurrentlyKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptIndexAccessMethodClause:
	usingKeyword Identifier
		{
		$$ = $2
		yyVAL.span = yyS[yypt].span
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

IndexParamList:
	IndexElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| IndexParamList ',' IndexElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

IndexElem:
	Identifier OptCollationNameClause OptQualifiedNameParts OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Name: $1, Collation: $2, Opclass: $3, Ordering: ast.SortByDir($4), NullsOrdering: ast.SortByNulls($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Name: $1, Collation: $2, Opclass: $3, Opclassopts: $4, Ordering: ast.SortByDir($5), NullsOrdering: ast.SortByNulls($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless OptCollationNameClause OptQualifiedNameParts OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Expr: $1, Collation: $2, Opclass: $3, Ordering: ast.SortByDir($4), NullsOrdering: ast.SortByNulls($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Expr: $1, Collation: $2, Opclass: $3, Opclassopts: $4, Ordering: ast.SortByDir($5), NullsOrdering: ast.SortByNulls($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')' OptCollationNameClause OptQualifiedNameParts OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Expr: $2, Collation: $4, Opclass: $5, Ordering: ast.SortByDir($6), NullsOrdering: ast.SortByNulls($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')' OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
		{
		$$ = &ast.IndexElem{Expr: $2, Collation: $4, Opclass: $5, Opclassopts: $6, Ordering: ast.SortByDir($7), NullsOrdering: ast.SortByNulls($8)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// View definitions
// CREATE VIEW statement
CreateViewStmt:
	createKeyword OptTablePersistence viewKeyword RelationNameParts OptParenthesizedColumnList OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
		{
		$$ = buildCreateViewStmt(yylex, false, false, $2, $4, $5, $6, $8, $9, yyVAL.span)
		}
	| createKeyword orKeyword replaceKeyword OptTablePersistence viewKeyword RelationNameParts OptParenthesizedColumnList OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
		{
		$$ = buildCreateViewStmt(yylex, true, false, $4, $6, $7, $8, $10, $11, yyVAL.span)
		}
	| createKeyword OptTablePersistence recursiveKeyword viewKeyword RelationNameParts '(' ColumnList ')' OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
		{
		$$ = buildCreateViewStmt(yylex, false, true, $2, $5, $7, $9, $11, $12, yyVAL.span)
		}
	| createKeyword orKeyword replaceKeyword OptTablePersistence recursiveKeyword viewKeyword RelationNameParts '(' ColumnList ')' OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
		{
		$$ = buildCreateViewStmt(yylex, true, true, $4, $7, $9, $11, $13, $14, yyVAL.span)
		}
	;

OptViewCheckOption:
	withKeyword checkKeyword optionKeyword
		{
		$$ = int64(VIEW_CHECK_OPTION_CASCADED)
		}
	| withKeyword cascadedKeyword checkKeyword optionKeyword
		{
		$$ = int64(VIEW_CHECK_OPTION_CASCADED)
		}
	| withKeyword localKeyword checkKeyword optionKeyword
		{
		$$ = int64(VIEW_CHECK_OPTION_LOCAL)
		}
	|
	/* EMPTY */
		{
		$$ = int64(VIEW_CHECK_OPTION_NONE)
		}
	;

// Routine definitions
// CREATE FUNCTION / CREATE PROCEDURE
CreateFunctionStmt:
	createKeyword OptOrReplace functionKeyword FunctionName FuncArgsWithDefaults returnsKeyword FuncReturn OptCreateFuncOptionList OptRoutineBody
		{
		$$ = &ast.CreateFunctionStmt{OrReplace: $2, Name: tableNameFromList($4), Params: $5, Returns: $7, Options: routineOptions($8), Body: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace functionKeyword FunctionName FuncArgsWithDefaults returnsKeyword tableKeyword '(' TableFuncColumnList ')' OptCreateFuncOptionList OptRoutineBody
		{
		$$ = &ast.CreateFunctionStmt{OrReplace: $2, Name: tableNameFromList($4), Params: $5, ReturnTable: $9, Options: routineOptions($11), Body: $12}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace functionKeyword FunctionName FuncArgsWithDefaults OptCreateFuncOptionList OptRoutineBody
		{
		$$ = &ast.CreateFunctionStmt{OrReplace: $2, Name: tableNameFromList($4), Params: $5, Options: routineOptions($6), Body: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace procedureKeyword FunctionName FuncArgsWithDefaults OptCreateFuncOptionList OptRoutineBody
		{
		$$ = &ast.CreateFunctionStmt{OrReplace: $2, IsProcedure: true, Name: tableNameFromList($4), Params: $5, Options: routineOptions($6), Body: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptOrReplace:
	orKeyword replaceKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

FuncArgsWithDefaults:
	'(' FuncArgsWithDefaultsList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' ')'
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

FuncArgsWithDefaultsList:
	FuncArgWithDefault
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| FuncArgsWithDefaultsList ',' FuncArgWithDefault
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

FuncArgWithDefault:
	FuncArg
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncArg defaultKeyword Expr
		{
		$1.(*ast.FunctionParameter).Defexpr = $3
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncArg '=' Expr
		{
		$1.(*ast.FunctionParameter).Defexpr = $3
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncArg:
	ArgClass ParamName FuncType
		{
		$$ = &ast.FunctionParameter{Name: $2, ArgType: $3, Mode: ast.FunctionParameterMode($1), ExplicitIn: ast.FunctionParameterMode($1) == ast.FUNC_PARAM_IN}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ParamName ArgClass FuncType
		{
		$$ = &ast.FunctionParameter{Name: $1, ArgType: $3, Mode: ast.FunctionParameterMode($2), ExplicitIn: ast.FunctionParameterMode($2) == ast.FUNC_PARAM_IN}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ParamName FuncType
		{
		$$ = &ast.FunctionParameter{Name: $1, ArgType: $2, Mode: ast.FUNC_PARAM_IN}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ArgClass FuncType
		{
		$$ = &ast.FunctionParameter{ArgType: $2, Mode: ast.FunctionParameterMode($1), ExplicitIn: ast.FunctionParameterMode($1) == ast.FUNC_PARAM_IN}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncType
		{
		$$ = &ast.FunctionParameter{ArgType: $1, Mode: ast.FUNC_PARAM_IN}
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TableFuncColumnList ',' TableFuncColumn
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TableFuncColumn:
	ParamName FuncType
		{
		$$ = &ast.FunctionParameter{Name: $1, ArgType: $2, Mode: ast.FUNC_PARAM_TABLE}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncType:
	Typename
		{
		$$ = $1
		}
	| TypeFunctionName AttributeNameList '%' typeKeyword
		{
		$$ = buildPercentTypeName(yylex, syntaxIdent(yylex, $1, yyS[yypt-3].span), $2, yyVAL.span)
		}
	| setofKeyword TypeFunctionName AttributeNameList '%' typeKeyword
		{
		$$ = buildPercentTypeName(yylex, syntaxIdent(yylex, $2, yyS[yypt-3].span), $3, yyVAL.span)
		$$.SetOf, $$.FieldType.PGSetOf = true, true
		}
	;

OptCreateFuncOptionList:
	CreateFuncOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CreateFuncOptionList:
	CreateFuncOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| CreateFuncOptionList CreateFuncOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptRoutineBody:
	ReturnStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| beginKeyword atomicKeyword RoutineBodyStmtList endKeyword
		{
		$$ = &ast.BeginAtomicStmt{List: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RoutineBodyStmtList:
	RoutineBodyStmtList RoutineBodyStmt ';'
		{
		$$ = appendRoutineStatement($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	returnKeyword Expr
		{
		$$ = &ast.ReturnStmt{Expr: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateFuncOptionItem:
	asKeyword FuncAs
		{
		$$ = &ast.DefElem{Defname: "as", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NonReservedWordOrSConst
		{
		$$ = &ast.DefElem{Defname: "language", Arg: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transformKeyword TransformTypeList
		{
		$$ = &ast.DefElem{Defname: "transform", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| windowKeyword
		{
		$$ = &ast.DefElem{Defname: "window", Arg: &ast.Integer{Ival: 1}}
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| SConst ',' SConst
		{
		$$ = makeList2(&ast.String{Str: $1}, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TransformTypeList:
	forKeyword typeKeyword Typename
		{
		$$ = makeList(&ast.DataType{Type: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TransformTypeList ',' forKeyword typeKeyword Typename
		{
		$$ = appendList($1, &ast.DataType{Type: $5})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CommonFuncOptionItem:
	immutableKeyword
		{
		$$ = &ast.DefElem{Defname: "volatility", Arg: &ast.String{Str: "immutable"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| stableKeyword
		{
		$$ = &ast.DefElem{Defname: "volatility", Arg: &ast.String{Str: "stable"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| volatileKeyword
		{
		$$ = &ast.DefElem{Defname: "volatility", Arg: &ast.String{Str: "volatile"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| strictKeyword
		{
		$$ = &ast.DefElem{Defname: "strict", Arg: &ast.Integer{Ival: 1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| calledKeyword onKeyword nullKeyword inputKeyword
		{
		$$ = &ast.DefElem{Defname: "strict", Arg: &ast.Integer{Ival: 0}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| returnsKeyword nullKeyword onKeyword nullKeyword inputKeyword
		{
		$$ = &ast.DefElem{Defname: "strict", Arg: &ast.Integer{Ival: 1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword definerKeyword
		{
		$$ = &ast.DefElem{Defname: "security", Arg: &ast.Integer{Ival: 1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword invokerKeyword
		{
		$$ = &ast.DefElem{Defname: "security", Arg: &ast.Integer{Ival: 0}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| leakproofKeyword
		{
		$$ = &ast.DefElem{Defname: "leakproof", Arg: &ast.Integer{Ival: 1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword leakproofKeyword
		{
		$$ = &ast.DefElem{Defname: "leakproof", Arg: &ast.Integer{Ival: 0}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| costKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "cost", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rowsKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "rows", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| parallelKeyword Identifier
		{
		$$ = &ast.DefElem{Defname: "parallel", Arg: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword SetRestMore
		{
		$$ = &ast.DefElem{Defname: "set", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ResetStmt
		{
		$$ = &ast.DefElem{Defname: "set", Arg: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| supportKeyword QualifiedNameParts
		{
		$$ = &ast.DefElem{Defname: "support", Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE DATABASE statement
CreateDatabaseStmt:
	createKeyword databaseKeyword Identifier OptWithKeyword OptCreateDatabaseOptionList
		{
		$$ = &ast.CreateDatabaseStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), Options: defElemsToDatabaseOptions($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword databaseKeyword ifKeyword notKeyword existsKeyword Identifier OptWithKeyword OptCreateDatabaseOptionList
		{
		$$ = &ast.CreateDatabaseStmt{Name: syntaxIdent(yylex, $6, yyS[yypt-2].span), Options: defElemsToDatabaseOptions($8), IfNotExists: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCreateDatabaseOptionList:
	CreateDatabaseOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CreateDatabaseOptionList:
	CreateDatabaseOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| CreateDatabaseOptionList CreateDatabaseOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CreateDatabaseOptionItem:
	CreateDatabaseOptionName OptEq NumericOnly
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateDatabaseOptionName OptEq BooleanOrString
		{
		$$ = &ast.DefElem{Defname: $1, Arg: &ast.String{Str: $3}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateDatabaseOptionName OptEq defaultKeyword
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1}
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
OptEq:
	'='
		{

		}
	|
	/* EMPTY */
		{

		}
	;

// ALTER DATABASE
AlterDatabaseStmt:
	alterKeyword databaseKeyword Identifier withKeyword OptCreateDatabaseOptionList
		{
		$$ = &ast.AlterDatabaseStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), Options: defElemsToDatabaseOptions($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier OptCreateDatabaseOptionList
		{
		$$ = &ast.AlterDatabaseStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-1].span), Options: defElemsToDatabaseOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier setKeyword tablespaceKeyword Identifier
		{
		$$ = &ast.AlterDatabaseStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-3].span), Tablespace: syntaxIdent(yylex, $6, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP DATABASE [ IF EXISTS ] dbname [ [ WITH ] ( options ) ]
DropDatabaseStmt:
	dropKeyword databaseKeyword Identifier
		{
		$$ = &ast.DropdbStmt{Dbname: syntaxIdent(yylex, $3, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword ifKeyword existsKeyword Identifier
		{
		$$ = &ast.DropdbStmt{Dbname: syntaxIdent(yylex, $5, yyS[yypt].span), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword Identifier OptWithKeyword '(' DropOptionList ')'
		{
		$$ = &ast.DropdbStmt{Dbname: syntaxIdent(yylex, $3, yyS[yypt-4].span), Options: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword ifKeyword existsKeyword Identifier OptWithKeyword '(' DropOptionList ')'
		{
		$$ = &ast.DropdbStmt{Dbname: syntaxIdent(yylex, $5, yyS[yypt-4].span), MissingOk: true, Options: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropOptionList:
	DropOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| DropOptionList ',' DropOption
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DropOption:
	forceKeyword
		{
		$$ = &ast.DefElem{Defname: "force", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE SCHEMA
CreateSchemaStmt:
	createKeyword schemaKeyword OptSchemaName authorizationKeyword RoleSpec OptSchemaElementList
		{
		$$ = &ast.CreateSchemaStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-3].span), Authorization: $5.(*ast.RoleSpec), Elements: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword Identifier OptSchemaElementList
		{
		$$ = &ast.CreateSchemaStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-1].span), Elements: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword OptSchemaName authorizationKeyword RoleSpec OptSchemaElementList
		{
		if $9 != nil {
			syntaxErrorAt(yylex, "CREATE SCHEMA IF NOT EXISTS cannot include schema elements", $9.Span())
		}
		$$ = &ast.CreateSchemaStmt{Name: syntaxIdent(yylex, $6, yyS[yypt-3].span), Authorization: $8.(*ast.RoleSpec), IfNotExists: true, Elements: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword Identifier OptSchemaElementList
		{
		if $7 != nil {
			syntaxErrorAt(yylex, "CREATE SCHEMA IF NOT EXISTS cannot include schema elements", $7.Span())
		}
		$$ = &ast.CreateSchemaStmt{Name: syntaxIdent(yylex, $6, yyS[yypt-1].span), IfNotExists: true, Elements: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptSchemaElementList:
	OptSchemaElementList SchemaStmt
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	createKeyword OptTablePersistence sequenceKeyword RelationNameParts OptSequenceOptionList
		{
		$$ = &ast.CreateSequenceStmt{Name: relationName(makeRangeVar($4)), Options: $5, Temporary: $2 == 1, Unlogged: $2 == 2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptTablePersistence sequenceKeyword ifKeyword notKeyword existsKeyword RelationNameParts OptSequenceOptionList
		{
		$$ = &ast.CreateSequenceStmt{Name: relationName(makeRangeVar($7)), Options: $8, IfNotExists: true, Temporary: $2 == 1, Unlogged: $2 == 2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterSequenceStmt:
	alterKeyword sequenceKeyword RelationNameParts SequenceOptionList
		{
		$$ = &ast.AlterSeqStmt{Sequence: relationName(makeRangeVar($3)), Options: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts SequenceOptionList
		{
		$$ = &ast.AlterSeqStmt{Sequence: relationName(makeRangeVar($5)), Options: $6, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptParenthesizedSequenceOptionList:
	'(' SequenceOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptSequenceOptionList:
	SequenceOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

SequenceOptionList:
	SequenceOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| SequenceOptionList SequenceOptionElem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

SequenceOptionElem:
	asKeyword SimpleTypename
		{
		setTypeSyntax(yylex, $2, yyS[yypt].span, yyS[yypt].span)
		$$ = &ast.DefElem{Defname: "as", Arg: &ast.DataType{Type: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cacheKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "cache", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cycleKeyword
		{
		$$ = &ast.DefElem{Defname: "cycle", Arg: &ast.Boolean{Boolval: true}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword cycleKeyword
		{
		$$ = &ast.DefElem{Defname: "cycle", Arg: &ast.Boolean{}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| incrementKeyword OptBy NumericOnly
		{
		$$ = &ast.DefElem{Defname: "increment", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| maxvalueKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "maxvalue", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| minvalueKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "minvalue", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword maxvalueKeyword
		{
		$$ = &ast.DefElem{Defname: "maxvalue", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword minvalueKeyword
		{
		$$ = &ast.DefElem{Defname: "minvalue", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ownedKeyword byKeyword QualifiedNameParts
		{
		$$ = &ast.DefElem{Defname: "owned_by", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sequenceKeyword nameKeyword QualifiedNameParts
		{
		$$ = &ast.DefElem{Defname: "sequence_name", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| startKeyword OptWithKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "start", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword
		{
		$$ = &ast.DefElem{Defname: "restart", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword OptWithKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "restart", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| loggedKeyword
		{
		$$ = &ast.DefElem{Defname: "logged", Arg: &ast.Boolean{Boolval: true}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unloggedKeyword
		{
		$$ = &ast.DefElem{Defname: "logged", Arg: &ast.Boolean{}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptBy:
	byKeyword
		{
		/* nothing */
		}
	|
	/* EMPTY */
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AlterIdentityColumnOptionList AlterIdentityColumnOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterIdentityColumnOption:
	restartKeyword
		{
		$$ = &ast.DefElem{Defname: "restart", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword OptWithKeyword NumericOnly
		{
		$$ = &ast.DefElem{Defname: "restart", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword SequenceOptionElem
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword generatedKeyword GeneratedWhen
		{
		$$ = &ast.DefElem{Defname: "generated", Arg: makeIntConst($3), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE DOMAIN
CreateDomainStmt:
	createKeyword domainKeyword QualifiedNameParts OptAs Typename OptColumnConstraintList
		{
		$$ = &ast.CreateDomainStmt{Domainname: $3, Typname: $5, Constraints: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptAs:
	asKeyword
		{
		/* nothing */
		}
	|
	/* EMPTY */
		{
		/* nothing */
		}
	;

// ALTER DOMAIN
AlterDomainStmt:
	alterKeyword domainKeyword QualifiedNameParts AlterColumnDefault
		{
		$$ = setAlterDomainName($4.(*ast.AlterDomainStmt), $3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'N', Typname: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts setKeyword notKeyword nullKeyword
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'O', Typname: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts addKeyword DomainConstraint
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'C', Typname: $3, Def: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword constraintKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'X', Typname: $3, Name: $6, Behavior: ast.DropBehavior($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword constraintKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'X', Typname: $3, Name: $8, Behavior: ast.DropBehavior($9), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts validateKeyword constraintKeyword Identifier
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'V', Typname: $3, Name: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterColumnDefault:
	setKeyword defaultKeyword Expr
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'T', Def: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword defaultKeyword
		{
		$$ = &ast.AlterDomainStmt{Subtype: 'T'}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TYPE ... ENUM / ALTER TYPE ... COMPOSITE / ALTER COLLATION
AlterEnumStmt:
	alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst
		{
		$$ = &ast.AlterEnumStmt{Typname: $3, Newval: $7, NewvalIsAfter: true, SkipIfNewvalExists: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst beforeKeyword SConst
		{
		$$ = &ast.AlterEnumStmt{Typname: $3, Newval: $7, NewvalNeighbor: $9, HasNeighbor: true, SkipIfNewvalExists: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst afterKeyword SConst
		{
		$$ = &ast.AlterEnumStmt{Typname: $3, Newval: $7, NewvalNeighbor: $9, HasNeighbor: true, NewvalIsAfter: true, SkipIfNewvalExists: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword valueKeyword SConst toKeyword SConst
		{
		$$ = &ast.AlterEnumStmt{Typname: $3, Oldval: $6, HasOldval: true, Newval: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptIfNotExists:
	ifKeyword notKeyword existsKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

AlterCollationStmt:
	alterKeyword collationKeyword QualifiedNameParts refreshKeyword versionKeyword
		{
		$$ = &ast.AlterCollationStmt{Collname: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterCompositeTypeStmt:
	alterKeyword typeKeyword QualifiedNameParts AlterTypeCommandList
		{
		rv := makeRangeVarFromAnyName($3)
		rv.Relpersistence = 0
		$$ = buildAlterTableStmt(&ast.AlterTableStmt{Objtype: "TYPE", Table: relationName(rv)}, $4, yyVAL.span)
		}
	;

AlterTypeCommandList:
	AlterTypeCmd
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AlterTypeCommandList ',' AlterTypeCmd
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterTypeCmd:
	addKeyword attributeKeyword TableFuncElement OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableAddColumns, Attribute: true, NewColumns: []*ast.ColumnDef{$3.(*ast.ColumnDef)}, Behavior: ast.DropBehavior(int($4))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword attributeKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, Attribute: true, OldColumnName: &ast.ColumnName{Name: $3}, Behavior: ast.DropBehavior(int($4))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword attributeKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{Tp: ast.AlterTableDropColumn, Attribute: true, OldColumnName: &ast.ColumnName{Name: $5}, Behavior: ast.DropBehavior(int($6)), MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword attributeKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildTypedColumnDef($3, $7, $8)}, Tp: ast.AlterTableAlterColumnType, Attribute: true, OldColumnName: &ast.ColumnName{Name: $3}, Behavior: ast.DropBehavior(int($9))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword attributeKeyword Identifier typeKeyword Typename OptCollationClause OptDropBehavior
		{
		$$ = &ast.AlterTableSpec{NewColumns: []*ast.ColumnDef{buildTypedColumnDef($3, $5, $6)}, Tp: ast.AlterTableAlterColumnType, Attribute: true, OldColumnName: &ast.ColumnName{Name: $3}, Behavior: ast.DropBehavior(int($7))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TableFuncElement:
	Identifier Typename OptCollationClause
		{
		$$ = buildTypedColumnDef($1, $2, $3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCollationClause:
	collateKeyword QualifiedNameParts
		{
		$$ = &ast.CollateClause{Collname: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DefineStmt - CREATE AGGREGATE/OPERATOR/TYPE/TEXT SEARCH/COLLATION
DefineStmt:
	createKeyword OptOrReplace aggregateKeyword FunctionName AggrArgs Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_AGGREGATE, Replace: $2, Defnames: $4, Args: $5, Definition: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace aggregateKeyword FunctionName OldAggrDefinition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_AGGREGATE, Oldstyle: true, Replace: $2, Defnames: $4, Definition: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword operatorKeyword AnyOperator Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_OPERATOR, Defnames: $3, Definition: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword typeKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TYPE, Defnames: $3, Definition: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword typeKeyword QualifiedNameParts
		{
		/* Shell type (identified by lack of definition) */
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TYPE, Defnames: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TSPARSER, Defnames: $5, Definition: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TSDICTIONARY, Defnames: $5, Definition: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TSTEMPLATE, Defnames: $5, Definition: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_TSCONFIGURATION, Defnames: $5, Definition: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_COLLATION, Defnames: $3, Definition: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts Definition
		{
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_COLLATION, Defnames: $6, Definition: $7, IfNotExists: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword QualifiedNameParts fromKeyword QualifiedNameParts
		{
		definition := makeList(&ast.DefElem{Defname: "from", Arg: $5, Location: -1})
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_COLLATION, Defnames: $3, Definition: definition}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts fromKeyword QualifiedNameParts
		{
		definition := makeList(&ast.DefElem{Defname: "from", Arg: $8, Location: -1})
		$$ = &ast.DefineStmt{Kind: ast.OBJECT_COLLATION, Defnames: $6, Definition: definition, IfNotExists: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CompositeTypeStmt:
	createKeyword typeKeyword QualifiedNameParts asKeyword '(' OptTableFuncElementList ')'
		{
		$$ = &ast.CompositeTypeStmt{Typevar: makeRangeVarFromAnyName($3), Coldeflist: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateEnumStmt:
	createKeyword typeKeyword QualifiedNameParts asKeyword enumKeyword '(' OptEnumValList ')'
		{
		$$ = &ast.CreateEnumStmt{TypeName: tableNameFromList($3), Vals: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateRangeStmt:
	createKeyword typeKeyword QualifiedNameParts asKeyword rangeKeyword Definition
		{
		$$ = &ast.CreateRangeStmt{TypeName: tableNameFromList($3), Params: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

Definition:
	'(' DefList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DefList:
	DefElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| DefList ',' DefElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DefElem:
	ColLabel '=' DefArg
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

/* Note: any simple identifier will be returned as a type name! */
DefArg:
	FuncType
		{
		$$ = &ast.DataType{Type: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ReservedKeyword
		{
		$$ = &ast.String{Str: $1}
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
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noneKeyword
		{
		$$ = &ast.String{Str: "none"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OldAggrDefinition:
	'(' OldAggrList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OldAggrList:
	OldAggrElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OldAggrList ',' OldAggrElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = &ast.DefElem{Defname: $1, Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptEnumValList:
	EnumValList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

EnumValList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| EnumValList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptTableFuncElementList:
	TableFuncElementList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TableFuncElementList:
	TableFuncElement
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TableFuncElementList ',' TableFuncElement
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AggrArgs:
	'(' '*' ')'
		{
		/* agg(*) - returns 2-element list: [nil, Integer{-1}] */
		$$ = makeList2(nil, &ast.Integer{Ival: -1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' AggrArgsList ')'
		{
		/* normal args - returns 2-element list: [args, Integer{-1}] */
		$$ = makeList2($2, &ast.Integer{Ival: -1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' orderKeyword byKeyword AggrArgsList ')'
		{
		/* ordered-set agg with no direct args - returns 2-element list: [args, Integer{0}] */
		$$ = makeList2($4, &ast.Integer{Ival: 0})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' AggrArgsList orderKeyword byKeyword AggrArgsList ')'
		{
		/* ordered-set agg with direct args and ordered args */
		$$ = makeOrderedSetArgs($2, $5)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AggrArgsList:
	AggrArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AggrArgsList ',' AggrArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AggrArg:
	FuncArg
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Type names
// Type Name (Typename) rules
Typename:
	SimpleTypename OptArrayBoundList %prec unaryMinusPrecedence
		{
		$$ = applyTypeArrayBounds($1, arrayBounds($2), $2)
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| setofKeyword SimpleTypename OptArrayBoundList %prec unaryMinusPrecedence
		{
		$$ = applyTypeArrayBounds($2, arrayBounds($3), $3)
		$$.SetOf, $$.FieldType.PGSetOf = true, true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| SimpleTypename arrayKeyword '[' IConst ']'
		{
		$$ = applyTypeArrayBounds($1, []int64{$4}, []pkast.ArrayBound{syntaxArrayBound(yylex, $4, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span)})
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-4].span)
		}
	| setofKeyword SimpleTypename arrayKeyword '[' IConst ']'
		{
		$$ = applyTypeArrayBounds($2, []int64{$5}, []pkast.ArrayBound{syntaxArrayBound(yylex, $5, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span)})
		$$.SetOf, $$.FieldType.PGSetOf = true, true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-4].span)
		}
	| SimpleTypename arrayKeyword %prec unaryMinusPrecedence
		{
		$$ = applyTypeArrayBounds($1, []int64{-1}, []pkast.ArrayBound{{Span: yyS[yypt].span}})
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| setofKeyword SimpleTypename arrayKeyword %prec unaryMinusPrecedence
		{
		$$ = applyTypeArrayBounds($2, []int64{-1}, []pkast.ArrayBound{{Span: yyS[yypt].span}})
		$$.SetOf, $$.FieldType.PGSetOf = true, true
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	;

OptArrayBoundList:
	OptArrayBoundList '[' ']'
		{
		$$ = append($1, syntaxArrayBound(yylex, -1, loc.Cover(yyS[yypt-1].span, yyS[yypt].span), loc.InvalidSpan()))
		}
	| OptArrayBoundList '[' IConst ']'
		{
		$$ = append($1, syntaxArrayBound(yylex, $3, loc.Cover(yyS[yypt-2].span, yyS[yypt].span), yyS[yypt-1].span))
		}
	|
	/* EMPTY */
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
	| ConstInterval OptIntervalQualifier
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
	TypeFunctionName OptTypeModifiers
		{
		$$ = buildGenericTypeName(yylex, $2, syntaxIdent(yylex, $1, yyS[yypt-1].span))
		}
	| TypeFunctionName '.' AttrName OptTypeModifiers
		{
		$$ = buildGenericTypeName(yylex, $4, syntaxIdent(yylex, $1, yyS[yypt-3].span), syntaxIdent(yylex, $3, yyS[yypt-1].span))
		}
	;

OptTypeModifiers:
	'(' ExprList ')'
		{
		$$ = $2
		}
	|
	/* EMPTY */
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
	| floatKeyword OptFloatPrecision
		{
		$$ = applyFloatTypeSyntax($2)
		}
	| doubleKeyword precisionKeyword
		{
		$$ = newDataType("float8", -1, -1)
		}
	| decimalKeyword OptTypeModifiers
		{
		$$ = buildNumericTypeName(yylex, $2)
		}
	| decKeyword OptTypeModifiers
		{
		$$ = buildNumericTypeName(yylex, $2)
		}
	| numericKeyword OptTypeModifiers
		{
		$$ = buildNumericTypeName(yylex, $2)
		}
	;

OptFloatPrecision:
	'(' IConst ')'
		{
		$$ = newDataType(floatTypeName($2), -1, -1)
		$$.Modifiers = []ast.ExprNode{syntaxLiteral(yylex, pkast.LiteralInteger, fmt.Sprint($2), yyS[yypt-1].span)}
		}
	|
	/* EMPTY */
		{
		$$ = newDataType("float8", -1, -1)
		}
	;

Character:
	characterKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
		}
	| charKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
		}
	| nationalKeyword characterKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($3), int($5), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($3), -1, -1)
		}
	| nationalKeyword charKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($3), int($5), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($3), -1, -1)
		}
	| ncharKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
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

OptVarying:
	varyingKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

BitWithLength:
	bitKeyword OptVarying '(' ExprList ')'
		{
		$$ = buildBitTypeWithLength(yylex, $2, $4)
		}
	;

BitWithoutLength:
	bitKeyword OptVarying
		{
		$$ = buildBitTypeWithoutLength($2)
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
	characterKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
		}
	| charKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
		}
	| nationalKeyword characterKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($3), int($5), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($3), -1, -1)
		}
	| nationalKeyword charKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($3), int($5), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($3), -1, -1)
		}
	| ncharKeyword OptVarying '(' IConst ')'
		{
		$$ = newDataType(characterTypeName($2), int($4), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword OptVarying
		{
		$$ = newDataType(characterTypeName($2), -1, -1)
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
	timestampKeyword '(' IConst ')' OptTimezone
		{
		$$ = newDataType(datetimeTypeName("timestamp", $5), int($3), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timestampKeyword OptTimezone
		{
		$$ = newDataType(datetimeTypeName("timestamp", $2), -1, -1)
		}
	| timeKeyword '(' IConst ')' OptTimezone
		{
		$$ = newDataType(datetimeTypeName("time", $5), int($3), -1)
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timeKeyword OptTimezone
		{
		$$ = newDataType(datetimeTypeName("time", $2), -1, -1)
		}
	;

ConstInterval:
	intervalKeyword
		{
		$$ = newDataType("interval", -1, -1)
		$$.SetSpan(yyVAL.span)
		}
	;

OptTimezone:
	withLookaheadToken timeKeyword zoneKeyword
		{
		$$ = true
		}
	| withoutLookaheadToken timeKeyword zoneKeyword
		{
		$$ = false
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptIntervalQualifier:
	yearKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| monthKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MONTH)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| dayKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| hourKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| IntervalSecond
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| yearKeyword toKeyword monthKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_YEAR | ast.INTERVAL_MASK_MONTH)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| dayKeyword toKeyword hourKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| dayKeyword toKeyword minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| dayKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_DAY | ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| hourKeyword toKeyword minuteKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| hourKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_HOUR | ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| minuteKeyword toKeyword IntervalSecond
		{
		$$ = $3
		$$.Items[0] = makeIntConst(int64(ast.INTERVAL_MASK_MINUTE | ast.INTERVAL_MASK_SECOND))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

IntervalSecond:
	secondKeyword
		{
		$$ = makeList(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| secondKeyword '(' IConst ')'
		{
		$$ = makeList2(makeIntConst(int64(ast.INTERVAL_MASK_SECOND)), makeIntConst($3))
		$$.Items[1].SetSpan(yyS[yypt-1].span)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptPrepTypeClause:
	'(' TypeList ')'
		{
		$$ = $2
		}
	|
	/* EMPTY */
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

// ALTER FUNCTION / ALTER PROCEDURE / ALTER ROUTINE
AlterFunctionStmt:
	alterKeyword functionKeyword FunctionWithArgTypes AlterFuncOptionList OptRestrict
		{
		$$ = &ast.AlterFunctionStmt{Objtype: "FUNCTION", Func: $3, Actions: routineOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes AlterFuncOptionList OptRestrict
		{
		$$ = &ast.AlterFunctionStmt{Objtype: "PROCEDURE", Func: $3, Actions: routineOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes AlterFuncOptionList OptRestrict
		{
		$$ = &ast.AlterFunctionStmt{Objtype: "ROUTINE", Func: $3, Actions: routineOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterFuncOptionList:
	CommonFuncOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AlterFuncOptionList CommonFuncOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

/* Ignored, merely for SQL compliance */
OptRestrict:
	restrictKeyword
	|
	/* EMPTY */
	;

// DROP FUNCTION / DROP PROCEDURE / DROP ROUTINE
RemoveFuncStmt:
	dropKeyword functionKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildDropFunctionStmt($3, $4, false, yyVAL.span)
		}
	| dropKeyword functionKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildDropFunctionStmt($5, $6, true, yyVAL.span)
		}
	| dropKeyword procedureKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildDropProcedureStmt($3, $4, false, yyVAL.span)
		}
	| dropKeyword procedureKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildDropProcedureStmt($5, $6, true, yyVAL.span)
		}
	| dropKeyword routineKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildTypedDrop($3, ast.OBJECT_ROUTINE, $4, false, yyVAL.span)
		}
	| dropKeyword routineKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
		{
		$$ = buildTypedDrop($5, ast.OBJECT_ROUTINE, $6, true, yyVAL.span)
		}
	;

// DROP AGGREGATE
RemoveAggrStmt:
	dropKeyword aggregateKeyword AggregateDropList OptDropBehavior
		{
		$$ = buildTypedDrop($3, ast.OBJECT_AGGREGATE, $4, false, yyVAL.span)
		}
	| dropKeyword aggregateKeyword ifKeyword existsKeyword AggregateDropList OptDropBehavior
		{
		$$ = buildTypedDrop($5, ast.OBJECT_AGGREGATE, $6, true, yyVAL.span)
		}
	;

// DROP OPERATOR
RemoveOperStmt:
	dropKeyword operatorKeyword OperatorWithArgTypesList OptDropBehavior
		{
		$$ = buildTypedDrop($3, ast.OBJECT_OPERATOR, $4, false, yyVAL.span)
		}
	| dropKeyword operatorKeyword ifKeyword existsKeyword OperatorWithArgTypesList OptDropBehavior
		{
		$$ = buildTypedDrop($5, ast.OBJECT_OPERATOR, $6, true, yyVAL.span)
		}
	;

// function_with_argtypes and supporting rules
FunctionWithArgTypesList:
	FunctionWithArgTypes
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| FunctionWithArgTypesList ',' FunctionWithArgTypes
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

FunctionWithArgTypes:
	FunctionName FuncArgs
		{
		$$ = buildRoutineObject($1, $2, -1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TypeFunctionNameKeyword
		{
		$$ = &ast.ObjectWithArgs{Objname: makeList(&ast.String{Str: $1}), ArgsUnspecified: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier
		{
		$$ = &ast.ObjectWithArgs{Objname: makeList(&ast.String{Str: $1}), ArgsUnspecified: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier IndirectionList
		{
		$$ = &ast.ObjectWithArgs{Objname: checkFuncName(prependList(&ast.String{Str: $1}, $2)), ArgsUnspecified: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FuncArgs:
	'(' FuncArgsList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' ')'
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

FuncArgsList:
	FuncArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| FuncArgsList ',' FuncArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// aggregate_with_argtypes and supporting rules
AggregateWithArgTypes:
	FunctionName AggrArgs
		{
		$$ = buildAggregateObject($1, $2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AggregateDrop:
	AggregateWithArgTypes
	;

AggregateDropList:
	AggregateDrop
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AggregateDropList ',' AggregateDrop
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// operator_with_argtypes and supporting rules
OperatorWithArgTypesList:
	OperatorWithArgTypes
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OperatorWithArgTypesList ',' OperatorWithArgTypes
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OperatorWithArgTypes:
	AnyOperator OperArgTypes
		{
		$$ = &ast.ObjectWithArgs{Objname: $1, Objargs: $2, IsOperator: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperArgTypes:
	'(' Typename ')'
		{
		yylex.Error("missing argument, use NONE to denote the missing argument of a unary operator")
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' Typename ',' Typename ')'
		{
		$$ = makeList2(&ast.DataType{Type: $2}, &ast.DataType{Type: $4})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' noneKeyword ',' Typename ')'
		{
		$$ = makeList2(nil, &ast.DataType{Type: $4})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' Typename ',' noneKeyword ')'
		{
		$$ = makeList2(&ast.DataType{Type: $2}, nil)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// CREATE TRIGGER
CreateTriggerStmt:
	createKeyword OptOrReplace triggerKeyword Identifier TriggerActionTime TriggerEventSpec onKeyword RelationNameParts OptTriggerReferencing OptTriggerForSpec OptTriggerWhen executeKeyword FunctionOrPROCEDURE FunctionName '(' OptTriggerFuncArgList ')'
		{
		$$ = buildCreateTriggerStmt(&ast.CreateTrigStmt{Replace: $2, IsConstraint: false, Trigname: $4, Funcname: $14, Args: $16, Row: $10, Timing: int16($5), WhenClause: $11, TransitionRels: $9}, $6, $8, nil, 0, yyVAL.span)
		}
	| createKeyword OptOrReplace constraintKeyword triggerKeyword Identifier afterKeyword TriggerEventSpec onKeyword RelationNameParts OptConstraintFromTable OptConstraintAttributeSpec forKeyword eachKeyword rowKeyword OptTriggerWhen executeKeyword FunctionOrPROCEDURE FunctionName '(' OptTriggerFuncArgList ')'
		{
		$$ = buildCreateTriggerStmt(&ast.CreateTrigStmt{Replace: $2, IsConstraint: true, Trigname: $5, Funcname: $18, Args: $20, Row: true, Timing: int16(ast.TRIGGER_TYPE_AFTER), WhenClause: $15}, $7, $9, $10, $11, yyVAL.span)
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

TriggerEventSpec:
	TriggerOneEvent
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TriggerEventSpec orKeyword TriggerOneEvent
		{
		$$ = mergeTriggerEvents(yylex, $1, $3, yyVAL.span)
		}
	;

TriggerOneEvent:
	insertKeyword
		{
		$$ = &ast.List{Items: []ast.Node{&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_INSERT)}, nil}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| deleteKeyword
		{
		$$ = &ast.List{Items: []ast.Node{&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_DELETE)}, nil}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| updateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)}, nil}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| updateKeyword ofKeyword ColumnList
		{
		$$ = &ast.List{Items: []ast.Node{&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)}, $3}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| truncateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_TRUNCATE)}, nil}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptTriggerReferencing:
	referencingKeyword TriggerTransitionList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TriggerTransitionList:
	TriggerTransition
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TriggerTransitionList TriggerTransition
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TriggerTransition:
	TransitionOldOrNew TransitionRowOrTable OptAs TransitionRelName
		{
		$$ = &ast.TriggerTransition{Name: $4, IsNew: $1, IsTable: $2}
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

OptTriggerForSpec:
	forKeyword OptTriggerEachKeyword TriggerForType
		{
		$$ = $3
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptTriggerEachKeyword:
	eachKeyword
	|
	/* EMPTY */
	;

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

OptTriggerWhen:
	whenKeyword '(' Expr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FunctionOrPROCEDURE:
	functionKeyword
	| procedureKeyword
	;

OptTriggerFuncArgList:
	TriggerFuncArg
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OptTriggerFuncArgList ',' TriggerFuncArg
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TriggerFuncArg:
	IConst
		{
		$$ = &ast.String{Str: intToString($1)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| floatLiteralToken
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SConst
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptConstraintFromTable:
	fromKeyword RelationNameParts
		{
		$$ = makeRangeVar($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptConstraintAttributeSpec:
	/* EMPTY */

		{
		$$ = 0
		}
	| OptConstraintAttributeSpec ConstraintAttributeElem
		{
		newspec := $1 | $2
		if newspec&(ast.CAS_NOT_DEFERRABLE|ast.CAS_INITIALLY_DEFERRED) == ast.CAS_NOT_DEFERRABLE|ast.CAS_INITIALLY_DEFERRED {
			syntaxErrorAt(yylex, "constraint declared INITIALLY DEFERRED must be DEFERRABLE", yyS[yypt].span)
		} else if newspec&(ast.CAS_NOT_DEFERRABLE|ast.CAS_DEFERRABLE) == ast.CAS_NOT_DEFERRABLE|ast.CAS_DEFERRABLE ||
			newspec&(ast.CAS_INITIALLY_IMMEDIATE|ast.CAS_INITIALLY_DEFERRED) == ast.CAS_INITIALLY_IMMEDIATE|ast.CAS_INITIALLY_DEFERRED {
			syntaxErrorAt(yylex, "conflicting constraint properties", yyS[yypt].span)
		}
		$$ = newspec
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

OptNoInherit:
	noKeyword inheritKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptUniqueNullTreatment:
	nullsLookaheadToken distinctKeyword
		{
		$$ = false
		}
	| nullsLookaheadToken notKeyword distinctKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// CREATE EVENT TRIGGER / ALTER EVENT TRIGGER
CreateEventTriggerStmt:
	createKeyword eventKeyword triggerKeyword Identifier onKeyword ColLabel executeKeyword FunctionOrPROCEDURE FunctionName '(' ')'
		{
		$$ = &ast.CreateEventTrigStmt{Trigname: $4, Eventname: $6, Funcname: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword eventKeyword triggerKeyword Identifier onKeyword ColLabel whenKeyword EventTriggerWhenList executeKeyword FunctionOrPROCEDURE FunctionName '(' ')'
		{
		$$ = &ast.CreateEventTrigStmt{Trigname: $4, Eventname: $6, Whenclause: $8, Funcname: $11}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EventTriggerWhenList:
	EventTriggerWhenItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| EventTriggerWhenList andKeyword EventTriggerWhenItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

EventTriggerWhenItem:
	Identifier inKeyword '(' EventTriggerValueList ')'
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

EventTriggerValueList:
	SConst
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| EventTriggerValueList ',' SConst
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterEventTriggerStmt:
	alterKeyword eventKeyword triggerKeyword Identifier EnableTrigger
		{
		$$ = &ast.AlterEventTrigStmt{Trigname: $4, Tgenabled: byte($5)}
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
	createKeyword OptOrReplace ruleKeyword Identifier asKeyword onKeyword Event toKeyword RelationNameParts OptWhereClause doKeyword OptRuleActionMode RuleActionList
		{
		$$ = &ast.RuleStmt{Replace: $2, Relation: relationName(makeRangeVarFromAnyName($9)), Rulename: $4, WhereClause: $10, Event: ast.CmdType($7), Instead: $12, Actions: $13}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RuleActionList:
	nothingKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RuleActionStmt
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' RuleActionStmtList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

RuleActionStmtList:
	RuleActionStmtList ';' OptRuleActionStmt
		{
		$$ = buildRuleActionStmtList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OptRuleActionStmt
		{
		$$ = buildRuleActionStmtList(nil, $1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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

OptRuleActionStmt:
	RuleActionStmt
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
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

OptRuleActionMode:
	insteadKeyword
		{
		$$ = true
		}
	| alsoKeyword
		{
		$$ = false
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// CREATE LANGUAGE
CreatePLangStmt:
	createKeyword OptOrReplace OptTrusted OptProcedural languageKeyword Identifier
		{
		$$ = &ast.CreatePLangStmt{Replace: $2, Plname: $6, Pltrusted: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace OptTrusted OptProcedural languageKeyword Identifier handlerKeyword HandlerName OptInlineHandler OptValidator
		{
		$$ = &ast.CreatePLangStmt{Replace: $2, Plname: $6, Plhandler: $8, Plinline: $9, Plvalidator: $10, Pltrusted: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptTrusted:
	trustedKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptInlineHandler:
	inlineKeyword HandlerName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptValidator:
	validatorKeyword HandlerName
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| noKeyword validatorKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptProcedural:
	proceduralKeyword
	|
	/* EMPTY */
	;

// CREATE FOREIGN TABLE
CreateForeignTableStmt:
	createKeyword foreignKeyword tableKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause serverKeyword Identifier OptGenericOptionsClause
		{
		rv := makeRangeVar($4)
		stmt := &ast.CreateForeignTableStmt{Base: ast.CreateStmt{TableElts: $6, InhRelations: $8, IfNotExists: false}, Servername: $10, Options: $11}
		$$ = finishCreateForeignTable(stmt, rv, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause serverKeyword Identifier OptGenericOptionsClause
		{
		rv := makeRangeVar($7)
		stmt := &ast.CreateForeignTableStmt{Base: ast.CreateStmt{TableElts: $9, InhRelations: $11, IfNotExists: true}, Servername: $13, Options: $14}
		$$ = finishCreateForeignTable(stmt, rv, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList ForValues serverKeyword Identifier OptGenericOptionsClause
		{
		stmt := &ast.CreateForeignTableStmt{Base: ast.CreateStmt{TableElts: $8, Partbound: $9}, Servername: $11, Options: $12}
		$$ = finishCreateForeignPartition(stmt, $4, $7, yyS[yypt-3].span, yyVAL.span)
		}
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList ForValues serverKeyword Identifier OptGenericOptionsClause
		{
		stmt := &ast.CreateForeignTableStmt{Base: ast.CreateStmt{TableElts: $11, Partbound: $12, IfNotExists: true}, Servername: $14, Options: $15}
		$$ = finishCreateForeignPartition(stmt, $7, $10, yyS[yypt-3].span, yyVAL.span)
		}
	;

// IMPORT FOREIGN SCHEMA
ImportForeignSchemaStmt:
	importKeyword foreignKeyword schemaKeyword Identifier OptImportQualification fromKeyword serverKeyword Identifier intoKeyword Identifier OptGenericOptionsClause
		{
		$$ = buildImportForeignSchemaStmt($4, $5, $8, $10, $11)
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

OptImportQualification:
	ImportQualificationType '(' RelationExprList ')'
		{
		$$ = &importQualification{listType: ast.ImportForeignSchemaType($1), tableList: $3}
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

RelOptions:
	'(' RelOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptRelOptionsClause:
	withKeyword RelOptions
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

RelOptionList:
	RelOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RelOptionList ',' RelOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

RelOptionElem:
	ColLabel '=' DefArg
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '.' ColLabel '=' DefArg
		{
		$$ = &ast.DefElem{Defnamespace: $1, Defname: $3, Arg: $5, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '.' ColLabel
		{
		$$ = &ast.DefElem{Defnamespace: $1, Defname: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE ACCESS METHOD
CreateAmStmt:
	createKeyword accessKeyword methodKeyword Identifier typeKeyword AMType handlerKeyword HandlerName
		{
		$$ = &ast.CreateAmStmt{Amname: $4, Amtype: byte($6), HandlerName: $8}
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

// ALTER ... SET SCHEMA
AlterObjectSchemaStmt:
	alterKeyword aggregateKeyword AggregateWithArgTypes setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_AGGREGATE, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword collationKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_COLLATION, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_CONVERSION, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_DOMAIN, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_EXTENSION, Object: &ast.String{Str: $3}, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword functionKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_FUNCTION, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword OperatorWithArgTypes setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_OPERATOR, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_OPCLASS, Object: prependList(&ast.String{Str: $6}, $4), Newschema: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_OPFAMILY, Object: prependList(&ast.String{Str: $6}, $4), Newschema: $9}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_PROCEDURE, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_ROUTINE, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword TableName setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TABLE, Relation: relationName($3), Only: $3.(*ast.TableSource).Only, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TABLE, Relation: relationName($5), Only: $5.(*ast.TableSource).Only, Newschema: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_STATISTIC_EXT, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TSPARSER, Object: $5, Newschema: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TSDICTIONARY, Object: $5, Newschema: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TSTEMPLATE, Object: $5, Newschema: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TSCONFIGURATION, Object: $5, Newschema: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_SEQUENCE, Relation: relationName(makeRangeVarFromAnyName($3)), Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_SEQUENCE, Relation: relationName(makeRangeVarFromAnyName($5)), Newschema: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($3)), Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_VIEW, Relation: relationName(makeRangeVarFromAnyName($5)), Newschema: $8, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($4)), Newschema: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($6)), Newschema: $9, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword TableName setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($4), Only: $4.(*ast.TableSource).Only, Newschema: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_FOREIGN_TABLE, Relation: relationName($6), Only: $6.(*ast.TableSource).Only, Newschema: $9, MissingOk: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{
		$$ = &ast.AlterObjectSchemaStmt{ObjectType: ast.OBJECT_TYPE, Object: $3, Newschema: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER OPERATOR ... SET (...)
AlterOperatorStmt:
	alterKeyword operatorKeyword OperatorWithArgTypes setKeyword '(' OperatorDefList ')'
		{
		$$ = &ast.AlterOperatorStmt{Opername: $3.(*ast.ObjectWithArgs), Options: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperatorDefList:
	OperatorDefElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OperatorDefList ',' OperatorDefElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OperatorDefElem:
	ColLabel '=' noneKeyword
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1, ExplicitNone: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel '=' OperatorDefArg
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColLabel
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OperatorDefArg:
	FuncType
		{
		$$ = &ast.DataType{Type: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ReservedKeyword
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AllOp
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| operatorKeyword '(' AnyOperator ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| NumericOnly
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SConst
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TYPE ... SET (...)
AlterTypeStmt:
	alterKeyword typeKeyword QualifiedNameParts setKeyword '(' OperatorDefList ')'
		{
		$$ = &ast.AlterTypeStmt{TypeName: tableNameFromList($3), Options: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TEXT SEARCH DICTIONARY
AlterTSDictionaryStmt:
	alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts Definition
		{
		$$ = &ast.AlterTSDictionaryStmt{Dictname: $5, Options: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TEXT SEARCH CONFIGURATION
AlterTSConfigurationStmt:
	alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts addKeyword mappingKeyword forKeyword NameList withKeyword QualifiedNamePartsList
		{
		$$ = &ast.AlterTSConfigurationStmt{Kind: ast.ALTER_TSCONFIG_ADD_MAPPING, Cfgname: $5, Tokentype: $9, Dicts: $11}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword forKeyword NameList withKeyword QualifiedNamePartsList
		{
		$$ = &ast.AlterTSConfigurationStmt{Kind: ast.ALTER_TSCONFIG_ALTER_MAPPING_FOR_TOKEN, Cfgname: $5, Tokentype: $9, Dicts: $11, Override: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword replaceKeyword QualifiedNameParts withKeyword QualifiedNameParts
		{
		$$ = &ast.AlterTSConfigurationStmt{Kind: ast.ALTER_TSCONFIG_REPLACE_DICT, Cfgname: $5, Dicts: makeList2($9, $11), Replace: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword forKeyword NameList replaceKeyword QualifiedNameParts withKeyword QualifiedNameParts
		{
		$$ = &ast.AlterTSConfigurationStmt{Kind: ast.ALTER_TSCONFIG_REPLACE_DICT_FOR_TOKEN, Cfgname: $5, Tokentype: $9, Dicts: makeList2($11, $13), Replace: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts dropKeyword mappingKeyword OptIfExists forKeyword NameList
		{
		$$ = &ast.AlterTSConfigurationStmt{Kind: ast.ALTER_TSCONFIG_DROP_MAPPING, Cfgname: $5, Tokentype: $10, MissingOk: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE STATISTICS
CreateStatsStmt:
	createKeyword statisticsKeyword OptQualifiedNameParts OptStatisticsKindList onKeyword StatisticsParamList fromKeyword TableRefList
		{
		$$ = &ast.CreateStatsStmt{Defnames: $3, StatTypes: $4, Exprs: $6, Relations: statsRelations($8, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword statisticsKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts OptStatisticsKindList onKeyword StatisticsParamList fromKeyword TableRefList
		{
		$$ = &ast.CreateStatsStmt{Defnames: $6, StatTypes: $7, Exprs: $9, Relations: statsRelations($11, yyS[yypt].span), IfNotExists: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptStatisticsKindList:
	'(' NameList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

StatisticsParamList:
	StatsParam
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| StatisticsParamList ',' StatsParam
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

StatsParam:
	Identifier
		{
		$$ = &ast.StatsElem{Name: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless
		{
		$$ = &ast.StatsElem{Expr: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')'
		{
		$$ = &ast.StatsElem{Expr: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER STATISTICS
AlterStatsStmt:
	alterKeyword statisticsKeyword QualifiedNameParts setKeyword statisticsKeyword SetStatisticsValue
		{
		$$ = buildAlterStatsStmt($3, $6, false)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword ifKeyword existsKeyword QualifiedNameParts setKeyword statisticsKeyword SetStatisticsValue
		{
		$$ = buildAlterStatsStmt($5, $8, true)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

SetStatisticsValue:
	SignedIconst
		{
		$$ = &ast.Integer{Ival: $1}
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
	createKeyword operatorKeyword classKeyword QualifiedNameParts OptDefault forKeyword typeKeyword Typename usingKeyword Identifier OptOpFamily asKeyword OpClassItemList
		{
		$$ = &ast.CreateOpClassStmt{Opclassname: $4, IsDefault: $5, Datatype: $8, Amname: $10, Opfamilyname: $11, Items: $13}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OpClassItemList:
	OpClassItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OpClassItemList ',' OpClassItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OpClassItem:
	operatorKeyword IConst AnyOperator OptOpClassPurpose OptRecheck
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_OPERATOR, Name: &ast.ObjectWithArgs{Objname: $3, IsOperator: true}, Number: int($2), OrderFamily: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| operatorKeyword IConst OperatorWithArgTypes OptOpClassPurpose OptRecheck
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_OPERATOR, Name: $3.(*ast.ObjectWithArgs), Number: int($2), OrderFamily: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst FunctionWithArgTypes
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_FUNCTION, Name: $3.(*ast.ObjectWithArgs), Number: int($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst '(' TypeList ')' FunctionWithArgTypes
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_FUNCTION, Name: $6.(*ast.ObjectWithArgs), Number: int($2), ClassArgs: opClassArgs($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| storageKeyword Typename
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_STORAGETYPE, Storedtype: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptDefault:
	defaultKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptOpFamily:
	familyKeyword QualifiedNameParts
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptOpClassPurpose:
	forKeyword searchKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| forKeyword orderKeyword byKeyword QualifiedNameParts
		{
		$$ = $4
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptRecheck:
	recheckKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// CREATE OPERATOR FAMILY
CreateOpFamilyStmt:
	createKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier
		{
		$$ = &ast.CreateOpFamilyStmt{Opfamilyname: $4, Amname: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER OPERATOR FAMILY
AlterOpFamilyStmt:
	alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier addKeyword OpClassItemList
		{
		$$ = &ast.AlterOpFamilyStmt{Opfamilyname: $4, Amname: $6, IsDrop: false, Items: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier dropKeyword OpClassDropList
		{
		$$ = &ast.AlterOpFamilyStmt{Opfamilyname: $4, Amname: $6, IsDrop: true, Items: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OpClassDropList:
	OpClassDrop
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OpClassDropList ',' OpClassDrop
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OpClassDrop:
	operatorKeyword IConst '(' TypeList ')'
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_OPERATOR, Number: int($2), ClassArgs: opClassArgs($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword IConst '(' TypeList ')'
		{
		$$ = &ast.CreateOpClassItem{Itemtype: ast.OPCLASS_ITEM_FUNCTION, Number: int($2), ClassArgs: opClassArgs($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DROP OPERATOR CLASS / FAMILY
DropOpClassStmt:
	dropKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropStmt{Objects: tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4)), RemoveType: int(ast.OBJECT_OPCLASS), Behavior: int($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword classKeyword ifKeyword existsKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropStmt{Objects: tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6)), RemoveType: int(ast.OBJECT_OPCLASS), Behavior: int($9), Missing_ok: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropOpFamilyStmt:
	dropKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropStmt{Objects: tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4)), RemoveType: int(ast.OBJECT_OPFAMILY), Behavior: int($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword familyKeyword ifKeyword existsKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropStmt{Objects: tableNamesFromNameList(prependList(&ast.String{Str: $8}, $6)), RemoveType: int(ast.OBJECT_OPFAMILY), Behavior: int($9), Missing_ok: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE CAST / DROP CAST
CreateCastStmt:
	createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword functionKeyword FunctionWithArgTypes OptCastContext
		{
		$$ = &ast.CreateCastStmt{Sourcetype: $4, Targettype: $6, Func: $10.(*ast.ObjectWithArgs), Context: ast.CoercionContext($11)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withoutKeyword functionKeyword OptCastContext
		{
		$$ = &ast.CreateCastStmt{Sourcetype: $4, Targettype: $6, Context: ast.CoercionContext($10)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword inoutKeyword OptCastContext
		{
		$$ = &ast.CreateCastStmt{Sourcetype: $4, Targettype: $6, Context: ast.CoercionContext($10), Inout: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCastContext:
	asKeyword implicitKeyword
		{
		$$ = int64(ast.COERCION_IMPLICIT)
		}
	| asKeyword assignmentKeyword
		{
		$$ = int64(ast.COERCION_ASSIGNMENT)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.COERCION_EXPLICIT)
		}
	;

DropCastStmt:
	dropKeyword castKeyword OptIfExists '(' Typename asKeyword Typename ')' OptDropBehavior
		{
		$$ = buildTypedDrop(makeList2(&ast.DataType{Type: $5}, &ast.DataType{Type: $7}), ast.OBJECT_CAST, $9, $3, yyVAL.span)
		}
	;

OptIfExists:
	ifKeyword existsKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */             %prec unboundedKeyword
		{
		$$ = false
		}
	;

// CREATE TRANSFORM / DROP TRANSFORM
CreateTransformStmt:
	createKeyword OptOrReplace transformKeyword forKeyword Typename languageKeyword Identifier '(' TransformElementList ')'
		{
		fromsql, tosql := transformElementFunctions($9)
		$$ = &ast.CreateTransformStmt{Replace: $2, TypeName: $5, Lang: $7, Fromsql: fromsql, Tosql: tosql}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransformElementList:
	fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes ',' toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($5, $11)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes ',' fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($11, $5)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| fromKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2($5, nil)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| toKeyword sqlKeyword withKeyword functionKeyword FunctionWithArgTypes
		{
		$$ = makeList2(nil, $5)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DropTransformStmt:
	dropKeyword transformKeyword OptIfExists forKeyword Typename languageKeyword Identifier OptDropBehavior
		{
		$$ = buildTypedDrop(makeList2(&ast.DataType{Type: $5}, &ast.String{Str: $7}), ast.OBJECT_TRANSFORM, $8, $3, yyVAL.span)
		}
	;

// CREATE CONVERSION
CreateConversionStmt:
	createKeyword OptDefault conversionKeyword QualifiedNameParts forKeyword SConst toKeyword SConst fromKeyword QualifiedNameParts
		{
		$$ = &ast.CreateConversionStmt{ConversionName: $4, ForEncodingName: $6, ToEncodingName: $8, FuncName: $10, Def: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE TABLE AS / CREATE MATERIALIZED VIEW
OptWithData:
	withKeyword dataKeyword
		{
		$$ = true
		}
	| withKeyword noKeyword dataKeyword
		{
		$$ = false
		}
	|
	/* EMPTY */
		{
		$$ = true
		}
	;

OptUnlogged:
	unloggedKeyword
		{
		$$ = int64(ast.RELPERSISTENCE_UNLOGGED)
		}
	|
	/* EMPTY */
		{
		$$ = int64(ast.RELPERSISTENCE_PERMANENT)
		}
	;

CreateMatViewStmt:
	createKeyword OptUnlogged materializedKeyword viewKeyword CreateMVTarget asKeyword SelectStmt OptWithData
		{
		stmt := &ast.CreateTableAsStmt{Into: $5.(*ast.IntoClause), Query: $7, Objtype: "OBJECT_MATVIEW", IfNotExists: false}
		$$ = finishCreateMatView(stmt, $2, $8, yyVAL.span)
		}
	| createKeyword OptUnlogged materializedKeyword viewKeyword ifKeyword notKeyword existsKeyword CreateMVTarget asKeyword SelectStmt OptWithData
		{
		stmt := &ast.CreateTableAsStmt{Into: $8.(*ast.IntoClause), Query: $10, Objtype: "OBJECT_MATVIEW", IfNotExists: true}
		$$ = finishCreateMatView(stmt, $2, $11, yyVAL.span)
		}
	;

CreateMVTarget:
	RelationNameParts OptParenthesizedColumnList OptTableAccessMethodClause OptRelOptionsClause OptTablespace
		{
		$$ = &ast.IntoClause{Rel: relationName(makeRangeVarFromAnyName($1)), ColNames: $2, AccessMethod: $3, Options: $4, TableSpaceName: syntaxIdent(yylex, $5, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Utility / Management

// Transactions
// Transaction statements
TransactionStmt:
	abortKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.RollbackStmt{Chain: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| startKeyword transactionKeyword OptTransactionModeList
		{
		isolation, readOnly, deferrable := transactionModes($3)
		$$ = &ast.BeginStmt{IsolationLevel: isolation, ReadOnly: readOnly, Deferrable: deferrable}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| prepareKeyword transactionKeyword SConst
		{
		$$ = &ast.TransactionStmt{Kind: ast.TRANS_STMT_PREPARE, Gid: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commitKeyword preparedKeyword SConst
		{
		$$ = &ast.TransactionStmt{Kind: ast.TRANS_STMT_COMMIT_PREPARED, Gid: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword preparedKeyword SConst
		{
		$$ = &ast.TransactionStmt{Kind: ast.TRANS_STMT_ROLLBACK_PREPARED, Gid: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commitKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.CommitStmt{Chain: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.RollbackStmt{Chain: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword toKeyword savepointKeyword Identifier
		{
		$$ = &ast.RollbackStmt{SavepointName: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword toKeyword Identifier
		{
		$$ = &ast.RollbackStmt{SavepointName: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| savepointKeyword Identifier
		{
		$$ = &ast.SavepointStmt{Name: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| releaseKeyword savepointKeyword Identifier
		{
		$$ = &ast.ReleaseSavepointStmt{Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| releaseKeyword Identifier
		{
		$$ = &ast.ReleaseSavepointStmt{Name: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

BeginEndTransactionStmt:
	beginKeyword OptTransactionKeyword OptTransactionModeList
		{
		isolation, readOnly, deferrable := transactionModes($3)
		$$ = &ast.BeginStmt{Begin: true, IsolationLevel: isolation, ReadOnly: readOnly, Deferrable: deferrable}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| endKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.CommitStmt{Chain: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptTransactionKeyword:
	workKeyword
		{

		}
	| transactionKeyword
		{

		}
	|
	/* EMPTY */
		{

		}
	;

OptTransactionChain:
	andKeyword chainKeyword
		{
		$$ = true
		}
	| andKeyword noKeyword chainKeyword
		{
		$$ = false
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// Statement inspection
// EXPLAIN statement
ExplainStmt:
	explainKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $2.(ast.StmtNode)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword analyzeKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $3.(ast.StmtNode), Analyze: true, Options: []string{"analyze"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword verboseKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $3.(ast.StmtNode), Options: []string{"verbose"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword analyzeKeyword verboseKeyword ExplainableStmt
		{
		$$ = &ast.ExplainStmt{Stmt: $4.(ast.StmtNode), Analyze: true, Options: []string{"analyze", "verbose"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| explainKeyword '(' UtilityOptionList ')' ExplainableStmt
		{
		options, format := explainOptionList(yylex, $3)
		$$ = &ast.ExplainStmt{Stmt: $5.(ast.StmtNode), Options: options, Format: format}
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
	copyKeyword OptBinary TableName OptParenthesizedColumnList CopyFrom OptProgram CopyFileName OptCopyDelimiter OptCopyWithKeyword CopyOptions OptWhereClause
		{
		$$ = buildCopyStmt(yylex, &ast.CopyStmt{Table: relationName($3), Columns: columnNamesFromList($4), IsFrom: $5, Program: $6, WhereClause: $11}, $7, $2, $8, $10, yyS[yypt].span, yyVAL.span)
		}
	| copyKeyword '(' PreparableStmt ')' toKeyword OptProgram CopyFileName OptCopyWithKeyword CopyOptions
		{
		$$ = buildCopyStmt(yylex, &ast.CopyStmt{Query: $3, IsFrom: false, Program: $6}, $7, nil, nil, $9, loc.InvalidSpan(), yyVAL.span)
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

OptProgram:
	programKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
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

OptCopyWithKeyword:
	withKeyword
		{

		}
	|
	/* EMPTY */
		{

		}
	;

CopyOptions:
	OptCopyOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' UtilityOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

/* old-style COPY option syntax */
OptCopyOptionList:
	OptCopyOptionList CopyOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CopyOptionItem:
	binaryKeyword
		{
		$$ = &ast.DefElem{Defname: "format", Arg: &ast.String{Str: "binary"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| freezeKeyword
		{
		$$ = &ast.DefElem{Defname: "freeze", Arg: &ast.Boolean{Boolval: true}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| delimiterKeyword OptAs SConst
		{
		$$ = &ast.DefElem{Defname: "delimiter", Arg: &ast.String{Str: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword OptAs SConst
		{
		$$ = &ast.DefElem{Defname: "null", Arg: &ast.String{Str: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| csvKeyword
		{
		$$ = &ast.DefElem{Defname: "format", Arg: &ast.String{Str: "csv"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| headerKeyword
		{
		$$ = &ast.DefElem{Defname: "header", Arg: &ast.Boolean{Boolval: true}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| quoteKeyword OptAs SConst
		{
		$$ = &ast.DefElem{Defname: "quote", Arg: &ast.String{Str: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| escapeKeyword OptAs SConst
		{
		$$ = &ast.DefElem{Defname: "escape", Arg: &ast.String{Str: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword quoteKeyword ColumnList
		{
		$$ = &ast.DefElem{Defname: "force_quote", Arg: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword quoteKeyword '*'
		{
		$$ = &ast.DefElem{Defname: "force_quote", Arg: &ast.A_Star{}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword notKeyword nullKeyword ColumnList
		{
		$$ = &ast.DefElem{Defname: "force_not_null", Arg: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword notKeyword nullKeyword '*'
		{
		$$ = &ast.DefElem{Defname: "force_not_null", Arg: &ast.A_Star{}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword nullKeyword ColumnList
		{
		$$ = &ast.DefElem{Defname: "force_null", Arg: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forceKeyword nullKeyword '*'
		{
		$$ = &ast.DefElem{Defname: "force_null", Arg: &ast.A_Star{}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| encodingKeyword SConst
		{
		$$ = &ast.DefElem{Defname: "encoding", Arg: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

/* The following exist for backward compatibility with very old versions */
OptBinary:
	binaryKeyword
		{
		$$ = &ast.DefElem{Defname: "format", Arg: &ast.String{Str: "binary"}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCopyDelimiter:
	OptUsing delimitersKeyword SConst
		{
		$$ = &ast.DefElem{Defname: "delimiter", Arg: &ast.String{Str: $3}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptUsing:
	usingKeyword
	|
	/* EMPTY */
	;

UtilityOptionList:
	UtilityOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| UtilityOptionList ',' UtilityOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

UtilityOptionElem:
	UtilityOptionName OptUtilityOptionArg
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptUtilityOptionArg:
	BooleanOrString
		{
		$$ = &ast.String{Str: $1}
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
		$$ = &ast.String{Str: "default"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' UtilityOptionArgList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

UtilityOptionArgList:
	BooleanOrString
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| UtilityOptionArgList ',' BooleanOrString
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// Access control
// GRANT / REVOKE statements
GrantStmt:
	grantKeyword Privileges onKeyword PrivilegeTarget toKeyword GranteeList OptWithGrantOption OptGrantedBy
		{
		t := $4.(*ast.PrivilegeTarget)
		$$ = &ast.GrantStmt{ObjectType: t.ObjectType, Objects: t.Objects, TargetNodes: t.TargetNodes, Privs: privElems($2), Users: userSpecs($6), GrantOption: $7, Grantor: roleSpecOrNil($8)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RevokeStmt:
	revokeKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
		{
		t := $4.(*ast.PrivilegeTarget)
		$$ = &ast.RevokeStmt{ObjectType: t.ObjectType, Objects: t.Objects, TargetNodes: t.TargetNodes, Privs: privElems($2), Users: userSpecs($6), Behavior: ast.DropBehavior($8), Grantor: roleSpecOrNil($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
		{
		t := $7.(*ast.PrivilegeTarget)
		$$ = &ast.RevokeStmt{ObjectType: t.ObjectType, Objects: t.Objects, TargetNodes: t.TargetNodes, Privs: privElems($5), Users: userSpecs($9), Behavior: ast.DropBehavior($11), GrantOption: true, Grantor: roleSpecOrNil($10)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PrivilegeTarget:
	QualifiedNamePartsList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeTable, Objects: tableNamesFromNameList($1)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword QualifiedNamePartsList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeTable, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sequenceKeyword QualifiedNamePartsList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeSequence, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| foreignKeyword dataKeyword wrapperKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeForeignDataWrapper, Objects: tableNamesFromNameList($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| foreignKeyword serverKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeForeignServer, Objects: tableNamesFromNameList($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| functionKeyword FunctionWithArgTypesList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeFunction, Objects: objectWithArgsNames($2), TargetNodes: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| procedureKeyword FunctionWithArgTypesList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeProcedure, Objects: objectWithArgsNames($2), TargetNodes: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| routineKeyword FunctionWithArgTypesList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeRoutine, Objects: objectWithArgsNames($2), TargetNodes: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| typeKeyword QualifiedNamePartsList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeUserType, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| domainKeyword QualifiedNamePartsList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeDomain, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeLanguage, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| largeKeyword objectKeyword NumericOnlyList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeLargeObject, TargetNodes: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeSchema, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| databaseKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeDatabase, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablespaceKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeTablespace, Objects: tableNamesFromNameList($2)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword tablesKeyword inKeyword schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeAllTablesInSchema, Objects: tableNamesFromNameList($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword sequencesKeyword inKeyword schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeAllSequencesInSchema, Objects: tableNamesFromNameList($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword functionsKeyword inKeyword schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeAllFunctionsInSchema, Objects: tableNamesFromNameList($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword proceduresKeyword inKeyword schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeAllProceduresInSchema, Objects: tableNamesFromNameList($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword routinesKeyword inKeyword schemaKeyword NameList
		{
		$$ = &ast.PrivilegeTarget{ObjectType: ast.ObjectTypeAllRoutinesInSchema, Objects: tableNamesFromNameList($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

Privileges:
	allKeyword privilegesKeyword '(' ColumnList ')'
		{
		$$ = makeList(&ast.AccessPriv{Cols: $4})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| allKeyword '(' ColumnList ')'
		{
		$$ = makeList(&ast.AccessPriv{Cols: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| allKeyword privilegesKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| PrivilegeList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

PrivilegeList:
	Privilege
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| PrivilegeList ',' Privilege
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

Privilege:
	selectKeyword OptParenthesizedColumnList
		{
		$$ = &ast.AccessPriv{PrivName: "select", Cols: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword OptParenthesizedColumnList
		{
		$$ = &ast.AccessPriv{PrivName: "references", Cols: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptParenthesizedColumnList
		{
		$$ = &ast.AccessPriv{PrivName: "create", Cols: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword systemKeyword
		{
		$$ = &ast.AccessPriv{PrivName: "alter system"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier OptParenthesizedColumnList
		{
		$$ = &ast.AccessPriv{PrivName: $1, Cols: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GranteeList:
	Grantee
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| GranteeList ',' Grantee
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = buildRoleSpec(ast.ROLESPEC_CSTRING, syntaxIdent(yylex, $1, yyS[yypt].span), yyVAL.span)
		}
	| currentRoleKeyword
		{
		$$ = buildRoleSpec(ast.ROLESPEC_CURRENT_ROLE, lex.Ident{}, yyVAL.span)
		}
	| currentUserKeyword
		{
		$$ = buildRoleSpec(ast.ROLESPEC_CURRENT_USER, lex.Ident{}, yyVAL.span)
		}
	| sessionUserKeyword
		{
		$$ = buildRoleSpec(ast.ROLESPEC_SESSION_USER, lex.Ident{}, yyVAL.span)
		}
	;

OptWithGrantOption:
	withKeyword grantKeyword optionKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// GRANT / REVOKE ROLE statements
GrantRoleStmt:
	grantKeyword PrivilegeList toKeyword RoleList OptGrantedBy
		{
		$$ = &ast.GrantRoleStmt{Roles: grantRoleNames($2, yylex), Users: $4, Grantor: roleSpecOrNil($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| grantKeyword PrivilegeList toKeyword RoleList withKeyword GrantRoleOptionList OptGrantedBy
		{
		$$ = &ast.GrantRoleStmt{Roles: grantRoleNames($2, yylex), Users: $4, Options: $6, Grantor: roleSpecOrNil($7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RevokeRoleStmt:
	revokeKeyword PrivilegeList fromKeyword RoleList OptGrantedBy OptDropBehavior
		{
		$$ = &ast.RevokeRoleStmt{Roles: grantRoleNames($2, yylex), Users: $4, Grantor: roleSpecOrNil($5), Behavior: ast.DropBehavior($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword Identifier optionKeyword forKeyword PrivilegeList fromKeyword RoleList OptGrantedBy OptDropBehavior
		{
		$$ = &ast.RevokeRoleStmt{Roles: grantRoleNames($5, yylex), Users: $7, GrantOption: $2, Grantor: roleSpecOrNil($8), Behavior: ast.DropBehavior($9)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GrantRoleOptionList:
	GrantRoleOptionList ',' GrantRoleOption
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| GrantRoleOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

GrantRoleOption:
	ColLabel GrantRoleOptionValue
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GrantRoleOptionValue:
	optionKeyword
		{
		$$ = &ast.Boolean{Boolval: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| trueKeyword
		{
		$$ = &ast.Boolean{Boolval: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| falseKeyword
		{
		$$ = &ast.Boolean{Boolval: false}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptGrantedBy:
	grantedKeyword byKeyword RoleSpec
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE ROLE / USER / GROUP
CreateRoleStmt:
	createKeyword roleKeyword RoleId OptWithKeyword OptCreateRoleOptionList
		{
		$$ = buildCreateRoleStmt(true, syntaxIdent(yylex, $3, yyS[yypt-2].span), $5, yyVAL.span)
		}
	;

CreateUserStmt:
	createKeyword userKeyword RoleId OptWithKeyword OptCreateRoleOptionList
		{
		$$ = buildCreateRoleStmt(false, syntaxIdent(yylex, $3, yyS[yypt-2].span), $5, yyVAL.span)
		}
	;

CreateGroupStmt:
	createKeyword groupKeyword RoleId OptWithKeyword OptCreateRoleOptionList
		{
		$$ = &ast.CreateRoleStmt{StmtType: ast.ROLESTMT_GROUP, Role: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptWithKeyword:
	withKeyword
		{

		}
	| withLookaheadToken
		{

		}
	|
	/* EMPTY */
		{

		}
	;

OptCreateRoleOptionList:
	OptCreateRoleOptionList CreateRoleOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptAlterRoleOptionList:
	OptAlterRoleOptionList AlterRoleOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterRoleOption:
	passwordKeyword SConst
		{
		$$ = &ast.DefElem{Defname: "password", Arg: &ast.String{Str: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| passwordKeyword nullKeyword
		{
		$$ = &ast.DefElem{Defname: "password", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| encryptedKeyword passwordKeyword SConst
		{
		$$ = &ast.DefElem{Defname: "password", Arg: &ast.String{Str: $3}, Location: -1}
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
		$$ = &ast.DefElem{Defname: "inherit", Arg: &ast.Boolean{Boolval: true}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| connectionKeyword limitKeyword SignedIconst
		{
		$$ = &ast.DefElem{Defname: "connectionlimit", Arg: &ast.Integer{Ival: int64($3)}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| validKeyword untilKeyword SConst
		{
		$$ = &ast.DefElem{Defname: "validUntil", Arg: &ast.String{Str: $3}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| userKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "rolemembers", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| identifierToken
		{
		$$ = buildIdentifierRoleOption(yylex, $1, yyVAL.span)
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
		$$ = &ast.DefElem{Defname: "sysid", Arg: &ast.Integer{Ival: int64($2)}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| adminKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "adminmembers", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "rolemembers", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| inKeyword roleKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "addroleto", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| inKeyword groupKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "addroleto", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ROLE / USER (with inline opt_with to avoid reduce-reduce conflicts)
AlterRoleStmt:
	alterKeyword roleKeyword RoleSpec
		{
		$$ = buildAlterRoleStmt(true, $3, nil, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec withKeyword OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(true, $3, $5, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(true, $3, prependList($4, $5), yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec withKeyword OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(false, $3, $5, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(false, $3, prependList($4, $5), yyVAL.span)
		}
	| alterKeyword groupKeyword RoleSpec withKeyword OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(true, $3, $5, yyVAL.span)
		}
	| alterKeyword groupKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
		{
		$$ = buildAlterRoleStmt(true, $3, prependList($4, $5), yyVAL.span)
		}
	;

// ALTER ROLE SET/RESET (inlined opt_in_database to avoid reduce-reduce conflict)
AlterRoleSetStmt:
	alterKeyword roleKeyword RoleSpec SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Role: $3.(*ast.RoleSpec), Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword RoleSpec inKeyword databaseKeyword Identifier SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Role: $3.(*ast.RoleSpec), Database: $6, Setstmt: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword allKeyword SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword roleKeyword allKeyword inKeyword databaseKeyword Identifier SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Database: $6, Setstmt: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Role: $3.(*ast.RoleSpec), Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword RoleSpec inKeyword databaseKeyword Identifier SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Role: $3.(*ast.RoleSpec), Database: $6, Setstmt: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword allKeyword SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword userKeyword allKeyword inKeyword databaseKeyword Identifier SetResetClause
		{
		$$ = &ast.AlterRoleSetStmt{Database: $6, Setstmt: $7}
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
		$$ = buildDropRoleStmt(true, false, $3, yyVAL.span)
		}
	| dropKeyword roleKeyword ifKeyword existsKeyword RoleList
		{
		$$ = buildDropRoleStmt(true, true, $5, yyVAL.span)
		}
	| dropKeyword userKeyword RoleList
		{
		$$ = buildDropRoleStmt(false, false, $3, yyVAL.span)
		}
	| dropKeyword userKeyword ifKeyword existsKeyword RoleList
		{
		$$ = buildDropRoleStmt(false, true, $5, yyVAL.span)
		}
	| dropKeyword groupKeyword RoleList
		{
		$$ = buildDropRoleStmt(true, false, $3, yyVAL.span)
		}
	| dropKeyword groupKeyword ifKeyword existsKeyword RoleList
		{
		$$ = buildDropRoleStmt(true, true, $5, yyVAL.span)
		}
	;

// ALTER GROUP
AlterGroupStmt:
	alterKeyword groupKeyword RoleSpec AddDrop userKeyword RoleList
		{
		$$ = &ast.AlterRoleStmt{Role: $3.(*ast.RoleSpec), Action: int($4), Options: makeList(&ast.DefElem{Defname: "rolemembers", Arg: $6, Location: -1})}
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

AlterDatabaseSetStmt:
	alterKeyword databaseKeyword Identifier SetResetClause
		{
		$$ = &ast.AlterDatabaseSetStmt{Dbname: syntaxIdent(yylex, $3, yyS[yypt-1].span), Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER SYSTEM
AlterSystemStmt:
	alterKeyword systemKeyword setKeyword GenericSet
		{
		$$ = &ast.AlterSystemStmt{Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword systemKeyword resetKeyword GenericReset
		{
		$$ = &ast.AlterSystemStmt{Setstmt: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

RoleList:
	RoleSpec
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RoleList ',' RoleSpec
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = &ast.DiscardStmt{Mode: "ALL"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword tempKeyword
		{
		$$ = &ast.DiscardStmt{Mode: "TEMP"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword temporaryKeyword
		{
		$$ = &ast.DiscardStmt{Mode: "TEMP"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword plansKeyword
		{
		$$ = &ast.DiscardStmt{Mode: "PLANS"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| discardKeyword sequencesKeyword
		{
		$$ = &ast.DiscardStmt{Mode: "SEQUENCES"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// LISTEN
ListenStmt:
	listenKeyword Identifier
		{
		$$ = &ast.ListenStmt{Channel: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// UNLISTEN
UnlistenStmt:
	unlistenKeyword Identifier
		{
		$$ = &ast.UnlistenStmt{Channel: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| unlistenKeyword '*'
		{
		$$ = &ast.UnlistenStmt{All: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// NOTIFY
NotifyStmt:
	notifyKeyword Identifier
		{
		$$ = &ast.NotifyStmt{Channel: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notifyKeyword Identifier ',' SConst
		{
		$$ = &ast.NotifyStmt{Channel: $2, Payload: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// LOAD
LoadStmt:
	loadKeyword FileName
		{
		$$ = &ast.LoadStmt{Path: $2}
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
		$$ = &ast.CloseCursorStmt{Name: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| closeKeyword allKeyword
		{
		$$ = &ast.CloseCursorStmt{All: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// SET CONSTRAINTS
ConstraintsSetStmt:
	setKeyword constraintsKeyword ConstraintsSetList ConstraintsSetMode
		{
		$$ = &ast.ConstraintsSetStmt{Names: $3, Deferred: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ConstraintsSetList:
	allKeyword
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RelationNameList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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

// SET variable
SetStmt:
	setKeyword SetRest
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| setKeyword localKeyword SetRest
		{
		$$ = buildLocalSetStmt($3)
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
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_MULTI, Name: "TRANSACTION", Args: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword characteristicsKeyword asKeyword transactionKeyword TransactionModeList
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_MULTI, Name: "SESSION CHARACTERISTICS", Args: $5}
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
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: $1, Args: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName '=' VarList
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: $1, Args: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName toKeyword defaultKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_DEFAULT, Name: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| VarName '=' defaultKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_DEFAULT, Name: $1}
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
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_CURRENT, Name: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| timeKeyword zoneKeyword ZoneValue
		{
		$$ = buildTimeZoneSetStmt($3)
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
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "search_path", Args: makeList(makeStringConst($2))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| namesKeyword OptEncoding
		{
		$$ = buildNamesSetStmt($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword NonReservedWordOrSConst
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "role", Args: makeList(makeStringConst($2))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| roleKeyword defaultKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_DEFAULT, Name: "role"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword NonReservedWordOrSConst
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_VALUE, Name: "session_authorization", Args: makeList(makeStringConst($3))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword defaultKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_DEFAULT, Name: "session_authorization"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| xmlKeyword optionKeyword DocumentOrContent
		{
		$$ = buildXMLOptionSetStmt($3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transactionKeyword snapshotKeyword SConst
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_SET_MULTI, Name: "TRANSACTION SNAPSHOT", Args: makeList(makeStringConst($3))}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

VarList:
	VarValue
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| VarList ',' VarValue
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = &ast.A_Const{Val: $1}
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
		$$ = &ast.A_Const{Val: $1}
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

OptEncoding:
	SConst
		{
		$$ = $1
		}
	| defaultKeyword
		{
		$$ = ""
		}
	|
	/* EMPTY */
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
		$$ = &ast.DefElem{Defname: "transaction_isolation", Arg: makeStringConst($3), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| readKeyword onlyKeyword
		{
		$$ = &ast.DefElem{Defname: "transaction_read_only", Arg: makeIntConst(1), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| readKeyword writeKeyword
		{
		$$ = &ast.DefElem{Defname: "transaction_read_only", Arg: makeIntConst(0), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deferrableKeyword
		{
		$$ = &ast.DefElem{Defname: "transaction_deferrable", Arg: makeIntConst(1), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| notKeyword deferrableKeyword
		{
		$$ = &ast.DefElem{Defname: "transaction_deferrable", Arg: makeIntConst(0), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

TransactionModeList:
	TransactionModeItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TransactionModeList ',' TransactionModeItem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TransactionModeList TransactionModeItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptTransactionModeList:
	TransactionModeList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// SHOW variable
ShowStmt:
	showKeyword VarName
		{
		$$ = &ast.ShowStmt{Tp: showStmtType($2), DBName: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword timeKeyword zoneKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowVariables, DBName: "timezone"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword transactionKeyword isolationKeyword levelKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowVariables, DBName: "transaction_isolation"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword sessionKeyword authorizationKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowVariables, DBName: "session_authorization"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| showKeyword allKeyword
		{
		$$ = &ast.ShowStmt{Tp: ast.ShowVariables, DBName: "all"}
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
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_RESET, Name: "timezone"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| transactionKeyword isolationKeyword levelKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_RESET, Name: "transaction_isolation"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sessionKeyword authorizationKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_RESET, Name: "session_authorization"}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericReset:
	VarName
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_RESET, Name: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword
		{
		$$ = &ast.VariableSetStmt{Kind: ast.VAR_RESET_ALL}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Prepared statements
// PREPARE / EXECUTE / DEALLOCATE
PrepareStmt:
	prepareKeyword Identifier OptPrepTypeClause asKeyword PreparableStmt
		{
		$$ = &ast.PrepareStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-3].span), Params: $3, Stmt: $5.(ast.StmtNode)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
	executeKeyword Identifier OptExecuteParamClause
		{
		$$ = &ast.ExecuteStmt{Name: syntaxIdent(yylex, $2, yyS[yypt-1].span), Args: exprsFromList($3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptExecuteParamClause:
	'(' ExprList ')'
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = nil
		}
	;

DeallocateStmt:
	deallocateKeyword Identifier
		{
		$$ = &ast.DeallocateStmt{Name: syntaxIdent(yylex, $2, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword prepareKeyword Identifier
		{
		$$ = &ast.DeallocateStmt{Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword allKeyword
		{
		$$ = &ast.DeallocateStmt{All: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| deallocateKeyword prepareKeyword allKeyword
		{
		$$ = &ast.DeallocateStmt{All: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Table maintenance
// TRUNCATE TABLE
TruncateTableStmt:
	truncateKeyword OptTable RelationExprList OptIdentityRestartClause OptDropBehavior
		{
		tables := tableNamesFromList($3)
		stmt := truncateStmtWithPrimaryTable(&ast.TruncateTableStmt{Tables: tables, Behavior: dropBehaviorName(int($5)), Only: truncateOnly($3), RestartIdentity: $4})
		for i, item := range $3.Items {
			if src, ok := item.(*ast.TableSource); i > 0 && ok && src.Only {
				if stmt.LaterOnly == nil { stmt.LaterOnly = make([]bool, len(tables)) }
				stmt.LaterOnly[i] = true
			}
		}
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptIdentityRestartClause:
	continueKeyword identityKeyword
		{
		$$ = false
		}
	| restartKeyword identityKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptTable:
	tableKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// LOCK TABLE
LockStmt:
	lockKeyword OptTable RelationExprList OptLockModeClause OptNowait
		{
		$$ = &ast.LockStmt{Relations: $3, Mode: int($4), Nowait: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptLockModeClause:
	inKeyword LockType modeKeyword
		{
		$$ = $2
		}
	|
	/* EMPTY */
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

OptNowait:
	nowaitKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// VACUUM / ANALYZE
VacuumStmt:
	vacuumKeyword OptFull OptFreeze OptVerbose OptAnalyze OptVacuumRelationList
		{
		$$ = &ast.VacuumStmt{Relations: $6, Options: buildVacuumOptions($2, $3, $4, $5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| vacuumKeyword '(' UtilityOptionList ')' OptVacuumRelationList
		{
		$$ = &ast.VacuumStmt{Relations: $5, Options: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AnalyzeStmt:
	AnalyzeKeyword OptVerbose OptVacuumRelationList
		{
		$$ = &ast.AnalyzeTableStmt{Relations: $3, Options: buildVacuumOptions(false, false, $2, false)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| AnalyzeKeyword '(' UtilityOptionList ')' OptVacuumRelationList
		{
		$$ = &ast.AnalyzeTableStmt{Relations: $5, Options: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AnalyzeKeyword:
	analyzeKeyword
	| analyseKeyword
	;

OptFull:
	fullKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptFreeze:
	freezeKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptVerbose:
	verboseKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

OptAnalyze:
	AnalyzeKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

VacuumRelation:
	RelationNameParts OptParenthesizedColumnList
		{
		$$ = &ast.VacuumRelation{Relation: tableNameFromList($1), VaCols: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

VacuumRelationList:
	VacuumRelation
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| VacuumRelationList ',' VacuumRelation
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptVacuumRelationList:
	VacuumRelationList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// CLUSTER
ClusterStmt:
	clusterKeyword '(' UtilityOptionList ')' RelationNameParts OptClusterIndexSpecification
		{
		$$ = &ast.ClusterStmt{Table: tableNameFromList($5), Index: indexName($6), Verbose: hasDefElem($3, "verbose")}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword '(' UtilityOptionList ')'
		{
		$$ = &ast.ClusterStmt{Verbose: hasDefElem($3, "verbose")}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword OptVerbose RelationNameParts OptClusterIndexSpecification
		{
		$$ = &ast.ClusterStmt{Table: tableNameFromList($3), Index: indexName($4), Verbose: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword OptVerbose
		{
		$$ = &ast.ClusterStmt{Verbose: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* backwards compatible syntax from before 8.3 */
	| clusterKeyword OptVerbose Identifier onKeyword RelationNameParts
		{
		$$ = &ast.ClusterStmt{Table: tableNameFromList($5), Index: indexName($3), Verbose: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptClusterIndexSpecification:
	usingKeyword Identifier
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

// REINDEX
ReindexStmt:
	reindexKeyword OptReindexOptionsClause ReindexTargetType OptConcurrently RelationNameParts
		{
		$$ = &ast.ReindexStmt{Options: $2, ObjectType: reindexObjectName($3), Name: nameFromList($5), Relation: tableNameFromList($5), Concurrently: $4, Verbose: hasDefElem($2, "verbose")}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword OptReindexOptionsClause schemaKeyword OptConcurrently Identifier
		{
		$$ = &ast.ReindexStmt{Options: $2, ObjectType: "SCHEMA", Name: $5, Concurrently: $4, Verbose: hasDefElem($2, "verbose")}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword OptReindexOptionsClause ReindexTargetMultitable OptConcurrently OptReindexObjectName
		{
		$$ = &ast.ReindexStmt{Options: $2, ObjectType: reindexObjectName($3), Name: $5, Concurrently: $4, Verbose: hasDefElem($2, "verbose")}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptReindexObjectName:
	Identifier
		{
		$$ = $1
		}
	|
	/* EMPTY */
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

OptReindexOptionsClause:
	'(' UtilityOptionList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// COMMENT ON
CommentStmt:
	commentKeyword onKeyword ObjectTypeAnyName QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName($3)), ObjectName: commentNameParts($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword columnKeyword ColumnRef isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_COLUMN))), ObjectName: commentNameParts($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword ObjectTypeName Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName($3)), ObjectName: commentNameParts(&ast.String{Str: $4})}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword typeKeyword QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_TYPE))), ObjectName: commentNameParts($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword domainKeyword QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_DOMAIN))), ObjectName: commentNameParts($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword aggregateKeyword AggregateWithArgTypes isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_AGGREGATE))), ObjectName: commentNameParts($4), Suffix: commentArgsSuffix($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword functionKeyword FunctionWithArgTypes isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_FUNCTION))), ObjectName: commentNameParts($4), Suffix: commentArgsSuffix($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword procedureKeyword FunctionWithArgTypes isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_PROCEDURE))), ObjectName: commentNameParts($4), Suffix: commentArgsSuffix($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword routineKeyword FunctionWithArgTypes isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_ROUTINE))), ObjectName: commentNameParts($4), Suffix: commentArgsSuffix($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword OperatorWithArgTypes isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_OPERATOR))), ObjectName: commentNameParts($4), Suffix: commentArgsSuffix($4)}, $6)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: "tabconstraint", ObjectName: []string{$4}, ParentName: commentNameParts($6)}, $8)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword domainKeyword QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: "domconstraint", ObjectName: []string{$4}, ParentName: commentNameParts($7)}, $9)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword ObjectTypeNameOnAnyName Identifier onKeyword QualifiedNameParts isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName($3)), ObjectName: []string{$4}, ParentName: commentNameParts($6)}, $8)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword transformKeyword forKeyword Typename languageKeyword Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_TRANSFORM))), Suffix: commentNodeString((ast.Node)(&ast.DataType{Type: $5})), ExtraName: []string{$7}}, $9)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_OPCLASS))), ObjectName: commentNameParts($5), ExtraName: []string{$7}}, $9)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_OPFAMILY))), ObjectName: commentNameParts($5), ExtraName: []string{$7}}, $9)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword largeKeyword objectKeyword NumericOnly isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_LARGEOBJECT))), ObjectName: commentNameParts($5)}, $7)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword foreignKeyword dataKeyword wrapperKeyword Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_FDW))), ObjectName: commentNameParts(&ast.String{Str: $6})}, $8)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword castKeyword '(' Typename asKeyword Typename ')' isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_CAST))), Suffix: commentNodeString(&ast.DataType{Type: $5}) + " AS " + commentNodeString(&ast.DataType{Type: $7})}, $10)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| commentKeyword onKeyword eventKeyword triggerKeyword Identifier isKeyword CommentText
		{
		$$ = commentStmtWithText(&ast.CommentStmt{ObjectType: strings.ToLower(objectTypeName(int64(ast.OBJECT_EVENT_TRIGGER))), ObjectName: commentNameParts(&ast.String{Str: $5})}, $7)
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
	securityKeyword labelKeyword OptProvider onKeyword ObjectTypeAnyName QualifiedNameParts isKeyword SConst
		{
		$$ = &ast.SecurityLabelStmt{Provider: $3, ObjectType: objectTypeName($5), ObjectName: nameListString($6), Label: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword OptProvider onKeyword columnKeyword QualifiedNameParts isKeyword SConst
		{
		$$ = &ast.SecurityLabelStmt{Provider: $3, ObjectType: "COLUMN", ObjectName: nameListString($6), Label: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword OptProvider onKeyword ObjectTypeName Identifier isKeyword SConst
		{
		$$ = &ast.SecurityLabelStmt{Provider: $3, ObjectType: objectTypeName($5), ObjectName: $6, Label: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DECLARE CURSOR
DeclareCursorStmt:
	declareKeyword CursorName OptCursorOptions cursorKeyword OptCursorHoldClause forKeyword SelectStmt
		{
		$$ = &ast.DeclareCursorStmt{Name: $2, Binary: $3&ast.CURSOR_OPT_BINARY != 0, Scroll: $3&ast.CURSOR_OPT_SCROLL != 0, NoScroll: $3&ast.CURSOR_OPT_NO_SCROLL != 0, Hold: $5&ast.CURSOR_OPT_HOLD != 0, Asensitive: $3&ast.CURSOR_OPT_ASENSITIVE != 0, Insensitive: $3&ast.CURSOR_OPT_INSENSITIVE != 0, Select: $7.(ast.StmtNode)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCursorOptions:
	/* EMPTY */

		{
		$$ = 0
		}
	| OptCursorOptions noKeyword scrollKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_NO_SCROLL
		}
	| OptCursorOptions scrollKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_SCROLL
		}
	| OptCursorOptions binaryKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_BINARY
		}
	| OptCursorOptions asensitiveKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_ASENSITIVE
		}
	| OptCursorOptions insensitiveKeyword
		{
		$$ = $1 | ast.CURSOR_OPT_INSENSITIVE
		}
	;

OptCursorHoldClause:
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
		$2.(*ast.FetchCursorStmt).IsMove = false
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| moveKeyword FetchArgs
		{
		$2.(*ast.FetchCursorStmt).IsMove = true
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FetchArgs:
	CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: 1, Name: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: 1, Name: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nextKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "NEXT", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| priorKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "PRIOR", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| firstKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FIRST", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| lastKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "LAST", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| absoluteKeyword SignedIconst OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "ABSOLUTE", Count: $2, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| relativeKeyword SignedIconst OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "RELATIVE", Count: $2, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SignedIconst OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: $1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "ALL", Count: ast.FETCH_ALL, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword allKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: ast.FETCH_ALL, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword SignedIconst OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "FORWARD", Count: $2, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "BACKWARD", Count: 1, Name: $3}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword SignedIconst OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "BACKWARD", Count: $2, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword allKeyword OptFromOrIn CursorName
		{
		$$ = &ast.FetchCursorStmt{Direction: "BACKWARD", Count: ast.FETCH_ALL, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FromOrIn:
	fromKeyword
	| inKeyword
	;

OptFromOrIn:
	FromOrIn
	|
	/* EMPTY */
	;

// Routine invocation
// CALL
CallStmt:
	callKeyword FuncApplication
		{
		$$ = &ast.CallStmt{Proc: $2.(*ast.FuncCallExpr)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// DO (anonymous code block)
DoStmt:
	doKeyword DoStmtOptionList
		{
		$$ = buildDoStmt(yylex, $2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DoStmtOptionList:
	DoStmtOptionItem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| DoStmtOptionList DoStmtOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DoStmtOptionItem:
	SConst
		{
		$$ = &ast.DefElem{Defname: "as", Arg: &ast.String{Str: $1}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| languageKeyword NonReservedWordOrSConst
		{
		$$ = &ast.DefElem{Defname: "language", Arg: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptProvider:
	forKeyword NonReservedWordOrSConst
		{
		$$ = $2
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

// FOREIGN DATA WRAPPER statements
CreateFdwStmt:
	createKeyword foreignKeyword dataKeyword wrapperKeyword Identifier OptFDWOptionList OptGenericOptionsClause
		{
		$$ = &ast.CreateFdwStmt{Fdwname: $5, FuncOptions: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FDWOption:
	handlerKeyword HandlerName
		{
		$$ = &ast.DefElem{Defname: "handler", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword handlerKeyword
		{
		$$ = &ast.DefElem{Defname: "handler", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| validatorKeyword HandlerName
		{
		$$ = &ast.DefElem{Defname: "validator", Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword validatorKeyword
		{
		$$ = &ast.DefElem{Defname: "validator", Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

FDWOptionList:
	FDWOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| FDWOptionList FDWOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptFDWOptionList:
	FDWOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// ALTER FOREIGN DATA WRAPPER
AlterFdwStmt:
	alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier OptFDWOptionList AlterGenericOptionsClause
		{
		$$ = &ast.AlterFdwStmt{Fdwname: $5, FuncOptions: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier FDWOptionList
		{
		$$ = &ast.AlterFdwStmt{Fdwname: $5, FuncOptions: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Generic OPTIONS infrastructure for FDW/SERVER/USER MAPPING
OptGenericOptionsClause:
	optionsKeyword '(' GenericOptionList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

GenericOptionList:
	GenericOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| GenericOptionList ',' GenericOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterGenericOptionsClause:
	optionsKeyword '(' AlterGenericOptionList ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterGenericOptionList:
	AlterGenericOptionElem
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AlterGenericOptionList ',' AlterGenericOptionElem
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$2.(*ast.DefElem).Defaction = int(ast.DEFELEM_SET)
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| addKeyword GenericOptionElem
		{
		$2.(*ast.DefElem).Defaction = int(ast.DEFELEM_ADD)
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword GenericOptionName
		{
		$$ = &ast.DefElem{Defname: $2, Defaction: int(ast.DEFELEM_DROP), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericOptionElem:
	GenericOptionName
		{
		$$ = &ast.DefElem{Defname: $1, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| GenericOptionName GenericOptionArg
		{
		$$ = &ast.DefElem{Defname: $1, Arg: $2, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

GenericOptionArg:
	SConst
		{
		$$ = &ast.String{Str: $1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE SERVER / ALTER SERVER
CreateForeignServerStmt:
	createKeyword serverKeyword Identifier OptForeignServerType OptForeignServerVersion foreignKeyword dataKeyword wrapperKeyword Identifier OptGenericOptionsClause
		{
		$$ = &ast.CreateServerStmt{Name: $3, ServerType: $4, Version: $5, Wrapper: $9, Options: foreignServerOptions($10)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword serverKeyword ifKeyword notKeyword existsKeyword Identifier OptForeignServerType OptForeignServerVersion foreignKeyword dataKeyword wrapperKeyword Identifier OptGenericOptionsClause
		{
		$$ = &ast.CreateServerStmt{IfNotExists: true, Name: $6, ServerType: $7, Version: $8, Wrapper: $12, Options: foreignServerOptions($13)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptForeignServerType:
	typeKeyword SConst
		{
		$$ = $2
		}
	|
	/* EMPTY */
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

OptForeignServerVersion:
	ForeignServerVersion
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

// ALTER SERVER
AlterForeignServerStmt:
	alterKeyword serverKeyword Identifier ForeignServerVersion AlterGenericOptionsClause
		{
		$$ = &ast.AlterServerStmt{Name: $3, Version: $4, Options: foreignServerOptions($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier ForeignServerVersion
		{
		$$ = &ast.AlterServerStmt{Name: $3, Version: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier AlterGenericOptionsClause
		{
		$$ = &ast.AlterServerStmt{Name: $3, Options: foreignServerOptions($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE / ALTER / DROP USER MAPPING
CreateUserMappingStmt:
	createKeyword userKeyword mappingKeyword OptIfNotExists forKeyword AuthIdent serverKeyword Identifier OptGenericOptionsClause
		{
		$$ = &ast.CreateUserMappingStmt{User: $6.(*ast.RoleSpec), Servername: $8, Options: $9, IfNotExists: $4}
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
		$$ = &ast.RoleSpec{Roletype: int(ast.ROLESPEC_CURRENT_USER)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropUserMappingStmt:
	dropKeyword userKeyword mappingKeyword OptIfExists forKeyword AuthIdent serverKeyword Identifier
		{
		$$ = &ast.DropUserMappingStmt{User: $6.(*ast.RoleSpec), Servername: $8, MissingOk: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterUserMappingStmt:
	alterKeyword userKeyword mappingKeyword forKeyword AuthIdent serverKeyword Identifier AlterGenericOptionsClause
		{
		$$ = &ast.AlterUserMappingStmt{User: $5.(*ast.RoleSpec), Servername: $7, Options: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE TABLESPACE / DROP TABLESPACE / ALTER TABLESPACE
CreateTablespaceStmt:
	createKeyword tablespaceKeyword Identifier OptTablespaceOwner locationKeyword SConst OptRelOptionsClause
		{
		$$ = &ast.CreateTablespaceStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-4].span), Owner: roleSpecOrNil($4), Location: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptTablespaceOwner:
	ownerKeyword RoleSpec
		{
		$$ = $2
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropServerStmt:
	dropKeyword serverKeyword NameList OptDropBehavior
		{
		$$ = &ast.DropServerStmt{Name: firstName($3), AdditionalNames: funcNameParts($3)[1:], Cascade: ast.DropBehavior($4) == ast.DROP_CASCADE}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword serverKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{
		$$ = &ast.DropServerStmt{Name: firstName($5), AdditionalNames: funcNameParts($5)[1:], IfExists: true, Cascade: ast.DropBehavior($6) == ast.DROP_CASCADE}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropTablespaceStmt:
	dropKeyword tablespaceKeyword Identifier
		{
		$$ = &ast.DropTablespaceStmt{Name: syntaxIdent(yylex, $3, yyS[yypt].span)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword tablespaceKeyword ifKeyword existsKeyword Identifier
		{
		$$ = &ast.DropTablespaceStmt{Name: syntaxIdent(yylex, $5, yyS[yypt].span), IfExists: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterTablespaceStmt:
	alterKeyword tablespaceKeyword Identifier setKeyword RelOptions
		{
		$$ = &ast.AlterTablespaceStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), Action: "SET", Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier resetKeyword RelOptions
		{
		$$ = &ast.AlterTablespaceStmt{Name: syntaxIdent(yylex, $3, yyS[yypt-2].span), Action: "RESET", Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE EXTENSION / ALTER EXTENSION
CreateExtensionStmt:
	createKeyword extensionKeyword Identifier OptWithKeyword OptCreateExtensionOptionList
		{
		$$ = &ast.CreateExtensionStmt{Extname: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword extensionKeyword ifKeyword notKeyword existsKeyword Identifier OptWithKeyword OptCreateExtensionOptionList
		{
		$$ = &ast.CreateExtensionStmt{Extname: $6, IfNotExists: true, Options: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptCreateExtensionOptionList:
	OptCreateExtensionOptionList CreateExtensionOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CreateExtensionOptionItem:
	schemaKeyword Identifier
		{
		$$ = &ast.DefElem{Defname: "schema", Arg: &ast.String{Str: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| versionKeyword NonReservedWordOrSConst
		{
		$$ = &ast.DefElem{Defname: "new_version", Arg: &ast.String{Str: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| cascadeKeyword
		{
		$$ = &ast.DefElem{Defname: "cascade", Arg: &ast.Boolean{Boolval: true}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER EXTENSION name UPDATE [ TO version ]
AlterExtensionStmt:
	alterKeyword extensionKeyword Identifier updateKeyword OptAlterExtensionOptionList
		{
		$$ = &ast.AlterExtensionStmt{Extname: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptAlterExtensionOptionList:
	OptAlterExtensionOptionList AlterExtensionOptionItem
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AlterExtensionOptionItem:
	toKeyword NonReservedWordOrSConst
		{
		$$ = &ast.DefElem{Defname: "new_version", Arg: &ast.String{Str: $2}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER EXTENSION name ADD/DROP object-identifier
AlterExtensionContentsStmt:
	alterKeyword extensionKeyword Identifier AddDrop ObjectTypeName Identifier
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), ObjectType: ast.ObjectTypeNone, Object: &ast.String{Str: $6}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop ObjectTypeAnyName QualifiedNameParts
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), ObjectType: ast.ObjectTypeNone, Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop aggregateKeyword AggregateWithArgTypes
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop functionKeyword FunctionWithArgTypes
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop procedureKeyword FunctionWithArgTypes
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop routineKeyword FunctionWithArgTypes
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword OperatorWithArgTypes
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: prependList(&ast.String{Str: $9}, $7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: prependList(&ast.String{Str: $9}, $7)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop domainKeyword Typename
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop typeKeyword Typename
		{
		$$ = &ast.AlterExtensionContentsStmt{Extname: $3, Action: int($4), Objtype: "OBJECT", Object: &ast.String{Str: $2}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE POLICY / ALTER POLICY
CreatePolicyStmt:
	createKeyword policyKeyword Identifier onKeyword RelationNameParts OptRowSecurityMode OptRowSecurityCommand OptRowSecurityRolesDefaultPublic OptRowSecurityUsingClause OptRowSecurityWithCheckClause
		{
		$$ = &ast.CreatePolicyStmt{PolicyName: $3, Table: makeRangeVarFromAnyName($5), Permissive: $6, CmdName: $7, Roles: $8, Qual: $9, WithCheck: $10}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterPolicyStmt:
	alterKeyword policyKeyword Identifier onKeyword RelationNameParts OptRowSecurityRoles OptRowSecurityUsingClause OptRowSecurityWithCheckClause
		{
		$$ = &ast.AlterPolicyStmt{PolicyName: $3, Table: makeRangeVarFromAnyName($5), Roles: $6, Qual: $7, WithCheck: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptRowSecurityUsingClause:
	usingKeyword '(' Expr ')'
		{
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptRowSecurityWithCheckClause:
	withKeyword checkKeyword '(' Expr ')'
		{
		$$ = $4
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptRowSecurityRolesDefaultPublic:
	toKeyword RoleList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = makeList(&ast.RoleSpec{Roletype: int(ast.ROLESPEC_PUBLIC), Location: -1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptRowSecurityRoles:
	toKeyword RoleList
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptRowSecurityMode:
	asKeyword identifierToken
		{
		$$ = rowSecurityPermissive(yylex, $2)
		}
	|
	/* EMPTY */
		{
		$$ = true
		}
	;

OptRowSecurityCommand:
	forKeyword RowSecurityCommand
		{
		$$ = $2
		}
	|
	/* EMPTY */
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
	createKeyword publicationKeyword Identifier OptDefinition
		{
		$$ = &ast.CreatePublicationStmt{Pubname: $3, Options: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword allKeyword tablesKeyword OptDefinition
		{
		$$ = &ast.CreatePublicationStmt{Pubname: $3, Options: $7, ForAllTables: true}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword PubObjList OptDefinition
		{
		$$ = &ast.CreatePublicationStmt{Pubname: $3, Options: $6, Pubobjects: preprocessPubObjList(yylex, $5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterPublicationStmt:
	alterKeyword publicationKeyword Identifier setKeyword Definition
		{
		$$ = &ast.AlterPublicationStmt{Pubname: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier addKeyword PubObjList
		{
		$$ = &ast.AlterPublicationStmt{Pubname: $3, Pubobjects: preprocessPubObjList(yylex, $5), Action: ast.DEFELEM_ADD}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier setKeyword PubObjList
		{
		$$ = &ast.AlterPublicationStmt{Pubname: $3, Pubobjects: preprocessPubObjList(yylex, $5), Action: ast.DEFELEM_SET}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier dropKeyword PubObjList
		{
		$$ = &ast.AlterPublicationStmt{Pubname: $3, Pubobjects: preprocessPubObjList(yylex, $5), Action: ast.DEFELEM_DROP}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptDefinition:
	withKeyword Definition
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

PublicationObjSpec:
	tableKeyword TableName OptParenthesizedColumnList OptParenthesizedWhereClause
		{
		$$ = &ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_TABLE, Pubtable: publicationTableWithWhere(&ast.PublicationTable{Relation: relationName($2), Only: $2.(*ast.TableSource).Only, Columns: $3}, $4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablesKeyword inKeyword schemaKeyword Identifier
		{
		$$ = &ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_TABLES_IN_SCHEMA, Name: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tablesKeyword inKeyword schemaKeyword currentSchemaKeyword
		{
		$$ = &ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_TABLES_IN_CUR_SCHEMA}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TableName OptParenthesizedColumnList OptParenthesizedWhereClause
		{
		$$ = &ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_CONTINUATION, Pubtable: publicationTableWithWhere(&ast.PublicationTable{Relation: relationName($1), Only: $1.(*ast.TableSource).Only, Columns: $2}, $3)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| currentSchemaKeyword
		{
		$$ = &ast.PublicationObjSpec{Pubobjtype: ast.PUBLICATIONOBJ_CONTINUATION}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptParenthesizedWhereClause:
	whereKeyword '(' Expr ')'
		{
		$$ = makeList($3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

PubObjList:
	PublicationObjSpec
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| PubObjList ',' PublicationObjSpec
		{
		$$ = appendList($1, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// CREATE SUBSCRIPTION / ALTER SUBSCRIPTION / DROP SUBSCRIPTION
CreateSubscriptionStmt:
	createKeyword subscriptionKeyword Identifier connectionKeyword SConst publicationKeyword NameList OptDefinition
		{
		$$ = &ast.CreateSubscriptionStmt{Subname: $3, Conninfo: $5, Publication: $7, Options: $8}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterSubscriptionStmt:
	alterKeyword subscriptionKeyword Identifier setKeyword Definition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_OPTIONS, Subname: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier connectionKeyword SConst
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_CONNECTION, Subname: $3, Conninfo: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier refreshKeyword publicationKeyword OptDefinition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_REFRESH, Subname: $3, Options: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier addKeyword publicationKeyword NameList OptDefinition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION, Subname: $3, Publication: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier dropKeyword publicationKeyword NameList OptDefinition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_DROP_PUBLICATION, Subname: $3, Publication: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier setKeyword publicationKeyword NameList OptDefinition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_SET_PUBLICATION, Subname: $3, Publication: $6, Options: $7}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier enableKeyword
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_ENABLED, Subname: $3, Options: makeList(&ast.DefElem{Defname: "enabled", Arg: &ast.Boolean{Boolval: true}, Location: -1})}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier disableKeyword
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_ENABLED, Subname: $3, Options: makeList(&ast.DefElem{Defname: "enabled", Arg: &ast.Boolean{Boolval: false}, Location: -1})}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier skipKeyword Definition
		{
		$$ = &ast.AlterSubscriptionStmt{Kind: ast.ALTER_SUBSCRIPTION_SKIP, Subname: $3, Options: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DropSubscriptionStmt:
	dropKeyword subscriptionKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropSubscriptionStmt{Subname: $3, MissingOk: false, Behavior: ast.DropBehavior($4)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword subscriptionKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{
		$$ = &ast.DropSubscriptionStmt{Subname: $5, MissingOk: true, Behavior: ast.DropBehavior($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER ... DEPENDS ON EXTENSION
AlterObjectDependsStmt:
	alterKeyword functionKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_FUNCTION, Object: $3, Extname: &ast.String{Str: $8}, Remove: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_PROCEDURE, Object: $3, Extname: &ast.String{Str: $8}, Remove: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_ROUTINE, Object: $3, Extname: &ast.String{Str: $8}, Remove: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword triggerKeyword Identifier onKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_TRIGGER, Relation: relationName(makeRangeVarFromAnyName($5)), Object: makeList(&ast.String{Str: $3}), Extname: &ast.String{Str: $10}, Remove: $6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_MATVIEW, Relation: relationName(makeRangeVarFromAnyName($4)), Extname: &ast.String{Str: $9}, Remove: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
		{
		$$ = &ast.AlterObjectDependsStmt{ObjectType: ast.OBJECT_INDEX, Relation: relationName(makeRangeVarFromAnyName($3)), Extname: &ast.String{Str: $8}, Remove: $4}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptNo:
	noKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// ALTER ... OWNER TO
AlterOwnerStmt:
	alterKeyword aggregateKeyword AggregateWithArgTypes ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_AGGREGATE, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword collationKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_COLLATION, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_CONVERSION, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_DATABASE, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_DOMAIN, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword functionKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_FUNCTION, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword OptProcedural languageKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_LANGUAGE, Object: &ast.String{Str: $4}, Newowner: $7.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword largeKeyword objectKeyword NumericOnly ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_LARGEOBJECT, Object: $4, Newowner: $7.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword OperatorWithArgTypes ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_OPERATOR, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_OPCLASS, Object: prependList(&ast.String{Str: $6}, $4), Newowner: $9.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_OPFAMILY, Object: prependList(&ast.String{Str: $6}, $4), Newowner: $9.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword procedureKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_PROCEDURE, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword routineKeyword FunctionWithArgTypes ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_ROUTINE, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword schemaKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_SCHEMA, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_TYPE, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tablespaceKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_TABLESPACE, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword statisticsKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_STATISTIC_EXT, Object: $3, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_TSDICTIONARY, Object: $5, Newowner: $8.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_TSCONFIGURATION, Object: $5, Newowner: $8.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword foreignKeyword dataKeyword wrapperKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_FDW, Object: &ast.String{Str: $5}, Newowner: $8.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword serverKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_FOREIGN_SERVER, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword eventKeyword triggerKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_EVENT_TRIGGER, Object: &ast.String{Str: $4}, Newowner: $7.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword publicationKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_PUBLICATION, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier ownerKeyword toKeyword RoleSpec
		{
		$$ = &ast.AlterOwnerStmt{ObjectType: ast.OBJECT_SUBSCRIPTION, Object: &ast.String{Str: $3}, Newowner: $6.(*ast.RoleSpec)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER DEFAULT PRIVILEGES
AlterDefaultPrivilegesStmt:
	alterKeyword defaultKeyword privilegesKeyword OptDefACLOptionList DefACLAction
		{
		$$ = &ast.AlterDefaultPrivilegesStmt{Options: $4, Action: $5.(*ast.GrantStmt)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptDefACLOptionList:
	OptDefACLOptionList DefACLOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

DefACLOption:
	inKeyword schemaKeyword NameList
		{
		$$ = &ast.DefElem{Defname: "schemas", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forKeyword roleKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "roles", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forKeyword userKeyword RoleList
		{
		$$ = &ast.DefElem{Defname: "roles", Arg: $3, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefACLAction:
	grantKeyword Privileges onKeyword DefaclPrivilegeTarget toKeyword GranteeList OptWithGrantOption OptGrantedBy
		{
		$$ = &ast.GrantStmt{IsGrant: true, Privs: privElems($2), ObjectType: ast.ObjectTypeType($4), Users: userSpecs($6), GrantOption: $7, Grantor: roleSpecOrNil($8)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
		{
		$$ = &ast.GrantStmt{IsGrant: false, Privs: privElems($2), ObjectType: ast.ObjectTypeType($4), Users: userSpecs($6), Grantor: roleSpecOrNil($7), Behavior: ast.DropBehavior($8)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
		{
		$$ = &ast.GrantStmt{IsGrant: false, GrantOption: true, Privs: privElems($5), ObjectType: ast.ObjectTypeType($7), Users: userSpecs($9), Grantor: roleSpecOrNil($10), Behavior: ast.DropBehavior($11)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

DefaclPrivilegeTarget:
	tablesKeyword
		{
		$$ = int64(ast.ObjectTypeTable)
		}
	| functionsKeyword
		{
		$$ = int64(ast.ObjectTypeFunction)
		}
	| routinesKeyword
		{
		$$ = int64(ast.ObjectTypeFunction)
		}
	| sequencesKeyword
		{
		$$ = int64(ast.ObjectTypeSequence)
		}
	| typesKeyword
		{
		$$ = int64(ast.ObjectTypeUserType)
		}
	| schemasKeyword
		{
		$$ = int64(ast.ObjectTypeSchema)
		}
	;

// DROP OWNED BY / REASSIGN OWNED BY
DropOwnedStmt:
	dropKeyword ownedKeyword byKeyword RoleList OptDropBehavior
		{
		$$ = &ast.DropOwnedStmt{Roles: roleIdentities($4), Cascade: ast.DropBehavior($5) == ast.DROP_CASCADE}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

ReassignOwnedStmt:
	reassignKeyword ownedKeyword byKeyword RoleList toKeyword RoleSpec
		{
		$$ = &ast.ReassignOwnedStmt{Roles: roleIdentities($4), NewRole: roleIdentity($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// REFRESH MATERIALIZED VIEW
RefreshMatViewStmt:
	refreshKeyword materializedKeyword viewKeyword OptConcurrently RelationNameParts OptWithData
		{
		$$ = &ast.RefreshMatViewStmt{Concurrently: $4, Table: tableNameFromList($5), NoData: !$6, DataSpecified: !$6}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// Keyword categories
// These lists must match the keyword definitions in keywords.go
// CREATE / ALTER / DROP RESOURCE GROUP
ResourceGroupStmt:
	createKeyword resourceKeyword groupKeyword Identifier ResourceGroupType OptResourceGroupOptionList
		{
		$$ = &ast.CreateResourceGroupStmt{Name: $4, IsSystem: $5, VCPU: resourceGroupVCPU($6), ThreadPriority: resourceGroupThreadPriority($6, yylex), State: resourceGroupState($6)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword resourceKeyword groupKeyword Identifier OptResourceGroupOptionList
		{
		$$ = &ast.AlterResourceGroupStmt{Name: $4, VCPU: resourceGroupVCPU($5), ThreadPriority: resourceGroupThreadPriority($5, yylex), State: resourceGroupState($5)}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword resourceKeyword groupKeyword Identifier OptForce
		{
		$$ = &ast.DropResourceGroupStmt{Name: $4, Force: $5}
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

OptResourceGroupOptionList:
	/* EMPTY */

		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ResourceGroupOptionList
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ResourceGroupOptionList:
	ResourceGroupOption
		{
		$$ = makeList($1)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ResourceGroupOptionList ResourceGroupOption
		{
		$$ = appendList($1, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ResourceGroupOption:
	vcpuKeyword '=' IConst
		{
		$$ = &ast.DefElem{Defname: "vcpu", Arg: ast.NewValueExpr($3), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| vcpuKeyword '=' IConst '-' IConst
		{
		$$ = &ast.DefElem{Defname: "vcpu", Arg: &ast.List{Items: []ast.Node{ast.NewValueExpr($3), ast.NewValueExpr($5)}}, Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| threadPriorityKeyword '=' IConst
		{
		$$ = &ast.DefElem{Defname: "thread_priority", Arg: ast.NewValueExpr($3), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| enableKeyword
		{
		$$ = &ast.DefElem{Defname: "state", Arg: ast.NewValueExpr("enable"), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| disableKeyword
		{
		$$ = &ast.DefElem{Defname: "state", Arg: ast.NewValueExpr("disable"), Location: -1}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptForce:
	forceKeyword
		{
		$$ = true
		}
	|
	/* EMPTY */
		{
		$$ = false
		}
	;

// Identifiers & Keyword Classes

OptParenthesizedColumnList:
	'(' ColumnList ')'
		{
		$$ = $2
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

ColumnList:
	Identifier
		{

		item := &ast.String{}
		item.Str = $1

		item.SetSpan(yyS[yypt].span)
		$$ = makeList(item)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| ColumnList ',' Identifier
		{

		item := &ast.String{}
		item.Str = $3

		item.SetSpan(yyS[yypt].span)
		$$ = appendList($1, item)
		$$.SetSpan(yyVAL.span)
		}
	;

QualifiedNamePartsList:
	QualifiedNameParts
		{
		$$ = &ast.List{Items: []ast.Node{$1}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| QualifiedNamePartsList ',' QualifiedNameParts
		{
		$1.Items = append($1.Items, $3)
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptIndexName:
	RelationNameParts
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

OptSchemaName:
	Identifier
		{
		$$ = $1
		}
	|
	/* EMPTY */
		{
		$$ = ""
		}
	;

ParamName:
	TypeFunctionName
		{
		$$ = $1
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
	| UnreservedKeyword
		{
		$$ = $1
		}
	| ColumnNameKeyword
		{
		$$ = $1
		}
	| TypeFunctionNameKeyword
		{
		$$ = $1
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

FunctionName:
	TypeFunctionName
		{
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| Identifier IndirectionList
		{
		/* schema.funcname or catalog.schema.funcname */
		list := &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		if $2 != nil {
			for _, item := range $2.Items {
				list.Items = append(list.Items, item)
			}
		}
		$$ = list
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

AttributeNameList:
	'.' AttrName
		{
		$$ = makeList(&ast.String{Str: $2})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| AttributeNameList '.' AttrName
		{
		$$ = appendList($1, &ast.String{Str: $3})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// Names and keywords
// Names and identifiers
Identifier:
	identifierToken
		{
		$$ = $1
		}
	| UnreservedKeyword
		{
		$$ = $1
		}
	| ColumnNameKeyword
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
	| TypeFunctionNameKeyword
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

RelationNameParts:
	Identifier
		{

		name := &ast.String{}
		name.Str = $1

		name.SetSpan(yyS[yypt].span)
		$$ = makeList(name)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| Identifier IndirectionList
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

QualifiedNameParts:
	Identifier
		{

		part := &ast.String{}
		part.Str = $1

		part.SetSpan(yyS[yypt].span)
		$$ = makeList(part)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| QualifiedNameParts '.' Identifier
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| NameList ',' Identifier
		{

		name := &ast.String{}
		name.Str = $3

		name.SetSpan(yyS[yypt].span)
		$$ = appendList($1, name)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

CursorName:
	Identifier
		{
		$$ = $1
		}
	;

RelationNameList:
	RelationNameParts
		{
		$$ = makeList(syntaxRangeVar(yylex, $1, yyS[yypt].span))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RelationNameList ',' RelationNameParts
		{
		$$ = appendList($1, syntaxRangeVar(yylex, $3, yyS[yypt].span))
		$$.SetSpan(yyVAL.span)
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

TransitionRelName:
	Identifier
		{
		$$ = $1
		}
	;

HandlerName:
	Identifier
		{
		$$ = &ast.List{Items: []ast.Node{&ast.String{Str: $1}}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| Identifier AttributeNameList
		{
		$$ = prependList(&ast.String{Str: $1}, $2)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

GenericOptionName:
	ColLabel
		{
		$$ = $1
		}
	;

OptQualifiedNameParts:
	QualifiedNameParts
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	|
	/* EMPTY */
		{
		$$ = nil
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TypeFunctionName:
	identifierToken
		{
		$$ = $1
		}
	| UnreservedKeyword
		{
		$$ = $1
		}
	| TypeFunctionNameKeyword
		{
		$$ = $1
		}
	;

UnreservedKeyword:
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

ColumnNameKeyword:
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

TypeFunctionNameKeyword:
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
