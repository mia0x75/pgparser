# 双仓文法声明区统一实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans；按用户双仓同步开工授权连续实施，不重复流程许可。

**Goal:** 统一双仓入口标记以上的命名和布局及相关 Go 实现，保留行为和 createTableParts。

**Architecture:** 冻结现有 main，逐符号建立一对一映射；通过 Go 类型信息定位 Go 引用，通过文法词法清单处理声明、RHS 和动作；使用固定 token 数值及旧导出别名保护兼容。

**Tech Stack:** 现有 Go、goyacc v0.52.0、parserkit、gopls、Python 标准库；不增加产品依赖。

**Spec:** `docs/superpowers/specs/2026-11-29-dual-grammar-declarations-design.md`

## Global Constraints

- My 基线6c3d253、PG基线bad20c6，两仓在原目录refactor/grammar-declarations工作，不改main。
- createTableParts完全不动；不改变语法结构、AST、token数值、优先级、诊断或恢复，不新增依赖/豁免。
- 文法重排导致的内部编号变化用规范化LR状态验证，不以裸表哈希代替行为判断。
- 不自动提交/合并/推送；本轮证据独立保存，不改旧封存。

## Review Focus

- token与局部变量/字段同名时，不能误替换绑定；工具夹具及完整动作等价比较覆盖。
- 一个token的多个SQL别名不可因统一名字被拆分或合并；全关键词映射和数值快照覆盖。
- PG旧导出常量及词法桥接不可失效；包外兼容编译及词法集成用例覆盖。
- 声明排序不可改变优先级关系和错误恢复；规范化状态和诊断差分覆盖。
- createTableParts排除项、My关键词分类和PG生成来源不可遗漏；精确快照、词表一致性和双生成覆盖。

### Task 1: 完整盘点、映射与基线

**Files:** 证据目录source-before.json、inventory.json、映射和baseline/；双仓grammar.y、关键词和扫描相关Go只读。
**Interfaces:** 消费冻结源码和生成常量，产出每个token的数值/类型/拼写、全部语义槽、引用边界及候选映射。

- [ ] 全量审计My776 / PG515个token和所有语义槽，核对缩写与跨仓同职责对应。
- [ ] 确认生成链、关键词多别名、词法桥接、包外引用与createTableParts排除边界。
- [ ] 保存当前完整门禁、语料和性能基线来源，准备本轮独立对照。

### Task 2: 机械变换与同形声明

**Files:** 证据目录改写工具及自测；双仓grammar.y、parser/*.go必要引用。
**Interfaces:** 消费Task1单射映射，产出保留token数值、语义类型和规则骨架的新源码。

- [ ] 对词法、作用域、选择器/字段、字符串注释和声明重排写工具自测并观察RED。
- [ ] 实现Go语义绑定变换及文法分区变换；自测GREEN，检查逆映射、所有声明的布局及排除项。
- [ ] 双仓应用并再生成，更新相关词法桥接及测试；检查导出常量兼容。

### Task 3: 关键词文件职责与生成一致性

**Files:** My parser/keywords.go及原misc.go职责分离；PG关键词来源/生成和兼容常量文件；必要测试/Makefile。
**Interfaces:** 保留原查表、别名、SQL模式及分类契约，产出可双次稳定生成的统一职责文件。

- [ ] 先以真实关键词识别和别名/分类用例建立保护，再迁移词表并核对完整映射。
- [ ] 核对PG生成来源，补齐最小可复验生成步骤；保留原运行时查表结构，避免顺带性能改造。
- [ ] 运行所有相关测试与双生成，确认createTableParts仍逐字相同。

### Task 4: 全量验收与独立复核

**Files:** 本轮功能、全字段、LR状态、性能结果、最终评审、ACCEPTANCE和镜像。
**Interfaces:** 使用Task2/3最终指纹，对照Task1冻结的行为和全部声明身份。

- [ ] workspace及GOWORK=off各双生成、0冲突、build/vet/race/lint全绿。
- [ ] 规范化文法、动作、LR状态及稳定ID全字段/边界/诊断差分一致，token数值与旧导出兼容保持。
- [ ] 当前候选独立性能采样通过既定门槛；门禁后ponytail-review及独立复核零意见。
- [ ] 保存全部源码状态/映射/补丁哈希并镜像校验，报告差异边界和未提交状态。
