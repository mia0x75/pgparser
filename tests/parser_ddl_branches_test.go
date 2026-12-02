package parser_test

import (
	"strings"
	"testing"

	"github.com/mia0x75/pgparser/ast"
)

func TestAlterRelationVariants(t *testing.T) {
	t.Parallel()
	for _, kind := range []string{"INDEX", "SEQUENCE", "VIEW", "MATERIALIZED VIEW", "FOREIGN TABLE"} {
		for _, missing := range []bool{false, true} {
			prefix := "ALTER " + kind + " "
			if missing {
				prefix += "IF EXISTS "
			}
			t.Run(prefix, func(t *testing.T) {
				stmt := mustParseOne(t, prefix+"app.items SET (fillfactor = 70)").(*ast.AlterTableStmt)
				if stmt.Objtype != kind || stmt.MissingOk != missing || stmt.Table == nil || len(stmt.Table.Name.Parts) != 2 || stmt.Table.Name.Parts[1].Name != "items" || len(stmt.Specs) != 1 {
					t.Fatalf("relation change = %#v", stmt)
				}
			})
		}
	}
}

func TestAlterRoleSpellings(t *testing.T) {
	t.Parallel()
	for _, kind := range []string{"ROLE", "USER", "GROUP"} {
		for _, options := range []string{"WITH", "WITH LOGIN", "LOGIN"} {
			t.Run(kind+"/"+options, func(t *testing.T) {
				stmt := mustParseOne(t, "ALTER "+kind+" analyst "+options).(*ast.AlterUserStmt)
				if stmt.IsAlterRole != (kind != "USER") || stmt.Role == nil || stmt.Role.Rolename.Name != "analyst" || len(stmt.Specs) != 1 || stmt.Specs[0].User.Username != "analyst" {
					t.Fatalf("role change = %#v", stmt)
				}
				want := 1
				if options == "WITH" {
					want = 0
				}
				count := 0
				if stmt.RoleOptions != nil {
					count = len(stmt.RoleOptions.Items)
				}
				if count != want {
					t.Fatalf("options = %d, want %d", count, want)
				}
			})
		}
	}
}

func TestObjectExtensionDependencies(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name, target string
		kind         ast.ObjectType
	}{
		{"function", "FUNCTION app.f(integer)", ast.OBJECT_FUNCTION},
		{"procedure", "PROCEDURE app.p(integer)", ast.OBJECT_PROCEDURE},
		{"routine", "ROUTINE app.r(integer)", ast.OBJECT_ROUTINE},
		{"trigger", "TRIGGER tr ON app.items", ast.OBJECT_TRIGGER},
		{"materialized_view", "MATERIALIZED VIEW app.items", ast.OBJECT_MATVIEW},
		{"index", "INDEX app.items", ast.OBJECT_INDEX},
	} {
		for _, remove := range []bool{false, true} {
			modifier := ""
			if remove {
				modifier = "NO "
			}
			t.Run(tc.name+"/"+modifier, func(t *testing.T) {
				stmt := mustParseOne(t, "ALTER "+tc.target+" "+modifier+"DEPENDS ON EXTENSION addon").(*ast.AlterObjectDependsStmt)
				if stmt.ObjectType != tc.kind || stmt.Remove != remove || stmt.Extname == nil || stmt.Extname.(*ast.String).Str != "addon" {
					t.Fatalf("dependency = %#v", stmt)
				}
				if strings.Contains(tc.target, "items") && (stmt.Relation == nil || len(stmt.Relation.Name.Parts) != 2 || stmt.Relation.Name.Parts[1].Name != "items") {
					t.Fatalf("dependency relation = %#v", stmt.Relation)
				}
				if tc.kind == ast.OBJECT_FUNCTION || tc.kind == ast.OBJECT_PROCEDURE || tc.kind == ast.OBJECT_ROUTINE {
					object := stmt.Object.(*ast.ObjectWithArgs)
					if len(object.Objname.Items) != 2 || object.Objname.Items[0].(*ast.String).Str != "app" || len(object.Objargs.Items) != 1 {
						t.Fatalf("routine signature = %#v", object)
					}
				}
			})
		}
	}
}

