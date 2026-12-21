package driver

import (
	"fmt"
	"io"
	"strconv"

	"github.com/mia0x75/pgparser/hack"
	"github.com/mia0x75/pgparser/postgres"
	"github.com/mia0x75/pgparser/types"
)

// NewDecimal preserves the dialect's exact decimal representation.
func NewDecimal(str string) (any, error) {
	dec := new(types.Decimal)
	err := dec.FromString(hack.Slice(str))
	return dec, err
}

// NewHexLiteral keeps dialect decoding explicit instead of globally registered.
func NewHexLiteral(str string) (any, error) {
	return types.NewHexLiteral(str)
}

// NewBitLiteral keeps dialect decoding explicit instead of globally registered.
func NewBitLiteral(str string) (any, error) {
	return types.NewBitLiteral(str)
}

// ValueExpr is a runtime execution value, not an AST node.
type ValueExpr struct {
	types.Datum
	Type             types.FieldType
	flag             uint64
	projectionOffset int
}

// SetType preserves legacy literal metadata outside the shared syntax core.
func (n *ValueExpr) SetType(tp *types.FieldType) { n.Type = *tp }

// GetType exposes live dialect value metadata.
func (n *ValueExpr) GetType() *types.FieldType { return &n.Type }

// SetFlag keeps the legacy syntax cache local to the dialect.
func (n *ValueExpr) SetFlag(flag uint64) { n.flag = flag }

// GetFlag keeps the legacy syntax cache local to the dialect.
func (n *ValueExpr) GetFlag() uint64 { return n.flag }

func valueExprString(n *ValueExpr) string {
	switch n.Kind() {
	case types.KindNull:
		return "NULL"
	case types.KindInt64:
		if n.Type.Flag&postgres.IsBooleanFlag != 0 {
			if n.GetInt64() > 0 {
				return "TRUE"
			}
			return "FALSE"
		}
		return strconv.FormatInt(n.GetInt64(), 10)
	case types.KindUint64:
		return strconv.FormatUint(n.GetUint64(), 10)
	case types.KindFloat32:
		return strconv.FormatFloat(n.GetFloat64(), 'e', -1, 32)
	case types.KindFloat64:
		return strconv.FormatFloat(n.GetFloat64(), 'e', -1, 64)
	case types.KindString, types.KindBytes:
		return strconv.Quote(n.GetString())
	case types.KindDecimal:
		return n.GetDecimal().String()
	case types.KindBinaryLiteral:
		if n.Type.Flag&postgres.UnsignedFlag != 0 {
			return fmt.Sprintf("x'%x'", n.GetBytes())
		}
		return n.GetBinaryLiteral().ToBitLiteralString(true)
	default:
		return "<unsupported>"
	}
}

// GetDatumString preserves the dialect ValueExpr string accessor.
func (n *ValueExpr) GetDatumString() string {
	return n.GetString()
}

// Format renders the value to a writer for diagnostic use.
func (n *ValueExpr) Format(w io.Writer) {
	_, _ = fmt.Fprint(w, valueExprString(n))
}

// NewValueExpr retains existing literal pointers and assigns dialect defaults.
func NewValueExpr(value any) *ValueExpr {
	if ve, ok := value.(*ValueExpr); ok {
		return ve
	}
	ve := &ValueExpr{}
	ve.SetValue(value)
	types.DefaultTypeForValue(value, &ve.Type)
	ve.projectionOffset = -1
	return ve
}

// SetProjectionOffset sets ValueExpr.projectionOffset for logical plan builder.
func (n *ValueExpr) SetProjectionOffset(offset int) {
	n.projectionOffset = offset
}

// GetProjectionOffset returns ValueExpr.projectionOffset.
func (n *ValueExpr) GetProjectionOffset() int {
	return n.projectionOffset
}
