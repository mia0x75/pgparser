# 双仓 grammar.y 全量内嵌重构实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将已验收的 CreateTableStmt 逐字段内嵌方式覆盖双仓全部规则，保留全部行为和文法骨架。

**Architecture:** 在两个原项目各自的 `refactor/grammar-inline-full` 分支修改。只展开纯 AST 组装及动作中的直接节点字面量，保留有明确理由的转换、算法和校验；共享辅助函数最后一个生产调用迁移后再清理。全部动作通过词法与 Go AST 处理，生成器保持原样。

**Tech Stack:** 当前 Go 1.27.4、goyacc v0.52.0、实际解析到的 yaccspan、golangci-lint 2.15.0、标准库 Go AST/格式化工具、Python 3、benchstat。

**Spec:** `docs/superpowers/specs/2026-11-28-dual-grammar-inline-design.md`，用户已通过交互选择“按设计执行（推荐）”。

## 全局约束

- 基线：My `136578a`、PG `244c49e`；两仓原目录工作，不以 /tmp 为持久依赖。
- token、规则名/顺序、RHS/备选顺序、动作规约位置、%prec、优先级/结合性、%union/%type 不变；全部 yacc 表应逐字节相同。
- AST 类型、公共 API、nil/空切片、字段/节点顺序、默认值、Span、参数 Index、诊断/警告、恢复、Visitor/Restore 不变。
- 不改 parserkit、生成器、依赖、PARSER_ALIGNMENT.md、忽略的语料/工具或豁免清单；不新增依赖、nolint 或运行时状态。
- 原参数只求值一次、保持求值顺序，已有 AST 指针不重建；不把短重复重新藏进构造器。
- 不自动暂存、提交、合并、推送或删除分支。本计划内“检查点”由持久快照/补丁和校验和提供，不套用技能默认的频繁提交。
- 每批及最终在 workspace 和 GOWORK=off 各双生成、零冲突/无 never reduced、build/vet/race/lint、稳定 ID 语料差分、定向投影；代码有修正则重跑门禁再评审。
- 普通 SELECT 的可复现 B/op 或 allocs/op 增长不接受；任一代表基准显著且可复现回退 >5%（p<0.05）须调整。

## 评审重点

1. 内嵌时先后求值、局部变量遮蔽和同名字段不能改变原参数/字面量语义，由任务 1 的改写器反例及各族实际投影覆盖。
2. PG CTAS/物化视图和普通表的入口、节点、UNLOGGED/EXECUTE/LIKE 旧边界，由任务 2 覆盖。
3. SELECT/集合查询的括号和尾部归属、共享节点引用与递归不能因展开丢失，由任务 4 覆盖。
4. 名称/字面量原拼写、多字节 Span、参数 Index 和错误后复用，由任务 3/5/6 覆盖。
5. 全量账本不能把未分类函数、隐式动作或异名规则漏掉，由任务 7 的集合相等与未决项为零检查覆盖。

## 文件职责

- 两仓 `parser/grammar.y`：唯一文法源，逐语句族修改动作。
- 两仓 `parser/parser_generated.go`：仅经原生成链更新，验证解析表与基线一致。
- 两仓 `parser/*_syntax.go`、PG `parser/ast_builder_util.go`、`parser/create_table*.go`、My `parser/replication.go`：实际调用迁移涉及的私有组装代码；不无关重排。
- 两仓 `tests/ddl_core_alignment_test.go` 及已有 query/expression 等测试：公开入口行为回归，先对当前实现运行。
- PG `.git/local-backups/grammar-inline-full-20261128/`：主执行账本、词法清单、AST 改写器及自测、全套验证和基线；在 My 对应目录同步设计、关键清单和验收摘要。
- 本仓 `docs/superpowers/specs/`、`docs/superpowers/plans/`：用户可检查的设计与计划。

## Task 0: 分支、工具依赖和可重建基线

**Files:** 两仓 Git 分支；两仓 `.git/local-backups/grammar-inline-full-20261128/`；旧试点脚本只读参考副本 `pilot-tools/`。

**Interfaces:** 输入 base.txt、源码快照、grammar-inventory.json；输出 `baseline/{workspace,independent}/{myparser,pgparser}/` 的生成、语料、探针、基准数据和工具版本清单，所有脚本只引用项目内持久路径。

