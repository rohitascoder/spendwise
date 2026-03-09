import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';
import 'package:spendwise/core/sms_parser/sms_import_service.dart';
import 'package:spendwise/core/sms_parser/sms_parser.dart' as sms_parser;
import 'package:spendwise/features/transactions/transactions_providers.dart';
import 'package:spendwise/shared/theme/app_theme.dart';

class SmsImportScreen extends ConsumerStatefulWidget {
  const SmsImportScreen({super.key});

  @override
  ConsumerState<SmsImportScreen> createState() => _SmsImportScreenState();
}

class _SmsImportScreenState extends ConsumerState<SmsImportScreen> {
  @override
  void initState() {
    super.initState();
    // Check permission and default app status on load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(smsImportProvider.notifier).checkPermissions();
    });
  }

  @override
  Widget build(BuildContext context) {
    final importState = ref.watch(smsImportProvider);
    final currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import from SMS'),
        actions: [
          if (importState.parsedTransactions.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(smsImportProvider.notifier).clearMessages();
              },
              child: const Text('Clear'),
            ),
        ],
      ),
      body: _buildBody(importState, currencyFormat),
      floatingActionButton: _buildFab(importState),
    );
  }

  Widget _buildBody(SmsImportState state, NumberFormat currencyFormat) {
    // Loading state
    if (state.isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Scanning SMS messages...'),
          ],
        ),
      );
    }

    // Permission or Default App not set
    if (!state.canReadSms) {
      return _buildPermissionNeeded(state);
    }

    // Error state
    if (state.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 80,
                color: AppColors.error,
              ),
              const SizedBox(height: 24),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  ref.read(smsImportProvider.notifier).scanMessages();
                },
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    // Empty state - no messages scanned yet
    if (state.parsedTransactions.isEmpty && state.rawMessages.isEmpty) {
      return _buildScanPrompt(state);
    }

    // Results - show parsed transactions
    return _buildTransactionList(state, currencyFormat);
  }

  Widget _buildPermissionNeeded(SmsImportState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.sms_outlined,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 24),
            const Text(
              'SMS Access Required',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'To automatically import bank transactions, SpendWise needs permission to read your SMS messages.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'On Android 8.0+, you also need to set SpendWise as your default SMS app.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 32),
            
            // Status cards
            _buildStatusCard(
              'SMS Permission',
              state.hasPermission ? 'Granted' : 'Not Granted',
              state.hasPermission ? Icons.check_circle : Icons.cancel,
              state.hasPermission ? Colors.green : Colors.red,
            ),
            const SizedBox(height: 12),
            _buildStatusCard(
              'Default SMS App',
              state.isDefaultApp ? 'Set as Default' : 'Not Set',
              state.isDefaultApp ? Icons.check_circle : Icons.cancel,
              state.isDefaultApp ? Colors.green : Colors.orange,
            ),
            
            const SizedBox(height: 32),
            
            // Action buttons
            if (!state.hasPermission)
              ElevatedButton.icon(
                onPressed: () async {
                  await ref.read(smsImportProvider.notifier).requestSmsPermission();
                },
                icon: const Icon(Icons.security),
                label: const Text('Grant SMS Permission'),
              ),
            
            if (!state.isDefaultApp) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  await ref.read(smsImportProvider.notifier).requestDefaultApp();
                },
                icon: const Icon(Icons.star),
                label: const Text('Set as Default SMS App'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                ),
              ),
            ],
            
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                ref.read(smsImportProvider.notifier).scanMessages();
              },
              child: const Text('Try Scanning'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(String title, String status, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  status,
                  style: TextStyle(color: color, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanPrompt(SmsImportState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.sms_outlined,
              size: 80,
              color: Colors.grey,
            ),
            const SizedBox(height: 24),
            const Text(
              'Scan Bank Messages',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'We\'ll scan your SMS for bank and UPI transaction messages from the last 30 days and create expenses automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: state.isLoading
                  ? null
                  : () {
                      ref.read(smsImportProvider.notifier).scanMessages();
                    },
              icon: const Icon(Icons.search),
              label: const Text('Scan Now'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionList(SmsImportState state, NumberFormat currencyFormat) {
    return Column(
      children: [
        // Summary header
        Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.primary.withOpacity(0.1),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Found ${state.parsedTransactions.length} transactions in last 30 days',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
              if (state.importedCount > 0)
                Text(
                  '${state.importedCount} imported',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
        
        // Transaction list
        Expanded(
          child: state.parsedTransactions.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inbox_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No bank transactions found',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No bank SMS messages were found in the last 30 days',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.parsedTransactions.length,
                  itemBuilder: (context, index) {
                    final transaction = state.parsedTransactions[index];
                    final isDebit = transaction.type == sms_parser.TransactionType.debit;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _showTransactionDetails(transaction),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Category icon
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: (isDebit ? AppColors.error : AppColors.secondary)
                                          .withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _getCategoryIcon(transaction.category),
                                      color: isDebit ? AppColors.error : AppColors.secondary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  
                                  // Details
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          transaction.payee ?? 'Unknown',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${transaction.bankName ?? transaction.source.name} • ${DateFormat('MMM d, y').format(transaction.transactionDate)}',
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  
                                  // Amount
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${isDebit ? '-' : '+'}${currencyFormat.format(transaction.amount)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: isDebit ? AppColors.error : AppColors.secondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        transaction.category.name.toUpperCase(),
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              
                              const SizedBox(height: 12),
                              
                              // Action buttons
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        ref.read(smsImportProvider.notifier).markAsImported(index);
                                      },
                                      icon: const Icon(Icons.check, size: 18),
                                      label: const Text('Add'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _showRawSms(transaction.rawSms),
                                      icon: const Icon(Icons.sms, size: 18),
                                      label: const Text('View SMS'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget? _buildFab(SmsImportState state) {
    if (state.parsedTransactions.isEmpty) {
      return FloatingActionButton.extended(
        onPressed: state.isLoading
            ? null
            : () {
                ref.read(smsImportProvider.notifier).scanMessages();
              },
        icon: const Icon(Icons.refresh),
        label: const Text('Scan SMS'),
      );
    }
    return null;
  }

  IconData _getCategoryIcon(dynamic category) {
    final categoryName = category.toString().split('.').last;
    switch (categoryName) {
      case 'food':
        return Icons.restaurant;
      case 'shopping':
        return Icons.shopping_bag;
      case 'travel':
        return Icons.directions_car;
      case 'entertainment':
        return Icons.movie;
      case 'utilities':
        return Icons.receipt_long;
      case 'healthcare':
        return Icons.medical_services;
      case 'education':
        return Icons.school;
      case 'salary':
        return Icons.work;
      case 'transfer':
        return Icons.swap_horiz;
      case 'atm':
        return Icons.atm;
      case 'emi':
        return Icons.calendar_today;
      case 'insurance':
        return Icons.security;
      case 'investment':
        return Icons.trending_up;
      default:
        return Icons.receipt;
    }
  }

  void _showTransactionDetails(dynamic transaction) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Transaction Details',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 24),
            _buildDetailRow('Amount', '₹${transaction.amount}'),
            _buildDetailRow('Type', transaction.type.toString().split('.').last),
            _buildDetailRow('Category', transaction.category.toString().split('.').last),
            if (transaction.payee != null)
              _buildDetailRow('Payee', transaction.payee!),
            if (transaction.bankName != null)
              _buildDetailRow('Bank', transaction.bankName!),
            if (transaction.accountLastFour != null)
              _buildDetailRow('Account', '****${transaction.accountLastFour}'),
            _buildDetailRow(
              'Date',
              DateFormat('MMM d, y - h:mm a').format(transaction.transactionDate),
            ),
            _buildDetailRow('Source', transaction.source.toString().split('.').last),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _addTransactionToDatabase(transaction);
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Add to Transactions'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showRawSms(String rawSms) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Original SMS'),
        content: SingleChildScrollView(
          child: Text(
            rawSms,
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _addTransactionToDatabase(dynamic parsedTransaction) async {
    try {
      // Get default account
      final accounts = await ref.read(accountsProvider.future);
      if (accounts.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please add an account first'),
            ),
          );
        }
        return;
      }

      final accountId = accounts.first.id;
      
      // Map category
      final categoryName = parsedTransaction.category.toString().split('.').last;
      final categoryMap = {
        'food': 'Food',
        'shopping': 'Shopping',
        'travel': 'Travel',
        'entertainment': 'Entertainment',
        'utilities': 'Utilities',
        'healthcare': 'Healthcare',
        'education': 'Education',
        'salary': 'Salary',
        'transfer': 'Transfer',
        'atm': 'ATM',
        'emi': 'EMI',
        'insurance': 'Insurance',
        'investment': 'Investment',
        'others': 'Others',
      };
      
      final mappedCategory = categoryMap[categoryName] ?? 'Others';
      
      // Determine transaction type
      final isDebit = parsedTransaction.type.toString().split('.').last == 'debit';
      final type = isDebit ? 'debit' : 'credit';
      
      // Add transaction
      final addTransaction = ref.read(addTransactionProvider);
      await addTransaction(
        accountId: accountId,
        amount: parsedTransaction.amount,
        type: type,
        category: mappedCategory,
        payee: parsedTransaction.payee ?? 'Unknown',
        note: 'Imported from SMS',
        date: parsedTransaction.transactionDate,
        source: 'SMS Import',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction added successfully!'),
            backgroundColor: AppColors.secondary,
          ),
        );
        
        // Refresh transactions
        ref.invalidate(transactionsProvider);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding transaction: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
