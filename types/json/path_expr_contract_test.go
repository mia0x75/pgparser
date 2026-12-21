package json_test

import (
	"testing"

	j "github.com/mia0x75/pgparser/types/json"
)

func contractPaths(t *testing.T, paths ...string) []j.PathExpression {
	t.Helper()
	result := make([]j.PathExpression, 0, len(paths))
	for _, path := range paths {
		p, err := j.ParseJSONPathExpr(path)
		if err != nil {
			t.Fatalf("path %q: %v", path, err)
		}
		result = append(result, p)
	}
	return result
}

func TestJSONPathContract(t *testing.T) {
	t.Parallel()
	v := contractParse(t, `{"*":9,"A":4,"a":[1,2],"a.b":5,"quote\"key":6,"😀":7}`)
	for _, tc := range []struct {
		name, path, want string
		wildcard         bool
	}{
		{"root", "$", `{"*": 9, "A": 4, "a": [1, 2], "a.b": 5, "quote\"key": 6, "😀": 7}`, false},
		{"whitespace", " \t$ . a [ 0 ] \r\n", `1`, false},
		{"quoted dot", `$."a.b"`, `5`, false},
		{"escaped quote", `$."quote\"key"`, `6`, false},
		{"unicode escape", `$."\u0041"`, `4`, false},
		{"surrogate pair", `$."\uD83D\uDE00"`, `7`, false},
		{"wildcard", `$.a[*]`, `[1, 2]`, true},
		{"object wildcard", `$.*`, `[9, 4, [1, 2], 5, 6, 7]`, true},
		{"quoted literal star", `$."*"`, `9`, false},
		{"recursive", `$**.A`, `4`, true},
	} {
		t.Run(tc.name, func(t *testing.T) {
			paths := contractPaths(t, tc.path)
			if got := paths[0].ContainsAnyAsterisk(); got != tc.wildcard {
				t.Fatalf("ContainsAnyAsterisk = %v, want %v", got, tc.wildcard)
			}
			got, found := v.Extract(paths)
			if !found {
				t.Fatal("path did not match")
			}
			contractText(t, got, tc.want)
		})
	}
	for _, path := range []string{"", "bad", "prefix$", "$**", "$[-1]", "$[x]", "$.é", "$..a", `$."\uZZZZ"`, "$.a!", "$.a[b]", `$."\uD800"`, `$."\uDC00"`, `$."\uD800\u0041"`, `$."\u123"`} {
		t.Run(path, func(t *testing.T) {
			if _, err := j.ParseJSONPathExpr(path); err == nil || !j.ErrInvalidJSONPath.Equal(err) {
				t.Fatalf("invalid path error = %v", err)
			}
		})
	}
	modified, err := v.Modify(contractPaths(t, `$."*"`), []j.BinaryJSON{contractParse(t, `8`)}, j.ModifySet)
	if err != nil {
		t.Fatal(err)
	}
	got, found := modified.Extract(contractPaths(t, `$."*"`))
	if !found {
		t.Fatal("modified literal star key disappeared")
	}
	contractText(t, got, `8`)
}
