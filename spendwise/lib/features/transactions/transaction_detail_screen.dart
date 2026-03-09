import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/core/database/providers.dart';
import 'package:spendwise/features/transactions/transactions_providers.dart';
import 'package:spendwise/shared/theme/app_theme.dart';

class TransactionDetailScreen extends ConsumerStatefulWidget {
  final String transactionId;

  const TransactionDetailScreen({
    super.key,
    required this.transactionId,
  });

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  bool _isEditMode = false;
  bool _showSmsPreview = false;

  @override
  Widget build(BuildContext context) {
    final transactionAsync = ref.watch(transactionByIdProvider(widget.transactionId));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (!_isEditMode)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditMode = true;
                });
              },
            ),
          if (_isEditMode)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _isEditMode = false;
                });
              },
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'delete') {
                final confirm = await _showDeleteConfirmation(context);
                if (confirm && context.mounted) {
                  final deleteTransaction = ref.read(deleteTransactionProvider);
                  await deleteTransaction(widget.transactionId);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Transaction deleted')),
                    );
                  }
                }
              } else if (value == 'bookmark') {
                final toggleBookmark = ref.read(toggleBookmarkProvider);
                await toggleBookmark(widget.transactionId);
                ref.invalidate(transactionByIdProvider(widget.transactionId));
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'bookmark',
                child: Row(
                  children: [
                    Icon(Icons.bookmark_border),
                    SizedBox(width: 12),
                    Text('Toggle Bookmark'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Delete', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: transactionAsync.when(
        data: (transaction) {
          if (transaction == null) {
            return const Center(child: Text('Transaction not found'));
          }
          return _isEditMode
              ? _buildEditView(transaction)
              : _buildDetailView(transaction);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              Text('Error: $error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(transactionByIdProvider(widget.transactionId));
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailView(Transaction transaction) {
    final isDebit = transaction.type == 'debit';
    final amountColor =
        isDebit ? AppColors.error : AppColors.secondary;
    final categoryColor = CategoryColors.getColor(transaction.category);
    final dateFormat = DateFormat('EEEE, MMMM d, y');
    final timeFormat = DateFormat('h:mm a');
    final date = DateTime.fromMillisecondsSinceEpoch(transaction.date);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Amount header
          Center(
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: categoryColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getCategoryIcon(transaction.category),
                    color: categoryColor,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  transaction.category,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${isDebit ? "-" : "+"}₹${NumberFormat('#,##0.00').format(transaction.amount)}',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: amountColor,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDebit
                        ? AppColors.error.withOpacity(0.15)
                        : AppColors.secondary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    isDebit ? 'Debit' : 'Credit',
                    style: TextStyle(
                      color: amountColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Transaction details
          _buildDetailSection(
            'Transaction Details',
            [
              _buildDetailRow(
                context,
                'Payee',
                transaction.payee,
                Icons.person,
              ),
              _buildDetailRow(
                context,
                'Date',
                dateFormat.format(date),
                Icons.calendar_today,
              ),
              _buildDetailRow(
                context,
                'Time',
                timeFormat.format(date),
                Icons.access_time,
              ),
              if (transaction.note != null && transaction.note!.isNotEmpty)
                _buildDetailRow(
                  context,
                  'Note',
                  transaction.note!,
                  Icons.note,
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Account details
          _buildDetailSection(
            'Account',
            [
              FutureBuilder(
                future: ref.read(accountsDaoProvider).getAccountById(transaction.accountId),
                builder: (context, snapshot) {
                  if (snapshot.hasData && snapshot.data != null) {
                    final account = snapshot.data!;
                    return _buildDetailRow(
                      context,
                      'Account',
                      account.name,
                      IconData(
                        int.tryParse(account.icon) ?? 0xe850,
                        fontFamily: 'MaterialIcons',
                      ),
                    );
                  }
                  return _buildDetailRow(
                    context,
                    'Account',
                    'Unknown',
                    Icons.account_balance,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Source information
          _buildDetailSection(
            'Source',
            [
              _buildSourceRow(context, transaction),
            ],
          ),
          const SizedBox(height: 24),

          // Tags
          if (transaction.tags != null && transaction.tags!.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailSection(
                  'Tags',
                  [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: transaction.tags!.split(',').map((tag) {
                          return Chip(
                            label: Text(tag.trim()),
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withOpacity(0.15),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),

          // Receipt photo
          if (transaction.receiptPhoto != null &&
              transaction.receiptPhoto!.isNotEmpty)
            _buildDetailSection(
              'Receipt',
              [
                _buildReceiptSection(transaction),
              ],
            ),

          // SMS details (if imported from SMS)
          if (transaction.source.toLowerCase() == 'sms' ||
              transaction.smsHash != null)
            _buildSmsSection(transaction),
        ],
      ),
    );
  }

  Widget _buildDetailSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
              ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withOpacity(0.6),
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceRow(BuildContext context, Transaction transaction) {
    Color badgeColor;
    IconData badgeIcon;
    String label;
    String description;

    switch (transaction.source.toLowerCase()) {
      case 'sms':
        badgeColor = Colors.blue;
        badgeIcon = Icons.sms;
        label = 'SMS Import';
        description = 'Imported from SMS notification';
        break;
      case 'ocr':
        badgeColor = Colors.orange;
        badgeIcon = Icons.camera_alt;
        label = 'OCR Scan';
        description = 'Scanned from receipt photo';
        break;
      case 'manual':
        badgeColor = Colors.grey;
        badgeIcon = Icons.edit;
        label = 'Manual Entry';
        description = 'Added manually';
        break;
      default:
        badgeColor = Colors.grey;
        badgeIcon = Icons.help_outline;
        label = transaction.source;
        description = 'Source: ${transaction.source}';
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(badgeIcon, color: badgeColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withOpacity(0.6),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptSection(Transaction transaction) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: transaction.receiptPhoto != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      transaction.receiptPhoto!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 48,
                                color: Colors.grey.withOpacity(0.5),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Receipt image not available',
                                style: TextStyle(
                                  color: Colors.grey.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  )
                : Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long,
                          size: 48,
                          color: Colors.grey.withOpacity(0.5),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No receipt attached',
                          style: TextStyle(
                            color: Colors.grey.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    // TODO: View full receipt
                  },
                  icon: const Icon(Icons.fullscreen),
                  label: const Text('View Full'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    // TODO: Download receipt
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Download'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSmsSection(Transaction transaction) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        _buildDetailSection(
          'SMS Details',
          [
            InkWell(
              onTap: () {
                setState(() {
                  _showSmsPreview = !_showSmsPreview;
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.sms,
                        size: 20,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SMS Message',
                            style:
                                Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to ${_showSmsPreview ? "hide" : "show"} raw SMS',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.color
                                          ?.withOpacity(0.6),
                                    ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _showSmsPreview
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                    ),
                  ],
                ),
              ),
            ),
            if (_showSmsPreview)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _getSampleSmsContent(transaction),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                ),
              ),
          ],
        ),

        // Linked transaction (deduplication)
        if (transaction.linkedTransactionId != null) ...[
          const SizedBox(height: 24),
          _buildDetailSection(
            'Linked Transaction',
            [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.link,
                        size: 20,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Deduplicated',
                            style:
                                Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'This transaction was merged from duplicate SMS',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.color
                                          ?.withOpacity(0.6),
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _getSampleSmsContent(Transaction transaction) {
    // This would typically fetch the raw SMS content from storage
    // For now, return a placeholder
    return '''
Dear Customer, Your account has been debited with Rs. ${transaction.amount.toStringAsFixed(2)} on ${DateTime.fromMillisecondsSinceEpoch(transaction.date).toString()}. Payee: ${transaction.payee}. Available balance: Rs. XXXXX. - Bank Name
''';
  }

  Widget _buildEditView(Transaction transaction) {
    // TODO: Implement edit view
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.edit_note,
            size: 64,
            color: Colors.grey.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'Edit mode coming soon',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'You can modify this transaction',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey.withOpacity(0.7),
                ),
          ),
        ],
      ),
    );
  }

  Future<bool> _showDeleteConfirmation(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Transaction'),
            content: const Text(
              'Are you sure you want to delete this transaction? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  IconData _getCategoryIcon(String category) {
    final iconCode = categoryIcons[category] ?? 0xe5d3;
    return IconData(iconCode, fontFamily: 'MaterialIcons');
  }
}
