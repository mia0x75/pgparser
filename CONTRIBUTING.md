# Contributing

感谢参与 `pgparser` 的开发。本文档说明提交代码前需要完成的检查。

## 开发环境

- Go 1.26 或更高版本
- `golangci-lint`（可选，用于本地 lint）

## 流程

1. Fork 并克隆仓库：`git clone https://github.com/mia0x75/pg-parser.git`
2. 从 `main` 创建分支：`git checkout -b my-feature`
3. 修改代码并补充测试
4. 运行 `make`（vet + test + lint）
5. 提交 Pull Request

## 生成解析器

解析器由 `parser/grammar.y` 通过 goyacc 和公共 `yaccspan` 生成：

```bash
make generate
make generate-check
```

- 不要手工修改 `parser/parser_generated.go`。
- 新增产生式后必须重新生成，并确认冲突数没有异常增长。
- 需要查看状态机与冲突时，可加 `-v y.output`；`y.output` 已被 `.gitignore` 忽略。

## 测试

```bash
make test
# 等价于
go test -race -count=1 ./...
```

PostgreSQL 回归语料的解析诊断默认跳过：

```bash
PGPARSER_TESTDATA=1 go test ./tests -run TestParseTestdataSQL -v
```

## 代码约定

- 遵循标准 Go 风格（`gofmt`、`go vet`）。
- 解析器单元测试和 benchmark 统一位于 `tests/`，使用 `package parser_test` 并通过公开接口验证；`parser/` 不放置 `*_test.go`。PostgreSQL 官方语料门禁也位于 `tests/`。
- 使用 `make coverage` 或 `go test -coverpkg=./parser ./tests` 衡量解析器覆盖率；默认测试包覆盖率不代表生产解析器覆盖率。
- PostgreSQL 独有的 AST 字段或节点请放在 `ast/` 中职责对应的文件；原生成节点在 `ast/nodes.go` 中直接维护，保持既有公开字段和 Visitor/Restore 契约。
- 关键词表与旧 token 别名直接在 `parser/keywords.go`、`parser/token_compat.go` 中维护，更新时同步检查冻结契约测试。
- 新增依赖前请先开 issue 讨论。

## 许可证

提交代码即表示同意以 [MIT](LICENSE) 或 [Anti-996](LICENSE-ANTI-996) 双协议授权你的贡献。
