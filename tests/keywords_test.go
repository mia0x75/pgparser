package parser_test

import (
	"strings"
	"testing"

	parserpkg "github.com/mia0x75/pgparser/parser"
)

func TestKeywordLookup(t *testing.T) {
	t.Parallel()
	for i := range parserpkg.Keywords {
		expected := &parserpkg.Keywords[i]
		t.Run(expected.Name, func(t *testing.T) {
			for _, spelling := range []string{expected.Name, strings.ToUpper(expected.Name)} {
				if got := parserpkg.LookupKeyword(spelling); got != expected {
					t.Fatalf("LookupKeyword(%q) = %v, want %v", spelling, got, expected)
				}
			}
			lexer := parserpkg.NewLexer(expected.Name)
			if got := lexer.NextToken(); got.Kind != expected.Token || got.Raw != expected.Name || got.Span.Start != 0 || lexer.Err != nil {
				t.Fatalf("NextToken(%q) = %+v, error=%v, want token %d", expected.Name, got, lexer.Err, expected.Token)
			}
			if got := lexer.NextToken(); got.Kind != 0 {
				t.Fatalf("NextToken after keyword = %+v, want EOF", got)
			}
		})
	}
	if parserpkg.LookupKeyword("not_a_postgresql_keyword") != nil {
		t.Fatal("unknown identifier matched a keyword")
	}
}
