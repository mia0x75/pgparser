package parser_test

import (
	"strings"
	"testing"

	pkast "github.com/mia0x75/parserkit/ast"
	"github.com/mia0x75/parserkit/lex"
	"github.com/mia0x75/pgparser/ast"
	"github.com/mia0x75/pgparser/format"
)

func TestTypeCorePreservesWrittenSyntax(t *testing.T) {
	const sql = `CREATE TABLE t (x "App"."Vector"(2+1,4)[][7][0])`
	stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
	typeNode := stmt.Columns[0].ColumnDefCore().Type
	core := typeNode.TypeCore()
	if len(core.Name.Parts) != 2 || len(core.Modifiers) != 2 || len(core.ArrayBounds) != 3 {
		t.Fatalf("incomplete type syntax: %#v", core)
	}
	for i, raw := range []string{`"App"`, `"Vector"`} {
		part := core.Name.Parts[i]
		if part.Raw != raw || part.Quote != lex.QuoteDouble || !part.Span.Within(len(sql)) || sql[part.Span.Start:part.Span.End] != raw {
			t.Errorf("type name part %d lost spelling or span: %#v", i, part)
		}
	}
	if core.ArrayBounds[0].Size != nil || core.ArrayBounds[1].Size == nil || core.ArrayBounds[2].Size == nil {
		t.Fatalf("unsized, sized, and zero array bounds were conflated: %#v", core.ArrayBounds)
	}
	for i, raw := range []string{"[]", "[7]", "[0]"} {
		span := core.ArrayBounds[i].Span
		if !span.Within(len(sql)) || sql[span.Start:span.End] != raw {
			t.Errorf("array bound %d span=%v, want %s", i, span, raw)
		}
	}
	if span := core.Modifiers[0].Span(); !span.Within(len(sql)) || sql[span.Start:span.End] != "2+1" {
		t.Errorf("modifier expression lost its source span: %v", span)
	}
	core.Name.Parts[1].Name = "Renamed"
	core.Modifiers[0] = ast.NewValueExpr(int64(9))
	core.ArrayBounds[1].Size = ast.NewValueExpr(int64(8))
	if got := restoreNode(t, stmt); !strings.Contains(got, `"App"."Renamed"(9, 4)[][8][0]`) {
		t.Fatalf("type core mutations did not control Restore: %s", got)
	}
}

func TestBuiltinTypeModifierSpans(t *testing.T) {
	for _, typeSQL := range []string{"varchar(12)", "CHARACTER VARYING(12)", "TIMESTAMP(3) WITH TIME ZONE", "INTERVAL DAY TO SECOND(3)", "FLOAT(12)"} {
		t.Run(typeSQL, func(t *testing.T) {
			const prefix = "CREATE TABLE t (x "
			sql := prefix + typeSQL + ")"
			stmt := mustParseOne(t, sql).(*ast.CreateTableStmt)
			core := stmt.Columns[0].ColumnDefCore().Type.TypeCore()
			if len(core.Modifiers) != 1 {
				t.Fatalf("explicit modifier missing: %#v", core)
			}
			if span := core.Modifiers[0].Span(); !span.Within(len(sql)) || sql[span.Start:span.End] != strings.Split(strings.Split(typeSQL, "(")[1], ")")[0] {
				t.Errorf("type modifier span=%v", span)
			}
			core.Modifiers[0] = ast.NewValueExpr(int64(8))
			if got := restoreNode(t, stmt); !strings.Contains(got, "(8)") {
				t.Fatalf("builtin type modifier mutation was lost: %s", got)
			}
		})
	}
}

