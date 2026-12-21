package parser_test

import (
	"testing"

	"github.com/mia0x75/pgparser/parser"
)

func TestLegacyTokenCompatibility(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name string
		got  int
		want int
	}{
		{name: "identifier", got: parser.IDENT, want: 57346},
		{name: "operator", got: parser.Op, want: 57351},
		{name: "delete", got: parser.DELETE_P, want: 57474},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if tc.got != tc.want {
				t.Fatalf("legacy token = %d, want %d", tc.got, tc.want)
			}
		})
	}
	if keyword := parser.LookupKeyword("DELETE"); keyword == nil || keyword.Token != parser.DELETE_P {
		t.Fatal("legacy token no longer matches keyword lookup")
	}
}
