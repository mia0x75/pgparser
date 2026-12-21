# pgparser

A pure Go parser for PostgreSQL SQL syntax. It generates a parser from
`parser/grammar.y` and returns syntax trees in the `ast` package. It does not
execute SQL or connect to a database.

## Installation

Requires Go 1.27.3 or later. This version is maintained alongside
`parserkit v0.1.0`.

```sh
git clone https://github.com/mia0x75/parserkit.git
git clone https://github.com/mia0x75/pgparser.git
cd pgparser
go test ./...
```

## Example

```go
package main

import (
	"fmt"
	"strings"

	"github.com/mia0x75/pgparser/format"
	"github.com/mia0x75/pgparser/parser"
)

func main() {
	stmt, err := parser.New().ParseOneStmt("SELECT id FROM users WHERE id = 1")
	if err != nil {
		panic(err)
	}
	var sql strings.Builder
	if err := stmt.Restore(format.NewRestoreCtx(format.DefaultRestoreFlags, &sql)); err != nil {
		panic(err)
	}
	fmt.Println(sql.String())
}
```

## Development

```sh
make verify
make generate-check
```

Make grammar changes in `parser/grammar.y`, then run `make generate`. The
default tests cover code regressions; the PostgreSQL SQL corpus is not stored in
Git. Set `PGPARSER_TESTDATA_DIR` to an external corpus directory and run
`make testdata` to check parsing and restoration against the corpus.

## License

MIT + NO CLAUDE License (MITNC-1.0); see [LICENSE](LICENSE).
