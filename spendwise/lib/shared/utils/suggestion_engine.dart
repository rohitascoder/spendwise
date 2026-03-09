import 'package:spendwise/core/database/database.dart';

/// Service for providing intelligent suggestions based on transaction history
class SuggestionEngine {
  final TransactionsDao _transactionsDao;

  SuggestionEngine(this._transactionsDao);

  /// Get payee suggestions matching the typed prefix
  Future<List<String>> getPayeeSuggestions(String prefix, {int limit = 5}) async {
    if (prefix.isEmpty) return [];

    final allTransactions = await _transactionsDao.getAllTransactions();
    
    // Extract unique payees and count their occurrences
    final Map<String, int> payeeCount = {};
    for (final transaction in allTransactions) {
      final payee = transaction.payee.toLowerCase();
      if (payee.contains(prefix.toLowerCase())) {
        payeeCount[transaction.payee] = (payeeCount[transaction.payee] ?? 0) + 1;
      }
    }

    // Sort by frequency and return top suggestions
    final sortedPayees = payeeCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedPayees.take(limit).map((e) => e.key).toList();
  }

  /// Get category suggestions based on payee name
  Future<String?> getCategoryForPayee(String payee) async {
    if (payee.isEmpty) return null;

    final allTransactions = await _transactionsDao.getAllTransactions();
    
    // Find transactions with matching payee
    final matchingTransactions = allTransactions
        .where((t) => t.payee.toLowerCase() == payee.toLowerCase())
        .toList();

    if (matchingTransactions.isEmpty) return null;

    // Count categories used for this payee
    final Map<String, int> categoryCount = {};
    for (final transaction in matchingTransactions) {
      categoryCount[transaction.category] = 
          (categoryCount[transaction.category] ?? 0) + 1;
    }

    // Return most common category
    if (categoryCount.isEmpty) return null;
    
    final sortedCategories = categoryCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sortedCategories.first.key;
  }

  /// Get recent transactions for a specific payee
  Future<List<Transaction>> getTransactionsForPayee(String payee) async {
    if (payee.isEmpty) return [];

    final allTransactions = await _transactionsDao.getAllTransactions();
    return allTransactions
        .where((t) => t.payee.toLowerCase() == payee.toLowerCase())
        .toList();
  }
}

/// Payee suggestion service for Riverpod
class PayeeSuggestionService {
  final TransactionsDao _transactionsDao;

  PayeeSuggestionService(this._transactionsDao);

  Future<List<String>> getSuggestions(String prefix, {int limit = 5}) async {
    final engine = SuggestionEngine(_transactionsDao);
    return engine.getPayeeSuggestions(prefix, limit: limit);
  }
}

/// Category suggestion service for Riverpod
class CategorySuggestionService {
  final TransactionsDao _transactionsDao;

  CategorySuggestionService(this._transactionsDao);

  Future<String?> getCategoryForPayee(String payee) async {
    final engine = SuggestionEngine(_transactionsDao);
    return engine.getCategoryForPayee(payee);
  }
}
