package auth

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"reflect"
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/format"
)

func TestIdentityStringsEscapeSeparators(t *testing.T) {
	user := &UserIdentity{
		Username:     `user\name@domain`,
		Hostname:     `host\name@domain`,
		AuthUsername: `matched\user@domain`,
		AuthHostname: `matched\host@domain`,
	}
	if got, want := user.String(), `user\\name\@domain@host\\name\@domain`; got != want {
		t.Fatalf("String() = %q, want %q", got, want)
	}
	if got, want := user.AuthIdentityString(), `matched\\user\@domain@matched\\host\@domain`; got != want {
		t.Fatalf("AuthIdentityString() = %q, want %q", got, want)
	}
	role := &RoleIdentity{Username: `role@name`, Hostname: `host\name`}
	if got, want := role.String(), `role\@name@host\\name`; got != want {
		t.Fatalf("RoleIdentity.String() = %q, want %q", got, want)
	}
	if got := (*UserIdentity)(nil).String(); got != "" {
		t.Fatalf("nil UserIdentity String() = %q", got)
	}
	if got := (*RoleIdentity)(nil).String(); got != "" {
		t.Fatalf("nil RoleIdentity String() = %q", got)
	}
}

func TestIdentityDiagnosticContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &UserIdentity{}, "@"},
		{"missing_host", &UserIdentity{Username: "u"}, "u@"},
		{"missing_user", &UserIdentity{Hostname: "h"}, "@h"},
		{"current", &UserIdentity{Username: "u", Hostname: "h", CurrentUser: true}, "u@h"},
		{"matched_metadata", &UserIdentity{Username: "u", Hostname: "h", AuthUsername: "other", AuthHostname: "%"}, "u@h"},
		{"special", &UserIdentity{Username: "u`@\\", Hostname: "h\n\t"}, "u`\\@\\\\@h\n\t"},
		{"unicode", &UserIdentity{Username: "用户", Hostname: "主机"}, "用户@主机"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			if got := tc.user.String(); got != tc.want {
				t.Fatalf("identity text = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprintf("identity=%s", tc.user); got != "identity="+tc.want {
				t.Fatalf("formatted identity = %q, want identity=%s", got, tc.want)
			}
		})
	}
}

func TestIdentityRestoreContract(t *testing.T) {
	for _, tc := range []struct {
		name     string
		user     UserIdentity
		flags    format.RestoreFlags
		wantUser string
		wantRole string
	}{
		{"default", UserIdentity{Username: "u", Hostname: "h"}, format.DefaultRestoreFlags, `"u"@"h"`, `"u"@"h"`},
		{"empty", UserIdentity{}, format.DefaultRestoreFlags, `""`, `""`},
		{"missing_host", UserIdentity{Username: "u"}, format.DefaultRestoreFlags, `"u"`, `"u"`},
		{"missing_user", UserIdentity{Hostname: "h"}, format.DefaultRestoreFlags, `""@"h"`, `""@"h"`},
		{"special", UserIdentity{Username: "u`@\\", Hostname: "h\n\t"}, format.DefaultRestoreFlags, "\"u`@\\\"@\"h\n\t\"", "\"u`@\\\"@\"h\n\t\""},
		{"current", UserIdentity{Username: "u", Hostname: "h", CurrentUser: true}, format.DefaultRestoreFlags, "CURRENT_USER", `"u"@"h"`},
		{"metadata", UserIdentity{Username: "u", Hostname: "h", AuthUsername: "other", AuthHostname: "%"}, 0, "u@h", "u@h"},
		{"case_flags", UserIdentity{Username: `u"x`, Hostname: "h"}, format.RestoreNameDoubleQuotes | format.RestoreNameUppercase, `"U""X"@"H"`, `"U""X"@"H"`},
		{"keyword_flags", UserIdentity{CurrentUser: true}, format.RestoreKeyWordLowercase, "current_user", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var userSQL, roleSQL strings.Builder
			if err := tc.user.Restore(format.NewRestoreCtx(tc.flags, &userSQL)); err != nil {
				t.Fatal(err)
			}
			role := &RoleIdentity{Username: tc.user.Username, Hostname: tc.user.Hostname}
			if err := role.Restore(format.NewRestoreCtx(tc.flags, &roleSQL)); err != nil {
				t.Fatal(err)
			}
			if userSQL.String() != tc.wantUser || roleSQL.String() != tc.wantRole {
				t.Fatalf("restored user/role = %q/%q, want %q/%q", userSQL.String(), roleSQL.String(), tc.wantUser, tc.wantRole)
			}
		})
	}
}

type identityWriter struct {
	err    error
	failAt int
	calls  int
}

func (w *identityWriter) Write(p []byte) (int, error) {
	w.calls++
	if w.calls == w.failAt {
		return 0, w.err
	}
	return len(p), nil
}

