import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';

// Transaction type enum
enum TransactionType {
  all,
  income,
  expense,
  transfer,
}

// Transaction source enum
enum TransactionSource {
  all,
  sms,
  manual,
  ocr,
  upi,
  card,
}

// Date range filter options
enum DateRangeFilter {
  thisWeek,
  thisMonth,
  lastMonth,
  custom,
}

// Filter state class
class TransactionFilter {
  final String? searchQuery;
  final TransactionType type;
  final TransactionSource source;
  final DateRangeFilter dateRange;
  final DateTime? customStartDate;
  final DateTime? customEndDate;

  const TransactionFilter({
    this.searchQuery,
    this.type = TransactionType.all,
    this.source = TransactionSource.all,
    this.dateRange = DateRangeFilter.thisMonth,
    this.customStartDate,
    this.customEndDate,
  });

  TransactionFilter copyWith({
    String? searchQuery,
    TransactionType? type,
    TransactionSource? source,
    DateRangeFilter? dateRange,
    DateTime? customStartDate,
    DateTime? customEndDate,
  }) {
    return TransactionFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      type: type ?? this.type,
      source: source ?? this.source,
      dateRange: dateRange ?? this.dateRange,
      customStartDate: customStartDate ?? this.customStartDate,
      customEndDate: customEndDate ?? this.customEndDate,
    );
  }

  DateTime get startDate {
    final now = DateTime.now();
    switch (dateRange) {
      case DateRangeFilter.thisWeek:
        return now.subtract(Duration(days: now.weekday - 1));
      case DateRangeFilter.thisMonth:
        return DateTime(now.year, now.month, 1);
      case DateRangeFilter.lastMonth:
        return DateTime(now.year, now.month - 1, 1);
      case DateRangeFilter.custom:
        return customStartDate ?? now;
    }
  }

  DateTime get endDate {
    final now = DateTime.now();
    switch (dateRange) {
      case DateRangeFilter.thisWeek:
        return now.add(Duration(days: 7 - now.weekday));
      case DateRangeFilter.thisMonth:
        return DateTime(now.year, now.month + 1, 0);
      case DateRangeFilter.lastMonth:
        return DateTime(now.year, now.month, 0);
      case DateRangeFilter.custom:
        return customEndDate ?? now;
    }
  }
}

// Transaction filter provider
final transactionFilterProvider = StateProvider<TransactionFilter>((ref) {
  return const TransactionFilter();
});

// Paginated transactions provider with filters
class PaginatedTransactionsNotifier extends AsyncNotifier<List<Transaction>> {
  static const int pageSize = 50;
  int _currentPage = 0;
  bool _hasMore = true;

  @override
  Future<List<Transaction>> build() async {
    _currentPage = 0;
    _hasMore = true;
    return _fetchTransactions();
  }

  Future<List<Transaction>> _fetchTransactions() async {
    final filter = ref.read(transactionFilterProvider);
    final transactionsDao = ref.read(transactionsDaoProvider);

    // Get base query
    var query = transactionsDao.getTransactionsByDateRange(
      filter.startDate,
      filter.endDate,
    );

    var transactions = await query;

    // Apply type filter
    if (filter.type != TransactionType.all) {
      transactions = transactions.where((t) {
        switch (filter.type) {
          case TransactionType.income:
            return t.type == 'credit';
          case TransactionType.expense:
            return t.type == 'debit';
          case TransactionType.transfer:
            return t.type == 'transfer';
          default:
            return true;
        }
      }).toList();
    }

    // Apply source filter
    if (filter.source != TransactionSource.all) {
      transactions = transactions.where((t) {
        switch (filter.source) {
          case TransactionSource.sms:
            return t.source.toLowerCase() == 'sms';
          case TransactionSource.manual:
            return t.source.toLowerCase() == 'manual';
          case TransactionSource.ocr:
            return t.source.toLowerCase() == 'ocr';
          case TransactionSource.upi:
            return t.source.toLowerCase() == 'upi' ||
                (t.payee.toLowerCase().contains('upi'));
          case TransactionSource.card:
            return t.source.toLowerCase() == 'card' ||
                (t.accountId.toLowerCase().contains('card'));
          default:
            return true;
        }
      }).toList();
    }

    // Apply search filter
    if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
      final query = filter.searchQuery!.toLowerCase();
      transactions = transactions.where((t) {
        return t.payee.toLowerCase().contains(query) ||
            (t.note?.toLowerCase().contains(query) ?? false) ||
            t.category.toLowerCase().contains(query);
      }).toList();
    }