func TestForeignTablePartitionVariants(t *testing.T) {
	t.Parallel()
	for _, missing := range []bool{false, true} {
		for _, partition := range []bool{false, true} {
			prefix := "CREATE FOREIGN TABLE "
			if missing {
				prefix += "IF NOT EXISTS "
			}
			body := "(id integer)"
			if partition {
				body = "PARTITION OF app.parent FOR VALUES FROM (1) TO (10)"
			}
			t.Run(prefix+body, func(t *testing.T) {
				stmt := mustParseOne(t, prefix+"app.child "+body+" SERVER remote OPTIONS (table_name 'source')").(*ast.CreateForeignTableStmt)
				if stmt.Servername != "remote" || stmt.Base.IfNotExists != missing || stmt.Base.Relation.Name.Parts[1].Name != "child" || len(stmt.Options.Items) != 1 {
					t.Fatalf("foreign table = %#v", stmt)
				}
				option := stmt.Options.Items[0].(*ast.DefElem)
				if option.Defname != "table_name" || option.Arg.(*ast.String).Str != "source" {
					t.Fatalf("foreign options = %#v", option)
				}
				if partition {
					bound := stmt.Base.Partbound.(*ast.PartitionBoundSpec)
					if bound.BoundType != "FROM" || len(bound.From) != 1 || len(bound.To) != 1 || len(stmt.Base.InhRelations.Items) != 1 {
						t.Fatalf("partition = %#v", stmt.Base)
					}
				} else if len(stmt.Base.TableElts.Items) != 1 || stmt.Base.Partbound != nil {
					t.Fatalf("columns = %#v", stmt.Base)
				}
			})
		}
	}
}

func TestSecurityLabelObjectKinds(t *testing.T) {
	t.Parallel()
	for _, kind := range []string{"TABLE", "SEQUENCE", "VIEW", "MATERIALIZED VIEW", "INDEX", "FOREIGN TABLE", "COLLATION", "CONVERSION", "SCHEMA", "DATABASE", "ROLE", "TABLESPACE", "SUBSCRIPTION", "PUBLICATION", "SERVER", "STATISTICS", "TEXT SEARCH PARSER", "TEXT SEARCH DICTIONARY", "TEXT SEARCH TEMPLATE", "TEXT SEARCH CONFIGURATION", "ACCESS METHOD"} {
		t.Run(kind, func(t *testing.T) {
			stmt := mustParseOne(t, "SECURITY LABEL FOR provider ON "+kind+" target IS 'classified'").(*ast.SecurityLabelStmt)
			if stmt.Provider != "provider" || stmt.ObjectType != kind || stmt.ObjectName != "target" || stmt.Label != "classified" {
				t.Fatalf("label = %#v", stmt)
			}
		})
	}
}

func TestSequenceLoggingOptions(t *testing.T) {
	t.Parallel()
	for _, mode := range []string{"LOGGED", "UNLOGGED"} {
		t.Run(mode, func(t *testing.T) {
			stmt := mustParseOne(t, "CREATE SEQUENCE app.counter "+mode).(*ast.CreateSequenceStmt)
			if len(stmt.Options.Items) != 1 {
				t.Fatalf("sequence options = %#v", stmt.Options)
			}
			option := stmt.Options.Items[0].(*ast.DefElem)
			if option.Defname != "logged" || option.Arg.(*ast.Boolean).Boolval != (mode == "LOGGED") {
				t.Fatalf("logging = %#v", option)
			}
		})
	}
}

func TestOnlyParenthesizedRelation(t *testing.T) {
	t.Parallel()
	stmt := mustParseOne(t, "ALTER TABLE ONLY (app.items) SET (fillfactor = 70)").(*ast.AlterTableStmt)
	if !stmt.Only || len(stmt.Table.Name.Parts) != 2 || stmt.Table.Name.Parts[0].Name != "app" || stmt.Table.Name.Parts[1].Name != "items" || len(stmt.Specs) != 1 {
		t.Fatalf("ONLY relation = %#v", stmt)
	}
}

