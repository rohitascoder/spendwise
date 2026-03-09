import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Transaction type enumeration
enum TransactionType { debit, credit }

/// Source of the SMS transaction
enum TransactionSource { bank, merchant, upi }

/// Category types for transactions
enum TransactionCategory {
  food,
  shopping,
  travel,
  entertainment,
  utilities,
  healthcare,
  education,
  salary,
  transfer,
  atm,
  emi,
  insurance,
  investment,
  others,
}

/// Parsed transaction model
class ParsedTransaction {
  final double amount;
  final TransactionType type;
  final String? payee;
  final String? accountLastFour;
  final String? bankName;
  final TransactionCategory category;
  final DateTime transactionDate;
  final String rawSms;
  final String smsHash;
  final TransactionSource source;

  const ParsedTransaction({
    required this.amount,
    required this.type,
    this.payee,
    this.accountLastFour,
    this.bankName,
    required this.category,
    required this.transactionDate,
    required this.rawSms,
    required this.smsHash,
    required this.source,
  });

  ParsedTransaction copyWith({
    double? amount,
    TransactionType? type,
    String? payee,
    String? accountLastFour,
    String? bankName,
    TransactionCategory? category,
    DateTime? transactionDate,
    String? rawSms,
    String? smsHash,
    TransactionSource? source,
  }) {
    return ParsedTransaction(
      amount: amount ?? this.amount,
      type: type ?? this.type,
      payee: payee ?? this.payee,
      accountLastFour: accountLastFour ?? this.accountLastFour,
      bankName: bankName ?? this.bankName,
      category: category ?? this.category,
      transactionDate: transactionDate ?? this.transactionDate,
      rawSms: rawSms ?? this.rawSms,
      smsHash: smsHash ?? this.smsHash,
      source: source ?? this.source,
    );
  }

  @override
  String toString() {
    return 'ParsedTransaction(amount: $amount, type: $type, payee: $payee, '
        'accountLastFour: $accountLastFour, bankName: $bankName, '
        'category: $category, transactionDate: $transactionDate, '
        'source: $source)';
  }
}

/// Category detector that maps payee/keywords to categories
class CategoryDetector {
  static final Map<String, TransactionCategory> _keywordMappings = {
    // Food & Dining
    'swiggy': TransactionCategory.food,
    'zomato': TransactionCategory.food,
    'foodpanda': TransactionCategory.food,
    'uber eats': TransactionCategory.food,
    'domino': TransactionCategory.food,
    'pizza hut': TransactionCategory.food,
    'mcdonalds': TransactionCategory.food,
    'kfc': TransactionCategory.food,
    'restaurant': TransactionCategory.food,
    'cafe': TransactionCategory.food,
    'coffee': TransactionCategory.food,
    'diner': TransactionCategory.food,

    // Shopping
    'amazon': TransactionCategory.shopping,
    'flipkart': TransactionCategory.shopping,
    'myntra': TransactionCategory.shopping,
    'snapdeal': TransactionCategory.shopping,
    'ebay': TransactionCategory.shopping,
    'shopify': TransactionCategory.shopping,
    'meesho': TransactionCategory.shopping,
    'ajio': TransactionCategory.shopping,
    'nykaa': TransactionCategory.shopping,
    'decathlon': TransactionCategory.shopping,

    // Travel
    'uber': TransactionCategory.travel,
    'ola': TransactionCategory.travel,
    'makemytrip': TransactionCategory.travel,
    'goibibo': TransactionCategory.travel,
    'cleartrip': TransactionCategory.travel,
    'irctc': TransactionCategory.travel,
    'redbus': TransactionCategory.travel,
    'airline': TransactionCategory.travel,
    'flight': TransactionCategory.travel,
    'railway': TransactionCategory.travel,
    'cab': TransactionCategory.travel,
    'taxi': TransactionCategory.travel,

    // Entertainment
    'netflix': TransactionCategory.entertainment,
    'amazon prime': TransactionCategory.entertainment,
    'hotstar': TransactionCategory.entertainment,
    'spotify': TransactionCategory.entertainment,
    'youtube': TransactionCategory.entertainment,
    'play store': TransactionCategory.entertainment,
    'bookmyshow': TransactionCategory.entertainment,
    'plex': TransactionCategory.entertainment,

    // Utilities
    'electricity': TransactionCategory.utilities,
    'water': TransactionCategory.utilities,
    'gas': TransactionCategory.utilities,
    'broadband': TransactionCategory.utilities,
    'mobile recharge': TransactionCategory.utilities,
    'prepaid': TransactionCategory.utilities,
    'postpaid': TransactionCategory.utilities,
    'dish tv': TransactionCategory.utilities,

    // Healthcare
    'hospital': TransactionCategory.healthcare,
    'pharmacy': TransactionCategory.healthcare,
    'medical': TransactionCategory.healthcare,
    'medicine': TransactionCategory.healthcare,
    'doctor': TransactionCategory.healthcare,
    'diagnostic': TransactionCategory.healthcare,
    'pathology': TransactionCategory.healthcare,

    // Education
    'school': TransactionCategory.education,
    'college': TransactionCategory.education,
    'university': TransactionCategory.education,
    'tuition': TransactionCategory.education,
    'course': TransactionCategory.education,
    'book': TransactionCategory.education,

    // ATM
    'atm': TransactionCategory.atm,

    // EMI
    'emi': TransactionCategory.emi,

    // Insurance
    'insurance': TransactionCategory.insurance,
    'lic': TransactionCategory.insurance,
    'policy': TransactionCategory.insurance,
    'premium': TransactionCategory.insurance,

    // Investment
    'mutual fund': TransactionCategory.investment,
    'sip': TransactionCategory.investment,
    'stock': TransactionCategory.investment,
    'share': TransactionCategory.investment,
    'nps': TransactionCategory.investment,
    'fd': TransactionCategory.investment,
    'rd': TransactionCategory.investment,
  };

