import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';

// Budget period enum
enum BudgetPeriod {
  weekly,
  monthly,
  yearly,
  custom,
}

// Period selector state
class BudgetPeriodSelector {
  final BudgetPeriod period;
  final DateTime startDate;
  final DateTime endDate;

  const BudgetPeriodSelector({
    required this.period,
    required this.startDate,
    required this.endDate,
  });

  BudgetPeriodSelector copyWith({
    BudgetPeriod? period,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return BudgetPeriodSelector(
      period: period ?? this.period,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
    );
  }

  static BudgetPeriodSelector thisWeek() {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final endOfWeek = now.add(Duration(days: 7 - now.weekday));
    return BudgetPeriodSelector(
      period: BudgetPeriod.weekly,
      startDate: DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day),
      endDate: DateTime(endOfWeek.year, endOfWeek.month, endOfWeek.day, 23, 59, 59),
    );
  }

  static BudgetPeriodSelector thisMonth() {
    final now = DateTime.now();
    return BudgetPeriodSelector(
      period: BudgetPeriod.monthly,
      startDate: DateTime(now.year, now.month, 1),
      endDate: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
    );
  }

  static BudgetPeriodSelector custom(DateTime start, DateTime end) {
    return BudgetPeriodSelector(
      period: BudgetPeriod.custom,
      startDate: start,
      endDate: end,
    );
  }
}

// Budget period selector provider
final budgetPeriodSelectorProvider = StateProvider<BudgetPeriodSelector>((ref) {
  return BudgetPeriodSelector.thisMonth();
});

// Budget with calculated spent amount
class BudgetWithSpent {
  final Budget budget;
  final double calculatedSpent;
  final double remaining;
  final double percentUsed;

  BudgetWithSpent({
    required this.budget,
    required this.calculatedSpent,
  })  : remaining = budget.amount - calculatedSpent,
        percentUsed = budget.amount > 0 ? (calculatedSpent / budget.amount) * 100 : 0;

  bool get isOverBudget => calculatedSpent > budget.amount;
  double get overAmount => isOverBudget ? calculatedSpent - budget.amount : 0;
}

// Watch budgets for current period
final budgetsForPeriodProvider = StreamProvider<List<Budget>>((ref) async* {
  final budgetsDao = ref.watch(budgetsDaoProvider);
  final periodSelector = ref.watch(budgetPeriodSelectorProvider);
  
  // Get budgets that overlap with the selected period
  yield* budgetsDao.watchAllBudgets().map((budgets) {
    return budgets.where((budget) {
      final budgetStart = DateTime.fromMillisecondsSinceEpoch(budget.startDate);
      final budgetEnd = DateTime.fromMillisecondsSinceEpoch(budget.endDate);
      return budgetStart.isBefore(periodSelector.endDate) && 
             budgetEnd.isAfter(periodSelector.startDate);
    }).toList();
  });
});

