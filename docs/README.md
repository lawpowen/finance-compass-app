# Finance Compass 文档索引

本文档集与 `Finance Compass 0.10.1+45` 代码同时维护。代码行为为事实来源；计划能力必须明确标注为“计划中”。

当前已发布的最新版本为 `0.10.1+45` / `v0.10.1`（2026-09-29 公开发布，PR #9 合并到 `main`，合并提交 `4c1166b`，Release 为 Latest），收录 `codex/credit-billing-audit` 分支上 2026-09-29 的信用卡欠款、净资产溢缴、历史账期、原始账单与输入校验修复；其构建、附件校验、直链回读结果与未执行的平台检查见 v0.10.1 公开发布 QA。上一版本为 `0.10.0+44` / `v0.10.0`（2026-09-25 公开发布，PR #7），见 v0.10.0 公开发布 QA。

Homelab 同步 Web 和 GitHub 原生发布有各自的版本记录。源码中的 Web 缓存版本为 Web 28，发布范围见[变更记录](CHANGELOG.md)。

- [项目上下文](PROJECT_CONTEXT.md)
- [系统需求](SYSTEM_REQUIREMENTS.md)
- [系统架构](ARCHITECTURE.md)
- [模块设计](MODULE_DESIGN.md)
- [UI 参考基线](UI_REFERENCE.md)
- [全应用交互审计](INTERACTION_AUDIT.md)
- [数据设计与迁移](DATA_DESIGN.md)，含[账户余额的计算与保存](DATA_DESIGN.md#账户余额的计算与保存)
- [接口与导入导出](INTERFACES.md)
- [安全与运维](SECURITY_AND_OPERATIONS.md)
- [公开发布、测试版与数据恢复作业](RELEASE_WORKFLOW.md)
- [自托管 Web / PWA](SELF_HOSTING.md)
- [账号登录、跨设备同步与部署](SYNC_HOSTING.md)
- [同步版界面、提醒、主题与性能验收](plans/2026-11-23-sync-ui-and-reminders.md)
- [v0.10.1 公开发布 QA（2026-09-29）](public-release-qa-v0.10.1-2026-09-29.md)
- [v0.10.0 公开发布 QA（2026-09-25）](public-release-qa-v0.10.0-2026-09-25.md)
- [v0.9.1 公开发布 QA（2026-09-24）](public-release-qa-v0.9.1-2026-09-24.md)
- [v0.9.0 公开发布 QA（2026-08-04）](public-release-qa-v0.9.0-2026-08-04.md)
- [v0.8.0 公开发布 QA（2026-08-04）](public-release-qa-v0.8.0-2026-08-04.md)
- [测试与质量](TESTING_AND_QUALITY.md)
- [代码—文档追踪](TRACEABILITY.md)
- [变更记录](CHANGELOG.md)

## 本机代码索引

在项目根目录执行 `codegraph init --yes` 建立索引，执行 `codegraph sync` 更新索引，用 `codegraph status --json` 检查状态。已知符号的调用关系可用 `codegraph explore "FinanceRepository accountBalanceAt"` 或指定本项目绝对路径调用 `codegraph_explore`。索引范围见根目录的 `codegraph.json`。生成的 `.codegraph/` 留在本机。索引排除生成源码、构建产物和账本备份。查询结果以源码为准。

维护规则见项目根目录的 `AGENTS.md`。修改数据模型、页面流程、业务规则、接口或配置时，必须在同一变更中更新对应文档。
