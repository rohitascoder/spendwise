import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendwise/core/database/database.dart';

// Provider for the database instance
final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

// Provider for the accounts DAO
final accountsDaoProvider = Provider<AccountsDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.accountsDao;
});

// Provider for the transactions DAO
final transactionsDaoProvider = Provider<TransactionsDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.transactionsDao;
});

// Provider for the budgets DAO
final budgetsDaoProvider = Provider<BudgetsDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.budgetsDao;
});

// Provider for the reminders DAO
final remindersDaoProvider = Provider<RemindersDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.remindersDao;
});

// Provider for the loans DAO
final loansDaoProvider = Provider<LoansDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.loansDao;
});

// Provider for the investments DAO
final investmentsDaoProvider = Provider<InvestmentsDao>((ref) {
  final database = ref.watch(databaseProvider);
  return database.investmentsDao;
});

// Provider for all accounts
final accountsProvider = StreamProvider<List<Account>>((ref) {
  final accountsDao = ref.watch(accountsDaoProvider);
  return accountsDao.watchAllAccounts();
});

// Provider for all transactions
final transactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchAllTransactions();
});

// Provider for all budgets
final budgetsProvider = StreamProvider<List<Budget>>((ref) {
  final budgetsDao = ref.watch(budgetsDaoProvider);
  return budgetsDao.watchAllBudgets();
});

// Provider for all reminders
final remindersProvider = StreamProvider<List<Reminder>>((ref) {
  final remindersDao = ref.watch(remindersDaoProvider);
  return remindersDao.watchAllReminders();
});

// Provider for all loans
final loansProvider = StreamProvider<List<Loan>>((ref) {
  final loansDao = ref.watch(loansDaoProvider);
  return loansDao.watchAllLoans();
});

// Provider for all investments
final investmentsProvider = StreamProvider<List<Investment>>((ref) {
  final investmentsDao = ref.watch(investmentsDaoProvider);
  return investmentsDao.watchAllInvestments();
});

// Provider for transactions by account
final transactionsByAccountProvider = StreamProvider.family<List<Transaction>, String>((ref, accountId) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTransactionsByAccountId(accountId);
});

// Provider for transactions by date range
final transactionsByDateRangeProvider = StreamProvider.family<List<Transaction>, Map<String, DateTime>>((ref, dateRange) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final startDate = dateRange['startDate']!;
  final endDate = dateRange['endDate']!;
  return transactionsDao.watchTransactionsByDateRange(startDate, endDate);
});

// Provider for transactions by category
final transactionsByCategoryProvider = StreamProvider.family<List<Transaction>, String>((ref, category) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchTransactionsByCategory(category);
});

// Provider for budgets by period
final budgetsByPeriodProvider = StreamProvider.family<List<Budget>, String>((ref, period) {
  final budgetsDao = ref.watch(budgetsDaoProvider);
  return budgetsDao.watchBudgetsByPeriod(period);
});

// Provider for loans by type
final loansByTypeProvider = StreamProvider.family<List<Loan>, String>((ref, type) {
  final loansDao = ref.watch(loansDaoProvider);
  return loansDao.watchLoansByType(type);
});

// Provider for investments by type
final investmentsByTypeProvider = StreamProvider.family<List<Investment>, String>((ref, type) {
  final investmentsDao = ref.watch(investmentsDaoProvider);
  return investmentsDao.watchInvestmentsByType(type);
});

// Provider for accounts by type
final accountsByTypeProvider = StreamProvider.family<List<Account>, String>((ref, type) {
  final accountsDao = ref.watch(accountsDaoProvider);
  return accountsDao.watchAccountsByType(type);
});

// Provider for upcoming reminders
final upcomingRemindersProvider = StreamProvider.family<List<Reminder>, DateTime>((ref, dueDate) {
  final remindersDao = ref.watch(remindersDaoProvider);
  return remindersDao.watchUpcomingReminders(dueDate);
});

// Provider for reminders by account
final remindersByAccountProvider = StreamProvider.family<List<Reminder>, String?>((ref, accountId) {
  final remindersDao = ref.watch(remindersDaoProvider);
  return remindersDao.watchRemindersByAccountId(accountId);
});

// Provider for loans by account
final loansByAccountProvider = StreamProvider.family<List<Loan>, String?>((ref, accountId) {
  final loansDao = ref.watch(loansDaoProvider);
  return loansDao.watchLoansByAccountId(accountId);
});

// Provider for spent amount by category and date range
final spentByCategoryProvider = StreamProvider.family<double, Map<String, dynamic>>((ref, params) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final category = params['category'] as String;
  final startDate = params['startDate'] as DateTime;
  final endDate = params['endDate'] as DateTime;
  return transactionsDao.watchSpentAmountByCategory(category, startDate, endDate);
});

// Provider for bookmarked transactions
final bookmarkedTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.watchBookmarkedTransactions();
});