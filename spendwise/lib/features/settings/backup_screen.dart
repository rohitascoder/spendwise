import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_providers.dart';

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autoBackupEnabled = ref.watch(autoBackupEnabledProvider);
    final lastBackupDateAsync = ref.watch(lastBackupDateProvider);
    final lastBackupSizeAsync = ref.watch(lastBackupSizeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Export'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Auto Backup Section
          _buildSectionHeader(context, 'Auto Backup'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Daily Auto Backup'),
                  subtitle: const Text('Automatically backup to Downloads folder'),
                  value: autoBackupEnabled,
                  onChanged: (value) async {
                    await ref.read(autoBackupEnabledProvider.notifier).setAutoBackupEnabled(value);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(value ? 'Auto backup enabled' : 'Auto backup disabled'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Last Backup'),
                  subtitle: lastBackupDateAsync.when(
                    data: (date) => lastBackupSizeAsync.when(
                      data: (size) => Text(
                        date != null
                            ? '${DateFormat('MMM dd, yyyy HH:mm').format(date)} (${_formatFileSize(size)})'
                            : 'Never',
                      ),
                      loading: () => const Text('Loading...'),
                      error: (_, __) => const Text('Error loading size'),
                    ),
                    loading: () => const Text('Loading...'),
                    error: (_, __) => const Text('Error loading date'),
                  ),
                  trailing: const Icon(Icons.backup),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Manual Backup Section
          _buildSectionHeader(context, 'Manual Backup'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_alt),
                  title: const Text('Backup Now'),
                  subtitle: const Text('Export encrypted JSON backup'),
                  onTap: () => _performBackup(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore from Backup'),
                  subtitle: const Text('Import data from JSON backup file'),
                  onTap: () => _restoreBackup(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Export as CSV Section
          _buildSectionHeader(context, 'Export as CSV'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: const Text('Transactions'),
                  subtitle: const Text('Export all transactions as CSV'),
                  onTap: () => _exportTransactionsCsv(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet),
                  title: const Text('Accounts'),
                  subtitle: const Text('Export all accounts as CSV'),
                  onTap: () => _exportAccountsCsv(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pie_chart),
                  title: const Text('Budgets'),
                  subtitle: const Text('Export all budgets as CSV'),
                  onTap: () => _exportBudgetsCsv(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Export as PDF Section
          _buildSectionHeader(context, 'Reports'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: const Text('Monthly Report'),
                  subtitle: const Text('Export current month summary as PDF'),
                  onTap: () => _exportPdfReport(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Info Section
          _buildSectionHeader(context, 'Info'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Backup files are saved to your device\'s Download folder with the naming convention:',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'spendwise_backup_YYYYMMDD_HHMMSS.json',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'CSV exports are useful for analyzing data in spreadsheet applications.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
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

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _performBackup(BuildContext context, WidgetRef ref) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Creating backup...'),
          ],
        ),
      ),
    );

    try {
      final createBackup = ref.read(createBackupProvider);
      final filePath = await createBackup();
      
      if (context.mounted) {
        Navigator.of(context).pop();
        _showSuccessDialog(context, 'Backup created successfully', filePath);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error creating backup: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore from Backup'),
        content: const Text(
          'This will restore all data from the backup file. Existing data with the same ID will be kept, and other data will be added.\n\nDo you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Selecting backup file...'),
          ],
        ),
      ),
    );

    try {
      final pickBackupFile = ref.read(pickBackupFileProvider);
      final filePath = await pickBackupFile();
      
      if (filePath == null) {
        if (context.mounted) {
          Navigator.of(context).pop();
        }
        return;
      }

      if (context.mounted) {
        Navigator.of(context).pop();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text('Restoring data...'),
              ],
            ),
          ),
        );
      }

      final restoreBackup = ref.read(restoreBackupProvider);
      await restoreBackup(filePath);
      
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data restored successfully. Please restart the app.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error restoring backup: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _exportTransactionsCsv(BuildContext context, WidgetRef ref) async {
    await _exportCsv(context, ref, 'Transactions', ref.read(exportTransactionsCsvProvider));
  }

  Future<void> _exportAccountsCsv(BuildContext context, WidgetRef ref) async {
    await _exportCsv(context, ref, 'Accounts', ref.read(exportAccountsCsvProvider));
  }

  Future<void> _exportBudgetsCsv(BuildContext context, WidgetRef ref) async {
    await _exportCsv(context, ref, 'Budgets', ref.read(exportBudgetsCsvProvider));
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref, String type, Future<String> Function() exportFn) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Text('Exporting $type...'),
          ],
        ),
      ),
    );

    try {
      final filePath = await exportFn();
      
      if (context.mounted) {
        Navigator.of(context).pop();
        _showExportSuccessDialog(context, filePath);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error exporting: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _exportPdfReport(BuildContext context, WidgetRef ref) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Generating PDF report...'),
          ],
        ),
      ),
    );

    try {
      final exportPdf = ref.read(exportPdfReportProvider);
      final filePath = await exportPdf();
      
      if (context.mounted) {
        Navigator.of(context).pop();
        _showExportSuccessDialog(context, filePath);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generating PDF: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  void _showSuccessDialog(BuildContext context, String message, String filePath) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Success'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 8),
            Text(
              filePath,
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Share.shareXFiles([XFile(filePath)]);
            },
            child: const Text('Share'),
          ),
        ],
      ),
    );
  }

  void _showExportSuccessDialog(BuildContext context, String filePath) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export Complete'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('File saved to:'),
            const SizedBox(height: 8),
            Text(
              filePath,
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Share.shareXFiles([XFile(filePath)]);
            },
            child: const Text('Share'),
          ),
        ],
      ),
    );
  }
}
