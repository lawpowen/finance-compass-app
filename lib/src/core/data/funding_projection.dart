part of 'finance_repository.dart';

DateTime _fundingDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

DateTime _fundingDayEnd(DateTime date) =>
    DateTime(date.year, date.month, date.day + 1)
        .subtract(const Duration(microseconds: 1));

class CreditCardPaymentReminder {
  const CreditCardPaymentReminder({
    required this.account,
    required this.amountDue,
    required this.amountDueInBase,
    required this.dueDate,
    required this.billingMonthDate,
  });

  final Account account;
  final double amountDue;
  final double amountDueInBase;
  final DateTime dueDate;
  final DateTime billingMonthDate;
}

List<CreditCardPaymentReminder> buildCreditCardPaymentReminders({
  required Iterable<Account> accounts,
  required List<FinanceTransaction> transactions,
  List<FinanceTransaction> Function(String accountId)? transactionsForAccount,
  required DateTime asOf,
  required double Function(String, DateTime) balanceAt,
  required double Function(double, String) convertToBase,
}) {
  final activeCards = [
    for (final a in accounts)
      if (a.isActive && a.accountType == AccountType.creditCard) a,
  ];
  if (activeCards.isEmpty) return const [];
  final byCard = <String, List<FinanceTransaction>>{};
  if (transactionsForAccount != null) {
    for (final card in activeCards) {
      final cardTxs = [
        for (final tx in transactionsForAccount(card.id))
          if (tx.affectsBalance) tx,
      ];
      if (cardTxs.isNotEmpty) byCard[card.id] = cardTxs;
    }
  } else {
    final cardIds = {for (final card in activeCards) card.id};
    for (final tx in transactions) {
      if (!tx.affectsBalance) continue;
      if (cardIds.contains(tx.accountId)) {
        (byCard[tx.accountId] ??= []).add(tx);
      }
      if (tx.type == TransactionType.transfer &&
          tx.toAccountId != null &&
          tx.toAccountId != tx.accountId &&
          cardIds.contains(tx.toAccountId)) {
        (byCard[tx.toAccountId!] ??= []).add(tx);
      }
    }
  }
  final result = <CreditCardPaymentReminder>[];
  final cutoff = _fundingDayEnd(asOf);
  for (final card in activeCards) {
    final summary = calculateCreditCardBilling(
        account: card,
        transactions: byCard[card.id] ?? const [],
        now: asOf,
        balanceAtCutoff: balanceAt(card.id, cutoff));
    void add(double amount, DateTime due, DateTime billingMonth) {
      if (amount <= 0) return;
      result.add(CreditCardPaymentReminder(
          account: card,
          amountDue: amount,
          amountDueInBase: convertToBase(amount, card.currency),
          dueDate: due,
          billingMonthDate: billingMonth));
    }

    if (summary.isEstimated) {
      add(summary.billedBalance, summary.dueDate, _fundingDay(asOf));
    } else {
      for (final statement in summary.openStatements) {
        add(statement.amount, statement.period.dueDate,
            statement.period.billingMonthDate);
      }
    }
  }
  result.sort((a, b) {
    final byAmount = b.amountDueInBase.compareTo(a.amountDueInBase);
    if (byAmount != 0) return byAmount;
    final byDue = a.dueDate.compareTo(b.dueDate);
    return byDue == 0 ? a.account.id.compareTo(b.account.id) : byDue;
  });
  return result;
}

typedef _DebtFunding = ({
  double due,
  double uncovered,
  double deferredDue,
  double deferredUncovered,
});
typedef _CardTimelineFunding = ({double due, double uncovered});
typedef _ForecastPoint = ({double balance, _DebtFunding cardFunding});

/// The opening balance is the actual cash balance at the end of [asOf].
/// At each later sample, known cash movements and the still-uncovered bills
/// due by that day are evaluated at the *same* cutoff.
class CashFundingForecast {
  CashFundingForecast._(
      this.openingCash, this.asOf, this.endInclusive, this._project);