func TestTypeSyntaxOwnsPostgreSQLQualifiers(t *testing.T) {
	for _, sql := range []string{
		`CREATE FUNCTION f() RETURNS SETOF app.vector(4) LANGUAGE SQL AS 'SELECT 1'`,
		`CREATE FUNCTION f() RETURNS "App"."Table"."x"%TYPE LANGUAGE SQL AS 'SELECT 1'`,
	} {
		t.Run(sql, func(t *testing.T) {
			stmt := mustParseOne(t, sql).(*ast.CreateFunctionStmt)
			tp := stmt.Returns.(*ast.SyntaxTypeName)
			original := restoreNode(t, stmt)
			tp.FieldType.PGName = []string{"metadata_only"}
			tp.FieldType.PGModifiers = []string{"99"}
			tp.FieldType.PGSetOf = false
			tp.FieldType.PGPercentType = false
			if got := restoreNode(t, stmt); got != original {
				t.Fatalf("metadata changed written type syntax: got %s, want %s", got, original)
			}
		})
	}
}

func TestParsedTypeContainersVisitSharedSyntax(t *testing.T) {
	for _, tc := range []struct {
		name string
		sql  string
		want int
	}{
		{"column", `CREATE TABLE t (x app.vector(2+1))`, 1},
		{"cast", `SELECT CAST(1 AS app.vector(2+1))`, 1},
		{"prepare", `PREPARE p(app.vector(2+1)) AS SELECT 1`, 1},
		{"routine", `CREATE FUNCTION f(x app.vector(2+1)) RETURNS app.vector(2+1) LANGUAGE SQL AS 'SELECT x'`, 2},
		{"routine drop", `DROP FUNCTION f(app.vector(2+1))`, 1},
		{"domain", `CREATE DOMAIN d AS app.vector(2+1)`, 1},
		{"xmltable", `SELECT * FROM XMLTABLE('/x' PASSING '<x/>' COLUMNS c app.vector(2+1)) AS t`, 1},
		{"json returning", `SELECT JSON_VALUE('{}', '$' RETURNING app.vector(2+1))`, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			stmt := mustParseOne(t, tc.sql)
			count := 0
			if _, ok := stmt.Accept(&projectionVisitor{
				enter: func(n ast.Node) (ast.Node, bool) {
					if node, ok := n.(pkast.TypeNode); ok {
						count++
						if len(node.TypeCore().Modifiers) != 1 {
							t.Errorf("type modifiers lost: %#v", node.TypeCore())
						}
						node.TypeCore().Name.Parts[len(node.TypeCore().Name.Parts)-1].Name = "changed"
					}
					return n, false
				},
				leave: func(n ast.Node) (ast.Node, bool) { return n, true },
			}); !ok {
				t.Fatal("visitor rejected a parsed type container")
			}
			if count != tc.want {
				t.Fatalf("visited %d type nodes, want %d", count, tc.want)
			}
			if tc.name == "column" || tc.name == "cast" || tc.name == "prepare" || tc.name == "routine" || tc.name == "routine drop" {
				if got := restoreNode(t, stmt); strings.Count(got, `"changed"`) != tc.want {
					t.Fatalf("type mutation not restored: %s", got)
				}
			}
		})
	}
}

func TestTypeSyntaxVisitorRewritesExpressions(t *testing.T) {
	stmt := mustParseOne(t, `CREATE TABLE t (x app.vector(2+1,4)[7])`).(*ast.CreateTableStmt)
	visited := 0
	if _, ok := stmt.Accept(&projectionVisitor{
		enter: func(n ast.Node) (ast.Node, bool) { return n, false },
		leave: func(n ast.Node) (ast.Node, bool) {
			if literal, ok := n.(*ast.LiteralExpr); ok && (literal.Value == "4" || literal.Value == "7") {
				visited++
				return ast.NewValueExpr(int64(8)), true
			}
			return n, true
		},
	}); !ok || visited != 2 {
		t.Fatalf("type expressions visited=%d, traversal=%v", visited, ok)
	}
	if got := restoreNode(t, stmt); !strings.Contains(got, `(2+1, 8)[8]`) {
		t.Fatalf("type expression replacements were lost: %s", got)
	}
}

