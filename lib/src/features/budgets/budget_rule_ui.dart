import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/finance_repository.dart';
import '../../core/models/budget.dart';
import '../../core/providers/mutations/budget_mutations.dart';
import '../../core/providers/repository_provider.dart';
import '../shared/compass_ui.dart';

String budgetCategoryLabel(FinanceRepository repository, String categoryId) =>
    repository.categoryHierarchy
        .pathOf(categoryId)
        .map((c) => c.name)
        .join(' / ');

String shiftBudgetMonthKey(String monthKey, int offset) {
  final parts = monthKey.split('-');
  final date = DateTime(int.parse(parts[0]), int.parse(parts[1]) + offset);
  return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}';
}

String formatBudgetMonthLabel(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  return '${parts[0]}年${int.tryParse(parts[1]) ?? parts[1]}月';
}

String budgetRuleStopMessage(
    FinanceRepository repository, Budget activeRule, String stopMonthKey) {
  final categoryName = budgetCategoryLabel(repository, activeRule.categoryId);
  final stopLabel = formatBudgetMonthLabel(stopMonthKey);
  final futureRule = repository.budgets
      .where((b) =>
          b.categoryId == activeRule.categoryId &&
          b.monthKey.compareTo(stopMonthKey) > 0)
      .toList()
    ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
  final scope = futureRule.isEmpty
      ? '将从 $stopLabel 起停用「$categoryName」的独立预算。'
      : '将在 $stopLabel 至 ${formatBudgetMonthLabel(futureRule.first.monthKey)} 之前停用「$categoryName」的独立预算。';
  final parentOwnerId =
      repository.parentBudgetOwnerFor(activeRule.categoryId, stopMonthKey);
  final effect = parentOwnerId != null
      ? '停用后，$stopLabel 起的「$categoryName」支出将自动归入「${budgetCategoryLabel(repository, parentOwnerId)}」预算。'
      : '停用后，$stopLabel 起不再为「$categoryName」单独计算预算，也不会向后结转。';
  return '$scope\n$effect\n更早月份的历史预算与结转保持不变。';
}

String budgetRuleDeletionMessage(
    FinanceRepository repository, Budget rule, String viewingMonth) {
  final others = repository.budgets
      .where((b) => b.categoryId == rule.categoryId && b.id != rule.id)
      .toList()
    ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
  final previous =
      others.where((b) => b.monthKey.compareTo(rule.monthKey) < 0).lastOrNull;
  final next =
      others.where((b) => b.monthKey.compareTo(rule.monthKey) > 0).firstOrNull;
  final end = next == null ? '及以后' : '起至 ${next.monthKey} 新规则生效前';
  final fallback = previous == null
      ? '该类别在这段期间将没有独立预算。'
      : previous.isDeactivated
          ? '这段期间将保持停用（无独立预算）。'
          : '这段期间将改用 ${previous.monthKey} 的规则（${compassMoney(previous.amount, currency: previous.currency)}）。';
  if (rule.isDeactivated) {
    return '删除 ${rule.monthKey} 的停用规则后，${rule.monthKey}$end将重新计算。$fallback';
  }
  final inherited = viewingMonth != rule.monthKey
      ? '$viewingMonth 沿用了 ${rule.monthKey} 的预算。\n'
      : '';
  return '$inherited删除后，${rule.monthKey}$end的基础预算将重新计算。'
      '$fallback 后续结转也可能改变。';
}

typedef BudgetChangesApplier = Future<void> Function({
  required List<Budget> upserts,
  List<String> deleteIds,
});

Widget liveBudgetEditor(
    FinanceRepository initialRepository,
    Budget? source,
    Widget Function(
            FinanceRepository repository, Future<void> Function(Budget) persist)
        editor) {
  return Consumer(builder: (context, ref, _) {
    final repository =
        ref.watch(financeRepositoryProvider).valueOrNull ?? initialRepository;
    return editor(
        repository,
        (budget) => ref
            .read(budgetMutationsProvider.notifier)
            .addBudget(budget, expectedSourceId: source?.id));
  });
}

Widget liveBudgetPlanEditor(
    FinanceRepository initialRepository,
    Budget? source,
    Widget Function(
      FinanceRepository repository,
      Future<void> Function(Budget) persist,
      BudgetChangesApplier applyChanges,
    ) editor) {
  return Consumer(builder: (context, ref, _) {
    final repository =
        ref.watch(financeRepositoryProvider).valueOrNull ?? initialRepository;
    return editor(
      repository,
      (budget) => ref
          .read(budgetMutationsProvider.notifier)
          .addBudget(budget, expectedSourceId: source?.id),
      ({required List<Budget> upserts, List<String> deleteIds = const []}) =>
          ref.read(budgetMutationsProvider.notifier).applyBudgetChanges(
                upserts: upserts,
                deleteIds: deleteIds,
                expectedSourceId: source?.id,
              ),
    );
  });
}

Future<void> saveBudgetDraft(BuildContext context, Budget draft,
    Future<void> Function(Budget)? persist) async {
  try {
    if (persist != null) await persist(draft);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存预算失败：$error')));
    }
    return;
  }
  if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
    Navigator.of(context).pop(draft);
  }
}

Future<void> saveBudgetPlan(
  BuildContext context,
  Budget primary, {
  required List<Budget> upserts,
  List<String> deleteIds = const [],
  BudgetChangesApplier? applyChanges,
  Future<void> Function(Budget)? persist,
}) async {
  try {
    if (applyChanges != null) {
      await applyChanges(upserts: upserts, deleteIds: deleteIds);
    } else if (persist != null) {
      for (final budget in upserts) {
        await persist(budget);
      }
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存预算失败：$error')));
    }
    return;
  }
  if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
    Navigator.of(context).pop(primary);
  }
}
