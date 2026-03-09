import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:telephony/telephony.dart';

import '../database/database.dart';
import '../database/providers.dart';
import 'sms_import_service.dart';
import 'sms_parser.dart';

/// Background SMS listener service
class BackgroundSmsService {
  final Telephony _telephony = Telephony.instance;
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  bool _isListening = false;
  StreamSubscription? _smsSubscription;

  /// Initialize the service
  Future<void> initialize(AppDatabase db) async {
    await _initNotifications();
    _initSmsListener(db);
  }

  /// Initialize local notifications
  Future<void> _initNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    
    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create notification channel for Android
    const androidChannel = AndroidNotificationChannel(
      'spendwise_transactions',
      'Transaction Alerts',
      description: 'Notifications for new transaction imports',
      importance: Importance.high,
    );

    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(androidChannel);
  }

  /// Handle notification tap
  void _onNotificationTap(NotificationResponse response) {
    // Can be extended to navigate to transaction details
  }

  /// Initialize SMS listener
  void _initSmsListener(AppDatabase db) {
    if (_isListening) return;

    _smsSubscription = _telephony.onIncomingMessage.listen(
      (SmsMessage message) async {
        await _handleNewSms(message, db);
      },
      onError: (error) {
        // Handle error silently
      },
    );
    
    _isListening = true;
  }

  /// Handle incoming SMS
  Future<void> _handleNewSms(SmsMessage message, AppDatabase db) async {
    try {
      // Check if SMS is from a known bank
      final address = message.address?.toUpperCase() ?? '';
      final bankKeywords = [
        'HDFC', 'SBI', 'ICICI', 'AXIS', 'KOTAK', 'YESBANK', 'PNB', 'BOB',
        'PAYTM', 'PHONEPE', 'GPAY', 'BHIM', 'UPI', 'NEFT', 'IMPS',
        'CANARA', 'UNION BANK', 'BANK OF INDIA', 'INDUSIND', 'RBL',
      ];

      final isBankSms = bankKeywords.any((keyword) => address.contains(keyword));
      if (!isBankSms) return;

      // Parse the SMS
      final importService = SmsImportService();
      final transaction = await importService.importSingleSms(message, db);

      if (transaction != null) {
        // Show local notification
        await _showTransactionNotification(transaction, db);
      }
    } catch (e) {
      // Handle error silently - don't crash the background service
    }
  }

  /// Show notification for new transaction
  Future<void> _showTransactionNotification(
    Transaction transaction,
    AppDatabase db,
  ) async {
    final amount = transaction.amount.toStringAsFixed(2);
    final type = transaction.type == 'credit' ? 'Credit' : 'Debit';
    final title = type == 'Credit' 
        ? 'Money Received!' 
        : 'Payment Debited';
    
    final body = '₹$amount - ${transaction.payee}';

    const androidDetails = AndroidNotificationDetails(
      'spendwise_transactions',
      'Transaction Alerts',
      channelDescription: 'Notifications for new transaction imports',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
    );
  }

  /// Start listening for SMS
  Future<void> startListening(AppDatabase db) async {
    if (_isListening) return;
    
    // Request SMS permission
    final permissionsGranted = await _telephony.requestSmsPermissions;
    if (permissionsGranted != true) {
      return;
    }

    await initialize(db);
  }

  /// Stop listening for SMS
  void stopListening() {
    _smsSubscription?.cancel();
    _smsSubscription = null;
    _isListening = false;
  }

  /// Dispose resources
  void dispose() {
    stopListening();
  }
}

/// Provider for Background SMS Service
final backgroundSmsServiceProvider = Provider<BackgroundSmsService>((ref) {
  final service = BackgroundSmsService();
  
  ref.onDispose(() {
    service.dispose();
  });
  
  return service;
});

/// Start background SMS listener
final startBackgroundListenerProvider = FutureProvider<void>((ref) async {
  final service = ref.watch(backgroundSmsServiceProvider);
  final db = ref.watch(databaseProvider);
  await service.startListening(db);
});
