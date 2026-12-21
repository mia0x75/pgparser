// PostgreSQL AST nodes and their visitor and restore methods are maintained here.

package ast

import (
	"io"

	"github.com/mia0x75/parserkit/lex"

	"github.com/mia0x75/pgparser/format"
)

type CmdType int

type SetOperation int

type LimitOption int

type SortByDir int

type SortByNulls int

type SetQuantifier int

type BoolExprType int

type A_Expr_Kind int

type QuerySource int

type OverridingKind int

type OnCommitAction int

type ConstrType int

type CoercionForm int

type DropBehavior int

type ObjectType int

type SubLinkType int

type RoleSpecType int

type LockClauseStrength int

type LockWaitPolicy int

type CTEMaterialize int

type DiscardMode int

type VariableSetKind int

type RoleStmtType int

type FetchDirection int

type ImportForeignSchemaType int

type DefElemAction int

type PublicationObjSpecType int

type AlterSubscriptionType int

type AlterPublicationAction int

type CoercionContext int

type AlterTSConfigType int

type SVFOp int

type ParseLoc int

type Oid uint32

type List struct {
	node

	Items []Node
}

func (n *List) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *List) Accept(v Visitor) (Node, bool) {
	return n.accept(v, false, false)
}

func (n *List) accept(v Visitor, aggregateArgs, operatorArgs bool) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*List)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	for i0 := range n.Items {
		// CREATE AGGREGATE f(*) stores [nil, -1] in the argument list.
		if aggregateArgs && i0 == 0 && n.Items[0] == nil && len(n.Items) == 2 {
			if direct, ok := n.Items[1].(*Integer); ok && direct != nil && direct.Ival == -1 {
				continue
			}
		}
		// NONE is a missing operand, not a child node.
		if operatorArgs && n.Items[i0] == nil && len(n.Items) == 2 && nodePresent(n.Items[1-i0]) {
			continue
		}
		if !nodePresent(n.Items[i0]) {
			return n, false
		}
		updated, ok := n.Items[i0].Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Items[i0] = updated
	}
	return v.Leave(n)
}

type String struct {
	node
	Str string
}

func (n *String) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *String) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*String)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type Integer struct {
	node
	Ival int64
}

func (n *Integer) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *Integer) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*Integer)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type Float struct {
	node
	Fval string
}

func (n *Float) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *Float) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*Float)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type Boolean struct {
	node
	Boolval bool
}

func (n *Boolean) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *Boolean) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*Boolean)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type BitString struct {
	node
	Bsval string
}

func (n *BitString) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *BitString) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*BitString)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type CreateStmt struct {
	stmtNode
	Relation       *TableName
	TableElts      *List
	InhRelations   *List
	Partbound      Node
	Partspec       *PartitionSpec
	OfTypename     TypeNode
	Constraints    []*ColumnOption
	Options        *List
	OnCommit       OnCommitAction
	Tablespacename string
	AccessMethod   string
	IfNotExists    bool
}

func (n *CreateStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.OfTypename != nil {
		tp, ok := acceptTypeNode(v, n.OfTypename)
		if !ok {
			return n, false
		}
		n.OfTypename = tp
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.TableElts != nil {
		if !nodePresent(n.TableElts) {
			return n, false
		}
		updated, ok := n.TableElts.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.TableElts = replacement
	}
	if n.InhRelations != nil {
		if !nodePresent(n.InhRelations) {
			return n, false
		}
		updated, ok := n.InhRelations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.InhRelations = replacement
	}
	if n.Partbound != nil {
		if !nodePresent(n.Partbound) {
			return n, false
		}
		updated, ok := n.Partbound.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Partbound = updated
	}
	if n.Partspec != nil {
		if !nodePresent(n.Partspec) {
			return n, false
		}
		updated, ok := n.Partspec.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*PartitionSpec)
		if !ok {
			return n, false
		}
		n.Partspec = replacement
	}
	for i0 := range n.Constraints {
		if !nodePresent(n.Constraints[i0]) {
			return n, false
		}
		updated, ok := n.Constraints[i0].Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ColumnOption)
		if !ok {
			return n, false
		}
		n.Constraints[i0] = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type ViewStmt struct {
	stmtNode
	View            *TableName
	Aliases         *List
	Query           Node
	Replace         bool
	Options         *List
	WithCheckOption int
}

func (n *ViewStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ViewStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ViewStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.View != nil {
		if !nodePresent(n.View) {
			return n, false
		}
		updated, ok := n.View.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.View = replacement
	}
	if n.Aliases != nil {
		if !nodePresent(n.Aliases) {
			return n, false
		}
		updated, ok := n.Aliases.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Aliases = replacement
	}
	if n.Query != nil {
		if !nodePresent(n.Query) {
			return n, false
		}
		updated, ok := n.Query.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Query = updated
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type IndexStmt struct {
	stmtNode
	Idxname                     string
	Relation                    *TableName
	AccessMethod                string
	TableSpace                  string
	IndexParams                 *List
	IndexIncludingParams        *List
	Options                     *List
	WhereClause                 Node
	ExcludeOpNames              *List
	Idxcomment                  string
	IndexOid                    Oid
	OldNumber                   uint32
	OldCreateSubid              uint32
	OldFirstRelfilelocatorSubid uint32
	Unique                      bool
	Nulls_not_distinct          bool
	Primary                     bool
	Isconstraint                bool
	Deferrable                  bool
	Initdeferred                bool
	Transformed                 bool
	Concurrent                  bool
	IfNotExists                 bool
	ResetDefaultTblspc          bool
}

func (n *IndexStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *IndexStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*IndexStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.IndexParams != nil {
		if !nodePresent(n.IndexParams) {
			return n, false
		}
		updated, ok := n.IndexParams.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.IndexParams = replacement
	}
	if n.IndexIncludingParams != nil {
		if !nodePresent(n.IndexIncludingParams) {
			return n, false
		}
		updated, ok := n.IndexIncludingParams.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.IndexIncludingParams = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	if n.WhereClause != nil {
		if !nodePresent(n.WhereClause) {
			return n, false
		}
		updated, ok := n.WhereClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WhereClause = updated
	}
	if n.ExcludeOpNames != nil {
		if !nodePresent(n.ExcludeOpNames) {
			return n, false
		}
		updated, ok := n.ExcludeOpNames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ExcludeOpNames = replacement
	}
	return v.Leave(n)
}

type DropStmt struct {
	stmtNode
	Objects     []*TableName
	TargetNodes *List `json:",omitempty"` // Signatures or typed cast/transform targets.
	RemoveType  int
	Behavior    int
	Missing_ok  bool
	Concurrent  bool
	ObjectName  string `json:",omitempty"` // Policy or rule on Objects[0].
}

func (n *DropStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	for i0 := range n.Objects {
		if !nodePresent(n.Objects[i0]) {
			return n, false
		}
		updated, ok := n.Objects[i0].Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Objects[i0] = replacement
	}
	if n.TargetNodes != nil {
		updated, ok := n.TargetNodes.Accept(v)
		if !ok {
			return n, false
		}
		targets, ok := updated.(*List)
		if !ok || targets == nil {
			return n, false
		}
		n.TargetNodes = targets
	}
	return v.Leave(n)
}

type AlterTableCmd struct {
	node
	Subtype    int
	Name       string
	Num        int16
	Newowner   *RoleSpec
	Def        Node
	Behavior   int
	Missing_ok bool
}

func (n *AlterTableCmd) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterTableCmd) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterTableCmd)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Newowner != nil {
		if !nodePresent(n.Newowner) {
			return n, false
		}
		updated, ok := n.Newowner.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.Newowner = replacement
	}
	if n.Def != nil {
		if !nodePresent(n.Def) {
			return n, false
		}
		updated, ok := n.Def.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Def = updated
	}
	return v.Leave(n)
}

type AlterTableMoveAllStmt struct {
	stmtNode
	OrigTablespacename string
	ObjType            int
	Roles              *List
	NewTablespacename  string
	Nowait             bool
}

func (n *AlterTableMoveAllStmt) Restore(ctx *format.RestoreCtx) error {
	if n == nil || ctx == nil {
		return restoreNode(ctx, n)
	}
	return n.restore(ctx)
}

func (n *AlterTableMoveAllStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterTableMoveAllStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Roles != nil {
		if !nodePresent(n.Roles) {
			return n, false
		}
		updated, ok := n.Roles.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Roles = replacement
	}
	return v.Leave(n)
}

type RangeVar struct {
	node
	Catalogname    string
	Schemaname     string
	Relname        string
	Inh            bool
	Relpersistence byte
	Alias          *Alias
	Location       ParseLoc
}

func (n *RangeVar) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeVar) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeVar)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	return v.Leave(n)
}

type Alias struct {
	node
	Aliasname string
	Colnames  *List
}

func (n *Alias) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *Alias) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*Alias)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Colnames != nil {
		if !nodePresent(n.Colnames) {
			return n, false
		}
		updated, ok := n.Colnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Colnames = replacement
	}
	return v.Leave(n)
}

type IntoClause struct {
	node
	Rel            *TableName
	ColNames       *List
	AccessMethod   string
	Options        *List
	OnCommit       OnCommitAction
	TableSpaceName lex.Ident
	ViewQuery      Node
	SkipData       bool
}

func (n *IntoClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *IntoClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*IntoClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Rel != nil {
		if !nodePresent(n.Rel) {
			return n, false
		}
		updated, ok := n.Rel.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Rel = replacement
	}
	if n.ColNames != nil {
		if !nodePresent(n.ColNames) {
			return n, false
		}
		updated, ok := n.ColNames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ColNames = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	if n.ViewQuery != nil {
		if !nodePresent(n.ViewQuery) {
			return n, false
		}
		updated, ok := n.ViewQuery.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.ViewQuery = updated
	}
	return v.Leave(n)
}

type ColumnRef struct {
	exprNode
	Fields   *List
	Location ParseLoc
}

func (n *ColumnRef) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ColumnRef) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ColumnRef)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Fields != nil {
		if !nodePresent(n.Fields) {
			return n, false
		}
		updated, ok := n.Fields.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Fields = replacement
	}
	return v.Leave(n)
}

type ResTarget struct {
	node
	Name        string
	Indirection *List
	Val         Node
	Location    ParseLoc
}

func (n *ResTarget) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ResTarget) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ResTarget)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Indirection != nil {
		if !nodePresent(n.Indirection) {
			return n, false
		}
		updated, ok := n.Indirection.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Indirection = replacement
	}
	if n.Val != nil {
		if !nodePresent(n.Val) {
			return n, false
		}
		updated, ok := n.Val.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Val = updated
	}
	return v.Leave(n)
}

type MultiAssignRef struct {
	exprNode
	Source   Node
	Colno    int
	Ncolumns int
}

func (n *MultiAssignRef) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *MultiAssignRef) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*MultiAssignRef)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Source != nil {
		if !nodePresent(n.Source) {
			return n, false
		}
		updated, ok := n.Source.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Source = updated
	}
	return v.Leave(n)
}

type A_Expr struct {
	node
	Kind     A_Expr_Kind
	Name     *List
	Lexpr    Node
	Rexpr    Node
	Location ParseLoc
}

func (n *A_Expr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_Expr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_Expr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Name != nil {
		if !nodePresent(n.Name) {
			return n, false
		}
		updated, ok := n.Name.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Name = replacement
	}
	if n.Lexpr != nil {
		if !nodePresent(n.Lexpr) {
			return n, false
		}
		updated, ok := n.Lexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Lexpr = updated
	}
	if n.Rexpr != nil {
		if !nodePresent(n.Rexpr) {
			return n, false
		}
		updated, ok := n.Rexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Rexpr = updated
	}
	return v.Leave(n)
}

