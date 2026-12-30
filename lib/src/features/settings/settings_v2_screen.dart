import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/app_version.dart';
import '../../core/data/finance_repository.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/sync/sync_database_stub.dart'
    if (dart.library.js_interop) '../../core/sync/sync_database_web.dart';
import '../../core/theme/finance_theme.dart';
import '../shared/compass_ui.dart';
import 'settings_screen.dart';
import 'settings_reference_pages.dart';

const _financeVersionDisplay =
    kIsWeb ? '$appVersion · $webReleaseLabel' : appVersion;

class SettingsV2Screen extends StatelessWidget {
  const SettingsV2Screen({
    super.key,
    required this.repository,
    required this.settingsController,
    this.syncing = false,
    this.syncSettings,
  });

  final FinanceRepository repository;
  final AppSettingsController settingsController;
  final bool syncing;
  final Widget? syncSettings;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) => _buildPage(
            context,
            wide: constraints.maxWidth >= compassDesktopMinWidth,
          ),
        ),
      );

  Widget _buildPage(BuildContext context, {required bool wide}) {
    CompassSettingsRow setting({
      required IconData icon,
      required String title,
      String? subtitle,
      String? value,
    }) =>
        CompassSettingsRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          value: wide ? null : value,
          trailing: wide && value != null
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 128),
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              : null,
          onTap: () => _openAdvanced(context, title),
        );

    void openSearch() => showSearch<void>(
          context: context,
          delegate: _SettingsSearchDelegate(
            onOpen: (title) => _openAdvanced(context, title),
          ),
        );

    final search = SizedBox(
      height: 44,
      child: wide
          ? OutlinedButton(
              onPressed: openSearch,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.search_rounded, size: 20),
                  SizedBox(width: 10),
                  Text('搜索设置'),
                ],
              ),
            )
          : CompassCard(
              radius: compassControlRadius,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                decoration: const InputDecoration(
                  filled: false,
                  fillColor: Colors.transparent,
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                  hintText: '搜索设置',
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 11),
                ),
                readOnly: true,
                onTap: openSearch,
              ),
            ),
    );
    final about = IconButton(
      tooltip: '版本信息',
      onPressed: () => _openAbout(context),
      icon: const Icon(Icons.help_outline_rounded),
    );
    final profile = _LocalProfileRow(
      syncing: syncing,
      onTap: () => _openAdvanced(context, '个人账户'),
    );
    final version = CompassSettingsRow(
      icon: Icons.info_outline_rounded,
      title: '版本信息',
      subtitle: _financeVersionDisplay,
      onTap: () => _openAbout(context),
    );
    final sections = [
      _SettingsSection(
        title: '管理我的财务',
        rows: [
          setting(
            icon: Icons.currency_exchange_rounded,
            title: '货币、汇率与显示',
            value: repository.baseCurrency,
          ),
          setting(
            icon: Icons.sell_outlined,
            title: '类别、模板与周期规则',
          ),
        ],
      ),
      _SettingsSection(
        title: '数据与设备',
        rows: [
          setting(
            icon: Icons.cloud_upload_outlined,
            title: '备份、恢复与迁移',
            value: '本地 JSON',
          ),
          setting(
            icon: Icons.file_present_outlined,
            title: '导入与导出',
            value: 'JSON / CSV',
          ),
        ],
      ),
      _SettingsSection(
        title: '个性化',
        rows: [
          setting(
            icon: Icons.palette_outlined,
            title: '外观与主题',
            value: settingsController.themeStyle.label,
          ),
          setting(
            icon: Icons.notifications_none_rounded,
            title: '通知与提醒',
            value: repository.metaValues['notifications_enabled'] == 'false'
                ? '已关闭'
                : '应用内已开启',
          ),
        ],
      ),
      _SettingsSection(
        title: '智能与高级',
        rows: [
          setting(
            icon: Icons.trending_up_rounded,
            title: '智能分析与网关',
            subtitle: repository.aiGatewayUrl.isEmpty
                ? null
                : repository.aiGatewayUrl,
          ),
        ],
      ),
    ];

    if (wide) {
      return ListView(
        padding: compassScrollPadding(context, compassDesktopPagePadding),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CompassPageHeader(title: '设置', actions: [about]),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 288,
                        child: CompassCard(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              profile,
                              if (syncSettings case final actions?) ...[
                                const Divider(height: 1),
                                actions,
                              ],
                              const Divider(height: 1),
                              version,
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            search,
                            for (final section in sections) ...[
                              const SizedBox(height: 12),
                              section.desktopCard(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: compassScrollPadding(context, compassPagePadding),
      children: [
        CompassPageHeader(title: '设置', actions: [about]),
        const SizedBox(height: 14),
        search,
        const SizedBox(height: 14),
        CompassCard(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              profile,
              compassHairline,
              version,
              if (syncSettings case final actions?) ...[
                compassHairline,
                actions,
              ],
            ],
          ),
        ),
        for (final section in sections) ...[
          const SizedBox(height: 12),
          section.desktopCard(),
        ],
        const SizedBox(height: 84),
      ],
    );
  }

  void _openAbout(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => FinanceCompassAboutPage(syncing: syncing),
      ),
    );
  }

  void _openAdvanced(BuildContext context, String title) {
    if (title == '版本信息') {
      _openAbout(context);
      return;
    }
    final Widget page = switch (title) {
      '个人账户' => AccountSyncPage(repository: repository),
      '货币、汇率与显示' => CurrencyDisplayPage(
          repository: repository,
          settingsController: settingsController,
        ),
      '类别、模板与周期规则' => FinanceRulesCenterPage(repository: repository),
      '备份、恢复与迁移' => BackupRestorePage(repository: repository),
      '导入与导出' => ImportExportPage(repository: repository),
      '外观与主题' => AppearancePage(
          settingsController: settingsController,
          baseCurrency: repository.baseCurrency,
        ),
      '通知与提醒' => NotificationsPage(repository: repository),
      '智能分析与网关' => AiGatewayPage(repository: repository),
      _ => Scaffold(
          backgroundColor: Colors.transparent,
          body: CompassBackground(
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: CompassPageHeader(
                      leading: const CompassBackButton(),
                      title: title,
                    ),
                  ),
                  Expanded(
                    child: SettingsScreen(
                      repository: repository,
                      settingsController: settingsController,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    };
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => page,
      ),
    );
  }
}

