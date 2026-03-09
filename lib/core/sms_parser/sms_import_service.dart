import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:telephony/telephony.dart';

import '../database/database.dart';
import '../database/providers.dart';
import 'sms_parser.dart';

/// Result of SMS import operation
class ImportResult {
  final int total;
  final int imported;
  final int duplicatesSkipped;
  final int failed;
  final List<String> errors;

  const ImportResult({
    required this.total,
    required this.imported,
    required this.duplicatesSkipped,
    required this.failed,
    this.errors = const [],
  });

  @override
  String toString() {
    return 'ImportResult(total: $total, imported: $imported, '
        'duplicatesSkipped: $duplicatesSkipped, failed: $failed)';
  }
}

/// SMS sender keywords to filter
const List<String> bankKeywords = [
  'HDFC',
  'SBI',
  'ICICI',
  'AXIS',
  'KOTAK',
  'YESBANK',
  'PNB',
  'BOB',
  'PAYTM',
  'PHONEPE',
  'GPAY',
  'BHIM',
  'UPI',
  'NEFT',
  'IMPS',
  'CANARA',
  'UNION BANK',
  'BANK OF INDIA',
  'INDIAN BANK',
  'SYNDICATE',
  'CORPORATION',
  'FEDERAL',
  'IDBI',
  'INDUSIND',
  'RBL',
  'YESBANK',
];

/// SMS Import Service using telephony package
class SmsImportService {
  final Telephony _telephony = Telephony.instance;
  final SmsParserService _parserService = SmsParserService();
  
  /// Fetch all SMS from inbox, filtered by bank keywords
  Future<List<SmsMessage>> fetchAllSms() async {
    try {
      final messages = await _telephony.getInboxSms(
        columns: [
          SmsColumn.ID,
          SmsColumn.ADDRESS,
          SmsColumn.BODY,
          SmsColumn.DATE,
          SmsColumn.READ,
          SmsColumn.DATE_SENT,
        ],
        filter: SmsFilter.where(
          SmsColumn.ADDRESS,
          isNotEqualTo: '',
        ),
        sortOrder: [
          OrderBy(
            SmsColumn.DATE_SENT,
            order: SortOrder.DESC,
          ),
        ],
      );

      // Filter by sender keywords
      final filteredMessages = messages.where((msg) {
        final address = msg.address?.toUpperCase() ?? '';
        return bankKeywords.any((keyword) => address.contains(keyword));
      }).toList();

      return filteredMessages;
    } catch (e) {
      throw Exception('Failed to fetch SMS: $e');
    }
  }

  /// Parse a single SMS message
  ParsedTransaction? parseSms(SmsMessage message) {
    final body = message.body ?? '';
    final address = message.address ?? '';
    
    return _parserService.parse(
      body,
      address,
      DateTime.fromMillisecondsSinceEpoch(message.date ?? DateTime.now().millisecondsSinceEpoch),
    );
  }

  /// Check if a transaction with the same SMS hash already exists
  Future<bool> transactionExists(String smsHash, AppDatabase db) async {
    final existing = await (db.select(db.transactionsTable)
          ..where((t) => t.smsHash.equals(smsHash)))
        .getSingleOrNull();
    return existing != null;
  }

  /// Deduplicate against recent transactions
  Future<bool> isDuplicate(ParsedTransaction parsed, AppDatabase db) async {
    // First check by hash
    final hashExists = await transactionExists(parsed.smsHash, db);
    if (hashExists) return true;

    // Also check by amount + date within 5 minutes window
    final fiveMinutesAgo = parsed.transactionDate.subtract(
      const Duration(minutes: 5),
    );
    final fiveMinutesLater = parsed.transactionDate.add(
      const Duration(minutes: 5),
    );

    final nearby = await (db.select(db.transactionsTable)
          ..where((t) => t.amount.equals(parsed.amount))
          ..where((t) => t.date.isBiggerOrEqualValue(fiveMinutesAgo.millisecondsSinceEpoch))
          ..where((t) => t.date.isSmallerOrEqualValue(fiveMinutesLater.millisecondsSinceEpoch)))
        .get();

    return nearby.isNotEmpty;
  }