type A_Const struct {
	exprNode
	Isnull   bool
	Val      Node
	Location ParseLoc
}

func (n *A_Const) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_Const) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_Const)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Val != nil {
		if !nodePresent(n.Val) {
			return n, false
		}
		updated, ok := n.Val.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Val = updated
	}
	return v.Leave(n)
}

type TypeCast struct {
	exprNode
	Arg      Node
	TypeName TypeNode
	Location ParseLoc
}

func (n *TypeCast) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TypeCast) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TypeCast)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	return v.Leave(n)
}

type FuncCall struct {
	exprNode
	Funcname       *List
	Args           *List
	AggOrder       *List
	AggFilter      Node
	Over           Node
	AggWithinGroup bool
	AggStar        bool
	AggDistinct    bool
	FuncVariadic   bool
	FuncFormat     int
	Location       ParseLoc
}

func (n *FuncCall) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *FuncCall) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*FuncCall)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Funcname != nil {
		if !nodePresent(n.Funcname) {
			return n, false
		}
		updated, ok := n.Funcname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Funcname = replacement
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	if n.AggOrder != nil {
		if !nodePresent(n.AggOrder) {
			return n, false
		}
		updated, ok := n.AggOrder.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.AggOrder = replacement
	}
	if n.AggFilter != nil {
		if !nodePresent(n.AggFilter) {
			return n, false
		}
		updated, ok := n.AggFilter.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.AggFilter = updated
	}
	if n.Over != nil {
		if !nodePresent(n.Over) {
			return n, false
		}
		updated, ok := n.Over.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Over = updated
	}
	return v.Leave(n)
}

type NamedArgExpr struct {
	exprNode
	Arg       Node
	Name      string
	Argnumber int
	Location  ParseLoc
}

func (n *NamedArgExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *NamedArgExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*NamedArgExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	return v.Leave(n)
}

type TypeName struct {
	node
	Names       *List
	TypeOid     Oid
	Setof       bool
	PctType     bool
	Typmods     *List
	Typemod     int32
	ArrayBounds *List
	Location    ParseLoc
}

func (n *TypeName) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TypeName) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TypeName)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Names != nil {
		if !nodePresent(n.Names) {
			return n, false
		}
		updated, ok := n.Names.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Names = replacement
	}
	if n.Typmods != nil {
		if !nodePresent(n.Typmods) {
			return n, false
		}
		updated, ok := n.Typmods.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Typmods = replacement
	}
	if n.ArrayBounds != nil {
		if !nodePresent(n.ArrayBounds) {
			return n, false
		}
		updated, ok := n.ArrayBounds.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ArrayBounds = replacement
	}
	return v.Leave(n)
}

type SortBy struct {
	node
	Node        Node
	SortbyDir   SortByDir
	SortbyNulls SortByNulls
	UseOp       *List
	Location    ParseLoc
}

func (n *SortBy) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SortBy) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SortBy)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Node != nil {
		if !nodePresent(n.Node) {
			return n, false
		}
		updated, ok := n.Node.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Node = updated
	}
	if n.UseOp != nil {
		if !nodePresent(n.UseOp) {
			return n, false
		}
		updated, ok := n.UseOp.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.UseOp = replacement
	}
	return v.Leave(n)
}

type CommonTableExpr struct {
	node
	Ctename          string
	Aliascolnames    *List
	Ctematerialized  int
	Ctequery         Node
	SearchClause     Node
	CycleClause      Node
	Location         ParseLoc
	Cterecursive     bool
	Cterefcount      int
	Ctecolnames      *List
	Ctecoltypes      *List
	Ctecoltypmods    *List
	Ctecolcollations *List
}

func (n *CommonTableExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CommonTableExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CommonTableExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Aliascolnames != nil {
		if !nodePresent(n.Aliascolnames) {
			return n, false
		}
		updated, ok := n.Aliascolnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Aliascolnames = replacement
	}
	if n.Ctequery != nil {
		if !nodePresent(n.Ctequery) {
			return n, false
		}
		updated, ok := n.Ctequery.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Ctequery = updated
	}
	if n.SearchClause != nil {
		if !nodePresent(n.SearchClause) {
			return n, false
		}
		updated, ok := n.SearchClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.SearchClause = updated
	}
	if n.CycleClause != nil {
		if !nodePresent(n.CycleClause) {
			return n, false
		}
		updated, ok := n.CycleClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.CycleClause = updated
	}
	if n.Ctecolnames != nil {
		if !nodePresent(n.Ctecolnames) {
			return n, false
		}
		updated, ok := n.Ctecolnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Ctecolnames = replacement
	}
	if n.Ctecoltypes != nil {
		if !nodePresent(n.Ctecoltypes) {
			return n, false
		}
		updated, ok := n.Ctecoltypes.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Ctecoltypes = replacement
	}
	if n.Ctecoltypmods != nil {
		if !nodePresent(n.Ctecoltypmods) {
			return n, false
		}
		updated, ok := n.Ctecoltypmods.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Ctecoltypmods = replacement
	}
	if n.Ctecolcollations != nil {
		if !nodePresent(n.Ctecolcollations) {
			return n, false
		}
		updated, ok := n.Ctecolcollations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Ctecolcollations = replacement
	}
	return v.Leave(n)
}

type CTESearchClause struct {
	node
	SearchColList      *List
	SearchBreadthFirst bool
	SearchSeqColumn    string
	Location           ParseLoc
}

func (n *CTESearchClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CTESearchClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CTESearchClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.SearchColList != nil {
		if !nodePresent(n.SearchColList) {
			return n, false
		}
		updated, ok := n.SearchColList.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.SearchColList = replacement
	}
	return v.Leave(n)
}

type CTECycleClause struct {
	node
	CycleColList       *List
	CycleMarkColumn    string
	CycleMarkValue     Node
	CycleMarkDefault   Node
	CyclePathColumn    string
	CycleMarkType      Oid
	CycleMarkTypmod    int32
	CycleMarkCollation Oid
	CycleMarkNeop      Oid
	Location           ParseLoc
}

func (n *CTECycleClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CTECycleClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CTECycleClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.CycleColList != nil {
		if !nodePresent(n.CycleColList) {
			return n, false
		}
		updated, ok := n.CycleColList.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.CycleColList = replacement
	}
	if n.CycleMarkValue != nil {
		if !nodePresent(n.CycleMarkValue) {
			return n, false
		}
		updated, ok := n.CycleMarkValue.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.CycleMarkValue = updated
	}
	if n.CycleMarkDefault != nil {
		if !nodePresent(n.CycleMarkDefault) {
			return n, false
		}
		updated, ok := n.CycleMarkDefault.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.CycleMarkDefault = updated
	}
	return v.Leave(n)
}

type RoleSpec struct {
	node
	Roletype int
	Rolename lex.Ident
	Location ParseLoc
}

func (n *RoleSpec) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RoleSpec) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RoleSpec)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type CollateClause struct {
	exprNode
	Arg      Node
	Collname *List
	Location ParseLoc
}

func (n *CollateClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CollateClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CollateClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	if n.Collname != nil {
		if !nodePresent(n.Collname) {
			return n, false
		}
		updated, ok := n.Collname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Collname = replacement
	}
	return v.Leave(n)
}

type PartitionSpec struct {
	node
	Strategy   string
	PartParams *List
	Location   ParseLoc
}

func (n *PartitionSpec) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *PartitionSpec) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*PartitionSpec)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.PartParams != nil {
		if !nodePresent(n.PartParams) {
			return n, false
		}
		updated, ok := n.PartParams.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.PartParams = replacement
	}
	return v.Leave(n)
}

type PartitionElem struct {
	node
	Name      string
	Expr      Node
	Collation *List
	Opclass   *List
	Location  ParseLoc
}

func (n *PartitionElem) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *PartitionElem) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*PartitionElem)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.Collation != nil {
		if !nodePresent(n.Collation) {
			return n, false
		}
		updated, ok := n.Collation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Collation = replacement
	}
	if n.Opclass != nil {
		if !nodePresent(n.Opclass) {
			return n, false
		}
		updated, ok := n.Opclass.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opclass = replacement
	}
	return v.Leave(n)
}

type PartitionCmd struct {
	node
	Name       *TableName
	Bound      *PartitionBoundSpec
	Concurrent bool
}

func (n *PartitionCmd) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *PartitionCmd) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*PartitionCmd)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Name != nil {
		if !nodePresent(n.Name) {
			return n, false
		}
		updated, ok := n.Name.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Name = replacement
	}
	if n.Bound != nil {
		if !nodePresent(n.Bound) {
			return n, false
		}
		updated, ok := n.Bound.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*PartitionBoundSpec)
		if !ok {
			return n, false
		}
		n.Bound = replacement
	}
	return v.Leave(n)
}

type InferClause struct {
	node
	IndexElems  *List
	WhereClause Node
	Conname     string
	Location    ParseLoc
}

func (n *InferClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *InferClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*InferClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.IndexElems != nil {
		if !nodePresent(n.IndexElems) {
			return n, false
		}
		updated, ok := n.IndexElems.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.IndexElems = replacement
	}
	if n.WhereClause != nil {
		if !nodePresent(n.WhereClause) {
			return n, false
		}
		updated, ok := n.WhereClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WhereClause = updated
	}
	return v.Leave(n)
}

type DefElem struct {
	node
	Defnamespace string
	Defname      string
	Arg          Node
	Defaction    int
	Location     ParseLoc
	ExplicitNone bool `json:",omitempty"`
}

func (n *DefElem) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DefElem) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DefElem)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	return v.Leave(n)
}

type LockingClause struct {
	node
	LockedRels *List
	Strength   int
	WaitPolicy int

	fromCommaJoins []*Join
}

// RecordFromList retains the folded comma joins of this clause's SELECT.
func (n *LockingClause) RecordFromList(from FromClauseNode, size int) {
	clause, ok := from.(*FromClause)
	if !ok || clause == nil || size < 2 {
		return
	}
	var joins []*Join
	table := clause.Table
	for range size - 1 {
		join, ok := table.(*Join)
		if !ok || join == nil {
			return
		}
		joins = append(joins, join)
		table = join.Left
	}
	n.fromCommaJoins = joins
}

func (n *LockingClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *LockingClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*LockingClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.LockedRels != nil {
		if !nodePresent(n.LockedRels) {
			return n, false
		}
		updated, ok := n.LockedRels.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.LockedRels = replacement
	}
	return v.Leave(n)
}

type A_Star struct {
	node
}

func (n *A_Star) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_Star) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_Star)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type A_Indices struct {
	node
	IsSlice bool
	Lidx    Node
	Uidx    Node
}

func (n *A_Indices) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_Indices) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_Indices)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Lidx != nil {
		if !nodePresent(n.Lidx) {
			return n, false
		}
		updated, ok := n.Lidx.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Lidx = updated
	}
	if n.Uidx != nil {
		if !nodePresent(n.Uidx) {
			return n, false
		}
		updated, ok := n.Uidx.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Uidx = updated
	}
	return v.Leave(n)
}

type A_Indirection struct {
	exprNode
	Arg         Node
	Indirection *List
}

func (n *A_Indirection) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_Indirection) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_Indirection)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	if n.Indirection != nil {
		if !nodePresent(n.Indirection) {
			return n, false
		}
		updated, ok := n.Indirection.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Indirection = replacement
	}
	return v.Leave(n)
}

type WindowDef struct {
	node
	Name            string
	Refname         string
	PartitionClause *List
	OrderClause     *List
	FrameOptions    int
	StartOffset     Node
	EndOffset       Node
	Location        ParseLoc
}

