import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/finance_repository.dart';
import '../../core/models/account.dart';
import '../../core/models/transaction.dart';
import '../../core/providers/mutations/transaction_mutations.dart';
import '../../core/theme/finance_theme.dart';
import '../../core/utils/month_key.dart';
import '../../core/utils/currency_formatter.dart' show moneyDisplayParts;
import '../accounts/credit_card_detail_screen.dart';
import '../accounts/accounts_v2_screen.dart';
import '../ai/ai_chat_screen.dart';
import '../budgets/budgets_v2_screen.dart';
import '../shared/compass_ui.dart';
import '../shared/finance_donut.dart';
import '../transactions/transaction_composer_page.dart';
import '../transactions/transaction_form_dialog.dart';
import '../transactions/transactions_v2_screen.dart';

const _forecastHelp = '以今日现金余额为起点，计入期间的实际与预计现金流。'
    '各卡到期账单按本位币汇总。已安排的还款计入现金流，其余应还金额在到期时扣除。'
    '图表按六个日期取样，区间最低是这些取样点中的最低余额。';
const _attentionHelp = '此处按通知设置显示信用卡账单，以及达到提醒阈值的预算。'
    '预算提醒包含已发生和预计支出，优先显示使用比例最高的三项。';
const _assetHelp = '环形图按基础币汇总现金、投资和退休账户的正余额。'
    '溢付余额计入资产。负债单独列示，包含透支、信用卡和贷款欠款。';

class DashboardV2Screen extends ConsumerStatefulWidget {
  const DashboardV2Screen({
    super.key,
    required this.repository,
    this.onOpenAccounts,
    this.onOpenTransactions,
    this.onOpenBudgets,
  });

  final FinanceRepository repository;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenTransactions;
  final VoidCallback? onOpenBudgets;

  @override
  ConsumerState<DashboardV2Screen> createState() => _DashboardV2ScreenState();
}

class _DashboardV2ScreenState extends ConsumerState<DashboardV2Screen> {
  int forecastDays = 30;
  _DashboardViewData? _cachedData;

  FinanceRepository get repository => widget.repository;

