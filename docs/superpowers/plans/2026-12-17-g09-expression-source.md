# G-09 PG Expression Source Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** Add bounded source spans for PG FunctionName heads/lists and typed-string leaves while preserving values, Raw contracts, native AST shapes, wrappers, Restore behavior, and all unrelated expression behavior.

**Architecture:** Keep canonical constructors and public AST types unchanged. Add two private parser helpers: one builds a source-bound FunctionName from the existing name list and lexer, and one stamps a newly allocated typed-string value leaf with the SConst token span. Migrate only the FunctionName and typed-string grammar actions named by the frozen preflight.

**Tech Stack:** Go, goyacc grammar, existing `loc.Span`, `syntaxIdent`/`syntaxName`, native PG parser tests and recorded generation/corpus gates.

**Spec:** `implementation/G-09/expression-source/preflight.md`

## Global Constraints

- Preserve `NewValueExpr` decoded values and empty `Raw` for typed-string leaves.
- Preserve canonical builtin name metadata policy and synthetic names; only source-originated FunctionName nodes receive spans.
- Preserve function arguments, flags, nilness, ordering, wrapper ownership, Restore output, diagnostics, and parser reuse.
- Do not change lexer trailing-whitespace continuation or dollar-string endpoint behavior.
- Do not include PGSPAN-06 assignment targets or arbitrary incoming expression descendants in this batch.
- Keep original strict comparators, baselines, exemptions, frozen inputs and `full_G09_complete=false` unchanged.

## Review Focus

- Ordinary, qualified, quoted, commented and UTF8 function names keep per-part Raw/Quote/Span; test these in the FunctionName RED fixture.
- Empty, variadic, star, ALL/DISTINCT, ordered, aggregate, FILTER and window calls preserve flags and call-root spans; test all forms in the FunctionName fixture.
- Plain, dollar, escaped and continued typed strings preserve decoded Value and empty Raw while receiving the exact SConst span; test these in the typed-string fixture.
- Synthetic canonical names and arguments do not acquire source spans; retain explicit negative assertions beside the new positive assertions.
- Restore, diagnostics, parser reuse, malformed casts and nested expression ownership remain unchanged; retain the existing compatibility and error checks in the focused test.

---

### Task 1: Add FunctionName and typed-string RED characterization

**Files:**
- Modify: `tests/pg_correctness_test.go`
- Test: `tests/pg_correctness_test.go`

**Interfaces:**
- Consumes: `parser.New().ParseOneStmt`, existing AST name/value interfaces and `loc.Span`.
- Produces: focused subtests that fail against the frozen production overlay because source FunctionName parts and typed-string leaves are empty-span.

- [ ] **Step 1: Write the failing tests**

  Add focused table-driven cases for ordinary/qualified/quoted/UTF8 FunctionName calls, empty/variadic/star/ALL/DISTINCT/ordered forms, FILTER/window wrappers, and named/modified/builtin/interval typed strings. Assert exact source slices, per-part Raw/Quote/Span, decoded Value, empty typed-string Raw, flags, nilness, Restore and reuse.

- [ ] **Step 2: Run the focused characterization and verify RED**

  Run the repository's relation-style focused command against the unchanged production overlay. Expected: the new source span assertions fail while existing semantic/Restore checks remain diagnostic and the failure is retained under `expression-source`.

### Task 2: Implement source-bound FunctionName construction

**Files:**
- Modify: `parser/builder_expression.go`
- Modify: `parser/expression_syntax.go` if the helper belongs beside existing syntax name helpers
- Modify: `parser/grammar.y`
- Modify: `tests/pg_correctness_test.go` only if the RED fixture needs the exact final assertions

**Interfaces:**
- Consumes: existing `*ast.List` FunctionName values, `yyLexer`, `syntaxIdent`, `syntaxName`, `funcNameParts`, and production spans.
- Produces: one private helper that returns a native name list with source-bound head/list identifiers; all seven ordinary `FuncApplication` branches use it, while synthetic names remain untouched.

- [ ] **Step 1: Implement the minimal helper**

  Build only the new head/list identifiers from the original list and lexer source. Preserve the existing name strings and part order; do not change canonical constructors or create public fields.

- [ ] **Step 2: Migrate the FunctionName grammar actions**

  Use the helper in empty, ordinary, variadic, star, DISTINCT and ALL calls, and pass the existing production span through `buildOrderedFunctionApplication`. Keep ORDER BY, FILTER, aggregate and window ownership unchanged.

- [ ] **Step 3: Run focused tests and verify GREEN**

  Run the FunctionName focused test and the surrounding expression package tests. Expected: all new source assertions pass, synthetic names remain unspanned, and existing Restore/error/reuse assertions pass.

### Task 3: Implement typed-string source leaves

**Files:**
- Modify: `parser/builder_expression.go`
- Modify: `parser/grammar.y`
- Modify: `tests/pg_correctness_test.go` only if required to complete the RED fixture

**Interfaces:**
- Consumes: decoded SConst text and the SConst token span from existing grammar actions.
- Produces: one private helper that returns `ast.NewValueExpr(value)` with only its source span set; `Raw`, decoded `Value`, type/cast ownership and Restore remain unchanged.

- [ ] **Step 1: Implement the minimal typed-string helper**

  Delegate allocation to `ast.NewValueExpr`, then set the exact token span. Do not derive or assign exported Raw bytes and do not trim lexer-consumed whitespace.

- [ ] **Step 2: Migrate named, modified, builtin and interval typed-string branches**

  Pass the SConst span to the helper in each listed `AexprConst` branch. Keep type spans, cast root spans, decoded values, malformed-cast rejection and canonical builtins unchanged.

- [ ] **Step 3: Run focused tests and verify GREEN**

  Run the typed-string focused test and the surrounding expression package tests. Expected: exact plain/dollar/escaped/continued source spans pass, values and Raw contracts remain unchanged, and Restore/reuse/error checks pass.

### Task 4: Run generation-first gates and close Stage D

**Files:**
- Modify: `parser/parser_generated.go` only through the repository's pinned generation command
- Create: `implementation/G-09/expression-source/run-01/*`, `run-02/*`, acceptance, review and seal artifacts

- [ ] **Step 1: Generate twice with the pinned tool and run native generation**

  Expected: stable generated output, native output match, unchanged LR arrays/conflict counts, and no generation errors.

- [ ] **Step 2: Run build, vet, race/shuffle and lint**

  Expected: all eight recorded quality commands pass with zero lint issues.

- [ ] **Step 3: Run full PG/MySQL corpus comparisons**

  Expected: preserve the original PG/MySQL strict results and zero exemptions; any permitted expression source delta must be enumerated by per-field proof before acceptance.

- [ ] **Step 4: Perform independent bounded review and separate readback**

  Verify source pins, 981 inputs, generated tables, changed records, Restore/diagnostic observations, and all protected fields. Stop on any Critical/Important finding or any changed field outside this plan.

- [ ] **Step 5: Register Stage D report and checksums**

  Record the bounded result, keep `full_G09_complete=false`, update `assessment-05` manifest/checksums, and preserve any raw strict failure honestly.
