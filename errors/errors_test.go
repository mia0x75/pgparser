package errors

import (
	stderrors "errors"
	"fmt"
	"strconv"
	"testing"

	"github.com/mia0x75/parserkit/diagnostic"
	"github.com/mia0x75/parserkit/loc"
)

func TestDiagnosticCarriesDialectCode(t *testing.T) {
	cause := stderrors.New("scanner failure")
	span := loc.Span{Start: 3, End: 7}
	diag := Diagnostic("42000", "syntax error", span, cause)
	if diag.Severity != diagnostic.SeverityError {
		t.Fatalf("severity = %v", diag.Severity)
	}
	if diag.Code != "42000" || diag.Message != "syntax error" || diag.Span != span {
		t.Fatalf("diagnostic = %+v", diag)
	}
	if diag.Error() != "syntax error" {
		t.Fatalf("message was rewritten: %q", diag.Error())
	}
	if !stderrors.Is(diag, cause) {
		t.Fatal("diagnostic lost its cause")
	}
	found, ok := AsDiagnostic(stderrors.Join(diag))
	if !ok || found != diag {
		t.Fatalf("AsDiagnostic = %v, %v", found, ok)
	}
}

func TestWrappersPreserveChains(t *testing.T) {
	root := New("root")
	wrapped := Annotatef(root, "step %d", 1)
	if wrapped.Error() != "step 1: root" {
		t.Fatalf("message = %q", wrapped.Error())
	}
	if Cause(wrapped) != root {
		t.Fatal("Cause did not reach the root")
	}
	if !stderrors.Is(wrapped, root) {
		t.Fatal("wrapping broke errors.Is")
	}
	if Trace(wrapped) != wrapped || AddStack(wrapped) != wrapped {
		t.Fatal("Trace and AddStack must not rewrite the error")
	}
	if ErrorStack(nil) != "" {
		t.Fatal("empty stack expected for nil")
	}
}

func TestOrdinaryErrors(t *testing.T) {
	root := New("root")
	for _, tc := range []struct {
		name string
		err  error
		want string
	}{
		{"new", root, "root"},
		{"formatted", Errorf("item %d: %s %%", 3, "value"), "item 3: value %"},
		{"annotated", Annotate(root, "step"), "step: root"},
		{"formatted_annotation", Annotatef(root, "step %d", 2), "step 2: root"},
		{"empty_annotation", Annotate(root, ""), ": root"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if tc.err.Error() != tc.want || fmt.Sprintf("%s", tc.err) != tc.want ||
				fmt.Sprintf("%v", tc.err) != tc.want || fmt.Sprintf("%q", tc.err) != strconv.Quote(tc.want) {
				t.Fatalf("error text or formatting changed for %q", tc.want)
			}
		})
	}
	plain := Errorf("plain %d", 1)
	if Cause(plain) != plain || Cause(root) != root || Cause(nil) != nil {
		t.Fatal("ordinary root identity changed")
	}
	wrapped := Annotatef(Annotate(root, "inner"), "outer %d", 2)
	if Cause(wrapped) != root || !stderrors.Is(wrapped, root) {
		t.Fatal("annotation lost the root error")
	}
	if Annotate(nil, "step") != nil || Annotatef(nil, "step %d", 1) != nil ||
		Trace(nil) != nil || AddStack(nil) != nil || ErrorStack(nil) != "" {
		t.Fatal("nil input policy changed")
	}
	if Trace(wrapped) != wrapped || AddStack(wrapped) != wrapped || ErrorStack(wrapped) != "outer 2: inner: root" {
		t.Fatal("stack-free diagnostic policy changed")
	}
}

type legacyError struct{ cause error }

func (e *legacyError) Error() string { return "legacy" }
func (e *legacyError) Cause() error  { return e.cause }

type dualProtocolError struct{ standard, legacy error }

func (e *dualProtocolError) Error() string { return "dual" }
func (e *dualProtocolError) Unwrap() error { return e.standard }
func (e *dualProtocolError) Cause() error  { return e.legacy }