func (n *WindowDef) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *WindowDef) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*WindowDef)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.PartitionClause != nil {
		if !nodePresent(n.PartitionClause) {
			return n, false
		}
		updated, ok := n.PartitionClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.PartitionClause = replacement
	}
	if n.OrderClause != nil {
		if !nodePresent(n.OrderClause) {
			return n, false
		}
		updated, ok := n.OrderClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.OrderClause = replacement
	}
	if n.StartOffset != nil {
		if !nodePresent(n.StartOffset) {
			return n, false
		}
		updated, ok := n.StartOffset.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.StartOffset = updated
	}
	if n.EndOffset != nil {
		if !nodePresent(n.EndOffset) {
			return n, false
		}
		updated, ok := n.EndOffset.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.EndOffset = updated
	}
	return v.Leave(n)
}

type JoinExpr struct {
	node
	Jointype    JoinType
	IsNatural   bool
	Larg        Node
	Rarg        Node
	UsingClause *List
	JoinUsing   *Alias
	Quals       Node
	Alias       *Alias
	Rtindex     int
}

func (n *JoinExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JoinExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JoinExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Larg != nil {
		if !nodePresent(n.Larg) {
			return n, false
		}
		updated, ok := n.Larg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Larg = updated
	}
	if n.Rarg != nil {
		if !nodePresent(n.Rarg) {
			return n, false
		}
		updated, ok := n.Rarg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Rarg = updated
	}
	if n.UsingClause != nil {
		if !nodePresent(n.UsingClause) {
			return n, false
		}
		updated, ok := n.UsingClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.UsingClause = replacement
	}
	if n.JoinUsing != nil {
		if !nodePresent(n.JoinUsing) {
			return n, false
		}
		updated, ok := n.JoinUsing.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.JoinUsing = replacement
	}
	if n.Quals != nil {
		if !nodePresent(n.Quals) {
			return n, false
		}
		updated, ok := n.Quals.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Quals = updated
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	return v.Leave(n)
}

type FromExpr struct {
	node
	Fromlist *List
	Quals    Node
}

func (n *FromExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *FromExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*FromExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Fromlist != nil {
		if !nodePresent(n.Fromlist) {
			return n, false
		}
		updated, ok := n.Fromlist.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Fromlist = replacement
	}
	if n.Quals != nil {
		if !nodePresent(n.Quals) {
			return n, false
		}
		updated, ok := n.Quals.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Quals = updated
	}
	return v.Leave(n)
}

type IndexElem struct {
	node
	Name          string
	Expr          Node
	Indexcolname  string
	Collation     *List
	Opclass       *List
	Opclassopts   *List
	Ordering      SortByDir
	NullsOrdering SortByNulls
}

func (n *IndexElem) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *IndexElem) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*IndexElem)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.Collation != nil {
		if !nodePresent(n.Collation) {
			return n, false
		}
		updated, ok := n.Collation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Collation = replacement
	}
	if n.Opclass != nil {
		if !nodePresent(n.Opclass) {
			return n, false
		}
		updated, ok := n.Opclass.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opclass = replacement
	}
	if n.Opclassopts != nil {
		if !nodePresent(n.Opclassopts) {
			return n, false
		}
		updated, ok := n.Opclassopts.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opclassopts = replacement
	}
	return v.Leave(n)
}

type ParamRef struct {
	exprNode
	Number   int
	Location ParseLoc
}

func (n *ParamRef) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ParamRef) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ParamRef)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type CurrentOfExpr struct {
	exprNode
	CvarNo      int
	CursorName  string
	CursorParam int
}

func (n *CurrentOfExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CurrentOfExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CurrentOfExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type SubLink struct {
	exprNode
	SubLinkType int
	SubLinkId   int
	Testexpr    Node
	OperName    *List
	Subselect   Node
	Location    ParseLoc
}

func (n *SubLink) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SubLink) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SubLink)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Testexpr != nil {
		if !nodePresent(n.Testexpr) {
			return n, false
		}
		updated, ok := n.Testexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Testexpr = updated
	}
	if n.OperName != nil {
		if !nodePresent(n.OperName) {
			return n, false
		}
		updated, ok := n.OperName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.OperName = replacement
	}
	if n.Subselect != nil {
		if !nodePresent(n.Subselect) {
			return n, false
		}
		updated, ok := n.Subselect.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Subselect = updated
	}
	return v.Leave(n)
}

type BoolExpr struct {
	exprNode
	Boolop   BoolExprType
	Args     *List
	Location ParseLoc
}

func (n *BoolExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *BoolExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*BoolExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type NullTestType int

type NullTest struct {
	exprNode
	Arg          Node
	Nulltesttype NullTestType
	Argisrow     bool
	Location     ParseLoc
}

func (n *NullTest) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *NullTest) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*NullTest)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	return v.Leave(n)
}

type BoolTestType int

type BooleanTest struct {
	exprNode
	Arg          Node
	Booltesttype BoolTestType
	Location     ParseLoc
}

func (n *BooleanTest) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *BooleanTest) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*BooleanTest)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Arg = updated
	}
	return v.Leave(n)
}

type RangeSubselect struct {
	node
	Lateral  bool
	Subquery Node
	Alias    *Alias
}

func (n *RangeSubselect) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeSubselect) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeSubselect)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Subquery != nil {
		if !nodePresent(n.Subquery) {
			return n, false
		}
		updated, ok := n.Subquery.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Subquery = updated
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	return v.Leave(n)
}

type RangeFunction struct {
	node
	Lateral    bool
	Ordinality bool
	IsRowsfrom bool
	Functions  *List
	Alias      *Alias
	Coldeflist *List
}

func (n *RangeFunction) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeFunction) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeFunction)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Functions != nil {
		if !nodePresent(n.Functions) {
			return n, false
		}
		updated, ok := n.Functions.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Functions = replacement
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	if n.Coldeflist != nil {
		if !nodePresent(n.Coldeflist) {
			return n, false
		}
		updated, ok := n.Coldeflist.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Coldeflist = replacement
	}
	return v.Leave(n)
}

type RangeTableSample struct {
	node
	Relation   Node
	Method     *List
	Args       *List
	Repeatable Node
	Location   ParseLoc
}

func (n *RangeTableSample) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeTableSample) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeTableSample)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Relation = updated
	}
	if n.Method != nil {
		if !nodePresent(n.Method) {
			return n, false
		}
		updated, ok := n.Method.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Method = replacement
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	if n.Repeatable != nil {
		if !nodePresent(n.Repeatable) {
			return n, false
		}
		updated, ok := n.Repeatable.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Repeatable = updated
	}
	return v.Leave(n)
}

type TableLikeClause struct {
	node
	Relation         *TableName
	Options          uint32
	RelationOid      Oid
	Columns          *List
	AncillaryData    *List
	PrecedingColumns int `json:",omitempty"`
}

func (n *TableLikeClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TableLikeClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TableLikeClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	if n.AncillaryData != nil {
		if !nodePresent(n.AncillaryData) {
			return n, false
		}
		updated, ok := n.AncillaryData.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.AncillaryData = replacement
	}
	return v.Leave(n)
}

type CaseWhen struct {
	exprNode
	Expr     Node
	Result   Node
	Location ParseLoc
}

func (n *CaseWhen) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CaseWhen) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CaseWhen)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.Result != nil {
		if !nodePresent(n.Result) {
			return n, false
		}
		updated, ok := n.Result.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Result = updated
	}
	return v.Leave(n)
}

type CoalesceExpr struct {
	node
	Coalescetype   Oid
	Coalescecollid Oid
	Args           *List
	Location       ParseLoc
}

func (n *CoalesceExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CoalesceExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CoalesceExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type MinMaxExpr struct {
	exprNode
	Minmaxtype   Oid
	Minmaxcollid Oid
	Op           MinMaxOp
	Args         *List
	Location     ParseLoc
}

func (n *MinMaxExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *MinMaxExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*MinMaxExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type MinMaxOp int

type NullIfExpr struct {
	node
	Opno         Oid
	Opfuncid     Oid
	Opresulttype Oid
	Opretset     bool
	Opcollid     Oid
	Inputcollid  Oid
	Args         *List
	Location     ParseLoc
}

func (n *NullIfExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *NullIfExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*NullIfExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type A_ArrayExpr struct {
	exprNode
	Elements *List
	Location ParseLoc
}

func (n *A_ArrayExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *A_ArrayExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*A_ArrayExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Elements != nil {
		if !nodePresent(n.Elements) {
			return n, false
		}
		updated, ok := n.Elements.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Elements = replacement
	}
	return v.Leave(n)
}

type GroupingFunc struct {
	exprNode
	Args        *List
	Refs        *List
	Agglevelsup uint32
	Location    ParseLoc
}

func (n *GroupingFunc) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *GroupingFunc) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*GroupingFunc)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	if n.Refs != nil {
		if !nodePresent(n.Refs) {
			return n, false
		}
		updated, ok := n.Refs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Refs = replacement
	}
	return v.Leave(n)
}

type GroupingSetKind int

type WindowClause struct {
	node
	Name              string
	Refname           string
	PartitionClause   *List
	OrderClause       *List
	FrameOptions      int
	StartOffset       Node
	EndOffset         Node
	RunCondition      *List
	StartInRangeFunc  Oid
	EndInRangeFunc    Oid
	InRangeColl       Oid
	InRangeAsc        bool
	InRangeNullsFirst bool
	Winref            uint32
	Copiedorder       bool
}

func (n *WindowClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *WindowClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*WindowClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.PartitionClause != nil {
		if !nodePresent(n.PartitionClause) {
			return n, false
		}
		updated, ok := n.PartitionClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.PartitionClause = replacement
	}
	if n.OrderClause != nil {
		if !nodePresent(n.OrderClause) {
			return n, false
		}
		updated, ok := n.OrderClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.OrderClause = replacement
	}
	if n.StartOffset != nil {
		if !nodePresent(n.StartOffset) {
			return n, false
		}
		updated, ok := n.StartOffset.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.StartOffset = updated
	}
	if n.EndOffset != nil {
		if !nodePresent(n.EndOffset) {
			return n, false
		}
		updated, ok := n.EndOffset.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.EndOffset = updated
	}
	if n.RunCondition != nil {
		if !nodePresent(n.RunCondition) {
			return n, false
		}
		updated, ok := n.RunCondition.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.RunCondition = replacement
	}
	return v.Leave(n)
}

type MergeMatchKind int

type TruncateStmt struct {
	stmtNode
	Relations   *List
	RestartSeqs bool
	Behavior    DropBehavior
}

func (n *TruncateStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TruncateStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TruncateStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relations != nil {
		if !nodePresent(n.Relations) {
			return n, false
		}
		updated, ok := n.Relations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Relations = replacement
	}
	return v.Leave(n)
}

type CreateSeqStmt struct {
	stmtNode
	Sequence    *TableName
	Options     *List
	OwnerId     Oid
	ForIdentity bool
	IfNotExists bool
}