// Calculate spent for a specific budget
final budgetSpentProvider = FutureProvider.family<double, String>((ref, budgetId) async {
  final budgetsDao = ref.watch(budgetsDaoProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  
  final budget = await budgetsDao.getBudgetById(budgetId);
  if (budget == null) return 0.0;
  
  final startDate = DateTime.fromMillisecondsSinceEpoch(budget.startDate);
  final endDate = DateTime.fromMillisecondsSinceEpoch(budget.endDate);
  
  return transactionsDao.getSpentAmountByCategory(
    budget.category,
    startDate,
    endDate,
  );
});

// Budget with spent calculation
final budgetWithSpentProvider = FutureProvider.family<BudgetWithSpent?, String>((ref, budgetId) async {
  final budgetsDao = ref.watch(budgetsDaoProvider);
  final transactionsDao = ref.watch(transactionsDaoProvider);
  
  final budget = await budgetsDao.getBudgetById(budgetId);
  if (budget == null) return null;
  
  final startDate = DateTime.fromMillisecondsSinceEpoch(budget.startDate);
  final endDate = DateTime.fromMillisecondsSinceEpoch(budget.endDate);
  
  final calculatedSpent = await transactionsDao.getSpentAmountByCategory(
    budget.category,
    startDate,
    endDate,
  );
  
  return BudgetWithSpent(budget: budget, calculatedSpent: calculatedSpent);
});

// All budgets with spent calculation for current period
final budgetsWithSpentProvider = FutureProvider<List<BudgetWithSpent>>((ref) async {
  final budgetsAsync = ref.watch(budgetsForPeriodProvider);
  final budgets = budgetsAsync.valueOrNull ?? [];
  
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final periodSelector = ref.watch(budgetPeriodSelectorProvider);
  
  final List<BudgetWithSpent> result = [];
  
  for (final budget in budgets) {
    final startDate = DateTime.fromMillisecondsSinceEpoch(budget.startDate);
    final endDate = DateTime.fromMillisecondsSinceEpoch(budget.endDate);
    
    // Calculate overlap period
    final effectiveStart = startDate.isAfter(periodSelector.startDate) 
        ? startDate 
        : periodSelector.startDate;
    final effectiveEnd = endDate.isBefore(periodSelector.endDate) 
        ? endDate 
        : periodSelector.endDate;
    
    final calculatedSpent = await transactionsDao.getSpentAmountByCategory(
      budget.category,
      effectiveStart,
      effectiveEnd,
    );
    
    result.add(BudgetWithSpent(budget: budget, calculatedSpent: calculatedSpent));
  }
  
  return result;
});

// Total budgeted amount for current period
final totalBudgetedProvider = Provider<double>((ref) {
  final budgetsAsync = ref.watch(budgetsWithSpentProvider);
  return budgetsAsync.when(
    data: (budgets) => budgets.fold(0.0, (sum, b) => sum + b.budget.amount),
    loading: () => 0.0,
    error: (_, __) => 0.0,
  );
});

// Total spent amount for current period
final totalSpentProvider = Provider<double>((ref) {
  final budgetsAsync = ref.watch(budgetsWithSpentProvider);
  return budgetsAsync.when(
    data: (budgets) => budgets.fold(0.0, (sum, b) => sum + b.calculatedSpent),
    loading: () => 0.0,
    error: (_, __) => 0.0,
  );
});

// Budget CRUD operations
class BudgetNotifier extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> addBudget({
    required String category,
    required double amount,
    required BudgetPeriod period,
    required DateTime startDate,
    required DateTime endDate,
    required bool carryover,
    required int color,
  }) async {
    state = const AsyncValue.loading();
    try {
      final budgetsDao = ref.read(budgetsDaoProvider);
      
      // Calculate actual end date based on period
      DateTime actualEndDate;
      if (period == BudgetPeriod.weekly) {
        actualEndDate = startDate.add(const Duration(days: 7));
      } else if (period == BudgetPeriod.monthly) {
        actualEndDate = DateTime(startDate.year, startDate.month + 1, startDate.day - 1);
      } else if (period == BudgetPeriod.yearly) {
        actualEndDate = DateTime(startDate.year + 1, startDate.month, startDate.day - 1);
      } else {
        actualEndDate = endDate;
      }

      final budget = Budget(
        id: '',
        category: category,
        amount: amount,
        spent: 0,
        period: period.name,
        startDate: startDate.millisecondsSinceEpoch,
        endDate: actualEndDate.millisecondsSinceEpoch,
        carryover: carryover ? 1 : 0,
        color: color,
      );
      
      await budgetsDao.insertBudget(budget);
      ref.invalidate(budgetsForPeriodProvider);
      ref.invalidate(budgetsWithSpentProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateBudget(Budget budget) async {
    state = const AsyncValue.loading();
    try {
      final budgetsDao = ref.read(budgetsDaoProvider);
      await budgetsDao.updateBudget(budget);
      ref.invalidate(budgetsForPeriodProvider);
      ref.invalidate(budgetsWithSpentProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deleteBudget(String id) async {
    state = const AsyncValue.loading();
    try {
      final budgetsDao = ref.read(budgetsDaoProvider);
      await budgetsDao.deleteBudget(id);
      ref.invalidate(budgetsForPeriodProvider);
      ref.invalidate(budgetsWithSpentProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  // Auto-carryover: create next period budget with remaining amount
  Future<void> processCarryover(Budget currentBudget) async {
    if (currentBudget.carryover != 1) return;
    
    final budgetsDao = ref.read(budgetsDaoProvider);
    final transactionsDao = ref.read(transactionsDaoProvider);
    
    final startDate = DateTime.fromMillisecondsSinceEpoch(currentBudget.startDate);
    final endDate = DateTime.fromMillisecondsSinceEpoch(currentBudget.endDate);
    
    // Calculate spent
    final spent = await transactionsDao.getSpentAmountByCategory(
      currentBudget.category,
      startDate,
      endDate,
    );
    
    final remaining = currentBudget.amount - spent;
    if (remaining <= 0) return; // No carryover if over budget
    
    // Calculate next period dates
    final period = BudgetPeriod.values.firstWhere(
      (p) => p.name == currentBudget.period,
      orElse: () => BudgetPeriod.monthly,
    );
    
    DateTime nextStart;
    DateTime nextEnd;
    
    switch (period) {
      case BudgetPeriod.weekly:
        nextStart = endDate.add(const Duration(days: 1));
        nextEnd = nextStart.add(const Duration(days: 7));
        break;
      case BudgetPeriod.monthly:
        nextStart = DateTime(startDate.year, startDate.month + 1, startDate.day);
        nextEnd = DateTime(startDate.year, startDate.month + 2, startDate.day - 1);
        break;
      case BudgetPeriod.yearly:
        nextStart = DateTime(startDate.year + 1, startDate.month, startDate.day);
        nextEnd = DateTime(startDate.year + 2, startDate.month, startDate.day - 1);
        break;
      case BudgetPeriod.custom:
        final duration = endDate.difference(startDate);
        nextStart = endDate.add(const Duration(days: 1));
        nextEnd = nextStart.add(duration);
        break;
    }
    
    // Create next period budget with carryover
    final nextBudget = Budget(
      id: '',
      category: currentBudget.category,
      amount: currentBudget.amount + remaining,
      spent: 0,
      period: currentBudget.period,
      startDate: nextStart.millisecondsSinceEpoch,
      endDate: nextEnd.millisecondsSinceEpoch,
      carryover: currentBudget.carryover,
      color: currentBudget.color,
    );
    
    await budgetsDao.insertBudget(nextBudget);
    ref.invalidate(budgetsWithSpentProvider);
  }
}

final budgetNotifierProvider = AsyncNotifierProvider<BudgetNotifier, void>(
  () => BudgetNotifier(),
);

// Transactions for a specific budget category in current period
final budgetTransactionsProvider = FutureProvider.family<List<Transaction>, String>((ref, category) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final periodSelector = ref.watch(budgetPeriodSelectorProvider);
  
  final transactions = await transactionsDao.getTransactionsByCategory(category);
  
  return transactions.where((t) {
    final date = DateTime.fromMillisecondsSinceEpoch(t.date);
    return date.isAfter(periodSelector.startDate) && 
           date.isBefore(periodSelector.endDate) &&
           t.type == 'debit';
  }).toList();
});

// Daily spending for chart
class DailySpending {
  final DateTime date;
  final double amount;

  DailySpending({required this.date, required this.amount});
}

final budgetDailySpendingProvider = FutureProvider.family<List<DailySpending>, String>((ref, category) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final periodSelector = ref.watch(budgetPeriodSelectorProvider);
  
  final transactions = await transactionsDao.getTransactionsByCategory(category);
  
  // Filter transactions in period
  final filteredTransactions = transactions.where((t) {
    final date = DateTime.fromMillisecondsSinceEpoch(t.date);
    return date.isAfter(periodSelector.startDate.subtract(const Duration(days: 1))) && 
           date.isBefore(periodSelector.endDate.add(const Duration(days: 1))) &&
           t.type == 'debit';
  }).toList();
  
  // Group by day
  final Map<DateTime, double> dailyMap = {};
  for (final t in filteredTransactions) {
    final date = DateTime.fromMillisecondsSinceEpoch(t.date);
    final dateOnly = DateTime(date.year, date.month, date.day);
    dailyMap[dateOnly] = (dailyMap[dateOnly] ?? 0) + t.amount;
  }
  
  // Convert to list and sort
  final result = dailyMap.entries
      .map((e) => DailySpending(date: e.key, amount: e.value))
      .toList();
  result.sort((a, b) => a.date.compareTo(b.date));
  
  return result;
});