  _DashboardViewData _viewDataFor(DateTime now) {
    final todayKey = now.year * 10000 + now.month * 100 + now.day;
    final cached = _cachedData;
    if (cached != null &&
        identical(cached.repository, repository) &&
        cached.forecastDays == forecastDays &&
        cached.todayKey == todayKey) {
      return cached;
    }

    final today = DateTime(now.year, now.month, now.day);
    final forecastEnd =
        DateTime(today.year, today.month, today.day + forecastDays);
    final monthKey = monthKeyFromDate(now);
    final notificationsEnabled =
        repository.metaValues['notifications_enabled'] != 'false';
    final notificationPreferences = _notificationPreferences(repository);
    final showRepayments = notificationsEnabled && notificationPreferences[0];
    final showStatements = notificationsEnabled && notificationPreferences[1];
    final showBudgetAttention =
        notificationsEnabled && notificationPreferences[4];
    final budgets = repository.activeBudgetsForMonth(monthKey);
    final sheet =
        repository.balanceSheetAt(repository.currentMonthCutoffDate());
    final cash = sheet.assetsIn(ReportGroup.cash);
    final investment = sheet.assetsIn(ReportGroup.investment);
    final retirement = sheet.assetsIn(ReportGroup.retirement);
    final debt = sheet.liabilities;
    final assets = sheet.assets;
    final netWorth = sheet.netWorth;
    final monthlyIncome = repository.totalIncomeForMonth(monthKey);
    final monthlyExpense = repository.totalExpenseForMonth(monthKey);
    final monthlyNet = monthlyIncome - monthlyExpense;
    final savingsRate =
        monthlyIncome > 0 ? (monthlyNet / monthlyIncome * 100).round() : null;
    final prevMonthKey = monthKeyFromDate(DateTime(now.year, now.month - 1));
    final prevMonthEnd = DateTime(now.year, now.month, 0, 23, 59, 59, 999);
    final prevNetWorth = repository.balanceSheetAt(prevMonthEnd).netWorth;
    final prevMonthlyIncome = repository.totalIncomeForMonth(prevMonthKey);
    final prevMonthlyExpense = repository.totalExpenseForMonth(prevMonthKey);
    final netWorthMomDelta =
        prevNetWorth != 0 ? netWorth - prevNetWorth : null;
    final incomeMomRate = prevMonthlyIncome > 0
        ? (monthlyIncome - prevMonthlyIncome) / prevMonthlyIncome
        : null;
    final expenseMomRate = prevMonthlyExpense > 0
        ? (monthlyExpense - prevMonthlyExpense) / prevMonthlyExpense
        : null;
    final netMomDelta = (prevMonthlyIncome > 0 || prevMonthlyExpense > 0)
        ? monthlyNet - (prevMonthlyIncome - prevMonthlyExpense)
        : null;
    final activeReminders = showRepayments
        ? repository
            .creditCardPaymentReminders(asOf: now)
            .where((reminder) =>
                notificationPreferences[6] ||
                !DateUtils.isSameDay(reminder.dueDate, today))
            .toList()
        : const <CreditCardPaymentReminder>[];
    final lastDay = DateTime(today.year, today.month + 1, 0).day;
    final closingCards = showStatements
        ? repository.accounts.where((card) {
            final day = card.statementDay;
            return card.isActive &&
                card.accountType == AccountType.creditCard &&
                day != null &&
                day >= 1 &&
                day <= 31 &&
                today.day == math.min(day, lastDay);
          }).toList()
        : const <Account>[];
    final cashForecast =
        repository.cashForecast(asOf: now, endInclusive: forecastEnd);
    final todayCutoff = DateTime(
      today.year,
      today.month,
      today.day,
      23,
      59,
      59,
      999,
    );
    final liquid = cashForecast.openingCash;
    final dueInRange = cashForecast.uncoveredCreditDue;
    final projected = cashForecast.endingCash;
    final chartDates = List<DateTime>.generate(
      6,
      (index) => DateTime(
        today.year,
        today.month,
        today.day + (forecastDays * index / 5).round(),
      ),
    );
    final chartLabels = [
      for (final date in chartDates) '${date.month}月${date.day}日',
    ];
    final chartValues = [
      liquid,
      ...chartDates.skip(1).map(cashForecast.balanceAt)
    ];
    final balanceUnchanged = chartValues.every((amount) => amount == liquid);
    final minProjected = chartValues.reduce(math.min);
    final forecastDelta = projected - liquid;
    final budgetAlerts = <({
      String categoryId,
      double used,
      double planned,
      double limit,
      double rate,
    })>[];
    if (showBudgetAttention) {
      for (final budget in budgets) {
        final limit = repository.effectiveBudgetForMonth(budget, monthKey);
        if (limit <= 0) continue;
        final usage = repository.budgetUsageFor(budget.categoryId, monthKey);
        if (!repository.budgetLimitIsValued(budget.categoryId, monthKey) ||
            !usage.actualValued ||
            !usage.plannedValued) {
          continue;
        }
        final planned = usage.planned;
        final used = usage.actual + planned;
        final rate = used / limit;
        if (used <= 0 || rate < budget.alertThreshold) continue;
        budgetAlerts.add((
          categoryId: budget.categoryId,
          used: used,
          planned: planned,
          limit: limit,
          rate: rate,
        ));
      }
      budgetAlerts.sort((a, b) => b.rate.compareTo(a.rate));
    }
    final recentItems = <FinanceTransaction>[];
    for (final item in repository.transactionsByDateDesc) {
      if (item.status != TransactionStatus.planned &&
          !item.transactionDate.isAfter(todayCutoff)) {
        recentItems.add(item);
        if (recentItems.length == 4) break;
      }
    }
    final notifications = _buildNotificationHistory(
      repository: repository,
      now: now,
      today: today,
      baseCurrency: repository.baseCurrency,
      activeReminders: activeReminders,
      closingCards: closingCards,
      budgetAlerts: budgetAlerts,
    );

    return _cachedData = _DashboardViewData(
      repository: repository,
      forecastDays: forecastDays,
      todayKey: todayKey,
      today: today,
      forecastEnd: forecastEnd,
      cash: cash,
      investment: investment,
      retirement: retirement,
      debt: debt,
      creditBalances: sheet.cardCredit + sheet.loanCredit,
      assets: assets,
      netWorth: netWorth,
      monthlyIncome: monthlyIncome,
      monthlyExpense: monthlyExpense,
      monthlyNet: monthlyNet,
      savingsRate: savingsRate,
      netWorthMomDelta: netWorthMomDelta,
      incomeMomRate: incomeMomRate,
      expenseMomRate: expenseMomRate,
      netMomDelta: netMomDelta,
      activeReminders: activeReminders,
      closingCards: closingCards,
      liquid: liquid,
      dueInRange: dueInRange,
      projected: projected,
      chartLabels: chartLabels,
      chartValues: chartValues,
      balanceUnchanged: balanceUnchanged,
      minProjected: minProjected,
      forecastDelta: forecastDelta,
      budgetAlerts: budgetAlerts,
      recentItems: recentItems,
      notifications: notifications,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final now = DateTime.now();
    final data = _viewDataFor(now);
    final today = data.today;
    final forecastEnd = data.forecastEnd;
    final cash = data.cash;
    final investment = data.investment;
    final retirement = data.retirement;
    final debt = data.debt;
    final assets = data.assets;
    final netWorth = data.netWorth;
    final baseCurrency = repository.baseCurrency;
    final monthlyIncome = data.monthlyIncome;
    final monthlyExpense = data.monthlyExpense;
    final monthlyNet = data.monthlyNet;
    final savingsRate = data.savingsRate;
    final assetColors = financeDonutSeries(context);
    final activeReminders = data.activeReminders;
    final closingCards = data.closingCards;
    final liquid = data.liquid;
    final dueInRange = data.dueInRange;
    final projected = data.projected;
    final chartLabels = data.chartLabels;
    final chartValues = data.chartValues;
    final balanceUnchanged = data.balanceUnchanged;
    final minProjected = data.minProjected;
    final forecastDelta = data.forecastDelta;
    final budgetAlerts = data.budgetAlerts;
    final recentItems = data.recentItems;

    final notifications = data.notifications;
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget headerButtonShell(Widget child) {
      final radius = BorderRadius.circular(compassControlRadius);
      final shell = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: isLiquidGlass
              ? Colors.white.withValues(alpha: isDark ? .10 : .68)
              : palette.surfaceAlt.withValues(alpha: .78),
          border: isLiquidGlass && !compassIsCpuSoftwareWeb
              ? null
              : Border.all(color: palette.border.withValues(alpha: .85)),
        ),
        child: SizedBox(width: 38, height: 38, child: Center(child: child)),
      );
      if (!isLiquidGlass) return shell;
      return compassGlassOuterShadow(
        borderRadius: radius,
        shadowColor: (palette.cardShadowColor ?? Colors.black12)
            .withValues(alpha: isDark ? .26 : .09),
        blurRadius: 8,
        offset: const Offset(0, 2),
        child: compassGlassHighlight(
          color: palette.glassHighlightColor,
          borderRadius: radius,
          intensity: .65,
          child: shell,
        ),
      );
    }

    Widget header({required bool wide}) => CompassPageHeader(
          title: '财务罗盘',
          actions: [
            if (wide) ...[
              OutlinedButton.icon(
                onPressed: () => _showTransactionEditor(context, planned: true),
                icon: const Icon(Icons.event_available_outlined, size: 18),
                label: const Text('规划交易'),
              ),
              const SizedBox(width: compassSpace8),
              FilledButton.icon(
                onPressed: () => _showTransactionEditor(context),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('记账'),
              ),
              const SizedBox(width: compassSpace12),
            ],
            headerButtonShell(const AiChatEntryButton(compact: true)),
            const SizedBox(width: compassSpace8),
            headerButtonShell(
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    key: const Key('dashboard-notification-history-btn'),
                    tooltip: '历史通知',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 38,
                      height: 38,
                    ),
                    onPressed: () => _showNotificationHistorySheet(
                      context,
                      notifications,
                    ),
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      size: 20,
                    ),
                  ),
                  if (notifications.isNotEmpty)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IgnorePointer(
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: palette.expense,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );

    Widget forecast({required bool wide}) => Padding(
          padding: wide
              ? const EdgeInsets.all(compassSpace24)
              : const EdgeInsets.fromLTRB(
                  compassSpace16,
                  compassSpace16,
                  compassSpace16,
                  0,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PopupMenuButton<int>(
                          initialValue: forecastDays,
                          onSelected: (value) =>
                              setState(() => forecastDays = value),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 7, child: Text('未来 7 天')),
                            PopupMenuItem(
                              value: 30,
                              child: Text('未来 30 天'),
                            ),
                            PopupMenuItem(
                              value: 60,
                              child: Text('未来 60 天'),
                            ),
                            PopupMenuItem(
                              value: 90,
                              child: Text('未来 90 天'),
                            ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  '未来 $forecastDays 天',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontSize: 22),
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Icon(Icons.arrow_drop_down_rounded),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '今天 ${now.month}月${now.day}日',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        CompassHelpHeading(
                          title: Text(
                            '预计余额',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          label: '现金预测',
                          message: _forecastHelp,
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              compassMoney(projected, currency: baseCurrency),
                              style: TextStyle(
                                color: projected < 0
                                    ? palette.expense
                                    : palette.textPrimary,
                                fontSize: wide ? 28 : 20,
                                fontWeight: FontWeight.w700,
                                fontFeatures: compassTabularFigures,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${forecastEnd.month}月${forecastEnd.day}日',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (forecastDelta.abs() < 0.5)
                              CompassStatusBadge(
                                label: '预计持平',
                                color: palette.textMuted,
                                icon: Icons.horizontal_rule_rounded,
                              )
                            else
                              CompassStatusBadge(
                                label:
                                    '${forecastDelta > 0 ? '+ ' : ''}${compassMoney(forecastDelta, currency: baseCurrency, decimals: 0)}',
                                color: forecastDelta > 0
                                    ? palette.income
                                    : palette.expense,
                                icon: forecastDelta > 0
                                    ? Icons.north_east_rounded
                                    : Icons.south_east_rounded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              CompassAreaChart(
                values: chartValues,
                height: balanceUnchanged ? 92 : (wide ? 200 : 190),
                labels: chartLabels,
                formatValue: (value) =>
                    compassMoney(value, currency: baseCurrency, decimals: 0),
                showMinMaxLabels: !balanceUnchanged,
              ),
              Row(
                children: chartLabels
                    .map(
                      (label) => Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: wide ? 12 : 10,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              if (wide) ...[
                const SizedBox(height: 16),
                compassHairline,
              ],
              const SizedBox(height: 12),
              Wrap(
                runSpacing: 6,
                spacing: 18,
                children: [
                  Text(
                    '今日余额 ${compassMoney(liquid, currency: baseCurrency)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontFeatures: compassTabularFigures,
                        ),
                  ),
                  if (minProjected < liquid)
                    Text(
                      '区间最低 ${compassMoney(minProjected, currency: baseCurrency, decimals: 0)}',
                      style: TextStyle(
                        color: minProjected < 0
                            ? palette.expense
                            : palette.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: compassTabularFigures,
                      ),
                    ),
                  if (dueInRange > 0)
                    Text(
                      '未安排信用卡还款 ${compassMoney(dueInRange, currency: baseCurrency)}',
                      style: TextStyle(
                        color: palette.expense,
                        fontFeatures: compassTabularFigures,
                      ),
                    ),
                ],
              ),
              if (!wide) ...[
                const SizedBox(height: compassSpace16),
                Row(
                  children: [
                    Expanded(
                      child: CompassPrimaryButton(
                        label: '规划交易',
                        icon: Icons.event_available_outlined,
                        outlined: true,
                        height: 48,
                        onPressed: () => _showTransactionEditor(
                          context,
                          planned: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: compassSpace12),
                    Expanded(
                      child: CompassPrimaryButton(
                        label: '记账',
                        icon: Icons.edit_note_rounded,
                        height: 48,
                        onPressed: () => _showTransactionEditor(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: compassSpace16),
              ],
            ],
          ),
        );

    final openAccounts = widget.onOpenAccounts ??
        () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body:
                      SafeArea(child: AccountsV2Screen(repository: repository)),
                ),
              ),
            );
    final openTransactions = widget.onOpenTransactions ??
        () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: SafeArea(
                    child: TransactionsV2Screen(repository: repository),
                  ),
                ),
              ),
            );
    final openBudgets = widget.onOpenBudgets ??
        () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body:
                      SafeArea(child: BudgetsV2Screen(repository: repository)),
                ),
              ),
            );

    final visibleBudgetAlerts = budgetAlerts.take(3).toList();
    final cardAttentionCount = activeReminders.length + closingCards.length;
    final totalAttentionCount = cardAttentionCount + budgetAlerts.length;

    List<Widget> attention() => [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CompassHelpHeading(
                    title: Text(
                      '需要关注',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    label: '需要关注',
                    message: _attentionHelp,
                  ),
                ),
              ),
              if (totalAttentionCount > 0)
                CompassStatusBadge(
                  label: '$totalAttentionCount 项',
                  color: palette.expense,
                  icon: Icons.notifications_active_outlined,
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < activeReminders.length; i++) ...[
            if (i > 0) compassHairline,
            Builder(builder: (context) {
              final item = activeReminders[i];
              final dueDay = DateTime.utc(
                item.dueDate.year,
                item.dueDate.month,
                item.dueDate.day,
              );
              final daysUntil = dueDay
                  .difference(DateTime.utc(today.year, today.month, today.day))
                  .inDays;
              final isEstimated = !item.account.hasCompleteCreditCardProfile;
              final badgeLabel = isEstimated
                  ? '估算提醒'
                  : daysUntil < 0
                      ? '已逾期 ${daysUntil.abs()} 天'
                      : daysUntil == 0
                          ? '今日到期'
                          : '剩 $daysUntil 天';
              final badgeColor = daysUntil <= 0
                  ? palette.expense
                  : (daysUntil <= 3 ? palette.warning : palette.textMuted);
              final badgeIcon = daysUntil <= 0
                  ? Icons.error_outline_rounded
                  : Icons.schedule_rounded;
              return _AttentionRow(
                icon: Icons.credit_card_rounded,
                title: isEstimated
                    ? '${item.account.name} · 估算还款'
                    : '${item.account.name} · ${item.billingMonthDate.month}月账单',
                subtitle: [
                  '还款日 ${item.dueDate.month}月${item.dueDate.day}日',
                  if (item.account.currency != baseCurrency)
                    compassMoney(item.amountDue,
                        currency: item.account.currency),
                ].join(' · '),
                badgeLabel: badgeLabel,
                badgeIcon: badgeIcon,
                badgeColor: badgeColor,
                badgeInverted: daysUntil <= 0 && !isEstimated,
                amount: repository.hasExchangeRate(item.account.currency)
                    ? compassMoney(item.amountDueInBase, currency: baseCurrency)
                    : '未估值',
                color: daysUntil <= 3 ? palette.expense : palette.textPrimary,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CreditCardDetailScreen(
                      account: item.account,
                      repository: repository,
                    ),
                  ),
                ),
              );
            }),
          ],
          for (var i = 0; i < closingCards.length; i++) ...[
            if (activeReminders.isNotEmpty || i > 0) compassHairline,
            _AttentionRow(
              icon: Icons.receipt_long_outlined,
              title: '${closingCards[i].name} · 账单结算',
              subtitle: '今天是结算日',
              amount: '${today.month}月${today.day}日',
              color: palette.textPrimary,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => CreditCardDetailScreen(
                    account: closingCards[i], repository: repository),
              )),
            ),
          ],
          for (var i = 0; i < visibleBudgetAlerts.length; i++) ...[
            if (cardAttentionCount > 0 || i > 0) compassHairline,
            Builder(builder: (context) {
              final warning = visibleBudgetAlerts[i];
              final hasPlanned = warning.planned > 0;
              final spending = compassMoney(
                warning.used,
                currency: baseCurrency,
                decimals: 0,
              );
              final usedLabel = '${hasPlanned ? '含预计' : '已用'} $spending';
              final overspend = warning.used - warning.limit;
              final overspendLabel = compassMoney(
                overspend,
                currency: baseCurrency,
                decimals: 0,
              );
              final isOverspent = overspend > 0;
              final alertColor =
                  isOverspent ? palette.expense : palette.warning;
              return _AttentionRow(
                icon: Icons.pie_chart_outline_rounded,
                title: '${repository.categoryName(warning.categoryId)}预算',
                subtitle: isOverspent
                    ? usedLabel
                    : '预算 ${compassMoney(warning.limit, currency: baseCurrency, decimals: 0)}',
                badgeLabel: isOverspent
                    ? '超出 ${(warning.rate * 100).round()}%'
                    : '已达 ${(warning.rate * 100).round()}%',
                badgeIcon: isOverspent
                    ? Icons.error_outline_rounded
                    : Icons.warning_amber_rounded,
                badgeColor: alertColor,
                badgeInverted: isOverspent,
                amount: isOverspent
                    ? '${hasPlanned ? '预计超出' : '超出'} $overspendLabel'
                    : usedLabel,
                color: alertColor,
                onTap: openBudgets,
              );
            }),
          ],
          if (budgetAlerts.length > visibleBudgetAlerts.length) ...[
            compassHairline,
            InkWell(
              onTap: openBudgets,
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '还有 ${budgetAlerts.length - visibleBudgetAlerts.length} 项预算提醒',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '查看预算',
                      style: TextStyle(
                        color: palette.seed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
          if (totalAttentionCount == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: palette.income,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '暂无待处理事项',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ];

    final debtLabel =
        '负债 ${compassMoney(debt, currency: baseCurrency, decimals: 0)}';
    final distribution = FinanceDonutPanel(
      key: const Key('dashboard-asset-composition'),
      title: '资产构成',
      titleHelp: _assetHelp,
      totalLabel: '总资产',
      totalValue: compassMoney(assets, currency: baseCurrency, decimals: 0),
      formatLegendAmount: (amount) =>
          compassMoney(amount, currency: baseCurrency, decimals: 0),
      slices: [
        if (data.creditBalances > 0)
          FinanceDonutSlice(
              label: '溢付余额', value: data.creditBalances, color: palette.income),
        FinanceDonutSlice(label: '现金', value: cash, color: assetColors[0]),
        FinanceDonutSlice(
            label: '投资', value: investment, color: assetColors[2]),
        FinanceDonutSlice(
            label: '退休', value: retirement, color: assetColors[1]),
      ],
      footer: Semantics(
        container: true,
        button: true,
        excludeSemantics: true,
        label: '查看账户，$debtLabel',
        onTap: openAccounts,
        child: InkWell(
          key: const Key('dashboard-asset-accounts'),
          borderRadius: BorderRadius.circular(8),
          onTap: openAccounts,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    debtLabel,
                    style: TextStyle(
                      color: debt > 0 ? palette.expense : palette.textMuted,
                      fontWeight: debt > 0 ? FontWeight.w600 : FontWeight.w400,
                      fontFeatures: compassTabularFigures,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18),
              ],
            ),
          ),
        ),
      ),
    );

    final recentTransactionsCard = CompassCard(
      key: const Key('dashboard-recent-transactions'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CompassSectionTitle(
            '近期交易',
            trailing: TextButton(
              onPressed: openTransactions,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('查看全部'),
            ),
          ),
          const SizedBox(height: 6),
          if (recentItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '暂无近期交易',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showTransactionEditor(context),
                    child: const Text('记一笔'),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < recentItems.length; i++) ...[
              if (i > 0) compassHairline,
              _RecentTransactionRow(
                transaction: recentItems[i],
                repository: repository,
                onTap: () => _showTransactionEditor(
                  context,
                  draft: recentItems[i],
                  editExisting: true,
                ),
              ),
            ],
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= compassDesktopMinWidth;
        final kpiStrip = _DashboardKpiStrip(
          wide: wide,
          baseCurrency: baseCurrency,
          netWorth: netWorth,
          totalAssets: assets,
          debt: debt,
          monthlyIncome: monthlyIncome,
          monthlyExpense: monthlyExpense,
          monthlyNet: monthlyNet,
          savingsRate: savingsRate,
          netWorthMomDelta: data.netWorthMomDelta,
          incomeMomRate: data.incomeMomRate,
          expenseMomRate: data.expenseMomRate,
          netMomDelta: data.netMomDelta,
          onOpenAccounts: openAccounts,
          onOpenTransactions: openTransactions,
        );
        return ListView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(500),
          padding: compassScrollPadding(
              context,
              wide
                  ? compassDesktopPagePadding
                  : compassPagePadding.copyWith(bottom: 34)),
          children: [
            header(wide: wide),
            SizedBox(height: wide ? compassSpace24 : compassSpace16),
            kpiStrip,
            SizedBox(height: wide ? compassSpace24 : compassSpace16),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CompassCard(
                          padding: EdgeInsets.zero,
                          child: forecast(wide: true),
                        ),
                        const SizedBox(height: compassSpace24),
                        CompassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: attention(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: compassSpace24),
                  SizedBox(
                    width: 360,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        distribution,
                        const SizedBox(height: compassSpace24),
                        recentTransactionsCard,
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              CompassCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    forecast(wide: false),
                    compassHairline,
                    Padding(
                      padding: const EdgeInsets.all(compassSpace16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: attention(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: compassSpace16),
              distribution,
              const SizedBox(height: compassSpace16),
              recentTransactionsCard,
            ],
          ],
        );
      },
    );
  }

  List<bool> _notificationPreferences(FinanceRepository repository) {
    const defaults = [true, true, true, true, true, false, true];
    final raw = repository.metaValues['notification_preferences_json'];
    if (raw == null) return List<bool>.from(defaults);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List && decoded.length == defaults.length) {
        return decoded.map((value) => value == true).toList();
      }
    } catch (error) {
      debugPrint('Invalid notification preferences JSON; using defaults: $error');
    }
    return List<bool>.from(defaults);
  }

  Future<void> _showTransactionEditor(
    BuildContext context, {
    FinanceTransaction? draft,
    bool editExisting = false,
    bool planned = false,
  }) async {
    final now = DateTime.now();
    Future<bool> saveNew(TransactionFormResult result) async {
      if (!mounted) return false;
      final mutations = ref.read(transactionMutationsProvider.notifier);
      try {
        if (result.transactions.length == 1) {
          await mutations.addTransaction(result.transactions.first);
        } else {
          await mutations.addTransactions(result.transactions);
        }
        return true;
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('保存失败：$error')),
          );
        }
        return false;
      }
    }

    final result = await Navigator.of(context).push<TransactionFormResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => TransactionComposerPage(
          repository: repository,
          editExisting: editExisting,
          onSaveAndContinue: editExisting ? null : saveNew,
          draft: draft ??
              (planned
                  ? FinanceTransaction(
                      id: 'draft_planned',
                      type: TransactionType.expense,
                      accountId:
                          repository.entryAccounts().firstOrNull?.id ?? '',
                      amount: 0,
                      currency: repository.baseCurrency,
                      recordDate: now,
                      transactionDate: now,
                      status: TransactionStatus.planned,
                      description: '',
                    )
                  : null),
        ),
      ),
    );
    if (result == null) return;
    final mutations = ref.read(transactionMutationsProvider.notifier);
    if (result.deletedTransactionId case final transactionId?) {
      await mutations.deleteTransaction(transactionId);
      return;
    }
    if (editExisting && result.transactions.length == 1) {
      await mutations.updateTransaction(result.transactions.first);
    } else if (result.transactions.length == 1) {
      await mutations.addTransaction(result.transactions.first);
    } else {
      await mutations.addTransactions(result.transactions);
    }
  }
}

