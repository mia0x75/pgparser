package parser

import (
	"github.com/mia0x75/parserkit/loc"
	"github.com/mia0x75/pgparser/ast"
)

func routineDropTargets(l *ast.List) ([]*ast.TableName, []*ast.List) {
	names := objectWithArgsNames(l)
	args := make([]*ast.List, 0, len(l.Items))
	specified := false
	for _, item := range l.Items {
		obj, ok := item.(*ast.ObjectWithArgs)
		if !ok {
			continue
		}
		var signature *ast.List
		if !obj.ArgsUnspecified {
			specified = true
			signature = obj.Objargs
			if signature == nil {
				signature = &ast.List{}
			}
			for i, opt := range obj.ArgOptions {
				if opt.Mode != 0 {
					signature.Items[i] = &ast.FunctionParameter{Name: opt.Name, Mode: opt.Mode, ExplicitIn: opt.ExplicitIn, ArgType: signature.Items[i].(ast.TypeNode)}
				}
			}
		}
		args = append(args, signature)
	}
	if !specified {
		// The unsigned DROP path used synthetic names and no argument slice.
		for _, name := range names {
			name.SetSpan(loc.InvalidSpan())
		}
		return names, nil
	}
	return names, args
}
