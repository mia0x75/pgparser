package charset

import (
	"testing"

	"github.com/mia0x75/pgparser/postgres"
)

func TestDefaultCharsetContract(t *testing.T) {
	cs, co := GetDefaultCharsetAndCollate()
	if cs != "utf8mb4" || co != "utf8mb4_bin" {
		t.Fatalf("defaults = %q/%q, want utf8mb4/utf8mb4_bin", cs, co)
	}
	if cs != postgres.DefaultCharset || co != postgres.DefaultCollationName {
		t.Fatal("charset defaults disagree with the dialect defaults")
	}
	if CharsetBin != "binary" || CollationBin != "binary" {
		t.Fatal("binary type markers changed")
	}
}