class _DashboardKpiStrip extends StatelessWidget {
  const _DashboardKpiStrip({
    required this.wide,
    required this.baseCurrency,
    required this.netWorth,
    required this.totalAssets,
    required this.debt,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.monthlyNet,
    required this.savingsRate,
    this.netWorthMomDelta,
    this.incomeMomRate,
    this.expenseMomRate,
    this.netMomDelta,
    required this.onOpenAccounts,
    required this.onOpenTransactions,
  });

  final bool wide;
  final String baseCurrency;
  final double netWorth;
  final double totalAssets;
  final double debt;
  final double monthlyIncome;
  final double monthlyExpense;
  final double monthlyNet;
  final int? savingsRate;
  final double? netWorthMomDelta;
  final double? incomeMomRate;
  final double? expenseMomRate;
  final double? netMomDelta;
  final VoidCallback onOpenAccounts;
  final VoidCallback onOpenTransactions;

  static String _formatMomPercent(double rate) {
    final pct = (rate * 100).round();
    if (pct == 0) return '较上月持平';
    return '较上月 ${pct > 0 ? '+' : ''}$pct%';
  }

  static String? _formatMomAmount(double? delta) {
    if (delta == null) return null;
    final parts = moneyDisplayParts(delta, decimals: 0);
    if (parts.sign == 0) return null;
    final amount = compassMoney(
      delta.abs(),
      decimals: 0,
      showCurrency: false,
    );
    return '较上月 ${parts.sign > 0 ? '+' : '-'}$amount';
  }

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    final netWorthDeltaLabel = _formatMomAmount(netWorthMomDelta);
    final netDeltaLabel = _formatMomAmount(netMomDelta);
    final netWorthColor = moneyDisplayParts(netWorth, decimals: 0).sign < 0
        ? palette.expense
        : palette.textPrimary;
    final assetRatioBase = totalAssets.abs() + debt.abs();
    final assetShare = assetRatioBase > 0
        ? (totalAssets.abs() / assetRatioBase).clamp(0.0, 1.0)
        : 1.0;