func TestMoveAllTablespaceVariants(t *testing.T) {
	t.Parallel()
	for _, kind := range []string{"TABLE", "INDEX", "MATERIALIZED VIEW"} {
		for _, owned := range []bool{false, true} {
			owners := ""
			if owned {
				owners = " OWNED BY analyst, writer"
			}
			t.Run(kind+owners, func(t *testing.T) {
				stmt := mustParseOne(t, "ALTER "+kind+" ALL IN TABLESPACE oldspace"+owners+" SET TABLESPACE newspace NOWAIT").(*ast.AlterTableMoveAllStmt)
				if stmt.OrigTablespacename != "oldspace" || stmt.NewTablespacename != "newspace" || !stmt.Nowait {
					t.Fatalf("tablespace move = %#v", stmt)
				}
				if owned && (stmt.Roles == nil || len(stmt.Roles.Items) != 2) {
					t.Fatalf("owner filter = %#v", stmt.Roles)
				}
				if !owned && stmt.Roles != nil {
					t.Fatalf("unexpected owners = %#v", stmt.Roles)
				}
			})
		}
	}
}

func TestAlterColumnTypeSpellings(t *testing.T) {
	t.Parallel()
	for _, column := range []string{"", "COLUMN "} {
		for _, syntax := range []string{"TYPE", "SET DATA TYPE"} {
			for _, using := range []string{"", " USING old_value::text"} {
				t.Run(column+syntax+using, func(t *testing.T) {
					stmt := mustParseOne(t, "ALTER TABLE app.items ALTER "+column+"old_value "+syntax+" text COLLATE app.sorting"+using).(*ast.AlterTableStmt)
					if len(stmt.Specs) != 1 {
						t.Fatalf("spec count = %d", len(stmt.Specs))
					}
					spec := stmt.Specs[0]
					if spec.Tp != ast.AlterTableAlterColumnType || spec.OldColumnName.Name != "old_value" || len(spec.NewColumns) != 1 || spec.NewColumns[0].Type == nil {
						t.Fatalf("type change = %#v", spec)
					}
					options := spec.NewColumns[0].Options
					if len(options) != 1 || options[0].Tp != ast.ColumnOptionCollate || options[0].StrValue != "app.sorting" {
						t.Fatalf("collation = %#v", options)
					}
					if (spec.Def != nil) != (using != "") {
						t.Fatalf("USING expression = %#v", spec.Def)
					}
					if using != "" && spec.Def.(*ast.FuncCastExpr).Expr.(*ast.ColumnNameExpr).Name.Parts[0].Name != "old_value" {
						t.Fatalf("USING operand = %#v", spec.Def)
					}
				})
			}
		}
	}
}

func TestRenameRelationVariants(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		name string
		kind ast.ObjectType
	}{
		{"TABLE", ast.OBJECT_TABLE}, {"SEQUENCE", ast.OBJECT_SEQUENCE},
		{"VIEW", ast.OBJECT_VIEW}, {"MATERIALIZED VIEW", ast.OBJECT_MATVIEW},
		{"FOREIGN TABLE", ast.OBJECT_FOREIGN_TABLE},
	} {
		for _, missing := range []bool{false, true} {
			prefix := "ALTER " + tc.name + " "
			if missing {
				prefix += "IF EXISTS "
			}
			t.Run(prefix+"relation", func(t *testing.T) {
				stmt := mustParseOne(t, prefix+"app.items RENAME TO archived").(*ast.RenameStmt)
				if stmt.RenameType != tc.kind || stmt.MissingOk != missing || stmt.Newname != "archived" || len(stmt.Relation.Name.Parts) != 2 || stmt.Relation.Name.Parts[1].Name != "items" {
					t.Fatalf("rename = %#v", stmt)
				}
			})
			if tc.kind == ast.OBJECT_SEQUENCE || (missing && (tc.kind == ast.OBJECT_VIEW || tc.kind == ast.OBJECT_MATVIEW)) {
				continue
			}
			for _, column := range []string{"", "COLUMN "} {
				t.Run(prefix+"rename/"+column, func(t *testing.T) {
					stmt := mustParseOne(t, prefix+"app.items RENAME "+column+"old_value TO new_value").(*ast.RenameStmt)
					if stmt.RenameType != ast.OBJECT_COLUMN || stmt.RelationType != tc.kind || stmt.MissingOk != missing || stmt.Subname != "old_value" || stmt.Newname != "new_value" || stmt.Relation.Name.Parts[1].Name != "items" {
						t.Fatalf("column rename = %#v", stmt)
					}
				})
			}
		}
	}
}
