# 变更记录

## Web 48（2026-12-29）

Homelab 已部署前端提交 `2a9b560`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync48`，主程序 SHA-256 `be766101a916a3bfe66d6bc36becd2024ba0aa4c2c5fc586b6890a32ff311f8a`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### 全仓静态诊断清零与 Flutter 3.44 废弃 API 全面迁移

- **行为**：无破坏性界面变动，全面迁移 Flutter 3.44 废弃 API 并清零全仓历史累积的 67 条静态诊断 info，提升 widget 常量复用、异步上下文安全与长期框架升级兼容性。
- **设计**：
  - 迁移全部 10 处 `DropdownButtonFormField.value` → `initialValue`、3 处 `ReorderableListView.onReorder` → `onReorderItem`（按新索引语义移除旧的 `newIndex -= 1` 偏移并同步更新测试）、3 处 `ListView.cacheExtent` → `ScrollCacheExtent.pixels(...)`、2 处 `TickerMode.of(context)` → `TickerMode.valuesOf(context).enabled`。
  - 修复 `transactions_v2_screen.dart` 跨异步间隙的 `context.mounted` 守卫、`transaction_automation_pages.dart` 公共构造暴露私有类型（`_TemplatePresentation`/`_RecurringPresentation` 改为公开类型）、移除冗余 import 与多余插值花括号、补全 `const` 构造函数，并将 `test/ai_analysis_integration_test.dart` 的 `print` 迁移为 `debugPrint`；PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync48`。
- **安全与运维**：仅更新前端 `web` 容器，原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷保持运行。
- **文档**：同步更新 `docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：严格模式 `flutter analyze` 输出 **`No issues found!`**（0 error / 0 warning / 0 info）；Flutter 全仓测试 576 项通过、2 项条件跳过、0 失败；Node Web 测试 25 项通过；Homelab 健康检查 HTTP 200、公网 `service-worker.js`（`sync48`）、`precache-hashes.json` 与 `main.dart.js` SHA-256 一致，`sync` 与 `agy` 桥接保持健康运行。
- **限制**：无新增限制，后续提交可直接执行不带 `--no-fatal-infos` 的严格 `flutter analyze` 门禁。

## Web 47（2026-12-28）

Homelab 已部署前端提交 `e109127`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync47`，主程序 SHA-256 `fe6fae79ceb99ad62f53e4d6e8e1425f32d0668d391d377f73097e77dd61e59f`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### AI 理财助手本地 0ms 账本速览、生成状态胶囊、一键重试与智能追问

- **行为**：
  - **0ms「账本实时速览」卡**：打开 AI 理财助手空状态时，无需等待服务端模型冷启动，直接基于本地缓存秒出三项核心体检指标——本月消费与预算已用率、未来 30 天预计现金与未安排信用卡待还、当前净资产与较上月变化。
  - **生成状态胶囊**：AI 思考与工具调用期间改为带图标的边框状态胶囊（明确标示当前步骤与「已同步账本分析中」），消除纯灰字干等误以为卡死的焦虑。
  - **出错一键「重试上一问」**：若网络抖动或生成异常，错误提示右侧直接出现「重试上一问」按钮，无需重新输入即可重发。
  - **上下文智能「快捷追问」**：AI 回答完成后（非拒答），在输入框上方根据刚聊的话题（预算/超支、信用卡/还款/贷款或综合理财）自动推荐 3 个一键追问入口。
- **设计**：在 `lib/src/features/ai/ai_chat_screen.dart` 新增 `_LocalBriefingCard`（经 `ref.exists(financeRepositoryProvider)` 安全读取已载入账本快照并复用 Web 45 缓存）、`_retryableQuestion` 与 `_followUpSuggestions`；服务端门控与安全边界保持原样，无数据库或同步协议变更；PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync47`。
- **安全与运维**：仅更新前端 `web` 容器，原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷保持运行。
- **文档**：同步更新 `docs/MODULE_DESIGN.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 576 项通过、2 项条件跳过、0 失败；Node Web 测试 25 项通过；Homelab 健康检查 HTTP 200、公网 `service-worker.js`（`sync47`）、`precache-hashes.json` 与 `main.dart.js` SHA-256 一致，`sync` 与 `agy` 桥接保持健康运行。
- **限制**：服务端门控与模型推理仍遵循严格的只读安全门控策略；本地实时速览卡基于本机账本快照即时渲染，若存在待上传改动，AI 深度分析仍以服务端已同步修订版为准。

## Web 46（2026-12-28）

Homelab 已部署前端提交 `733f405`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync46`，主程序 SHA-256 `0ca94520cf3651e1ddbd2fc5ce9ad1621d617d63fe2cf87f2a47e46db921fdd9`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### 高频记账提速、总览/报表环比洞察与桌面快捷键

- **行为**：
  - **连续记账（「保存并再记一笔」）**：在总览与交易页新建交易时新增「保存并再记一笔」按钮（支持桌面快捷键 `Ctrl/Cmd + Shift + Enter`），保存后保留当前交易类型、账户、日期与状态，自动清空金额与备注并滑回顶部，同时在标题栏显示「已连记 N 笔」徽章，适合一次补记多笔消费。
  - **一键常用模板快捷条 + 智能高频分类**：新建交易时直接在金额上方横向展示前 6 个常用模板芯片（点击直接填好金额/账户/分类/商户，打开「套用模板」弹窗时自动让位避免重叠）；下方快捷分类芯片由静态顺序升级为按最近 90 天使用频率加权排序（近 30 天权重更高），最常记的分类自动置顶。
  - **总览与报表「较上月环比」洞察**：总览 4 格 KPI 卡片右上新增较上月环比标签（净资产/结余较上月增减额、收入与支出较上月百分比变化，其中支出下降标绿、上升标红）；报表实际现金流卡片底部新增「本月环比」摘要行，展示本月消费支出与实际现金净流入较上月的变化。
  - **桌面端全局快捷键**：无文本输入聚焦且无弹窗/二级页面时，按 `1`–`6` 一键切换六大主模块，按 `N` 快速打开新增交易记账页。
- **设计**：扩展 `TransactionComposerPage` 支持可选 `onSaveAndContinue` 回调与 `_quickCategoriesForType` 频次排序；`DashboardV2Screen` 与 `ReportsV2Screen` 复用 Web 45 缓存后的 `balanceSheetAt`、`totalIncomeForMonth`、`totalExpenseForMonth` 与 `actualCashFlowSummaryForMonth` 计算环比；`HomeScreen` 通过 `FocusManager.instance.addEarlyKeyEventHandler` 安全处理全局快捷键；无数据库 schema 或同步协议变更，PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync46`。
- **安全与运维**：仅更新前端 `web` 容器，原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷保持运行。
- **文档**：同步更新 `docs/SYSTEM_REQUIREMENTS.md`、`docs/MODULE_DESIGN.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 573 项通过、2 项条件跳过、0 失败；Node Web 测试 25 项通过；Homelab 健康检查 HTTP 200、公网 `service-worker.js`（`sync46`）、`precache-hashes.json` 与 `main.dart.js` SHA-256 一致，`sync` 与 `agy` 桥接保持健康运行。
- **限制**：桌面快捷键仅在实体键盘且无文本输入框聚焦、无二级页面/弹窗打开时触发，避免干扰中文输入法与表单录入。

## Web 45（2026-12-28）

Homelab 已部署前端提交 `836c419`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync45`，主程序 SHA-256 `292b0abaa7b3e8f8a11d6a0ea97bcceff3f8f80bc13dad8d67405937ba57abd8`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### PWA 哈希增量更新提速与核心计算引擎性能优化

- **行为**：PWA 版本更新与首次安装大幅减负：从 `CORE` 预缓存移除 Dart2JS 发布包不使用的 6 份 `skwasm`/`wimp` WASM 运行时（首装立减约 11.7 MB），并通过构建期 SHA-256 清单 `precache-hashes.json` 在版本升级时零流量复用旧缓存中未变动的大体量字体（`MiSans-Regular.ttf`、`MisansTC-Regular.ttf`）、CanvasKit 引擎、SQLite WASM 与回退字体，跨版本更新仅需增量拉取变更文件（如 `main.dart.js`），并以 6 路并发重试代替一次性全量并发；同时全面提速账户余额、资产负债表、净资产历史、月度现金流、信用卡账单及页面交互流畅度。
- **设计**：
  - 构建与缓存：`tool/build_web.sh` 与 `tool/build_web.ps1` 构建期生成 `precache-hashes.json`；`web/service-worker.js` 按清单哈希跨壳复用未变资源并升级至 `finance-compass-shell-consent-v0.10.1-sync45`；`deploy/sync/Caddyfile` 与 `deploy/selfhost/Caddyfile` 将 `/precache-hashes.json` 纳入 `no-cache, no-store, must-revalidate`，并为 `/fonts/*` 配置 `max-age=31536000, immutable`、为 `/canvaskit/*`、`/assets/*`、`/icons/*`、`/sqlite3.wasm`、`/drift_worker.js` 配置 `public, max-age=86400`。
  - 计算与渲染：`AccountValuationBook` 引入排序数组二分查找 + `Float64List` 前缀和与 `balanceAt` 缓存（`O(log S + log M)`）；`FinanceRepository` 消除 getter 重复 `List.unmodifiable` 拷贝，新增 `O(1)` 账户查表、按月/按账户交易桶（含 `transactionsForMonth`）及 `balanceSheetAt`、`totalAssetHistory`、`assetGoalSummaries`、月度实际现金流/收支合计与信用卡账单覆盖金额的同修订 memoization；`buildCreditCardPaymentReminders` 按卡单遍分桶；`compassMoney` 复用静态千分位正则；`TransactionsV2Screen`、`BudgetsV2Screen` 与 `AccountsV2Screen` 补齐按月桶/视图级缓存。
