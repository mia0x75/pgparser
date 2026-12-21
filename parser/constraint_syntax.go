package parser

import (
	"strings"

	"github.com/mia0x75/pgparser/ast"
)

func referenceAction(action byte) ast.ReferOptionType {
	switch action {
	case 'r':
		return ast.ReferOptionRestrict
	case 'c':
		return ast.ReferOptionCascade
	case 'n':
		return ast.ReferOptionSetNull
	case 'd':
		return ast.ReferOptionSetDefault
	default:
		return ast.ReferOptionNoAction
	}
}

// constraintOptions returns the options of a constraint attribute list.
func constraintOptions(bits int64) string {
	var parts []string
	// INITIALLY DEFERRED implies DEFERRABLE in PostgreSQL's processCASbits.
	if bits&(int64(ast.CAS_DEFERRABLE)|int64(ast.CAS_INITIALLY_DEFERRED)) != 0 {
		parts = append(parts, "DEFERRABLE")
	} else {
		parts = append(parts, "NOT DEFERRABLE")
	}
	if bits&int64(ast.CAS_INITIALLY_DEFERRED) != 0 {
		parts = append(parts, "initially deferred")
	} else {
		parts = append(parts, "initially immediate")
	}
	if bits&ast.CAS_NOT_VALID != 0 {
		parts = append(parts, "NOT VALID")
	}
	if bits&ast.CAS_NO_INHERIT != 0 {
		parts = append(parts, "NO INHERIT")
	}
	return strings.Join(parts, " ")
}
