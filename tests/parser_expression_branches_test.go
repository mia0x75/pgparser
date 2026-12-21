package parser_test

import (
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"

	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/opcode"
)

func TestPowerGrouping(t *testing.T) {
	t.Parallel()
	fields := mustParseSelect(t, "SELECT 2^3^2, 2^3*4, 2#3").Fields.Items
	for i, want := range []opcode.Op{opcode.Power, opcode.Mul} {
		outer := fields[i].Expr.(*ast.BinaryOperationExpr)
		inner := outer.Left.(*ast.BinaryOperationExpr)
		if outer.Op != pkast.Operator(want) || inner.Op != pkast.Operator(opcode.Power) {
			t.Errorf("field %d: outer=%v left=%v", i, outer.Op, inner.Op)
		}
	}
	if hash := fields[2].Expr.(*ast.BinaryOperationExpr); hash.OpName != "#" || hash.Op == pkast.Operator(opcode.Power) {
		t.Fatalf("hash operator = %#v", hash)
	}
}

func TestRestrictedBetweenOperators(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, operator string
		op             opcode.Op
	}{
		{"add", "+", opcode.Plus}, {"subtract", "-", opcode.Minus},
		{"multiply", "*", opcode.Mul}, {"divide", "/", opcode.Div},
		{"modulo", "%", opcode.Mod}, {"power", "^", opcode.Power},
		{"less", "<", opcode.LT}, {"greater", ">", opcode.GT},
		{"equal", "=", opcode.EQ}, {"less_equal", "<=", opcode.LE},
		{"greater_equal", ">=", opcode.GE}, {"not_equal", "<>", opcode.NE},
	} {
		t.Run(tc.name, func(t *testing.T) {
			sql := "SELECT 9 BETWEEN 1 " + tc.operator + " 2 AND 10"
			between := mustParseSelect(t, sql).Fields.Items[0].Expr.(*ast.BetweenExpr)
			binary := between.Left.(*ast.BinaryOperationExpr)
			if binary.Op != pkast.Operator(tc.op) || binary.Left.(ast.ValueExpr).GetValue() != int64(1) || binary.Right.(ast.ValueExpr).GetValue() != int64(2) {
				t.Fatalf("lower bound = %#v", binary)
			}
			if between.Not || between.Symmetric || between.Expr.(ast.ValueExpr).GetValue() != int64(9) || between.Right.(ast.ValueExpr).GetValue() != int64(10) {
				t.Fatalf("BETWEEN operands = %#v", between)
			}
		})
	}
}

func TestNormalizationPredicates(t *testing.T) {
	t.Parallel()
	for _, form := range []string{"", "NFC", "NFD", "NFKC", "NFKD"} {
		for _, negative := range []bool{false, true} {
			predicate := " IS "
			if negative {
				predicate += "NOT "
			}
			if form != "" {
				predicate += form + " "
			}
			predicate += "NORMALIZED"
			t.Run(predicate, func(t *testing.T) {
				expr := mustParseSelect(t, "SELECT 'value'"+predicate).Fields.Items[0].Expr
				if negative {
					unary := expr.(*ast.UnaryOperationExpr)
					if unary.Op != pkast.Operator(opcode.Not) {
						t.Fatalf("negation = %v", unary.Op)
					}
					expr = unary.Expr
				}
				call := expr.(*ast.FuncCallExpr)
				arity := 1
				if form != "" {
					arity++
				}
				if len(call.Name.Parts) != 2 || call.Name.Parts[0].Name != "pg_catalog" || call.Name.Parts[1].Name != "is_normalized" || len(call.Args) != arity {
					t.Fatalf("normalization call = %#v", call)
				}
				if call.Args[0].(ast.ValueExpr).GetValue() != "value" || form != "" && call.Args[1].(ast.ValueExpr).GetValue() != form {
					t.Fatalf("normalization arguments = %#v", call.Args)
				}
			})
		}
	}
}

func TestRestrictedBetweenNamedOperators(t *testing.T) {
	t.Parallel()
	for _, operator := range []string{"IS DISTINCT FROM", "IS NOT DISTINCT FROM", "OPERATOR(app.===)"} {
		t.Run(operator, func(t *testing.T) {
			between := mustParseSelect(t, "SELECT 9 BETWEEN 1 "+operator+" 2 AND 10").Fields.Items[0].Expr.(*ast.BetweenExpr)
			binary := between.Left.(*ast.BinaryOperationExpr)
			want := operator
			if operator == "OPERATOR(app.===)" {
				want = "OPERATOR(\"app\".===)"
			}
			if binary.OpName != want || binary.Left.(ast.ValueExpr).GetValue() != int64(1) || binary.Right.(ast.ValueExpr).GetValue() != int64(2) {
				t.Fatalf("named operator = %#v", binary)
			}
		})
	}
	for _, negative := range []bool{false, true} {
		predicate := "IS DOCUMENT"
		if negative {
			predicate = "IS NOT DOCUMENT"
		}
		t.Run(predicate, func(t *testing.T) {
			expr := mustParseSelect(t, "SELECT 9 BETWEEN payload "+predicate+" AND 10").Fields.Items[0].Expr.(*ast.BetweenExpr).Left
			if negative {
				unary := expr.(*ast.UnaryOperationExpr)
				if unary.Op != pkast.Operator(opcode.Not) {
					t.Fatalf("NOT = %v", unary.Op)
				}
				expr = unary.Expr
			}
			xml := expr.(*ast.XmlExpr)
			if xml.Op != ast.IS_DOCUMENT || len(xml.Args.Items) != 1 || xml.Args.Items[0].(*ast.ColumnNameExpr).Name.Parts[0].Name != "payload" {
				t.Fatalf("XML predicate = %#v", xml)
			}
		})
	}
}

func TestAllCallOrder(t *testing.T) {
	t.Parallel()
	call := mustParseSelect(t, "SELECT app.collect(ALL values_array ORDER BY rank DESC)").Fields.Items[0].Expr.(*ast.FuncCallExpr)
	if len(call.Name.Parts) != 2 || call.Name.Parts[0].Name != "app" || call.Name.Parts[1].Name != "collect" || len(call.Args) != 1 || call.Args[0].(*ast.ColumnNameExpr).Name.Parts[0].Name != "values_array" || call.OrderBy == nil || len(call.OrderBy.Items) != 1 || !call.OrderBy.Items[0].OrderItemCore().Desc {
		t.Fatalf("ordered call = %#v", call)
	}
	if call.Distinct || call.OrderBy.Items[0].OrderItemCore().Expr.(*ast.ColumnNameExpr).Name.Parts[0].Name != "rank" {
		t.Fatalf("ALL call distinct = %v, order key = %#v", call.Distinct, call.OrderBy.Items[0].OrderItemCore().Expr)
	}
}