func (n *CreateSeqStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateSeqStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateSeqStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Sequence != nil {
		if !nodePresent(n.Sequence) {
			return n, false
		}
		updated, ok := n.Sequence.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Sequence = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterSeqStmt struct {
	stmtNode
	Sequence    *TableName
	Options     *List
	ForIdentity bool
	MissingOk   bool
}

func (n *AlterSeqStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterSeqStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterSeqStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Sequence != nil {
		if !nodePresent(n.Sequence) {
			return n, false
		}
		updated, ok := n.Sequence.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Sequence = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type FunctionParameter struct {
	node
	Name       string
	ArgType    TypeNode
	Mode       FunctionParameterMode
	Defexpr    Node
	ExplicitIn bool `json:",omitempty"`
}

func (n *FunctionParameter) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *FunctionParameter) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*FunctionParameter)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.ArgType != nil {
		tp, ok := acceptTypeNode(v, n.ArgType)
		if !ok {
			return n, false
		}
		n.ArgType = tp
	}
	if n.Defexpr != nil {
		if !nodePresent(n.Defexpr) {
			return n, false
		}
		updated, ok := n.Defexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Defexpr = updated
	}
	return v.Leave(n)
}

type FunctionParameterMode byte

type CreateEnumStmt struct {
	stmtNode
	TypeName *TableName
	Vals     *List
}

func (n *CreateEnumStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateEnumStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateEnumStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		if !nodePresent(n.TypeName) {
			return n, false
		}
		updated, ok := n.TypeName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.TypeName = replacement
	}
	if n.Vals != nil {
		if !nodePresent(n.Vals) {
			return n, false
		}
		updated, ok := n.Vals.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Vals = replacement
	}
	return v.Leave(n)
}

type AlterEnumStmt struct {
	stmtNode
	Typname            *List
	Oldval             string
	HasOldval          bool `json:",omitempty"`
	Newval             string
	NewvalNeighbor     string
	HasNeighbor        bool `json:",omitempty"`
	NewvalIsAfter      bool
	SkipIfNewvalExists bool
}

func (n *AlterEnumStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterEnumStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterEnumStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Typname != nil {
		if !nodePresent(n.Typname) {
			return n, false
		}
		updated, ok := n.Typname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Typname = replacement
	}
	return v.Leave(n)
}

type CreateDomainStmt struct {
	stmtNode
	Domainname  *List
	Typname     TypeNode
	CollClause  *CollateClause
	Constraints []*ColumnOption
}

func (n *CreateDomainStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateDomainStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateDomainStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Typname != nil {
		tp, ok := acceptTypeNode(v, n.Typname)
		if !ok {
			return n, false
		}
		n.Typname = tp
	}
	if n.Domainname != nil {
		if !nodePresent(n.Domainname) {
			return n, false
		}
		updated, ok := n.Domainname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Domainname = replacement
	}
	if n.CollClause != nil {
		if !nodePresent(n.CollClause) {
			return n, false
		}
		updated, ok := n.CollClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*CollateClause)
		if !ok {
			return n, false
		}
		n.CollClause = replacement
	}
	for i0 := range n.Constraints {
		if !nodePresent(n.Constraints[i0]) {
			return n, false
		}
		updated, ok := n.Constraints[i0].Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ColumnOption)
		if !ok {
			return n, false
		}
		n.Constraints[i0] = replacement
	}
	return v.Leave(n)
}

type AlterDomainStmt struct {
	stmtNode
	Subtype   byte
	Typname   *List
	Name      string
	Def       Node
	Behavior  DropBehavior
	MissingOk bool
}

func (n *AlterDomainStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterDomainStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterDomainStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Typname != nil {
		if !nodePresent(n.Typname) {
			return n, false
		}
		updated, ok := n.Typname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Typname = replacement
	}
	if n.Def != nil {
		if !nodePresent(n.Def) {
			return n, false
		}
		updated, ok := n.Def.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Def = updated
	}
	return v.Leave(n)
}

type CreateTrigStmt struct {
	stmtNode
	Replace        bool
	IsConstraint   bool
	Trigname       string
	Relation       *TableName
	Funcname       *List
	Args           *List
	Row            bool
	Timing         int16
	Events         int16
	Columns        *List
	WhenClause     Node
	TransitionRels *List
	Deferrable     bool
	Initdeferred   bool
	Constrrel      *RangeVar
	RepeatedEvents int16 `json:",omitempty"`
}

func (n *CreateTrigStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateTrigStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateTrigStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Funcname != nil {
		if !nodePresent(n.Funcname) {
			return n, false
		}
		updated, ok := n.Funcname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Funcname = replacement
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	if n.WhenClause != nil {
		if !nodePresent(n.WhenClause) {
			return n, false
		}
		updated, ok := n.WhenClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WhenClause = updated
	}
	if n.TransitionRels != nil {
		if !nodePresent(n.TransitionRels) {
			return n, false
		}
		updated, ok := n.TransitionRels.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.TransitionRels = replacement
	}
	if n.Constrrel != nil {
		if !nodePresent(n.Constrrel) {
			return n, false
		}
		updated, ok := n.Constrrel.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RangeVar)
		if !ok {
			return n, false
		}
		n.Constrrel = replacement
	}
	return v.Leave(n)
}

type GrantTargetType int

type AccessPriv struct {
	node
	PrivName string
	Cols     *List
}

func (n *AccessPriv) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AccessPriv) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AccessPriv)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Cols != nil {
		if !nodePresent(n.Cols) {
			return n, false
		}
		updated, ok := n.Cols.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Cols = replacement
	}
	return v.Leave(n)
}

type CreateTableAsStmt struct {
	stmtNode
	Query        Node
	Into         *IntoClause
	Objtype      string
	IsSelectInto bool
	IfNotExists  bool
}

func (n *CreateTableAsStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateTableAsStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateTableAsStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Query != nil {
		if !nodePresent(n.Query) {
			return n, false
		}
		updated, ok := n.Query.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Query = updated
	}
	if n.Into != nil {
		if !nodePresent(n.Into) {
			return n, false
		}
		updated, ok := n.Into.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*IntoClause)
		if !ok {
			return n, false
		}
		n.Into = replacement
	}
	return v.Leave(n)
}

type VacuumRelation struct {
	node
	Relation *TableName
	Oid      Oid
	VaCols   *List
}

func (n *VacuumRelation) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *VacuumRelation) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*VacuumRelation)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.VaCols != nil {
		if !nodePresent(n.VaCols) {
			return n, false
		}
		updated, ok := n.VaCols.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.VaCols = replacement
	}
	return v.Leave(n)
}

type TransactionStmt struct {
	stmtNode
	Kind      TransactionStmtKind
	Options   *List
	Savepoint string
	Gid       string
	Chain     bool
	Location  ParseLoc
}

func (n *TransactionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TransactionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TransactionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type TransactionStmtKind int

type LockStmt struct {
	stmtNode
	Relations *List
	Mode      int
	Nowait    bool
}

func (n *LockStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *LockStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*LockStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relations != nil {
		if !nodePresent(n.Relations) {
			return n, false
		}
		updated, ok := n.Relations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Relations = replacement
	}
	return v.Leave(n)
}

type SetOperationStmt struct {
	node
	Op            SetOperation
	All           bool
	Larg          Node
	Rarg          Node
	ColTypes      *List
	ColTypmods    *List
	ColCollations *List
	GroupClauses  *List
}

func (n *SetOperationStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SetOperationStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SetOperationStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Larg != nil {
		if !nodePresent(n.Larg) {
			return n, false
		}
		updated, ok := n.Larg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Larg = updated
	}
	if n.Rarg != nil {
		if !nodePresent(n.Rarg) {
			return n, false
		}
		updated, ok := n.Rarg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Rarg = updated
	}
	if n.ColTypes != nil {
		if !nodePresent(n.ColTypes) {
			return n, false
		}
		updated, ok := n.ColTypes.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ColTypes = replacement
	}
	if n.ColTypmods != nil {
		if !nodePresent(n.ColTypmods) {
			return n, false
		}
		updated, ok := n.ColTypmods.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ColTypmods = replacement
	}
	if n.ColCollations != nil {
		if !nodePresent(n.ColCollations) {
			return n, false
		}
		updated, ok := n.ColCollations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ColCollations = replacement
	}
	if n.GroupClauses != nil {
		if !nodePresent(n.GroupClauses) {
			return n, false
		}
		updated, ok := n.GroupClauses.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.GroupClauses = replacement
	}
	return v.Leave(n)
}

type SortGroupClause struct {
	node
	TleSortGroupRef uint32
	Eqop            Oid
	Sortop          Oid
	Nulls_first     bool
	Hashable        bool
}

func (n *SortGroupClause) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SortGroupClause) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SortGroupClause)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type RenameStmt struct {
	stmtNode
	RenameType   ObjectType
	RelationType ObjectType
	Relation     *TableName
	Only         bool `json:",omitempty"`
	Object       Node
	Subname      string
	Newname      string
	Behavior     DropBehavior
	MissingOk    bool
}

func (n *RenameStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RenameStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RenameStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	return v.Leave(n)
}

type AlterObjectSchemaStmt struct {
	stmtNode
	ObjectType ObjectType
	Relation   *TableName
	Only       bool `json:",omitempty"`
	Object     Node
	Newschema  string
	MissingOk  bool
}

func (n *AlterObjectSchemaStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterObjectSchemaStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterObjectSchemaStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	return v.Leave(n)
}

type AlterOwnerStmt struct {
	stmtNode
	ObjectType ObjectType
	Relation   *TableName
	Object     Node
	Newowner   *RoleSpec
}

func (n *AlterOwnerStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterOwnerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterOwnerStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	if n.Newowner != nil {
		if !nodePresent(n.Newowner) {
			return n, false
		}
		updated, ok := n.Newowner.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.Newowner = replacement
	}
	return v.Leave(n)
}

type ReindexObjectType int

type CheckPointStmt struct {
	stmtNode
}

