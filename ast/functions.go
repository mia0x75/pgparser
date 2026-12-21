package ast

import (
	"fmt"
	"io"
	"strings"

	pkast "github.com/mia0x75/parserkit/ast"

	"github.com/mia0x75/pgparser/errors"
	"github.com/mia0x75/pgparser/format"
)

var (
	_ FuncNode = &AggregateFuncExpr{}
	_ FuncNode = &FuncCallExpr{}
	_ FuncNode = &FuncCastExpr{}
	_ FuncNode = &WindowFuncExpr{}
)

// Scalar function names include compatibility entries, not a PostgreSQL support list.
const (
	LogicAnd   = "and"
	Cast       = "cast"
	LeftShift  = "leftshift"
	RightShift = "rightshift"
	LogicOr    = "or"
	GE         = "ge"
	LE         = "le"
	EQ         = "eq"
	NE         = "ne"
	LT         = "lt"
	GT         = "gt"
	Plus       = "plus"
	Minus      = "minus"
	And        = "bitand"
	Or         = "bitor"
	Mod        = "mod"
	Xor        = "bitxor"
	Div        = "div"
	Mul        = "mul"
	BitNeg     = "bitneg"
	IntDiv     = "intdiv"
	LogicXor   = "xor"
	NullEQ     = "nulleq"
	In         = "in"
	Like       = "like"
	Case       = "case"
	Regexp     = "regexp"
	IsNull     = "isnull"
	IsTruth    = "istrue"  // Avoid name conflict with IsTrue in github/mia0x75/check.
	IsFalsity  = "isfalse" // Avoid name conflict with IsFalse in github/mia0x75/check.
	SetVar     = "setvar"
	Values     = "values"

	// common functions

	// math functions
	Abs      = "abs"
	Ceiling  = "ceiling"
	Log      = "log"
	Round    = "round"
	Sign     = "sign"
	Truncate = "truncate"

	// time functions
	AddDate       = "adddate"
	CurrentTime   = "current_time"
	Date          = "date"
	DateFormat    = "date_format"
	DateDiff      = "datediff"
	Day           = "day"
	Extract       = "extract"
	Hour          = "hour"
	MicroSecond   = "microsecond"
	Minute        = "minute"
	Month         = "month"
	Now           = "now"
	Second        = "second"
	Time          = "time"
	TimeFormat    = "time_format"
	Timestamp     = "timestamp"
	TimestampDiff = "timestampdiff"
	Week          = "week"
	Weekday       = "weekday"
	Year          = "year"
	YearWeek      = "yearweek"

	// string functions
	ASCII    = "ascii"
	Convert  = "convert"
	Elt      = "elt"
	Field    = "field"
	Format   = "format"
	Left     = "left"
	Length   = "length"
	Lower    = "lower"
	Position = "position"
	Quote    = "quote"
	Repeat   = "repeat"
	Replace  = "replace"
	Right    = "right"
	Trim     = "trim"
	Hex      = "hex"

	// information functions
	Charset      = "charset"
	Collation    = "collation"
	ConnectionID = "connection_id"
	CurrentUser  = "current_user"
	Database     = "database"
	Schema       = "schema"
	User         = "user"
	Version      = "version"

	// control functions
	If = "if"

	// miscellaneous functions
	Sleep = "sleep"
	UUID  = "uuid"
	// Compatibility names do not imply lock execution by this syntax-only AST.

	// encryption and compression functions
	Decode = "decode"

	// json functions
	JSONExtract  = "json_extract"
	JSONContains = "json_contains"
)

// FuncCallExpr is for function expression.
type FuncCallExpr struct {
	pkast.BaseCallExpr
	Variadic bool `json:",omitempty"`
	// SQLSyntax distinguishes SQL constructs from explicit pg_catalog calls.
	SQLSyntax bool `json:",omitempty"`
	ForOnly   bool `json:",omitempty"`
	Similar   bool `json:",omitempty"`
	// KeywordForm marks the grammar's EXTRACT(unit FROM expr) spelling.
	KeywordForm bool
	// Filter is the optional FILTER (WHERE expr) clause.
	Filter ExprNode
	// WithinGroup is the optional WITHIN GROUP (ORDER BY ...) clause.
	WithinGroup *OrderByClause
	// Star is true when the call is written as `count(*)`.
	Star     bool
	Distinct bool
	OrderBy  *OrderByClause
}