    // Sort by date descending
    transactions.sort((a, b) => b.date.compareTo(a.date));

    return transactions;
  }

  Future<void> loadMore() async {
    if (!_hasMore) return;

    state = const AsyncValue.loading();
    try {
      _currentPage++;
      final newTransactions = await _fetchTransactions();
      final currentTransactions = state.valueOrNull ?? [];
      
      if (newTransactions.length < pageSize) {
        _hasMore = false;
      }
      
      state = AsyncValue.data([...currentTransactions, ...newTransactions]);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() async {
    _currentPage = 0;
    _hasMore = true;
    state = const AsyncValue.loading();
    state = AsyncValue.data(await _fetchTransactions());
  }
}

final paginatedTransactionsProvider =
    AsyncNotifierProvider<PaginatedTransactionsNotifier, List<Transaction>>(
  () => PaginatedTransactionsNotifier(),
);

// Single transaction provider
final transactionByIdProvider = FutureProvider.family<Transaction?, String>((ref, id) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  return transactionsDao.getTransactionById(id);
});

// All unique payees for autocomplete
final uniquePayeesProvider = FutureProvider<List<String>>((ref) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final transactions = await transactionsDao.getAllTransactions();
  final payees = transactions.map((t) => t.payee).toSet().toList();
  payees.sort();
  return payees;
});

// Transaction with account details
class TransactionWithAccount {
  final Transaction transaction;
  final Account? account;

  TransactionWithAccount({required this.transaction, this.account});
}

final transactionWithAccountProvider = FutureProvider.family<TransactionWithAccount?, String>((ref, transactionId) async {
  final transactionsDao = ref.watch(transactionsDaoProvider);
  final accountsDao = ref.watch(accountsDaoProvider);
  
  final transaction = await transactionsDao.getTransactionById(transactionId);
  if (transaction == null) return null;
  
  final account = await accountsDao.getAccountById(transaction.accountId);
  return TransactionWithAccount(transaction: transaction, account: account);
});

// Grouped transactions by date
class GroupedTransactions {
  final DateTime date;
  final List<Transaction> transactions;
  final double totalIncome;
  final double totalExpense;

  GroupedTransactions({
    required this.date,
    required this.transactions,
    required this.totalIncome,
    required this.totalExpense,
  });
}

final groupedTransactionsProvider = Provider<AsyncValue<List<GroupedTransactions>>>((ref) {
  final transactionsAsync = ref.watch(paginatedTransactionsProvider);
  
  return transactionsAsync.whenData((transactions) {
    final Map<DateTime, List<Transaction>> grouped = {};
    
    for (final transaction in transactions) {
      final date = DateTime.fromMillisecondsSinceEpoch(transaction.date);
      final dateOnly = DateTime(date.year, date.month, date.day);
      
      if (grouped.containsKey(dateOnly)) {
        grouped[dateOnly]!.add(transaction);
      } else {
        grouped[dateOnly] = [transaction];
      }
    }
    
    final List<GroupedTransactions> result = [];
    grouped.forEach((date, txns) {
      double income = 0;
      double expense = 0;
      for (final t in txns) {
        if (t.type == 'credit') {
          income += t.amount;
        } else {
          expense += t.amount;
        }
      }
      result.add(GroupedTransactions(
        date: date,
        transactions: txns,
        totalIncome: income,
        totalExpense: expense,
      ));
    });
    
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  });
});

