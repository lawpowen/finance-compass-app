import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    show AppDatabase;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/category.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:finance_app/src/core/providers/repository_provider.dart';
import 'package:finance_app/src/core/settings/app_theme_style.dart';
import 'package:finance_app/src/core/theme/finance_theme.dart';
import 'package:finance_app/src/features/accounts/credit_card_detail_screen.dart';
import 'package:finance_app/src/features/categories/category_manage_screen.dart';
import 'package:finance_app/src/features/transactions/transactions_v2_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('mobile ledger pages display names exactly as entered',
      (tester) async {
    tester.view.physicalSize = const Size(390, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    var repo = await FinanceRepository.load(db);
    const card = Account(
        id: 'credit-9087',
        name: 'Maybank Field Card',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        note: 'renewed 2026-01',
        statementDay: 10,
        paymentDueDay: 25,
        creditLimit: 1000);
    repo = await repo.addAccount(card);
    repo = await repo.addCategory(const Category(
        id: 'my-food', name: 'Food for rescues', type: CategoryType.expense));
    repo = await repo.addTransaction(FinanceTransaction(
        id: 'purchase',
        type: TransactionType.expense,
        accountId: card.id,
        categoryId: 'my-food',
        merchant: 'Shelter',
        currency: 'MYR',
        amount: 17,
        transactionDate: DateTime.now()));
    final container = ProviderContainer(overrides: [
      financeRepositoryProvider
          .overrideWith(() => _TestRepositoryNotifier(repo)),
    ]);
    addTearDown(container.dispose);
    Future<void> page(Widget widget) async {
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: buildFinanceTheme(AppThemeStyle.abyss),
              home: Scaffold(body: widget))));
      await tester.pumpAndSettle();
    }

    await page(TransactionsV2Screen(repository: repo));
    expect(find.text('Maybank Field Card · Food for rescues'), findsOneWidget);
    await page(CategoryManageScreen(repository: repo));
    expect(find.text('Food for rescues'), findsOneWidget);
    await page(CreditCardDetailScreen(repository: repo, account: card));
    expect(find.text('Maybank Field Card'), findsOneWidget);
    expect(find.textContaining('····'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TWD ledger totals and USD transaction presets keep their own units',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    repository = await repository.updateExchangeRates(
      {'TWD': 1, 'USD': 32, 'MYR': 7, 'CNY': 4.5},
      ['TWD', 'USD', 'MYR', 'CNY'],
    );
    for (final currency in ['TWD', 'USD']) {
      repository = await repository.addAccount(
        Account(
          id: currency,
          name: '$currency Cash',
          accountType: AccountType.cash,
          reportGroup: ReportGroup.cash,
          currency: currency,
          currentBalance: 1000,
        ),
      );
    }
    final now = DateTime.now();
    final localExpense = FinanceTransaction(
      id: 'local-expense',
      type: TransactionType.expense,
      accountId: 'TWD',
      amount: 64,
      currency: 'TWD',
      transactionDate: DateTime(now.year, now.month, 1),
    );
    final usdExpense = FinanceTransaction(
      id: 'foreign-expense',
      type: TransactionType.expense,
      accountId: 'USD',
      amount: 12.5,
      currency: 'USD',
      transactionDate: DateTime(now.year, now.month, 1),
      merchant: 'Foreign purchase',
    );
    repository = await repository.addTransactions([localExpense, usdExpense]);
    repository = await repository.addTransactionTemplate(
      name: 'USD template',
      transaction: usdExpense,
    );
    repository = await repository.addRecurringTransactionRule(
      name: 'USD recurring payment',
      transaction: FinanceTransaction(
        id: 'rule-draft',
        type: TransactionType.expense,
        accountId: 'USD',
        amount: 12.5,
        currency: 'USD',
        transactionDate: DateTime(now.year, now.month + 1, 1),
        status: TransactionStatus.planned,
      ),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        financeRepositoryProvider
            .overrideWith(() => _TestRepositoryNotifier(repository)),
      ],
      child: MaterialApp(
        theme: buildFinanceTheme(AppThemeStyle.monochrome),
        home: Scaffold(body: TransactionsV2Screen(repository: repository)),
      ),
    ));
    await tester.pumpAndSettle();

    expect(_selectedBasisValue(tester), '- TWD 464');
    expect(find.text('支出 TWD 464'), findsOneWidget);
    expect(find.text('- USD 12.50'), findsOneWidget);
    expect(find.text('- TWD 64.00'), findsOneWidget);

    await tester.tap(find.text('快捷模板'));
    await tester.pumpAndSettle();
    expect(find.text('USD 12.50'), findsOneWidget);
    await tester.tap(find.text('管理模板'));
    await tester.pumpAndSettle();
    expect(find.text('USD 12.50'), findsOneWidget);
    await tester.tap(find.text('USD template'));
    await tester.pumpAndSettle();
    expect(find.text('USD 12.50'), findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('快捷模板'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('周期计划'));
    await tester.pumpAndSettle();
    expect(find.text('USD 12.50'), findsOneWidget);
    await tester.tap(find.text('USD recurring payment'));
    await tester.pumpAndSettle();
    expect(find.text('USD 12.50'), findsOneWidget);
    expect(find.text('USD 12.50 · USD Cash'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('three calculation bases use distinct financial scopes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    repository = await repository.addAccount(
      const Account(
        id: 'cash',
        name: '现金账户',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 1000,
      ),
    );
    repository = await repository.addAccount(
      const Account(
        id: 'credit',
        name: '信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
    );
    final now = DateTime.now();
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'cash-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
      ),
      FinanceTransaction(
        id: 'card-expense',
        type: TransactionType.expense,
        accountId: 'credit',
        amount: 300,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 3),
      ),
      FinanceTransaction(
        id: 'repayment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'credit',
        amount: 200,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 4),
      ),
      FinanceTransaction(
        id: 'planned-cash-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 40,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 5),
        status: TransactionStatus.planned,
      ),
      FinanceTransaction(
        id: 'planned-card-expense',
        type: TransactionType.expense,
        accountId: 'credit',
        amount: 50,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 6),
        status: TransactionStatus.planned,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.abyss)
              .copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_selectedBasisValue(tester), '- MYR 400');

    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-option-account-cash');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(_selectedBasisValue(tester), '- MYR 100');
    expect(find.text('支出 MYR 100'), findsOneWidget);
    expect(_pillLabel('account', '现金账户'), findsOneWidget);

    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-clear');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(_selectedBasisValue(tester), '- MYR 400');
    expect(_pillLabel('account', '全部账户'), findsOneWidget);

    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    expect(find.text('实际现金'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 300');
    expect(find.text('已知流出 MYR 300'), findsOneWidget);
    expect(find.text('尚未安排 MYR 0'), findsOneWidget);
    expect(find.byKey(const Key('monthly-funding-need-note')), findsOneWidget);

    await tester.tap(find.byKey(const Key('basis-card-committed')));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 100');
    expect(find.text('偿还抵扣 MYR 200'), findsOneWidget);

    await tester.tap(find.text('包含预计'));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 150');
    expect(find.text('新增承诺 MYR 350'), findsOneWidget);
  });

  testWidgets('actual and planned scope survives the desktop ledger layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    repository = await repository.addAccount(
      const Account(
        id: 'cash',
        name: '现金账户',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 1000,
      ),
    );
    repository = await repository.addCategory(
      const Category(
        id: 'daily',
        name: '日常',
        type: CategoryType.expense,
      ),
    );
    final now = DateTime.now();
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'actual-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        categoryId: 'daily',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
        status: TransactionStatus.actual,
        merchant: '已发生消费',
        description: '收据备注',
      ),
      FinanceTransaction(
        id: 'planned-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        categoryId: 'daily',
        amount: 40,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 3),
        status: TransactionStatus.planned,
        merchant: '预计消费',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.abyss,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已发生消费'), findsOneWidget);
    expect(find.text('预计消费'), findsNothing);
    expect(find.text('支出 MYR 100'), findsOneWidget);

    await tester.tap(find.text('包含预计'));
    await tester.pumpAndSettle();

    expect(find.text('已发生消费'), findsOneWidget);
    expect(find.text('预计消费'), findsOneWidget);
    expect(find.text('支出 MYR 140'), findsOneWidget);
    expect(find.text('金额'), findsNothing);
    expect(find.text('搜索'), findsNothing);
    expect(find.text('高级筛选'), findsNothing);

    for (final width in [960.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();

      final amountHeader = find.text('金额');
      expect(amountHeader, findsOneWidget);
      final amountEdge = tester.getTopRight(amountHeader).dx;
      expect(tester.getTopRight(find.text('- MYR 100.00')).dx,
          closeTo(amountEdge, 0.5));
      expect(tester.getTopRight(find.text('- MYR 40.00')).dx,
          closeTo(amountEdge, 0.5));
      expect(find.text('收据备注'), findsOneWidget);
      expect(find.text('支出 MYR 140'), findsOneWidget);
      expect(find.text('收入 MYR 0'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('支出 MYR 140')).dx -
            tester.getTopRight(find.text('收入 MYR 0')).dx,
        lessThan(48),
      );
      expect(
        tester.getCenter(find.text('搜索')).dy,
        closeTo(tester.getCenter(find.text('高级筛选')).dy, 0.5),
      );
      expect(tester.getCenter(find.text('快捷模板')).dy,
          lessThan(tester.getCenter(amountHeader).dy));
      expect(tester.getCenter(find.text('记账')).dy,
          lessThan(tester.getCenter(amountHeader).dy));
      expect(tester.takeException(), isNull);
    }

    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('高级筛选'));
    await tester.pumpAndSettle();
    expect(find.text('筛选交易'), findsOneWidget);
    await _tapFilterKey(tester, 'transaction-filter-cancel');

    await tester.longPress(find.text('已发生消费'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 1 笔'), findsOneWidget);
    await tester.tap(find.byTooltip('退出选择'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('预计消费'));
    await tester.pumpAndSettle();
    expect(find.text('编辑交易'), findsOneWidget);
  });

  testWidgets('future month is reachable and its transaction opens editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    repository = await repository.addAccount(
      const Account(
        id: 'cash',
        name: '现金账户',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 1000,
      ),
    );
    repository = await repository.addCategory(
      const Category(
        id: 'insurance',
        name: '保险',
        type: CategoryType.expense,
      ),
    );
    repository = await repository.addAccount(
      const Account(
        id: 'loan',
        name: '车贷',
        accountType: AccountType.loan,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: -70000,
      ),
    );
    final now = DateTime.now();
    final futureDate = DateTime(now.year, now.month + 1, 5);
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'future-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        categoryId: 'insurance',
        amount: 180,
        currency: 'MYR',
        transactionDate: futureDate,
        status: TransactionStatus.planned,
        merchant: '未来保费',
      ),
      FinanceTransaction(
        id: 'future-actual-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        categoryId: 'insurance',
        amount: 60,
        currency: 'MYR',
        transactionDate: DateTime(futureDate.year, futureDate.month, 6),
        status: TransactionStatus.actual,
        merchant: '已确定未来支出',
      ),
      FinanceTransaction(
        id: 'future-loan-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'loan',
        amount: 1316,
        toAmount: 1193.67,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(futureDate.year, futureDate.month, 23),
        status: TransactionStatus.planned,
        merchant: '车贷月供',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.abyss,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
    await tester.pumpAndSettle();

    expect(
        find.text('${futureDate.year}年${futureDate.month}月'), findsOneWidget);
    expect(find.text('未来保费'), findsOneWidget);
    expect(find.text('已确定未来支出'), findsOneWidget);
    expect(find.text('车贷月供'), findsOneWidget);
    expect(find.text('实际现金'), findsOneWidget);
    expect(find.byKey(const Key('monthly-funding-need-card')), findsNothing);
    expect(_selectedBasisValue(tester), '- MYR 240');

    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 1,556');
    expect(find.text('需准备现金'), findsOneWidget);
    expect(find.text('已知流出 MYR 1,556'), findsOneWidget);
    expect(find.text('尚未安排 MYR 0'), findsOneWidget);
    expect(find.byKey(const Key('monthly-funding-need-note')), findsOneWidget);
    expect(find.textContaining('这个总额不会随下方筛选变化'), findsNothing);
    await tester.tap(find.byTooltip('查看实际现金口径说明'));
    await tester.pumpAndSettle();
    expect(find.textContaining('这个总额不会随下方筛选变化'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.textContaining('这个总额不会随下方筛选变化'), findsNothing);

    await tester.ensureVisible(find.text('未来保费'));
    await tester.tap(find.text('未来保费'));
    await tester.pumpAndSettle();
    expect(find.text('编辑交易'), findsOneWidget);
  });

  testWidgets('multi-select filters combine only after apply', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    for (final account in const [
      Account(
        id: 'cash',
        name: '现金账户',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 1000,
      ),
      Account(
        id: 'bank',
        name: '银行账户',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 5000,
      ),
      Account(
        id: 'credit',
        name: '信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }
    for (final category in const [
      Category(id: 'cat-food', name: '餐饮测试', type: CategoryType.expense),
      Category(id: 'cat-travel', name: '旅行测试', type: CategoryType.expense),
      Category(id: 'cat-salary', name: '工资测试', type: CategoryType.income),
    ]) {
      repository = await repository.addCategory(category);
    }
    final now = DateTime.now();
    DateTime day(int value) => DateTime(now.year, now.month, value);
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'cash-food',
        type: TransactionType.expense,
        accountId: 'cash',
        categoryId: 'cat-food',
        amount: 100,
        currency: 'MYR',
        transactionDate: day(2),
        merchant: '现金餐饮',
      ),
      FinanceTransaction(
        id: 'bank-travel',
        type: TransactionType.expense,
        accountId: 'bank',
        categoryId: 'cat-travel',
        amount: 200,
        currency: 'MYR',
        transactionDate: day(2),
        merchant: '银行旅行',
      ),
      FinanceTransaction(
        id: 'credit-food',
        type: TransactionType.expense,
        accountId: 'credit',
        categoryId: 'cat-food',
        amount: 300,
        currency: 'MYR',
        transactionDate: day(3),
        merchant: '信用卡餐饮',
      ),
      FinanceTransaction(
        id: 'bank-salary',
        type: TransactionType.income,
        accountId: 'bank',
        categoryId: 'cat-salary',
        amount: 1000,
        currency: 'MYR',
        transactionDate: day(3),
        merchant: '银行工资',
      ),
      FinanceTransaction(
        id: 'bank-to-credit',
        type: TransactionType.transfer,
        accountId: 'bank',
        toAccountId: 'credit',
        amount: 150,
        currency: 'MYR',
        transactionDate: day(4),
        merchant: '信用卡还款',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.abyss,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 400');

    const fundingNote = Key('monthly-funding-need-note');
    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    final unfilteredFunding = _selectedBasisValue(tester);
    final unfilteredNote = tester.widget<Text>(find.byKey(fundingNote)).data;
    await tester.tap(find.byKey(const Key('basis-card-consumption')));
    await tester.pumpAndSettle();

    // Cancel discards the draft selection.
    await _openFilter(tester, 'account');
    expect(find.text('筛选账户'), findsOneWidget);
    await _tapFilterKey(tester, 'transaction-filter-option-account-cash');
    await _tapFilterKey(tester, 'transaction-filter-option-account-bank');
    await _tapFilterKey(tester, 'transaction-filter-cancel');
    expect(find.text('信用卡餐饮'), findsOneWidget);
    expect(_pillLabel('account', '全部账户'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 400');

    // Two accounts: OR within the account dimension, applied only on Apply.
    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-option-account-cash');
    await _tapFilterKey(tester, 'transaction-filter-option-account-bank');
    expect(_selectedBasisValue(tester), 'MYR 400');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('现金餐饮'), findsOneWidget);
    expect(find.text('银行旅行'), findsOneWidget);
    expect(find.text('银行工资'), findsOneWidget);
    expect(find.text('信用卡还款'), findsOneWidget);
    expect(find.text('信用卡餐饮'), findsNothing);
    expect(_pillLabel('account', '已选 2 个账户'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 700');
    expect(find.text('支出 MYR 300'), findsOneWidget);

    // Monthly funding need stays unfiltered.
    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 450');
    expect(find.text('流入 MYR 1,000'), findsOneWidget);
    final filteredNote = tester.widget<Text>(find.byKey(fundingNote)).data!;
    expect(filteredNote, contains('全月需准备现金 $unfilteredFunding'));
    expect(filteredNote, contains(unfilteredNote!));
    await tester.tap(find.byKey(const Key('basis-card-consumption')));
    await tester.pumpAndSettle();

    // Two types: AND with the account dimension.
    await _openFilter(tester, 'type');
    await _tapFilterKey(tester, 'transaction-filter-option-type-expense');
    await _tapFilterKey(tester, 'transaction-filter-option-type-transfer');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('现金餐饮'), findsOneWidget);
    expect(find.text('银行旅行'), findsOneWidget);
    expect(find.text('信用卡还款'), findsOneWidget);
    expect(find.text('银行工资'), findsNothing);
    expect(find.text('信用卡餐饮'), findsNothing);
    expect(_pillLabel('type', '已选 2 种类型'), findsOneWidget);
    expect(_selectedBasisValue(tester), '- MYR 300');

    // Two categories: uncategorized transfer drops out.
    await _openFilter(tester, 'category');
    await _tapFilterKey(tester, 'transaction-filter-option-category-cat-food');
    await _tapFilterKey(
      tester,
      'transaction-filter-option-category-cat-travel',
    );
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('现金餐饮'), findsOneWidget);
    expect(find.text('银行旅行'), findsOneWidget);
    expect(find.text('信用卡还款'), findsNothing);
    expect(_pillLabel('category', '已选 2 个类别'), findsOneWidget);

    // Advanced filter opens the integrated sheet instead of the legacy page.
    await tester.tap(find.byTooltip('高级筛选'));
    await tester.pumpAndSettle();
    expect(find.text('筛选交易'), findsOneWidget);
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(const Key('transaction-filter-option-account-cash')),
          )
          .value,
      isTrue,
    );
    expect(
      find.byKey(const Key('transaction-filter-option-type-income')),
      findsOneWidget,
    );
    await _tapFilterKey(tester, 'transaction-filter-clear');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('信用卡餐饮'), findsOneWidget);
    expect(find.text('银行工资'), findsOneWidget);
    expect(_pillLabel('account', '全部账户'), findsOneWidget);
    expect(_pillLabel('type', '全部类型'), findsOneWidget);
    expect(_pillLabel('category', '全部类别'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 400');

    // A transfer matches when the selected account is its destination.
    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-option-account-credit');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('信用卡餐饮'), findsOneWidget);
    expect(find.text('信用卡还款'), findsOneWidget);
    expect(find.text('现金餐饮'), findsNothing);
    expect(find.text('银行工资'), findsNothing);
    expect(_pillLabel('account', '信用卡'), findsOneWidget);
    await tester.tap(find.byKey(const Key('basis-card-committed')));
    await tester.pumpAndSettle();
    expect(find.text('新增承诺 MYR 300'), findsOneWidget);
    expect(find.text('偿还抵扣 MYR 150'), findsOneWidget);
  });
  testWidgets(
      'type constrains categories, subtree matches and remote deletions clean both filters and draft',
      (tester) async {
    tester.view.physicalSize = const Size(440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    var repo = await FinanceRepository.load(db);
    repo = await repo.addAccount(const Account(
        id: 'wallet',
        name: 'Wallet',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 500));
    repo = await repo.addAccount(const Account(
        id: 'orphan',
        name: '待移除账户',
        accountType: AccountType.cash,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 0));
    for (final c in const [
      Category(id: 'income', name: '工资类别', type: CategoryType.income),
      Category(id: 'food', name: '餐食', type: CategoryType.expense),
      Category(
          id: 'snack',
          name: '茶点',
          parentId: 'food',
          type: CategoryType.expense),
      Category(
          id: 'drink',
          name: '饮品',
          parentId: 'snack',
          type: CategoryType.expense),
      Category(id: 'other', name: '可删分类', type: CategoryType.expense),
      Category(id: 'xfer', name: '转账类别', type: CategoryType.transfer),
    ]) {
      repo = await repo.addCategory(c);
    }
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, 3);
    repo = await repo.addTransactions([
      FinanceTransaction(
          id: 'salary',
          type: TransactionType.income,
          accountId: 'wallet',
          categoryId: 'income',
          amount: 100,
          currency: 'MYR',
          transactionDate: DateTime(now.year, now.month, 2),
          merchant: '本月入账'),
      FinanceTransaction(
          id: 'tea',
          type: TransactionType.expense,
          accountId: 'wallet',
          categoryId: 'drink',
          amount: -18.75,
          currency: 'MYR',
          transactionDate: day,
          merchant: '茶款冲回'),
    ]);
    repo = await repo.updateExistingCategory(const Category(
        id: 'drink',
        name: '饮品',
        parentId: 'snack',
        type: CategoryType.expense,
        isArchived: true));
    final container = ProviderContainer(overrides: [
      financeRepositoryProvider
          .overrideWith(() => _TestRepositoryNotifier(repo)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.abyss),
          home: Scaffold(body: TransactionsV2Screen(repository: repo)),
        )));
    await tester.pumpAndSettle();
    Finder option(String kind, String id) =>
        find.byKey(Key('transaction-filter-option-$kind-$id'));
    Future<void> choose(String kind, String id) =>
        _tapFilterKey(tester, 'transaction-filter-option-$kind-$id');
    Future<void> apply() => _tapFilterKey(tester, 'transaction-filter-apply');
    await _openFilter(tester, 'type');
    await choose('type', 'income');
    await apply();
    await _openFilter(tester, 'category');
    expect(option('category', 'food'), findsNothing);
    await choose('category', 'income');
    await apply();
    expect(_pillLabel('category', '工资类别'), findsOneWidget);
    await _openFilter(tester, 'type');
    await choose('type', 'expense');
    await choose('type', 'income');
    await apply();
    expect(_pillLabel('category', '全部类别'), findsOneWidget);
    await _openFilter(tester, 'category');
    expect(option('category', 'income'), findsNothing);
    expect(option('category', 'xfer'), findsNothing);
    expect(find.text('餐食 › 茶点 › 饮品 · 已归档'), findsOneWidget);
    await choose('category', 'food');
    await apply();
    expect(find.text('茶款冲回'), findsOneWidget);
    expect(find.text('本月入账'), findsNothing);
    expect(find.textContaining('支 -'), findsOneWidget);

    // On an advanced sheet, changing the draft type updates the category section
    // immediately. Closing without applying leaves the committed selection intact.
    await tester.tap(find.byTooltip('高级筛选'));
    await tester.pumpAndSettle();
    await choose('type', 'income');
    expect(option('category', 'income'), findsOneWidget);
    expect(option('category', 'food'), findsOneWidget);
    expect(option('category', 'xfer'), findsNothing);
    await choose('type', 'expense');
    expect(option('category', 'food'), findsNothing);
    await _tapFilterKey(tester, 'transaction-filter-cancel');
    expect(_pillLabel('category', '餐食'), findsOneWidget);

    await _openFilter(tester, 'category');
    await choose('category', 'food');
    await choose('category', 'other');
    await apply();
    expect(_pillLabel('category', '可删分类'), findsOneWidget);
    await _openFilter(tester, 'category');
    await container
        .read(financeRepositoryProvider.notifier)
        .mutate((r) => r.deleteCategoryIfSafe('other'));
    await tester.pumpAndSettle();
    expect(option('category', 'other'), findsNothing);
    await apply();
    expect(tester.takeException(), isNull);
    expect(_pillLabel('category', '全部类别'), findsOneWidget);
    expect(find.text('茶款冲回'), findsOneWidget);
    await _openFilter(tester, 'account');
    await choose('account', 'orphan');
    await apply();
    expect(_pillLabel('account', '待移除账户'), findsOneWidget);
    await container
        .read(financeRepositoryProvider.notifier)
        .mutate((r) => r.deleteAccountIfSafe('orphan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_pillLabel('account', '全部账户'), findsOneWidget);
    expect(find.text('茶款冲回'), findsOneWidget);
  });

  testWidgets(
      'historical account and type filters scope cash legs and credit movement',
      (tester) async {
    tester.view.physicalSize = const Size(440, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    var repo = await FinanceRepository.load(db);
    for (final id in ['cash-a', 'cash-b', 'credit']) {
      repo = await repo.addAccount(Account(
          id: id,
          name: id,
          accountType:
              id == 'credit' ? AccountType.creditCard : AccountType.cash,
          reportGroup: id == 'credit' ? ReportGroup.credit : ReportGroup.cash,
          currentBalance: id == 'credit' ? -800 : 500,
          currency: 'MYR'));
    }
    final now = DateTime.now();
    final date = DateTime(now.year, now.month - 1, 19);
    repo = await repo.addTransactions([
      FinanceTransaction(
          id: 'internal',
          accountId: 'cash-a',
          toAccountId: 'cash-b',
          amount: 60,
          currency: 'MYR',
          type: TransactionType.transfer,
          transactionDate: date),
      FinanceTransaction(
          id: 'spend',
          accountId: 'credit',
          amount: 125,
          currency: 'MYR',
          type: TransactionType.expense,
          transactionDate: date),
      FinanceTransaction(
          id: 'pay',
          accountId: 'cash-b',
          toAccountId: 'credit',
          amount: 80,
          currency: 'MYR',
          type: TransactionType.transfer,
          transactionDate: date),
    ]);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          financeRepositoryProvider
              .overrideWith(() => _TestRepositoryNotifier(repo)),
        ],
        child: MaterialApp(
            theme: buildFinanceTheme(AppThemeStyle.abyss),
            home: Scaffold(body: TransactionsV2Screen(repository: repo)))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-option-account-cash-b');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    expect(find.text('流入 MYR 60'), findsOneWidget);
    expect(find.text('流出 MYR 80'), findsOneWidget);
    await _tapFilterKey(tester, 'transaction-filter-reset');
    await _openFilter(tester, 'type');
    await _tapFilterKey(tester, 'transaction-filter-option-type-expense');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    await tester.tap(find.byKey(const Key('basis-card-committed')));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 125');
    expect(find.text('筛选欠款净变动'), findsOneWidget);
  });

  testWidgets(
      'actual cash funding need card excludes cash transfers to wealth account',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    final now = DateTime.now();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    for (final account in [
      const Account(
        id: 'cash',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 10000,
        currentBalance: 10000,
      ),
      const Account(
        id: 'wealth',
        name: '理财账户',
        accountType: AccountType.moneyMarketFund,
        reportGroup: ReportGroup.investment,
        currency: 'MYR',
        initialBalance: 3000,
        currentBalance: 3000,
      ),
      const Account(
        id: 'card',
        name: '信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
      Account(
        id: 'loan',
        name: '车贷',
        accountType: AccountType.loan,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        initialBalance: -7200,
        currentBalance: -7200,
        loanPrincipal: 7200,
        loanAnnualInterestRate: 0,
        loanTermMonths: 12,
        loanStartDate: DateTime(previousMonth.year, previousMonth.month, 20),
        loanPaymentDay: 20,
        loanRepaymentMethod: LoanRepaymentMethod.equalInstallment,
        loanQuotedMonthlyPayment: 600,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-bill',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 10),
        description: '上期刷卡',
      ),
      FinanceTransaction(
        id: 'cash-spend',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
        description: '当月现金支出',
      ),
      FinanceTransaction(
        id: 'wealth-transfer',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'wealth',
        amount: 2000,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 3),
        description: '转入理财账户',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.monochrome,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();

    expect(find.text('需准备现金'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 1,100');
    expect(find.text('已知流出 MYR 100'), findsOneWidget);
    expect(find.text('尚未安排 MYR 1,000'), findsOneWidget);

    await tester.tap(find.byTooltip('查看实际现金口径说明'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('不包含转入理财、投资、退休或其他现金账户的资金划转'),
      findsOneWidget,
    );
    expect(find.textContaining('这个总额不会随下方筛选变化。'), findsOneWidget);
  });

  testWidgets(
      'actual cash funding need card excludes card-settled PayLater and shows deferred hint',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    final now = DateTime.now();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    for (final account in const [
      Account(
        id: 'cash',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 10000,
        currentBalance: 10000,
      ),
      Account(
        id: 'card',
        name: '主力信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
      Account(
        id: 'paylater',
        name: 'SPayLater',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 3000,
        statementDay: 25,
        paymentDueDay: 15,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }
    repository =
        await repository.setCreditCardExcludedFromCashFunding('paylater', true);
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-bill',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 10),
        description: '主力卡刷卡',
      ),
      FinanceTransaction(
        id: 'paylater-bill',
        type: TransactionType.expense,
        accountId: 'paylater',
        amount: 260,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 12),
        description: 'PayLater 账单',
      ),
      FinanceTransaction(
        id: 'cash-spend',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
        description: '当月现金支出',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.monochrome,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();

    expect(_selectedBasisValue(tester), 'MYR 500');
    expect(find.text('已知流出 MYR 100'), findsOneWidget);
    expect(find.text('尚未安排 MYR 400'), findsOneWidget);
    final note = tester
        .widget<Text>(find.byKey(const Key('monthly-funding-need-note')))
        .data!;
    expect(note, contains('待转卡 MYR 260'));
  });

  testWidgets(
      'historical month actual cash excludes wealth transfers when unfiltered and includes them when filtered to cash account',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    final now = DateTime.now();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    for (final account in const [
      Account(
        id: 'cash',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 10000,
        currentBalance: 10000,
      ),
      Account(
        id: 'wealth',
        name: '理财账户',
        accountType: AccountType.moneyMarketFund,
        reportGroup: ReportGroup.investment,
        currency: 'MYR',
        initialBalance: 3000,
        currentBalance: 3000,
      ),
      Account(
        id: 'card',
        name: '信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: -400,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'prev-salary',
        type: TransactionType.income,
        accountId: 'cash',
        amount: 3000,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 2),
        description: '工资',
      ),
      FinanceTransaction(
        id: 'prev-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 200,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 5),
        description: '日常支出',
      ),
      FinanceTransaction(
        id: 'prev-card-pay',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'card',
        amount: 400,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 10),
        description: '还信用卡',
      ),
      FinanceTransaction(
        id: 'prev-to-wealth',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'wealth',
        amount: 1000,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 12),
        description: '转入理财',
      ),
      FinanceTransaction(
        id: 'prev-from-wealth',
        type: TransactionType.transfer,
        accountId: 'wealth',
        toAccountId: 'cash',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 15),
        description: '理财赎回',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.monochrome,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to previous (historical) month.
    await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();

    expect(find.text('历史实际流出'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 600');
    expect(find.text('流入 MYR 3,000'), findsOneWidget);
    expect(find.text('流出 MYR 600'), findsOneWidget);

    // Filtering explicitly to the cash account shows all transfers for that account.
    await _openFilter(tester, 'account');
    await _tapFilterKey(tester, 'transaction-filter-option-account-cash');
    await _tapFilterKey(tester, 'transaction-filter-apply');
    expect(find.text('筛选现金流出'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 1,600');
    expect(find.text('流入 MYR 3,500'), findsOneWidget);
    expect(find.text('流出 MYR 1,600'), findsOneWidget);
  });

  testWidgets(
      'credit-to-cash top-up offsets current and historical cash outflow without fake inflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    final now = DateTime.now();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    for (final account in const [
      Account(
        id: 'bank',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 10000,
        currentBalance: 10000,
      ),
      Account(
        id: 'shopee',
        name: 'ShopeePay',
        accountType: AccountType.eWallet,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 0,
        currentBalance: 0,
      ),
      Account(
        id: 'card',
        name: '返现信用卡',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 5000,
        statementDay: 25,
        paymentDueDay: 14,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }

    repository = await repository.addTransactions([
      // Previous month: card bill 400 (due this month) + salary 3000 + top-up 500 + shopee spend 500 + bank spend 100.
      FinanceTransaction(
        id: 'prev-card-bill',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 10),
        description: '上月刷卡',
      ),
      FinanceTransaction(
        id: 'prev-salary',
        type: TransactionType.income,
        accountId: 'bank',
        amount: 3000,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 1),
        description: '上月工资',
      ),
      FinanceTransaction(
        id: 'prev-topup',
        type: TransactionType.transfer,
        accountId: 'card',
        toAccountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 5),
        description: '上月刷卡充钱包',
      ),
      FinanceTransaction(
        id: 'prev-shopee-spend',
        type: TransactionType.expense,
        accountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 6),
        description: '上月钱包消费',
      ),
      FinanceTransaction(
        id: 'prev-bank-spend',
        type: TransactionType.expense,
        accountId: 'bank',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(previousMonth.year, previousMonth.month, 7),
        description: '上月银行消费',
      ),
      // Current month: top-up 500 + shopee spend 500 + bank spend 100.
      FinanceTransaction(
        id: 'cur-topup',
        type: TransactionType.transfer,
        accountId: 'card',
        toAccountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
        description: '本月刷卡充钱包',
      ),
      FinanceTransaction(
        id: 'cur-shopee-spend',
        type: TransactionType.expense,
        accountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 3),
        description: '本月钱包消费',
      ),
      FinanceTransaction(
        id: 'cur-bank-spend',
        type: TransactionType.expense,
        accountId: 'bank',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 4),
        description: '本月银行消费',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWith(
            () => _TestRepositoryNotifier(repository),
          ),
        ],
        child: MaterialApp(
          theme: buildFinanceTheme(
            AppThemeStyle.monochrome,
          ).copyWith(splashFactory: NoSplash.splashFactory),
          home: Scaffold(body: TransactionsV2Screen(repository: repository)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Current month: due card bill = 400 (prev spend) + 500 (prev top-up) = 900;
    // current month knownCashOutflow = 100 (500 shopee spend offset by 500 top-up).
    await tester.tap(find.byKey(const Key('basis-card-cash')));
    await tester.pumpAndSettle();
    expect(_selectedBasisValue(tester), 'MYR 1,000');
    expect(find.text('已知流出 MYR 100'), findsOneWidget);
    expect(find.text('尚未安排 MYR 900'), findsOneWidget);

    // Historical month (previous month): inflow 3,000 (not 3,500), outflow 100 (not 600).
    await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('历史实际流出'), findsOneWidget);
    expect(_selectedBasisValue(tester), 'MYR 100');
    expect(find.text('流入 MYR 3,000'), findsOneWidget);
    expect(find.text('流出 MYR 100'), findsOneWidget);
  });
}

String _selectedBasisValue(WidgetTester tester) {
  return tester
      .widget<Text>(find.byKey(const Key('transaction-basis-selected-value')))
      .data!;
}

Future<void> _openFilter(WidgetTester tester, String dimension) async {
  final pill = find.byKey(Key('transaction-filter-$dimension'));
  await tester.ensureVisible(pill);
  await tester.tap(pill);
  await tester.pumpAndSettle();
}

Future<void> _tapFilterKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _pillLabel(String dimension, String label) => find.descendant(
      of: find.byKey(Key('transaction-filter-$dimension')),
      matching: find.text(label),
    );

class _TestRepositoryNotifier extends FinanceRepositoryNotifier {
  _TestRepositoryNotifier(this.repository);

  final FinanceRepository repository;

  @override
  Future<FinanceRepository> build() async => repository;
}