func (n *CheckPointStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CheckPointStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CheckPointStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type ClosePortalStmt struct {
	stmtNode
	Portalname string
}

func (n *ClosePortalStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ClosePortalStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ClosePortalStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type ConstraintsSetStmt struct {
	stmtNode
	Names       *List // Qualified RangeVar names, or nil for ALL.
	Constraints []*ColumnOption
	Deferred    bool
}

func (n *ConstraintsSetStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ConstraintsSetStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ConstraintsSetStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Names != nil {
		updated, ok := n.Names.Accept(v)
		names, valid := updated.(*List)
		if !ok || !valid || names == nil {
			return n, false
		}
		n.Names = names
	}
	for i0 := range n.Constraints {
		if !nodePresent(n.Constraints[i0]) {
			return n, false
		}
		updated, ok := n.Constraints[i0].Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ColumnOption)
		if !ok {
			return n, false
		}
		n.Constraints[i0] = replacement
	}
	return v.Leave(n)
}

type VariableSetStmt struct {
	stmtNode
	Kind    VariableSetKind
	Name    string
	Args    *List
	IsLocal bool
}

func (n *VariableSetStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *VariableSetStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*VariableSetStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type VariableShowStmt struct {
	stmtNode
	Name string
}

func (n *VariableShowStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *VariableShowStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*VariableShowStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type SecLabelStmt struct {
	stmtNode

	// ObjectType is the kind of the labeled object.
	ObjectType ObjectTypeType
	Objtype    string
	Object     Node
	Provider   string
	Label      string
}

func (n *SecLabelStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SecLabelStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SecLabelStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	return v.Leave(n)
}

type CreateRoleStmt struct {
	stmtNode
	StmtType RoleStmtType
	Role     string
	Options  *List
}

func (n *CreateRoleStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateRoleStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateRoleStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterRoleStmt struct {
	stmtNode
	Role    *RoleSpec
	Options *List
	Action  int
}

func (n *AlterRoleStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterRoleStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterRoleStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Role != nil {
		if !nodePresent(n.Role) {
			return n, false
		}
		updated, ok := n.Role.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.Role = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterRoleSetStmt struct {
	stmtNode
	Role     *RoleSpec
	Database string
	Setstmt  Node
}

func (n *AlterRoleSetStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterRoleSetStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterRoleSetStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Role != nil {
		if !nodePresent(n.Role) {
			return n, false
		}
		updated, ok := n.Role.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.Role = replacement
	}
	if n.Setstmt != nil {
		if !nodePresent(n.Setstmt) {
			return n, false
		}
		updated, ok := n.Setstmt.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Setstmt = updated
	}
	return v.Leave(n)
}

type DropRoleStmt struct {
	stmtNode
	Roles     *List
	MissingOk bool
}

func (n *DropRoleStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropRoleStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropRoleStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Roles != nil {
		if !nodePresent(n.Roles) {
			return n, false
		}
		updated, ok := n.Roles.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Roles = replacement
	}
	return v.Leave(n)
}

type CreatedbStmt struct {
	stmtNode
	Dbname  string
	Options *List
}

func (n *CreatedbStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreatedbStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreatedbStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterDatabaseSetStmt struct {
	stmtNode
	Dbname  lex.Ident
	Setstmt Node
}

func (n *AlterDatabaseSetStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterDatabaseSetStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterDatabaseSetStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Setstmt != nil {
		if !nodePresent(n.Setstmt) {
			return n, false
		}
		updated, ok := n.Setstmt.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Setstmt = updated
	}
	return v.Leave(n)
}

type DropdbStmt struct {
	stmtNode
	Dbname    lex.Ident
	MissingOk bool
	Options   *List
}

func (n *DropdbStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropdbStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropdbStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterSystemStmt struct {
	stmtNode
	Setstmt Node
}

func (n *AlterSystemStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterSystemStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterSystemStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Setstmt != nil {
		if !nodePresent(n.Setstmt) {
			return n, false
		}
		updated, ok := n.Setstmt.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Setstmt = updated
	}
	return v.Leave(n)
}

type AlterCollationStmt struct {
	stmtNode
	Collname *List
}

func (n *AlterCollationStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterCollationStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterCollationStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Collname != nil {
		if !nodePresent(n.Collname) {
			return n, false
		}
		updated, ok := n.Collname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Collname = replacement
	}
	return v.Leave(n)
}

type DefineStmt struct {
	stmtNode
	Kind        ObjectType
	Oldstyle    bool
	Defnames    *List
	Args        *List
	Definition  *List
	IfNotExists bool
	Replace     bool
}

func (n *DefineStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DefineStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DefineStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Defnames != nil {
		if !nodePresent(n.Defnames) {
			return n, false
		}
		updated, ok := n.Defnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Defnames = replacement
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.accept(v, n.Kind == OBJECT_AGGREGATE, false)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	if n.Definition != nil {
		if !nodePresent(n.Definition) {
			return n, false
		}
		updated, ok := n.Definition.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Definition = replacement
	}
	return v.Leave(n)
}

type CompositeTypeStmt struct {
	stmtNode
	Typevar    *RangeVar
	Coldeflist *List
}

func (n *CompositeTypeStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CompositeTypeStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CompositeTypeStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Typevar != nil {
		if !nodePresent(n.Typevar) {
			return n, false
		}
		updated, ok := n.Typevar.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RangeVar)
		if !ok {
			return n, false
		}
		n.Typevar = replacement
	}
	if n.Coldeflist != nil {
		if !nodePresent(n.Coldeflist) {
			return n, false
		}
		updated, ok := n.Coldeflist.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Coldeflist = replacement
	}
	return v.Leave(n)
}

type CreateRangeStmt struct {
	stmtNode
	TypeName *TableName
	Params   *List
}

func (n *CreateRangeStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateRangeStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateRangeStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		if !nodePresent(n.TypeName) {
			return n, false
		}
		updated, ok := n.TypeName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.TypeName = replacement
	}
	if n.Params != nil {
		if !nodePresent(n.Params) {
			return n, false
		}
		updated, ok := n.Params.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Params = replacement
	}
	return v.Leave(n)
}

// SignatureArg retains written parameter syntax while Objargs owns the visited types.
type SignatureArg struct {
	Name       string
	Mode       FunctionParameterMode
	ExplicitIn bool
	OrderBy    bool
}

type ObjectWithArgs struct {
	node
	Objname         *List
	Objargs         *List
	ArgOptions      []SignatureArg `json:",omitempty"`
	ArgsUnspecified bool
	IsOperator      bool `json:",omitempty"`
}

func (n *ObjectWithArgs) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *ObjectWithArgs) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*ObjectWithArgs)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Objname != nil {
		if !nodePresent(n.Objname) {
			return n, false
		}
		updated, ok := n.Objname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Objname = replacement
	}
	if n.Objargs != nil {
		if !nodePresent(n.Objargs) {
			return n, false
		}
		updated, ok := n.Objargs.accept(v, false, n.IsOperator)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Objargs = replacement
	}
	return v.Leave(n)
}

type CreateEventTrigStmt struct {
	stmtNode
	Trigname   string
	Eventname  string
	Whenclause *List
	Funcname   *List
}

func (n *CreateEventTrigStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateEventTrigStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateEventTrigStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Whenclause != nil {
		if !nodePresent(n.Whenclause) {
			return n, false
		}
		updated, ok := n.Whenclause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Whenclause = replacement
	}
	if n.Funcname != nil {
		if !nodePresent(n.Funcname) {
			return n, false
		}
		updated, ok := n.Funcname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Funcname = replacement
	}
	return v.Leave(n)
}

type AlterEventTrigStmt struct {
	stmtNode
	Trigname  string
	Tgenabled byte
}

func (n *AlterEventTrigStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterEventTrigStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterEventTrigStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type RuleStmt struct {
	stmtNode
	Relation    *TableName
	Rulename    string
	WhereClause Node
	Event       CmdType
	Instead     bool
	Actions     *List
	Replace     bool
}

func (n *RuleStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RuleStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RuleStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.WhereClause != nil {
		if !nodePresent(n.WhereClause) {
			return n, false
		}
		updated, ok := n.WhereClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WhereClause = updated
	}
	if n.Actions != nil {
		if !nodePresent(n.Actions) {
			return n, false
		}
		updated, ok := n.Actions.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Actions = replacement
	}
	return v.Leave(n)
}

type CreatePLangStmt struct {
	stmtNode
	Replace     bool
	Plname      string
	Plhandler   *List
	Plinline    *List
	Plvalidator *List
	Pltrusted   bool
}

func (n *CreatePLangStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreatePLangStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreatePLangStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Plhandler != nil {
		if !nodePresent(n.Plhandler) {
			return n, false
		}
		updated, ok := n.Plhandler.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Plhandler = replacement
	}
	if n.Plinline != nil {
		if !nodePresent(n.Plinline) {
			return n, false
		}
		updated, ok := n.Plinline.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Plinline = replacement
	}
	if n.Plvalidator != nil {
		if !nodePresent(n.Plvalidator) {
			return n, false
		}
		updated, ok := n.Plvalidator.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Plvalidator = replacement
	}
	return v.Leave(n)
}

type TriggerTransition struct {
	node
	Name    string
	IsNew   bool
	IsTable bool
}

func (n *TriggerTransition) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *TriggerTransition) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*TriggerTransition)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type CreateFdwStmt struct {
	stmtNode
	Fdwname     string
	FuncOptions *List
	Options     *List
}

func (n *CreateFdwStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateFdwStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateFdwStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.FuncOptions != nil {
		if !nodePresent(n.FuncOptions) {
			return n, false
		}
		updated, ok := n.FuncOptions.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.FuncOptions = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterFdwStmt struct {
	stmtNode
	Fdwname     string
	FuncOptions *List
	Options     *List
}

func (n *AlterFdwStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterFdwStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterFdwStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.FuncOptions != nil {
		if !nodePresent(n.FuncOptions) {
			return n, false
		}
		updated, ok := n.FuncOptions.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.FuncOptions = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type CreateForeignServerStmt struct {
	stmtNode
	Servername  string
	Servertype  string
	Version     string
	Fdwname     string
	IfNotExists bool
	Options     *List
}

func (n *CreateForeignServerStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateForeignServerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateForeignServerStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterForeignServerStmt struct {
	stmtNode
	Servername string
	Version    string
	Options    *List
	HasVersion bool
}

func (n *AlterForeignServerStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterForeignServerStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterForeignServerStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type CreateForeignTableStmt struct {
	stmtNode
	Base       CreateStmt
	Servername string
	Options    *List
}

func (n *CreateForeignTableStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateForeignTableStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateForeignTableStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	updated, ok := (&n.Base).Accept(v)
	if !ok || !nodePresent(updated) {
		return n, false
	}
	replacement, ok := updated.(*CreateStmt)
	if !ok || replacement == nil {
		return n, false
	}
	n.Base = *replacement
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type CreateUserMappingStmt struct {
	stmtNode
	User        *RoleSpec
	Servername  string
	IfNotExists bool
	Options     *List
}

func (n *CreateUserMappingStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateUserMappingStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateUserMappingStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.User != nil {
		if !nodePresent(n.User) {
			return n, false
		}
		updated, ok := n.User.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.User = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterUserMappingStmt struct {
	stmtNode
	User       *RoleSpec
	Servername string
	Options    *List
}

func (n *AlterUserMappingStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterUserMappingStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterUserMappingStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.User != nil {
		if !nodePresent(n.User) {
			return n, false
		}
		updated, ok := n.User.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.User = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type DropUserMappingStmt struct {
	stmtNode
	User       *RoleSpec
	Servername string
	MissingOk  bool
}

func (n *DropUserMappingStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropUserMappingStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropUserMappingStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.User != nil {
		if !nodePresent(n.User) {
			return n, false
		}
		updated, ok := n.User.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RoleSpec)
		if !ok {
			return n, false
		}
		n.User = replacement
	}
	return v.Leave(n)
}

type CreateExtensionStmt struct {
	stmtNode
	Extname     string
	IfNotExists bool
	Options     *List
}

func (n *CreateExtensionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateExtensionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateExtensionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterExtensionStmt struct {
	stmtNode
	Extname string
	Options *List
}

func (n *AlterExtensionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterExtensionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterExtensionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterExtensionContentsStmt struct {
	stmtNode

	// ObjectType is the kind of the extension object.
	ObjectType ObjectTypeType
	Extname    string
	Action     int
	Objtype    string
	Object     Node
}

func (n *AlterExtensionContentsStmt) Restore(ctx *format.RestoreCtx) error {
	return restoreNode(ctx, n)
}

func (n *AlterExtensionContentsStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterExtensionContentsStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	return v.Leave(n)
}

type DropTableSpaceStmt struct {
	stmtNode
	Tablespacename string
	MissingOk      bool
}

func (n *DropTableSpaceStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropTableSpaceStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropTableSpaceStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type CreateAmStmt struct {
	stmtNode
	Amname      string
	HandlerName *List
	Amtype      byte
}

func (n *CreateAmStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateAmStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateAmStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.HandlerName != nil {
		if !nodePresent(n.HandlerName) {
			return n, false
		}
		updated, ok := n.HandlerName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.HandlerName = replacement
	}
	return v.Leave(n)
}

type CreatePolicyStmt struct {
	stmtNode
	PolicyName string
	Table      *RangeVar
	CmdName    string
	Permissive bool
	Roles      *List
	Qual       Node
	WithCheck  Node
}

func (n *CreatePolicyStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreatePolicyStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreatePolicyStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Table != nil {
		if !nodePresent(n.Table) {
			return n, false
		}
		updated, ok := n.Table.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RangeVar)
		if !ok {
			return n, false
		}
		n.Table = replacement
	}
	if n.Roles != nil {
		if !nodePresent(n.Roles) {
			return n, false
		}
		updated, ok := n.Roles.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Roles = replacement
	}
	if n.Qual != nil {
		if !nodePresent(n.Qual) {
			return n, false
		}
		updated, ok := n.Qual.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Qual = updated
	}
	if n.WithCheck != nil {
		if !nodePresent(n.WithCheck) {
			return n, false
		}
		updated, ok := n.WithCheck.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WithCheck = updated
	}
	return v.Leave(n)
}

type AlterPolicyStmt struct {
	stmtNode
	PolicyName string
	Table      *RangeVar
	Roles      *List
	Qual       Node
	WithCheck  Node
}

func (n *AlterPolicyStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterPolicyStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterPolicyStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Table != nil {
		if !nodePresent(n.Table) {
			return n, false
		}
		updated, ok := n.Table.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*RangeVar)
		if !ok {
			return n, false
		}
		n.Table = replacement
	}
	if n.Roles != nil {
		if !nodePresent(n.Roles) {
			return n, false
		}
		updated, ok := n.Roles.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Roles = replacement
	}
	if n.Qual != nil {
		if !nodePresent(n.Qual) {
			return n, false
		}
		updated, ok := n.Qual.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Qual = updated
	}
	if n.WithCheck != nil {
		if !nodePresent(n.WithCheck) {
			return n, false
		}
		updated, ok := n.WithCheck.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WithCheck = updated
	}
	return v.Leave(n)
}

type CreatePublicationStmt struct {
	stmtNode
	Pubname      string
	Options      *List
	Pubobjects   *List
	ForAllTables bool
}

func (n *CreatePublicationStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreatePublicationStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreatePublicationStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	if n.Pubobjects != nil {
		if !nodePresent(n.Pubobjects) {
			return n, false
		}
		updated, ok := n.Pubobjects.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Pubobjects = replacement
	}
	return v.Leave(n)
}

type AlterPublicationStmt struct {
	stmtNode
	Pubname      string
	Options      *List
	Pubobjects   *List
	ForAllTables bool
	Action       DefElemAction
}

func (n *AlterPublicationStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterPublicationStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterPublicationStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	if n.Pubobjects != nil {
		if !nodePresent(n.Pubobjects) {
			return n, false
		}
		updated, ok := n.Pubobjects.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Pubobjects = replacement
	}
	return v.Leave(n)
}

type PublicationObjSpec struct {
	node
	Pubobjtype PublicationObjSpecType
	Name       string
	Pubtable   *PublicationTable
	Location   ParseLoc
}

func (n *PublicationObjSpec) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *PublicationObjSpec) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*PublicationObjSpec)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Pubtable != nil {
		if !nodePresent(n.Pubtable) {
			return n, false
		}
		updated, ok := n.Pubtable.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*PublicationTable)
		if !ok {
			return n, false
		}
		n.Pubtable = replacement
	}
	return v.Leave(n)
}

type PublicationTable struct {
	node
	Only        bool `json:",omitempty"`
	Relation    *TableName
	WhereClause Node
	Columns     *List
}

func (n *PublicationTable) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *PublicationTable) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*PublicationTable)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.WhereClause != nil {
		if !nodePresent(n.WhereClause) {
			return n, false
		}
		updated, ok := n.WhereClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.WhereClause = updated
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	return v.Leave(n)
}

type CreateSubscriptionStmt struct {
	stmtNode
	Subname     string
	Conninfo    string
	Publication *List
	Options     *List
}

func (n *CreateSubscriptionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateSubscriptionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateSubscriptionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Publication != nil {
		if !nodePresent(n.Publication) {
			return n, false
		}
		updated, ok := n.Publication.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Publication = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterSubscriptionStmt struct {
	stmtNode
	Kind        AlterSubscriptionType
	Subname     string
	Conninfo    string
	Publication *List
	Options     *List
}

func (n *AlterSubscriptionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterSubscriptionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterSubscriptionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Publication != nil {
		if !nodePresent(n.Publication) {
			return n, false
		}
		updated, ok := n.Publication.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Publication = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type DropSubscriptionStmt struct {
	stmtNode
	Subname   string
	MissingOk bool
	Behavior  DropBehavior
}

func (n *DropSubscriptionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *DropSubscriptionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*DropSubscriptionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type AlterObjectDependsStmt struct {
	stmtNode
	ObjectType ObjectType
	Relation   *TableName
	Object     Node
	Extname    Node
	Remove     bool
}

func (n *AlterObjectDependsStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterObjectDependsStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterObjectDependsStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Relation != nil {
		if !nodePresent(n.Relation) {
			return n, false
		}
		updated, ok := n.Relation.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.Relation = replacement
	}
	if n.Object != nil {
		if !nodePresent(n.Object) {
			return n, false
		}
		updated, ok := n.Object.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Object = updated
	}
	if n.Extname != nil {
		if !nodePresent(n.Extname) {
			return n, false
		}
		updated, ok := n.Extname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Extname = updated
	}
	return v.Leave(n)
}

type AlterOperatorStmt struct {
	stmtNode
	Opername *ObjectWithArgs
	Options  *List
}

func (n *AlterOperatorStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterOperatorStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterOperatorStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Opername != nil {
		if !nodePresent(n.Opername) {
			return n, false
		}
		updated, ok := n.Opername.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ObjectWithArgs)
		if !ok {
			return n, false
		}
		n.Opername = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterTypeStmt struct {
	stmtNode
	TypeName *TableName
	Options  *List
}

func (n *AlterTypeStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterTypeStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterTypeStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		if !nodePresent(n.TypeName) {
			return n, false
		}
		updated, ok := n.TypeName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*TableName)
		if !ok {
			return n, false
		}
		n.TypeName = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterDefaultPrivilegesStmt struct {
	stmtNode
	Options *List
	Action  *GrantStmt
}

func (n *AlterDefaultPrivilegesStmt) Restore(ctx *format.RestoreCtx) error {
	return restoreNode(ctx, n)
}

func (n *AlterDefaultPrivilegesStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterDefaultPrivilegesStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	if n.Action != nil {
		if !nodePresent(n.Action) {
			return n, false
		}
		updated, ok := n.Action.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*GrantStmt)
		if !ok {
			return n, false
		}
		n.Action = replacement
	}
	return v.Leave(n)
}

type AlterTSDictionaryStmt struct {
	stmtNode
	Dictname *List
	Options  *List
}

func (n *AlterTSDictionaryStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterTSDictionaryStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterTSDictionaryStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Dictname != nil {
		if !nodePresent(n.Dictname) {
			return n, false
		}
		updated, ok := n.Dictname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Dictname = replacement
	}
	if n.Options != nil {
		if !nodePresent(n.Options) {
			return n, false
		}
		updated, ok := n.Options.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Options = replacement
	}
	return v.Leave(n)
}

type AlterTSConfigurationStmt struct {
	stmtNode
	Kind      AlterTSConfigType
	Cfgname   *List
	Tokentype *List
	Dicts     *List
	Override  bool
	Replace   bool
	MissingOk bool
}

func (n *AlterTSConfigurationStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterTSConfigurationStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterTSConfigurationStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Cfgname != nil {
		if !nodePresent(n.Cfgname) {
			return n, false
		}
		updated, ok := n.Cfgname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Cfgname = replacement
	}
	if n.Tokentype != nil {
		if !nodePresent(n.Tokentype) {
			return n, false
		}
		updated, ok := n.Tokentype.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Tokentype = replacement
	}
	if n.Dicts != nil {
		if !nodePresent(n.Dicts) {
			return n, false
		}
		updated, ok := n.Dicts.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Dicts = replacement
	}
	return v.Leave(n)
}

type CreateStatsStmt struct {
	stmtNode
	Defnames    *List
	StatTypes   *List
	Exprs       *List
	Relations   *List
	Stxcomment  string
	IfNotExists bool
}

func (n *CreateStatsStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateStatsStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateStatsStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Defnames != nil {
		if !nodePresent(n.Defnames) {
			return n, false
		}
		updated, ok := n.Defnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Defnames = replacement
	}
	if n.StatTypes != nil {
		if !nodePresent(n.StatTypes) {
			return n, false
		}
		updated, ok := n.StatTypes.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.StatTypes = replacement
	}
	if n.Exprs != nil {
		if !nodePresent(n.Exprs) {
			return n, false
		}
		updated, ok := n.Exprs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Exprs = replacement
	}
	if n.Relations != nil {
		if !nodePresent(n.Relations) {
			return n, false
		}
		updated, ok := n.Relations.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Relations = replacement
	}
	return v.Leave(n)
}

type StatsElem struct {
	node
	Name string
	Expr Node
}

func (n *StatsElem) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *StatsElem) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*StatsElem)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	return v.Leave(n)
}

type AlterStatsStmt struct {
	stmtNode
	Defnames      *List
	MissingOk     bool
	Stxstattarget int
	Default       bool `json:",omitempty"`
}

func (n *AlterStatsStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterStatsStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterStatsStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Defnames != nil {
		if !nodePresent(n.Defnames) {
			return n, false
		}
		updated, ok := n.Defnames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Defnames = replacement
	}
	return v.Leave(n)
}

type CreateOpClassStmt struct {
	stmtNode
	Opclassname  *List
	Opfamilyname *List
	Amname       string
	Datatype     TypeNode
	Items        *List
	IsDefault    bool
}

func (n *CreateOpClassStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateOpClassStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateOpClassStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Datatype != nil {
		tp, ok := acceptTypeNode(v, n.Datatype)
		if !ok {
			return n, false
		}
		n.Datatype = tp
	}
	if n.Opclassname != nil {
		if !nodePresent(n.Opclassname) {
			return n, false
		}
		updated, ok := n.Opclassname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opclassname = replacement
	}
	if n.Opfamilyname != nil {
		if !nodePresent(n.Opfamilyname) {
			return n, false
		}
		updated, ok := n.Opfamilyname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opfamilyname = replacement
	}
	if n.Items != nil {
		if !nodePresent(n.Items) {
			return n, false
		}
		updated, ok := n.Items.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Items = replacement
	}
	return v.Leave(n)
}

type CreateOpClassItem struct {
	node
	Itemtype    int
	Name        *ObjectWithArgs
	Number      int
	OrderFamily *List
	ClassArgs   *List
	Storedtype  TypeNode
}

func (n *CreateOpClassItem) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateOpClassItem) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateOpClassItem)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Storedtype != nil {
		tp, ok := acceptTypeNode(v, n.Storedtype)
		if !ok {
			return n, false
		}
		n.Storedtype = tp
	}
	if n.Name != nil {
		if !nodePresent(n.Name) {
			return n, false
		}
		updated, ok := n.Name.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ObjectWithArgs)
		if !ok {
			return n, false
		}
		n.Name = replacement
	}
	if n.OrderFamily != nil {
		if !nodePresent(n.OrderFamily) {
			return n, false
		}
		updated, ok := n.OrderFamily.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.OrderFamily = replacement
	}
	if n.ClassArgs != nil {
		if !nodePresent(n.ClassArgs) {
			return n, false
		}
		updated, ok := n.ClassArgs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ClassArgs = replacement
	}
	return v.Leave(n)
}

type CreateOpFamilyStmt struct {
	stmtNode
	Opfamilyname *List
	Amname       string
}

func (n *CreateOpFamilyStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateOpFamilyStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateOpFamilyStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Opfamilyname != nil {
		if !nodePresent(n.Opfamilyname) {
			return n, false
		}
		updated, ok := n.Opfamilyname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opfamilyname = replacement
	}
	return v.Leave(n)
}

type AlterOpFamilyStmt struct {
	stmtNode
	Opfamilyname *List
	Amname       string
	IsDrop       bool
	Items        *List
}

func (n *AlterOpFamilyStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *AlterOpFamilyStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*AlterOpFamilyStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Opfamilyname != nil {
		if !nodePresent(n.Opfamilyname) {
			return n, false
		}
		updated, ok := n.Opfamilyname.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Opfamilyname = replacement
	}
	if n.Items != nil {
		if !nodePresent(n.Items) {
			return n, false
		}
		updated, ok := n.Items.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Items = replacement
	}
	return v.Leave(n)
}

type CreateCastStmt struct {
	stmtNode
	Sourcetype TypeNode
	Targettype TypeNode
	Func       *ObjectWithArgs
	Context    CoercionContext
	Inout      bool
}

func (n *CreateCastStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateCastStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateCastStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Sourcetype != nil {
		tp, ok := acceptTypeNode(v, n.Sourcetype)
		if !ok {
			return n, false
		}
		n.Sourcetype = tp
	}
	if n.Targettype != nil {
		tp, ok := acceptTypeNode(v, n.Targettype)
		if !ok {
			return n, false
		}
		n.Targettype = tp
	}
	if n.Func != nil {
		if !nodePresent(n.Func) {
			return n, false
		}
		updated, ok := n.Func.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ObjectWithArgs)
		if !ok {
			return n, false
		}
		n.Func = replacement
	}
	return v.Leave(n)
}

type CreateTransformStmt struct {
	stmtNode
	Replace  bool
	TypeName TypeNode
	Lang     string
	Fromsql  *ObjectWithArgs
	Tosql    *ObjectWithArgs
}

func (n *CreateTransformStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateTransformStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateTransformStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Fromsql != nil {
		if !nodePresent(n.Fromsql) {
			return n, false
		}
		updated, ok := n.Fromsql.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ObjectWithArgs)
		if !ok {
			return n, false
		}
		n.Fromsql = replacement
	}
	if n.Tosql != nil {
		if !nodePresent(n.Tosql) {
			return n, false
		}
		updated, ok := n.Tosql.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*ObjectWithArgs)
		if !ok {
			return n, false
		}
		n.Tosql = replacement
	}
	return v.Leave(n)
}

type CreateConversionStmt struct {
	stmtNode
	ConversionName  *List
	ForEncodingName string
	ToEncodingName  string
	FuncName        *List
	Def             bool
}

func (n *CreateConversionStmt) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *CreateConversionStmt) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*CreateConversionStmt)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.ConversionName != nil {
		if !nodePresent(n.ConversionName) {
			return n, false
		}
		updated, ok := n.ConversionName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ConversionName = replacement
	}
	if n.FuncName != nil {
		if !nodePresent(n.FuncName) {
			return n, false
		}
		updated, ok := n.FuncName.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.FuncName = replacement
	}
	return v.Leave(n)
}

