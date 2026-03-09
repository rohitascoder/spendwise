import 'dart:io';
import 'package:csv/csv.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spendwise/core/database/database.dart';
import 'package:spendwise/features/reports/reports_providers.dart';
import 'package:spendwise/shared/theme/app_theme.dart';

// Currency formatter
final _currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 2);

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showExportOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('Export as PDF'),
              onTap: () {
                Navigator.pop(context);
                _exportAsPdf();
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart),
              title: const Text('Export as CSV'),
              onTap: () {
                Navigator.pop(context);
                _exportAsCsv();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportAsPdf() async {
    try {
      final pdf = pw.Document();
      final transactions =
          ref.read(reportTransactionsProvider).valueOrNull ?? [];
      final income = ref.read(reportTotalIncomeProvider).valueOrNull ?? 0.0;
      final expense = ref.read(reportTotalExpenseProvider).valueOrNull ?? 0.0;
      final netSavings = ref.read(reportNetSavingsProvider);
      final savingsRate = ref.read(reportSavingsRateProvider);
      final spendingByCategory =
          ref.read(reportSpendingByCategoryProvider).valueOrNull ?? {};
      final period = ref.read(selectedReportPeriodProvider);
      final dateRange = ref.read(reportDateRangeProvider);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                'SpendWise Financial Report',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Period: ${DateFormat.yMMMd().format(dateRange['startDate']!)} - ${DateFormat.yMMMd().format(dateRange['endDate']!)}',
              style: const pw.TextStyle(fontSize: 14),
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Summary',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headers: ['Metric', 'Amount'],
              data: [
                ['Total Income', _currencyFormat.format(income)],
                ['Total Expenses', _currencyFormat.format(expense)],
                ['Net Savings', _currencyFormat.format(netSavings)],
                ['Savings Rate', '${savingsRate.toStringAsFixed(1)}%'],
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Spending by Category',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headers: ['Category', 'Amount', '% of Total'],
              data: spendingByCategory.entries.map((e) {
                final total =
                    spendingByCategory.values.fold(0.0, (a, b) => a + b);
                final percent = total > 0 ? (e.value / total * 100) : 0.0;
                return [
                  e.key,
                  _currencyFormat.format(e.value),
                  '${percent.toStringAsFixed(1)}%'
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Transactions (${transactions.length})',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headers: ['Date', 'Category', 'Type', 'Amount'],
              data: transactions.take(50).map((t) {
                return [
                  DateFormat.yMd()
                      .format(DateTime.fromMillisecondsSinceEpoch(t.date)),
                  t.category,
                  t.type,
                  _currencyFormat.format(t.amount),
                ];
              }).toList(),
            ),
          ],
        ),
      );

      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'spendwise_report_${period.name}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting PDF: $e')),
        );
      }
    }
  }

  Future<void> _exportAsCsv() async {
    try {
      final transactions =
          ref.read(reportTransactionsProvider).valueOrNull ?? [];
      final spendingByCategory =
          ref.read(reportSpendingByCategoryProvider).valueOrNull ?? {};

      // Create CSV content
      List<List<dynamic>> rows = [];

      // Summary section
      final income = ref.read(reportTotalIncomeProvider).valueOrNull ?? 0.0;
      final expense = ref.read(reportTotalExpenseProvider).valueOrNull ?? 0.0;
      final netSavings = ref.read(reportNetSavingsProvider);
      final savingsRate = ref.read(reportSavingsRateProvider);

      rows.add(['SpendWise Financial Report']);
      rows.add([]);
      rows.add(['Summary']);
      rows.add(['Total Income', income]);
      rows.add(['Total Expenses', expense]);
      rows.add(['Net Savings', netSavings]);
      rows.add(['Savings Rate (%)', savingsRate]);
      rows.add([]);

      // Spending by category
      rows.add(['Spending by Category']);
      rows.add(['Category', 'Amount', '% of Total']);
      final totalSpending =
          spendingByCategory.values.fold(0.0, (a, b) => a + b);
      spendingByCategory.forEach((category, amount) {
        final percent = totalSpending > 0 ? (amount / totalSpending * 100) : 0.0;
        rows.add([category, amount, '${percent.toStringAsFixed(1)}%']);
      });
      rows.add([]);

      // Transactions
      rows.add(['Transactions']);
      rows.add(['Date', 'Category', 'Type', 'Amount', 'Payee', 'Note']);
      for (final t in transactions) {
        rows.add([
          DateFormat.yMd().format(DateTime.fromMillisecondsSinceEpoch(t.date)),
          t.category,
          t.type,
          t.amount,
          t.payee,
          t.note ?? '',
        ]);
      }

      final csv = const ListToCsvConverter().convert(rows);
      final directory = await getApplicationDocumentsDirectory();
      final file = File(
          '${directory.path}/spendwise_report_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csv);

      await Share.shareXFiles([XFile(file.path)], text: 'SpendWise Report');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting CSV: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _showExportOptions,
            tooltip: 'Export Report',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'By Category'),
            Tab(text: 'By Account'),
            Tab(text: 'Calendar'),
            Tab(text: 'Trends'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          OverviewTab(),
          ByCategoryTab(),
          ByAccountTab(),
          CalendarTab(),
          TrendsTab(),
        ],
      ),
    );
  }
}

