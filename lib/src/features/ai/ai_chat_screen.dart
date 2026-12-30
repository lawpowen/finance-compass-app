import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/finance_repository.dart';
import '../../core/providers/ai_chat_provider.dart';
import '../../core/providers/repository_provider.dart';
import '../../core/theme/finance_theme.dart';
import '../../core/utils/month_key.dart';
import '../shared/compass_ui.dart';
import 'ai_markdown_view.dart';

const _disclaimer = '仅讨论个人理财与消费，基于已同步账本供参考，不构成投资/税务/法律建议';
const _suggestions = [
  ('本月消费与预算', '我这个月花了多少？各项预算还剩多少？'),
  ('未来 30 天还款压力', '未来 30 天有哪些还款到期？现金够用吗？'),
  ('支出超标分类', '哪些分类的支出超过预算？可以怎样调整？'),
  ('净资产与目标进度', '我的净资产是多少？储蓄目标进度如何？'),
];

class AiChatEntryButton extends StatelessWidget {
  const AiChatEntryButton({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'AI 理财助手',
        padding: compact ? EdgeInsets.zero : null,
        constraints:
            compact ? const BoxConstraints.tightFor(width: 38, height: 38) : null,
        icon: Icon(
          Icons.chat_bubble_outline_rounded,
          size: compact ? 20 : 24,
        ),
        onPressed: () {
          final container = ProviderScope.containerOf(context, listen: false);
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => UncontrolledProviderScope(
              container: container,
              child: const AiChatScreen(),
            ),
          ));
        },
      );
}

class AiChatScreen extends ConsumerWidget {
  const AiChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Conversation(
        key: ObjectKey(ref.watch(ledgerSyncSessionProvider)),
      );
}

class _Conversation extends ConsumerStatefulWidget {
  const _Conversation({super.key});

