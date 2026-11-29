# PG 内部生成器退役实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans；按用户开工授权连续实施，不重复许可，不自动提交。

**Goal:** PG 直接维护 AST/关键词源码，生成链对齐 My，验证行为不变后删除整个 internal。

**Architecture:** 从冻结生成解析器精确提取每个规约分支的尾部 Span 调用，按动作顺序迁入 grammar.y；保留当前 AST 方法和全部词法契约，移除内部生成依赖。一次性机械工具和审计只存证据目录。

**Tech Stack:** 现有 Go、Python 标准库、goyacc v0.52.0、公共 yaccspan，不新增产品依赖。

**Spec:** `docs/superpowers/specs/2026-11-29-remove-internal-generators-design.md`

## Global Constraints

- 基线 PG 4ca52f6、My e519f86、parserkit 76dedfa；只修改 PG 产品。
- 保持全部公开 AST、494 关键词、515 兼容常量和解析行为；规则/优先级/生成表不变。
- 删除整个 internal，不换目录保留生成器，不修改 parserkit。
- 新分支 refactor/remove-internal-generators；不自动提交、合并、推送；原证据不变。

## Review Focus

- 中间动作、空动作、嵌套块、字符串/注释及提前跳转的 Span 调用位置保持原执行含义。
- 已有精确 Span、typed-nil、同一节点复用和空列表不因迁移改变。
- Visitor 的子节点顺序、Enter 替换检查、skip 和失败传播不退化；Restore 错误不被覆盖。
- 494 关键词分类和 515 个公开别名在停止生成后仍有独立冻结契约验证。
- 干净检出的 make generate 不依赖 internal，且不修改 AST/关键词源码；文档说明真实。

### Task 1: 冻结基线并验证机械迁移工具

**Files:** 证据目录 baseline.tar、*-baseline-state.json、迁移/动作审计工具与夹具。
**Interfaces:** 消费冻结 grammar.y / parser_generated.go；产出按动作顺序的 Span 清单及变换后文法。

- [ ] 为嵌套块、注释/字符串、空动作、显式已有调用及动作元数据写测试；观察缺少迁移结果的 RED。
- [ ] 实现严格匹配的 Span 提取和插入；拒绝数量、动作身份或词法内容漂移；工具 GREEN。
- [ ] 保存基线行为验证所需二进制、工具来源、语料清单及源码哈希。

Expected: 工具夹具全过；2344 动作和 1738 个补写点的完整对应无遗漏。

### Task 2: 显式 Span 与公共生成链

**Files:** parser/grammar.y、parser/parser_generated.go、Makefile；保留 internal 至本任务验证结束。
**Interfaces:** 消费 Task1 清单；产出不依赖内部生成器的解析器，与基线逐规约等价。

- [ ] 运行迁移工具，移除 Makefile 的三个内部生成调用，只使用原 goyacc 与公共 yaccspan。
- [ ] 双模式各两次 generate-check，核对声明、规则、优先级、生成表及全部动作。
- [ ] 运行产品完整 race 测试与基线/候选稳定 ID 全字段、诊断、边界和恢复差分。

Expected: 生成稳定且解析表完全相同；全部行为差分为零，允许的源码变化仅为 Span 调用进入动作块。

### Task 3: 直接维护源码并删除 internal

**Files:** ast/nodes.go、ast/constants.go、parser/keywords.go、parser/token_compat.go、相关契约测试、README.md；删除 internal 全部八个跟踪文件。
**Interfaces:** 消费已验证解析器和冻结词表；产出无 internal 的产品树与正常维护的源码。

- [ ] 补齐真实词法/分类及包外兼容常量保护；用受控错误副本证明缺项、错分类、错数值可检出。
- [ ] 保留 AST 当前方法与 Visitor/Restore 现有行为测试；去掉历史生成属性及生成说明。
- [ ] 在 Task2 行为验证通过后，删除 internal，更新 README 和生成一致性检查。

Expected: internal 不存在；无活动构建引用，AST/关键词/常量在去注释及文件名映射后逐 token 相同。

### Task 4: 完整门禁、独立终审与封存

**Files:** 本轮证据、ACCEPTANCE、progress、EVIDENCE.sha256 及 My 镜像。
**Interfaces:** 基于最终同一候选指纹复核 Task1—3 契约。

- [ ] 双模式各双生成及 build/vet/race/lint，全部退出码0、lint为0 issues。
- [ ] ponytail-review 与独立只读终审零意见；如修复产品则重新跑完整门禁。
- [ ] 封存源码状态、候选补丁、行为/工具审计、评审及校验清单，镜像后逐文件回读。

Expected: 所有门禁 PASS、无延后问题；My/parserkit 产品哈希不变；不提交、不合并、不推送。
