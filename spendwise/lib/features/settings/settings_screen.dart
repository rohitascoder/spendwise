import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../main.dart';
import 'backup_screen.dart';
import 'security_screen.dart';

// Settings keys
class SettingsKeys {
  static const defaultCurrency = 'default_currency';
  static const dateFormat = 'date_format';
  static const startingDayOfWeek = 'starting_day_of_week';
  static const reminderNotifications = 'reminder_notifications';
  static const budgetAlerts = 'budget_alerts';
  static const smsImportNotifications = 'sms_import_notifications';
}

// Currency list
const List<String> currencies = [
  'INR', 'USD', 'EUR', 'GBP', 'JPY', 'CNY', 'AUD', 'CAD', 'CHF', 'SGD',
];

// Date format options
enum DateFormatOption {
  ddMmyyyy('dd/MM/yyyy', 'DD/MM/YYYY'),
  mmDdYyyy('MM/dd/yyyy', 'MM/DD/YYYY');

  final String format;
  final String label;
  const DateFormatOption(this.format, this.label);
}

// Starting day of week options
enum StartingDayOption {
  monday('Monday'),
  sunday('Sunday'),
  payday('Payday');

  final String label;
  const StartingDayOption(this.label);
}

// Settings providers
final defaultCurrencyProvider = StateNotifierProvider<DefaultCurrencyNotifier, String>((ref) {
  return DefaultCurrencyNotifier();
});

class DefaultCurrencyNotifier extends StateNotifier<String> {
  DefaultCurrencyNotifier() : super('INR') {
    _loadCurrency();
  }

  Future<void> _loadCurrency() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(SettingsKeys.defaultCurrency) ?? 'INR';
  }

  Future<void> setCurrency(String currency) async {
    state = currency;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SettingsKeys.defaultCurrency, currency);
  }
}

final dateFormatProvider = StateNotifierProvider<DateFormatNotifier, DateFormatOption>((ref) {
  return DateFormatNotifier();
});

class DateFormatNotifier extends StateNotifier<DateFormatOption> {
  DateFormatNotifier() : super(DateFormatOption.ddMmyyyy) {
    _loadFormat();
  }

  Future<void> _loadFormat() async {
    final prefs = await SharedPreferences.getInstance();
    final format = prefs.getString(SettingsKeys.dateFormat);
    if (format != null) {
      state = DateFormatOption.values.firstWhere(
        (e) => e.format == format,
        orElse: () => DateFormatOption.ddMmyyyy,
      );
    }
  }

  Future<void> setFormat(DateFormatOption format) async {
    state = format;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SettingsKeys.dateFormat, format.format);
  }
}

final startingDayProvider = StateNotifierProvider<StartingDayNotifier, StartingDayOption>((ref) {
  return StartingDayNotifier();
});

class StartingDayNotifier extends StateNotifier<StartingDayOption> {
  StartingDayNotifier() : super(StartingDayOption.monday) {
    _loadStartingDay();
  }

  Future<void> _loadStartingDay() async {
    final prefs = await SharedPreferences.getInstance();
    final day = prefs.getString(SettingsKeys.startingDayOfWeek);
    if (day != null) {
      state = StartingDayOption.values.firstWhere(
        (e) => e.name == day,
        orElse: () => StartingDayOption.monday,
      );
    }
  }

  Future<void> setStartingDay(StartingDayOption day) async {
    state = day;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SettingsKeys.startingDayOfWeek, day.name);
  }
}

final reminderNotificationsProvider = StateNotifierProvider<ReminderNotificationsNotifier, bool>((ref) {
  return ReminderNotificationsNotifier();
});

class ReminderNotificationsNotifier extends StateNotifier<bool> {
  ReminderNotificationsNotifier() : super(true) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(SettingsKeys.reminderNotifications) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SettingsKeys.reminderNotifications, enabled);
  }
}

final budgetAlertsProvider = StateNotifierProvider<BudgetAlertsNotifier, bool>((ref) {
  return BudgetAlertsNotifier();
});

class BudgetAlertsNotifier extends StateNotifier<bool> {
  BudgetAlertsNotifier() : super(true) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(SettingsKeys.budgetAlerts) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SettingsKeys.budgetAlerts, enabled);
  }
}

final smsImportNotificationsProvider = StateNotifierProvider<SmsImportNotificationsNotifier, bool>((ref) {
  return SmsImportNotificationsNotifier();
});

class SmsImportNotificationsNotifier extends StateNotifier<bool> {
  SmsImportNotificationsNotifier() : super(true) {
    _loadSetting();
  }

  Future<void> _loadSetting() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(SettingsKeys.smsImportNotifications) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SettingsKeys.smsImportNotifications, enabled);
  }
}