    final netWorthHero = InkWell(
      key: const Key('dashboard-kpi-net-worth'),
      onTap: onOpenAccounts,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: wide ? compassSpace24 : compassSpace16,
          vertical: compassSpace16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Text(
                  '净资产',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
                if (netWorthDeltaLabel != null) ...[
                  const SizedBox(width: compassSpace8),
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: _DashboardDeltaTag(
                          key: const Key('dashboard-kpi-net-worth-mom'),
                          label: netWorthDeltaLabel,
                          color: (netWorthMomDelta ?? 0) >= 0
                              ? palette.income
                              : palette.expense,
                          icon: (netWorthMomDelta ?? 0) >= 0
                              ? Icons.north_east_rounded
                              : Icons.south_east_rounded,
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '账户明细',
                      style: textTheme.bodySmall?.copyWith(fontSize: 12),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: palette.textMuted,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: compassSpace8),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  compassMoney(netWorth, currency: baseCurrency, decimals: 0),
                  style: TextStyle(
                    color: netWorthColor,
                    fontSize: wide ? 30 : 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.1,
                    fontFeatures: compassTabularFigures,
                  ),
                ),
              ),
            ),
            const SizedBox(height: compassSpace8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 4,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (assetShare > 0)
                      Expanded(
                        flex: math.max(1, (assetShare * 1000).round()),
                        child: ColoredBox(color: palette.seed),
                      ),
                    if (debt > 0)
                      Expanded(
                        flex: math.max(
                          1,
                          ((1 - assetShare) * 1000).round(),
                        ),
                        child: ColoredBox(color: palette.expense),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: compassSpace8),
            Wrap(
              spacing: compassSpace16,
              runSpacing: compassSpace4,
              children: [
                Text(
                  '资产 ${compassMoney(totalAssets, currency: baseCurrency, decimals: 0)}',
                  style: textTheme.bodySmall?.copyWith(
                    fontFeatures: compassTabularFigures,
                  ),
                ),
                Text(
                  '负债 ${compassMoney(debt, currency: baseCurrency, decimals: 0)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: debt > 0 ? palette.expense : palette.textMuted,
                    fontFeatures: compassTabularFigures,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final cashflowMetrics = [
      _DashboardCashflowMetric(
        key: const Key('dashboard-kpi-income'),
        label: '本月收入',
        value: compassMoney(monthlyIncome, currency: baseCurrency, decimals: 0),
        valueColor: monthlyIncome > 0 ? palette.income : palette.textMuted,
        deltaKey: const Key('dashboard-kpi-income-mom'),
        deltaLabel:
            incomeMomRate == null ? null : _formatMomPercent(incomeMomRate!),
        deltaColor: incomeMomRate == null
            ? null
            : (incomeMomRate! > 0
                ? palette.income
                : (incomeMomRate! < 0 ? palette.warning : palette.textMuted)),
        deltaIcon: incomeMomRate == null
            ? null
            : (incomeMomRate! > 0
                ? Icons.north_east_rounded
                : (incomeMomRate! < 0
                    ? Icons.south_east_rounded
                    : Icons.horizontal_rule_rounded)),
        fallbackSubtitle: '实际入账',
        wide: wide,
        onTap: onOpenTransactions,
      ),
      _DashboardCashflowMetric(
        key: const Key('dashboard-kpi-expense'),
        label: '本月支出',
        value:
            compassMoney(monthlyExpense, currency: baseCurrency, decimals: 0),
        valueColor: monthlyExpense > 0 ? palette.expense : palette.textMuted,
        deltaKey: const Key('dashboard-kpi-expense-mom'),
        deltaLabel:
            expenseMomRate == null ? null : _formatMomPercent(expenseMomRate!),
        deltaColor: expenseMomRate == null
            ? null
            : (expenseMomRate! < 0
                ? palette.income
                : (expenseMomRate! > 0 ? palette.expense : palette.textMuted)),
        deltaIcon: expenseMomRate == null
            ? null
            : (expenseMomRate! > 0
                ? Icons.north_east_rounded
                : (expenseMomRate! < 0
                    ? Icons.south_east_rounded
                    : Icons.horizontal_rule_rounded)),
        fallbackSubtitle: '消费支出',
        wide: wide,
        onTap: onOpenTransactions,
      ),
      _DashboardCashflowMetric(
        key: const Key('dashboard-kpi-net'),
        label: '本月结余',
        value:
            '${monthlyNet > 0 ? '+ ' : ''}${compassMoney(monthlyNet, currency: baseCurrency, decimals: 0)}',
        valueColor: monthlyNet > 0
            ? palette.income
            : (monthlyNet < 0 ? palette.expense : palette.textMuted),
        deltaKey: const Key('dashboard-kpi-net-mom'),
        deltaLabel: netDeltaLabel,
        deltaColor: netMomDelta == null
            ? null
            : (netMomDelta! >= 0 ? palette.income : palette.expense),
        deltaIcon: netMomDelta == null
            ? null
            : (netMomDelta! >= 0
                ? Icons.north_east_rounded
                : Icons.south_east_rounded),
        fallbackSubtitle: savingsRate == null ? '收支差额' : '结余率 $savingsRate%',
        wide: wide,
        onTap: onOpenTransactions,
      ),
    ];

    final cashflowRow = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cashflowMetrics.length; i++) ...[
            if (i > 0)
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: palette.border.withValues(alpha: .72),
              ),
            Expanded(child: cashflowMetrics[i]),
          ],
        ],
      ),
    );

    if (wide) {
      return CompassCard(
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: netWorthHero),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: palette.border.withValues(alpha: .72),
              ),
              Expanded(flex: 6, child: cashflowRow),
            ],
          ),
        ),
      );
    }

    return CompassCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          netWorthHero,
          compassHairline,
          cashflowRow,
        ],
      ),
    );
  }
}

