import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

part 'database.g.dart';

// Type aliases for backward compatibility
typedef Account = AccountsTableData;
typedef Transaction = TransactionsTableData;
typedef Budget = BudgetsTableData;
typedef Reminder = RemindersTableData;
typedef Loan = LoansTableData;
typedef Investment = InvestmentsTableData;

// UUID generator
final _uuid = Uuid();

// Accounts Table
class AccountsTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  RealColumn get balance => real()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get cardLastFour => text().nullable()();
  RealColumn get creditLimit => real().nullable()();
  IntColumn get dueDate => integer().nullable()();
  IntColumn get color => integer()();
  TextColumn get icon => text()();
  IntColumn get createdAt => integer()();
}

// Transactions Table
class TransactionsTable extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  RealColumn get amount => real()();
  TextColumn get type => text()();
  TextColumn get category => text()();
  TextColumn get subcategory => text().nullable()();
  TextColumn get payee => text()();
  TextColumn get note => text().nullable()();
  IntColumn get date => integer()();
  TextColumn get source => text()();
  TextColumn get smsHash => text().nullable()();
  TextColumn get receiptPhoto => text().nullable()();
  IntColumn get isBookmarked => integer().withDefault(const Constant(0))();
  TextColumn get tags => text().nullable()();
  TextColumn get linkedTransactionId => text().nullable()();
}

// Budgets Table
class BudgetsTable extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  RealColumn get amount => real()();
  RealColumn get spent => real().withDefault(const Constant(0))();
  TextColumn get period => text()();
  IntColumn get startDate => integer()();
  IntColumn get endDate => integer()();
  IntColumn get carryover => integer().withDefault(const Constant(0))();
  IntColumn get color => integer()();
}

// Reminders Table
class RemindersTable extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  RealColumn get amount => real().nullable()();
  IntColumn get dueDate => integer()();
  TextColumn get repeatType => text()();
  TextColumn get accountId => text().nullable()();
  IntColumn get isPaid => integer().withDefault(const Constant(0))();
  IntColumn get notifyDaysBefore => integer().withDefault(const Constant(3))();
}

// Loans Table
class LoansTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  RealColumn get principal => real()();
  RealColumn get interestRate => real()();
  IntColumn get tenureMonths => integer()();
  RealColumn get emiAmount => real()();
  IntColumn get startDate => integer()();
  IntColumn get nextDueDate => integer()();
  RealColumn get paidAmount => real().withDefault(const Constant(0))();
  TextColumn get accountId => text().nullable()();
}

// Investments Table
class InvestmentsTable extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get name => text()();
  RealColumn get amount => real()();
  RealColumn get interestRate => real().nullable()();
  IntColumn get startDate => integer()();
  IntColumn get maturityDate => integer().nullable()();
  RealColumn get currentValue => real()();
  TextColumn get notes => text().nullable()();
}

@DriftDatabase(
  tables: [
    AccountsTable,
    TransactionsTable,
    BudgetsTable,
    RemindersTable,
    LoansTable,
    InvestmentsTable,
  ],
  daos: [
    AccountsDao,
    TransactionsDao,
    BudgetsDao,
    RemindersDao,
    LoansDao,
    InvestmentsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAllTables();
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'spendwise.db'));
    return NativeDatabase(file);
  });
}

// Data Access Objects (DAOs)

@DriftAccessor(tables: [AccountsTable])
class AccountsDao extends DatabaseAccessor<AppDatabase> with _$AccountsDaoMixin {
  AccountsDao(AppDatabase db) : super(db);

  Future<Account> insertAccount(Account account) async {
    final id = account.id ?? _uuid.v4();
    final newAccount = account.copyWith(id: id);
    await into(accountsTable).insert(newAccount);
    return newAccount;
  }

  Future<List<Account>> getAllAccounts() => select(accountsTable).get();

  Stream<List<Account>> watchAllAccounts() => select(accountsTable).watch();