  static TransactionCategory detectCategory(String? payee, String? rawSms) {
    final text = '${payee ?? ''} ${rawSms ?? ''}'.toLowerCase();

    // Check for salary keywords first
    if (text.contains('salary') ||
        text.contains('neft credit') ||
        text.contains('imps credit') ||
        text.contains('rtgs credit')) {
      return TransactionCategory.salary;
    }

    // Check for UPI transfer keywords
    if (text.contains('upi') || text.contains('vpa')) {
      return TransactionCategory.transfer;
    }

    // Check keyword mappings
    for (final entry in _keywordMappings.entries) {
      if (text.contains(entry.key)) {
        return entry.value;
      }
    }

    // Check for specific patterns in SMS
    if (text.contains('debited from a/c') || text.contains('credited to a/c')) {
      return TransactionCategory.transfer;
    }

    if (text.contains('withdrawn') || text.contains('withdrawal')) {
      return TransactionCategory.atm;
    }

    return TransactionCategory.others;
  }
}

/// Deduplication service for SMS transactions
class DeduplicationService {
  /// Check if a new transaction is a duplicate of any recent transactions
  /// Matches by: amount + account last four + within 5-minute window
  bool isDuplicate(ParsedTransaction newTx, List<ParsedTransaction> recentTxns) {
    if (newTx.accountLastFour == null) {
      // If no account info, check by hash
      return recentTxns.any((tx) => tx.smsHash == newTx.smsHash);
    }

    final fiveMinutesAgo = newTx.transactionDate.subtract(
      const Duration(minutes: 5),
    );

    for (final tx in recentTxns) {
      // Check if within time window
      if (tx.transactionDate.isBefore(fiveMinutesAgo)) continue;

      // Check amount match
      if (tx.amount != newTx.amount) continue;

      // Check account last four match
      if (tx.accountLastFour != newTx.accountLastFour) continue;

      return true;
    }

    return false;
  }

  /// Generate SMS hash for deduplication
  /// Hash = MD5(amount + accountLastFour + roundedEpoch)
  String generateSmsHash(
    double amount,
    String? accountLastFour,
    DateTime transactionDate,
  ) {
    final roundedEpoch =
        transactionDate.toUtc().millisecondsSinceEpoch ~/ 60000 * 60000;
    final input = '${amount.toStringAsFixed(2)}_${accountLastFour ?? ''}_$roundedEpoch';
    return md5.convert(utf8.encode(input)).toString();
  }
}