class _DashboardDeltaTag extends StatelessWidget {
  const _DashboardDeltaTag({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(compassTagRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: compassTabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardCashflowMetric extends StatelessWidget {
  const _DashboardCashflowMetric({
    super.key,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.fallbackSubtitle,
    required this.wide,
    required this.onTap,
    this.deltaKey,
    this.deltaLabel,
    this.deltaColor,
    this.deltaIcon,
  });

  final String label;
  final String value;
  final Color valueColor;
  final String fallbackSubtitle;
  final bool wide;
  final VoidCallback onTap;
  final Key? deltaKey;
  final String? deltaLabel;
  final Color? deltaColor;
  final IconData? deltaIcon;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    final badgeColor = deltaColor ?? palette.textMuted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: wide ? compassSpace16 : compassSpace12,
          vertical: wide ? compassSpace16 : compassSpace12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: compassSpace4),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: wide ? 18 : 15,
                    fontWeight: FontWeight.w600,
                    fontFeatures: compassTabularFigures,
                    height: 1.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: compassSpace4),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: deltaLabel != null
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (deltaIcon != null) ...[
                            Icon(deltaIcon, size: 11, color: badgeColor),
                            const SizedBox(width: 2),
                          ],
                          Text(
                            deltaLabel!,
                            key: deltaKey,
                            maxLines: 1,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              fontFeatures: compassTabularFigures,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        fallbackSubtitle,
                        maxLines: 1,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          fontFeatures: compassTabularFigures,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.badgeLabel,
    this.badgeIcon,
    this.badgeColor,
    this.badgeInverted = false,
    required this.amount,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? badgeLabel;
  final IconData? badgeIcon;
  final Color? badgeColor;
  final bool badgeInverted;
  final String amount;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final amountLabel = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        amount,
        style: TextStyle(
          color: color,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          fontFeatures: compassTabularFigures,
        ),
      ),
    );
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: compassSpace12),
      child: Row(
        children: [
          CompassIconBadge(icon: icon, color: color, size: 38),
          const SizedBox(width: compassSpace12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null || badgeLabel != null) ...[
                  const SizedBox(height: compassSpace4),
                  Wrap(
                    spacing: compassSpace8,
                    runSpacing: compassSpace4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (badgeLabel case final badge?)
                        CompassStatusBadge(
                          label: badge,
                          icon: badgeIcon,
                          color: badgeColor ?? color,
                          inverted: badgeInverted,
                        ),
                      if (subtitle case final sub?)
                        Text(sub, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: compassSpace8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 138),
            child: amountLabel,
          ),
          if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 18),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: content,
    );
  }
}

