package parser

import (
	"strings"

	"github.com/mia0x75/pgparser/ast"
)

// transactionModes returns the transaction modes of a mode list.
func transactionModes(l *ast.List) (string, *bool, *bool) {
	if l == nil {
		return "", nil, nil
	}
	var isolation string
	var readOnly, deferrable *bool
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok {
			continue
		}
		switch def.Defname {
		case "transaction_isolation":
			if v, ok := def.Arg.(ast.ValueExpr); ok {
				if str, ok := v.GetValue().(string); ok {
					isolation = strings.ToUpper(str)
				}
			}
		case "transaction_read_only":
			v := defElemInt(def) != 0
			readOnly = &v
		case "transaction_deferrable":
			v := defElemInt(def) != 0
			deferrable = &v
		}
	}
	return isolation, readOnly, deferrable
}