// Toggle bookmark provider
final toggleBookmarkProvider = Provider((ref) {
  return (String transactionId) async {
    final transactionsDao = ref.read(transactionsDaoProvider);
    final transaction = await transactionsDao.getTransactionById(transactionId);
    if (transaction != null) {
      await transactionsDao.updateTransaction(
        transaction.copyWith(isBookmarked: transaction.isBookmarked == 1 ? 0 : 1),
      );
      ref.invalidate(paginatedTransactionsProvider);
    }
  };
});

// Delete transaction provider
final deleteTransactionProvider = Provider((ref) {
  return (String transactionId) async {
    final transactionsDao = ref.read(transactionsDaoProvider);
    await transactionsDao.deleteTransaction(transactionId);
    ref.invalidate(paginatedTransactionsProvider);
  };
});

// Add transaction provider
final addTransactionProvider = Provider((ref) {
  return ({
    required String accountId,
    required double amount,
    required String type,
    required String category,
    String? subcategory,
    required String payee,
    String? note,
    required DateTime date,
    required String source,
    String? smsHash,
    String? receiptPhoto,
    String? tags,
    String? linkedTransactionId,
  }) async {
    final transactionsDao = ref.read(transactionsDaoProvider);
    final accountsDao = ref.read(accountsDaoProvider);
    
    // Create the transaction
    final transaction = Transaction(
      id: '',
      accountId: accountId,
      amount: amount,
      type: type,
      category: category,
      subcategory: subcategory,
      payee: payee,
      note: note,
      date: date.millisecondsSinceEpoch,
      source: source,
      smsHash: smsHash,
      receiptPhoto: receiptPhoto,
      isBookmarked: 0,
      tags: tags,
      linkedTransactionId: linkedTransactionId,
    );
    
    await transactionsDao.insertTransaction(transaction);
    
    // Update account balance
    final account = await accountsDao.getAccountById(accountId);
    if (account != null) {
      final newBalance = type == 'credit' 
          ? account.balance + amount 
          : account.balance - amount;
      await accountsDao.updateAccountBalance(accountId, newBalance);
    }
    
    ref.invalidate(paginatedTransactionsProvider);
  };
});

// Update transaction provider
final updateTransactionProvider = Provider((ref) {
  return (Transaction transaction) async {
    final transactionsDao = ref.read(transactionsDaoProvider);
    await transactionsDao.updateTransaction(transaction);
    ref.invalidate(paginatedTransactionsProvider);
  };
});

// Categories list
const List<String> expenseCategories = [
  'Food',
  'Shopping',
  'Travel',
  'Transport',
  'Entertainment',
  'Bills',
  'Health',
  'Education',
  'Groceries',
  'Utilities',
  'Gift',
  'Other',
];

const List<String> incomeCategories = [
  'Salary',
  'Business',
  'Investment',
  'Gift',
  'Other',
];

const List<String> transferCategories = [
  'Transfer',
];

// Category icons mapping
const Map<String, int> categoryIcons = {
  'Food': 0xe56c, // Icons.restaurant
  'Shopping': 0xe59c, // Icons.shopping_bag
  'Travel': 0xe539, // Icons.flight
  'Transport': 0xe531, // Icons.directions_car
  'Entertainment': 0xe40f, // Icons.movie
  'Bills': 0xe873, // Icons.receipt_long
  'Health': 0xe3f3, // Icons.local_hospital
  'Education': 0xe80c, // Icons.school
  'Groceries': 0xe8cc, // Icons.local_grocery_store
  'Utilities': 0xe30b, // Icons.power
  'Salary': 0xe850, // Icons.account_balance_wallet
  'Business': 0xe0af, // Icons.business
  'Investment': 0xe226, // Icons.trending_up
  'Gift': 0xe87e, // Icons.card_giftcard
  'Transfer': 0xe8e4, // Icons.swap_horiz
  'Other': 0xe5d3, // Icons.more_horiz
};
