# Changelog

本项目的重要变更记录在此文件中，格式参考 [Keep a Changelog](https://keepachangelog.com/)。

## Unreleased

### Changed

- 解析器重写为基于 goyacc 的单一 `parser.y`，移除 ANTLR 运行时与生成代码。
- AST 以 PostgreSQL 语义为准，独有节点按职责分布在 `ast/` 中，原生成节点在 `ast/nodes.go` 中直接维护。
- 退役 `internal/` 生成器：节点 Span 在文法动作中显式补齐，关键词与兼容常量直接维护；解析器生成链统一为 goyacc 和公共 `yaccspan`。
- 许可证调整为 MIT 与 Anti-996 双协议。

### Added

- 完整支持 `GRANT`/`REVOKE` 的 PostgreSQL 目标类型。
- 支持 `WITH ORDINALITY`、`ROWS FROM`、表函数列定义。
- 支持 `JOIN ... USING (...) AS alias`。
- 支持 `PARTITION OF` 的分区元素、`ON COMMIT` 与访问方法。
- 支持 `JSON_OBJECTAGG`、`JSON_ARRAYAGG` 等 JSON 聚合函数。
- 支持 `TABLESAMPLE`、`REINDEX ... SYSTEM`、`MOVE FORWARD ALL`、`CREATE OR REPLACE RECURSIVE VIEW`。
- 支持 `WHEN NOT MATCHED BY SOURCE THEN UPDATE`。
- 新增基于 PostgreSQL 官方回归语料的解析门禁（默认执行，已知缺口见 `tests/testdata/known_failures.txt`）。
