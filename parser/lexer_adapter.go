package parser

import (
	"fmt"
	"strings"

	"github.com/mia0x75/parserkit/diagnostic"
	"github.com/mia0x75/parserkit/loc"

	"github.com/mia0x75/pgparser/postgres"
)

// scanner adapts the PostgreSQL lexer to the goyacc-generated yyLexer
// interface. It also implements the one-token lookahead logic used by
// PostgreSQL's parser to disambiguate NOT, WITH, NULLS, WITHOUT and FORMAT.
type scanner struct {
	lexer        *Lexer
	parser       *parseState
	errs         []error
	stmtStartPos int
	sawUnknown   bool

	haveLookahead    bool
	lookaheadToken   parserToken
	lookaheadTokType int
	lookaheadSpan    loc.Span

	// curSpan is the span of the last token handed to the parser. Token
	// lookahead can scan past it, so errors must use this instead of the
	// lexer's current position.
	curSpan loc.Span
}

func (s *scanner) reset(input string) {
	s.lexer = NewLexer(input)
	s.parser = nil
	s.errs = nil
	s.stmtStartPos = 0
	s.sawUnknown = false
	s.haveLookahead = false
	s.lookaheadToken = parserToken{}
	s.lookaheadTokType = 0
	s.lookaheadSpan = loc.InvalidSpan()
	s.curSpan = loc.InvalidSpan()
}

func (s *scanner) stmtText() string {
	endPos := s.lexer.pos
	if s.haveLookahead && s.lookaheadTokType != ';' && s.lookaheadTokType != 0 {
		// A prefetched token can already belong to the next statement.
		endPos = int(s.lookaheadSpan.Start)
	}
	if s.stmtStartPos >= endPos {
		s.stmtStartPos = endPos
		return ""
	}
	if s.lexer.input[endPos-1] == '\n' {
		endPos--
	}
	if s.stmtStartPos < endPos && s.lexer.input[s.stmtStartPos] == '\n' {
		s.stmtStartPos++
	}
	text := s.lexer.input[s.stmtStartPos:endPos]
	s.stmtStartPos = endPos
	return text
}

func (s *scanner) Lex(lval *yySymType) int {
	var tok parserToken
	var tokType int
	if s.haveLookahead {
		tok = s.lookaheadToken
		tokType = s.lookaheadTokType
		s.haveLookahead = false
		lval.span = s.lookaheadSpan
	} else {
		tok = s.lexer.nextToken()
		tokType = s.mapTokenType(tok)
		lval.span = loc.Span{Start: loc.ByteOffset(s.lexer.start), End: loc.ByteOffset(s.lexer.pos)}
	}
	if s.lexer.Err != nil {
		s.Error(s.lexer.Err.Error())
		s.lexer.Err = nil
		return 0
	}
	if s.needsLookahead(tokType) {
		nextTok := s.lexer.nextToken()
		nextTokType := s.mapTokenType(nextTok)
		s.haveLookahead = true
		s.lookaheadToken = nextTok
		s.lookaheadTokType = nextTokType
		s.lookaheadSpan = loc.Span{Start: loc.ByteOffset(s.lexer.start), End: loc.ByteOffset(s.lexer.pos)}
		tokType = s.applyLookahead(tokType, nextTokType)
	}
	if tokType == unknownKeyword {
		s.sawUnknown = true
	}
	// End of input: PostgreSQL reports the error past the last token. Keep the
	// AST span untouched and only move the diagnostic position.
	if tokType == 0 {
		s.curSpan = loc.Span{Start: loc.ByteOffset(s.lexer.pos), End: loc.ByteOffset(s.lexer.pos)}
		return tokType
	}
	s.curSpan = lval.span
	switch tokType {
	case identifierToken:
		lval.text = tok.Str
	case integerLiteralToken, parameterToken:
		lval.int64Value = tok.Ival
	case floatLiteralToken, stringLiteralToken, bitLiteralToken, hexLiteralToken:
		lval.text = tok.Str
	case operatorToken:
		lval.text = tok.Str
	default:
		if tok.Str != "" {
			lval.text = tok.Str
		}
	}
	return tokType
}

func (s *scanner) needsLookahead(tokType int) bool {
	switch tokType {
	case notKeyword, withKeyword, nullsKeyword, withoutKeyword, formatKeyword:
		return true
	}
	return false
}

