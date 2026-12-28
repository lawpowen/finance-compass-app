import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    hide Account, AssetSnapshot, Budget, Category;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/asset_snapshot.dart';
import 'package:finance_app/src/core/models/category.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'AccountValuationBook.balanceAt matches projection across ordinary, investment, card, and loan accounts',
      () {
    const cash = Account(
      id: 'acc-cash',
      name: '主现金',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 1000,
      currentBalance: 4000,
    );
    const invest = Account(
      id: 'acc-inv',
      name: '股票账户',
      accountType: AccountType.stock,
      reportGroup: ReportGroup.investment,
      currency: 'MYR',
      initialBalance: 5000,
      currentBalance: 12000,
    );
    const card = Account(
      id: 'acc-card',
      name: '信用卡',
      accountType: AccountType.creditCard,
      reportGroup: ReportGroup.credit,
      currency: 'MYR',
      initialBalance: 0,
      currentBalance: -1500,
      creditLimit: 10000,
      statementDay: 15,
      paymentDueDay: 5,
    );
    final loan = Account(
      id: 'acc-loan',
      name: '房贷',
      accountType: AccountType.loan,
      reportGroup: ReportGroup.credit,
      currency: 'MYR',
      initialBalance: -20000,
      currentBalance: -18000,
      loanStartDate: DateTime(2026, 3, 1),
    );

    final transactions = <FinanceTransaction>[];
    for (var i = 0; i < 60; i++) {
      final date = DateTime(2026, 1, 1).add(Duration(days: i * 4));
      transactions.add(FinanceTransaction(
        id: 'tx-cash-$i',
        type: i.isEven ? TransactionType.income : TransactionType.expense,
        accountId: cash.id,
        amount: i.isEven ? 300.0 : 120.5,
        currency: 'MYR',
        recordDate: date,
        transactionDate: date,
        status: TransactionStatus.settled,
      ));
      transactions.add(FinanceTransaction(
        id: 'tx-inv-$i',
        type: TransactionType.transfer,
        accountId: cash.id,
        toAccountId: invest.id,
        amount: 50.0,
        currency: 'MYR',
        toCurrency: 'MYR',
        recordDate: date,
        transactionDate: date,
        status: TransactionStatus.settled,
      ));
      transactions.add(FinanceTransaction(
        id: 'tx-card-$i',
        type: TransactionType.expense,
        accountId: card.id,
        amount: 25.0,
        currency: 'MYR',
        recordDate: date,
        transactionDate: date,
        status: TransactionStatus.settled,
      ));
    }

    final snapshots = [
      AssetSnapshot(
        id: 'snap-1',
        accountId: invest.id,
        snapshotDate: DateTime(2026, 3, 15),
        marketValue: 8200,
      ),
      AssetSnapshot(
        id: 'snap-2',
        accountId: invest.id,
        snapshotDate: DateTime(2026, 6, 15),
        marketValue: 10500,
      ),
    ];

    final repo = FinanceRepository.fromSnapshot(
      database: AppDatabase(),
      accounts: [cash, invest, card, loan],
      transactions: transactions,
      snapshots: snapshots,
    );

    final probeDates = [
      DateTime(2025, 12, 31, 23, 59, 59, 999),
      DateTime(2026, 2, 28, 23, 59, 59, 999),
      DateTime(2026, 3, 1, 0, 0, 0),
      DateTime(2026, 3, 15, 0, 0, 0),
      DateTime(2026, 4, 30, 23, 59, 59, 999),
      DateTime(2026, 6, 15, 0, 0, 0),
      DateTime(2026, 8, 31, 23, 59, 59, 999),
      DateTime(2027, 1, 31, 23, 59, 59, 999),
    ];

    for (final account in [cash, invest, card, loan]) {
      for (final cutoff in probeDates) {
        final expected = repo.valuationBook.projection(account.id, cutoff).balance;
        final fast = repo.valuationBook.balanceAt(account.id, cutoff);
        expect(fast, closeTo(expected, 1e-9),
            reason: '${account.id} at $cutoff');
      }
    }
  });

  test(
      'FinanceRepository month buckets, cash flow memoization, and large-ledger queries stay accurate and fast',
      () {
    const cash = Account(
      id: 'cash-1',
      name: '银行卡',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 10000,
      currentBalance: 25000,
    );
    const card = Account(
      id: 'card-1',
      name: '信用卡',
      accountType: AccountType.creditCard,
      reportGroup: ReportGroup.credit,
      currency: 'MYR',
      initialBalance: 0,
      currentBalance: -600,
      creditLimit: 10000,
      statementDay: 20,
      paymentDueDay: 10,
    );
    const category = Category(
      id: 'cat-food',
      name: '餐饮',
      type: CategoryType.expense,
    );

    final transactions = <FinanceTransaction>[];
    final months = <String>[];
    for (var m = 0; m < 24; m++) {
      final monthDate = DateTime(2025, 1 + m, 1);
      final key =
          '${monthDate.year}-${monthDate.month.toString().padLeft(2, '0')}';
      months.add(key);
      for (var d = 1; d <= 100; d++) {
        final date = DateTime(monthDate.year, monthDate.month, (d % 28) + 1);
        final isIncome = d == 1;
        final isPlanned = d == 100;
        final isCardTopUp = d == 50;
        transactions.add(FinanceTransaction(
          id: 'tx-$m-$d',
          type: isCardTopUp
              ? TransactionType.transfer
              : (isIncome ? TransactionType.income : TransactionType.expense),
          accountId: isCardTopUp ? card.id : cash.id,
          toAccountId: isCardTopUp ? cash.id : null,
          categoryId: isIncome || isCardTopUp ? null : category.id,
          amount: isIncome ? 5000.0 : (isCardTopUp ? 100.0 : 20.0),
          currency: 'MYR',
          toCurrency: isCardTopUp ? 'MYR' : null,
          recordDate: date,
          transactionDate: date,
          status: isPlanned
              ? TransactionStatus.planned
              : TransactionStatus.settled,
        ));
      }
    }

    final repo = FinanceRepository.fromSnapshot(
      database: AppDatabase(),
      accounts: [cash, card],
      categories: [category],
      transactions: transactions,
    );

    // Month bucket accuracy & ordering
    final jan = repo.transactionsForMonth('2025-01');
    expect(jan.length, 100);
    for (var i = 1; i < jan.length; i++) {
      expect(
        jan[i - 1].transactionDate.isBefore(jan[i].transactionDate),
        isFalse,
      );
    }

    // Monthly totals & planned totals
    expect(repo.totalIncomeForMonth('2025-01'), closeTo(5000.0, 1e-9));
    expect(repo.totalExpenseForMonth('2025-01'), closeTo(97 * 20.0, 1e-9));
    expect(repo.plannedExpenseForMonth('2025-01'), closeTo(20.0, 1e-9));

    // Multi-month cash flow equals sum of monthly cash flows (including top-up offset)
    final multi = repo.actualCashFlowSummaryForMonths(months);
    var sumIn = 0.0;
    var sumOut = 0.0;
    for (final m in months) {
      final single = repo.actualCashFlowSummaryForMonth(m);
      expect(single.inflow, closeTo(5000.0, 1e-9));
      expect(single.outflow, closeTo(97 * 20.0 - 100.0, 1e-9));
      sumIn += single.inflow;
      sumOut += single.outflow;
    }
    expect(multi.inflow, closeTo(sumIn, 1e-9));
    expect(multi.outflow, closeTo(sumOut, 1e-9));

    // Repeated hot-path queries stay fast under memoization
    final sw = Stopwatch()..start();
    final cutoff = DateTime(2026, 12, 31, 23, 59, 59, 999);
    for (var i = 0; i < 200; i++) {
      repo.balanceSheetAt(cutoff);
      repo.totalAssetHistory(cutoffDate: cutoff);
      repo.actualCashFlowSummaryForMonths(months);
      repo.recentTransactions(limit: 10);
    }
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });
}