  @override
  ConsumerState<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<_Conversation>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _following = true;
  bool _scrollScheduled = false;
  String? _lastSentQuestion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(aiChatProvider.notifier).onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _followAfterLayout() {
    if (!_following || _scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_following || !_scroll.hasClients) return;
      if (_scroll.position.extentAfter > 0) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _setFollowing(bool value) {
    if (value != _following) setState(() => _following = value);
  }

  bool _observeScroll(ScrollNotification event) {
    if (!_scroll.hasClients || event.depth != 0) return false;
    if (event is UserScrollNotification &&
        event.direction == ScrollDirection.forward) {
      _setFollowing(false);
    } else if (_scroll.position.userScrollDirection ==
            ScrollDirection.reverse &&
        event.metrics.extentAfter <= 8) {
      _setFollowing(true);
    }
    return false;
  }

  bool get _composing {
    final range = _input.value.composing;
    return range.isValid && !range.isCollapsed;
  }

  void _send([String? suggestion]) {
    final chat = ref.read(aiChatProvider);
    if (chat.availability != AiChatAvailability.ready ||
        chat.generating ||
        (suggestion == null && _composing)) {
      return;
    }
    final question = (suggestion ?? _input.text).trim();
    if (question.isEmpty) return;
    _lastSentQuestion = question;
    _setFollowing(true);
    // IME grapheme clusters can contain multiple code points. Keep the draft
    // when the server's code-point limit rejects a visually shorter string.
    if (suggestion == null && question.runes.length <= 1000) _input.clear();
    ref.read(aiChatProvider.notifier).send(question);
  }

  String? _retryableQuestion(AiChatState chat) {
    for (var i = chat.messages.length - 1; i >= 0; i--) {
      if (chat.messages[i].role == AiChatRole.user &&
          chat.messages[i].text.trim().isNotEmpty) {
        return chat.messages[i].text.trim();
      }
    }
    return _lastSentQuestion;
  }

  List<(String, String)> _followUpSuggestions(AiChatState chat) {
    final lastText =
        chat.messages.reversed.take(2).map((m) => m.text).join(' ');
    if (lastText.contains('预算') || lastText.contains('超支')) {
      return const [
        ('排查高消费分类', '请按分类帮我找出本月最可压缩的前 3 项支出。'),
        ('下月预算调整', '结合近期消费习惯，下个月各分类预算应该怎么调整？'),
        ('检查 30 天现金', '未来 30 天有哪些到期还款，现金余额够用吗？'),
      ];
    }
    if (lastText.contains('信用') ||
        lastText.contains('账单') ||
        lastText.contains('还款') ||
        lastText.contains('贷款')) {
      return const [
        ('还款优先级', '请按到期日和金额帮我排一下近期还款优先级。'),
        ('核对本月预算', '目前本月整体消费和各项预算剩余情况怎么样？'),
        ('净资产趋势', '结合当前负债，我的净资产和资产目标进度如何？'),
      ];
    }
    return const [
      ('排查可压缩支出', '结合最近账本，哪些消费可以优先压缩来提高储蓄率？'),
      ('下月还款压力', '未来 30 天有哪些信用卡和贷款到期？现金流安全吗？'),
      ('储蓄目标评估', '按现在的月均结余速度，我的储蓄目标进展如何？'),
    ];
  }

  Future<void> _showHistory() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final notifier = ref.read(aiChatProvider.notifier);
    final palette = financePaletteOf(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      builder: (sheetContext) => UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, __) {
            final chat = ref.watch(aiChatProvider);
            final threads = chat.threads;
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                      child: Row(
                        children: [
                          Text(
                            '历史对话',
                            style: Theme.of(sheetContext).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: '刷新历史对话',
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                            onPressed: notifier.refreshThreads,
                          ),
                          TextButton.icon(
                            onPressed: () {
                              notifier.startNewThread();
                              _setFollowing(true);
                              Navigator.pop(sheetContext);
                            },
                            icon: const Icon(Icons.add_comment_outlined, size: 18),
                            label: const Text('新建对话'),
                          ),
                        ],
                      ),
                    ),
                    compassHairline,
                    if (threads.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 32),
                        child: Text(
                          '暂无历史对话',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.textMuted),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: threads.length,
                          separatorBuilder: (_, __) => compassHairline,
                          itemBuilder: (_, index) {
                            final thread = threads[index];
                            final selected = thread.id == chat.activeThreadId;
                            final dt = DateTime.fromMillisecondsSinceEpoch(
                                thread.updatedAt);
                            final stamp =
                                '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                            final turns = (thread.messageCount / 2).floor();
                            return ListTile(
                              selected: selected,
                              leading: Icon(
                                selected
                                    ? Icons.chat_bubble_rounded
                                    : Icons.chat_bubble_outline_rounded,
                                size: 20,
                                color: selected
                                    ? palette.accent
                                    : palette.textMuted,
                              ),
                              title: Text(
                                thread.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text('$stamp · $turns 轮对话'),
                              onTap: () {
                                notifier.selectThread(thread.id);
                                _setFollowing(true);
                                Navigator.pop(sheetContext);
                              },
                              trailing: IconButton(
                                tooltip: '删除对话',
                                icon: Icon(Icons.delete_outline_rounded,
                                    size: 20, color: palette.textMuted),
                                onPressed: () =>
                                    notifier.deleteThread(thread.id),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空这段对话？'),
        content: const Text('删除当前对话后无法找回。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('清空')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      ref.read(aiChatProvider.notifier).clear();
      _setFollowing(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatProvider);
    if (chat.messages.isNotEmpty) _followAfterLayout();
    final palette = financePaletteOf(context);
    final ready = chat.availability == AiChatAvailability.ready;
    final subtitle = switch (chat.availability) {
      AiChatAvailability.offline => '本地账本',
      AiChatAvailability.checking => '正在连接同步服务…',
      _ when chat.hasPending => '基于已同步账本，当前有待上传记录',
      _ => '基于已同步账本',
    };
    return Scaffold(
      body: CompassBackdropLayer(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: compassSubpageMaxWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: CompassPageHeader(
                        title: 'AI 理财助手',
                        leading: const Tooltip(
                            message: '返回', child: CompassBackButton()),
                        subtitle: subtitle,
                        actions: [
                          const SizedBox(width: compassSpace8),
                          CompassHeaderIconButton(
                            tooltip: '历史对话',
                            icon: Icons.history_rounded,
                            onPressed: ready || chat.threads.isNotEmpty
                                ? _showHistory
                                : null,
                          ),
                          const SizedBox(width: 6),
                          CompassHeaderIconButton(
                            tooltip: '新建对话',
                            icon: Icons.add_comment_outlined,
                            onPressed: ready &&
                                    (chat.messages.isNotEmpty ||
                                        chat.activeThreadId != null)
                                ? () {
                                    ref
                                        .read(aiChatProvider.notifier)
                                        .startNewThread();
                                    _setFollowing(true);
                                  }
                                : null,
                          ),
                          const SizedBox(width: 6),
                          CompassHeaderIconButton(
                            tooltip: '清空对话',
                            icon: Icons.delete_sweep_outlined,
                            onPressed: chat.messages.isEmpty ? null : _clear,
                          ),
                          const SizedBox(width: 2),
                          const SizedBox(
                            width: 36,
                            height: 36,
                            child: CompassHelpButton(
                              title: '账本分析口径',
                              message:
                                  '回答使用服务器上最近一次同步的账本。助手可查询账本及解释计算口径，不能更改账目。对话会按账号保存在服务器中，重启或重新登录后可继续复用并查看历史记录。\n\n$_disclaimer',
                            ),
                          ),
                        ],
                      ),
                    ),
                    compassHairline,
                    Expanded(
                      child: chat.messages.isEmpty
                          ? _emptyState(chat)
                          : Stack(children: [
                              NotificationListener<ScrollMetricsNotification>(
                                onNotification: (_) {
                                  _followAfterLayout();
                                  return false;
                                },
                                child: NotificationListener<ScrollNotification>(
                                  onNotification: _observeScroll,
                                  child: ListView.builder(
                                    key: const Key('ai-chat-messages'),
                                    controller: _scroll,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 16),
                                    itemCount: chat.messages.length,
                                    itemBuilder: (_, index) => _MessageBubble(
                                      message: chat.messages[index],
                                    ),
                                  ),
                                ),
                              ),
                              if (!_following)
                                Positioned(
                                  bottom: 8,
                                  right: 0,
                                  child: FilledButton.tonalIcon(
                                    onPressed: () {
                                      _setFollowing(true);
                                      _followAfterLayout();
                                    },
                                    icon: const Icon(Icons.arrow_downward,
                                        size: 16),
                                    label: const Text('跳至最新'),
                                  ),
                                ),
                            ]),
                    ),
                    if (chat.errorText case final error?
                        when chat.availability !=
                                AiChatAvailability.unavailable ||
                            chat.messages.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                error,
                                style: TextStyle(color: palette.expense),
                              ),
                            ),
                            if (ready &&
                                !chat.generating &&
                                _retryableQuestion(chat) != null)
                              TextButton.icon(
                                key: const Key('ai-retry-last-button'),
                                onPressed: () =>
                                    _send(_retryableQuestion(chat)),
                                icon: const Icon(Icons.refresh_rounded,
                                    size: 16),
                                label: const Text('重试上一问'),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (chat.generating)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Semantics(
                          liveRegion: true,
                          child: Container(
                            key: const Key('ai-generating-status'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: compassSpace12,
                              vertical: compassSpace8,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceAlt.withValues(alpha: .72),
                              borderRadius:
                                  BorderRadius.circular(compassControlRadius),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.auto_awesome_rounded,
                                    size: 15, color: palette.accent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    chat.statusText ?? '正在回答…',
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  '已同步账本分析中',
                                  style: TextStyle(
                                    color: palette.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (ready &&
                        !chat.generating &&
                        chat.messages.isNotEmpty &&
                        chat.messages.last.role == AiChatRole.assistant &&
                        chat.messages.last.refusalReason == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: SingleChildScrollView(
                          key: const Key('ai-followup-chips'),
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final (label, prompt)
                                  in _followUpSuggestions(chat))
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: OutlinedButton(
                                    onPressed: () => _send(prompt),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      minimumSize: const Size(0, 32),
                                      side: BorderSide(color: palette.border),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (ready) _composer(chat.generating),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(_disclaimer,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: palette.textMuted)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState(AiChatState chat) {
    final availability = chat.availability;
    final session = ref.read(ledgerSyncSessionProvider);
    final repository = ref.exists(financeRepositoryProvider)
        ? ref.watch(financeRepositoryProvider).valueOrNull
        : null;
    final needsLogin = session?.authenticationExpired == true ||
        session?.accountMismatch == true;
    final message = switch (availability) {
      AiChatAvailability.offline => '本地账本模式无法使用 AI 理财助手。登录同步账本后可查看服务状态。',
      AiChatAvailability.checking => '正在检查 AI 服务…',
      AiChatAvailability.disabled => '服务器尚未启用 AI 理财助手。请联系管理员配置 AI 服务。',
      AiChatAvailability.unavailable => chat.errorText ?? '暂时无法连接 AI 服务。',
      AiChatAvailability.ready => '可以问我账本里的消费、预算、到期还款和储蓄目标。',
    };
    return Center(
        child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (repository != null && repository.accounts.isNotEmpty) ...[
          _LocalBriefingCard(repository: repository),
          const SizedBox(height: 18),
        ],
        Icon(Icons.chat_bubble_outline_rounded,
            size: 32, color: financePaletteOf(context).accent),
        const SizedBox(height: 12),
        Text(message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
        if (availability == AiChatAvailability.ready) ...[
          const SizedBox(height: 16),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, prompt) in _suggestions)
                  ActionChip(
                      label: Text(label), onPressed: () => _send(prompt)),
              ]),
        ],
        if (availability == AiChatAvailability.unavailable && !needsLogin ||
            availability == AiChatAvailability.disabled)
          TextButton(
              onPressed: ref.read(aiChatProvider.notifier).retryStatus,
              child: const Text('重新检查')),
      ]),
    ));
  }

  Widget _composer(bool generating) {
    return Padding(
      padding: const EdgeInsets.only(top: compassSpace8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: CompassCard(
              radius: compassCompactCardRadius,
              padding: const EdgeInsets.symmetric(
                horizontal: compassSpace12,
                vertical: 2,
              ),
              child: Focus(
                onKeyEvent: (_, event) {
                  final enter = event.logicalKey == LogicalKeyboardKey.enter ||
                      event.logicalKey == LogicalKeyboardKey.numpadEnter;
                  if (!enter ||
                      HardwareKeyboard.instance.isShiftPressed ||
                      _composing ||
                      event is! KeyDownEvent) {
                    return KeyEventResult.ignored;
                  }
                  _send();
                  return KeyEventResult.handled;
                },
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 3,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    filled: false,
                    fillColor: Colors.transparent,
                    hintText: '问问我的账本…',
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: compassSpace8),
          if (generating)
            FilledButton.tonalIcon(
              onPressed: ref.read(aiChatProvider.notifier).stop,
              icon: const Icon(Icons.stop_rounded),
              label: const Text('停止生成'),
            )
          else
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _input,
              builder: (_, value, child) => IconButton.filled(
                tooltip: '发送',
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(compassControlRadius),
                  ),
                ),
                onPressed: value.text.trim().isEmpty || _composing
                    ? null
                    : () => _send(),
                icon: child!,
              ),
              child: const Icon(Icons.arrow_upward_rounded),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assistant = message.role == AiChatRole.assistant;
    if (message.text.isEmpty) return const SizedBox.shrink();
    final refused = message.refusalReason != null;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (refused)
          Icon(Icons.info_outline_rounded, size: 18, color: palette.textMuted),
        if (assistant && !refused)
          AiMarkdownView(data: message.text)
        else
          SelectableText(
            message.text,
            style: TextStyle(
              color: refused ? palette.textMuted : palette.textPrimary,
            ),
          ),
        if (assistant)
          IconButton(
            tooltip: '复制回复',
            icon: const Icon(Icons.copy_outlined, size: 16),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await Clipboard.setData(ClipboardData(text: message.text));
                if (context.mounted) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('已复制回复')),
                  );
                }
              } on Exception {
                if (context.mounted) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('无法访问剪贴板，请选择文字复制。')),
                  );
                }
              }
            },
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: assistant ? Alignment.centerLeft : Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: assistant
              ? CompassCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: content,
                )
              : Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isLiquidGlass
                        ? (palette.selectedSurface ?? palette.surfaceAlt)
                            .withValues(alpha: isDark ? .68 : .74)
                        : palette.surfaceAlt,
                    border: Border.all(
                      color: isLiquidGlass
                          ? Colors.white.withValues(alpha: isDark ? .20 : .80)
                          : palette.border,
                    ),
                    borderRadius:
                        BorderRadius.circular(compassCompactCardRadius),
                  ),
                  child: content,
                ),
        ),
      ),
    );
  }
}