/// SMS Parser Service for Indian bank messages
class SmsParserService {
  final DeduplicationService _deduplicationService = DeduplicationService();

  // Bank sender patterns
  static final Map<String, String> _bankPatterns = {
    'HDFC': r'HDFC',
    'SBI': r'SBI|State Bank',
    'ICICI': r'ICICI',
    'Axis': r'Axis',
    'Kotak': r'Kotak',
    'YES Bank': r'YES Bank',
    'PNB': r'PNB|Punjab National',
    'BOB': r'BOB|Bank of Baroda',
    'Canara': r'Canara',
    'Union Bank': r'Union Bank',
    'Bank of India': r'Bank of India|BOI',
  };

  // Regex patterns for various transaction types
  static final RegExp _amountPattern = RegExp(
    r'(?:Rs\.?|INR|₹)\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  static final RegExp _accountLastFourPattern = RegExp(
    r'(?:A\/c|Ac|Account|xx|XX|ac)\s*[\*:]?\s*(\d{4})',
    caseSensitive: false,
  );

  static final RegExp _datePattern1 = RegExp(
    r'(\d{2})-(\w{3})-(\d{2})',
  );

  static final RegExp _datePattern2 = RegExp(
    r'(\d{2})\/(\d{2})\/(\d{2})',
  );

  static final RegExp _datePattern3 = RegExp(
    r'(\d{2})-(\d{2})-(\d{4})',
  );

  static final RegExp _datePattern4 = RegExp(
    r'(\d{2})\.(\d{2})\.(\d{4})',
  );

  // Debit patterns
  static final RegExp _debitPattern = RegExp(
    r'debited|debited from|dr\.?|withdrawn|withdrawal|paid|payment|made|spent',
    caseSensitive: false,
  );

  // Credit patterns
  static final RegExp _creditPattern = RegExp(
    r'credited|credited to|credited in|cr\.?|received|deposited',
    caseSensitive: false,
  );

  // UPI patterns
  static final RegExp _upiDebitPattern = RegExp(
    r'upi.*debited|vpa.*debited',
    caseSensitive: false,
  );

  static final RegExp _upiCreditPattern = RegExp(
    r'upi.*credited|vpa.*credited|received.*upi',
    caseSensitive: false,
  );

  // Salary patterns
  static final RegExp _salaryPattern = RegExp(
    r'salary.*credited|neft.*credit|imps.*credit|rtgs.*credit|salary.*deposit',
    caseSensitive: false,
  );

  // ATM patterns
  static final RegExp _atmPattern = RegExp(
    r'atm.*withdraw|withdrawn.*atm|card.*withdraw',
    caseSensitive: false,
  );

  // EMI patterns
  static final RegExp _emiPattern = RegExp(
    r'emi.*debited|emi.*paid|emi.*deducted|equated.*installment',
    caseSensitive: false,
  );

  // Utility bill patterns
  static final RegExp _utilityPattern = RegExp(
    r'bill.*paid|payment.*bill|electricity|water.*bill|gas.*bill',
    caseSensitive: false,
  );

  // UPI app sender patterns
  static final Map<String, TransactionSource> _upiApps = {
    'GPAY': TransactionSource.upi,
    'GOOGLEPAY': TransactionSource.upi,
    'PHONEPE': TransactionSource.upi,
    'PAYTM': TransactionSource.upi,
    'BHIM': TransactionSource.upi,
    'AMAZONPAY': TransactionSource.upi,
    'MOBIKWIK': TransactionSource.upi,
    'FREECHARGE': TransactionSource.upi,
  };