// ============== OVERVIEW TAB ==============
class OverviewTab extends ConsumerStatefulWidget {
  const OverviewTab({super.key});

  @override
  ConsumerState<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<OverviewTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final period = ref.watch(selectedReportPeriodProvider);
    final income = ref.watch(reportTotalIncomeProvider).valueOrNull ?? 0.0;
    final expense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0.0;
    final netSavings = ref.watch(reportNetSavingsProvider);
    final savingsRate = ref.watch(reportSavingsRateProvider);
    final avgDailySpend = ref.watch(reportAvgDailySpendProvider);
    final biggestExpense = ref.watch(reportBiggestExpenseProvider);
    final dateRange = ref.watch(reportDateRangeProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Period Selector
          _PeriodSelector(
            selectedPeriod: period,
            onChanged: (p) =>
                ref.read(selectedReportPeriodProvider.notifier).state = p,
          ),
          const SizedBox(height: 24),

          // Period label
          Text(
            '${DateFormat.MMMd().format(dateRange['startDate']!)} - ${DateFormat.MMMd().format(dateRange['endDate']!)}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
          ),
          const SizedBox(height: 16),

          // Income vs Expense Bar Chart
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return _IncomeExpenseChart(
                income: income,
                expense: expense,
                animation: _animation,
              );
            },
          ),
          const SizedBox(height: 24),

          // Net Savings
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return _NetSavingsCard(
                netSavings: netSavings,
                animation: _animation,
              );
            },
          ),
          const SizedBox(height: 24),

          // Key Stats
          Text(
            'Key Statistics',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.trending_down,
                  title: 'Avg Daily Spend',
                  value: _currencyFormat.format(avgDailySpend),
                  color: AppColors.error,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  icon: Icons.warning_amber,
                  title: 'Biggest Expense',
                  value: biggestExpense,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatCard(
            icon: Icons.savings,
            title: 'Savings Rate',
            value: '${savingsRate.toStringAsFixed(1)}%',
            color: netSavings >= 0 ? AppColors.secondary : AppColors.error,
            fullWidth: true,
          ),
        ],
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final ReportPeriod selectedPeriod;
  final ValueChanged<ReportPeriod> onChanged;

  const _PeriodSelector({
    required this.selectedPeriod,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ReportPeriod>(
      segments: const [
        ButtonSegment(value: ReportPeriod.week, label: Text('Week')),
        ButtonSegment(value: ReportPeriod.month, label: Text('Month')),
        ButtonSegment(value: ReportPeriod.year, label: Text('Year')),
      ],
      selected: {selectedPeriod},
      onSelectionChanged: (set) => onChanged(set.first),
    );
  }
}

