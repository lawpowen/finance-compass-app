# Finance Compass 项目上下文

Finance Compass 是本地优先的个人财务管理应用。Flutter 客户端管理账户、交易、类别、预算、资产快照和目标，并提供报表与导入导出。原生端和静态 Web 使用本地账本。Homelab 同步 Web 允许同一账号在多个浏览器记账，用户也可选择独立的浏览器本地模式。

## 当前组件

| 组件 | 职责 |
| --- | --- |
| Flutter、Riverpod、Drift 和 SQLite | 跨平台界面、状态、领域计算及账本读写。 |
| Caddy 和 Node.js 同步服务 | 同源应用交付、用户名密码会话、按账号隔离的 SQLite 快照、修订检查与 Web Push。 |
| 可选 AI 网关与外部分享 | 分析客户端准备的摘要。AI 分析调用不写财务记录。 |

## 阅读顺序

1. [系统架构](ARCHITECTURE.md)说明运行模式和代码分层。
2. [模块设计](MODULE_DESIGN.md)说明各功能入口及职责。
3. [数据设计](DATA_DESIGN.md)说明余额入账、日期截止、快照及迁移。
4. [账号同步与部署](SYNC_HOSTING.md)说明队列、冲突和 Homelab 运维。
5. [测试与质量](TESTING_AND_QUALITY.md)记录验证范围。版本演进见[变更记录](CHANGELOG.md)。

2026 年 7 月的模板修复、网关工作树和远端记录属于[历史交接](HANDOFF.md)。
