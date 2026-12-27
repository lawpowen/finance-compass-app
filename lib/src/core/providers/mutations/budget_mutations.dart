import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/budget.dart';
import '../repository_provider.dart';

/// Budget CRUD operations.
///
/// Wraps [FinanceRepository] budget methods and refreshes the global
/// repository state after every write.
class BudgetMutations extends Notifier<void> {
  @override
  void build() {}

  FinanceRepositoryNotifier get _repoNotifier =>
      ref.read(financeRepositoryProvider.notifier);

  /// Creates or updates a budget (upsert by id, or by category+monthKey).
  Future<void> addBudget(Budget budget, {String? expectedSourceId}) =>
      applyBudgetChanges(
          upserts: [budget], expectedSourceId: expectedSourceId);

  /// Atomically upserts and/or deletes budget rules in one transaction.
  Future<void> applyBudgetChanges({
    List<Budget> upserts = const [],
    List<String> deleteIds = const [],
    String? expectedSourceId,
  }) async {
    await _repoNotifier.mutate((repository) {
      if (expectedSourceId != null &&
          !repository.budgets.any((item) => item.id == expectedSourceId)) {
        throw StateError('此预算规则已被删除，请返回预算列表。');
      }
      return repository.applyBudgetChanges(
          upserts: upserts, deleteIds: deleteIds);
    });
  }

  /// Deletes a budget by its id.
  Future<void> deleteBudget(String budgetId) async {
    await _repoNotifier
        .mutate((repository) => repository.deleteExistingBudget(budgetId));
  }
}

/// Provider for budget CRUD mutations.
final budgetMutationsProvider = NotifierProvider<BudgetMutations, void>(
    BudgetMutations.new,
    dependencies: [financeRepositoryProvider]);