class _LocalBriefingCard extends StatelessWidget {
  const _LocalBriefingCard({required this.repository});

  final FinanceRepository repository;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final monthKey = monthKeyFromDate(now);
    final baseCurrency = repository.baseCurrency;
    final cutoff = repository.currentMonthCutoffDate();
    final sheet = repository.balanceSheetAt(cutoff);
    final monthlyExpense = repository.totalExpenseForMonth(monthKey);
    final monthlyBudget = repository.totalEffectiveBudgetForMonth(monthKey);
    final budgetUsed = repository.totalBudgetExpenseForMonth(monthKey) +
        repository.totalPlannedBudgetExpenseForMonth(monthKey);
    final budgetPct =
        monthlyBudget > 0 ? (budgetUsed / monthlyBudget * 100).round() : null;
    final today = DateTime(now.year, now.month, now.day);
    final forecast = repository.cashForecast(
      asOf: now,
      endInclusive: DateTime(today.year, today.month, today.day + 30),
    );
    final due30 = forecast.uncoveredCreditDue;
    final prevMonthEnd = DateTime(now.year, now.month, 0, 23, 59, 59, 999);
    final prevNetWorth = repository.balanceSheetAt(prevMonthEnd).netWorth;
    final netWorthDelta = sheet.netWorth - prevNetWorth;