func (s *scanner) applyLookahead(curToken, nextToken int) int {
	switch curToken {
	case notKeyword:
		switch nextToken {
		case betweenKeyword, inKeyword, likeKeyword, ilikeKeyword, similarKeyword:
			return notLookaheadToken
		}
	case withKeyword:
		switch nextToken {
		case timeKeyword, ordinalityKeyword:
			return withLookaheadToken
		}
	case nullsKeyword:
		switch nextToken {
		case firstKeyword, lastKeyword, distinctKeyword, notKeyword:
			return nullsLookaheadToken
		}
	case formatKeyword:
		if nextToken == jsonKeyword {
			return formatLookaheadToken
		}
	case withoutKeyword:
		if nextToken == timeKeyword {
			return withoutLookaheadToken
		}
	}
	return curToken
}

func (s *scanner) Error(msg string) {
	line := s.lexer.lineAt(s.lexer.pos)
	near := s.lexer.contextAt(s.lexer.pos)
	// Lexer and grammar-action errors arrive here already worded; keep that
	// wording but add the same position detail as a syntax error.
	span := loc.Span{Start: loc.ByteOffset(s.lexer.start), End: loc.ByteOffset(s.lexer.pos)}
	position := s.lexer.pos
	if strings.HasPrefix(msg, "syntax error") && s.curSpan.Valid() {
		// The parser's current token is authoritative: token lookahead may
		// already have scanned past it.
		span = s.curSpan
		position = int(span.End)
	}
	if !strings.HasPrefix(msg, "syntax error") {
		s.errs = append(s.errs, &ParseError{
			Message:  fmt.Sprintf("%s at line %d near %q", msg, line, near),
			Position: position,
			Span:     span,
		})
		return
	}
	s.errs = append(s.errs, &ParseError{
		Message:  fmt.Sprintf("syntax error at line %d near %q", line, near),
		Position: position,
		Span:     span,
	})
}

// syntaxErrorAt records a grammar-action error at span. Parsing continues, but
// Parse drops the statement because errs is not empty.
func syntaxErrorAt(l yyLexer, msg string, span loc.Span) {
	position := 0
	if span.Valid() {
		position = int(span.Start)
	}
	s := l.(*scanner)
	s.errs = append(s.errs, &ParseError{Message: msg, Position: position, Span: span})
}

// syntaxError records a grammar-action error at the current token.
func syntaxError(l yyLexer, msg string) {
	s := l.(*scanner)
	syntaxErrorAt(l, msg, s.curSpan)
}

func (s *scanner) Errors() []error {
	return s.errs
}

func (s *scanner) mapTokenType(tok parserToken) int {
	if tok.Type == 0 {
		return 0
	}
	if tok.Type > 0 && tok.Type < 256 {
		return tok.Type
	}
	if tok.Type >= nonKeywordTokenBase && tok.Type < nonKeywordTokenBase+100 {
		switch tok.Type - nonKeywordTokenBase {
		case 0:
			return integerLiteralToken
		case 1:
			return floatLiteralToken
		case 2:
			return stringLiteralToken
		case 3:
			return bitLiteralToken
		case 4:
			return hexLiteralToken
		case 5:
			return stringLiteralToken
		case 6:
			return identifierToken
		case 7:
			return identifierToken
		case 8:
			return typeCastToken
		case 9:
			return rangeDotsToken
		case 10:
			return assignmentToken
		case 11:
			return namedArgumentArrowToken
		case 12:
			return lessEqualToken
		case 13:
			return greaterEqualToken
		case 14:
			return notEqualToken
		case 15:
			return parameterToken
		case 16:
			return operatorToken
		}
		return 0
	}
	return tok.Type
}

// ParseError represents a parse error with position information.
type ParseError struct {
	Message  string
	Position int
	Span     loc.Span
}

func (e *ParseError) Error() string {
	return fmt.Sprintf("%s at byte %d", e.Message, e.Position)
}

// Diagnostic returns the parserkit diagnostic with the PG syntax SQLSTATE.
func (e *ParseError) Diagnostic() *diagnostic.Diagnostic {
	if e == nil {
		return nil
	}
	span := e.Span
	if !span.Valid() {
		span = loc.InvalidSpan()
	}
	return postgres.SyntaxDiagnostic(e.Message, span, e)
}