func TestTypeSyntaxRejectsInvalidExpressions(t *testing.T) {
	for _, slot := range []string{"modifier", "array size"} {
		t.Run(slot, func(t *testing.T) {
			stmt := mustParseOne(t, `CREATE TABLE t (x app.vector(4)[7])`).(*ast.CreateTableStmt)
			typeNode := stmt.Columns[0].ColumnDefCore().Type
			core := typeNode.TypeCore()
			if len(core.Modifiers) != 1 || len(core.ArrayBounds) != 1 {
				t.Fatalf("missing type syntax: %#v", core)
			}
			if slot == "modifier" {
				core.Modifiers[0] = nil
			} else {
				core.ArrayBounds[0].Size = (*ast.ColumnNameExpr)(nil)
			}
			if _, ok := typeNode.Accept(&projectionVisitor{
				enter: func(n ast.Node) (ast.Node, bool) { return n, false },
				leave: func(n ast.Node) (ast.Node, bool) { return n, true },
			}); ok {
				t.Fatal("invalid type expression was accepted")
			}
			var out strings.Builder
			if err := typeNode.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &out)); err == nil || out.Len() != 0 {
				t.Fatalf("invalid type must fail before output: err=%v output=%q", err, out.String())
			}
		})
	}
}

func TestTypeSyntaxRejectsInvalidVisitorReplacements(t *testing.T) {
	for _, slot := range []string{"modifier", "array size"} {
		for _, replacement := range []struct {
			name string
			node ast.Node
		}{{"nil", nil}, {"typed nil", (*ast.ColumnNameExpr)(nil)}, {"wrong role", &ast.FieldList{}}} {
			t.Run(slot+"/"+replacement.name, func(t *testing.T) {
				stmt := mustParseOne(t, `CREATE TABLE t (x app.vector(4)[7])`).(*ast.CreateTableStmt)
				core := stmt.Columns[0].ColumnDefCore().Type.TypeCore()
				target := core.Modifiers[0]
				if slot == "array size" {
					target = core.ArrayBounds[0].Size
				}
				if _, ok := stmt.Accept(&projectionVisitor{
					enter: func(n ast.Node) (ast.Node, bool) { return n, false },
					leave: func(n ast.Node) (ast.Node, bool) {
						if n == target {
							return replacement.node, true
						}
						return n, true
					},
				}); ok {
					t.Fatal("invalid type expression replacement was accepted")
				}
				current := core.Modifiers[0]
				if slot == "array size" {
					current = core.ArrayBounds[0].Size
				}
				if current != target {
					t.Fatal("invalid replacement was stored")
				}
			})
		}
	}
}

func TestParsedTypeSlotsRejectInvalidReplacements(t *testing.T) {
	for _, sql := range []string{
		`SELECT CAST(1 AS int)`,
		`PREPARE p(int) AS SELECT 1`,
		`CREATE FUNCTION f(x int) RETURNS int LANGUAGE SQL AS 'SELECT x'`,
		`DROP FUNCTION f(int)`,
	} {
		for _, replacement := range []struct {
			name string
			node ast.Node
		}{{"nil", nil}, {"typed nil", (*ast.SyntaxTypeName)(nil)}, {"wrong role", &ast.FieldList{}}} {
			t.Run(sql+"/"+replacement.name, func(t *testing.T) {
				stmt := mustParseOne(t, sql)
				before := restoreNode(t, stmt)
				if _, ok := stmt.Accept(&projectionVisitor{
					enter: func(n ast.Node) (ast.Node, bool) { return n, false },
					leave: func(n ast.Node) (ast.Node, bool) {
						if _, ok := n.(pkast.TypeNode); ok {
							return replacement.node, true
						}
						return n, true
					},
				}); ok {
					t.Fatal("invalid type node replacement was accepted")
				}
				if got := restoreNode(t, stmt); got != before {
					t.Fatalf("failed traversal changed type storage: %s", got)
				}
			})
		}
	}
}