type SQLValueFunction struct {
	exprNode
	Op       SVFOp
	Typmod   int32
	Location ParseLoc
}

func (n *SQLValueFunction) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SQLValueFunction) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SQLValueFunction)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type SetToDefault struct {
	exprNode
	TypeId    Oid
	Typmod    int32
	Collation Oid
	Location  ParseLoc
}

func (n *SetToDefault) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *SetToDefault) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*SetToDefault)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type XmlExprOp int

type XmlOptionType int

type XmlExpr struct {
	exprNode
	Op        XmlExprOp
	Name      string
	NamedArgs *List
	ArgNames  *List
	Args      *List
	Xmloption XmlOptionType
	Indent    bool
	Type      Oid
	Typmod    int32
	Location  ParseLoc
}

func (n *XmlExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *XmlExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*XmlExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.NamedArgs != nil {
		if !nodePresent(n.NamedArgs) {
			return n, false
		}
		updated, ok := n.NamedArgs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.NamedArgs = replacement
	}
	if n.ArgNames != nil {
		if !nodePresent(n.ArgNames) {
			return n, false
		}
		updated, ok := n.ArgNames.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.ArgNames = replacement
	}
	if n.Args != nil {
		if !nodePresent(n.Args) {
			return n, false
		}
		updated, ok := n.Args.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Args = replacement
	}
	return v.Leave(n)
}

