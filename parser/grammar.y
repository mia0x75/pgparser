// PostgreSQL grammar for Go.
// This grammar is compatible with goyacc (golang.org/x/tools/cmd/goyacc).
//
// Regenerate from the module root with goyacc v0.52.0 and yaccspan:
//   go generate ./parser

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
%type <exprList> SubstrList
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

XMLTableColumnOption:
	identifierToken RestrictedExpr
		{
		$$ = buildXMLTableColumnOption($1, $2, yyVAL.span)
		}
	| defaultKeyword RestrictedExpr
		{
		$$ = buildXMLTableColumnOption("default", $2, yyVAL.span)
		}
	| notKeyword nullKeyword
		{
		$$ = buildXMLTableColumnOption("__pg__is_not_null", ast.NewValueExpr(true), yyVAL.span)
		}
	| nullKeyword
		{
		$$ = buildXMLTableColumnOption("__pg__is_not_null", ast.NewValueExpr(false), yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = buildJSONTable($3, $5, $6, $7, $10, $12, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	| nestedKeyword OptPath SConst OptJSONTablePathName columnsKeyword '(' JSONTableColumnList ')'
		{
		column := &ast.JSONTableColumn{ColType: "nested", PathSpec: newJSONTablePath(ast.NewValueExpr($3), $4), Columns: jsonTableColumns($7)}
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptJSONTablePath:
	pathKeyword SConst
		{
		$$ = newJSONTablePath(ast.NewValueExpr($2), "")
		setSyntaxSpan(yyVAL.node, yyVAL.span)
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
		$$ = setSelectOptions($1, $2, nil, nil)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause OptOrderByClause ForLockingClause OptQueryLimitClause
		{
		$$ = setSelectOptions($1, $2, $3, $4)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SelectClause OptOrderByClause QueryLimitClause OptForLockingClause
		{
		$$ = setSelectOptions($1, $2, $4, $3)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| WithClause SelectClause
		{
		$$ = attachQueryWith($2, $1)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| WithClause SelectClause OrderByClause
		{
		$$ = setSelectOptions(attachQueryWith($2, $1), $3, nil, nil)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| WithClause SelectClause OptOrderByClause ForLockingClause OptQueryLimitClause
		{
		$$ = setSelectOptions(attachQueryWith($2, $1), $3, $4, $5)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| WithClause SelectClause OptOrderByClause QueryLimitClause OptForLockingClause
		{
		$$ = setSelectOptions(attachQueryWith($2, $1), $3, $5, $4)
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
	selectKeyword OptAllKeyword OptFieldList OptIntoClause OptFromClause OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = buildSelectCore($3, yyS[yypt-6].span, false, nil, $5, $6, $7, $8, $9, $4, yyS[yypt-4].span, yyVAL.span)
		}
	| selectKeyword DistinctClause FieldList OptIntoClause OptFromClause OptWhereClause OptGroupByClause OptHavingClause OptWindowClause
		{
		$$ = buildSelectCore($3, yyS[yypt-6].span, true, $2, $5, $6, $7, $8, $9, $4, yyS[yypt-4].span, yyVAL.span)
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
		$$ = buildValuesStmt(nil, $3, yyVAL.span)
		}
	| ValuesClause ',' '(' ExprList ')'
		{
		$$ = buildValuesStmt($1, $4, yyVAL.span)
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
		$$ = buildIntoClause($2, yyVAL.span)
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
		$$ = buildIntoTableName($3, 't', yyVAL.span)
		}
	| tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($3, 't', yyVAL.span)
		}
	| localKeyword temporaryKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($4, 't', yyVAL.span)
		}
	| localKeyword tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($4, 't', yyVAL.span)
		}
	| globalKeyword temporaryKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($4, 't', yyVAL.span)
		}
	| globalKeyword tempKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($4, 't', yyVAL.span)
		}
	| unloggedKeyword OptTable RelationNameParts
		{
		$$ = buildIntoTableName($3, 'u', yyVAL.span)
		}
	| tableKeyword RelationNameParts
		{
		$$ = makeRangeVar($2)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| RelationNameParts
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = &GroupClause{Distinct: $3 == SET_QUANTIFIER_DISTINCT, List: $4}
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = buildGroupingSet(ast.GroupingSetSets, groupingSetsFromList($4), yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		}
	| QueryOffsetClause QueryLimitCountClause
		{
		$$ = $2
		$$.LimitOffset = $1
		}
	| QueryLimitCountClause
		{
		$$ = $1
		}
	| QueryOffsetClause
		{
		$$ = buildSelectLimit($1, nil, ast.LIMIT_OPTION_COUNT)
		}
	;

QueryLimitCountClause:
	limitKeyword QueryLimitValue
		{
		$$ = buildSelectLimit(nil, $2, ast.LIMIT_OPTION_COUNT)
		}
	| limitKeyword QueryLimitValue ',' QueryOffsetValue
		{
		/* PostgreSQL disallows this syntax with an error, but we parse it.
		 * The LIMIT #,# syntax is deprecated. */
		$$ = buildSelectLimit($2, $4, ast.LIMIT_OPTION_COUNT)
		}
	| fetchKeyword FirstOrNext QueryFetchFirstValue RowOrRows onlyKeyword
		{
		$$ = buildSelectLimit(nil, $3, ast.LIMIT_OPTION_COUNT)
		}
	| fetchKeyword FirstOrNext QueryFetchFirstValue RowOrRows withKeyword tiesKeyword
		{
		$$ = buildSelectLimit(nil, $3, ast.LIMIT_OPTION_WITH_TIES)
		}
	| fetchKeyword FirstOrNext RowOrRows onlyKeyword
		{
		$$ = buildSelectLimit(nil, ast.NewValueExpr(int64(1)), ast.LIMIT_OPTION_COUNT)
		}
	| fetchKeyword FirstOrNext RowOrRows withKeyword tiesKeyword
		{
		$$ = buildSelectLimit(nil, ast.NewValueExpr(int64(1)), ast.LIMIT_OPTION_WITH_TIES)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = buildWindowSpec(syntaxIdent(yylex, $2, yyS[yypt-4].span), $3, $4, $5, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Query: $4.(ast.QueryNode)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' SelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: $2, Query: $4.(ast.QueryNode)}}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword SelectStmt
		{
		$$ = &ast.InsertStmt{BaseInsertStmt: pkast.BaseInsertStmt{Columns: $2, Query: $7.(ast.QueryNode)}}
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
	'(' ColumnList ')' '=' Expr
		{
		$$ = buildAssignment(&ast.RowTarget{Columns: columnNameListFromStrings($2)}, $5, yyVAL.span)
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
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), true, $2, yyVAL.span)
		}
	| MergeWhenTgtMatched OptMergeWhenCondition thenKeyword MergeDelete
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), true, $2, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword MergeDelete
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), false, $2, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword MergeUpdate
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), false, $2, yyVAL.span)
		}
	| MergeWhenTgtMatched OptMergeWhenCondition thenKeyword MergeInsert
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), true, $2, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword MergeInsert
		{
		$$ = finishMergeWhen($4.(*ast.MergeWhenClause), false, $2, yyVAL.span)
		}
	| MergeWhenTgtMatched OptMergeWhenCondition thenKeyword doKeyword nothingKeyword
		{
		$$ = &ast.MergeWhenClause{Matched: true, Condition: $2}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| MergeWhenTgtNotMatched OptMergeWhenCondition thenKeyword doKeyword nothingKeyword
		{
		$$ = &ast.MergeWhenClause{Matched: false, Condition: $2}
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
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Values: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Columns: $3, Values: $5}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| insertKeyword '(' InsertColumnList ')' overridingKeyword OverrideKind valueKeyword MergeValuesClause
		{
		$$ = &ast.MergeWhenClause{Tp: ast.MergeWhenNotMatchedInsert, Columns: $3, Values: $8}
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
		$$ = makeList(&ast.String{Str: $1})
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| Identifier '.' AnyOperator
		{
		$$ = prependList(&ast.String{Str: $1}, $3)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = makeList(&ast.String{Str: qualifiedOperatorName($3)})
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '-' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '*' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '/' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '%' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '^' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '<' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '>' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '=' Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr lessEqualToken Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr greaterEqualToken Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notEqualToken Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr QualOp Expr %prec operatorToken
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| QualOp Expr %prec operatorToken
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr andKeyword Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr orKeyword Expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| notKeyword Expr
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| notLookaheadToken Expr %prec notKeyword
		{

		var op opcode.Op = opcode.Not
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.BaseUnaryExpr.Op = pkast.Operator(op)
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword nullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword nullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword trueKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword falseKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword trueKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword falseKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword unknownKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword unknownKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isnullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = false
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notnullKeyword
		{

		var operand ast.ExprNode = $1
		var not bool = true
		var resultSpan loc.Span = yyVAL.span

		expr := &ast.IsNullExpr{}
		expr.Expr = operand
		expr.Not = not

		expr.SetSpan(resultSpan)
		$$ = (*ast.IsNullExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword distinctKeyword fromKeyword Expr %prec isKeyword
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword distinctKeyword fromKeyword Expr %prec isKeyword
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword documentKeyword %prec isKeyword
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword documentKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword JSONPredicateTypeConstraint OptJSONKeyUniquenessConstraint
		{

		jsonIsPredicate := &ast.JsonIsPredicate{}
		jsonIsPredicate.Expr = $1
		jsonIsPredicate.ItemType = ast.JsonValueType($3)
		jsonIsPredicate.UniqueKeys = $4 != 0
		jsonIsPredicate.Location = -1
		$$ = jsonIsPredicate
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword JSONPredicateTypeConstraint OptJSONKeyUniquenessConstraint %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword UnicodeNormalForm normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr isKeyword notKeyword normalizedKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr likeKeyword Expr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr likeKeyword Expr escapeKeyword Expr %prec likeKeyword
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.Escape = $5
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken likeKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken likeKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr ilikeKeyword Expr
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr ilikeKeyword Expr escapeKeyword Expr %prec ilikeKeyword
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $3
		expr.ILike = true
		expr.Escape = $5
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken ilikeKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken ilikeKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternLikeExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Not = true
		expr.ILike = true
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr similarKeyword toKeyword Expr %prec similarKeyword
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr similarKeyword toKeyword Expr escapeKeyword Expr %prec similarKeyword
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $4
		expr.Escape = $6
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken similarKeyword toKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken similarKeyword toKeyword Expr escapeKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.PatternRegexpExpr{}
		expr.Expr = $1
		expr.Pattern = $5
		expr.Not = true
		expr.Escape = $7
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr betweenKeyword OptAsymmetric RestrictedExpr andKeyword Expr %prec betweenKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken betweenKeyword OptAsymmetric RestrictedExpr andKeyword Expr %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr betweenKeyword symmetricKeyword RestrictedExpr andKeyword Expr %prec betweenKeyword
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $4
		expr.Right = $6
		expr.Symmetric = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken betweenKeyword symmetricKeyword RestrictedExpr andKeyword Expr %prec notLookaheadToken
		{

		expr := &ast.BetweenExpr{}
		expr.Expr = $1
		expr.Left = $5
		expr.Right = $7
		expr.Not = true
		expr.Symmetric = true
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr inKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken inKeyword '(' ExprList ')' %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr inKeyword SelectWithParens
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr notLookaheadToken inKeyword SelectWithParens %prec notLookaheadToken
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr SubqueryOp SubType SelectWithParens %prec operatorToken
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr SubqueryOp SubType '(' Expr ')' %prec operatorToken
		{

		var name string = operatorName($2) + " " + subTypeName($3)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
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

		expr := &ast.CollateExpr{}
		expr.Expr = $1
		expr.Collation = nameListString($3)
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr atKeyword timeKeyword zoneKeyword Expr %prec atKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr atKeyword localKeyword %prec atKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| defaultKeyword
		{
		$$ = &ast.DefaultExpr{}
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '[' Expr ']'
		{

		indirection := &ast.A_Indirection{}
		indirection.Arg = $1
		indices := &ast.A_Indices{}
		indices.Uidx = $3
		indirection.Indirection = makeList(indices)
		$$ = indirection
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr '[' OptSliceBound ':' OptSliceBound ']'
		{

		indirection := &ast.A_Indirection{}
		indirection.Arg = $1
		indices := &ast.A_Indices{}
		indices.IsSlice = true
		indices.Lidx = $3
		indices.Uidx = $5
		indirection.Indirection = makeList(indices)
		$$ = indirection
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| Expr typeCastToken Typename
		{

		var operand ast.ExprNode = $1
		var tp ast.TypeNode = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '+' Expr %prec unaryMinusPrecedence
		{
		$$ = $2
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

		expr := &ast.CaseExpr{}
		expr.Value = $2
		expr.WhenClauses = whenClauses($3)
		expr.ElseClause = $4
		$$ = expr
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

		whenClause := &ast.WhenClause{}
		whenClause.Expr = $2
		whenClause.Result = $4
		$$ = whenClause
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

		var elements []ast.ExprNode = $2
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '[' ArrayExprList ']'
		{

		var elements []ast.ExprNode = $2
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '[' ']'
		{

		var elements []ast.ExprNode = nil
		expr := &ast.ArrayExpr{}
		expr.Elements = elements
		$$ = (*ast.ArrayExpr)(expr)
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

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

ExplicitRow:
	rowKeyword '(' ExprList ')'
		{

		expr := &ast.RowExpr{}
		expr.Items = $3
		$$ = expr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '-' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '*' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '/' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '%' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '^' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '<' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '>' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr '=' RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr lessEqualToken RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr greaterEqualToken RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr notEqualToken RestrictedExpr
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr QualOp RestrictedExpr %prec operatorToken
		{

		var name string = operatorName($2)
		var left ast.ExprNode = $1
		var right ast.ExprNode = $3
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| QualOp RestrictedExpr %prec operatorToken
		{

		var name string = operatorName($1)
		var v ast.ExprNode = $2
		expr := &ast.UnaryOperationExpr{}
		expr.OpName = name
		expr.BaseUnaryExpr.Expr = v
		$$ = (*ast.UnaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword distinctKeyword fromKeyword RestrictedExpr %prec isKeyword
		{

		var name string = "IS DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $5
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword notKeyword distinctKeyword fromKeyword RestrictedExpr %prec isKeyword
		{

		var name string = "IS NOT DISTINCT FROM"
		var left ast.ExprNode = $1
		var right ast.ExprNode = $6
		expr := &ast.BinaryOperationExpr{}
		expr.OpName = name
		expr.BaseBinaryExpr.Left = left
		expr.BaseBinaryExpr.Right = right
		$$ = (*ast.BinaryOperationExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword documentKeyword %prec isKeyword
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_DOCUMENT
		expr.Args = makeList($1)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr isKeyword notKeyword documentKeyword %prec isKeyword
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| RestrictedExpr typeCastToken Typename
		{

		var operand ast.ExprNode = $1
		var tp ast.TypeNode = $3
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '+' RestrictedExpr %prec unaryMinusPrecedence
		{
		$$ = $2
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| '(' Expr ')' OptIndirectionList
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| SelectWithParens %prec unaryMinusPrecedence
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $1.(ast.ResultSetNode)
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| existsKeyword SelectWithParens
		{

		expr := &ast.ExistsSubqueryExpr{}
		sel := &ast.SubqueryExpr{}
		sel.Query = $2.(ast.ResultSetNode)
		expr.Sel = sel
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| CaseExpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| arrayKeyword SelectWithParens
		{

		expr := &ast.SubqueryExpr{}
		expr.Query = $2.(ast.ResultSetNode)
		expr.Array = true
		$$ = expr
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

		expr := &ast.RowExpr{}
		expr.Items = $1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	;

// Function expressions
FunctionExpr:
	FuncApplication OptWithinGroupClause OptFilterClause OptOverClause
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionExprCommonSubexpr
		{
		$$ = $1
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| JSONAggregateFunc OptFilterClause OptOverClause
		{
		if c := jsonAggConstructor($1); c != nil {
			c.Agg_filter = $2
			if over, ok := $3.(*ast.WindowDef); ok {
				c.Over = over
			}
		}
		$$ = $1.(ast.ExprNode)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' FuncArgList OptOrderByClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' variadicKeyword FuncArgExpr OptOrderByClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' FuncArgList ',' variadicKeyword FuncArgExpr OptOrderByClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' distinctKeyword FuncArgList OptOrderByClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' allKeyword FuncArgList OptOrderByClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "pg_collation_for")
		if expr := $4; expr != nil {
			funcCall.Args = &ast.List{Items: []ast.Node{expr}}
		}
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| systemUserKeyword
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "system_user")
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| castKeyword '(' Expr asKeyword Typename OptCollationNameClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| nullifKeyword '(' Expr ',' Expr ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| coalesceKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| greatestKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| leastKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| normalizeKeyword '(' Expr ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| normalizeKeyword '(' Expr ',' UnicodeNormalForm ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "normalize")
		funcCall.Args = makeList2($3, makeStringConst($5))
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| overlayKeyword '(' OptFuncArgList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| substringKeyword '(' OptFuncArgList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| treatKeyword '(' Expr asKeyword Typename ')'
		{

		funcName := "treat"
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", funcName)
		funcCall.Args = makeList($3)
		funcCall.FuncFormat = int(ast.COERCE_EXPLICIT_CALL)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| groupingKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlConcatenationKeyword '(' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLELEMENT
		expr.Name = $4
		expr.NamedArgs = $6
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlElementKeyword '(' nameKeyword ColLabel ',' XMLAttributes ',' ExprList ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlExistsKeyword '(' PrimaryExpr XMLExistsArgument ')'
		{

		/* xmlexists(A PASSING [BY REF] B [BY REF]) is converted to xmlexists(A, B) */
		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("pg_catalog", "xmlexists")
		funcCall.Args = makeList2($3, $4)
		funcCall.FuncFormat = int(ast.COERCE_SQL_SYNTAX)
		funcCall.Location = -1
		$$ = funcCall
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlForestKeyword '(' XMLAttributeList ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLFOREST
		expr.NamedArgs = $3
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlParseKeyword '(' DocumentOrContent Expr OptXMLWhitespaceMode ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPARSE
		expr.Args = makeList2($4, makeBoolAConst($5))
		expr.Xmloption = ast.XmlOptionType($3)
		expr.Location = -1

		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlProcessingInstructionKeyword '(' nameKeyword ColLabel ',' Expr ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLPI
		expr.Name = $4
		expr.Args = makeList($6)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlRootKeyword '(' Expr ',' XMLRootVersion OptXMLRootStandalone ')'
		{

		expr := &ast.XmlExpr{}
		expr.Op = ast.IS_XMLROOT
		expr.Args = &ast.List{Items: []ast.Node{$3, $5, $6}}
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| xmlSerializeKeyword '(' DocumentOrContent Expr asKeyword SimpleTypename OptXMLIndentMode ')'
		{

		xmlSerialize := &ast.XmlSerialize{}
		xmlSerialize.Xmloption = ast.XmlOptionType($3)
		xmlSerialize.Expr = $4
		xmlSerialize.TypeName = $6
		xmlSerialize.Indent = $7 != 0
		xmlSerialize.Location = -1
		$$ = xmlSerialize
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonObjectKeyword '(' JSONNameAndValueList OptJSONObjectConstructorNullClause OptJSONKeyUniquenessConstraint OptJSONReturningClause ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Exprs = $3
		jsonObjectConstructor.Output = asJsonOutput($6)
		jsonObjectConstructor.AbsentOnNull = $4 != 0
		jsonObjectConstructor.UniqueKeys = $5 != 0
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonObjectKeyword '(' OptJSONReturningClause ')'
		{

		jsonObjectConstructor := &ast.JsonObjectConstructor{}
		jsonObjectConstructor.Output = asJsonOutput($3)
		jsonObjectConstructor.Location = -1
		$$ = jsonObjectConstructor
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' JSONValueExprList OptJSONArrayConstructorNullClause OptJSONReturningClause ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Exprs = $3
		jsonArrayConstructor.AbsentOnNull = $4 != 0
		jsonArrayConstructor.Output = asJsonOutput($5)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' SelectNoParens OptJSONFormatClause OptJSONReturningClause ')'
		{

		jsonArrayQueryConstructor := &ast.JsonArrayQueryConstructor{}
		jsonArrayQueryConstructor.Query = $3
		jsonArrayQueryConstructor.Output = asJsonOutput($5)
		jsonArrayQueryConstructor.FormatClause = asJsonFormat($4)
		jsonArrayQueryConstructor.Location = -1
		$$ = jsonArrayQueryConstructor
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonArrayKeyword '(' OptJSONReturningClause ')'
		{

		jsonArrayConstructor := &ast.JsonArrayConstructor{}
		jsonArrayConstructor.Output = asJsonOutput($3)
		jsonArrayConstructor.Location = -1
		$$ = jsonArrayConstructor
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonKeyword '(' JSONValueExpr OptJSONKeyUniquenessConstraint ')'
		{

		expr := &ast.JsonParseExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.UniqueKeys = $4 != 0
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonScalarKeyword '(' Expr ')'
		{

		expr := &ast.JsonScalarExpr{}
		expr.Expr = $3
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonSerializeKeyword '(' JSONValueExpr OptJSONReturningClause ')'
		{

		expr := &ast.JsonSerializeExpr{}
		expr.Expr = $3.(*ast.JsonValueExpr)
		expr.Output = asJsonOutput($4)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonQueryKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONReturningClause OptJSONWrapperBehavior OptJSONQuotesClause OptJSONBehaviorClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonExistsKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONTableOnError ')'
		{

		expr := &ast.JsonFuncExpr{}
		expr.Op = ast.JSON_EXISTS_OP
		expr.ContextItem = $3.(*ast.JsonValueExpr)
		expr.Pathspec = $5
		expr.Passing = $6
		expr.OnError = asJsonBehavior($7)
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| jsonValueKeyword '(' JSONValueExpr ',' Expr OptJSONPassingClause OptJSONReturningClause OptJSONBehaviorClause ')'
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| mergeActionKeyword '(' ')'
		{

		funcCall := &ast.FuncCall{}
		funcCall.Funcname = makeFuncName("merge_action")
		funcCall.Location = -1
		$$ = funcCall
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
		$$ = []ast.ExprNode{$1, $3, $5}
		}
	| Expr forKeyword Expr fromKeyword Expr
		{
		$$ = []ast.ExprNode{$1, $5, $3}
		}
	| Expr fromKeyword Expr
		{
		$$ = []ast.ExprNode{$1, $3}
		}
	| Expr forKeyword Expr
		{
		$$ = []ast.ExprNode{
			$1,
			ast.NewValueExpr(int64(1)),
			$3,
		}
		}
	| Expr similarKeyword Expr escapeKeyword Expr
		{
		$$ = []ast.ExprNode{$1, $3, $5}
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

		resTarget := &ast.ResTarget{}
		resTarget.Name = $3
		resTarget.Val = $1
		resTarget.Location = -1
		$$ = resTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Expr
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
	| jsonArrayAggregateKeyword '(' JSONValueExpr OptJSONArrayAggregateOrderByClause OptJSONArrayConstructorNullClause OptJSONReturningClause ')'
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

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Expr ':' JSONValueExpr
		{

		jsonKeyValue := &ast.JsonKeyValue{}
		jsonKeyValue.Key = $1
		jsonKeyValue.Value = $3.(*ast.JsonValueExpr)
		$$ = jsonKeyValue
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

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ParamName namedArgumentArrowToken Expr
		{

		expr := &ast.NamedArgExpr{}
		expr.Name = $1
		expr.Arg = $3
		expr.Argnumber = -1
		expr.Location = -1
		$$ = expr
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
	| '[' Expr ']'
		{

		indices := &ast.A_Indices{}
		indices.Uidx = $2
		$$ = indices
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '[' OptSliceBound ':' OptSliceBound ']'
		{

		indices := &ast.A_Indices{}
		indices.IsSlice = true
		indices.Lidx = $2
		indices.Uidx = $4
		$$ = indices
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

		var operand ast.ExprNode = ast.NewValueExpr($2)
		tp := typeNameFromList($1)
		tp.Name = syntaxName(syntaxIdents(yylex, $1)...)
		tp.SetSpan(yyS[yypt-1].span)
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| FunctionName '(' FuncArgList OptOrderByClause ')' SConst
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
		}
	| ConstInterval SConst OptIntervalQualifier
		{

		setIntervalFields($1, $3)
		var operand ast.ExprNode = ast.NewValueExpr($2)
		var tp ast.TypeNode = $1
		expr := &ast.FuncCastExpr{}
		expr.Expr = operand
		expr.Tp = tp
		expr.FunctionType = ast.CastFunction
		$$ = (*ast.FuncCastExpr)(expr)
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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
		setSyntaxSpan(yyVAL.expr, yyVAL.span)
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

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "DEFAULT"
		$$ = partitionBoundSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

PartitionBoundExpr:
	inKeyword '(' ExprList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $3
		$$ = partitionBoundSpec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| fromKeyword '(' ExprList ')' toKeyword '(' ExprList ')'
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

// Table definitions
CreateTableStmt:
	createKeyword OptTablePersistence tableKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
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
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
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
	| createKeyword OptTablePersistence tableKeyword RelationNameParts ofKeyword QualifiedNameParts OptParenthesizedTypedTableElementList OptPartitionSpec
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
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts ofKeyword QualifiedNameParts OptParenthesizedTypedTableElementList OptPartitionSpec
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
	| createKeyword OptTablePersistence tableKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList PartitionBoundSpecClause OptPartitionSpec OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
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
	createKeyword OptTablePersistence tableKeyword CreateAsTarget asKeyword SelectStmt OptWithData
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
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword SelectStmt OptWithData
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
	| createKeyword OptTablePersistence tableKeyword CreateAsTarget asKeyword executeKeyword Identifier OptExecuteParamClause OptWithData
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
	| createKeyword OptTablePersistence tableKeyword ifKeyword notKeyword existsKeyword CreateAsTarget asKeyword executeKeyword Identifier OptExecuteParamClause OptWithData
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
	RelationNameParts OptParenthesizedColumnList OptTableAccessMethodClause OptTableStorageOptions OptOnCommitClause OptTablespace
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
	| withKeyword oidsKeyword
		{
		$$ = nil /* deprecated */
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| withoutKeyword oidsKeyword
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

		partitionSpec := &ast.PartitionSpec{}
		partitionSpec.Strategy = parsePartitionStrategy($3)
		partitionSpec.PartParams = $5
		partitionSpec.Location = -1
		$$ = partitionSpec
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

		partitionElem := &ast.PartitionElem{}
		partitionElem.Name = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless OptCollationNameClause OptQualifiedNameParts
		{

		partitionElem := &ast.PartitionElem{}
		partitionElem.Expr = $1
		partitionElem.Collation = $2
		partitionElem.Opclass = $3
		partitionElem.Location = -1
		$$ = partitionElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')' OptCollationNameClause OptQualifiedNameParts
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

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "IN"
		partitionBoundSpec.In = $5
		$$ = partitionBoundSpec
		}
	/* a RANGE partition */
	| forKeyword valuesKeyword fromKeyword '(' ExprList ')' toKeyword '(' ExprList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "FROM"
		partitionBoundSpec.From = $5
		partitionBoundSpec.To = $9
		$$ = partitionBoundSpec
		}
	/* a HASH partition */
	| forKeyword valuesKeyword withKeyword '(' HashPartitionBoundOptionList ')'
		{

		partitionBoundSpec := &ast.PartitionBoundSpec{}
		partitionBoundSpec.BoundType = "WITH"
		partitionBoundSpec.Options = $5
		$$ = partitionBoundSpec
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

		column := &ast.ColumnDef{}
		name := &ast.ColumnName{}
		name.Name = $1
		column.Name = nameFromString(name.Name)
		column.Options = $2
		$$ = column
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier withKeyword optionsKeyword OptColumnConstraintList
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

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		$$ = tableLikeClause
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| likeKeyword RelationNameParts TableLikeOptions
		{

		tableLikeClause := &ast.TableLikeClause{}
		tableLikeClause.Relation = relationName(makeRangeVar($2))
		tableLikeClause.Options = uint32($3)
		$$ = tableLikeClause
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
		$$ = $3
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| ColConstraintElem
		{
		$$ = $1
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| collateKeyword QualifiedNameParts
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
	| uniqueKeyword OptUniqueNullTreatment OptDefinition OptConstraintIndexTablespace
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionUniqKey
		option.NullsNotDistinct = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| primaryKeyword keyKeyword OptDefinition OptConstraintIndexTablespace
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionPrimaryKey
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| checkKeyword '(' Expr ')' OptNoInherit
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionCheck
		option.Expr = $3
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| defaultKeyword RestrictedExpr
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionDefaultValue
		option.Expr = $2
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword RelationNameParts OptParenthesizedColumnList OptKeyMatch OptKeyActions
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
	| generatedKeyword alwaysKeyword asKeyword identityKeyword OptParenthesizedSequenceOptionList
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('a')
		option.SequenceOptions = $5
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword OptParenthesizedSequenceOptionList
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionIdentity
		option.GeneratedWhen = byte('d')
		option.SequenceOptions = $6
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword alwaysKeyword asKeyword '(' Expr ')' storedKeyword
		{

		option := &ast.ColumnOption{}
		option.Tp = ast.ColumnOptionGenerated
		option.Expr = $5
		option.Stored = true
		$$ = option
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| generatedKeyword byKeyword defaultKeyword asKeyword '(' Expr ')' storedKeyword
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
	checkKeyword '(' Expr ')' OptConstraintAttributeSpec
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
	| notKeyword nullKeyword OptConstraintAttributeSpec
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
	uniqueKeyword OptUniqueNullTreatment '(' ColumnList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptConstraintAttributeSpec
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
	| uniqueKeyword ExistingIndex OptConstraintAttributeSpec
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
	| primaryKeyword keyKeyword '(' ColumnList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptConstraintAttributeSpec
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
	| primaryKeyword keyKeyword ExistingIndex OptConstraintAttributeSpec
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
	| checkKeyword '(' Expr ')' OptConstraintAttributeSpec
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
	| foreignKeyword keyKeyword '(' ColumnList ')' referencesKeyword RelationNameParts OptParenthesizedColumnList OptKeyMatch OptKeyActions OptConstraintAttributeSpec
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
	| excludeKeyword OptIndexAccessMethodClause '(' ExclusionConstraintList ')' OptConstraintIncludeClause OptDefinition OptConstraintIndexTablespace OptWhereClause OptConstraintAttributeSpec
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
	| alterKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCommandList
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
	| alterKeyword indexKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword indexKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword indexKeyword RelationNameParts attachKeyword partitionKeyword RelationNameParts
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
	| alterKeyword sequenceKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword viewKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts AlterTableCommandList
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
	| alterKeyword foreignKeyword tableKeyword TableName AlterTableCommandList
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
	| alterKeyword foreignKeyword tableKeyword ifKeyword existsKeyword TableName AlterTableCommandList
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
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword tableKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.NewTablespacename = $9
		stmt.Nowait = $10
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $6
		stmt.Roles = $9
		stmt.NewTablespacename = $12
		stmt.Nowait = $13
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier setKeyword tablespaceKeyword Identifier OptNowait
		{

		stmt := &ast.AlterTableMoveAllStmt{}
		stmt.OrigTablespacename = $7
		stmt.NewTablespacename = $10
		stmt.Nowait = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword allKeyword inKeyword tablespaceKeyword Identifier ownedKeyword byKeyword RoleList setKeyword tablespaceKeyword Identifier OptNowait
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
	| dropKeyword columnKeyword Identifier OptDropBehavior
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
	| dropKeyword columnKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| alterKeyword columnKeyword Identifier setKeyword defaultKeyword Expr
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
	| alterKeyword columnKeyword Identifier typeKeyword Typename OptCollationClause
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
	| dropKeyword constraintKeyword Identifier OptDropBehavior
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableGeneric
		spec.Name = $3
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword constraintKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause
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
	| alterKeyword columnKeyword Identifier typeKeyword Typename OptCollationClause usingKeyword Expr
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
	| alterKeyword columnKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause usingKeyword Expr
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
	| alterKeyword Identifier typeKeyword Typename OptCollationClause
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
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause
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
	| alterKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause usingKeyword Expr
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
	| alterKeyword Identifier setKeyword defaultKeyword Expr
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
	| alterKeyword Identifier typeKeyword Typename OptCollationClause usingKeyword Expr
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
	| alterKeyword constraintKeyword Identifier OptConstraintAttributeSpec
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAlterConstraint
		spec.Name = $3
		spec.ConstraintOptions = constraintOptions($4)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* INHERIT / NO INHERIT */
	| inheritKeyword RelationNameParts
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableInherit
		spec.NewTable = tableNameFromList($2)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| noKeyword inheritKeyword RelationNameParts
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableNoInherit
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* ATTACH / DETACH PARTITION */
	| attachKeyword partitionKeyword RelationNameParts ForValues
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAttachPartition
		spec.NewTable = tableNameFromList($3)
		spec.PartitionBound = $4
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts concurrentlyKeyword
		{

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableDetachPartition
		spec.NewTable = tableNameFromList($3)
		spec.Concurrent = true
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| detachKeyword partitionKeyword RelationNameParts finalizeKeyword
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
	| dropKeyword Identifier OptDropBehavior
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
	| dropKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| alterKeyword columnKeyword Identifier setKeyword expressionKeyword asKeyword '(' Expr ')'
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
	| alterKeyword Identifier setKeyword expressionKeyword asKeyword '(' Expr ')'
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
	| alterKeyword columnKeyword Identifier dropKeyword expressionKeyword OptIfExists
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
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword alwaysKeyword asKeyword identityKeyword '(' OptSequenceOptionList ')'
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
	| alterKeyword columnKeyword Identifier addKeyword generatedKeyword byKeyword defaultKeyword asKeyword identityKeyword '(' OptSequenceOptionList ')'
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
	| alterKeyword columnKeyword Identifier dropKeyword identityKeyword OptIfExists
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
	| alterKeyword Identifier addKeyword generatedKeyword GeneratedWhen asKeyword identityKeyword OptParenthesizedSequenceOptionList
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
	| ofKeyword QualifiedNameParts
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
	| alterKeyword indexKeyword RelationNameParts renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_INDEX
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword indexKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword sequenceKeyword RelationNameParts renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword viewKeyword RelationNameParts renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword viewKeyword RelationNameParts renameKeyword columnKeyword Identifier toKeyword Identifier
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
	| alterKeyword viewKeyword RelationNameParts renameKeyword Identifier toKeyword Identifier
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword toKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newname = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword columnKeyword Identifier toKeyword Identifier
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts renameKeyword Identifier toKeyword Identifier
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
	| alterKeyword collationKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME CONVERSION */
	| alterKeyword conversionKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME DOMAIN */
	| alterKeyword domainKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_DOMAIN
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts renameKeyword constraintKeyword Identifier toKeyword Identifier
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
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TYPE
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword attributeKeyword Identifier toKeyword Identifier OptDropBehavior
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
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_OPFAMILY
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newname = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME TEXT SEARCH */
	| alterKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newname = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword ruleKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword triggerKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword statisticsKeyword QualifiedNameParts renameKeyword toKeyword Identifier
		{

		stmt := &ast.RenameStmt{}
		stmt.RenameType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* RENAME POLICY */
	| alterKeyword policyKeyword Identifier onKeyword RelationNameParts renameKeyword toKeyword Identifier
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
	| alterKeyword OptProcedural languageKeyword Identifier renameKeyword toKeyword Identifier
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
	dropKeyword ObjectTypeAnyName ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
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
	| dropKeyword ObjectTypeAnyName QualifiedNamePartsList OptDropBehavior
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
	| dropKeyword typeKeyword QualifiedNamePartsList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword typeKeyword ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_TYPE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword domainKeyword QualifiedNamePartsList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_DOMAIN)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword domainKeyword ifKeyword existsKeyword QualifiedNamePartsList OptDropBehavior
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
	| dropKeyword schemaKeyword NameList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword schemaKeyword ifKeyword existsKeyword NameList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_SCHEMA)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword extensionKeyword NameList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_EXTENSION)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword extensionKeyword ifKeyword existsKeyword NameList OptDropBehavior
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
	| dropKeyword triggerKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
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
	| dropKeyword triggerKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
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
	| dropKeyword policyKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword policyKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$7}})
		stmt.RemoveType = int(ast.OBJECT_POLICY)
		stmt.Behavior = int($8)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ruleKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{$5}})
		stmt.RemoveType = int(ast.OBJECT_RULE)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword ruleKeyword ifKeyword existsKeyword Identifier onKeyword QualifiedNameParts OptDropBehavior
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
	| dropKeyword eventKeyword triggerKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $4}}})
		stmt.RemoveType = int(ast.OBJECT_EVENT_TRIGGER)
		stmt.Behavior = int($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword eventKeyword triggerKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| dropKeyword languageKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $3}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword languageKeyword ifKeyword existsKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(&ast.List{Items: []ast.Node{&ast.String{Str: $5}}})
		stmt.RemoveType = int(ast.OBJECT_LANGUAGE)
		stmt.Behavior = int($6)
		stmt.Missing_ok = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword publicationKeyword NameList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($3)
		stmt.RemoveType = int(ast.OBJECT_PUBLICATION)
		stmt.Behavior = int($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword publicationKeyword ifKeyword existsKeyword NameList OptDropBehavior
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
	| dropKeyword indexKeyword concurrentlyKeyword OptIfExists QualifiedNamePartsList OptDropBehavior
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
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword NameList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList($5)
		stmt.RemoveType = int(ast.OBJECT_FDW)
		stmt.Behavior = int($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword foreignKeyword dataKeyword wrapperKeyword ifKeyword existsKeyword NameList OptDropBehavior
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

// Index definitions
// CREATE INDEX statement
CreateIndexStmt:
	createKeyword OptUnique indexKeyword OptConcurrently ifKeyword notKeyword existsKeyword OptIndexName onKeyword TableName OptIndexAccessMethodClause '(' IndexParamList ')' OptInclude OptUniqueNullTreatment OptRelOptionsClause OptTablespace OptWhereClause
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
	| createKeyword OptUnique indexKeyword OptConcurrently OptIndexName onKeyword TableName OptIndexAccessMethodClause '(' IndexParamList ')' OptInclude OptUniqueNullTreatment OptRelOptionsClause OptTablespace OptWhereClause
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

		indexElem := &ast.IndexElem{}
		indexElem.Name = $1
		indexElem.Collation = $2
		indexElem.Opclass = $3
		indexElem.Ordering = ast.SortByDir($4)
		indexElem.NullsOrdering = ast.SortByNulls($5)
		$$ = indexElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| Identifier OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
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
	| FunctionExprWindowless OptCollationNameClause OptQualifiedNameParts OptSortDirection OptNullsOrder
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
	| FunctionExprWindowless OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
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
	| '(' Expr ')' OptCollationNameClause OptQualifiedNameParts OptSortDirection OptNullsOrder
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
	| '(' Expr ')' OptCollationNameClause QualifiedNameParts RelOptions OptSortDirection OptNullsOrder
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

// View definitions
// CREATE VIEW statement
CreateViewStmt:
	createKeyword OptTablePersistence viewKeyword RelationNameParts OptParenthesizedColumnList OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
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
	| createKeyword orKeyword replaceKeyword OptTablePersistence viewKeyword RelationNameParts OptParenthesizedColumnList OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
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
	| createKeyword OptTablePersistence recursiveKeyword viewKeyword RelationNameParts '(' ColumnList ')' OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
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
	| createKeyword orKeyword replaceKeyword OptTablePersistence recursiveKeyword viewKeyword RelationNameParts '(' ColumnList ')' OptRelOptionsClause asKeyword SelectStmt OptViewCheckOption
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

OptViewCheckOption:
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
	| createKeyword OptOrReplace functionKeyword FunctionName FuncArgsWithDefaults returnsKeyword tableKeyword '(' TableFuncColumnList ')' OptCreateFuncOptionList OptRoutineBody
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
	| createKeyword OptOrReplace functionKeyword FunctionName FuncArgsWithDefaults OptCreateFuncOptionList OptRoutineBody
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
	| createKeyword OptOrReplace procedureKeyword FunctionName FuncArgsWithDefaults OptCreateFuncOptionList OptRoutineBody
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
		param := $1.(*ast.FunctionParameter)
		param.Defexpr = $3
		$$ = param
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FuncArg '=' Expr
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
	| TypeFunctionName AttributeNameList '%' typeKeyword
		{
		name := syntaxName(append([]lex.Ident{syntaxIdent(yylex, $1, yyS[yypt-3].span)}, syntaxIdents(yylex, $2)...)...)
		$$ = typeNameFromList(prependList(&ast.String{Str: $1}, $2))
		$$.Name = name
		$$.SetSpan(yyVAL.span)
		$$.FieldType.PGPercentType = true
		$$.PercentType = true
		}
	| setofKeyword TypeFunctionName AttributeNameList '%' typeKeyword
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

		stmt := &ast.BeginAtomicStmt{}
		stmt.List = $3
		$$ = stmt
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
		if $2 != nil {
			$$ = appendList($1, $2)
		} else {
			$$ = $1
		}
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

		var tp ast.TypeNode = $3

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = makeList(dataTypeNode)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TransformTypeList ',' forKeyword typeKeyword Typename
		{

		var tp ast.TypeNode = $5

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = appendList($1, dataTypeNode)
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
	| supportKeyword QualifiedNameParts
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "support"
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// CREATE DATABASE statement
CreateDatabaseStmt:
	createKeyword databaseKeyword Identifier OptWithKeyword OptCreateDatabaseOptionList
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword databaseKeyword ifKeyword notKeyword existsKeyword Identifier OptWithKeyword OptCreateDatabaseOptionList
		{

		stmt := &ast.CreateDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($8)
		stmt.IfNotExists = true
		$$ = stmt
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

		var name string = $1
		var arg ast.Node = $3

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| CreateDatabaseOptionName OptEq BooleanOrString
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
	| CreateDatabaseOptionName OptEq defaultKeyword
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

		stmt := &ast.AlterDatabaseStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-2].span)
		stmt.Options = defElemsToDatabaseOptions($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword databaseKeyword Identifier OptCreateDatabaseOptionList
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
	| dropKeyword databaseKeyword Identifier OptWithKeyword '(' DropOptionList ')'
		{

		stmt := &ast.DropdbStmt{}
		stmt.Dbname = syntaxIdent(yylex, $3, yyS[yypt-5].span)
		stmt.MissingOk = false
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword databaseKeyword ifKeyword existsKeyword Identifier OptWithKeyword '(' DropOptionList ')'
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

// CREATE SCHEMA
CreateSchemaStmt:
	createKeyword schemaKeyword OptSchemaName authorizationKeyword RoleSpec OptSchemaElementList
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-3].span)
		stmt.Authorization = $5.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword Identifier OptSchemaElementList
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $3, yyS[yypt-1].span)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword OptSchemaName authorizationKeyword RoleSpec OptSchemaElementList
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-3].span)
		stmt.Authorization = $8.(*ast.RoleSpec)
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword schemaKeyword ifKeyword notKeyword existsKeyword Identifier OptSchemaElementList
		{

		stmt := &ast.CreateSchemaStmt{}
		stmt.Name = syntaxIdent(yylex, $6, yyS[yypt-1].span)
		stmt.IfNotExists = true
		$$ = stmt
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

		rv := makeRangeVar($4)
		relationName(rv).Relpersistence = relpersistenceForTemp($2)
		stmt := &ast.CreateSequenceStmt{}
		stmt.Name = relationName(rv)
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptTablePersistence sequenceKeyword ifKeyword notKeyword existsKeyword RelationNameParts OptSequenceOptionList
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
	alterKeyword sequenceKeyword RelationNameParts SequenceOptionList
		{

		rv := makeRangeVar($3)
		stmt := &ast.AlterSeqStmt{}
		stmt.Sequence = relationName(rv)
		stmt.Options = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts SequenceOptionList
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
	| incrementKeyword OptBy NumericOnly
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
	| ownedKeyword byKeyword QualifiedNameParts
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
	| sequenceKeyword nameKeyword QualifiedNameParts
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
	| startKeyword OptWithKeyword NumericOnly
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
	| restartKeyword OptWithKeyword NumericOnly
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

		var name string = "restart"
		var arg ast.Node = nil

		defElem := &ast.DefElem{}
		defElem.Defname = name
		defElem.Arg = arg
		defElem.Location = -1
		$$ = (ast.Node)(defElem)
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| restartKeyword OptWithKeyword NumericOnly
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
	createKeyword domainKeyword QualifiedNameParts OptAs Typename OptColumnConstraintList
		{

		stmt := &ast.CreateDomainStmt{}
		stmt.Domainname = $3
		stmt.Typname = $5
		stmt.Constraints = $6
		$$ = stmt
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
		stmt := $4.(*ast.AlterDomainStmt)
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword notKeyword nullKeyword
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'N'
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts setKeyword notKeyword nullKeyword
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'O'
		stmt.Typname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts addKeyword DomainConstraint
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'C'
		stmt.Typname = $3
		stmt.Def = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword constraintKeyword Identifier OptDropBehavior
		{

		stmt := &ast.AlterDomainStmt{}
		stmt.Subtype = 'X'
		stmt.Typname = $3
		stmt.Name = $6
		stmt.Behavior = ast.DropBehavior($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts dropKeyword constraintKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| alterKeyword domainKeyword QualifiedNameParts validateKeyword constraintKeyword Identifier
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
	setKeyword defaultKeyword Expr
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
	alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Newval = $7
		stmt.SkipIfNewvalExists = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst beforeKeyword SConst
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
	| alterKeyword typeKeyword QualifiedNameParts addKeyword valueKeyword OptIfNotExists SConst afterKeyword SConst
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
	| alterKeyword typeKeyword QualifiedNameParts renameKeyword valueKeyword SConst toKeyword SConst
		{

		stmt := &ast.AlterEnumStmt{}
		stmt.Typname = $3
		stmt.Oldval = $6
		stmt.Newval = $8
		$$ = stmt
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

		stmt := &ast.AlterCollationStmt{}
		stmt.Collname = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AlterCompositeTypeStmt:
	alterKeyword typeKeyword QualifiedNameParts AlterTypeCommandList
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

		spec := &ast.AlterTableSpec{}
		spec.Tp = ast.AlterTableAddColumns
		spec.Attribute = true
		spec.NewColumns = []*ast.ColumnDef{$3.(*ast.ColumnDef)}
		spec.Behavior = ast.DropBehavior(int($4))
		$$ = spec
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword attributeKeyword Identifier OptDropBehavior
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
	| dropKeyword attributeKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	| alterKeyword attributeKeyword Identifier setKeyword dataKeyword typeKeyword Typename OptCollationClause OptDropBehavior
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
	| alterKeyword attributeKeyword Identifier typeKeyword Typename OptCollationClause OptDropBehavior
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
	Identifier Typename OptCollationClause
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

OptCollationClause:
	collateKeyword QualifiedNameParts
		{

		collateClause := &ast.CollateClause{}
		collateClause.Collname = $2
		collateClause.Location = -1
		$$ = collateClause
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
	| createKeyword OptOrReplace aggregateKeyword FunctionName OldAggrDefinition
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
	| createKeyword typeKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword typeKeyword QualifiedNameParts
		{

		/* Shell type (identified by lack of definition) */
		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TYPE
		stmt.Defnames = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSPARSER
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSDICTIONARY
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSTEMPLATE
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_TSCONFIGURATION
		stmt.Defnames = $5
		stmt.Definition = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $3
		stmt.Definition = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts Definition
		{

		stmt := &ast.DefineStmt{}
		stmt.Kind = ast.OBJECT_COLLATION
		stmt.Defnames = $6
		stmt.Definition = $7
		stmt.IfNotExists = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword collationKeyword QualifiedNameParts fromKeyword QualifiedNameParts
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
	| createKeyword collationKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts fromKeyword QualifiedNameParts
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
	createKeyword typeKeyword QualifiedNameParts asKeyword '(' OptTableFuncElementList ')'
		{

		stmt := &ast.CompositeTypeStmt{}
		stmt.Typevar = makeRangeVarFromAnyName($3)
		stmt.Coldeflist = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateEnumStmt:
	createKeyword typeKeyword QualifiedNameParts asKeyword enumKeyword '(' OptEnumValList ')'
		{

		stmt := &ast.CreateEnumStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Vals = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

CreateRangeStmt:
	createKeyword typeKeyword QualifiedNameParts asKeyword rangeKeyword Definition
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
		$$ = $1
		$$.ArrayBounds = $2
		$$.FieldType.PGArrayBounds = arrayBounds($2)
		setTypeSyntax(yylex, $$, yyVAL.span, yyS[yypt-1].span)
		}
	| setofKeyword SimpleTypename OptArrayBoundList %prec unaryMinusPrecedence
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
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType($1, flen, dec)
		$$.Name = syntaxName(syntaxIdent(yylex, $1, yyS[yypt-1].span))
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| TypeFunctionName '.' AttrName OptTypeModifiers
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
	| decimalKeyword OptTypeModifiers
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| decKeyword OptTypeModifiers
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	| numericKeyword OptTypeModifiers
		{
		flen, dec := typeModifiers($2, yylex)
		$$ = newDataType("numeric", flen, dec)
		if err := setTypeModifiers($$, $2); err != nil {
			yylex.Error(err.Error())
		}
		}
	;

OptFloatPrecision:
	'(' IConst ')'
		{
		if $2 <= 24 {
			$$ = newDataType("float4", -1, -1)
		} else {
			$$ = newDataType("float8", -1, -1)
		}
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
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword OptVarying
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| charKeyword OptVarying '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword OptVarying
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword characterKeyword OptVarying '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword OptVarying
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword charKeyword OptVarying '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword OptVarying
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| ncharKeyword OptVarying '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword OptVarying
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
	bitKeyword OptVarying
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
	characterKeyword OptVarying '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| characterKeyword OptVarying
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| charKeyword OptVarying '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| charKeyword OptVarying
		{
		if $2 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword characterKeyword OptVarying '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword characterKeyword OptVarying
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| nationalKeyword charKeyword OptVarying '(' IConst ')'
		{
		if $3 {
			$$ = newDataType("varchar", int($5), -1)
		} else {
			$$ = newDataType("bpchar", int($5), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| nationalKeyword charKeyword OptVarying
		{
		if $3 {
			$$ = newDataType("varchar", -1, -1)
		} else {
			$$ = newDataType("bpchar", -1, -1)
		}
		}
	| ncharKeyword OptVarying '(' IConst ')'
		{
		if $2 {
			$$ = newDataType("varchar", int($4), -1)
		} else {
			$$ = newDataType("bpchar", int($4), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-1].span)
		}
	| ncharKeyword OptVarying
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
	timestampKeyword '(' IConst ')' OptTimezone
		{
		if $5 {
			$$ = newDataType("timestamptz", int($3), -1)
		} else {
			$$ = newDataType("timestamp", int($3), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timestampKeyword OptTimezone
		{
		if $2 {
			$$ = newDataType("timestamptz", -1, -1)
		} else {
			$$ = newDataType("timestamp", -1, -1)
		}
		}
	| timeKeyword '(' IConst ')' OptTimezone
		{
		if $5 {
			$$ = newDataType("timetz", int($3), -1)
		} else {
			$$ = newDataType("time", int($3), -1)
		}
		$$.Modifiers[0].SetSpan(yyS[yypt-2].span)
		}
	| timeKeyword OptTimezone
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
	| alterKeyword procedureKeyword FunctionWithArgTypes AlterFuncOptionList OptRestrict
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
	| alterKeyword routineKeyword FunctionWithArgTypes AlterFuncOptionList OptRestrict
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
	| dropKeyword functionKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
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
	| dropKeyword procedureKeyword FunctionWithArgTypesList OptDropBehavior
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
	| dropKeyword procedureKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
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
	| dropKeyword routineKeyword FunctionWithArgTypesList OptDropBehavior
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
	| dropKeyword routineKeyword ifKeyword existsKeyword FunctionWithArgTypesList OptDropBehavior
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
	dropKeyword aggregateKeyword AggregateDropList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_AGGREGATE)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword aggregateKeyword ifKeyword existsKeyword AggregateDropList OptDropBehavior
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
	dropKeyword operatorKeyword OperatorWithArgTypesList OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.RemoveType = int(ast.OBJECT_OPERATOR)
		stmt.Objects = tableNamesFromNameList($3)
		stmt.Behavior = int($4)
		stmt.Missing_ok = false
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword ifKeyword existsKeyword OperatorWithArgTypesList OptDropBehavior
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

		objectWithArgs := &ast.ObjectWithArgs{}
		objectWithArgs.Objname = $1
		objectWithArgs.Objargs = extractArgTypes($2)
		$$ = objectWithArgs
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| TypeFunctionNameKeyword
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
	| Identifier IndirectionList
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
	| Identifier IndirectionList
		{
		$$ = checkFuncName(prependList(&ast.String{Str: $1}, $2))
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' noneKeyword ',' Typename ')'
		{

		/* left unary */
		var tp ast.TypeNode = $4

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{nil, dataTypeNode}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| '(' Typename ',' noneKeyword ')'
		{

		/* right unary */
		var tp ast.TypeNode = $2

		dataType := &ast.DataType{}
		dataType.Type = tp
		dataTypeNode := (ast.Node)(dataType)

		$$ = &ast.List{Items: []ast.Node{dataTypeNode, nil}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

// CREATE TRIGGER
CreateTriggerStmt:
	createKeyword OptOrReplace triggerKeyword Identifier TriggerActionTime TriggerEventSpec onKeyword RelationNameParts OptTriggerReferencing OptTriggerForSpec OptTriggerWhen executeKeyword FunctionOrPROCEDURE FunctionName '(' OptTriggerFuncArgList ')'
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
	| createKeyword OptOrReplace constraintKeyword triggerKeyword Identifier afterKeyword TriggerEventSpec onKeyword RelationNameParts OptConstraintFromTable OptConstraintAttributeSpec forKeyword eachKeyword rowKeyword OptTriggerWhen executeKeyword FunctionOrPROCEDURE FunctionName '(' OptTriggerFuncArgList ')'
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

TriggerEventSpec:
	TriggerOneEvent
		{
		$$ = $1
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| TriggerEventSpec orKeyword TriggerOneEvent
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	;

TriggerOneEvent:
	insertKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_INSERT)},
			nil,
		}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| deleteKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_DELETE)},
			nil,
		}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| updateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			nil,
		}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| updateKeyword ofKeyword ColumnList
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_UPDATE)},
			$3,
		}}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| truncateKeyword
		{
		$$ = &ast.List{Items: []ast.Node{
			&ast.Integer{Ival: int64(ast.TRIGGER_TYPE_TRUNCATE)},
			nil,
		}}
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
	createKeyword OptOrReplace ruleKeyword Identifier asKeyword onKeyword Event toKeyword RelationNameParts OptWhereClause doKeyword OptRuleActionMode RuleActionList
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
		if $3 != nil {
			$$ = appendList($1, $3)
		} else {
			$$ = $1
		}
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| OptRuleActionStmt
		{
		if $1 != nil {
			$$ = makeList($1)
		} else {
			$$ = nil
		}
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

		/* Parameterless form - creates extension */
		stmt := &ast.CreatePLangStmt{}
		stmt.Replace = $2
		stmt.Plname = $6
		stmt.Pltrusted = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptOrReplace OptTrusted OptProcedural languageKeyword Identifier handlerKeyword HandlerName OptInlineHandler OptValidator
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
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts '(' OptTableElementList ')' OptInheritClause serverKeyword Identifier OptGenericOptionsClause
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
	| createKeyword foreignKeyword tableKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList ForValues serverKeyword Identifier OptGenericOptionsClause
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
	| createKeyword foreignKeyword tableKeyword ifKeyword notKeyword existsKeyword RelationNameParts partitionKeyword ofKeyword RelationNameParts OptParenthesizedTypedTableElementList ForValues serverKeyword Identifier OptGenericOptionsClause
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
	importKeyword foreignKeyword schemaKeyword Identifier OptImportQualification fromKeyword serverKeyword Identifier intoKeyword Identifier OptGenericOptionsClause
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

OptImportQualification:
	ImportQualificationType '(' RelationExprList ')'
		{
		$$ = &importQualification{
			listType:  ast.ImportForeignSchemaType($1),
			tableList: $3,
		}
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
	| alterKeyword collationKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_CONVERSION
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword domainKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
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
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newschema = $9
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier setKeyword schemaKeyword Identifier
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
	| alterKeyword statisticsKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword parserKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSPARSER
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword templateKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSTEMPLATE
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
		{

		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_TSCONFIGURATION
		stmt.Object = $5
		stmt.Newschema = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_SEQUENCE
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword sequenceKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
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
	| alterKeyword viewKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($3)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_VIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword viewKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts setKeyword schemaKeyword Identifier
		{

		rv := makeRangeVarFromAnyName($4)
		stmt := &ast.AlterObjectSchemaStmt{}
		stmt.ObjectType = ast.OBJECT_MATVIEW
		stmt.Relation = relationName(rv)
		stmt.Newschema = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword materializedKeyword viewKeyword ifKeyword existsKeyword RelationNameParts setKeyword schemaKeyword Identifier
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
	| alterKeyword typeKeyword QualifiedNameParts setKeyword schemaKeyword Identifier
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
	alterKeyword typeKeyword QualifiedNameParts setKeyword '(' OperatorDefList ')'
		{

		stmt := &ast.AlterTypeStmt{}
		stmt.TypeName = tableNameFromList($3)
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER TEXT SEARCH DICTIONARY
AlterTSDictionaryStmt:
	alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts Definition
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
	alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts addKeyword mappingKeyword forKeyword NameList withKeyword QualifiedNamePartsList
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_ADD_MAPPING
		stmt.Cfgname = $5
		stmt.Tokentype = $9
		stmt.Dicts = $11
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword forKeyword NameList withKeyword QualifiedNamePartsList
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
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword replaceKeyword QualifiedNameParts withKeyword QualifiedNameParts
		{

		stmt := &ast.AlterTSConfigurationStmt{}
		stmt.Kind = ast.ALTER_TSCONFIG_REPLACE_DICT
		stmt.Cfgname = $5
		stmt.Dicts = makeList2($9, $11)
		stmt.Replace = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts alterKeyword mappingKeyword forKeyword NameList replaceKeyword QualifiedNameParts withKeyword QualifiedNameParts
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
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts dropKeyword mappingKeyword OptIfExists forKeyword NameList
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
	createKeyword statisticsKeyword OptQualifiedNameParts OptStatisticsKindList onKeyword StatisticsParamList fromKeyword TableRefList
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
	| createKeyword statisticsKeyword ifKeyword notKeyword existsKeyword QualifiedNameParts OptStatisticsKindList onKeyword StatisticsParamList fromKeyword TableRefList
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

		statsElem := &ast.StatsElem{}
		statsElem.Name = $1
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| FunctionExprWindowless
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $1
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| '(' Expr ')'
		{

		statsElem := &ast.StatsElem{}
		statsElem.Expr = $2
		$$ = statsElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER STATISTICS
AlterStatsStmt:
	alterKeyword statisticsKeyword QualifiedNameParts setKeyword statisticsKeyword SetStatisticsValue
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
	| alterKeyword statisticsKeyword ifKeyword existsKeyword QualifiedNameParts setKeyword statisticsKeyword SetStatisticsValue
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
	createKeyword operatorKeyword classKeyword QualifiedNameParts OptDefault forKeyword typeKeyword Typename usingKeyword Identifier OptOpFamily asKeyword OpClassItemList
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
	| operatorKeyword IConst OperatorWithArgTypes OptOpClassPurpose OptRecheck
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

		stmt := &ast.CreateOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

// ALTER OPERATOR FAMILY
AlterOpFamilyStmt:
	alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier addKeyword OpClassItemList
		{

		stmt := &ast.AlterOpFamilyStmt{}
		stmt.Opfamilyname = $4
		stmt.Amname = $6
		stmt.IsDrop = false
		stmt.Items = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier dropKeyword OpClassDropList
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
	dropKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPCLASS)
		stmt.Behavior = int($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword classKeyword ifKeyword existsKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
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
	dropKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropStmt{}
		stmt.Objects = tableNamesFromNameList(prependList(&ast.String{Str: $6}, $4))
		stmt.RemoveType = int(ast.OBJECT_OPFAMILY)
		stmt.Behavior = int($7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword operatorKeyword familyKeyword ifKeyword existsKeyword QualifiedNameParts usingKeyword Identifier OptDropBehavior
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
	createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword functionKeyword FunctionWithArgTypes OptCastContext
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Func = $10.(*ast.ObjectWithArgs)
		stmt.Context = ast.CoercionContext($11)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withoutKeyword functionKeyword OptCastContext
		{

		stmt := &ast.CreateCastStmt{}
		stmt.Sourcetype = $4
		stmt.Targettype = $6
		stmt.Context = ast.CoercionContext($10)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword castKeyword '(' Typename asKeyword Typename ')' withKeyword inoutKeyword OptCastContext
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
	createKeyword OptDefault conversionKeyword QualifiedNameParts forKeyword SConst toKeyword SConst fromKeyword QualifiedNameParts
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
	| createKeyword OptUnlogged materializedKeyword viewKeyword ifKeyword notKeyword existsKeyword CreateMVTarget asKeyword SelectStmt OptWithData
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
	RelationNameParts OptParenthesizedColumnList OptTableAccessMethodClause OptRelOptionsClause OptTablespace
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

// Utility / Management

// Transactions
// Transaction statements
TransactionStmt:
	abortKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.RollbackStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| startKeyword transactionKeyword OptTransactionModeList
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
	| commitKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.CommitStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.RollbackStmt{}
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword toKeyword savepointKeyword Identifier
		{

		stmt := &ast.RollbackStmt{}
		stmt.SavepointName = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| rollbackKeyword OptTransactionKeyword toKeyword Identifier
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
	beginKeyword OptTransactionKeyword OptTransactionModeList
		{

		isolation, readOnly, deferrable := transactionModes($3)
		stmt := &ast.BeginStmt{}
		stmt.IsolationLevel = isolation
		stmt.ReadOnly = readOnly
		stmt.Deferrable = deferrable
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| endKeyword OptTransactionKeyword OptTransactionChain
		{
		$$ = &ast.CommitStmt{}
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
	copyKeyword OptBinary TableName OptParenthesizedColumnList CopyFrom OptProgram CopyFileName OptCopyDelimiter OptCopyWithKeyword CopyOptions OptWhereClause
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
	| copyKeyword '(' PreparableStmt ')' toKeyword OptProgram CopyFileName OptCopyWithKeyword CopyOptions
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
	| delimiterKeyword OptAs SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| nullKeyword OptAs SConst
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
	| quoteKeyword OptAs SConst
		{

		defElem := &ast.DefElem{}
		defElem.Defname = "quote"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| escapeKeyword OptAs SConst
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
OptBinary:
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

		defElem := &ast.DefElem{}
		defElem.Defname = "delimiter"
		arg := &ast.String{}
		arg.Str = $3
		defElem.Arg = arg
		$$ = defElem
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

		defElem := &ast.DefElem{}
		defElem.Defname = $1
		defElem.Arg = $2
		$$ = defElem
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

OptUtilityOptionArg:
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
	revokeKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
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
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword PrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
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
	QualifiedNamePartsList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($1)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| tableKeyword QualifiedNamePartsList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeTable
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| sequenceKeyword QualifiedNamePartsList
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
	| typeKeyword QualifiedNamePartsList
		{

		privilegeTarget := &ast.PrivilegeTarget{}
		privilegeTarget.ObjectType = ast.ObjectTypeUserType
		privilegeTarget.Objects = tableNamesFromNameList($2)
		$$ = privilegeTarget
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| domainKeyword QualifiedNamePartsList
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| allKeyword '(' ColumnList ')'
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.Cols = $3

		$$ = makeList(accessPriv)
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

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "select"
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| referencesKeyword OptParenthesizedColumnList
		{

		accessPriv := &ast.AccessPriv{}
		accessPriv.PrivName = "references"
		accessPriv.Cols = $2
		$$ = accessPriv
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword OptParenthesizedColumnList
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
	| Identifier OptParenthesizedColumnList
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

		stmt := &ast.GrantRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| grantKeyword PrivilegeList toKeyword RoleList withKeyword GrantRoleOptionList OptGrantedBy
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
	revokeKeyword PrivilegeList fromKeyword RoleList OptGrantedBy OptDropBehavior
		{

		stmt := &ast.RevokeRoleStmt{}
		stmt.Roles = grantRoleNames($2, yylex)
		stmt.Users = $4
		stmt.Grantor = roleSpecOrNil($5)
		stmt.Behavior = ast.DropBehavior($6)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| revokeKeyword Identifier optionKeyword forKeyword PrivilegeList fromKeyword RoleList OptGrantedBy OptDropBehavior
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
	createKeyword userKeyword RoleId OptWithKeyword OptCreateRoleOptionList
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
	createKeyword groupKeyword RoleId OptWithKeyword OptCreateRoleOptionList
		{

		stmt := &ast.CreateRoleStmt{}
		stmt.StmtType = ast.ROLESTMT_GROUP
		stmt.Role = $3
		stmt.Options = $5
		$$ = stmt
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
	| alterKeyword roleKeyword RoleSpec withKeyword OptAlterRoleOptionList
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
	| alterKeyword roleKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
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
	| alterKeyword userKeyword RoleSpec withKeyword OptAlterRoleOptionList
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
	| alterKeyword userKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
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
	| alterKeyword groupKeyword RoleSpec withKeyword OptAlterRoleOptionList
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
	| alterKeyword groupKeyword RoleSpec AlterRoleOption OptAlterRoleOptionList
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
	| namesKeyword OptEncoding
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
	prepareKeyword Identifier OptPrepTypeClause asKeyword PreparableStmt
		{

		stmt := &ast.PrepareStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-3].span)
		stmt.Params = $3
		stmt.Stmt = $5.(ast.StmtNode)
		$$ = stmt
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

		stmt := &ast.ExecuteStmt{}
		stmt.Name = syntaxIdent(yylex, $2, yyS[yypt-1].span)
		stmt.Args = exprsFromList($3)
		$$ = stmt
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
	truncateKeyword OptTable RelationExprList OptIdentityRestartClause OptDropBehavior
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

		stmt := &ast.LockStmt{}
		stmt.Relations = $3
		stmt.Mode = int($4)
		stmt.Nowait = $5
		$$ = stmt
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
	| vacuumKeyword '(' UtilityOptionList ')' OptVacuumRelationList
		{

		stmt := &ast.VacuumStmt{}
		stmt.Options = $3
		stmt.Relations = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	;

AnalyzeStmt:
	AnalyzeKeyword OptVerbose OptVacuumRelationList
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
	| AnalyzeKeyword '(' UtilityOptionList ')' OptVacuumRelationList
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
	| clusterKeyword OptVerbose RelationNameParts OptClusterIndexSpecification
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($3)
		stmt.Index = indexName($4)
		stmt.Verbose = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| clusterKeyword OptVerbose
		{

		stmt := &ast.ClusterStmt{}
		stmt.Verbose = $2
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	/* backwards compatible syntax from before 8.3 */
	| clusterKeyword OptVerbose Identifier onKeyword RelationNameParts
		{

		stmt := &ast.ClusterStmt{}
		stmt.Table = tableNameFromList($5)
		stmt.Index = indexName($3)
		stmt.Verbose = $2
		$$ = stmt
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

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = reindexObjectName($3)
		stmt.Name = nameFromList($5)
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword OptReindexOptionsClause schemaKeyword OptConcurrently Identifier
		{

		stmt := &ast.ReindexStmt{}
		stmt.ObjectType = "SCHEMA"
		stmt.Name = $5
		stmt.Concurrently = $4
		stmt.Verbose = hasDefElem($2, "verbose")
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| reindexKeyword OptReindexOptionsClause ReindexTargetMultitable OptConcurrently OptReindexObjectName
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
	| commentKeyword onKeyword typeKeyword QualifiedNameParts isKeyword CommentText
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
	| commentKeyword onKeyword domainKeyword QualifiedNameParts isKeyword CommentText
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
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword QualifiedNameParts isKeyword CommentText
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
	| commentKeyword onKeyword constraintKeyword Identifier onKeyword domainKeyword QualifiedNameParts isKeyword CommentText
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
	| commentKeyword onKeyword ObjectTypeNameOnAnyName Identifier onKeyword QualifiedNameParts isKeyword CommentText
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
	| commentKeyword onKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier isKeyword CommentText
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
	| commentKeyword onKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier isKeyword CommentText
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
	securityKeyword labelKeyword OptProvider onKeyword ObjectTypeAnyName QualifiedNameParts isKeyword SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = objectTypeName($5)
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword OptProvider onKeyword columnKeyword QualifiedNameParts isKeyword SConst
		{

		stmt := &ast.SecurityLabelStmt{}
		stmt.Provider = $3
		stmt.ObjectType = "COLUMN"
		stmt.ObjectName = nameListString($6)
		stmt.Label = $8
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| securityKeyword labelKeyword OptProvider onKeyword ObjectTypeName Identifier isKeyword SConst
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
	declareKeyword CursorName OptCursorOptions cursorKeyword OptCursorHoldClause forKeyword SelectStmt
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
	| nextKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "NEXT"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| priorKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "PRIOR"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| firstKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FIRST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| lastKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "LAST"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| absoluteKeyword SignedIconst OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ABSOLUTE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| relativeKeyword SignedIconst OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "RELATIVE"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| SignedIconst OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| allKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "ALL"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword allKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = ast.FETCH_ALL
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| forwardKeyword SignedIconst OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "FORWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = 1
		stmt.Name = $3
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword SignedIconst OptFromOrIn CursorName
		{

		stmt := &ast.FetchCursorStmt{}
		stmt.Direction = "BACKWARD"
		stmt.Count = $2
		stmt.Name = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| backwardKeyword allKeyword OptFromOrIn CursorName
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
	createKeyword serverKeyword Identifier OptForeignServerType OptForeignServerVersion foreignKeyword dataKeyword wrapperKeyword Identifier OptGenericOptionsClause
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
	| createKeyword serverKeyword ifKeyword notKeyword existsKeyword Identifier OptForeignServerType OptForeignServerVersion foreignKeyword dataKeyword wrapperKeyword Identifier OptGenericOptionsClause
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

// CREATE / ALTER / DROP USER MAPPING
CreateUserMappingStmt:
	createKeyword userKeyword mappingKeyword OptIfNotExists forKeyword AuthIdent serverKeyword Identifier OptGenericOptionsClause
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
	dropKeyword userKeyword mappingKeyword OptIfExists forKeyword AuthIdent serverKeyword Identifier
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
	createKeyword tablespaceKeyword Identifier OptTablespaceOwner locationKeyword SConst OptRelOptionsClause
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

		stmt := &ast.DropServerStmt{}
		stmt.Name = firstName($3)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword serverKeyword ifKeyword existsKeyword NameList OptDropBehavior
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

// CREATE EXTENSION / ALTER EXTENSION
CreateExtensionStmt:
	createKeyword extensionKeyword Identifier OptWithKeyword OptCreateExtensionOptionList
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword extensionKeyword ifKeyword notKeyword existsKeyword Identifier OptWithKeyword OptCreateExtensionOptionList
		{

		stmt := &ast.CreateExtensionStmt{}
		stmt.Extname = $6
		stmt.IfNotExists = true
		stmt.Options = $8
		$$ = stmt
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
	alterKeyword extensionKeyword Identifier updateKeyword OptAlterExtensionOptionList
		{

		stmt := &ast.AlterExtensionStmt{}
		stmt.Extname = $3
		stmt.Options = $5
		$$ = stmt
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
	| alterKeyword extensionKeyword Identifier AddDrop ObjectTypeAnyName QualifiedNameParts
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
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier
		{

		stmt := &ast.AlterExtensionContentsStmt{}
		stmt.Extname = $3
		stmt.Action = int($4)
		stmt.Objtype = "OBJECT"
		stmt.Object = prependList(&ast.String{Str: $9}, $7)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword extensionKeyword Identifier AddDrop operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier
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

// CREATE POLICY / ALTER POLICY
CreatePolicyStmt:
	createKeyword policyKeyword Identifier onKeyword RelationNameParts OptRowSecurityMode OptRowSecurityCommand OptRowSecurityRolesDefaultPublic OptRowSecurityUsingClause OptRowSecurityWithCheckClause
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
	alterKeyword policyKeyword Identifier onKeyword RelationNameParts OptRowSecurityRoles OptRowSecurityUsingClause OptRowSecurityWithCheckClause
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

		/* Default is PUBLIC */
		role := &ast.RoleSpec{}
		role.Roletype = int(ast.ROLESPEC_PUBLIC)
		role.Location = -1
		$$ = makeList(role)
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
		if $2 == "permissive" {
			$$ = true
		} else if $2 == "restrictive" {
			$$ = false
		} else {
			yylex.Error("only PERMISSIVE or RESTRICTIVE policies are supported")
			$$ = true
		}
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

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $4
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword allKeyword tablesKeyword OptDefinition
		{

		stmt := &ast.CreatePublicationStmt{}
		stmt.Pubname = $3
		stmt.Options = $7
		stmt.ForAllTables = true
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| createKeyword publicationKeyword Identifier forKeyword PubObjList OptDefinition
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
	| TableName OptParenthesizedColumnList OptParenthesizedWhereClause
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
	| alterKeyword subscriptionKeyword Identifier refreshKeyword publicationKeyword OptDefinition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_REFRESH
		stmt.Subname = $3
		stmt.Options = $6
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier addKeyword publicationKeyword NameList OptDefinition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_ADD_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier dropKeyword publicationKeyword NameList OptDefinition
		{

		stmt := &ast.AlterSubscriptionStmt{}
		stmt.Kind = ast.ALTER_SUBSCRIPTION_DROP_PUBLICATION
		stmt.Subname = $3
		stmt.Publication = $6
		stmt.Options = $7
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword subscriptionKeyword Identifier setKeyword publicationKeyword NameList OptDefinition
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
	dropKeyword subscriptionKeyword Identifier OptDropBehavior
		{

		stmt := &ast.DropSubscriptionStmt{}
		stmt.Subname = $3
		stmt.MissingOk = false
		stmt.Behavior = ast.DropBehavior($4)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword subscriptionKeyword ifKeyword existsKeyword Identifier OptDropBehavior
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
	alterKeyword functionKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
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
	| alterKeyword procedureKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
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
	| alterKeyword routineKeyword FunctionWithArgTypes OptNo dependsKeyword onKeyword extensionKeyword Identifier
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
	| alterKeyword triggerKeyword Identifier onKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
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
	| alterKeyword materializedKeyword viewKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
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
	| alterKeyword indexKeyword RelationNameParts OptNo dependsKeyword onKeyword extensionKeyword Identifier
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

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_AGGREGATE
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword collationKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_COLLATION
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword conversionKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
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
	| alterKeyword domainKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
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
	| alterKeyword OptProcedural languageKeyword Identifier ownerKeyword toKeyword RoleSpec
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
	| alterKeyword operatorKeyword classKeyword QualifiedNameParts usingKeyword Identifier ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_OPCLASS
		stmt.Object = prependList(&ast.String{Str: $6}, $4)
		stmt.Newowner = $9.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword operatorKeyword familyKeyword QualifiedNameParts usingKeyword Identifier ownerKeyword toKeyword RoleSpec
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
	| alterKeyword typeKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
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
	| alterKeyword statisticsKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_STATISTIC_EXT
		stmt.Object = $3
		stmt.Newowner = $6.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword dictionaryKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
		{

		stmt := &ast.AlterOwnerStmt{}
		stmt.ObjectType = ast.OBJECT_TSDICTIONARY
		stmt.Object = $5
		stmt.Newowner = $8.(*ast.RoleSpec)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| alterKeyword textKeyword searchKeyword configurationKeyword QualifiedNameParts ownerKeyword toKeyword RoleSpec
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
	alterKeyword defaultKeyword privilegesKeyword OptDefACLOptionList DefACLAction
		{

		stmt := &ast.AlterDefaultPrivilegesStmt{}
		stmt.Options = $4
		stmt.Action = $5.(*ast.GrantStmt)
		$$ = stmt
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
	grantKeyword Privileges onKeyword DefaclPrivilegeTarget toKeyword GranteeList OptWithGrantOption OptGrantedBy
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
	| revokeKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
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
	| revokeKeyword grantKeyword optionKeyword forKeyword Privileges onKeyword DefaclPrivilegeTarget fromKeyword GranteeList OptGrantedBy OptDropBehavior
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

// DROP OWNED BY / REASSIGN OWNED BY
DropOwnedStmt:
	dropKeyword ownedKeyword byKeyword RoleList OptDropBehavior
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

// REFRESH MATERIALIZED VIEW
RefreshMatViewStmt:
	refreshKeyword materializedKeyword viewKeyword OptConcurrently RelationNameParts OptWithData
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

// Keyword categories
// These lists must match the keyword definitions in keywords.go
// CREATE / ALTER / DROP RESOURCE GROUP
ResourceGroupStmt:
	createKeyword resourceKeyword groupKeyword Identifier ResourceGroupType OptResourceGroupOptionList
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
	| alterKeyword resourceKeyword groupKeyword Identifier OptResourceGroupOptionList
		{

		stmt := &ast.AlterResourceGroupStmt{}
		stmt.Name = $4
		stmt.VCPU = resourceGroupVCPU($5)
		stmt.ThreadPriority = resourceGroupThreadPriority($5, yylex)
		stmt.State = resourceGroupState($5)
		$$ = stmt
		setSyntaxSpan(yyVAL.node, yyVAL.span)
		}
	| dropKeyword resourceKeyword groupKeyword Identifier OptForce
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
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
		$$ = makeList(makeRangeVar($1))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
		}
	| RelationNameList ',' RelationNameParts
		{
		$$ = appendList($1, makeRangeVar($3))
		setSyntaxSpan(yyVAL.nodeList, yyVAL.span)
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