class _RecentTransactionRow extends StatelessWidget {
  const _RecentTransactionRow({
    required this.transaction,
    required this.repository,
    required this.onTap,
  });

  final FinanceTransaction transaction;
  final FinanceRepository repository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isExpense = transaction.type == TransactionType.expense;
    final isIncome = transaction.type == TransactionType.income;
    final signed = isExpense ? -transaction.amount : transaction.amount;
    final amountColor = moneyDisplayParts(signed).sign == 0
        ? palette.textPrimary
        : isExpense
            ? palette.expense
            : (isIncome ? palette.income : palette.textPrimary);
    final categoryName = transaction.categoryId == null
        ? (transaction.type == TransactionType.transfer ? '账户转账' : '调整')
        : repository.categoryName(transaction.categoryId!);
    final title = transaction.merchant?.trim().isNotEmpty == true
        ? transaction.merchant!.trim()
        : (transaction.description?.trim().isNotEmpty == true
            ? transaction.description!.trim()
            : categoryName);
    final accountName = repository.accountName(transaction.accountId);
    final accountLabel = transaction.type == TransactionType.transfer &&
            transaction.toAccountId != null
        ? '$accountName → ${repository.accountName(transaction.toAccountId!)}'
        : accountName;
    final date = transaction.transactionDate;
    final icon = switch (transaction.type) {
      TransactionType.income => Icons.south_west_rounded,
      TransactionType.expense => Icons.shopping_bag_outlined,
      TransactionType.transfer => Icons.swap_horiz_rounded,
      TransactionType.adjustment => Icons.tune_rounded,
    };

