import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';

// Budget notification service
class BudgetNotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;

  static Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        // Handle notification tap
      },
    );

    _isInitialized = true;
  }

  // Check budgets and trigger notifications if overspent
  static Future<void> checkBudgetOverspend({
    required AppDatabase database,
    required String budgetId,
  }) async {
    final budgetsDao = database.budgetsDao;
    final transactionsDao = database.transactionsDao;

    final budget = await budgetsDao.getBudgetById(budgetId);
    if (budget == null) return;

    final startDate = DateTime.fromMillisecondsSinceEpoch(budget.startDate);
    final endDate = DateTime.fromMillisecondsSinceEpoch(budget.endDate);

    final spent = await transactionsDao.getSpentAmountByCategory(
      budget.category,
      startDate,
      endDate,
    );

    final percentUsed = budget.amount > 0 ? (spent / budget.amount) * 100 : 0;

    // Trigger 80% notification
    if (percentUsed >= 80 && percentUsed < 100) {
      await _showNotification(
        id: budgetId.hashCode,
        title: 'Budget Warning: ${budget.category}',
        body: 'You\'ve used ${percentUsed.toStringAsFixed(0)}% of your ${budget.category} budget.',
        channelId: 'budget_warning',
        channelName: 'Budget Warnings',
      );
    }

    // Trigger 100% notification
    if (percentUsed >= 100) {
      await _showNotification(
        id: budgetId.hashCode + 1,
        title: 'Budget Exceeded: ${budget.category}',
        body: 'You\'ve exceeded your ${budget.category} budget by ₹${(spent - budget.amount).toStringAsFixed(0)}.',
        channelId: 'budget_exceeded',
        channelName: 'Budget Exceeded',
      );
    }
  }

  // Check all active budgets
  static Future<void> checkAllBudgets(AppDatabase database) async {
    final budgetsDao = database.budgetsDao;
    final budgets = await budgetsDao.getAllBudgets();

    final now = DateTime.now();

    for (final budget in budgets) {
      final endDate = DateTime.fromMillisecondsSinceEpoch(budget.endDate);

      // Only check active budgets (period hasn't ended)
      if (endDate.isAfter(now)) {
        await checkBudgetOverspend(database: database, budgetId: budget.id);
      }
    }
  }

  static Future<void> _showNotification({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      importance: Importance.high,
      priority: Priority.high,
    );

    final details = NotificationDetails(android: androidDetails);

    await _notifications.show(id, title, body, details);
  }
}
