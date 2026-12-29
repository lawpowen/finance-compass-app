import '../models/account.dart';
import '../models/asset_snapshot.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../utils/month_key.dart';
import 'finance_repository.dart';

const _previewDemoSeededKey = 'preview_demo_seeded';

/// Seeds a synthetic Chinese demo ledger into an empty local database when
/// built with `--dart-define=FINANCE_PREVIEW_DEMO_DATA=true`.
///
/// Never runs when a ledger already contains user data or was seeded once.
Future<FinanceRepository> seedPreviewDemoDataIfEmpty(
  FinanceRepository repository, {
  DateTime? now,
}) async {
  if (repository.accounts.isNotEmpty ||
      repository.transactions.isNotEmpty ||
      repository.budgets.isNotEmpty ||
      repository.metaValues[_previewDemoSeededKey] != null) {
    return repository;
  }

  final anchor = now ?? DateTime.now();
  final thisMonth = DateTime(anchor.year, anchor.month);
  final lastMonth = DateTime(anchor.year, anchor.month - 1);
  final twoMonthsAgo = DateTime(anchor.year, anchor.month - 2);
  final prevMonthKey = monthKeyFromDate(lastMonth);

  DateTime clampedDay(DateTime monthStart, int day) {
    final lastDay = DateTime(monthStart.year, monthStart.month + 1, 0).day;
    return DateTime(
      monthStart.year,
      monthStart.month,
      day.clamp(1, lastDay),
      12,
    );
  }

  final recentDay = anchor.day;
  DateTime thisMonthDay(int preferred) => clampedDay(
        thisMonth,
        preferred > recentDay ? recentDay : preferred,
      );

  var repo = await repository.updateExchangeRates(
    const {'MYR': 1.0, 'USD': 4.42, 'CNY': 0.61, 'SGD': 3.30},
    const ['MYR', 'USD', 'CNY', 'SGD'],
  );

  // 1. Accounts (multi-currency cash, eWallet, credit card, investment, retirement)
  const accounts = [
    Account(
      id: 'demo_acc_maybank',
      name: 'Maybank 储蓄卡',
      accountType: AccountType.bankSaving,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 8600,
      currentBalance: 8600,
    ),
    Account(
      id: 'demo_acc_tng',
      name: 'Touch n Go 钱包',
      accountType: AccountType.eWallet,
      reportGroup: ReportGroup.cash,
      currency: 'MYR',
      initialBalance: 1150,
      currentBalance: 1150,
    ),
    Account(
      id: 'demo_acc_visa',
      name: 'Maybank Visa 信用卡',
      accountType: AccountType.creditCard,
      reportGroup: ReportGroup.credit,
      currency: 'MYR',
      initialBalance: -620,
      currentBalance: -620,
      creditLimit: 10000,
      statementDay: 25,
      paymentDueDay: 14,
    ),
    Account(
      id: 'demo_acc_mmf',
      name: '闲钱货币基金',
      accountType: AccountType.moneyMarketFund,
      reportGroup: ReportGroup.investment,
      currency: 'MYR',
      initialBalance: 16500,
      currentBalance: 16500,
    ),
    Account(
      id: 'demo_acc_us_stock',
      name: '美股券商账户',
      accountType: AccountType.trading,
      reportGroup: ReportGroup.investment,
      currency: 'USD',
      initialBalance: 4800,
      currentBalance: 4800,
    ),
    Account(
      id: 'demo_acc_epf',
      name: 'EPF 公积金',
      accountType: AccountType.pension,
      reportGroup: ReportGroup.retirement,
      currency: 'MYR',
      initialBalance: 45200,
      currentBalance: 45200,
    ),
  ];
  for (final account in accounts) {
    repo = await repo.addAccount(account);
  }

  // 2. Categories (12 Chinese categories across expense, income, transfer)
  const categories = [
    Category(id: 'demo_cat_food', name: '餐饮', type: CategoryType.expense, sortOrder: 1),
    Category(id: 'demo_cat_transport', name: '交通', type: CategoryType.expense, sortOrder: 2),
    Category(id: 'demo_cat_drink', name: '饮品', type: CategoryType.expense, sortOrder: 3),
    Category(id: 'demo_cat_shopping', name: '购物', type: CategoryType.expense, sortOrder: 4),
    Category(id: 'demo_cat_daily', name: '日用', type: CategoryType.expense, sortOrder: 5),
    Category(id: 'demo_cat_sport', name: '运动', type: CategoryType.expense, sortOrder: 6),
    Category(id: 'demo_cat_fun', name: '娱乐', type: CategoryType.expense, sortOrder: 7),
    Category(id: 'demo_cat_housing', name: '住房', type: CategoryType.expense, sortOrder: 8),
    Category(id: 'demo_cat_health', name: '医疗', type: CategoryType.expense, sortOrder: 9),
    Category(id: 'demo_cat_salary', name: '工资薪金', type: CategoryType.income, sortOrder: 1),
    Category(id: 'demo_cat_bonus', name: '副业奖金', type: CategoryType.income, sortOrder: 2),
    Category(id: 'demo_cat_transfer', name: '账户转账', type: CategoryType.transfer, sortOrder: 1),
  ];
  for (final category in categories) {
    repo = await repo.addCategory(category);
  }

  // 3. Budgets (effective from last month so both MoM and current month work)
  final budgets = [
    Budget(
      id: 'demo_b_food',
      categoryId: 'demo_cat_food',
      monthKey: prevMonthKey,
      amount: 1000,
      currency: 'MYR',
      alertThreshold: 0.8,
    ),
    Budget(
      id: 'demo_b_transport',
      categoryId: 'demo_cat_transport',
      monthKey: prevMonthKey,
      amount: 450,
      currency: 'MYR',
      alertThreshold: 0.8,
    ),
    Budget(
      id: 'demo_b_drink',
      categoryId: 'demo_cat_drink',
      monthKey: prevMonthKey,
      amount: 200,
      currency: 'MYR',
      alertThreshold: 0.8,
    ),
    Budget(
      id: 'demo_b_shopping',
      categoryId: 'demo_cat_shopping',
      monthKey: prevMonthKey,
      amount: 800,
      currency: 'MYR',
      alertThreshold: 0.8,
    ),
    Budget(
      id: 'demo_b_housing',
      categoryId: 'demo_cat_housing',
      monthKey: prevMonthKey,
      amount: 1800,
      currency: 'MYR',
      alertThreshold: 0.85,
    ),
    Budget(
      id: 'demo_b_sport',
      categoryId: 'demo_cat_sport',
      monthKey: prevMonthKey,
      amount: 300,
      currency: 'MYR',
      alertThreshold: 0.8,
    ),
  ];
  for (final budget in budgets) {
    repo = await repo.addBudget(budget);
  }

  // 4. Three months of realistic transactions (for KPIs, MoM, trends & live composer)
  final transactions = <FinanceTransaction>[
    // Two months ago
    FinanceTransaction(
      id: 'demo_tx_m2_salary',
      type: TransactionType.income,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_salary',
      amount: 9000,
      currency: 'MYR',
      transactionDate: clampedDay(twoMonthsAgo, 1),
      merchant: '科技公司发薪',
      description: '月度薪资',
    ),
    FinanceTransaction(
      id: 'demo_tx_m2_rent',
      type: TransactionType.expense,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_housing',
      amount: 1500,
      currency: 'MYR',
      transactionDate: clampedDay(twoMonthsAgo, 3),
      merchant: '公寓房租',
    ),
    FinanceTransaction(
      id: 'demo_tx_m2_food',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_food',
      amount: 820,
      currency: 'MYR',
      transactionDate: clampedDay(twoMonthsAgo, 18),
      merchant: '日常餐饮汇总',
    ),
    FinanceTransaction(
      id: 'demo_tx_m2_shop',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_shopping',
      amount: 540,
      currency: 'MYR',
      transactionDate: clampedDay(twoMonthsAgo, 21),
      merchant: 'Uniqlo',
    ),

    // Last month
    FinanceTransaction(
      id: 'demo_tx_m1_salary',
      type: TransactionType.income,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_salary',
      amount: 9000,
      currency: 'MYR',
      transactionDate: clampedDay(lastMonth, 1),
      merchant: '科技公司发薪',
      description: '月度薪资',
    ),
    FinanceTransaction(
      id: 'demo_tx_m1_rent',
      type: TransactionType.expense,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_housing',
      amount: 1500,
      currency: 'MYR',
      transactionDate: clampedDay(lastMonth, 3),
      merchant: '公寓房租',
    ),
    FinanceTransaction(
      id: 'demo_tx_m1_food',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_food',
      amount: 910,
      currency: 'MYR',
      transactionDate: clampedDay(lastMonth, 15),
      merchant: '餐饮消费',
    ),
    FinanceTransaction(
      id: 'demo_tx_m1_transport',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_transport',
      amount: 310,
      currency: 'MYR',
      transactionDate: clampedDay(lastMonth, 17),
      merchant: 'Grab / LRT',
    ),
    FinanceTransaction(
      id: 'demo_tx_m1_repay',
      type: TransactionType.transfer,
      accountId: 'demo_acc_maybank',
      toAccountId: 'demo_acc_visa',
      categoryId: 'demo_cat_transfer',
      amount: 600,
      currency: 'MYR',
      toCurrency: 'MYR',
      transactionDate: clampedDay(lastMonth, 20),
      description: '上月信用卡还款',
    ),

    // Current month (drives live budget impact & recent activity)
    FinanceTransaction(
      id: 'demo_tx_cur_salary',
      type: TransactionType.income,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_salary',
      amount: 9200,
      currency: 'MYR',
      transactionDate: thisMonthDay(1),
      merchant: '科技公司发薪',
      description: '本月基本薪资',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_bonus',
      type: TransactionType.income,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_bonus',
      amount: 1200,
      currency: 'MYR',
      transactionDate: thisMonthDay(6),
      merchant: '咨询顾问费',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_rent',
      type: TransactionType.expense,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_housing',
      amount: 1500,
      currency: 'MYR',
      transactionDate: thisMonthDay(2),
      merchant: '公寓房租',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_food_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_food',
      amount: 245,
      currency: 'MYR',
      transactionDate: thisMonthDay(5),
      merchant: 'Jaya Grocer',
      description: '周末生鲜采购',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_food_2',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_food',
      amount: 268,
      currency: 'MYR',
      transactionDate: thisMonthDay(11),
      merchant: '海底捞聚餐',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_food_3',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_food',
      amount: 167,
      currency: 'MYR',
      transactionDate: thisMonthDay(19),
      merchant: '工作餐合集',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_drink_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_drink',
      amount: 48,
      currency: 'MYR',
      transactionDate: thisMonthDay(8),
      merchant: 'ZUS Coffee',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_drink_2',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_drink',
      amount: 48,
      currency: 'MYR',
      transactionDate: thisMonthDay(18),
      merchant: '霸王茶姬',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_trans_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_transport',
      amount: 145,
      currency: 'MYR',
      transactionDate: thisMonthDay(9),
      merchant: 'Petronas 加油',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_trans_2',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_transport',
      amount: 95,
      currency: 'MYR',
      transactionDate: thisMonthDay(20),
      merchant: 'Grab 通勤',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_shop_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_shopping',
      amount: 690,
      currency: 'MYR',
      transactionDate: thisMonthDay(14),
      merchant: 'Shopee / Lazada',
      description: '电子配件与衣物',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_sport_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_sport',
      amount: 120,
      currency: 'MYR',
      transactionDate: thisMonthDay(12),
      merchant: 'Anytime Fitness',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_daily_1',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_daily',
      amount: 86,
      currency: 'MYR',
      transactionDate: thisMonthDay(16),
      merchant: 'Watsons',
    ),
    FinanceTransaction(
      id: 'demo_tx_cur_planned_util',
      type: TransactionType.expense,
      accountId: 'demo_acc_maybank',
      categoryId: 'demo_cat_housing',
      amount: 180,
      currency: 'MYR',
      transactionDate: clampedDay(thisMonth, 28),
      merchant: '水电网费',
      description: '预计月底扣款',
      status: TransactionStatus.planned,
    ),
  ];
  repo = await repo.addTransactions(transactions);

  // 5. Asset snapshots (makes investment P&L & net worth trend rich)
  final snapshots = [
    AssetSnapshot(
      id: 'demo_snap_mmf_1',
      accountId: 'demo_acc_mmf',
      snapshotDate: clampedDay(twoMonthsAgo, 28),
      marketValue: 16800,
      costBasis: 16500,
      unrealizedPnl: 300,
    ),
    AssetSnapshot(
      id: 'demo_snap_mmf_2',
      accountId: 'demo_acc_mmf',
      snapshotDate: clampedDay(lastMonth, 28),
      marketValue: 17450,
      costBasis: 16500,
      unrealizedPnl: 950,
    ),
    AssetSnapshot(
      id: 'demo_snap_mmf_3',
      accountId: 'demo_acc_mmf',
      snapshotDate: thisMonthDay(25),
      marketValue: 18520,
      costBasis: 17000,
      unrealizedPnl: 1520,
    ),
    AssetSnapshot(
      id: 'demo_snap_us_1',
      accountId: 'demo_acc_us_stock',
      snapshotDate: clampedDay(twoMonthsAgo, 28),
      marketValue: 4920,
      costBasis: 4800,
      unrealizedPnl: 120,
    ),
    AssetSnapshot(
      id: 'demo_snap_us_2',
      accountId: 'demo_acc_us_stock',
      snapshotDate: clampedDay(lastMonth, 28),
      marketValue: 5180,
      costBasis: 4800,
      unrealizedPnl: 380,
    ),
    AssetSnapshot(
      id: 'demo_snap_us_3',
      accountId: 'demo_acc_us_stock',
      snapshotDate: thisMonthDay(25),
      marketValue: 5460,
      costBasis: 4800,
      unrealizedPnl: 660,
    ),
  ];
  for (final snap in snapshots) {
    repo = await repo.addAssetSnapshot(snap);
  }

  // 6. Quick Templates (one-tap chips inside the redesigned Composer Hero Card)
  const templates = [
    TransactionTemplate(
      id: 'demo_tpl_lunch',
      name: '工作午餐',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_food',
      amount: 18.5,
      currency: 'MYR',
      merchant: '写字楼食堂',
    ),
    TransactionTemplate(
      id: 'demo_tpl_coffee',
      name: '日常咖啡',
      type: TransactionType.expense,
      accountId: 'demo_acc_tng',
      categoryId: 'demo_cat_drink',
      amount: 12.0,
      currency: 'MYR',
      merchant: 'ZUS Coffee',
    ),
    TransactionTemplate(
      id: 'demo_tpl_grab',
      name: '通勤打车',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_transport',
      amount: 24.0,
      currency: 'MYR',
      merchant: 'Grab',
    ),
    TransactionTemplate(
      id: 'demo_tpl_gym',
      name: '运动打卡',
      type: TransactionType.expense,
      accountId: 'demo_acc_visa',
      categoryId: 'demo_cat_sport',
      amount: 35.0,
      currency: 'MYR',
      merchant: '健身房',
    ),
  ];
  for (final template in templates) {
    repo = await repo.saveTransactionTemplate(template);
  }

  await repo.database.setMetaValue(_previewDemoSeededKey, 'v1');
  return repo.refresh();
}
