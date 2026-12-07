import 'package:drift/native.dart';
import 'package:finance_app/src/core/data/finance_repository.dart';
import 'package:finance_app/src/core/database/app_database.dart'
    show AppDatabase;
import 'package:finance_app/src/core/models/account.dart';
import 'package:finance_app/src/core/models/transaction.dart';
import 'package:finance_app/src/core/utils/month_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reports use actual cash movement and loan transfer uses full payment',
      () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    for (final account in const [
      Account(
        id: 'cash',
        name: 'Cash',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 5000,
      ),
      Account(
        id: 'card',
        name: 'Card',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: -300,
      ),
      Account(
        id: 'loan',
        name: 'Loan',
        accountType: AccountType.loan,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: -70000,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }
    final now = DateTime.now();
    final currentMonth = monthKeyFromDate(now);
    final nextDate = DateTime(now.year, now.month + 1, 23);
    final nextMonth = monthKeyFromDate(nextDate);
    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'income',
        type: TransactionType.income,
        accountId: 'cash',
        amount: 1000,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 1),
      ),
      FinanceTransaction(
        id: 'cash-spend',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 100,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 2),
      ),
      FinanceTransaction(
        id: 'card-spend',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 300,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 3),
      ),
      FinanceTransaction(
        id: 'card-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'card',
        amount: 200,
        currency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 4),
      ),
      FinanceTransaction(
        id: 'loan-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'loan',
        amount: 1316,
        toAmount: 1193.67,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(now.year, now.month, 23),
      ),
      FinanceTransaction(
        id: 'future-loan-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'loan',
        amount: 1316,
        toAmount: 1195.75,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: nextDate,
        status: TransactionStatus.planned,
      ),
    ]);

    final current = repository.actualCashFlowSummaryForMonth(currentMonth);
    expect(current.inflow, 1000);
    expect(current.outflow, 1616);
    expect(current.net, -616);
    expect(repository.totalExpenseForMonth(currentMonth), 400);
    final reportMonth = repository
        .monthlySummaries(months: 12)
        .singleWhere((summary) => summary.monthKey == currentMonth);
    expect(reportMonth.income, 1000);
    expect(reportMonth.expense, 1616);

    final futureActual = repository.actualCashFlowSummaryForMonth(nextMonth);
    expect(futureActual.outflow, 0);
    final futureIncludingPlanned = repository.actualCashFlowSummaryForMonth(
      nextMonth,
      includePlanned: true,
    );
    expect(futureIncludingPlanned.outflow, 1316);
    expect(
      repository.cashFlowNetBetween(
        startInclusive: nextDate,
        endInclusive: nextDate,
      ),
      -1316,
    );

    final projection = repository
        .futureCashFlowProjection(months: 2, asOf: now)
        .singleWhere((point) => point.monthKey == nextMonth);
    expect(projection.expense, 0);
    expect(projection.transfers, -1316);
    expect(projection.net, -1316);
  });

  test('monthly funding need adds uncovered debt without double counting',
      () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    var repository = await FinanceRepository.load(database);
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final nextMonthDate = DateTime(now.year, now.month + 1);
    final nextMonth = monthKeyFromDate(nextMonthDate);
    final previousStatementCharge =
        DateTime(nextMonthDate.year, nextMonthDate.month - 1, 20);

    for (final account in [
      const Account(
        id: 'cash',
        name: 'Cash',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        currentBalance: 10000,
      ),
      const Account(
        id: 'card',
        name: 'Card',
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
        name: 'Loan',
        accountType: AccountType.loan,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        initialBalance: -71097,
        currentBalance: -71097,
        loanPrincipal: 120000,
        loanAnnualInterestRate: 3.55,
        loanTermMonths: 108,
        loanStartDate: DateTime(2022, 5, 23),
        loanTrackingStartDate: currentMonth,
        loanPaymentDay: 23,
        loanRepaymentMethod: LoanRepaymentMethod.equalInstallment,
        loanQuotedMonthlyPayment: 1316,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-charge',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 500,
        currency: 'MYR',
        transactionDate: previousStatementCharge,
      ),
      FinanceTransaction(
        id: 'cash-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 89,
        currency: 'MYR',
        transactionDate: DateTime(nextMonthDate.year, nextMonthDate.month, 6),
      ),
      FinanceTransaction(
        id: 'planned-cash-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 900,
        currency: 'MYR',
        transactionDate: DateTime(nextMonthDate.year, nextMonthDate.month, 28),
        status: TransactionStatus.planned,
      ),
      FinanceTransaction(
        id: 'planned-loan-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'loan',
        amount: 1316,
        toAmount: 1105.67,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(nextMonthDate.year, nextMonthDate.month, 23),
        status: TransactionStatus.planned,
        loanInstallmentNumber: 1,
        description: 'Car loan repayment',
      ),
    ]);

    final beforeCardPayment = repository.monthlyFundingNeedForMonth(nextMonth);
    expect(beforeCardPayment.knownCashOutflow, 2305);
    expect(beforeCardPayment.creditDue, 500);
    expect(beforeCardPayment.loanDue, 1316);
    expect(beforeCardPayment.coveredDebtPayments, 1316);
    expect(beforeCardPayment.uncoveredDebtDue, 500);
    expect(beforeCardPayment.totalCashRequired, 2805);

    repository = await repository.addTransaction(
      FinanceTransaction(
        id: 'planned-card-payment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'card',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(nextMonthDate.year, nextMonthDate.month, 14),
        status: TransactionStatus.planned,
        description: '信用卡还款',
      ),
    );

    final afterCardPayment = repository.monthlyFundingNeedForMonth(nextMonth);
    expect(afterCardPayment.knownCashOutflow, 2805);
    expect(afterCardPayment.coveredDebtPayments, 1816);
    expect(afterCardPayment.uncoveredDebtDue, 0);
    expect(afterCardPayment.totalCashRequired, 2805);
  });

  test(
      'monthlyFundingNeedForMonth excludes transfers to wealth, retirement, and cash accounts while preserving cash-flow reports',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    var repository = await FinanceRepository.load(db);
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
        id: 'wallet',
        name: '电子钱包',
        accountType: AccountType.eWallet,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 1000,
        currentBalance: 1000,
      ),
      const Account(
        id: 'wealth',
        name: '货币基金理财',
        accountType: AccountType.moneyMarketFund,
        reportGroup: ReportGroup.investment,
        currency: 'MYR',
        initialBalance: 2000,
        currentBalance: 2000,
      ),
      const Account(
        id: 'fund',
        name: '指数基金',
        accountType: AccountType.fund,
        reportGroup: ReportGroup.investment,
        currency: 'MYR',
        initialBalance: 3000,
        currentBalance: 3000,
      ),
      const Account(
        id: 'pension',
        name: '退休金账户',
        accountType: AccountType.pension,
        reportGroup: ReportGroup.retirement,
        currency: 'MYR',
        initialBalance: 5000,
        currentBalance: 5000,
      ),
      const Account(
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
        id: 'loan',
        name: '车贷',
        accountType: AccountType.loan,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        initialBalance: -12000,
        currentBalance: -12000,
        loanPrincipal: 12000,
        loanAnnualInterestRate: 0,
        loanTermMonths: 20,
        loanStartDate: DateTime(2026, 5, 20),
        loanPaymentDay: 20,
        loanRepaymentMethod: LoanRepaymentMethod.equalInstallment,
        loanQuotedMonthlyPayment: 600,
      ),
    ]) {
      repository = await repository.addAccount(account);
    }

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-charge',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(2026, 5, 10),
      ),
      FinanceTransaction(
        id: 'cash-expense',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 120,
        currency: 'MYR',
        transactionDate: DateTime(2026, 6, 5),
      ),
      FinanceTransaction(
        id: 'transfer-to-wealth',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'wealth',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 6),
        description: '转入理财',
      ),
      FinanceTransaction(
        id: 'planned-transfer-to-fund',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'fund',
        amount: 300,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 18),
        status: TransactionStatus.planned,
        description: '定投基金',
      ),
      FinanceTransaction(
        id: 'transfer-to-pension',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'pension',
        amount: 200,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 7),
        description: '转入退休金',
      ),
      FinanceTransaction(
        id: 'transfer-to-wallet',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'wallet',
        amount: 150,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 8),
        description: '现金互转',
      ),
      FinanceTransaction(
        id: 'redeem-from-wealth',
        type: TransactionType.transfer,
        accountId: 'wealth',
        toAccountId: 'cash',
        amount: 250,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 9),
        description: '理财赎回',
      ),
    ]);

    final asOf = DateTime(2026, 6, 10);
    final actualOnly = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: asOf,
    );
    expect(actualOnly.knownCashOutflow, 120);
    expect(actualOnly.creditDue, 400);
    expect(actualOnly.loanDue, 600);
    expect(actualOnly.coveredDebtPayments, 0);
    expect(actualOnly.uncoveredDebtDue, 1000);
    expect(actualOnly.totalCashRequired, 1120);

    final withPlanned = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: true,
      asOf: asOf,
    );
    expect(withPlanned.knownCashOutflow, 120);
    expect(withPlanned.totalCashRequired, 1120);

    // Reports actual cash flow also excludes transfers/redemptions between
    // cash and investment/retirement accounts (shown in the Investment section).
    final reportActual = repository.actualCashFlowSummaryForMonth(
      '2026-06',
      includePlanned: false,
    );
    expect(reportActual.inflow, 0);
    expect(reportActual.outflow, 120);

    final reportWithPlanned = repository.actualCashFlowSummaryForMonth(
      '2026-06',
      includePlanned: true,
    );
    expect(reportWithPlanned.inflow, 0);
    expect(reportWithPlanned.outflow, 120);

    // Dashboard bank-cash balance projection still reflects real cash leaving/entering bank accounts.
    expect(
      repository.cashFlowNetBetween(
        startInclusive: DateTime(2026, 6, 1),
        endInclusive: DateTime(2026, 6, 30),
      ),
      -870,
    );

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-repayment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'card',
        amount: 400,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 12),
        description: '信用卡还款',
      ),
      FinanceTransaction(
        id: 'planned-loan-repayment',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'loan',
        amount: 600,
        toAmount: 600,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 20),
        status: TransactionStatus.planned,
        loanInstallmentNumber: 1,
        description: '车贷月供',
      ),
    ]);

    final afterRepaymentsActualOnly = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: asOf,
    );
    expect(afterRepaymentsActualOnly.knownCashOutflow, 520);
    expect(afterRepaymentsActualOnly.coveredDebtPayments, 400);
    expect(afterRepaymentsActualOnly.uncoveredDebtDue, 600);
    expect(afterRepaymentsActualOnly.totalCashRequired, 1120);

    final afterRepaymentsWithPlanned = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: true,
      asOf: asOf,
    );
    expect(afterRepaymentsWithPlanned.knownCashOutflow, 1120);
    expect(afterRepaymentsWithPlanned.coveredDebtPayments, 1000);
    expect(afterRepaymentsWithPlanned.uncoveredDebtDue, 0);
    expect(afterRepaymentsWithPlanned.totalCashRequired, 1120);
  });

  test(
      'credit accounts marked as settled by another card are excluded from cash funding and forecast until transferred or paid in cash',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    var repository = await FinanceRepository.load(db);
    for (final account in const [
      Account(
        id: 'cash',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 5000,
        currentBalance: 5000,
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
        name: 'LazPayLater',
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
    expect(repository.isCreditCardExcludedFromCashFunding('paylater'), isTrue);
    expect(repository.isCreditCardExcludedFromCashFunding('card'), isFalse);

    repository = await repository.addTransactions([
      FinanceTransaction(
        id: 'card-bill',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(2026, 5, 10),
      ),
      FinanceTransaction(
        id: 'paylater-bill',
        type: TransactionType.expense,
        accountId: 'paylater',
        amount: 260,
        currency: 'MYR',
        transactionDate: DateTime(2026, 5, 12),
      ),
      FinanceTransaction(
        id: 'cash-spend',
        type: TransactionType.expense,
        accountId: 'cash',
        amount: 120,
        currency: 'MYR',
        transactionDate: DateTime(2026, 6, 5),
      ),
    ]);

    final asOf = DateTime(2026, 6, 10);
    final beforeTransfer = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: asOf,
    );
    expect(beforeTransfer.knownCashOutflow, 120);
    expect(beforeTransfer.creditDue, 400);
    expect(beforeTransfer.uncoveredDebtDue, 400);
    expect(beforeTransfer.totalCashRequired, 520);
    expect(beforeTransfer.deferredCreditDue, 260);

    final forecast = repository.cashForecast(
      asOf: asOf,
      endInclusive: DateTime(2026, 6, 30),
    );
    expect(forecast.creditDue, 400);
    expect(forecast.uncoveredCreditDue, 400);
    expect(forecast.deferredCreditDue, 260);
    // Opening cash after June 5 expense (5000 - 120 = 4880) minus only card's 400.
    expect(forecast.endingCash, 4480);

    // Reminders still include PayLater so the user does not miss paying it by card.
    final reminders = repository.creditCardPaymentReminders(asOf: asOf);
    expect(
      reminders.map((r) => (r.account.id, r.amountDue)),
      containsAll([('card', 400.0), ('paylater', 260.0)]),
    );

    // Paying PayLater via the main credit card clears deferred due in June
    // and moves the MYR 260 obligation into the main card's July due cycle.
    final afterCardTransfer = await repository.addTransaction(
      FinanceTransaction(
        id: 'card-pays-paylater',
        type: TransactionType.transfer,
        accountId: 'card',
        toAccountId: 'paylater',
        amount: 260,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 12),
      ),
    );
    final juneAfterCard = afterCardTransfer.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: DateTime(2026, 6, 13),
    );
    expect(juneAfterCard.deferredCreditDue, 0);
    expect(juneAfterCard.totalCashRequired, 520);

    final julyAfterCard = afterCardTransfer.monthlyFundingNeedForMonth(
      '2026-07',
      includePlanned: true,
      asOf: DateTime(2026, 6, 13),
    );
    expect(julyAfterCard.creditDue, 260);
    expect(julyAfterCard.totalCashRequired, 260);

    // Separately, paying the excluded PayLater directly with cash counts once
    // in knownCashOutflow and clears deferredCreditDue.
    final dbCash = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(dbCash.close);
    var cashRepo = await FinanceRepository.load(dbCash);
    for (final account in const [
      Account(
        id: 'cash',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 5000,
        currentBalance: 5000,
      ),
      Account(
        id: 'paylater',
        name: 'LazPayLater',
        accountType: AccountType.creditCard,
        reportGroup: ReportGroup.credit,
        currency: 'MYR',
        currentBalance: 0,
        creditLimit: 3000,
        statementDay: 25,
        paymentDueDay: 15,
      ),
    ]) {
      cashRepo = await cashRepo.addAccount(account);
    }
    cashRepo =
        await cashRepo.setCreditCardExcludedFromCashFunding('paylater', true);
    cashRepo = await cashRepo.addTransactions([
      FinanceTransaction(
        id: 'pl-bill',
        type: TransactionType.expense,
        accountId: 'paylater',
        amount: 260,
        currency: 'MYR',
        transactionDate: DateTime(2026, 5, 12),
      ),
      FinanceTransaction(
        id: 'cash-pays-pl',
        type: TransactionType.transfer,
        accountId: 'cash',
        toAccountId: 'paylater',
        amount: 260,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 12),
      ),
    ]);
    final cashPaid = cashRepo.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: DateTime(2026, 6, 13),
    );
    expect(cashPaid.knownCashOutflow, 260);
    expect(cashPaid.creditDue, 0);
    expect(cashPaid.deferredCreditDue, 0);
    expect(cashPaid.totalCashRequired, 260);
  });

  test(
      'credit-to-cash top-ups offset monthly non-debt cash outflow without fake inflow or double counting',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    var repository = await FinanceRepository.load(db);
    for (final account in const [
      Account(
        id: 'bank',
        name: '银行活期',
        accountType: AccountType.bankSaving,
        reportGroup: ReportGroup.cash,
        currency: 'MYR',
        initialBalance: 5000,
        currentBalance: 5000,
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
      FinanceTransaction(
        id: 'may-card-spend',
        type: TransactionType.expense,
        accountId: 'card',
        amount: 400,
        currency: 'MYR',
        transactionDate: DateTime(2026, 5, 10),
      ),
      FinanceTransaction(
        id: 'card-topup-shopee',
        type: TransactionType.transfer,
        accountId: 'card',
        toAccountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 5),
        description: '信用卡充值 ShopeePay',
      ),
      FinanceTransaction(
        id: 'shopee-spend',
        type: TransactionType.expense,
        accountId: 'shopee',
        amount: 500,
        currency: 'MYR',
        transactionDate: DateTime(2026, 6, 6),
        description: 'ShopeePay 消费',
      ),
      FinanceTransaction(
        id: 'bank-spend',
        type: TransactionType.expense,
        accountId: 'bank',
        amount: 120,
        currency: 'MYR',
        transactionDate: DateTime(2026, 6, 7),
        description: '日常现金支出',
      ),
    ]);

    final juneFlow = repository.actualCashFlowSummaryForMonth('2026-06');
    expect(juneFlow.inflow, 0);
    expect(juneFlow.outflow, 120);

    final juneNeedBeforeRepay = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: DateTime(2026, 6, 10),
    );
    expect(juneNeedBeforeRepay.knownCashOutflow, 120);
    expect(juneNeedBeforeRepay.creditDue, 400);
    expect(juneNeedBeforeRepay.totalCashRequired, 520);

    // Paying May's card bill preserves totalCashRequired (no jump).
    repository = await repository.addTransaction(
      FinanceTransaction(
        id: 'repay-may-card',
        type: TransactionType.transfer,
        accountId: 'bank',
        toAccountId: 'card',
        amount: 400,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 12),
      ),
    );

    final juneNeedAfterRepay = repository.monthlyFundingNeedForMonth(
      '2026-06',
      includePlanned: false,
      asOf: DateTime(2026, 6, 13),
    );
    expect(juneNeedAfterRepay.knownCashOutflow, 520);
    expect(juneNeedAfterRepay.coveredDebtPayments, 400);
    expect(juneNeedAfterRepay.uncoveredDebtDue, 0);
    expect(juneNeedAfterRepay.totalCashRequired, 520);

    // July carries the MYR 500 top-up once on the card's due date.
    final julyNeed = repository.monthlyFundingNeedForMonth(
      '2026-07',
      includePlanned: true,
      asOf: DateTime(2026, 6, 13),
    );
    expect(julyNeed.creditDue, 500);
    expect(julyNeed.totalCashRequired, 500);

    // Multi-month summary equals sum of individual months.
    final twoMonth =
        repository.actualCashFlowSummaryForMonths(const ['2026-06', '2026-07']);
    final julyFlow = repository.actualCashFlowSummaryForMonth('2026-07');
    expect(twoMonth.inflow, juneFlow.inflow + julyFlow.inflow);
    expect(twoMonth.outflow, 520 + julyFlow.outflow);

    // Bank-cash balance projection still reflects real cash balance delta.
    expect(
      repository.cashFlowNetBetween(
        startInclusive: DateTime(2026, 6, 1),
        endInclusive: DateTime(2026, 6, 30),
      ),
      -520,
    );

    // Excess credit top-up clamps non-debt outflow to 0 without reducing debt outflow.
    repository = await repository.addTransaction(
      FinanceTransaction(
        id: 'extra-topup',
        type: TransactionType.transfer,
        accountId: 'card',
        toAccountId: 'shopee',
        amount: 300,
        currency: 'MYR',
        toCurrency: 'MYR',
        transactionDate: DateTime(2026, 6, 15),
      ),
    );
    final juneWithExcess = repository.actualCashFlowSummaryForMonth('2026-06');
    expect(juneWithExcess.inflow, 0);
    expect(juneWithExcess.outflow, 400);
  });
}