  /// Parse an SMS and extract transaction details
  ParsedTransaction? parse(String smsBody, String sender, DateTime receivedAt) {
    try {
      // Normalize sender
      final normalizedSender = sender.toUpperCase().replaceAll(' ', '');

      // Detect transaction type
      final isDebit = _debitPattern.hasMatch(smsBody);
      final isCredit = _creditPattern.hasMatch(smsBody);
      final isUpiDebit = _upiDebitPattern.hasMatch(smsBody);
      final isUpiCredit = _upiCreditPattern.hasMatch(smsBody);
      final isSalary = _salaryPattern.hasMatch(smsBody);
      final isAtm = _atmPattern.hasMatch(smsBody);
      final isEmi = _emiPattern.hasMatch(smsBody);
      final isUtility = _utilityPattern.hasMatch(smsBody);

      TransactionType type;
      if (isDebit || isUpiDebit || isAtm || isEmi || isUtility) {
        type = TransactionType.debit;
      } else if (isCredit || isUpiCredit || isSalary) {
        type = TransactionType.credit;
      } else {
        // Default to debit if amount pattern found with debited keyword
        if (_debitPattern.hasMatch(smsBody)) {
          type = TransactionType.debit;
        } else if (_creditPattern.hasMatch(smsBody)) {
          type = TransactionType.credit;
        } else {
          return null; // Cannot determine transaction type
        }
      }

      // Extract amount
      final amountMatch = _amountPattern.firstMatch(smsBody);
      if (amountMatch == null) return null;

      final amountStr = amountMatch.group(1)?.replaceAll(',', '') ?? '0';
      final amount = double.tryParse(amountStr);
      if (amount == null || amount <= 0) return null;

      // Extract account last four
      final accountMatch = _accountLastFourPattern.firstMatch(smsBody);
      final accountLastFour = accountMatch?.group(1);

      // Extract date
      DateTime transactionDate = receivedAt;
      var dateMatch = _datePattern1.firstMatch(smsBody);
      if (dateMatch != null) {
        transactionDate = _parseDateFormat1(dateMatch, receivedAt);
      } else {
        dateMatch = _datePattern2.firstMatch(smsBody);
        if (dateMatch != null) {
          transactionDate = _parseDateFormat2(dateMatch, receivedAt);
        } else {
          dateMatch = _datePattern3.firstMatch(smsBody);
          if (dateMatch != null) {
            transactionDate = _parseDateFormat3(dateMatch, receivedAt);
          } else {
            dateMatch = _datePattern4.firstMatch(smsBody);
            if (dateMatch != null) {
              transactionDate = _parseDateFormat4(dateMatch, receivedAt);
            }
          }
        }
      }

      // Detect bank name
      String? bankName;
      for (final entry in _bankPatterns.entries) {
        if (RegExp(entry.value, caseSensitive: false).hasMatch(smsBody) ||
            normalizedSender.contains(entry.key.toUpperCase().replaceAll(' ', ''))) {
          bankName = entry.key;
          break;
        }
      }

      // Detect UPI app
      TransactionSource source = TransactionSource.bank;
      for (final entry in _upiApps.entries) {
        if (normalizedSender.contains(entry.key)) {
          source = entry.value;
          break;
        }
      }
      if (isUpiDebit || isUpiCredit) {
        source = TransactionSource.upi;
      }

      // Extract payee/merchant info
      String? payee = _extractPayee(smsBody, type);

      // Detect category
      final category = CategoryDetector.detectCategory(payee, smsBody);

      // Generate SMS hash
      final smsHash = _deduplicationService.generateSmsHash(
        amount,
        accountLastFour,
        transactionDate,
      );

      return ParsedTransaction(
        amount: amount,
        type: type,
        payee: payee,
        accountLastFour: accountLastFour,
        bankName: bankName,
        category: category,
        transactionDate: transactionDate,
        rawSms: smsBody,
        smsHash: smsHash,
        source: source,
      );
    } catch (e) {
      return null;
    }
  }

