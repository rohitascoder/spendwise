import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/database/database.dart';

// Backup settings keys
class BackupKeys {
  static const autoBackupEnabled = 'auto_backup_enabled';
  static const lastBackupDate = 'last_backup_date';
  static const lastBackupSize = 'last_backup_size';
}

// Auto backup enabled provider
final autoBackupEnabledProvider = StateNotifierProvider<AutoBackupNotifier, bool>((ref) {
  return AutoBackupNotifier(ref);
});

class AutoBackupNotifier extends StateNotifier<bool> {
  final Ref ref;
  
  AutoBackupNotifier(this.ref) : super(false) {
    _loadAutoBackupState();
  }

  Future<void> _loadAutoBackupState() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(BackupKeys.autoBackupEnabled) ?? false;
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(BackupKeys.autoBackupEnabled, enabled);
  }
}

// Last backup date provider
final lastBackupDateProvider = FutureProvider<DateTime?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final timestamp = prefs.getInt(BackupKeys.lastBackupDate);
  if (timestamp == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(timestamp);
});

// Last backup size provider (in bytes)
final lastBackupSizeProvider = FutureProvider<int>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getInt(BackupKeys.lastBackupSize) ?? 0;
});

// Database provider
final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

// Backup data class
class BackupData {
  final List<Account> accounts;
  final List<Transaction> transactions;
  final List<Budget> budgets;
  final List<Reminder> reminders;
  final List<Loan> loans;
  final List<Investment> investments;
  final DateTime timestamp;
  final String version;

  BackupData({
    required this.accounts,
    required this.transactions,
    required this.budgets,
    required this.reminders,
    required this.loans,
    required this.investments,
    required this.timestamp,
    this.version = '1.0.0',
  });

  Map<String, dynamic> toJson() => {
    'version': version,
    'timestamp': timestamp.toIso8601String(),
    'accounts': accounts.map((a) => {
      'id': a.id,
      'name': a.name,
      'type': a.type,
      'balance': a.balance,
      'currency': a.currency,
      'cardLastFour': a.cardLastFour,
      'creditLimit': a.creditLimit,
      'dueDate': a.dueDate,
      'color': a.color,
      'icon': a.icon,
      'createdAt': a.createdAt,
    }).toList(),
    'transactions': transactions.map((t) => {
      'id': t.id,
      'accountId': t.accountId,
      'amount': t.amount,
      'type': t.type,
      'category': t.category,
      'subcategory': t.subcategory,
      'payee': t.payee,
      'note': t.note,
      'date': t.date,
      'source': t.source,
      'smsHash': t.smsHash,
      'receiptPhoto': t.receiptPhoto,
      'isBookmarked': t.isBookmarked,
      'tags': t.tags,
      'linkedTransactionId': t.linkedTransactionId,
    }).toList(),
    'budgets': budgets.map((b) => {
      'id': b.id,
      'category': b.category,
      'amount': b.amount,
      'spent': b.spent,
      'period': b.period,
      'startDate': b.startDate,
      'endDate': b.endDate,
      'carryover': b.carryover,
      'color': b.color,
    }).toList(),
    'reminders': reminders.map((r) => {
      'id': r.id,
      'title': r.title,
      'amount': r.amount,
      'dueDate': r.dueDate,
      'repeatType': r.repeatType,
      'accountId': r.accountId,
      'isPaid': r.isPaid,
      'notifyDaysBefore': r.notifyDaysBefore,
    }).toList(),
    'loans': loans.map((l) => {
      'id': l.id,
      'name': l.name,
      'type': l.type,
      'principal': l.principal,
      'interestRate': l.interestRate,
      'tenureMonths': l.tenureMonths,
      'emiAmount': l.emiAmount,
      'startDate': l.startDate,
      'nextDueDate': l.nextDueDate,
      'paidAmount': l.paidAmount,
      'accountId': l.accountId,
    }).toList(),
    'investments': investments.map((i) => {
      'id': i.id,
      'type': i.type,
      'name': i.name,
      'amount': i.amount,
      'interestRate': i.interestRate,
      'startDate': i.startDate,
      'maturityDate': i.maturityDate,
      'currentValue': i.currentValue,
      'notes': i.notes,
    }).toList(),
  };

