package parser

import (
	"slices"
	"strconv"
	"strings"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/model"
)

// defElemNames returns the names of the definition elements of a list.
func defElemNames(l any) []string {
	switch v := l.(type) {
	case nil:
		return nil
	case *ast.List:
		if v == nil {
			return nil
		}
		var result []string
		for _, item := range v.Items {
			if def, ok := item.(*ast.DefElem); ok {
				result = append(result, def.Defname)
			}
		}
		return result
	case string:
		return []string{v}
	}
	return nil
}

// hasDefElem reports whether the list holds a definition element with the name.
func hasDefElem(l *ast.List, name string) bool {
	return slices.Contains(defElemNames(l), name)
}

// defElemsToDatabaseOptions returns the database options of a definition list.
func defElemsToDatabaseOptions(l *ast.List) []*ast.DatabaseOption {
	if l == nil {
		return nil
	}
	var result []*ast.DatabaseOption
	for _, item := range l.Items {
		def, ok := item.(*ast.DefElem)
		if !ok {
			continue
		}
		tp := ast.DatabaseOptionNone
		name := def.Defname
		switch strings.ToLower(def.Defname) {
		case "lc_collate":
			tp, name = ast.DatabaseOptionLCCollate, ""
		case "lc_ctype":
			tp, name = ast.DatabaseOptionLCType, ""
		case "tablespace":
			tp, name = ast.DatabaseOptionTablespace, ""
		case "encoding":
			tp, name = ast.DatabaseOptionEncoding, ""
		case "owner":
			tp, name = ast.DatabaseOptionOwner, ""
		case "template":
			tp, name = ast.DatabaseOptionTemplate, ""
		case "connection_limit":
			tp, name = ast.DatabaseOptionConnectionLimit, ""
		}
		value := ""
		switch arg := def.Arg.(type) {
		case *ast.String:
			value = arg.Str
		case *ast.Integer:
			value = strconv.FormatInt(arg.Ival, 10)
		case *ast.Float:
			value = arg.Fval
		}
		result = append(result, &ast.DatabaseOption{Tp: tp, Name: name, Value: value, Default: def.Arg == nil})
	}
	return result
}

// viewCheckOption returns the check option of a view.
func viewCheckOption(code int64) model.ViewCheckOption {
	if code == VIEW_CHECK_OPTION_CASCADED {
		return model.CheckOptionCascaded
	}
	return model.CheckOptionLocal
}

// explainOptionList returns the explain options with their values and format.
func explainOptionList(yylex yyLexer, l *ast.List) ([]string, string) {
	var result []string
	if l != nil {
		for _, item := range l.Items {
			def, ok := item.(*ast.DefElem)
			if !ok {
				continue
			}
			option := def.Defname
			switch v := def.Arg.(type) {
			case *ast.String:
				option += " " + v.Str
			case *ast.Integer:
				option += " " + strconv.FormatInt(v.Ival, 10)
			}
			result = append(result, option)
		}
	}
	format, err := explainFormat(result)
	if err != nil {
		yylex.Error(err.Error())
	}
	return result, format
}

// truncateOnly returns the ONLY marker of a truncate statement.
func truncateOnly(list *ast.List) bool {
	if list == nil || len(list.Items) == 0 {
		return false
	}
	src, ok := list.Items[0].(*ast.TableSource)
	return ok && src.Only
}

// dropBehaviorName returns the name of a drop behavior.
func dropBehaviorName(behavior int) string {
	if ast.DropBehavior(behavior) == ast.DROP_CASCADE {
		return "CASCADE"
	}
	return "RESTRICT"
}

// showStmtType returns the show statement type of a variable name.
func showStmtType(name string) ast.ShowStmtType {
	switch strings.ToLower(name) {
	case "databases", "schemas":
		return ast.ShowDatabases
	case "tables":
		return ast.ShowTables
	case "columns", "fields":
		return ast.ShowColumns
	case "index", "indexes", "keys":
		return ast.ShowIndex
	case "create table":
		return ast.ShowCreateTable
	case "create view":
		return ast.ShowCreateView
	case "grants":
		return ast.ShowGrants
	case "warnings":
		return ast.ShowWarnings
	case "status":
		return ast.ShowStatus
	case "engines":
		return ast.ShowEngines
	case "charset":
		return ast.ShowCharset
	case "collation":
		return ast.ShowCollation
	case "variables":
		return ast.ShowVariables
	}
	return ast.ShowVariables
}