  String? _extractPayee(String smsBody, TransactionType type) {
    // Try to extract payee from various patterns

    // Pattern: "Info: PAYEE" or "Info: PAYEE."
    final infoMatch = RegExp(r'Info:\s*([A-Za-z0-9\s\.]+)', caseSensitive: false)
        .firstMatch(smsBody);
    if (infoMatch != null) {
      return infoMatch.group(1)?.trim().replaceAll(RegExp(r'\.$'), '');
    }

    // Pattern: "to PAYEE" or "to PAYEE on"
    final toMatch = RegExp(r'to\s+([A-Za-z0-9\s]+?)(?:\s+on|\s+at|\s+for|$)', caseSensitive: false)
        .firstMatch(smsBody);
    if (toMatch != null) {
      final payee = toMatch.group(1)?.trim();
      if (payee != null && payee.length > 2 && !payee.contains('a/c')) {
        return payee;
      }
    }

    // Pattern: "PAID TO PAYEE"
    final paidToMatch = RegExp(r'paid to\s+([A-Za-z0-9\s]+?)(?:\s+via|\s+using|$)', caseSensitive: false)
        .firstMatch(smsBody);
    if (paidToMatch != null) {
      return paidToMatch.group(1)?.trim();
    }

    // Pattern: "UPI Ref" - extract UPI ID
    final upiRefMatch = RegExp(r'UPI Ref:?\s*([A-Za-z0-9@_\.]+)', caseSensitive: false)
        .firstMatch(smsBody);
    if (upiRefMatch != null) {
      return 'UPI Transfer';
    }

    // Pattern: "by COMPANY" for salary
    final byMatch = RegExp(r'by\s+([A-Za-z0-9\s]+?)(?:\s+on|$)', caseSensitive: false)
        .firstMatch(smsBody);
    if (byMatch != null) {
      return byMatch.group(1)?.trim();
    }

    return null;
  }

  DateTime _parseDateFormat1(RegExpMatch match, DateTime fallback) {
    try {
      final day = int.parse(match.group(1)!);
      final monthStr = match.group(2)!;
      final year = int.parse(match.group(3)!);

      final months = {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
        'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
        'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
      };

      final month = months[monthStr.toLowerCase()] ?? 1;
      final fullYear = 2000 + year;

      return DateTime(fullYear, month, day);
    } catch (e) {
      return fallback;
    }
  }

  DateTime _parseDateFormat2(RegExpMatch match, DateTime fallback) {
    try {
      final day = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final year = int.parse(match.group(3)!);
      final fullYear = 2000 + year;

      return DateTime(fullYear, month, day);
    } catch (e) {
      return fallback;
    }
  }

  DateTime _parseDateFormat3(RegExpMatch match, DateTime fallback) {
    try {
      final day = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final year = int.parse(match.group(3)!);

      return DateTime(year, month, day);
    } catch (e) {
      return fallback;
    }
  }

  DateTime _parseDateFormat4(RegExpMatch match, DateTime fallback) {
    try {
      final day = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final year = int.parse(match.group(3)!);

      return DateTime(year, month, day);
    } catch (e) {
      return fallback;
    }
  }
}

/// Riverpod provider for SMS Parser Service
final smsParserServiceProvider = Provider<SmsParserService>((ref) {
  return SmsParserService();
});

/// Sample test SMS strings for validation
/*
Test SMS 1 - HDFC Bank Debit:
"HDFC Bank: Rs.1,500.00 debited from A/c XX1234 on 08-Mar-26. Info: SWIGGY. Avl Bal:Rs.45,230.00"

Expected:
- amount: 1500.00
- type: debit
- payee: SWIGGY
- accountLastFour: 1234
- bankName: HDFC
- category: Food
- transactionDate: 2026-03-08

Test SMS 2 - UPI Debit:
"Dear UPI user, Rs.500.00 debited from A/c linked to VPA on 08/03/26. UPI Ref:123456789"

Expected:
- amount: 500.00
- type: debit
- payee: UPI Transfer
- accountLastFour: null
- bankName: null
- category: Transfer
- transactionDate: 2026-03-08
- source: upi

Test SMS 3 - Salary Credit:
"Salary of Rs.85,000.00 credited to your A/c XX5678 by ABC COMPANY on 01-Mar-26"

Expected:
- amount: 85000.00
- type: credit
- payee: ABC COMPANY
- accountLastFour: 5678
- bankName: null
- category: Salary
- transactionDate: 2026-03-01
*/