func (n *FuncCallExpr) CallExprCore() *pkast.BaseCallExpr {
	if n == nil {
		return nil
	}
	return &n.BaseCallExpr
}

var _ pkast.CallExprNode = (*FuncCallExpr)(nil)

func (*FuncCallExpr) functionExpression() {}

// mustQuoteFuncNames are the parser keywords that cannot be written as a bare
// function name: SELECT "<kw>"(1, 2) parses but SELECT <KW>(1, 2) does not, so
// if such a word appears as a function-name part it must stay quoted, or the
// restored SQL would read it back as the keyword.
// shortcut: the table is maintained by hand; regenerate it if keyword categories change.
var mustQuoteFuncNames = map[string]struct{}{
	"analyse":           {},
	"analyze":           {},
	"and":               {},
	"any":               {},
	"array":             {},
	"as":                {},
	"asc":               {},
	"asymmetric":        {},
	"between":           {},
	"bigint":            {},
	"bit":               {},
	"boolean":           {},
	"both":              {},
	"case":              {},
	"cast":              {},
	"char":              {},
	"character":         {},
	"check":             {},
	"collate":           {},
	"column":            {},
	"constraint":        {},
	"create":            {},
	"current_catalog":   {},
	"current_date":      {},
	"current_role":      {},
	"current_time":      {},
	"current_timestamp": {},
	"current_user":      {},
	"dec":               {},
	"decimal":           {},
	"default":           {},
	"deferrable":        {},
	"desc":              {},
	"do":                {},
	"else":              {},
	"end":               {},
	"except":            {},
	"extract":           {},
	"exists":            {},
	"false":             {},
	"fetch":             {},
	"float":             {},
	"for":               {},
	"foreign":           {},
	"from":              {},
	"grant":             {},
	"group":             {},
	"in":                {},
	"initially":         {},
	"inout":             {},
	"int":               {},
	"integer":           {},
	"intersect":         {},
	"interval":          {},
	"into":              {},
	"json":              {},
	"json_arrayagg":     {},
	"json_objectagg":    {},
	"json_scalar":       {},
	"json_serialize":    {},
	"json_table":        {},
	"lateral":           {},
	"leading":           {},
	"localtime":         {},
	"localtimestamp":    {},
	"merge_action":      {},
	"national":          {},
	"nchar":             {},
	"none":              {},
	"normalize":         {},
	"null":              {},
	"numeric":           {},
	"on":                {},
	"only":              {},
	"operator":          {},
	"or":                {},
	"order":             {},
	"out":               {},
	"placing":           {},
	"position":          {},
	"precision":         {},
	"primary":           {},
	"real":              {},
	"references":        {},
	"returning":         {},
	"select":            {},
	"session_user":      {},
	"setof":             {},
	"smallint":          {},
	"some":              {},
	"symmetric":         {},
	"system_user":       {},
	"table":             {},
	"then":              {},
	"time":              {},
	"timestamp":         {},
	"to":                {},
	"trailing":          {},
	"treat":             {},
	"true":              {},
	"trim":              {},
	"union":             {},
	"unique":            {},
	"user":              {},
	"using":             {},
	"values":            {},
	"varchar":           {},
	"variadic":          {},
	"when":              {},
	"window":            {},
	"with":              {},
	"xmlattributes":     {},
	"xmlelement":        {},
	"xmlexists":         {},
	"xmlnamespaces":     {},
	"xmlparse":          {},
	"xmlpi":             {},
	"xmlroot":           {},
	"xmlserialize":      {},
	"xmltable":          {},
}

// writeFuncName restores a dotted function name, quoting each part so that
// quoting, case and reserved words survive identifier folding. A single
// lowercase part that is not a keyword needing quotes is written as a keyword
// for readability; every other part is quoted.
func writeFuncName(ctx *format.RestoreCtx, parts []string, dotted string) {
	if len(parts) == 0 {
		if dotted == "" {
			return
		}
		parts = strings.Split(dotted, ".")
	}
	if len(parts) == 1 && !NeedsQuotedFuncName(parts[0]) {
		ctx.WriteKeyword(parts[0])
		return
	}
	writeNameParts(ctx, parts)
}

