import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Model representing an SMS message
class SmsMessage {
  final int id;
  final String address;
  final String body;
  final DateTime date;
  final DateTime? dateSent;
  final bool read;
  final int type;

  SmsMessage({
    required this.id,
    required this.address,
    required this.body,
    required this.date,
    this.dateSent,
    required this.read,
    required this.type,
  });

  factory SmsMessage.fromMap(Map<dynamic, dynamic> map) {
    return SmsMessage(
      id: (map['id'] as int?) ?? 0,
      address: (map['address'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      date: DateTime.fromMillisecondsSinceEpoch(
        (map['date'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
      dateSent: map['date_sent'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['date_sent'] as int)
          : null,
      read: (map['read'] as int?) == 1,
      type: (map['type'] as int?) ?? 0,
    );
  }
}

/// Service to read SMS messages from the device
class SmsReaderService {
  static const MethodChannel _channel = MethodChannel(
    'com.spendwise.sms_reader/messages',
  );

  /// Check if this app is the default SMS app
  Future<bool> isDefaultSmsApp() async {
    try {
      final result = await _channel.invokeMethod<bool>('isDefaultSmsApp');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Request user to set this app as default SMS app
  /// This opens the system settings for the user to choose
  Future<bool> requestDefaultSmsApp() async {
    try {
      final result = await _channel.invokeMethod<bool>('requestDefaultSmsApp');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Request SMS permission
  Future<bool> requestSmsPermission() async {
    // Check if SMS permission is already granted
    final status = await Permission.sms.status;
    
    if (status.isGranted) {
      return true;
    }
    
    // Request SMS permission
    final result = await Permission.sms.request();
    
    // Also check for phone permission (needed for some devices)
    if (!result.isGranted) {
      final phoneStatus = await Permission.phone.status;
      if (!phoneStatus.isGranted) {
        await Permission.phone.request();
      }
    }
    
    return result.isGranted;
  }

  /// Check if SMS permission is granted
  Future<bool> hasSmsPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasSmsPermission');
      return result ?? false;
    } catch (e) {
      // Fallback to permission_handler check
      final status = await Permission.sms.status;
      return status.isGranted;
    }
  }

  /// Check if the app can read SMS (either permission or default app)
  Future<bool> canReadSms() async {
    final hasPermission = await hasSmsPermission();
    final isDefault = await isDefaultSmsApp();
    return hasPermission || isDefault;
  }

  /// Get all SMS messages from inbox
  /// [limit] - Maximum number of messages to retrieve
  /// [offset] - Number of messages to skip (for pagination)
  Future<List<SmsMessage>> getSmsMessages({
    int limit = 100,
    int offset = 0,
  }) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getSmsMessages',
        {
          'limit': limit,
          'offset': offset,
        },
      );

      if (result == null) return [];

      return result
          .map((e) => SmsMessage.fromMap(e as Map<dynamic, dynamic>))
          .toList();
    } on PlatformException catch (e) {
      print('Error reading SMS: ${e.message}');
      return [];
    }
  }

  /// Get only bank/UPI transaction SMS messages (unread)
  Future<List<SmsMessage>> getBankSmsMessages({
    int limit = 100,
    int offset = 0,
  }) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getBankSmsMessages',
        {
          'limit': limit,
          'offset': offset,
        },
      );

      if (result == null) return [];

      return result
          .map((e) => SmsMessage.fromMap(e as Map<dynamic, dynamic>))
          .toList();
    } on PlatformException catch (e) {
      print('Error reading bank SMS: ${e.message}');
      return [];
    }
  }

  /// Get recent bank SMS from the last X days
  /// This is the main method for importing transactions
  Future<List<SmsMessage>> getRecentBankSms({
    int days = 30,
  }) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getRecentBankSms',
        {
          'days': days,
        },
      );

      if (result == null) return [];

      return result
          .map((e) => SmsMessage.fromMap(e as Map<dynamic, dynamic>))
          .toList();
    } on PlatformException catch (e) {
      print('Error reading recent bank SMS: ${e.message}');
      return [];
    }
  }
}