- **安全与运维**：仅更新前端 `web` 容器，无数据库 schema、同步协议或认证变更；原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷保持运行。
- **文档**：同步更新 `docs/ARCHITECTURE.md`、`docs/SECURITY_AND_OPERATIONS.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 570 项通过、2 项条件跳过、0 失败；Node 全仓测试 136 项通过、3 项条件跳过、0 失败（含新增 4 项 `service_worker.test.mjs` 用例）；Homelab `caddy validate` 通过、健康检查 HTTP 200、公网 `service-worker.js`（`sync45`）、`precache-hashes.json`、`/fonts/*` 长期缓存头及 `main.dart.js` SHA-256 全部校验通过。
- **限制**：从不含 `precache-hashes.json` 的旧版（如 `sync44`）首次升级到 `sync45` 时仍需拉取一次 `CORE` 并写入清单（已减少 11.7 MB 并复用 102 份回退字体），从 `sync45` 升级至后续所有版本起将全程生效全量哈希零流量复用。

## Web 44（2026-12-27）

Homelab 已部署前端提交 `05567ba`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync44`，主程序 SHA-256 `870d15615c1b2a1aa349ac7103068009075a238280c1a0ef9b2974a8e28c778f`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### 账户统计截止支持选择未来月份

- **行为**：账户页顶部「统计截止」选择器升级为「历史与本月 / 未来月份」两栏切换，除保留原有历史月份与「本月」外，现可向未来选择至少 24 个月（若存在更晚的已入账未来分期、余额快照或贷款起始月则自动延伸，上限 120 个月）。切换到未来月份后，资产与负债总额、账户余额、信用卡已用额度、借入贷款本金与账户详情页均按所选未来月末自动重算，并显示「未来统计 · 截至 YYYY年M月末」提示横幅与「返回本月」按钮；明确包含截至该月末已记录的实际交易/分期、余额快照与生效贷款，不包含「计划中（planned）」交易，且资产目标进度仍按当前日期统计。
- **设计**：复用既有 `AccountBalanceCalculator` / `AccountLedger` 的 `asOf` 截止计算能力，仅更新 `accounts_v2_screen.dart` 截止月份弹窗与横幅逻辑以及 `account_detail_screen.dart`、`credit_card_detail_screen.dart`、`loan_detail_screen.dart` 的未来截止横幅文案与配色，无数据库 schema 或同步协议变更；PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync44`。
- **安全与运维**：通过 `sh deploy/sync/homelab-compose.sh up -d --build --no-deps web` 仅更新前端 `web` 容器，原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷保持运行。
- **文档**：同步更新 `docs/SYSTEM_REQUIREMENTS.md`、`docs/MODULE_DESIGN.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 568 项通过、2 项条件跳过、0 失败；Homelab 健康检查 HTTP 200，本地与公网 `service-worker.js`（`sync44`）及 `main.dart.js` SHA-256 一致，`sync` 与 `agy` 桥接保持健康运行。
- **限制**：未来统计仅统计截至目标月末已入账的实际记录（含未来分期、快照与生效贷款），不将 `planned` 计划交易计入账户余额。

## Web 43（2026-12-27）

Homelab 已部署前端提交 `40e86f8`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync43`，主程序 SHA-256 `31d766e5213b6ceb63af25753982bab0e4e5030b74fbc20b90340dafdbd70cba`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### 预算历史修改覆盖后续规则与生效规则记录时间线

- **行为**：编辑历史月份预算（如 2026年4月）且该类别在更晚月份（如 2026年6月）已存在规则时，预算编辑器内联提示后续规则明细，并支持一键切换「覆盖后续规则，一直沿用」（保存时自动删除更晚月份的旧规则，使本次修改的预算与结转一路连续生效至今）；同时保留默认的「保留后续规则」以免误删已规划变更。预算详情页新增「生效规则记录」时间线卡片，列出该类别全部生效节点（标注「当前沿用」「后续生效」与结转状态），支持直接点击编辑或单独删除任一节点。
- **设计**：`BudgetLedger.preview` 新增 `overrideFutureRules` 参数以在预览下月预算时实时忽略被覆盖的后续规则；保存时通过 `AppDatabase.applyBudgetChanges` 在单笔事务内原子更新目标月份规则并删除后续旧规则，无数据库 schema 或 JSON v3 变更；PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync43`。
- **安全与运维**：仅更新前端 `web` 容器，沿用原 `sync` 容器、`agy_hydrogen` 桥接与 SQLite 账本卷。
- **文档**：同步更新 `docs/DATA_DESIGN.md`、`docs/MODULE_DESIGN.md`、`docs/UI_REFERENCE.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 567 项通过、2 项条件跳过、0 失败；Homelab 健康检查 HTTP 200，公网 `service-worker.js`（`sync43`）与 `main.dart.js` SHA-256 一致，`sync` 与 `agy` 桥接保持健康运行。
- **限制**：默认保持「保留后续规则」以防止误删后续计划，需整体覆盖时在编辑页一键切换即可。

## Web 42（2026-12-27）

Homelab 已部署前端提交 `fc90825`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync42`，主程序 SHA-256 `3bc3a7ac433ee5540bef1becbb4b37cf20ffe486f42cdfdf708f2b9ee1ce533a`；原同步容器 `e69dca0ffa4f`、`agy_hydrogen` 与原账本卷保持运行）。

### 版本信息页手动检查更新与精简外链/二维码

- **行为**：设置页「版本信息」（`FinanceCompassAboutPage`）新增「版本更新」卡片与「检查新版本」按钮，点击后立即向服务器请求检查更新（绕过 60 秒前台节流），并在就绪或检测到新版时提供「立即更新」/「立即刷新加载新版」操作；移除所有 GitHub 外部链接（源代码、下载最新版本、报告问题）以及赞助说明与 Touch 'n Go 收款二维码。
- **设计**：新增 `lib/src/core/sync/pwa_update_status.dart` 与 `window.financeCompassCheckForUpdate()` / `window.financeCompassReloadPage()` 桥接；`web/service-worker.js` 在 `precache()` 中复用既有 shell 缓存中已存在的不可变字体文件，缺失字体按 6 路小批次重试拉取，避免移动端一次性并发 102 个字体请求导致后台更新失败；从 `pubspec.yaml` 与 `CORE` 预缓存移除不再使用的收款码资源，PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync42`。
- **安全与运维**：仅更新前端容器，无数据库、同步协议或认证变更；保留原 `sync` 容器与账本卷运行。
- **文档**：同步更新 `docs/SYSTEM_REQUIREMENTS.md`、`docs/MODULE_DESIGN.md`、`docs/UI_REFERENCE.md`、`docs/INTERACTION_AUDIT.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 566 项通过、2 项条件跳过、0 失败；`node --check` 校验 `web/pwa_bootstrap.js` 与 `web/service-worker.js` 通过；Homelab 健康检查 HTTP 200，公网 `service-worker.js`（`sync42`）、`pwa_bootstrap.js`（含 `financeCompassCheckForUpdate`）及 `main.dart.js` SHA-256 一致。
- **限制**：仍停留在 Web 40/41 旧版外壳的浏览器需先完成一次刷新或关闭重开加载到 Web 42，之后即可直接在版本信息页使用「检查新版本」按钮。

## Web 41（2026-12-27）

Homelab 已部署提交 `0b8ec19`（通过 `deploy/sync/homelab-compose.sh` 同步更新 `web` 与 `sync`，`finance-compass-shell-consent-v0.10.1-sync41`，主程序 SHA-256 `3f7aae005eadfc6e8d490d4e8fc1fcceaa7bf21046ece6568f9a4542038c538b`，`agy_hydrogen` / `gemini-4-hydrogen-low` 与原账本卷保持运行）。

### 按指定月份停用预算与单月预算支持

- **行为**：支持在不修改历史月份与历史结转的前提下，从指定月份起停用某个类别的独立预算（例如将子类别 `sport` 从下月起停用，使其支出自动并入父类别 `personal care` 的合并预算；或将仅在生日月生效的 `others` 预算设为「仅本月生效」，下月自动归 0 停用）。预算详情页提供「从 YYYY年M月 起停用」/「仅本月生效（下月停用）」入口；预算编辑器支持直接填 `0` 停用以及「生效周期（持续沿用 / 仅本月生效）」选择器；预算页在当月存在停用规则时展示「已停用预算」列表并支持恢复/撤销。
- **设计**：复用既有 `budgets.amount = 0`（且 `rollover_enabled = false`）作为从 `month_key` 起生效的停用规则，沿用 SQLite v9 与完整备份 JSON v3，无需数据库迁移；更新 `BudgetLedger`、`AppDatabase.applyBudgetChanges`、`FinanceRepository`、`BudgetMutations` 与服务端 `server/ai-ledger-context.mjs`，使停用月份自动从活跃预算排除、子类别支出向上归属最近有效父预算、且重新启用时断开历史结转链；PWA 缓存升级至 `finance-compass-shell-consent-v0.10.1-sync41`（`Web 41`）。
- **安全与运维**：无新增外部依赖或数据库结构变更，兼容现有 v3 同步校验（`server/snapshot.mjs`）与旧备份；上线前已通过在线备份 `/data/backups/ledger-pre-web41-20261227T103208Z.sqlite3` 验证并同步更新 `web` 与 `sync` 容器。
- **文档**：同步更新 `docs/SYSTEM_REQUIREMENTS.md`、`docs/DATA_DESIGN.md`、`docs/MODULE_DESIGN.md`、`docs/UI_REFERENCE.md`、`docs/TESTING_AND_QUALITY.md`、`docs/CHANGELOG.md`。
- **验证**：`flutter analyze --no-fatal-infos` 0 error / 0 warning；Flutter 全仓测试 565 项通过、2 项条件跳过、0 失败；Node 服务端测试 111 项通过、1 项条件跳过、0 失败；Homelab 健康检查 HTTP 200、公网 `service-worker.js`（`sync41`）与 `main.dart.js` SHA-256 校验通过、SQLite 完整性与修订连续性校验通过。
- **限制**：未升级的旧客户端会将 `amount = 0` 的规则视为 0 元预算，需刷新 PWA 至 `sync41` 或更新原生端。

## Web 40（2026-12-25）

Homelab 已部署提交 `eef903d`（通过 `deploy/sync/homelab-compose.sh` 同步更新 `web` 与 `sync`，`finance-compass-shell-consent-v0.10.1-sync40`，主程序 SHA-256 `2d11dfed6a3fcfc43c6fbbfa3f4bc1d5b0b8d98dca33483af43a90a7cd39c675`，`agy_hydrogen` / `gemini-4-hydrogen-low` 与原账本卷保持运行）。

- **持久化可复用多会话 AI 对话**：服务端 SQLite 升级至 `schemaVersion = 2`，新增按账号隔离的 `ai_threads` 与 `ai_messages` 表（每账号上限 50 个会话、每会话上限 200 条消息，自动淘汰最早记录/成对消息）。新增 `GET /api/sync/v1/ai/threads`、`GET /api/sync/v1/ai/threads/:id`、`DELETE /api/sync/v1/ai/threads/:id` 接口，并在 `POST /api/sync/v1/ai/jobs` 支持可选 `threadId`；每轮回复完成（含拒答 `done`）后自动写入 SQLite。
- **自动恢复与历史对话抽屉**：重启、刷新或重新登录后自动恢复最近会话并重建最近 8 轮有效上下文（拒答与错误不污染上下文）；聊天页右上角新增「历史对话」底部抽屉（刷新、高亮当前会话、切换、删除）与「新建对话」按钮；「清空对话」会同步删除当前会话。
- **Homelab Compose 防呆与启动告警**：新增 `deploy/sync/homelab-compose.sh` 按 `runtime.env` 的 `FINANCE_AI_PROVIDER` 自动叠加 `compose.agy.yml` / `compose.codex.yml` 并校验文件存在；`server/sync.mjs` 在配置了 socket AI provider 但初始化返回 `null` 时输出显式启动告警；PWA 缓存升级至 `sync40`。

## Web 39（2026-12-24）

- **新增 4 套护眼暗色主题（共 7 套可选主题）**：在原有 3 套浅色主题（`黑白极简 monochrome`、`多巴胺 dopamine`、`苹果液态玻璃 liquidGlass`）基础上新增**暗夜极简（`obsidian`）**、**暗夜液态玻璃（`midnightGlass`）**、**暖夜护眼（`warmNight`）**与**暗夜多巴胺（`neonNight`）**，全套配色通过 WCAG-AA ≥ 4.5:1 对比度校验（`obsidian` 保留严格中性灰阶圆环）。
- **深色玻璃光学与控件适配**：更新 `CompassBackdropLayer` 暗色极光光斑、`CompassCard` / `FinanceDonutPanel` / `CompassStatusBadge` / `CompassPrimaryButton`、`home_screen.dart` 底部悬浮 Dock 晶体镜片与悬浮提示标签、记账口径卡/开关与输入框深色填充，确保夜间低刺激阅读与透光可读性；外观页增加「浅色 / 深色」标签与「暗色 / 深色 / 夜间 / 护眼」搜索直达；PWA 缓存升级至 `sync39`。

## Web 38（2026-12-20）

Homelab 已部署前端提交 `4b1df30`（仅重建并切换 `web` 容器，`finance-compass-shell-consent-v0.10.1-sync38`，主程序 SHA-256 `e73adceb4b1fb1831c1c6b6460abb9c0a42f2daf5cbdf1882e4385501c85151f`；原同步容器 `4a2fe9092489`、`agy_hydrogen` 与原账本卷保持运行）。

- **已登录同步账本离线缓存与无缝续用**：在浏览器 IndexedDB（`finance-compass-sync` v2）新增 `ledger-cache` 对象仓库，登录及每次同步拉取/确认上传后自动缓存当前账号的最新账本快照（退出登录时自动清除）。
- **断网自动进入同一份账本**：只要未主动退出登录，启动遇到网络故障/服务不可达（`status == null` 或 `>= 500`）时不再退回空白离线库或登录页，而是直接载入本机缓存并叠加 `ledger-outbox` 中未上传的改动；顶部显示「离线模式 · 已加载本机缓存账本，联网后自动同步」与「立即重连」按钮，恢复网络后自动上传离线改动并同步更新缓存。`HTTP 401`（会话过期）仍严格要求重新登录；登录页品牌图标补齐 `errorBuilder` 回退避免离线冷启动异常；PWA 缓存升级至 `sync38`。

## Web 37（2026-12-09）

Homelab 已部署提交 `4484ff5`（同步更新 `web`、`sync` 与宿主机 `agy-bridge`，`finance-compass-shell-consent-v0.10.1-sync37`，主程序 SHA-256 `27366b92bf4ff18e2a175d5510d295f86bcbdcef0550f292caac724d990e2880`，`agy_hydrogen` / `gemini-4-hydrogen-low` 与原账本卷保持运行）。

- **AI 助手服务端后台任务与断线续接**：新增按登录会话内存态隔离的后台任务接口（`POST /api/sync/v1/ai/jobs`、`GET /api/sync/v1/ai/jobs/:id/stream?after=<seq>`、`POST /api/sync/v1/ai/jobs/:id/cancel`、`GET /api/sync/v1/ai/jobs/latest`）与 10 秒 SSE 心跳（`: keepalive`）；手机切出浏览器/息屏断线不再中止服务端生成，切回前台后自动按 `lastSeq` 续接未收到的片段或通过 `latest` 恢复已完成/进行中的最近回复，显式点击「停止生成」或退出登录才会中止任务。
- **单次流式工具路由提速**：`deploy/sync/agy-turn.mjs` 合并原先独立的 `selector` 与 `answer` 子进程为单次流式调用（保留严格 schema 校验、空工作目录与 `toolPermission: "strict"` 约束），并更新 `deploy/sync/Caddyfile` 对 `/api/sync/v1/ai/jobs/*/stream` 关闭压缩并即时刷新；工具调用冒烟耗时从 `38.0s` 降至 `17.8s`，PWA 缓存升级至 `sync37`。

## Web 36（2026-12-09）

Homelab 已部署提交 `fa80324`（同步更新 `web`、`sync` 与宿主机 `agy-bridge`，`finance-compass-shell-consent-v0.10.1-sync36`，主程序 SHA-256 `84ba278cef1bf75024fca18f0d1bb522426b8d48ce4095bfadcf3b6b628da301`，`agy_hydrogen` / `gemini-4-hydrogen-low` 与原账本卷保持运行）。

- 「AI 理财助手」回复支持安全 Markdown 渲染（零新增第三方依赖的 `AiMarkdownView`）：支持标题、加粗/斜体/删除线/行内代码、无序与嵌套有序列表、引用块、分隔线、代码块及带列对齐与横向滚动的 GFM 表格，流式增量输出不闪烁不丢字，支持跨段落划词选择且「复制回复」保留原始 Markdown 文本。
- 安全边界保持不变：渲染层不解析任何 HTML、图片或可点击链接，拒答消息仍以纯文本 `SelectableText` 展示；服务端 `server/ai-chat.mjs` 允许模型使用基础 Markdown 组织结构并同步更新 `deploy/sync/codex-gateway.mjs` 提示词摘要，同时保留流式清洗器对 HTML/图片/链接/裸 URL 的拦截；PWA 缓存升级至 `sync36`。

## AI 后端切换至 Antigravity CLI Hydrogen（2026-12-09）

Homelab 已部署提交 `099c407`（仅重建并切换 `sync` 容器，使用 `compose.yml` + `compose.agy.yml`；Web 35 `sync35` 前端容器与原 SQLite 账本卷保持不变）。

- Homelab 内置「AI 理财助手」后端由 `codex_terra` 切换为官方 Antigravity CLI（`agy` 1.5.27）驱动的 `agy_hydrogen`（门控、查询选择与流式回答统一使用 `gemini-4-hydrogen-low`），并已停用禁用旧 `finance-compass-codex@lawpowen.service`。
- 新增私有 Unix socket 桥接服务 `finance-compass-agy@.service`、`deploy/sync/agy-gateway.mjs`、`deploy/sync/agy-turn.mjs` 与 `deploy/sync/compose.agy.yml`：空工作目录启动、账本数据仅经 stdin NDJSON 传入（不进入进程参数）、强制 `toolPermission: "strict"` 并拒绝任何本地工具/子代理步骤或模型漂移。
- 切换前通过隔离内存账本冒烟脚本 `tool/smoke_agy_hydrogen.mjs` 实测门控、`search_transactions`（2 笔 / `MYR 49.73`）与逐段流式输出（18 段）；线上 `sync` 健康检查与 SQLite 完整性校验均通过。

## Web 35（2026-12-08）

Homelab 已部署提交 `cb6cf41`（同步更新 `sync` 与 `web`，`finance-compass-shell-consent-v0.10.1-sync35`，主程序 SHA-256 `fc12e29781bc2dc55ee96025b19db42023e834b1525edb26a9cede13da45d0fa`，`codex_terra` / `gpt-6.1-terra` 与原账本卷保持运行）。

- 修复用信用卡充值现金/电子钱包（如信用卡充 ShopeePay 刷返现）时的实际现金口径：在交易页「需准备现金」与历史月份（未筛选特定账户时）、报表「实际现金流」及 AI 理财助手月度现金流中，`信用卡 → 现金/电子钱包` 转账不再计入现金流入，而是按月抵扣当月非还债现金支出（下限 0，不扣减信用卡/贷款还款），避免电子钱包消费与次月还卡重复计算。
- 总览银行现金余额预测及单账户筛选视图继续保留真实账户余额变动；PWA 缓存升级至 `sync35`。

## Web 34（2026-12-07）

Homelab 已部署提交 `27fac94`（同步更新 `sync` 与 `web`，`finance-compass-shell-consent-v0.10.1-sync34`，主程序 SHA-256 `5277189be2a7302c8cc039b8d0933a32aba2fa978adcfa0675a45c99d38a0035`，`codex_terra` / `gpt-6.1-terra` 与原账本卷保持运行）。

- 统一交易页历史月份（未按特定账户筛选时）、报表页「实际现金流」及 AI 理财助手月度现金流口径：只统计现金收支、调整及现金与信用卡/贷款往来，排除现金与理财、投资、退休账户间的内部转入与赎回（由报表投资板块单独统计）。
- 交易页主动按具体现金账户筛选时以及总览 7/30/60/90 天银行现金余额预测继续保留真实银行账户现金变动；PWA 缓存升级至 `sync34`。

## Web 33（2026-12-07）

Homelab 已部署提交 `7878361`（同步更新 `sync` 与 `web`，`finance-compass-shell-consent-v0.10.1-sync33`，主程序 SHA-256 `5440a1ccd939a611df6862e987bb82db7323801d124eb71f9b0fe3f729041438`，`codex_terra` / `gpt-6.1-terra` 与原账本卷保持运行）。

- 信用卡 / PayLater 账户编辑页新增「通常由其他信用卡支付」开关（保存在 `app_meta`，无需数据库迁移），详情页同步展示「转卡结算」徽章。
- 开启后，该账户未还账单不直接计入交易页「需准备现金」、总览 7/30/60/90 天现金预测及 AI 理财助手 30 天现金压力总额，并在交易页底部明细展示「待转卡」提示；待用信用卡付清后自动进入付款卡对应账期，若改用现金还款则按实际现金流出计入一次。还款提醒与账户欠款视图保持正常展示。
- PWA 缓存升级至 `sync33`，并补充 Dart 单元/组件及 Node 服务端回归测试。

## Web 32（2026-12-05）

Homelab 已部署前端提交 `a5f183b`（`finance-compass-shell-consent-v0.10.1-sync32`，主程序 SHA-256 `95ef58cdd280ff84d316b3d1af548353e6882420ca65c9646695d270e0238139`），原同步容器 `9a64913ce55f`、账本卷与 `GPT-6.1-Terra` 桥接继续运行。

- 修复交易页「实际现金 → 需准备现金」（`MonthlyFundingNeed`）口径：`knownCashOutflow` 仅统计当月现金账户支出、负向现金收入/调整以及现金还信用卡/贷款转账，不再把现金转入理财、投资、退休或其他现金账户的资金划转计入需准备现金；报表「实际现金流」与总览现金余额预测继续保留真实银行现金流出语义。
- 更新交易页实际现金口径说明弹窗文案，并新增单元及组件回归测试；PWA 缓存升级至 `sync32`。

## Web 31（2026-11-27）

Homelab 已部署前端提交 `162c77d`。公网 Chrome 从 Web 30 确认更新后正常加载 Web 31，原同步服务和账本卷继续运行。

- 金额按显示精度舍入后再决定正负号。浮点尾差和负零统一显示为 `0.00`，账户余额与净资产的负值配色也跟随显示精度。外币折算及账本汇总继续使用原始数值。

## Web 30（2026-11-26）

Homelab 已部署前端提交 `c71b9a9`。真实 Chrome 从公网 Web 29 确认更新后加载了 Web 30。此次沿用原同步容器及 GPT-6.1-Terra 模型配置。

- 创建贷款时生成的预计月供改为已发生后，「还款计划与流水」在对应期次下显示原交易的付款日期、账户、金额和本息拆分。转换时可选择今天已还或保留原日期；未来实际还款标明待入账，冲正单独列出。

## Web 29（2026-11-26）

Web 29 首次上线提交为 `94581b1`。公网提供 sync29。首次切换前，生产桥接服务与隔离测试账本核对了 MYR 49.73 的查询结果及分段输出，升级后原账本卷与修订连续性检查通过。

- Homelab 的门控、账本查询选择和流式回答统一使用 `gpt-6.1-terra`。Finance 使用独立安装的 Codex CLI 0.172.0，并拒绝旧型号配置与运行中改派。

- 总览与报表新增内置「AI 理财助手」。回复逐段显示，可停止、复制与清空；会话切换时清空对话。有待上传记录时会提示回答使用已同步账本。
- 同步服务新增同源状态和聊天接口，默认关闭。主题门控放行后，模型可查询当前账号的月度收支、预算分类、流水、卡账期、贷款与目标。模型凭据保存在部署环境中。
- Homelab 可通过私有 Unix socket 使用已登录的 Codex/Terra。桥接进程创建临时模型线程，返回增量文本及只读查询请求，取消生成会终止该次请求。
- 软件版本保持 0.10.1+45，PWA 缓存升级到 sync29；SQLite v9 与 JSON v3 数据格式沿用现有版本。

## Web 28（2026-11-26）

Homelab 已部署提交 `510ccc1`。前端更新后，原同步容器和账本卷继续提供服务。公网 Chrome 从 Web 27 确认更新后正常渲染首帧。

- 交易搜索结果支持长按进入多选，再点选其他流水，一次确认即可删除。通过搜索行菜单或交易编辑器删除单笔，或批量删除后，搜索页会保留关键词和结果位置，并刷新剩余交易。

## Web 27（2026-11-25）

Homelab 已部署提交 `b18e357`。此次仅更新 Web 前端，保留原同步容器、账本卷及 Web 26 回退镜像。公网 Web 26 用户确认更新后可在原地址进入 Web 27。

- 账户列表按每张信用卡或 PayLater 自己的结算周期显示应还金额。本期已还清、下期已有消费时，绿色徽章表示还款状态，右侧以中性文字显示完整下期金额，包含跨自然月的已确认分期。外币折合金额跟随右侧主金额。
- 历史月份的账户行继续显示月末欠款。顶部净资产及信用卡分组小计仍取所选月末资产负债表；实时额度使用率仍含已确认的未来分期。

## Web 26（2026-11-25）

Homelab 已同时部署前端与同步后端，运行提交 `ed9208b`。公网 Web 25 用户确认更新后可在原地址进入 Web 26。升级前的在线账本备份及 Web 25 两个镜像已保留。

### 信用卡账单入账日

- 信用卡或 PayLater 作为付款账户时，可填写银行实际入账日，也可将当前交易顺延至下期账单；留空沿用交易发生日。账单明细在日期不同时列出发生日和入账日。
- 入账日只决定付款卡的结单归属。交易列表、预算、收支报表、账户余额和收款卡核销继续使用发生日。已确定的跨卡还款由付款卡实际所属账单安排现金需求。
- 完整备份和同步沿用 SQLite v9、JSON v3。旧备份可直接读取。开始录入入账日前，各设备应先完成旧更改的同步并更新到 Web 26，避免旧客户端上传快照时丢失新字段。

### 信用卡与 PayLater 还款

- 记录还款时，可先选同币种的活跃现金账户，也可用另一张活跃信用卡支付。贷款月供仍仅接受同币种现金账户。还款日期默认今天，补录按所选日期核销收款卡，来源卡可单独指定入账日。
- 卡还卡时，付款卡形成账单消费，收款卡抵扣欠款。现金预测将相应资金需求移到付款卡到期日，避免为同一笔账单预留两次现金。
- 实时账户列表与详情按相同的承诺欠款计算额度占用，历史月份使用历史截止余额。待还款、今日到期和逾期状态下，如果本期应还与月末欠款不同，列表会分别标明金额。
- 账单时间线按日合并节点。今天与结算日或还款日重合时，同一圆点保留两个标签及当前状态。

## 2026-11-25

### Web 25 已安装 PWA 的渲染性能

Homelab 已部署提交 `95e4b9a`。公网 Chrome 模拟 Android 已安装 PWA，从 Web 24 确认更新后在原地址以 WebGL 绘制首帧。Web 24 镜像保留作回退。

- Android 已安装 PWA 恢复默认 WebGL，与普通网页、iOS 和桌面使用相同策略。连续失活时可在当前会话临时使用 CPU 10 分钟，正常情况下保留原 URL。恢复和手工覆盖方式见[自托管指南](SELF_HOSTING.md#pwa-与-appleandroid-使用方式)。
- 返回前台时已失活的画布采用较短宽限期。真正需要重载时，先绘制恢复提示，再核对画布及未保存状态。HTML 和离屏画布都在引擎安装监听前跟踪丢失事件。
- 小于 960 逻辑像素的液态玻璃卡片和环图省去逐卡背景模糊，悬浮底栏在 GPU 模式继续模糊其下方的滚动内容。软件模式跳过玻璃高光绘制。桌面宽度的卡片与环图保留原有效果。

### Web 24 启动与从后台恢复

Homelab 已部署提交 `0247c65`。公网浏览器确认从 Web 23 更新后成功绘制 Web 24 首帧。模拟 Android 已安装模式直接以软件绘图打开登录页。

- 首屏立即挂载 Flutter。Web 从本机浏览器读取主题；偏好读取异常或超时会保留默认主题。HTML 直接绘制启动提示，Flutter 首帧到达后移除。
- 安装的 Android PWA 默认使用软件绘图，浏览器标签页保留硬件加速。从应用图标回到前台或从浏览器往返缓存恢复时，当前路由会重新绘制。CanvasKit 重建画布后也会请求重绘。持续失活时优先限次恢复，连续失败会为本次入口启用软件渲染。
- PWA 使用独立的 Web 24 缓存，并沿用已有的用户确认更新流程。应用版本为 `0.10.1+45`。设备偏好和回退规则见[自托管指南](SELF_HOSTING.md#pwa-与-appleandroid-使用方式)。

### Web 23 设置同步、恢复与计算一致性

Homelab 已部署提交 `4906bdb`，同步 Web 版本为 Web 23，应用元数据沿用 `0.10.1+45`。升级前已验证在线备份，并保留 Web 22 前后端镜像作为回退点。

- 设置与二级详情绑定当前账本作用域。停用账户保留历史、可重新启用。移动端使用真实名称，备份与设置共享应用版本。
- 同步请求按完整 UTF-8 正文预检，超过上限的草稿支持在原账号本地编辑。推送清理失败时可继续处理账本会话。设备时区更新及送达前账号验证见[同步运维说明](SYNC_HOSTING.md)。
- 旧分组在构造账户模型前修复。模板和周期规则迁移后以专表为准，原生升级恢复点的数据库与逻辑导出来自同一快照。
- 账户、预算、分类和报表计算集中在账本及共享领域模型。修正预测月份顺序、现金转账和 AI 自然日边界，通过时点及日终新高索引重用资产目标历史计算。验证记录见[测试与质量](TESTING_AND_QUALITY.md)。

### 交易筛选、分类预算与周期规则

- 类型筛选联动类别候选，切换后清理冲突项，历史筛选可以按父级查看后代及归档流水。父级同类型、防环及分类改型限制同步用于账本校验。
- 预算按最近的生效类别分配实际和预计支出，退款保留符号。编辑保留原币与分币精度，预览按所选类别和月份计算，删除继承规则前显示实际影响。
- 月底周期从原日号逐期推算；保存已有未来流水为规则或重试时，规则和已生成月份与流水原子提交。分类报表、AI 摘要与规划 CSV 保留未分类、同名类别和净退款。
- 未知历史币种保留原代码，缺价时标出可折算的小计，并提供填写汇率的入口。备份沿用 JSON v3、数据库沿用 SQLite v9。

### 信用卡账期、贷款核销和总览预测

- 贷款交易、模板和周期规则携带期号。跨币种付款分别保存来源扣款、合同币本息和本金。换付款账户或修改备注时保留本金，正向与反向入账使用相同的验证与核销规则。
- 贷款按期显示尚欠本金和利息；换账户付清同一期会清理该期计划。平息本金按整数分分摊，合同日期和利率编辑经过边界校验。
- 信用卡保留最早未结清账单的到期日，溢付款抵扣未来已确认消费。总览对每张卡按账期分配付款，统一折算本位币，曲线和期末共用同一计算。
- 本地库沿用 v9，同步备份沿用 JSON v3，旧月供归属与零到账修复条件见[数据设计](DATA_DESIGN.md#贷款计划派生与还款落账)。

### 账户余额、资金收益与历史统计

- 投资快照保存录入时点的市值与现金。交易、快照增删改后，账户缓存与截止日余额按相同的锚点及实际流水重算。无快照的投资账户可查看期初本金、交易和资金净收益。
- 总览、账户及报表以同一月末计算净资产，逐户区分欠款、透支与溢付。历史目标、信用卡月份和下钻沿用所选截止。
- 目标保存原币，切换本位币时保留目标本金与单位。账户已有经济记录时保护其币种、类型和账本余额。完整备份沿用 JSON v3，SQLite 表结构沿用 v9，旧观测的兼容说明见[数据设计](DATA_DESIGN.md#旧账本兼容)。

### 架构与设计文档核对

- 对照客户端、SQLite、浏览器待上传队列和 Node.js 服务更新架构、模块、接口及同步说明。
- 补齐物化余额、时点余额、原币入账、快照恢复和账本对账的区别。补充同步修订冲突、原账号恢复及同浏览器多标签页规则。
- 当前入口见[文档索引](README.md)。早期设计和交接记录标注为历史。

## 2026-11-24

### Web 22 币种显示与手机预算

- 报表的净额、分类排行、图表提示、投资摘要及分享使用账本本位币显示。
- 交易汇总和资产目标使用本位币，单笔交易、模板、周期规则、账户估值与信用卡明细显示各自原币。新增账户默认采用本位币，设置的换算预览使用当前主辅币种和已保存汇率。
- 手机预算总览仅保留分类占比和剩余明细。预算详情继续提供实际、预计与结转。
- 此版本更新金额格式与布局，沿用既有账本数据、汇率和预算计算规则。

### Web 21 页内说明精简

- 主要页面将统计口径、字段说明和设置指引收进标题旁的问号，可用触控和键盘打开或关闭。
- 保留重要金额、状态、校验错误和替换账本确认。三套主题与浮动图标 Dock 使用同一组说明交互。
- 触控点击后清除 Dock 标签，并屏蔽浏览器在点击位置合成的短时鼠标悬停。真实鼠标和触控板继续显示标签及图标联动。

### 本地 UI/UX 全面升级与三主题体系（未部署 Homelab）

- **设计系统与可扩展三主题架构**（协同 Codex 会话 `01a20640-e5b7-7961-b08f-fbe05649ce49` 推进）：
  - 保留「黑白极简（`monochrome`）」作为默认与历史回退主题：暖白纸面 `#F7F7F4`、纯白卡片 `#FFFFFF`、仅对财务极性/风险引入 WCAG-AA 语义墨水色（收入 `#1E6B47` / 支出 `#B83227` / 警示 `#94540F`），圆环保持严格灰阶。
  - 在 `FinanceThemePalette` 与 `AppThemeStyle` 中落实三套可选主题：**黑白极简**、**多巴胺（`dopamine`：薄荷/杏橙/薰衣草撞色、杏橙主按钮搭配深墨前景、5 色圆环与图例同源）**与**苹果液态玻璃（`liquidGlass`：三段冰蓝浅海渐变 `#EDF6FA → #DCEAF6 → #DDF2EE`、清透卡片配合顶部高光描边 `compassGlassHighlight` 与深海蓝灰 Dock 玻璃胶囊）**。
  - 恢复本机设备级「设置 -> 个性化 -> 外观与主题」入口与关键词搜索，`AppearancePage` 支持点击三套主题实时局部预览，仅点击「应用主题」并写入 `app_meta['theme_style']` 成功后生效，失败保留原主题；历史偏好与未知值仍自动归一到黑白极简，且不影响账本同步字段。