  /// Convert parsed transaction to database companion
  TransactionsCompanion _toDbCompanion(
    ParsedTransaction parsed,
    String? accountId,
  ) {
    return TransactionsCompanion(
      id: Value(''), // Will be auto-generated
      accountId: Value(accountId ?? ''),
      amount: Value(parsed.amount),
      type: Value(parsed.type == TransactionType.debit ? 'debit' : 'credit'),
      category: Value(parsed.category.name),
      subcategory: const Value(null),
      payee: Value(parsed.payee ?? parsed.bankName ?? 'Unknown'),
      note: Value(parsed.rawSms),
      date: Value(parsed.transactionDate.millisecondsSinceEpoch),
      source: Value(parsed.source.name),
      smsHash: Value(parsed.smsHash),
      receiptPhoto: const Value(null),
      isBookmarked: const Value(0),
      tags: const Value(null),
      linkedTransactionId: const Value(null),
    );
  }

  /// Get or create a default account for SMS transactions
  Future<String> _getOrCreateDefaultAccount(AppDatabase db) async {
    // Try to find an existing account
    final accounts = await db.accountsDao.getAllAccounts();
    
    if (accounts.isNotEmpty) {
      return accounts.first.id;
    }

    // Create a default account if none exists
    final defaultAccount = Account(
      id: '',
      name: 'Bank Account',
      type: 'bank',
      balance: 0,
      currency: 'INR',
      color: 0xFF2196F3,
      icon: 'account_balance',
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    final inserted = await db.accountsDao.insertAccount(defaultAccount);
    return inserted.id;
  }

  /// Batch insert new transactions into database
  Future<ImportResult> importSms(AppDatabase db) async {
    int total = 0;
    int imported = 0;
    int duplicatesSkipped = 0;
    int failed = 0;
    final List<String> errors = [];

    try {
      // Get all SMS messages
      final messages = await fetchAllSms();
      total = messages.length;

      // Get default account
      final accountId = await _getOrCreateDefaultAccount(db);

      // Process each message
      for (final message in messages) {
        try {
          // Parse the SMS
          final parsed = parseSms(message);
          if (parsed == null) {
            failed++;
            continue;
          }

          // Check for duplicates
          final isDuplicate = await this.isDuplicate(parsed, db);
          if (isDuplicate) {
            duplicatesSkipped++;
            continue;
          }

          // Insert into database
          final companion = _toDbCompanion(parsed, accountId);
          await db.transactionsDao.insertTransaction(
            Transaction(
              id: '',
              accountId: companion.accountId.value,
              amount: companion.amount.value,
              type: companion.type.value,
              category: companion.category.value,
              payee: companion.payee.value,
              date: companion.date.value,
              source: companion.source.value,
              smsHash: companion.smsHash.value,
            ),
          );
          imported++;
        } catch (e) {
          failed++;
          errors.add('Failed to process SMS: $e');
        }
      }

      return ImportResult(
        total: total,
        imported: imported,
        duplicatesSkipped: duplicatesSkipped,
        failed: failed,
        errors: errors,
      );
    } catch (e) {
      return ImportResult(
        total: total,
        imported: imported,
        duplicatesSkipped: duplicatesSkipped,
        failed: failed,
        errors: [...errors, 'Import failed: $e'],
      );
    }
  }

  /// Import a single new SMS (for background listener)
  Future<Transaction?> importSingleSms(
    SmsMessage message,
    AppDatabase db,
  ) async {
    try {
      final parsed = parseSms(message);
      if (parsed == null) return null;

      // Check for duplicates
      final isDuplicate = await this.isDuplicate(parsed, db);
      if (isDuplicate) return null;

      // Get default account
      final accountId = await _getOrCreateDefaultAccount(db);

      // Insert into database
      final companion = _toDbCompanion(parsed, accountId);
      final transaction = await db.transactionsDao.insertTransaction(
        Transaction(
          id: '',
          accountId: companion.accountId.value,
          amount: companion.amount.value,
          type: companion.type.value,
          category: companion.category.value,
          payee: companion.payee.value,
          date: companion.date.value,
          source: companion.source.value,
          smsHash: companion.smsHash.value,
        ),
      );

      return transaction;
    } catch (e) {
      return null;
    }
  }
}

/// Riverpod provider for SMS Import Service
final smsImportServiceProvider = Provider<SmsImportService>((ref) {
  return SmsImportService();
});

/// Provider for running SMS import
final smsImportProvider = FutureProvider<ImportResult>((ref) async {
  final service = ref.watch(smsImportServiceProvider);
  final db = ref.watch(databaseProvider);
  return service.importSms(db);
});