class FinanceCompassAboutPage extends StatefulWidget {
  const FinanceCompassAboutPage({
    super.key,
    this.syncing = false,
    @visibleForTesting this.onCheckForUpdate,
    @visibleForTesting this.onApplyUpdate,
    @visibleForTesting this.onReloadPage,
  });

  final bool syncing;
  final Future<PwaUpdateCheckStatus> Function()? onCheckForUpdate;
  final Future<void> Function()? onApplyUpdate;
  final VoidCallback? onReloadPage;

  @override
  State<FinanceCompassAboutPage> createState() =>
      _FinanceCompassAboutPageState();
}

class _FinanceCompassAboutPageState extends State<FinanceCompassAboutPage> {
  bool _checking = false;
  bool _applying = false;
  PwaUpdateCheckStatus? _checkStatus;
  String? _statusMessage;

  Future<void> _checkForUpdate() async {
    if (_checking || _applying) return;
    setState(() {
      _checking = true;
      _statusMessage = null;
    });
    try {
      final status = await (widget.onCheckForUpdate ?? checkForPwaUpdate)();
      if (!mounted) return;
      setState(() {
        _checkStatus = status;
        _statusMessage = switch (status) {
          PwaUpdateCheckStatus.ready => '发现新版本并已下载完成，点击「立即更新」即可切换。',
          PwaUpdateCheckStatus.reloadNeeded =>
            '服务器已有新版本，点击「立即刷新加载新版」获取最新版本。',
          PwaUpdateCheckStatus.upToDate => '当前已是最新版本（$_financeVersionDisplay）。',
          PwaUpdateCheckStatus.unsupported =>
            kIsWeb ? '当前浏览器环境不支持离线更新检测，请直接刷新页面。' : '当前为本地安装版本，请通过安装包更新。',
        };
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checkStatus = null;
        _statusMessage = '检查更新失败：$error';
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _applyUpdate() async {
    if (_applying || _checking) return;
    setState(() {
      _applying = true;
      _statusMessage = '正在切换到新版本…';
    });
    try {
      await (widget.onApplyUpdate ?? applyPwaUpdate)();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _applying = false;
        _statusMessage = '切换新版本失败，请刷新页面重试：$error';
      });
    }
  }

  void _reloadPage() {
    (widget.onReloadPage ?? reloadPwaPage)();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusText = _checking
        ? '正在向服务器请求最新版本…'
        : _applying
            ? '正在切换到新版本…'
            : _statusMessage ??
                (kIsWeb ? '手动向服务器请求检查是否有新版本。' : '当前为本地安装版本，请通过安装包更新。');
    final palette = financePaletteOf(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CompassBackground(
        child: SizedBox.expand(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: compassScrollPadding(context, compassPagePadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const CompassPageHeader(
                        leading: CompassBackButton(),
                        title: '关于 Finance Compass',
                        subtitle: '当前版本 $_financeVersionDisplay',
                      ),
                      const SizedBox(height: compassSpace16),
                      CompassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: compassSpace16,
                          vertical: compassSpace8,
                        ),
                        child: Column(
                          children: [
                            if (widget.syncing)
                              ListTile(
                                leading: CompassIconBadge(
                                  icon: Icons.cloud_done_outlined,
                                  color: palette.income,
                                  size: 36,
                                ),
                                title: const Text('自托管账本'),
                                trailing: const CompassHelpButton(
                                  title: '自托管账本',
                                  message:
                                      '已登录设备共享同一账本。退出后可切换到独立的离线本地账本，也可以下载 JSON 备份。',
                                ),
                              )
                            else ...[
                              ListTile(
                                leading: CompassIconBadge(
                                  icon: Icons.shield_outlined,
                                  color: palette.seed,
                                  size: 36,
                                ),
                                title: const Text('本机账本'),
                                trailing: const CompassHelpButton(
                                  title: '本机账本',
                                  message: '财务资料保存在本机。导出或分享由你主动发起。',
                                ),
                              ),
                              compassHairline,
                              ListTile(
                                leading: CompassIconBadge(
                                  icon: Icons.language_outlined,
                                  color: palette.textMuted,
                                  size: 36,
                                ),
                                title: const Text('Web 离线本地模式'),
                                trailing: const CompassHelpButton(
                                  title: 'Web 离线本地模式',
                                  message:
                                      '账本保存在当前浏览器，各设备独立使用。清除网站数据会删除本地账本，请定期导出 JSON。',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: compassSpace16),
                      CompassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CompassIconBadge(
                                  icon: Icons.system_update_alt_rounded,
                                  color: palette.seed,
                                  size: 36,
                                ),
                                const SizedBox(width: compassSpace12),
                                Expanded(
                                  child: Text(
                                    '版本更新',
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: compassSpace12),
                            Text(statusText, style: textTheme.bodyMedium),
                            const SizedBox(height: compassSpace16),
                            if (_checkStatus == PwaUpdateCheckStatus.ready) ...[
                              FilledButton.icon(
                                onPressed: _applying ? null : _applyUpdate,
                                icon: const Icon(Icons.download_done_rounded),
                                label: const Text('立即更新'),
                              ),
                              const SizedBox(height: compassSpace8),
                              OutlinedButton(
                                onPressed: _checking || _applying
                                    ? null
                                    : _checkForUpdate,
                                child: const Text('重新检查'),
                              ),
                            ] else if (_checkStatus ==
                                PwaUpdateCheckStatus.reloadNeeded) ...[
                              FilledButton.icon(
                                onPressed: _reloadPage,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('立即刷新加载新版'),
                              ),
                              const SizedBox(height: compassSpace8),
                              OutlinedButton(
                                onPressed: _checking ? null : _checkForUpdate,
                                child: const Text('重新检查'),
                              ),
                            ] else
                              FilledButton.icon(
                                onPressed: _checking ? null : _checkForUpdate,
                                icon: _checking
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.refresh_rounded),
                                label: Text(_checking ? '正在检查…' : '检查新版本'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: compassSpace12),
                      TextButton(
                        onPressed: () => showLicensePage(
                          context: context,
                          applicationName: 'Finance Compass',
                        ),
                        child: const Text('授权信息'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSearchDelegate extends SearchDelegate<void> {
  _SettingsSearchDelegate({required this.onOpen});
  final ValueChanged<String> onOpen;

  static const entries = [
    '个人账户',
    '货币、汇率与显示',
    '类别、模板与周期规则',
    '备份、恢复与迁移',
    '导入与导出',
    '外观与主题',
    '通知与提醒',
    '智能分析与网关',
    '版本信息',
  ];

  static const _searchAliases = <String, List<String>>{
    '外观与主题': [
      '主题',
      '外观',
      '暗色',
      '深色',
      '夜间',
      '护眼',
      '黑白极简',
      '多巴胺',
      '苹果液态玻璃',
      '矿石液态玻璃',
      '钛金属仪表',
      '暖陶纸感',
      '极简金融',
      '暗夜极简',
      '暗夜液态玻璃',
      '瑞士黑金',
      '翡翠深青',
      '深海铸币',
      '暖夜护眼',
      '暗夜多巴胺',
      'theme',
      'appearance',
      'dark',
      'night',
    ],
  };

  @override
  List<Widget>? buildActions(BuildContext context) => [
        IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
        onPressed: () => close(context, null),
        icon: const Icon(Icons.arrow_back),
      );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final normalized = query.trim().toLowerCase();
    final matches = entries.where((entry) {
      if (normalized.isEmpty || entry.toLowerCase().contains(normalized)) {
        return true;
      }
      final aliases = _searchAliases[entry];
      return aliases != null &&
          aliases.any((alias) => alias.toLowerCase().contains(normalized));
    }).toList();
    return ListView(
      padding: compassPagePadding,
      children: matches
          .map((entry) => ListTile(
                title: Text(entry),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  close(context, null);
                  onOpen(entry);
                },
              ))
          .toList(),
    );
  }
}

class _SettingsSection {
  const _SettingsSection({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  List<Widget> get children => [
        _SettingsGroupTitle(title),
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0) const Divider(height: 1),
          rows[index],
        ],
      ];

  Widget desktopCard() => CompassCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}

class _SettingsGroupTitle extends StatelessWidget {
  const _SettingsGroupTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        title,
        style: TextStyle(
          color: palette.monochrome ? palette.textPrimary : palette.seed,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LocalProfileRow extends StatelessWidget {
  const _LocalProfileRow({required this.onTap, required this.syncing});

  final VoidCallback onTap;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final muted = Theme.of(context).textTheme.bodySmall?.color;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: palette.seed,
              child: Text(
                'L',
                style: TextStyle(color: financeForegroundOn(palette.seed)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(syncing ? '个人账户 · 同步模式' : '个人账户 · 本地模式',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(syncing ? '已登录自托管账本' : '账本保存在当前设备',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: muted, size: 20),
          ],
        ),
      ),
    );
  }
}