    Widget metric({
      required String title,
      required String value,
      required String sub,
      Color? valueColor,
      Color? subColor,
    }) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.bodySmall?.copyWith(fontSize: 11)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFeatures: compassTabularFigures,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: subColor ?? palette.textMuted,
                  fontFeatures: compassTabularFigures,
                ),
              ),
            ],
          ),
        );

    final budgetColor = budgetPct == null
        ? palette.textMuted
        : (budgetPct > 100
            ? palette.expense
            : (budgetPct >= 80 ? palette.warning : palette.income));

    return CompassCard(
      key: const Key('ai-local-briefing-card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: palette.accent),
              const SizedBox(width: 4),
              Text(
                '账本实时速览',
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                '本地即刻计算',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(
                title: '本月支出',
                value: compassMoney(monthlyExpense,
                    currency: baseCurrency, decimals: 0),
                sub: budgetPct == null ? '未设预算' : '预算已用 $budgetPct%',
                valueColor:
                    monthlyExpense > 0 ? palette.expense : palette.textMuted,
                subColor: budgetColor,
              ),
              const SizedBox(width: 10),
              metric(
                title: '30天预计现金',
                value: compassMoney(forecast.endingCash,
                    currency: baseCurrency, decimals: 0),
                sub: due30 > 0
                    ? '待还 ${compassMoney(due30, currency: baseCurrency, decimals: 0)}'
                    : '无未安排到期账单',
                valueColor: forecast.endingCash < 0
                    ? palette.expense
                    : palette.textPrimary,
                subColor: due30 > 0 ? palette.warning : palette.income,
              ),
              const SizedBox(width: 10),
              metric(
                title: '当前净资产',
                value: compassMoney(sheet.netWorth,
                    currency: baseCurrency, decimals: 0),
                sub: prevNetWorth != 0 && netWorthDelta.abs() >= 1
                    ? '较上月 ${netWorthDelta > 0 ? '+' : '-'}${compassMoney(netWorthDelta.abs(), decimals: 0, showCurrency: false)}'
                    : '负债 ${compassMoney(math.max(0, sheet.liabilities), currency: baseCurrency, decimals: 0)}',
                valueColor: sheet.netWorth < 0
                    ? palette.expense
                    : palette.textPrimary,
                subColor: prevNetWorth != 0 && netWorthDelta.abs() >= 1
                    ? (netWorthDelta > 0 ? palette.income : palette.expense)
                    : palette.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
