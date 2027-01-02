import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    show AppDatabase;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/category.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('database creates performance secondary indexes on open', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.fetchAccounts();

    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
        )
        .get();
    final names = rows.map((row) => row.read<String>('name')).toSet();

    expect(
      names,
      containsAll(const [
        'idx_transactions_date',
        'idx_transactions_account_date',
        'idx_transactions_to_account_date',
        'idx_transactions_category_date',
        'idx_budgets_month_key',
        'idx_asset_snapshots_account_date',
      ]),
    );
  });

  test('single-pass actualCashOutflowByCategoryForMonths matches per-category summaries',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    var repo = await FinanceRepository.load(db);
    repo = await repo.addAccount(const Account(
      id: 'cash-1',
      name: '现金',
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      currentBalance: 5000,
    ));
    repo = await repo.addAccount(const Account(
      id: 'card-1',
      name: '信用卡',
      accountType: AccountType.creditCard,
      reportGroup: ReportGroup.credit,
      currency: 'MYR',
      currentBalance: 0,
    ));
    repo = await repo.addCategory(const Category(
      id: 'cat-food',
      name: '餐饮',
      type: CategoryType.expense,
    ));
    repo = await repo.addCategory(const Category(
      id: 'cat-rent',
      name: '住房',
      type: CategoryType.expense,
    ));
    repo = await repo.addTransactions([
      FinanceTransaction(
        id: 'tx-1',
        type: TransactionType.expense,
        accountId: 'cash-1',
        categoryId: 'cat-food',
        amount: 120,
        currency: 'MYR',
        transactionDate: DateTime(2026, 8, 5),
      ),
      FinanceTransaction(
        id: 'tx-2',
        type: TransactionType.transfer,
        accountId: 'card-1',
        toAccountId: 'cash-1',
        amount: 40,
        currency: 'MYR',
        toAmount: 40,
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 8, 6),
      ),
      FinanceTransaction(
        id: 'tx-2b',
        type: TransactionType.expense,
        accountId: 'cash-1',
        categoryId: 'cat-food',
        amount: 30,
        currency: 'MYR',
        transactionDate: DateTime(2026, 9, 4),
      ),
      FinanceTransaction(
        id: 'tx-3',
        type: TransactionType.expense,
        accountId: 'cash-1',
        categoryId: 'cat-rent',
        amount: 1500,
        currency: 'MYR',
        transactionDate: DateTime(2026, 9, 1),
      ),
      FinanceTransaction(
        id: 'tx-4',
        type: TransactionType.expense,
        accountId: 'cash-1',
        categoryId: null,
        amount: 85,
        currency: 'MYR',
        transactionDate: DateTime(2026, 9, 10),
      ),
    ]);

    const months = ['2026-08', '2026-09'];
    final actual = repo.actualCashOutflowByCategoryForMonths(months);
    expect(
      actual['cat-food'],
      closeTo(
        repo.actualCashFlowSummaryForMonths(months, categoryId: 'cat-food').outflow,
        1e-9,
      ),
    );
    expect(actual['cat-food'], closeTo(150, 1e-9));
    expect(actual['cat-rent'], closeTo(1500, 1e-9));
    expect(actual[FinanceRepository.uncategorizedCashOutflowKey], closeTo(45, 1e-9));
  });

  test('month-bucketed cashFlowNetBetween matches multi-month boundary dates',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    var repo = await FinanceRepository.load(db);
    repo = await repo.addAccount(const Account(
      id: 'cash-1',
      name: '现金',
      accountType: AccountType.cash,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      currentBalance: 1000,
    ));
    repo = await repo.addTransactions([
      FinanceTransaction(
        id: 't-before',
        type: TransactionType.expense,
        accountId: 'cash-1',
        amount: 999,
        currency: 'MYR',
        transactionDate: DateTime(2026, 7, 31, 23, 59),
      ),
      FinanceTransaction(
        id: 't-aug',
        type: TransactionType.income,
        accountId: 'cash-1',
        amount: 500,
        currency: 'MYR',
        transactionDate: DateTime(2026, 8, 1, 0, 0),
      ),
      FinanceTransaction(
        id: 't-sep',
        type: TransactionType.expense,
        accountId: 'cash-1',
        amount: 125,
        currency: 'MYR',
        transactionDate: DateTime(2026, 9, 15, 12, 0),
      ),
      FinanceTransaction(
        id: 't-after',
        type: TransactionType.expense,
        accountId: 'cash-1',
        amount: 777,
        currency: 'MYR',
        transactionDate: DateTime(2026, 9, 16, 0, 0),
      ),
    ]);

    expect(
      repo.cashFlowNetBetween(
        startInclusive: DateTime(2026, 8, 1),
        endInclusive: DateTime(2026, 9, 15),
      ),
      closeTo(375, 1e-9),
    );
    expect(
      repo.cashFlowNetBetween(
        startInclusive: DateTime(2026, 9, 15),
        endInclusive: DateTime(2026, 8, 1),
      ),
      0,
    );
  });
}