func qualifiedNameParts(name QualifiedName) []string {
	parts := make([]string, 0, len(name.Parts))
	for _, part := range name.Parts {
		parts = append(parts, part.Name)
	}
	return parts
}

// NeedsQuotedFuncName reports whether a function-name part must be quoted on
// restore. A simple lowercase word that can be read back as a bare function name
// may stay unquoted; everything else (mixed case, spaces, reserved words) must
// be quoted or folding would change the name or make the call unparseable.
func NeedsQuotedFuncName(part string) bool {
	if !simpleLowerIdent(part) {
		return true
	}
	_, reserved := mustQuoteFuncNames[part]
	return reserved
}

// simpleLowerIdent reports whether s is a bare lowercase identifier that is safe
// to fold.
func simpleLowerIdent(s string) bool {
	if s == "" || (s[0] != '_' && (s[0] < 'a' || s[0] > 'z')) {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		isLower := c >= 'a' && c <= 'z'
		isDigit := c >= '0' && c <= '9'
		if !isLower && !isDigit && c != '_' {
			return false
		}
	}
	return true
}

// Restore implements Node interface.
func (n *FuncCallExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	if n.SQLSyntax {
		return n.restoreSQLSyntax(ctx)
	}
	keywordForm := n.KeywordForm && len(n.Args) == 2
	if keywordForm {
		_, keywordForm = n.Args[0].(ValueExpr)
	}
	if keywordForm {
		// The grammar's EXTRACT(unit FROM expr) spelling must stay bare.
		ctx.WriteKeyword("EXTRACT")
	} else if err := restoreFunctionName(ctx, n.Name); err != nil {
		return err
	}
	ctx.WritePlain("(")
	if n.Distinct {
		ctx.WriteKeyword("DISTINCT ")
	}
	switch {
	case keywordForm:
		if err := n.restoreKeywordForm(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore FuncCallExpr")
		}
	case n.Star:
		ctx.WritePlain("*")
	default:
		for i, argv := range n.Args {
			if i != 0 {
				ctx.WritePlain(", ")
			}
			if n.Variadic && i == len(n.Args)-1 {
				ctx.WriteKeyword("VARIADIC ")
			}
			if err := argv.Restore(ctx); err != nil {
				return errors.Annotatef(err, "An error occurred while restore FuncCallExpr.Args %d", i)
			}
		}
	}
	if n.OrderBy != nil {
		ctx.WritePlain(" ")
		if err := n.OrderBy.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	if n.WithinGroup != nil {
		ctx.WriteKeyword(" WITHIN GROUP (")
		if err := n.WithinGroup.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	if n.Filter != nil {
		ctx.WriteKeyword(" FILTER (WHERE ")
		if err := n.Filter.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

func (n *FuncCallExpr) restoreSQLSyntax(ctx *format.RestoreCtx) error {
	args := n.Args
	name := qualifiedNameString(n.Name)
	for _, arg := range args {
		if !nodePresent(arg) {
			return errors.New("missing SQL function argument")
		}
	}
	var prefix, suffix string
	var separators []string
	switch name {
	case "pg_catalog.position":
		if len(args) == 2 {
			args = []ExprNode{args[1], args[0]}
		}
		prefix, separators, suffix = "POSITION(", []string{" IN "}, ")"
	case "pg_catalog.substring":
		prefix, suffix = "SUBSTRING(", ")"
		switch {
		case n.ForOnly:
			separators = []string{" FOR "}
		case n.Similar:
			separators = []string{" SIMILAR ", " ESCAPE "}
		case len(args) == 3:
			separators = []string{" FROM ", " FOR "}
		default:
			separators = []string{" FROM "}
		}
	case "pg_catalog.overlay":
		prefix, separators, suffix = "OVERLAY(", []string{" PLACING ", " FROM "}, ")"
		if len(args) == 4 {
			separators = append(separators, " FOR ")
		}
	case "pg_catalog.ltrim", "pg_catalog.rtrim", "pg_catalog.btrim":
		if len(args) == 0 {
			return errors.New("TRIM requires an argument")
		}
		ctx.WriteKeyword("TRIM(")
		switch name {
		case "pg_catalog.ltrim":
			ctx.WriteKeyword("LEADING ")
		case "pg_catalog.rtrim":
			ctx.WriteKeyword("TRAILING ")
		}
		if len(args) == 2 {
			if err := args[1].Restore(ctx); err != nil {
				return err
			}
			ctx.WritePlain(" ")
			args = args[:1]
		}
		ctx.WriteKeyword("FROM ")
		if err := restoreExprList(ctx, args); err != nil {
			return err
		}
		ctx.WritePlain(")")
		return ctx.Err()
	case "pg_catalog.timezone":
		if len(args) == 2 {
			args = []ExprNode{args[1], args[0]}
			separators = []string{" AT TIME ZONE "}
		} else {
			suffix = " AT LOCAL"
		}
	case "overlaps":
		prefix, separators, suffix = "(", []string{", ", ") OVERLAPS (", ", "}, ")"
	case "pg_catalog.is_normalized":
		suffix = " IS NORMALIZED"
		if len(args) == 2 {
			form, ok := args[1].(ValueExpr)
			if !ok {
				return errors.New("invalid normalization form")
			}
			switch form.GetString() {
			case "NFC", "NFD", "NFKC", "NFKD":
				suffix = " IS " + form.GetString() + " NORMALIZED"
			default:
				return errors.New("invalid normalization form")
			}
			args = args[:1]
		}
	default:
		return errors.New("unknown SQL function syntax")
	}
	if len(args) != len(separators)+1 {
		return errors.New("invalid SQL function arity")
	}
	ctx.WriteKeyword(prefix)
	for i, arg := range args {
		if i > 0 {
			ctx.WriteKeyword(separators[i-1])
		}
		if err := arg.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WriteKeyword(suffix)
	return ctx.Err()
}

// restoreKeywordForm writes EXTRACT(unit FROM expr) in its SQL form.
func (n *FuncCallExpr) restoreKeywordForm(ctx *format.RestoreCtx) error {
	ctx.WriteKeyword(n.Args[0].(ValueExpr).GetString())
	ctx.WriteKeyword(" FROM ")
	return n.Args[1].Restore(ctx)
}

// Format the ExprNode into a Writer.
func (n *FuncCallExpr) Format(w io.Writer) {
	_, _ = fmt.Fprintf(w, "%s(", qualifiedNameString(n.Name))
	if n.Star {
		_, _ = fmt.Fprint(w, "*")
	} else {
		for i, arg := range n.Args {
			FormatExpr(arg, w)
			if i != len(n.Args)-1 {
				_, _ = fmt.Fprint(w, ", ")
			}
		}
	}
	_, _ = fmt.Fprint(w, ")")
}

// Accept implements Node interface.
func (n *FuncCallExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*FuncCallExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*FuncCallExpr)
	if n.OrderBy != nil {
		node, ok := n.OrderBy.Accept(v)
		if !ok {
			return n, false
		}
		n.OrderBy = node.(*OrderByClause)
	}
	for i, val := range n.Args {
		node, ok := val.Accept(v)
		if !ok {
			return n, false
		}
		n.Args[i] = node.(ExprNode)
	}
	if n.Filter != nil {
		node, ok := n.Filter.Accept(v)
		if !ok {
			return n, false
		}
		n.Filter = node.(ExprNode)
	}
	if n.WithinGroup != nil {
		node, ok := n.WithinGroup.Accept(v)
		if !ok {
			return n, false
		}
		n.WithinGroup = node.(*OrderByClause)
	}
	return v.Leave(n)
}

// CastFunctionType is the type for cast function.
type CastFunctionType int

// CastFunction types
const (
	CastFunction CastFunctionType = iota + 1
	CastConvertFunction
	CastBinaryOperator
)

// FuncCastExpr retains CAST, CONVERT and BINARY forms for compatibility.
type FuncCastExpr struct {
	funcNode
	TypedLiteral bool `json:",omitempty"`
	// Expr is the expression to be converted.
	Expr ExprNode
	// Tp is the conversion type.
	Tp TypeNode
	// FunctionType is either Cast, Convert or Binary.
	FunctionType CastFunctionType
	// Collate is the optional collation of a PostgreSQL cast.
	Collate      string
	CollateParts []string `json:",omitempty"`
}

// Restore implements Node interface.
func (n *FuncCastExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	switch n.FunctionType {
	case CastFunction:
		if n.TypedLiteral && ctx.Flags&compactJSONPaths != 0 && n.Collate == "" {
			tp, ok := n.Tp.(*SyntaxTypeName)
			lit, literal := n.Expr.(*LiteralExpr)
			if ok && tp != nil && literal && lit != nil && lit.Kind == pkast.LiteralString && len(tp.Name.Parts) == 1 && compactIdent(ctx, tp.Name.Parts[0]) {
				ctx.WritePlain(tp.Name.Parts[0].Name)
				return lit.Restore(ctx)
			}
		}
		// CHAR 'x' does not carry the implicit length of CAST('x' AS CHAR).
		if tp, ok := n.Tp.(*SyntaxTypeName); ok && tp != nil && n.TypedLiteral && tp.typeKeyword(ctx) == "CHAR" && len(tp.Modifiers) == 0 {
			ctx.WriteKeyword("CHAR ")
			return n.Expr.Restore(ctx)
		}
		ctx.WriteKeyword("CAST")
		ctx.WritePlain("(")
		if err := n.Expr.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore FuncCastExpr.Expr")
		}
		ctx.WriteKeyword(" AS ")
		if !nodePresent(n.Tp) || n.Tp.TypeCore() == nil {
			return errors.New("cast has an invalid type")
		}
		if err := n.Tp.Restore(ctx); err != nil {
			return err
		}
		if n.Collate != "" {
			ctx.WriteKeyword(" COLLATE ")
			if len(n.CollateParts) > 1 && strings.Join(n.CollateParts, ".") == n.Collate {
				for i, part := range n.CollateParts {
					if i > 0 {
						ctx.WritePlain(".")
					}
					ctx.WriteName(part)
				}
			} else {
				ctx.WriteName(n.Collate)
			}
		}
		ctx.WritePlain(")")
	case CastConvertFunction:
		ctx.WriteKeyword("CONVERT")
		ctx.WritePlain("(")
		if err := n.Expr.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore FuncCastExpr.Expr")
		}
		ctx.WritePlain(", ")
		if !nodePresent(n.Tp) || n.Tp.TypeCore() == nil {
			return errors.New("cast has an invalid type")
		}
		if err := n.Tp.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	case CastBinaryOperator:
		ctx.WriteKeyword("BINARY ")
		if err := n.Expr.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore FuncCastExpr.Expr")
		}
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *FuncCastExpr) Format(w io.Writer) {
	switch n.FunctionType {
	case CastFunction:
		_, _ = fmt.Fprint(w, "CAST(")
		FormatExpr(n.Expr, w)
		_, _ = fmt.Fprint(w, " AS ")
		if nodePresent(n.Tp) {
			_ = n.Tp.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, w))
		}
		_, _ = fmt.Fprint(w, ")")
	case CastConvertFunction:
		_, _ = fmt.Fprint(w, "CONVERT(")
		FormatExpr(n.Expr, w)
		_, _ = fmt.Fprint(w, ", ")
		if nodePresent(n.Tp) {
			_ = n.Tp.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, w))
		}
		_, _ = fmt.Fprint(w, ")")
	case CastBinaryOperator:
		_, _ = fmt.Fprint(w, "BINARY ")
		FormatExpr(n.Expr, w)
	}
}

