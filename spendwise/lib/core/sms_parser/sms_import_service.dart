import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'sms_parser.dart';
import 'sms_reader_service.dart';

/// Provider for SMS Reader Service
final smsReaderServiceProvider = Provider<SmsReaderService>((ref) {
  return SmsReaderService();
});

/// Provider for importing SMS transactions
final smsImportProvider = StateNotifierProvider<SmsImportNotifier, SmsImportState>((ref) {
  final readerService = ref.watch(smsReaderServiceProvider);
  final parserService = ref.watch(smsParserServiceProvider);
  return SmsImportNotifier(readerService, parserService);
});

/// State for SMS import
class SmsImportState {
  final bool isLoading;
  final bool hasPermission;
  final bool isDefaultApp;
  final List<ParsedTransaction> parsedTransactions;
  final List<SmsMessage> rawMessages;
  final String? error;
  final bool isImporting;
  final int importedCount;
  final int totalCount;

  const SmsImportState({
    this.isLoading = false,
    this.hasPermission = false,
    this.isDefaultApp = false,
    this.parsedTransactions = const [],
    this.rawMessages = const [],
    this.error,
    this.isImporting = false,
    this.importedCount = 0,
    this.totalCount = 0,
  });

  SmsImportState copyWith({
    bool? isLoading,
    bool? hasPermission,
    bool? isDefaultApp,
    List<ParsedTransaction>? parsedTransactions,
    List<SmsMessage>? rawMessages,
    String? error,
    bool? isImporting,
    int? importedCount,
    int? totalCount,
  }) {
    return SmsImportState(
      isLoading: isLoading ?? this.isLoading,
      hasPermission: hasPermission ?? this.hasPermission,
      isDefaultApp: isDefaultApp ?? this.isDefaultApp,
      parsedTransactions: parsedTransactions ?? this.parsedTransactions,
      rawMessages: rawMessages ?? this.rawMessages,
      error: error,
      isImporting: isImporting ?? this.isImporting,
      importedCount: importedCount ?? this.importedCount,
      totalCount: totalCount ?? this.totalCount,
    );
  }

  /// Check if SMS can be read (either permission or default app)
  bool get canReadSms => hasPermission || isDefaultApp;
}

/// Notifier for managing SMS import
class SmsImportNotifier extends StateNotifier<SmsImportState> {
  final SmsReaderService _readerService;
  final SmsParserService _parserService;

  SmsImportNotifier(this._readerService, this._parserService) 
      : super(const SmsImportState());

  /// Check permissions and default app status
  Future<void> checkPermissions() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      final hasPermission = await _readerService.hasSmsPermission();
      final isDefaultApp = await _readerService.isDefaultSmsApp();
      
      state = state.copyWith(
        isLoading: false,
        hasPermission: hasPermission,
        isDefaultApp: isDefaultApp,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error checking permissions: $e',
      );
    }
  }

  /// Request SMS permission
  Future<bool> requestSmsPermission() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      final granted = await _readerService.requestSmsPermission();
      
      // Also check default app status
      final isDefaultApp = await _readerService.isDefaultSmsApp();
      
      state = state.copyWith(
        isLoading: false,
        hasPermission: granted,
        isDefaultApp: isDefaultApp,
        error: granted ? null : 'SMS permission denied',
      );
      return granted;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error requesting permission: $e',
      );
      return false;
    }
  }

  /// Request user to set this app as default SMS app
  Future<void> requestDefaultApp() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      await _readerService.requestDefaultSmsApp();
      
      // Check again after user potentially changed the setting
      // Wait a bit for the settings to be applied
      await Future.delayed(const Duration(seconds: 1));
      
      final isDefaultApp = await _readerService.isDefaultSmsApp();
      final hasPermission = await _readerService.hasSmsPermission();
      
      state = state.copyWith(
        isLoading: false,
        hasPermission: hasPermission,
        isDefaultApp: isDefaultApp,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error requesting default app: $e',
      );
    }
  }

  /// Scan for bank/transaction SMS messages (last 30 days)
  Future<void> scanMessages() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      // First check permissions and default app status
      await checkPermissions();
      
      if (!state.canReadSms) {
        state = state.copyWith(
          isLoading: false,
          error: 'Please grant SMS permission or set as default SMS app',
        );
        return;
      }

      // Get recent bank SMS messages (last 30 days)
      final messages = await _readerService.getRecentBankSms(days: 30);
      
      // Parse each message
      final parsedTransactions = <ParsedTransaction>[];
      for (final message in messages) {
        final parsed = _parserService.parse(
          message.body,
          message.address,
          message.date,
        );
        
        if (parsed != null) {
          parsedTransactions.add(parsed);
        }
      }

      state = state.copyWith(
        isLoading: false,
        rawMessages: messages,
        parsedTransactions: parsedTransactions,
        totalCount: parsedTransactions.length,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error scanning messages: $e',
      );
    }
  }

  /// Clear the scanned messages
  void clearMessages() {
    state = const SmsImportState();
  }

  /// Mark transaction as imported
  void markAsImported(int index) {
    if (index >= 0 && index < state.parsedTransactions.length) {
      final updatedList = List<ParsedTransaction>.from(state.parsedTransactions);
      updatedList.removeAt(index);
      
      state = state.copyWith(
        parsedTransactions: updatedList,
        importedCount: state.importedCount + 1,
        totalCount: state.totalCount - 1,
      );
    }
  }
}
