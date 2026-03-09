import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';

// Report period enum
enum ReportPeriod { week, month, year }

// Selected report period provider
final selectedReportPeriodProvider = StateProvider<ReportPeriod>((ref) {
  return ReportPeriod.month;
});

// Date range for the selected period
final reportDateRangeProvider = Provider<Map<String, DateTime>>((ref) {
  final period = ref.watch(selectedReportPeriodProvider);
  final now = DateTime.now();
  
  switch (period) {
    case ReportPeriod.week:
      final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
      final startDate = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
      final endDate = startDate.add(const Duration(days: 6));
      return {'startDate': startDate, 'endDate': endDate};
    case ReportPeriod.month:
      final startDate = DateTime(now.year, now.month, 1);
      final endDate = DateTime(now.year, now.month + 1, 0);
      return {'startDate': startDate, 'endDate': endDate};
    case ReportPeriod.year:
      final startDate = DateTime(now.year, 1, 1);
      final endDate = DateTime(now.year, 12, 31);
      return {'startDate': startDate, 'endDate': endDate};
  }
});

// Total income for report period
final reportTotalIncomeProvider = StreamProvider<double>((ref) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTotalIncome(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Total expense for report period
final reportTotalExpenseProvider = StreamProvider<double>((ref) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTotalExpense(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Net savings (income - expenses)
final reportNetSavingsProvider = Provider<double>((ref) {
  final income = ref.watch(reportTotalIncomeProvider).valueOrNull ?? 0;
  final expense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0;
  return income - expense;
});

// Savings rate percentage
final reportSavingsRateProvider = Provider<double>((ref) {
  final income = ref.watch(reportTotalIncomeProvider).valueOrNull ?? 0;
  final expense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0;
  if (income == 0) return 0;
  return ((income - expense) / income) * 100;
});

// Spending by category
final reportSpendingByCategoryProvider = StreamProvider<Map<String, double>>((ref) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchSpendingByCategory(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Transactions for report period
final reportTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTransactionsByDateRange(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Average daily spend
final reportAvgDailySpendProvider = Provider<double>((ref) {
  final expense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0;
  final dateRange = ref.watch(reportDateRangeProvider);
  final days = dateRange['endDate']!.difference(dateRange['startDate']!).inDays + 1;
  if (days == 0) return 0;
  return expense / days;
});

// Biggest expense category
final reportBiggestExpenseProvider = Provider<String>((ref) {
  final spending = ref.watch(reportSpendingByCategoryProvider).valueOrNull ?? {};
  if (spending.isEmpty) return 'None';
  String biggest = '';
  double maxAmount = 0;
  spending.forEach((category, amount) {
    if (amount > maxAmount) {
      maxAmount = amount;
      biggest = category;
    }
  });
  return biggest;
});

// All accounts
final reportAccountsProvider = StreamProvider<List<Account>>((ref) {
  final accountsDao = ref.watch(accountsDaoProvider);
  return accountsDao.watchAllAccounts();
});

// Transactions by account for report period
final reportTransactionsByAccountProvider = StreamProvider.family<List<Transaction>, String>((ref, accountId) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTransactionsByDateRange(
    dateRange['startDate']!,
    dateRange['endDate']!,
  );
});

// Account spending data
class AccountSpending {
  final Account account;
  final double totalDebits;
  final double totalCredits;
  final List<Transaction> transactions;

  AccountSpending({
    required this.account,
    required this.totalDebits,
    required this.totalCredits,
    required this.transactions,
  });
}

// Account spending by account
final reportAccountSpendingProvider = Provider<List<AccountSpending>>((ref) {
  final accounts = ref.watch(reportAccountsProvider).valueOrNull ?? [];
  final transactions = ref.watch(reportTransactionsProvider).valueOrNull ?? [];
  
  return accounts.map((account) {
    final accountTransactions = transactions.where((t) => t.accountId == account.id).toList();
    final debits = accountTransactions
        .where((t) => t.type == 'debit')
        .fold(0.0, (sum, t) => sum + t.amount);
    final credits = accountTransactions
        .where((t) => t.type == 'credit')
        .fold(0.0, (sum, t) => sum + t.amount);
    
    return AccountSpending(
      account: account,
      totalDebits: debits,
      totalCredits: credits,
      transactions: accountTransactions,
    );
  }).toList();
});

// Calendar data - daily spending for the month
class DailySpending {
  final DateTime date;
  final double amount;

  DailySpending({required this.date, required this.amount});
}

final reportDailySpendingProvider = Provider<List<DailySpending>>((ref) {
  final transactions = ref.watch(reportTransactionsProvider).valueOrNull ?? [];
  final dateRange = ref.watch(reportDateRangeProvider);
  
  final Map<String, double> dailyMap = {};
  
  for (final transaction in transactions) {
    if (transaction.type == 'debit') {
      final date = DateTime.fromMillisecondsSinceEpoch(transaction.date);
      final key = '${date.year}-${date.month}-${date.day}';
      dailyMap[key] = (dailyMap[key] ?? 0) + transaction.amount;
    }
  }
  
  final List<DailySpending> result = [];
  var currentDate = dateRange['startDate']!;
  final endDate = dateRange['endDate']!;
  
  while (!currentDate.isAfter(endDate)) {
    final key = '${currentDate.year}-${currentDate.month}-${currentDate.day}';
    result.add(DailySpending(
      date: currentDate,
      amount: dailyMap[key] ?? 0,
    ));
    currentDate = currentDate.add(const Duration(days: 1));
  }
  
  return result;
});

// Max daily spend for intensity calculation
final reportMaxDailySpendProvider = Provider<double>((ref) {
  final dailySpending = ref.watch(reportDailySpendingProvider);
  if (dailySpending.isEmpty) return 0;
  double max = 0;
  for (final day in dailySpending) {
    if (day.amount > max) max = day.amount;
  }
  return max;
});

// Trends - 6 months data
class MonthlyTrend {
  final DateTime month;
  final double income;
  final double expense;

  MonthlyTrend({required this.month, required this.income, required this.expense});
}

final reportMonthlyTrendsProvider = FutureProvider<List<MonthlyTrend>>((ref) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final now = DateTime.now();
  final List<MonthlyTrend> trends = [];
  
  for (int i = 5; i >= 0; i--) {
    final month = DateTime(now.year, now.month - i, 1);
    final endOfMonth = DateTime(now.year, now.month - i + 1, 0);
    
    final income = await transactionsDao.getTotalIncome(month, endOfMonth);
    final expense = await transactionsDao.getTotalExpense(month, endOfMonth);
    
    trends.add(MonthlyTrend(
      month: month,
      income: income,
      expense: expense,
    ));
  }
  
  return trends;
});

// Previous month data for comparison
final reportPreviousMonthDataProvider = FutureProvider<Map<String, double>>((ref) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final now = DateTime.now();
  final previousMonth = DateTime(now.year, now.month - 1, 1);
  final endOfPreviousMonth = DateTime(now.year, now.month, 0);
  
  final income = await transactionsDao.getTotalIncome(previousMonth, endOfPreviousMonth);
  final expense = await transactionsDao.getTotalExpense(previousMonth, endOfPreviousMonth);
  
  return {'income': income, 'expense': expense};
});

// Month-over-month expense change percentage
final reportExpenseChangeProvider = Provider<double>((ref) {
  final currentExpense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0;
  final previousData = ref.watch(reportPreviousMonthDataProvider).valueOrNull;
  
  if (previousData == null) return 0;
  final previousExpense = previousData['expense'] ?? 0;
  if (previousExpense == 0) return 0;
  
  return ((currentExpense - previousExpense) / previousExpense) * 100;
});

// Top category for insight
class TopCategoryInsight {
  final String category;
  final double amount;
  final double percentChange;

  TopCategoryInsight({
    required this.category,
    required this.amount,
    required this.percentChange,
  });
}

final reportTopCategoryInsightProvider = Provider<TopCategoryInsight?>((ref) {
  final currentSpending = ref.watch(reportSpendingByCategoryProvider).valueOrNull ?? {};
  if (currentSpending.isEmpty) return null;
  
  // Get current month
  final now = DateTime.now();
  final currentMonth = DateTime(now.year, now.month, 1);
  final endOfMonth = DateTime(now.year, now.month + 1, 0);
  
  // Find top category
  String topCategory = '';
  double topAmount = 0;
  currentSpending.forEach((category, amount) {
    if (amount > topAmount) {
      topAmount = amount;
      topCategory = category;
    }
  });
  
  if (topCategory.isEmpty) return null;
  
  // Get previous month spending for comparison
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final previousMonth = DateTime(now.year, now.month - 1, 1);
  final endOfPreviousMonth = DateTime(now.year, now.month, 0);
  
  // This is a simplified version - in real app we'd compute this more precisely
  return TopCategoryInsight(
    category: topCategory,
    amount: topAmount,
    percentChange: ref.watch(reportExpenseChangeProvider),
  );
});

// Transactions by specific category and date range
final reportTransactionsByCategoryProvider = StreamProvider.family<List<Transaction>, String>((ref, category) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  
  // Filter transactions by category within date range
  return transactionsDao.watchTransactionsByDateRange(
    dateRange['startDate']!,
    dateRange['endDate']!,
  ).map((transactions) => transactions.where((t) => t.category == category).toList());
});

// Week totals for calendar
final reportWeeklyTotalsProvider = Provider<List<double>>((ref) {
  final dailySpending = ref.watch(reportDailySpendingProvider);
  final List<double> weeklyTotals = [];
  
  for (int i = 0; i < dailySpending.length; i += 7) {
    double weekTotal = 0;
    for (int j = i; j < i + 7 && j < dailySpending.length; j++) {
      weekTotal += dailySpending[j].amount;
    }
    weeklyTotals.add(weekTotal);
  }
  
  return weeklyTotals;
});

// Transactions for a specific day
final reportTransactionsByDayProvider = StreamProvider.family<List<Transaction>, DateTime>((ref, day) {
  final dateRange = ref.watch(reportDateRangeProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  
  final startOfDay = DateTime(day.year, day.month, day.day);
  final endOfDay = DateTime(day.year, day.month, day.day, 23, 59, 59);
  
  return transactionsDao.watchTransactionsByDateRange(startOfDay, endOfDay);
});