  final double openingCash;
  final DateTime asOf;
  final DateTime endInclusive;
  final _ForecastPoint Function(DateTime) _project;
  final _points = <DateTime, _ForecastPoint>{};

  _ForecastPoint _at(DateTime date) {
    final day = _fundingDay(date);
    if (!day.isAfter(asOf)) {
      return (
        balance: openingCash,
        cardFunding: (
          due: 0.0,
          uncovered: 0.0,
          deferredDue: 0.0,
          deferredUncovered: 0.0,
        ),
      );
    }
    final end = day.isAfter(endInclusive) ? endInclusive : day;
    return _points.putIfAbsent(end, () => _project(end));
  }

  double balanceAt(DateTime date) => _at(date).balance;
  double get endingCash => balanceAt(endInclusive);
  double get creditDue => _at(endInclusive).cardFunding.due;
  double get uncoveredCreditDue => _at(endInclusive).cardFunding.uncovered;
  double get deferredCreditDue =>
      _at(endInclusive).cardFunding.deferredUncovered;
}

/// Project cash at each maturity. Statement-specific replacement rights allow
/// a late scheduled cash payment to replace an estimated debit exactly once.
class _CardFundingWindow {
  _CardFundingWindow({
    required this.start,
    required this.openingAsOf,
    required this.firstPlanDay,
    required this.includeOverdue,
    required this.includePlanned,
    required Iterable<Account> accounts,
    required Iterable<FinanceTransaction> transactions,
    List<FinanceTransaction> Function(String accountId)? transactionsForAccount,
    Set<String> excludedCardIds = const {},
    required this.balanceAt,
    required this.convertToBase,
  })  : _cards = {
          for (final a in accounts)
            if (a.accountType == AccountType.creditCard) a.id: a,
        },
        _excludedCardIds = excludedCardIds,
        _cash = {
          for (final a in accounts)
            if (a.effectiveReportGroup == ReportGroup.cash) a.id,
        } {
    if (transactionsForAccount != null) {
      for (final cardId in _cards.keys) {
        final items = transactionsForAccount(cardId);
        if (items.isNotEmpty) {
          _ledger[cardId] = items;
        }
      }
    } else {
      for (final tx in transactions) {
        if (_cards.containsKey(tx.accountId)) {
          (_ledger[tx.accountId] ??= []).add(tx);
        }
        final target = tx.toAccountId;
        if (tx.type == TransactionType.transfer &&
            target != null &&
            target != tx.accountId &&
            _cards.containsKey(target)) {
          (_ledger[target] ??= []).add(tx);
        }
      }
    }
  }

  final DateTime start;
  final DateTime openingAsOf;
  final DateTime firstPlanDay;
  final bool includeOverdue;
  final bool includePlanned;
  final Map<String, Account> _cards;
  final Set<String> _excludedCardIds;
  final Set<String> _cash;
  final double Function(String, DateTime) balanceAt;
  final double Function(double, String) convertToBase;
  final _ledger = <String, List<FinanceTransaction>>{};

  bool _isCardTransfer(FinanceTransaction tx) =>
      tx.type == TransactionType.transfer &&
      tx.accountId != tx.toAccountId &&
      _cards.containsKey(tx.accountId) &&
      _cards.containsKey(tx.toAccountId);

  _DebtFunding Function(DateTime) timeline(DateTime end) {
    final histories = [
      for (final card in _cards.values)
        (
          cardId: card.id,
          currency: card.currency,
          points: _timelineForCard(card, _fundingDayEnd(end))
        ),
    ];
    return (date) {
      var due = 0.0;
      var uncovered = 0.0;
      var deferredDue = 0.0;
      var deferredUncovered = 0.0;
      for (final history in histories) {
        final point =
            history.points.where((p) => !p.day.isAfter(date)).lastOrNull;
        if (point == null) continue;
        final dueInBase = convertToBase(point.funding.due, history.currency);
        final uncoveredInBase =
            convertToBase(point.funding.uncovered, history.currency);
        if (_excludedCardIds.contains(history.cardId)) {
          deferredDue += dueInBase;
          deferredUncovered += uncoveredInBase;
        } else {
          due += dueInBase;
          uncovered += uncoveredInBase;
        }
      }
      return (
        due: due,
        uncovered: uncovered,
        deferredDue: deferredDue,
        deferredUncovered: deferredUncovered,
      );
    };
  }

