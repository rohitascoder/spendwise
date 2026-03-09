import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spendwise/features/budgets/add_budget_sheet.dart';
import 'package:spendwise/features/budgets/budget_detail_screen.dart';
import 'package:spendwise/features/budgets/budgets_providers.dart';
import 'package:spendwise/features/transactions/transactions_providers.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periodSelector = ref.watch(budgetPeriodSelectorProvider);
    final budgetsAsync = ref.watch(budgetsWithSpentProvider);
    final totalBudgeted = ref.watch(totalBudgetedProvider);
    final totalSpent = ref.watch(totalSpentProvider);
    final currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Period Selector
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildPeriodChip(
                  context,
                  ref,
                  'This Week',
                  BudgetPeriod.weekly,
                  periodSelector.period == BudgetPeriod.weekly,
                ),
                const SizedBox(width: 8),
                _buildPeriodChip(
                  context,
                  ref,
                  'This Month',
                  BudgetPeriod.monthly,
                  periodSelector.period == BudgetPeriod.monthly,
                ),
                const SizedBox(width: 8),
                _buildPeriodChip(
                  context,
                  ref,
                  'Custom',
                  BudgetPeriod.custom,
                  periodSelector.period == BudgetPeriod.custom,
                ),
              ],
            ),
          ),

          // Custom date picker
          if (periodSelector.period == BudgetPeriod.custom)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: InkWell(
                onTap: () => _selectCustomDateRange(context, ref),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.calendar_today, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '${DateFormat('dd MMM').format(periodSelector.startDate)} - ${DateFormat('dd MMM yyyy').format(periodSelector.endDate)}',
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Summary bar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).primaryColor,
                  Theme.of(context).primaryColor.withValues(alpha: 0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Budgeted',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          currencyFormat.format(totalBudgeted),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Total Spent',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          currencyFormat.format(totalSpent),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: totalBudgeted > 0 
                        ? (totalSpent / totalBudgeted).clamp(0.0, 1.0)
                        : 0,
                    backgroundColor: Colors.white.withValues(alpha: 0.3),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _getProgressColor(totalBudgeted > 0 ? (totalSpent / totalBudgeted) * 100 : 0),
                    ),
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${(totalBudgeted > 0 ? (totalSpent / totalBudgeted) * 100 : 0).toStringAsFixed(0)}% used',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      totalSpent > totalBudgeted
                          ? 'Over by ${currencyFormat.format(totalSpent - totalBudgeted)}'
                          : '${currencyFormat.format(totalBudgeted - totalSpent)} remaining',
                      style: TextStyle(
                        color: totalSpent > totalBudgeted ? Colors.red.shade200 : Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Budget list
          Expanded(
            child: budgetsAsync.when(
              data: (budgets) {
                if (budgets.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No budgets yet',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to create your first budget',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: budgets.length,
                  itemBuilder: (context, index) {
                    final budgetWithSpent = budgets[index];
                    return _buildBudgetCard(
                      context,
                      ref,
                      budgetWithSpent,
                      currencyFormat,
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text('Error: $error'),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddBudgetSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildPeriodChip(
    BuildContext context,
    WidgetRef ref,
    String label,
    BudgetPeriod period,
    bool isSelected,
  ) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          switch (period) {
            case BudgetPeriod.weekly:
              ref.read(budgetPeriodSelectorProvider.notifier).state =
                  BudgetPeriodSelector.thisWeek();
              break;
            case BudgetPeriod.monthly:
              ref.read(budgetPeriodSelectorProvider.notifier).state =
                  BudgetPeriodSelector.thisMonth();
              break;
            case BudgetPeriod.custom:
              // Keep current custom dates
              break;
            case BudgetPeriod.yearly:
              // Not implemented in UI yet
              break;
          }
        }
      },
      selectedColor: Theme.of(context).primaryColor.withValues(alpha: 0.2),
      checkmarkColor: Theme.of(context).primaryColor,
    );
  }

  Future<void> _selectCustomDateRange(BuildContext context, WidgetRef ref) async {
    final current = ref.read(budgetPeriodSelectorProvider);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(
        start: current.startDate,
        end: current.endDate,
      ),
    );

    if (picked != null) {
      ref.read(budgetPeriodSelectorProvider.notifier).state =
          BudgetPeriodSelector.custom(picked.start, picked.end);
    }
  }

  Widget _buildBudgetCard(
    BuildContext context,
    WidgetRef ref,
    BudgetWithSpent budgetWithSpent,
    NumberFormat currencyFormat,
  ) {
    final budget = budgetWithSpent.budget;
    final percentUsed = budgetWithSpent.percentUsed;
    final isOverBudget = budgetWithSpent.isOverBudget;
    final color = Color(budget.color);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BudgetDetailScreen(budgetId: budget.id),
          ),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Category icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      IconData(
                        categoryIcons[budget.category] ?? 0xe5d3,
                        fontFamily: 'MaterialIcons',
                      ),
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Category name and period
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          budget.category,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          _getPeriodLabel(budget.period),
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Remaining amount
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isOverBudget
                            ? 'OVER'
                            : '₹${budgetWithSpent.remaining.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: isOverBudget ? Colors.red : Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if (!isOverBudget)
                        Text(
                          'remaining',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (percentUsed / 100).clamp(0.0, 1.0),
                  backgroundColor: Colors.grey.shade200,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _getProgressColor(percentUsed),
                  ),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              // Spent vs budgeted
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${currencyFormat.format(budgetWithSpent.calculatedSpent)} spent',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'of ${currencyFormat.format(budget.amount)}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 13,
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

  String _getPeriodLabel(String period) {
    switch (period) {
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      case 'yearly':
        return 'Yearly';
      case 'custom':
        return 'Custom';
      default:
        return period;
    }
  }

  Color _getProgressColor(double percent) {
    if (percent >= 100) {
      return Colors.red;
    } else if (percent >= 80) {
      return Colors.orange;
    } else {
      return Colors.green;
    }
  }

  void _showAddBudgetSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const AddBudgetSheet(),
    );
  }
}