// Accept implements Node Accept interface.
func (n *FuncCastExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*FuncCastExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*FuncCastExpr)
	if !nodePresent(n.Expr) {
		return n, false
	}
	node, ok := n.Expr.Accept(v)
	if !ok {
		return n, false
	}
	expr, ok := node.(ExprNode)
	if !ok || !nodePresent(expr) {
		return n, false
	}
	n.Expr = expr
	if n.Tp != nil {
		tp, ok := acceptTypeNode(v, n.Tp)
		if !ok {
			return n, false
		}
		n.Tp = tp
	}
	return v.Leave(n)
}

// TrimDirectionType is the type for trim direction.
type TrimDirectionType int

const (
	// TrimBothDefault trims from both direction by default.
	TrimBothDefault TrimDirectionType = iota
	// TrimBoth trims from both direction with explicit notation.
	TrimBoth
	// TrimLeading trims from left.
	TrimLeading
	// TrimTrailing trims from right.
	TrimTrailing
)

// DateArithType is type for DateArith type.
type DateArithType byte

const (
	// DateArithAdd is to run adddate or date_add function option.
	DateArithAdd DateArithType = iota + 1
	// DateArithSub is to run subdate or date_sub function option.
	DateArithSub
)

const (
	// AggFuncCount is the name of Count function.
	AggFuncCount = "count"
	// AggFuncSum is the name of Sum function.
	AggFuncSum = "sum"
	// AggFuncAvg is the name of Avg function.
	AggFuncAvg = "avg"
	// AggFuncFirstRow is the name of FirstRowColumn function.
	AggFuncFirstRow = "firstrow"
	// AggFuncMax is the name of max function.
	AggFuncMax = "max"
	// AggFuncMin is the name of min function.
	AggFuncMin = "min"
	// AggFuncGroupConcat is the name of group_concat function.
	AggFuncGroupConcat = "group_concat"
	// AggFuncBitOr is the name of bit_or function.
	AggFuncBitOr = "bit_or"
	// AggFuncBitXor is the name of bit_xor function.
	AggFuncBitXor = "bit_xor"
	// AggFuncBitAnd is the name of bit_and function.
	AggFuncBitAnd = "bit_and"
	// AggFuncVarPop is the name of var_pop function
	AggFuncVarPop = "var_pop"
	// AggFuncVarSamp is the name of var_samp function
	AggFuncVarSamp = "var_samp"
	// AggFuncStddevPop is the name of stddev_pop function
	AggFuncStddevPop = "stddev_pop"
	// AggFuncStddevSamp is the name of stddev_samp function
	AggFuncStddevSamp = "stddev_samp"
)