- **核心业务页面信息表达与易用性升级**：
  - **共享图表与控件**：全局数字统一采用等宽数字（`compassTabularFigures`），新增双层叠进度条 `CompassDualProgressBar`（实际实色 + 预计斜纹 + 警戒线），`CompassAreaChart` 与报表现金流折线支持悬停/触控搓擦实时气泡与极值辅助参考线。
  - **总览（`DashboardV2Screen`）**：顶部新增 4 格 KPI 速览条（净资产/本月收入/本月支出/本月结余）；现金预测卡增加期初期末变动徽章、`区间最低` 预警与交互走势，并调整主次操作优先级；扩展「需要关注」展示全部到期信用卡提醒与前 3 项排序预算告警；新增最多 4 条近期非预计交易卡片并支持点击直达编辑。
  - **账户与详情（`AccountsV2Screen` / `AccountDetailScreen` / `CreditCardDetailScreen` / `LoanDetailScreen`）**：修复外币账户按原币种展示并附带 `≈` 本位币折合提示；补全 5 组小计、信用卡 `溢缴` 徽章与额度占用进度条、投资收益率徽章、已对账月份、精选资产目标进度条及历史提示条内一键「返回本月」；现金账户详情重塑为余额主卡（支持一键「标记已对账至 YYYY-MM」）、月度流入/流出/净变化、可展开可编辑流水明细与余额追溯；桌面详情页统一 840px 居中阅读宽度。
  - **交易与记账（`TransactionsV2Screen` / `TransactionComposerPage`）**：增加「本月」一键复位、工具栏「清除筛选」药丸与桌面「多选」入口、移动端每日收支小计与转账流向副标题、主次分离的闪电/记账浮动按钮；记账页按收支/转账动态切换「收款账户」/「付款账户」标题、增设快捷日期与快捷分类筹码，并在选单中展示当前余额。
  - **预算与报表（`BudgetsV2Screen` / `ReportsV2Screen`）**：预算页加入「本月」复位、总体占比与当月「日均可用」参考、`CompassDualProgressBar`（零 `LinearProgressIndicator`）、实时响应的 `BudgetCategoryDetailPage` 与动态本位币后缀及 70%/80%/90%/100% 阈值选择器；报表页支持支出排行比例条与页内「展开全部分类 / 收起至前 5」切换（不推入新路由）。
- **验证与发布边界**：已完成 `dart format`、`flutter analyze`（0 错误）与 `flutter test`（265 passed / 2 skipped / 0 failed）；严格保持本地未推送，未触发 Homelab 构建或部署。
- **Web / 移动端渲染与列表流畅度优化（`sync18`）**：
  - 保留 Web 14 的 Android PWA 后台保活策略（默认使用 CanvasKit 软件路径，新增可选查询参数 `?gpu=1` / `?cpu=1` 便于对比验证），同时在 Android CPU 软件渲染路径（`compassIsCpuSoftwareWeb`）下自动关闭每帧全宽毛玻璃 `BackdropFilter` 实时模糊与卡片模糊阴影，避免软件光栅化瓶颈；GPU 端将 Dock 阴影移出 `ClipRRect` 并加限采样半径。
  - 为 `CompassBackground` 渐变背景、`_CompassDock`、`FinanceDonutPanel` 圆环、`CompassAreaChart` 与 `_NetFlowLine` 折线图表补充 `RepaintBoundary` 重绘边界。
  - `HomeScreen` 按 `repository` 与会话状态缓存各主标签页根节点，切换标签零重建；`TransactionsV2Screen` 改为 `ListView.builder` 懒加载并预计算日小计与账户映射表，移除行内 `AnimatedContainer`；`DashboardV2Screen` 与 `ReportsV2Screen` 缓存统计视图模型，消除局部交互时的全量重算；将 `web/service-worker.js` shell 缓存更新为 `finance-compass-shell-consent-v0.10.1-sync18`。
- **纯图标浮动 Dock、悬停悬浮文字与放大上浮动画（`sync20`）**：
  - 将底部 `_CompassDock` 改为纯图标显示（`NavigationDestinationLabelBehavior.alwaysHide`），移除底部常驻文字并同步精简外观预览页的迷你悬浮胶囊条。
  - 新增指针悬停交互（`_DockFloatingLabel` 与 `_DockAnimatedIcon`）：鼠标悬停于任意 Dock 图标时，胶囊上方居中出现对应页面名称的悬浮文字标签（按液态玻璃毛玻璃晶体 / 黑白极简高对比墨水 / 多巴胺主题色样式区分），同时目标图标平滑放大并向上浮起（邻近图标呈 macOS Dock 式轻微波浪联动），并完整遵循系统 `disableAnimations` 无障碍设置；同步将 PWA shell 缓存更新为 `finance-compass-shell-consent-v0.10.1-sync20`。
- **苹果液态玻璃光学升级与 WebGL 硬件渲染默认化（`sync19`）**：
  - 将 `web/flutter_bootstrap.js` 切换为默认启用硬件 GPU WebGL（`canvasKitForceCpuOnly: forceCpuOnly`），提供 `?cpu=1` 软件渲染回退参数，并监听 `webglcontextlost` / `webglcontextrestored` 与 `visibilitychange` 实现后台失活恢复或安全重载，同时将 PWA shell 缓存升级为 `finance-compass-shell-consent-v0.10.1-sync19`。
  - 全面升级 `AppThemeStyle.liquidGlass`（协同 `liquid-glass-artisan` / `Claude Opus 5.5` 完成）与相关渲染组件：采用 `#DDF0FC → #CDE3F7 → #D1EFE9` 冰蓝极光画布叠加 5 团 5 段衰减静态氛围光斑（`CompassBackdropLayer`）、真实 GPU 实时模糊（卡片 `cardBlurSigma: 12` / Dock `dockBlurSigma: 20` / 半透 `dockSurfaceAlpha: 0.58` 且外层阴影移出 `ClipRRect`）、`compassGlassHighlight(intensity:)` 顶部柔光带 + 曲面镜面月牙 + 焦散 Fresnel 描边与内斜面、`_CompassDock` `44×31` 悬浮白冰晶体镜片、`CompassPrimaryButton` 液态蓝渐变与辉光、`CompassActionBubble`/`CompassStatusBadge`/`_BasisCard`/`_StatusSwitch` 与模态面板玻璃化统一，以及外观预览页迷你悬浮胶囊条；全部模糊与发光阴影在 `?cpu=1` 软件路径下自动关闭降载。

### Web 17 浮动导航

- 页面可滚至导航胶囊后方，胶囊内使用毛玻璃。列表底部提供可滚动的留白。

### Web 16 桌面报表与单一主题

- 全部设备使用黑白极简，旧主题偏好在本机归一。
- 桌面报表把所选期间的净资产趋势、现金流和支出放在一起，并独立标注月末资产、预算和投资。

### Web 15 黑白极简

- 新增可预览和持久保存的黑白极简主题。预算及资产圆环使用灰阶，手机预算明细按阅读顺序分组。

## 2026-11-23

### Web 14 Android PWA 前景恢复

- Android 网页和已安装的 PWA 使用 CanvasKit 的软件绘图路径，避免后台期间 WebGL 绘图表面丢失导致的黑屏。切换前景使用原页面和编辑状态。

### Web 13 旧账本分类修复

- 兼容 0.10.1 中把上级分类保存成名称的 JSON。导入预览列出确定的映射，以及确认后保留为顶层的分类。
- 上级分类改用现有分类选单。保存时检查关联，删除时保护仍有子分类的上级。

### Web 12 桌面排版修订

- 重排总览、账户、交易、预算、报表及设置。桌面工作区限制最大宽度，并把记账、账户筛选和预算调整就近放在对应内容的页首。
- 桌面交易使用可对照的明细列，预算列表与分配圆环并排，账户余额概览与账户列表同时可见。底部浮动导航与已选的圆环图样式继续沿用。
- 总览负债入口直接打开账户标签。各主标签的详情页继续显示底部导航，换页后可以回到原详情。
- 底部图标补上名称。预算明确标注实际与预计，净资产汇总单列信用卡溢缴款，报表区分期初金额与本月末统计。总览压缩平坦走势并优先显示需要处理的提醒。

### Web 11 圆环图、底部导航与载入动效

- 按确认的 A、B 方案，预算分配和资产构成使用圆环图，金额和比例读取当前账本。负债与正资产比例分开。
- 桌面和手机的六个主入口集中在底部浮动胶囊，当前页高亮。宽屏页面保留分栏。
- 预算进度与支出排行显示数值，现金流用零基线折线。首屏骨架柔和淡入，背景同步继续独立执行。

### Web 10 后台账本同步

- 同步账本先在本机完成储存，并持久化待上传队列；后台上传时仍可继续记账及切换页面。临时网络失败在后台重试，版本冲突仍保留待同步数据。
- 队列按本机账号存储，从同账号下次打开时继续上传。服务端 API 与账本格式仍沿用修订号及操作 ID。见 [同步流程](SYNC_HOSTING.md)。
- 交易保存补上相应字段的校验提示，支持桌面保存快捷键。重新联网或返回前台时立即尝试续传。

### 桌面工作区与版本信息

- 版本信息直接显示在设置页，与关于页复用同一发布号。当前 Web 发布号为 09。
- 桌面宽度使用侧边导航和分栏总览、报表及设置。登录和交易编辑使用适合桌面宽度的内容布局。小窗口沿用手机导览和单列。

### Web 更新验证版本 08

- 发布新的应用外壳缓存版本。Web 的“关于与支持”显示“更新測試 08”，便于确认手机已从上一个版本切换。

### PWA 新版本提示

- 新版资源准备完成后等待用户确认。点击“更新”才激活并重新载入，编辑、保存及同步恢复时延后提示。“稍后”关闭后可从设置再次打开。

### 繁体中文字形

- 繁体中文设备优先使用繁体字形。账户名、类别和备注等混用繁简的资料由两套同源字形互补，保留用户录入的原始 Unicode 文本。
- Web 构建校验两套原始字型，PWA 断网时仍可从缓存读取。

### 手机金额入口与页面文案

- 修复：预算盘点以 Flutter 形状绘制实际和预计标记，避免设备字体缺字时出现叉号。结转值只显示一次正负号。
- 交互：交易金额标题和小键盘按钮均可开启金额键盘。精简主界面与设置的重复说明，保留验证、确认及引导操作所需文字。
- 运维：PWA 优先从网络获取导航入口，断网时回退到版本化缓存。前台重新可见时检查 Worker 更新，不强制打断正在编辑的表单。

### 应用内金额键盘

