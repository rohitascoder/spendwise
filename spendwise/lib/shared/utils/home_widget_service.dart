import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/shared/utils/currency_formatter.dart';

/// Service for managing the Android home screen widget
class HomeWidgetService {
  static const String _appGroupId = 'group.com.spendwise.widget';
  static const String _androidWidgetName = 'HomeWidgetProvider';
  
  /// Initialize the home widget
  static Future<void> initialize() async {
    await HomeWidget.setAppGroupId(_appGroupId);
  }

  /// Update widget data with today's spending and account balance
  static Future<void> updateWidgetData({
    required double todaySpending,
    required double accountBalance,
  }) async {
    try {
      // Save data to widget
      await HomeWidget.saveWidgetData<String>(
        'today_spending',
        CurrencyFormatter.formatINR(todaySpending),
      );
      await HomeWidget.saveWidgetData<String>(
        'account_balance',
        CurrencyFormatter.formatINR(accountBalance),
      );
      await HomeWidget.saveWidgetData<String>(
        'last_updated',
        DateTime.now().toIso8601String(),
      );

      // Request widget update
      await HomeWidget.updateWidget(
        androidName: _androidWidgetName,
      );
    } catch (e) {
      debugPrint('Error updating home widget: $e');
    }
  }

  /// Update widget with data from database
  static Future<void> updateWidgetFromDatabase(
    TransactionsDao transactionsDao,
    AccountsDao accountsDao,
  ) async {
    try {
      // Get today's date range
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      // Get today's spending
      final todaySpending = await transactionsDao.getTotalExpense(
        startOfDay,
        endOfDay,
      );

      // Get total account balance
      final accountBalance = await accountsDao.getTotalBalance();

      // Update widget
      await updateWidgetData(
        todaySpending: todaySpending,
        accountBalance: accountBalance,
      );
    } catch (e) {
      debugPrint('Error updating widget from database: $e');
    }
  }

  /// Register callback for widget clicks
  static Future<void> registerWidgetCallback() async {
    await HomeWidget.registerInteractivityCallback(widgetBackgroundCallback);
  }
}

/// Background callback for widget interactions
@pragma('vm:entry-point')
Future<void> widgetBackgroundCallback(Uri? uri) async {
  if (uri == null) return;

  // Handle widget click - can navigate to specific screen
  debugPrint('Widget clicked: ${uri.toString()}');
}