- [x] 核对当前分支、索引、工作区、main/试点提交和快照，在两原项目 `git switch -c refactor/grammar-inline-full`；保留设计文档未提交。
- [x] 用旧脚本依赖清单恢复本轮需要的探针/语料/基准工具到持久目录；读取脚本逐项检查所有输入，冻结输入 ID 和校验和。不得把复制入口脚本当完成恢复。
- [x] 用当前提交的基线归档/独立测试二进制保留 A/B 比较能力；不让 baseline 解析器引用候选代码。记录 workspace 依赖路径与 GOWORK=off 依赖路径。
- [x] 两模式生成/冲突与静态门禁、语料 ID 唯一性、定向 AST/诊断/Visitor/Restore 投影全部取得本轮基线。预期：生成一致，0/0 冲突，无未归约，所有命令退出 0。
- [x] 记录语义栈大小和代表性 SELECT/CTAS/建表/DML/集合/表达式的同工具链基准输入，保留基线二进制。

## Task 1: 可验证的动作改写和全量账本

**Files:** 主证据目录内 `rewrite/` 的标准库 Go AST 工具/测试、Python 词法驱动/自测，`rules.tsv`、`alternatives.tsv`、`actions.tsv`、`helpers.tsv`、`check-structure.py`。

**Interfaces:** 输入原文动作和规则/备选稳定 ID；输出修改建议、明确的跳过原因、原文区间和类别。`rewriteAction(code string) (string, error)` 只改 AST 节点字段表示，词法驱动负责 yacc 语义引用的可逆占位与动作区间，不能在字符串/注释内替换 `$n`。

- [x] 先写改写器测试：直接结果节点、局部节点、嵌入 Base、嵌套节点、空/有值字段、同名变量遮蔽、原参数求值顺序、字符串/注释中的花括号和 yacc 引用、中间动作。变更前自测应明确 FAIL，不能因语法错误失败。
- [x] 实现最小标准库改写器及词法驱动；不对源码字符串用全局正则做 Go 重写。必须保留全部注释；无法证明安全的语法输出待人工处理原因，禁止静默跳过。
- [x] 跑全部工具自测，预期 PASS；对当前 grammar 跑结构规范检查，记录仍含直接纯构造的 RED 数量。产生建议先以 dry-run 检查，不直接批量写源。
- [x] 对 1,438 个规则/5,881 备选/4,284 显式动作分配唯一责任批次，候选 helper 逐个记录生产与测试引用、来源、转换/算法/映射分类。保留隐式动作和非构造规则的记录。

## Task 2: DDL 全族及 PG CTAS 清理

**Files:** 两仓 grammar 的 DDL 动作和所需私有辅助函数；PG `parser/create_table.go` / `_test.go`；两仓 `tests/ddl_core_alignment_test.go`。

**Interfaces:** 使用任务 1 的规则清单和修改器；产出 DDL 字段全部可见且骨架/行为不变的 grammar，其他任务不再引用被删 CTAS 构造器。

- [x] 先补公开入口断言并在基线上通过：PG CTAS 四分支的临时性、IfNotExists、持久性、查询/Execute、Span；物化视图保持当前节点类型与标志；原 CREATE TABLE 试点用例全保留。
- [x] 先记录 DDL 结构检查 RED，再按工具建议和精确源码逐项内嵌表/视图/索引/序列/约束/模式及其他 DDL 映射；保留计算、转换和检查路径。
- [x] 在最后一个引用迁移后移除 PG create_table 私有构造器和仅测它的测试；公开回归须覆盖删前断言。
- [x] 运行 DDL 结构检查、公开用例及完整本批双模式门禁，预期全部通过，解析表/ID 结果零变化；加载 ponytail-review 审核本批，修正后重跑。

## Task 3: DML 与输入输出动作

**Files:** 两仓 INSERT/REPLACE、UPDATE、DELETE、MERGE、RETURNING、COPY/LOAD 相关 grammar；对应现有测试文件和被引用私有辅助函数。

**Interfaces:** 依赖任务 1 的改写/结构检查；保留任务 2 已清理接口的无引用状态。

- [x] 对本批实际被改每个动作先准备基线投影和边界输入；必须包含列/赋值顺序、无值分支、冲突分支、查询来源、多个参数及失败后同一 parser 再解析。
- [x] 记录本批结构 RED，逐项展开纯映射和直接节点字面量，公共 helper 仍有其他调用时保留。
- [x] 本批结构 GREEN、公开回归、完整双模式门禁及 ponytail-review 通过后记录检查点。

## Task 4: 查询、集合和表来源

