import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shared/finance_amount_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/finance_repository.dart';
import '../../core/providers/mutations/account_mutations.dart';
import '../../core/providers/repository_provider.dart';
import '../../core/theme/finance_theme.dart';
import '../shared/compass_ui.dart';

class AssetGoalsPage extends ConsumerWidget {
  const AssetGoalsPage({super.key, required this.repository, this.cutoffDate});

  final FinanceRepository repository;
  final DateTime? cutoffDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeRepository =
        ref.watch(financeRepositoryProvider).valueOrNull ?? repository;
    final currency = activeRepository.baseCurrency;
    // Goals are measured at the end of today: future-dated actual
    // transactions are not assets already held.
    final cutoff = activeRepository.assetGoalCutoffDate(cutoffDate);
    final historical = cutoffDate != null;
    final summaries = activeRepository.assetGoalSummaries(cutoffDate: cutoff);
    final history = summaries.firstOrNull?.history ??
        activeRepository.totalAssetHistory(
            cutoffDate: cutoff, includeCredit: false);
    final currentAssets = summaries.firstOrNull?.currentAssets ??
        activeRepository.totalAssetsAt(cutoff, includeCredit: false);

    final sidePadding = math.max(
      20.0,
      (MediaQuery.sizeOf(context).width - compassSubpageMaxWidth) / 2,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CompassBackground(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(sidePadding, 16, sidePadding, 32),
            children: [
              CompassPageHeader(
                title: '资产目标',
                subtitle: historical
                    ? '历史统计 · 截至 ${cutoff.year}年${cutoff.month}月${cutoff.day}日'
                    : '目标会按总资产变化自动更新进度',
                leading: const CompassBackButton(),
                actions: [
                  if (!historical)
                    CompassHeaderIconButton(
                      key: const Key('asset-goal-add'),
                      tooltip: '新增资产目标',
                      onPressed: () =>
                          _editGoal(context, ref, currency: currency),
                      icon: Icons.add_rounded,
                    ),
                ],
              ),
              const SizedBox(height: compassSpace16),
              CompassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(historical ? '截至当日总资产' : '当前总资产',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: compassSpace4),
                    Text(
                      compassMoney(currentAssets, currency: currency),
                      style: TextStyle(
                        color: financePaletteOf(context).textPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        fontFeatures: compassTabularFigures,
                      ),
                    ),
                    if (history.length > 1) ...[
                      const SizedBox(height: compassSpace16),
                      CompassAreaChart(
                        values:
                            history.map((point) => point.totalAssets).toList(),
                        height: 120,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: compassSpace24),
              CompassSectionTitle(
                '目标进度',
                trailing: Text(
                  '${summaries.length} 个目标',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: compassSpace12),
              if (summaries.isEmpty)
                CompassEmptyState(
                  icon: Icons.flag_outlined,
                  title: '还没有资产目标',
                  subtitle: '设定目标后，这里会显示进度和首次达成日期。',
                  action: !historical
                      ? FilledButton.icon(
                          key: const Key('asset-goal-empty-add'),
                          onPressed: () =>
                              _editGoal(context, ref, currency: currency),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('新增资产目标'),
                        )
                      : null,
                )
              else
                ...summaries.map(
                  (summary) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AssetGoalCard(
                      key: Key('asset-goal-${summary.goal.id}'),
                      summary: summary,
                      currency: currency,
                      onEdit: historical
                          ? null
                          : () => _editGoal(
                                context,
                                ref,
                                currency: summary.goal.currency,
                                initialGoal: summary.goal,
                              ),
                      onDelete: historical
                          ? null
                          : () => _deleteGoal(
                                context,
                                ref,
                                summary.goal,
                              ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref, {
    required String currency,
    AssetGoal? initialGoal,
  }) async {
    final nameController = TextEditingController(text: initialGoal?.name ?? '');
    final amountController = TextEditingController(
      text: initialGoal?.targetAmount.toStringAsFixed(2) ?? '',
    );
    final result = await showDialog<_AssetGoalDraft>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(initialGoal == null ? '新增资产目标' : '编辑资产目标'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('asset-goal-name'),
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: '目标名称'),
            ),
            const SizedBox(height: 12),
            FinanceAmountField(
              key: const Key('asset-goal-amount'),
              controller: amountController,
              decoration: InputDecoration(
                labelText: '目标金额',
                prefixText: '$currency ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const Key('asset-goal-save'),
            onPressed: () {
              final amount = double.tryParse(amountController.text.trim());
              if (nameController.text.trim().isEmpty ||
                  amount == null ||
                  !amount.isFinite ||
                  amount <= 0) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('请输入目标名称和大于 0 的金额。')),
                );
                return;
              }
              Navigator.pop(
                dialogContext,
                _AssetGoalDraft(
                  name: nameController.text.trim(),
                  amount: amount,
                ),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    if (initialGoal == null) {
      await ref.read(accountMutationsProvider.notifier).addAssetGoal(
            name: result.name,
            amount: result.amount,
            currency: currency,
          );
    } else {
      await ref.read(accountMutationsProvider.notifier).updateAssetGoal(
            initialGoal.copyWith(
              name: result.name,
              targetAmount: result.amount,
            ),
          );
    }
  }

  Future<void> _deleteGoal(
    BuildContext context,
    WidgetRef ref,
    AssetGoal goal,
  ) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('删除资产目标'),
            content: Text('确定删除“${goal.name}”吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('取消'),
              ),
              FilledButton(
                key: const Key('asset-goal-confirm-delete'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('删除'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;
    await ref.read(accountMutationsProvider.notifier).deleteAssetGoal(goal.id);
  }
}

class _AssetGoalCard extends StatelessWidget {
  const _AssetGoalCard({
    super.key,
    required this.summary,
    required this.currency,
    required this.onEdit,
    required this.onDelete,
  });

  final AssetGoalProgressSummary summary;
  final String currency;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final ratio = summary.progressRatio.clamp(0.0, 1.0);
    final remaining = summary.targetAmountInBase - summary.currentAssets;
    return CompassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CompassIconBadge(
                icon: summary.isReached
                    ? Icons.flag_rounded
                    : Icons.flag_outlined,
                size: 40,
                color: summary.isReached
                    ? financePaletteOf(context).seed
                    : financePaletteOf(context).expense,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary.goal.name,
                        style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      '目标 ${compassMoney(summary.goal.targetAmount, currency: summary.goal.currency)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                PopupMenuButton<String>(
                  tooltip: '管理目标',
                  onSelected: (value) =>
                      value == 'edit' ? onEdit?.call() : onDelete?.call(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('编辑')),
                    PopupMenuItem(value: 'delete', child: Text('删除')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: compassSpace16),
          if (!summary.valuationAvailable)
            const Text('缺少汇率，目标进度未估值。')
          else ...[
            CompassDualProgressBar(
              actualRatio: ratio,
              alertThreshold: 1.0,
              height: 6,
              actualColor: summary.isReached
                  ? financePaletteOf(context).income
                  : financePaletteOf(context).seed,
            ),
            const SizedBox(height: compassSpace12),
            Row(
              children: [
                CompassStatusBadge(
                  label: '${(summary.progressRatio * 100).toStringAsFixed(1)}%',
                  icon: summary.isReached
                      ? Icons.check_circle_outline_rounded
                      : Icons.trending_up_rounded,
                  color: summary.isReached
                      ? financePaletteOf(context).income
                      : financePaletteOf(context).seed,
                ),
                const Spacer(),
                Text(
                  summary.isReached
                      ? '已达成${_reachedLabel(summary.reachedAt)}'
                      : '还差 ${compassMoney(remaining, currency: currency)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFeatures: compassTabularFigures,
                      ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _reachedLabel(DateTime? date) {
    if (date == null) return '';
    return ' · ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

class _AssetGoalDraft {
  const _AssetGoalDraft({required this.name, required this.amount});

  final String name;
  final double amount;
}