  factory BackupData.fromJson(Map<String, dynamic> json) {
    return BackupData(
      accounts: (json['accounts'] as List).map((a) => Account(
        id: a['id'],
        name: a['name'],
        type: a['type'],
        balance: a['balance'],
        currency: a['currency'] ?? 'INR',
        cardLastFour: a['cardLastFour'],
        creditLimit: a['creditLimit'],
        dueDate: a['dueDate'],
        color: a['color'],
        icon: a['icon'],
        createdAt: a['createdAt'],
      )).toList(),
      transactions: (json['transactions'] as List).map((t) => Transaction(
        id: t['id'],
        accountId: t['accountId'],
        amount: t['amount'],
        type: t['type'],
        category: t['category'],
        subcategory: t['subcategory'],
        payee: t['payee'],
        note: t['note'],
        date: t['date'],
        source: t['source'],
        smsHash: t['smsHash'],
        receiptPhoto: t['receiptPhoto'],
        isBookmarked: t['isBookmarked'] ?? 0,
        tags: t['tags'],
        linkedTransactionId: t['linkedTransactionId'],
      )).toList(),
      budgets: (json['budgets'] as List).map((b) => Budget(
        id: b['id'],
        category: b['category'],
        amount: b['amount'],
        spent: b['spent'] ?? 0,
        period: b['period'],
        startDate: b['startDate'],
        endDate: b['endDate'],
        carryover: b['carryover'] ?? 0,
        color: b['color'],
      )).toList(),
      reminders: (json['reminders'] as List).map((r) => Reminder(
        id: r['id'],
        title: r['title'],
        amount: r['amount'],
        dueDate: r['dueDate'],
        repeatType: r['repeatType'],
        accountId: r['accountId'],
        isPaid: r['isPaid'] ?? 0,
        notifyDaysBefore: r['notifyDaysBefore'] ?? 3,
      )).toList(),
      loans: (json['loans'] as List).map((l) => Loan(
        id: l['id'],
        name: l['name'],
        type: l['type'],
        principal: l['principal'],
        interestRate: l['interestRate'],
        tenureMonths: l['tenureMonths'],
        emiAmount: l['emiAmount'],
        startDate: l['startDate'],
        nextDueDate: l['nextDueDate'],
        paidAmount: l['paidAmount'] ?? 0,
        accountId: l['accountId'],
      )).toList(),
      investments: (json['investments'] as List).map((i) => Investment(
        id: i['id'],
        type: i['type'],
        name: i['name'],
        amount: i['amount'],
        interestRate: i['interestRate'],
        startDate: i['startDate'],
        maturityDate: i['maturityDate'],
        currentValue: i['currentValue'],
        notes: i['notes'],
      )).toList(),
      timestamp: DateTime.parse(json['timestamp']),
      version: json['version'] ?? '1.0.0',
    );
  }
}

// Get all data for backup
final getBackupDataProvider = FutureProvider<BackupData>((ref) async {
  final db = ref.watch(databaseProvider);
  
  final accounts = await db.accountsDao.getAllAccounts();
  final transactions = await db.transactionsDao.getAllTransactions();
  final budgets = await db.budgetsDao.getAllBudgets();
  final reminders = await db.remindersDao.getAllReminders();
  final loans = await db.loansDao.getAllLoans();
  final investments = await db.investmentsDao.getAllInvestments();
  
  return BackupData(
    accounts: accounts,
    transactions: transactions,
    budgets: budgets,
    reminders: reminders,
    loans: loans,
    investments: investments,
    timestamp: DateTime.now(),
  );
});

// Create backup to JSON file
final createBackupProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final backupData = await ref.read(getBackupDataProvider.future);
    final jsonString = jsonEncode(backupData.toJson());
    
    // Get Downloads directory
    final directory = await getExternalStorageDirectory();
    final downloadsPath = directory?.path.replaceFirst('/Android/data/com.spendwise/files', '/Download') ?? '';
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'spendwise_backup_$timestamp.json';
    final file = File('$downloadsPath/$fileName');
    
    await file.writeAsString(jsonString);
    
    // Save backup info
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(BackupKeys.lastBackupDate, DateTime.now().millisecondsSinceEpoch);
    await prefs.setInt(BackupKeys.lastBackupSize, jsonString.length);
    
    return file.path;
  };
});