// App info provider
final appInfoProvider = FutureProvider<PackageInfo>((ref) async {
  return await PackageInfo.fromPlatform();
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final defaultCurrency = ref.watch(defaultCurrencyProvider);
    final dateFormat = ref.watch(dateFormatProvider);
    final startingDay = ref.watch(startingDayProvider);
    final reminderNotifications = ref.watch(reminderNotificationsProvider);
    final budgetAlerts = ref.watch(budgetAlertsProvider);
    final smsImportNotifications = ref.watch(smsImportNotificationsProvider);
    final appInfoAsync = ref.watch(appInfoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Appearance Section
          _buildSectionHeader(context, 'Appearance'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.palette),
                  title: const Text('Theme'),
                  subtitle: Text(_getThemeLabel(themeMode)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showThemeDialog(context, ref, themeMode),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.attach_money),
                  title: const Text('Default Currency'),
                  subtitle: Text(defaultCurrency),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showCurrencyDialog(context, ref, defaultCurrency),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: const Text('Date Format'),
                  subtitle: Text(dateFormat.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showDateFormatDialog(context, ref, dateFormat),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Budget Section
          _buildSectionHeader(context, 'Budget'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_view_week),
              title: const Text('Starting Day of Week'),
              subtitle: Text(startingDay.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showStartingDayDialog(context, ref, startingDay),
            ),
          ),
          const SizedBox(height: 24),

          // Notifications Section
          _buildSectionHeader(context, 'Notifications'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Payment Reminders'),
                  subtitle: const Text('Get notified about upcoming payments'),
                  value: reminderNotifications,
                  onChanged: (value) {
                    ref.read(reminderNotificationsProvider.notifier).setEnabled(value);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Budget Alerts'),
                  subtitle: const Text('Get notified when approaching budget limits'),
                  value: budgetAlerts,
                  onChanged: (value) {
                    ref.read(budgetAlertsProvider.notifier).setEnabled(value);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('SMS Import'),
                  subtitle: const Text('Get notified about new SMS transactions'),
                  value: smsImportNotifications,
                  onChanged: (value) {
                    ref.read(smsImportNotificationsProvider.notifier).setEnabled(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Data Section
          _buildSectionHeader(context, 'Data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('Backup & Export'),
                  subtitle: const Text('Backup, restore, and export data'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const BackupScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.security),
                  title: const Text('Security'),
                  subtitle: const Text('App lock and PIN settings'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const SecurityScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                  title: Text(
                    'Clear All Data',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  subtitle: const Text('Delete all app data'),
                  onTap: () => _showClearDataDialog(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // About Section
          _buildSectionHeader(context, 'About'),
          Card(
            child: appInfoAsync.when(
              data: (info) => ListTile(
                leading: const Icon(Icons.info),
                title: const Text('App Version'),
                subtitle: Text('${info.version} (${info.buildNumber})'),
              ),
              loading: () => const ListTile(
                leading: Icon(Icons.info),
                title: Text('App Version'),
                subtitle: Text('Loading...'),
              ),
              error: (_, __) => const ListTile(
                leading: Icon(Icons.info),
                title: Text('App Version'),
                subtitle: Text('Error loading version'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  String _getThemeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  void _showThemeDialog(BuildContext context, WidgetRef ref, ThemeMode currentMode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ThemeMode.values.map((mode) {
            return RadioListTile<ThemeMode>(
              title: Text(_getThemeLabel(mode)),
              value: mode,
              groupValue: currentMode,
              onChanged: (value) {
                if (value != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(value);
                  Navigator.of(context).pop();
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showCurrencyDialog(BuildContext context, WidgetRef ref, String currentCurrency) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Currency'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: currencies.length,
            itemBuilder: (context, index) {
              final currency = currencies[index];
              return RadioListTile<String>(
                title: Text(currency),
                value: currency,
                groupValue: currentCurrency,
                onChanged: (value) {
                  if (value != null) {
                    ref.read(defaultCurrencyProvider.notifier).setCurrency(value);
                    Navigator.of(context).pop();
                  }
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showDateFormatDialog(BuildContext context, WidgetRef ref, DateFormatOption currentFormat) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Date Format'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: DateFormatOption.values.map((format) {
            return RadioListTile<DateFormatOption>(
              title: Text(format.label),
              value: format,
              groupValue: currentFormat,
              onChanged: (value) {
                if (value != null) {
                  ref.read(dateFormatProvider.notifier).setFormat(value);
                  Navigator.of(context).pop();
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showStartingDayDialog(BuildContext context, WidgetRef ref, StartingDayOption currentDay) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Starting Day of Week'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: StartingDayOption.values.map((day) {
            return RadioListTile<StartingDayOption>(
              title: Text(day.label),
              value: day,
              groupValue: currentDay,
              onChanged: (value) {
                if (value != null) {
                  ref.read(startingDayProvider.notifier).setStartingDay(value);
                  Navigator.of(context).pop();
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showClearDataDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Data'),
        content: const Text(
          'This will permanently delete all your data including transactions, accounts, budgets, and settings. This action cannot be undone.\n\nAre you sure you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _showClearDataConfirmation(context);
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Clear Data'),
          ),
        ],
      ),
    );
  }

  void _showClearDataConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Clear Data'),
        content: const Text(
          'Type "DELETE" to confirm that you want to clear all data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              
              // Clear all preferences
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('All data cleared. Please restart the app.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
  }
}