func TestIdentityRestoreWriterContract(t *testing.T) {
	for _, tc := range []struct {
		name    string
		restore func(*format.RestoreCtx) error
		failAt  int
	}{
		{"user", (&UserIdentity{Username: "u", Hostname: "h"}).Restore, 5},
		{"role", (&RoleIdentity{Username: "r", Hostname: "h"}).Restore, 5},
		{"current", (&UserIdentity{CurrentUser: true}).Restore, 1},
	} {
		for _, mode := range []string{"error", "short", "sticky"} {
			t.Run(tc.name+"/"+mode, func(t *testing.T) {
				writeErr := errors.New("MOCK_WRITE_ERROR")
				w := &identityWriter{err: writeErr, failAt: tc.failAt}
				want := writeErr
				if mode == "short" {
					w.err, want = nil, io.ErrShortWrite
				}
				ctx := format.NewRestoreCtx(format.DefaultRestoreFlags, w)
				if mode == "sticky" {
					w.failAt = 1
					ctx.WritePlain("prefix")
				}
				err := tc.restore(ctx)
				if !errors.Is(err, want) || err != ctx.Err() || w.calls != w.failAt {
					t.Fatalf("restore error/calls = %v/%d, want %v/%d", err, w.calls, want, w.failAt)
				}
			})
		}
	}
}

func TestIdentityJSONContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, "null"},
		{"empty", &UserIdentity{}, `{"Username":"","Hostname":"","CurrentUser":false,"AuthUsername":"","AuthHostname":""}`},
		{"metadata", &UserIdentity{Username: "u", Hostname: "h", CurrentUser: true, AuthUsername: "matched", AuthHostname: "%"}, `{"Username":"u","Hostname":"h","CurrentUser":true,"AuthUsername":"matched","AuthHostname":"%"}`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			data, err := json.Marshal(tc.user)
			if err != nil {
				t.Fatal(err)
			}
			var restored *UserIdentity
			if err := json.Unmarshal(data, &restored); err != nil {
				t.Fatal(err)
			}
			if string(data) != tc.want || !reflect.DeepEqual(restored, tc.user) {
				t.Fatalf("identity JSON = %s, want %s with metadata intact", data, tc.want)
			}
		})
	}
	role := &RoleIdentity{Username: "r", Hostname: "h"}
	data, err := json.Marshal(role)
	if err != nil {
		t.Fatal(err)
	}
	if string(data) != `{"Username":"r","Hostname":"h"}` {
		t.Fatalf("role JSON changed: %s", data)
	}
}

func TestMatchedIdentityContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		user *UserIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &UserIdentity{}, "@"},
		{"no_fallback", &UserIdentity{Username: "supplied", Hostname: "input"}, "@"},
		{"matched", &UserIdentity{Username: "supplied", Hostname: "input", CurrentUser: true, AuthUsername: "matched", AuthHostname: "%"}, "matched@%"},
		{"missing_host", &UserIdentity{AuthUsername: "matched"}, "matched@"},
		{"missing_user", &UserIdentity{AuthHostname: "%"}, "@%"},
		{"special", &UserIdentity{AuthUsername: "m`@\\", AuthHostname: "h\n\t"}, "m`\\@\\\\@h\n\t"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var identity fmt.Stringer = tc.user
			matched, ok := identity.(interface{ AuthIdentityString() string })
			if !ok {
				t.Fatal("matched identity method is missing")
			}
			if got := matched.AuthIdentityString(); got != tc.want {
				t.Fatalf("matched identity = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestRoleIdentityStringerContract(t *testing.T) {
	for _, tc := range []struct {
		name string
		role *RoleIdentity
		want string
	}{
		{"nil", nil, ""},
		{"empty", &RoleIdentity{}, "@"},
		{"missing_host", &RoleIdentity{Username: "r"}, "r@"},
		{"missing_user", &RoleIdentity{Hostname: "h"}, "@h"},
		{"ordinary", &RoleIdentity{Username: "r", Hostname: "h"}, "r@h"},
		{"special", &RoleIdentity{Username: "r`@\\", Hostname: "h\n\t"}, "r`\\@\\\\@h\n\t"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var restorer interface {
				Restore(*format.RestoreCtx) error
			} = tc.role
			if text, ok := restorer.(fmt.Stringer); !ok {
				t.Error("role does not implement fmt.Stringer")
			} else if got := text.String(); got != tc.want {
				t.Errorf("role text = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprint(tc.role); got != tc.want {
				t.Errorf("formatted role = %q, want %q", got, tc.want)
			}
			if got := fmt.Sprint([]*RoleIdentity{tc.role}); got != "["+tc.want+"]" {
				t.Errorf("formatted role container = %q, want [%s]", got, tc.want)
			}
		})
	}
}
