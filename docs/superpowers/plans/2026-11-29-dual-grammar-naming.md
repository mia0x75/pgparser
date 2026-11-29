# 双仓文法命名实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans，沿用用户指定的主模型连续执行、原目录分支、无自动提交。

**Goal:** 全量统一两仓非终结符命名及全部动作局部绑定的职责表达，保持所有解析行为。按用户后续说明，主语句、子对象、同类型对象、输入/结果、转换别名和数字临时名均在范围内。

**Architecture:** 冻结当前候选，生成一对一命名映射；词法定位文法标识符，Go AST 绑定定位局部变量。逆映射证明结构等价，原验收驱动重跑双模式功能门禁。

**Tech Stack:** Python 3 标准库、Go 标准库、现有 goyacc v0.52.0 与 parserkit。

**Spec:** `docs/superpowers/specs/2026-11-29-dual-grammar-naming-design.md`

## Global Constraints

- 仅修改规则标识符、对应 `%type` 名称及局部绑定，必要时同步生成器的规则名匹配与相关测试。
- token、RHS 拓扑、规则/备选顺序、语义槽、Span、nil、参数、诊断、恢复与 AST 接口不变。
- 禁止提交、合并、推送、移动或丢弃现有修改；证据放 `.git/local-backups/grammar-naming-20261129/`。

## Review Focus

- 字符串、注释、字段与被遮蔽的同名局部变量不可被误替换：绑定重命名自测与 Go token 等价比较。
- 间接可空规则与非空 `Opt` 名称不可漏扫：固定点可空分析与完整规则账本。
- 两条 PG WHERE 规则的游标支持不可混淆：一对一映射与规则/动作位置等价。
- 生成器的规则名匹配不可失效：全仓旧规则名引用扫描与生成后 Span/全字段差分。
- 已封存验收不可被覆盖后冒充新候选：新阶段目录、新候选源码哈希与独立验收报告。

### Task 1: 全量映射及机械工具

**Files:** 创建证据目录中的 `rename.py`、`rename.go`、`rename_test.go`、`names.json`、`rules.tsv`、`actions.json`。

**Interfaces:** 消费冻结的两份 `*.before.y` 与历史词法驱动；产出新文法、规则映射、局部绑定映射和等价报告。

- [x] 固定点计算可空性，结合全部调用方/产生式逐规则选取职责名并记录理由，不机械追加 Opt。
- [x] 对全部绑定改名先写覆盖遮蔽/字段/字符串/冲突的自测并观察失败，再实现 Go AST 定位。
- [x] 验证映射单射、重复运行无新增修改，逆映射后结构与动作逐 token 相同。

### Task 2: 应用与关联引用

**Files:** 修改双仓 `parser/grammar.y`、生成的 `parser/parser_generated.go`，必要时修改规则名驱动；不直接编辑生成文件。

**Interfaces:** 使用 Task 1 审核映射和工具；产出可生成、结构等价的候选。

- [x] 完整搜索旧规则名在生成器、测试、配置和历史文档之外的引用，记录处置。
- [x] 应用后读取 diff 与完整等价报告，再生成两仓 parser。
- [x] 检查全部局部绑定的命名与角色，零数字后缀、零变量捕获；主语句、同类型列、标量、源/目标等回归通过。

### Task 3: 门禁、审查与封存

**Files:** 新证据阶段目录、`ACCEPTANCE.md`、`EVIDENCE.sha256` 与 My 镜像；更新进度。

**Interfaces:** 复用旧验收工具、overlay 和冻结行为基线；新命名映射用于规范化规则/动作审计。

- [x] 最终命名评审3组意见修复后，两模式各双生成、零冲突、build/vet/race/lint，全部退出 0；旧候选完整门禁已归档revision-1。
- [x] 对修复后的候选重新比较稳定 ID 语料、完整字段、边界、诊断、Visitor/Restore、yacc 数值表及语义栈，全部相同。
- [x] 静态门禁通过后加载 ponytail-review；独立只读复核全部命名映射与局部绑定。3组Minor修复后重跑完整门禁及性能，复审0意见PASS，范围边界已逐项裁决。
- [x] 保存源码状态与补丁哈希，镜像并校验本轮完整证据；记录未提交状态。最终验收见PG本轮证据目录ACCEPTANCE.md，My final-evidence镜像逐文件校验通过。

计划自审：每条行为边界均由结构等价或运行差分覆盖；不添加依赖，不引入新的产品逻辑或性能优化。
