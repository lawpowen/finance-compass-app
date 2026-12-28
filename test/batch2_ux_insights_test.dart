import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    hide Account, AssetSnapshot, Budget, Category;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/category.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:finance_app/src/core/providers/repository_provider.dart';
import 'package:finance_app/src/core/settings/app_settings_controller.dart';
import 'package:finance_app/src/core/settings/app_theme_style.dart';
import 'package:finance_app/src/core/theme/finance_theme.dart';
import 'package:finance_app/src/features/dashboard/dashboard_v2_screen.dart';
import 'package:finance_app/src/features/home/home_screen.dart';
import 'package:finance_app/src/features/reports/reports_v2_screen.dart';
import 'package:finance_app/src/features/transactions/transaction_composer_page.dart';
import 'package:finance_app/src/features/transactions/transaction_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedRepositoryNotifier extends FinanceRepositoryNotifier {
  _FixedRepositoryNotifier(this._repository);

  final FinanceRepository _repository;

  @override
  Future<FinanceRepository> build() async => _repository;
}

void main() {
  testWidgets(
      'composer supports one-tap template chips, frequency-ranked quick categories, and save-and-continue',
      (tester) async {
    final now = DateTime.now();
    const cash = Account(
      id: 'acc-cash',
      name: '主卡',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 1000,
      currentBalance: 1000,
    );
    final categories = [
      for (var i = 1; i <= 7; i++)
        Category(
          id: 'cat-$i',
          name: '普通分类$i',
          type: CategoryType.expense,
        ),
      const Category(
        id: 'cat-freq',
        name: '高频餐饮',
        type: CategoryType.expense,
      ),
    ];
    final recentFrequent = [
      for (var i = 0; i < 4; i++)
        FinanceTransaction(
          id: 'tx-freq-$i',
          type: TransactionType.expense,
          accountId: cash.id,
          categoryId: 'cat-freq',
          amount: 15,
          currency: 'MYR',
          recordDate: now.subtract(Duration(days: i + 1)),
          transactionDate: now.subtract(Duration(days: i + 1)),
          status: TransactionStatus.actual,
        ),
    ];
    final template = TransactionTemplate(
      id: 'tpl-lunch',
      name: '工作午餐',
      type: TransactionType.expense,
      accountId: cash.id,
      categoryId: 'cat-freq',
      amount: 18.5,
      currency: 'MYR',
      status: TransactionStatus.actual,
      merchant: '食堂',
      description: '午饭',
    );
    final repo = FinanceRepository.fromSnapshot(
      database: AppDatabase(),
      accounts: const [cash],
      categories: categories,
      transactions: recentFrequent,
      transactionTemplates: [template],
    );

    final savedBatches = <TransactionFormResult>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider
              .overrideWith(() => _FixedRepositoryNotifier(repo)),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.monochrome),
          home: TransactionComposerPage(
            repository: repo,
            onSaveAndContinue: (result) async {
              savedBatches.add(result);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Frequency-ranked category 'cat-freq' (index 8 originally) is promoted into the quick strip.
    expect(find.byKey(const Key('composer-quick-category-cat-freq')),
        findsOneWidget);

    // One-tap quick template chip populates amount & merchant directly.
    final tplChip = find.byKey(const Key('composer-quick-template-tpl-lunch'));
    expect(tplChip, findsOneWidget);
    await tester.tap(tplChip);
    await tester.pumpAndSettle();
    expect(find.text('18.50'), findsWidgets);
    expect(find.text('食堂'), findsOneWidget);

    // Save and continue persists without closing composer and clears amount.
    final saveContinueButton =
        find.byKey(const Key('composer-save-and-continue'));
    await tester.scrollUntilVisible(
      saveContinueButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(saveContinueButton);
    await tester.pumpAndSettle();

    expect(savedBatches.length, 1);
    expect(savedBatches.first.transactions.single.amount, closeTo(18.5, 1e-6));
    expect(find.byKey(const Key('composer-saved-count-badge')), findsOneWidget);
    expect(find.text('已连记 1 笔'), findsOneWidget);
    expect(find.text('已保存第 1 笔，可继续记下一笔'), findsOneWidget);
  });

  testWidgets('Dashboard and Reports display month-over-month comparison insights',
      (tester) async {
    final now = DateTime.now();
    final prevMonth = DateTime(now.year, now.month - 1, 15);
    final thisMonth = DateTime(now.year, now.month, 2);
    const cash = Account(
      id: 'acc-cash',
      name: '银行卡',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 5000,
      currentBalance: 8500,
    );
    const food = Category(
      id: 'cat-food',
      name: '餐饮',
      type: CategoryType.expense,
    );
    final repo = FinanceRepository.fromSnapshot(
      database: AppDatabase(),
      accounts: const [cash],
      categories: const [food],
      transactions: [
        FinanceTransaction(
          id: 'tx-prev-inc',
          type: TransactionType.income,
          accountId: cash.id,
          amount: 4000,
          currency: 'MYR',
          recordDate: prevMonth,
          transactionDate: prevMonth,
          status: TransactionStatus.actual,
        ),
        FinanceTransaction(
          id: 'tx-prev-exp',
          type: TransactionType.expense,
          accountId: cash.id,
          categoryId: food.id,
          amount: 2000,
          currency: 'MYR',
          recordDate: prevMonth,
          transactionDate: prevMonth,
          status: TransactionStatus.actual,
        ),
        FinanceTransaction(
          id: 'tx-cur-inc',
          type: TransactionType.income,
          accountId: cash.id,
          amount: 5000,
          currency: 'MYR',
          recordDate: thisMonth,
          transactionDate: thisMonth,
          status: TransactionStatus.actual,
        ),
        FinanceTransaction(
          id: 'tx-cur-exp',
          type: TransactionType.expense,
          accountId: cash.id,
          categoryId: food.id,
          amount: 1500,
          currency: 'MYR',
          recordDate: thisMonth,
          transactionDate: thisMonth,
          status: TransactionStatus.actual,
        ),
      ],
    );

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider
              .overrideWith(() => _FixedRepositoryNotifier(repo)),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.monochrome),
          home: Scaffold(body: DashboardV2Screen(repository: repo)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dashboard-kpi-income-mom')), findsOneWidget);
    expect(find.text('较上月 +25%'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-kpi-expense-mom')), findsOneWidget);
    expect(find.text('较上月 -25%'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider
              .overrideWith(() => _FixedRepositoryNotifier(repo)),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.monochrome),
          home: Scaffold(body: ReportsV2Screen(repository: repo)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reports-mom-summary')), findsOneWidget);
    expect(find.textContaining('本月环比：'), findsOneWidget);
  });

  testWidgets('HomeScreen supports 1-6 tab shortcuts and N to open quick composer',
      (tester) async {
    const cash = Account(
      id: 'acc-cash',
      name: '现金账户',
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 1000,
      currentBalance: 1000,
    );
    final repo = FinanceRepository.fromSnapshot(
      database: AppDatabase(),
      accounts: const [cash],
    );
    final settingsController = AppSettingsController();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider
              .overrideWith(() => _FixedRepositoryNotifier(repo)),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.monochrome),
          home: HomeScreen(settingsController: settingsController),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.digit4);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.digit4);
    await tester.pumpAndSettle();
    expect(find.text('预算分配'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyN);
    await tester.pumpAndSettle();
    expect(find.byType(TransactionComposerPage), findsOneWidget);
  });
}