    return InkWell(
      borderRadius: BorderRadius.circular(compassControlRadius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: compassSpace12),
        child: Row(
          children: [
            CompassIconBadge(icon: icon, color: amountColor, size: 36),
            const SizedBox(width: compassSpace12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: compassSpace4),
                  Text(
                    '${date.month}月${date.day}日 · $accountLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: compassSpace8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  compassMoney(signed,
                      currency: transaction.currency,
                      showPositiveSign: isIncome),
                  style: TextStyle(
                    color: amountColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: compassTabularFigures,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<_NotificationHistoryItem> _buildNotificationHistory({
  required FinanceRepository repository,
  required DateTime now,
  required DateTime today,
  required String baseCurrency,
  required List<CreditCardPaymentReminder> activeReminders,
  required List<Account> closingCards,
  required List<
      ({
        String categoryId,
        double used,
        double planned,
        double limit,
        double rate,
      })> budgetAlerts,
}) {
  final items = <_NotificationHistoryItem>[];
  final todayUtc = DateTime.utc(today.year, today.month, today.day);
  for (final reminder in activeReminders) {
    final dueUtc = DateTime.utc(
      reminder.dueDate.year,
      reminder.dueDate.month,
      reminder.dueDate.day,
    );
    final days = dueUtc.difference(todayUtc).inDays;
    final urgency = days < 0
        ? '已逾期 ${-days} 天'
        : days == 0
            ? '今日到期'
            : '$days 天后到期';
    items.add(_NotificationHistoryItem(
      date: reminder.dueDate,
      icon: Icons.credit_card_rounded,
      tone: days <= 0 ? _NoticeTone.danger : _NoticeTone.warning,
      title: '${reminder.account.name} · $urgency',
      subtitle:
          '待还 ${compassMoney(reminder.amountDue, currency: reminder.account.currency)}',
      badge: '${reminder.dueDate.month}/${reminder.dueDate.day}',
    ));
  }
  for (final card in closingCards) {
    items.add(_NotificationHistoryItem(
      date: today,
      icon: Icons.receipt_long_rounded,
      tone: _NoticeTone.info,
      title: '${card.name} · 今日账单日',
      subtitle: '本期消费即将出账，请核对账单明细',
      badge: '${today.month}/${today.day}',
    ));
  }
  for (final alert in budgetAlerts) {
    final pct = (alert.rate * 100).round();
    final over = alert.rate > 1.0;
    items.add(_NotificationHistoryItem(
      date: now,
      icon: Icons.pie_chart_rounded,
      tone: over ? _NoticeTone.danger : _NoticeTone.warning,
      title:
          '${repository.categoryName(alert.categoryId)}预算${over ? '已超支' : '接近预警'}（$pct%）',
      subtitle:
          '已用 ${compassMoney(alert.used, currency: baseCurrency, decimals: 0)} / 预算 ${compassMoney(alert.limit, currency: baseCurrency, decimals: 0)}',
      badge: over ? '超支' : '预警',
    ));
  }
  final windowStart = today.subtract(const Duration(days: 30));
  final windowEnd = today.add(const Duration(days: 14));
  final plannedBills = <FinanceTransaction>[];
  for (var month = DateTime(windowStart.year, windowStart.month);
      !month.isAfter(DateTime(windowEnd.year, windowEnd.month));
      month = DateTime(month.year, month.month + 1)) {
    for (final tx in repository.transactionsForMonth(monthKeyFromDate(month))) {
      if (tx.status == TransactionStatus.planned &&
          !tx.transactionDate.isBefore(windowStart) &&
          !tx.transactionDate.isAfter(windowEnd)) {
        plannedBills.add(tx);
      }
    }
  }
  plannedBills.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
  for (final tx in plannedBills.take(8)) {
    final catName =
        tx.categoryId == null ? '预计交易' : repository.categoryName(tx.categoryId!);
    final label = (tx.merchant != null && tx.merchant!.trim().isNotEmpty)
        ? tx.merchant!.trim()
        : catName;
    final isPast = tx.transactionDate.isBefore(today);
    items.add(_NotificationHistoryItem(
      date: tx.transactionDate,
      icon: Icons.event_note_rounded,
      tone: isPast ? _NoticeTone.warning : _NoticeTone.info,
      title: '$label · ${isPast ? '待确认预计记录' : '近期预计支出'}',
      subtitle: compassMoney(tx.amount, currency: tx.currency),
      badge: '${tx.transactionDate.month}/${tx.transactionDate.day}',
    ));
  }
  items.sort((a, b) => b.date.compareTo(a.date));
  return items;
}

Future<void> _showNotificationHistorySheet(
  BuildContext context,
  List<_NotificationHistoryItem> items,
) {
  final palette = financePaletteOf(context);
  final textTheme = Theme.of(context).textTheme;
  final isLiquidGlass = palette.glassHighlightColor != null;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: isLiquidGlass
        ? (isDark ? const Color(0xF5111822) : const Color(0xF7F6F8FB))
        : palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                compassSpace16,
                0,
                compassSpace8,
                compassSpace12,
              ),
              child: Row(
                children: [
                  Text(
                    '历史通知',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: compassSpace8),
                  CompassStatusBadge(
                    label: '${items.length} 条',
                    color: items.isEmpty ? palette.textMuted : palette.seed,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            compassHairline,
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  compassSpace16,
                  compassSpace16,
                  compassSpace16,
                  compassSpace24,
                ),
                child: CompassEmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: '暂无历史通知',
                  subtitle: '账单到期、预算预警与近期预计提醒会集中记录在这里。',
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(
                    compassSpace16,
                    compassSpace8,
                    compassSpace16,
                    compassSpace24,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => compassHairline,
                  itemBuilder: (_, index) {
                    final item = items[index];
                    final toneColor = switch (item.tone) {
                      _NoticeTone.danger => palette.expense,
                      _NoticeTone.warning => palette.warning,
                      _NoticeTone.info => palette.seed,
                    };
                    final badgeIcon = switch (item.tone) {
                      _NoticeTone.danger => Icons.error_outline_rounded,
                      _NoticeTone.warning => Icons.warning_amber_rounded,
                      _NoticeTone.info => Icons.schedule_rounded,
                    };
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: compassSpace12,
                      ),
                      child: Row(
                        children: [
                          CompassIconBadge(
                            icon: item.icon,
                            color: toneColor,
                            size: 36,
                          ),
                          const SizedBox(width: compassSpace12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: textTheme.titleSmall,
                                ),
                                const SizedBox(height: compassSpace4),
                                Text(
                                  item.subtitle,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontFeatures: compassTabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: compassSpace8),
                          CompassStatusBadge(
                            label: item.badge,
                            icon: badgeIcon,
                            color: toneColor,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

enum _NoticeTone { danger, warning, info }

class _NotificationHistoryItem {
  const _NotificationHistoryItem({
    required this.date,
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.badge,
  });

  final DateTime date;
  final IconData icon;
  final _NoticeTone tone;
  final String title;
  final String subtitle;
  final String badge;
}

class _DashboardViewData {
  const _DashboardViewData({
    required this.repository,
    required this.forecastDays,
    required this.todayKey,
    required this.today,
    required this.forecastEnd,
    required this.cash,
    required this.investment,
    required this.retirement,
    required this.debt,
    required this.assets,
    required this.creditBalances,
    required this.netWorth,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.monthlyNet,
    required this.savingsRate,
    required this.netWorthMomDelta,
    required this.incomeMomRate,
    required this.expenseMomRate,
    required this.netMomDelta,
    required this.activeReminders,
    required this.closingCards,
    required this.liquid,
    required this.dueInRange,
    required this.projected,
    required this.chartLabels,
    required this.chartValues,
    required this.balanceUnchanged,
    required this.minProjected,
    required this.forecastDelta,
    required this.budgetAlerts,
    required this.recentItems,
    required this.notifications,
  });

  final FinanceRepository repository;
  final int forecastDays;
  final int todayKey;
  final DateTime today;
  final DateTime forecastEnd;
  final double cash;
  final double investment;
  final double retirement;
  final double debt;
  final double assets;
  final double creditBalances;
  final double netWorth;
  final double monthlyIncome;
  final double monthlyExpense;
  final double monthlyNet;
  final int? savingsRate;
  final double? netWorthMomDelta;
  final double? incomeMomRate;
  final double? expenseMomRate;
  final double? netMomDelta;
  final List<CreditCardPaymentReminder> activeReminders;
  final List<Account> closingCards;
  final double liquid;
  final double dueInRange;
  final double projected;
  final List<String> chartLabels;
  final List<double> chartValues;
  final bool balanceUnchanged;
  final double minProjected;
  final double forecastDelta;
  final List<
      ({
        String categoryId,
        double used,
        double planned,
        double limit,
        double rate,
      })> budgetAlerts;
  final List<FinanceTransaction> recentItems;
  final List<_NotificationHistoryItem> notifications;
}