type XmlSerialize struct {
	exprNode
	Xmloption XmlOptionType
	Expr      Node
	TypeName  TypeNode
	Indent    bool
	Location  ParseLoc
}

func (n *XmlSerialize) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *XmlSerialize) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*XmlSerialize)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	return v.Leave(n)
}

type RangeTableFunc struct {
	node
	Lateral    bool
	Docexpr    Node
	Rowexpr    Node
	Namespaces *List
	Columns    *List
	Alias      *Alias
	Location   ParseLoc
}

func (n *RangeTableFunc) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeTableFunc) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeTableFunc)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Docexpr != nil {
		if !nodePresent(n.Docexpr) {
			return n, false
		}
		updated, ok := n.Docexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Docexpr = updated
	}
	if n.Rowexpr != nil {
		if !nodePresent(n.Rowexpr) {
			return n, false
		}
		updated, ok := n.Rowexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Rowexpr = updated
	}
	if n.Namespaces != nil {
		if !nodePresent(n.Namespaces) {
			return n, false
		}
		updated, ok := n.Namespaces.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Namespaces = replacement
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	return v.Leave(n)
}

type RangeTableFuncCol struct {
	node
	Colname       string
	TypeName      TypeNode
	ForOrdinality bool
	IsNotNull     bool
	Colexpr       Node
	Coldefexpr    Node
	Location      ParseLoc
}

func (n *RangeTableFuncCol) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *RangeTableFuncCol) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*RangeTableFuncCol)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Colexpr != nil {
		if !nodePresent(n.Colexpr) {
			return n, false
		}
		updated, ok := n.Colexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Colexpr = updated
	}
	if n.Coldefexpr != nil {
		if !nodePresent(n.Coldefexpr) {
			return n, false
		}
		updated, ok := n.Coldefexpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Coldefexpr = updated
	}
	return v.Leave(n)
}

type JsonEncoding int

type JsonFormatType int

type JsonFormat struct {
	exprNode
	FormatType JsonFormatType
	Encoding   JsonEncoding
	Location   ParseLoc
}

func (n *JsonFormat) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonFormat) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonFormat)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	return v.Leave(n)
}

type JsonReturning struct {
	node
	FormatClause *JsonFormat
	Typid        Oid
	Typmod       int32
}

func (n *JsonReturning) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonReturning) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonReturning)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.FormatClause != nil {
		if !nodePresent(n.FormatClause) {
			return n, false
		}
		updated, ok := n.FormatClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonFormat)
		if !ok {
			return n, false
		}
		n.FormatClause = replacement
	}
	return v.Leave(n)
}

type JsonValueExpr struct {
	exprNode
	RawExpr       Node
	FormattedExpr Node
	FormatClause  *JsonFormat
}

func (n *JsonValueExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonValueExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonValueExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.RawExpr != nil {
		if !nodePresent(n.RawExpr) {
			return n, false
		}
		updated, ok := n.RawExpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.RawExpr = updated
	}
	if n.FormattedExpr != nil {
		if !nodePresent(n.FormattedExpr) {
			return n, false
		}
		updated, ok := n.FormattedExpr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.FormattedExpr = updated
	}
	if n.FormatClause != nil {
		if !nodePresent(n.FormatClause) {
			return n, false
		}
		updated, ok := n.FormatClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonFormat)
		if !ok {
			return n, false
		}
		n.FormatClause = replacement
	}
	return v.Leave(n)
}

type JsonOutput struct {
	exprNode
	TypeName  TypeNode
	Returning *JsonReturning
}

func (n *JsonOutput) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonOutput) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonOutput)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Returning != nil {
		if !nodePresent(n.Returning) {
			return n, false
		}
		updated, ok := n.Returning.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonReturning)
		if !ok {
			return n, false
		}
		n.Returning = replacement
	}
	return v.Leave(n)
}

type JsonArgument struct {
	exprNode
	Val  *JsonValueExpr
	Name string
}

func (n *JsonArgument) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonArgument) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonArgument)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Val != nil {
		if !nodePresent(n.Val) {
			return n, false
		}
		updated, ok := n.Val.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.Val = replacement
	}
	return v.Leave(n)
}

type JsonQuotes int

type JsonWrapper int

type JsonBehaviorType int

type JsonBehavior struct {
	exprNode
	Btype    JsonBehaviorType
	Expr     Node
	Coerce   Node
	Location ParseLoc
}

func (n *JsonBehavior) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonBehavior) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonBehavior)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.Coerce != nil {
		if !nodePresent(n.Coerce) {
			return n, false
		}
		updated, ok := n.Coerce.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Coerce = updated
	}
	return v.Leave(n)
}

type JsonExprOp int

type JsonFuncExpr struct {
	exprNode
	Op          JsonExprOp
	ColumnName  string
	ContextItem *JsonValueExpr
	Pathspec    Node
	Passing     *List
	Output      *JsonOutput
	OnEmpty     *JsonBehavior
	OnError     *JsonBehavior
	Wrapper     JsonWrapper
	Quotes      JsonQuotes
	Location    ParseLoc
}

func (n *JsonFuncExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonFuncExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonFuncExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.ContextItem != nil {
		if !nodePresent(n.ContextItem) {
			return n, false
		}
		updated, ok := n.ContextItem.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.ContextItem = replacement
	}
	if n.Pathspec != nil {
		if !nodePresent(n.Pathspec) {
			return n, false
		}
		updated, ok := n.Pathspec.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Pathspec = updated
	}
	if n.Passing != nil {
		if !nodePresent(n.Passing) {
			return n, false
		}
		updated, ok := n.Passing.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Passing = replacement
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	if n.OnEmpty != nil {
		if !nodePresent(n.OnEmpty) {
			return n, false
		}
		updated, ok := n.OnEmpty.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonBehavior)
		if !ok {
			return n, false
		}
		n.OnEmpty = replacement
	}
	if n.OnError != nil {
		if !nodePresent(n.OnError) {
			return n, false
		}
		updated, ok := n.OnError.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonBehavior)
		if !ok {
			return n, false
		}
		n.OnError = replacement
	}
	return v.Leave(n)
}

type JsonTablePathSpec struct {
	exprNode
	String       Node
	Name         string
	NameLocation ParseLoc
	Location     ParseLoc
}

func (n *JsonTablePathSpec) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonTablePathSpec) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonTablePathSpec)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.String != nil {
		if !nodePresent(n.String) {
			return n, false
		}
		updated, ok := n.String.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.String = updated
	}
	return v.Leave(n)
}

type JsonTableColumnType int

type JsonTableColumn struct {
	exprNode
	Coltype      JsonTableColumnType
	Name         string
	TypeName     TypeNode
	Pathspec     *JsonTablePathSpec
	FormatClause *JsonFormat
	Wrapper      JsonWrapper
	Quotes       JsonQuotes
	Columns      *List
	OnEmpty      *JsonBehavior
	OnError      *JsonBehavior
	Location     ParseLoc
}

