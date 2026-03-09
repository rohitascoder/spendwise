import 'package:intl/intl.dart';

/// Utility class for formatting currency amounts in Indian Rupees (INR).
/// Uses the Indian numbering system (lakh/crore) for formatting.
class CurrencyFormatter {
  CurrencyFormatter._();

  /// Full format: ₹1,23,456.78
  static final NumberFormat _fullFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Compact format for large numbers: ₹1.2L, ₹3.4Cr
  static final NumberFormat _compactFormat = NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 1,
  );

  /// Format amount as ₹1,23,456.78
  static String formatINR(double amount) {
    return _fullFormat.format(amount);
  }

  /// Format amount as compact: ₹1.2L, ₹3.4Cr
  static String compactFormat(double amount) {
    if (amount < 1000) {
      return '₹${amount.toStringAsFixed(0)}';
    }
    return _compactFormat.format(amount);
  }

  /// Format amount without currency symbol
  static String formatNumber(double amount) {
    final formatter = NumberFormat('#,##,##0.00', 'en_IN');
    return formatter.format(amount);
  }

  /// Parse a string to double, handling Indian format
  static double? parseINR(String value) {
    try {
      // Remove currency symbol and commas
      final cleaned = value.replaceAll('₹', '').replaceAll(',', '').trim();
      return double.tryParse(cleaned);
    } catch (e) {
      return null;
    }
  }

  /// Format amount for display in charts/graphs (compact)
  static String chartFormat(double amount) {
    if (amount >= 10000000) {
      // 10 lakh+
      return '₹${(amount / 10000000).toStringAsFixed(1)}Cr';
    } else if (amount >= 100000) {
      // 1 lakh+
      return '₹${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '₹${(amount / 1000).toStringAsFixed(1)}K';
    }
    return '₹${amount.toStringAsFixed(0)}';
  }
}