// Restore from backup
final restoreBackupProvider = Provider<Future<void> Function(String)>((ref) {
  return (String filePath) async {
    final file = File(filePath);
    final jsonString = await file.readAsString();
    final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
    final backupData = BackupData.fromJson(jsonData);
    
    final db = ref.read(databaseProvider);
    
    // Clear existing data using DAOs
    await db.accountsDao.deleteAllAccounts();
    await db.transactionsDao.deleteAllTransactions();
    await db.budgetsDao.deleteAllBudgets();
    await db.remindersDao.deleteAllReminders();
    await db.loansDao.deleteAllLoans();
    await db.investmentsDao.deleteAllInvestments();
    
    // Insert accounts (skip duplicates by ID)
    for (final account in backupData.accounts) {
      final existing = await db.accountsDao.getAccountById(account.id);
      if (existing == null) {
        await db.accountsDao.insertAccount(account);
      }
    }
    
    // Insert transactions (skip duplicates by ID)
    for (final transaction in backupData.transactions) {
      final existing = await db.transactionsDao.getTransactionById(transaction.id);
      if (existing == null) {
        await db.transactionsDao.insertTransaction(transaction);
      }
    }
    
    // Insert budgets (skip duplicates by ID)
    for (final budget in backupData.budgets) {
      final existing = await db.budgetsDao.getBudgetById(budget.id);
      if (existing == null) {
        await db.budgetsDao.insertBudget(budget);
      }
    }
    
    // Insert reminders (skip duplicates by ID)
    for (final reminder in backupData.reminders) {
      final existing = await db.remindersDao.getReminderById(reminder.id);
      if (existing == null) {
        await db.remindersDao.insertReminder(reminder);
      }
    }
    
    // Insert loans (skip duplicates by ID)
    for (final loan in backupData.loans) {
      final existing = await db.loansDao.getLoanById(loan.id);
      if (existing == null) {
        await db.loansDao.insertLoan(loan);
      }
    }
    
    // Insert investments (skip duplicates by ID)
    for (final investment in backupData.investments) {
      final existing = await db.investmentsDao.getInvestmentById(investment.id);
      if (existing == null) {
        await db.investmentsDao.insertInvestment(investment);
      }
    }
  };
});

// Export transactions as CSV
final exportTransactionsCsvProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final db = ref.watch(databaseProvider);
    final transactions = await db.transactionsDao.getAllTransactions();
    
    final List<List<dynamic>> rows = [
      ['ID', 'Account ID', 'Amount', 'Type', 'Category', 'Subcategory', 'Payee', 'Note', 'Date', 'Source', 'Tags'],
    ];
    
    for (final t in transactions) {
      rows.add([
        t.id,
        t.accountId,
        t.amount,
        t.type,
        t.category,
        t.subcategory ?? '',
        t.payee,
        t.note ?? '',
        DateTime.fromMillisecondsSinceEpoch(t.date).toIso8601String(),
        t.source,
        t.tags ?? '',
      ]);
    }
    
    final csv = const ListToCsvConverter().convert(rows);
    
    final directory = await getExternalStorageDirectory();
    final downloadsPath = directory?.path.replaceFirst('/Android/data/com.spendwise/files', '/Download') ?? '';
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'spendwise_transactions_$timestamp.csv';
    final file = File('$downloadsPath/$fileName');
    
    await file.writeAsString(csv);
    
    return file.path;
  };
});

// Export accounts as CSV
final exportAccountsCsvProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final db = ref.watch(databaseProvider);
    final accounts = await db.accountsDao.getAllAccounts();
    
    final List<List<dynamic>> rows = [
      ['ID', 'Name', 'Type', 'Balance', 'Currency', 'Card Last Four', 'Credit Limit', 'Due Date', 'Color', 'Icon', 'Created At'],
    ];
    
    for (final a in accounts) {
      rows.add([
        a.id,
        a.name,
        a.type,
        a.balance,
        a.currency,
        a.cardLastFour ?? '',
        a.creditLimit ?? '',
        a.dueDate ?? '',
        a.color,
        a.icon,
        DateTime.fromMillisecondsSinceEpoch(a.createdAt).toIso8601String(),
      ]);
    }
    
    final csv = const ListToCsvConverter().convert(rows);
    
    final directory = await getExternalStorageDirectory();
    final downloadsPath = directory?.path.replaceFirst('/Android/data/com.spendwise/files', '/Download') ?? '';
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'spendwise_accounts_$timestamp.csv';
    final file = File('$downloadsPath/$fileName');
    
    await file.writeAsString(csv);
    
    return file.path;
  };
});