  List<({DateTime day, _CardTimelineFunding funding})> _timelineForCard(
      Account card, DateTime end) {
    if (!card.hasCompleteCreditCardProfile && !includeOverdue) return [];
    final rows = <FinanceTransaction>[];
    final grossRows = <FinanceTransaction>[];
    final events = <DateTime, List<FinanceTransaction>>{
      // The opening point displays actual bank cash. Reserve any debt that
      // is already overdue before applying the first forecast day's refunds.
      if (includeOverdue) openingAsOf: [],
      start: [],
    };
    final beforeStart = start.subtract(const Duration(microseconds: 1));
    var balance = balanceAt(card.id, beforeStart);
    bool fromCash(FinanceTransaction tx) =>
        tx.type == TransactionType.transfer &&
        tx.toAccountId == card.id &&
        _cash.contains(tx.accountId);

    for (var tx in _ledger[card.id] ?? const <FinanceTransaction>[]) {
      if (tx.transactionDate.isAfter(end)) continue;
      if (!tx.affectsBalance) {
        if (!includePlanned ||
            !(fromCash(tx) || _isCardTransfer(tx)) ||
            tx.transactionDate.isBefore(firstPlanDay)) {
          continue;
        }
        // Apply both legs of a scheduled card payment only in this projection.
        tx = FinanceTransaction(
            id: tx.id,
            type: tx.type,
            accountId: tx.accountId,
            toAccountId: tx.toAccountId,
            amount: tx.amount,
            currency: tx.currency,
            toCurrency: tx.toCurrency,
            toAmount: tx.toAmount,
            cardPostingDate: tx.cardPostingDate,
            transactionDate: tx.transactionDate);
        if (tx.transactionDate.isBefore(start)) {
          balance += accountTransactionDelta(card.id, tx);
        }
      }
      if (tx.transactionDate.isBefore(start)) {
        rows.add(tx);
        grossRows.add(tx);
      } else {
        (events[_fundingDay(tx.transactionDate)] ??= []).add(tx);
        if (!card.hasCompleteCreditCardProfile &&
            _isCardTransfer(tx) &&
            accountTransactionDelta(card.id, tx) < 0) {
          final maturity = estimatedCreditCardDueDate(tx.transactionDate);
          if (!maturity.isAfter(end)) events.putIfAbsent(maturity, () => []);
        }
      }
    }
    var grossBalance = balance;
    final openingBalance = balance;
    final estimatedDue = estimatedCreditCardDueDate(openingAsOf);
    if (card.hasCompleteCreditCardProfile) {
      for (var month = DateTime(start.year, start.month);
          !month.isAfter(end);
          month = DateTime(month.year, month.month + 1)) {
        final lastDay = DateTime(month.year, month.month + 1, 0).day;
        final due = DateTime(
            month.year, month.month, card.paymentDueDay!.clamp(1, lastDay));
        if (!due.isBefore(start) && !due.isAfter(end)) {
          events.putIfAbsent(due, () => []);
        }
      }
    } else if (!estimatedDue.isAfter(end) && !estimatedDue.isBefore(start)) {
      events.putIfAbsent(estimatedDue, () => []);
    }

    Map<DateTime, double> dueAmounts(
        DateTime day, List<FinanceTransaction> entries, double signedBalance) {
      if (!card.hasCompleteCreditCardProfile) {
        if (day.isBefore(estimatedDue) || signedBalance >= 0) return {};
        final estimates = <DateTime, double>{
          if (openingBalance < 0) estimatedDue: -openingBalance,
        };
        var credit = openingBalance.clamp(0.0, double.infinity).toDouble();
        for (final tx
            in entries.where((t) => !t.transactionDate.isBefore(start))) {
          final delta = accountTransactionDelta(card.id, tx);
          if (delta < 0 && _isCardTransfer(tx)) {
            final maturity = estimatedCreditCardDueDate(tx.transactionDate);
            estimates[maturity] = (estimates[maturity] ?? 0) - delta;
          } else if (delta > 0 ||
              (tx.type == TransactionType.transfer &&
                  tx.toAccountId == card.id)) {
            credit += delta;
          }
        }
        final due = <DateTime, double>{};
        var outstanding = -signedBalance;
        // Without contractual billing dates estimates follow economic posting order.
        for (final estimate in estimates.entries) {
          if (estimate.key.isAfter(day)) break;
          final remaining = estimate.value - credit;
          credit = (-remaining).clamp(0.0, double.infinity).toDouble();
          final amount = remaining.clamp(0.0, outstanding).toDouble();
          if (amount > 0) due[estimate.key] = amount;
          outstanding -= amount;
        }
        return due;
      }
      final billing = calculateCreditCardBilling(
          account: card,
          transactions: entries,
          now: day,
          balanceAtCutoff: signedBalance,
          openingAsOf: openingAsOf);
      return {
        for (final bill in billing.openStatements)
          if (!bill.period.dueDate.isAfter(day) &&
              (includeOverdue || !bill.period.dueDate.isBefore(start)))
            bill.period.statementDate: bill.amount,
      };
    }

    final days = events.keys.toList()..sort();
    final history = <({DateTime day, _CardTimelineFunding funding})>[];
    final replaceable = <DateTime, double>{};
    var reserved = 0.0;
    var grossObligation = 0.0;
    for (final day in days) {
      final postings = events[day]!
        ..sort((a, b) {
          final order = a.transactionDate.compareTo(b.transactionDate);
          return order != 0 ? order : a.id.compareTo(b.id);
        });
      for (final tx in postings) {
        final delta = accountTransactionDelta(card.id, tx);
        final cash = fromCash(tx);
        final before = delta > 0 && replaceable.isNotEmpty
            ? dueAmounts(day, rows, balance)
            : null;
        rows.add(tx);
        balance += delta;
        if (!cash) {
          grossRows.add(tx);
          grossBalance += delta;
        }
        if (before != null) {
          final after = dueAmounts(day, rows, balance);
          final movedToAnotherCard = _isCardTransfer(tx);
          for (final statement in replaceable.keys.toList()) {
            final reduction =
                (before[statement] ?? 0) - (after[statement] ?? 0);
            final matched =
                reduction.clamp(0.0, replaceable[statement]!).toDouble();
            if (cash || movedToAnotherCard) reserved -= matched;
            // This obligation moved to another card's statement. It is no
            // longer due here and was never covered by a bank payment.
            if (movedToAnotherCard) grossObligation -= matched;
            // A merchant refund can settle the real statement, but cannot
            // return an earlier cash payment to the forecast's bank account.
            final left = replaceable[statement]! - matched;
            if (left < .005) {
              replaceable.remove(statement);
            } else {
              replaceable[statement] = left;
            }
          }
        }
      }

      // Scheduled cash on the maturity date is already in the real cash
      // projection. Fund any residual at day end. Prior estimated payments
      // remain on the card and may cover later bills, including via a surplus.
      var priorCredit = reserved;
      for (final bill in dueAmounts(day, rows, balance).entries) {
        final available = priorCredit.clamp(0.0, bill.value).toDouble();
        priorCredit -= available;
        final needed = bill.value - available;
        if (needed >= .005) {
          reserved += needed;
          replaceable[bill.key] = (replaceable[bill.key] ?? 0) + needed;
        }
      }
      final gross = dueAmounts(day, grossRows, grossBalance)
          .values
          .fold(0.0, (a, b) => a + b);
      if (gross > grossObligation) grossObligation = gross;
      if (reserved > grossObligation) grossObligation = reserved;
      history.add(
          (day: day, funding: (due: grossObligation, uncovered: reserved)));
    }
    return history;
  }
}
