import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';

// Selected month/year provider
final selectedMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

// Date range for the selected month
final selectedMonthDateRangeProvider = Provider<Map<String, DateTime>>((ref) {
  final selectedMonth = ref.watch(selectedMonthProvider);
  final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
  return {'startDate': startDate, 'endDate': endDate};
});

// Previous month date range for comparison
final previousMonthDateRangeProvider = Provider<Map<String, DateTime>>((ref) {
  final selectedMonth = ref.watch(selectedMonthProvider);
  final startDate = DateTime(selectedMonth.year, selectedMonth.month - 1, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month, 0);
  return {'startDate': startDate, 'endDate': endDate};
});

// Total balance (net worth)
final totalBalanceProvider = StreamProvider<double>((ref) {
  final accountsDao = ref.watch(accountsDaoProvider);
  return accountsDao.watchTotalBalance();
});

// Total income for selected month
final totalIncomeProvider = StreamProvider<double>((ref) {
  final dateRange = ref.watch(selectedMonthDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTotalIncome(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Total expense for selected month
final totalExpenseProvider = StreamProvider<double>((ref) {
  final dateRange = ref.watch(selectedMonthDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTotalExpense(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Previous month income for comparison
final previousMonthIncomeProvider = FutureProvider<double>((ref) async {
  final dateRange = ref.watch(previousMonthDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.getTotalIncome(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Previous month expense for comparison
final previousMonthExpenseProvider = FutureProvider<double>((ref) async {
  final dateRange = ref.watch(previousMonthDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.getTotalExpense(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Spending by category
final spendingByCategoryProvider = StreamProvider<Map<String, double>>((ref) {
  final dateRange = ref.watch(selectedMonthDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchSpendingByCategory(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Recent transactions
final recentTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchRecentTransactions(5);
});

// Upcoming reminders (next 30 days)
final upcomingRemindersProvider = StreamProvider<List<Reminder>>((ref) {
  final remindersDao = ref.watch(remindersDaoProvider);
  final now = DateTime.now();
  final thirtyDaysLater = now.add(const Duration(days: 30));
  return remindersDao.watchUpcomingReminders(thirtyDaysLater);
});

// All accounts
final allAccountsProvider = StreamProvider<List<Account>>((ref) {
  final accountsDao = ref.watch(accountsDaoProvider);
  return accountsDao.watchAllAccounts();
});

// Helper class for dashboard data
class DashboardData {
  final double totalBalance;
  final double totalIncome;
  final double totalExpense;
  final double previousMonthIncome;
  final double previousMonthExpense;
  final Map<String, double> spendingByCategory;
  final List<Transaction> recentTransactions;
  final List<Reminder> upcomingReminders;
  final List<Account> accounts;

  DashboardData({
    required this.totalBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.previousMonthIncome,
    required this.previousMonthExpense,
    required this.spendingByCategory,
    required this.recentTransactions,
    required this.upcomingReminders,
    required this.accounts,
  });

  double get incomeChange {
    if (previousMonthIncome == 0) return 0;
    return ((totalIncome - previousMonthIncome) / previousMonthIncome) * 100;
  }

  double get expenseChange {
    if (previousMonthExpense == 0) return 0;
    return ((totalExpense - previousMonthExpense) / previousMonthExpense) * 100;
  }

  double get totalSpending => spendingByCategory.values.fold(0, (a, b) => a + b);
}

// Combined dashboard data provider
final dashboardDataProvider = Provider<DashboardData>((ref) {
  final totalBalance = ref.watch(totalBalanceProvider).valueOrNull ?? 0;
  final totalIncome = ref.watch(totalIncomeProvider).valueOrNull ?? 0;
  final totalExpense = ref.watch(totalExpenseProvider).valueOrNull ?? 0;
  final previousMonthIncome =
      ref.watch(previousMonthIncomeProvider).valueOrNull ?? 0;
  final previousMonthExpense =
      ref.watch(previousMonthExpenseProvider).valueOrNull ?? 0;
  final spendingByCategory =
      ref.watch(spendingByCategoryProvider).valueOrNull ?? {};
  final recentTransactions =
      ref.watch(recentTransactionsProvider).valueOrNull ?? [];
  final upcomingReminders =
      ref.watch(upcomingRemindersProvider).valueOrNull ?? [];
  final accounts = ref.watch(allAccountsProvider).valueOrNull ?? [];

  return DashboardData(
    totalBalance: totalBalance,
    totalIncome: totalIncome,
    totalExpense: totalExpense,
    previousMonthIncome: previousMonthIncome,
    previousMonthExpense: previousMonthExpense,
    spendingByCategory: spendingByCategory,
    recentTransactions: recentTransactions,
    upcomingReminders: upcomingReminders,
    accounts: accounts,
  );
});
