import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    show AppDatabase;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:finance_app/src/core/providers/mutations/transaction_mutations.dart';
import 'package:finance_app/src/core/providers/repository_provider.dart';
import 'package:finance_app/src/core/settings/app_theme_style.dart';
import 'package:finance_app/src/core/settings/app_settings_controller.dart';
import 'package:finance_app/src/core/theme/finance_theme.dart';
import 'package:finance_app/src/features/home/home_screen.dart';
import 'package:finance_app/src/features/transactions/transaction_composer_page.dart';
import 'package:finance_app/src/features/transactions/transaction_form_dialog.dart';
import 'package:flutter/material.dart';
import 'package:finance_app/src/features/shared/finance_amount_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/amount_entry.dart';

void main() {
  test('actual cash transfer updates both stored and displayed balances',
      () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await _repositoryWithCashAccounts(database);

    repository = await repository.addTransaction(
      FinanceTransaction(
        id: 'cash-transfer',
        type: TransactionType.transfer,
        accountId: 'source',
        toAccountId: 'target',
        amount: 250,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 7, 20),
        status: TransactionStatus.actual,
      ),
    );

    expect(_balance(repository, 'source'), 750);
    expect(_balance(repository, 'target'), 350);
    expect(
      repository.accountBalanceAt('source', DateTime(2026, 7, 31)),
      750,
    );
    expect(
      repository.accountBalanceAt('target', DateTime(2026, 7, 31)),
      350,
    );

    final reloaded = await FinanceRepository.load(database);
    expect(_balance(reloaded, 'source'), 750);
    expect(_balance(reloaded, 'target'), 350);
  });

  test('legacy zero receiving amount still credits same-currency target',
      () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await _repositoryWithCashAccounts(database);

    repository = await repository.addTransaction(
      FinanceTransaction(
        id: 'legacy-zero-transfer',
        type: TransactionType.transfer,
        accountId: 'source',
        toAccountId: 'target',
        amount: 500,
        currency: 'MYR',
        toAmount: 0,
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 7, 19),
        status: TransactionStatus.actual,
      ),
    );

    expect(_balance(repository, 'source'), 500);
    expect(_balance(repository, 'target'), 600);
    expect(repository.transactions.single.transferInAmount, 500);
    final restored = await repository.restoreSyncedSnapshot(
      await repository.buildJsonSnapshotPayload(),
    );
    expect(_balance(restored, 'source'), 500);
    expect(_balance(restored, 'target'), 600);
  });

  test('cash transfer mutation publishes the receiving balance immediately',
      () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = await _repositoryWithCashAccounts(database);
    final container = ProviderContainer(
      overrides: [
        financeRepositoryProvider.overrideWith(
          () => _TestRepositoryNotifier(repository),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(financeRepositoryProvider.future);
    await container.read(transactionMutationsProvider.notifier).addTransaction(
          FinanceTransaction(
            id: 'provider-cash-transfer',
            type: TransactionType.transfer,
            accountId: 'source',
            toAccountId: 'target',
            amount: 250,
            currency: 'MYR',
            toCurrency: 'MYR',
            transactionDate: DateTime(2026, 7, 20),
            status: TransactionStatus.actual,
          ),
        );

    final refreshed = await container.read(financeRepositoryProvider.future);
    expect(_balance(refreshed, 'source'), 750);
    expect(_balance(refreshed, 'target'), 350);
  });

  testWidgets('new composer saves the selected receiving cash account',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await _repositoryWithCashAccounts(database);
    TransactionFormResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AppThemeStyle.abyss)
            .copyWith(splashFactory: NoSplash.splashFactory),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                result =
                    await Navigator.of(context).push<TransactionFormResult>(
                  MaterialPageRoute(
                    builder: (_) => TransactionComposerPage(
                      repository: repository,
                    ),
                  ),
                );
              },
              child: const Text('新增转账'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('新增转账'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    await enterAmount(tester, find.byType(TextField).first, '250');
    await tester.ensureVisible(find.text('转入账户'));
    await tester.tap(find.text('转入账户'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('现金账户 B'));
    await tester.pumpAndSettle();
    final receivingField = tester
        .widget<FinanceAmountField>(find.byType(FinanceAmountField).at(1));
    expect(receivingField.controller.text, '250.00');
    expect(receivingField.readOnly, isTrue);
    await tester.ensureVisible(find.text('保存交易'));
    await tester.tap(find.text('保存交易'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    final transfer = result!.transactions.single;
    expect(transfer.type, TransactionType.transfer);
    expect(transfer.status, TransactionStatus.actual);
    expect(transfer.accountId, 'source');
    expect(transfer.toAccountId, 'target');
    expect(transfer.amount, 250);
    expect(transfer.toAmount, isNull);

    repository = await repository.addTransaction(transfer);
    expect(_balance(repository, 'source'), 750);
    expect(_balance(repository, 'target'), 350);
  });

  testWidgets('new composer converts and allows overriding target currency',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await _repositoryWithCashAccounts(
      database,
      targetCurrency: 'TWD',
    );
    TransactionFormResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AppThemeStyle.abyss)
            .copyWith(splashFactory: NoSplash.splashFactory),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                result =
                    await Navigator.of(context).push<TransactionFormResult>(
                  MaterialPageRoute(
                    builder: (_) => TransactionComposerPage(
                      repository: repository,
                    ),
                  ),
                );
              },
              child: const Text('新增跨币种转账'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('新增跨币种转账'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();
    await enterAmount(tester, find.byType(TextField).first, '250');
    await tester.ensureVisible(find.text('转入账户'));
    await tester.tap(find.text('转入账户'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('现金账户 B'));
    await tester.pumpAndSettle();

    final receivingField = tester
        .widget<FinanceAmountField>(find.byType(FinanceAmountField).at(1));
    expect(receivingField.controller.text, '1785.71');
    expect(receivingField.readOnly, isFalse);
    final conversion = find.byTooltip('查看转入金额说明');
    expect(find.textContaining('1 MYR = 7.1429 TWD'), findsNothing);
    await tester.ensureVisible(conversion);
    await tester.tap(conversion);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 MYR = 7.1429 TWD'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    await enterAmount(tester, find.byType(TextField).at(1), '1800');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('保存交易'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存交易'));
    await tester.pumpAndSettle();

    final transfer = result!.transactions.single;
    expect(transfer.amount, 250);
    expect(transfer.currency, 'MYR');
    expect(transfer.toAmount, 1800);
    expect(transfer.toCurrency, 'TWD');

    repository = await repository.addTransaction(transfer);
    expect(_balance(repository, 'source'), 750);
    expect(_balance(repository, 'target'), 1900);
  });

  testWidgets('account overview refreshes both sides of a live cash transfer',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = await _repositoryWithCashAccounts(
      database,
      sourceName: 'Grab',
      targetName: 'UOB One',
    );
    final container = ProviderContainer(
      overrides: [
        financeRepositoryProvider.overrideWith(
          () => _TestRepositoryNotifier(repository),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildFinanceTheme(AppThemeStyle.abyss)
              .copyWith(splashFactory: NoSplash.splashFactory),
          home: HomeScreen(settingsController: AppSettingsController()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('账户').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('现金').last);
    await tester.pumpAndSettle();
    expect(find.text('MYR 1,000.00'), findsOneWidget);
    expect(find.text('MYR 100.00'), findsOneWidget);

    await container.read(transactionMutationsProvider.notifier).addTransaction(
          FinanceTransaction(
            id: 'grab-to-uob-one',
            type: TransactionType.transfer,
            accountId: 'source',
            toAccountId: 'target',
            amount: 250,
            currency: 'MYR',
            toCurrency: 'MYR',
            transactionDate: DateTime(2026, 7, 20),
            status: TransactionStatus.actual,
          ),
        );
    await tester.pumpAndSettle();

    expect(find.text('MYR 750.00'), findsOneWidget);
    expect(find.text('MYR 350.00'), findsOneWidget);
  });

  testWidgets(
      'cross-currency transfer auto-calculates source TWD when only target MYR is entered',
      (tester) async {
    tester.view.physicalSize = const Size(480, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    repository = await repository.addAccount(const Account(
      id: 'twd-source',
      name: '台币账户',
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'TWD',
      currentBalance: 50000,
    ));
    repository = await repository.addAccount(const Account(
      id: 'myr-target',
      name: '马币账户',
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      currentBalance: 1000,
    ));
    TransactionFormResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AppThemeStyle.abyss)
            .copyWith(splashFactory: NoSplash.splashFactory),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                result =
                    await Navigator.of(context).push<TransactionFormResult>(
                  MaterialPageRoute(
                    builder: (_) => TransactionComposerPage(
                      repository: repository,
                    ),
                  ),
                );
              },
              child: const Text('新增台币转马币'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('新增台币转马币'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('转账').first);
    await tester.pumpAndSettle();

    // Select MYR target account without entering any TWD source amount first.
    await tester.ensureVisible(find.text('转入账户'));
    await tester.tap(find.text('转入账户'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('马币账户'));
    await tester.pumpAndSettle();

    final sourceField = tester
        .widget<FinanceAmountField>(find.byType(FinanceAmountField).at(0));
    final targetField = tester
        .widget<FinanceAmountField>(find.byType(FinanceAmountField).at(1));
    expect(sourceField.controller.text, isEmpty);

    // Enter 2000 MYR in target -> source TWD auto-calculates to 14285.71.
    await enterAmount(tester, find.byType(TextField).at(1), '2000');
    await tester.pumpAndSettle();
    expect(targetField.controller.text, '2000.00');
    expect(sourceField.controller.text, '14285.71');

    // Editing target to 2500 MYR keeps auto-updating source TWD to 17857.14.
    await enterAmount(tester, find.byType(TextField).at(1), '2500');
    await tester.pumpAndSettle();
    expect(sourceField.controller.text, '17857.14');

    // Manually overriding source TWD keeps target MYR intact.
    await enterAmount(tester, find.byType(TextField).at(0), '17900');
    await tester.pumpAndSettle();
    expect(sourceField.controller.text, '17900.00');
    expect(targetField.controller.text, '2500.00');

    // Tapping 重新换算 recalculates source TWD from the anchored target MYR.
    await tester.ensureVisible(find.text('重新换算'));
    await tester.tap(find.text('重新换算'));
    await tester.pumpAndSettle();
    expect(sourceField.controller.text, '17857.14');
    expect(targetField.controller.text, '2500.00');

    await tester.ensureVisible(find.text('保存交易'));
    await tester.tap(find.text('保存交易'));
    await tester.pumpAndSettle();

    final transfer = result!.transactions.single;
    expect(transfer.currency, 'TWD');
    expect(transfer.amount, 17857.14);
    expect(transfer.toCurrency, 'MYR');
    expect(transfer.toAmount, 2500);
  });
}

Future<FinanceRepository> _repositoryWithCashAccounts(
  AppDatabase database, {
  String sourceName = '现金账户 A',
  String targetName = '现金账户 B',
  String targetCurrency = 'MYR',
}) async {
  var repository = await FinanceRepository.load(database);
  for (final account in [
    Account(
      id: 'source',
      name: sourceName,
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      currentBalance: 1000,
    ),
    Account(
      id: 'target',
      name: targetName,
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: targetCurrency,
      currentBalance: 100,
    ),
  ]) {
    repository = await repository.addAccount(account);
  }
  return repository;
}

double _balance(FinanceRepository repository, String accountId) =>
    repository.accounts
        .firstWhere((account) => account.id == accountId)
        .currentBalance;

class _TestRepositoryNotifier extends FinanceRepositoryNotifier {
  _TestRepositoryNotifier(this.repository);

  final FinanceRepository repository;

  @override
  Future<FinanceRepository> build() async => repository;
}