class _IncomeExpenseChart extends StatelessWidget {
  final double income;
  final double expense;
  final Animation<double> animation;

  const _IncomeExpenseChart({
    required this.income,
    required this.expense,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final maxY = [income, expense].reduce((a, b) => a > b ? a : b) * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Income vs Expenses',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY > 0 ? maxY : 100,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          switch (value.toInt()) {
                            case 0:
                              return const Text('Income');
                            case 1:
                              return const Text('Expenses');
                            default:
                              return const Text('');
                          }
                        },
                        reservedSize: 30,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 50,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            '₹${(value / 1000).toStringAsFixed(0)}k',
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY > 0 ? maxY / 4 : 25,
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: income * animation.value,
                          color: AppColors.secondary,
                          width: 40,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6)),
                        ),
                      ],
                    ),
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: expense * animation.value,
                          color: AppColors.error,
                          width: 40,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _LegendItem(
                  color: AppColors.secondary,
                  label: 'Income',
                  value: _currencyFormat.format(income),
                ),
                _LegendItem(
                  color: AppColors.error,
                  label: 'Expenses',
                  value: _currencyFormat.format(expense),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NetSavingsCard extends StatelessWidget {
  final double netSavings;
  final Animation<double> animation;

  const _NetSavingsCard({
    required this.netSavings,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = netSavings >= 0;

    return Card(
      color: isPositive
          ? AppColors.secondary.withOpacity(0.1)
          : AppColors.error.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              isPositive ? Icons.trending_up : Icons.trending_down,
              color: isPositive ? AppColors.secondary : AppColors.error,
              size: 32,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Net Savings',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    _currencyFormat.format(netSavings * animation.value),
                    style:
                        Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color:
                                  isPositive ? AppColors.secondary : AppColors.error,
                              fontWeight: FontWeight.bold,
                            ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final bool fullWidth;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withOpacity(0.6),
                        ),
                  ),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

// ============== BY CATEGORY TAB ==============
class ByCategoryTab extends ConsumerStatefulWidget {
  const ByCategoryTab({super.key});

  @override
  ConsumerState<ByCategoryTab> createState() => _ByCategoryTabState();
}

class _ByCategoryTabState extends ConsumerState<ByCategoryTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _showCategoryTransactions(String category) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return _CategoryTransactionsSheet(
            category: category,
            scrollController: scrollController,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spendingByCategory =
        ref.watch(reportSpendingByCategoryProvider).valueOrNull ?? {};
    final totalSpending =
        spendingByCategory.values.fold(0.0, (a, b) => a + b);

    // Sort categories by amount
    final sortedCategories = spendingByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Donut Chart
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return _CategoryDonutChart(
                spendingByCategory: spendingByCategory,
                totalSpending: totalSpending,
                animation: _animation,
              );
            },
          ),
          const SizedBox(height: 24),

          // Category List
          ...sortedCategories.map((entry) {
            final percent =
                totalSpending > 0 ? (entry.value / totalSpending * 100) : 0.0;
            return _CategoryListItem(
              category: entry.key,
              amount: entry.value,
              percent: percent,
              onTap: () => _showCategoryTransactions(entry.key),
            );
          }),
        ],
      ),
    );
  }
}

class _CategoryDonutChart extends StatelessWidget {
  final Map<String, double> spendingByCategory;
  final double totalSpending;
  final Animation<double> animation;

