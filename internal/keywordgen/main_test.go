package main

import (
	"bytes"
	"os"
	"strings"
	"testing"
)

func TestRender(t *testing.T) {
	t.Parallel()
	keywords, compatibility, err := render("DELETE_P\tdeleteKeyword\tdelete\tReservedKeyword\nIDENT\tidentifierToken\t-\t-\n")
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Contains(keywords, []byte(`{"delete", deleteKeyword, ReservedKeyword}`)) {
		t.Fatalf("keyword spelling, token or category changed: %s", keywords)
	}
	if bytes.Contains(keywords, []byte(`{"-"`)) {
		t.Fatal("non-keyword token entered keyword lookup")
	}
	for _, alias := range []string{"DELETE_P = deleteKeyword", "IDENT    = identifierToken"} {
		if !bytes.Contains(compatibility, []byte(alias)) {
			t.Fatalf("missing compatibility alias %q", alias)
		}
	}
}

func TestRenderRejectsInvalidSource(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name   string
		source string
	}{
		{name: "missing columns", source: "DELETE_P deleteKeyword delete"},
		{name: "invalid identifier", source: "DELETE_P delete-Keyword delete ReservedKeyword"},
		{name: "unknown category", source: "DELETE_P deleteKeyword delete UnknownKeyword"},
		{name: "duplicate legacy token", source: "IDENT identifierToken - -\nIDENT otherToken - -"},
		{name: "duplicate token", source: "IDENT identifierToken - -\nOTHER identifierToken - -"},
		{name: "duplicate spelling", source: "DELETE_P deleteKeyword delete ReservedKeyword\nOTHER otherKeyword delete ReservedKeyword"},
		{name: "empty input", source: "# provenance only\n"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if _, _, err := render(tc.source); err == nil {
				t.Fatal("invalid declaration source accepted")
			}
		})
	}
}

func TestGeneratedFilesMatchSource(t *testing.T) {
	t.Parallel()
	keywords, compatibility, err := render(declarations)
	if err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string][]byte{"keywords.go": keywords, "token_compat.go": compatibility} {
		got, err := os.ReadFile("../../parser/" + name)
		if err != nil {
			t.Fatal(err)
		}
		if !bytes.Equal(got, want) {
			t.Fatalf("%s differs from declaration source; run make generate", name)
		}
	}
	if got := strings.Count(string(compatibility), " = "); got != 515 {
		t.Fatalf("compatibility aliases = %d, want 515", got)
	}
}
