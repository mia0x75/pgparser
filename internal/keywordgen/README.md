# 关键词与旧 token 兼容入口生成

在仓库根目录运行 `make generate`；`make generate-check` 会校验生成物无漂移。

`declarations.tsv` 冻结自本轮基线 `bad20c6` 的 token 身份、关键词拼写和分类。关键词数据最初由 `pgsema-gen` 从 PostgreSQL `kwlist.h` 导入；原工具未随仓库交付。本地生成器使用已入库的声明来源，不在生成时联网，也不声称对应 PostgreSQL 上游的最新版本。

每行依次为旧导出 token 名、统一 token 名、SQL 拼写和关键词分类。非关键词的后两列为 `-`。关键词按 SQL 拼写排序，非关键词列在其后。它生成 `parser/keywords.go` 和 `parser/token_compat.go`，保留现有关键词查表结构及全部 515 个旧导出常量。token 数值仍以 `parser/grammar.y` 的显式声明为准。

修改声明时同步维护 grammar、此表和必要测试；不要手改生成物。
