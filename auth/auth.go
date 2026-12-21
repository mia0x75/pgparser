package auth

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
)

// UserIdentity represents username and hostname.
type UserIdentity struct {
	Username     string
	Hostname     string
	CurrentUser  bool
	AuthUsername string // Username matched in privileges system
	AuthHostname string // Match in privs system (i.e. could be a wildcard)
}

// Restore writes the supplied identity, not privilege-matched metadata.
func (user *UserIdentity) Restore(ctx *format.RestoreCtx) error {
	if user.CurrentUser {
		ctx.WriteKeyword("CURRENT_USER")
	} else {
		ctx.WriteName(user.Username)
		if user.Hostname != "" {
			ctx.WritePlain("@")
			ctx.WriteName(user.Hostname)
		}
	}
	return ctx.Err()
}

// String is diagnostic text; use Restore for SQL quoting.
func (user *UserIdentity) String() string {
	if user == nil {
		return ""
	}
	return identityString(user.Username, user.Hostname)
}

// AuthIdentityString uses privilege-matched fields without falling back to input.
func (user *UserIdentity) AuthIdentityString() string {
	if user == nil {
		return ""
	}
	return identityString(user.AuthUsername, user.AuthHostname)
}

func identityString(username, hostname string) string {
	return fmt.Sprintf("%s@%s", escapeIdentityPart(username), escapeIdentityPart(hostname))
}

func escapeIdentityPart(value string) string {
	return strings.NewReplacer("\\", "\\\\", "@", "\\@").Replace(value)
}

type RoleIdentity struct {
	Username string
	Hostname string
}

func (role *RoleIdentity) Restore(ctx *format.RestoreCtx) error {
	ctx.WriteName(role.Username)
	if role.Hostname != "" {
		ctx.WritePlain("@")
		ctx.WriteName(role.Hostname)
	}
	return ctx.Err()
}

// String is diagnostic text; use Restore for SQL quoting.
func (role *RoleIdentity) String() string {
	if role == nil {
		return ""
	}
	return identityString(role.Username, role.Hostname)
}
