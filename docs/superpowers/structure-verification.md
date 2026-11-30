# Parser structure verification

The parser architecture alignment used the tracked grammar-call scanner at
`parser_grammar_calls.py`. Re-run it with:

```sh
python3 docs/superpowers/parser_grammar_calls.py /path/to/myparser /path/to/pgparser
```

Task 4 verification: 2,344 action blocks in both grammars; action-masked
SHA-256 `b344a3c4bd6dc40548d74612a83d35f62556c4ce47093b8a27ac7bf52125c7ee`;
declaration/preamble SHA-256 `0fed6f06c00afd4bdd8194d958e7de230b4afd4fb43c09bd1a39b4fef47b1715`.