  Future<Account?> getAccountById(String id) =>
      (select(accountsTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateAccount(Account account) =>
      update(accountsTable).replace(account);

  Future<int> deleteAccount(String id) =>
      (delete(accountsTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllAccounts() => delete(accountsTable).go();

  Future<List<Account>> getAccountsByType(String type) =>
      (select(accountsTable)..where((t) => t.type.equals(type))).get();

  Stream<List<Account>> watchAccountsByType(String type) =>
      (select(accountsTable)..where((t) => t.type.equals(type))).watch();

  Future<int> updateAccountBalance(String id, double newBalance) =>
      (update(accountsTable)..where((t) => t.id.equals(id)))
          .write(AccountsTableCompanion(balance: Value(newBalance)));

  Future<double> getTotalBalance() async {
    final result = await select(accountsTable).get();
    double total = 0.0;
    for (final account in result) {
      total += account.balance;
    }
    return total;
  }

  Stream<double> watchTotalBalance() {
    return select(accountsTable).watch().map(
          (accounts) {
            double total = 0.0;
            for (final account in accounts) {
              total += account.balance;
            }
            return total;
          },
        );
  }
}

@DriftAccessor(tables: [TransactionsTable])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  TransactionsDao(AppDatabase db) : super(db);

  Future<Transaction> insertTransaction(Transaction transaction) async {
    final id = transaction.id ?? _uuid.v4();
    final newTransaction = transaction.copyWith(id: id);
    await into(transactionsTable).insert(newTransaction);
    return newTransaction;
  }

  Future<List<Transaction>> getAllTransactions() => select(transactionsTable).get();

  Stream<List<Transaction>> watchAllTransactions() =>
      (select(transactionsTable)..orderBy([(t) => OrderingTerm.desc(t.date)])).watch();

  Future<Transaction?> getTransactionById(String id) =>
      (select(transactionsTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateTransaction(Transaction transaction) =>
      update(transactionsTable).replace(transaction);

  Future<int> deleteTransaction(String id) =>
      (delete(transactionsTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllTransactions() => delete(transactionsTable).go();

  Future<List<Transaction>> getTransactionsByAccountId(String accountId) =>
      (select(transactionsTable)..where((t) => t.accountId.equals(accountId)))
          .get();

  Stream<List<Transaction>> watchTransactionsByAccountId(String accountId) =>
      (select(transactionsTable)..where((t) => t.accountId.equals(accountId))).watch();

  Future<List<Transaction>> getTransactionsByDateRange(
      DateTime startDate, DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;
    return (select(transactionsTable)
          ..where((t) => t.date.isBetweenValues(startMs, endMs)))
        .get();
  }

  Stream<List<Transaction>> watchTransactionsByDateRange(
      DateTime startDate, DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;
    return (select(transactionsTable)
          ..where((t) => t.date.isBetweenValues(startMs, endMs))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Future<List<Transaction>> getTransactionsByCategory(String category) =>
      (select(transactionsTable)..where((t) => t.category.equals(category))).get();

  Stream<List<Transaction>> watchTransactionsByCategory(String category) =>
      (select(transactionsTable)..where((t) => t.category.equals(category))).watch();

  Future<List<Transaction>> getBookmarkedTransactions() =>
      (select(transactionsTable)..where((t) => t.isBookmarked.equals(1))).get();

  Stream<List<Transaction>> watchBookmarkedTransactions() =>
      (select(transactionsTable)..where((t) => t.isBookmarked.equals(1))).watch();

  Future<double> getSpentAmountByCategory(String category, DateTime startDate,
          DateTime endDate) async {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;
    
    final query = selectOnly(transactionsTable)
      ..addColumns([transactionsTable.amount])
      ..where(transactionsTable.category.equals(category))
      ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
      ..where(transactionsTable.type.equals('debit'));
    
    final result = await query.map((row) => row.read(transactionsTable.amount)!).get();
    double total = 0.0;
    for (final val in result) {
      total += val;
    }
    return total;
  }

  Stream<double> watchSpentAmountByCategory(String category, DateTime startDate,
      DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;

    return (selectOnly(transactionsTable)
          ..addColumns([transactionsTable.amount])
          ..where(transactionsTable.category.equals(category))
          ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
          ..where(transactionsTable.type.equals('debit')))
        .watch()
        .map((rows) {
          double total = 0.0;
          for (final row in rows) {
            total += row.read(transactionsTable.amount) ?? 0;
          }
          return total;
        });
  }

  Future<double> getTotalIncome(DateTime startDate, DateTime endDate) async {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;
    
    final query = selectOnly(transactionsTable)
      ..addColumns([transactionsTable.amount])
      ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
      ..where(transactionsTable.type.equals('credit'));
    
    final result = await query.map((row) => row.read(transactionsTable.amount) ?? 0.0).get();
    double total = 0.0;
    for (final val in result) {
      total += val;
    }
    return total;
  }

  Stream<double> watchTotalIncome(DateTime startDate, DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;

    return (selectOnly(transactionsTable)
          ..addColumns([transactionsTable.amount])
          ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
          ..where(transactionsTable.type.equals('credit')))
        .watch()
        .map((rows) {
          double total = 0.0;
          for (final row in rows) {
            total += row.read(transactionsTable.amount) ?? 0;
          }
          return total;
        });
  }

  Future<double> getTotalExpense(DateTime startDate, DateTime endDate) async {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;
    
    final query = selectOnly(transactionsTable)
      ..addColumns([transactionsTable.amount])
      ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
      ..where(transactionsTable.type.equals('debit'));
    
    final result = await query.map((row) => row.read(transactionsTable.amount) ?? 0.0).get();
    double total = 0.0;
    for (final val in result) {
      total += val;
    }
    return total;
  }

  Stream<double> watchTotalExpense(DateTime startDate, DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;

    return (selectOnly(transactionsTable)
          ..addColumns([transactionsTable.amount])
          ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
          ..where(transactionsTable.type.equals('debit')))
        .watch()
        .map((rows) {
          double total = 0.0;
          for (final row in rows) {
            total += row.read(transactionsTable.amount) ?? 0;
          }
          return total;
        });
  }

  Future<Map<String, double>> getSpendingByCategory(
      DateTime startDate, DateTime endDate) async {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;

    final query = selectOnly(transactionsTable)
      ..addColumns([transactionsTable.category, transactionsTable.amount.sum()])
      ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
      ..where(transactionsTable.type.equals('debit'))
      ..groupBy([transactionsTable.category]);

    final result = await query.get();
    final Map<String, double> categorySpending = {};
    for (final row in result) {
      final category = row.read(transactionsTable.category);
      final amount = row.read(transactionsTable.amount.sum());
      if (category != null && amount != null) {
        categorySpending[category] = amount;
      }
    }
    return categorySpending;
  }

  Stream<Map<String, double>> watchSpendingByCategory(
      DateTime startDate, DateTime endDate) {
    final startMs = startDate.millisecondsSinceEpoch;
    final endMs = endDate.millisecondsSinceEpoch;

    return (selectOnly(transactionsTable)
          ..addColumns([transactionsTable.category, transactionsTable.amount.sum()])
          ..where(transactionsTable.date.isBetweenValues(startMs, endMs))
          ..where(transactionsTable.type.equals('debit'))
          ..groupBy([transactionsTable.category]))
        .watch()
        .map((rows) {
      final Map<String, double> categorySpending = {};
      for (final row in rows) {
        final category = row.read(transactionsTable.category);
        final amount = row.read(transactionsTable.amount.sum());
        if (category != null && amount != null) {
          categorySpending[category] = amount;
        }
      }
      return categorySpending;
    });
  }

  Future<List<Transaction>> getRecentTransactions(int limit) {
    return (select(transactionsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(limit))
        .get();
  }

  Stream<List<Transaction>> watchRecentTransactions(int limit) {
    return (select(transactionsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(limit))
        .watch();
  }
}

@DriftAccessor(tables: [BudgetsTable])
class BudgetsDao extends DatabaseAccessor<AppDatabase> with _$BudgetsDaoMixin {
  BudgetsDao(AppDatabase db) : super(db);

  Future<Budget> insertBudget(Budget budget) async {
    final id = budget.id ?? _uuid.v4();
    final newBudget = budget.copyWith(id: id);
    await into(budgetsTable).insert(newBudget);
    return newBudget;
  }

  Future<List<Budget>> getAllBudgets() => select(budgetsTable).get();

  Stream<List<Budget>> watchAllBudgets() => select(budgetsTable).watch();

  Future<Budget?> getBudgetById(String id) =>
      (select(budgetsTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateBudget(Budget budget) => update(budgetsTable).replace(budget);

  Future<int> deleteBudget(String id) =>
      (delete(budgetsTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllBudgets() => delete(budgetsTable).go();

  Future<List<Budget>> getBudgetsByPeriod(String period) =>
      (select(budgetsTable)..where((t) => t.period.equals(period))).get();

  Stream<List<Budget>> watchBudgetsByPeriod(String period) =>
      (select(budgetsTable)..where((t) => t.period.equals(period))).watch();

  Future<Budget?> getBudgetByCategory(String category) =>
      (select(budgetsTable)..where((t) => t.category.equals(category)))
          .getSingleOrNull();

  Future<int> updateBudgetSpent(String id, double spentAmount) =>
      (update(budgetsTable)..where((t) => t.id.equals(id)))
          .write(BudgetsTableCompanion(spent: Value(spentAmount)));
}

@DriftAccessor(tables: [RemindersTable])
class RemindersDao extends DatabaseAccessor<AppDatabase>
    with _$RemindersDaoMixin {
  RemindersDao(AppDatabase db) : super(db);

  Future<Reminder> insertReminder(Reminder reminder) async {
    final id = reminder.id ?? _uuid.v4();
    final newReminder = reminder.copyWith(id: id);
    await into(remindersTable).insert(newReminder);
    return newReminder;
  }

  Future<List<Reminder>> getAllReminders() => select(remindersTable).get();

  Stream<List<Reminder>> watchAllReminders() =>
      (select(remindersTable)..orderBy([(t) => OrderingTerm.asc(t.dueDate)])).watch();

  Future<Reminder?> getReminderById(String id) =>
      (select(remindersTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateReminder(Reminder reminder) =>
      update(remindersTable).replace(reminder);

  Future<int> deleteReminder(String id) =>
      (delete(remindersTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllReminders() => delete(remindersTable).go();

  Future<List<Reminder>> getUpcomingReminders(DateTime dueDate) {
    final dueDateMs = dueDate.millisecondsSinceEpoch;
    return (select(remindersTable)
          ..where((t) => t.dueDate.isSmallerOrEqualValue(dueDateMs))
          ..where((t) => t.isPaid.equals(0)))
        .get();
  }

  Stream<List<Reminder>> watchUpcomingReminders(DateTime dueDate) {
    final dueDateMs = dueDate.millisecondsSinceEpoch;
    return (select(remindersTable)
          ..where((t) => t.dueDate.isSmallerOrEqualValue(dueDateMs))
          ..where((t) => t.isPaid.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.dueDate)]))
        .watch();
  }

  Future<List<Reminder>> getRemindersByAccountId(String? accountId) {
    if (accountId == null) {
      return (select(remindersTable)..where((t) => t.accountId.isNull())).get();
    }
    return (select(remindersTable)..where((t) => t.accountId.equals(accountId))).get();
  }

  Stream<List<Reminder>> watchRemindersByAccountId(String? accountId) {
    if (accountId == null) {
      return (select(remindersTable)..where((t) => t.accountId.isNull())).watch();
    }
    return (select(remindersTable)..where((t) => t.accountId.equals(accountId))).watch();
  }

  Future<int> markReminderAsPaid(String id, bool isPaid) =>
      (update(remindersTable)..where((t) => t.id.equals(id)))
          .write(RemindersTableCompanion(isPaid: Value(isPaid ? 1 : 0)));
}

@DriftAccessor(tables: [LoansTable])
class LoansDao extends DatabaseAccessor<AppDatabase> with _$LoansDaoMixin {
  LoansDao(AppDatabase db) : super(db);

  Future<Loan> insertLoan(Loan loan) async {
    final id = loan.id ?? _uuid.v4();
    final newLoan = loan.copyWith(id: id);
    await into(loansTable).insert(newLoan);
    return newLoan;
  }

  Future<List<Loan>> getAllLoans() => select(loansTable).get();

  Stream<List<Loan>> watchAllLoans() => select(loansTable).watch();

  Future<Loan?> getLoanById(String id) =>
      (select(loansTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateLoan(Loan loan) => update(loansTable).replace(loan);

  Future<int> deleteLoan(String id) =>
      (delete(loansTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllLoans() => delete(loansTable).go();

  Future<List<Loan>> getLoansByType(String type) =>
      (select(loansTable)..where((t) => t.type.equals(type))).get();

  Stream<List<Loan>> watchLoansByType(String type) =>
      (select(loansTable)..where((t) => t.type.equals(type))).watch();

  Future<List<Loan>> getLoansByAccountId(String? accountId) {
    if (accountId == null) {
      return (select(loansTable)..where((t) => t.accountId.isNull())).get();
    }
    return (select(loansTable)..where((t) => t.accountId.equals(accountId))).get();
  }

  Stream<List<Loan>> watchLoansByAccountId(String? accountId) {
    if (accountId == null) {
      return (select(loansTable)..where((t) => t.accountId.isNull())).watch();
    }
    return (select(loansTable)..where((t) => t.accountId.equals(accountId))).watch();
  }

  Future<int> updateLoanPaidAmount(String id, double paidAmount) =>
      (update(loansTable)..where((t) => t.id.equals(id)))
          .write(LoansTableCompanion(paidAmount: Value(paidAmount)));

  Future<int> updateLoanNextDueDate(String id, DateTime nextDueDate) =>
      (update(loansTable)..where((t) => t.id.equals(id)))
          .write(LoansTableCompanion(
              nextDueDate: Value(nextDueDate.millisecondsSinceEpoch)));
}

@DriftAccessor(tables: [InvestmentsTable])
class InvestmentsDao extends DatabaseAccessor<AppDatabase>
    with _$InvestmentsDaoMixin {
  InvestmentsDao(AppDatabase db) : super(db);

  Future<Investment> insertInvestment(Investment investment) async {
    final id = investment.id ?? _uuid.v4();
    final newInvestment = investment.copyWith(id: id);
    await into(investmentsTable).insert(newInvestment);
    return newInvestment;
  }

  Future<List<Investment>> getAllInvestments() => select(investmentsTable).get();

  Stream<List<Investment>> watchAllInvestments() => select(investmentsTable).watch();

  Future<Investment?> getInvestmentById(String id) =>
      (select(investmentsTable)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<bool> updateInvestment(Investment investment) =>
      update(investmentsTable).replace(investment);

  Future<int> deleteInvestment(String id) =>
      (delete(investmentsTable)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllInvestments() => delete(investmentsTable).go();

  Future<List<Investment>> getInvestmentsByType(String type) =>
      (select(investmentsTable)..where((t) => t.type.equals(type))).get();

  Stream<List<Investment>> watchInvestmentsByType(String type) =>
      (select(investmentsTable)..where((t) => t.type.equals(type))).watch();

  Future<int> updateInvestmentCurrentValue(String id, double currentValue) =>
      (update(investmentsTable)..where((t) => t.id.equals(id)))
          .write(InvestmentsTableCompanion(currentValue: Value(currentValue)));
}