// Export budgets as CSV
final exportBudgetsCsvProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final db = ref.watch(databaseProvider);
    final budgets = await db.budgetsDao.getAllBudgets();
    
    final List<List<dynamic>> rows = [
      ['ID', 'Category', 'Amount', 'Spent', 'Period', 'Start Date', 'End Date', 'Carryover', 'Color'],
    ];
    
    for (final b in budgets) {
      rows.add([
        b.id,
        b.category,
        b.amount,
        b.spent,
        b.period,
        DateTime.fromMillisecondsSinceEpoch(b.startDate).toIso8601String(),
        DateTime.fromMillisecondsSinceEpoch(b.endDate).toIso8601String(),
        b.carryover,
        b.color,
      ]);
    }
    
    final csv = const ListToCsvConverter().convert(rows);
    
    final directory = await getExternalStorageDirectory();
    final downloadsPath = directory?.path.replaceFirst('/Android/data/com.spendwise/files', '/Download') ?? '';
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'spendwise_budgets_$timestamp.csv';
    final file = File('$downloadsPath/$fileName');
    
    await file.writeAsString(csv);
    
    return file.path;
  };
});

// Export current month report as PDF
final exportPdfReportProvider = Provider<Future<String> Function()>((ref) {
  return () async {
    final db = ref.watch(databaseProvider);
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    
    final transactions = await db.transactionsDao.getTransactionsByDateRange(
      startOfMonth,
      endOfMonth,
    );
    
    final accounts = await db.accountsDao.getAllAccounts();
    final budgets = await db.budgetsDao.getAllBudgets();
    
    double totalIncome = 0;
    double totalExpense = 0;
    final categorySpending = <String, double>{};
    
    for (final t in transactions) {
      if (t.type == 'credit') {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
        categorySpending[t.category] = (categorySpending[t.category] ?? 0) + t.amount;
      }
    }
    
    final pdf = pw.Document();
    
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Spendwise Monthly Report',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Period: ${DateFormat('MMMM yyyy').format(now)}',
            style: const pw.TextStyle(fontSize: 14),
          ),
          pw.SizedBox(height: 20),
          
          // Summary
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(),
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Summary',
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 10),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total Income:'),
                    pw.Text('₹${totalIncome.toStringAsFixed(2)}'),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total Expense:'),
                    pw.Text('₹${totalExpense.toStringAsFixed(2)}'),
                  ],
                ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Balance:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                    pw.Text(
                      '₹${(totalIncome - totalExpense).toStringAsFixed(2)}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          
          // Category breakdown
          pw.Text(
            'Spending by Category',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Table.fromTextArray(
            headers: ['Category', 'Amount'],
            data: categorySpending.entries.map((e) => [e.key, '₹${e.value.toStringAsFixed(2)}']).toList(),
          ),
          pw.SizedBox(height: 20),
          
          // Accounts
          pw.Text(
            'Accounts',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),
          pw.Table.fromTextArray(
            headers: ['Name', 'Type', 'Balance'],
            data: accounts.map((a) => [a.name, a.type, '₹${a.balance.toStringAsFixed(2)}']).toList(),
          ),
        ],
      ),
    );
    
    final directory = await getExternalStorageDirectory();
    final downloadsPath = directory?.path.replaceFirst('/Android/data/com.spendwise/files', '/Download') ?? '';
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = 'spendwise_report_$timestamp.pdf';
    final file = File('$downloadsPath/$fileName');
    
    await file.writeAsBytes(await pdf.save());
    
    return file.path;
  };
});

// Pick backup file
final pickBackupFileProvider = Provider<Future<String?> Function()>((ref) {
  return () async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    
    if (result == null || result.files.isEmpty) return null;
    return result.files.single.path;
  };
});