**Files:** 两仓查询相关 grammar、`parser/query_syntax.go`，以及已有查询/分页/集合/窗口/CTE 回归测试。

**Interfaces:** 依赖任务 1 分类；保留算法所需的原输入/返回类型，不改变任务 3 的查询节点接口。

- [x] 在基线上固定括号内外 ORDER/LIMIT、WITH/递归 CTE、集合优先级、JOIN 条件/别名、VALUES/TABLE 尾部、锁和窗口输入的节点及 Span 投影；覆盖原 helper 的每个被改分支。
- [x] 记录本批结构 RED，内嵌可分离的字段组装；对 buildSetOpr、setSelectOptions 等递归/算法逐项解释保留或分离后的边界，禁止机械展开递归。
- [x] 本批结构 GREEN、公开回归、完整双模式门禁、代表查询分配/耗时及 ponytail-review 通过。

## Task 5: 表达式、字面量、函数、类型与变量

**Files:** 两仓表达式相关 grammar、实际被迁移的 `parser/expression_syntax.go` 等 helper、现有表达式/类型/变量测试。

**Interfaces:** 依赖任务 1 的无重求值改写和任务 4 保留的查询节点契约。

- [x] 固定二元/空值/真假/IN/BETWEEN、函数、精确字面量、类型修饰和变量的当前公开解析投影；包含多字节/带引号输入、极值/非法输入、参数 Index。
- [x] 记录本批结构 RED，展开纯表达式包装及本批直接 AST 构造，保留源码恢复、类型/数值合法性算法与诊断；编译验证导入与嵌入字段路径。
- [x] 本批结构 GREEN、公开回归、完整双模式门禁、表达式/SELECT 性能及 ponytail-review 通过。

## Task 6: 事务、权限、管理、例程及余下规则

**Files:** 两仓剩余 grammar 动作和实际被引用的 role/replication/sequence 等私有 helper；对应现有测试。

**Interfaces:** 依赖任务 1 全量账本；使用前五批已清理后的最终私有 helper 引用状态。

- [x] 固定所有被改管理/权限/事务/例程动作的当前正反例；覆盖原子例程入口限制、方言兼容、警告、错误分类和畸形批次后复用。
- [x] 本批结构 RED→GREEN，展开纯映射；完整审查 prologue/epilogue、列表、可选规则、标识符/关键字和隐式动作，记录保留原因且不改文法骨架。
- [x] 跑本批完整双模式门禁及 ponytail-review；所有失去生产引用的私有纯构造器均有明确删除或保留理由。

## Task 7: 全量收口和独立整体验收

**Files:** 两仓全部修改文件；证据目录 `ACCEPTANCE.md`、最终清单、补丁/校验和和完整门禁输出。

**Interfaces:** 消费所有批次的账本；产出全部规则覆盖与最终代码同一状态上的验证证据，不以中间结果替代最终验收。

- [x] 校验规则/备选/动作 ID 集合与基线严格相同，所有账本项目有结论，无未决/漏项；复核异名对照和全部 helper 保留理由。
- [x] 对最终状态重跑双模式各双生成、0/0 冲突/无未归约、表哈希、build/vet/race/lint、全量稳定 ID 语料及全部定向投影；预期零差异、零问题。
- [x] 同工具链绑核交替 A/B 各至少 10 次，核对 SELECT 分配和全部代表输入的 5% 显著回退阈值，保存全部样本/统计；检查语义栈仍为 176/480 B。
- [x] 在门禁全绿后加载 ponytail-review/requesting-code-review，由新上下文 reviewer 严格只读检查两仓完整未提交差异、账本和验收证据；任何代码修正后重跑门禁并再审，直到零问题。
- [x] 保存最终 diff/文件哈希与检查点，回读两仓分支/状态和用户改动保护证据；不提交或合并，报告覆盖范围、实测性能变化及保留边界。

## 自审与执行决定

规格各节均有任务覆盖：边界/持久化在任务 0；求值与动作位置在任务 1；各语句族在任务 2–6；全部行为/性能/遗漏/独立复核在任务 7。公共 helper 的清理由最后引用方负责，消除了批次间提前删符号的依赖冲突。

用户刚确认“按设计执行”，已有本会话主模型执行偏好继续有效；不为技能默认的计划交接再次申请同一范围的执行权限。没有授权的提交/合并/推送仍不执行。技能关于自动提交、清理 workspace、改 nil 为非 nil 的通用建议均服从本规格的保留行为与持久化约束。
