import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/features/transactions/transactions_providers.dart';
import 'package:spendwise/features/transactions/add_transaction_screen.dart';
import 'package:spendwise/features/transactions/transaction_detail_screen.dart';
import 'package:spendwise/shared/theme/app_theme.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(paginatedTransactionsProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(transactionFilterProvider);
    final groupedTransactions = ref.watch(groupedTransactionsProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context),
            
            // Search bar
            _buildSearchBar(context),
            
            // Filter chips
            _buildFilterChips(context, filter),
            
            // Date range picker
            _buildDateRangePicker(context, filter),
            
            // Transactions list
            Expanded(
              child: groupedTransactions.when(
                data: (groups) {
                  if (groups.isEmpty) {
                    return _buildEmptyState();
                  }
                  return _buildTransactionsList(groups);
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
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
                          ref.invalidate(paginatedTransactionsProvider);
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddTransactionSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Transactions',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search by payee or note...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    ref.read(transactionFilterProvider.notifier).state =
                        ref.read(transactionFilterProvider).copyWith(
                              searchQuery: '',
                            );
                    ref.invalidate(paginatedTransactionsProvider);
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        onChanged: (value) {
          ref.read(transactionFilterProvider.notifier).state =
              ref.read(transactionFilterProvider).copyWith(
                    searchQuery: value,
                  );
          ref.invalidate(paginatedTransactionsProvider);
        },
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context, TransactionFilter filter) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          _buildFilterChip(
            context,
            'All',
            filter.type == TransactionType.all && filter.source == TransactionSource.all,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(type: TransactionType.all, source: TransactionSource.all);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            context,
            'Income',
            filter.type == TransactionType.income,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(type: TransactionType.income);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            context,
            'Expense',
            filter.type == TransactionType.expense,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(type: TransactionType.expense);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            context,
            'UPI',
            filter.source == TransactionSource.upi,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(source: TransactionSource.upi);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            context,
            'Card',
            filter.source == TransactionSource.card,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(source: TransactionSource.card);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            context,
            'SMS',
            filter.source == TransactionSource.sms,
            () {
              ref.read(transactionFilterProvider.notifier).state =
                  filter.copyWith(source: TransactionSource.sms);
              ref.invalidate(paginatedTransactionsProvider);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
      checkmarkColor: Theme.of(context).colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).textTheme.bodyMedium?.color,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  Widget _buildDateRangePicker(BuildContext context, TransactionFilter filter) {
    String dateRangeText;
    switch (filter.dateRange) {
      case DateRangeFilter.thisWeek:
        dateRangeText = 'This Week';
        break;
      case DateRangeFilter.thisMonth:
        dateRangeText = 'This Month';
        break;
      case DateRangeFilter.lastMonth:
        dateRangeText = 'Last Month';
        break;
      case DateRangeFilter.custom:
        dateRangeText = 'Custom';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          InkWell(
            onTap: () => _showDateRangeDialog(context, filter),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    dateRangeText,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${DateFormat('MMM d').format(filter.startDate)} - ${DateFormat('MMM d, y').format(filter.endDate)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(List<GroupedTransactions> groups) {
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(paginatedTransactionsProvider);
      },
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return _buildDateGroup(context, group);
        },
      ),
    );
  }

  Widget _buildDateGroup(BuildContext context, GroupedTransactions group) {
    final dateFormat = DateFormat('EEEE, MMMM d, y');
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(group.date.year, group.date.month, group.date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    final yesterdayOnly = DateTime(yesterday.year, yesterday.month, yesterday.day);

    String dateText;
    if (dateOnly == todayOnly) {
      dateText = 'Today';
    } else if (dateOnly == yesterdayOnly) {
      dateText = 'Yesterday';
    } else {
      dateText = dateFormat.format(group.date);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sticky date header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateText,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                    ),
              ),
              Text(
                '${group.totalExpense > 0 ? "-${NumberFormat.currency(symbol: '₹').format(group.totalExpense)}" : ""} ${group.totalIncome > 0 ? "+${NumberFormat.currency(symbol: '₹').format(group.totalIncome)}" : ""}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                    ),
              ),
            ],
          ),
        ),
        // Transactions for this date
        ...group.transactions.map((transaction) => _buildTransactionTile(context, transaction)),
      ],
    );
  }

  Widget _buildTransactionTile(BuildContext context, Transaction transaction) {
    final isDebit = transaction.type == 'debit';
    final amountColor = isDebit ? AppColors.error : AppColors.secondary;
    final categoryColor = CategoryColors.getColor(transaction.category);
    final timeFormat = DateFormat('h:mm a');
    final date = DateTime.fromMillisecondsSinceEpoch(transaction.date);

    return Dismissible(
      key: Key(transaction.id),
      background: Container(
        color: Colors.green,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        child: const Icon(Icons.bookmark, color: Colors.white),
      ),
      secondaryBackground: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          // Toggle bookmark
          final toggleBookmark = ref.read(toggleBookmarkProvider);
          await toggleBookmark(transaction.id);
          return false;
        } else {
          // Delete with confirmation
          return await _showDeleteConfirmation(context);
        }
      },
      onDismissed: (direction) {
        if (direction == DismissDirection.endToStart) {
          final deleteTransaction = ref.read(deleteTransactionProvider);
          deleteTransaction(transaction.id);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Transaction deleted')),
          );
        }
      },
      child: InkWell(
        onTap: () => _navigateToDetail(context, transaction),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              // Category icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: categoryColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _getCategoryIcon(transaction.category),
                  color: categoryColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              // Transaction details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            transaction.payee,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (transaction.isBookmarked == 1)
                          const Icon(Icons.bookmark, size: 16, color: Colors.amber),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          transaction.category,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(width: 8),
                        _buildSourceBadge(context, transaction.source),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Amount and time
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isDebit ? "-" : "+"}₹${NumberFormat('#,##0.00').format(transaction.amount)}',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: amountColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeFormat.format(date),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.6),
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSourceBadge(BuildContext context, String source) {
    Color badgeColor;
    IconData badgeIcon;
    String label;

    switch (source.toLowerCase()) {
      case 'sms':
        badgeColor = Colors.blue;
        badgeIcon = Icons.sms;
        label = 'SMS';
        break;
      case 'ocr':
        badgeColor = Colors.orange;
        badgeIcon = Icons.camera_alt;
        label = 'OCR';
        break;
      case 'manual':
        badgeColor = Colors.grey;
        badgeIcon = Icons.edit;
        label = 'Manual';
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(badgeIcon, size: 10, color: badgeColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: badgeColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long,
            size: 64,
            color: Colors.grey.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No transactions found',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + to add a new transaction',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  void _showDateRangeDialog(BuildContext context, TransactionFilter filter) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Date Range'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('This Week'),
              leading: Radio<DateRangeFilter>(
                value: DateRangeFilter.thisWeek,
                groupValue: filter.dateRange,
                onChanged: (value) {
                  ref.read(transactionFilterProvider.notifier).state =
                      filter.copyWith(dateRange: value);
                  ref.invalidate(paginatedTransactionsProvider);
                  Navigator.pop(context);
                },
              ),
              onTap: () {
                ref.read(transactionFilterProvider.notifier).state =
                    filter.copyWith(dateRange: DateRangeFilter.thisWeek);
                ref.invalidate(paginatedTransactionsProvider);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('This Month'),
              leading: Radio<DateRangeFilter>(
                value: DateRangeFilter.thisMonth,
                groupValue: filter.dateRange,
                onChanged: (value) {
                  ref.read(transactionFilterProvider.notifier).state =
                      filter.copyWith(dateRange: value);
                  ref.invalidate(paginatedTransactionsProvider);
                  Navigator.pop(context);
                },
              ),
              onTap: () {
                ref.read(transactionFilterProvider.notifier).state =
                    filter.copyWith(dateRange: DateRangeFilter.thisMonth);
                ref.invalidate(paginatedTransactionsProvider);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('Last Month'),
              leading: Radio<DateRangeFilter>(
                value: DateRangeFilter.lastMonth,
                groupValue: filter.dateRange,
                onChanged: (value) {
                  ref.read(transactionFilterProvider.notifier).state =
                      filter.copyWith(dateRange: value);
                  ref.invalidate(paginatedTransactionsProvider);
                  Navigator.pop(context);
                },
              ),
              onTap: () {
                ref.read(transactionFilterProvider.notifier).state =
                    filter.copyWith(dateRange: DateRangeFilter.lastMonth);
                ref.invalidate(paginatedTransactionsProvider);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('Custom'),
              leading: Radio<DateRangeFilter>(
                value: DateRangeFilter.custom,
                groupValue: filter.dateRange,
                onChanged: (value) async {
                  Navigator.pop(context);
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    initialDateRange: DateTimeRange(
                      start: filter.startDate,
                      end: filter.endDate,
                    ),
                  );
                  if (range != null) {
                    ref.read(transactionFilterProvider.notifier).state =
                        filter.copyWith(
                      dateRange: DateRangeFilter.custom,
                      customStartDate: range.start,
                      customEndDate: range.end,
                    );
                    ref.invalidate(paginatedTransactionsProvider);
                  }
                },
              ),
              onTap: () async {
                Navigator.pop(context);
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  initialDateRange: DateTimeRange(
                    start: filter.startDate,
                    end: filter.endDate,
                  ),
                );
                if (range != null) {
                  ref.read(transactionFilterProvider.notifier).state =
                      filter.copyWith(
                    dateRange: DateRangeFilter.custom,
                    customStartDate: range.start,
                    customEndDate: range.end,
                  );
                  ref.invalidate(paginatedTransactionsProvider);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterDialog(BuildContext context) {
    // TODO: Implement additional filters dialog
  }

  Future<bool> _showDeleteConfirmation(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Transaction'),
            content: const Text(
                'Are you sure you want to delete this transaction? This action cannot be undone.'),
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

  void _showAddTransactionSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddTransactionScreen(),
    );
  }

  void _navigateToDetail(BuildContext context, Transaction transaction) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TransactionDetailScreen(transactionId: transaction.id),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    final iconCode = categoryIcons[category] ?? 0xe5d3;
    return IconData(iconCode, fontFamily: 'MaterialIcons');
  }
}
