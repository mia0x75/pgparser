package postgres_test

import (
	"errors"
	"testing"

	"github.com/mia0x75/parserkit/diagnostic"
	"github.com/mia0x75/parserkit/loc"
	p "github.com/mia0x75/pgparser/postgres"
)

func TestBaseDiagnostic(t *testing.T) {
	const class p.ErrClass = 987654322
	if _, exists := p.ErrClassToPgCodes[class]; exists {
		t.Fatal("synthetic diagnostic class already registered")
	}
	p.ErrClassToPgCodes[class] = map[p.ErrCode]uint16{1: 1046, 2: 65535}
	t.Cleanup(func() { delete(p.ErrClassToPgCodes, class) })
	cause := errors.New("synthetic cause")
	span := loc.Span{Start: 3, End: 9}
	for _, tt := range []struct {
		name  string
		code  p.ErrCode
		state string
	}{
		{"mapped", 1, "3D000"}, {"missing state", 2, "HY000"}, {"missing code", 3, "HY000"},
	} {
		t.Run(tt.name, func(t *testing.T) {
			got := class.New(tt.code, "synthetic message").Diagnostic(span, cause)
			if got == nil || got.Severity != diagnostic.SeverityError || got.Code != tt.state || got.Message != "synthetic message" || got.Span != span || got.Cause != cause || !errors.Is(got, cause) {
				t.Fatalf("diagnostic = %+v", got)
			}
		})
	}
	syntax := p.SyntaxDiagnostic("synthetic syntax", loc.InvalidSpan(), nil)
	if syntax == nil || syntax.Severity != diagnostic.SeverityError || syntax.Code != "42000" || syntax.Message != "synthetic syntax" || syntax.Span != loc.InvalidSpan() || syntax.Cause != nil {
		t.Fatalf("syntax diagnostic = %+v", syntax)
	}
	unknown := p.ErrClass(987654323).New(1, "unknown class").Diagnostic(span, cause)
	if unknown == nil || unknown.Code != "HY000" || unknown.Cause != cause {
		t.Fatalf("unknown class diagnostic = %+v", unknown)
	}
	var missing *p.Error
	if missing.Diagnostic(span, cause) != nil {
		t.Fatal("nil receiver produced a diagnostic")
	}
}