func (n *JsonTableColumn) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonTableColumn) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonTableColumn)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.TypeName != nil {
		tp, ok := acceptTypeNode(v, n.TypeName)
		if !ok {
			return n, false
		}
		n.TypeName = tp
	}
	if n.Pathspec != nil {
		if !nodePresent(n.Pathspec) {
			return n, false
		}
		updated, ok := n.Pathspec.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonTablePathSpec)
		if !ok {
			return n, false
		}
		n.Pathspec = replacement
	}
	if n.FormatClause != nil {
		if !nodePresent(n.FormatClause) {
			return n, false
		}
		updated, ok := n.FormatClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonFormat)
		if !ok {
			return n, false
		}
		n.FormatClause = replacement
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	if n.OnEmpty != nil {
		if !nodePresent(n.OnEmpty) {
			return n, false
		}
		updated, ok := n.OnEmpty.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonBehavior)
		if !ok {
			return n, false
		}
		n.OnEmpty = replacement
	}
	if n.OnError != nil {
		if !nodePresent(n.OnError) {
			return n, false
		}
		updated, ok := n.OnError.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonBehavior)
		if !ok {
			return n, false
		}
		n.OnError = replacement
	}
	return v.Leave(n)
}

type JsonTable struct {
	exprNode
	ContextItem *JsonValueExpr
	Pathspec    *JsonTablePathSpec
	Passing     *List
	Columns     *List
	OnError     *JsonBehavior
	Alias       *Alias
	Lateral     bool
	Location    ParseLoc
}

func (n *JsonTable) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonTable) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonTable)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.ContextItem != nil {
		if !nodePresent(n.ContextItem) {
			return n, false
		}
		updated, ok := n.ContextItem.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.ContextItem = replacement
	}
	if n.Pathspec != nil {
		if !nodePresent(n.Pathspec) {
			return n, false
		}
		updated, ok := n.Pathspec.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonTablePathSpec)
		if !ok {
			return n, false
		}
		n.Pathspec = replacement
	}
	if n.Passing != nil {
		if !nodePresent(n.Passing) {
			return n, false
		}
		updated, ok := n.Passing.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Passing = replacement
	}
	if n.Columns != nil {
		if !nodePresent(n.Columns) {
			return n, false
		}
		updated, ok := n.Columns.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Columns = replacement
	}
	if n.OnError != nil {
		if !nodePresent(n.OnError) {
			return n, false
		}
		updated, ok := n.OnError.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonBehavior)
		if !ok {
			return n, false
		}
		n.OnError = replacement
	}
	if n.Alias != nil {
		if !nodePresent(n.Alias) {
			return n, false
		}
		updated, ok := n.Alias.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*Alias)
		if !ok {
			return n, false
		}
		n.Alias = replacement
	}
	return v.Leave(n)
}

type JsonKeyValue struct {
	exprNode
	Key   Node
	Value *JsonValueExpr
}

func (n *JsonKeyValue) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonKeyValue) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonKeyValue)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Key != nil {
		if !nodePresent(n.Key) {
			return n, false
		}
		updated, ok := n.Key.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Key = updated
	}
	if n.Value != nil {
		if !nodePresent(n.Value) {
			return n, false
		}
		updated, ok := n.Value.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.Value = replacement
	}
	return v.Leave(n)
}

type JsonParseExpr struct {
	exprNode
	Expr       *JsonValueExpr
	Output     *JsonOutput
	UniqueKeys bool
	Location   ParseLoc
}

func (n *JsonParseExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonParseExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonParseExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.Expr = replacement
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	return v.Leave(n)
}

type JsonScalarExpr struct {
	exprNode
	Expr     Node
	Output   *JsonOutput
	Location ParseLoc
}

func (n *JsonScalarExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonScalarExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonScalarExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	return v.Leave(n)
}

type JsonSerializeExpr struct {
	exprNode
	Expr     *JsonValueExpr
	Output   *JsonOutput
	Location ParseLoc
}

func (n *JsonSerializeExpr) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonSerializeExpr) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonSerializeExpr)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.Expr = replacement
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	return v.Leave(n)
}

type JsonObjectConstructor struct {
	exprNode
	Exprs        *List
	Output       *JsonOutput
	AbsentOnNull bool
	UniqueKeys   bool
	Location     ParseLoc
}

func (n *JsonObjectConstructor) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonObjectConstructor) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonObjectConstructor)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Exprs != nil {
		if !nodePresent(n.Exprs) {
			return n, false
		}
		updated, ok := n.Exprs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Exprs = replacement
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	return v.Leave(n)
}

type JsonArrayConstructor struct {
	exprNode
	Exprs        *List
	Output       *JsonOutput
	AbsentOnNull bool
	Location     ParseLoc
}

func (n *JsonArrayConstructor) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonArrayConstructor) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonArrayConstructor)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Exprs != nil {
		if !nodePresent(n.Exprs) {
			return n, false
		}
		updated, ok := n.Exprs.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Exprs = replacement
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	return v.Leave(n)
}

type JsonArrayQueryConstructor struct {
	exprNode
	Query        Node
	Output       *JsonOutput
	FormatClause *JsonFormat
	AbsentOnNull bool
	Location     ParseLoc
}

func (n *JsonArrayQueryConstructor) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonArrayQueryConstructor) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonArrayQueryConstructor)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Query != nil {
		if !nodePresent(n.Query) {
			return n, false
		}
		updated, ok := n.Query.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Query = updated
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	if n.FormatClause != nil {
		if !nodePresent(n.FormatClause) {
			return n, false
		}
		updated, ok := n.FormatClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonFormat)
		if !ok {
			return n, false
		}
		n.FormatClause = replacement
	}
	return v.Leave(n)
}

type JsonAggConstructor struct {
	exprNode
	Output     *JsonOutput
	Agg_filter Node
	Agg_order  *List
	Over       *WindowDef
	Window     *WindowSpec `json:",omitempty"`
	Location   ParseLoc
}

func (n *JsonAggConstructor) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonAggConstructor) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonAggConstructor)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Output != nil {
		if !nodePresent(n.Output) {
			return n, false
		}
		updated, ok := n.Output.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonOutput)
		if !ok {
			return n, false
		}
		n.Output = replacement
	}
	if n.Agg_filter != nil {
		if !nodePresent(n.Agg_filter) {
			return n, false
		}
		updated, ok := n.Agg_filter.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Agg_filter = updated
	}
	if n.Agg_order != nil {
		if !nodePresent(n.Agg_order) {
			return n, false
		}
		updated, ok := n.Agg_order.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*List)
		if !ok {
			return n, false
		}
		n.Agg_order = replacement
	}
	if n.Over != nil {
		if !nodePresent(n.Over) {
			return n, false
		}
		updated, ok := n.Over.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*WindowDef)
		if !ok {
			return n, false
		}
		n.Over = replacement
	}
	if n.Window != nil {
		updated, ok := n.Window.Accept(v)
		if !ok {
			return n, false
		}
		spec, ok := updated.(*WindowSpec)
		if !ok || spec == nil {
			return n, false
		}
		n.Window = spec
	}
	return v.Leave(n)
}

type JsonObjectAgg struct {
	exprNode
	Constructor  *JsonAggConstructor
	Arg          *JsonKeyValue
	AbsentOnNull bool
	UniqueKeys   bool
}

func (n *JsonObjectAgg) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonObjectAgg) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonObjectAgg)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Constructor != nil {
		if !nodePresent(n.Constructor) {
			return n, false
		}
		updated, ok := n.Constructor.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonAggConstructor)
		if !ok {
			return n, false
		}
		n.Constructor = replacement
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonKeyValue)
		if !ok {
			return n, false
		}
		n.Arg = replacement
	}
	return v.Leave(n)
}

type JsonArrayAgg struct {
	exprNode
	Constructor  *JsonAggConstructor
	Arg          *JsonValueExpr
	AbsentOnNull bool
}

func (n *JsonArrayAgg) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonArrayAgg) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonArrayAgg)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Constructor != nil {
		if !nodePresent(n.Constructor) {
			return n, false
		}
		updated, ok := n.Constructor.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonAggConstructor)
		if !ok {
			return n, false
		}
		n.Constructor = replacement
	}
	if n.Arg != nil {
		if !nodePresent(n.Arg) {
			return n, false
		}
		updated, ok := n.Arg.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonValueExpr)
		if !ok {
			return n, false
		}
		n.Arg = replacement
	}
	return v.Leave(n)
}

type JsonValueType int

type JsonIsPredicate struct {
	exprNode
	Expr         Node
	FormatClause *JsonFormat
	ItemType     JsonValueType
	UniqueKeys   bool
	Location     ParseLoc
}

func (n *JsonIsPredicate) Restore(ctx *format.RestoreCtx) error { return restoreNode(ctx, n) }

func (n *JsonIsPredicate) Accept(v Visitor) (Node, bool) {
	if n == nil {
		return nil, false
	}
	node, skip := v.Enter(n)
	outer, ok := node.(*JsonIsPredicate)
	if !ok || outer == nil {
		return node, false
	}
	n = outer
	if skip {
		return v.Leave(n)
	}
	if n.Expr != nil {
		if !nodePresent(n.Expr) {
			return n, false
		}
		updated, ok := n.Expr.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		n.Expr = updated
	}
	if n.FormatClause != nil {
		if !nodePresent(n.FormatClause) {
			return n, false
		}
		updated, ok := n.FormatClause.Accept(v)
		if !ok || !nodePresent(updated) {
			return n, false
		}
		replacement, ok := updated.(*JsonFormat)
		if !ok {
			return n, false
		}
		n.FormatClause = replacement
	}
	return v.Leave(n)
}

func (n *A_Indirection) Format(w io.Writer) {}

func (n *XmlExpr) Format(w io.Writer) {}

func (n *XmlSerialize) Format(w io.Writer) {}

func (n *JsonIsPredicate) Format(w io.Writer) {}

func (n *JsonValueExpr) Format(w io.Writer) {}

func (n *JsonObjectConstructor) Format(w io.Writer) {}

func (n *JsonArrayConstructor) Format(w io.Writer) {}

func (n *JsonFuncExpr) Format(w io.Writer) {}

func (n *JsonParseExpr) Format(w io.Writer) {}

func (n *JsonSerializeExpr) Format(w io.Writer) {}

func (n *JsonScalarExpr) Format(w io.Writer) {}

func (n *JsonTable) Format(w io.Writer) {}

func (n *JsonOutput) Format(w io.Writer) {}

func (n *JsonAggConstructor) Format(w io.Writer) {}

func (n *CollateClause) Format(w io.Writer) {}

func (n *MinMaxExpr) Format(w io.Writer) {}

func (n *GroupingFunc) Format(w io.Writer) {}

func (n *SQLValueFunction) Format(w io.Writer) {}

func (n *CaseWhen) Format(w io.Writer) {}

func (n *SubLink) Format(w io.Writer) {}

func (n *ParamRef) Format(w io.Writer) {}

func (n *TypeCast) Format(w io.Writer) {}

func (n *FuncCall) Format(w io.Writer) {}

func (n *BoolExpr) Format(w io.Writer) {}

func (n *BooleanTest) Format(w io.Writer) {}

func (n *NullTest) Format(w io.Writer) {}

func (n *ColumnRef) Format(w io.Writer) {}

func (n *A_Const) Format(w io.Writer) {}

func (n *A_ArrayExpr) Format(w io.Writer) {}

func (n *SetToDefault) Format(w io.Writer) {}

func (n *CurrentOfExpr) Format(w io.Writer) {}

func (n *NamedArgExpr) Format(w io.Writer) {}

func (n *MultiAssignRef) Format(w io.Writer) {}

func (n *JsonBehavior) Format(w io.Writer) {}

func (n *JsonFormat) Format(w io.Writer) {}

func (n *JsonArgument) Format(w io.Writer) {}

func (n *JsonKeyValue) Format(w io.Writer) {}

func (n *JsonArrayAgg) Format(w io.Writer) {}

func (n *JsonObjectAgg) Format(w io.Writer) {}

func (n *JsonTableColumn) Format(w io.Writer) {}

func (n *JsonTablePathSpec) Format(w io.Writer) {}

func (n *JsonArrayQueryConstructor) Format(w io.Writer) {}