  const _CategoryDonutChart({
    required this.spendingByCategory,
    required this.totalSpending,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final sortedEntries = spendingByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final colors = sortedEntries
        .map((e) => CategoryColors.getColor(e.key))
        .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Spending by Category',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 60,
                      sections: sortedEntries.asMap().entries.map((entry) {
                        final index = entry.key;
                        final category = entry.value.key;
                        final amount = entry.value.value;
                        final percent =
                            totalSpending > 0 ? (amount / totalSpending * 100) : 0.0;

                        return PieChartSectionData(
                          value: amount * animation.value,
                          title: percent > 5 ? '${percent.toStringAsFixed(0)}%' : '',
                          color: colors[index],
                          radius: 40,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        _currencyFormat.format(totalSpending * animation.value),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Legend
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: sortedEntries.take(6).map((entry) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: CategoryColors.getColor(entry.key),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      entry.key,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryListItem extends StatelessWidget {
  final String category;
  final double amount;
  final double percent;
  final VoidCallback onTap;

  const _CategoryListItem({
    required this.category,
    required this.amount,
    required this.percent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: CategoryColors.getColor(category).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _getCategoryIcon(category),
            color: CategoryColors.getColor(category),
          ),
        ),
        title: Text(category),
        subtitle: LinearProgressIndicator(
          value: percent / 100,
          backgroundColor:
              CategoryColors.getColor(category).withOpacity(0.1),
          valueColor: AlwaysStoppedAnimation(CategoryColors.getColor(category)),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _currencyFormat.format(amount),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.6),
                  ),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant;
      case 'shopping':
        return Icons.shopping_bag;
      case 'travel':
        return Icons.flight;
      case 'transport':
        return Icons.directions_car;
      case 'entertainment':
        return Icons.movie;
      case 'bills':
        return Icons.receipt_long;
      case 'health':
        return Icons.medical_services;
      case 'education':
        return Icons.school;
      case 'groceries':
        return Icons.local_grocery_store;
      case 'utilities':
        return Icons.electrical_services;
      case 'salary':
        return Icons.work;
      case 'investment':
        return Icons.trending_up;
      case 'business':
        return Icons.business;
      case 'gift':
        return Icons.card_giftcard;
      default:
        return Icons.category;
    }
  }
}

class _CategoryTransactionsSheet extends ConsumerWidget {
  final String category;
  final ScrollController scrollController;

  const _CategoryTransactionsSheet({
    required this.category,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref
        .watch(reportTransactionsByCategoryProvider(category))
        .valueOrNull ?? [];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: CategoryColors.getColor(category).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.category,
                    color: CategoryColors.getColor(category),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  category,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                Text(
                  '${transactions.length} transactions',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withOpacity(0.6),
                      ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: transactions.isEmpty
                ? Center(
                    child: Text(
                      'No transactions in this category',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(0.6),
                          ),
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    itemCount: transactions.length,
                    itemBuilder: (context, index) {
                      final transaction = transactions[index];
                      return ListTile(
                        leading: Icon(
                          transaction.type == 'debit'
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                          color: transaction.type == 'debit'
                              ? AppColors.error
                              : AppColors.secondary,
                        ),
                        title: Text(transaction.payee),
                        subtitle: Text(
                          DateFormat.yMMMd().format(
                            DateTime.fromMillisecondsSinceEpoch(
                                transaction.date),
                          ),
                        ),
                        trailing: Text(
                          _currencyFormat.format(transaction.amount),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: transaction.type == 'debit'
                                        ? AppColors.error
                                        : AppColors.secondary,
                                  ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ============== BY ACCOUNT TAB ==============
class ByAccountTab extends ConsumerStatefulWidget {
  const ByAccountTab({super.key});

  @override
  ConsumerState<ByAccountTab> createState() => _ByAccountTabState();
}

class _ByAccountTabState extends ConsumerState<ByAccountTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accountSpending = ref.watch(reportAccountSpendingProvider);

    if (accountSpending.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No accounts found',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withOpacity(0.6),
                  ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: accountSpending.length,
      itemBuilder: (context, index) {
        final data = accountSpending[index];
        return AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            return _AccountSection(
              account: data.account,
              totalDebits: data.totalDebits,
              totalCredits: data.totalCredits,
              animation: _animation,
              delay: index * 0.1,
            );
          },
        );
      },
    );
  }
}

class _AccountSection extends StatelessWidget {
  final Account account;
  final double totalDebits;
  final double totalCredits;
  final Animation<double> animation;
  final double delay;

  const _AccountSection({
    required this.account,
    required this.totalDebits,
    required this.totalCredits,
    required this.animation,
    required this.delay,
  });

  @override
  Widget build(BuildContext context) {
    final maxAmount = [totalDebits, totalCredits, 1.0].reduce((a, b) => a > b ? a : b);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(account.color).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getAccountIcon(account.type),
                    color: Color(account.color),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        account.type,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withOpacity(0.6),
                            ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Balance',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      _currencyFormat.format(account.balance),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _AccountStat(
                    label: 'Debits',
                    amount: totalDebits,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _AccountStat(
                    label: 'Credits',
                    amount: totalCredits,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Mini Bar Chart
            SizedBox(
              height: 60,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxAmount * 1.2,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          switch (value.toInt()) {
                            case 0:
                              return const Text('Debits', style: TextStyle(fontSize: 10));
                            case 1:
                              return const Text('Credits', style: TextStyle(fontSize: 10));
                            default:
                              return const Text('');
                          }
                        },
                        reservedSize: 20,
                      ),
                    ),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: totalDebits * animation.value,
                          color: AppColors.error,
                          width: 30,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ],
                    ),
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: totalCredits * animation.value,
                          color: AppColors.secondary,
                          width: 30,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getAccountIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance;
      case 'cash':
        return Icons.money;
      case 'credit card':
        return Icons.credit_card;
      case 'investment':
        return Icons.trending_up;
      default:
        return Icons.account_balance_wallet;
    }
  }
}

class _AccountStat extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _AccountStat({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
        ),
        Text(
          _currencyFormat.format(amount),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
        ),
      ],
    );
  }
}

// ============== CALENDAR TAB ==============
class CalendarTab extends ConsumerStatefulWidget {
  const CalendarTab({super.key});