- 行为：沿用开发分支 `71d61bc` 的固定两位小数键盘。点金额栏可位移输入并做四则运算，例如按 `1134` 即得到 `11.34`。
- 数据：确认只回填表单，保存沿用既有本地或同步交易校验。见[金额键盘](UI_REFERENCE.md#金额键盘)。

### PWA 品牌、设置、主题及系统提醒

- 界面：登录与注册、标签页图标和 PWA 复用 Android 主图标。刷新账本与退出登录移入设置。常规更新和保存时移除页面上方的进度栏。
- 性能：入口优先请求应用脚本，其他标签首次访问时初始化。后台同步先查询修订号，发现更新后下载账本。
- 行为：主题应用至主页面、账本控件与设置。同步版可按设备启用 Web Push，支持信用卡结算、还款日前和到期当天通知。
- 运维：推送密钥、订阅及去重记录单独存放在服务端 SQLite。见[提醒与部署](SYNC_HOSTING.md#系统提醒)和[逐项验收](plans/2026-11-23-sync-ui-and-reminders.md)。

### 网页注册与账号账本隔离

- 行为：登录页可使用用户名和密码注册，注册成功后打开本人的独立账本。保留旧版 JSON 导入和离线本地模式。
- 设计：服务端分账号存放会话、账本和重试记录。升级保留原账号及账本。写入绑定打开账本时的账号，防止跨标签页切换账号后写错账本。
- 运维：注册适用请求限流和账号容量限制，管理员可以重置指定账号。见[同步指南](SYNC_HOSTING.md)。

### Homelab 账号同步版

- 行为：新增可登录的 Web/PWA 同步版，支持通过完整 JSON 导入 0.10.1 账本，同时保留无需账号的离线本地模式。
- 设计：服务端 SQLite 持久化账本和修订号，拒绝过期版本写入；客户端复用既有 Drift 账本逻辑。原生同步尚未接入。
- 安全与运维：使用独立 HTTPS 来源、服务端会话和专用持久卷。见 [部署及备份](SYNC_HOSTING.md)。
- 验证：见 [测试与质量](TESTING_AND_QUALITY.md#homelab-账号同步验证)。

## 2026-09-29

### Finance Compass v0.10.1 公开版发布

- 行为：版本号改为 `0.10.1+45`，设置页“关于与支持”显示 `版本 0.10.1+45 · 本地优先的个人财务罗盘`。本版收录下面两条 2026-09-29 信用卡修复（此前均未发布，现已随 v0.10.1 发布）：当前欠款与负债总额口径、当天账期、净资产加回溢缴、历史精确截止、历史原始账单、信用卡余额与还款金额输入校验，以及“本期已还清”时的提前还款入口。README 与 `SELF_HOSTING.md` 的六个下载直链指向 `v0.10.1` 资产名。已通过 [PR #9](https://github.com/lawpowen/finance-compass-app/pull/9) 合并到 `main`（合并提交 `4c1166b6e3f69fe6bfb4fecfbdeb7d82ed152b66`），annotated tag `v0.10.1` 指向该提交，[GitHub Release](https://github.com/lawpowen/finance-compass-app/releases/tag/v0.10.1) 已公开（非草稿、非预发布）并成为 Latest；七个附件的公开下载地址已无认证验证。发布后移除了 README、`SELF_HOSTING.md`、`docs/README.md`、`RELEASE_WORKFLOW.md` 与 `SECURITY_AND_OPERATIONS.md` 中“待构建发布、直链暂不可下载、请改用 v0.10.0”的临时说明。
  - 发布准备历史：同日先完成版本同步与源码检查，当时直链已改指 `v0.10.1` 资产名并注明上传前无法下载；产物、提交、合并、标签与 Release 均未创建，QA 以“待构建发布”形式建立。其后构建、上传并回读，本条与 QA 改为公开发布事实。
- 设计：`pubspec.yaml` 仍是版本来源，Android `versionName`/`versionCode` 为 `0.10.1` / `45`（已在构建产物中核对）。`web/service-worker.js` 的 `CACHE_NAME` 由 `finance-compass-shell-v0.10.0` 改为 `finance-compass-shell-v0.10.1`，使已安装的 PWA 换用新应用壳；`deploy/selfhost/compose.yml` 与 `compose.runtime.yml` 的本地镜像标签改为 `finance-compass-web:0.10.1`；`tool/package_selfhost.ps1` 默认 `-Version 0.10.1`，输出到 `artifacts/release/v0.10.1`。版本同步本身不改动应用逻辑；数据库 schema、迁移、JSON 备份格式、应用 ID 与权限均不变。
- 兼容性：Android 以更高的 versionCode `45` 和与 v0.10.0 相同的签名证书（SHA-256 `529be690…dc882a7`）覆盖升级；Windows 安装器沿用固定 `AppId` 原地升级。自托管包内附带的 `SELF_HOSTING.md` 是构建时快照，仍带待发布提示；GitHub 当前指南反映公开状态，两者启动方法与版本相同。
- 安全与运维：未改动签名配置、`android/key.properties`、发布密钥或用户数据；`pubspec.lock` 与 `analysis_options.yaml` 保持不变。六项产物构建、APK 签名与版本核对、按文件名的私人文件筛查、支持二维码核对（包内 SHA-256 与 v0.10.0 相同，收款人 `LAW PO WEN`）和 `SHA256SUMS.txt` 已完成；七项附件已上传，GitHub 回读的 size 与 SHA-256 digest 与本机一致。回滚：版本已公开，不删除或覆盖 `v0.10.1` 资产，按 `RELEASE_WORKFLOW.md` 的回滚规则以更高补丁号修复。
- 文档：发布准备阶段新增 [v0.10.1 QA](public-release-qa-v0.10.1-2026-09-29.md)，并更新根目录 `README.md`、`docs/README.md`、`SELF_HOSTING.md`、`SECURITY_AND_OPERATIONS.md`、`RELEASE_WORKFLOW.md`、`TESTING_AND_QUALITY.md` 与本记录。正式发布后再次更新：QA 改为公开发布 QA 并填入构建核对、资产大小与 SHA-256、PR、标签、Release、附件校验与直链回读；README、`docs/README.md`、`SELF_HOSTING.md`（另注明包内指南为构建时快照）、`SECURITY_AND_OPERATIONS.md`、`RELEASE_WORKFLOW.md`（当前版本，并补充包内文档快照的处理规则）、`TESTING_AND_QUALITY.md`（新增发布验证节）与本记录，把两条信用卡修复标为已随 v0.10.1 发布。描述历史版本的段落、旧版 QA 与既有测试记录标题保持原样。
- 验证：
  - 源码检查（发布准备阶段）：Flutter 3.44.1 / Dart 3.12.1（绝对路径 `C:\Users\pwlaw\tools\flutter\bin`）。`dart format --output=none --set-exit-if-changed lib test` 检查 142 个文件、0 改动；`flutter analyze --no-fatal-infos --no-fatal-warnings` 退出码 0，67 项均为既有问题（0 error、2 warning、65 info）；`flutter test` 176 项通过、2 项按设计跳过、0 失败；`pubspec.lock` 与 `analysis_options.yaml` 前后哈希一致。详见 [测试与质量](TESTING_AND_QUALITY.md#2026-09-29-v0101-发布准备源码检查待构建发布)。
  - Android APK：`apksigner` v2 校验通过，`com.financecompass.app`、versionName `0.10.1`、versionCode `45`，含 `arm64-v8a`、`armeabi-v7a`、`x86_64`，证书 SHA-256 与 v0.10.0 相同。构建日志有既有 Kotlin Gradle Plugin 未来兼容警告，不影响本次构建。
  - Windows：ProductVersion/FileVersion 为 `0.10.1+45`。Inno Setup 6.7.3 编译成功，便携 ZIP 共 23 个条目；安装器来自同一 Release 目录，但未拆包检查。
  - 自托管 Web：构建结果为 142 个文件，验证 36 项预缓存和 102 个回退字体，`sqlite3.wasm` 锁定校验通过。三份自托管 ZIP 各 150 个条目、无反斜杠条目，`version.json` 为 `0.10.1` / `45`，`CACHE_NAME` 为 `finance-compass-shell-v0.10.1`，Compose 镜像为 `finance-compass-web:0.10.1`。
  - `SHA256SUMS.txt` 六项回算一致；文件名、大小和哈希见 [发布 QA](public-release-qa-v0.10.1-2026-09-29.md)。
  - 发布回读：合并提交 tree `f59b26aafa0534a31e2280e36282c9d14d96f916` 与构建时源码 tree 相同；标签 peel 到合并提交；Release 非草稿、非预发布，`/releases/latest` 返回 `v0.10.1`；七个附件 size 与 SHA-256 digest 与本机一致，七条公开无认证 HEAD 均返回 200 且 `Content-Length` 一致。
  - 发布后文档更新：只做文档检查、相对链接检查与 `git diff --check`，未重新运行 Flutter 测试。详见 [测试与质量](TESTING_AND_QUALITY.md#2026-09-29-v0101-公开发布验证)。
- 限制：发布与 GitHub 回读已完成，但以下检查在发布前后均未执行：
  - Windows 安装版或便携版在交互桌面启动并打开“关于与支持”页；
  - Android 真机安装或从 v0.10.0 覆盖升级；
  - Docker 构建与启动；
  - 浏览器离线与 CSP 回归；
  - iOS/Android 浏览器的 HTTPS 安装。

  Windows 安装器未拆包检查。信用卡修复本身的限制见下面两条。

### 信用卡复审跟进：净资产溢缴、历史截止、原始账单与输入校验（已随 v0.10.1 发布）

- 行为：（1）账户页“净资产”加回信用卡溢缴贷方余额：本月取 `currentBalance` 正数部分，历史月份取月末截止余额正数部分；“负债”“负债总额”与行金额仍为 `max(-余额, 0)`，溢缴款不计入总资产、现金或资产目标。溢缴 80、欠款 470 时负债 470、净资产 −390（此前为 −470）。（2）信用卡账户设置的余额字段改名“信用卡余额”并常显“欠款填负数，溢缴款填正数”，按原符号读写、不自动翻转旧余额，拒绝 `NaN`/`Infinity`。（3）历史统计月份的信用卡账期摘要改为在精确截止时刻读取余额，截止后同日消费不再进入历史欠款与本期账单；实时视图仍取日终。（4）历史账单月份的原始账单额在该期存在来源流水（消费、转出、退款、调整，含净 0）时取净额，超额还款不再抬高账单（消费 100、还款 150 由 150 改为 100，全额退款的月份为 0）；只有完全缺少来源流水的旧导入月份才以结算日至还款日的还款为凭据，并兼容同币种旧版 `toAmount=0`。（5）信用卡“记录还款”金额只接受有限正数，`NaN`/`Infinity` 不再写入转账。（6）主审终轮：无来源流水时的还款凭据回退结果下限为 0，负数转账（还款撤销）不再产生负原账单（还款 100、撤销 150 由 −50 改为 0）。（7）主审终轮：信用卡详情“本期已还清”而仅更远账期有已确定分期时，按钮由可点击的“无需还款”改为“提前还款”，还款对话框默认金额由 0.00 改为当前欠款；主金额仍为“本期账单”0、状态仍为“本期已还清”。
- 设计：`FinanceRepository` 新增只读 `creditCardCreditBalance(accountId, {cutoffDate})`；`creditCardBillingSummary` 历史分支的 `balanceAtCutoff` 改读 `cutoffDate` 本身；`calculateCreditCardOriginalStatementAmount` 签名不变，改为“覆盖值 → 来源流水净额 → 还款凭据（`transferInAmount`）”三级优先级，不再取较大值；`AccountFormDialog` 新增有限数字校验并为该字段设置 `Key('credit-card-balance-field')`；还款对话框校验加入 `isFinite`；还款凭据回退改为 `clamp(0, ∞)`；`_creditCardDisplayCopy` 的 `paidThisCycle` 分支文案改按 `currentDebt > 0.005` 判断，`CreditCardDetailScreen` 在展示金额不大于 0.005 时把 `creditCardOutstandingBalance` 作为建议还款金额传给 `_addRepayment`。数据模型、schema 与接口签名之外的调用方均不变。
- 安全与运维：不修改数据库余额、交易、`app_meta` 覆盖值、schema、迁移或备份格式，不批量翻转任何信用卡余额；无依赖、配置、权限变化，`pubspec.lock`、`pubspec.yaml`、`analysis_options.yaml` 与版本号未改。回滚：还原 `finance_repository.dart`、`credit_card_billing.dart`、`accounts_v2_screen.dart`、`account_form_dialog.dart`、`credit_card_detail_screen.dart` 的本次改动即可，数据无需处理。已经因旧校验写入的 `NaN`/`Infinity` 还款（若存在）不会被自动清理。
- 文档：更新 `SYSTEM_REQUIREMENTS.md`、`ARCHITECTURE.md`、`MODULE_DESIGN.md`、`DATA_DESIGN.md`、`INTERFACES.md`、`UI_REFERENCE.md`、`INTERACTION_AUDIT.md`、`TESTING_AND_QUALITY.md`、`TRACEABILITY.md`、根目录 `design-qa.md` 与本记录。`SECURITY_AND_OPERATIONS.md` 不涉及信用卡口径或输入校验约定，未改动。
- 验证：新增 16 项回归（净资产 2、精确截止 1、原始账单 7、账户表单 4、还款 2）；相关 7 个文件 47 项通过，全量 `flutter test --no-pub` 176 项通过、2 项按设计跳过；旧原始账单函数下“消费 100 还 150”报 `Expected: <100> Actual: <150.0>`，撤销其余修复核心行时另有 6 项新用例失败；主审终轮两项修复撤销后，新用例分别报 `Expected: <0> Actual: <-50.0>`、找到“无需还款”，仅撤销默认金额回退时报 `Expected: 300.00 Actual: 0.00`。`dart format` 142 个文件 0 改动，`flutter analyze` 退出码 0、67 项既有问题。详见 [测试与质量](TESTING_AND_QUALITY.md#2026-09-29-信用卡复审跟进验证未发布)。
- 限制：账户页信用卡行仍只把溢缴显示为 0，没有单独的“溢缴/可用贷方余额”展示；净资产加回只在 `AccountsV2Screen` 实现；报表净资产经 `totalAssetsAt` 累加有符号余额，溢缴本来就是正贡献，本次未改。`AccountFormDialog` 的信用额度、贷款金额等其他数字字段仍使用原有校验（未单独拒绝 `Infinity`）。本轮未做实机或截图对照。

### 信用卡“当前欠款”与账期边界修复（已随 v0.10.1 发布）

- 行为：账户页信用卡行的“当前欠款”和信用分组“负债总额”改为与详情额度使用相同的承诺负债口径，计入下月以后已确定的 `actual`/`settled` 分期，继续排除 `planned`。此前读取本月末余额的绝对值，会遗漏远期分期，并把溢缴卡的贷方余额显示成欠款、计入负债。溢缴卡现显示 0。历史统计月份仍按月末截止余额计算，同样不低于 0。截至今天的账期计算改用今天日终余额，今天较晚时刻的消费不再让“本期应还”被少算。只有远期已确定分期的卡显示“尚未出账”（详情主金额为“当前欠款”），不再显示“暂无欠款”。本期已还清时，“提前还款”按同一欠款值启用。
- 设计：`FinanceRepository` 新增只读接口 `creditCardOutstandingBalance(accountId, {cutoffDate})` 和 `creditCardBillingSummary(accountId, {cutoffDate, now})`，`resolveCreditCardDisplayState` 新增可选参数 `committedOutstanding`，未传时行为不变。`AccountsV2Screen` 与 `CreditCardDetailScreen` 改用这两个入口，不再各自拼装余额与截止时间。`calculateCreditCardBilling`、账期边界、`creditCardPaymentReminders`、`AccountService` 镜像与贷款负债口径均未改变。
- 安全与运维：无 schema、迁移、JSON 备份格式、权限、配置或依赖变化，`pubspec.lock` 与 `analysis_options.yaml` 保持 HEAD 内容。修复只改变派生显示值，不写入或修正任何余额与交易。回滚时还原上述四个源码文件即可，数据无需处理。
- 文档：更新 `SYSTEM_REQUIREMENTS.md`、`ARCHITECTURE.md`、`MODULE_DESIGN.md`、`DATA_DESIGN.md`、`INTERFACES.md`、`UI_REFERENCE.md`、`INTERACTION_AUDIT.md`、`TESTING_AND_QUALITY.md`、`TRACEABILITY.md`、根目录 `design-qa.md` 与本记录。`SECURITY_AND_OPERATIONS.md` 不含信用卡口径，也不受本次影响，因此未改动。
- 验证：使用 Flutter 3.44.1 / Dart 3.12.1（绝对路径 `C:\Users\pwlaw\tools\flutter\bin`），`pub get` 前后 lock 哈希一致。新增 `test/credit_card_outstanding_test.dart` 4 项，定向 26 项通过。全量 `flutter test --no-pub` 160 项通过、2 项按设计跳过。新 Widget 用例在未修复的 HEAD 上失败。`dart format --output=none --set-exit-if-changed lib test` 检查 141 个文件、0 改动；`flutter analyze --no-fatal-infos --no-fatal-warnings` 退出码 0，67 项均为既有问题（0 error、2 warning、65 info）。详见 [测试与质量](TESTING_AND_QUALITY.md#2026-09-29-信用卡当前欠款修复验证未发布)。
- 限制：溢缴贷方余额目前只显示为 0，尚无“可用贷方余额”展示；“下期已使用额度”仍只计下一账期，远期分期只体现在当前欠款与额度使用中。多币种卡的“负债总额”仍按当前汇率折算。账户行内部 `_AccountCardDisplay.amount` 未显示在界面上，本次未调整。本轮未做原生实机或截图对照。

## 2026-09-25

### Finance Compass v0.10.0 公开版发布

- 行为：版本号改为 `0.10.0+44`，设置页“关于与支持”显示 `版本 0.10.0+44 · 本地优先的个人财务罗盘`。本版收录下面及 2026-09-24 的四项改动：外观页主题卡片点击预览、报表单页改版、交易条件多选，以及资产目标截止到今天与真实首次达成日。README 与 `SELF_HOSTING.md` 的六个下载直链指向 `v0.10.0` 资产名。已通过 [PR #7](https://github.com/lawpowen/finance-compass-app/pull/7) 合并到 `main`（合并提交 `786312cf4ebec2eb7427d932234adfd2d0f8a164`），annotated tag `v0.10.0` 指向该提交，[GitHub Release](https://github.com/lawpowen/finance-compass-app/releases/tag/v0.10.0) 已公开并成为 Latest；六条下载直链已无认证验证。发布后移除了 README 与 `SELF_HOSTING.md` 中“直链暂不可下载、请改用 v0.9.1”的临时提示。
- 设计：`pubspec.yaml` 仍是版本来源，Android `versionName`/`versionCode` 为 `0.10.0` / `44`（已在构建产物中核对）。自托管 Service Worker 的 `CACHE_NAME` 由 `finance-compass-shell-v0.9.1` 改为 `finance-compass-shell-v0.10.0`，保证已安装的 PWA 换用新应用壳。两份 Compose 的本地镜像标签改为 `finance-compass-web:0.10.0`。`tool/package_selfhost.ps1` 默认 `-Version 0.10.0`，输出到 `artifacts/release/v0.10.0`。本次版本同步不改动应用逻辑。
- 兼容性：版本同步本身不涉及 schema、迁移、JSON 备份格式、权限或应用 ID 变化；四项功能改动的兼容性见各自条目（旧 `report_section_order_v2` 值不再控制布局；已存储的资产目标 `reached_at` 在首次写入时会按新规则重算）。Android 以更高的 versionCode `44` 和同一发布密钥覆盖升级；Windows 安装器沿用固定 `AppId` 原地升级。
- 安全与运维：未改动签名配置、`android/key.properties`、发布密钥或用户数据。全量测试、Web 构建、六项产物构建与签名校验、`SHA256SUMS.txt` 已完成；七项附件已上传，GitHub 回读的 size 与 SHA-256 digest 与本机一致。回滚：版本已公开，不删除或覆盖 `v0.10.0` 资产，按 `RELEASE_WORKFLOW.md` 的回滚规则以更高补丁号修复。
- 文档：更新 README（当前版本、六个直链、发布准备提示）、`SELF_HOSTING.md`（当前版本、三个直链、打包命令与 `CACHE_NAME` 示例）、`docs/README.md`、`SECURITY_AND_OPERATIONS.md`（Android 包版本）、`RELEASE_WORKFLOW.md`（当前版本与 APK 版本检查值）及本记录。产物构建后新增 [v0.10.0 发布 QA](public-release-qa-v0.10.0-2026-09-25.md)，并同步 README、`docs/README.md`、`RELEASE_WORKFLOW.md`、`TESTING_AND_QUALITY.md` 中的发布状态。正式发布后再次更新 QA（加入 PR、标签、Release、附件校验与直链回读）、README、`SELF_HOSTING.md`、`docs/README.md`、`RELEASE_WORKFLOW.md`、`TESTING_AND_QUALITY.md` 与本记录，把“发布准备中/尚未发布”改为已发布。历史版本段落（README 中的 `0.9.0+42` 自托管说明、`SELF_HOSTING.md` 的 v0.9.0 字体问题、各版 QA 文档与既有变更记录）保持原样。
- 验证：全仓检索确认，列明文件中剩余的 `0.9.1` 引用都指向已发布版本或历史 QA。六个直链的资产名符合发布契约。使用 Flutter 3.44.1 执行 `dart format --output=none --set-exit-if-changed lib test`，结果为 140 个文件、0 改动，退出码 0。`flutter analyze --no-fatal-infos --no-fatal-warnings` 退出码 0，共 67 项问题：0 error、2 项既有 warning、65 info。`tool/package_selfhost.ps1` 经 PowerShell 解析无语法错误，`node --check web/service-worker.js` 通过。本机没有 Docker，未执行 `docker compose config`。本次未重新运行 `flutter test`，全量测试结果见下方资产目标条目。
  - 产物构建阶段：全量测试 156 项通过、2 项跳过、0 失败。格式检查 140 个文件，0 改动。静态分析 0 error、2 项既有 warning、65 info。
  - Android APK：versionName `0.10.0`、versionCode `44`，含 3 个 ABI，v2 签名校验通过，证书 SHA-256 与 v0.9.1 相同。
  - Windows：ProductVersion/FileVersion 为 `0.10.0+44`。Inno Setup 6.7.3 编译成功，便携 ZIP 共 23 个条目。
  - 自托管 Web：构建结果为 142 个文件，验证 36 项预缓存和 102 个回退字体。三份自托管 ZIP 各有 150 个条目，均含 `webroot/index.html` 与 `compose.yml`。
  - 支持二维码的 SHA-256 与上一版相同。`SHA256SUMS.txt` 六项回算一致。
  - 文件名、大小和哈希见 [发布 QA](public-release-qa-v0.10.0-2026-09-25.md)。
  - 发布回读：合并提交 tree `ee4a41744dd3eb321396355771a0b41f6ed3108c` 与构建时源码 tree 相同；Release 非草稿、非预发布，`/releases/latest` 返回 `v0.10.0`；七个附件的 size 与 SHA-256 digest 与本机一致；README 六条直链无认证 HEAD 均返回 200，`Content-Length` 与本机一致。
- 限制：发布与 GitHub 回读已完成，但以下检查在发布前后均未执行：
  - Docker 构建；
  - 浏览器离线与 CSP 回归；
  - Windows 安装版或便携版实机打开；
  - Android 真机安装；
  - iOS/Android 浏览器的 HTTPS 安装。

  触控、读屏和目标设备验收仍按各功能条目列出的限制处理。

### 资产目标截止到今天与真实首次达成日

- 行为：资产目标的当前总资产、趋势、进度和“已达成”只计到今天 23:59:59.999；本月稍后日期的实际交易、计划交易都不会让目标提前达成。首次达成日期改为资产真正跨过目标的那一天（含跨月中途达成和快照升值），不再是月末；期初余额已达标的目标不编造日期；修改或删除交易使旧日期不再成立时会清除已存储的 `reachedAt`。
- 设计：新增 `FinanceRepository.assetGoalCutoffDate([requested])`，`assetGoalSummaries` 默认及传入的未来截止日都被钳制；`_assetGoalReachedDates` 按非 credit 账户的实际交易日和快照日逐日计算日终资产，不读取已存储值。`AssetService` 镜像同步相同规则。`AssetGoalsPage` 与旧 `AccountsScreen` 目标区块改用同一截止日。汇率更新、清除对账和导入改走 `_refreshWithGoalSync`。`asset_goals_json` 结构不变，无迁移。
- 安全与运维：无权限、配置、schema 或部署变化。升级后首次写入会用重算结果覆盖旧 `reached_at`，旧的月末日期或已失效日期会被修正或清除；回滚代码后旧逻辑会在下一次写入时重新计算。
- 文档：更新 `DATA_DESIGN.md`、`INTERFACES.md`、`MODULE_DESIGN.md`、`SYSTEM_REQUIREMENTS.md`、`UI_REFERENCE.md`、`TESTING_AND_QUALITY.md`、`TRACEABILITY.md` 与本记录。
- 验证：Claude CLI Opus 5.5 High 执行目标日期定向测试 13 项和报表页定向测试 8 项，均通过；390×844 报表回归覆盖六个主要区块、滚动可见性、金额换行及读屏标签，导出的长图经人工复核无明显截断。最终全量 `flutter test --reporter compact` 为 156 项通过、2 项按设计跳过；`dart format --output=none --set-exit-if-changed lib test` 检查 140 文件、0 改动；`flutter analyze --no-fatal-infos --no-fatal-warnings` 为 0 error、2 项既有 warning、65 info。三项退出码均为 0。
- 限制：目标曾在期初余额下达标、回落后再次跨过时仍不显示日期（首次达成日不可确认）。多币种历史资产按当前汇率换算，汇率变化可改写历史达成日；当天较晚时刻但已标记为 `actual` 的交易会按当日日终计入。AI 分析上下文调用 `assetGoalSummaries()` 时同样改为今天截止。

## 2026-09-24

### 报表单页改版、交易条件多选与旧页面清理（开发分支）

- 行为：报表期间选择同时更新净资产变化与趋势、实际现金流及按交易发生日统计的支出分类前五；资产构成和投资未实现盈亏标明当前月末口径，本月预算标明当前月份。旧健康信号不再跳到有问题的详细报表页，分享文字使用所选期间。交易账户、类型、类别各可多选：组内任一、组间同时满足，转账目标账户也可命中；取消不提交，应用后更新列表和可筛选指标，全月“需准备现金”保持独立口径。旧“高级筛选”按钮改为打开当前页多选面板。
- 设计：`ReportsV2Screen` 在同一滚动页面展示实际现金流、交易发生口径的分类排行、资产构成、本月预算和按剩余成本计算的投资表现；`TransactionsV2Screen` 使用页面内 `_TransactionFilters` 与底部面板。移除不再有入口的 `ReportsScreen`、`TransactionsScreen` 及仅供旧筛选使用的 `FinanceFilterBar`。现有报表比较卡仍被测试引用，继续保留。报表的 `report_section_order_v2` 旧 meta 值不再控制布局，但不会清除。
- 安全与运维：无数据库 schema、备份格式、权限或部署配置变化；筛选状态只存在页面内，不写入用户资料。旧详细交易页独有的跨月区间筛选不再有入口，主交易页仍提供月份导航和全局搜索。回滚到旧代码可恢复旧入口及仍保留在 meta 中的版块顺序。
- 文档：同步 `SYSTEM_REQUIREMENTS.md`、`ARCHITECTURE.md`、`MODULE_DESIGN.md`、`DATA_DESIGN.md`、`UI_REFERENCE.md`、`INTERACTION_AUDIT.md`、`TRACEABILITY.md`、`TESTING_AND_QUALITY.md` 与本记录；历史代码审查资料增加过时提示。
- 验证：主题交互 2 项、交易页 4 项、报表与交互接线 16 项定向测试通过；全量 `flutter test --reporter compact` 为 144 项通过、2 项按设计跳过（退出码 0）。`dart format --output=none --set-exit-if-changed lib test` 检查 139 文件、0 改动；全仓 `flutter analyze --no-fatal-infos --no-fatal-warnings` 退出码 0，0 error、2 项既有 warning、65 info。完整测试的 Claude CLI 后台任务与续跑被宿主权限层中断，最终全量命令由当前工作区直接执行。
- 限制：尚未重新打包或发布；新报表的触控与读屏效果仍需目标设备人工验收。旧报表的自定义版块顺序与独立预测详情没有迁入单页。

### 外观页主题卡片点击预览

- 行为：外观页可点击相邻主题卡片切换并居中预览；点击不保存设置，只有“设为当前主题”会应用。应用后“当前正在使用”状态即时刷新。
- 设计：`AppearancePage` 为卡片增加点击与读屏语义，并阻止程序翻页途中经过的卡片覆盖目标预览；滑动仍按实际停留页面切换预览。
- 安全与运维：无权限、配置、schema、备份格式或部署变化；`theme_style` 仍由 `AppSettingsController.setThemeStyle` 写入。回滚可还原本次界面与测试改动。
- 文档：更新 `UI_REFERENCE.md`、`TESTING_AND_QUALITY.md` 与本记录。
- 验证：新增 widget 回归覆盖卡片点击、选中、居中、应用前设置不变及按钮应用；`flutter test test/appearance_carousel_test.dart` 的 2 项通过，定向分析无 error/warning，仍有两项新测试 API 弃用 info。全量验证结果见上方开发分支条目。
- 限制：未在真机上验证触控与读屏软件。

### Finance Compass v0.9.1 补丁版本公开发布

- 行为：版本号改为 `0.9.1+43`，设置页“关于与支持”显示 `版本 0.9.1+43 · 本地优先的个人财务罗盘`（修正了 `·` 与“本地”之间缺少的空格）。本补丁包含下面两项 2026-09-24 修复：投资快照成本与取出口径，以及快照写入的余额维护与历史读取。README 与 `SELF_HOSTING.md` 的六个下载直链已指向 `v0.9.1` 资产名。已通过 [PR #5](https://github.com/lawpowen/finance-compass-app/pull/5) 合并到 `main`，在确切合并提交创建 `v0.9.1` 标签并公开 [GitHub Release](https://github.com/lawpowen/finance-compass-app/releases/tag/v0.9.1)；六条下载直链已无认证验证。
- 设计：`pubspec.yaml` 仍是版本来源，Android `versionName`/`versionCode` 由 Flutter 从中读取（`0.9.1` / `43`）。自托管 Service Worker 的 `CACHE_NAME` 由 `finance-compass-shell-v0.9.0.1` 改为 `finance-compass-shell-v0.9.1`，否则缓存优先的已安装 PWA 会继续使用旧 `main.dart.js`，拿不到本次修复。两份 Compose 的本地镜像标签改为 `finance-compass-web:0.9.1`。`tool/package_selfhost.ps1` 默认 `-Version 0.9.1`，输出到 `artifacts/release/v0.9.1`。
- 兼容性：无 schema、迁移、JSON 备份格式、权限或应用 ID 变化。`0.9.0` 的备份可直接导入。Android 以更高的 versionCode `43` 和同一发布密钥覆盖升级；Windows 安装器使用固定 `AppId` 原地升级。两项行为修复会改变部分读数：未实现盈亏按剩余成本计算，以及快照后/首张快照前的历史余额。快照编辑/删除在有实际转账的账户中可能以 `SnapshotBalanceAmbiguityException` 拒绝。旧逻辑写错的 `current_balance` 不会被批量更正。回滚到 `v0.9.0` 不需要数据迁移，但会恢复旧的计算口径。
- 安全与运维：未改动签名配置、`android/key.properties`、发布密钥或任何用户数据。PWA 首次升级时，旧 Worker 可能仍会接管一次页面，关闭标签页重开即可换用新 Worker；账本存放在 Drift 浏览器存储中，不受缓存更换影响。本机已按 `RELEASE_WORKFLOW.md` 构建、验证签名并复核六项 SHA-256；七项附件已上传，GitHub 回读的大小与 SHA-256 均一致。
- 文档：更新 README（当前版本与六个直链）、`SELF_HOSTING.md`（当前版本、直链、打包命令、Service Worker 缓存更换规则）、`RELEASE_WORKFLOW.md`（当前版本、改版本同步清单，原先硬编码为 `0.8.0`/`41` 的 APK 检查改为对照 `pubspec.yaml`，以及 `SHA256SUMS.txt` 的发布契约、产物检查与上传条目由三个二进制产物改为六个：Android、Windows 两个、自托管三个）、`docs/README.md`、`SECURITY_AND_OPERATIONS.md`、`TESTING_AND_QUALITY.md`（完成门禁加入格式检查，并记录 v0.9.1 源码检查结果）、[v0.9.1 发布 QA](public-release-qa-v0.9.1-2026-09-24.md) 与本记录。v0.9.0 的历史段落与 `public-release-qa-v0.9.0-2026-08-04.md` 保持原样。
- 验证：版本字符串全仓检索确认，剩余的 `0.9.0` 引用都属于历史描述。2026-09-24 首次复验时 `dart format --output=none --set-exit-if-changed lib test` 失败（退出码 1），141 个文件中有 6 个未按格式化规则排版：`lib/src/core/data/finance_repository.dart`、`lib/src/core/database/app_database.dart`、`lib/src/core/services/account_service.dart`、`lib/src/features/accounts/asset_snapshot_form_dialog.dart`、`lib/src/features/reports/reports_screen.dart`、`test/snapshot_balance_rebuild_test.dart`。随后只对这 6 个文件执行 `dart format`，并在格式化前留存副本比对：去除全部空白字符后，6 个文件与格式化前逐字节一致，说明只改了换行和缩进，没有改动逻辑、标记或尾随逗号。格式化后在同一工作树重跑三项检查，全部通过：`dart format --output=none --set-exit-if-changed lib test` 退出码 0（`Formatted 141 files (0 changed)`）；`flutter test` 为 131 项通过、2 项按设计跳过（`All tests passed!`，退出码 0）；`flutter analyze --no-fatal-infos --no-fatal-warnings` 退出码 0，无编译错误（0 项 error），报告 106 项问题（3 项 warning、103 项 info；warning 包括 `transactions_v2_screen.dart` 未使用的 `_referenceTransactions` 与 `ai_analysis_integration_test.dart` 未使用的局部变量 `snapshots`）。随后 Web 交付修复后全量测试为 135 项通过、2 项跳过；六项正式包已构建并逐项核对 `SHA256SUMS.txt`，详见 [v0.9.1 发布 QA](public-release-qa-v0.9.1-2026-09-24.md)。
- 限制：源码与本机发布资产检查已完成；格式、测试与静态分析三项源码检查已通过，但 106 项既有 lint info/warning 未在本补丁中清理。六项发布产物已构建，Android 发布签名与 v0.9.0 一致；GitHub Latest 已指向 `v0.9.1`，六条直接下载链接无认证 HEAD 均返回 200 且大小一致。Docker 与真机验收范围见 [发布 QA](public-release-qa-v0.9.1-2026-09-24.md)。两项修复的已知限制见下面的条目。iOS Safari 与 Android Chrome 的 HTTPS 安装和系统存储回收仍需目标设备人工验收。

### 自托管 Web 构建交付契约修复（Flutter 删除刚写入的输出、Worker 存根覆盖、界面无文字）

- 行为：
  - `tool/build_web.ps1` 在 Windows 上打印 `Built build\web` 后因缺少 `manifest.json` 失败，`build/web` 只剩 22 个文件。根因是 Flutter 构建系统按路径字符串追踪输出。`C:\Users\pwlaw\Documents\Codex` 是指向 `D:\Codex\Projects` 的 junction，经不同路径构建会得到不同配置哈希；`build/web/.last_build_id` 指向旧配置时，Flutter 在构建完成后删除旧 `outputs.json` 中列出的文件，而它们正是刚写入的同一批文件。经 junction 构建时 stamp 还会混入两种路径，清空输出目录也不足以避免。
  - 现在脚本先解析到物理路径（PowerShell 解析 junction/符号链接，shell 用 `pwd -P`），并总是清空 `build/web` 再构建。
  - Flutter 3.44 仍生成 `flutter_service_worker.js`，只是自注销存根；原 `CORE` 与两个脚本却要求它存在。更严重的是，默认 bootstrap 在已有 `service-worker.js` 注册时会把该存根注册到同一 scope，下一次访问即注销离线外壳。新增 `web/flutter_bootstrap.js`，加载时不传 Service Worker 设置；`CORE` 不再包含存根，改为补上 Chrome/Edge 实际加载的 `canvaskit/chromium/`、favicon、图标、`NOTICES`、CupertinoIcons 与字体清单。
  - 真实浏览器验证发现，v0.9.0 起自托管 Web 在 Caddy CSP 下**完全不显示文字**：CanvasKit 从 `fonts.gstatic.com` 取 Roboto/Noto Sans SC，被 `connect-src 'self'` 拒绝，且引擎持续重试。现在 `web/fonts/` 同源提供这 102 个文件（约 2.4 MB，SIL OFL 1.1），`fontFallbackBaseUrl` 指向 `fonts/`，Service Worker 按 `fonts/SHA256SUMS` 全部预缓存，离线也能显示中文。
  - 构建产物不再包含 CanvasKit `*.symbols`（约 9 MB 调试符号）和 `.last_build_id`；任何失败都会删除 `build/web`，避免 `package_selfhost.ps1 -SkipWebBuild` 打包半成品。
- 设计：
  - `deploy/selfhost/Dockerfile` 改为运行 `SKIP_PUB_GET=1 sh tool/build_web.sh`，三条构建路径使用同一份检查：必需文件、解析 `CORE` 逐项存在、`sqlite3.wasm` 锁定哈希、`drift_worker.js` 一致、字体哈希与 `main.dart.js` 回退 URL 覆盖（Roboto/Noto Sans SC 固定必需）、`useLocalCanvasKit`、bootstrap 来源、sidecar 排除。
  - 旧 gstatic 检查被替换：PowerShell 版对数组调用 `.Contains()`，从未生效；shell/Docker 版因 `flutter.js` 始终含 CanvasKit CDN 分支而必然失败。现在要求 `"useLocalCanvasKit":true`，并只允许 `main.dart.js` 含引擎默认字体回退地址。
  - 应用代码、数据库、JSON 格式与 Caddyfile 均未改变。
- 安全与运维：
  - 站点仍不向第三方发起请求。CSP 未放宽，未收录的回退字体（emoji、日/韩/繁体字体家族等）仍被拒绝，相应字符显示为方框。
  - `web/fonts/SHA256SUMS` 与 `tool/sqlite3_wasm.lock` 一样属于供应链锁；升级 Flutter 若改变字体版本，构建会失败并列出需补的路径。
  - 已安装 v0.9.0 PWA 的浏览器在新 `service-worker.js`（`CACHE_NAME` `finance-compass-shell-v0.9.1`）激活后换用新外壳。回滚到旧脚本会重新引入上述三个问题。
- 文档：更新 `SELF_HOSTING.md`（交付契约、Service Worker 存根、同源字体与更新方法、Git Bash 注意事项）、`RELEASE_WORKFLOW.md`、`TESTING_AND_QUALITY.md`（门禁与本次验证，并更正 v0.9.0 记录中“输出不含 `gstatic.com`”的说法）、`SECURITY_AND_OPERATIONS.md`、`INTERFACES.md`、`MODULE_DESIGN.md`、`ARCHITECTURE.md`、`TRACEABILITY.md` 与本记录。
- 验证：
  - 复现：junction 构建后，从物理路径运行 `flutter build web`，文件由 44 个降为 24 个。
  - 修复后，经 junction 与物理路径分别运行 `build_web.ps1`，以及在 Git Bash 运行 `build_web.sh`，均得到 142 个文件、36 项预缓存、102 个字体，`sqlite3.wasm` 哈希与锁定一致。
  - 四类负向用例（多余 `CORE` 项、缺失锁定行、缺失字体家族、构建失败）均按预期失败，且失败后删除 `build/web`。
  - Edge headless 在 Caddy CSP 下：首次加载、重载、离线重载均由 `service-worker.js` 控制，缓存 138 项，中文界面完整显示，无 CSP 错误与第三方请求。
  - 临时目录打包的 ZIP 与 `build/web` 一致，无 sidecar。
  - `web_delivery_contract_test.dart` 8 项通过；全量 135 项通过、2 项跳过；`dart format` 无变更；`flutter analyze` 无 error（106 项既有问题）。
- 限制：
  - 本机无 Docker，Dockerfile 路径未实际构建。
  - iOS Safari/Android Chrome 的 HTTPS 安装与离线重开仍需实机验收。
  - 未收录的文字系统与 emoji 在自托管 Web 中显示为方框。
  - 在 Git Bash 中运行 `build_web.sh` 需设置 `MSYS2_ARG_CONV_EXCL='*'`。

### 投资快照成本与取出口径修正

- 行为：资产卡片、详情和报表的未实现盈亏统一按总市值减剩余成本展示；取出不再使报表虚报亏损。首张快照表单按现有实际交易净投入预填成本基线，仍可手动校正。
- 设计：首张快照成本视为当日基线，只将其后的投入和取出用于后续成本变化；已包含在基线内的历史取出不再重复扣除。Repository 与 AssetService 使用相同规则，报表跨币种先换算主币种再汇总。
- 安全与运维：无 schema、备份格式、权限或部署变化；既有账本不被批量改写，历史基线错误仍须手动修正。
- 文档：更新 `SYSTEM_REQUIREMENTS.md`、`DATA_DESIGN.md`、`MODULE_DESIGN.md`、`INTERFACES.md`、`TRACEABILITY.md`、`TESTING_AND_QUALITY.md` 和根目录 `finance-app-design.md`。
- 验证：新增投入、取出、成本基线和 `planned` 排除回归；投资成本、账户详情与余额追溯相关测试共 5 项通过。定向静态分析无编译或类型错误，保留 35 项既有 lint（含 1 项未使用元素警告）。
- 限制：现有成本模型按取出金额减少剩余成本，不能区分取出本金和已实现收益。

### 资产快照写入的余额维护、快照后历史读取与首张快照前历史读取

- 行为：
  - 删除唯一快照后，余额按期初余额加实际交易重建，不再归零。
  - 原地编辑最新快照市值时保留其后的实际收入/支出：1000 的快照在其后有 100 收入时，改为 1050 后余额为 1150。
  - 新增成为最新的快照时，已存在、日期晚于它的实际转账/调整会折入其市值，余额再加其后收入/支出。
  - 回溯日期快照、非最新快照的编辑或删除，不再改动余额。
  - 在已有实际转账/调整的账户中删除最新快照（仍有较早快照），或编辑后改变了哪张是最新快照：改为明确拒绝，以中文提示建议改为编辑快照市值，数据库不变。
  - 快照之后某日的余额会加上快照后到当日的收入/支出，不再从快照值中扣减未来收入。
  - 首张快照之前的余额按此前账本计算，累计成本只算实际投入，不再泄漏未来快照。
  - “数字追溯”与显示余额同口径。
- 设计：
  - `AppDatabase` 按“是否影响最新快照”分派处理，并新增公开异常 `SnapshotBalanceAmbiguityException`。改换快照账户以 `ArgumentError` 拒绝。
  - `FinanceRepository` 新增 `_snapshotAnchoredAdjustments`，供余额与追溯共用；`AccountService` 与 `AssetService` 同步。
  - 保留 `_syncInvestmentFlowIntoSnapshot` 把转账/调整折入最新快照的既有语义。
  - 公开方法签名不变，但快照写入可能以新异常失败，新增最新快照时存储市值可能大于录入值。
- 安全与运维：无 schema、迁移、备份格式、权限或部署变化。增量路径不修复旧逻辑已写错的 `current_balance`，也不做批量重算。回滚只需还原代码文件。
- 文档：更新 `SYSTEM_REQUIREMENTS.md`、`DATA_DESIGN.md`（新增折入语义根本限制、决策表、Mermaid 流程与提案设计）、`MODULE_DESIGN.md`、`INTERFACES.md`、`TESTING_AND_QUALITY.md`、`TRACEABILITY.md`。
- 验证：
  - `snapshot_balance_rebuild_test.dart` 17 项，全部基于真实内存数据库并重新加载。
  - 与 `investment_cost_basis_test.dart`、`account_trace_test.dart`、`investment_market_value_entry_test.dart` 合计 22 项定向通过。
  - 全量 `flutter test` 131 项通过、2 项按设计跳过。
  - 定向 `flutter analyze` 仅余 1 项既有 `deprecated_member_use` info（`accounts_screen.dart:125`）。
- 限制（未修复，根因见 `DATA_DESIGN.md`“快照市值的折入语义与根本限制”）：
  - 系统未记录转账/调整折入了哪张快照，因此上述被拒绝的操作在有转账的账户中无法完成，用户只能编辑最新快照的市值。
  - 以非最新快照为锚点的历史余额，仍假设转账按时间顺序录入。
  - 旧逻辑已写错的余额不会自动更正。
  - 最新快照之前补录的收入/支出会计入 `current_balance`，但显示余额（快照锚点）不含它们。
  - 同一日期的多张快照先后次序不确定。
  - 首张快照之前的历史依赖 `initial_balance` 准确；旧账户若为 0，该区间历史余额接近 0。
  - 完整修复需要新增折入记录表（提案，未实现）。

## 2026-08-04

### 自托管 ZIP 与最小权限容器兼容修复

- 行为：Windows 生成的 Ubuntu、Windows 与 macOS 自托管 ZIP 现在统一使用 ZIP 标准的 `/` 条目分隔符，可由 Linux `unzip`、Python `zipfile` 和 macOS 归档工具正确还原目录；容器可在 `no-new-privileges` 与 `cap_drop: ALL` 下正常启动。
- 设计：打包器改用 .NET `ZipArchive` 显式生成可移植条目名，不再依赖 Windows `Compress-Archive` 的平台路径行为；Caddy 镜像在构建阶段移除监听低端口用的文件 capability，因为服务只监听 8080；`/data/caddy` 与 `/config/caddy` 使用临时内存盘，避免只读根文件系统产生运行日志错误。
- 安全与运维：继续保留只读根文件系统、临时 `/tmp`、全部 capability 丢弃、loopback 绑定和禁止权限提升；未扩大容器权限，也不影响浏览器本地账本。
- 文档：更新公开发布 QA、测试质量说明与本变更记录。
- 验证：在 Tailscale homelab 的 Ubuntu/Docker 29.6.2 环境中以发布 ZIP 原包解压、构建并启动隔离 Compose 项目，检查首页、WASM MIME、安全响应头、容器 capability 和只读根文件系统；完整测试 112 项通过、2 项按设计跳过，发布包 SHA-256 随修复重新计算。
- 限制：iOS Safari 与 Android Chrome 的 HTTPS 安装和系统存储回收仍需目标设备人工验收。

### GitHub 仓库转移链接同步

- 行为：应用内“关于与支持”、Windows 安装程序和公开文档现在打开 `lawpowen/finance-compass-app` 的源码、Release 与 Issues 页面。
- 设计：不改变 PWA、账本数据、API 或发布文件；仅将已转移仓库的公开入口由旧拥有者路径更新为当前路径。
- 安全与运维：旧 GitHub 路径可能会重定向，但安装、更新和支持入口不再依赖重定向；无需新增权限或配置。
- 文档：更新 README、`SELF_HOSTING.md`、`INTERFACES.md`、`RELEASE_WORKFLOW.md` 与本变更记录。
- 验证：确认 `lawpowen/finance-compass-app` 对当前 GitHub 身份授予 `ADMIN`，并运行 PWA 交付契约测试和 Web Release 构建。
- 限制：iOS Safari 与 Android Chrome 的 HTTPS 安装仍需在目标设备上人工验收。

### Finance Compass v0.9.0 自托管 Web / PWA

- 行为：新增可自托管 Flutter Web/PWA；iOS Safari 可添加到主屏幕，Android Chrome 可安装/添加为 PWA，桌面浏览器可访问。服务器只提供静态应用文件，账本保存在各浏览器自己的 Drift WASM SQLite 存储，不会自动跨设备同步。
- 设计：`AppDatabase` 按平台选择原生 SQLite 或 `WasmDatabase`，Web 需要同源 `sqlite3.wasm` 和编译后的 Drift Worker；自定义 Service Worker 缓存应用壳。新增 Docker/Caddy 静态服务、loopback 默认 Compose、HTTPS/Basic Auth 反向代理示例、三平台启动器和 runtime-only 打包流程。
- 安全与运维：默认不暴露公网、不写服务端账本；公开访问必须由部署者添加 HTTPS 与访问控制。浏览器清除站点数据、切换 profile/origin 可能丢失本地账本，用户需主动导出 JSON；Web 导入不伪造服务器恢复点。
- 文档：新增 `SELF_HOSTING.md`，同步 README、需求、架构、模块、接口、安全运维、测试、追踪与发布流程。
- 验证：Web Release 与 Drift Worker 构建成功；Chrome 390×844 真浏览器会话确认界面渲染、Service Worker 激活/控制页面且无控制台或资源错误。112 项测试通过、2 项按设计跳过，静态分析无编译错误并保留 105 项既有提示。三份 runtime ZIP 各含 52 个文件条目，Compose 配置、锁定 WASM、Worker sidecar 排除和 SHA-256 均已复核；Android/Windows v0.9.0 正式包同步构建并验证。
- 限制：当前不是云同步/多用户服务，没有服务器端账户、API、数据库、备份或冲突处理；Docker runtime ZIP 不是原生 `.deb`/`.msi`/`.dmg`。初版曾因误用不匹配的 sqlite3 WASM 出现 `xFileControl` 白屏，现已固定到 sqlite3 2.9.4 官方资产并完成修复后 Chrome 回归。本机 Docker Desktop 卡在 `starting`，因此容器未在本机实际启动；已完成 Compose 配置与回环 HTTP 资源验收。iOS Safari/Android Chrome 的 HTTPS 安装和系统存储回收仍需目标设备人工验收。

## 2026-08-04

### Finance Compass v0.8.0 公开发布与自愿支持

- 行为：设置页新增“关于与支持”，可查看 `0.8.0+41`、打开公开源码/最新下载/问题反馈，并显示 Touch 'n Go 自愿支持收款码与收款人 `LAW PO WEN`；README 新增 Windows 安装程序、完整便携包和 Android APK 的直接下载入口。
- 设计：Windows 正式程序统一命名为 `FinanceCompass.exe`，新增 Inno Setup 安装脚本；Android 正式构建必须从本地 `key.properties` 读取独立发布签名，缺少签名配置时直接失败，不再回退到 debug 签名。支持链接使用系统外部浏览器，收款码为随应用打包的静态资源。
- 安全与运维：仓库保持公开；发布包含安装程序、便携 ZIP、APK 与 `SHA256SUMS.txt`。签名密钥及口令文件被 Git 忽略并要求离线加密备份；支持功能不集成支付 SDK、不读取支付状态、不解锁功能。无数据库迁移、权限扩大或用户财务数据上传。
- 文档：更新 README、需求、架构、模块、接口、UI、交互、安全运维、测试质量、追踪矩阵、发布流程和设计 QA；新增 [v0.8.0 公开发布 QA](public-release-qa-v0.8.0-2026-08-04.md)。
- 验证：`flutter test` 为 108 项通过、2 项按设计跳过；静态分析无编译错误，保留 105 项既有 lint。Android APK 的包名、版本、ABI、v2 签名和内置收款码均已核对；Windows Release、Inno Setup 和 19 条目便携 ZIP 构建成功，三项二进制的 SHA-256 复核一致。
- 限制：Windows 安装程序尚无 Authenticode 商业代码签名，SmartScreen 可能提示未知发布者；Android 后续升级必须继续使用本次生成的同一发布密钥。公开发布不包含用户数据库、备份 JSON 或本机签名秘密。

## 2026-07-27

### 新建快速模板退出动画崩溃修复

- 行为：从快速模板管理页点击加号、填写交易并保存模板名称后，应用不再进入 Flutter 红屏；模板正常写入并返回列表。旧交易页的保存模板和保存周期命名框同步采用安全实现。
- 设计：移除命名对话框外部创建并在 `showDialog` 刚返回时立即销毁的 `TextEditingController`，改用 `TextFormField.initialValue` 与局部字符串接收输入。这样输入控件由对话框路由完整管理退出生命周期，避免 Android 退场动画仍订阅已销毁控制器后连锁触发 `_dependents.isEmpty`。
- 安全与运维：无 schema、JSON、权限、网络或用户账本迁移；Android Debug 构建号升至 40。回滚只需恢复命名框实现，不影响已保存模板。
- 文档：更新 README、系统需求、模块设计、UI 基线、安全运维、测试质量和变更记录。
- 验证：新增 390×844 完整创建流程 Widget 回归；修复前稳定复现 `TextEditingController was used after being disposed` 及 `_dependents.isEmpty`，修复后定向测试通过。全量 `flutter test` 为 107 项通过、2 项按设计跳过；`flutter analyze` 无编译错误，保留 105 项既有 info/warning。build 40 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、versionCode `2040`、`0.8.0-debug` 与 `arm64-v8a`，大小 84,944,204 bytes，SHA-256 为 `206655AAA60878DCB1ADC9E161E267EBC73246897B2A1BBE94BEF392463FC6AA`；Drive 元数据回读大小一致。
- 限制：本修复针对应用内部命名对话框生命周期；系统键盘厂商自身的显示或语音输入问题不在应用控制范围内。

## 2026-07-22

### 月度资金需求整合进顶部口径

- 行为：交易页删除独立“N月需准备现金”大卡；顶部三张卡统一命名为“实际消费”“实际现金”“信用/贷款”。本月及未来月份由“实际现金”直接显示需准备总额，选中后以“需准备现金”为副标题，并在既有解释区显示已知流出、尚未安排及到期/覆盖说明。历史月份中间卡显示实际现金支出。
- 设计：`MonthlyFundingNeed` 计算保持不变，只调整 `TransactionsV2Screen` 的信息层级。资金总额使用橙色，继续是全月指标且不受明细筛选影响；两项解释使用弹性缩放，避免 390 像素宽度出现溢出。
- 安全与运维：无 schema、JSON、网络、权限或后台任务变化；Android Debug 构建号升至 39。
- 文档：更新 README、系统需求、架构、模块设计、UI 基线、安全运维、测试质量、设计 QA 和变更记录。
- 验证：全量 `flutter test` 为 106 项通过、2 项按设计跳过；`flutter analyze` 无编译错误，保留 105 项既有 info/warning。Windows 1266×713 Debug 实机确认三卡命名、未来月份 MYR 7,206 需准备金额、紧凑拆分说明及列表上移均正常。build 39 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、versionCode `2039`、`0.8.0-debug` 与 `arm64-v8a`，大小 84,943,304 bytes，SHA-256 为 `B360335B5583729C71FC4C8D7804DDA0FE13153CE54EC68629058B3CC52CA45C`；Drive 元数据回读大小一致。
- 限制：全月资金需求有意不跟随账户、类型或类别筛选，选中卡片时会明确提示；历史月份不重建当时尚未覆盖的到期义务，只显示实际现金支出。

### 交易页月度资金需求总额

- 行为：交易页在本月及未来月份新增“N月需准备现金”卡，把已知现金流出与当月到期、尚未安排的信用卡和贷款还款合并成一个可直接备款的总额；已有实际或预计还款显示为“已包含”，不会重复相加。该全月指标不随下方账户、类型和类别筛选缩小。
- 设计：Repository 新增只读 `MonthlyFundingNeed` 派生模型与 `monthlyFundingNeedForMonth` 查询，复用现金流、信用卡账期和贷款摊销规则，并以当月还款交易抵扣到期义务的未覆盖部分；转入贷款账户的普通手工转账与结构化月供都可形成覆盖。交易页只在本月或未来月份展示，跟随“已发生/包含预计”状态。
- 安全与运维：无 schema、JSON、网络、权限或后台任务变化；计算完全基于本地账本快照且不写入交易。Android Debug 构建号升至 38。
- 文档：更新 README、系统需求、架构、模块设计、内部接口、UI 基线、测试质量、追踪矩阵和变更记录。
- 验证：月度资金需求单元与 Widget 定向回归通过；全量测试 106 项通过、2 项因外部 AI 网关未启动按设计跳过。Drive 最新 JSON 临时恢复为 18 个账户、29 个类别、12 个预算、730 笔交易和 4 个资产目标；2026-08 含预计现金流入/流出为 MYR 7,172.45 / 2,305.00，到期信用 MYR 2,275.99、到期贷款 MYR 1,316.00，贷款已由预计转账覆盖，最终需准备 MYR 4,580.99。静态分析无编译错误，保留 105 项既有 info/warning。build 38 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、versionCode `2038`、`arm64-v8a`，大小 84,948,952 bytes，SHA-256 为 `F2A5C77B8BA0AF87878191648A928A866FC2A1F5D4E3B136BAFECCA9629241B0`；Drive 元数据回读大小一致。
- 限制：该卡按现有固定贷款合同与信用卡账期推导；浮动利率、临时手续费、罚息及未入账的银行侧调整仍需用户以后以真实交易或期末调整校正。

### 资产目标总资产口径与信用账户快捷还款

- 行为：资产目标改用不扣除信用卡和贷款的总资产计算，目标页文案同步显示“当前总资产”。信用账户的“记录还款”改用贷款式流程：先选择同币种现金账户，再确认或调整还款金额，保存后生成现金账户转入信用账户的实际转账。
- 设计：`totalAssetHistory` 新增 `includeCredit` 参数并默认保留净资产报表兼容性；`assetGoalSummaries` 固定传入 `false`。信用卡专用流程只接受 `ReportGroup.cash` 且币种相同的来源，不再把非现金账户带入还款候选。
- 安全与运维：无 schema、JSON、网络、权限或后台任务变化；目标仍使用既有 `app_meta`，还款仍使用既有 `transactions`。Android Debug 构建号升至 37。
- 文档：更新 README、系统需求、模块设计、数据设计、接口、UI 基线、交互审计、安全运维、测试质量、追踪矩阵、设计 QA 和变更记录。
- 验证：6 项资产目标与信用卡账单定向测试通过；样本确认总资产 MYR 1,500 不会被 MYR 800 信用负债扣成 MYR 700，并确认 MYR 300 还款同时把现金从 MYR 2,000 降至 MYR 1,700、信用欠款从 MYR 500 降至 MYR 200。全量测试 105 项通过、2 项因外部 AI 网关未配置按设计跳过；静态分析无编译错误，保留 105 项既有 info/warning。build 37 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、versionCode `2037`、`arm64-v8a`，大小 84,936,860 bytes，SHA-256 为 `0E17C971DBEAC72A4048186A618EC565B630AF29F76E4EA8CD60940D930995A2`；Drive 回读大小一致。
- 限制：信用账户快捷还款当前只允许同币种现金账户；跨币种信用还款仍应通过通用转账并明确填写到账金额。

### 交易筛选、实际现金报表、资产目标与预算生效链

- 行为：交易页账户、类型和类别筛选现在同步更新列表与顶部三种口径；未来贷款还款按完整月供进入现金流出。报表统一按现金账户实际流入/流出计算。账户页恢复资产目标入口及新增、编辑、删除、趋势和进度界面。新月份预算从生效月起沿用，不再覆盖更早月份规则。
- 设计：新增 `CashFlowSummary` 与 `actualCashFlowSummaryForMonth(s)` 等现金派生查询，未来投影以现金资产为起点；预算编辑只有类别和生效月均不变才复用旧 ID；资产目标使用独立 `AssetGoalsPage` 和既有 mutation/provider。修正文档中仍描述旧版贷款本金/利息双记录的过期内容。
- 安全与运维：无 schema、JSON 格式、权限、网络或后台任务变化；所有新统计均为本地只读派生，目标和预算继续写入既有 SQLite/meta。Android Debug 构建号升至 36。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、接口、安全运维、UI 基线、测试质量、追踪矩阵、设计 QA 和变更记录。
- 验证：定向回归覆盖筛选联动、RM 1,316 完整贷款月供、实际现金报表、资产目标新增和 4 月 MYR 200 / 8 月 MYR 400 预算规则链；全量测试 103 项通过、2 项因外部 AI 网关未配置按设计跳过。`flutter analyze --no-fatal-infos --no-fatal-warnings` 无编译错误，保留 105 项既有 info/warning。Drive 最新 `finance_compass_2026-07-21_1457.json` 已在临时数据库成功恢复：18 个账户、29 个类别、12 个预算、730 笔交易和 4 个资产目标；2026-07 实际现金流入/流出为 MYR 7,954.70 / 7,255.54，2026-08 含预计为 MYR 7,172.45 / 2,305.00。build 36 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、versionCode `2036`、`arm64-v8a`，大小 84,934,736 bytes，SHA-256 为 `D27C539671775F1E1C7236E05614B0A2A5F7B3DBD40E47449A9EC64D324DF841`；Drive 回读大小一致。
- 限制：报表现金分类中没有消费类别的还卡、还贷等转账归入“转账还款等未分类现金流出”；这不影响现金流出总额。资产目标继续存放于既有 `app_meta`，没有独立数据库表。

## 2026-07-21

### 账户历史统计截止与方向控件防回归

- 行为：账户页“统计截止”从无响应的展示文字改为真实月份选择器，连续提供最早账本月份至本月；选择历史月份后，资产、信用卡和贷款汇总按该月月末重算，普通、投资、信用卡和贷款详情继承相同截止日期并进入只读模式。类别收入/支出标题可真实折叠；输入框、禁用计划项和只读预览不再显示误导箭头。
- 设计：`AccountsV2Screen` 保存临时 `selectedCutoffMonth` 并把月末 `cutoffDate` 传给三个详情页面；历史模式只读取截止日前的实际交易和快照，不暴露写入入口。交互源码门禁从“仅检查空回调”扩展为同时检查方向性图标附近是否存在真实处理器。
- 安全与运维：不新增 schema、持久化设置、网络、后台任务或权限；历史模式是只读查询。Android Debug 构建号升至 35，仍使用独立包名与开发签名。
- 文档：更新 README、系统需求、模块设计、数据设计、接口、安全运维、UI 基线、交互审计、测试质量、追踪矩阵、设计 QA 和变更记录。
- 验证：全量测试 100 项通过、2 项按设计跳过；静态分析无编译错误，保留 105 项既有 info/warning。Windows Debug EXE 构建并实机验证月份列表与历史汇总；build 35 ARM64 Debug APK 为 `com.financecompass.app.debug`、versionCode `2035`、`arm64-v8a`，大小 84,918,420 bytes，SHA-256 为 `48B6BB0E7ADA28B0C20D1A97DE31AF57301F1BF95245120E1CB8660952B23A00`，Drive 回读大小一致。
- 限制：统计月份只保留在当前页面会话，重新启动应用会回到本月；截图和 Widget 回归不等同于屏幕阅读器、键盘遍历、超大字体和所有桌面尺寸的专项无障碍认证。Flutter 构建仍提示未来需迁移 Built-in Kotlin，当前产物不受影响。

## 2026-07-21

### 贷款整期删除与预计缺口计数

- 行为：删除第 1 期月供后，贷款详情立即恢复余额并重新显示“记录第 1 期还款”，不再错误跳到第 2 期。旧版拆分记录删除本金或利息任一项时会删除整期。预计按钮按真实缺口显示，例如 58 期中已有 19 期时显示“补齐 39 期预计交易”。
- 设计：贷款组合删除在 `TransactionMutations` 集中扩展，只匹配同来源、同状态、同日期、同期号且唯一的互补分项；数据库继续使用既有原子批量删除。页面以计划期号集合减去实际和预计集合计算缺口。
- 安全与运维：不新增 schema、权限或网络；匹配不唯一时不会扩大删除范围。Android Debug 构建号升至 34。
- 文档：更新 README、系统需求、模块设计、安全运维、UI 基线、测试质量、设计 QA 和变更记录。
- 验证：定向测试覆盖新版整期删除、旧版分项成组删除、余额恢复、期次回退和生成/补齐/已补齐文案；全量测试 94 项通过、2 项按设计跳过，静态分析无编译错误并保留 104 项 info/warning。Windows Debug EXE 构建并打开成功；build 34 ARM64 Debug APK 为 versionCode `2034`、`arm64-v8a`、84,903,732 bytes，SHA-256 为 `C2C20D8154C5537AEBABADB5C4A0AD75E45CDFAADAE071A919E5D19B5F1710B6`，Drive 回读大小一致。
- 限制：无法唯一识别互补旧记录时仅删除用户明确选择的记录，避免误删另一笔贷款。

### 贷款预计交易改为完整月供

- 行为：贷款预计和实际还款不再显示当期本金，而是每期生成一笔完整“贷款月供”；RM1,316 月供在交易列表和现金预测中就是 RM1,316。打开贷款详情时，旧版生成的预计本金转账与预计利息支出会自动合并，无需手动清理。
- 设计：结构化月供转账以 `amount` 保存完整现金付款、`toAmount` 保存本金减少额，差额为利息；因此现金账户减少完整月供，贷款余额仍只减少本金。通用交易编辑器识别 `贷款月供 #N` 并保留同币种的两个金额。实际历史记录不自动改写。
- 安全与运维：只迁移可明确识别且状态为 `planned` 的旧贷款预计组合；不新增 schema、权限、网络或后台任务。Android Debug 构建号升至 33。
- 文档：更新系统需求、架构、模块设计、数据设计、安全运维、UI 基线、测试质量、设计 QA 和变更记录。
- 验证：定向测试覆盖完整月供、现金与贷款余额、旧预计组合合并及编辑保存不丢本金金额；全量测试 93 项通过、2 项按设计跳过，静态分析无编译错误并保留 104 项 info/warning。Windows Debug EXE 构建并打开到 Loan120K 详情，确认月供显示 RM1,316。build 33 ARM64 Debug APK 为 versionCode `2033`、`arm64-v8a`、84,899,932 bytes，SHA-256 为 `AD26E365DA3E0EBE8A742BE5652B8B4B4E7CC5B29C749A18B991BF89D1E58F9F`，Drive 回读大小一致。
- 限制：既有 `actual` 本金/利息历史记录保持原样，避免未经确认改写已经影响余额的账本记录。

### 全应用交互接线与无摆设控件门禁

- 行为：周期规则编辑页的交易内容、金额与账户、类别、重复频率、发生日期、结束条件、启停、删除和未来 1–12 个月补生成全部可用；预算生效月份和下月预览、报表时间区间、货币格式、应用内提醒、总览账户/预算明细入口均执行真实行为。未实现能力改为明确禁用的“计划中”。
- 设计：共享设置行以可空回调区分交互与信息，纯信息行不再显示箭头；移除未被路由引用且含硬编码示例的 `report_reference_pages.dart`。新增源码静态门禁，禁止 `_noop` 和空交互回调。
- 安全与运维：不新增 schema、网络、后台任务或平台权限；通知偏好只控制应用内总览。Android Debug 构建号升至 32，继续使用独立包名和开发签名。
- 文档：新增全应用交互审计，并更新 README、系统需求、架构、模块设计、数据设计、接口、安全运维、测试质量、UI 基线、追踪矩阵、设计 QA 和变更记录。
- 验证：全量测试 91 项通过、2 项按设计跳过；静态分析无编译错误并保留 104 项 info/warning。Windows Debug EXE 构建并实机打开成功；build 32 ARM64 Debug APK 核对为 `com.financecompass.app.debug`、`Finance Compass Debug`、versionCode `2032`、`arm64-v8a`，大小 84,897,452 bytes，SHA-256 为 `CF474FF1416853BAE391A2D7279BE67AF648E41AB7F0AC03DB3E9CF94BF476FD`，Drive 回读大小一致。
- 限制：系统级通知调度、Google 登录、系统主题跟随和交易附件仍未实现；屏幕阅读器、完整键盘遍历和全部桌面尺寸尚未完成专项无障碍认证。

### 周期交易自动展开与贷款全期预计交易

- 行为：保存周期规则后立即生成未来 3 个完整日历月的预计交易，不再出现“规则已保存但后续记录看不到”的状态。新增贷款账户后会进入详情并询问是否生成全部剩余期次；详情页长期保留生成/补齐入口。用户选择同币种还款账户并确认后，每期生成预计本金转账和预计利息支出；记录实际还款时替换该期预计记录，避免重复计算。
- 设计：`FinanceRepository.addRecurringTransactionRule` 在规则落库后调用幂等月份生成器，跳过今天及以前并强制未来记录为 `planned`。`LoanDetailScreen` 按实时摊销计划批量写入本金与利息交易，使用期次说明去重；实际还款继续原子写入本金/利息两笔实际记录，并先清理相同到期日、还款账户和期次的预计组合。旧的周期规则和既有预计交易不自动删除。
- 安全与运维：无数据库 schema、导入导出格式、权限或网络变化；所有自动展开均写入本地 SQLite 且不改变实际余额。贷款全期生成必须经用户选择账户和确认。Android Debug 构建号升至 31，继续使用独立包名和数据目录。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、接口、安全运维、UI 基线、测试质量、追踪矩阵、设计 QA 和变更记录。
- 验证：全量测试 86 项通过、2 项按设计跳过；覆盖周期规则保存后未来 3 个完整月份、贷款创建后询问、全期本金/利息预计交易及实际一期替换。静态分析无编译错误，保留 102 项既有 info/warning。Windows Debug EXE 与 build 31 ARM64 Debug APK 构建成功；APK 核对为 `com.financecompass.app.debug`、`Finance Compass Debug`、versionCode `2031`、`arm64-v8a`，大小 84,892,088 bytes，SHA-256 为 `7FC192B978A3DEB08ABC1214C2788C147E1C2F64905237C59C28C2406A38E08C`，Drive 回读大小一致。
- 限制：现有 `car loan` 周期支出规则及其已生成的预计记录不会自动迁移或删除；若改用贷款账户全期预计交易，应由用户停用旧规则并清理重复的未来预计支出。周期规则保存时默认只预生成未来 3 个完整月份，更远月份需在周期管理页继续生成。

### 贷款账户自动月供与完整还款计划

- 行为：贷款账户现在可填写合同金额、年利率、年限、开始记账日期、每月还款日、还款方式和可选开始记账余额，自动生成等额本息、等额本金或平息贷款计划；中途建账只显示之后待记录的期数，不要求补录以前已还款。等额本息和平息贷款可选用银行核定的常规月供，尾期自动补差。
- 设计：新增纯领域模型 `loan_amortization.dart`，计划按账户合同条件实时派生；`loan_principal` 保留原合同金额，`loan_start_date` 保留真实合同开始日，负数 `initial_balance` 保存开始记账余额，v9 的 `loan_tracking_start_date` 独立保存中途建账截止日。实际还款原子拆为本金转入贷款账户和利息支出，现金减少整笔月供而贷款余额只减少本金。多币种贷款汇总先换算为基准币种。
- 安全与运维：SQLite schema 从 v7 逐级升至 v9；v8 为 `accounts` 增加 7 个可空合同字段，v9 增加可空追踪开始日。打开 v1–v8 数据库前在 `pre_v9_*` 建立 SQLite、WAL/SHM 和逐表 JSON 恢复点，失败阻止升级。JSON 仍为兼容格式 v3，但 `schema_version=9` 并增加追踪日期；旧贷款缺失该字段时使用合同开始日，迁移不会猜测余额。Android Debug 构建号升至 30，继续使用独立包名与数据目录。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、接口、安全运维、UI 基线、测试质量、追踪矩阵、设计 QA 和变更记录。
- 验证：新增领域、数据库与 390×844 Widget 回归；全量 `flutter test` 为 86 项通过、2 项按设计跳过。合同开始日 2022-05-23、首期合同还款日 2022-06-23 的 RM120,000、年利率 2.1%、108 期等额本息贷款，从 2026-06-30 的 RM71,097 余额中途建账时生成 57 期待记录计划，下一期为 2026-07-23，常规月供 RM1,316，预计剩余利息 RM3,654.44、剩余还款 RM74,751.44。`flutter analyze` 无编译错误，保留 103 项既有 info/warning；贷款表单和还款详情在 390 逻辑像素无 RenderFlex 溢出，Windows debug 构建成功。build 30 ARM64 Debug APK 经 `aapt` 核对为 `com.financecompass.app.debug`、`Finance Compass Debug`、`0.8.0-debug`、versionCode `2030` 与 `arm64-v8a`；84,888,884-byte APK 已上传至 Drive，文件大小与本地产物一致，SHA-256 为 `5E5407A3A6ED655F429E756B7F13AD6BA106D39FFA48177C42DD5C193C4E0376`。
- 限制：当前仅支持固定合同利率；浮动利率重定价、手续费、罚息、部分还款、提前还款重算及跨币种还款尚未实现。银行核定月供适用于等额本息和平息贷款，且不能低于当期利息或提前于合同期数清偿；等额本金不支持固定核定月供。

## 2026-07-20

### 新版转账双金额与自动汇率换算

- 行为：新版交易编辑器的转账类型新增“转入金额”。同币种选择目标账户后自动与转出金额相同且不可单独修改；不同币种按设置页汇率自动换算，用户可修改银行实际到账金额或点击“重新换算”。
- 设计：复用 `FinanceRepository.convertAmount` 与 `exchangeRatesToBase`，不新增网络服务。同币种继续以 `amount` 为唯一持久化金额并保存 `toAmount=NULL`；跨币种保存最终 `toAmount`/`toCurrency`，账户余额、编辑、模板、周期生成及 JSON 往返沿用既有模型。
- 安全与运维：无 schema、权限或网络变化；Debug 构建号升至 29。汇率是本地设置值，自动换算仅为建议，历史到账金额不会随汇率设置变化。
- 文档：更新系统需求、模块设计、数据设计、接口、UI 基线、测试质量和变更记录。
- 验证：定向测试覆盖同币种只读同步及 MYR→TWD 自动换算/人工覆盖；全量测试 77 项通过、2 项按设计跳过，静态分析无编译错误并保留 104 项既有 lint。可信 v3 备份已真实恢复验证为 17 个账户、29 个类别、13 个预算和 683 笔交易。build 29 ARM64 Debug APK 核对包名 `com.financecompass.app.debug`、标签 `Finance Compass Debug`、版本 `0.8.0-debug`、versionCode `2029` 与 `arm64-v8a`；84,689,324-byte APK 和 377,347-byte JSON 的 Drive 副本 SHA-256 均与工程产物一致。
- 限制：应用不会在线抓取实时银行汇率；实际手续费或银行点差需由用户在转入金额中校正。

### 同币种转账零转入金额修复

- 行为：同币种转账继续只有一个金额入口，转出和转入使用同一数值；快速模板不再把不可见的旧 `to_amount=0` 带入新记录。升级或导入后，受影响的已发生/已结算转账会自动补回目标账户余额，预计记录只归一字段。
- 设计：`FinanceTransaction.transferInAmount` 增加旧资料兼容；`TransactionComposerPage` 对同币种转账强制保存 `toAmount=NULL`；`AppDatabase` 新增幂等迁移 `zero_same_currency_transfer_amounts_v1`，并在完整导入事务内强制扫描。跨币种独立转入金额不受影响。
- 安全与运维：不覆盖用户提供的 JSON；修复与账户余额更新在数据库事务中完成，随后继续执行 SQLite 完整性检查。Debug 构建号升至 28。
- 文档：更新数据设计、模块设计、测试质量、发布恢复流程和变更记录。
- 验证：用户提供的 376,268-byte v3 JSON 已真实导入空数据库，17 个账户、29 个类别、13 个预算和 681 笔交易全部恢复；3 笔同币种异常转账成功归一。全量测试 76 项通过、2 项按设计跳过；静态分析无编译错误，保留 104 项既有 lint。build 28 ARM64 Debug APK 核对包名 `com.financecompass.app.debug`、标签 `Finance Compass Debug`、versionCode `2028` 和 `arm64-v8a`；修复后 JSON 为 376,326 bytes，APK 与 JSON 的 Drive 副本哈希均和工程产物一致。
- 限制：当前界面尚未提供跨币种汇率/目标金额编辑器；该类交易继续沿用已有 `toAmount` 数据，不会被本次同币种迁移改写。

### 修复 Android 导出 0 KB 与恢复后黑屏

- 行为：完整备份、完整导出、AI 摘要和未来计划不再使用会吞掉 Android 写入异常的保存组件；空字节不会打开保存面板，原生写入失败不会显示成功。导入 0 KB、损坏或引用不完整的 JSON 时保留现有数据并显示错误；成功恢复后回到主页面，避免旧设置路由继续引用导入前资料。
- 设计：系统文档写入统一改为 `FilePicker.saveFile(bytes: ...)`；导入增加格式版本、字段类型、ID 唯一性和实体引用验证，并在数据库替换事务提交前执行 SQLite 完整性检查。移除未使用的 `file_saver` 与 `open_filex` 依赖。
- 安全与运维：不改变 schema；失败导入原子回滚，导入前恢复点仍保留。旧的 0 KB JSON 没有可恢复内容，应删除并用 build 27 重新导出。
- 文档：更新数据设计、接口、模块职责、安全运维、测试策略与变更记录。
- 验证：0 KB 拒绝、错误引用回滚、完整 v3 往返及恢复后六主页面渲染 5 项定向测试通过；全量测试 74 项通过、2 项按设计跳过，静态分析无编译错误。SQLite 快照完整性为 `ok`、外键错误为 0；371,284-byte 发布 JSON 已真实恢复至空数据库并核对 16 个账户、29 个类别、13 个预算、672 笔交易、34 个快照、7 个模板与 6 条周期规则。ARM64 Debug APK 为 build 27，Drive 副本哈希一致。
- 限制：系统文件提供者负责最终持久化与云端同步；应用能确认原生写入调用成功，但无法控制第三方云盘之后的同步状态。Flutter 构建提示 Android 项目及 `file_picker`、`share_plus` 未来需迁移 Built-in Kotlin，当前 build 27 不受影响。

### 快速模板前五拖动排序

- 行为：快速模板管理页的拖动手柄现已接入真实排序；全部模板可以跨越“前五/其他模板”边界重排，新的前五会立即用于闪电快捷面板，并在重新打开应用后保留。
- 设计：新增完整顺序 mutation 与 Repository 校验，拖动后一次性把全部模板写为连续唯一的 `sortOrder`，避免逐项更新出现重名次或短暂覆盖。列表使用 `ReorderableListView`，右侧手柄承担拖动，点击行仍进入编辑。
- 安全与运维：沿用既有 `transaction_templates.sort_order`，无 schema、权限、网络或用户交易数据变化；排序写入在数据库事务内整体替换。Debug 构建号升至 26，继续使用独立包名与数据目录。
- 文档：更新系统需求、模块设计、数据设计、接口、UI 基线、测试质量和变更记录。
- 验证：全量测试 71 项通过、2 项按设计跳过；静态分析无编译错误并保留 104 项既有 lint。第 6 个模板拖至首位后成为快捷面板第 1 个，Grab → UOB One 账户页实时刷新回归通过。SQLite 在线备份完整性为 `ok`、外键错误为 0；v3 JSON 验证 16 个账户、29 个分类、13 个预算、672 笔交易、34 个快照、7 个模板和 6 条周期规则。ARM64 Debug APK 核对包名 `com.financecompass.app.debug`、标签 `Finance Compass Debug`、版本 `0.8.0-debug`、versionCode `2026` 和 `arm64-v8a`；APK 与 JSON 的 Drive 副本 SHA-256 均与工程产物一致。
- 限制：手机上既有 Grab → UOB One 异常记录未存在于本地 SQLite，仍需从手机导出的最新 JSON 核对该笔记录的目标账户、状态和日期。

### 现金账户转账双边余额回归

- 行为：新增自动化回归，确认同币种、当月、已发生的现金账户转账会同时扣减转出账户并增加转入账户；本次不改变应用现有行为或用户数据。
- 设计：测试覆盖 Repository 落库与重新加载、Riverpod mutation 发布最新快照，以及新版交易表单实际选择转入账户并保存 `toAccountId` 的完整路径。
- 安全与运维：无数据库 schema、资料迁移、权限、网络或构建产物变化；未读取或改写手机端账本。
- 文档：更新测试质量说明和变更记录。
- 验证：`cash_transfer_balance_test.dart` 4 项通过；样本从现金账户 A 的 MYR 1,000 转出 MYR 250 至现金账户 B 后，两边余额分别为 MYR 750 与 MYR 350，重新加载、provider 快照及账户总览结果一致。
- 限制：标准测试路径无法复现“转入账户不变”；手机端仍需核对该笔交易是否为 `planned`、是否使用未来月份，以及安装包是否包含当前源码。

## 2026-07-19

### 外部 AI 财务分析提示词 v3

- 行为：跳转外部 AI 时分享的新提示词会要求分别分析消费发生、现金收付和信用负债；信用卡消费归入刷卡月份，信用卡还款只影响付款月份现金流，不再重复算消费。未来已确定和预计交易分列，未来 EPF/投资调整不会提前进入当前资产。
- 设计：提示词版本升级为 `finance_compass_three_lenses_v3`，兼容含派生字段的分析摘要 JSON 和用户手动上传的完整备份 JSON。新增截止时间、交易日期、转账两端、负数、币种、周期去重、预算与现金流来源优先级契约，并规定六段输出结构。
- 安全与运维：应用仍只分享提示词，不会自动上传 JSON；完整备份可能含账户、商户和备注，是否上传继续由用户在外部 AI App 内决定。无数据库 schema 或数据迁移。Debug 构建号升至 25，变更由 Git 独立提交保存。
- 文档：更新模块设计、外部接口、安全运维、测试质量、README 和变更记录。
- 验证：新增提示词单元测试，覆盖三口径、信用卡还款、投资调整、未来已确定、预计分列、完整备份兼容、MYR 货币和六个月范围。全量测试 65 项通过、2 项按设计跳过；静态分析无编译错误并保留 104 项既有 lint。SQLite 在线备份完整性为 `ok`、外键错误为 0；恢复 JSON 验证 16 个账户、29 个分类、13 个预算、672 笔交易、34 个快照、7 个模板和 6 条周期规则。ARM64 Debug APK 核对包名、Debug 标签、versionCode `2025` 和 `arm64-v8a`，APK 与 JSON 的 Drive 副本哈希一致。
- 限制：外部模型仍可能不完全遵守提示词；应用无法验证用户在第三方 AI App 中实际上传的文件或返回结果。

## 2026-07-18

### 交易页三种计算口径与方案 2 定版

- 行为：交易页新增“消费发生”“现金收付”“已承诺”三张可点击口径卡；消费发生用于监督当月消费，现金收付用于观察现金账户真实进出，已承诺用于核对当前信用卡与分期义务。账户、类型、类别快速筛选均已接入真实列表，交易明细不会因为切换口径而消失。
- 设计：按 Product Design 方案 2 重构交易页顶部为一宽两窄卡片、页点、范围分段和双指标说明。现金口径同时检查转账两端账户组；信用口径以当前 `ReportGroup.credit` 负余额为基准，并把当月信用交易拆成新增承诺与偿还抵扣。“包含预计”只叠加当月预计信用净变化，不写回真实负债。
- 安全与运维：无数据库 schema、资料迁移、权限或网络变化；Android Debug 构建号升至 24。所有代码更新在 `codex/transaction-basis-cards` 分支以独立 Git 提交保存。
- 文档：更新系统需求、模块设计、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：新增三口径 Widget 回归，样本验证消费发生 -MYR 400、现金收付 -MYR 300、已承诺 MYR 100，并验证包含预计后已承诺为 MYR 150；全量测试 63 项通过、2 项跳过，静态分析无编译错误。390×844 实现截图与方案 2 同屏检查通过。SQLite 在线备份完整性为 `ok`、外键错误为 0；恢复 JSON 验证 16 个账户、29 个分类、13 个预算、672 笔交易、34 个快照、7 个模板和 6 条周期规则。ARM64 Debug APK 核对包名、Debug 标签、versionCode `2024` 和 `arm64-v8a`，APK 与 JSON 的 Drive 副本哈希一致。
- 限制：已承诺的预计增量只使用当前选中月份，不把未来所有月份一次性提前计入；交易列表筛选不会反向改变顶部全月口径卡。

### 交易页“包含预计”统一计算口径

- 行为：交易主页面保留默认“已发生”，新增真正的“包含预计”口径；切换后列表仍显示已发生交易，并追加预计交易，顶部收入、支出和净现金流同步计入预计金额。进入未来月份时默认使用该合并口径，不再只显示预计而隐藏已确定记录。
- 设计：将 `TransactionsV2Screen` 原有“只看预计”布尔筛选改为“是否包含预计”，同一状态同时驱动列表和 `_totalForType` 汇总，避免界面筛选与顶部数字使用不同口径。
- 安全与运维：无数据库 schema、资料迁移、权限、网络或备份格式变化；只调整本地派生显示和计算。Debug 构建号升至 23，继续使用独立包名 `com.financecompass.app.debug`。
- 文档：更新系统需求、模块设计、测试质量和变更记录。
- 验证：新增 390×844 Widget 回归，验证默认 MYR 100 实际支出不显示 MYR 40 预计；切换后两笔同时可见且汇总为 MYR 140。全量测试 62 项通过、2 项按设计跳过；静态分析无编译错误并保留 104 项既有 lint。ARM64 Debug APK 构建成功，核对包名 `com.financecompass.app.debug`、版本名 `0.8.0-debug`、versionCode `2023` 和架构 `arm64-v8a`；完整 v3 JSON 导出 16 个账户、29 个分类、13 个预算、672 笔交易、34 个资产快照、7 个模板和 6 条周期规则。
- 限制：该切换只控制交易页面当前月份的展示与汇总，不改变交易状态、账户真实余额、预算或信用卡欠款口径。

### 固定 APK 与恢复 JSON 收尾作业

- 行为：每次完成任务后默认导出当前完整 v3 JSON、构建独立 Debug APK，并优先写入本机 Google Drive 同步目录；Windows EXE 默认不上传。
- 设计：新增 `tool/export_release_data_test.dart`，通过 Flutter 测试运行器和应用自身 Repository，从 SQLite 在线备份生成并校验包含账户、分类、预算、交易、投资快照、模板、周期规则与 meta 的恢复 JSON；新增发布与恢复作业文档。
- 安全与运维：默认交付目录为 `G:\我的云端硬盘\Finance Compass APK`，本地同步盘不可用时才使用 Drive 连接器；不创建公开分享，不上传临时 SQLite、银行账单或 EXE，旧 Drive 文件不覆盖、不删除。
- 文档：新增发布与恢复作业，更新文档索引、安全运维和变更记录。
- 验证：恢复 JSON 工具测试通过，导出 v3 文件 371,284 bytes，包含 16 个账户、29 个分类、13 个预算、672 笔交易、34 个投资快照、7 个模板和 6 条周期规则；SQLite 在线快照完整性为 `ok`、外键错误为 0。ARM64 Debug APK 构建成功并确认包名 `com.financecompass.app.debug`、应用名 `Finance Compass Debug`、versionName `0.8.0-debug`、versionCode `2022`。本地同步目录与 Drive 云端回读均确认 JSON 与 APK 大小分别为 371,284 和 84,956,046 bytes，均位于 `Finance Compass APK` 文件夹。
- 限制：Debug APK 使用开发签名，只供测试，不能直接提交 Google Play。

### UOB 历史银行结单快照校准

- 行为：UOB Lazada Credit Card 的 2026 年 3–6 月历史账单改为优先显示银行结单原始金额：MYR 2,364.37、1,995.35、4,352.32、5,346.29。后续还款不再把 6 月账单误显示为 MYR 5,746.30；当前欠款和额度使用继续保持 MYR 1,563.68。
- 设计：新增可选 `statementAmountOverride`，并由 `FinanceRepository.creditCardStatementAmountOverride` 从账户级、按结算日索引的 `app_meta` 读取权威账单快照。只有已核对结单存在时覆盖；缺失或格式错误时回退到交易与还款凭据推算。
- 安全与运维：写入前创建 `manual_before_uob_statement_overrides_20260718_134316.sqlite`。无 schema、权限或网络变更；快照随现有 v3 meta 备份机制迁移，不上传银行 PDF/XLS。
- 文档：更新系统需求、模块设计、数据设计、测试质量和变更记录。
- 验证：SQLite 完整性为 `ok`、外键错误为 0；当前物化欠款仍为 MYR -1,563.68。定向账期测试 14 项通过；全量测试 61 项通过、2 项按设计跳过；静态分析无编译错误并保留 101 项既有 lint。Windows x64 Release build 22 构建并启动成功，原生月份列表及 5 月历史详情均显示权威金额。
- 限制：旧账本仍缺少部分商户级历史明细；快照只校准原始账单总额和月份选择器，不伪造交易，也不改变交易明细列表。

### UOB 已使用额度与下期剩余额度对账

- 行为：UOB Lazada Credit Card 的当前欠款和额度使用已与银行 `Amount Used` MYR 1,563.68 对齐；本期账单已还清后，“下期已使用额度”会扣除确实抵扣到未出账消费的超额还款，不再显示未扣还款的毛消费。
- 设计：`calculateCreditCardBilling` 继续以下一完整账期的实际/已结算流水作为承诺上限，并用截至今天的实际欠款推导超额抵扣；只有明确转入信用卡的还款能够触发扣减，避免旧导入资料因余额不完整而把 PayLater 原始账单压低。删除银行明细不存在的 7 月 MYR 300 第 7 期 BTIPP；银行账单和交易表证明旧账本期初少记 MYR 984.49，因此校正 `initial_balance`、重建 `current_balance`，并在 `app_meta` 保存完整对账依据。
- 安全与运维：写入前创建 `manual_before_uob_amount_used_reconcile_20260718_131201.sqlite`；无 schema、权限、网络或导入导出格式变更。Windows 对照构建号升至 21；原始银行资料只用于本地核对，未上传外部服务。
- 文档：更新系统需求、模块设计、数据设计、测试质量和变更记录。
- 验证：`5,346.29 + 3,371.32 - 7,153.93 = 1,563.68`；修复后物化余额与从期初余额及全部实际流水重算的余额均为 MYR -1,563.68，SQLite 完整性为 `ok` 且外键错误为 0。`credit_card_billing_test.dart` 12 项通过；全量测试 61 项通过、2 项按设计跳过，静态分析无编译错误并保留既有 104 项 lint。
- 限制：2026 年 3–5 月旧账本仍缺少部分商户级原始明细，因此本次只用银行连续账单校正期初差额，不伪造无法从来源确认的历史商户交易；银行 PDF/XLS 仍是历史账单最终校对来源。

### Lazada PayLater 已确定分期补全

- 行为：Lazada PayLater 结算日按官方账单校正为每月 9 日、还款日维持每月 25 日。2026 年 7 月账单保留四个可核对项目：LiberNovo MYR 180.88、ARENCIA MYR 7.86、24HR SHIP MYR 7.17，以及 361 Flame MYR 38.34 与同额全额退款，净账单为 MYR 195.91。
- 设计：LiberNovo 补齐为 12 期，2026 年 6 月第 1/12 期保持原记录，7 月至 2027 年 5 月依次记录第 2/12–12/12 期；两个 6 期小额分期按每月 9 日账单结算日归期。所有 Lazada PayLater 分期均标记为 `actual`，退款以同账户负支出保留审计轨迹。
- 安全与运维：修改前创建 SQLite 完整备份；通过实际交易重算物化余额，不直接硬改欠款口径。当前欠款由 MYR 783.70 校正为 MYR 2,049.86，等于 2026 年 7 月至 2027 年 5 月已确定账单合计。无 schema、权限、网络或导入导出格式变更，未上传 Google Drive。
- 文档：更新数据设计、测试质量和变更记录。
- 验证：7–9 月账单各为 MYR 195.91，10 月为 MYR 195.97，2026 年 11 月至 2027 年 5 月各为 MYR 180.88；所有月份逐期匹配，账户不存在 `planned` Lazada 交易，SQLite 完整性为 `ok` 且外键错误为 0。
- 限制：截图展示的是商品原购买日期，而应用账单归属使用实际结算日；因此记录说明保留商品和期数，交易日期按每月 9 日结算，以确保账单月份准确。

### Shopee PayLater 原始账单与 UOB 还款对账

- 行为：账单月份现在始终显示该期原始账单额，还款后不会变成零；每月 1 日结算的账单按结算日前一天命名，因此 8 月 1 日结算显示为 7 月账单。Shopee PayLater 的 7/8/9 月已确定账单分别为 MYR 313.29、313.31、243.47，对应 8/10、9/10、10/10 还款。
- 设计：新增 `CreditCardBillingPeriod.billingMonthDate` 和 `calculateCreditCardOriginalStatementAmount`。正常资料按单一账期来源卡流水计算；旧导入资料缺少消费明细时，以结算日至还款日的明确转入还款作为原始账单额下限。下一期已使用额度不再读取累计账户余额。
- 安全与运维：每次数据校正前均建立本地 SQLite 完整备份；3–6 月四笔账单还款统一规范为 UOB Credit Card 转账到 Shopee PayLater，UOB 表中 MYR 238.38 的 6 月账单还款按银行交易日校正为 7 月 1 日。3 月缺失的 MYR 184.52 和 4 月缺失的 MYR 161.33 以明确标注的 Shopee 历史账单明细补差写入，使当前欠款由 MYR 524.22 校正为 MYR 870.07；2 月及更早记录保持不变。无 schema、权限、网络或备份格式变更；构建号升至 20，未上传 Google Drive。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、内部接口、安全运维、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：领域回归覆盖已还款月份保留原始账单、每月 1 日结算的月份命名，以及 7 月三笔 MYR 69.85、161.33、82.11 合计 MYR 313.29；数据逐期核对得到 3–9 月 MYR 184.52、212.32、203.43、238.38、313.29、313.31、243.47，当前欠款与未来三期合计均为 MYR 870.07。全量测试 59 项通过、2 项按设计跳过，静态分析无编译错误，Android ARM64 Debug 与 Windows x64 Release 均构建成功。
- 限制：3 月和 4 月缺失的原始商户级明细无法从现有资料恢复，因此补差分别记在账单月份末日并明确标注为“历史明细补差”；银行和 Shopee 原始账单仍是最终校对来源。

### 未来已确定账单与结算日余额核对

- 行为：信用账户可继续向未来浏览由 `actual`/`settled` 记录形成的已确定账单；每月金额和还款日随真实账期切换，未来 `planned` 不进入。账单金额改为结算日结束时的账户待还余额，因而会正确纳入期初欠款、消费、信用卡转出、还款、退款和调整。
- 设计：`availableCreditCardBillingPeriods` 扩展为未来已确定、本期和历史三段；新增 `FinanceRepository.creditCardStatementBalance` 读取结算日余额。账期流水合计与最终待还余额明确分离，详情和账户摘要均传入下一结算日余额。
- 安全与运维：无 schema、权限、网络、备份格式或历史数据改写；仅调整本地派生读取。构建号升至 19，Debug 包继续使用 `com.financecompass.app.debug` 并与正式版数据隔离；按用户要求未上传 Google Drive。
- 文档：更新 README、系统需求、模块设计、数据设计、内部接口、安全运维、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：Shopee 回归覆盖 2026 年 7/8/9 月 `313.29`、`313.31`、`243.47` 及对应 8/10、9/10、10/10 还款日；UOB 样本核对消费 MYR 3,371.32、还款及退款 MYR 7,153.93，证明毛消费合计不能替代截止日待还余额。最终全量测试与构建结果见测试质量文档。
- 限制：银行表格未提供账单期初余额或最终 Statement Balance 时，只能核对期间流水净变动；最终待还金额仍依赖应用内导入完整期初余额及交易。

### 编辑页确认删除与有符号交易金额

- 行为：新版交易编辑页和旧高级编辑表单均新增删除入口，点击后先确认，取消时留在编辑页，确认后删除并立即刷新交易、信用卡明细和账户余额。交易金额及跨币种转入金额现在允许有限的正数、零和负数；负数在列表中按实际代数方向显示，不出现重复负号。
- 设计：`TransactionFormResult` 新增互斥的 `deletedTransactionId` 返回动作；交易主列表、高级列表和信用卡详情统一交给 `TransactionMutations.deleteTransaction` 执行现有余额逆转。表单改用带符号小数键盘，只拒绝非数字、`NaN` 与无穷；数据库 schema 与加减规则保持不变。
- 安全与运维：删除仍不可撤销且必须二次确认；无 schema、权限、网络、备份格式或历史数据迁移。构建号升至 18，Android Debug 应用 ID 继续为 `com.financecompass.app.debug`，与正式版数据隔离；按用户要求未上传 Google Drive。
- 文档：更新 README、系统需求、模块设计、数据设计、内部接口、安全运维、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：完整测试 55 项通过、2 项按设计跳过；新增编辑删除取消/确认、零与负金额保存、负支出/负转账余额方向及删除恢复测试。静态分析无编译 error，维持项目既有 104 项 lint。Android ARM64 Debug 与 Windows x64 Release 构建成功；`aapt` 核对 Debug 包名 `com.financecompass.app.debug`、版本名 `0.8.0-debug` 和 versionCode `18`。
- 限制：负金额表示对所选交易类型方向的代数冲销，不会自动改写交易类型；用户若要保留明确的退款/冲销语义，仍需在商户或说明中标注。

### 信用卡历史账单月份切换

- 行为：信用卡详情“查看账单”现在打开历史账单月份列表，显示每期账单周期、还款日和账单金额；选择后主金额、时间线和交易明细切换到对应账期，并可返回本期。实时额度使用不随历史选择改变。
- 设计：新增指定结算月份的账期重建、可回溯账期枚举和单期账单金额计算；账期列表从本期向前覆盖至最早相关实际交易，最多 120 期。历史月份仍使用完整年月日和账户级结算日，不读取旧单笔结算日期或预计交易。
- 安全与运维：无 schema、权限、网络、备份格式或历史数据改写；历史账单为本地只读派生视图。构建号升至 17，Debug 包继续与正式版隔离。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、内部接口、安全运维、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：完整测试 50 项通过、2 项按设计跳过；领域测试覆盖 25 日结算/14 日还款的跨月归属，390×844 Widget 测试覆盖打开月份列表、选择往期及明细隔离。静态分析无编译 error，保留既有 104 项 lint；Android ARM64 Debug 与 Windows x64 Release 构建成功，`aapt` 核对 Debug versionCode `2017`。
- 限制：账单历史由现有交易实时推导，不保存银行原始账单快照；若历史交易已删除或修改，对应往期账单也会随之重算。

### 信用卡承诺负债与周期交易状态统一

- 行为：信用卡“当前欠款”、信用负债汇总和额度使用现在包含所有已发生/已结算记录，包括未来日期但已经锁定额度的分期；所有预计记录均不计入。信用卡本期账单、未出账和还款状态仍严格截止今天。新增交易批量生成和周期规则生成的所有月份统一继承用户选择的“已发生”或“预计”状态。
- 设计：新增 `creditCardCommittedOutstandingBalance` 专用查询，并在无显式截止日期的信用卡汇总及额度组件使用物化实际余额；带截止日期的账单和历史查询保持原接口。移除表单生成器、Repository、`TransactionService`、规则创建和规则编辑中把未来月份或预计规则强制改写状态的逻辑。
- 安全与运维：无数据库 schema、权限、网络、备份格式或历史数据改写；只调整读取和新生成记录的状态契约。构建号升至 16，Android Debug 身份保持 `com.financecompass.app.debug`，与正式版数据隔离；按用户要求未上传 Google Drive。
- 文档：更新 README、系统需求、架构、模块设计、数据设计、内部接口、安全运维、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：完整测试 48 项通过、2 项按设计跳过；静态分析无编译 error，保留项目既有 104 项 lint info/warning；Android ARM64 Debug 与 Windows x64 Release 构建成功，`aapt` 核对 Debug 包名、标签、版本名和 versionCode `2016`。
- 限制：未来“已发生”会立即占用信用额度，但不会提前进入本期账单或触发还款逾期；若用户只想表达尚未确认的未来支出，应选择“预计”。

## 2026-07-17

### 交易三点菜单与可选周期生成恢复

- 行为：新版交易行继续支持点击整行直接编辑，并在金额右侧恢复旧版三点菜单：编辑、复用新增、保存模板、保存周期和删除。新增交易及周期计划可直接选择生成未来 1–12 个月，不再固定三个月。
- 设计：菜单复用 `FinanceActionMenuButton`，五项分别接入编辑器、复制草稿、模板 mutation、周期规则 mutation 和确认删除。`TransactionComposerPage` 批量生成时首月保持表单状态，之后月份标记为预计；创建周期规则时禁用表单批量生成，避免未使用的重复草稿。
- 安全与运维：无数据库 schema、权限、网络或备份格式变化；删除仍要求二次确认。构建号升至 15，Android Debug 身份继续为 `com.financecompass.app.debug`，不会覆盖正式版。
- 文档：更新系统需求、模块设计、内部接口、UI 基线、测试质量、视觉 QA 和变更记录。
- 验证：完整测试 44 项通过、2 项按设计跳过；静态分析无编译 error，保留项目既有的 104 项 lint info/warning；390×844 菜单实现截图已与旧版截图合成同屏比较；Android ARM64 Debug 与 Windows x64 Release 构建成功，并核对 Debug 包名、标签和版本号。
- 限制：Widget 截图运行时缺少 CJK 和 Material icon 字体，测试图中文字及图标显示为方框；实体安装包使用正常系统字体和图标。

### 交易长按多选与原子删除

- 行为：交易主列表支持长按进入选择模式、点击追加或取消选择、全选当前可见结果，并在二次确认后删除一笔或多笔交易；删除成功后列表、现金流与账户余额立即刷新。
- 设计：新增数据库、Repository 和 mutation 三层批量删除契约；数据库在单一事务中先恢复所有来源/目标账户余额再删除记录，任一所选 ID 失效则整批回滚。交易页改为监听 `financeRepositoryProvider` 的最新快照。
- 安全与运维：无 schema、权限、网络或备份格式变化；删除不可撤销且只会在用户明确确认后执行。Debug 构建号升至 14，正式版应用 ID 不变。
- 文档：更新系统需求、模块设计、数据设计、内部接口、测试质量和变更记录。
- 验证：完整测试 42 项通过、2 项按设计跳过；新增长按多选实时删除 widget 回归，以及失效 ID 导致整批回滚的数据库回归。静态分析无编译 error，保留 101 项既有 lint info/warning。
- 限制：删除已由周期规则生成的交易不会删除周期规则本身；主列表支持多选删除，搜索结果仍以点击编辑为主。

### 信用卡转出纳入账单

- 行为：信用卡作为转出账户时，转账按发生日期进入该卡本期或未出账账单，并在账单明细显示目标账户；信用卡作为转入账户时仍按还款处理。信用卡 A 转至信用卡 B 不会遗漏 A 的负债，也不会在 B 重复计算消费。
- 设计：账单金额沿用既有方向计算，补齐信用卡详情对 `transfer` 来源记录的筛选、文案、图标和编辑入口；新增双信用卡方向回归。
- 安全与运维：无 schema、权限、备份格式或历史数据改写。
- 文档：更新系统需求、数据设计、模块设计、测试质量和变更记录。
- 验证：完整测试 40 项通过、2 项按设计跳过；信用卡 A→B 的转账在 A 计为账单、在 B 计为还款。静态分析无编译 error，保留 101 项既有 lint info/warning。
- 限制：银行可能对余额转移收取额外手续费；只有用户另行记录的手续费交易才会进入账单。

### 信用卡状态严谨化与投资市值入口恢复

- 行为：信用卡本期已还清后显示“本期已还清”；若仍有未出账消费，主金额改为“下期已使用额度”，不再因为还款日已过而误报逾期。待还款、今日到期、逾期未还、尚未出账、无欠款和账期待设置分别显示对应状态。投资/退休账户详情新增“录入/更新当前市值”按钮。
- 设计：新增 `CreditCardDisplayState`，状态判断优先使用本期剩余应还金额，再结合账期活动和还款日期。市值按钮打开锁定当前账户的资产快照表单，投入/取出仍由交易计算；同时修复窄屏长账户名称导致的下拉框溢出。
- 安全与运维：无数据库 schema、权限、网络或备份格式变化；新增市值仍通过现有资产快照 mutation 写入，不重写历史交易。
- 文档：更新系统需求、模块设计、测试质量和变更记录。
- 验证：完整测试 39 项通过、2 项按设计跳过；新增信用卡已还清/尚未出账/今日到期/逾期/无欠款状态测试，以及 390×844 投资市值入口与窄屏布局测试。静态分析无编译 error，保留 101 项既有 lint info/warning。
- 限制：是否“本期已还清”由当前账期存在已出账消费且剩余应还为零推导；应用尚未保存银行账单原始结清标志。

### 实际、预计与默认截止月口径统一

- 行为：无时间范围的账户、净资产、贷款和投资/退休汇总默认截止当前月；未来月份的 EPF 增值调整不会提前进入当前显示。信用卡账单截止今天。显式预测仍包含范围内的实际与预计交易。
- 设计：账户列表不再直接读取物化 `current_balance`；投资流入默认补上当前月截止；信用卡计算新增截止余额并排除今天之后的交易；现金流预测从截至今天的余额开始，避免本月未来记录重复累计。
- 安全与运维：无 schema、权限或外部接口变化；不改写用户交易状态或金额，只调整读取与计算边界。
- 文档：更新系统需求、数据设计、模块设计、内部接口、测试质量和变更记录。
- 验证：完整测试 36 项通过、2 项按设计跳过；新增 EPF 未来实际/预计、信用卡未来交易和预测单次累计回归。静态分析无编译 error，保留 102 项既有 lint info/warning。
- 限制：物化 `current_balance` 仍用于事务写入和回滚，业务展示必须继续通过带截止日期的 Repository 查询。

### 信用卡旧结算日期归一化

- 行为：信用卡消费只按实际发生日期和账户级结算日归入账期；旧版每笔交易的结算日期不再影响本期账单、未出账和月度统计。旧交易表单在涉及信用卡时不再显示单笔结算日期。
- 设计：启动时通过一次性标记 `credit_card_account_billing_dates_v1` 将涉及信用卡的旧交易 `transaction_date` 归一为 `record_date`；v1/v2 JSON 导入执行相同规则。新导出升级为 v3 并声明 `transaction_date_semantics=occurrence_date`，再次导入时保留用户后来修改的发生日期。非信用卡交易仍保留原有双日期兼容行为。
- 安全与运维：无 schema、金额、余额、账户或权限变更；迁移只修改信用卡关联交易的日期字段，重复启动不会再次处理。导入前恢复点流程保持不变。Android 构建号升至 10，以触发测试设备上的 Debug 更新安装。
- 文档：更新系统需求、数据设计、接口、测试质量和变更记录。
- 验证：完整测试 33 项通过、2 项按设计跳过；新增数据库升级与旧 JSON 导入回归，验证信用卡日期被归一、现金交易日期不变、v3 已编辑日期往返保留，信用卡账期测试继续通过。静态分析无编译 error。
- 限制：旧版单笔结算日期不会另存为历史审计字段；更新前如需保留该字段，应先导出旧版 JSON 作为档案。

### 交易编辑、信用卡账期与预测范围修复

- 行为：新版交易列表和搜索结果可点击编辑；信用卡本期/未出账明细可查看并修改原交易，记录还款统一使用新版交易编辑器。交易页允许进入未来月份并自动显示预计记录；总览预测可选择未来 7、30、60、90 天。
- 设计：新增完整年月账期模型 `CreditCardBillingPeriod`，按上期结算次日至本期结算日区分本期账单，按本期结算次日至下期结算日区分未出账；新增精确日期窗口现金流查询。编辑交易保留原 ID 和录入时间。
- 安全与运维：无数据库 schema、备份格式、权限或网络接口变更；所有查询和编辑继续使用本地 Repository/mutation 流程。Android 构建号升至 9，确保测试设备把修复包识别为更新版本。
- 文档：更新系统需求、数据设计、模块设计、内部接口、UI 基线、测试质量、视觉 QA 与变更记录。
- 验证：32 项自动测试通过，2 项按设计跳过；覆盖跨月/月末账期、精确预测窗口、未来月份交易、编辑 ID 保留和预测范围切换。静态分析无编译 error。
- 限制：总览预测只使用已经记录的未来交易和信用卡还款提醒，不会自动猜测尚未建立的收入或支出；实体 Android 的返回键、日期选择器和长列表触控仍需 Debug 包复验。

### 预算构成与主题拖动预览校准

- 行为：预算顶部恢复定版的五分类构成，不再以醒目的“其他”合并大量分类；实际与预计占用分别显示为实色和斜纹。外观页现在可左右拖动 12 款主题卡片，并可切换总览/交易预览，只有点击“设为当前主题”才实际应用。
- 设计：预算占比明确采用分类基础预算除以当月已分配预算，并保留未标名余量区段；新增 `FinanceThemeTokens`，使共享背景、卡片、图标和分段控件随预览调色板变化。
- 安全与运维：未改变数据库 schema、备份格式、导入导出或权限；主题仍仅保存为本地偏好。
- 文档：更新架构、模块设计、UI 参考、测试质量、追踪关系、视觉 QA 和变更记录。
- 验证：在 390×844 视口生成预算与外观实现截图，并与定版参考合成同屏比较；新增主题拖动、预览不自动应用和预览内容切换的 widget 测试。完整测试 26 项通过、2 项按设计跳过；ARM64 Debug APK 构建成功，并核对包名 `com.financecompass.app.debug`、应用名“Finance Compass Debug”和开发签名。
- 限制：Flutter widget 截图运行时缺少中文字体，自动截图中的中文字形显示为方框；Android 使用系统 CJK 字体，不受此测试环境限制。实体 Android 触控和系统栏间距仍需通过本次 Debug 包复验。

### 新 UI 真实功能接线与资料导入修复

- 行为：设置页现在可选择 JSON、预览数量、确认后完整导入；完整备份、AI 摘要 JSON 和未来计划 CSV 可通过系统保存面板导出。预算、快速模板、周期规则、信用卡明细、报表入口和分类管理改为读取及写入真实账本，空数据不再显示参考图示例金额。
- 设计：页面写操作统一经 repository/mutation provider 刷新状态；模板支持排序、编辑、试用和删除，周期规则支持启停、编辑、删除及主动生成未来计划；报表详情复用既有真实计算页面。
- 安全与运维：导入为事务式完整替换，执行前自动保存私有恢复点；外部 AI 只在用户主动分享摘要时离开应用。Google 登录、系统通知调度和附件保存继续明确标为计划中。
- 文档：更新接口、模块、数据、安全运维、测试、追踪和变更记录。
- 验证：新增 JSON v2 导出—预览—导入往返测试；`flutter test` 25 项通过、外部 AI 网关 1 项按设计跳过；`flutter analyze` 无编译 error。
- 限制：导入暂不支持记录级合并；Google 登录/同步、系统级通知、交易附件、贷款摊销和银行品牌图标尚未实现。

### Android Debug 版独立安装身份

- 行为：Debug 版显示为“Finance Compass Debug”，可以与正式版同时安装，不会覆盖正式版。
- 设计：Gradle `debug` build type 使用 `applicationIdSuffix = ".debug"` 和 `versionNameSuffix = "-debug"`；Manifest 通过构建变量选择应用名称。
- 安全与运维：Debug 应用 ID 为 `com.financecompass.app.debug`，正式版保持 `com.financecompass.app`；两者使用独立 Android 沙盒和本地数据库。Debug 包仍使用开发签名，仅限测试。
- 文档：更新 README、架构、安全运维、测试和变更记录。
- 验证：执行 ARM64 分包 Debug 构建，并检查 APK Manifest 的包名、版本名和应用标签。
- 限制：Debug 与正式版本地数据不会自动共享；需要通过应用内备份、导入或恢复迁移测试资料。

## 2026-07-16

### v0.8.0 全新 UI 与无损资料迁移

- 行为：六个主页面采用深海主题；交易页使用右下角同尺寸闪电和加号；新增信用卡额度、结算日、还款日、本期账单和未出账；加入基础贷款账户类型。
- 设计：新增 Compass 共享组件和 v2 页面；旧详细报表/高级设置继续保留，避免功能回退；设置主界面移除隐私与诊断入口。
- 数据：schema 由 v6 升级到 v7；分类增加样式字段；模板和周期规则迁入独立表并暂时双写旧 JSON；完整备份升级为 v2。
- 安全与运维：升级前生成 SQLite 与逐表 JSON 恢复点；升级后执行完整性和外键检查；Google 登录仍为计划中。
- 文档：建立系统需求、架构、模块、数据、接口、安全运维、测试、追踪和变更记录文档。
- 验证：`flutter test` 全部通过（24 项通过，AI 本地网关用例在服务未启动时跳过 1 项）；Windows debug build 成功；Android 发布构建仍需在 Play Store 发布阶段复验。
- 限制：Android 当前构建仍使用 Kotlin Gradle Plugin；Flutter 已提示未来版本需要迁移到 Built-in Kotlin，正式升级 Flutter 前需同步检查 `file_picker`、`file_saver` 与 `share_plus` 的兼容版本。
- 限制：Google 登录/同步、贷款摊销、系统通知调度和银行品牌图标尚未实现。

### 29 张确认截图定稿 UI 校准

- 行为：交易主页面改用月份现金流、已发生/即将发生、类型筛选与紧凑分组列表；旧完整筛选仍可从高级筛选进入。
- 设计：以 `artifacts/ui-reference/` 中 29 张截图及预算补充图作为唯一基线，重做六个主页面、信用卡、交易自动化、预算、报表详情和设置详情；账户、预算、报表与设置采用高密度列表层级。
- 安全与运维：仅修改 Flutter 展示层和导航组合，不改数据库 schema、财务计算或备份格式。
- 文档：新增 `UI_REFERENCE.md`，更新需求、模块、数据、测试、追踪与 `design-qa.md`。
- 验证：390 像素宽原生 Windows 逐页检查；修复总览、预算构成和信用卡详情的实际 RenderFlex 溢出；`flutter test` 24 项通过、AI 本地网关用例跳过 1 项；Windows debug 构建成功。`flutter analyze` 无 error，仍有项目既有的 info 与 4 个未使用声明/变量 warning。
- 兼容性：真实本地金额和账户名继续显示，参考图示例数据不会覆盖账本。旧信用卡空字段仅在编辑页显示建议默认值，保存前不写入。
- 限制：Google 登录/同步、贷款摊销、系统通知调度和银行品牌图标尚未实现；Android release 与实体设备视觉回归仍待 Play Store 发布阶段执行。
