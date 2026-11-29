package parser_test

import (
	"os"
	"strconv"
	"strings"
	"testing"

	parserpkg "github.com/mia0x75/pgparser/parser"
)

func TestKeywordContract(t *testing.T) {
	t.Parallel()
	data, err := os.ReadFile("testdata/keyword_contract.tsv")
	if err != nil {
		t.Fatal(err)
	}
	count := 0
	for _, line := range strings.Split(string(data), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) != 5 {
			t.Fatalf("invalid frozen keyword row %q", line)
		}
		if fields[2] == "-" {
			continue
		}
		count++
		t.Run(fields[2], func(t *testing.T) {
			category, err := strconv.Atoi(fields[3])
			if err != nil {
				t.Fatal(err)
			}
			token, err := strconv.Atoi(fields[4])
			if err != nil {
				t.Fatal(err)
			}
			for _, spelling := range []string{fields[2], strings.ToUpper(fields[2])} {
				got := parserpkg.LookupKeyword(spelling)
				if got == nil || got.Name != fields[2] || got.Token != token || int(got.Category) != category {
					t.Fatalf("LookupKeyword(%q) = %#v, want token %d/category %d", spelling, got, token, category)
				}
			}
		})
	}
	if count != 494 || len(parserpkg.Keywords) != count {
		t.Fatalf("keyword rows = %d, lookup entries = %d, want 494", count, len(parserpkg.Keywords))
	}
}
