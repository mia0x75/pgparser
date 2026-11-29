package parser

import (
	"strings"
	"testing"
)

func TestKeywordLookup(t *testing.T) {
	t.Parallel()
	for i := range Keywords {
		expected := &Keywords[i]
		t.Run(expected.Name, func(t *testing.T) {
			for _, spelling := range []string{expected.Name, strings.ToUpper(expected.Name)} {
				if got := LookupKeyword(spelling); got != expected {
					t.Fatalf("LookupKeyword(%q) = %v, want %v", spelling, got, expected)
				}
			}
			if got := lookupLowercaseKeyword(expected.Name); got != expected {
				t.Fatalf("lowercase lookup = %v, want %v", got, expected)
			}
		})
	}
	if LookupKeyword("not_a_postgresql_keyword") != nil {
		t.Fatal("unknown identifier matched a keyword")
	}
}
