import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/data/preview_demo_seed.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    hide Account, AssetSnapshot, Budget, Category;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/budget.dart';
import 'package:finance_app/src/core/models/category.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:finance_app/src/core/providers/repository_provider.dart';
import 'package:finance_app/src/core/settings/app_theme_style.dart';
import 'package:finance_app/src/core/theme/finance_theme.dart';
import 'package:finance_app/src/core/utils/month_key.dart';
import 'package:finance_app/src/features/shared/finance_amount_field.dart';
import 'package:finance_app/src/features/transactions/transaction_composer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/amount_entry.dart';

class _FixedRepositoryNotifier extends FinanceRepositoryNotifier {
  _FixedRepositoryNotifier(this._repository);

  final FinanceRepository _repository;

  @override
  Future<FinanceRepository> build() async => _repository;
}

Widget _wrapComposer({
  required FinanceRepository repo,
  required TransactionComposerPage page,
}) =>
    ProviderScope(
      overrides: [
        financeRepositoryProvider
            .overrideWith(() => _FixedRepositoryNotifier(repo)),
      ],
      child: MaterialApp(
        theme: buildFinanceTheme(AppThemeStyle.monochrome),
        home: page,
      ),
    );

void main() {
  testWidgets(
      'v0.11 A+C composer renders two-card layout, sticky footer, and live balance/budget impact transitions',
      (tester) async {
    final now = DateTime.now();
    final monthKey = monthKeyFromDate(now);
    const cash = Account(
      id: 'acc-cash',
      name: '主账户',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 2000,
      currentBalance: 2000,
    );
    const savings = Account(
      id: 'acc-save',
      name: '储蓄罐',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 500,
      currentBalance: 500,
    );
    const food = Category(
      id: 'cat-food',
      name: '餐饮',
      type: CategoryType.expense,
    );
    final foodBudget = Budget(
      id: 'b-food',
      categoryId: food.id,
      monthKey: monthKey,
      amount: 1000,
      currency: 'MYR',
      alertThreshold: 0.8,
    );
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = FinanceRepository.fromSnapshot(
      database: db,
      accounts: const [cash, savings],
      categories: const [food],
      budgets: [foodBudget],
    );

    await tester.pumpWidget(
      _wrapComposer(
        repo: repo,
        page: TransactionComposerPage(
          repository: repo,
          onSaveAndContinue: (_) async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Proposal A + C structural widgets are present without scrolling.
    expect(find.byKey(const Key('composer-live-impact-banner')), findsOneWidget);
    expect(find.byKey(const Key('composer-amount-card')), findsOneWidget);
    expect(find.byKey(const Key('composer-details-card')), findsOneWidget);
    expect(find.byKey(const Key('composer-sticky-footer')), findsOneWidget);
    expect(find.byKey(const Key('composer-save-and-continue')), findsOneWidget);
    expect(find.text('保存交易'), findsOneWidget);

    // Initial state: budget healthy (0%).
    expect(find.byKey(const Key('composer-impact-budget-badge')), findsOneWidget);
    expect(find.text('预算健康'), findsOneWidget);

    final amountField = find.descendant(
      of: find.byType(FinanceAmountField).first,
      matching: find.byType(TextField),
    );

    // Enter 250 -> balance preview 2,000 -> 1,750, budget still healthy (25%).
    await enterAmount(tester, amountField, '250');
    await tester.pumpAndSettle();
    expect(find.text('MYR 1,750'), findsOneWidget);
    expect(find.text('预算健康'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);

    // Enter 850 -> warning threshold reached (85% >= 80%).
    await enterAmount(tester, amountField, '850');
    await tester.pumpAndSettle();
    expect(find.text('MYR 1,150'), findsOneWidget);
    expect(find.text('接近预警'), findsOneWidget);
    expect(find.text('85%'), findsOneWidget);

    // Enter 1200 -> overspend (120%).
    await enterAmount(tester, amountField, '1200');
    await tester.pumpAndSettle();
    expect(find.text('MYR 800'), findsOneWidget);
    expect(find.text('预计超支'), findsOneWidget);
    expect(find.text('120%'), findsOneWidget);

    // Switching to planned marks balance as unchanged while still reflecting budget.
    await tester.ensureVisible(find.text('预计'));
    await tester.tap(find.text('预计'));
    await tester.pumpAndSettle();
    expect(find.text('预计 · 不改余额'), findsOneWidget);
    expect(find.text('预计超支'), findsOneWidget);

    // Switch back to actual and switch type to transfer to verify dual-account preview.
    await tester.ensureVisible(find.text('已发生'));
    await tester.tap(find.text('已发生'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('转账'));
    await tester.tap(find.text('转账'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('转入账户'));
    await tester.tap(find.text('转入账户'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('储蓄罐 · MYR'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('composer-impact-target-tile')), findsOneWidget);
    expect(find.text('MYR 1,700'), findsOneWidget);
  });

  testWidgets(
      'editing an existing expense avoids double-counting balance and budget impact',
      (tester) async {
    final now = DateTime.now();
    final monthKey = monthKeyFromDate(now);
    const cash = Account(
      id: 'acc-cash',
      name: '主账户',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 1000,
      currentBalance: 700,
    );
    const food = Category(
      id: 'cat-food',
      name: '餐饮',
      type: CategoryType.expense,
    );
    final existing = FinanceTransaction(
      id: 'tx-existing',
      type: TransactionType.expense,
      accountId: cash.id,
      categoryId: food.id,
      amount: 300,
      currency: 'MYR',
      recordDate: now,
      transactionDate: now,
      status: TransactionStatus.actual,
    );
    final foodBudget = Budget(
      id: 'b-food',
      categoryId: food.id,
      monthKey: monthKey,
      amount: 1000,
      currency: 'MYR',
    );
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = FinanceRepository.fromSnapshot(
      database: db,
      accounts: const [cash],
      categories: const [food],
      budgets: [foodBudget],
      transactions: [existing],
    );

    await tester.pumpWidget(
      _wrapComposer(
        repo: repo,
        page: TransactionComposerPage(
          repository: repo,
          draft: existing,
          editExisting: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Base before this tx is 1,000; with current 300 it stays 700 (not 400) and 30% (not 60%).
    final balanceTile = find.byKey(const Key('composer-impact-balance-tile'));
    expect(
      find.descendant(of: balanceTile, matching: find.text('MYR 1,000')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: balanceTile, matching: find.text('MYR 700')),
      findsOneWidget,
    );
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('预算健康'), findsOneWidget);

    // Sticky footer shows delete and save buttons directly.
    expect(find.text('删除交易'), findsOneWidget);
    expect(find.text('保存修改'), findsWidgets);
  });

  test('seedPreviewDemoDataIfEmpty populates realistic valued ledger idempotently',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final empty = await FinanceRepository.load(db);
    final seeded = await seedPreviewDemoDataIfEmpty(
      empty,
      now: DateTime(2026, 12, 29),
    );

    expect(seeded.accounts.length, 6);
    expect(seeded.categories.length, 12);
    expect(seeded.budgets.length, 6);
    expect(seeded.transactions.length, greaterThanOrEqualTo(20));
    expect(seeded.snapshots.length, 6);
    expect(seeded.transactionTemplates.length, 4);
    expect(seeded.budgetMonthIsValued('2026-12'), isTrue);

    // Calling a second time is a no-op and preserves exact counts.
    final again = await seedPreviewDemoDataIfEmpty(
      seeded,
      now: DateTime(2026, 12, 29),
    );
    expect(again.transactions.length, seeded.transactions.length);
  });
}
