GOYACC ?= go run golang.org/x/tools/cmd/goyacc@v0.52.0

.PHONY: all build generate generate-check test coverage testdata vet race lint fmt help

all: build vet test lint

build:
	go build ./...

generate: ## Regenerate the parser and reject grammar conflicts
	@set -eu; \
	output=$$(mktemp); \
	report=$$(mktemp); \
	trap 'rm -f "$$output" "$$report"' EXIT HUP INT TERM; \
	if ! $(GOYACC) -l -p yy -o parser/parser_generated.go -v "$$report" parser/grammar.y >"$$output" 2>&1; then \
		cat "$$output"; exit 1; \
	fi; \
	sed -i '1s# -v .*parser/grammar.y# -v parser/parser.output parser/grammar.y#' parser/parser_generated.go; \
	cat "$$output"; \
	if ! grep -Fxq '0 shift/reduce, 0 reduce/reduce conflicts reported' "$$report" || \
		grep -q 'never reduced' "$$output"; then \
		echo 'Grammar must have no conflicts or unreduced rules.'; exit 1; \
	fi
	go run github.com/mia0x75/parserkit/cmd/yaccspan parser/parser_generated.go

generate-check:
	@set -eu; \
	before=$$(mktemp); after=$$(mktemp); \
	trap 'rm -f "$$before" "$$after"' EXIT HUP INT TERM; \
	sha256sum parser/parser_generated.go parser/keywords.go parser/token_compat.go ast/*.go >"$$before"; \
	$(MAKE) generate; \
	sha256sum parser/parser_generated.go parser/keywords.go parser/token_compat.go ast/*.go >"$$after"; \
	cmp "$$before" "$$after"

test:
	go test -race -count=1 ./...

coverage:
	go test -count=1 -coverpkg=./parser ./tests

testdata:
	@test -n "$(PGPARSER_TESTDATA_DIR)" || { echo "set PGPARSER_TESTDATA_DIR to the external PostgreSQL SQL corpus" >&2; exit 2; }
	PGPARSER_TESTDATA_DIR="$(PGPARSER_TESTDATA_DIR)" PGPARSER_TESTDATA=1 go test -v ./tests -run 'Test(ParseTestdataSQL|RestoreCorpusRegressions)'

vet:
	go vet ./...

race:
	go test -v -race -count=1 ./...

lint:
	@command -v golangci-lint >/dev/null 2>&1 || { echo "golangci-lint is required for this target" >&2; exit 1; }
	golangci-lint run

fmt:
	go fmt ./...

help:
	@echo "Available targets:"
	@echo "  build    - Compile all packages"
	@echo "  generate - Regenerate parser/parser_generated.go from parser/grammar.y"
	@echo "  generate-check - Fail if generated files differ from the grammar"
	@echo "  test     - Run all tests with race detector (parser coverage: make coverage)"
	@echo "  coverage - Measure parser coverage through the external tests package"
	@echo "  testdata - Run the external PostgreSQL SQL corpus gate (set PGPARSER_TESTDATA_DIR)"
	@echo "  vet      - Run go vet"
	@echo "  race     - Run tests with race detector (no coverage overhead)"
	@echo "  lint     - Run golangci-lint (fails if the tool is missing)"
	@echo "  fmt      - Format tracked Go files"
	@echo "  all      - Run build, vet, test, and lint"