  @override
  ConsumerState<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends ConsumerState<CalendarTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _showDayTransactions(DateTime day) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return _DayTransactionsSheet(
            day: day,
            scrollController: scrollController,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dailySpending = ref.watch(reportDailySpendingProvider);
    final maxDailySpend = ref.watch(reportMaxDailySpendProvider);
    final weeklyTotals = ref.watch(reportWeeklyTotalsProvider);
    final dateRange = ref.watch(reportDateRangeProvider);

    // Get first day of month and number of days
    final firstDay = dateRange['startDate']!;
    final lastDay = dateRange['endDate']!;
    final firstWeekday = firstDay.weekday;
    final daysInMonth = lastDay.day;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Column(
            children: [
              // Calendar Grid
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Weekday headers
                      Row(
                        children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                            .map((day) => Expanded(
                                  child: Center(
                                    child: Text(
                                      day,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 8),
                      // Calendar days
                      ...List.generate(6, (weekIndex) {
                        return Row(
                          children: List.generate(7, (dayIndex) {
                            final dayNumber = weekIndex * 7 + dayIndex - (firstWeekday - 2);
                            if (dayNumber < 1 || dayNumber > daysInMonth) {
                              return const Expanded(child: SizedBox(height: 44));
                            }
                            
                            final dayDate = DateTime(
                              firstDay.year,
                              firstDay.month,
                              dayNumber,
                            );
                            final dayData = dailySpending.length > dayNumber - 1
                                ? dailySpending[dayNumber - 1]
                                : null;
                            final amount = dayData?.amount ?? 0;
                            
                            return Expanded(
                              child: GestureDetector(
                                onTap: () => _showDayTransactions(dayDate),
                                child: AnimatedContainer(
                                  duration: Duration(milliseconds: 300 + (weekIndex * 50)),
                                  height: 44,
                                  margin: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: _getIntensityColor(
                                      amount,
                                      maxDailySpend,
                                    ).withOpacity(_animation.value),
                                    borderRadius: BorderRadius.circular(8),
                                    border: dayDate.day == DateTime.now().day &&
                                            dayDate.month == DateTime.now().month &&
                                            dayDate.year == DateTime.now().year
                                        ? Border.all(
                                            color: AppColors.primary,
                                            width: 2,
                                          )
                                        : null,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$dayNumber',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: amount > maxDailySpend * 0.5
                                            ? Colors.white
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                      const SizedBox(height: 16),
                      // Intensity legend
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Low'),
                          const SizedBox(width: 8),
                          Container(
                            width: 100,
                            height: 12,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.green.shade100,
                                  Colors.green.shade400,
                                  Colors.green.shade800,
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('High'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Weekly totals
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly Totals',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      ...weeklyTotals.asMap().entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Text(
                                'Week ${entry.key + 1}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const Spacer(),
                              Text(
                                _currencyFormat.format(entry.value * _animation.value),
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Color _getIntensityColor(double amount, double maxSpend) {
    if (maxSpend == 0 || amount == 0) return Colors.grey.shade100;
    final intensity = (amount / maxSpend).clamp(0.0, 1.0);
    
    if (intensity < 0.25) return Colors.green.shade100;
    if (intensity < 0.5) return Colors.green.shade300;
    if (intensity < 0.75) return Colors.green.shade500;
    return Colors.green.shade800;
  }
}

class _DayTransactionsSheet extends ConsumerWidget {
  final DateTime day;
  final ScrollController scrollController;

  const _DayTransactionsSheet({
    required this.day,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(reportTransactionsByDayProvider(day)).valueOrNull ?? [];
    final totalDebit = transactions
        .where((t) => t.type == 'debit')
        .fold(0.0, (sum, t) => sum + t.amount);
    final totalCredit = transactions
        .where((t) => t.type == 'credit')
        .fold(0.0, (sum, t) => sum + t.amount);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  DateFormat.yMMMEd().format(day),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Debit: ${_currencyFormat.format(totalDebit)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                    ),
                    Text(
                      'Credit: ${_currencyFormat.format(totalCredit)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.secondary,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: transactions.isEmpty
                ? Center(
                    child: Text(
                      'No transactions on this day',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(0.6),
                          ),
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    itemCount: transactions.length,
                    itemBuilder: (context, index) {
                      final transaction = transactions[index];
                      return ListTile(
                        leading: Icon(
                          transaction.type == 'debit'
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
                          color: transaction.type == 'debit'
                              ? AppColors.error
                              : AppColors.secondary,
                        ),
                        title: Text(transaction.payee),
                        subtitle: Text(transaction.category),
                        trailing: Text(
                          _currencyFormat.format(transaction.amount),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: transaction.type == 'debit'
                                        ? AppColors.error
                                        : AppColors.secondary,
                                  ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ============== TRENDS TAB ==============
class TrendsTab extends ConsumerStatefulWidget {
  const TrendsTab({super.key});

  @override
  ConsumerState<TrendsTab> createState() => _TrendsTabState();
}

class _TrendsTabState extends ConsumerState<TrendsTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trendsAsync = ref.watch(reportMonthlyTrendsProvider);
    final expenseChange = ref.watch(reportExpenseChangeProvider);
    final topCategoryInsight = ref.watch(reportTopCategoryInsightProvider);
    final currentExpense = ref.watch(reportTotalExpenseProvider).valueOrNull ?? 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 6-month Line Chart
          trendsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (trends) => AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return _TrendsLineChart(
                  trends: trends,
                  animation: _animation,
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Month-over-month comparison table
          Text(
            'Month-over-Month Comparison',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          trendsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const SizedBox.shrink(),
            data: (trends) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Month',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Income',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Expense',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Savings',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    ...trends.reversed.take(6).map((trend) {
                      final savings = trend.income - trend.expense;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                DateFormat.MMM().format(trend.month),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _currencyFormat.format(trend.income),
                                style:
                                    Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.secondary,
                                        ),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _currencyFormat.format(trend.expense),
                                style:
                                    Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: AppColors.error,
                                        ),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                _currencyFormat.format(savings),
                                style:
                                    Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: savings >= 0
                                              ? AppColors.secondary
                                              : AppColors.error,
                                          fontWeight: FontWeight.bold,
                                        ),
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Insight Card
          Text(
            'Insights',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return _InsightCard(
                expenseChange: expenseChange,
                currentExpense: currentExpense * _animation.value,
                topCategory: topCategoryInsight?.category ?? 'N/A',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TrendsLineChart extends StatelessWidget {
  final List<MonthlyTrend> trends;
  final Animation<double> animation;

  const _TrendsLineChart({
    required this.trends,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    if (trends.isEmpty) {
      return Card(
        child: Container(
          height: 250,
          alignment: Alignment.center,
          child: const Text('No data available'),
        ),
      );
    }

    final maxY = [...trends.map((t) => t.income), ...trends.map((t) => t.expense)]
            .reduce((a, b) => a > b ? a : b) *
        1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '6-Month Trend',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY > 0 ? maxY / 4 : 25,
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < trends.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                DateFormat.MMM().format(trends[index].month),
                                style: const TextStyle(fontSize: 10),
                              ),
                            );
                          }
                          return const Text('');
                        },
                        reservedSize: 30,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 45,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            '₹${(value / 1000).toStringAsFixed(0)}k',
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  minX: 0,
                  maxX: (trends.length - 1).toDouble(),
                  minY: 0,
                  maxY: maxY > 0 ? maxY : 100,
                  lineBarsData: [
                    // Income Line
                    LineChartBarData(
                      spots: trends.asMap().entries.map((entry) {
                        return FlSpot(
                          entry.key.toDouble(),
                          entry.value.income * animation.value,
                        );
                      }).toList(),
                      isCurved: true,
                      color: AppColors.secondary,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.secondary.withOpacity(0.1),
                      ),
                    ),
                    // Expense Line
                    LineChartBarData(
                      spots: trends.asMap().entries.map((entry) {
                        return FlSpot(
                          entry.key.toDouble(),
                          entry.value.expense * animation.value,
                        );
                      }).toList(),
                      isCurved: true,
                      color: AppColors.error,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.error.withOpacity(0.1),
                      ),
                    ),
                  ],
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final isIncome = spot.barIndex == 0;
                          return LineTooltipItem(
                            '${isIncome ? "Income" : "Expense"}: ${_currencyFormat.format(spot.y)}',
                            TextStyle(
                              color: isIncome
                                  ? AppColors.secondary
                                  : AppColors.error,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendItem(
                  color: AppColors.secondary,
                  label: 'Income',
                  value: '',
                ),
                const SizedBox(width: 24),
                _LegendItem(
                  color: AppColors.error,
                  label: 'Expenses',
                  value: '',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final double expenseChange;
  final double currentExpense;
  final String topCategory;

  const _InsightCard({
    required this.expenseChange,
    required this.currentExpense,
    required this.topCategory,
  });

  @override
  Widget build(BuildContext context) {
    final isIncrease = expenseChange > 0;
    final changeText = isIncrease
        ? '${expenseChange.abs().toStringAsFixed(1)}% more'
        : '${expenseChange.abs().toStringAsFixed(1)}% less';

    return Card(
      color: isIncrease
          ? AppColors.error.withOpacity(0.1)
          : AppColors.secondary.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              isIncrease ? Icons.trending_up : Icons.trending_down,
              color: isIncrease ? AppColors.error : AppColors.secondary,
              size: 32,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You spent $changeText than last month',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (topCategory != 'N/A')
                    Text(
                      'Top spending: $topCategory',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withOpacity(0.7),
                          ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
