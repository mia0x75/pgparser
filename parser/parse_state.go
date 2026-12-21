package parser

import (
	"strings"

	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/ast"
)

type parseState struct {
	result []ast.StmtNode
	lexer  scanner
	// RangeVar keeps strings; retain lexical names until final projections.
	rangeVarNames map[*ast.RangeVar]ast.QualifiedName
	// A SELECT's lock clause is parsed after its FROM list has been folded.
	fromListSizes map[*ast.SelectStmt]int
}

func yyGetParser(lex yyLexer) *parseState {
	return lex.(*scanner).parser
}

func setParseResult(lex yyLexer, statements []ast.StmtNode) {
	yyGetParser(lex).result = statements
}

func appendStatement(lex yyLexer, statements []ast.StmtNode, node ast.Node, span loc.Span) []ast.StmtNode {
	if node == nil {
		return statements
	}
	node.SetSpan(span)
	if raw, ok := node.(*ast.RawStmt); ok {
		node = raw.Stmt
	}
	if stmt, ok := node.(ast.StmtNode); ok {
		s := lex.(*scanner)
		stmt.SetText(s.stmtText())
		if s.sawUnknown {
			stmt.Accept(truthSource(s.lexer.input))
			s.sawUnknown = false
		}
		return append(statements, stmt)
	}
	return statements
}

// UNKNOWN shares its legacy flags with other truth tests. Keep the predicate
// source for Restore even when the expression is detached from its statement.
type truthSource string

func (sql truthSource) Enter(n ast.Node) (ast.Node, bool) {
	if expr, ok := n.(*ast.IsTruthExpr); ok {
		span := expr.Span()
		if span.Within(len(sql)) {
			text := string(sql[span.Start:span.End])
			if len(text) >= len("unknown") && strings.EqualFold(text[len(text)-len("unknown"):], "unknown") {
				expr.SetText(text)
			}
		}
	}
	return n, false
}

func (truthSource) Leave(n ast.Node) (ast.Node, bool) { return n, true }