func TestCauseProtocols(t *testing.T) {
	root := stderrors.New("root")
	other := stderrors.New("other")
	joined := stderrors.Join(root, other)
	nilStandard := &dualProtocolError{legacy: other}
	nilLegacy := &legacyError{}
	for _, tc := range []struct {
		name string
		err  error
		want error
	}{
		{"nil", nil, nil},
		{"root", root, root},
		{"standard", fmt.Errorf("standard: %w", root), root},
		{"legacy", &legacyError{root}, root},
		{"mixed", &legacyError{fmt.Errorf("standard: %w", &legacyError{root})}, root},
		{"standard_precedence", &dualProtocolError{root, other}, root},
		{"nil_standard_precedence", nilStandard, nilStandard},
		{"nil_legacy", nilLegacy, nilLegacy},
		{"joined", joined, joined},
		{"wrapped_joined", Annotate(fmt.Errorf("standard: %w", joined), "step"), joined},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := Cause(tc.err); got != tc.want {
				t.Fatalf("Cause() = %v (%T), want %v (%T)", got, got, tc.want, tc.want)
			}
		})
	}
}

type typedError struct{ message string }

func (e *typedError) Error() string { return e.message }

func TestErrorfWraps(t *testing.T) {
	root := &typedError{"typed root"}
	other := stderrors.New("other")
	t.Run("single", func(t *testing.T) {
		err := Errorf("step %d: %w", 2, root)
		var found *typedError
		if err.Error() != "step 2: typed root" || !stderrors.Is(err, root) ||
			!stderrors.As(err, &found) || found != root || Cause(err) != root {
			t.Fatalf("Errorf lost single wrapped error: %v", err)
		}
	})
	t.Run("multiple", func(t *testing.T) {
		err := Errorf("both: %w / %w", root, other)
		var found *typedError
		if err.Error() != "both: typed root / other" || !stderrors.Is(err, root) ||
			!stderrors.Is(err, other) || !stderrors.As(err, &found) || found != root {
			t.Fatalf("Errorf lost joined errors: %v", err)
		}
		branch := Cause(err)
		if branch == root || branch == other || !stderrors.Is(branch, root) || !stderrors.Is(branch, other) {
			t.Fatal("Cause selected a branch of a multi-error")
		}
	})
}

type countingStringer struct{ calls int }

func (s *countingStringer) String() string {
	s.calls++
	return "formatted"
}

func TestNilAnnotationSkipsFormatting(t *testing.T) {
	value := &countingStringer{}
	if Annotatef(nil, "%s", value) != nil || value.calls != 0 {
		t.Fatalf("nil annotation called formatter %d times", value.calls)
	}
	root := stderrors.New("root")
	if got := Annotatef(root, "%s", value); got.Error() != "formatted: root" || value.calls != 1 {
		t.Fatalf("non-nil annotation = %v, formatter calls = %d", got, value.calls)
	}
}

func TestDiagnosticContract(t *testing.T) {
	root := &typedError{"scanner failure"}
	for _, tc := range []struct {
		name, code, message string
		span                loc.Span
		cause               error
	}{
		{"known", "42000", "syntax\nerror", loc.Span{Start: 3, End: 7}, root},
		{"unknown", "1292", "unchanged", loc.InvalidSpan(), root},
		{"empty", "", "", loc.Span{}, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			d := Diagnostic(tc.code, tc.message, tc.span, tc.cause)
			if d.Severity != diagnostic.SeverityError || d.Code != tc.code || d.Message != tc.message ||
				d.Span != tc.span || d.Cause != tc.cause || d.Error() != tc.message {
				t.Fatalf("diagnostic metadata or message changed: %#v", d)
			}
			wrapped := Annotate(d, "step")
			for _, candidate := range []error{d, wrapped, fmt.Errorf("context: %w", wrapped),
				stderrors.Join(stderrors.New("other"), wrapped)} {
				found, ok := AsDiagnostic(candidate)
				if !ok || found != d {
					t.Fatalf("diagnostic pointer lost in %T", candidate)
				}
				if tc.cause != nil && !stderrors.Is(candidate, tc.cause) {
					t.Fatal("diagnostic cause lost")
				}
			}
		})
	}
	for _, candidate := range []error{nil, New("plain")} {
		if found, ok := AsDiagnostic(candidate); found != nil || ok {
			t.Fatalf("AsDiagnostic(%v) = %v, %v", candidate, found, ok)
		}
	}
	var typedNil *diagnostic.Diagnostic
	if found, ok := AsDiagnostic(typedNil); found != nil || !ok {
		t.Fatalf("typed-nil match = %v, %v", found, ok)
	}
}