// AggregateFuncExpr represents aggregate function expression.
type AggregateFuncExpr struct {
	pkast.BaseCallExpr
	Variadic bool `json:",omitempty"`
	// Distinct is true, function hence only aggregate distinct values.
	// For example, column c1 values are "1", "2", "2",  "sum(c1)" is "5",
	// but "sum(distinct c1)" is "3".
	Distinct bool
	// Filter is the optional FILTER (WHERE expr) clause.
	Filter ExprNode
	// WithinGroup is the optional WITHIN GROUP (ORDER BY ...) clause.
	WithinGroup *OrderByClause
	OrderBy     *OrderByClause
	Star        bool
}

func (*AggregateFuncExpr) functionExpression() {}

func (n *AggregateFuncExpr) CallExprCore() *pkast.BaseCallExpr {
	if n == nil {
		return nil
	}
	return &n.BaseCallExpr
}

var _ pkast.CallExprNode = (*AggregateFuncExpr)(nil)

// Restore implements Node interface.
func (n *AggregateFuncExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	writeFuncName(ctx, qualifiedNameParts(n.Name), qualifiedNameString(n.Name))
	ctx.WritePlain("(")
	if n.Distinct {
		ctx.WriteKeyword("DISTINCT ")
	}
	if n.Star {
		ctx.WritePlain("*")
	}
	for i, argv := range n.Args {
		if i != 0 {
			ctx.WritePlain(", ")
		}
		if n.Variadic && i == len(n.Args)-1 {
			ctx.WriteKeyword("VARIADIC ")
		}
		if err := argv.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore AggregateFuncExpr.Args[%d]", i)
		}
	}
	if n.OrderBy != nil {
		ctx.WritePlain(" ")
		if err := n.OrderBy.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	if n.WithinGroup != nil {
		ctx.WriteKeyword(" WITHIN GROUP (")
		if err := n.WithinGroup.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	if n.Filter != nil {
		ctx.WriteKeyword(" FILTER (WHERE ")
		if err := n.Filter.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	return ctx.Err()
}

// Format the ExprNode into a Writer.
func (n *AggregateFuncExpr) Format(w io.Writer) {
	_, _ = fmt.Fprintf(w, "%s(", qualifiedNameString(n.Name))
	if n.Distinct {
		_, _ = fmt.Fprint(w, "DISTINCT ")
	}
	if n.Star {
		_, _ = fmt.Fprint(w, "*")
	} else {
		for i, arg := range n.Args {
			if i != 0 {
				_, _ = fmt.Fprint(w, ", ")
			}
			FormatExpr(arg, w)
		}
	}
	if n.OrderBy != nil {
		_, _ = fmt.Fprint(w, " ")
		n.OrderBy.Format(w)
	}
	_, _ = fmt.Fprint(w, ")")
	if n.WithinGroup != nil {
		_, _ = fmt.Fprint(w, " WITHIN GROUP (")
		n.WithinGroup.Format(w)
		_, _ = fmt.Fprint(w, ")")
	}
	if n.Filter != nil {
		_, _ = fmt.Fprint(w, " FILTER (WHERE ")
		FormatExpr(n.Filter, w)
		_, _ = fmt.Fprint(w, ")")
	}
}

// Accept implements Node Accept interface.
func (n *AggregateFuncExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*AggregateFuncExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*AggregateFuncExpr)
	if n.OrderBy != nil {
		node, ok := n.OrderBy.Accept(v)
		if !ok {
			return n, false
		}
		n.OrderBy = node.(*OrderByClause)
	}
	for i, val := range n.Args {
		node, ok := val.Accept(v)
		if !ok {
			return n, false
		}
		n.Args[i] = node.(ExprNode)
	}
	if n.Filter != nil {
		node, ok := n.Filter.Accept(v)
		if !ok {
			return n, false
		}
		n.Filter = node.(ExprNode)
	}
	if n.WithinGroup != nil {
		node, ok := n.WithinGroup.Accept(v)
		if !ok {
			return n, false
		}
		n.WithinGroup = node.(*OrderByClause)
	}
	return v.Leave(n)
}

const (
	// WindowFuncRowNumber is the name of row_number function.
	WindowFuncRowNumber = "row_number"
	// WindowFuncRank is the name of rank function.
	WindowFuncRank = "rank"
	// WindowFuncDenseRank is the name of dense_rank function.
	WindowFuncDenseRank = "dense_rank"
	// WindowFuncCumeDist is the name of cume_dist function.
	WindowFuncCumeDist = "cume_dist"
	// WindowFuncPercentRank is the name of percent_rank function.
	WindowFuncPercentRank = "percent_rank"
	// WindowFuncNtile is the name of ntile function.
	WindowFuncNtile = "ntile"
	// WindowFuncLead is the name of lead function.
	WindowFuncLead = "lead"
	// WindowFuncLag is the name of lag function.
	WindowFuncLag = "lag"
	// WindowFuncFirstValue is the name of first_value function.
	WindowFuncFirstValue = "first_value"
	// WindowFuncLastValue is the name of last_value function.
	WindowFuncLastValue = "last_value"
	// WindowFuncNthValue is the name of nth_value function.
	WindowFuncNthValue = "nth_value"
)

// WindowFuncExpr represents window function expression.
type WindowFuncExpr struct {
	pkast.BaseCallExpr
	Variadic bool `json:",omitempty"`
	// Distinct is retained for compatibility; PostgreSQL does not support DISTINCT in window calls.
	Distinct bool
	// IgnoreNull is retained for compatibility; PostgreSQL uses RESPECT NULLS behavior only.
	IgnoreNull bool
	// FromLast is retained for compatibility; PostgreSQL implements nth_value FROM FIRST behavior only.
	FromLast bool
	// Spec is the specification of this window.
	Spec WindowSpec
	// Star is true when the call is written as `count(*)`.
	Star        bool
	Filter      ExprNode
	OrderBy     *OrderByClause
	WithinGroup *OrderByClause
}

func (*WindowFuncExpr) functionExpression() {}

func (n *WindowFuncExpr) CallExprCore() *pkast.BaseCallExpr {
	if n == nil {
		return nil
	}
	return &n.BaseCallExpr
}

var _ pkast.CallExprNode = (*WindowFuncExpr)(nil)

// Restore implements Node interface.
func (n *WindowFuncExpr) Restore(ctx *format.RestoreCtx) error {
	if n == nil {
		return restoreNode(ctx, n)
	}

	writeFuncName(ctx, qualifiedNameParts(n.Name), qualifiedNameString(n.Name))
	ctx.WritePlain("(")
	if n.Star {
		ctx.WritePlain("*")
	}
	for i, v := range n.Args {
		if i != 0 {
			ctx.WritePlain(", ")
		} else if n.Distinct {
			ctx.WriteKeyword("DISTINCT ")
		}
		if n.Variadic && i == len(n.Args)-1 {
			ctx.WriteKeyword("VARIADIC ")
		}
		if err := v.Restore(ctx); err != nil {
			return errors.Annotatef(err, "An error occurred while restore WindowFuncExpr.Args[%d]", i)
		}
	}
	if n.OrderBy != nil {
		ctx.WritePlain(" ")
		if err := n.OrderBy.Restore(ctx); err != nil {
			return err
		}
	}
	ctx.WritePlain(")")
	if n.WithinGroup != nil {
		ctx.WriteKeyword(" WITHIN GROUP (")
		if err := n.WithinGroup.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	if n.Filter != nil {
		ctx.WriteKeyword(" FILTER (WHERE ")
		if err := n.Filter.Restore(ctx); err != nil {
			return err
		}
		ctx.WritePlain(")")
	}
	if n.FromLast {
		ctx.WriteKeyword(" FROM LAST")
	}
	if n.IgnoreNull {
		ctx.WriteKeyword(" IGNORE NULLS")
	}
	ctx.WriteKeyword(" OVER ")
	if err := n.Spec.Restore(ctx); err != nil {
		return errors.Annotate(err, "An error occurred while restore WindowFuncExpr.Spec")
	}

	return ctx.Err()
}

// Format formats the window function expression into a Writer.
func (n *WindowFuncExpr) Format(w io.Writer) {
	_, _ = fmt.Fprintf(w, "%s(", qualifiedNameString(n.Name))
	if n.Distinct {
		_, _ = fmt.Fprint(w, "DISTINCT ")
	}
	for i, arg := range n.Args {
		if i != 0 {
			_, _ = fmt.Fprint(w, ", ")
		}
		FormatExpr(arg, w)
	}
	_, _ = fmt.Fprint(w, ")")
	if n.Filter != nil {
		_, _ = fmt.Fprint(w, " FILTER (WHERE ")
		FormatExpr(n.Filter, w)
		_, _ = fmt.Fprint(w, ")")
	}
	if n.WithinGroup != nil {
		_, _ = fmt.Fprint(w, " WITHIN GROUP (")
		n.WithinGroup.Format(w)
		_, _ = fmt.Fprint(w, ")")
	}
	if n.IgnoreNull {
		_, _ = fmt.Fprint(w, " IGNORE NULLS")
	}
	_, _ = fmt.Fprint(w, " OVER ")
	if n.Spec != (WindowSpec{}) {
		n.Spec.Format(w)
	}
}

// Accept implements Node Accept interface.
func (n *WindowFuncExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}

	newNode, skipChildren := v.Enter(n)

	enteredNode, enteredOK := newNode.(*WindowFuncExpr)
	if !enteredOK || enteredNode == nil {
		return newNode, false
	}
	if skipChildren {
		return v.Leave(enteredNode)
	}
	n = newNode.(*WindowFuncExpr)
	if n.Filter != nil {
		node, ok := n.Filter.Accept(v)
		if !ok {
			return n, false
		}
		n.Filter = node.(ExprNode)
	}
	if n.OrderBy != nil {
		node, ok := n.OrderBy.Accept(v)
		if !ok {
			return n, false
		}
		n.OrderBy = node.(*OrderByClause)
	}
	if n.WithinGroup != nil {
		node, ok := n.WithinGroup.Accept(v)
		if !ok {
			return n, false
		}
		n.WithinGroup = node.(*OrderByClause)
	}
	for i, val := range n.Args {
		node, ok := val.Accept(v)
		if !ok {
			return n, false
		}
		n.Args[i] = node.(ExprNode)
	}
	node, ok := n.Spec.Accept(v)
	if !ok {
		return n, false
	}
	spec, ok := node.(*WindowSpec)
	if !ok || spec == nil {
		return n, false
	}
	n.Spec = *spec
	return v.Leave(n)
}
