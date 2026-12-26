import 'dart:convert';
import 'dart:math' show max, min;

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, listEquals, visibleForTesting;
import 'package:path_provider/path_provider.dart';

import '../domain/budget.dart' show Budget, BudgetKeys, CategoryType;
import '../domain/combine.dart';
import '../domain/income_ask.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/one_budget.dart';
import '../domain/pay.dart';
import '../domain/payee_rules.dart';
import '../domain/phone.dart';
import '../domain/readiness.dart' show ReadyKeys;
import 'phone_inbox.dart' show planToJson;
import '../domain/setup.dart' show SetupKeys;
import '../domain/sync.dart';
import '../import/mapping.dart';
import 'encryption.dart';
import 'ledger_file.dart';
import 'ledger_seal.dart';
import 'own_history.dart';
import 'sealed_part.dart' show rowsAfter;

part 'database.g.dart';

// Schema per ADR 0003: transactions are headers; entries carry the money and
// must sum to zero per transaction. Categories are income/expense accounts.

class Accounts extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  TextColumn get name => text()();
  TextColumn get type => textEnum<AccountType>()();
  TextColumn get currency => text().withDefault(const Constant('MNT'))();
  TextColumn get institution => text().nullable()();
  TextColumn get mask => text().nullable()();
  TextColumn get sidebarGroup => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get archivedAt => integer().nullable()();

  /// Deleted with its own rows; transfers with other accounts stay.
  IntColumn get deletedAt => integer().nullable()();

  /// Unused since v13: there's one income category, and its rows end the
  /// forecast.
  BoolColumn get payday => boolean().withDefault(const Constant(false))();

  /// What the account is for on the Savings steps (rule 25): the emergency
  /// fund, or a loan that isn't consumer debt.
  TextColumn get role => textEnum<AccountRole>().nullable()();

  /// A spending category's group on the Budget page, a heading over the
  /// categories in it (v22, #100). Null: under no heading.
  TextColumn get budgetGroup => text().nullable()();

  /// What the person wrote about a category, shown under its name (v22).
  TextColumn get note => text().nullable()();

  /// The budget it belongs to (v29, #675): a row of [Budgets]. Null is the
  /// ledger's first budget, so every account and category already in a
  /// ledger stays in it with nothing rewritten.
  IntColumn get budgetId => integer().nullable()();
}

/// A budget besides the ledger's first (v29, #675; ADR 0004, "Several
/// budgets in one ledger"). The first budget has no row: it is every account
/// whose [Accounts.budgetId] is null, so two computers upgrading on their
/// own never each make one under its own id. Each row here is made by a
/// person on one computer, and reaches the others as any row does.
// Not `Budget`: that is the budget's arithmetic (domain/budget.dart).
@DataClassName('BudgetRow')
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// Deleted: its accounts and categories went with it.
  IntColumn get deletedAt => integer().nullable()();
}

/// Small settings the user chose, by key. The Savings steps keep their
/// answers here (`ready.*`).
@DataClassName('PreferenceRow')
class Preferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('PayScheduleRow')
/// When pay comes into an account (rule 24). Its next payday is always
/// scheduled, from the plan, not from what last came.
class PaySchedules extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  IntColumn get categoryId => integer().references(Accounts, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();
  TextColumn get payee => text().nullable()();

  /// What the user calls this pay, to tell two earners' apart (v17).
  TextColumn get name => text().nullable()();

  /// Positive; with [varies], the least it's likely to be.
  IntColumn get amountMinor => integer()();

  /// Twice a month: what comes on [day2] when it differs (an advance, then
  /// the rest). Null: the same both days.
  IntColumn get amount2Minor => integer().nullable()();
  BoolColumn get varies => boolean().withDefault(const Constant(false))();
  TextColumn get rule => textEnum<PayRule>()();
  IntColumn get day1 => integer().withDefault(const Constant(25))();
  IntColumn get day2 => integer().withDefault(const Constant(10))();
  IntColumn get weeks => integer().withDefault(const Constant(2))();
  TextColumn get anchor => text().nullable()();
  BoolColumn get weekendBefore => boolean().withDefault(const Constant(true))();

  /// A weekend payday stays on its day, whatever [weekendBefore] says (v9).
  BoolColumn get weekendKeep => boolean().withDefault(const Constant(false))();

  /// The Budget page is viewed by this schedule's pay periods (at most one
  /// is). Since v17 a view only: each set amount's own period is in its
  /// plan ([CategoryPlans.payScheduleId]).
  BoolColumn get definesPeriod =>
      boolean().withDefault(const Constant(false))();

  /// How a custom pay repeats, as a category's plan says it; null unless
  /// [rule] is custom (v26, #438). The first payday is [anchor].
  IntColumn get everyMonths => integer().nullable()();
  IntColumn get everyDays => integer().nullable()();
  TextColumn get onDates => text().nullable()();
  TextColumn get monthDays => text().nullable()();
  TextColumn get weekdays => text().nullable()();
  IntColumn get nth => integer().nullable()();
  IntColumn get nthWeekday => integer().nullable()();
  TextColumn get endDate => text().nullable()();
  IntColumn get endCount => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();
}

class Payees extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  TextColumn get name => text().unique()();
}

@DataClassName('TransactionRow')
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();

  /// Calendar date as `YYYY-MM-DD`, never a timestamp (ADR 0001).
  TextColumn get date => text()();

  /// The time of day, `HH:MM` on a 24-hour clock (v30, #909): what the
  /// person typed or left as it was offered, or what the bank's file gave.
  /// Null when nobody said, on every row from before v30 too: when a row
  /// was typed ([createdAt]) is not when the money moved.
  TextColumn get time => text().nullable()();
  IntColumn get payeeId => integer().nullable().references(Payees, #id)();
  TextColumn get memo => text().nullable()();

  /// Unused since v8: the key is on each account's entry.
  TextColumn get importKey => text().nullable().unique()();
  BoolColumn get scheduled => boolean().withDefault(const Constant(false))();

  /// A payday a pay schedule scheduled.
  IntColumn get payScheduleId =>
      integer().nullable().references(PaySchedules, #id)();

  /// A bill a category's plan scheduled (rule 27), by the category.
  IntColumn get planCategoryId =>
      integer().nullable().references(Accounts, #id)();

  /// How the row came to be, one of [MadeHow]'s words, and the id of the
  /// computer it was typed or imported on, or of the phone. Both null for
  /// a row from before v21, which nobody knows. Never changed afterwards,
  /// and no part of what two computers compare (ADR 0005, "Where a row came
  /// from").
  TextColumn get madeHow => text().nullable()();
  TextColumn get madeOn => text().nullable()();

  /// What the bank wrote as the payee, on a row that shows a remembered
  /// payee's name instead (v27, [PayeeRuleInfo.shownAs]): what that
  /// payee's spellings and a later bank file are compared with. Null on
  /// every other row. The memo holds the same words, for the eye.
  TextColumn get bankPayee => text().nullable()();

  /// A count of a cash account (v28, #119): what the person counted in it
  /// on [date]. The row's own amount is the difference from what the rows
  /// held when it was counted ([AppDatabase.postCount]), an ordinary
  /// row from then on. Null on every other row.
  IntColumn get countedMinor => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();
}

@DataClassName('EntryRow')
@TableIndex(name: 'entries_import_key', columns: {#importKey}, unique: true)
class Entries extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  IntColumn get transactionId => integer().references(Transactions, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withDefault(const Constant('MNT'))();

  /// Decimal string from the statement's Ханш column; not money, not REAL.
  TextColumn get rate => text().nullable()();
  IntColumn get cleared => intEnum<Cleared>()();

  /// The reconcile that locked this entry, so it can be taken back later.
  IntColumn get reconciliationId =>
      integer().nullable().references(Reconciliations, #id)();

  /// The bank row this entry came from or was matched to (ADR 0002). On the
  /// entry, not the transaction, so each side of a transfer matches its own
  /// bank's file. Unique through `entries_import_key` (SQLite can't add a
  /// unique column to a table that exists).
  TextColumn get importKey => text().nullable()();
}

@DataClassName('ReconciliationRow')
class Reconciliations extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  IntColumn get accountId => integer().references(Accounts, #id)();
  TextColumn get statementDate => text()();
  IntColumn get statementBalanceMinor => integer()();
  IntColumn get createdAt => integer()();
}

/// Money put into a spending category for a budget period (rule 26). Keyed
/// by the day the period starts; a category's balance is every amount put
/// in less what it spent since the budget began, so switching between
/// months and pay periods loses nothing. A merge can leave two for the same
/// category and day, and they add up.
@DataClassName('BudgetAmountRow')
class BudgetAmounts extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();
  IntColumn get categoryId => integer().references(Accounts, #id)();

  /// Calendar date as `YYYY-MM-DD`: the first day of its period.
  TextColumn get date => text()();

  /// Negative takes money back out.
  IntColumn get amountMinor => integer()();
}

/// A spending category's plan (rule 27): what it's for, and so how much
/// it should be assigned each period. One per category.
@DataClassName('CategoryPlanRow')
class CategoryPlans extends Table {
  IntColumn get categoryId => integer().references(Accounts, #id)();
  TextColumn get kind => textEnum<PlanKind>()();

  /// Each period's amount, or the amount wanted by the date, by [kind].
  IntColumn get amountMinor => integer()();

  /// Calendar date as `YYYY-MM-DD`: the day the plan was made.
  TextColumn get start => text()();

  /// The date, or the first of them when it repeats.
  TextColumn get due => text().nullable()();

  /// It comes again every this many months; null unless by months.
  IntColumn get everyMonths => integer().nullable()();

  /// Every this many days (7 a week); null unless by days (v15).
  IntColumn get everyDays => integer().nullable()();

  /// On these dates each year, `MM-DD,MM-DD`; null unless so (v15).
  TextColumn get onDates => text().nullable()();

  /// Each month on these days, `1,15`; null unless so (v24).
  TextColumn get monthDays => text().nullable()();

  /// A bill: every payday of this schedule, [daysAfterPay] days after
  /// (v15). A set amount: per this schedule's pay period, not per month
  /// (v17).
  IntColumn get payScheduleId =>
      integer().nullable().references(PaySchedules, #id)();
  IntColumn get daysAfterPay => integer().withDefault(const Constant(0))();

  /// A date on a weekend: before, after or keep (v15).
  TextColumn get weekend =>
      textEnum<PayWeekend>().withDefault(const Constant('keep'))();

  /// Every so many weeks, on these weekdays, `1,4` (Monday 1); null
  /// unless chosen (v16, Custom…).
  TextColumn get weekdays => text().nullable()();

  /// Every so many months: the nth weekday of the month (1–4, -1 the
  /// last) and which weekday (Monday 1); null unless chosen (v16).
  IntColumn get nth => integer().nullable()();
  IntColumn get nthWeekday => integer().nullable()();

  /// No bill after this date `YYYY-MM-DD`, or after this many (v16).
  TextColumn get endDate => text().nullable()();
  IntColumn get endCount => integer().nullable()();

  /// Each period: what's left stays in the category.
  BoolColumn get rollover => boolean().withDefault(const Constant(true))();

  /// Each period: the money goes out within the period it's assigned in,
  /// so the forecast takes it off the account a day at a time. False is
  /// money built up for later, which the forecast leaves in the account
  /// (v25, #404).
  BoolColumn get spentEach => boolean().withDefault(const Constant(true))();

  /// Each period, carrying over: stop asking once it holds this much.
  IntColumn get upToMinor => integer().nullable()();

  /// The account a dated plan's bill is paid from: it's kept scheduled
  /// there.
  IntColumn get paidFromId => integer().nullable().references(Accounts, #id)();

  /// A set amount's single periods: `YYYY-MM-DD=amount,…`, by the day each
  /// starts, what that one asks for instead; 0 skips it (v22, #100).
  TextColumn get once => text().nullable()();

  @override
  Set<Column> get primaryKey => {categoryId};
}

/// An account a spending category didn't use (rule 28), until v23 gave
/// each category one account it's paid from ([CategoryPaidFrom]). Nothing
/// reads or writes it now; the upgrade read it once.
@DataClassName('CategoryAccountOffRow')
class CategoryAccountsOff extends Table {
  IntColumn get categoryId => integer().references(Accounts, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();

  @override
  Set<Column> get primaryKey => {categoryId, accountId};
}

/// The account a spending category is paid from (v23, #180; owner,
/// 2026-10-27: "Any account with the same currency can use the category,
/// but the default account is the one specified at category creation").
/// Its bills are scheduled there and its forecast spending comes out of it.
/// It replaces [CategoryAccountsOff], kept only so an older file opens.
@DataClassName('CategoryPaidFromRow')
class CategoryPaidFrom extends Table {
  IntColumn get categoryId => integer().references(Accounts, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();

  @override
  Set<Column> get primaryKey => {categoryId};
}

/// A payee the app remembers a category for (ADR 0004 "Payees: the real
/// feature"; read as [PayeeRuleInfo]). v19: before it, each account's rules
/// were JSON in the preference `import.rules.<account>`, which the upgrade
/// carries over and leaves in place for a build that still reads it.
@DataClassName('PayeeRuleRow')
class PayeeRules extends Table {
  IntColumn get id => integer().autoIncrement().clientDefault(newRowId)();

  /// What is looked for, as [payeeWords] makes it.
  TextColumn get words => text()();

  /// The same as the person wrote it.
  TextColumn get name => text()();

  /// Anywhere in the payee or the bank's description; else the payee has
  /// to start with [words].
  BoolColumn get anywhere => boolean().withDefault(const Constant(false))();
  IntColumn get categoryId => integer().references(Accounts, #id)();

  /// The pay whose paycheck money in from this payee is, when it's pay.
  IntColumn get payScheduleId =>
      integer().nullable().references(PaySchedules, #id)();
  IntColumn get createdAt => integer()();

  /// Deleted by the person: kept so an import doesn't put the payee back
  /// where it went last ([PayeeRuleInfo.deletedBlocks]).
  IntColumn get deletedAt => integer().nullable()();

  /// The name the ledger shows for it; empty: rows keep the bank's words
  /// (v27, [PayeeRuleInfo.shownAs]).
  TextColumn get shownAs => text().withDefault(const Constant(''))();

  /// Every spelling and how each is looked for, as [PayeeSpelling.encode]
  /// writes them (v27). Null on a row no v27 build has written yet: then
  /// its one spelling is [name], looked for as [anywhere] says. Once set
  /// it is the truth, and [words], [name] and [anywhere] hold a copy of
  /// its first spelling.
  TextColumn get spellings => text().nullable()();
}

/// The accounts a remembered payee holds on.
@DataClassName('PayeeRuleAccountRow')
class PayeeRuleAccounts extends Table {
  IntColumn get ruleId => integer().references(PayeeRules, #id)();
  IntColumn get accountId => integer().references(Accounts, #id)();

  @override
  Set<Column> get primaryKey => {ruleId, accountId};
}

/// What this computer changed, one row per row changed (ADR 0005, "Two
/// computers: the way chosen, 2026-10-12"): the table, which row, and the
/// row before and after as JSON by column name. Filled by triggers
/// ([AppDatabase.changeTriggerSql]); the app's own code writes only a marker
/// for a whole ledger put in or cleared. Read in order of [seq] to publish
/// to the folder. It is this computer's own: not
/// part of the ledger's digest, never combined, not restored over, and
/// [seq] counts 1, 2, 3 here on purpose where every other id is
/// [newRowId].
@DataClassName('ChangeRow')
class Changes extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// The table the row is in.
  TextColumn get tbl => text()();

  /// The row's key columns, as a JSON object.
  TextColumn get pk => text()();

  /// `insert`, `update` or `delete`; `restore` or `erase` for a whole ledger
  /// put in or cleared here, with no rows (ADR 0005: made a batch of its own
  /// in step 5).
  TextColumn get op => text()();

  /// The whole row before, as JSON; null for an insert.
  TextColumn get before => text().nullable()();

  /// The whole row after, as JSON; null for a delete.
  TextColumn get after => text().nullable()();

  /// When, by this computer's clock, for the screen only.
  IntColumn get atMs => integer()();

  /// The tables' version the row was written under.
  IntColumn get withSchema => integer()();
}

/// What [AppDatabase.setCategoryMoney] replaced, so undo can put it back:
/// the category's currency and the account it was paid from, and what a
/// change of currency took away (its amounts and its plan).
class CategoryMoney {
  const CategoryMoney({
    required this.currency,
    required this.paidFrom,
    this.amounts = const [],
    this.plan,
  });
  final Currency currency;
  final int? paidFrom;
  final List<BudgetAmount> amounts;
  final CategoryPlan? plan;
}

class UnbalancedTransactionException implements Exception {
  UnbalancedTransactionException(this.transactionId, this.sum);
  final int transactionId;
  final int sum;
  @override
  String toString() => 'Transaction $transactionId sums to $sum, not 0';
}

/// Why a write was refused, as a code the UI words in the chosen language;
/// [english] is the plain message, kept for logs and tests.
enum DbProblem {
  reconciled('Reconciled · the date and amount match a bank statement'),
  ownAccount('It can’t move money to its own account'),
  futureConfirm('It can’t be confirmed on a future date'),
  openingStays('An opening balance or adjustment stays put'),
  alreadyThere('It already moves money in that account'),
  changedSince('It changed since'),
  stillHasRows('It still has rows; pick where they go'),
  notSingleCategory('Not a single-category transaction'),
  notInAccount('Not in this account'),
  notAnAccount('Not an account'),
  splitNotEditable('Change a split’s categories in its own card'),
  splitDoesntAddUp('The split’s lines don’t add up to its amount'),
  payIsIn('Pay is money in'),
  notCategory('Not a category'),
  sameCategory('Same category'),
  accountDeleted('That account was deleted'),
  neverReconciled('Never reconciled'),
  statementAfterToday('The statement can’t be after today'),
  otherCurrency('That account is in another currency'),
  needsOtherAmount('Say what arrives in the other currency'),

  /// With the last statement's date as the exception's `through`, and in
  /// English, `09.30`, as its detail.
  alreadyReconciledThrough('Already reconciled through');

  const DbProblem(this.english);
  final String english;
}

/// A refused write: its [problem], and for some a [detail] such as a date.
abstract class DbException implements Exception {
  DbException(this.problem, [this.detail]);
  final DbProblem problem;
  final String? detail;
  String get message =>
      detail == null ? problem.english : '${problem.english} $detail';
  @override
  String toString() => message;
}

class LockedException extends DbException {
  LockedException(super.problem);
}

/// The cleared balance doesn't match the statement; [off] is statement
/// minus cleared.
class ReconcileMismatchException implements Exception {
  ReconcileMismatchException(this.off);
  final int off;
  @override
  String toString() => 'Off by $off';
}

/// A statement date the reconcile can't take: after today, or before the
/// account's last statement (reconciles unwind newest first).
class ReconcileDateException extends DbException {
  ReconcileDateException(DbProblem problem, {this.through})
    : super(
        problem,
        through == null
            ? null
            : dateKey(through).substring(5).replaceAll('-', '.'),
      );

  /// The account's last statement date, when the date is before it.
  final DateTime? through;
}

/// One reconcile's statement.
typedef Statement = ({int id, String date, int balance});

/// What a reconcile, or taking one back, changed: the statements and the
/// entries they locked. Taking back a reconcile also removes any later ones
/// that locked nothing, so there can be several statements.
class ReconcileRecord {
  const ReconcileRecord({
    required this.accountId,
    required this.statements,
    required this.entryIds,
    this.adjustmentTxnId,
  });
  final int accountId;

  /// The "Reconcile adjustment" posted to make the statement match, if any.
  /// Undo removes it along with the locks; redo brings it back.
  final int? adjustmentTxnId;

  /// Oldest first; the entries belong to the first.
  final List<Statement> statements;
  final List<int> entryIds;

  DateTime get date => parseDateKey(statements.first.date);
}

/// One line of a split: a category and its share, signed as the account
/// the transaction is in sees it.
typedef SplitPart = ({int categoryId, int amount});

/// Everything needed to put a transaction back exactly as it was (undo).
class TxnSnapshot {
  const TxnSnapshot(
    this.header,
    this.entries, {
    this.openingTyped = const {},
    this.payday,
  });

  /// An opening balance's [openingTypedKey] setting, by key; empty for any
  /// other row.
  final Map<String, String?> openingTyped;
  final TransactionRow header;
  final List<EntryRow> entries;

  /// The payday kept for it, when it's dated far from its day.
  final String? payday;
}

/// What [AppDatabase.moveToAccount] changed: one entry's account, and its
/// cleared state before the move.
class MoveRecord {
  const MoveRecord({
    required this.entryId,
    required this.transactionId,
    required this.fromAccountId,
    required this.toAccountId,
    required this.cleared,
  });
  final int entryId;
  final int transactionId;
  final int fromAccountId;
  final int toAccountId;
  final Cleared cleared;
}

/// What a pay schedule change did, so undo and redo can replay it exactly:
/// the schedule before and after, paydays it scheduled or took away, and
/// the schedule that defined the budget period before.
class PayChange {
  const PayChange({
    required this.before,
    required this.after,
    required this.created,
    required this.removed,
    required this.periodBefore,
  });
  final PayScheduleRow? before;
  final PayScheduleRow after;

  /// Paydays it scheduled, and ones of its own it took away.
  final List<int> created;
  final List<int> removed;
  final List<int> periodBefore;
}

/// What [AppDatabase.takeAsPay] did, for undo and redo: the row became a
/// pay's paycheck, the payday it stands for went, and the next was
/// scheduled.
class PayTaken {
  const PayTaken({
    required this.transactionId,
    required this.accountId,
    required this.scheduleId,
    required this.payBefore,
    required this.categoryId,
    required this.categoryBefore,
    required this.removed,
    required this.created,
    this.saidBefore = const {},
    this.saidAfter = const {},
  });
  final int transactionId;
  final int accountId;
  final int scheduleId;

  /// What the person's answer about the row was, and is (`income_ask.dart`),
  /// by setting; null for none.
  final Map<String, String?> saidBefore;
  final Map<String, String?> saidAfter;

  /// The pay the row was tied to before, if any.
  final int? payBefore;
  final int categoryId;

  /// The row's category before, by transaction (empty when it was Income).
  final Map<int, int> categoryBefore;

  /// The scheduled payday the row stands for, taken away, and what was
  /// scheduled after it.
  final List<int> removed;
  final List<int> created;
}

/// The payments that are to pay again because the rows that made them were
/// filed elsewhere ([AppDatabase.refiling]), each with its category and its
/// day, the soonest first; [earlierPaid] when the rows had made earlier ones
/// of the same plan too, which stay paid; and the undo and redo of it all.
typedef BillsOwed = ({
  List<({int bill, int? category, DateTime date})> bills,
  bool earlierPaid,
  Future<void> Function() undo,
  Future<void> Function() redo,
});

/// A payment a row was taken as making ([billPaidKey], or with [part] the
/// one kept under [billPartKey]), as it is stored; the payment's [category],
/// null for one put in by hand; whether the row is [under] it, and what it
/// is [filed] under.
typedef _BillMade = ({
  int row,
  int? category,
  bool part,
  String key,
  String value,
  BillPaidRecord record,
  bool under,
  String filed,
});

/// Payments of the category [from] that rows had made, taken to [to]'s plan
/// or, with null, off the rows (#826): those [rows] whose own tie it was,
/// and the settings about them, each [before] and [after]. For undo.
typedef MovedTies = ({
  int from,
  int? to,
  List<int> rows,
  Map<String, String?> before,
  Map<String, String?> after,
});

/// What [AppDatabase.leavePay] did, for undo.
class PayLeft {
  const PayLeft({
    required this.transactionId,
    required this.scheduleId,
    required this.removed,
    required this.created,
  });
  final int transactionId;

  /// The pay the row was the paycheck of.
  final int scheduleId;

  /// The paydays that were coming, and what took their place.
  final List<int> removed;
  final List<int> created;
}

/// What [AppDatabase.deleteCategory] did: the category, and which entries
/// moved to [into], so undo can move them back.
class DeletedCategory {
  const DeletedCategory(
    this.categoryId,
    this.into,
    this.entryIds, [
    this.budgetIds = const [],
    this.combined = const [],
    this.amountsBefore = const {},
    this.spentAsMoved = const [],
    this.ties,
  ]);
  final int categoryId;
  final int? into;
  final List<int> entryIds;

  /// The keys of rows spent under it by a pick on their chip (money into
  /// another budget, #675; money exchanged, #497) that a merge moved to
  /// [into].
  final List<String> spentAsMoved;

  /// Budget amounts that moved with a merge.
  final List<int> budgetIds;

  /// A transaction with lines in both categories (a split of groceries and
  /// clothing, clothing merged into groceries): the lines the merge took
  /// out, as they were, and what the line it kept held before, by entry id.
  final List<EntryRow> combined;
  final Map<int, int> amountsBefore;

  /// Its recurring payments, let go of by the rows that made them (#826).
  final MovedTies? ties;
}

/// What [AppDatabase.deleteAccount] deleted, so undo can put it back.
/// What [AppDatabase.deleteBudget] did: what moved into the first budget,
/// the accounts and categories deleted, its own settings, and whether this
/// computer had it open.
typedef DeletedBudget = ({
  int id,
  List<int> moved,
  List<DeletedAccount> accounts,
  List<DeletedCategory> categories,
  Map<String, String?> prefs,
  bool wasOpen,

  /// Moving it in: the days its categories count from now, with what each
  /// setting was; the amounts written (`noLongerSpent`); and its pay the
  /// Budget page was viewed by.
  Map<String, String?> from,
  List<int> amounts,
  List<int> periodPay,
});

/// What [AppDatabase.moveAccountToBudget] did, for an exact undo: each
/// refiled line's category before (by entry), the categories it made, what
/// paid the budget's categories that it had paid, their plans, and the
/// other budget's first day.
typedef MovedAccount = ({
  int accountId,
  int? from,
  int? to,
  Map<int, int> refiled,
  List<int> made,
  List<(int, CategoryMoney)> paidFrom,

  /// Each plan changed, in order: the category, the plan written, and
  /// what the change took away and made.
  List<(int, CategoryPlan?, PlanChange)> plans,

  /// The other budget's first day before [AppDatabase.moveAccountToBudget]
  /// moved it back, under its own key.
  ({String key, String? before})? began,

  /// What each row it sends to a third budget was spent under before
  /// (#719), by [spentAsKey].
  Map<String, String?> spentAs,

  /// The payments its rows had made, gone with the plan to the other
  /// budget's category or let go of (#826).
  List<MovedTies> ties,
});

class DeletedAccount {
  const DeletedAccount(this.accountId, this.transactionIds);
  final int accountId;
  final List<int> transactionIds;
}

/// What one look at the phones' files brought in, for its undo.
class PhoneTake {
  const PhoneTake(
    this.transactionIds,
    this.categoryIds, [
    this.unarchivedIds = const [],
    this.categoryNames = const [],
    this.plans = const {},
    this.leftOut = const [],
    this.paychecks = const [],
    this.counts = const [],
    this.remembered = const [],
    this.loans = const [],
    this.ranked = const [],
    this.replaced = false,
  ]);
  final List<int> transactionIds;

  /// The rows go because a fix takes their place, not because they were
  /// deleted: a paycheck among them lets go of its payday, which is
  /// expected again rather than skipped.
  final bool replaced;

  /// A credit card or loan whose payments now come out of a category it
  /// made (#475: the walkthrough's Add the bill that pays it), with what
  /// the card's setting held before, for an exact undo.
  final List<({int loan, int category, String? was})> loans;

  /// An archived category brought back as important as the phone said
  /// (#901), with what its setting held before, for an exact undo.
  final List<({int category, String? was, String? now})> ranked;

  /// The payees' categories remembered with an entry (#403), for an exact
  /// undo.
  final List<Remembered> remembered;

  /// The cash counted on a phone (#119), for the popup to say.
  final List<PhoneCountTaken> counts;

  /// The entries filed under a pay on the phone, made its paychecks (#187),
  /// and the paydays that took away and scheduled.
  final List<PayTaken> paychecks;

  /// A phone's plan that didn't come with its category, for the popup to
  /// say (#244), and why ([PhonePlanFate]).
  final List<PhonePlanLeftOut> leftOut;

  /// The plans the phones' categories came with, by category (one it made,
  /// or one it had already with no plan), and what giving them did, for
  /// an exact undo.
  final Map<int, ({CategoryPlan plan, PlanChange change})> plans;

  /// The categories it had to make, and what each is called.
  final List<int> categoryIds;
  final List<String> categoryNames;

  /// The archived categories it brought back to file an entry in.
  final List<int> unarchivedIds;
}

/// One entry or count from a phone's file, to be taken in its turn.
typedef _PhoneWork = ({
  DateTime madeAt,
  DateTime date,
  (int, int) order,
  bool count,
  Future<void> Function() run,
});

/// A phone's count of cash as the computer saved it: the difference from
/// the rows, the category it went to, or that it made the opening balance.
typedef PhoneCountTaken = ({
  int accountId,
  int difference,
  int categoryId,
  bool opening,
});

/// A plan a phone's category came with that the ledger didn't take, and
/// the category it was for, by the ledger's name.
typedef PhonePlanLeftOut = ({
  int categoryId,
  String name,
  CategoryPlan? plan,
  Currency currency,
  PhonePlanFate fate,
});

/// Why a phone's plan isn't the ledger's.
enum PhonePlanFate {
  /// It was on a payday deleted on the computer meanwhile.
  payGone,

  /// The computer had a category of that name already, and kept its own.
  kept,

  /// The phone changed the category after the computer took it in: what it
  /// says now is said, and the ledger's stays (#243).
  changedAfter,
}

/// A phone's category as its file says it, in one string, to see whether
/// the phone changed it since the computer last read it.
String phoneCategoryPrint(PhoneCategory c) => jsonEncode({
  'name': c.name.trim(),
  'currency': c.currency.code,
  'plan': c.plan == null ? null : planToJson(c.plan!),
  'off': c.off.toList()..sort(),
  // Only when there is one, so a category a phone before 0.62.0 sent
  // prints as it did and isn't taken for changed.
  'paidFrom': ?c.paidFromId,
  // Likewise its type, from a phone since 0.89.0 (#429).
  'type': ?c.type?.name,
});

/// What a row of a bank file does on import. The person can turn a match
/// into its own row, or leave a row out.
enum ImportFate { add, match, already, leftOut }

/// A row the user typed that a bank row matches.
class TypedMatch {
  const TypedMatch({
    required this.transactionId,
    required this.entryId,
    required this.date,
    required this.payee,
    required this.cleared,
    required this.hasMemo,
    this.reconciledElsewhere = false,
    this.amount,
    this.bill = false,
    this.planCategoryId,
  });

  /// A bill waiting for Confirm, which the bank's row pays (owner,
  /// 2026-11-21, #597): confirmed, dated the bank's day, cleared.
  final bool bill;

  /// A category's bill: its category, whose next bill is scheduled as
  /// Confirm schedules it.
  final int? planCategoryId;

  /// The typed row's amount on the account, when it isn't the bank's: a
  /// "same purchase" the person said it is takes the bank's.
  final int? amount;
  final int transactionId;
  final int entryId;
  final DateTime date;
  final String payee;
  final Cleared cleared;
  final bool hasMemo;

  /// A transfer whose other side is reconciled: its date is held by that
  /// account's statement.
  final bool reconciledElsewhere;
}

class ImportPlanRow {
  const ImportPlanRow({
    required this.row,
    required this.key,
    required this.fate,
    this.match,
    this.near,
    this.repeat = false,
    this.held = false,
  });
  final ImportRow row;
  final String key;
  final ImportFate fate;

  /// A typed row, still uncleared, near this new one in date and payee or
  /// amount but at another amount: maybe the same purchase (owner,
  /// 2026-10-23: offered, never assumed).
  final TypedMatch? near;

  /// A row imported before under another key (from the bank's other kind
  /// of file) has this one's day and amount: it starts left out.
  final bool repeat;

  /// A reconciled opening balance already counts this row: it starts left
  /// out (owner, 2026-11-02: "Just skip them").
  final bool held;

  /// Kept when the person turns the match off, so it can be turned back on.
  final TypedMatch? match;

  ImportPlanRow withFate(ImportFate f) => ImportPlanRow(
    row: row,
    key: key,
    fate: f,
    match: match,
    near: near,
    repeat: repeat,
    held: held,
  );

  /// The person said [near] is the same purchase: it matches, and takes the
  /// bank's amount.
  ImportPlanRow samePurchase() => ImportPlanRow(
    row: row,
    key: key,
    fate: ImportFate.match,
    match: near,
    near: near,
    repeat: repeat,
    held: held,
  );
}

/// A typed row in the file's dates that no bank row matched.
class UnmatchedTyped {
  const UnmatchedTyped(this.date, this.payee, this.amount, {this.entryId});
  final DateTime date;
  final String payee;
  final int amount;

  /// Its entry on the account, to tell when a "same purchase" took it.
  final int? entryId;
}

/// What an import would do, and what around it deserves a look.
class ImportPlan {
  const ImportPlan({
    required this.rows,
    this.unmatched = const [],
    this.importedBefore = 0,
    this.firstDay,
    this.lastDay,
    this.opening,
    this.afterFile = 0,
    this.beforeFile = 0,
  });
  final List<ImportPlanRow> rows;

  /// What the account's rows already here come to after the file's last
  /// day, up to the day [opening] was true for (its own row left out):
  /// with them, a file that ends early may still come to that balance
  /// (#700).
  final int afterFile;

  /// What the rows already here come to after [opening]'s day and before
  /// the file's first (its own row left out): what the account starts at,
  /// as the file says, is the file's start less these (#700).
  final int beforeFile;

  /// The account's opening balance, when it has one.
  final OpeningBalance? opening;

  /// Uncleared typed rows dated within the file that nothing matched: the
  /// bank never had them, or has them at another amount.
  final List<UnmatchedTyped> unmatched;

  /// Rows imported earlier on this account, dated within the new rows'
  /// dates. Many means the file may repeat them under different keys.
  final int importedBefore;
  final DateTime? firstDay;
  final DateTime? lastDay;

  ImportPlan withRows(List<ImportPlanRow> r) => ImportPlan(
    rows: r,
    unmatched: unmatched,
    importedBefore: importedBefore,
    firstDay: firstDay,
    lastDay: lastDay,
    opening: opening,
    afterFile: afterFile,
    beforeFile: beforeFile,
  );
}

/// An account's opening balance row: where it sits and what it holds.
class OpeningBalance {
  const OpeningBalance({
    required this.transactionId,
    required this.date,
    required this.asOf,
    required this.amount,
    required this.locked,
    this.typed,
    int? given,
  }) : given = given ?? amount;
  final int transactionId;

  /// The balance given for [asOf]: [amount] with what was taken out of it
  /// for rows it held (moved before them, by an import or Take it out of
  /// the opening balance) put back.
  final int given;
  final DateTime date;

  /// The day it was true for, which a move earlier leaves behind: it holds
  /// the rows up to here.
  final DateTime asOf;

  /// The time it was typed that day, when it was ([openingTypedKey]).
  final String? typed;

  /// Whether it already holds a row of [date] at [time] ([openingHolds]).
  bool holds(DateTime date, [String? time]) =>
      openingHolds(asOf, typed, date: date, time: time);

  /// On the account's side.
  final int amount;

  /// Reconciled: its date and amount stay.
  final bool locked;
}

/// What [AppDatabase.takeOutOfOpening] or [AppDatabase.putBackInOpening]
/// did: the balance's move and its two settings before and after.
typedef OpeningTake = ({
  OpeningMove move,
  String? asOfBefore,
  String? asOfAfter,
  String? takenBefore,
  String? takenAfter,
});

/// Where an import moved the opening balance, for undo and redo.
typedef OpeningMove = ({
  int transactionId,
  DateTime fromDate,
  int fromAmount,
  DateTime toDate,
  int toAmount,
});

/// A matched row's date: the typed one, unless the bank's falls in another
/// month (owner, 2026-09-30), so a reconcile for that month matches the
/// bank's statement. A reconciled row keeps its date, and so does a
/// transfer whose other side is reconciled.
DateTime matchedDate(TypedMatch m, DateTime bank) {
  final b = dateOnly(bank);
  if (m.cleared == Cleared.reconciled || m.reconciledElsewhere) return m.date;
  return b.year == m.date.year && b.month == m.date.month ? m.date : b;
}

class MatchedImport {
  const MatchedImport(
    this.transactionId,
    this.entryId,
    this.before,
    this.key, {
    this.memo,
    this.dateBefore,
    this.dateAfter,
    this.timeBefore,
    this.timeAfter,
    this.amountBefore,
    this.amountAfter,
    this.confirmed = false,
  });
  final int transactionId;
  final int entryId;
  final Cleared before;
  final String key;

  /// A bill that was waiting for Confirm: the match confirmed it.
  final bool confirmed;

  /// Set when a "same purchase" took the bank's amount, on the account.
  final int? amountBefore;
  final int? amountAfter;

  /// Set when the match took the bank's date (another month).
  final DateTime? dateBefore;
  final DateTime? dateAfter;

  /// The time goes with the date: the bank's, or none, on its day.
  final String? timeBefore;
  final String? timeAfter;

  /// The bank's text, put in as the memo when the typed row had none.
  final String? memo;
}

/// What an import wrote, for undo and redo: new transactions with their
/// keys, typed rows it matched, and the category it made, if any.
class ImportRecord {
  const ImportRecord({
    required this.added,
    required this.matched,
    this.madeCategory,
    this.uncategorizedCount = 0,
    this.openingMove,
    this.openingId,
    this.asked = const [],
    this.openingFixes = const [],
    this.openingKept,
    this.joined = const [],
    this.doubts = const [],
    this.nextBills = const [],
    this.freed = const {},
    this.revived = const [],
    this.revivedCleared = const [],
  });

  /// Bank keys taken off deleted rows for the typed rows they matched
  /// (#664), by entry: undo gives them back.
  final Map<int, String> freed;

  /// Deleted rows a bank row in the file brought back, as they were (#664):
  /// undo deletes them again.
  final List<int> revived;

  /// Of [revived], the bank's entries that were uncleared and were cleared
  /// when they came back: undo makes them uncleared again.
  final List<int> revivedCleared;

  /// The next bill of each category whose bill a bank row paid, scheduled
  /// as Confirm schedules it: by category, the bills made.
  final List<(int, List<int>)> nextBills;

  /// Transfers made apart where the other account already had a row of
  /// the same money filed under a category: never moved (the person filed
  /// it), said on the popup with Show, as it may be this money twice
  /// (budget review, 2026-11-18, #516).
  final List<TransferDoubt> doubts;

  /// Bank rows a payee said are money moved to another account, whose
  /// other side that account's own file had already brought in and left in
  /// Not categorized: that row became the transfer (#117).
  final List<JoinedImport> joined;

  /// The opening balance's settings ([openingAsOfKey], [openingTakenKey],
  /// [statedBalanceKey]) before and after the import moved it, so undo puts
  /// them back as well as the balance.
  final ({
    int accountId,
    String? asOfBefore,
    String? asOfAfter,
    String? takenBefore,
    String? takenAfter,
    String? statedBefore,
    String? statedAfter,
  })?
  openingKept;
  final Map<int, String> added;

  /// A typed row taken out of the opening balance that took the bank's
  /// amount (Same purchase): the balance put right with it, by account.
  final List<(int, OpeningTake)> openingFixes;

  /// New rows of income to ask about: the expected paycheck, or extra money
  /// (`income_ask.dart`).
  final List<int> asked;

  /// The opening balance made with the rows, when a new account was started
  /// from its bank file.
  final int? openingId;

  /// The opening balance moved before the file's rows, when it was.
  final OpeningMove? openingMove;
  final List<MatchedImport> matched;
  final int? madeCategory;

  /// New rows that went to the holding category (made or found).
  final int uncategorizedCount;
}

/// A row in [accountId] of [amount], dated [date], filed under [category],
/// that may be the money a transfer the import made moved there.
class TransferDoubt {
  const TransferDoubt({
    required this.accountId,
    required this.transactionId,
    required this.date,
    required this.amount,
    required this.category,
  });
  final int accountId, transactionId;
  final DateTime date;
  final int amount;
  final String category;
}

/// A bank row brought in as the other side of a row already in another
/// account ([ImportRecord.joined]): [entryId], in [categoryId] (Not
/// categorized) before, moved to the imported account with the bank's
/// [key], cleared.
class JoinedImport {
  const JoinedImport({
    required this.transactionId,
    required this.entryId,
    required this.categoryId,
    required this.key,
    required this.date,
    required this.amount,
    required this.otherAccountId,
    this.memoBefore,
    this.memoAfter,
  });
  final int transactionId;
  final int entryId;
  final int categoryId;
  final String key;

  /// The account whose row it joined.
  final int otherAccountId;

  /// The row's memo before and after this bank's own words were added to
  /// it, so they aren't lost (budget review, 2026-11-18). Equal when they
  /// were already there.
  final String? memoBefore, memoAfter;

  /// The bank row's day and amount, on the imported account.
  final DateTime date;
  final int amount;
}

/// Rows in Not categorized filed as money moved to another account
/// ([AppDatabase.fileAsTransfers]): [moved] as [AppDatabase.setCategoryMany]
/// returns, and the rows that took the other account's bank row in place
/// of a second copy of it.
class FiledTransfers {
  const FiledTransfers(this.moved, this.joined);
  final Map<int, int> moved;
  final List<FiledJoin> joined;
  int get count => moved.length + joined.length;
}

/// What [AppDatabase.joinTransferSide] did (#655): the row's side on the
/// other account took [key] and [cleared] from [bankEntryId], whose row
/// [otherTransactionId] went.
class TransferJoin {
  const TransferJoin({
    required this.transactionId,
    required this.entryId,
    required this.otherTransactionId,
    required this.bankEntryId,
    required this.key,
    required this.cleared,
  });
  final int transactionId;
  final int entryId;
  final int otherTransactionId;
  final int bankEntryId;
  final String? key;
  final Cleared cleared;
}

/// What [AppDatabase.keepBankSide] did (#659): a transfer whose side in
/// another account held that account's bank row was moved off it (to a
/// category, or to a third account), so the bank's row stayed there as a
/// row of its own, [transactionId], in Not categorized: [entryId] took
/// [key] and the cleared state from [fromEntryId]. [madeCategory] is a Not
/// categorized made for it, which undo takes away again.
class BankSideKept {
  const BankSideKept({
    required this.transactionId,
    required this.entryId,
    required this.fromEntryId,
    required this.key,
    this.madeCategory,
  });
  final int transactionId, entryId, fromEntryId;
  final String key;
  final int? madeCategory;
}

/// A row of this account, [transactionId], whose Not categorized side
/// ([entryId], in [holdingId]) became the other account's side: it took
/// that account's bank row's [key] and cleared state from [bankEntryId],
/// whose transaction [otherTransactionId] was deleted as the second copy.
class FiledJoin {
  const FiledJoin({
    required this.transactionId,
    required this.entryId,
    required this.holdingId,
    required this.otherTransactionId,
    required this.bankEntryId,
    required this.key,
    required this.cleared,
    this.memoBefore,
    this.memoAfter,
  });
  final int transactionId, entryId, holdingId;
  final int otherTransactionId, bankEntryId;
  final String? key;
  final Cleared cleared;
  final String? memoBefore, memoAfter;
}

/// The ledger was changed between being compared with the folder's and
/// being replaced by it. Nothing was replaced.
class ChangedSinceException implements Exception {}

/// What another computer changed can't all be brought into this ledger as
/// it is. Nothing was changed.
class CantCombineException implements Exception {}

/// The ledger was saved by a newer BetterBudget than this one. Nothing was
/// changed.
class NewerLedgerException implements Exception {
  NewerLedgerException(this.version);
  final int version;
  @override
  String toString() => 'NewerLedgerException: saved as version $version';
}

/// The [NewerLedgerException] behind [error], if that is what it is. A
/// ledger opened in Drift's background isolate (every launch on a computer)
/// hands it back inside a [DriftRemoteException], once or twice, and after
/// crossing the isolate perhaps only as its text (#749).
NewerLedgerException? newerLedgerIn(Object? error) {
  for (var e = error, i = 0; e != null && i < 4; i++) {
    if (e is NewerLedgerException) return e;
    if (e is DriftRemoteException) {
      e = e.remoteCause;
      continue;
    }
    final m = RegExp(r'NewerLedgerException: saved as version (\d+)')
        .firstMatch('$e');
    return m == null ? null : NewerLedgerException(int.parse(m.group(1)!));
  }
  return null;
}

class NotFoundException extends DbException {
  NotFoundException(super.problem);
}

/// `20260917-153000`, for backup file names.
String fileStamp(DateTime n) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}${two(n.second)}';
}

/// A plan change, for undo (rule 27): the plan before, the scheduled
/// bills it took away, and the ones it made.
typedef PlanChange = ({
  CategoryPlan? before,
  List<int> removed,
  List<int> made,
});

/// Where a ledger stands on change files ([AppDatabase.syncState]): for
/// every computer the last change of theirs it holds, which ledger it is,
/// and this computer's own last change.
/// What a restore or an erase wrote as this computer's own changes, read
/// as it ran, for its undo ([AppDatabase.revertChanges]): held here, since
/// the log itself is cut once the other computers have it.
typedef OwnChanges = List<ChangeRow>;

typedef SyncState = ({
  Map<String, int> applied,
  String? ledger,
  int lastSeq,
  String? whole,
});

/// What a row two computers would each make on their own is made from
/// ([sharedRowId]): the kind of thing and what tells this one apart.
class SharedKey {
  const SharedKey(this.kind, this.key);
  final String kind;
  final String key;

  /// The key of the [i]th entry of a transaction made under this key.
  SharedKey line(int i) => SharedKey(kind, '$key|$i');
}

@DriftDatabase(
  tables: [
    Accounts,
    Budgets,
    PaySchedules,
    Payees,
    Transactions,
    Entries,
    Reconciliations,
    Preferences,
    BudgetAmounts,
    CategoryPlans,
    CategoryAccountsOff,
    CategoryPaidFrom,
    PayeeRules,
    PayeeRuleAccounts,
    Changes,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'betterbudget',
              native: DriftNativeOptions(
                databasePath: () async =>
                    (await ledgerFileIn(await getApplicationSupportDirectory()))
                        .path,
              ),
            ),
      );

  /// The real app's entry point (ADR 0001): every connection is opened with
  /// [dataKey] applied as the SQLCipher key. A plain file left from before
  /// encryption is converted in place first. Tests and the restore
  /// candidate check open a plain or already-keyed executor directly with
  /// the constructor above instead.
  static Future<AppDatabase> openEncrypted(Uint8List dataKey) async {
    final dir = await getApplicationSupportDirectory();
    final file = await ledgerFileIn(dir);
    await prepareLedgerFile(file, dataKey);
    return AppDatabase(
      driftDatabase(
        name: 'betterbudget',
        native: DriftNativeOptions(
          databasePath: () async => file.path,
          setup: (db) => applyCipherKey(db, dataKey),
        ),
      ),
    );
  }

  /// This computer's id (the one its change file is named by), put here by
  /// the screen once it is known; stamped on each row typed or imported
  /// here ([MadeHow.onComputer]). The name the person sees is looked up by
  /// it (`computer.name.<id>`), so a rename shows on every row. Null before
  /// it is known, and in tests.
  String? thisComputer;

  @override
  int get schemaVersion => 30;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await _ensureApplyingTable();
      await m.createAll();
      await _makeChangeTriggers();
      // A ledger made here is a new one, with an id of its own.
      await setPreference(SyncKeys.ledger, newLedgerId());
    },
    onUpgrade: (m, from, to) async {
      // Opened by an older build than the one that last saved it: refuse,
      // before anything is written. Going on would mark it as the older
      // version while its newer columns stay, and the newer build could
      // then no longer open it (2026-09-30).
      if (from > to) throw NewerLedgerException(from);
      await _backupBeforeUpgrade(from);
      await _ensureApplyingTable();
      // Drift doesn't wrap upgrades; a failure halfway must leave the old
      // version intact so the next launch can try again.
      await transaction(() async {
        if (from < 2) {
          await _addColumnOnce(m, entries, entries.reconciliationId);
          await linkReconciledEntries();
        }
        if (from < 3) await repairReconciledEntries();
        if (from < 4) {
          await _addColumnOnce(m, accounts, accounts.archivedAt);
          await _addColumnOnce(m, accounts, accounts.deletedAt);
        }
        if (from < 5) {
          await _addColumnOnce(m, accounts, accounts.payday);
          await m.createTable(paySchedules);
          await _addColumnOnce(m, transactions, transactions.payScheduleId);
          // Every income row ended the forecast before; nothing changes
          // until the user unmarks one.
          await customStatement(
            "UPDATE accounts SET payday = 1 WHERE type = 'income'",
          );
        }
        if (from < 6) {
          await _addColumnOnce(m, accounts, accounts.role);
          await m.createTable(preferences);
        }
        // Before v5 the table was just made, with the column already.
        if (from >= 5 && from < 7) {
          await _addColumnOnce(m, paySchedules, paySchedules.amount2Minor);
        }
        if (from < 8) {
          await _addColumnOnce(m, entries, entries.importKey);
          await customStatement(
            'CREATE UNIQUE INDEX IF NOT EXISTS entries_import_key '
            'ON entries (import_key)',
          );
          // A key on a transaction goes to the side of the account it names
          // (`a<id>|…`), else its first account side.
          await customStatement(
            'UPDATE entries SET import_key = (SELECT t.import_key FROM '
            'transactions t WHERE t.id = entries.transaction_id) '
            'WHERE id IN (SELECT e.id FROM entries e '
            'JOIN transactions t ON t.id = e.transaction_id '
            "WHERE t.import_key LIKE 'a' || e.account_id || '|%')",
          );
          await customStatement(
            'UPDATE entries SET import_key = (SELECT t.import_key FROM '
            'transactions t WHERE t.id = entries.transaction_id) '
            'WHERE id IN (SELECT MIN(e.id) FROM entries e '
            'JOIN transactions t ON t.id = e.transaction_id '
            'JOIN accounts a ON a.id = e.account_id '
            "WHERE t.import_key IS NOT NULL AND a.type IN ('asset', 'liability') "
            'AND NOT EXISTS (SELECT 1 FROM entries k WHERE '
            'k.transaction_id = e.transaction_id AND k.import_key IS NOT NULL) '
            'GROUP BY e.transaction_id)',
          );
          await customStatement('UPDATE transactions SET import_key = NULL');
        }
        // Before v5 the table was just made, with the column already.
        if (from >= 5 && from < 9) {
          await _addColumnOnce(m, paySchedules, paySchedules.weekendKeep);
        }
        // Drift makes it IF NOT EXISTS, so a relabeled file is safe too.
        if (from < 10) await m.createTable(budgetAmounts);
        if (from < 11) await m.createTable(categoryPlans);
        if (from < 12) {
          await m.createTable(categoryAccountsOff);
          // A category is in one currency now. Until here the whole budget
          // was in one. With amounts assigned, that's the one it began in,
          // and every spending category takes it. With none yet, each
          // takes the currency most of its own rows are in, or the one
          // most open accounts are in (tugrik on a tie). Income too, so
          // one changed to spending later starts out right.
          await customStatement(
            "UPDATE accounts SET currency = COALESCE("
            "(SELECT value FROM preferences WHERE key = 'budget.currency'), "
            // No budget yet: the currency most of its own rows are in.
            "(SELECT e.currency FROM entries e JOIN transactions t ON "
            "t.id = e.transaction_id WHERE e.account_id = accounts.id AND "
            "t.deleted_at IS NULL GROUP BY e.currency ORDER BY COUNT(*) DESC, "
            "e.currency LIMIT 1), "
            "CASE WHEN (SELECT COUNT(*) FROM accounts WHERE type IN "
            "('asset', 'liability') AND deleted_at IS NULL AND archived_at "
            "IS NULL AND currency = 'USD') > (SELECT COUNT(*) FROM accounts "
            "WHERE type IN ('asset', 'liability') AND deleted_at IS NULL AND "
            "archived_at IS NULL AND currency = 'MNT') THEN 'USD' ELSE 'MNT' "
            "END) WHERE type IN ('expense', 'income')",
          );
        }
        if (from < 13) {
          await _oneIncome();
          await incomeCategory();
        }
        if (from < 14) {
          // Two kinds of plan instead of four (rule 27): "save up" is
          // each period, carrying over; a goal is an amount by a date,
          // once. SQLite reads the old row in every SET.
          await _addColumnOnce(m, categoryPlans, categoryPlans.upToMinor);
          await _addColumnOnce(m, categoryPlans, categoryPlans.paidFromId);
          await _addColumnOnce(m, transactions, transactions.planCategoryId);
          await customStatement(
            "UPDATE category_plans SET kind = CASE WHEN kind IN ('spend', "
            "'saveUp') THEN 'each' ELSE 'byDate' END, rollover = CASE WHEN "
            "kind = 'saveUp' THEN 1 ELSE rollover END WHERE kind IN "
            "('spend', 'saveUp', 'dueOn', 'goal')",
          );
        }
        if (from < 15) {
          // How often a dated plan comes: by days, on fixed dates, every
          // payday, and a weekend rule, beside by months (rule 27).
          await _addColumnOnce(m, categoryPlans, categoryPlans.everyDays);
          await _addColumnOnce(m, categoryPlans, categoryPlans.onDates);
          await _addColumnOnce(m, categoryPlans, categoryPlans.payScheduleId);
          await _addColumnOnce(m, categoryPlans, categoryPlans.daysAfterPay);
          await _addColumnOnce(m, categoryPlans, categoryPlans.weekend);
        }
        if (from < 16) {
          // Custom… (owner, 2026-10-05): weekday patterns and an end.
          await _addColumnOnce(m, categoryPlans, categoryPlans.weekdays);
          await _addColumnOnce(m, categoryPlans, categoryPlans.nth);
          await _addColumnOnce(m, categoryPlans, categoryPlans.nthWeekday);
          await _addColumnOnce(m, categoryPlans, categoryPlans.endDate);
          await _addColumnOnce(m, categoryPlans, categoryPlans.endCount);
        }
        if (from < 17) {
          // Two earners (owner, 2026-10-05): a pay can be named, and each
          // set amount is per month or per one pay, its own choice. Budget
          // by pay period used to be the whole budget's; the set amounts
          // keep meaning what they meant, each per that pay.
          await _addColumnOnce(m, paySchedules, paySchedules.name);
          await customStatement(
            "UPDATE category_plans SET pay_schedule_id = (SELECT id FROM "
            'pay_schedules WHERE defines_period = 1 AND deleted_at IS NULL '
            "LIMIT 1) WHERE kind = 'each' AND pay_schedule_id IS NULL AND "
            'EXISTS (SELECT 1 FROM pay_schedules WHERE defines_period = 1 '
            'AND deleted_at IS NULL)',
          );
        }
        if (from < 18) {
          // Cash is its own Type (owner, 2026-10-06), so the sidebar bucket
          // that used to hold both now holds the bank accounts alone. No
          // existing account becomes cash: the user says which is which.
          await customStatement(
            "UPDATE accounts SET sidebar_group = '${LedgerGroups.bank}' "
            "WHERE sidebar_group = 'Cash & bank'",
          );
        }
        if (from < 19) {
          // Payees are a table (ADR 0004 "Payees: the real feature"): what
          // the setting import.rules.<account> held comes over, one rule
          // per entry, and the setting stays for a build that still reads it.
          await m.createTable(payeeRules);
          await m.createTable(payeeRuleAccounts);
          await _carryPayeeRules();
        }
        if (from < 20) {
          // What this computer changes is recorded from here on (ADR 0005,
          // "the way chosen 2026-10-12"). Rows untouched; no ledger id yet:
          // a ledger that may already be shared takes the folder's.
          await m.createTable(changes);
        }
        if (from < 21) {
          // Where a transaction came from (ADR 0005, "Where a row came
          // from"): empty for every row already here.
          await _addColumnOnce(m, transactions, transactions.madeHow);
          await _addColumnOnce(m, transactions, transactions.madeOn);
        }
        if (from < 22) {
          // A category's group and note, and a plan's single periods
          // (#100): empty for everything already here.
          await _addColumnOnce(m, accounts, accounts.budgetGroup);
          await _addColumnOnce(m, accounts, accounts.note);
          await _addColumnOnce(m, categoryPlans, categoryPlans.once);
        }
        if (from < 23) {
          // One account each category is paid from, in place of the
          // accounts it didn't use (#180): worked out from what's here,
          // every category, plan and row kept.
          await _createTableOnce(m, categoryPaidFrom);
          await fillPaidFrom();
        }
        if (from < 24) {
          // A bill twice a month: empty for every plan already here.
          await _addColumnOnce(m, categoryPlans, categoryPlans.monthDays);
        }
        if (from < 25) {
          // Whether a set amount goes out within its period (#404). Every
          // plan already here keeps its amount, its dates and its
          // carry-over answer; this one answer is read from what's stored.
          // Spent each period, which most are, except the Safety net,
          // which is money built up by definition and would otherwise
          // drain the line the first time the app opened.
          //
          // An Up to cap was going to mean built up too, and doesn't: it
          // says when the plan stops asking, which is a sensible thing to
          // set on a spending category ("Transport ₮200,000 a month, up to
          // ₮400,000"). Guessing from it would have taken such a category
          // off the forecast silently — the very bug this fixes — so a
          // capped category keeps the default and the person can say
          // otherwise in its Edit (budget-app review).
          final added = await _addColumnOnce(
            m,
            categoryPlans,
            categoryPlans.spentEach,
          );
          if (added) {
            await customStatement(
              'UPDATE category_plans SET spent_each = 0 WHERE kind = \'each\' '
              'AND category_id IN (SELECT id FROM accounts WHERE role = '
              '\'emergencyFund\')',
            );
          }
        }
        if (from < 26) {
          // A pay can repeat any way a category's How often does (#438).
          // Nine empty columns: every pay already here keeps its rule, its
          // days and its amounts as they are.
          for (final c in [
            paySchedules.everyMonths,
            paySchedules.everyDays,
            paySchedules.onDates,
            paySchedules.monthDays,
            paySchedules.weekdays,
            paySchedules.nth,
            paySchedules.nthWeekday,
            paySchedules.endDate,
            paySchedules.endCount,
          ]) {
            await _addColumnOnce(m, paySchedules, c);
          }
        }
        if (from < 27) {
          // A payee has a name the ledger shows and several spellings,
          // each looked for in its own way (#117, #488). Two columns, both
          // empty for every payee already here: each keeps its words and
          // how they are looked for (read as its one spelling), and no
          // name, so nothing is filed or shown differently.
          await _addColumnOnce(m, payeeRules, payeeRules.shownAs);
          await _addColumnOnce(m, payeeRules, payeeRules.spellings);
          // And a row that shows a name keeps what the bank wrote: empty
          // for every row already here, none of which shows one.
          await _addColumnOnce(m, transactions, transactions.bankPayee);
        }
        if (from < 28) {
          // A count of a cash account is its difference row, which keeps
          // what was counted (#119). Empty on every row already here: no
          // row is a count, so nothing is shown or counted differently.
          await _addColumnOnce(m, transactions, transactions.countedMinor);
        }
        if (from < 29) {
          // Several budgets in one ledger (#675). A table of the budgets
          // made from now on, empty, and a column naming an account's
          // budget, empty on every account and category already here: empty
          // is the first budget, so everything stays where it is and counts
          // as it did.
          await _createTableOnce(m, budgets);
          await _addColumnOnce(m, accounts, accounts.budgetId);
        }
        if (from < 30) {
          // A time on a transaction (#909). Empty on every row already
          // here: when it was typed is known, when it happened isn't, and
          // nothing is counted or matched differently without one.
          await _addColumnOnce(m, transactions, transactions.time);
        }
        // Each trigger names its table's columns: made afresh after every
        // upgrade, whatever it changed.
        await _makeChangeTriggers();
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
      // So an INSERT OR REPLACE over a row fires the delete trigger too,
      // and the log says delete then insert, which is what happened.
      await customStatement('PRAGMA recursive_triggers = ON');
      await _ensureApplyingTable();
      await _ensureChangeTriggers();
    },
  );

  // ---------- the change log ----------

  /// A table this connection alone sees. A row in it while another
  /// computer's changes are applied here, or a whole ledger is put in, keeps
  /// the triggers from recording them as this computer's.
  static const _applyingTable = 'bb_applying';

  Future<void> _ensureApplyingTable() => customStatement(
    'CREATE TEMP TABLE IF NOT EXISTS $_applyingTable (flag INTEGER)',
  );

  /// Runs [body] with the change log held: nothing it writes is recorded.
  /// Inside a transaction, so a failure leaves neither the writes nor the
  /// hold.
  Future<T> _withoutChangeLog<T>(Future<T> Function() body) async {
    // Each hold is its own row, so one inside another releases only itself.
    final token = _holdToken++;
    await customStatement(
      'INSERT INTO temp.$_applyingTable (flag) VALUES (?)',
      [token],
    );
    try {
      return await body();
    } finally {
      await customStatement('DELETE FROM temp.$_applyingTable WHERE flag = ?', [
        token,
      ]);
    }
  }

  var _holdToken = 0;

  static String _triggerName(String table, String op) =>
      'bb_change_${table}_$op';

  /// The triggers that fill [changes]: after every insert, update and delete
  /// on each ledger table, the row before and after as JSON by column name
  /// (by name, since an upgraded file's columns are in another order than a
  /// new one's). Not while [_withoutChangeLog] holds, never for the `sync.*`
  /// settings (each computer's own), and not for an update that changed
  /// nothing. They live in the connection, not the file (TEMP): a trigger
  /// in the file could neither read the hold, which is TEMP, nor let a
  /// later upgrade drop a column it names. Every connection the app opens
  /// gets them in `beforeOpen`; a reader that opens the file raw writes
  /// nothing. Each names only the columns its table really has, in the
  /// order the app declares them: a column an old upgrade left out mustn't
  /// make every write fail at the trigger. Public for the test that checks
  /// every table has its three.
  Future<List<String>> changeTriggerSql() async {
    const guard = 'NOT EXISTS (SELECT 1 FROM temp.$_applyingTable)';
    // Milliseconds since 1970 by this computer's clock, for the screen.
    const at = "CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)";
    final out = <String>[];
    for (final table in allTables) {
      final name = table.actualTableName;
      if (name == changeLogTable) continue;
      final has = {
        for (final r in await customSelect('PRAGMA table_info("$name")').get())
          r.read<String>('name'),
      };
      final columns = [
        for (final c in table.$columns)
          if (has.contains(c.name)) c,
      ];
      String json(Iterable<GeneratedColumn> columns, String row) =>
          'json_object(${[for (final c in columns) "'${c.name}', $row.\"${c.name}\""].join(', ')})';
      String whole(String row) => json(columns, row);
      String key(String row) => json(table.$primaryKey, row);
      String own(String row) => name == 'preferences'
          ? " AND $row.key NOT LIKE '${SyncKeys.prefix}%'"
          : '';
      String record(String pk, String op, String before, String after) =>
          'INSERT INTO main.$changeLogTable (tbl, pk, op, before, after, at_ms, '
          "with_schema) VALUES ('$name', $pk, '$op', $before, $after, $at, "
          '$schemaVersion);';
      out.add(
        'CREATE TEMP TRIGGER IF NOT EXISTS ${_triggerName(name, 'insert')} '
        'AFTER INSERT ON "$name" WHEN $guard${own('NEW')} '
        "BEGIN ${record(key('NEW'), 'insert', 'NULL', whole('NEW'))} END",
      );
      out.add(
        'CREATE TEMP TRIGGER IF NOT EXISTS ${_triggerName(name, 'update')} '
        'AFTER UPDATE ON "$name" WHEN $guard${own('NEW')} '
        'AND ${whole('NEW')} IS NOT ${whole('OLD')} '
        "BEGIN ${record(key('OLD'), 'update', whole('OLD'), whole('NEW'))} END",
      );
      out.add(
        'CREATE TEMP TRIGGER IF NOT EXISTS ${_triggerName(name, 'delete')} '
        'AFTER DELETE ON "$name" WHEN $guard${own('OLD')} '
        "BEGIN ${record(key('OLD'), 'delete', whole('OLD'), 'NULL')} END",
      );
    }
    return out;
  }

  /// The change triggers this connection has.
  Future<List<String>> changeTriggersPresent() async => [
    for (final r in await customSelect(
      "SELECT name FROM sqlite_temp_master WHERE type = 'trigger' "
      "AND name LIKE 'bb_change_%'",
    ).get())
      r.read<String>('name'),
  ];

  /// Drops every change trigger and makes them all again.
  Future<void> _makeChangeTriggers() async {
    for (final name in await changeTriggersPresent()) {
      await customStatement('DROP TRIGGER IF EXISTS temp."$name"');
    }
    for (final sql in await changeTriggerSql()) {
      await customStatement(sql);
    }
  }

  /// Makes the change triggers this connection lacks (all of them, on a
  /// connection just opened). Only once the log's table is there to write
  /// to.
  Future<void> _ensureChangeTriggers() async {
    final sql = await changeTriggerSql();
    if ((await changeTriggersPresent()).length == sql.length) return;
    final hasLog = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(changeLogTable)],
    ).get();
    if (hasLog.isEmpty) return;
    for (final statement in sql) {
      await customStatement(statement);
    }
  }

  /// Records a whole-ledger act in the log, with no rows: since step 5 of
  /// ADR 0005 only another ledger's file restored here ([op] `restore`); a
  /// restore of this ledger and an erase are ordinary changes. A build
  /// before 0.110 also wrote `erase`, which readers still know.
  Future<void> _logMarker(String op) => into(changes).insert(
    ChangesCompanion.insert(
      tbl: '',
      pk: '{}',
      op: op,
      atMs: _now,
      withSchema: schemaVersion,
    ),
  );

  /// Says in the log what the person did in the changes just written (an
  /// erase, a restore of this ledger, or the undo of one), so another
  /// computer can say it in its own words rather than count rows (#451).
  Future<void> _logAct(String act, {bool undone = false, DateTime? made}) =>
      into(changes).insert(
        ChangesCompanion.insert(
          tbl: actTable,
          pk: '{}',
          op: actOp,
          after: Value(
            jsonEncode({
              actKey: act,
              if (undone) actUndoneKey: true,
              if (made != null) actMadeKey: dateKey(dateOnly(made)),
            }),
          ),
          atMs: _now,
          withSchema: schemaVersion,
        ),
      );

  /// This computer's changes after [seq], oldest first. The older ones from
  /// [history].
  Future<List<ChangeRow>> changesSince(int seq) async {
    final here =
        await (select(changes)
              ..where((c) => c.seq.isBiggerThanValue(seq))
              ..orderBy([(c) => OrderingTerm.asc(c.seq)]))
            .get();
    final cut = here.isEmpty
        ? null
        : cutOfNote(here.first.op, here.first.before);
    if (cut == null) return here;
    final older = history?.upTo(cut) ?? const <HistoryFile>[];
    if (older.isEmpty) return here;
    final out = <ChangeRow>[];
    for (final (i, f) in older.indexed) {
      if (f.last <= seq) continue;
      final rows = history!.rows(f);
      // Read as cut after it, from now on.
      if (rows == null) return changesSince(seq);
      for (final (j, r) in rows.indexed) {
        // The note each starts with stands for the file before it.
        if (r.seq > seq &&
            (i == 0 || j > 0 || cutOfNote(r.op, r.before) == null)) {
          out.add(r);
        }
      }
    }
    return [...out, ...here.skip(1)];
  }

  /// This computer's log as from after [cut] ([rowsAfter]), the older changes
  /// read only when some of them are in it.
  Future<List<ChangeRow>> changesFrom(int cut) async => rowsAfter(
    cut >= await logCutHere()
        ? await (select(
            changes,
          )..orderBy([(c) => OrderingTerm.asc(c.seq)])).get()
        : await changesSince(0),
    cut,
  );

  /// The older of this computer's changes, beside the file ([OwnHistory]);
  /// null in a ledger that keeps them all in its own (tests).
  OwnHistory? history;

  /// The files of [history] that this log goes on from.
  Future<List<HistoryFile>> _older() async =>
      history?.upTo(await logCutHere()) ?? const [];

  /// Moves the changes up to [to] out of the file, into [history]. Only what
  /// the shared folder's ledger holds, so that a ledger parted from those
  /// files is a log cut there, no worse. True when some were moved.
  Future<bool> moveOlderChanges(int to) async {
    final history = this.history;
    final cut = await logCutHere();
    if (history == null || to <= cut) return false;
    Future<List<ChangeRow>> upTo() =>
        (select(changes)
              ..where((c) => c.seq.isSmallerOrEqualValue(to))
              ..orderBy([(c) => OrderingTerm.asc(c.seq)]))
            .get();
    final log = await upTo();
    if (log.lastOrNull?.seq != to ||
        log.first.op == appliedMarkerOp && log.length == 1) {
      return false;
    }
    // Another log's (the folder's ledger was taken, or an older file put
    // back), or left when a move was cut short.
    await history.dropPast(cut);
    await history.keep(log);
    await transaction(() async {
      // The log may have been begun again meanwhile.
      if (!listEquals(await upTo(), log)) return;
      await _cutLog(to);
    });
    return await logCutHere() == to;
  }

  /// About how many bytes the changes in this file take.
  Future<int> logSize() async => (await customSelect(
    "SELECT COALESCE(SUM(LENGTH(COALESCE(before, '')) + "
    "LENGTH(COALESCE(after, ''))), 0) AS n FROM $changeLogTable",
  ).getSingle()).read<int>('n');

  /// Gives back the room deleted rows took, once it is most of the file.
  Future<void> shrinkIfMostlyEmpty() async {
    Future<int> of(String pragma) async =>
        (await customSelect('PRAGMA $pragma').getSingle()).data.values.first
            as int;
    final free = await of('freelist_count');
    if (free * await of('page_size') < 1 << 20 ||
        free * 2 < await of('page_count')) {
      return;
    }
    await customStatement('VACUUM');
    await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
  }

  /// The last change recorded here; 0 when none. From the table's own
  /// counter, which a cleared log keeps (a ledger taken whole from the
  /// folder): the numbers go on, and the vector's entry for this computer
  /// never goes down.
  Future<int> lastChangeSeq() async => (await customSelect(
    'SELECT COALESCE((SELECT seq FROM sqlite_sequence '
    "WHERE name = '$changeLogTable'), 0) AS n",
  ).getSingle()).read<int>('n');

  /// This computer's answers to questions about things both computers
  /// changed, oldest first ([Resolution]s as logged).
  Future<List<ChangeRow>> resolves() async => [
    for (final c in await changesSince(0))
      if (c.op == 'resolve') c,
  ];

  /// Which computer this file's log and its numbers are, and the machine it
  /// was on, as [CloudFolder] last wrote it; null for a file no computer has
  /// said this of (#865). It belongs to the file, as the log does: a ledger
  /// put in or taken from the folder leaves it as it is.
  ///
  /// Kept as a view with one fixed row. Not a setting, which goes with the
  /// ledger's rows, and not a table: every build counts each table of a file
  /// as part of the ledger ([ledgerTables]), so one here would make builds
  /// before this read the folder's ledger as changed by hand.
  Future<({String id, String? machine})?> logOwner() async {
    final there = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'view' AND name = ?",
      variables: [Variable.withString(_logOwnerView)],
    ).get();
    if (there.isEmpty) return null;
    final row = await customSelect('SELECT id, machine FROM $_logOwnerView')
        .getSingle();
    return (id: row.read<String>('id'), machine: row.read<String?>('machine'));
  }

  Future<void> setLogOwner(String id, String? machine) => transaction(() async {
    // A view takes no bound values.
    String text(String? v) =>
        v == null ? 'NULL' : "'${v.replaceAll("'", "''")}'";
    await customStatement('DROP VIEW IF EXISTS $_logOwnerView');
    await customStatement(
      'CREATE VIEW $_logOwnerView AS '
      'SELECT ${text(id)} AS id, ${text(machine)} AS machine',
    );
  });

  static const _logOwnerView = 'log_owner';

  /// The first change still in the log; 0 when none.
  Future<int> firstChangeSeq() async {
    if ((await _older()).firstOrNull case final f?) {
      return f.cut > 0 ? f.cut : f.first;
    }
    return (await customSelect(
      'SELECT COALESCE(MIN(seq), 0) AS n FROM $changeLogTable',
    ).getSingle()).read<int>('n');
  }

  /// The last change dropped from the log ([compactChanges]); 0 when none
  /// was. What came up to it is in the folder's ledger and nowhere else for
  /// whoever hasn't read it.
  Future<int> logCutAt() async {
    final here = await logCutHere();
    // By their names: one that can't be read just now wasn't dropped.
    final first = history?.named(here).firstOrNull;
    if (first == null) return here;
    final read = (await _older()).firstOrNull;
    return read?.first == first.first ? read!.cut : first.first - 1;
  }

  /// Where the log in this file starts after, the changes before in [history] or
  /// nowhere.
  Future<int> logCutHere() async {
    final first = await customSelect(
      'SELECT op, before FROM $changeLogTable ORDER BY seq LIMIT 1',
    ).getSingleOrNull();
    if (first == null) return 0;
    return cutOfNote(first.read<String>('op'), first.read<String?>('before')) ??
        0;
  }

  /// Whether an erase, a restore, or the undo of one is in the log after
  /// [seq]: the whole ledger is another one since.
  Future<bool> actedSince(int seq) async =>
      (await _older()).any((f) => f.acts.any((s) => s > seq)) ||
      await _actedHere(seq);

  Future<bool> _actedHere(int seq) async => (await customSelect(
    'SELECT EXISTS(SELECT 1 FROM $changeLogTable WHERE seq > ? '
    "AND op IN ('$actOp', 'restore', 'erase')) AS n",
    variables: [Variable.withInt(seq)],
  ).getSingle()).read<bool>('n');

  /// Drops this computer's changes up to [cut] from its log, once every
  /// computer that reads them, and the folder's ledger, holds them (ADR
  /// 0005 step 5, compaction): the log, and so the change file, keeps only
  /// what someone may still need. In their place one row stays at [cut], a
  /// note of what this computer had applied of the others by then
  /// ([appliedMarkerOp], the last such note's vector), saying where the
  /// log was cut ([cutOfNote]): a reader still knows what the writer had
  /// seen of it, and the file says its changes start after [cut]. Nothing
  /// of the ledger's rows changes. False when there was nothing to drop.
  Future<bool> compactChanges(int cut) async {
    final before = await logCutAt();
    final here = await logCutHere();
    final dropped = cut >= here && await _cutLog(cut);
    await history?.dropUpTo(min(cut, max(here, await logCutHere())));
    return dropped || await logCutAt() > before;
  }

  Future<bool> _cutLog(int cut) => transaction(() async {
    final last = await lastChangeSeq();
    if (cut > last) cut = last;
    if (cut <= 0) return false;
    final dropped = (await customSelect(
      'SELECT COUNT(*) AS n FROM $changeLogTable WHERE seq < ? '
      'OR (seq = ? AND NOT (op = ? AND before LIKE ?))',
      variables: [
        Variable.withInt(cut),
        Variable.withInt(cut),
        Variable.withString(appliedMarkerOp),
        Variable.withString('{"$cutKey":%'),
      ],
    ).getSingle()).read<int>('n');
    if (dropped == 0) return false;
    final note = await customSelect(
      'SELECT after FROM $changeLogTable WHERE op = ? AND seq <= ? '
      'ORDER BY seq DESC LIMIT 1',
      variables: [Variable.withString(appliedMarkerOp), Variable.withInt(cut)],
    ).getSingleOrNull();
    await customStatement('DELETE FROM $changeLogTable WHERE seq <= ?', [cut]);
    await customStatement(
      'INSERT INTO $changeLogTable '
      '(seq, tbl, pk, op, before, after, at_ms, with_schema) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        cut,
        appliedMarkerTable,
        '{}',
        appliedMarkerOp,
        jsonEncode({cutKey: cut}),
        note?.read<String?>('after') ?? '{}',
        _now,
        schemaVersion,
      ],
    );
    return true;
  });

  /// v13 (rule 30): every income category becomes the one Income. Their
  /// rows and pay schedules move to it; the names go.
  Future<void> _oneIncome() async {
    final all = await customSelect(
      "SELECT id FROM accounts WHERE type = 'income' ORDER BY "
      'deleted_at IS NOT NULL, archived_at IS NOT NULL, id',
    ).get();
    // A spending category that has Income's name gives it up.
    await customStatement(
      "UPDATE accounts SET name = name || ' (spending)' WHERE type = "
      "'expense' AND name IN ('Income', 'income', 'Орлого', 'орлого')",
    );
    if (all.isEmpty) return;
    final keep = all.first.read<int>('id');
    await customStatement(
      'UPDATE accounts SET name = ?, archived_at = NULL, deleted_at = NULL '
      'WHERE id = ?',
      [incomeAccountName, keep],
    );
    const others =
        "(SELECT id FROM accounts WHERE type = 'income' AND id <> ?)";
    // What pointed at a category that's going: when it counts from, and
    // the loan paid out of it.
    await customStatement(
      "DELETE FROM preferences WHERE key IN (SELECT 'budget.from.' || id "
      "FROM accounts WHERE id IN $others) OR (key LIKE 'budget.loan.%' "
      'AND value IN (SELECT CAST(id AS TEXT) FROM accounts WHERE id IN '
      '$others))',
      [keep, keep],
    );
    await customStatement(
      'UPDATE entries SET account_id = ? WHERE account_id IN $others',
      [keep, keep],
    );
    await customStatement(
      'UPDATE pay_schedules SET category_id = ? WHERE category_id IN $others',
      [keep, keep],
    );
    // What a category held while it was a spending one.
    for (final t in ['budget_amounts', 'category_plans']) {
      await customStatement(
        "DELETE FROM $t WHERE category_id IN "
        "(SELECT id FROM accounts WHERE type = 'income')",
      );
    }
    for (final t in ['category_accounts_off', 'category_paid_from']) {
      await customStatement(
        'DELETE FROM $t WHERE category_id IN '
        "(SELECT id FROM accounts WHERE type = 'income')",
      );
    }
    await customStatement(
      "DELETE FROM accounts WHERE type = 'income' AND id <> ?",
      [keep],
    );
  }

  /// v19: each account's remembered payees, from the setting an older
  /// build kept them in, as rows. The id is the same on every computer
  /// that carries the same setting over, so two ledgers upgraded apart hold
  /// one rule, not two. One whose category or account is gone is left.
  Future<void> _carryPayeeRules() async {
    final prefs = await customSelect(
      "SELECT key, value FROM preferences WHERE key LIKE 'import.rules.%'",
    ).get();
    if (prefs.isEmpty) return;
    Future<bool> exists(String table, int id) async => (await customSelect(
      'SELECT 1 FROM $table WHERE id = ?',
      variables: [Variable.withInt(id)],
    ).get()).isNotEmpty;
    // A rule kept before names were: its capitals from a payee of the
    // ledger that starts with it.
    final payeeNames = [
      for (final r in await customSelect(
        'SELECT name FROM payees ORDER BY name',
      ).get())
        r.read<String>('name'),
    ];
    for (final p in prefs) {
      final accountId = int.tryParse(
        p.read<String>('key').substring('import.rules.'.length),
      );
      if (accountId == null || !await exists('accounts', accountId)) continue;
      for (final rule in PayeeRule.decode(p.read<String>('value'))) {
        final words = payeeWords(rule.starts);
        // One whose category is gone (or deleted) is left behind.
        if (words.isEmpty ||
            (await customSelect(
              'SELECT 1 FROM accounts WHERE id = ? AND deleted_at IS NULL',
              variables: [Variable.withInt(rule.categoryId)],
            ).get()).isEmpty) {
          continue;
        }
        var payId = rule.payId;
        if (payId != null && !await exists('pay_schedules', payId)) {
          payId = null;
        }
        var name = rule.name;
        if (name == null) {
          for (final n in payeeNames) {
            if (n.length >= rule.starts.length &&
                payeeWords(n.substring(0, rule.starts.length)) == words) {
              name = n.substring(0, rule.starts.length);
              break;
            }
          }
        }
        final id = carriedRuleId(accountId, rule.starts);
        await customStatement(
          'INSERT OR IGNORE INTO payee_rules (id, words, name, anywhere, '
          'category_id, pay_schedule_id, created_at) VALUES (?, ?, ?, 0, ?, '
          '?, 0)',
          [id, words, name ?? rule.starts, rule.categoryId, payId],
        );
        await customStatement(
          'INSERT OR IGNORE INTO payee_rule_accounts (rule_id, account_id) '
          'VALUES (?, ?)',
          [id, accountId],
        );
      }
    }
  }

  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// Adds [column] unless [table] has it already: an upgrade that ran, or a
  /// file an older build relabeled, mustn't stop the ledger opening.
  /// [table], unless it's there already (a file taken back to an older
  /// version in a test keeps a table added later).
  Future<void> _createTableOnce(Migrator m, TableInfo table) async {
    final have = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable(table.actualTableName)],
    ).get();
    if (have.isEmpty) await m.createTable(table);
  }

  /// True when it added the column; false when the file already had it,
  /// so an upgrade that fills a new column from what's stored fills it
  /// once and never writes over an answer already there.
  Future<bool> _addColumnOnce(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final have = await customSelect(
      'PRAGMA table_info("${table.actualTableName}")',
    ).get();
    if (have.any((r) => r.read<String>('name') == column.name)) return false;
    await m.addColumn(table, column);
    return true;
  }

  /// Copies the database next to itself before a schema upgrade, e.g.
  /// `Ledger.before-v3-from-v2-20260917-153000.betterbudget`. In-memory
  /// databases (tests) have no file and are skipped. VACUUM INTO can't run
  /// inside a transaction, so this comes first.
  Future<void> _backupBeforeUpgrade(int from) async {
    final path = await filePath();
    if (path == null) return;
    final base = withoutLedgerExtension(path);
    await copyTo(
      '$base.before-v$schemaVersion-from-v$from-${fileStamp(DateTime.now())}.$ledgerExtension',
    );
  }

  /// The database file, or null for an in-memory database.
  Future<String?> filePath() async {
    final rows = await customSelect('PRAGMA database_list').get();
    final path = rows
        .where((r) => r.read<String>('name') == 'main')
        .map((r) => r.read<String>('file'))
        .firstOrNull;
    return path == null || path.isEmpty ? null : path;
  }

  /// A consistent copy of everything, written to [path] (which must not
  /// exist). Safe while the app is open: SQLite takes a snapshot.
  Future<void> copyTo(String path) => customStatement('VACUUM INTO ?', [path]);

  /// What the ledger holds now as a digest, with the seal and the computers'
  /// counts it carries (ADR 0005, "Never write blind"), read in one go. A
  /// digest that isn't the seal means it was changed since it was last
  /// written to a folder or taken from one.
  Future<
    ({String digest, String shared, String? seal, SyncComputers computers})
  >
  sealState() => transaction(() async {
    final (:digest, :shared) = await ledgerDigests(
      (sql) async => [for (final r in await customSelect(sql).get()) r.data],
    );
    final prefs = await _syncPrefs();
    return (
      digest: digest,
      shared: shared,
      seal: prefs[SyncKeys.seal],
      computers: SyncComputers.parse(prefs[SyncKeys.computers]),
    );
  });

  /// The `sync.*` preferences as they are stored.
  Future<Map<String, String>> _syncPrefs() async => {
    for (final p in await (select(
      preferences,
    )..where((p) => p.key.like('${SyncKeys.prefix}%'))).get())
      p.key: p.value,
  };

  /// Makes this ledger one of its own before a phone on its own moves it to
  /// a folder (#534 piece 4): a ledger restored from a backup still carries
  /// the id of the ledger it was taken from, and its computers' counts and
  /// what was applied of them, and in a folder would be taken for that
  /// ledger. Until [me] has written it to a folder it gets a new id and
  /// those settings go; once [me] has (a move, then moved back), it is left
  /// as it is, so a move undone and done again finds its own file in the
  /// folder, whoever has opened it there since. Returns whether it changed
  /// anything.
  Future<bool> becomeItsOwnLedger(String me) => transaction(() async {
    final prefs = await _syncPrefs();
    final written = SyncComputers.parse(prefs[SyncKeys.computers]).counters;
    if (written.containsKey(me)) return false;
    await _withoutChangeLog(() async {
      await customStatement(
        'DELETE FROM main.preferences WHERE key IN (?, ?, ?, ?, ?)',
        [
          SyncKeys.computers,
          SyncKeys.applied,
          SyncKeys.seal,
          SyncKeys.saved,
          SyncKeys.whole,
        ],
      );
    });
    await setPreference(SyncKeys.ledger, newLedgerId());
    return true;
  });

  /// Seals the ledger as [computer] is about to write it over a folder's
  /// file that carries the counts [over]: its own count goes up by one and
  /// [over] is folded in, so the file written is ahead of the one it
  /// replaces. A ledger not changed since its seal, and already level with
  /// or ahead of [over], is left as it is.
  ///
  /// [applied] and [ledger] are the folder ledger's, where one was there:
  /// the vector is merged by the highest of each, and a ledger that has no
  /// id yet takes the folder's, never inventing a second. [wholeToken] marks
  /// the file as written whole by the older look ([SyncKeys.whole]); null
  /// clears the mark.
  Future<void> sealAs(
    String computer, {
    String? name,
    required DateTime at,
    Counters over = const {},
    Map<String, int> applied = const {},
    String? ledger,
    String? wholeToken,
  }) => transaction(() async {
    final now = await sealState();
    final standing = compareCounters(now.computers.counters, over);
    final prefs = await _syncPrefs();
    final was = parseApplied(prefs[SyncKeys.applied]);
    final merged = {...was};
    for (final e in applied.entries) {
      if (e.key != computer && e.value > (merged[e.key] ?? 0)) {
        merged[e.key] = e.value;
      }
    }
    merged[computer] = await lastChangeSeq();
    final vector = encodeApplied(merged);
    if (now.seal == now.digest &&
        (standing == Standing.same || standing == Standing.mineAhead) &&
        vector == prefs[SyncKeys.applied] &&
        prefs[SyncKeys.whole] == wholeToken &&
        prefs[SyncKeys.ledger] != null) {
      return;
    }
    await setPreference(
      SyncKeys.computers,
      now.computers.writtenBy(computer, name, over).encode(),
    );
    // What the file written holds, in change files' terms (step 3): every
    // change of this computer's, and of the others' what was applied.
    await setPreference(SyncKeys.applied, vector);
    if (prefs[SyncKeys.ledger] == null) {
      await setPreference(SyncKeys.ledger, ledger ?? newLedgerId());
    }
    await setPreference(SyncKeys.whole, wholeToken);
    await setPreference(SyncKeys.seal, now.digest);
    await setPreference(
      SyncKeys.saved,
      jsonEncode({'by': computer, 'at': at.toIso8601String()}),
    );
  });

  /// The folder's ledger holds the very rows this one does, sealed, with
  /// counts level with or ahead of this one's: this ledger takes those
  /// counts and that seal as its own. Nothing is done unless the rows still
  /// give [digest].
  Future<void> adoptSeal(
    SyncComputers theirs,
    String digest, {
    Map<String, int> applied = const {},
    String? ledger,
  }) => transaction(() async {
    final now = await sealState();
    if (now.digest != digest) return;
    // The same rows: where the folder's file stands on change files is
    // where this ledger stands (step 3), and it is that ledger.
    final prefs = await _syncPrefs();
    final mine = parseApplied(prefs[SyncKeys.applied]);
    final merged = {...mine};
    for (final e in applied.entries) {
      if (e.value > (merged[e.key] ?? 0)) merged[e.key] = e.value;
    }
    if (encodeApplied(merged) != encodeApplied(mine) ||
        (merged.isNotEmpty && prefs[SyncKeys.applied] == null)) {
      await setPreference(SyncKeys.applied, encodeApplied(merged));
      await _noteApplied(merged);
    }
    if (ledger != null && prefs[SyncKeys.ledger] != ledger) {
      await setPreference(SyncKeys.ledger, ledger);
    }
    final joined = now.computers.joined(theirs).encode();
    if (now.seal == digest && now.computers.encode() == joined) return;
    await setPreference(SyncKeys.computers, joined);
    await setPreference(SyncKeys.seal, digest);
  });

  /// What the ledger holds now and where it stands on change files (ADR
  /// 0005, step 3), read in one go: its digest, for every computer the last
  /// change of theirs it holds, which ledger it is, and this computer's own
  /// last change.
  Future<SyncState> syncState() => transaction(() async {
    final prefs = await _syncPrefs();
    return (
      applied: parseApplied(prefs[SyncKeys.applied]),
      ledger: prefs[SyncKeys.ledger],
      lastSeq: await lastChangeSeq(),
      whole: prefs[SyncKeys.whole],
    );
  });

  /// Records that every change of [computer]'s up to [seq] is in this
  /// ledger. Never goes down.
  Future<void> markApplied(String computer, int seq) => transaction(() async {
    final now = parseApplied((await _syncPrefs())[SyncKeys.applied]);
    if ((now[computer] ?? 0) >= seq) return;
    await setPreference(
      SyncKeys.applied,
      encodeApplied({...now, computer: seq}),
    );
  });

  /// Writes down in this computer's log what it has applied of the others
  /// from here on (op `applied`, the vector as `after`; ADR 0005 step 4,
  /// from the reviews): a reader of its change file then knows, for each
  /// change, which of the reader's own versions the writer had seen when
  /// it made it, rather than guessing from equal values. No row of the
  /// ledger is touched; `combine` and the fold pass over it.
  Future<void> _noteApplied(Map<String, int> vector) => into(changes).insert(
    ChangesCompanion.insert(
      tbl: appliedMarkerTable,
      pk: '{}',
      op: appliedMarkerOp,
      after: Value(encodeApplied(vector)),
      atMs: _now,
      withSchema: schemaVersion,
    ),
  );

  /// Every row this ledger holds, as [combine] compares them.
  Future<LedgerRows> allRows() => transaction(
    () => ledgerRows(
      (sql) async => [for (final r in await customSelect(sql).get()) r.data],
    ),
  );

  /// Makes the changes [combine] worked out (ADR 0005, "Combine"): what
  /// another computer changed, brought into this ledger, all of it or none.
  /// Nothing is done unless the rows still give [onlyIfDigest], what they
  /// were when the changes were worked out ([ChangedSinceException]). A
  /// change that would leave a transaction not adding up, a row naming one
  /// that is gone, or two rows where there may be one, stops all of it with
  /// a [CantCombineException].
  ///
  /// [resolutions] are what the person chose for the things both changed,
  /// written into this computer's own log so the other computers take the
  /// answer; [applied] says whose changes, up to which, this brings in.
  Future<void> applyCombined(
    List<RowOp> ops, {
    required String onlyIfDigest,
    List<Resolution> resolutions = const [],
    ({String computer, int seq})? applied,
    Map<String, int> vector = const {},
    bool rowsCame = true,
  }) async {
    try {
      await transaction(() async {
        if ((await sealState()).digest != onlyIfDigest) {
          throw ChangedSinceException();
        }
        // Another computer's changes, not this one's: kept out of the log.
        await _withoutChangeLog(() => _applyOps(ops));
        // What is applied, written down before the answers: they were
        // made knowing it. [vector]: the folder's whole ledger came in (the
        // catch-up, step 5), holding each computer's changes up to there.
        final now = parseApplied((await _syncPrefs())[SyncKeys.applied]);
        final next = {...now};
        for (final e in {
          ...vector,
          if (applied != null) applied.computer: applied.seq,
        }.entries) {
          if ((next[e.key] ?? 0) < e.value) next[e.key] = e.value;
        }
        if (next.entries.any((e) => (now[e.key] ?? 0) < e.value)) {
          await setPreference(SyncKeys.applied, encodeApplied(next));
          // Only when rows came: a batch of nothing but these notes
          // tells nothing more, and the two would note each other's
          // notes for ever.
          if (rowsCame) await _noteApplied(next);
        }
        for (final r in resolutions) {
          await into(changes).insert(
            ChangesCompanion.insert(
              tbl: r.table,
              pk: jsonEncode(r.key),
              // Told apart from this computer's own changes: the other's
              // fold takes it as an answer, and two answers that crossed
              // are known as such.
              op: 'resolve',
              before: Value(r.before == null ? null : jsonEncode(r.before)),
              after: Value(r.after == null ? null : jsonEncode(r.after)),
              atMs: _now,
              withSchema: schemaVersion,
            ),
          );
        }
        // A row typed before its maker heard its account was moved to
        // another budget (#719).
        if (rowsCame) await refileAcrossBudgets();
      });
    } on ChangedSinceException {
      rethrow;
    } on CantCombineException {
      rethrow;
    } on Object catch (e) {
      // A rule of the tables themselves (one payee per name, one row per
      // bank row): the two can't both stand.
      debugPrint('Combining was refused by the ledger: ${e.runtimeType}');
      throw CantCombineException();
    } finally {
      markTablesUpdated(allTables);
    }
  }

  Future<void> _applyOps(List<RowOp> ops) async {
    String q(String name) => '"$name"';
    // Checked when the whole of it is in, not row by row.
    await customStatement('PRAGMA defer_foreign_keys = ON');
    String where(Row key) => key.keys.map((c) => '${q(c)} IS ?').join(' AND ');
    for (final table in combineOrder.reversed) {
      for (final op in ops) {
        if (op.table != table || op.row != null) continue;
        await customStatement(
          'DELETE FROM ${q(table)} WHERE ${where(op.key)}',
          op.key.values.toList(),
        );
      }
    }
    // A bank row's key moving from one entry to another (#664) would clash
    // halfway through the changes below: cleared first in the entries that
    // change it, then set, as a whole ledger is put in.
    for (final op in ops) {
      final row = op.row;
      if (op.table != 'entries' || row == null || op.insert) continue;
      if (!row.containsKey('import_key')) continue;
      await customStatement(
        'UPDATE "entries" SET import_key = NULL WHERE ${where(op.key)} '
        'AND import_key IS NOT ?',
        [...op.key.values, row['import_key']],
      );
    }
    for (final table in combineOrder) {
      for (final op in ops) {
        final row = op.row;
        if (op.table != table || row == null) continue;
        final columns = row.keys.toList();
        if (op.insert) {
          await customStatement(
            'INSERT INTO ${q(table)} (${columns.map(q).join(', ')}) '
            'VALUES (${columns.map((_) => '?').join(', ')})',
            row.values.toList(),
          );
        } else {
          await customStatement(
            'UPDATE ${q(table)} SET '
            '${columns.map((c) => '${q(c)} = ?').join(', ')} '
            'WHERE ${where(op.key)}',
            [...row.values, ...op.key.values],
          );
        }
      }
    }
    if ((await customSelect('PRAGMA foreign_key_check').get()).isNotEmpty ||
        (await customSelect(unbalancedSql).get()).isNotEmpty) {
      throw CantCombineException();
    }
  }

  /// Transactions that don't sum to zero or have fewer than two entries.
  /// Every write refuses to leave one (ADR 0003); a restored file must too.
  /// Each currency adds up to zero on its own, as every write checks.
  static const unbalancedSql =
      'SELECT transaction_id FROM entries GROUP BY transaction_id '
      'HAVING COUNT(*) < 2 '
      'UNION SELECT transaction_id FROM entries '
      'GROUP BY transaction_id, currency HAVING SUM(amount_minor) != 0';

  /// Replaces every row with the rows in the database file at [path], in one
  /// transaction, while the app keeps this connection open. The file must
  /// already be at this schema version (open it with an [AppDatabase] first,
  /// which upgrades it). A file whose rows break a reference or leave a
  /// transaction unbalanced is refused and nothing changes. Watchers see the
  /// new ledger straight away.
  ///
  /// [sourceKeyBind] is the value to bind to `ATTACH ... KEY ?`: the raw-key
  /// literal (`x'...'`, from `rawKeyLiteral` in `keys.dart`) when [path] is
  /// SQLCipher-encrypted with this app's data key, `''` when it's a plain
  /// file. Once
  /// this connection has cipher pragmas set (the real, encrypted app),
  /// attaching with no `KEY` clause at all fails outright, even for a
  /// genuinely plain file — verified against the linked SQLite3 Multiple
  /// Ciphers build. Leave it null only when this connection itself has no
  /// cipher configured (tests, and any other plain executor).
  ///
  /// The ledger put in is a change a person made here (a restore, or its
  /// undo). When it is this same ledger (the file's `sync.ledger` is this
  /// one's, or either has none) it goes in as ordinary changes (ADR 0005,
  /// step 5, second part): each row that differs is deleted, changed or
  /// added with the change log on, so the other computers take it as they
  /// take any edit, and every `sync.*` setting here (the ledger's id, what
  /// this computer has applied, the seal) stays as it is. Another ledger's
  /// file is put in whole, as before: its rows and id, this ledger's counts,
  /// no seal, and a `restore` marker in the log, which the other computers
  /// ask the whole-ledger question about. [fromFolder] is neither: the
  /// folder's own ledger taken in as it is.
  ///
  /// [onlyIfDigest]: what this ledger held when it was found to have
  /// nothing the folder's lacks. Checked inside the same write: a change
  /// made here since (a click while the folder's was being read) and
  /// nothing is replaced, with a [ChangedSinceException].
  Future<OwnChanges?> replaceAllFrom(
    String path, {
    String? sourceKeyBind,
    bool fromFolder = false,
    String? onlyIfDigest,
    bool whole = false,
    DateTime? madeAt,
  }) async {
    const parentsFirst = [
      // An account names its budget (#675).
      'budgets',
      'accounts',
      'pay_schedules',
      'payees',
      'transactions',
      'reconciliations',
      'entries',
      'preferences',
      'budget_amounts',
      'category_plans',
      'category_accounts_off',
      'category_paid_from',
      'payee_rules',
      'payee_rule_accounts',
    ];
    // A table added to the schema must be added here, or a restore drops it.
    // The change log is this computer's own and stays.
    assert(
      {for (final t in allTables) t.actualTableName}
              .containsAll(parentsFirst) &&
          allTables.length == parentsFirst.length + 1,
      'replaceAllFrom is missing a table',
    );
    try {
      if (sourceKeyBind == null) {
        await customStatement('ATTACH DATABASE ? AS src', [path]);
      } else {
        await customStatement('ATTACH DATABASE ? AS src KEY ?', [
          path,
          sourceKeyBind,
        ]);
      }
    } on Object catch (e) {
      // The error's text would include the bound key.
      throw CipherException(
        'Couldn’t open the backup to restore (${e.runtimeType})',
      );
    }
    try {
      return await transaction(() async {
        if (onlyIfDigest != null &&
            (await sealState()).digest != onlyIfDigest) {
          throw ChangedSinceException();
        }
        final before = await _syncPrefs();
        final had = SyncComputers.parse(before[SyncKeys.computers]);
        if (!fromFolder && !whole && await _sameLedgerAsSrc()) {
          final from = await lastChangeSeq() + 1;
          await _putInAsChanges(parentsFirst);
          await customStatement('DELETE FROM main.preferences WHERE key = ?', [
            SyncKeys.told,
          ]);
          final unbalanced = await customSelect(unbalancedSql).get();
          if (unbalanced.isNotEmpty) {
            throw UnbalancedTransactionException(
              unbalanced.first.read<int>('transaction_id'),
              0,
            );
          }
          // Said to the others by its backup's day; a whole restore put
          // back by its undo has none, and is said as its rows.
          if (madeAt != null) await _logAct(actRestore, made: madeAt);
          return changesSince(from - 1);
        }
        // A whole ledger put in isn't row-by-row changes of this
        // computer's: the log is held, and one marker says what happened
        // (the folder's own ledger taken in is nothing of this computer's,
        // and makes the log so far nobody's to take: the folder's ledger
        // holds what of it was ever written there; AUTOINCREMENT keeps the
        // numbers going on from where they were).
        await _withoutChangeLog(() async {
          if (fromFolder) await delete(changes).go();
          for (final t in parentsFirst.reversed) {
            await customStatement('DELETE FROM main.$t');
          }
          for (final t in parentsFirst) {
            final columns = (await customSelect(
              'PRAGMA main.table_info($t)',
            ).get()).map((r) => '"${r.read<String>('name')}"').join(', ');
            await customStatement(
              'INSERT INTO main.$t ($columns) SELECT $columns FROM src.$t',
            );
          }
        });
        if (!fromFolder) await _logMarker('restore');
        // What a popup said of the ledger that was here, or of the one put
        // in, is no part of this one.
        await customStatement('DELETE FROM main.preferences WHERE key = ?', [
          SyncKeys.told,
        ]);
        // What this device shows of a page is its own, not the one's whose
        // ledger came in (#873).
        for (final key in SyncKeys.shown) {
          await customStatement('DELETE FROM main.preferences WHERE key = ?', [
            key,
          ]);
          if (before[key] case final mine?) {
            await customStatement(
              'INSERT INTO main.preferences (key, value) VALUES (?, ?)',
              [key, mine],
            );
          }
        }
        // The folder's ledger holds the others' changes it says it has:
        // written down, so what this computer changes from here is known
        // to have seen them (step 4).
        if (fromFolder) {
          final v = parseApplied((await _syncPrefs())[SyncKeys.applied]);
          if (v.isNotEmpty) await _noteApplied(v);
        }
        // A computer's count never goes down: the counts this ledger had
        // are folded into the ones that came, from the folder or not.
        {
          final kept = SyncComputers.parse(
            (await _syncPrefs())[SyncKeys.computers],
          ).joined(had);
          if (!fromFolder) {
            await customStatement(
              'DELETE FROM main.preferences WHERE key IN (?, ?)',
              [SyncKeys.seal, SyncKeys.saved],
            );
          }
          if (kept.counters.isNotEmpty) {
            await customStatement(
              'INSERT OR REPLACE INTO main.preferences (key, value) '
              'VALUES (?, ?)',
              [SyncKeys.computers, kept.encode()],
            );
          }
        }
        final unbalanced = await customSelect(unbalancedSql).get();
        if (unbalanced.isNotEmpty) {
          throw UnbalancedTransactionException(
            unbalanced.first.read<int>('transaction_id'),
            0,
          );
        }
        return null;
      });
    } finally {
      try {
        await customStatement('DETACH DATABASE src');
      } catch (e) {
        // The replace has committed or rolled back by now; a failure to
        // detach mustn't report a restore that happened as one that didn't.
        debugPrint('Detach after restore failed: $e');
      }
      markTablesUpdated(allTables);
    }
  }

  /// The settings a restore of this ledger and an erase leave as they are
  /// here, as SQL on `key`: each computer's own (`sync.*`), the phones'
  /// names, and which phone entries were taken in, so a phone's entries
  /// neither come in twice nor go missing by when its file arrived.
  static const _keptThroughReplace =
      "key LIKE '${SyncKeys.prefix}%' OR key LIKE '$phoneNamePrefix%' "
      "OR key = '$phoneTakenKey'";

  /// Takes back this computer's own changes [done] (a restore or
  /// an erase of this ledger, or an earlier take-back of one), newest
  /// first, as changes of its own that the other computers take in too:
  /// each row still as that change left it goes back to how it found it.
  /// A row changed since, by another computer or here, is left as it is:
  /// an undo takes back only what the person here did. Returns the
  /// changes this made, which a redo takes back in turn.
  Future<OwnChanges> revertChanges(OwnChanges done) async {
    try {
      return await transaction(() async {
        await customStatement('PRAGMA defer_foreign_keys = ON');
        final start = await lastChangeSeq() + 1;
        final newestFirst = [
          for (final c in done.reversed)
            if (const {'insert', 'update', 'delete'}.contains(c.op)) c,
        ];
        final columns = <String, Set<String>>{};
        String q(String name) => '"$name"';
        Map<String, Object?>? decode(String? text) =>
            text == null ? null : (jsonDecode(text) as Map).cast();
        bool same(Map<String, Object?>? a, Map<String, Object?>? b) {
          if (a == null || b == null) return a == null && b == null;
          for (final c in {...a.keys, ...b.keys}) {
            if (c == 'created_at' || c == 'updated_at') continue;
            final x = a[c], y = b[c];
            if (x == y || (x is num && y is num && x == y)) continue;
            return false;
          }
          return true;
        }

        for (final c in newestFirst) {
          final keys = combineKeys[c.tbl];
          if (keys == null) continue;
          final pk = decode(c.pk)!;
          final where = keys.map((k) => '${q(k)} IS ?').join(' AND ');
          final at = [for (final k in keys) pk[k]];
          final now = (await customSelect(
            'SELECT * FROM ${q(c.tbl)} WHERE $where',
            variables: [for (final v in at) Variable<Object>(v)],
          ).getSingleOrNull())?.data;
          if (!same(now, decode(c.after))) continue;
          final before = decode(c.before);
          if (before == null) {
            await customStatement('DELETE FROM ${q(c.tbl)} WHERE $where', at);
            continue;
          }
          final has = columns[c.tbl] ??= {
            for (final r in await customSelect(
              'PRAGMA table_info(${q(c.tbl)})',
            ).get())
              r.read<String>('name'),
          };
          final row = {
            for (final e in before.entries)
              if (has.contains(e.key)) e.key: e.value,
          };
          if (now == null) {
            await customStatement(
              'INSERT INTO ${q(c.tbl)} (${row.keys.map(q).join(', ')}) '
              'VALUES (${row.keys.map((_) => '?').join(', ')})',
              row.values.toList(),
            );
          } else {
            await customStatement(
              'UPDATE ${q(c.tbl)} SET '
              '${row.keys.map((k) => '${q(k)} = ?').join(', ')} '
              'WHERE $where',
              [...row.values, ...at],
            );
          }
        }
        final unbalanced = await customSelect(unbalancedSql).get();
        if (unbalanced.isNotEmpty) {
          throw UnbalancedTransactionException(
            unbalanced.first.read<int>('transaction_id'),
            0,
          );
        }
        // The undo of an erase or a restore says so, and its redo says the
        // act again, so another computer never says an act that was taken
        // back (#451).
        for (final c in done.reversed) {
          final act = actOfNote(
            c.op,
            c.after == null ? null : (jsonDecode(c.after!) as Map).cast(),
          );
          if (act == null) continue;
          await _logAct(act.act, undone: !act.undone, made: act.made);
          break;
        }
        return changesSince(start - 1);
      });
    } finally {
      markTablesUpdated(allTables);
    }
  }

  /// Whether the attached `src` is this ledger, by `sync.ledger`: the same
  /// id, or no id on either side (a ledger from before ids, or one never
  /// shared).
  Future<bool> _sameLedgerAsSrc() async {
    Future<String?> idIn(String schema) async => (await customSelect(
      'SELECT value FROM $schema.preferences WHERE key = ?',
      variables: [Variable.withString(SyncKeys.ledger)],
    ).getSingleOrNull())?.read<String?>('value');
    final here = await idIn('main'), there = await idIn('src');
    return here == null || there == null || here == there;
  }

  /// Makes this ledger's rows the attached `src`'s, one row at a time and
  /// with the change log on, so what is written is the difference and
  /// nothing more: rows only here are deleted, rows that differ are
  /// changed, rows only there are added. Children go before parents for
  /// deletes and after them for adds; references are checked at commit,
  /// which a broken one refuses whole.
  /// The `sync.*` settings are each computer's own and aren't touched, nor
  /// are the phones' names and which of their entries were taken in
  /// ([_keptThroughReplace]).
  Future<void> _putInAsChanges(List<String> parentsFirst) async {
    await customStatement('PRAGMA defer_foreign_keys = ON');
    String q(String name) => '"$name"';
    final keysOf = <String, List<String>>{};
    final columnsOf = <String, List<String>>{};
    for (final t in parentsFirst) {
      final info = await customSelect('PRAGMA main.table_info($t)').get();
      columnsOf[t] = [for (final r in info) r.read<String>('name')];
      final pk = [
        for (final r
            in info.where((r) => r.read<int>('pk') > 0).toList()
              ..sort((a, b) => a.read<int>('pk').compareTo(b.read<int>('pk'))))
          r.read<String>('name'),
      ];
      keysOf[t] = pk.isNotEmpty ? pk : combineKeys[t]!;
    }
    String match(String t, String a, String b) =>
        keysOf[t]!.map((k) => '$a.${q(k)} IS $b.${q(k)}').join(' AND ');
    String own(String t, String a) => t == 'preferences'
        ? ' AND NOT ($_keptThroughReplace)'.replaceAll('key', '$a.key')
        : '';
    for (final t in parentsFirst.reversed) {
      await customStatement(
        'DELETE FROM main.$t WHERE NOT EXISTS '
        '(SELECT 1 FROM src.$t s WHERE ${match(t, 's', 'main.$t')})'
        '${own(t, 'main.$t')}',
      );
    }
    // A unique value moving from one row to another would clash halfway
    // through the changes below: cleared first in the rows that change it,
    // as a change of its own, then set.
    await customStatement(
      'UPDATE main.payees SET name = char(0) || id WHERE EXISTS '
      '(SELECT 1 FROM src.payees s WHERE s.id IS main.payees.id '
      'AND s.name IS NOT main.payees.name)',
    );
    await customStatement(
      'UPDATE main.entries SET import_key = NULL '
      'WHERE import_key IS NOT NULL AND EXISTS '
      '(SELECT 1 FROM src.entries s WHERE s.id IS main.entries.id '
      'AND s.import_key IS NOT main.entries.import_key)',
    );
    for (final t in parentsFirst) {
      final keys = keysOf[t]!;
      final rest = columnsOf[t]!.where((c) => !keys.contains(c)).toList();
      if (rest.isNotEmpty) {
        final cols = rest.map(q).join(', ');
        await customStatement(
          'UPDATE main.$t SET ($cols) = '
          '(SELECT $cols FROM src.$t s WHERE ${match(t, 's', 'main.$t')}) '
          'WHERE EXISTS (SELECT 1 FROM src.$t s WHERE '
          '${match(t, 's', 'main.$t')} AND NOT '
          '(${rest.map((c) => 's.${q(c)} IS main.$t.${q(c)}').join(' AND ')}))'
          '${own(t, 'main.$t')}',
        );
      }
      final all = columnsOf[t]!.map(q).join(', ');
      await customStatement(
        'INSERT INTO main.$t ($all) SELECT $all FROM src.$t s '
        'WHERE NOT EXISTS (SELECT 1 FROM main.$t m WHERE ${match(t, 'm', 's')})'
        '${own(t, 's')}',
      );
    }
  }

  // ---------- reads ----------

  /// Re-emits the whole ledger whenever any ledger table changes.
  Stream<LedgerData> watchLedger() => customSelect(
    'SELECT 1',
    readsFrom: {
      budgets,
      accounts,
      paySchedules,
      payees,
      transactions,
      entries,
      reconciliations,
      preferences,
      budgetAmounts,
      categoryPlans,
      categoryPaidFrom,
      payeeRules,
      payeeRuleAccounts,
    },
  ).watch().asyncMap((_) => loadLedger());

  Future<LedgerData> loadLedger() async {
    final accountRows = await select(accounts).get();
    final otherBudgetRows = await (select(
      budgets,
    )..where((b) => b.deletedAt.isNull())).get();
    final payeeNames = {
      for (final p in await select(payees).get()) p.id: p.name,
    };
    final txnRows = await (select(
      transactions,
    )..where((t) => t.deletedAt.isNull())).get();
    final entryRows = await customSelect(
      'SELECT e.* FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'WHERE t.deleted_at IS NULL',
      readsFrom: {entries, transactions},
    ).map((r) => entries.map(r.data)).get();
    // The rows deleted together with a card or loan ([deleteAccount] marks
    // them all at one moment), not those deleted by themselves before it.
    // From the cards, of which there are few: looked for from the deleted
    // rows, every load of a long ledger took twice as long.
    final withCards = await customSelect(
      'SELECT DISTINCT t.* FROM accounts a '
      'JOIN entries e ON e.account_id = a.id '
      'JOIN transactions t ON t.id = e.transaction_id '
      "WHERE a.type = 'liability' AND a.deleted_at IS NOT NULL "
      'AND t.deleted_at = a.deleted_at',
      readsFrom: {transactions, entries, accounts},
    ).map((r) => transactions.map(r.data)).get();
    if (withCards.isNotEmpty) {
      entryRows.addAll(
        await customSelect(
          'SELECT * FROM entries WHERE transaction_id IN '
          '(SELECT t.id FROM accounts a '
          'JOIN entries e ON e.account_id = a.id '
          'JOIN transactions t ON t.id = e.transaction_id '
          "WHERE a.type = 'liability' AND a.deleted_at IS NOT NULL "
          'AND t.deleted_at = a.deleted_at)',
          readsFrom: {transactions, entries, accounts},
        ).map((r) => entries.map(r.data)).get(),
      );
    }
    final recRows = await select(reconciliations).get();
    final schedules = await select(paySchedules).get();
    final prefRows = await select(preferences).get();
    final budgetRows = await select(budgetAmounts).get();
    final planRows = await select(categoryPlans).get();
    final paidRows = await select(categoryPaidFrom).get();
    final ruleRows = await (select(
      payeeRules,
    )..where((r) => r.deletedAt.isNull())).get();
    final ruleLinks = await select(payeeRuleAccounts).get();
    final paidFrom = {for (final r in paidRows) r.categoryId: r.accountId};

    final byTxn = <int, List<EntryData>>{};
    for (final e in entryRows) {
      // A key made for another account went with a row moved there: that
      // account's bank never had it (#557).
      final key = e.importKey == null ? null : importKeyParts(e.importKey!);
      final inBank =
          key != null && (key.account == null || key.account == e.accountId);
      byTxn
          .putIfAbsent(e.transactionId, () => [])
          .add(
            EntryData(
              id: e.id,
              accountId: e.accountId,
              amount: e.amountMinor,
              cleared: e.cleared,
              reconciliationId: e.reconciliationId,
              currency: Currency.fromCode(e.currency),
              inBankFile: inBank,
              bankDay: inBank ? key.day : null,
              bankAmount: inBank ? key.amount : null,
            ),
          );
    }
    final billsDeleted =
        await (select(transactions)..where(
              (t) =>
                  t.deletedAt.isNotNull() &
                  t.scheduled.equals(false) &
                  t.planCategoryId.isNotNull(),
            ))
            .map(
              (t) => (
                row: t.id,
                category: t.planCategoryId!,
                date: parseDateKey(t.date),
              ),
            )
            .get();

    TxnData txn(TransactionRow t) => TxnData(
      id: t.id,
      date: parseDateKey(t.date),
      payee: t.payeeId == null ? null : payeeNames[t.payeeId],
      memo: t.memo,
      scheduled: t.scheduled,
      payScheduleId: t.payScheduleId,
      planCategoryId: t.planCategoryId,
      madeHow: t.madeHow,
      madeOn: t.madeOn,
      bankPayee: t.bankPayee,
      time: t.time,
      counted: t.countedMinor,
      entries: byTxn[t.id] ?? const [],
    );

    return LedgerData(
      accounts: [
        for (final a in accountRows)
          AccountInfo(
            id: a.id,
            name: a.name,
            type: a.type,
            institution: a.institution,
            mask: a.mask,
            group: a.sidebarGroup,
            sortOrder: a.sortOrder,
            archived: a.archivedAt != null,
            deleted: a.deletedAt != null,
            role: a.role,
            currency: Currency.fromCode(a.currency),
            budgetGroup: a.budgetGroup,
            note: a.note,
            budgetId: a.budgetId,
          ),
      ],
      otherBudgets: [
        for (final b in otherBudgetRows)
          BudgetInfo(id: b.id, name: b.name, sortOrder: b.sortOrder),
      ],
      prefs: {for (final p in prefRows) p.key: p.value},
      payeeRules: [for (final r in ruleRows) _ruleInfo(r, ruleLinks)],
      plans: [for (final p in planRows) _plan(p)],
      paidFrom: paidFrom,
      budgetAmounts: [
        for (final b in budgetRows)
          BudgetAmount(
            id: b.id,
            categoryId: b.categoryId,
            date: parseDateKey(b.date),
            amount: b.amountMinor,
          ),
      ],
      txns: [for (final t in txnRows) txn(t)],
      deletedWithCards: [for (final t in withCards) txn(t)],
      paySchedules: [
        for (final p in schedules)
          if (p.deletedAt == null) _schedule(p),
      ],
      stoppedPaySchedules: [
        for (final p in schedules)
          if (p.deletedAt != null) _schedule(p),
      ],
      reconciliations: [
        for (final r in recRows)
          Reconciliation(
            id: r.id,
            accountId: r.accountId,
            statementDate: parseDateKey(r.statementDate),
            balance: r.statementBalanceMinor,
          ),
      ],
    )..billsDeleted = billsDeleted;
  }

  Future<List<String>> payeeNames() async =>
      (await (select(payees)..orderBy([(p) => OrderingTerm.asc(p.name)])).get())
          .map((p) => p.name)
          .toList();

  /// The category a row typed with this payee starts in: what the person
  /// said to remember for it on this account, else none (owner,
  /// 2026-10-26: only remembered payees are filled, not where a payee went
  /// last). A pay's line isn't one: whether money comes in isn't known yet.
  Future<int?> suggestedCategory(
    String payee,
    int accountId, {
    String? memo,
  }) async {
    final rules = [
      for (final r in await allPayeeRules())
        if (r.accountIds.contains(accountId)) r,
    ];
    return PayeeRuleInfo.pick(rules, accountId, payee, memo)?.categoryId;
  }

  // ---------- writes ----------

  /// Writes a transaction with its entries atomically and checks zero-sum
  /// inside the same SQL transaction (ADR 0001, ADR 0003).
  Future<int> postTransaction({
    required DateTime date,
    String? payee,
    String? memo,
    bool scheduled = false,
    int? payScheduleId,
    int? planCategoryId,
    required List<({int accountId, int amount, Cleared cleared})> lines,
    SharedKey? shared,
    String how = MadeHow.typed,
    String? on,
    String? bankPayee,
    String? time,
  }) {
    return transaction(() async {
      final payeeId = await _payeeId(payee);
      final now = _now;
      final txnId = await into(transactions).insert(
        TransactionsCompanion.insert(
          id: await _freeId(transactions, shared),
          date: dateKey(date),
          time: Value(time),
          payeeId: Value(payeeId),
          bankPayee: Value(bankPayee),
          memo: Value(memo?.trim().isEmpty ?? true ? null : memo!.trim()),
          scheduled: Value(scheduled),
          payScheduleId: Value(payScheduleId),
          planCategoryId: Value(planCategoryId),
          madeHow: Value(how),
          madeOn: Value(on ?? (MadeHow.onComputer(how) ? thisComputer : null)),
          createdAt: now,
          updatedAt: now,
        ),
      );
      final currency = await _currencyOfLines(lines.map((l) => l.accountId));
      for (final (i, l) in lines.indexed) {
        await into(entries).insert(
          EntriesCompanion.insert(
            id: await _freeId(entries, shared?.line(i)),
            transactionId: txnId,
            accountId: l.accountId,
            amountMinor: l.amount,
            cleared: l.cleared,
            currency: Value(currency.code),
          ),
        );
      }
      await _assertBalanced(txnId);
      return txnId;
    });
  }

  /// The id a new row of [table] gets: [sharedRowId] of [shared], the same
  /// on every computer that makes this row from the same fact, unless a row
  /// is already under it here (one skipped, or made and undone), when it is
  /// [newRowId] as for any other row. Absent, [newRowId] through the
  /// column's own default.
  Future<Value<int>> _freeId(TableInfo table, SharedKey? shared) async {
    if (shared == null) return const Value.absent();
    final id = sharedRowId(shared.kind, shared.key);
    final taken = await customSelect(
      'SELECT 1 FROM "${table.actualTableName}" WHERE id = ?',
      variables: [Variable.withInt(id)],
    ).get();
    return Value(taken.isEmpty ? id : newRowId());
  }

  /// The currency of a transaction whose accounts share one: the accounts'
  /// (a category takes whatever is filed under it). Money doesn't move
  /// between two currencies (owner, 2026-12-26).
  Future<Currency> _currencyOfLines(Iterable<int> accountIds) async {
    final rows = await (select(
      accounts,
    )..where((a) => a.id.isIn(accountIds.toSet()))).get();
    final found = {
      for (final a in rows)
        if (_reconcilable.contains(a.type)) Currency.fromCode(a.currency),
    };
    if (found.length > 1) throw LockedException(DbProblem.otherCurrency);
    return found.firstOrNull ?? Currency.mnt;
  }

  Future<Currency> currencyOf(int accountId) async => Currency.fromCode(
    (await (select(
      accounts,
    )..where((a) => a.id.equals(accountId))).getSingle()).currency,
  );

  /// A transfer between accounts in two currencies, as the app made them
  /// before 2026-12-26, for the tests that ledgers holding them still read
  /// right. Nothing makes one now: [sent]
  /// leaves [fromAccountId] in its currency, [received] arrives in
  /// [toAccountId] in its own. Each currency's side passes through the
  /// hidden exchange account, so each still adds up to zero; the rate is
  /// never stored, only shown (sent / received).
  @visibleForTesting
  Future<int> postExchange({
    required int fromAccountId,
    required int toAccountId,
    required DateTime date,
    required DateTime today,
    required int sent,
    required int received,
    String? payee,
    String? memo,
    String? time,
  }) => transaction(() async {
    await _assertLive(fromAccountId);
    await _assertLive(toAccountId);
    if (fromAccountId == toAccountId) {
      throw LockedException(DbProblem.ownAccount);
    }
    final types = await _accountTypes();
    if (!_reconcilable.contains(types[fromAccountId]) ||
        !_reconcilable.contains(types[toAccountId])) {
      throw NotFoundException(DbProblem.notAnAccount);
    }
    if (sent == 0 || received == 0) {
      throw LockedException(DbProblem.needsOtherAmount);
    }
    final from = await currencyOf(fromAccountId);
    final to = await currencyOf(toAccountId);
    if (from == to) throw LockedException(DbProblem.otherCurrency);
    final exchange = await _equityAccount(currencyExchangeName);
    final now = _now;
    final txnId = await into(transactions).insert(
      TransactionsCompanion.insert(
        date: dateKey(date),
        time: Value(time),
        payeeId: Value(await _payeeId(payee)),
        memo: Value(memo?.trim().isEmpty ?? true ? null : memo!.trim()),
        scheduled: Value(dateOnly(date).isAfter(dateOnly(today))),
        madeHow: const Value(MadeHow.typed),
        madeOn: Value(thisComputer),
        createdAt: now,
        updatedAt: now,
      ),
    );
    for (final (account, amount, currency) in [
      (fromAccountId, -sent.abs(), from),
      (exchange, sent.abs(), from),
      (exchange, -received.abs(), to),
      (toAccountId, received.abs(), to),
    ]) {
      await into(entries).insert(
        EntriesCompanion.insert(
          transactionId: txnId,
          accountId: account,
          amountMinor: amount,
          cleared: Cleared.uncleared,
          currency: Value(currency.code),
        ),
      );
    }
    await _assertBalanced(txnId);
    return txnId;
  });

  /// The everyday case: money in or out of [accountId], other side one
  /// category (or another account, which makes it a transfer).
  /// A future date makes it scheduled: it shows up but doesn't count yet.
  Future<int> postSimple({
    required int accountId,
    required DateTime date,
    required DateTime today,
    required String payee,
    required int counterAccountId,
    required int amount,
    String? memo,
    String? time,
    SharedKey? shared,
    String how = MadeHow.typed,
    String? on,
  }) {
    return transaction(() async {
      await _assertLive(accountId);
      await _assertLive(counterAccountId);
      if (counterAccountId == accountId) {
        throw LockedException(DbProblem.ownAccount);
      }
      return postTransaction(
        date: date,
        time: time,
        payee: payee,
        memo: memo,
        scheduled: dateOnly(date).isAfter(dateOnly(today)),
        lines: [
          (accountId: accountId, amount: amount, cleared: Cleared.uncleared),
          (
            accountId: counterAccountId,
            amount: -amount,
            cleared: Cleared.uncleared,
          ),
        ],
        shared: shared,
        how: how,
        on: on,
      );
    });
  }

  /// A transaction from [accountId] shared over categories (a receipt for
  /// groceries and clothing): each of [splits] in [accountId]'s sign, the
  /// whole of them adding up to what left or came into it.
  Future<int> postSplit({
    required int accountId,
    required DateTime date,
    required DateTime today,
    required String payee,
    required List<SplitPart> splits,
    String? memo,
    String? time,
    SharedKey? shared,
    String how = MadeHow.typed,
    String? on,
  }) {
    return transaction(() async {
      await _assertLive(accountId);
      final total = splits.fold(0, (s, p) => s + p.amount);
      final parts = await _splitEntries(splits, total, accountId);
      return postTransaction(
        date: date,
        time: time,
        payee: payee,
        memo: memo,
        shared: shared,
        how: how,
        on: on,
        scheduled: dateOnly(date).isAfter(dateOnly(today)),
        lines: [
          (accountId: accountId, amount: total, cleared: Cleared.uncleared),
          for (final p in parts)
            (
              accountId: p.categoryId,
              amount: -p.amount,
              cleared: Cleared.uncleared,
            ),
        ],
      );
    });
  }

  /// [splits] checked and ready to write: live categories only, in the
  /// currency of [accountId] (Income and Not categorized take any), one line
  /// per category (two lines for one category become one), none at zero,
  /// adding up to [total].
  Future<List<SplitPart>> _splitEntries(
    List<SplitPart> splits,
    int total,
    int accountId,
  ) async {
    final all = {for (final a in await select(accounts).get()) a.id: a};
    final here = all[accountId]?.currency;
    final byCategory = <int, int>{};
    for (final p in splits) {
      await _assertLive(p.categoryId);
      final c = all[p.categoryId];
      if (c == null || !_isCategoryType(c.type)) {
        throw NotFoundException(DbProblem.notCategory);
      }
      final anyCurrency =
          c.type == AccountType.income || uncategorizedNames.contains(c.name);
      if (!anyCurrency && c.currency != here) {
        throw LockedException(DbProblem.otherCurrency);
      }
      byCategory[p.categoryId] = (byCategory[p.categoryId] ?? 0) + p.amount;
    }
    final parts = [
      for (final MapEntry(:key, :value) in byCategory.entries)
        if (value != 0) (categoryId: key, amount: value),
    ];
    if (parts.isEmpty || parts.fold(0, (s, p) => s + p.amount) != total) {
      throw LockedException(DbProblem.splitDoesntAddUp);
    }
    return parts;
  }

  static bool _isCategoryType(AccountType? t) =>
      t == AccountType.expense || t == AccountType.income;

  /// Moves the category side of a two-entry transaction to [categoryId].
  Future<void> setCategory({
    required int transactionId,
    required int accountId,
    required int categoryId,
  }) {
    return transaction(() async {
      final rows = await (select(
        entries,
      )..where((e) => e.transactionId.equals(transactionId))).get();
      final others = rows.where((e) => e.accountId != accountId).toList();
      if (rows.length != 2 || others.length != 1) {
        throw NotFoundException(DbProblem.notSingleCategory);
      }
      await (update(entries)..where((e) => e.id.equals(others.single.id)))
          .write(EntriesCompanion(accountId: Value(categoryId)));
      await _touch(transactionId);
    });
  }

  /// Uncleared ⇄ cleared. Reconciled entries are locked.
  Future<void> toggleCleared(int entryId) async {
    final e = await (select(
      entries,
    )..where((e) => e.id.equals(entryId))).getSingle();
    if (e.cleared == Cleared.reconciled) return;
    final next = e.cleared == Cleared.uncleared
        ? Cleared.cleared
        : Cleared.uncleared;
    await (update(entries)..where((x) => x.id.equals(entryId))).write(
      EntriesCompanion(cleared: Value(next)),
    );
    await _touch(e.transactionId);
  }

  /// Sets cleared state on many entries at once. Reconciled entries stay
  /// locked. Returns the previous state of each entry that changed, for undo.
  Future<Map<int, Cleared>> setClearedMany(Map<int, Cleared> states) {
    return transaction(() async {
      final previous = <int, Cleared>{};
      final rows = await (select(
        entries,
      )..where((e) => e.id.isIn(states.keys))).get();
      for (final e in rows) {
        final next = states[e.id]!;
        if (e.cleared == Cleared.reconciled || e.cleared == next) continue;
        previous[e.id] = e.cleared;
        await (update(entries)..where((x) => x.id.equals(e.id))).write(
          EntriesCompanion(cleared: Value(next)),
        );
        await _touch(e.transactionId);
      }
      return previous;
    });
  }

  /// Recategorises every simple (one category) transaction in
  /// [transactionIds]; splits and transfers are left alone. Returns each
  /// changed transaction's previous category, for undo.
  /// With [onlyFrom], only rows still in that category move.
  ///
  /// [categoryId] may be another account in the same currency: the rows
  /// become transfers to it, that side uncleared, as its bank hasn't shown
  /// it (a payee that is money moved, #117). With [transfersToo] (undo), a
  /// transfer's other side moves back too, unless it is reconciled.
  Future<Map<int, int>> setCategoryMany({
    required Iterable<int> transactionIds,
    required int accountId,
    required int categoryId,
    int? onlyFrom,
    bool transfersToo = false,
  }) {
    return transaction(() async {
      final all = {for (final a in await select(accounts).get()) a.id: a};
      bool isCategory(int id) => const {
        AccountType.income,
        AccountType.expense,
      }.contains(all[id]?.type);
      bool isAccount(int id) => const {
        AccountType.asset,
        AccountType.liability,
      }.contains(all[id]?.type);
      final toAccount = isAccount(categoryId);
      if (toAccount && categoryId == accountId) {
        throw LockedException(DbProblem.ownAccount);
      }
      // Never into an account that's closed: an import doesn't either.
      if (toAccount &&
          (all[categoryId]!.deletedAt != null ||
              all[categoryId]!.archivedAt != null)) {
        return const <int, int>{};
      }
      final previous = <int, int>{};
      for (final id in transactionIds) {
        final rows = await (select(
          entries,
        )..where((e) => e.transactionId.equals(id))).get();
        final others = rows.where((e) => e.accountId != accountId).toList();
        if (rows.length != 2 || others.length != 1) continue;
        final other = others.single;
        final fromAccount = isAccount(other.accountId);
        if (!isCategory(other.accountId) && !(transfersToo && fromAccount)) {
          continue;
        }
        // Back from a transfer only as it was left: uncleared, no bank's
        // key. One that bank has matched since is that bank's row now.
        if (fromAccount &&
            (other.cleared != Cleared.uncleared || other.importKey != null)) {
          continue;
        }
        // A statement holds its accounts (as an edit's Category does).
        if ((toAccount || fromAccount) &&
            (await _reconciledAmong([id])).isNotEmpty) {
          continue;
        }
        if (other.accountId == categoryId) continue;
        if (onlyFrom != null && other.accountId != onlyFrom) continue;
        // Never across currencies: an exchange holds both amounts.
        if (toAccount && all[categoryId]!.currency != other.currency) {
          continue;
        }
        previous[id] = other.accountId;
        await (update(entries)..where((e) => e.id.equals(other.id))).write(
          EntriesCompanion(
            accountId: Value(categoryId),
            cleared: toAccount || fromAccount
                ? const Value(Cleared.uncleared)
                : const Value.absent(),
          ),
        );
        await _touch(id);
      }
      return previous;
    });
  }

  /// Files [transactionIds] on [accountId], those still in [holdingId], as
  /// money moved to [toAccountId] (a payee's "File the 3 still in Not
  /// categorized", #117). When [toAccountId]'s own bank file brought the
  /// same money in already and exactly one such row is still in Not
  /// categorized, that row is this transfer's other side: this row takes
  /// its bank key and cleared state and it goes, or the other account
  /// would hold the money twice (both reviews, 2026-11-18). Otherwise the
  /// row becomes a transfer with an uncleared side there.
  Future<FiledTransfers> fileAsTransfers({
    required List<int> transactionIds,
    required int accountId,
    required int toAccountId,
    required int holdingId,
  }) => transaction(() async {
    final joined = <FiledJoin>[];
    final rest = <int>[];
    final taken = <int>{};
    for (final id in transactionIds) {
      final header =
          await (select(transactions)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
              .getSingleOrNull();
      final rows = await (select(
        entries,
      )..where((e) => e.transactionId.equals(id))).get();
      final mine = rows.where((e) => e.accountId == accountId).toList();
      final side = rows.where((e) => e.accountId == holdingId).toList();
      if (header == null ||
          rows.length != 2 ||
          mine.length != 1 ||
          side.length != 1 ||
          rows.any((e) => e.cleared == Cleared.reconciled)) {
        rest.add(id);
        continue;
      }
      final other = await _joinableSide(
        otherAccountId: toAccountId,
        holdingIds: {holdingId},
        date: parseDateKey(header.date),
        amount: -mine.single.amountMinor,
        taken: {...taken, id},
      );
      if (other == null || other.transactionId == id) {
        rest.add(id);
        continue;
      }
      taken.add(other.transactionId);
      final words = memoKeeping(other.payee, other.memo);
      final j = FiledJoin(
        transactionId: id,
        entryId: side.single.id,
        holdingId: holdingId,
        otherTransactionId: other.transactionId,
        bankEntryId: other.bankEntryId,
        key: other.key,
        cleared: other.cleared,
        memoBefore: header.memo,
        memoAfter: _memoAdding(header.memo, words),
      );
      // The key off the other row first: one bank row, one key.
      await (update(entries)..where((e) => e.id.equals(j.bankEntryId))).write(
        const EntriesCompanion(importKey: Value(null)),
      );
      await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
        EntriesCompanion(
          accountId: Value(toAccountId),
          cleared: Value(j.cleared),
          importKey: Value(j.key),
        ),
      );
      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(memo: Value(j.memoAfter), updatedAt: Value(_now)),
      );
      await (update(
        transactions,
      )..where((t) => t.id.equals(j.otherTransactionId))).write(
        TransactionsCompanion(deletedAt: Value(_now), updatedAt: Value(_now)),
      );
      await _assertBalanced(id);
      joined.add(j);
    }
    final moved = await setCategoryMany(
      transactionIds: rest,
      accountId: accountId,
      categoryId: toAccountId,
      onlyFrom: holdingId,
    );
    return FiledTransfers(moved, joined);
  });

  /// A row just made a transfer to [toAccountId] in its editor (#655):
  /// when that account's own bank file brought the same money in already
  /// and exactly one such row is still in [holdingIds] (Not categorized),
  /// that row is this transfer's other side, as [fileAsTransfers] makes it:
  /// this row's side there takes its bank key and cleared state, its words
  /// go into the memo, and it goes, or the account would hold the money
  /// twice. Null when nothing was joined.
  Future<TransferJoin?> joinTransferSide({
    required int transactionId,
    required int toAccountId,
    required Set<int> holdingIds,
  }) => transaction(() async {
    final header =
        await (select(transactions)..where(
              (t) =>
                  t.id.equals(transactionId) &
                  t.deletedAt.isNull() &
                  t.scheduled.equals(false),
            ))
            .getSingleOrNull();
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    final side = rows.where((e) => e.accountId == toAccountId).toList();
    if (header == null ||
        rows.length != 2 ||
        side.length != 1 ||
        side.single.importKey != null ||
        rows.any((e) => e.cleared == Cleared.reconciled)) {
      return null;
    }
    final other = await _joinableSide(
      otherAccountId: toAccountId,
      holdingIds: holdingIds,
      date: parseDateKey(header.date),
      amount: side.single.amountMinor,
      taken: {transactionId},
    );
    if (other == null) return null;
    final j = TransferJoin(
      transactionId: transactionId,
      entryId: side.single.id,
      otherTransactionId: other.transactionId,
      bankEntryId: other.bankEntryId,
      key: other.key,
      cleared: other.cleared,
    );
    await (update(
      transactions,
    )..where((t) => t.id.equals(transactionId))).write(
      TransactionsCompanion(
        memo: Value(
          _memoAdding(header.memo, memoKeeping(other.payee, other.memo)),
        ),
        updatedAt: Value(_now),
      ),
    );
    await redoTransferJoin(j);
    return j;
  });

  /// [joinTransferSide] again, after the edit's own redo put the row back:
  /// the bank's key moves to this row's side, and the other row goes.
  Future<void> redoTransferJoin(TransferJoin j) => transaction(() async {
    // Only the row as the join left it: still the bank's, its key on it,
    // nothing reconciled. Changed since (filed, reconciled), it stays.
    final bank = await (select(
      entries,
    )..where((e) => e.id.equals(j.bankEntryId))).getSingleOrNull();
    if ((await _reconciledAmong([j.otherTransactionId])).isNotEmpty) {
      throw LockedException(DbProblem.reconciled);
    }
    if (bank == null || bank.importKey != j.key) {
      throw LockedException(DbProblem.changedSince);
    }
    // The key off the other row first: one bank row, one key.
    await (update(entries)..where((e) => e.id.equals(j.bankEntryId))).write(
      const EntriesCompanion(importKey: Value(null)),
    );
    await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
      EntriesCompanion(cleared: Value(j.cleared), importKey: Value(j.key)),
    );
    await (update(
      transactions,
    )..where((t) => t.id.equals(j.otherTransactionId))).write(
      TransactionsCompanion(deletedAt: Value(_now), updatedAt: Value(_now)),
    );
    await _assertBalanced(j.transactionId);
  });

  /// Before an edit moves [transactionId]'s other side off the account it
  /// is in, to [counterAccountId] (a category, or a third account): when
  /// that side carries its account's bank row (a joined transfer, #655),
  /// the bank's row stays in its account as a row of its own, cleared as it
  /// was and with the bank's key, so the account keeps the money its bank
  /// shows and its file isn't taken as already in (#659). The row the join
  /// put away comes back as it was (its words, its category); one not found
  /// (a typed row the bank matched) is made again in that account's
  /// budget's Not categorized, under an id from the key, so two computers
  /// that do this make one row. The side the edit moves is left with no
  /// key, uncleared. Null when there's nothing to keep.
  Future<BankSideKept?> keepBankSide({
    required int transactionId,
    required int accountId,
    required int counterAccountId,
  }) => transaction(() async {
    final header = await (select(
      transactions,
    )..where((t) => t.id.equals(transactionId))).getSingleOrNull();
    if (header == null || header.scheduled) return null;
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    final mine = rows.where((e) => e.accountId == accountId).toList();
    final others = rows.where((e) => e.accountId != accountId).toList();
    if (rows.length != 2 || mine.length != 1 || others.length != 1) {
      return null;
    }
    final side = others.single;
    final key = side.importKey;
    if (key == null || side.accountId == counterAccountId) return null;
    final bank = await (select(
      accounts,
    )..where((a) => a.id.equals(side.accountId))).getSingleOrNull();
    if (bank == null ||
        bank.deletedAt != null ||
        !_reconcilable.contains(bank.type)) {
      return null;
    }
    // A statement holds it: the edit itself refuses to move it.
    if (side.cleared == Cleared.reconciled) return null;

    // The key off the moved side first: one bank row, one key.
    await (update(entries)..where((e) => e.id.equals(side.id))).write(
      const EntriesCompanion(
        importKey: Value(null),
        cleared: Value(Cleared.uncleared),
      ),
    );

    // The bank's own row, as the import made it and the join put it away.
    final put =
        await (select(transactions)..where(
              (t) =>
                  t.id.equals(sharedRowId('bank', key)) &
                  t.deletedAt.isNotNull(),
            ))
            .getSingleOrNull();
    final putRows = put == null
        ? const <EntryRow>[]
        : await (select(
            entries,
          )..where((e) => e.transactionId.equals(put.id))).get();
    final putSide = putRows
        .where(
          (e) =>
              e.accountId == side.accountId &&
              e.amountMinor == side.amountMinor &&
              e.importKey == null &&
              e.cleared != Cleared.reconciled,
        )
        .toList();
    if (put != null && putRows.length == 2 && putSide.length == 1) {
      await restoreMany([put.id]);
      await (update(
        entries,
      )..where((e) => e.id.equals(putSide.single.id))).write(
        EntriesCompanion(cleared: Value(side.cleared), importKey: Value(key)),
      );
      await _touch(put.id);
      return BankSideKept(
        transactionId: put.id,
        entryId: putSide.single.id,
        fromEntryId: side.id,
        key: key,
      );
    }

    final holding =
        await (select(accounts)..where(
              (a) =>
                  a.name.isIn(uncategorizedNames) &
                  a.type.equalsValue(AccountType.expense) &
                  a.deletedAt.isNull() &
                  a.archivedAt.isNull() &
                  (bank.budgetId == null
                      ? a.budgetId.isNull()
                      : a.budgetId.equals(bank.budgetId!)),
            ))
            .get();
    // As an import makes it.
    final made = holding.isEmpty
        ? await createCategory(uncategorizedNames.first, budget: bank.budgetId)
        : null;
    final kept = await postTransaction(
      date: parseDateKey(header.date),
      how: MadeHow.imported,
      shared: SharedKey('kept bank', key),
      lines: [
        (
          accountId: side.accountId,
          amount: side.amountMinor,
          cleared: side.cleared,
        ),
        (
          accountId: made ?? holding.first.id,
          amount: -side.amountMinor,
          cleared: Cleared.uncleared,
        ),
      ],
    );
    final entry =
        await (select(entries)..where(
              (e) =>
                  e.transactionId.equals(kept) &
                  e.accountId.equals(side.accountId),
            ))
            .getSingle();
    await (update(entries)..where((e) => e.id.equals(entry.id))).write(
      EntriesCompanion(importKey: Value(key)),
    );
    return BankSideKept(
      transactionId: kept,
      entryId: entry.id,
      fromEntryId: side.id,
      key: key,
      madeCategory: made,
    );
  });

  /// Undo for [keepBankSide], before the edit's own undo: the kept row
  /// goes again and its key comes back to the transfer's side, which the
  /// edit's undo then puts back in its account, cleared as it was. Only
  /// the row as it was left: reconciled or changed since, it stays.
  Future<void> undoKeepBankSide(BankSideKept k) => transaction(() async {
    if ((await _reconciledAmong([k.transactionId])).isNotEmpty) {
      throw LockedException(DbProblem.reconciled);
    }
    final entry = await (select(
      entries,
    )..where((e) => e.id.equals(k.entryId))).getSingleOrNull();
    final txn = await (select(
      transactions,
    )..where((t) => t.id.equals(k.transactionId))).getSingleOrNull();
    if (entry == null ||
        entry.importKey != k.key ||
        txn == null ||
        txn.deletedAt != null) {
      throw LockedException(DbProblem.changedSince);
    }
    await (update(entries)..where((e) => e.id.equals(k.entryId))).write(
      const EntriesCompanion(importKey: Value(null)),
    );
    await (update(
      transactions,
    )..where((t) => t.id.equals(k.transactionId))).write(
      TransactionsCompanion(deletedAt: Value(_now), updatedAt: Value(_now)),
    );
    await (update(entries)..where((e) => e.id.equals(k.fromEntryId))).write(
      EntriesCompanion(importKey: Value(k.key)),
    );
  });

  /// Redo for [keepBankSide], after the edit's own redo: the key back on
  /// the kept row, which comes back. Only while the transfer's side still
  /// holds the key, as the undo left it.
  Future<void> redoKeepBankSide(BankSideKept k) => transaction(() async {
    final from = await (select(
      entries,
    )..where((e) => e.id.equals(k.fromEntryId))).getSingleOrNull();
    if (from == null || from.importKey != k.key) {
      throw LockedException(DbProblem.changedSince);
    }
    await (update(entries)..where((e) => e.id.equals(k.fromEntryId))).write(
      const EntriesCompanion(
        importKey: Value(null),
        cleared: Value(Cleared.uncleared),
      ),
    );
    await (update(transactions)..where((t) => t.id.equals(k.transactionId)))
        .write(const TransactionsCompanion(deletedAt: Value(null)));
    await _touch(k.transactionId);
    await (update(entries)..where((e) => e.id.equals(k.entryId))).write(
      EntriesCompanion(importKey: Value(k.key)),
    );
  });

  /// Undo for [joinTransferSide], before the edit's own undo: the other
  /// row back, with its bank's key.
  Future<void> undoTransferJoin(TransferJoin j) => transaction(() async {
    await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
      const EntriesCompanion(importKey: Value(null)),
    );
    await (update(entries)..where((e) => e.id.equals(j.bankEntryId))).write(
      EntriesCompanion(importKey: Value(j.key)),
    );
    await restoreMany([j.otherTransactionId]);
  });

  /// Undo for [fileAsTransfers]. A joined row a statement holds since stays,
  /// and the undo stops.
  Future<void> unfileTransfers(FiledTransfers f, int accountId) =>
      transaction(() async {
        for (final j in f.joined.reversed) {
          if ((await _reconciledAmong([j.transactionId])).isNotEmpty) {
            throw LockedException(DbProblem.reconciled);
          }
          await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
            EntriesCompanion(
              accountId: Value(j.holdingId),
              cleared: const Value(Cleared.uncleared),
              importKey: const Value(null),
            ),
          );
          await (update(entries)..where((e) => e.id.equals(j.bankEntryId)))
              .write(EntriesCompanion(importKey: Value(j.key)));
          await restoreMany([j.otherTransactionId]);
          await (update(
            transactions,
          )..where((t) => t.id.equals(j.transactionId))).write(
            TransactionsCompanion(
              memo: Value(j.memoBefore),
              updatedAt: Value(_now),
            ),
          );
          await _assertBalanced(j.transactionId);
        }
        await restoreCategories(f.moved, accountId);
      });

  /// Undo for [setCategoryMany]. Returns what it changed, as that does.
  Future<Map<int, int>> restoreCategories(
    Map<int, int> previous,
    int accountId,
  ) => transaction(() async {
    final changed = <int, int>{};
    for (final e in previous.entries) {
      changed.addAll(
        await setCategoryMany(
          transactionIds: [e.key],
          accountId: accountId,
          categoryId: e.value,
          transfersToo: true,
        ),
      );
    }
    return changed;
  });

  /// Soft deletes many transactions. Reconciled ones are locked, so they are
  /// skipped. Returns the ids actually deleted, for undo.
  Future<List<int>> softDeleteMany(Iterable<int> transactionIds) =>
      transaction(() async {
        final locked = await _reconciledAmong(transactionIds);
        final ids = transactionIds.where((id) => !locked.contains(id)).toList();
        await (update(transactions)..where((t) => t.id.isIn(ids))).write(
          TransactionsCompanion(deletedAt: Value(_now)),
        );
        return ids;
      });

  /// Whether any of these transactions is reconciled, and so locked.
  Future<bool> anyReconciled(Iterable<int> transactionIds) async =>
      (await _reconciledAmong(transactionIds)).isNotEmpty;

  /// Transactions with a reconciled account-side entry: they match a bank
  /// statement. Only asset and liability entries are ever reconciled.
  Future<Set<int>> _reconciledAmong(Iterable<int> transactionIds) async {
    final rows =
        await (selectOnly(entries).join([
                innerJoin(accounts, accounts.id.equalsExp(entries.accountId)),
              ])
              ..addColumns([entries.transactionId])
              ..where(
                entries.transactionId.isIn(transactionIds) &
                    entries.cleared.equalsValue(Cleared.reconciled) &
                    accounts.type.isInValues(_reconcilable) &
                    // A deleted account's statements no longer lock anything.
                    accounts.deletedAt.isNull(),
              ))
            .get();
    return {for (final r in rows) r.read(entries.transactionId)!};
  }

  static const _reconcilable = [AccountType.asset, AccountType.liability];

  Future<Map<int, AccountType>> _accountTypes() async => {
    for (final a in await select(accounts).get()) a.id: a.type,
  };

  Future<void> restoreMany(Iterable<int> transactionIds) =>
      (update(transactions)..where((t) => t.id.isIn(transactionIds))).write(
        const TransactionsCompanion(deletedAt: Value(null)),
      );

  Future<TxnSnapshot> snapshot(int transactionId) async {
    final header = await (select(
      transactions,
    )..where((t) => t.id.equals(transactionId))).getSingle();
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    return TxnSnapshot(
      header,
      rows,
      payday: await preference(incomePaydayKey(transactionId)),
      openingTyped: {
        if (header.madeHow == MadeHow.opening)
          for (final e in rows)
            if (await _openingOf(e.accountId) case final o?
                when o.transactionId == transactionId)
              openingTypedKey(e.accountId): await preference(
                openingTypedKey(e.accountId),
              ),
      },
    );
  }

  /// Puts back what an edit or a confirm changed: the header, and each
  /// entry's account and amount. Cleared state is left as it is now, since
  /// neither changes it and later clicks must survive. On a reconciled
  /// transaction only payee, memo and category can come back; a snapshot that
  /// would change its date, amounts or accounts is refused.
  Future<void> restoreSnapshot(TxnSnapshot s) => transaction(() async {
    if ((await _reconciledAmong([s.header.id])).isNotEmpty) {
      final now = await snapshot(s.header.id);
      final types = await _accountTypes();
      // Categories may change, a split's lines with them (how many, and
      // how the total is shared); every other entry stays as it is.
      bool same(List<EntryRow> a, List<EntryRow> b) {
        final fixedA = a.where((e) => !_isCategoryType(types[e.accountId]));
        final fixedB = {
          for (final e in b)
            if (!_isCategoryType(types[e.accountId])) e.id: e,
        };
        return fixedA.length == fixedB.length &&
            fixedA.every((e) {
              final o = fixedB[e.id];
              return o != null &&
                  o.amountMinor == e.amountMinor &&
                  o.accountId == e.accountId;
            });
      }

      if (now.header.date != s.header.date ||
          now.header.scheduled != s.header.scheduled ||
          now.header.deletedAt != s.header.deletedAt ||
          !same(s.entries, now.entries)) {
        throw LockedException(DbProblem.reconciled);
      }
    }
    // Back from scheduled (moved ahead of today, which uncleared it), every
    // side is as it was.
    final unscheduled =
        !s.header.scheduled &&
        ((await (select(
                  transactions,
                )..where((t) => t.id.equals(s.header.id))).getSingleOrNull())
                ?.scheduled ??
            false);
    await (update(transactions)..where((t) => t.id.equals(s.header.id))).write(
      TransactionsCompanion(
        date: Value(s.header.date),
        time: Value(s.header.time),
        payeeId: Value(s.header.payeeId),
        memo: Value(s.header.memo),
        scheduled: Value(s.header.scheduled),
        deletedAt: Value(s.header.deletedAt),
        updatedAt: Value(_now),
      ),
    );
    // An edit between currencies adds or drops the exchange entries, so the
    // snapshot's set of entries comes back exactly.
    final keep = s.entries.map((e) => e.id).toSet();
    await (delete(entries)..where(
          (x) => x.transactionId.equals(s.header.id) & x.id.isNotIn(keep),
        ))
        .go();
    final was = {
      for (final e in await (select(
        entries,
      )..where((x) => x.transactionId.equals(s.header.id))).get())
        e.id: e.accountId,
    };
    for (final e in s.entries) {
      final n = await (update(entries)..where((x) => x.id.equals(e.id))).write(
        EntriesCompanion(
          accountId: Value(e.accountId),
          amountMinor: Value(e.amountMinor),
          currency: Value(e.currency),
          // A side moved to another account started uncleared there; back
          // in its own, it's as it was.
          cleared:
              unscheduled || (was[e.id] != null && was[e.id] != e.accountId)
              ? Value(e.cleared)
              : const Value.absent(),
        ),
      );
      if (n == 0) await into(entries).insert(e);
    }
    for (final MapEntry(:key, :value) in s.openingTyped.entries) {
      if (await preference(key) != value) await setPreference(key, value);
    }
    // The day the app kept goes back with the date. One the person said, of a
    // paycheck typed by hand, isn't the edit's to change.
    if (s.header.madeHow == MadeHow.scheduled) {
      await setPreference(incomePaydayKey(s.header.id), s.payday);
    }
    await _assertBalanced(s.header.id);
  });

  /// Makes each scheduled move between two currencies into two rows that
  /// have nothing to do with each other: the money out of the one account,
  /// and the money into the other (owner, 2026-12-26). Ones that have
  /// happened stay as they are. Each side goes to Not categorized, but the
  /// money out keeps the category or payment it was already for.
  ///
  /// Every computer and phone that does this makes the same rows. One that
  /// comes back linked, from a device with an older version, loses the
  /// second side again, and that side's own row, while still scheduled,
  /// takes what the device changed. One confirmed there stays linked, as
  /// one that has happened, and that side's own row goes: its money is in.
  Future<void> unlinkScheduledExchanges() => transaction(() async {
    final exchange = await _findEquity(currencyExchangeName);
    if (exchange == null) return;
    int otherOf(int id) => sharedRowId('unlinked', '$id');
    final happened = await customSelect(
      'SELECT DISTINCT t.id AS id FROM transactions t '
      'JOIN entries e ON e.transaction_id = t.id '
      'WHERE t.scheduled = 0 AND t.deleted_at IS NULL AND e.account_id = ?',
      variables: [Variable.withInt(exchange)],
      readsFrom: {transactions, entries},
    ).get();
    if (happened.isNotEmpty) {
      final others = {for (final r in happened) otherOf(r.read<int>('id'))};
      final waiting = await (select(
        transactions,
      )..where((t) => t.scheduled.equals(true) & t.deletedAt.isNull())).get();
      final twice = [
        for (final t in waiting)
          if (others.contains(t.id)) t.id,
      ];
      if (twice.isNotEmpty) await softDeleteMany(twice);
    }
    final linked = await customSelect(
      'SELECT DISTINCT t.id AS id FROM transactions t '
      'JOIN entries e ON e.transaction_id = t.id '
      'WHERE t.scheduled = 1 AND t.deleted_at IS NULL AND e.account_id = ? '
      'ORDER BY t.id',
      variables: [Variable.withInt(exchange)],
      readsFrom: {transactions, entries},
    ).get();
    for (final id in linked.map((r) => r.read<int>('id'))) {
      final header = await (select(
        transactions,
      )..where((t) => t.id.equals(id))).getSingle();
      final rows = await (select(
        entries,
      )..where((e) => e.transactionId.equals(id))).get();
      final sides = rows.where((e) => e.accountId != exchange).toList();
      final from = sides.where((e) => e.amountMinor < 0).firstOrNull;
      final to = sides.where((e) => e.amountMinor > 0).firstOrNull;
      if (rows.length != 4 || from == null || to == null) continue;
      final legs = rows.where((e) => e.accountId == exchange);
      final legFrom = legs
          .where((e) => e.currency == from.currency)
          .firstOrNull;
      final legTo = legs.where((e) => e.currency == to.currency).firstOrNull;
      if (legFrom == null || legTo == null) continue;
      final all = {for (final a in await select(accounts).get()) a.id: a};
      final out = all[from.accountId]!, arrives = all[to.accountId]!;
      final said =
          all[header.planCategoryId ??
              int.tryParse(await preference(spentAsKey(id)) ?? '')];
      final spent =
          said != null &&
          said.type == AccountType.expense &&
          said.deletedAt == null &&
          said.budgetId == out.budgetId &&
          said.currency == from.currency;
      await (update(entries)..where((e) => e.id.equals(legFrom.id))).write(
        EntriesCompanion(
          accountId: Value(
            spent ? said.id : await _notCategorizedIn(out.budgetId),
          ),
        ),
      );
      await (delete(entries)..where((e) => e.id.isIn([to.id, legTo.id]))).go();
      if (header.payeeId == null) {
        await (update(transactions)..where((t) => t.id.equals(id))).write(
          TransactionsCompanion(payeeId: Value(await _payeeId(arrives.name))),
        );
      }
      await _touch(id);
      await _assertBalanced(id);

      final shared = SharedKey('unlinked', '$id');
      final other = otherOf(id);
      final made = await (select(
        transactions,
      )..where((t) => t.id.equals(other))).getSingleOrNull();
      if (made != null) {
        if (made.scheduled && made.deletedAt == null) {
          await (update(transactions)..where((t) => t.id.equals(other))).write(
            TransactionsCompanion(
              date: Value(header.date),
              updatedAt: Value(_now),
            ),
          );
          for (final (into, amount) in [
            (true, to.amountMinor),
            (false, -to.amountMinor),
          ]) {
            await (update(entries)..where(
                  (e) =>
                      e.transactionId.equals(other) &
                      (into
                          ? e.accountId.equals(to.accountId)
                          : e.accountId.equals(to.accountId).not()),
                ))
                .write(EntriesCompanion(amountMinor: Value(amount)));
          }
          await _assertBalanced(other);
        }
        continue;
      }
      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: Value(other),
          date: header.date,
          payeeId: Value(header.payeeId ?? await _payeeId(out.name)),
          memo: Value(header.memo),
          scheduled: const Value(true),
          madeHow: Value(header.madeHow),
          madeOn: Value(header.madeOn),
          createdAt: header.createdAt,
          updatedAt: _now,
        ),
      );
      final holding = await _notCategorizedIn(arrives.budgetId);
      for (final (i, (account, amount)) in [
        (to.accountId, to.amountMinor),
        (holding, -to.amountMinor),
      ].indexed) {
        await into(entries).insert(
          EntriesCompanion.insert(
            id: await _freeId(entries, shared.line(i)),
            transactionId: other,
            accountId: account,
            amountMinor: amount,
            cleared: Cleared.uncleared,
            currency: Value(to.currency),
          ),
        );
      }
      await _assertBalanced(other);
    }
  });

  /// [budget]'s Not categorized, made when it has none.
  Future<int> _notCategorizedIn(int? budget) async {
    final there =
        await (select(accounts)
              ..where(
                (a) =>
                    a.name.isIn(uncategorizedNames) &
                    a.type.equalsValue(AccountType.expense) &
                    a.deletedAt.isNull() &
                    a.archivedAt.isNull() &
                    a.budgetId.equalsNullable(budget),
              )
              ..orderBy([(a) => OrderingTerm(expression: a.id)]))
            .get();
    return there.firstOrNull?.id ??
        await createCategory(uncategorizedNames.first, budget: budget);
  }

  /// The part of an edit that involves two currencies: a transfer between
  /// them, made before 2026-12-26, keeping its accounts or brought back to
  /// one currency. Any other move to another currency is refused. Returns
  /// false when neither side is in another currency, for the plain edit.
  Future<bool> _editAcrossCurrencies({
    required int transactionId,
    required List<EntryRow> rows,
    required EntryRow mine,
    required int? exchangeId,
    int? amount,
    int? counterAccountId,
    int? counterAmount,
  }) async {
    final exchange = rows.where((e) => e.accountId == exchangeId).toList();
    final others = rows
        .where((e) => e.id != mine.id && e.accountId != exchangeId)
        .toList();
    if (others.length != 1) return false;
    final other = others.single;
    final targetId = counterAccountId ?? other.accountId;
    final mineCurrency = Currency.fromCode(mine.currency);
    final target = await (select(
      accounts,
    )..where((a) => a.id.equals(targetId))).getSingle();
    final targetCurrency = _reconcilable.contains(target.type)
        ? Currency.fromCode(target.currency)
        : mineCurrency;
    final newMine = amount ?? mine.amountMinor;
    // A side moved to another account starts over there, as Move to does.
    final moved = targetId != other.accountId;
    if (targetCurrency == mineCurrency) {
      if (exchange.isEmpty) return false;
      // Back to one currency: the exchange legs go.
      await (delete(
        entries,
      )..where((e) => e.id.isIn(exchange.map((x) => x.id)))).go();
      await (update(entries)..where((e) => e.id.equals(mine.id))).write(
        EntriesCompanion(amountMinor: Value(newMine)),
      );
      await (update(entries)..where((e) => e.id.equals(other.id))).write(
        EntriesCompanion(
          accountId: Value(targetId),
          amountMinor: Value(-newMine),
          currency: Value(mineCurrency.code),
          cleared: moved
              ? const Value(Cleared.uncleared)
              : const Value.absent(),
        ),
      );
      return true;
    }
    if (exchange.isEmpty || moved) {
      throw LockedException(DbProblem.otherCurrency);
    }
    final otherSize = counterAmount?.abs() ?? other.amountMinor.abs();
    if (otherSize == 0) {
      throw LockedException(DbProblem.needsOtherAmount);
    }
    // Money leaves one side and arrives on the other, whichever way.
    final newOther = -newMine.sign * otherSize;
    if (newMine == mine.amountMinor && newOther == other.amountMinor) {
      return true; // nothing about the money changed: nothing is written
    }
    await (update(entries)..where((e) => e.id.equals(mine.id))).write(
      EntriesCompanion(amountMinor: Value(newMine)),
    );
    await (update(entries)..where((e) => e.id.equals(other.id))).write(
      EntriesCompanion(amountMinor: Value(newOther)),
    );
    // The legs are updated in place when there are two, one per currency,
    // so an undo finds the same entries it saved.
    final legMine = exchange
        .where((e) => e.currency == mineCurrency.code)
        .firstOrNull;
    final legOther = exchange
        .where((e) => e.currency == targetCurrency.code)
        .firstOrNull;
    if (exchange.length == 2 && legMine != null && legOther != null) {
      await (update(entries)..where((e) => e.id.equals(legMine.id))).write(
        EntriesCompanion(amountMinor: Value(-newMine)),
      );
      await (update(entries)..where((e) => e.id.equals(legOther.id))).write(
        EntriesCompanion(amountMinor: Value(-newOther)),
      );
      return true;
    }
    await (delete(
      entries,
    )..where((e) => e.id.isIn(exchange.map((x) => x.id)))).go();
    final legs = exchangeId ?? await _equityAccount(currencyExchangeName);
    for (final (amount, currency) in [
      (-newMine, mineCurrency),
      (-newOther, targetCurrency),
    ]) {
      await into(entries).insert(
        EntriesCompanion.insert(
          transactionId: transactionId,
          accountId: legs,
          amountMinor: amount,
          cleared: Cleared.uncleared,
          currency: Value(currency.code),
        ),
      );
    }
    return true;
  }

  /// Edits a transaction as seen from [accountId]'s register.
  ///
  /// Date, payee and memo always apply, and [time] when given. [amount] (signed, from [accountId]'s
  /// side) and [counterAccountId] apply only to two-entry transactions; a
  /// split keeps its lines. Reconciled transactions are locked. A posted
  /// transaction moved into the future becomes scheduled.
  ///
  /// With [confirm], a scheduled transaction is confirmed in the same write,
  /// with whatever amount and date it really had (bills vary). Confirming
  /// means it happened, so the date can't be after [today].
  ///
  /// With [keepOwed] as well, money in that came short (half a salary) leaves
  /// the rest scheduled on the planned date, in the same write, with the
  /// payee, memo and other side as confirmed. Never for a transfer between
  /// the user's own accounts: moving less is their own decision. Returns that
  /// remainder's id, or null.
  Future<int?> editTransaction({
    required int transactionId,
    required int accountId,
    required DateTime date,
    required DateTime today,
    String? payee,
    String? memo,
    int? counterAccountId,
    int? amount,
    int? counterAmount,
    bool confirm = false,
    bool keepOwed = false,
    List<SplitPart>? splits,
    ({String? at})? time,
  }) {
    return transaction(() async {
      if (confirm && dateOnly(date).isAfter(dateOnly(today))) {
        throw LockedException(DbProblem.futureConfirm);
      }
      final header = await (select(
        transactions,
      )..where((t) => t.id.equals(transactionId))).getSingle();
      final rows = await (select(
        entries,
      )..where((e) => e.transactionId.equals(transactionId))).get();
      final mine = rows.where((e) => e.accountId == accountId).firstOrNull;
      if (mine == null) throw NotFoundException(DbProblem.notInAccount);
      // Looked up, never made here: an edit in a ledger with no dollars
      // mustn't leave an exchange account behind.
      final exchangeId = await _findEquity(currencyExchangeName);
      final isExchange = rows.any((e) => e.accountId == exchangeId);
      // A reconciled side locks the date, amounts and accounts of the whole
      // transaction, as delete does: a transfer edited from its other account
      // would change the locked side. Payee, memo and category stay editable.
      if ((await _reconciledAmong([transactionId])).isNotEmpty) {
        final others = rows
            .where((e) => e.id != mine.id && e.accountId != exchangeId)
            .toList();
        final types = await _accountTypes();
        final movesAccount =
            counterAccountId != null &&
            others.length == 1 &&
            counterAccountId != others.single.accountId &&
            (_reconcilable.contains(types[counterAccountId]) ||
                _reconcilable.contains(types[others.single.accountId]));
        final otherAmount = others.length == 1
            ? others.single.amountMinor
            : null;
        if (dateKey(date) != header.date ||
            (amount != null && amount != mine.amountMinor) ||
            (isExchange &&
                counterAmount != null &&
                counterAmount.abs() != otherAmount?.abs()) ||
            movesAccount) {
          throw LockedException(DbProblem.reconciled);
        }
      }

      // An opening balance with a new amount or day was typed now (#909).
      if (header.madeHow == MadeHow.opening &&
          (dateKey(date) != header.date ||
              amount != null && amount != mine.amountMinor)) {
        await _openingTyped(
          accountId,
          transactionId,
          openingAsOf(
            await preference(openingAsOfKey(accountId)),
            transactionId,
            dateOnly(date),
          ),
        );
      }

      await _keepBill(
        header,
        date,
        stays:
            !confirm &&
            (header.scheduled || dateOnly(date).isAfter(dateOnly(today))),
      );
      await _keepPayday(
        header,
        date,
        was: mine.amountMinor,
        amount: amount,
        stays: !confirm,
      );
      await (update(
        transactions,
      )..where((t) => t.id.equals(transactionId))).write(
        TransactionsCompanion(
          date: Value(dateKey(date)),
          time: time == null ? const Value.absent() : Value(time.at),
          payeeId: Value(await _payeeId(payee)),
          memo: Value(memo?.trim().isEmpty ?? true ? null : memo!.trim()),
          scheduled: Value(
            !confirm &&
                (header.scheduled || dateOnly(date).isAfter(dateOnly(today))),
          ),
          updatedAt: Value(_now),
        ),
      );
      // Moved ahead of today, a row becomes scheduled: no bank has shown it.
      if (!header.scheduled &&
          !confirm &&
          dateOnly(date).isAfter(dateOnly(today))) {
        await (update(entries)..where(
              (e) =>
                  e.transactionId.equals(transactionId) &
                  e.cleared.equalsValue(Cleared.cleared),
            ))
            .write(const EntriesCompanion(cleared: Value(Cleared.uncleared)));
      }

      if (counterAccountId != null) await _assertLive(counterAccountId);
      if (counterAccountId == accountId) {
        throw LockedException(DbProblem.ownAccount);
      }
      if (splits != null) {
        // A transfer or opening balance isn't shared over categories.
        final types = await _accountTypes();
        if (isExchange ||
            rows.any(
              (e) => e.id != mine.id && !_isCategoryType(types[e.accountId]),
            )) {
          throw NotFoundException(DbProblem.notCategory);
        }
        final total = amount ?? mine.amountMinor;
        final parts = await _splitEntries(splits, total, accountId);
        await (update(entries)..where((e) => e.id.equals(mine.id))).write(
          EntriesCompanion(amountMinor: Value(total)),
        );
        // The lines keep their rows where they can, so the other computers
        // see a line changed rather than one gone and one new.
        final others = rows.where((e) => e.id != mine.id).toList();
        for (final (i, p) in parts.indexed) {
          if (i < others.length) {
            await (update(
              entries,
            )..where((e) => e.id.equals(others[i].id))).write(
              EntriesCompanion(
                accountId: Value(p.categoryId),
                amountMinor: Value(-p.amount),
              ),
            );
          } else {
            await into(entries).insert(
              EntriesCompanion.insert(
                transactionId: transactionId,
                accountId: p.categoryId,
                amountMinor: -p.amount,
                cleared: others.firstOrNull?.cleared ?? Cleared.uncleared,
                currency: Value(mine.currency),
              ),
            );
          }
        }
        if (others.length > parts.length) {
          await (delete(entries)..where(
                (e) => e.id.isIn(others.skip(parts.length).map((o) => o.id)),
              ))
              .go();
        }
      } else if (amount != null ||
          counterAccountId != null ||
          counterAmount != null) {
        if (await _editAcrossCurrencies(
          transactionId: transactionId,
          rows: rows,
          mine: mine,
          exchangeId: exchangeId,
          amount: amount,
          counterAccountId: counterAccountId,
          counterAmount: counterAmount,
        )) {
          await _assertBalanced(transactionId);
          return null;
        }
        final others = rows.where((e) => e.id != mine.id).toList();
        if (others.length != 1) {
          throw NotFoundException(DbProblem.splitNotEditable);
        }
        final newAmount = amount ?? mine.amountMinor;
        await (update(entries)..where((e) => e.id.equals(mine.id))).write(
          EntriesCompanion(amountMinor: Value(newAmount)),
        );
        await (update(
          entries,
        )..where((e) => e.id.equals(others.single.id))).write(
          EntriesCompanion(
            accountId: Value(counterAccountId ?? others.single.accountId),
            amountMinor: Value(-newAmount),
            // Moved to another account, a transfer's side starts uncleared
            // there, as Move to does: that bank hasn't shown it.
            cleared:
                counterAccountId != null &&
                    counterAccountId != others.single.accountId &&
                    _reconcilable.contains(
                      (await _accountTypes())[counterAccountId],
                    )
                ? const Value(Cleared.uncleared)
                : const Value.absent(),
          ),
        );
      }
      await _assertBalanced(transactionId);

      final planned = mine.amountMinor;
      final came = amount ?? planned;
      final others = rows.where((e) => e.id != mine.id).toList();
      if (!confirm ||
          !keepOwed ||
          !header.scheduled ||
          others.length != 1 ||
          planned <= 0 ||
          came <= 0 ||
          came >= planned) {
        return null;
      }
      final other = counterAccountId ?? others.single.accountId;
      if (_reconcilable.contains((await _accountTypes())[other])) return null;
      final rest = await postTransaction(
        date: parseDateKey(header.date),
        payee: payee,
        memo: memo,
        scheduled: true,
        lines: [
          (
            accountId: accountId,
            amount: planned - came,
            cleared: Cleared.uncleared,
          ),
          (
            accountId: other,
            amount: came - planned,
            cleared: Cleared.uncleared,
          ),
        ],
      );
      // The rest of a paycheck is that pay's, and no payday's by itself:
      // there is nothing to ask about it.
      if (header.payScheduleId case final pay?) {
        await setPreference(incomeExtraKey(rest), incomeSource(pay));
      }
      return rest;
    });
  }

  /// Before the scheduled payday of [header] is dated [to]: one that would
  /// then be nearer another payday of its pay keeps its own
  /// ([incomePaydayKey], #910), as a bill does ([_keepBill]). November's pay
  /// confirmed on 11.05 is still November's, not October's come late, so
  /// November's isn't expected again. With [stays] it is still scheduled:
  /// put on another payday that has no pay yet, it is moved to that one, and
  /// keeps nothing. [was] and [amount]: what was planned, and what came.
  Future<void> _keepPayday(
    TransactionRow header,
    DateTime to, {
    required int was,
    int? amount,
    bool stays = false,
  }) async {
    final id = header.payScheduleId;
    if (id == null || !header.scheduled) return;
    final key = incomePaydayKey(header.id);
    final kept = await preference(key);
    // The payday a paycheck typed by hand is was the person's answer.
    if (kept != null && header.madeHow != MadeHow.scheduled) return;
    final p = await _livePaySchedule(id);
    if (p == null) return;
    final on = dateOnly(to);
    final own = kept != null
        ? p.plannedFor(parseDateKey(kept))
        : p.plannedFor(parseDateKey(header.date), paid: was);
    final near = p.plannedFor(on, paid: amount ?? was);
    if (near == own) return setPreference(key, null);
    if (stays && near == on) {
      final said = await _saidPaydays();
      final others =
          await (select(transactions)..where(
                (t) =>
                    t.payScheduleId.equals(id) &
                    t.deletedAt.isNull() &
                    t.id.equals(header.id).not(),
              ))
              .get();
      if (!others.any(
        (t) => p.plannedFor(said[t.id] ?? parseDateKey(t.date)) == on,
      )) {
        return setPreference(key, null);
      }
    }
    await setPreference(key, dateKey(own));
  }

  /// Before the row of [header] is dated [to]: a plan's bill nearer another
  /// of the plan's dates there than its own keeps its own ([billPaidKey],
  /// #344). Rent due 10.01 and confirmed with the day it was paid, 10.20,
  /// is still October's, not November's paid early. With [stays] the row
  /// stays scheduled: put on another of the plan's dates that has no row
  /// yet, it is moved to that one, and keeps nothing.
  Future<void> _keepBill(
    TransactionRow header,
    DateTime to, {
    bool stays = false,
  }) async {
    final category = header.planCategoryId;
    if (category == null || dateKey(to) == header.date) return;
    final key = billPaidKey(header.id);
    if (await preference(key) != null) return;
    final plan = await _datedPlan(category);
    if (plan == null) return;
    final bill = _ownBill(header, plan.plan, plan.pay);
    if (bill == null) return;
    final on = dateOnly(to);
    final skipped = (await _skippedBills())[category] ?? const <DateTime>{};
    // By the plan's dates, and by those there will be: the budget passes
    // over a skipped one but not one paid ahead.
    final near = Budget.billDate(plan.plan, on, pay: plan.pay);
    if (near == bill &&
        Budget.billDate(plan.plan, on, pay: plan.pay, skipped: skipped) ==
            bill) {
      return;
    }
    if (stays && near == on) {
      final others =
          await (select(transactions)..where(
                (t) =>
                    t.planCategoryId.equals(category) &
                    t.deletedAt.isNull() &
                    t.id.equals(header.id).not(),
              ))
              .get();
      final kept = await _billsKept(others.map((t) => t.id));
      if (!others.any((t) => (kept[t.id] ?? parseDateKey(t.date)) == on)) {
        return;
      }
    }
    await setPreference(
      key,
      encodeBillPaid((
        bill: header.id,
        date: bill,
        amount: null,
        skipped: const [],
      )),
    );
  }

  /// [categoryId]'s plan with its pay, while it has payments by date.
  Future<({CategoryPlan plan, PaySchedule? pay})?> _datedPlan(
    int categoryId,
  ) async {
    final row = await (select(
      categoryPlans,
    )..where((p) => p.categoryId.equals(categoryId))).getSingleOrNull();
    if (row == null) return null;
    final plan = _plan(row);
    if (plan.kind != PlanKind.byDate) return null;
    return (
      plan: plan,
      pay: plan.payScheduleId == null
          ? null
          : await _livePaySchedule(plan.payScheduleId!),
    );
  }

  /// Which of [plan]'s bills the row of [header] is, with nothing kept on
  /// it: the one of its very date; else the one its id was made from, as
  /// every scheduled bill's is; else, only while it is still scheduled, the
  /// nearest. Null when that can't be told: a paid row's nearest may be the
  /// wrong one (an older version confirmed it late), so it isn't kept.
  DateTime? _ownBill(
    TransactionRow header,
    CategoryPlan plan,
    PaySchedule? pay,
  ) {
    final d = parseDateKey(header.date);
    final near = Budget.billDate(plan, d, pay: pay);
    if (near == d) return d;
    if (plan.repeats && isSharedRowId(header.id)) {
      // A year either way, and a bill past it: a date is never moved
      // further, and a plan can have thousands.
      final from = DateTime(d.year - 1, d.month, d.day);
      final until = DateTime(d.year + 1, d.month, d.day);
      for (var n = 0; n < 5200; n++) {
        final on = Budget.dueAfter(plan, n, pay: pay);
        if (on.isAfter(until)) break;
        if (on.isBefore(from)) continue;
        if (header.id ==
            sharedRowId('bill', '${plan.categoryId}|${dateKey(on)}')) {
          return on;
        }
      }
    }
    return header.scheduled ? near : null;
  }

  /// The bill's date each of [rowIds] keeps ([billPaidKey], or with [part]
  /// that category's [billPartKey]), by row.
  Future<Map<int, DateTime>> _billsKept(
    Iterable<int> rowIds, {
    int? part,
  }) async {
    final ids = {
      for (final id in rowIds)
        part == null ? billPaidKey(id) : billPartKey(id, part): id,
    };
    if (ids.isEmpty) return const {};
    final rows = await (select(
      preferences,
    )..where((p) => p.key.like('$billPaidPrefix%'))).get();
    return {for (final r in rows) ?ids[r.key]: ?decodeBillPaid(r.value)?.date};
  }

  /// Moves [transactionId]'s side in [fromAccountId] to [toAccountId], for a
  /// transaction entered in the wrong account. The money, date and other side
  /// stay; the moved side starts uncleared, since the other bank hasn't been
  /// checked. A transfer can't move onto its own other side, and reconciled
  /// transactions are locked. Returns what [undoMove] needs.
  Future<MoveRecord> moveToAccount({
    required int transactionId,
    required int fromAccountId,
    required int toAccountId,
  }) => transaction(() async {
    final types = await _accountTypes();
    final target = await (select(
      accounts,
    )..where((a) => a.id.equals(toAccountId))).getSingleOrNull();
    if (!_reconcilable.contains(types[toAccountId]) ||
        target?.deletedAt != null) {
      throw NotFoundException(DbProblem.notAnAccount);
    }
    if ((await _reconciledAmong([transactionId])).isNotEmpty) {
      throw LockedException(DbProblem.reconciled);
    }
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    final mine = rows.where((e) => e.accountId == fromAccountId).toList();
    if (mine.length != 1) throw NotFoundException(DbProblem.notInAccount);
    if (rows.map((e) => e.currency).toSet().length > 1) {
      throw LockedException(DbProblem.otherCurrency);
    }
    // An opening balance or a reconcile adjustment belongs to its account.
    if (rows.any((e) => types[e.accountId] == AccountType.equity)) {
      throw LockedException(DbProblem.openingStays);
    }
    if (rows.any((e) => e.accountId == toAccountId)) {
      throw LockedException(DbProblem.alreadyThere);
    }
    // The amount means something else in another currency.
    if (await currencyOf(fromAccountId) != await currencyOf(toAccountId)) {
      throw LockedException(DbProblem.otherCurrency);
    }
    final record = MoveRecord(
      entryId: mine.single.id,
      transactionId: transactionId,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      cleared: mine.single.cleared,
    );
    await _setEntryAccount(record.entryId, toAccountId, Cleared.uncleared);
    await _touch(transactionId);
    return record;
  });

  /// Undo for [moveToAccount]: back to the first account, cleared as it was.
  /// Refused if the entry has been locked or moved again since.
  Future<void> undoMove(MoveRecord m) => _replayMove(
    m,
    expectAt: m.toAccountId,
    moveTo: m.fromAccountId,
    cleared: m.cleared,
  );

  /// Redo for [moveToAccount].
  Future<void> redoMove(MoveRecord m) => _replayMove(
    m,
    expectAt: m.fromAccountId,
    moveTo: m.toAccountId,
    cleared: Cleared.uncleared,
  );

  Future<void> _replayMove(
    MoveRecord m, {
    required int expectAt,
    required int moveTo,
    required Cleared cleared,
  }) => transaction(() async {
    final e = await (select(
      entries,
    )..where((x) => x.id.equals(m.entryId))).getSingleOrNull();
    if (e == null ||
        e.accountId != expectAt ||
        (await _reconciledAmong([m.transactionId])).isNotEmpty) {
      throw LockedException(DbProblem.changedSince);
    }
    await _setEntryAccount(m.entryId, moveTo, cleared);
    await _touch(m.transactionId);
  });

  Future<void> _setEntryAccount(int entryId, int accountId, Cleared cleared) =>
      (update(entries)..where((e) => e.id.equals(entryId))).write(
        EntriesCompanion(accountId: Value(accountId), cleared: Value(cleared)),
      );

  /// Soft delete: nothing disappears until purged, which makes undo trivial.
  /// Reconciled transactions are locked and throw [LockedException].
  Future<void> softDelete(int transactionId) async {
    await _deleteUnlocked([transactionId]);
  }

  /// Deletes [ids], or throws [LockedException] when a statement holds one.
  /// A row already deleted (another computer's change) isn't a lock.
  Future<void> _deleteUnlocked(List<int> ids) => transaction(() async {
    if ((await _reconciledAmong(ids)).isNotEmpty) {
      throw LockedException(DbProblem.reconciled);
    }
    await softDeleteMany(ids);
  });

  Future<void> restore(int transactionId) =>
      (update(transactions)..where((t) => t.id.equals(transactionId))).write(
        const TransactionsCompanion(deletedAt: Value(null)),
      );

  Future<int> addAccount({
    required String name,
    required AccountType type,
    String? institution,
    String? mask,
    String? group,
    int sortOrder = 0,
    SharedKey? shared,
  }) async => into(accounts).insert(
    AccountsCompanion.insert(
      id: await _freeId(accounts, shared),
      name: name,
      type: type,
      institution: Value(institution),
      mask: Value(mask),
      sidebarGroup: Value(group),
      sortOrder: Value(sortOrder),
    ),
  );

  // ---------- accounts ----------

  static const openingBalancesName = openingBalancesAccountName;

  /// The sidebar group a new or changed account goes in, which is also
  /// where the Type the user picked is kept: cash and a bank account are
  /// both assets to the ledger, and only this tells them apart.
  static String groupFor(AccountType type, {bool cash = false}) =>
      type == AccountType.liability
      ? LedgerGroups.credit
      : (cash ? LedgerGroups.cash : LedgerGroups.bank);

  /// A bank account or credit card, last in the sidebar.
  Future<int> createAccount({
    required String name,
    required AccountType type,
    Currency currency = Currency.mnt,
    bool cash = false,
    int? budget,
  }) => transaction(() async {
    final last =
        await (selectOnly(accounts)..addColumns([accounts.sortOrder.max()]))
            .map((r) => r.read(accounts.sortOrder.max()))
            .getSingle();
    final id = await addAccount(
      name: name.trim(),
      type: type,
      group: groupFor(type, cash: cash),
      sortOrder: (last ?? 0) + 1,
    );
    await (update(accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(
        currency: Value(currency.code),
        budgetId: Value(budget),
      ),
    );
    return id;
  });

  // ---------- budgets (#675) ----------

  /// A new budget named [name], after the others; its id. It starts with no
  /// accounts and no categories.
  /// [id] puts back one [removeBudget] took out, for redo.
  Future<int> createBudget(String name, {int? id}) => transaction(() async {
    final last =
        await (selectOnly(budgets)..addColumns([budgets.sortOrder.max()]))
            .map((r) => r.read(budgets.sortOrder.max()))
            .getSingle();
    return into(budgets).insert(
      BudgetsCompanion.insert(
        id: id == null ? const Value.absent() : Value(id),
        name: name.trim(),
        sortOrder: Value((last ?? 0) + 1),
      ),
    );
  });

  /// Takes out budget [id], made and then undone: only while nothing is in
  /// it (deleting a budget with its accounts is another thing, #675).
  Future<void> removeBudget(int id) => transaction(() async {
    final used = await (select(
      accounts,
    )..where((a) => a.budgetId.equals(id))).get();
    if (used.isNotEmpty) {
      throw StateError('budget $id still has ${used.length} accounts');
    }
    await (delete(budgets)..where((b) => b.id.equals(id))).go();
  });

  /// Deletes budget [id] (#675, piece 6). With [keep], its accounts and
  /// categories, and so every row, move into the first budget, each category
  /// with what it had left ([countsFromOwnStart], [noLongerSpent]). Without,
  /// its accounts go as Delete on an account takes them (every row only
  /// theirs, a transfer with another budget keeping that side), and its
  /// categories go too; one that still has rows from another budget's
  /// account moves into the first budget instead, so no row is left with
  /// nothing. Its own settings go, and this computer opens the first
  /// budget if it had it open. Soft, like every delete: [restoreBudget]
  /// puts it all back.
  Future<DeletedBudget> deleteBudget(int id, {required bool keep}) =>
      transaction(() async {
        final own = await (select(
          accounts,
        )..where((a) => a.budgetId.equals(id) & a.deletedAt.isNull())).get();
        final moved = <int>[];
        final gone = <DeletedAccount>[];
        final goneCategories = <DeletedCategory>[];
        final from = <String, String?>{};
        final amounts = <int>[];
        var periodPay = <int>[];
        final before = keep ? await loadLedger() : null;
        if (before != null) {
          moved.addAll(own.map((a) => a.id));
          for (final e in countsFromOwnStart(before, id).entries) {
            final key = '${BudgetKeys.fromPrefix}${e.key}';
            from[key] = await preference(key);
            await setPreference(key, dateKey(e.value));
          }
          // The Budget page stays viewed as the first budget's was.
          periodPay = [
            for (final p
                in await (select(paySchedules)..where(
                      (p) =>
                          p.definesPeriod.equals(true) &
                          p.accountId.isIn(moved),
                    ))
                    .get())
              p.id,
          ];
          await (update(paySchedules)..where((p) => p.id.isIn(periodPay)))
              .write(const PaySchedulesCompanion(definesPeriod: Value(false)));
        } else {
          for (final a in own) {
            if (_reconcilable.contains(a.type)) {
              gone.add(await deleteAccount(a.id));
            }
          }
          for (final a in own) {
            if (a.type != AccountType.expense) continue;
            if (await categoryEntryCount(a.id) == 0) {
              goneCategories.add(await deleteCategory(a.id));
            } else {
              moved.add(a.id);
            }
          }
        }
        await (update(accounts)..where((a) => a.id.isIn(moved))).write(
          const AccountsCompanion(budgetId: Value(null)),
        );
        final prefix = 'budgets.$id.';
        final prefs = {
          for (final p in await (select(
            preferences,
          )..where((p) => p.key.like('$prefix%'))).get())
            p.key: p.value,
        };
        for (final key in prefs.keys) {
          await setPreference(key, null);
        }
        final open = await preference(SyncKeys.openBudget);
        if (open == '$id') await setPreference(SyncKeys.openBudget, null);
        await (update(budgets)..where((b) => b.id.equals(id))).write(
          BudgetsCompanion(deletedAt: Value(_now)),
        );
        if (before != null) {
          for (final a in noLongerSpent(
            before,
            await loadLedger(),
            id,
            today: DateTime.now(),
          )) {
            final row = await _freeId(
              budgetAmounts,
              // The same on every device, so two that both answer write one.
              SharedKey('one-budget', '$id|${a.categoryId}|${dateKey(a.date)}'),
            );
            amounts.add(
              await into(budgetAmounts).insert(
                BudgetAmountsCompanion.insert(
                  id: row,
                  categoryId: a.categoryId,
                  date: dateKey(a.date),
                  amountMinor: a.amount,
                ),
              ),
            );
          }
        }
        return (
          id: id,
          moved: moved,
          accounts: gone,
          categories: goneCategories,
          prefs: prefs,
          wasOpen: open == '$id',
          from: from,
          amounts: amounts,
          periodPay: periodPay,
        );
      });

  /// Puts back what [deleteBudget] took, newest first.
  Future<void> restoreBudget(DeletedBudget d) => transaction(() async {
    await (update(budgets)..where((b) => b.id.equals(d.id))).write(
      const BudgetsCompanion(deletedAt: Value(null)),
    );
    for (final e in d.prefs.entries) {
      await setPreference(e.key, e.value);
    }
    await (update(accounts)..where((a) => a.id.isIn(d.moved))).write(
      AccountsCompanion(budgetId: Value(d.id)),
    );
    for (final c in d.categories.reversed) {
      await undeleteCategory(c);
    }
    for (final a in d.accounts.reversed) {
      await undeleteAccount(a);
    }
    await (delete(budgetAmounts)..where((b) => b.id.isIn(d.amounts))).go();
    for (final e in d.from.entries) {
      await setPreference(e.key, e.value);
    }
    await (update(paySchedules)..where((p) => p.id.isIn(d.periodPay))).write(
      const PaySchedulesCompanion(definesPeriod: Value(true)),
    );
    if (d.wasOpen) await setPreference(SyncKeys.openBudget, '${d.id}');
  });

  /// What Move to budget… did up to 0.210: no page calls it since the app
  /// has one budget (#933), but an older version still does, and the tests
  /// of what comes in from one ([refileAcrossBudgets]) make its move with it.
  ///
  /// Moves account [accountId] into budget [to] (null: the first) with its
  /// whole history (#685, the owner's pick of three, ADR 0004 "Move an
  /// account to another budget"). Each of its rows filed under a category
  /// of the budget it leaves is filed under [to]'s open category of the
  /// same name in the same currency, made there when [to] has none, and
  /// Not categorized under [to]'s own; Income is the one income category,
  /// and stays. A deleted row only goes into one [to] has already: a
  /// category is made only for rows the window counted.
  ///
  /// A category of the budget it leaves that it paid: its recurring
  /// payment moves to [to]'s category of the same name when it is in
  /// [plansWith] (the window's box, owner's pick), still paid from it; else
  /// the category is paid from that budget's first account in its currency
  /// instead ([_firstPaidFrom]), or none, its recurring payments with it.
  /// [startOn] moves [to]'s first day back to that day, so its older rows
  /// count there (owner's pick). [redoOf] is the move undone, for redo:
  /// the categories it made are brought back rather than made again, and
  /// its recurring payments' very bills rather than new ones (#719).
  /// [undoAccountMove] puts it all back.
  Future<MovedAccount> moveAccountToBudget(
    int accountId,
    int? to, {
    DateTime? today,
    MovedAccount? redoOf,
    Set<int> plansWith = const {},
    DateTime? startOn,
  }) => transaction(() async {
    final made = redoOf?.made ?? const <int>[];
    final account = await (select(
      accounts,
    )..where((a) => a.id.equals(accountId))).getSingle();
    if (!_reconcilable.contains(account.type)) {
      throw NotFoundException(DbProblem.notCategory);
    }
    // The window was open while another computer's change deleted it.
    if (to != null) {
      final live =
          await (select(budgets)
                ..where((b) => b.id.equals(to) & b.deletedAt.isNull()))
              .getSingleOrNull();
      if (live == null) throw NotFoundException(DbProblem.notCategory);
    }
    final from = account.budgetId;
    if (from == to) {
      return (
        accountId: accountId,
        from: from,
        to: to,
        refiled: const <int, int>{},
        made: const <int>[],
        paidFrom: const <(int, CategoryMoney)>[],
        plans: const <(int, CategoryPlan?, PlanChange)>[],
        began: null,
        spentAs: const <String, String?>{},
        ties: const <MovedTies>[],
      );
    }
    for (final id in made) {
      await (update(accounts)..where((a) => a.id.equals(id))).write(
        const AccountsCompanion(deletedAt: Value(null)),
      );
    }
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(budgetId: Value(to)),
    );

    final types = {for (final a in await select(accounts).get()) a.id: a};
    final into = <int, int>{};
    final madeNow = <int>[];
    // [to]'s category for [c]: its open one of the same name, or with
    // [make] one made.
    Future<int?> target(Account c, {bool make = true}) async {
      if (into[c.id] case final id?) return id;
      final holding = uncategorizedNames.contains(c.name);
      final same = types.values.where(
        (a) =>
            a.type == AccountType.expense &&
            a.deletedAt == null &&
            a.archivedAt == null &&
            a.budgetId == to &&
            (holding
                ? uncategorizedNames.contains(a.name)
                : a.currency == c.currency &&
                      a.name.trim().toLowerCase() ==
                          c.name.trim().toLowerCase()),
      );
      if (same.isNotEmpty) return into[c.id] = same.first.id;
      if (!make) return null;
      final id = await createCategory(
        holding ? uncategorizedNames.first : c.name,
        currency: Currency.fromCode(c.currency),
        budget: to,
      );
      if (!made.contains(id)) {
        madeNow.add(id);
        if (!holding) await _copyCategory(c, id);
      }
      types[id] = await (select(
        accounts,
      )..where((a) => a.id.equals(id))).getSingle();
      return into[c.id] = id;
    }

    // Its own budget's categories paid from it: an account pays only its
    // budget's (#675).
    final paidFrom = <(int, CategoryMoney)>[];
    final plans = <(int, CategoryPlan?, PlanChange)>[];
    final now = today ?? DateTime.now();
    // A plan written, or on redo written again with the bills it made the
    // first time, in the order the first time wrote them.
    final again = [...?redoOf?.plans];
    Future<PlanChange> writePlan(
      int id,
      CategoryPlan? plan, {
      ({Set<int> bills, Set<DateTime> waiting})? came,
    }) async {
      if (again.isNotEmpty && again.first.$1 == id) {
        final (_, _, change) = again.removeAt(0);
        await redoPlanChange(id, plan, change);
        return change;
      }
      again.clear();
      return changeCategoryPlan(id, plan, now, came: came);
    }

    // The recurring payments that go with it, by the category they leave:
    // written on the other budget's once its rows are there too.
    final going =
        <
          int,
          ({
            int to,
            CategoryPlan plan,
            Currency currency,
            Set<int> bills,
            Set<DateTime> waiting,
          })
        >{};
    final ties = <MovedTies>[];

    for (final c in types.values.toList()) {
      if (c.type != AccountType.expense ||
          c.deletedAt != null ||
          c.budgetId != from) {
        continue;
      }
      final row = await (select(
        categoryPlans,
      )..where((p) => p.categoryId.equals(c.id))).getSingleOrNull();
      final p = row == null ? null : _plan(row);
      final paysHere = await _paidFromOf(c.id) == accountId;
      if (!paysHere && p?.paidFrom != accountId) continue;
      final currency = Currency.fromCode(c.currency);
      if (p != null && plansWith.contains(c.id)) {
        // Its recurring payment goes with the account: the same plan on
        // the other budget's category, still paid from it. The very
        // payments still to come from it go too, one paid in part with
        // what is left of it (#826).
        final t = (await target(c))!;
        final bills = await _comingLinesIn(accountId, c.id);
        ties.add(await _moveTies(c.id, t, bills, plan: true));
        final change = await writePlan(c.id, null);
        plans.add((c.id, null, change));
        going[c.id] = (
          to: t,
          plan: p.forCategory(t).withPaidFrom(accountId),
          currency: currency,
          bills: bills,
          waiting: await _billDays(change.removed, p),
        );
        continue;
      }
      final next = await _firstPaidFrom(currency, budget: from);
      if (paysHere) {
        paidFrom.add((
          c.id,
          await setCategoryMoney(c.id, currency: currency, paidFrom: next),
        ));
      }
      // Its coming bills go to the new payer: one that names the account,
      // and a dated one that follows the category's Paid from, whose bills
      // were scheduled on it (the plan then names the payer, as Edit
      // saves it).
      final follows =
          p != null &&
          paysHere &&
          p.paidFrom == null &&
          p.kind == PlanKind.byDate;
      if (p != null && (p.paidFrom == accountId || follows)) {
        final then = p.withPaidFrom(next);
        plans.add((c.id, then, await writePlan(c.id, then)));
      }
    }

    // Each row's lines in the budget it leaves, to [to]'s of one name.
    final own = await (select(
      entries,
    )..where((e) => e.accountId.equals(accountId))).get();
    final txns = {
      for (final t in await (select(
        transactions,
      )..where((t) => t.id.isIn(own.map((e) => e.transactionId)))).get())
        t.id: t,
    };
    final lines =
        await (select(entries)..where(
              (e) =>
                  e.transactionId.isIn(txns.keys) &
                  e.accountId.equals(accountId).not(),
            ))
            .get();
    final refiled = <int, int>{};
    for (final e in lines) {
      final c = types[e.accountId];
      if (c == null || c.type != AccountType.expense || c.budgetId != from) {
        continue;
      }
      // A deleted row only goes into one [to] has; a recurring payment's
      // bill that moved to another payer was deleted above.
      final t = txns[e.transactionId]!;
      final id = await target(c, make: t.deletedAt == null);
      if (id == null) continue;
      await (update(entries)..where((x) => x.id.equals(e.id))).write(
        EntriesCompanion(accountId: Value(id)),
      );
      refiled[e.id] = e.accountId;
      await _touch(e.transactionId);
    }

    // Money it sends to a third budget's account is spent in the budget it
    // is in, under the category picked on the row (#675 piece 4): that
    // category goes with it as a row's line does.
    final spentAs = <String, String?>{};
    final mine = {for (final e in own) e.transactionId: e};
    for (final e in lines) {
      final o = mine[e.transactionId]!;
      final other = types[e.accountId];
      if (o.amountMinor >= 0 ||
          other == null ||
          !_reconcilable.contains(other.type) ||
          other.budgetId == from ||
          other.budgetId == to) {
        continue;
      }
      final key = spentAsKey(e.transactionId);
      final was = await preference(key);
      final c = types[int.tryParse(was ?? '')];
      if (c == null || c.type != AccountType.expense || c.budgetId != from) {
        continue;
      }
      final t = txns[e.transactionId]!;
      final id = await target(c, make: t.deletedAt == null);
      if (id == null) continue;
      spentAs[key] = was;
      await setPreference(key, '$id');
    }

    // The payments its rows had made (#826): they go with the plan, so
    // that one paid isn't to pay again there. A plan that stays keeps them
    // paid, and a row taken as one, in the other budget now, can pay one of
    // its own. A payment confirmed on its own row stays that payment: only
    // the row says it was paid.
    for (final c in {
      ...going.keys,
      ...refiled.values,
      ...spentAs.values.map((v) => int.parse(v!)),
    }) {
      final to = going[c]?.to;
      final rows = <int>{};
      for (final id in await _tiedTo(c, coming: false, deleted: to != null)) {
        if (txns.containsKey(id) && !await _isUnder(id, c)) rows.add(id);
      }
      ties.add(
        await _moveTies(c, to, to == null ? await _takenAs(rows, c) : rows),
      );
    }
    for (final g in going.values) {
      final came = (bills: g.bills, waiting: g.waiting);
      plans.add((g.to, g.plan, await writePlan(g.to, g.plan, came: came)));
      paidFrom.add((
        g.to,
        await setCategoryMoney(g.to, currency: g.currency, paidFrom: accountId),
      ));
    }

    ({String key, String? before})? began;
    if (startOn != null) {
      final key = BudgetListKeys.own(BudgetKeys.began, to);
      began = (key: key, before: await preference(key));
      await setPreference(key, dateKey(dateOnly(startOn)));
    }
    return (
      accountId: accountId,
      from: from,
      to: to,
      refiled: refiled,
      made: [...made, ...madeNow],
      paidFrom: paidFrom,
      plans: plans,
      began: began,
      spentAs: spentAs,
      ties: ties,
    );
  });

  /// Puts an account or category of a budget that is gone into the first
  /// (#933): one added on a device that hadn't heard the budget was moved or
  /// deleted. It would be on no page. Every device writes the very same.
  Future<void> _adoptStrays() async {
    if (!await hasStrays()) return;
    final here = selectOnly(budgets)
      ..addColumns([budgets.id])
      ..where(budgets.deletedAt.isNull());
    await (update(accounts)..where(
          (a) =>
              a.deletedAt.isNull() &
              a.budgetId.isNotNull() &
              a.budgetId.isNotInQuery(here),
        ))
        .write(const AccountsCompanion(budgetId: Value(null)));
  }

  /// [refileAcrossBudgets] when something is in a budget that is gone, as a
  /// ledger opens.
  Future<void> refileStrays() async {
    if (await hasStrays()) await refileAcrossBudgets();
  }

  /// Whether an account or category is in a budget that is gone.
  Future<bool> hasStrays() async => (await customSelect(
    'SELECT 1 FROM accounts WHERE deleted_at IS NULL '
    'AND budget_id IS NOT NULL AND budget_id NOT IN '
    '(SELECT id FROM budgets WHERE deleted_at IS NULL) LIMIT 1',
  ).get()).isNotEmpty;

  /// Files a row whose category is another budget's than its account's
  /// under its account's own budget (#719): a row typed on a phone or
  /// another computer before it heard the account was moved (Visa moved to
  /// Business; a receipt on Visa under Household's Groceries) comes in
  /// that way, and would count in Household with no account and in
  /// Business with no category. It goes under the account's budget's open
  /// category of the same name in the same currency, as
  /// [moveAccountToBudget] files it, else under that budget's Not
  /// categorized (found, or made under the one id every computer gives
  /// it), where the person files it.
  ///
  /// A row between two budgets' accounts is left: its category there is
  /// a setting, not a line. Written as this computer's own change, so the
  /// others take it; two that both do it write the very same thing.
  /// Returns how many lines were refiled.
  Future<int> refileAcrossBudgets() => transaction(() async {
    await _adoptStrays();
    final all = {for (final a in await select(accounts).get()) a.id: a};
    final lines = await (select(entries).join([
      innerJoin(transactions, transactions.id.equalsExp(entries.transactionId)),
    ])..where(transactions.deletedAt.isNull())).get();
    final byTxn = <int, List<EntryRow>>{};
    for (final r in lines) {
      final e = r.readTable(entries);
      (byTxn[e.transactionId] ??= []).add(e);
    }
    final into = <String, int>{};
    Future<int> target(Account c, int? budget) async {
      final key = '${c.id}|$budget';
      if (into[key] case final id?) return id;
      final holding = uncategorizedNames.contains(c.name);
      bool open(Account a) =>
          a.type == AccountType.expense &&
          a.deletedAt == null &&
          a.archivedAt == null &&
          a.budgetId == budget;
      final same = all.values.where(
        (a) =>
            open(a) &&
            !holding &&
            a.currency == c.currency &&
            a.name.trim().toLowerCase() == c.name.trim().toLowerCase(),
      );
      if (same.isNotEmpty) return into[key] = same.first.id;
      final loose = all.values.where(
        (a) => open(a) && uncategorizedNames.contains(a.name),
      );
      if (loose.isNotEmpty) return into[key] = loose.first.id;
      final id = await createCategory(uncategorizedNames.first, budget: budget);
      all[id] = await (select(
        accounts,
      )..where((a) => a.id.equals(id))).getSingle();
      return into[key] = id;
    }

    var refiled = 0;
    // In one order, so that every computer does the same.
    for (final row in byTxn.keys.toList()..sort()) {
      final es = byTxn[row]!;
      final budgetsOf = {
        for (final e in es)
          if (all[e.accountId] case final a?
              when _reconcilable.contains(a.type))
            a.budgetId,
      };
      // No account, or money between two budgets.
      if (budgetsOf.length != 1) continue;
      final budget = budgetsOf.single;
      final left = <int, int>{};
      for (final e in es) {
        final c = all[e.accountId];
        if (c == null ||
            c.type != AccountType.expense ||
            c.budgetId == budget) {
          continue;
        }
        final id = await target(c, budget);
        await (update(entries)..where((x) => x.id.equals(e.id))).write(
          EntriesCompanion(accountId: Value(id)),
        );
        left[c.id] = id;
        refiled++;
      }
      for (final MapEntry(key: from, value: to) in left.entries) {
        await _refiledTie(row, from, to, {for (final e in es) e.accountId});
      }
    }
    return refiled;
  });

  /// The payment of [from] that [rowId] was, in one of [accounts], once
  /// [refileAcrossBudgets] has filed it under [to] (#826). Gone with the
  /// account to [to]'s plan, it is that plan's too, unless that one has the
  /// day's already. A plan that stayed behind keeps what was paid, as
  /// [moveAccountToBudget] leaves it. One still to come that the plan it is
  /// in has, or schedules from another account, goes.
  Future<void> _refiledTie(
    int rowId,
    int from,
    int to,
    Set<int> accounts,
  ) async {
    if (!(await _tiedTo(from, coming: true)).contains(rowId) ||
        await _isUnder(rowId, from)) {
      return;
    }
    final row = await (select(
      transactions,
    )..where((t) => t.id.equals(rowId))).getSingle();
    if (await _datedPlan(from) != null) {
      if (row.scheduled) return _dropPlanBills([rowId]);
      await _moveTies(from, null, await _takenAs([rowId], from));
      return;
    }
    final plan = (await _datedPlan(to))?.plan;
    if (plan == null || !accounts.contains(plan.paidFrom)) {
      await _moveTies(from, null, [rowId]);
      return;
    }
    final others = (await _tiedTo(to, coming: true))..remove(rowId);
    final there = await _billDays(others, plan, part: to);
    final days = await _billDays([rowId], plan, part: from);
    if (!days.any(there.contains)) {
      await _moveTies(from, to, [rowId]);
    } else if (row.scheduled) {
      await _dropPlanBills([rowId]);
    } else {
      await _moveTies(from, null, [rowId]);
    }
  }

  /// What a category [moveAccountToBudget] makes takes from the one it
  /// stands for (#719): its group and note, whether it was picked as a
  /// fund, and a plan without a due date, which says its type and whether
  /// it carries over. A plan with a due date makes payments, and goes only
  /// when the window's box says so.
  Future<void> _copyCategory(Account from, int to) async {
    await setCategoryDetails(to, group: from.budgetGroup, note: from.note);
    final row = await (select(
      categoryPlans,
    )..where((p) => p.categoryId.equals(from.id))).getSingleOrNull();
    final plan = row == null ? null : _plan(row);
    if (plan != null && plan.kind != PlanKind.byDate) {
      await setCategoryPlan(to, plan.forCategory(to));
    }
    if (await preference(BudgetKeys.fund(from.id)) case final fund?) {
      await setPreference(BudgetKeys.fund(to), fund);
    }
    await setPreference(
      BudgetKeys.importance(to),
      await preference(BudgetKeys.importance(from.id)),
    );
  }

  /// Puts back what [moveAccountToBudget] did, newest first: the first
  /// day, the payments its rows had made, the rows' categories, the categories it made (soft-deleted, for
  /// redo to bring back), the plans and what paid them, and the budget.
  Future<void> undoAccountMove(MovedAccount m) => transaction(() async {
    if (m.began case final b?) await setPreference(b.key, b.before);
    for (final t in m.ties.reversed) {
      await _putTiesBack(t);
    }
    for (final e in m.spentAs.entries) {
      await setPreference(e.key, e.value);
    }
    final txns = <int>{};
    for (final e in m.refiled.entries) {
      final row = await (select(
        entries,
      )..where((x) => x.id.equals(e.key))).getSingleOrNull();
      if (row == null) continue;
      await (update(entries)..where((x) => x.id.equals(e.key))).write(
        EntriesCompanion(accountId: Value(e.value)),
      );
      txns.add(row.transactionId);
    }
    for (final id in txns) {
      await _touch(id);
    }
    for (final (id, money) in m.paidFrom.reversed) {
      await restoreCategoryMoney(id, money);
    }
    for (final (id, _, change) in m.plans.reversed) {
      await undoPlanChange(id, change);
    }
    for (final id in m.made) {
      await (update(accounts)..where((a) => a.id.equals(id))).write(
        AccountsCompanion(deletedAt: Value(_now)),
      );
    }
    await (update(accounts)..where((a) => a.id.equals(m.accountId))).write(
      AccountsCompanion(budgetId: Value(m.from)),
    );
  });

  /// Names budget [id] (null: the first, whose name is a setting, as it has
  /// no row). A null [name] takes the first budget back to no name of its
  /// own, for undo.
  Future<void> renameBudget(int? id, String? name) async {
    if (id == null) {
      await setPreference(BudgetListKeys.firstName, name?.trim());
      return;
    }
    await (update(budgets)..where((b) => b.id.equals(id))).write(
      BudgetsCompanion(name: Value((name ?? '').trim())),
    );
  }

  /// Marks what an account is for on the Savings steps; null clears it.
  Future<void> setAccountRole(int accountId, AccountRole? role) =>
      (update(accounts)..where((a) => a.id.equals(accountId))).write(
        AccountsCompanion(role: Value(role)),
      );

  /// What [categoryId] has assigned for the period [start]–[end]: every
  /// amount it has in the period goes, and one dated [start] takes their
  /// place (none for 0). Returns what went, each on its own date, for
  /// [restoreBudgetAmounts]. Amounts can sit anywhere in a period after
  /// Settings switched between months and pay periods.
  Future<List<BudgetAmount>> setBudgetAmount(
    int categoryId,
    DateTime start,
    DateTime end,
    int amount, {
    List<({DateTime date, int amount})>? rows,
  }) => transaction(() async {
    await _assertOwnCategory(categoryId);
    final before = await _budgetIn(categoryId, start, end);
    await _clearBudgetIn(categoryId, start, end);
    // One amount dated at the span's start, or, for a category whose own
    // period isn't the span's, [rows] dated in each of its periods
    // ([Budget.spread]); every row must fall in the span.
    final s = dateOnly(start), e = dateOnly(end);
    for (final r in rows ?? [(date: s, amount: amount)]) {
      final d = dateOnly(r.date);
      if (r.amount == 0) continue;
      if (d.isBefore(s) || d.isAfter(e)) {
        throw ArgumentError('budget amount dated outside its span');
      }
      await into(budgetAmounts).insert(
        BudgetAmountsCompanion.insert(
          // One id for what a category is assigned on a day, the same on
          // every computer (ADR 0005 step 4, from the reviews): two
          // computers assigning it are one row changed two ways, never two
          // rows added together. Rows made before keep theirs.
          id: await _freeId(
            budgetAmounts,
            SharedKey('budget', '$categoryId|${dateKey(d)}'),
          ),
          categoryId: categoryId,
          date: dateKey(d),
          amountMinor: r.amount,
        ),
      );
    }
    return before;
  });

  /// Undo for [setBudgetAmount]: [categoryId]'s amounts in [start]–[end]
  /// back to [before], the same rows on their own dates.
  Future<void> restoreBudgetAmounts(
    int categoryId,
    DateTime start,
    DateTime end,
    List<BudgetAmount> before,
  ) => transaction(() async {
    await _clearBudgetIn(categoryId, start, end);
    for (final b in before) {
      await into(budgetAmounts).insert(
        BudgetAmountsCompanion.insert(
          id: Value.absentIfNull(b.id),
          categoryId: b.categoryId,
          date: dateKey(dateOnly(b.date)),
          amountMinor: b.amount,
        ),
      );
    }
  });

  /// Every amount dated in [start]–[end] moves to [to]. Returns what moved
  /// with its old date, for [unmoveBudgetAmounts].
  /// Only [budget]'s categories' (null: the first's): another budget
  /// begins on its own day (#675).
  Future<List<BudgetAmount>> moveBudgetAmounts(
    DateTime start,
    DateTime end,
    DateTime to, {
    int? budget,
  }) => transaction(() async {
    final its = [
      for (final a
          in await (select(accounts)..where(
                (a) => budget == null
                    ? a.budgetId.isNull()
                    : a.budgetId.equals(budget),
              ))
              .get())
        a.id,
    ];
    Expression<bool> mine($BudgetAmountsTable b) =>
        _dateIn(b, start, end) & b.categoryId.isIn(its);
    final moved = [
      for (final b in await (select(budgetAmounts)..where(mine)).get())
        _budgetAmount(b),
    ];
    await (update(budgetAmounts)..where(mine)).write(
      BudgetAmountsCompanion(date: Value(dateKey(dateOnly(to)))),
    );
    return moved;
  });

  /// Undo for [moveBudgetAmounts].
  Future<void> unmoveBudgetAmounts(List<BudgetAmount> moved) =>
      transaction(() async {
        for (final b in moved) {
          await (update(budgetAmounts)..where((r) => r.id.equals(b.id!))).write(
            BudgetAmountsCompanion(date: Value(dateKey(b.date))),
          );
        }
      });

  /// Several categories' amounts for the period [start]–[end] in one write
  /// (the plans' amounts, assigned together). Returns what each had, for
  /// [restoreBudgetAmountsOf].
  Future<Map<int, List<BudgetAmount>>> setBudgetAmounts(
    Map<int, List<({DateTime date, int amount})>> rows,
    DateTime start,
    DateTime end,
  ) => transaction(() async {
    return {
      for (final e in rows.entries)
        e.key: await setBudgetAmount(e.key, start, end, 0, rows: e.value),
    };
  });

  /// Undo for [setBudgetAmounts].
  Future<void> restoreBudgetAmountsOf(
    Map<int, List<BudgetAmount>> before,
    DateTime start,
    DateTime end,
  ) => transaction(() async {
    for (final e in before.entries) {
      await restoreBudgetAmounts(e.key, start, end, e.value);
    }
  });

  /// Gives [categoryId] the plan [plan], or takes its plan away with null.
  /// Returns the plan it had, so undo can put it back. The bills the old
  /// plan had scheduled go with it unless the new one has the same bill
  /// in the same account ([ensurePlanBills] schedules the new plan's);
  /// confirmed ones stay. [changeCategoryPlan] does the same and keeps
  /// what it took away and made, for an exact undo.
  Future<CategoryPlan?> setCategoryPlan(int categoryId, CategoryPlan? plan) =>
      transaction(() async => (await _changePlan(categoryId, plan)).before);

  /// [setCategoryPlan], then the new plan's next bill scheduled, with
  /// what it took away and made kept for [undoPlanChange] and
  /// [redoPlanChange]. [came] is said when the plan came whole from another
  /// category ([moveAccountToBudget]): the payments of it that came along,
  /// which stay, and the days of those to schedule anew. Its dates weren't
  /// typed now, so none gone by is asked for but those.
  Future<PlanChange> changeCategoryPlan(
    int categoryId,
    CategoryPlan? plan,
    DateTime today, {
    ({Set<int> bills, Set<DateTime> waiting})? came,
  }) => transaction(() async {
    final c = await _changePlan(
      categoryId,
      plan,
      keep: came?.bills ?? const {},
    );
    final gone = await _billsGoneBy(
      plan,
      came == null ? c.before : plan,
      c.removed,
      today,
    );
    final made = await ensurePlanBills(
      today,
      only: categoryId,
      gone: {...gone, ...?came?.waiting},
    );
    return (before: c.before, removed: c.removed, made: made);
  });

  /// The days gone by [plan] has a bill on as it's saved, which only a save
  /// can know: the date typed, when it's a new one ("If I say 11/01 and
  /// it's in the past, I still want it there"), and each overdue bill in
  /// [removed] that is still one of its dates, so a new amount doesn't lose
  /// it. A date merely kept isn't typed: nothing from before it is asked.
  Future<Set<DateTime>> _billsGoneBy(
    CategoryPlan? plan,
    CategoryPlan? before,
    List<int> removed,
    DateTime today,
  ) async {
    if (plan == null || plan.kind != PlanKind.byDate) return const {};
    final t = dateOnly(today);
    final pay = plan.payScheduleId == null
        ? null
        : await _livePaySchedule(plan.payScheduleId!);
    final out = <DateTime>{};
    if (plan.due != null && plan.due != before?.due) {
      final first = Budget.dueAfter(plan, 0, pay: pay);
      if (first.isBefore(t)) out.add(first);
      // Twice a month: the other day can have gone by as well.
      if (plan.monthDays != null) {
        for (var n = 1; ; n++) {
          final d = Budget.dueAfter(plan, n, pay: pay);
          if (!d.isBefore(t)) break;
          out.add(d);
        }
      }
    }
    if (removed.isNotEmpty) {
      final rows = await (select(
        transactions,
      )..where((x) => x.id.isIn(removed))).get();
      for (final x in rows) {
        final d = parseDateKey(x.date);
        if (d.isBefore(t) && Budget.billDate(plan, d, pay: pay) == d) {
          out.add(d);
        }
      }
    }
    return out;
  }

  /// Puts back the plan [change] replaced, and the very bills it took
  /// away (with whatever the user had typed on them), and takes away the
  /// ones it made.
  Future<void> undoPlanChange(int categoryId, PlanChange change) =>
      transaction(() async {
        await _dropPlanBills(change.made);
        await _writePlan(categoryId, change.before);
        await bringBackPlanBills(change.removed, categoryId);
      });

  /// [changeCategoryPlan] again, with the same bills as the first time.
  Future<void> redoPlanChange(
    int categoryId,
    CategoryPlan? plan,
    PlanChange change,
  ) => transaction(() async {
    await _dropPlanBills(change.removed);
    await _writePlan(categoryId, plan);
    await bringBackPlanBills(change.made, categoryId);
  });

  /// Payments in [keep] stay though the plan is another.
  Future<({CategoryPlan? before, List<int> removed})> _changePlan(
    int categoryId,
    CategoryPlan? plan, {
    Set<int> keep = const {},
  }) async {
    await _assertOwnCategory(categoryId);
    // A dated one with no account follows the category's Paid from (#180).
    // Only here, not in undo or redo, which put back exactly what was.
    if (plan != null && plan.kind == PlanKind.byDate && plan.paidFrom == null) {
      final from = await _paidFromOf(categoryId);
      if (from != null) plan = plan.withPaidFrom(from);
    }
    final old = await (select(
      categoryPlans,
    )..where((p) => p.categoryId.equals(categoryId))).getSingleOrNull();
    final before = old == null ? null : _plan(old);
    var removed = const <int>[];
    if (before != null && !_sameBills(before, plan)) {
      removed = [
        for (final id in await _comingPlanBills(categoryId))
          if (!keep.contains(id)) id,
      ];
      await _dropPlanBills(removed);
    }
    await _writePlan(categoryId, plan);
    return (before: before, removed: removed);
  }

  Future<void> _writePlan(int categoryId, CategoryPlan? plan) async {
    await (delete(
      categoryPlans,
    )..where((p) => p.categoryId.equals(categoryId))).go();
    if (plan != null) {
      await into(categoryPlans).insert(
        CategoryPlansCompanion.insert(
          categoryId: Value(categoryId),
          kind: plan.kind,
          amountMinor: plan.amount,
          start: dateKey(dateOnly(plan.start)),
          due: Value(plan.due == null ? null : dateKey(plan.due!)),
          everyMonths: Value(plan.everyMonths),
          everyDays: Value(plan.everyDays),
          onDates: Value(
            plan.onDates == null
                ? null
                : [
                    for (final (m, d) in plan.onDates!)
                      '${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}',
                  ].join(','),
          ),
          monthDays: Value(plan.monthDays?.join(',')),
          payScheduleId: Value(plan.payScheduleId),
          daysAfterPay: Value(plan.daysAfterPay),
          weekend: Value(plan.weekend),
          weekdays: Value(plan.weekdays?.join(',')),
          nth: Value(plan.nth),
          nthWeekday: Value(plan.nthWeekday),
          endDate: Value(plan.endDate == null ? null : dateKey(plan.endDate!)),
          endCount: Value(plan.endCount),
          rollover: Value(plan.rollover),
          spentEach: Value(plan.spentEach),
          upToMinor: Value(plan.upTo),
          // Only a dated plan's bill is scheduled anywhere.
          paidFromId: Value(
            plan.kind == PlanKind.byDate ? plan.paidFrom : null,
          ),
          once: Value(
            plan.once.isEmpty
                ? null
                // In date order, so the same periods are the same text on
                // every computer.
                : ([
                    for (final e in plan.once.entries)
                      '${dateKey(e.key)}=${e.value}',
                  ]..sort()).join(','),
          ),
        ),
      );
    }
  }

  /// A pay schedule that's still going, for a plan that follows its
  /// paydays; null once it's stopped, when the plan's first date stands
  /// alone.
  Future<PaySchedule?> _livePaySchedule(int id) async {
    final row = await (select(
      paySchedules,
    )..where((p) => p.id.equals(id) & p.deletedAt.isNull())).getSingleOrNull();
    return row == null ? null : _schedule(row);
  }

  /// Two plans schedule the same bills: dated, the same amount on the
  /// same dates, paid from the same account.
  static bool _sameBills(CategoryPlan a, CategoryPlan? b) =>
      b != null &&
      a.kind == PlanKind.byDate &&
      b.kind == PlanKind.byDate &&
      a.amount == b.amount &&
      a.sameRepeat(b) &&
      a.paidFrom == b.paidFrom;

  /// The category's bills still scheduled.
  Future<List<int>> _comingPlanBills(int categoryId) async {
    final ids =
        await (selectOnly(transactions)
              ..addColumns([transactions.id])
              ..where(
                transactions.planCategoryId.equals(categoryId) &
                    transactions.scheduled.equals(true) &
                    transactions.deletedAt.isNull(),
              ))
            .map((r) => r.read(transactions.id)!)
            .get();
    final gone = await _splitsOffPlan(ids, categoryId);
    return [
      for (final id in ids)
        if (!gone.contains(id)) id,
    ];
  }

  /// Which of [transactionIds], tied to [categoryId]'s plan, are splits
  /// with no line left in that category: such a split is no longer that
  /// bill (a bill confirmed as groceries and clothing whose grocery line
  /// moved elsewhere), though the tie stays on the row.
  Future<Set<int>> _splitsOffPlan(
    Iterable<int> transactionIds,
    int categoryId,
  ) async {
    final ids = transactionIds.toSet();
    if (ids.isEmpty) return const {};
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.isIn(ids))).get();
    final types = await _accountTypes();
    final lines = <int, List<int>>{};
    for (final e in rows) {
      if (_isCategoryType(types[e.accountId])) {
        (lines[e.transactionId] ??= []).add(e.accountId);
      }
    }
    return {
      for (final MapEntry(:key, :value) in lines.entries)
        if (value.length > 1 && !value.contains(categoryId)) key,
    };
  }

  /// Bills the app takes away itself (a changed plan, an undo) are
  /// unlinked as well as deleted, like [dropPaydays]: only a bill the
  /// user deleted stays linked, which is how a skipped bill stays skipped.
  Future<void> dropPlanBills(List<int> ids) =>
      transaction(() => _dropPlanBills(ids));

  Future<void> _dropPlanBills(List<int> ids) async {
    if (ids.isEmpty) return;
    await (update(transactions)..where((t) => t.id.isIn(ids))).write(
      TransactionsCompanion(
        deletedAt: Value(_now),
        planCategoryId: const Value(null),
      ),
    );
  }

  /// Undo for [dropPlanBills]: back, and linked to [categoryId] again.
  Future<void> bringBackPlanBills(List<int> ids, int categoryId) =>
      transaction(() async {
        if (ids.isEmpty) return;
        await (update(transactions)..where((t) => t.id.isIn(ids))).write(
          TransactionsCompanion(
            deletedAt: const Value(null),
            planCategoryId: Value(categoryId),
          ),
        );
      });

  /// Ties a row to [categoryId]'s plan as the bill it paid, or with null
  /// unties it: the plan then counts it as that bill, as it does one
  /// confirmed. Returns what it was tied to before, for undo.
  Future<int?> setPlanBill(int transactionId, int? categoryId) =>
      transaction(() async {
        final row = await (select(
          transactions,
        )..where((t) => t.id.equals(transactionId))).getSingle();
        await (update(transactions)..where((t) => t.id.equals(transactionId)))
            .write(TransactionsCompanion(planCategoryId: Value(categoryId)));
        return row.planCategoryId;
      });

  /// Scheduled bill [billId] was paid by [foundId], a row already in
  /// (ADR 0004, "A bill paid another way"), in [billAccountId] or another
  /// account: the person said so, or the row was near the bill. In one
  /// write the row is tied to [planCategoryId]'s plan with [tie] so the
  /// plan counts it as that bill (not a split with no line there), and the
  /// bill goes. With [rest] (the bill was paid in part) the bill stays
  /// scheduled on its date for what is still to pay instead, its payee and
  /// memo as they were. [notIt] is the bill's No answers as they are to be
  /// ([billNotItKey]; null removes it). With [bills] over one (a payment
  /// two or three bills' worth), that many after it are skipped
  /// ([billSkippedKey]) as paid with it. The plan's next bill is then
  /// scheduled as a confirm would. What was done is kept on the row
  /// ([billPaidKey]) for "Not this bill". With [file] (a row found by its
  /// amount, still in Not categorized, #558), the row is filed under
  /// [planCategoryId] from the account and category given, in the same
  /// write. Returns the bills scheduled, the ones skipped, the settings
  /// written and the row's category before ([filed], empty when it
  /// wasn't), for undo, and the date of the plan's next bill, for the
  /// popup. A split that has already paid another category's bill keeps
  /// this one under [billPartKey] instead (#714); [onRow] says whether the
  /// row's own tie was set, which is all an undo has to take off it.
  Future<
    ({
      List<int> made,
      List<int> skipped,
      Map<String, String> wrote,
      Map<int, int> filed,
      DateTime? next,
      bool onRow,
    })
  >
  payBill({
    required int billId,
    required int billAccountId,
    required int foundId,
    required DateTime today,
    int? planCategoryId,
    bool tie = true,
    int? rest,
    String? notIt,
    int bills = 1,
    ({int accountId, int from})? file,
  }) => transaction(() async {
    final filed = file == null || planCategoryId == null
        ? const <int, int>{}
        : await setCategoryMany(
            transactionIds: [foundId],
            accountId: file.accountId,
            categoryId: planCategoryId,
            onlyFrom: file.from,
          );
    final bill = await (select(
      transactions,
    )..where((t) => t.id.equals(billId))).getSingle();
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.equals(billId))).get();
    final was = sides
        .where((e) => e.accountId == billAccountId)
        .firstOrNull
        ?.amountMinor;
    final part =
        tie &&
        planCategoryId != null &&
        await _paysAnother(foundId, planCategoryId);
    final onRow = tie && planCategoryId != null && !part;
    if (onRow) await setPlanBill(foundId, planCategoryId);
    if (rest != null) {
      if (sides.length != 2) {
        throw NotFoundException(DbProblem.notSingleCategory);
      }
      for (final e in sides) {
        await (update(entries)..where((x) => x.id.equals(e.id))).write(
          EntriesCompanion(
            amountMinor: Value(e.accountId == billAccountId ? rest : -rest),
          ),
        );
      }
      await _touch(billId);
    } else {
      await _deleteUnlocked([billId]);
    }
    await setPreference(billNotItKey(billId), notIt);
    final made = <int>[], skipped = <int>[];
    final wrote = <String, String>{};
    final record = part
        ? billPartKey(foundId, planCategoryId)
        : billPaidKey(foundId);
    // The bill's own date, whatever day its row was moved to.
    var own = (await _billsKept([billId]))[billId];
    if (own == null && planCategoryId != null) {
      final plan = await _datedPlan(planCategoryId);
      if (plan != null) own = _ownBill(bill, plan.plan, plan.pay);
    }
    final due = own ?? parseDateKey(bill.date);
    Future<void> keep() async {
      wrote[record] = encodeBillPaid((
        bill: billId,
        date: due,
        amount: rest == null ? null : was,
        skipped: skipped,
      ));
      await setPreference(record, wrote[record]);
    }

    // Before the plan's next bill is looked for: a row dated nearer the
    // next bill than this one still paid this one (#344).
    await keep();
    if (planCategoryId != null) {
      var after = due;
      for (var k = 1; k < bills; k++) {
        // The next bill after this one, scheduled already or now: paid
        // with it.
        var next = await _nextPlanBill(planCategoryId, after);
        if (next == null) {
          made.addAll(await ensurePlanBills(today, only: planCategoryId));
          next = await _nextPlanBill(planCategoryId, after);
        }
        if (next == null) break;
        skipped.addAll(await softDeleteMany([next.id]));
        after = next.date;
        final key = billSkippedKey(next.id);
        wrote[key] = '$planCategoryId;${dateKey(next.date)}';
        await setPreference(key, wrote[key]);
      }
      made.addAll(await ensurePlanBills(today, only: planCategoryId));
    }
    // With the bills paid ahead with it.
    if (skipped.isNotEmpty) await keep();
    final next = planCategoryId == null
        ? null
        : await _nextPlanBill(planCategoryId, null);
    return (
      made: made,
      skipped: skipped,
      wrote: wrote,
      filed: filed,
      next: next?.date,
      onRow: onRow,
    );
  });

  /// Whether [transactionId] is a split already tied to the bill of a
  /// category other than [categoryId], with its line still there.
  Future<bool> _paysAnother(int transactionId, int categoryId) async {
    final row = await (select(
      transactions,
    )..where((t) => t.id.equals(transactionId))).getSingle();
    final other = row.planCategoryId;
    if (other == null || other == categoryId) return false;
    return !(await _splitsOffPlan([
      transactionId,
    ], other)).contains(transactionId);
  }

  /// The rows that paid [categoryId]'s bill as one part of a split
  /// ([billPartKey]) and are still in the ledger.
  Future<List<TransactionRow>> _partsPaying(int categoryId) async {
    final settings = await (select(
      preferences,
    )..where((p) => p.key.like('$billPaidPrefix%.$categoryId'))).get();
    final ids = [
      for (final s in settings)
        ?int.tryParse(
          s.key.substring(billPaidPrefix.length, s.key.lastIndexOf('.')),
        ),
    ];
    if (ids.isEmpty) return const [];
    return (select(
      transactions,
    )..where((t) => t.id.isIn(ids) & t.deletedAt.isNull())).get();
  }

  /// [categoryId]'s plan's soonest scheduled bill, or the soonest dated
  /// after [after]; null when there is none.
  Future<({int id, DateTime date})?> _nextPlanBill(
    int categoryId,
    DateTime? after,
  ) async {
    final row =
        await (select(transactions)
              ..where(
                (t) =>
                    t.planCategoryId.equals(categoryId) &
                    t.scheduled.equals(true) &
                    t.deletedAt.isNull() &
                    (after == null
                        ? const Constant(true)
                        : t.date.isBiggerThanValue(dateKey(after))),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.date)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : (id: row.id, date: parseDateKey(row.date));
  }

  /// "Not this bill" (ADR 0004, "A bill paid another way"): [rowId] was
  /// taken as a bill paid ([payBill]) and wasn't; with [part], the one
  /// [planCategoryId]'s line of a split was ([billPartKey]), and the row's
  /// other payments stay. It is untied, and what the tie did is put back:
  /// the bill is to pay again, all of it or what another row didn't pay
  /// ([_payAgain]), the bills skipped with it come back, and the bill
  /// doesn't ask about the row again ([billNotItKey]). A bill that can't be
  /// to pay any more ([_canComeBack]) stays as it is, and [BillsOwed.bills]
  /// is empty.
  Future<BillsOwed> notTheBill({
    required int rowId,
    required int? planCategoryId,
    required DateTime today,
    bool part = false,
  }) => transaction(() async {
    final key = part ? billPartKey(rowId, planCategoryId!) : billPaidKey(rowId);
    final value = await preference(key);
    final record = decodeBillPaid(value);
    if (value == null || record == null) {
      throw NotFoundException(DbProblem.notSingleCategory);
    }
    final tie = [
      (
        row: rowId,
        category: planCategoryId,
        part: part,
        key: key,
        value: value,
        record: record,
        under: true,
        filed: '',
      ),
    ];
    if (await _canComeBack(record.bill, tie) == null) {
      final off = await _untie(tie);
      return (
        bills: const <({int bill, int? category, DateTime date})>[],
        earlierPaid: false,
        undo: off.undo,
        redo: off.redo,
      );
    }
    final step = await _payAgain(record.bill, tie, today, notIt: rowId);
    return (
      bills: step.bills,
      earlierPaid: false,
      undo: step.undo,
      redo: step.redo,
    );
  });

  /// Runs [change], which files [rowIds] elsewhere: a category picked, an
  /// edit, a split's line. A payment one of them was taken as making under a
  /// category it is no longer in is let go of (#824): the row can pay
  /// another, and the payment it had made is to pay again. Of several of one
  /// plan let go of at once only the latest is, so that a year of rows filed
  /// elsewhere doesn't leave a year of payments overdue; nor is one the plan
  /// has no more ([_canComeBack]). One write; [change]'s own undo is the
  /// caller's, beside this one's.
  Future<({T done, BillsOwed owed})> refiling<T>(
    Iterable<int> rowIds,
    Future<T> Function() change, {
    required DateTime today,
  }) => transaction(() async {
    final made = await _billsMade(rowIds);
    final done = await change();
    final undos = <Future<void> Function()>[];
    final redos = <Future<void> Function()>[];
    Future<void> free(List<_BillMade> ties) async {
      final step = await _untie(ties);
      undos.insert(0, step.undo);
      redos.add(step.redo);
    }

    // By the payment: two rows can have paid one between them.
    final leaving = <int, List<_BillMade>>{};
    for (final m in made) {
      if (await _isUnder(m.row, m.category!)) continue;
      if (m.under) {
        (leaving[m.record.bill] ??= []).add(m);
      } else if (await _filedUnder(m.row) != m.filed) {
        // Filed elsewhere before the app let go of what it had paid: it
        // can pay another now. That payment is long past.
        await free([m]);
      }
    }
    final back = {
      for (final MapEntry(key: bill, value: ties) in leaving.entries)
        bill: await _canComeBack(bill, ties),
    };
    final latest = <int, DateTime>{};
    for (final MapEntry(key: bill, value: ties) in leaving.entries) {
      final through = back[bill]?.through;
      final category = ties.first.category!;
      if (through != null && !(latest[category]?.isAfter(through) ?? false)) {
        latest[category] = through;
      }
    }
    final bills = <({int bill, int? category, DateTime date})>[];
    var earlierPaid = false;
    for (final MapEntry(key: bill, value: ties) in leaving.entries) {
      final can = back[bill];
      if (can == null ||
          !can.waiting && can.through.isBefore(latest[ties.first.category]!)) {
        if (can != null) earlierPaid = true;
        await free(ties);
        continue;
      }
      final step = await _payAgain(bill, ties, today);
      bills.addAll(step.bills);
      undos.insert(0, step.undo);
      redos.add(step.redo);
    }
    bills.sort((a, b) => a.date.compareTo(b.date));
    Future<void> all(List<Future<void> Function()> steps) =>
        transaction(() async {
          for (final step in steps) {
            await step();
          }
        });
    return (
      done: done,
      owed: (
        bills: bills,
        earlierPaid: earlierPaid,
        undo: () => all(undos),
        redo: () => all(redos),
      ),
    );
  });

  /// The payments [rowIds] were taken as making. A row that only keeps its
  /// own date (#344) was taken as none.
  Future<List<_BillMade>> _billsMade(Iterable<int> rowIds) async {
    final ids = rowIds.toSet();
    final settings = await (select(
      preferences,
    )..where((p) => p.key.like('$billPaidPrefix%'))).get();
    final out = <_BillMade>[];
    for (final s in settings) {
      final [id, ...rest] = s.key.substring(billPaidPrefix.length).split('.');
      final row = int.tryParse(id);
      final record = decodeBillPaid(s.value);
      if (row == null ||
          !ids.contains(row) ||
          record == null ||
          record.bill == row) {
        continue;
      }
      final category = rest.isEmpty
          ? (await (select(
                  transactions,
                )..where((t) => t.id.equals(row))).getSingleOrNull())
                ?.planCategoryId
          : int.tryParse(rest.first);
      if (category == null) continue;
      out.add((
        row: row,
        category: category,
        part: rest.isNotEmpty,
        key: s.key,
        value: s.value,
        record: record,
        under: await _isUnder(row, category),
        filed: await _filedUnder(row),
      ));
    }
    return out;
  }

  /// What [rowId] is filed under, to tell whether a change moved it.
  Future<String> _filedUnder(int rowId) async {
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.equals(rowId))).get();
    return [
      ...[for (final e in sides) e.accountId]..sort(),
      await preference(spentAsKey(rowId)),
    ].join(',');
  }

  /// Whether [rowId] is spent under [categoryId]: a line of it is there, or
  /// it is money moved to another budget or exchanged that is spent there
  /// ([spentAsKey], which stays behind when the row is made something else),
  /// or money into the card or loan whose payments come out of it.
  Future<bool> _isUnder(int rowId, int categoryId) async {
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.equals(rowId))).get();
    final of = {
      for (final a in await (select(
        accounts,
      )..where((a) => a.id.isIn([for (final e in sides) e.accountId]))).get())
        a.id: a,
    };
    if (sides.any((e) => _isCategoryType(of[e.accountId]?.type))) {
      return sides.any((e) => e.accountId == categoryId);
    }
    Account? side(bool Function(int amount) way) =>
        of[sides
            .where(
              (e) =>
                  way(e.amountMinor) &&
                  _reconcilable.contains(of[e.accountId]?.type),
            )
            .firstOrNull
            ?.accountId];
    final from = side((a) => a < 0), into = side((a) => a > 0);
    if (from == null || into == null) return false;
    if (sides.length > 2 || from.budgetId != into.budgetId) {
      if (await preference(spentAsKey(rowId)) case final under?) {
        return under == '$categoryId';
      }
    }
    return await preference('${BudgetKeys.loanPrefix}${into.id}') ==
        '$categoryId';
  }

  /// Whether payment [billId], let go of by [ties], can be to pay again:
  /// [waiting] when the rest of it already is, and the date of the last
  /// payment [through] which the rows paid. Null when the plan has no such
  /// payment any more (another day, or none scheduled), its account is
  /// closed, the rest of it was confirmed on its own row, or the person said
  /// the rest won't come. One put in by hand has no plan to ask.
  Future<({DateTime through, bool waiting})?> _canComeBack(
    int billId,
    List<_BillMade> ties,
  ) async {
    final bill = await (select(
      transactions,
    )..where((t) => t.id.equals(billId))).getSingleOrNull();
    if (bill == null) return null;
    final waiting = bill.deletedAt == null;
    if (waiting && !bill.scheduled ||
        await preference(billSkippedKey(billId)) != null) {
      return null;
    }
    final category = ties.first.category;
    if (category == null) {
      return (through: parseDateKey(bill.date), waiting: waiting);
    }
    final found = await _datedPlan(category);
    if (found == null || found.plan.paidFrom == null) return null;
    final (:plan, :pay) = found;
    final on =
        ties.map((m) => m.record.date).nonNulls.firstOrNull ??
        _ownBill(bill, plan, pay) ??
        parseDateKey(bill.date);
    if (Budget.billDate(plan, on, pay: pay) != on ||
        Budget.over(plan, on, pay: pay)) {
      return null;
    }
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.equals(billId))).get();
    final used = {category, for (final e in sides) e.accountId};
    final live =
        await (select(accounts)..where(
              (a) =>
                  a.id.isIn(used) &
                  a.deletedAt.isNull() &
                  a.archivedAt.isNull(),
            ))
            .get();
    if (live.length != used.length) return null;
    // A savings goal has no payment to confirm ([ensurePlanBills]).
    if ((await _goalCategories()).contains(category) &&
        live.every((a) => a.role != AccountRole.emergencyFund)) {
      return null;
    }
    var through = on;
    for (final id in {for (final m in ties) ...m.record.skipped}) {
      final date = decodeBillSkipped(await preference(billSkippedKey(id)) ?? '')
          ?.date;
      if (date != null && date.isAfter(through)) through = date;
    }
    return (through: through, waiting: waiting);
  }

  /// The rows tied to [categoryId]'s plan, or that paid it with a line of a
  /// split: those still to come with [coming], and deleted ones, scheduled
  /// or not, with [deleted].
  Future<Set<int>> _tiedTo(
    int categoryId, {
    required bool coming,
    bool deleted = false,
  }) async {
    final own = await (select(
      transactions,
    )..where((t) => t.planCategoryId.equals(categoryId))).get();
    return {
      for (final t in own)
        if (t.deletedAt != null ? deleted : coming || !t.scheduled) t.id,
      for (final t in await _partsPaying(categoryId)) t.id,
    };
  }

  /// Those of [rowIds] taken as a payment of [categoryId], not a payment
  /// confirmed on its own row.
  Future<Set<int>> _takenAs(Iterable<int> rowIds, int categoryId) async => {
    for (final m in await _billsMade(rowIds))
      if (m.category == categoryId) m.row,
  };

  /// [categoryId]'s payments still to come from [accountId] itself, filed
  /// under it: not a card's or loan's, whose other side is the card.
  Future<Set<int>> _comingLinesIn(int accountId, int categoryId) async {
    final ids = await _comingPlanBills(categoryId);
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.isIn(ids))).get();
    bool has(int id, int account) =>
        sides.any((e) => e.transactionId == id && e.accountId == account);
    return {
      for (final e in sides)
        if (has(e.transactionId, accountId) && has(e.transactionId, categoryId))
          e.transactionId,
    };
  }

  /// Which of [plan]'s days payments [billIds] were for; with [part], as
  /// that category's line of a split too.
  Future<Set<DateTime>> _billDays(
    Iterable<int> billIds,
    CategoryPlan plan, {
    int? part,
  }) async {
    if (billIds.isEmpty) return const {};
    final pay = plan.payScheduleId == null
        ? null
        : await _livePaySchedule(plan.payScheduleId!);
    final kept = {
      ...await _billsKept(billIds),
      if (part != null) ...await _billsKept(billIds, part: part),
    };
    return {
      for (final t in await (select(
        transactions,
      )..where((t) => t.id.isIn(billIds))).get())
        ?kept[t.id] ?? Budget.billDate(plan, parseDateKey(t.date), pay: pay),
    };
  }

  /// The payments of [from] that [rowIds] made are [to]'s from now on, or
  /// with null no one's: the rows can pay another (#826). Neither [from]'s
  /// payments nor [to]'s are scheduled here. With [plan] the plan goes to
  /// [to] as well, and what was said about it: the payments that won't come,
  /// and that it is a savings goal, which has none to pay. Returns it for
  /// [_putTiesBack].
  Future<MovedTies> _moveTies(
    int from,
    int? to,
    Iterable<int> rowIds, {
    bool plan = false,
  }) async {
    final ids = rowIds.toSet();
    final own = [
      for (final t in await (select(
        transactions,
      )..where((t) => t.planCategoryId.equals(from))).get())
        if (ids.contains(t.id)) t.id,
    ];
    final settings = {
      for (final p in await (select(
        preferences,
      )..where((p) => p.key.like('$billPrefsPrefix%'))).get())
        p.key: p.value,
    };
    final after = <String, String?>{};
    if (to == null) {
      // With the day of its own it kept (#344): that was [from]'s.
      for (final id in own) {
        final key = billPaidKey(id);
        if (settings.containsKey(key)) after[key] = null;
      }
    }
    for (final id in ids) {
      if (settings[billPartKey(id, from)] case final part?) {
        after[billPartKey(id, from)] = null;
        if (to != null) after[billPartKey(id, to)] = part;
      }
    }
    if (plan && to != null) {
      for (final MapEntry(:key, :value) in settings.entries) {
        if (!key.startsWith(billSkippedPrefix)) continue;
        final skip = decodeBillSkipped(value);
        if (skip == null || skip.category != from) continue;
        // One with no row of its own is named by its category too.
        final day = key == billSkippedDayKey(from, skip.date);
        if (day) after[key] = null;
        after[day ? billSkippedDayKey(to, skip.date) : key] = billSkippedValue(
          to,
          skip.date,
        );
      }
      for (final key in [
        ReadyKeys.goal,
        ReadyKeys.goalLate,
        ReadyKeys.goalMoved,
      ]) {
        final said = await preference(key(from));
        final there = await preference(key(to));
        if (said == there) continue;
        if (there != null) settings[key(to)] = there;
        after[key(to)] = said;
      }
    }
    for (final id in own) {
      await setPlanBill(id, to);
    }
    for (final e in after.entries) {
      await setPreference(e.key, e.value);
    }
    return (
      from: from,
      to: to,
      rows: own,
      before: {for (final k in after.keys) k: settings[k]},
      after: after,
    );
  }

  /// Undo for [_moveTies].
  Future<void> _putTiesBack(MovedTies m) async {
    for (final id in m.rows) {
      await setPlanBill(id, m.from);
    }
    for (final e in m.before.entries) {
      await setPreference(e.key, e.value);
    }
  }

  /// Takes [ties] off their rows; what they paid stays as it is.
  Future<({Future<void> Function() undo, Future<void> Function() redo})> _untie(
    List<_BillMade> ties,
  ) async {
    Future<void> off() => transaction(() async {
      for (final m in ties) {
        if (!m.part && m.category != null) await setPlanBill(m.row, null);
        await setPreference(m.key, null);
      }
    });
    await off();
    return (
      undo: () => transaction(() async {
        for (final m in ties) {
          await setPreference(m.key, m.value);
          if (!m.part && m.category != null) {
            await setPlanBill(m.row, m.category);
          }
        }
      }),
      redo: off,
    );
  }

  /// Payment [billId] is to pay again for what [leaving], rows now filed
  /// elsewhere, had paid of it: all of it, or their part when another row
  /// paid some too, whose record then says what was to pay before it
  /// ([BillPaidRecord.amount]) as if it had paid alone. The payments skipped
  /// with it come back, and the plan's are kept scheduled. The payment still
  /// asks about the rows, so that filed back they pay it, but not about
  /// [notIt] ([notTheBill]).
  Future<
    ({
      List<({int bill, int? category, DateTime date})> bills,
      Future<void> Function() undo,
      Future<void> Function() redo,
    })
  >
  _payAgain(
    int billId,
    List<_BillMade> leaving,
    DateTime today, {
    int? notIt,
  }) async {
    final category = leaving.first.category;
    final before = await snapshot(billId);
    final types = await _accountTypes();
    final own = before.entries
        .where((e) => !_isCategoryType(types[e.accountId]))
        .toList();
    // Only a payment with one account and one category is paid in parts.
    final sized = own.length == 1 && before.entries.length == 2;
    final now = own.first.amountMinor;

    // Who paid what of it: each part up to what was left after it, and the
    // one that finished it the rest.
    final settings = await (select(
      preferences,
    )..where((p) => p.key.like('$billPaidPrefix%'))).get();
    final payers =
        <({String key, BillPaidRecord record})>[
          for (final s in settings)
            // Not the day the payment itself keeps (#344).
            if (decodeBillPaid(s.value) case final record?
                when record.bill == billId && s.key != billPaidKey(billId))
              (key: s.key, record: record),
        ]..sort((a, b) {
          int size(BillPaidRecord r) => r.amount?.abs() ?? -1;
          return size(b.record).compareTo(size(a.record));
        });
    final paid = <int>[];
    var rest = before.header.deletedAt == null ? 0 : now;
    for (final (i, p) in payers.indexed) {
      if (p.record.amount case final was?) {
        final next = i + 1 < payers.length ? payers[i + 1].record.amount : null;
        paid.add(was - (next ?? now));
      } else {
        paid.add(rest);
        rest = 0;
      }
    }
    final gone = {for (final m in leaving) m.key};
    var due = before.header.deletedAt == null ? now : 0;
    for (final (i, p) in payers.indexed) {
      if (gone.contains(p.key)) due += paid[i];
    }

    final skipped = {for (final m in leaving) ...m.record.skipped}.toList();
    final prefsBefore = <String, String?>{
      for (final m in leaving) m.key: m.value,
      for (final s in skipped)
        billSkippedKey(s): await preference(billSkippedKey(s)),
    };
    final prefsAfter = <String, String?>{
      for (final k in prefsBefore.keys) k: null,
    };
    if (notIt != null) {
      final key = billNotItKey(billId);
      final said = prefsBefore[key] = await preference(key);
      prefsAfter[key] = {
        for (final p in (said ?? '').split(',')) ?int.tryParse(p),
        notIt,
      }.join(',');
    }
    if (sized) {
      var was = due;
      for (final (i, p) in payers.indexed.toList().reversed) {
        if (gone.contains(p.key)) continue;
        was += paid[i];
        if (p.record.amount == was) continue;
        prefsBefore[p.key] = encodeBillPaid(p.record);
        prefsAfter[p.key] = encodeBillPaid((
          bill: billId,
          date: p.record.date,
          amount: was,
          skipped: p.record.skipped,
        ));
      }
      if (due != now) {
        for (final e in before.entries) {
          await (update(entries)..where((x) => x.id.equals(e.id))).write(
            EntriesCompanion(
              amountMinor: Value(e.id == own.first.id ? due : -due),
            ),
          );
        }
        await _touch(billId);
      }
    }
    Future<void> write(Map<String, String?> prefs) async {
      for (final e in prefs.entries) {
        await setPreference(e.key, e.value);
      }
    }

    Future<void> tie(int? to) async {
      if (category == null) return;
      for (final m in leaving) {
        if (!m.part) await setPlanBill(m.row, to);
      }
    }

    await tie(null);
    await restoreMany([billId, ...skipped]);
    await write(prefsAfter);
    final made = category == null
        ? const <int>[]
        : await ensurePlanBills(today, only: category);
    final after = await snapshot(billId);
    return (
      bills: [
        for (final id in [billId, ...skipped])
          (
            bill: id,
            category: category,
            date: parseDateKey((await snapshot(id)).header.date),
          ),
      ],
      undo: () => transaction(() async {
        await dropPlanBills(made);
        await restoreSnapshot(before);
        if (skipped.isNotEmpty) await softDeleteMany(skipped);
        await write(prefsBefore);
        await tie(category);
      }),
      redo: () => transaction(() async {
        await tie(null);
        await restoreSnapshot(after);
        if (skipped.isNotEmpty) await restoreMany(skipped);
        await write(prefsAfter);
        if (category != null) await bringBackPlanBills(made, category);
      }),
    );
  }

  /// Files [transactionId], money moved to another budget or exchanged,
  /// under [categoryId] ([spentAsKey]), or under none. A payment of another
  /// category it was taken as making is let go of ([refiling], #725).
  /// Returns that, with the undo and redo of it all.
  Future<BillsOwed> fileMoved({
    required int transactionId,
    required int? categoryId,
    required DateTime today,
  }) async {
    final key = spentAsKey(transactionId);
    final before = await preference(key);
    final after = categoryId == null ? null : '$categoryId';
    final (done: _, :owed) = await refiling(
      [transactionId],
      () => setPreference(key, after),
      today: today,
    );
    return (
      bills: owed.bills,
      earlierPaid: owed.earlierPaid,
      undo: () => transaction(() async {
        await owed.undo();
        await setPreference(key, before);
      }),
      redo: () => transaction(() async {
        await setPreference(key, after);
        await owed.redo();
      }),
    );
  }

  /// Keeps each dated plan's next bill scheduled in the account it's paid
  /// from (rule 27), the way [ensurePaydays] keeps paydays: a plan with
  /// nothing waiting from [today] on gets the bill after its latest
  /// planned one (confirmed early or late, it counts as the bill it was
  /// for; deleted by the user, it's skipped and doesn't come back). An
  /// amount wanted once is scheduled once. Returns what it scheduled,
  /// for undo.
  /// The live card or loan in [currency] whose payments come out of
  /// [categoryId] (Savings, "Payments come out of"), if any.
  Future<int?> _loanPaidThrough(int categoryId, String currency) async {
    for (final id in await _loansTiedTo(categoryId)) {
      final loan = await (select(
        accounts,
      )..where((a) => a.id.equals(id))).getSingleOrNull();
      if (loan != null &&
          loan.type == AccountType.liability &&
          loan.deletedAt == null &&
          loan.archivedAt == null &&
          loan.currency == currency) {
        return id;
      }
    }
    return null;
  }

  /// The accounts whose payments come out of [categoryId], always in the
  /// same order, so every device picks the same one of two.
  Future<List<int>> _loansTiedTo(int categoryId) async {
    final links =
        await (select(preferences)..where(
              (p) =>
                  p.key.like('${BudgetKeys.loanPrefix}%') &
                  p.value.equals('$categoryId'),
            ))
            .get();
    return [
      for (final l in links)
        ?int.tryParse(l.key.substring(BudgetKeys.loanPrefix.length)),
    ]..sort();
  }

  /// Says which category [loanId]'s payments come out of ([categoryId], null
  /// for none), and points the payments already waiting where that makes
  /// them go: a new one's into the card or loan, so confirming it pays the
  /// debt, and the ones of the category it was before back into that
  /// category, or the other debt it still pays (#904). Written with what was
  /// there before, it undoes itself.
  Future<void> setLoanCategory(int loanId, String? categoryId) =>
      transaction(() async {
        final key = '${BudgetKeys.loanPrefix}$loanId';
        final before = int.tryParse(await preference(key) ?? '');
        await setPreference(key, categoryId);
        final now = int.tryParse(categoryId ?? '');
        if (before == now) return;
        final loan = await (select(
          accounts,
        )..where((a) => a.id.equals(loanId))).getSingleOrNull();
        if (loan == null) return;
        for (final category in {?before, ?now}) {
          await _repointWaiting(
            category,
            also: loanId,
            to: await _loanPaidThrough(category, loan.currency) ?? category,
          );
        }
      });

  /// The payments of [categoryId]'s plan still waiting for Confirm go to
  /// [to], the card or loan it pays or the category itself: their line on
  /// the category, on a debt tied to it, or on [also], one tied to it until
  /// now. One the person split, or in another currency, stays as they made
  /// it.
  Future<void> _repointWaiting(
    int categoryId, {
    required int to,
    int? also,
  }) async {
    final waiting =
        await (select(transactions)..where(
              (t) =>
                  t.planCategoryId.equals(categoryId) &
                  t.scheduled.equals(true) &
                  t.deletedAt.isNull(),
            ))
            .get();
    if (waiting.isEmpty) return;
    final target = await (select(
      accounts,
    )..where((a) => a.id.equals(to))).getSingleOrNull();
    if (target == null) return;
    final from = {categoryId, ?also, ...await _loansTiedTo(categoryId)};
    for (final t in waiting) {
      final lines = await (select(
        entries,
      )..where((e) => e.transactionId.equals(t.id))).get();
      if (lines.length != 2 || lines.any((e) => e.accountId == to)) continue;
      final line = lines
          .where(
            (e) =>
                from.contains(e.accountId) &&
                e.amountMinor > 0 &&
                e.currency == target.currency,
          )
          .firstOrNull;
      if (line == null) continue;
      await (update(entries)..where((e) => e.id.equals(line.id))).write(
        EntriesCompanion(accountId: Value(to)),
      );
      await _touch(t.id);
    }
  }

  /// Schedules the next bill of each plan paid from an account, or of the
  /// one plan [only]. [gone] is the days gone by that plan has a bill on
  /// too ([changeCategoryPlan]); they go on those dates, already overdue.
  Future<List<int>> ensurePlanBills(
    DateTime today, {
    int? only,
    Set<DateTime> gone = const {},
  }) => transaction(() async {
    final created = <int>[];
    final t = dateOnly(today);
    final todayKey = dateKey(t);
    final skippedBills = await _skippedBills();
    final goals = await _goalCategories();
    final rows =
        await (select(categoryPlans)..where(
              (p) =>
                  p.paidFromId.isNotNull() &
                  (only == null
                      ? const Constant(true)
                      : p.categoryId.equals(only)),
            ))
            .get();
    for (final row in rows) {
      final plan = _plan(row);
      final paidFrom = plan.paidFrom;
      if (plan.kind != PlanKind.byDate ||
          paidFrom == null ||
          (plan.due == null && plan.payScheduleId == null)) {
        continue;
      }
      // Payday by payday: its schedule, while that's still going.
      final pay = plan.payScheduleId == null
          ? null
          : await _livePaySchedule(plan.payScheduleId!);
      final first = Budget.dueAfter(plan, 0, pay: pay);
      final repeats = plan.repeats;
      final category = await (select(
        accounts,
      )..where((a) => a.id.equals(plan.categoryId))).getSingle();
      // A savings goal is spent by the household in several purchases, so
      // it has no payment to confirm (#418): the forecast expects its money
      // on the date instead ([projectGoals]). One an older version
      // scheduled goes.
      if (goals.contains(plan.categoryId) &&
          category.role != AccountRole.emergencyFund) {
        await _dropPlanBills(await _comingPlanBills(plan.categoryId));
        continue;
      }
      final account = await (select(
        accounts,
      )..where((a) => a.id.equals(paidFrom))).getSingle();
      // Nothing lands in an account or category that's gone or put away.
      if (category.deletedAt != null ||
          account.deletedAt != null ||
          category.archivedAt != null ||
          account.archivedAt != null) {
        continue;
      }
      final loan = await _loanPaidThrough(plan.categoryId, account.currency);
      // One already waiting that was scheduled before the card or loan was
      // tied to it goes there too (#904, the owner’s pick,
      // 2026-12-26); a confirmed one stays as it is.
      if (loan != null) {
        await _repointWaiting(plan.categoryId, to: loan);
      }
      Future<void> schedule(DateTime date) async => created.add(
        await postTransaction(
          date: date,
          scheduled: true,
          planCategoryId: plan.categoryId,
          // The same bill on every computer that schedules it.
          shared: SharedKey('bill', '${plan.categoryId}|${dateKey(date)}'),
          how: MadeHow.scheduled,
          lines: [
            (
              accountId: paidFrom,
              amount: -plan.amount,
              cleared: Cleared.uncleared,
            ),
            (
              // A card's or loan's payment goes to it: confirmed, it pays
              // down what's owed, and the budget counts it in the category.
              accountId: loan ?? plan.categoryId,
              amount: plan.amount,
              cleared: Cleared.uncleared,
            ),
          ],
        ),
      );
      final skipped = skippedBills[plan.categoryId] ?? const <DateTime>{};
      for (final d in gone) {
        if (Budget.over(plan, d, pay: pay)) continue;
        // A row already there for that bill, paid early perhaps.
        final rows =
            await (select(transactions)..where(
                  (x) =>
                      x.planCategoryId.equals(plan.categoryId) &
                      x.deletedAt.isNull(),
                ))
                .get();
        final parts = await _partsPaying(plan.categoryId);
        final kept = {
          ...await _billsKept(parts.map((x) => x.id), part: plan.categoryId),
          ...await _billsKept(rows.map((x) => x.id)),
        };
        final there = [...rows, ...parts].any((x) {
          final on = parseDateKey(x.date);
          return on == d ||
              (kept[x.id] ?? Budget.billDate(plan, on, pay: pay)) == d;
        });
        if (!there) await schedule(d);
      }
      // The plan's own rows: from the day it was made (a changed
      // amount or date is a new plan, and the old one's confirmed
      // bills aren't its).
      final linked =
          await (select(transactions)..where(
                (x) =>
                    x.planCategoryId.equals(plan.categoryId) &
                    x.date.isBiggerOrEqualValue(dateKey(dateOnly(plan.start))),
              ))
              .get();
      final offPlan = await _splitsOffPlan(
        linked.map((x) => x.id),
        plan.categoryId,
      );
      linked.removeWhere((x) => offPlan.contains(x.id));
      if (linked.any(
        (x) =>
            x.deletedAt == null &&
            x.scheduled &&
            x.date.compareTo(todayKey) >= 0,
      )) {
        continue;
      }
      // Once: scheduled once, whatever became of it.
      if (!repeats && linked.isNotEmpty) continue;
      // The bill each row was for: the one it keeps (a late one confirmed
      // on the day it was paid, #344), a scheduled one's date, else the
      // bill date nearest the day it was confirmed.
      final kept = await _billsKept(linked.map((x) => x.id));
      DateTime? latest;
      for (final x in linked) {
        final d = parseDateKey(x.date);
        final bill =
            kept[x.id] ??
            (x.scheduled
                ? d
                : Budget.billDate(plan, d, pay: pay, skipped: skipped));
        if (bill != null && (latest == null || bill.isAfter(latest))) {
          latest = bill;
        }
      }
      final yesterday = DateTime(t.year, t.month, t.day - 1);
      final from = latest == null || latest.isBefore(yesterday)
          ? yesterday
          : latest;
      final DateTime date;
      if (!repeats) {
        if (!first.isAfter(from)) continue;
        date = first;
      } else {
        var n = 0;
        bool passed(DateTime d) => !d.isAfter(from) || skipped.contains(d);
        while (passed(Budget.dueAfter(plan, n, pay: pay)) && n < 5200) {
          n++;
        }
        date = Budget.dueAfter(plan, n, pay: pay);
        // Past its last bill (Custom…'s Ends): nothing more to schedule.
        if (Budget.over(plan, date, pay: pay)) continue;
      }
      await schedule(date);
    }
    return created;
  });

  /// The categories marked as savings goals ([ReadyKeys.goal]).
  Future<Set<int>> _goalCategories() async {
    final prefix = ReadyKeys.goal(0);
    final stem = prefix.substring(0, prefix.length - 1);
    final rows = await (select(
      preferences,
    )..where((p) => p.key.like('$stem%') & p.value.equals('yes'))).get();
    return {for (final r in rows) ?int.tryParse(r.key.substring(stem.length))};
  }

  /// Takes away the payment scheduled for category [categoryId], now a
  /// savings goal (#418), and returns the rows it took, for
  /// [bringBackPlanBills] to put back on undo.
  Future<List<int>> dropGoalBills(int categoryId) => transaction(() async {
    final ids = await _comingPlanBills(categoryId);
    await _dropPlanBills(ids);
    return ids;
  });

  /// Each plan's bills there won't be, by category.
  Future<Map<int, Set<DateTime>>> _skippedBills() async {
    final out = <int, Set<DateTime>>{};
    final rows = await (select(
      preferences,
    )..where((p) => p.key.like('$billSkippedPrefix%'))).get();
    for (final row in rows) {
      if (decodeBillSkipped(row.value) case final skip?) {
        out.putIfAbsent(skip.category, () => {}).add(skip.date);
      }
    }
    return out;
  }

  /// Bring it back, on a bill skipped (#357): the settings that skipped
  /// it go, and it's scheduled on its date anew, at the plan as it is now
  /// (a skipped row may hold an old amount or account): overdue if the
  /// date has gone by, beside a later bill if one took its place; still
  /// ahead with nothing past it, it's scheduled in turn. A row
  /// already in that paid it is that bill, and nothing is scheduled.
  /// Returns what was changed, for undo.
  Future<({Map<String, String> settings, List<int> made})> bringBackBill(
    int categoryId,
    DateTime date,
    DateTime today,
  ) => transaction(() async {
    final value = billSkippedValue(categoryId, date);
    final rows =
        await (select(preferences)..where(
              (p) => p.key.like('$billSkippedPrefix%') & p.value.equals(value),
            ))
            .get();
    final settings = {for (final r in rows) r.key: r.value};
    for (final k in settings.keys) {
      await setPreference(k, null);
    }
    // The next to schedule unless a row on or after it (the skipped one,
    // a later bill, one paid) has moved the plan past it, or it's gone by.
    final day = dateOnly(date);
    final past =
        await (select(transactions)..where(
              (x) =>
                  x.planCategoryId.equals(categoryId) &
                  x.date.isBiggerOrEqualValue(dateKey(day)),
            ))
            .get();
    final made = await ensurePlanBills(
      today,
      only: categoryId,
      gone: past.isNotEmpty || day.isBefore(dateOnly(today)) ? {day} : const {},
    );
    return (settings: settings, made: made);
  });

  /// A category's group on the Budget page and its note (#100); empty
  /// text is none. Returns what it had, for undo.
  Future<({String? group, String? note})> setCategoryDetails(
    int categoryId, {
    required String? group,
    required String? note,
  }) => transaction(() async {
    final row = await (select(
      accounts,
    )..where((a) => a.id.equals(categoryId))).getSingle();
    String? text(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    await (update(accounts)..where((a) => a.id.equals(categoryId))).write(
      AccountsCompanion(
        budgetGroup: Value(text(group)),
        note: Value(text(note)),
      ),
    );
    return (group: row.budgetGroup, note: row.note);
  });

  /// Puts [categoryId] in [currency], using every account in it but
  /// [off]. A change of currency takes back what was assigned to it and
  /// removes its plan: those were amounts in the old currency. Returns
  /// what it replaced, for [restoreCategoryMoney].
  Future<CategoryMoney> setCategoryMoney(
    int categoryId, {
    required Currency currency,
    required int? paidFrom,
  }) => transaction(() async {
    await _assertOwnCategory(categoryId);
    final row = await (select(
      accounts,
    )..where((a) => a.id.equals(categoryId))).getSingle();
    final was = Currency.fromCode(row.currency);
    final oldPaidFrom = await _paidFromOf(categoryId);
    var amounts = const <BudgetAmount>[];
    CategoryPlan? plan;
    if (was != currency) {
      amounts = [
        for (final b in await (select(
          budgetAmounts,
        )..where((b) => b.categoryId.equals(categoryId))).get())
          _budgetAmount(b),
      ];
      await (delete(
        budgetAmounts,
      )..where((b) => b.categoryId.equals(categoryId))).go();
      plan = await setCategoryPlan(categoryId, null);
      await (update(accounts)..where((a) => a.id.equals(categoryId))).write(
        AccountsCompanion(currency: Value(currency.code)),
      );
    }
    await _setPaidFrom(categoryId, paidFrom);
    return CategoryMoney(
      currency: was,
      paidFrom: oldPaidFrom,
      amounts: amounts,
      plan: plan,
    );
  });

  /// Undo for [setCategoryMoney].
  Future<void> restoreCategoryMoney(int categoryId, CategoryMoney before) =>
      transaction(() async {
        await (update(accounts)..where((a) => a.id.equals(categoryId))).write(
          AccountsCompanion(currency: Value(before.currency.code)),
        );
        await _setPaidFrom(categoryId, before.paidFrom);
        for (final b in before.amounts) {
          await into(budgetAmounts).insert(
            BudgetAmountsCompanion.insert(
              id: Value.absentIfNull(b.id),
              categoryId: b.categoryId,
              date: dateKey(dateOnly(b.date)),
              amountMinor: b.amount,
            ),
          );
        }
        if (before.plan != null) {
          await setCategoryPlan(categoryId, before.plan);
        }
      });

  Future<int?> _paidFromOf(int categoryId) async =>
      (await (select(
            categoryPaidFrom,
          )..where((r) => r.categoryId.equals(categoryId))).getSingleOrNull())
          ?.accountId;

  /// The account [categoryId] is paid from (null: none yet). A dated
  /// plan's bill is scheduled from the plan's own, which Edit saves the
  /// same, through [changeCategoryPlan], so the bill moves with it.
  Future<void> _setPaidFrom(int categoryId, int? account) async {
    await (delete(
      categoryPaidFrom,
    )..where((r) => r.categoryId.equals(categoryId))).go();
    if (account != null) {
      await into(categoryPaidFrom).insert(
        CategoryPaidFromCompanion.insert(
          categoryId: Value(categoryId),
          accountId: account,
        ),
      );
    }
  }

  /// The v23 upgrade (#180), and the demo's categories: each spending
  /// category without one gets the account it's paid from. Its dated bill's
  /// account when it has one; else the one account in its currency it
  /// still used; else, among those it used, the account pay goes into, else
  /// the first cash or bank one, else the first. A dated plan's bill then follows it, so one
  /// that was in no account's forecast (two or more accounts checked) is
  /// scheduled. The Safety net, left to every account, gets none: where it
  /// sits is the person's to say, and Savings says nothing until they do.
  Future<void> fillPaidFrom() async {
    final categories = await customSelect(
      "SELECT id, currency, role FROM accounts WHERE type = 'expense' "
      'AND deleted_at IS NULL '
      'AND id NOT IN (SELECT category_id FROM category_paid_from)',
    ).get();
    final open = await customSelect(
      'SELECT id, currency, type FROM accounts '
      "WHERE type IN ('asset', 'liability') AND deleted_at IS NULL "
      'AND archived_at IS NULL '
      "AND (role IS NULL OR role NOT IN ('mortgage', 'studentLoan')) "
      'ORDER BY sort_order, id',
    ).get();
    final inCurrency = <String, List<int>>{};
    final money = <int>{};
    for (final a in open) {
      inCurrency
          .putIfAbsent(a.read<String>('currency'), () => [])
          .add(a.read<int>('id'));
      if (a.read<String>('type') == 'asset') money.add(a.read<int>('id'));
    }
    final off = <int, Set<int>>{};
    for (final r in await customSelect(
      'SELECT category_id, account_id FROM category_accounts_off',
    ).get()) {
      off
          .putIfAbsent(r.read<int>('category_id'), () => {})
          .add(r.read<int>('account_id'));
    }
    final billFrom = {
      for (final r in await customSelect(
        'SELECT category_id, paid_from_id FROM category_plans '
        'WHERE paid_from_id IS NOT NULL',
      ).get())
        r.read<int>('category_id'): r.read<int>('paid_from_id'),
    };
    final payInto = [
      for (final r in await customSelect(
        'SELECT account_id FROM pay_schedules WHERE deleted_at IS NULL '
        'ORDER BY id',
      ).get())
        r.read<int>('account_id'),
    ];
    for (final c in categories) {
      final id = c.read<int>('id');
      final here = inCurrency[c.read<String>('currency')] ?? const <int>[];
      if (here.isEmpty) continue;
      final used = [
        for (final a in here)
          if (!(off[id]?.contains(a) ?? false)) a,
      ];
      if (c.read<String?>('role') == AccountRole.emergencyFund.name &&
          billFrom[id] == null &&
          used.length == here.length) {
        continue;
      }
      // Never one it didn't use: pay's account only when it's among them,
      // else its first cash or bank one, else its first.
      final from = used.isEmpty ? here : used;
      final account = switch (billFrom[id]) {
        final b? when here.contains(b) => b,
        _ when used.length == 1 => used.single,
        _ =>
          payInto.where(from.contains).firstOrNull ??
              from.where(money.contains).firstOrNull ??
              from.first,
      };
      await customStatement(
        'INSERT INTO category_paid_from (category_id, account_id) '
        'VALUES (?, ?)',
        [id, account],
      );
      await customStatement(
        'UPDATE category_plans SET paid_from_id = ? '
        "WHERE category_id = ? AND kind = 'byDate'",
        [account, id],
      );
    }
  }

  CategoryPlan _plan(CategoryPlanRow p) => CategoryPlan(
    categoryId: p.categoryId,
    kind: p.kind,
    amount: p.amountMinor,
    start: parseDateKey(p.start),
    due: p.due == null ? null : parseDateKey(p.due!),
    everyMonths: p.everyMonths,
    everyDays: p.everyDays,
    onDates: p.onDates == null || p.onDates!.isEmpty
        ? null
        : [
            for (final piece in p.onDates!.split(','))
              (int.parse(piece.split('-')[0]), int.parse(piece.split('-')[1])),
          ],
    monthDays: p.monthDays == null || p.monthDays!.isEmpty
        ? null
        : [for (final piece in p.monthDays!.split(',')) int.parse(piece)],
    payScheduleId: p.payScheduleId,
    daysAfterPay: p.daysAfterPay,
    weekend: p.weekend,
    weekdays: p.weekdays == null || p.weekdays!.isEmpty
        ? null
        : [for (final piece in p.weekdays!.split(',')) int.parse(piece)],
    nth: p.nth,
    nthWeekday: p.nthWeekday,
    endDate: p.endDate == null ? null : parseDateKey(p.endDate!),
    endCount: p.endCount,
    rollover: p.rollover,
    spentEach: p.spentEach,
    upTo: p.upToMinor,
    paidFrom: p.paidFromId,
    once: {
      for (final piece in (p.once ?? '').split(','))
        if (piece.split('=') case [final day, final amount]
            when int.tryParse(amount) != null)
          parseDateKey(day): int.parse(amount),
    },
  );

  Expression<bool> _dateIn(
    $BudgetAmountsTable b,
    DateTime start,
    DateTime end,
  ) => b.date.isBetweenValues(dateKey(dateOnly(start)), dateKey(dateOnly(end)));

  BudgetAmount _budgetAmount(BudgetAmountRow b) => BudgetAmount(
    id: b.id,
    categoryId: b.categoryId,
    date: parseDateKey(b.date),
    amount: b.amountMinor,
  );

  Future<List<BudgetAmount>> _budgetIn(
    int categoryId,
    DateTime start,
    DateTime end,
  ) async => [
    for (final b
        in await (select(budgetAmounts)..where(
              (b) => b.categoryId.equals(categoryId) & _dateIn(b, start, end),
            ))
            .get())
      _budgetAmount(b),
  ];

  Future<void> _clearBudgetIn(int categoryId, DateTime start, DateTime end) =>
      (delete(budgetAmounts)..where(
            (b) => b.categoryId.equals(categoryId) & _dateIn(b, start, end),
          ))
          .go();

  /// One preference, or null.
  Future<String?> preference(String key) async => (await (select(
    preferences,
  )..where((p) => p.key.equals(key))).getSingleOrNull())?.value;

  /// Sets a preference; null removes it.
  Future<void> setPreference(String key, String? value) => value == null
      ? (delete(preferences)..where((p) => p.key.equals(key))).go()
      : into(preferences).insertOnConflictUpdate(
          PreferencesCompanion.insert(key: key, value: value),
        );

  /// Set when the user starts a new ledger, so an empty ledger stays empty
  /// instead of getting the demo data at the next launch.
  static const startedKey = 'ledger.started';

  /// Whether the user has started a ledger of their own (see [startedKey]).
  Future<bool> startedOwnLedger() async =>
      (await (select(
        preferences,
      )..where((p) => p.key.equals(startedKey))).getSingleOrNull()) !=
      null;

  /// Whether "Open your newest backup?" is still to be asked at launch:
  /// nothing says not to ([SetupKeys.backupOffer]) and the ledger has never
  /// held an account, a deleted one included.
  Future<bool> backupOfferOpen() async {
    final answered = await (select(
      preferences,
    )..where((p) => p.key.isIn([SetupKeys.backupOffer, SetupKeys.done]))).get();
    if (answered.isNotEmpty) return false;
    final held =
        await (select(accounts)
              ..where(
                (a) =>
                    a.type.equalsValue(AccountType.asset) |
                    a.type.equalsValue(AccountType.liability),
              )
              ..limit(1))
            .get();
    return held.isEmpty;
  }

  /// A clean start: every account, transaction, reconcile, pay schedule,
  /// payee and setting goes, in one write. With [keepCategories] the open
  /// categories stay, with no rows in them; Income stays either way. The
  /// caller saves a copy first.
  ///
  /// It is this ledger changed, not a new one (ADR 0005, step 5, second
  /// part): every row goes with the change log on, so a computer sharing the
  /// ledger takes the erase as it takes any delete, and the `sync.*`
  /// settings (the ledger's id, what this computer has applied) stay, with
  /// the phones' names and which of their entries were taken in. Returns
  /// the changes it made, for its undo ([revertChanges]).
  Future<OwnChanges> startNewLedger(
    DateTime today, {
    required bool keepCategories,
  }) => transaction(() async {
    final from = await lastChangeSeq() + 1;
    await delete(budgetAmounts).go();
    await delete(categoryPlans).go();
    await delete(categoryAccountsOff).go();
    await delete(categoryPaidFrom).go();
    await delete(payeeRuleAccounts).go();
    await delete(payeeRules).go();
    await delete(entries).go();
    await delete(reconciliations).go();
    await delete(transactions).go();
    await delete(paySchedules).go();
    await delete(payees).go();
    await customStatement(
      'DELETE FROM preferences WHERE NOT ($_keptThroughReplace) '
      'OR key = ?',
      [SyncKeys.told],
    );
    await (delete(accounts)..where(
          (a) =>
              a.type.equalsValue(AccountType.income).not() &
              (keepCategories
                  ? (a.type.equalsValue(AccountType.expense) &
                            a.archivedAt.isNull() &
                            a.deletedAt.isNull() &
                            // The first budget's: the others go (#675).
                            a.budgetId.isNull())
                        .not()
                  : const Constant(true)),
        ))
        .go();
    // A new ledger has one budget, open here.
    await delete(budgets).go();
    await setPreference(SyncKeys.openBudget, null);
    await incomeCategory();
    await setPreference(startedKey, dateKey(dateOnly(today)));
    // Starting clean was the choice: a backup isn't offered at the next
    // launch.
    await setPreference(SetupKeys.backupOffer, SetupKeys.backupOfferNo);
    await _logAct(actErase);
    return changesSince(from - 1);
  });

  Future<void> renameAccount(int accountId, String name) async {
    await _refuseIncome(accountId);
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(name: Value(name.trim())),
    );
  }

  /// The app's Income isn't the user's to rename, archive or delete.
  Future<void> _refuseIncome(int accountId) async {
    final rows = await customSelect(
      "SELECT 1 FROM accounts WHERE id = ? AND type = 'income'",
      variables: [Variable.withInt(accountId)],
      readsFrom: {accounts},
    ).get();
    if (rows.isNotEmpty) throw NotFoundException(DbProblem.notCategory);
  }

  /// Bank account ⇄ card or loan. Rows keep their amounts: a purchase lowers
  /// the balance either way. The opening balance is the exception, since it
  /// was typed in the kind's own sign ("₮640,200" in, or owed), so an
  /// unreconciled one flips with it. Changing back flips it back, which makes
  /// this its own undo. Returns whether an opening balance flipped.
  Future<bool> setAccountType(int accountId, AccountType type) {
    assert(_reconcilable.contains(type));
    return transaction(() async {
      final current = await (select(
        accounts,
      )..where((a) => a.id.equals(accountId))).getSingle();
      await (update(accounts)..where((a) => a.id.equals(accountId))).write(
        AccountsCompanion(
          type: Value(type),
          // Cash that becomes a credit card and back is cash again.
          sidebarGroup: Value(
            groupFor(type, cash: current.sidebarGroup == LedgerGroups.cash),
          ),
        ),
      );
      if (current.type == type) return false;
      final opening = await customSelect(
        'SELECT t.id FROM transactions t '
        'JOIN entries mine ON mine.transaction_id = t.id AND mine.account_id = ?1 '
        'JOIN entries other ON other.transaction_id = t.id AND other.id != mine.id '
        'JOIN accounts a ON a.id = other.account_id '
        'WHERE t.deleted_at IS NULL AND a.name = ?2 '
        "AND a.type = 'equity' AND mine.cleared != ?3 "
        'GROUP BY t.id HAVING COUNT(*) = 1',
        variables: [
          Variable.withInt(accountId),
          Variable.withString(openingBalancesName),
          Variable.withInt(Cleared.reconciled.index),
        ],
        readsFrom: {transactions, entries, accounts},
      ).get();
      for (final r in opening) {
        final id = r.read<int>('id');
        await customStatement(
          'UPDATE entries SET amount_minor = -amount_minor '
          'WHERE transaction_id = ?',
          [id],
        );
        await _assertBalanced(id);
        await _touch(id);
      }
      markTablesUpdated({entries});
      return opening.isNotEmpty;
    });
  }

  Future<void> setArchived(int accountId, bool archived) async {
    if (archived) await _refuseIncome(accountId);
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(archivedAt: Value(archived ? _now : null)),
    );
  }

  /// Deletes the account and every transaction that is only its own,
  /// reconciled or not. A transaction that also moves money in another
  /// account (a transfer) stays, so no other account's balance or statement
  /// changes; its side here stays on the deleted account, which counts
  /// nowhere. Soft, like every delete, so undo can put it all back.
  Future<DeletedAccount> deleteAccount(int accountId) => transaction(() async {
    final rows = await customSelect(
      'SELECT t.id FROM transactions t '
      'WHERE t.deleted_at IS NULL '
      'AND EXISTS (SELECT 1 FROM entries e '
      '  WHERE e.transaction_id = t.id AND e.account_id = ?1) '
      'AND NOT EXISTS (SELECT 1 FROM entries e JOIN accounts a '
      '  ON a.id = e.account_id WHERE e.transaction_id = t.id '
      "  AND a.id != ?1 AND a.type IN ('asset', 'liability') "
      '  AND a.deleted_at IS NULL)',
      variables: [Variable.withInt(accountId)],
      readsFrom: {transactions, entries, accounts},
    ).get();
    final ids = [for (final r in rows) r.read<int>('id')];
    final now = _now;
    await (update(transactions)..where((t) => t.id.isIn(ids))).write(
      TransactionsCompanion(deletedAt: Value(now)),
    );
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(deletedAt: Value(now)),
    );
    return DeletedAccount(accountId, ids);
  });

  // ---------- pay ----------

  PaySchedule _schedule(PayScheduleRow p) => PaySchedule(
    id: p.id,
    categoryId: p.categoryId,
    accountId: p.accountId,
    amount: p.amountMinor,
    amount2: p.amount2Minor,
    varies: p.varies,
    name: p.name,
    payee: p.payee,
    rule: p.rule,
    day1: p.day1,
    day2: p.day2,
    weeks: p.weeks,
    anchor: p.anchor == null ? null : parseDateKey(p.anchor!),
    repeat: p.rule != PayRule.custom
        ? null
        : PayRepeat(
            everyMonths: p.everyMonths,
            everyDays: p.everyDays,
            onDates: p.onDates == null || p.onDates!.isEmpty
                ? null
                : [
                    for (final piece in p.onDates!.split(','))
                      (
                        int.parse(piece.split('-')[0]),
                        int.parse(piece.split('-')[1]),
                      ),
                  ],
            monthDays: p.monthDays == null || p.monthDays!.isEmpty
                ? null
                : [for (final x in p.monthDays!.split(',')) int.parse(x)],
            weekdays: p.weekdays == null || p.weekdays!.isEmpty
                ? null
                : [for (final x in p.weekdays!.split(',')) int.parse(x)],
            nth: p.nth,
            nthWeekday: p.nthWeekday,
            endDate: p.endDate == null ? null : parseDateKey(p.endDate!),
            endCount: p.endCount,
          ),
    weekend: p.weekendKeep
        ? PayWeekend.keep
        : p.weekendBefore
        ? PayWeekend.before
        : PayWeekend.after,
    definesPeriod: p.definesPeriod,
  );

  /// Recent pay into [accountId], newest first: what an estimate should
  /// come from. With [scheduleId], that schedule's own paydays once it has
  /// any; otherwise income from [payee], and nothing with no payer named
  /// (an allowance or interest isn't pay).
  Future<List<int>> payHistory(
    int accountId, {
    int? scheduleId,
    String? payee,
  }) async {
    final categoryId = await incomeCategory();
    final from = payee?.trim() ?? '';
    // Extra money, a bonus, isn't what a paycheck comes to: left out.
    Future<List<int>> read(bool linked) async {
      final rows = await customSelect(
        'SELECT mine.amount_minor AS amount FROM transactions t '
        'JOIN entries mine ON mine.transaction_id = t.id AND mine.account_id = ?1 '
        'JOIN entries cat ON cat.transaction_id = t.id AND cat.account_id = ?2 '
        '${linked ? '' : 'JOIN payees py ON py.id = t.payee_id AND py.name = ?3 '}'
        'WHERE t.deleted_at IS NULL AND t.scheduled = 0 AND mine.amount_minor > 0 '
        'AND NOT EXISTS (SELECT 1 FROM preferences x '
        "WHERE x.key = '$incomeExtraPrefix' || t.id) "
        '${linked ? 'AND t.pay_schedule_id = ?3 ' : ''}'
        'ORDER BY t.date DESC, t.id DESC LIMIT 6',
        variables: [
          Variable.withInt(accountId),
          Variable.withInt(categoryId),
          linked ? Variable.withInt(scheduleId!) : Variable.withString(from),
        ],
        readsFrom: {transactions, entries, payees, preferences},
      ).get();
      return [for (final r in rows) r.read<int>('amount')];
    }

    if (scheduleId != null) {
      final own = await read(true);
      if (own.isNotEmpty) return own;
    }
    return from.isEmpty ? const [] : read(false);
  }

  /// Adds or changes a pay schedule. With [definesPeriod] the Budget page
  /// is viewed by it and no other. Paydays it had scheduled from today on are replaced
  /// by ones from the new plan. Income typed ahead stays as typed: whether
  /// it's the paycheck or extra money is asked on its row (`income_ask.dart`).
  Future<PayChange> savePaySchedule({
    int? id,
    required int accountId,
    required int amount,
    int? amount2,
    required PayRule rule,
    required DateTime today,
    String? name,
    String? payee,
    bool varies = false,
    int day1 = 25,
    int day2 = 10,
    int weeks = 2,
    DateTime? anchor,
    PayRepeat? repeat,
    PayWeekend weekend = PayWeekend.before,
    bool definesPeriod = false,
  }) => transaction(() async {
    final categoryId = await incomeCategory();
    await _assertLive(accountId);
    if (amount <= 0 || (amount2 != null && amount2 <= 0)) {
      throw NotFoundException(DbProblem.payIsIn);
    }
    // What it was before anything here is written, for undo.
    final before = id == null
        ? null
        : await (select(
            paySchedules,
          )..where((p) => p.id.equals(id))).getSingle();
    final periodBefore = await _allPeriodIds();
    final companion = PaySchedulesCompanion(
      categoryId: Value(categoryId),
      accountId: Value(accountId),
      payee: Value(payee?.trim().isEmpty ?? true ? null : payee!.trim()),
      name: Value(name?.trim().isEmpty ?? true ? null : name!.trim()),
      amountMinor: Value(amount),
      // Only twice a month has a second day, and the same twice is one.
      amount2Minor: Value(
        rule == PayRule.twiceMonthly && amount2 != amount ? amount2 : null,
      ),
      varies: Value(varies),
      rule: Value(rule),
      day1: Value(day1),
      day2: Value(day2),
      weeks: Value(weeks),
      anchor: Value(anchor == null ? null : dateKey(dateOnly(anchor))),
      // Only a custom pay has a repeat of its own; the others keep theirs
      // in the days and weeks above.
      everyMonths: Value(rule == PayRule.custom ? repeat?.everyMonths : null),
      everyDays: Value(rule == PayRule.custom ? repeat?.everyDays : null),
      onDates: Value(
        rule == PayRule.custom && repeat?.onDates != null
            ? [
                for (final (m, d) in repeat!.onDates!)
                  '${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}',
              ].join(',')
            : null,
      ),
      monthDays: Value(
        rule == PayRule.custom ? repeat?.monthDays?.join(',') : null,
      ),
      weekdays: Value(
        rule == PayRule.custom ? repeat?.weekdays?.join(',') : null,
      ),
      nth: Value(rule == PayRule.custom ? repeat?.nth : null),
      nthWeekday: Value(rule == PayRule.custom ? repeat?.nthWeekday : null),
      endDate: Value(
        rule == PayRule.custom && repeat?.endDate != null
            ? dateKey(dateOnly(repeat!.endDate!))
            : null,
      ),
      endCount: Value(rule == PayRule.custom ? repeat?.endCount : null),
      // Keep also writes weekend_before as true (before, the default), so an
      // older reading of the row alone would move it to the Friday before.
      weekendBefore: Value(weekend != PayWeekend.after),
      weekendKeep: Value(weekend == PayWeekend.keep),
      definesPeriod: Value(definesPeriod),
      deletedAt: const Value(null),
    );
    final sid =
        id ??
        await into(paySchedules)
            .insert(companion.copyWith(createdAt: Value(_now)));
    if (id != null) {
      await (update(
        paySchedules,
      )..where((p) => p.id.equals(id))).write(companion);
    }
    if (definesPeriod) await _onlyPeriod(sid);
    final removed = await _removeComing(sid, today);
    final created = await ensurePaydays(today, only: sid);
    return PayChange(
      before: before,
      after: await (select(
        paySchedules,
      )..where((p) => p.id.equals(sid))).getSingle(),
      created: created,
      removed: removed,
      periodBefore: periodBefore,
    );
  });

  /// Stops a pay schedule: paydays it scheduled from today on go; ones
  /// already past stay to be confirmed.
  Future<PayChange> stopPaySchedule(int id, DateTime today) =>
      transaction(() async {
        final before = await (select(
          paySchedules,
        )..where((p) => p.id.equals(id))).getSingle();
        final periodBefore = await _allPeriodIds();
        final removed = await _removeComing(id, today);
        await (update(paySchedules)..where((p) => p.id.equals(id))).write(
          PaySchedulesCompanion(
            deletedAt: Value(_now),
            definesPeriod: const Value(false),
          ),
        );
        return PayChange(
          before: before,
          after: await (select(
            paySchedules,
          )..where((p) => p.id.equals(id))).getSingle(),
          created: const [],
          removed: removed,
          periodBefore: periodBefore,
        );
      });

  /// Undo for [savePaySchedule] and [stopPaySchedule]: everything back
  /// exactly as it was, the budget period included.
  Future<void> undoPayChange(PayChange c) => transaction(() async {
    final sid = c.after.id;
    await _dropPaydays(c.created);
    await _bringBackPaydays(c.removed, sid);
    final before = c.before;
    if (before == null) {
      await (update(paySchedules)..where((p) => p.id.equals(sid))).write(
        PaySchedulesCompanion(
          deletedAt: Value(_now),
          definesPeriod: const Value(false),
        ),
      );
    } else {
      await update(paySchedules).replace(before);
    }
    await _restorePeriodIds(c.periodBefore);
  });

  /// Redo for [savePaySchedule] and [stopPaySchedule].
  Future<void> redoPayChange(PayChange c) => transaction(() async {
    final sid = c.after.id;
    await update(paySchedules).replace(c.after);
    if (c.after.definesPeriod) await _onlyPeriod(sid);
    await _dropPaydays(c.removed);
    await _bringBackPaydays(c.created, sid);
  });

  /// The Budget page is viewed by [id]'s pay periods, or by month with
  /// null. Returns the schedules that defined it before (empty for month),
  /// for undo.
  /// The pay [budget]'s page runs by ([id]; by month with null): each
  /// budget runs by its own (#675). The pays that did before, for undo.
  Future<List<int>> setPeriodSchedule(int? id, {int? budget}) =>
      transaction(() async {
        final before = await _periodIds(budget);
        await _setPeriodIds([?id], budget);
        return before;
      });

  /// The pays into [budget]'s accounts.
  Future<List<int>> _paysIn(int? budget) async {
    final its = [
      for (final a
          in await (select(accounts)..where(
                (a) => budget == null
                    ? a.budgetId.isNull()
                    : a.budgetId.equals(budget),
              ))
              .get())
        a.id,
    ];
    return [
      for (final p in await (select(
        paySchedules,
      )..where((p) => p.accountId.isIn(its))).get())
        p.id,
    ];
  }

  Future<List<int>> _periodIds(int? budget) async {
    final its = await _paysIn(budget);
    return (selectOnly(paySchedules)
          ..addColumns([paySchedules.id])
          ..where(
            paySchedules.definesPeriod.equals(true) & paySchedules.id.isIn(its),
          ))
        .map((r) => r.read(paySchedules.id)!)
        .get();
  }

  /// Exactly [ids] define [budget]'s period, no others of its; another
  /// budget's stays as it is.
  Future<void> _setPeriodIds(List<int> ids, int? budget) async {
    final its = await _paysIn(budget);
    await (update(paySchedules)..where((p) => p.id.isIn(its))).write(
      const PaySchedulesCompanion(definesPeriod: Value(false)),
    );
    await (update(paySchedules)..where((p) => p.id.isIn(ids))).write(
      const PaySchedulesCompanion(definesPeriod: Value(true)),
    );
  }

  /// Every budget's period pay, for a pay's undo.
  Future<List<int>> _allPeriodIds() =>
      (selectOnly(paySchedules)
            ..addColumns([paySchedules.id])
            ..where(paySchedules.definesPeriod.equals(true)))
          .map((r) => r.read(paySchedules.id)!)
          .get();

  /// Exactly [ids] define the budgets' periods, as [_allPeriodIds] read.
  Future<void> _restorePeriodIds(List<int> ids) async {
    await update(paySchedules)
        .write(const PaySchedulesCompanion(definesPeriod: Value(false)));
    await (update(paySchedules)..where((p) => p.id.isIn(ids))).write(
      const PaySchedulesCompanion(definesPeriod: Value(true)),
    );
  }

  /// [id] alone defines the period of the budget its account is in.
  Future<void> _onlyPeriod(int id) async {
    final pay = await (select(
      paySchedules,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    final account = pay == null
        ? null
        : await (select(
            accounts,
          )..where((a) => a.id.equals(pay.accountId))).getSingleOrNull();
    await _setPeriodIds([id], account?.budgetId);
  }

  /// Paydays the app takes away itself (a changed plan, an undo) are
  /// unlinked as well as deleted: only a payday the user deleted stays
  /// linked, which is how a skipped payday stays skipped.
  Future<void> dropPaydays(List<int> ids) =>
      transaction(() => _dropPaydays(ids));

  Future<void> _dropPaydays(List<int> ids) async {
    if (ids.isEmpty) return;
    await (update(transactions)..where((t) => t.id.isIn(ids))).write(
      TransactionsCompanion(
        deletedAt: Value(_now),
        payScheduleId: const Value(null),
      ),
    );
  }

  /// A row that came in (imported or typed) is [scheduleId]'s paycheck
  /// (owner, 2026-10-06: "you'd need to be able to assign income to a given
  /// paycheck"). It's filed under Income and tied to the pay, so the Income
  /// tab counts it as received; the payday it stands for, if that was still
  /// waiting, goes, so the forecast doesn't expect it a second time; and
  /// the next payday is scheduled.
  Future<PayTaken> takeAsPay({
    required int transactionId,
    required int accountId,
    required int scheduleId,
    required DateTime today,
    DateTime? payday,
  }) => transaction(() async {
    final p = await _livePaySchedule(scheduleId);
    if (p == null) throw StateError('pay gone');
    final saidAfter = {
      incomePaydayKey(transactionId): payday == null ? null : dateKey(payday),
      incomeExtraKey(transactionId): null,
      incomeAskKey(transactionId): null,
    };
    final saidBefore = await sayPreferences(saidAfter);
    final before = await setCategoryMany(
      transactionIds: [transactionId],
      accountId: accountId,
      categoryId: p.categoryId,
    );
    final taken = await _takePayday(
      transactionId,
      accountId,
      p,
      today,
      payday: payday,
    );
    return PayTaken(
      transactionId: transactionId,
      accountId: accountId,
      scheduleId: scheduleId,
      payBefore: taken.payBefore,
      categoryId: p.categoryId,
      categoryBefore: before,
      removed: taken.removed,
      created: taken.created,
      saidBefore: saidBefore,
      saidAfter: saidAfter,
    );
  });

  Future<({int? payBefore, List<int> removed, List<int> created})> _takePayday(
    int transactionId,
    int accountId,
    PaySchedule p,
    DateTime today, {
    DateTime? payday,
  }) async {
    final txn = await (select(
      transactions,
    )..where((t) => t.id.equals(transactionId))).getSingle();
    final mine =
        await (select(entries)..where(
              (e) =>
                  e.transactionId.equals(transactionId) &
                  e.accountId.equals(accountId),
            ))
            .getSingleOrNull();
    await (update(transactions)..where((t) => t.id.equals(transactionId)))
        .write(TransactionsCompanion(payScheduleId: Value(p.id)));
    // The payday this paycheck is: the one it was said to be, else, early or
    // late, the nearest planned one.
    final planned = payday == null
        ? p.plannedFor(parseDateKey(txn.date), paid: mine?.amountMinor)
        : p.plannedFor(payday);
    final said = await _saidPaydays();
    final waiting =
        await (select(transactions)..where(
              (x) =>
                  x.payScheduleId.equals(p.id) &
                  x.scheduled.equals(true) &
                  x.deletedAt.isNull() &
                  x.id.equals(transactionId).not(),
            ))
            .get();
    final came = {
      for (final e
          in await (select(entries)..where(
                (e) =>
                    e.transactionId.isIn([for (final x in waiting) x.id]) &
                    e.accountId.equals(p.accountId),
              ))
              .get())
        e.transactionId: e.amountMinor,
    };
    // A payday whose row was moved a few days by hand is still that one.
    final removed = [
      for (final x in waiting)
        if ((said[x.id] == null
                ? p.plannedFor(parseDateKey(x.date), paid: came[x.id])
                : p.plannedFor(said[x.id]!)) ==
            planned)
          x.id,
    ];
    await _dropPaydays(removed);
    final created = await ensurePaydays(today, only: p.id);
    return (payBefore: txn.payScheduleId, removed: removed, created: created);
  }

  Future<void> undoTakeAsPay(PayTaken r) => transaction(() async {
    await _untakePayday(r);
    await restoreCategories(r.categoryBefore, r.accountId);
  });

  Future<void> redoTakeAsPay(PayTaken r) => transaction(() async {
    await setCategoryMany(
      transactionIds: [r.transactionId],
      accountId: r.accountId,
      categoryId: r.categoryId,
    );
    await _retakePayday(r);
  });

  /// A paycheck filed under something else stops being one (#358): the row
  /// lets go of its pay. A payday it stood for that's still ahead is expected
  /// again, so the forecast isn't a paycheck short; one gone by isn't, as
  /// nothing waits on it. The category is the caller's to change.
  Future<PayLeft> leavePay({
    required int transactionId,
    required int accountId,
    required int scheduleId,
    required DateTime today,
  }) => transaction(() async {
    final txn = await (select(
      transactions,
    )..where((t) => t.id.equals(transactionId))).getSingle();
    final mine =
        await (select(entries)..where(
              (e) =>
                  e.transactionId.equals(transactionId) &
                  e.accountId.equals(accountId),
            ))
            .getSingleOrNull();
    await (update(transactions)..where((t) => t.id.equals(transactionId)))
        .write(const TransactionsCompanion(payScheduleId: Value(null)));
    final p = await _livePaySchedule(scheduleId);
    final ahead =
        p != null &&
        !((await _saidPaydays())[transactionId] ??
                p.plannedFor(parseDateKey(txn.date), paid: mine?.amountMinor))
            .isBefore(dateOnly(today));
    final removed = ahead
        ? await _removeComing(scheduleId, today)
        : const <int>[];
    final created = ahead
        ? await ensurePaydays(today, only: scheduleId)
        : const <int>[];
    return PayLeft(
      transactionId: transactionId,
      scheduleId: scheduleId,
      removed: removed,
      created: created,
    );
  });

  /// The paychecks among [ids], whose rows a fix is about to take the place
  /// of, let go of their paydays ([leavePay]); a reconciled one stays as it
  /// is.
  Future<void> letGoOfPay(List<int> ids, DateTime today) =>
      transaction(() async {
        final kept = await _reconciledAmong(ids);
        for (final x
            in await (select(transactions)..where(
                  (x) =>
                      x.id.isIn(ids) &
                      x.deletedAt.isNull() &
                      x.payScheduleId.isNotNull(),
                ))
                .get()) {
          final pay = await _livePaySchedule(x.payScheduleId!);
          if (pay == null || kept.contains(x.id)) continue;
          await leavePay(
            transactionId: x.id,
            accountId: pay.accountId,
            scheduleId: pay.id,
            today: today,
          );
        }
      });

  Future<void> undoLeavePay(PayLeft r) => transaction(() async {
    await _dropPaydays(r.created);
    await _bringBackPaydays(r.removed, r.scheduleId);
    await (update(transactions)..where((t) => t.id.equals(r.transactionId)))
        .write(TransactionsCompanion(payScheduleId: Value(r.scheduleId)));
  });

  Future<void> redoLeavePay(PayLeft r) => transaction(() async {
    await (update(transactions)..where((t) => t.id.equals(r.transactionId)))
        .write(const TransactionsCompanion(payScheduleId: Value(null)));
    await _dropPaydays(r.removed);
    await _bringBackPaydays(r.created, r.scheduleId);
  });

  Future<void> _untakePayday(PayTaken r) async {
    await _setPreferences(r.saidBefore);
    await _dropPaydays(r.created);
    await _bringBackPaydays(r.removed, r.scheduleId);
    await (update(transactions)..where((t) => t.id.equals(r.transactionId)))
        .write(TransactionsCompanion(payScheduleId: Value(r.payBefore)));
  }

  Future<void> _retakePayday(PayTaken r) async {
    await _setPreferences(r.saidAfter);
    await (update(transactions)..where((t) => t.id.equals(r.transactionId)))
        .write(TransactionsCompanion(payScheduleId: Value(r.scheduleId)));
    await _dropPaydays(r.removed);
    await _bringBackPaydays(r.created, r.scheduleId);
  }

  /// Undo for [dropPaydays]: back, and linked to [scheduleId] again.
  Future<void> bringBackPaydays(List<int> ids, int scheduleId) =>
      transaction(() => _bringBackPaydays(ids, scheduleId));

  Future<void> _bringBackPaydays(List<int> ids, int scheduleId) async {
    if (ids.isEmpty) return;
    await (update(transactions)..where((t) => t.id.isIn(ids))).write(
      TransactionsCompanion(
        deletedAt: const Value(null),
        payScheduleId: Value(scheduleId),
      ),
    );
  }

  /// Sets [after]'s settings, null taking one away, and says what they were:
  /// what the person answered about income on a row, and its undo.
  Future<Map<String, String?>> sayPreferences(Map<String, String?> after) =>
      transaction(() async {
        final before = {for (final k in after.keys) k: await preference(k)};
        await _setPreferences(after);
        return before;
      });

  /// The payday each paycheck typed by hand is ([incomePaydayKey]).
  Future<Map<int, DateTime>> _saidPaydays() async => {
    for (final p in await (select(
      preferences,
    )..where((p) => p.key.like('$incomePaydayPrefix%'))).get())
      ?int.tryParse(p.key.substring(incomePaydayPrefix.length)): parseDateKey(
        p.value,
      ),
  };

  Future<void> _setPreferences(Map<String, String?> values) async {
    for (final MapEntry(:key, :value) in values.entries) {
      await setPreference(key, value);
    }
  }

  /// Takes away the schedule's unconfirmed paydays dated [today] or later,
  /// but none the person typed.
  Future<List<int>> _removeComing(int id, DateTime today) async {
    final said = await _saidPaydays();
    final ids = [
      for (final x
          in await (select(transactions)..where(
                (t) =>
                    t.payScheduleId.equals(id) &
                    t.scheduled.equals(true) &
                    t.deletedAt.isNull() &
                    t.date.isBiggerOrEqualValue(dateKey(dateOnly(today))),
              ))
              .get())
        // One kept for a payday gone by is late pay: still to come.
        if (switch (said[x.id]) {
          null => true,
          final day =>
            x.madeHow == MadeHow.scheduled && !day.isBefore(dateOnly(today)),
        })
          x.id,
    ];
    await _dropPaydays(ids);
    return ids;
  }

  /// Keeps each pay schedule's next payday scheduled. One with nothing
  /// waiting from [today] on gets the payday after its latest planned one:
  /// confirmed (early or late, it counts as the payday it was for), still
  /// overdue, or deleted by the user (skipped: it doesn't come back). With
  /// nothing at all, from today. A payday whose paycheck the person typed
  /// ahead is waiting already. Returns what it scheduled, for undo.
  Future<List<int>> ensurePaydays(DateTime today, {int? only}) =>
      transaction(() async {
        if (only == null) await unlinkScheduledExchanges();
        final created = <int>[];
        final t = dateOnly(today);
        final todayKey = dateKey(t);
        final said = await _saidPaydays();
        final rows =
            await (select(paySchedules)..where(
                  (p) =>
                      p.deletedAt.isNull() &
                      (only == null ? const Constant(true) : p.id.equals(only)),
                ))
                .get();
        for (final p in rows) {
          final category = await (select(
            accounts,
          )..where((a) => a.id.equals(p.categoryId))).getSingle();
          final account = await (select(
            accounts,
          )..where((a) => a.id.equals(p.accountId))).getSingle();
          // Nothing lands in an account or category that's gone or put away.
          if (category.deletedAt != null ||
              account.deletedAt != null ||
              category.archivedAt != null ||
              account.archivedAt != null) {
            continue;
          }
          final linked = await (select(
            transactions,
          )..where((x) => x.payScheduleId.equals(p.id))).get();
          if (linked.any(
            (x) =>
                x.deletedAt == null &&
                x.scheduled &&
                !said.containsKey(x.id) &&
                x.date.compareTo(todayKey) >= 0,
          )) {
            continue;
          }
          final schedule = _schedule(p);
          // What came, for split pay: an advance confirmed late is the advance.
          Future<int?> paid(TransactionRow x) async => !schedule.split
              ? null
              : (await (select(entries)..where(
                          (e) =>
                              e.transactionId.equals(x.id) &
                              e.accountId.equals(p.accountId),
                        ))
                        .getSingleOrNull())
                    ?.amountMinor;
          // Typed ahead, for any payday: the ones before it still come.
          final typed = {
            for (final x in linked)
              if (x.scheduled && said[x.id] != null)
                schedule.plannedFor(said[x.id]!): x,
          };
          final planned = [
            for (final x in linked)
              if (!x.scheduled && said[x.id] != null)
                schedule.plannedFor(said[x.id]!)
              else if (!typed.containsValue(x))
                x.scheduled
                    ? parseDateKey(x.date)
                    : schedule.plannedFor(
                        parseDateKey(x.date),
                        paid: await paid(x),
                      ),
          ];
          final latest = planned.fold<DateTime?>(
            null,
            (m, d) => m == null || d.isAfter(m) ? d : m,
          );
          // One left in the account the pay went into before holds its own
          // payday, and the next goes into the new one.
          final here = {
            for (final e
                in await (select(entries)..where(
                      (e) =>
                          e.transactionId.isIn([
                            for (final x in typed.values) x.id,
                          ]) &
                          e.accountId.equals(p.accountId),
                    ))
                    .get())
              e.transactionId,
          };
          final yesterday = DateTime(t.year, t.month, t.day - 1);
          final from = latest == null || latest.isBefore(yesterday)
              ? yesterday
              : latest;
          var date = schedule.comingAfter(from);
          var waits = false;
          while (typed.containsKey(date)) {
            final x = typed[date]!;
            if (x.deletedAt == null &&
                here.contains(x.id) &&
                x.date.compareTo(todayKey) >= 0) {
              waits = true;
              break;
            }
            date = schedule.comingAfter(date);
          }
          // A pay that has ended has no payday left to schedule.
          if (waits || date == payNever) continue;
          final amount = schedule.amountOn(date);
          created.add(
            await postTransaction(
              date: date,
              payee: p.payee,
              scheduled: true,
              payScheduleId: p.id,
              // The same payday on every computer that schedules it.
              shared: SharedKey('payday', '${p.id}|${dateKey(date)}'),
              how: MadeHow.scheduled,
              lines: [
                (
                  accountId: p.accountId,
                  amount: amount,
                  cleared: Cleared.uncleared,
                ),
                (
                  accountId: p.categoryId,
                  amount: -amount,
                  cleared: Cleared.uncleared,
                ),
              ],
            ),
          );
        }
        return created;
      });

  // ---------- categories ----------

  /// A spending category, in one [currency] (rule 28).
  /// A spending category, paid from [paidFrom] (#180), or with none given
  /// from the account pay goes into in [currency], or that currency's first
  /// account ([_firstPaidFrom]).
  Future<int> createCategory(
    String name, {
    Currency currency = Currency.mnt,
    int? paidFrom,
    int? budget,
  }) => transaction(() async {
    final id = await into(accounts).insert(
      AccountsCompanion.insert(
        // A category is its name in its currency, as combine counts them:
        // one row on every computer that makes it, by hand or for a phone
        // or an import. (A bank account isn't: two of one name may be two
        // accounts.) In a budget besides the first, the budget is part of
        // that: Fuel in two budgets is two categories (#675). The first
        // budget's key is as it always was, so its categories keep theirs.
        id: await _freeId(
          accounts,
          SharedKey(
            'category',
            [
              if (budget != null) 'budget $budget',
              currency.code,
              name.trim().toLowerCase(),
            ].join('|'),
          ),
        ),
        name: name.trim(),
        type: AccountType.expense,
        currency: Value(currency.code),
        budgetId: Value(budget),
      ),
    );
    await _setPaidFrom(
      id,
      paidFrom ?? await _firstPaidFrom(currency, budget: budget),
    );
    return id;
  });

  /// The one income category (rule 30), made the first time it's wanted.
  /// Its rows are in the currency of the account the money came into.
  Future<int> incomeCategory() async {
    // Plain SQL: the upgrade calls this, before later columns exist.
    final existing = await customSelect(
      "SELECT id FROM accounts WHERE type = 'income' ORDER BY id LIMIT 1",
      readsFrom: {accounts},
    ).getSingleOrNull();
    if (existing == null) {
      return addAccount(
        name: incomeAccountName,
        type: AccountType.income,
        // One Income on every computer that makes it for itself.
        shared: const SharedKey('category', 'income'),
      );
    }
    return existing.read<int>('id');
  }

  /// The one Safety net category (ADR 0004 "Four Savings steps"), made the
  /// first time it's wanted: the spending category marked as the fund.
  /// [adopt] is a category the user already made for it, which becomes
  /// the app's own instead of a second one being made.
  Future<int> safetyNetCategory({
    required String name,
    required Currency currency,
    int? adopt,
  }) => transaction(() async {
    final existing =
        await (select(accounts)
              ..where(
                (a) =>
                    a.type.equalsValue(AccountType.expense) &
                    a.role.equalsValue(AccountRole.emergencyFund) &
                    a.deletedAt.isNull(),
              )
              ..orderBy([(a) => OrderingTerm(expression: a.id)])
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    if (adopt != null) {
      await (update(accounts)..where(
            (a) => a.id.equals(adopt) & a.type.equalsValue(AccountType.expense),
          ))
          .write(
            const AccountsCompanion(
              role: Value(AccountRole.emergencyFund),
              archivedAt: Value(null),
            ),
          );
      return adopt;
    }
    return into(accounts).insert(
      AccountsCompanion.insert(
        // One Safety net on every computer that makes it for itself.
        id: await _freeId(
          accounts,
          SharedKey('category', 'safety-net|${currency.code}'),
        ),
        name: name,
        type: AccountType.expense,
        currency: Value(currency.code),
        role: const Value(AccountRole.emergencyFund),
      ),
    );
  });

  /// A category of the user's own: not the app's Income, which holds no
  /// budget and can't be deleted or merged away.
  Future<void> _assertOwnCategory(int id) async {
    await _assertCategory(id);
    await _refuseIncome(id);
  }

  /// Refuses anything but a live income or spending category: a wrong id
  /// must never move a bank account's rows.
  Future<void> _assertCategory(int id) async {
    final a = await (select(
      accounts,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
    if (a == null ||
        a.deletedAt != null ||
        (a.type != AccountType.income && a.type != AccountType.expense)) {
      throw NotFoundException(DbProblem.notCategory);
    }
  }

  /// Rows filed under a category that still exist. A deleted row (its own
  /// delete, or its account's) isn't one: nobody can see it, so nobody can
  /// say where it should go.
  Future<int> categoryEntryCount(int categoryId) async {
    final n = entries.id.count();
    return (selectOnly(entries).join([
            innerJoin(
              transactions,
              transactions.id.equalsExp(entries.transactionId),
            ),
          ])
          ..addColumns([n])
          ..where(
            entries.accountId.equals(categoryId) &
                transactions.deletedAt.isNull(),
          ))
        .map((r) => r.read(n)!)
        .getSingle();
  }

  /// Deletes a category. With [into], every row in it moves there first (a
  /// merge), deleted rows included. Without, it must have no rows that
  /// still exist; deleted rows stay filed under it (owner, 2026-10-07: with
  /// the dollar account deleted, deleting its categories asked where rows
  /// that weren't there should go). Undo runs newest first, so a deleted
  /// row can only come back after this delete has been undone, and finds
  /// its category there.
  Future<DeletedCategory> deleteCategory(
    int categoryId, {
    int? into,
  }) => transaction(() async {
    await _assertOwnCategory(categoryId);
    final moved = <int>[];
    final budgetMoved = <int>[];
    final combined = <EntryRow>[];
    final amountsBefore = <int, int>{};
    final spentAsMoved = <String>[];
    if (into != null) {
      if (into == categoryId) {
        throw NotFoundException(DbProblem.sameCategory);
      }
      await _assertCategory(into);
      // A transaction with lines in both becomes one line, the amounts
      // added: a split names each category once. Kept is the line
      // already in [into], which then needn't move.
      final both = await (select(
        entries,
      )..where((e) => e.accountId.isIn([categoryId, into]))).get();
      final types = await _accountTypes();
      final byTxn = <int, List<EntryRow>>{};
      for (final e in both) {
        (byTxn[e.transactionId] ??= []).add(e);
      }
      for (final lines in byTxn.values) {
        if (lines.length < 2) continue;
        final keep =
            lines.where((e) => e.accountId == into).firstOrNull ?? lines.first;
        final sum = lines.fold(0, (s, e) => s + e.amountMinor);
        // Lines that cancel out (a return of what was bought) leave
        // nothing in the category, when the receipt has another line.
        final rest =
            await (select(entries)..where(
                  (e) =>
                      e.transactionId.equals(keep.transactionId) &
                      e.id.isNotIn(lines.map((l) => l.id)),
                ))
                .get();
        final drop =
            sum == 0 && rest.any((e) => _isCategoryType(types[e.accountId]));
        final gone = [
          for (final e in lines)
            if (drop || e.id != keep.id) e,
        ];
        if (!drop) {
          amountsBefore[keep.id] = keep.amountMinor;
          await (update(entries)..where((e) => e.id.equals(keep.id))).write(
            EntriesCompanion(amountMinor: Value(sum)),
          );
        }
        await (delete(
          entries,
        )..where((e) => e.id.isIn(gone.map((g) => g.id)))).go();
        combined.addAll(gone);
        await _touch(keep.transactionId);
      }
      moved.addAll(
        await (selectOnly(entries)
              ..addColumns([entries.id])
              ..where(entries.accountId.equals(categoryId)))
            .map((r) => r.read(entries.id)!)
            .get(),
      );
      await (update(entries)..where((e) => e.id.isIn(moved))).write(
        EntriesCompanion(accountId: Value(into)),
      );
      final txns =
          await (selectOnly(entries, distinct: true)
                ..addColumns([entries.transactionId])
                ..where(entries.id.isIn(moved)))
              .map((r) => r.read(entries.transactionId)!)
              .get();
      for (final t in txns) {
        await _touch(t);
      }
      // What was put in moves too, so a merge keeps the money where it
      // was going. Not into a category in another currency: there the
      // amounts would be read as that currency's, so they stay with
      // the deleted one and go back to not assigned.
      final currencies =
          await (selectOnly(accounts)
                ..addColumns([accounts.currency])
                ..where(accounts.id.isIn([categoryId, into])))
              .map((r) => r.read(accounts.currency))
              .get();
      final intoIncome = into == await incomeCategory();
      // Nor into Income, which holds no budget.
      if (currencies.toSet().length == 1 && !intoIncome) {
        budgetMoved.addAll(
          await (selectOnly(budgetAmounts)
                ..addColumns([budgetAmounts.id])
                ..where(budgetAmounts.categoryId.equals(categoryId)))
              .map((r) => r.read(budgetAmounts.id)!)
              .get(),
        );
      }
      await (update(budgetAmounts)..where((b) => b.id.isIn(budgetMoved))).write(
        BudgetAmountsCompanion(categoryId: Value(into)),
      );
      // A row spent under it by a pick on its chip is spent under [into]
      // too, in the same currency (code review, #497): left naming a
      // deleted category it would count as Exchanged again, beside the
      // money that moved into [into].
      if (currencies.toSet().length == 1 && !intoIncome) {
        final picked =
            await (select(preferences)..where(
                  (p) =>
                      p.key.like('$spentAsPrefix%') &
                      p.value.equals('$categoryId'),
                ))
                .get();
        for (final p in picked) {
          await setPreference(p.key, '$into');
          spentAsMoved.add(p.key);
        }
      }
    } else if (await categoryEntryCount(categoryId) > 0) {
      throw LockedException(DbProblem.stillHasRows);
    }
    // Its recurring payment goes with it, so a row that paid it can pay
    // [into]'s (#826). One still to come stays that payment: a bank's row
    // of it is known by it.
    final ties = await _moveTies(
      categoryId,
      null,
      await _tiedTo(categoryId, coming: false),
    );
    await (update(accounts)..where((a) => a.id.equals(categoryId))).write(
      AccountsCompanion(deletedAt: Value(_now)),
    );
    return DeletedCategory(
      categoryId,
      into,
      moved,
      budgetMoved,
      combined,
      amountsBefore,
      spentAsMoved,
      ties,
    );
  });

  /// Undo for [deleteCategory]: the category back, and its rows back in it.
  Future<void> undeleteCategory(DeletedCategory d) => transaction(() async {
    await (update(accounts)..where((a) => a.id.equals(d.categoryId))).write(
      const AccountsCompanion(deletedAt: Value(null)),
    );
    if (d.ties case final ties?) await _putTiesBack(ties);
    final into = d.into;
    if (into == null) return;
    await (update(entries)
          ..where((e) => e.id.isIn(d.entryIds) & e.accountId.equals(into)))
        .write(EntriesCompanion(accountId: Value(d.categoryId)));
    // Lines the merge made one: each as it was.
    for (final MapEntry(:key, :value) in d.amountsBefore.entries) {
      await (update(entries)..where((e) => e.id.equals(key))).write(
        EntriesCompanion(amountMinor: Value(value)),
      );
    }
    for (final e in d.combined) {
      await this.into(entries).insert(e);
    }
    for (final t in {for (final e in d.combined) e.transactionId}) {
      await _assertBalanced(t);
      await _touch(t);
    }
    await (update(budgetAmounts)
          ..where((b) => b.id.isIn(d.budgetIds) & b.categoryId.equals(into)))
        .write(BudgetAmountsCompanion(categoryId: Value(d.categoryId)));
    for (final key in d.spentAsMoved) {
      if (await preference(key) == '$into') {
        await setPreference(key, '${d.categoryId}');
      }
    }
  });

  /// Undo for adding an account: deletes it only while nothing is in it.
  /// Returns false, deleting nothing, once it holds any live row.
  Future<bool> deleteEmptyAccount(int accountId) => transaction(() async {
    await _refuseIncome(accountId);
    final used = await customSelect(
      'SELECT 1 FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'WHERE e.account_id = ? AND t.deleted_at IS NULL LIMIT 1',
      variables: [Variable.withInt(accountId)],
      readsFrom: {entries, transactions},
    ).get();
    if (used.isNotEmpty) return false;
    await (update(accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(deletedAt: Value(_now)),
    );
    return true;
  });

  /// Refuses a deleted account as the place money goes: the UI never offers
  /// one, and nothing may land there.
  Future<void> _assertLive(int accountId) async {
    final a = await (select(
      accounts,
    )..where((a) => a.id.equals(accountId))).getSingleOrNull();
    if (a == null || a.deletedAt != null) {
      throw NotFoundException(DbProblem.accountDeleted);
    }
  }

  /// Undo for [deleteAccount].
  Future<void> undeleteAccount(DeletedAccount d) => transaction(() async {
    await (update(accounts)..where((a) => a.id.equals(d.accountId))).write(
      const AccountsCompanion(deletedAt: Value(null)),
    );
    await restoreMany(d.transactionIds);
  });

  /// What was in [accountId] on [date], as a cleared opening balance: the
  /// first reconcile starts from it. [balance] is in the account's own sign
  /// (a card owing ₮500,000 is −500,000). [asOf] is the day it was true for,
  /// when that is after [date] ([openingAsOfKey]).
  Future<int> postOpeningBalance({
    required int accountId,
    required DateTime date,
    required int balance,
    DateTime? asOf,
    SharedKey? shared,
  }) => transaction(() async {
    final id = await postTransaction(
      date: dateOnly(date),
      how: MadeHow.opening,
      shared: shared,
      lines: [
        (accountId: accountId, amount: balance, cleared: Cleared.cleared),
        (
          accountId: await _equityAccount(openingBalancesName),
          amount: -balance,
          cleared: Cleared.cleared,
        ),
      ],
    );
    // One every device makes from the same fact is typed on none of them.
    if (shared == null) await _openingTyped(accountId, id, asOf ?? date);
    return id;
  });

  /// The time now. A test sets its own.
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  /// [accountId]'s opening balance [transactionId], true for [asOf], was
  /// typed just now: kept when that is today, so what's bought later today
  /// is known not to be in it (#909). Of another day no time is known.
  Future<void> _openingTyped(
    int accountId,
    int transactionId,
    DateTime asOf,
  ) async {
    final now = clock();
    final key = openingTypedKey(accountId);
    if (dateKey(asOf) == dateKey(now)) {
      await setPreference(key, openingTypedValue(transactionId, now));
    } else if (await preference(key) != null) {
      await setPreference(key, null);
    }
  }

  /// Setup's one date: every opening balance moves to [date], except one
  /// that's reconciled, which stays where its statement has it. Returns the
  /// date each moved one had, by transaction id, for [setTransactionDates]
  /// to put back.
  /// Only [budget]'s (null: the first): another budget's setup has a day
  /// of its own (#675).
  Future<Map<int, String>> redateOpeningBalances(
    DateTime date, {
    int? budget,
  }) => transaction(() async {
    final to = dateKey(dateOnly(date));
    final rows = await customSelect(
      'SELECT DISTINCT t.id, t.date FROM transactions t '
      'JOIN entries e ON e.transaction_id = t.id '
      'JOIN accounts a ON a.id = e.account_id '
      'WHERE t.deleted_at IS NULL AND a.name = ?1 '
      "AND a.type = 'equity' AND t.date != ?2 "
      // The account the balance is in is the budget's.
      'AND EXISTS (SELECT 1 FROM entries e2 '
      'JOIN accounts b ON b.id = e2.account_id '
      'WHERE e2.transaction_id = t.id '
      "AND b.type IN ('asset', 'liability') AND b.budget_id IS ?3)",
      variables: [
        Variable.withString(openingBalancesName),
        Variable.withString(to),
        Variable(budget),
      ],
      readsFrom: {transactions, entries, accounts},
    ).get();
    final all = {
      for (final r in rows) r.read<int>('id'): r.read<String>('date'),
    };
    final locked = await _reconciledAmong(all.keys);
    final was = {
      for (final e in all.entries)
        if (!locked.contains(e.key)) e.key: e.value,
    };
    await setTransactionDates({for (final id in was.keys) id: to});
    return was;
  });

  /// Undo and redo for [redateOpeningBalances]: each transaction's date, as
  /// a date key. Refuses all of them if one has been reconciled since.
  Future<void> setTransactionDates(Map<int, String> dates) =>
      transaction(() async {
        if ((await _reconciledAmong(dates.keys)).isNotEmpty) {
          throw LockedException(DbProblem.reconciled);
        }
        for (final e in dates.entries) {
          await (update(transactions)..where((t) => t.id.equals(e.key))).write(
            TransactionsCompanion(date: Value(e.value), updatedAt: Value(_now)),
          );
        }
      });

  Future<void> addReconciliation(
    int accountId,
    DateTime statementDate,
    int balance,
  ) => into(reconciliations).insert(
    ReconciliationsCompanion.insert(
      accountId: accountId,
      statementDate: dateKey(statementDate),
      statementBalanceMinor: balance,
      createdAt: _now,
    ),
  );

  /// Locks [accountId]'s cleared entries dated on or before [statementDate]
  /// and records the statement. Refuses unless the cleared balance through
  /// that date equals [balance]. Returns what [unreconcile] and [relock] need.
  /// The date can't be after [today] or before the account's last statement.
  ///
  /// With [adjust], a statement that doesn't match is made to: the difference
  /// is posted as a cleared "Reconcile adjustment" on the statement date,
  /// against the "Balance adjustments" account (not spending), and locked
  /// with the rest. With [adjustBy], only when the difference is still that
  /// one, the one the person was shown: a row cleared since (a tap not yet
  /// drawn, another computer's change) and it is refused like a mismatch.
  Future<ReconcileRecord> reconcile({
    required int accountId,
    required DateTime statementDate,
    required DateTime today,
    required int balance,
    bool adjust = false,
    int? adjustBy,
  }) => transaction(() async {
    final through = dateKey(dateOnly(statementDate));
    if (dateOnly(statementDate).isAfter(dateOnly(today))) {
      throw ReconcileDateException(DbProblem.statementAfterToday);
    }
    final last =
        await (selectOnly(reconciliations)
              ..addColumns([reconciliations.statementDate.max()])
              ..where(reconciliations.accountId.equals(accountId)))
            .map((r) => r.read(reconciliations.statementDate.max()))
            .getSingle();
    if (last != null && through.compareTo(last) < 0) {
      throw ReconcileDateException(
        DbProblem.alreadyReconciledThrough,
        through: parseDateKey(last),
      );
    }
    final rows = await customSelect(
      'SELECT e.id, e.amount_minor, e.cleared FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      'AND t.date <= ? AND e.cleared != ?',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(through),
        Variable.withInt(Cleared.uncleared.index),
      ],
      readsFrom: {entries, transactions},
    ).get();
    final cleared = rows.fold(0, (s, r) => s + r.read<int>('amount_minor'));
    int? adjustmentTxnId;
    final adjustmentIds = <int>[];
    if (adjust && adjustBy != null && balance - cleared != adjustBy) {
      throw ReconcileMismatchException(balance - cleared);
    }
    if (cleared != balance) {
      if (!adjust) throw ReconcileMismatchException(balance - cleared);
      adjustmentTxnId = await postTransaction(
        date: dateOnly(statementDate),
        payee: adjustmentPayee,
        how: MadeHow.adjustment,
        lines: [
          (
            accountId: accountId,
            amount: balance - cleared,
            cleared: Cleared.cleared,
          ),
          (
            accountId: await _adjustmentsAccount(),
            amount: cleared - balance,
            cleared: Cleared.cleared,
          ),
        ],
      );
      adjustmentIds.addAll(
        await (selectOnly(entries)
              ..addColumns([entries.id])
              ..where(
                entries.transactionId.equals(adjustmentTxnId) &
                    entries.accountId.equals(accountId),
              ))
            .map((r) => r.read(entries.id)!)
            .get(),
      );
    }
    final id = await into(reconciliations).insert(
      ReconciliationsCompanion.insert(
        accountId: accountId,
        statementDate: through,
        statementBalanceMinor: balance,
        createdAt: _now,
      ),
    );
    final record = ReconcileRecord(
      accountId: accountId,
      statements: [(id: id, date: through, balance: balance)],
      entryIds: [
        for (final r in rows)
          if (r.read<int>('cleared') == Cleared.cleared.index)
            r.read<int>('id'),
        ...adjustmentIds,
      ],
      adjustmentTxnId: adjustmentTxnId,
    );
    await _lock(record);
    return record;
  });

  static const adjustmentPayee = reconcileAdjustmentPayee;
  static const adjustmentsAccountName = balanceAdjustmentsName;

  /// Equity, like opening balances: an adjustment isn't spending or income.
  Future<int> _adjustmentsAccount() => _equityAccount(adjustmentsAccountName);

  Future<int?> _findEquity(String name) async =>
      (await (select(accounts)
                ..where(
                  (a) =>
                      a.name.equals(name) &
                      a.type.equalsValue(AccountType.equity),
                )
                ..limit(1))
              .getSingleOrNull())
          ?.id;

  Future<int> _equityAccount(String name) async {
    final existing =
        await (select(accounts)
              ..where(
                (a) =>
                    a.name.equals(name) &
                    a.type.equalsValue(AccountType.equity),
              )
              ..limit(1))
            .getSingleOrNull();
    return existing?.id ??
        await addAccount(name: name, type: AccountType.equity);
  }

  /// Takes back [accountId]'s most recent reconcile that locked rows, from any
  /// session, along with any later ones that locked nothing. Its rows go back
  /// to cleared. Reconciles unwind newest first, so every lock left in place
  /// still matches its statement.
  Future<ReconcileRecord> unreconcileLast(int accountId) =>
      transaction(() async {
        final newestFirst =
            await (select(reconciliations)
                  ..where((r) => r.accountId.equals(accountId))
                  ..orderBy([
                    (r) => OrderingTerm.desc(r.statementDate),
                    (r) => OrderingTerm.desc(r.id),
                  ]))
                .get();
        if (newestFirst.isEmpty) {
          throw NotFoundException(DbProblem.neverReconciled);
        }
        final statements = <Statement>[];
        var ids = <int>[];
        for (final r in newestFirst) {
          statements.insert(0, (
            id: r.id,
            date: r.statementDate,
            balance: r.statementBalanceMinor,
          ));
          ids =
              await (selectOnly(entries)
                    ..addColumns([entries.id])
                    ..where(entries.reconciliationId.equals(r.id)))
                  .map((row) => row.read(entries.id)!)
                  .get();
          if (ids.isNotEmpty) break;
        }
        final record = ReconcileRecord(
          accountId: accountId,
          statements: statements,
          entryIds: ids,
        );
        await unreconcile(record);
        return record;
      });

  /// Takes back [accountId]'s reconciles, newest first as [unreconcileLast]
  /// does, until entry [entryId] is no longer locked, so its amount can
  /// change (owner, 2026-10-23: "Change the amount…"). Returns them newest
  /// first; undo [relock]s them oldest first.
  Future<List<ReconcileRecord>> unreconcileThrough(
    int accountId,
    int entryId,
  ) => transaction(() async {
    final done = <ReconcileRecord>[];
    while (true) {
      final e = await (select(
        entries,
      )..where((x) => x.id.equals(entryId))).getSingle();
      if (e.cleared != Cleared.reconciled) return done;
      done.add(await unreconcileLast(accountId));
    }
  });

  /// Undo for [reconcile]: the entries go back to cleared, and an adjustment
  /// it posted is removed.
  Future<void> unreconcile(ReconcileRecord record) => transaction(() async {
    await (update(entries)..where((e) => e.id.isIn(record.entryIds))).write(
      const EntriesCompanion(
        cleared: Value(Cleared.cleared),
        reconciliationId: Value(null),
      ),
    );
    await (delete(
      reconciliations,
    )..where((r) => r.id.isIn(record.statements.map((s) => s.id)))).go();
    if (record.adjustmentTxnId case final id?) {
      await softDeleteMany([id]);
    }
  });

  /// Redo for [reconcile], and undo for [unreconcileLast]: the same
  /// statements, and the same rows locked again.
  Future<void> relock(ReconcileRecord record) => transaction(() async {
    if (record.adjustmentTxnId case final id?) await restoreMany([id]);
    for (final s in record.statements) {
      await into(reconciliations).insert(
        ReconciliationsCompanion.insert(
          id: Value(s.id),
          accountId: record.accountId,
          statementDate: s.date,
          statementBalanceMinor: s.balance,
          createdAt: _now,
        ),
      );
    }
    await _lock(record);
  });

  Future<void> _lock(ReconcileRecord record) =>
      (update(entries)..where((e) => e.id.isIn(record.entryIds))).write(
        EntriesCompanion(
          cleared: const Value(Cleared.reconciled),
          reconciliationId: Value(record.statements.first.id),
        ),
      );

  /// Ties reconciled entries without a reconcile to the first statement on
  /// or after their date. For data written before entries remembered it.
  Future<void> linkReconciledEntries() => customStatement(
    'UPDATE entries SET reconciliation_id = ('
    'SELECT r.id FROM reconciliations r, transactions t '
    'WHERE t.id = entries.transaction_id AND r.account_id = entries.account_id '
    'AND r.statement_date >= t.date '
    'ORDER BY r.statement_date, r.id LIMIT 1) '
    'WHERE cleared = ${Cleared.reconciled.index} AND reconciliation_id IS NULL',
  );

  /// Only asset and liability entries are reconciled, and each by a
  /// statement. Data from before v3 (the demo seed included) also marked
  /// category and opening-balance sides, and some account sides with no
  /// statement; those locks could never be taken back, so they go back to
  /// cleared.
  Future<void> repairReconciledEntries() async {
    final rec = Cleared.reconciled.index, clr = Cleared.cleared.index;
    await customStatement(
      'UPDATE entries SET cleared = $clr, reconciliation_id = NULL '
      'WHERE cleared = $rec AND account_id NOT IN '
      "(SELECT id FROM accounts WHERE type IN ('asset', 'liability'))",
    );
    await customStatement(
      'UPDATE entries SET cleared = $clr '
      'WHERE cleared = $rec AND reconciliation_id IS NULL',
    );
  }

  // ---------- counting cash (#119) ----------

  /// Counts [accountId], a cash account: [counted] was in it on [date]. As
  /// a reconcile's difference on a bank account (owner, 2026-11-18: "Just
  /// treat it the same way we treat the other accounts"), the difference
  /// from what the rows hold through that day is one ordinary row, against
  /// [categoryId] (Not categorized unless the person picked one), which
  /// keeps [counted] ([Transactions.countedMinor]) and is never changed by
  /// the app afterwards.
  ///
  /// An account with no opening balance that holds more than its rows say
  /// gets the difference as its opening balance instead (owner, 2026-11-18:
  /// "this should be opening balance"), dated at its first row, or the
  /// count's day when it has none; the count's own row is then ₮0. Returns
  /// the count's id, the difference, and the opening balance's id if one was
  /// made.
  Future<({int id, int difference, int? openingId})> postCount({
    required int accountId,
    required DateTime date,
    required int counted,
    required int categoryId,
    SharedKey? shared,
    String how = MadeHow.typed,
    String? on,
  }) => transaction(() async {
    await _assertLive(accountId);
    await _assertLive(categoryId);
    final day = dateOnly(date);
    final diff = counted - await heldThrough(accountId, day);
    int? openingId;
    if (diff > 0 && await _openingOf(accountId) == null) {
      final first = await customSelect(
        'SELECT MIN(t.date) AS first FROM entries e '
        'JOIN transactions t ON t.id = e.transaction_id '
        'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 0',
        variables: [Variable.withInt(accountId)],
        readsFrom: {entries, transactions},
      ).getSingle();
      final firstDay = first.read<String?>('first');
      final opensOn = firstDay == null || parseDateKey(firstDay).isAfter(day)
          ? day
          : parseDateKey(firstDay);
      openingId = await postOpeningBalance(
        accountId: accountId,
        date: opensOn,
        balance: diff,
        shared: shared == null
            ? null
            : SharedKey('${shared.kind}-opening', shared.key),
      );
    }
    final rest = openingId == null ? diff : 0;
    final id = await postTransaction(
      date: day,
      shared: shared,
      how: how,
      on: on,
      lines: [
        (accountId: accountId, amount: rest, cleared: Cleared.uncleared),
        (accountId: categoryId, amount: -rest, cleared: Cleared.uncleared),
      ],
    );
    await (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(countedMinor: Value(counted)),
    );
    return (id: id, difference: diff, openingId: openingId);
  });

  /// Whether [accountId] has an opening balance: with none, a count that
  /// finds more than the rows makes one ([postCount]).
  Future<bool> hasOpeningBalance(int accountId) async =>
      await _openingOf(accountId) != null;

  /// What [accountId]'s rows hold through [date], that day included.
  Future<int> heldThrough(int accountId, DateTime date) async {
    final row = await customSelect(
      'SELECT COALESCE(SUM(e.amount_minor), 0) AS held FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      'AND t.date <= ?',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(dateKey(date)),
      ],
      readsFrom: {entries, transactions},
    ).getSingle();
    return row.read<int>('held');
  }

  // ---------- phones (ADR 0005) ----------

  /// Takes in what the phones have written to the folder: each entry not
  /// yet in the ledger becomes an uncleared row, and a category a phone
  /// made is made here unless one is already called that, whatever its
  /// capitals. Money in is a refund to its category, or income when the
  /// phone filed it under [phoneIncomeId]. An entry whose category names
  /// another account in the same currency is a transfer to it (cash from
  /// an ATM, a card paid); an account archived since the phone last looked
  /// comes back, as an archived category does. What was taken is remembered
  /// under [phoneTakenKey], in the same transaction, so nothing comes in
  /// twice; the phones read it from the ledger and drop what is in. Null
  /// when there was nothing new.
  ///
  /// An entry is never forgotten once taken: a second or older copy of a
  /// phone's file (Drive keeps two files of one name, and conflict copies)
  /// would bring it in again. An entry whose account or category has been
  /// deleted here is left with the phone.
  ///
  /// A category made there, and Not categorized, are found in or made in
  /// [budget] (null: the first), the one the phone had open (#675).
  Future<PhoneTake?> takePhoneEntries(
    List<PhoneInbox> inboxes, {
    required DateTime today,
    int? budget,
  }) => transaction(() async {
    final row = await (select(
      preferences,
    )..where((p) => p.key.equals(phoneTakenKey))).getSingleOrNull();
    final taken = PhoneTaken.decode(row?.value);
    final live = await (select(
      accounts,
    )..where((a) => a.deletedAt.isNull())).get();
    final spending = {
      for (final a in live)
        if (a.type == AccountType.expense) a.id,
    };
    final paidFrom = {
      for (final a in live)
        if (_reconcilable.contains(a.type)) a.id,
    };
    final byName = {
      for (final a in live)
        if (a.type == AccountType.expense && a.budgetId == budget)
          nameKey(a.name): a.id,
    };
    final currencyOf = {for (final a in live) a.id: a.currency};
    final cash = {
      for (final a in live)
        if (a.type == AccountType.asset &&
            a.archivedAt == null &&
            a.sidebarGroup == LedgerGroups.cash)
          a.id,
    };
    final counts = <PhoneCountTaken>[];
    final archived = {
      for (final a in live)
        if (a.archivedAt != null) a.id,
    };
    final pays = {
      for (final p in await (select(
        paySchedules,
      )..where((p) => p.deletedAt.isNull())).get())
        p.id,
    };
    final plans = <int, ({CategoryPlan plan, PlanChange change})>{};
    final added = <int>[], made = <int>[], unarchived = <int>[];
    final paychecks = <PayTaken>[];
    final remembered = <Remembered>[];
    final madeNames = <String>[];
    final leftOut = <PhonePlanLeftOut>[];
    final loans = <({int loan, int category, String? was})>[];
    final ranked = <({int category, String? was, String? now})>[];
    final nameOf = {for (final a in live) a.id: a.name};
    final work = <_PhoneWork>[];
    final takenNow = <String, Set<String>>{};
    for (final inbox in inboxes) {
      final was = taken[inbox.device] ?? const PhoneTaken();
      final categories = {...was.categories};
      // The ledger's category for one a phone made: the one already called
      // that, whatever its capitals, or a new one.
      Future<int> categoryFor(PhoneCategory c) async {
        final name = nameKey(c.name);
        var id = byName[name];
        if (id == null && isIncomeName(c.name)) {
          // Income's name is the app's own, as it is in the entry row: an
          // older phone that made one gets the ledger's Income, not a
          // second, spending one.
          id = await incomeCategory();
          spending.add(id);
        } else if (id == null) {
          id = await createCategory(
            c.name,
            currency: c.currency,
            budget: budget,
          );
          made.add(id);
          madeNames.add(c.name.trim());
          spending.add(id);
          byName[name] = id;
          final took = await _phoneCategorySettings(
            id,
            c,
            today: today,
            accounts: {
              for (final a in live)
                if (paidFrom.contains(a.id) && a.currency == c.currency.code)
                  a.id,
            },
            pays: pays,
            plans: plans,
          );
          // The bill that pays a card or loan (#475): its payments come out
          // of this one, as its Edit's Payments come out of says. Only a
          // card or loan still there, in the same currency.
          if (c.paysLoan case final loan?
              when live.any(
                (a) =>
                    a.id == loan &&
                    a.type == AccountType.liability &&
                    a.currency == c.currency.code,
              )) {
            final key = '${BudgetKeys.loanPrefix}$loan';
            loans.add((loan: loan, category: id, was: await preference(key)));
            await setLoanCategory(loan, '$id');
          }
          if (!took) {
            leftOut.add((
              categoryId: id,
              name: c.name.trim(),
              plan: c.plan,
              currency: c.currency,
              fate: PhonePlanFate.payGone,
            ));
          }
        } else if (c.plan case final plan?) {
          final payGone =
              plan.payScheduleId != null && !pays.contains(plan.payScheduleId);
          if (!plans.containsKey(id) &&
              !payGone &&
              currencyOf[id] == c.currency.code &&
              await (select(categoryPlans)
                        ..where((p) => p.categoryId.equals(id!)))
                      .getSingleOrNull() ==
                  null) {
            // Already a category here (made on the computer meanwhile, or
            // archived where the phone can't see it) with no plan of its
            // own: the phone's bill is the one it has, and an archived one
            // comes back with it. One with a plan keeps the computer's,
            // and its own Paid from either way.
            if (archived.remove(id)) {
              await setArchived(id, false);
              unarchived.add(id);
              final key = BudgetKeys.importance(id);
              final was = await preference(key), now = c.importance.stored;
              if (was != now) {
                await setPreference(key, now);
                ranked.add((category: id, was: was, now: now));
              }
            }
            await _phoneCategorySettings(
              id,
              c,
              today: today,
              accounts: {
                for (final a in live)
                  if (paidFrom.contains(a.id) && a.currency == c.currency.code)
                    a.id,
              },
              pays: pays,
              plans: plans,
              isNew: false,
            );
          } else if (!leftOut.any((l) => l.categoryId == id)) {
            // Its pay is gone (and an archived one stays archived: nothing
            // comes with it), or it has a plan of its own, from this
            // computer or another phone's take just now: said once.
            leftOut.add((
              categoryId: id,
              name: nameOf[id] ?? c.name.trim(),
              plan: plan,
              currency: c.currency,
              fate: payGone ? PhonePlanFate.payGone : PhonePlanFate.kept,
            ));
          }
        }
        categories[c.id] = '$id';
        return id;
      }

      final theirs = {for (final c in inbox.categories) c.id: c};
      final seen = {...was.seen};
      for (final c in inbox.categories) {
        final print = phoneCategoryPrint(c);
        if (!categories.containsKey(c.id)) {
          await categoryFor(c);
        } else if (seen[c.id] != null &&
            seen[c.id] != print &&
            spending.contains(int.tryParse(categories[c.id]!))) {
          final id = int.parse(categories[c.id]!);
          // Changed on the phone after it came in, before the phone heard:
          // the ledger's stays, and the popup says what the phone has now.
          leftOut.add((
            categoryId: id,
            name: nameOf[id] ?? c.name.trim(),
            plan: c.plan,
            currency: c.currency,
            fate: PhonePlanFate.changedAfter,
          ));
        }
        seen[c.id] = print;
      }
      // One set for every copy of a phone's file in the folder: an entry
      // in two copies is taken once, whichever comes first below.
      final entries = takenNow.putIfAbsent(
        inbox.device,
        () => {...was.entries},
      );
      // The ledger's category for one a phone names: its own id, one it
      // made (taken in now if need be), or Income by the word. Null when
      // it's gone from the ledger.
      Future<int?> lineCategory(String id, int amount) async {
        // A pay's share of a split (only from a phone that offered it) is
        // plain Income: only a whole paycheck stands in for its payday.
        if (id == phoneIncomeId || phonePayOf(id) != null) {
          return amount > 0 ? incomeCategory() : null;
        }
        var category = int.tryParse(categories[id] ?? id);
        if (!spending.contains(category) && theirs[id] != null) {
          category = await categoryFor(theirs[id]!);
        }
        return spending.contains(category) ? category : null;
      }

      // Not categorized, found or made once (undo takes a made one away).
      int? uncategorized;
      Future<int> notCategorized() async {
        if (uncategorized != null) return uncategorized!;
        final existing = live
            .where(
              (a) =>
                  a.type == AccountType.expense &&
                  uncategorizedNames.contains(a.name) &&
                  a.budgetId == budget &&
                  a.archivedAt == null,
            )
            .firstOrNull;
        if (existing != null) return uncategorized = existing.id;
        final id = await createCategory(
          uncategorizedNames.first,
          budget: budget,
        );
        made.add(id);
        madeNames.add(uncategorizedNames.first);
        spending.add(id);
        return uncategorized = id;
      }

      // The row a corrected entry is in the place of (#298) goes in the
      // step that brings the entry in. It is gone already unless the app
      // closed halfway. Only in the phone's own ledger, and only a row that
      // phone made: a computer is told of it by the phone's changes.
      Future<void> letGoOfReplaced(PhoneEntry e) async {
        final old = e.replaces;
        if (old == null || inbox.device != thisComputer) return;
        final id =
            phoneRowOf(old) ?? sharedRowId('phone', '${inbox.device}|$old');
        final row =
            await (select(transactions)..where(
                  (t) =>
                      t.id.equals(id) &
                      t.madeHow.equals(MadeHow.phone) &
                      t.madeOn.equals(inbox.device) &
                      t.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (row == null) return;
        await letGoOfPay([id], today);
        await undoPhoneTake(PhoneTake([id], const []));
      }

      Future<void> takeEntry(PhoneEntry e) async {
        if (entries.contains(e.id)) return;
        // One receipt over several categories: one split row, or nothing
        // while any of its categories or its account is gone.
        if (e.isSplit) {
          final account = int.tryParse(e.accountId);
          // What needs no lookup first, so a split left out makes nothing
          // (Income, a phone's category) on its way.
          if (!paidFrom.contains(account) ||
              e.amountMinor == 0 ||
              e.lines.any((l) => l.amountMinor == 0) ||
              e.lines.fold(0, (s, l) => s + l.amountMinor) != e.amountMinor) {
            return;
          }
          final parts = <SplitPart>[];
          for (final l in e.lines) {
            var c = await lineCategory(l.categoryId, l.amountMinor);
            // A category deleted on the computer while the entry waited:
            // its share comes in as Not categorized, so the account's
            // balance is right and the Not categorized tab asks about it
            // (owner, 2026-10-17).
            if (c == null && l.categoryId != phoneIncomeId) {
              c = await notCategorized();
            }
            if (c == null) break;
            parts.add((categoryId: c, amount: l.amountMinor));
          }
          // Checked here, not left to postSplit to refuse: a refusal would
          // stop every other phone's entries coming in with it.
          // Read now: a category the phone made was only just added.
          final now = {for (final a in await select(accounts).get()) a.id: a};
          final fits = parts.every(
            (p) =>
                now[p.categoryId]?.type == AccountType.income ||
                uncategorizedNames.contains(now[p.categoryId]?.name) ||
                now[p.categoryId]?.currency == now[account]?.currency,
          );
          if (parts.length != e.lines.length ||
              !paidFrom.contains(account) ||
              !fits ||
              parts.fold(0, (s, p) => s + p.amount) != e.amountMinor) {
            return;
          }
          for (final p in parts) {
            if (archived.remove(p.categoryId)) {
              await setArchived(p.categoryId, false);
              unarchived.add(p.categoryId);
            }
          }
          await letGoOfReplaced(e);
          added.add(
            await postSplit(
              accountId: account!,
              date: e.date,
              today: e.date.isAfter(today) ? e.date : today,
              payee: e.payee,
              memo: e.memo,
              time: e.time,
              splits: parts,
              shared: SharedKey('phone', '${inbox.device}|${e.id}'),
              how: MadeHow.phone,
              on: inbox.device,
            ),
          );
          entries.add(e.id);
          return;
        }
        var category = int.tryParse(categories[e.categoryId] ?? e.categoryId);
        // One made for an earlier take and deleted since (its undo) is made
        // again only when a later entry needs it, so the undo stays undone.
        if (!spending.contains(category) && theirs[e.categoryId] != null) {
          category = await categoryFor(theirs[e.categoryId]!);
        }
        final account = int.tryParse(e.accountId);
        // A paycheck of one pay (#187): that pay's, in the account it goes
        // into. One stopped meanwhile, or moved to another account, comes
        // in as Income: the money still came.
        final payId = phonePayOf(e.categoryId);
        final pay = payId == null || e.amountMinor <= 0
            ? null
            : await _livePaySchedule(payId);
        final asPay = pay != null && pay.accountId == account;
        // Money in under Income, which the phone names by a word: this
        // ledger may not have made its Income yet.
        final toIncome =
            (e.categoryId == phoneIncomeId || payId != null) &&
            e.amountMinor > 0;
        // Money moved between two of the ledger's own accounts: the
        // "category" names the one it went to. Between two currencies it
        // would need both amounts, which the phone doesn't ask.
        final transfer =
            !toIncome &&
            e.amountMinor < 0 &&
            paidFrom.contains(category) &&
            category != account &&
            currencyOf[category] == currencyOf[account];
        // Only spending, a refund, income or a transfer, in a real account:
        // anything else in the file (a deleted category or account) stays
        // out.
        if (!(toIncome || transfer || spending.contains(category)) ||
            !paidFrom.contains(account)) {
          return;
        }
        if (toIncome) {
          category = asPay ? pay.categoryId : await incomeCategory();
        }
        // The phone can't see an archived category: spending filed in one
        // would be out of sight on the Budget page, so it comes back.
        if (archived.remove(category)) {
          await setArchived(category!, false);
          unarchived.add(category);
        }
        await letGoOfReplaced(e);
        added.add(
          await postSimple(
            accountId: account!,
            date: e.date,
            // Something bought, never something scheduled: a phone whose
            // clock is ahead of this computer's still records spending.
            today: e.date.isAfter(today) ? e.date : today,
            payee: e.payee,
            memo: e.memo,
            time: e.time,
            counterAccountId: category!,
            amount: e.amountMinor,
            // The same row on every computer that takes this entry in.
            shared: SharedKey('phone', '${inbox.device}|${e.id}'),
            how: MadeHow.phone,
            on: inbox.device,
          ),
        );
        // The box under the category was ticked (#403): spending only, a
        // payee's category, never a paycheck or a transfer.
        if (e.remember &&
            !toIncome &&
            !transfer &&
            e.payee.trim().isNotEmpty &&
            spending.contains(category)) {
          remembered.add(
            await rememberPayee(
              accountId: account,
              payee: e.payee,
              categoryId: category,
            ),
          );
        }
        if (asPay) {
          // In the payday's place, as a pay picked from a row's dropdown.
          final after = {
            if (e.payday case final day?)
              incomePaydayKey(added.last): dateKey(day),
          };
          final before = await sayPreferences(after);
          final took = await _takePayday(
            added.last,
            account,
            pay,
            today,
            payday: e.payday,
          );
          paychecks.add(
            PayTaken(
              transactionId: added.last,
              accountId: account,
              scheduleId: pay.id,
              payBefore: took.payBefore,
              categoryId: pay.categoryId,
              categoryBefore: const {},
              removed: took.removed,
              created: took.created,
              saidBefore: before,
              saidAfter: after,
            ),
          );
        } else if (toIncome) {
          // Extra money, with where it came from; or not asked on the phone
          // (one from before it asked), so asked on its row here.
          final paid =
              await (select(paySchedules)..where(
                    (p) => p.accountId.equals(account) & p.deletedAt.isNull(),
                  ))
                  .get();
          await _setPreferences({
            if (e.extra case final from?)
              incomeExtraKey(added.last): from
            else if (paid.isNotEmpty)
              incomeAskKey(added.last): incomeNoPay,
          });
        }
        entries.add(e.id);
      }

      // A count of cash (#119): the difference from what the rows hold
      // through its day, saved once as the computer's own Count saves it,
      // against the category picked there (or Not categorized: a category
      // gone since, or in another currency, too).
      Future<void> takeCount(PhoneCount c) async {
        if (entries.contains(c.id)) return;
        final account = int.tryParse(c.accountId);
        if (!cash.contains(account) || c.countedMinor < 0) return;
        int? category;
        if (c.categoryId == phoneIncomeId) {
          category = await incomeCategory();
        } else if (c.categoryId case final id?) {
          category = await lineCategory(id, -1);
          final now = await (select(
            accounts,
          )..where((a) => a.id.equals(category ?? -1))).getSingleOrNull();
          if (now == null || now.currency != currencyOf[account]) {
            category = null;
          }
        }
        category ??= await notCategorized();
        if (archived.remove(category)) {
          await setArchived(category, false);
          unarchived.add(category);
        }
        final saved = await postCount(
          accountId: account!,
          date: c.date.isAfter(today) ? today : c.date,
          counted: c.countedMinor,
          categoryId: category,
          shared: SharedKey('phone', '${inbox.device}|${c.id}'),
          how: MadeHow.phone,
          on: inbox.device,
        );
        added.add(saved.id);
        if (saved.openingId case final o?) added.add(o);
        counts.add((
          accountId: account,
          difference: saved.difference,
          categoryId: category,
          opening: saved.openingId != null,
        ));
        entries.add(c.id);
      }

      for (final (i, e) in inbox.entries.indexed) {
        work.add((
          madeAt: e.madeAt,
          date: e.date,
          order: (inboxes.indexOf(inbox), i),
          count: false,
          run: () => takeEntry(e),
        ));
      }
      for (final (i, c) in inbox.counts.indexed) {
        work.add((
          madeAt: c.madeAt,
          date: c.date,
          order: (inboxes.indexOf(inbox), inbox.entries.length + i),
          count: true,
          run: () => takeCount(c),
        ));
      }
      // The same set, filled as the entries are taken below.
      taken[inbox.device] = PhoneTaken(
        entries: entries,
        categories: categories,
        seen: seen,
      );
    }
    // Every phone's entries and counts in one order (#119): before each
    // count, whatever was typed before it, or is dated before its day,
    // from any phone; then the count; the rest after the last. So lunch
    // typed on one phone after a count on another isn't in what the count
    // found missing, nor a forgotten purchase from the day before counted
    // as missing money as well.
    int byMade(_PhoneWork a, _PhoneWork b) {
      final at = a.madeAt.compareTo(b.madeAt);
      if (at != 0) return at;
      final phone = a.order.$1.compareTo(b.order.$1);
      return phone != 0 ? phone : a.order.$2.compareTo(b.order.$2);
    }

    final waiting = [
      for (final w in work)
        if (!w.count) w,
    ]..sort(byMade);
    final counted = [
      for (final w in work)
        if (w.count) w,
    ]..sort(byMade);
    for (final c in counted) {
      final day = dateOnly(c.date);
      for (final e in [...waiting]) {
        if (e.madeAt.isAfter(c.madeAt) && !dateOnly(e.date).isBefore(day)) {
          continue;
        }
        waiting.remove(e);
        await e.run();
      }
      await c.run();
    }
    for (final e in waiting) {
      await e.run();
    }
    final after = PhoneTaken.encode(taken);
    if (after != row?.value) await setPreference(phoneTakenKey, after);
    return added.isEmpty && made.isEmpty && plans.isEmpty && leftOut.isEmpty
        ? null
        : PhoneTake(
            added,
            made,
            unarchived,
            madeNames,
            plans,
            leftOut,
            paychecks,
            counts,
            remembered,
            loans,
            ranked,
          );
  });

  /// What a phone's New category page set for the category [id] just
  /// made for [c]: the account it's paid from (only when [isNew]: one the
  /// computer had already keeps its own), and its plan. Only what still
  /// fits the ledger: an account or pay gone since the phone looked is
  /// left out, and a plan on a pay that's gone with it: false then.
  Future<bool> _phoneCategorySettings(
    int id,
    PhoneCategory c, {
    required DateTime today,
    required Set<int> accounts,
    required Set<int> pays,
    required Map<int, ({CategoryPlan plan, PlanChange change})> plans,
    bool isNew = true,
  }) async {
    if (isNew) {
      await setCategoryMoney(
        id,
        currency: c.currency,
        paidFrom:
            _phonePaidFrom(c, accounts) ?? await _firstPaidFrom(c.currency),
      );
    }
    if (isNew) {
      await setPreference(BudgetKeys.importance(id), c.importance.stored);
    }
    final p = c.plan;
    // What its type says that its plan can't (#429), for a category made
    // now: undoing the take deletes it, and redoing brings it back with
    // these.
    if (isNew && c.type == CategoryType.fund && p == null) {
      await setPreference(BudgetKeys.fund(id), 'yes');
    }
    if (isNew && c.type == CategoryType.goal && p?.kind == PlanKind.byDate) {
      await setPreference(ReadyKeys.goal(id), 'yes');
      // Made by Savings' Add a goal: left out of a month of expenses, as
      // the computer's Add a goal leaves it (a wedding would make the
      // safety net look too small); one from Budget stays in, as there.
      if (c.outOfMonth) await setPreference(ReadyKeys.leftOut(id), 'yes');
    }
    if (p == null) return true;
    if (p.payScheduleId != null && !pays.contains(p.payScheduleId)) {
      return false;
    }
    // One the computer had already keeps its own Paid from, and the bill
    // goes there with it; a new one takes the phone's.
    final paid = isNew ? p.paidFrom : null;
    final plan = CategoryPlan(
      categoryId: id,
      kind: p.kind,
      amount: p.amount,
      start: p.start,
      due: p.due,
      everyMonths: p.everyMonths,
      everyDays: p.everyDays,
      onDates: p.onDates,
      monthDays: p.monthDays,
      payScheduleId: p.payScheduleId,
      daysAfterPay: p.daysAfterPay,
      weekend: p.weekend,
      weekdays: p.weekdays,
      nth: p.nth,
      nthWeekday: p.nthWeekday,
      endDate: p.endDate,
      endCount: p.endCount,
      rollover: p.rollover,
      spentEach: p.spentEach,
      upTo: p.upTo,
      paidFrom: paid != null && accounts.contains(paid) ? paid : null,
    );
    plans[id] = (plan: plan, change: await changeCategoryPlan(id, plan, today));
    return true;
  }

  /// The account a phone said a category it made is paid from, among
  /// [accounts]: its own Paid from; or, from a phone before 0.62.0, its
  /// bill's, or the one account it left checked.
  int? _phonePaidFrom(PhoneCategory c, Set<int> accounts) {
    int? fits(String? id) => switch (int.tryParse(id ?? '')) {
      final n? when accounts.contains(n) => n,
      _ => null,
    };
    if (fits(c.paidFromId) case final n?) return n;
    if (c.plan?.paidFrom case final n? when accounts.contains(n)) return n;
    final used = accounts.where((a) => !c.off.contains('$a')).toList();
    return used.length == 1 ? used.single : null;
  }

  /// A new category's Paid from when nothing said one: the account pay
  /// goes into, in [currency], or that currency's first account (as the
  /// v23 upgrade, [fillPaidFrom]). Null with no account in it.
  Future<int?> _firstPaidFrom(Currency currency, {int? budget}) async {
    final here = [
      for (final r in await customSelect(
        'SELECT id FROM accounts '
        "WHERE type IN ('asset', 'liability') AND deleted_at IS NULL "
        'AND archived_at IS NULL AND currency = ? '
        "AND (role IS NULL OR role NOT IN ('mortgage', 'studentLoan')) "
        // Only an account in the category's own budget pays it (#675).
        'AND budget_id IS ? '
        'ORDER BY sort_order, id',
        variables: [Variable(currency.code), Variable(budget)],
        readsFrom: {accounts},
      ).get())
        r.read<int>('id'),
    ];
    final pays = await customSelect(
      'SELECT account_id FROM pay_schedules WHERE deleted_at IS NULL '
      'ORDER BY id',
      readsFrom: {paySchedules},
    ).get();
    for (final p in pays) {
      if (here.contains(p.read<int>('account_id'))) {
        return p.read<int>('account_id');
      }
    }
    return here.firstOrNull;
  }

  /// Undo for [takePhoneEntries]: its rows go, and the categories it made.
  /// They stay marked as taken, so the next look doesn't bring them back.
  Future<void> undoPhoneTake(PhoneTake t) => transaction(() async {
    // The rules first: one may name a category this take made.
    for (final r in t.remembered.reversed) {
      await forgetRemembered(r);
    }
    // The paydays the paychecks took the place of are expected again,
    // except one whose paycheck was reconciled meanwhile and stays.
    final kept = await _reconciledAmong(t.transactionIds);
    for (final p in t.paychecks.reversed) {
      if (!kept.contains(p.transactionId)) await _untakePayday(p);
    }
    await softDeleteMany(t.transactionIds);
    // Only while the card still pays the bill the take made: one tied
    // elsewhere since keeps that (code review).
    for (final l in t.loans.reversed) {
      final key = '${BudgetKeys.loanPrefix}${l.loan}';
      if (await preference(key) == '${l.category}') {
        await setLoanCategory(l.loan, l.was);
      }
    }
    for (final r in t.ranked) {
      await setPreference(BudgetKeys.importance(r.category), r.was);
    }
    // Its bills first: a category with one scheduled isn't empty.
    for (final MapEntry(key: c, value: p) in t.plans.entries) {
      await undoPlanChange(c, p.change);
    }
    for (final c in t.categoryIds) {
      await deleteEmptyAccount(c);
    }
    for (final c in t.unarchivedIds) {
      await setArchived(c, true);
    }
  });

  Future<void> redoPhoneTake(PhoneTake t) => transaction(() async {
    for (final c in t.categoryIds) {
      await undeleteAccount(DeletedAccount(c, const []));
    }
    for (final MapEntry(key: c, value: p) in t.plans.entries) {
      await redoPlanChange(c, p.plan, p.change);
    }
    for (final c in t.unarchivedIds) {
      await setArchived(c, false);
    }
    await restoreMany(t.transactionIds);
    for (final p in t.paychecks) {
      await _retakePayday(p);
    }
    for (final r in t.remembered) {
      await redoRemembered(r);
    }
    for (final l in t.loans) {
      await setLoanCategory(l.loan, '${l.category}');
    }
    for (final r in t.ranked) {
      await setPreference(BudgetKeys.importance(r.category), r.now);
    }
  });

  /// Undoes [rememberPayee]: the line as it was, or none; a shared line
  /// gets this account back.
  Future<void> forgetRemembered(Remembered r) async {
    if (r.was case final was?) {
      await putPayeeRule(was);
    } else {
      await removePayeeRule(r.now.id);
    }
    if (r.left case final left?) await putPayeeRule(left.was);
  }

  Future<void> redoRemembered(Remembered r) async {
    if (r.left case final left?) await putPayeeRule(left.now);
    await putPayeeRule(r.now);
  }

  // ---------- import (ADR 0002) ----------

  /// The preference a bank file's column mapping is kept under, per account.
  static String importMappingKey(int accountId) => 'import.mapping.$accountId';

  // ---------- payee rules ----------

  /// The setting an account's remembered payees were kept in before v19
  /// ([PayeeRule]); read by the upgrade, written by nothing now.
  static String payeeRulesKey(int accountId) => 'import.rules.$accountId';

  /// A payee's spellings as its row holds them. One written by a build
  /// before v27 has only [PayeeRuleRow.name] and [PayeeRuleRow.anywhere]:
  /// its one spelling. A v27 build writes those as a copy of the first
  /// spelling in the same write, so when they disagree with it an older
  /// build on another computer changed the payee afterwards, and its
  /// change is the first spelling (code review, 2026-11-18: it was dropped
  /// without a word).
  List<PayeeSpelling> _spellingsOf(PayeeRuleRow r) {
    final old = PayeeSpelling(
      r.anywhere ? PayeeMatch.contains : PayeeMatch.starts,
      r.name,
    );
    final written = PayeeSpelling.decode(r.spellings);
    if (written.isEmpty) return [old];
    final first = written.first;
    final same =
        first.words == old.words &&
        (first.how == PayeeMatch.contains) == r.anywhere;
    return same ? written : [old, ...written.skip(1)];
  }

  PayeeRuleInfo _ruleInfo(
    PayeeRuleRow r,
    Iterable<PayeeRuleAccountRow> links,
  ) => PayeeRuleInfo(
    id: r.id,
    spellings: _spellingsOf(r),
    shownAs: r.shownAs,
    categoryId: r.categoryId,
    payId: r.payScheduleId,
    accountIds: {
      for (final l in links)
        if (l.ruleId == r.id) l.accountId,
    },
    createdAt: r.createdAt,
    deleted: r.deletedAt != null,
    deletedAt: r.deletedAt,
  );

  /// Every remembered payee; the deleted ones too when asked.
  Future<List<PayeeRuleInfo>> allPayeeRules({bool deletedToo = false}) async {
    final rows =
        await (deletedToo
                ? select(payeeRules)
                : (select(payeeRules)..where((r) => r.deletedAt.isNull())))
            .get();
    final links = await select(payeeRuleAccounts).get();
    return [for (final r in rows) _ruleInfo(r, links)];
  }

  /// One remembered payee by id, deleted or not; null when there is none.
  Future<PayeeRuleInfo?> payeeRule(int id) async {
    final row = await (select(
      payeeRules,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return _ruleInfo(row, await select(payeeRuleAccounts).get());
  }

  /// Writes [r] whole: one changed or deleted on the Payees page, and what
  /// undo and redo put back. A rule not there yet is made with [r]'s id.
  Future<void> putPayeeRule(PayeeRuleInfo r) => transaction(() async {
    final was = await (select(
      payeeRules,
    )..where((x) => x.id.equals(r.id))).getSingleOrNull();
    await into(payeeRules).insertOnConflictUpdate(
      PayeeRulesCompanion.insert(
        id: Value(r.id),
        // A copy of the first spelling, where a build before v27 kept its
        // only one.
        words: r.words,
        name: r.name,
        anywhere: Value(r.anywhere),
        spellings: Value(PayeeSpelling.encode(r.spellings)),
        shownAs: Value(r.shownAs.trim()),
        categoryId: r.categoryId,
        payScheduleId: Value(r.payId),
        createdAt: r.createdAt,
        // Deleted keeps the time it was.
        deletedAt: Value(r.deleted ? (was?.deletedAt ?? _now) : null),
      ),
    );
    await (delete(payeeRuleAccounts)..where((l) => l.ruleId.equals(r.id))).go();
    for (final a in r.accountIds) {
      await into(
        payeeRuleAccounts,
      ).insert(PayeeRuleAccountsCompanion.insert(ruleId: r.id, accountId: a));
    }
  });

  /// A payee remembered now, with its own id and time: one spelling,
  /// [name], looked for anywhere or at the start as [anywhere] says, or
  /// every one of [spellings] when they are given.
  Future<PayeeRuleInfo> addPayeeRule({
    String name = '',
    bool anywhere = false,
    List<PayeeSpelling>? spellings,
    String shownAs = '',
    required int categoryId,
    int? payId,
    required Set<int> accountIds,
    int? id,
  }) async {
    final r = PayeeRuleInfo(
      id: id ?? newRowId(),
      spellings:
          spellings ??
          [
            PayeeSpelling(
              anywhere ? PayeeMatch.contains : PayeeMatch.starts,
              name.trim(),
            ),
          ],
      shownAs: shownAs.trim(),
      categoryId: categoryId,
      payId: payId,
      accountIds: accountIds,
      createdAt: _now,
    );
    await putPayeeRule(r);
    return r;
  }

  /// Remembers [categoryId] (and [payId]) for [payee] on [accountId], as the
  /// popup's offer and the box under a row do. A line going by these words
  /// on this account alone is changed (the one an import would follow, if
  /// two computers each made one). One shared with other accounts isn't:
  /// this account is taken off it and gets its own line, since the choice
  /// was made here (code review, 2026-10-26). One looking anywhere stays,
  /// and the new line, made later, wins for this payee. A line made here
  /// has the same id on every computer, so two of them make one.
  ///
  /// A row that shows a payee's name means that payee: its category is
  /// changed (its own copy for this account, when it holds on others too),
  /// with every spelling it has, so the next row from the bank follows
  /// (budget review, 2026-11-18: a second line for the name alone left the
  /// bank's rows where they were).
  Future<Remembered> rememberPayee({
    required int accountId,
    required String payee,
    required int categoryId,
    int? payId,
  }) => transaction(() async {
    final words = payeeWords(payee);
    final all = await allPayeeRules();
    int latestFirst(PayeeRuleInfo a, PayeeRuleInfo b) =>
        a.createdAt != b.createdAt
        ? b.createdAt.compareTo(a.createdAt)
        : b.id.compareTo(a.id);
    final named =
        (all
                .where(
                  (x) =>
                      words.isNotEmpty &&
                      payeeWords(x.shownAs) == words &&
                      x.accountIds.contains(accountId),
                )
                .toList()
              ..sort(latestFirst))
            .firstOrNull;
    if (named != null && named.accountIds.length == 1) {
      final now = named.copyWith(categoryId: categoryId, payId: () => payId);
      await putPayeeRule(now);
      return (was: named, now: now, left: null);
    }
    if (named != null) {
      final left = (
        was: named,
        now: named.copyWith(
          accountIds: {...named.accountIds}..remove(accountId),
        ),
      );
      await putPayeeRule(left.now);
      final now = await addPayeeRule(
        spellings: named.spellings,
        shownAs: named.shownAs,
        categoryId: categoryId,
        payId: payId,
        accountIds: {accountId},
      );
      return (was: null, now: now, left: left);
    }
    // A line that goes by these words, other than anywhere: the row is
    // that payee's. One with more spellings keeps them all (the person's
    // own work on the Payees page); a second line for one of its spellings
    // would only stop its Edit from saving (code review, 2026-11-18).
    PayeeSpelling? spelt(PayeeRuleInfo x) => x.spellings
        .where((s) => s.words == words && s.how != PayeeMatch.contains)
        .firstOrNull;
    final twins =
        all
            .where((x) => x.accountIds.contains(accountId) && spelt(x) != null)
            .toList()
          ..sort(latestFirst);
    final was = twins.firstOrNull;
    final many = was != null && was.spellings.length > 1;
    // Every payee has a name (owner, 2026-11-18): one remembered from a
    // row is called what the row calls it, the person's own words, unless
    // it has one already.
    final name = payee.trim();
    if (was != null && was.accountIds.length == 1) {
      final now = was.copyWith(
        shownAs: was.shownAs.trim().isEmpty ? name : null,
        categoryId: categoryId,
        payId: () => payId,
        spellings: many
            ? null
            : [PayeeSpelling(was.spellings.single.how, payee.trim())],
      );
      await putPayeeRule(now);
      return (was: was, now: now, left: null);
    }
    final shared = sharedRowId('payee-rule', '$accountId|$words');
    ({PayeeRuleInfo was, PayeeRuleInfo now})? left;
    if (was != null) {
      left = (
        was: was,
        now: was.copyWith(accountIds: {...was.accountIds}..remove(accountId)),
      );
      await putPayeeRule(left.now);
    }
    final now = many
        ? await addPayeeRule(
            spellings: was.spellings,
            shownAs: was.shownAs.trim().isEmpty ? name : was.shownAs,
            categoryId: categoryId,
            payId: payId,
            accountIds: {accountId},
          )
        : await addPayeeRule(
            name: payee,
            shownAs: name,
            anywhere: false,
            categoryId: categoryId,
            payId: payId,
            accountIds: {accountId},
            // Not the id of the line just taken off, if this computer made
            // that.
            id: left?.was.id == shared ? null : shared,
          );
    return (was: null, now: now, left: left);
  });

  /// Gives each of [transactionIds] the payee [name], as a bank row
  /// brought in after the payee was named would have it: the words it had
  /// as its payee are kept as what the bank wrote, and go to the front of
  /// its memo ([memoKeeping]). One that shows a name already (an earlier
  /// name of the payee) only changes its payee: it has both. One that has
  /// [name] already is left alone. Returns what each changed row had, for
  /// [restorePayees]. A reconciled row's payee and memo can be changed, as
  /// in its Edit.
  Future<Map<int, PayeeBefore>> renamePayeeMany({
    required Iterable<int> transactionIds,
    required String name,
  }) => transaction(() async {
    final to = name.trim();
    final previous = <int, PayeeBefore>{};
    if (to.isEmpty) return previous;
    int? toId;
    for (final id in transactionIds) {
      final t = await (select(
        transactions,
      )..where((x) => x.id.equals(id))).getSingleOrNull();
      if (t == null || t.deletedAt != null) continue;
      final had = t.payeeId == null
          ? null
          : (await (select(
              payees,
            )..where((x) => x.id.equals(t.payeeId!))).getSingleOrNull())?.name;
      if (payeeWords(had ?? '') == payeeWords(to)) continue;
      toId ??= await _payeeId(to);
      previous[id] = (
        payeeId: t.payeeId,
        memo: t.memo,
        bankPayee: t.bankPayee,
        nowId: toId,
      );
      final renamedBefore = t.bankPayee != null;
      await (update(transactions)..where((x) => x.id.equals(id))).write(
        TransactionsCompanion(
          payeeId: Value(toId),
          memo: Value(renamedBefore ? t.memo : memoKeeping(had, t.memo)),
          bankPayee: Value(
            renamedBefore || (had ?? '').trim().isEmpty
                ? t.bankPayee
                : had!.trim(),
          ),
          updatedAt: Value(_now),
        ),
      );
    }
    return previous;
  });

  /// Undo for [renamePayeeMany]: each row's payee, memo and bank's words
  /// as they were. A row whose payee was changed again since is left as
  /// it is now.
  Future<void> restorePayees(Map<int, PayeeBefore> previous) =>
      transaction(() async {
        for (final e in previous.entries) {
          final t = await (select(
            transactions,
          )..where((x) => x.id.equals(e.key))).getSingleOrNull();
          if (t == null || t.payeeId != e.value.nowId) continue;
          await (update(transactions)..where((x) => x.id.equals(e.key))).write(
            TransactionsCompanion(
              payeeId: Value(e.value.payeeId),
              memo: Value(e.value.memo),
              bankPayee: Value(e.value.bankPayee),
              updatedAt: Value(_now),
            ),
          );
        }
      });

  /// Takes a rule out altogether: the undo of adding it.
  Future<void> removePayeeRule(int id) => transaction(() async {
    await (delete(payeeRuleAccounts)..where((l) => l.ruleId.equals(id))).go();
    await (delete(payeeRules)..where((r) => r.id.equals(id))).go();
  });

  /// What each row of a bank file would do: be added, mark a row the user
  /// typed as cleared (the same amount within a few days, on an entry not
  /// imported before), be skipped as already in the ledger by its key, or
  /// start left out as a repeat of a row imported under another key.
  /// Deleted rows count as already in, so a row the user deleted stays
  /// deleted.
  Future<ImportPlan> planImport(
    int accountId,
    List<ImportRow> rows,
    List<String> keys,
  ) async {
    // Already in: a bank row a live row holds. One only a deleted row holds
    // comes in again (owner, 2026-11-25, #664: "I can't think of a
    // scenario where I wouldn't want a row from the import to come in"),
    // when that row was this account's and no reconcile or starting balance
    // covers its day ("if it's reconciled, don't import over those"):
    // matched to a typed row, or else the deleted row itself back, when it
    // is a plain one (one category, still there, the bank's amount). Any
    // other stays out, as before (code review).
    final known = <String>{};
    final gone = <String, ({DateTime date, bool plain})>{};
    final through = await _reconciledThrough(accountId);
    final start = await _openingOf(accountId);
    final amountOf = {
      for (var i = 0; i < keys.length; i++) keys[i]: rows[i].amount,
    };
    for (var i = 0; i < keys.length; i += 500) {
      final chunk = keys.sublist(i, (i + 500).clamp(0, keys.length));
      final found = await customSelect(
        'SELECT e.import_key AS k, e.account_id AS acc, e.amount_minor AS amt, '
        't.date AS d, t.deleted_at AS del, '
        '(SELECT COUNT(*) FROM entries x WHERE x.transaction_id = t.id) AS n, '
        '(SELECT a.type FROM entries x JOIN accounts a ON a.id = x.account_id '
        'WHERE x.transaction_id = t.id AND x.id != e.id LIMIT 1) AS otype, '
        '(SELECT a.deleted_at FROM entries x JOIN accounts a '
        'ON a.id = x.account_id WHERE x.transaction_id = t.id AND x.id != e.id '
        'LIMIT 1) AS odel '
        'FROM entries e JOIN transactions t ON t.id = e.transaction_id '
        'WHERE e.import_key IN (${chunk.map((_) => '?').join(',')})',
        variables: [for (final k in chunk) Variable.withString(k)],
        readsFrom: {entries, transactions, accounts},
      ).get();
      for (final r in found) {
        final k = r.read<String>('k');
        final date = parseDateKey(r.read<String>('d'));
        final covered =
            (through != null && !date.isAfter(through)) ||
            (start != null && !date.isAfter(start.asOf));
        if (r.read<int?>('del') == null ||
            r.read<int>('acc') != accountId ||
            covered) {
          known.add(k);
          continue;
        }
        final type = r.read<String?>('otype');
        gone[k] = (
          date: date,
          plain:
              r.read<int>('n') == 2 &&
              (type == AccountType.expense.name ||
                  type == AccountType.income.name) &&
              r.read<int?>('odel') == null &&
              r.read<int>('amt') == amountOf[k],
        );
      }
    }
    for (var i = 0; i < keys.length; i++) {
      final g = gone[keys[i]];
      if (g == null || known.contains(keys[i])) continue;
      if (through != null && !dateOnly(rows[i].date).isAfter(through)) {
        known.add(keys[i]);
      }
    }
    gone.removeWhere((k, _) => known.contains(k));
    // Planned to come in without a typed row to match, a deleted row that
    // can't simply come back stays out.
    List<ImportPlanRow> settled(List<ImportPlanRow> rows) => [
      for (final p in rows)
        p.fate == ImportFate.add && gone[p.key]?.plain == false
            ? p.withFate(ImportFate.already)
            : p,
    ];
    // Rows typed on this account near the file's dates, never a starting
    // balance or an adjustment (the other side is an equity account); a
    // move between currencies, whose sides pass through one, is (#926).
    // Reconciled ones match too, or they'd come in twice.
    var from = rows.isEmpty ? DateTime(1900) : dateOnly(rows.first.date);
    var to = from;
    for (final r in rows) {
      final d = dateOnly(r.date);
      if (d.isBefore(from)) from = d;
      if (d.isAfter(to)) to = d;
    }
    final typed = await customSelect(
      'SELECT e.id AS entry_id, e.amount_minor AS amount, e.cleared AS cleared, '
      't.id AS txn_id, t.date AS date, t.time AS time, t.memo AS memo, '
      'p.name AS payee, '
      '(SELECT COUNT(*) FROM entries x WHERE x.transaction_id = t.id) AS sides, '
      '(SELECT a.type FROM entries x JOIN accounts a ON a.id = x.account_id '
      'WHERE x.transaction_id = t.id AND x.id != e.id LIMIT 1) AS other_type, '
      '(SELECT x.account_id FROM entries x WHERE x.transaction_id = t.id '
      'AND x.id != e.id LIMIT 1) AS other_id '
      'FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'LEFT JOIN payees p ON p.id = t.payee_id '
      'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      'AND e.import_key IS NULL AND NOT EXISTS (SELECT 1 FROM entries o '
      'JOIN accounts a ON a.id = o.account_id WHERE o.transaction_id = t.id '
      "AND o.id != e.id AND a.type = 'equity' AND a.name != ?) "
      'AND t.date BETWEEN ? AND ?',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(currencyExchangeName),
        Variable.withString(
          dateKey(from.subtract(const Duration(days: matchDaysAfter))),
        ),
        Variable.withString(
          dateKey(to.add(const Duration(days: matchDaysBefore))),
        ),
      ],
      readsFrom: {entries, transactions, payees, accounts},
    ).get();
    // Bills waiting for Confirm on this account in the same days, money
    // out and not a payday: a bank row of exactly the amount pays one
    // (owner, 2026-11-21, #597). A typed row of the amount wins.
    final bills = await customSelect(
      'SELECT e.id AS entry_id, e.amount_minor AS amount, e.cleared AS cleared, '
      't.id AS txn_id, t.date AS date, t.memo AS memo, p.name AS payee, '
      't.plan_category_id AS plan, '
      // A category's bill has no payee: it is named by its category.
      '(SELECT a.name FROM entries x JOIN accounts a ON a.id = x.account_id '
      'WHERE x.transaction_id = t.id AND x.id != e.id LIMIT 1) AS other_name, '
      '(SELECT x.account_id FROM entries x '
      'WHERE x.transaction_id = t.id AND x.id != e.id LIMIT 1) AS other_id '
      'FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'LEFT JOIN payees p ON p.id = t.payee_id '
      // A category's bill only: one scheduled by hand keeps its question
      // under the row, and a row typed ahead or a scheduled transfer is
      // never taken for it (code review of #597).
      'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 1 '
      'AND t.plan_category_id IS NOT NULL '
      'AND t.pay_schedule_id IS NULL AND e.amount_minor < 0 '
      'AND e.import_key IS NULL AND t.date BETWEEN ? AND ? '
      // Its payment typed already, at another amount or on another day: it
      // isn't paid twice, and the typed row keeps Same purchase.
      'AND NOT EXISTS (SELECT 1 FROM transactions y '
      'JOIN entries ya ON ya.transaction_id = y.id AND ya.account_id = e.account_id '
      'JOIN entries yc ON yc.transaction_id = y.id '
      'AND yc.account_id = t.plan_category_id '
      'WHERE y.id != t.id AND y.deleted_at IS NULL AND y.scheduled = 0 '
      'AND ya.import_key IS NULL AND ya.amount_minor < 0 '
      "AND y.date BETWEEN date(t.date, '-$matchDaysAfter days') "
      "AND date(t.date, '+$matchDaysAfter days'))",
      variables: [
        Variable.withInt(accountId),
        Variable.withString(
          dateKey(from.subtract(const Duration(days: matchDaysAfter))),
        ),
        Variable.withString(
          dateKey(to.add(const Duration(days: matchDaysBefore))),
        ),
      ],
      readsFrom: {entries, transactions, payees},
    ).get();
    // What the person said a payee is goes first: a bank row remembered as
    // something else (an ATM withdrawal to Cash) never pays a bill
    // (budget review of #597).
    final billRules = bills.isEmpty
        ? const <PayeeRuleInfo>[]
        : [
            for (final r in await allPayeeRules())
              if (r.accountIds.contains(accountId)) r,
          ];
    // Rows imported before that no key in this file claims, counted by day
    // and amount: the bank's table and its OFX file key the same row two
    // ways, so one brought in from each would be in twice. Deleted ones
    // count only where a reconcile covers their day, as by key (#664). A
    // table key holds the bank's own day, which
    // a typed row it matched may not have taken.
    // The files give a day and no time, so two rows of one day and amount
    // are told apart by count (one imported row answers for one bank row)
    // and, where the names agree, by name.
    final mine = keys.toSet();
    final others = <(String, int), List<String>>{};
    final imported = await customSelect(
      // A row that shows a payee's name is compared by what the bank wrote.
      'SELECT e.import_key AS key, e.amount_minor AS amount, t.date AS date, '
      't.deleted_at AS gone, COALESCE(t.bank_payee, p.name) AS payee '
      'FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'LEFT JOIN payees p ON p.id = t.payee_id '
      'WHERE e.account_id = ? AND e.import_key IS NOT NULL '
      'AND t.date BETWEEN ? AND ?',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(
          dateKey(from.subtract(const Duration(days: matchDaysAfter))),
        ),
        Variable.withString(
          dateKey(to.add(const Duration(days: matchDaysAfter))),
        ),
      ],
      readsFrom: {entries, transactions, payees},
    ).get();
    for (final e in imported) {
      final key = e.read<String>('key');
      if (mine.contains(key)) continue;
      if (e.read<int?>('gone') != null &&
          (through == null ||
              parseDateKey(e.read<String>('date')).isAfter(through))) {
        continue;
      }
      final day =
          RegExp(r'^a\d+\|(\d{4}-\d{2}-\d{2})').firstMatch(key)?[1] ??
          e.read<String>('date');
      (others[(day, e.read<int>('amount'))] ??= []).add(
        (e.read<String?>('payee') ?? '').trim().toLowerCase(),
      );
    }
    // One bank cuts a name short in one file and not in the other.
    bool sameName(String a, String b) =>
        a.isNotEmpty && b.isNotEmpty && (a.startsWith(b) || b.startsWith(a));
    final repeats = <int>{};
    for (final byName in [true, false]) {
      for (var i = 0; i < rows.length; i++) {
        if (known.contains(keys[i]) || repeats.contains(i)) continue;
        final left = others[(dateKey(dateOnly(rows[i].date)), rows[i].amount)];
        if (left == null || left.isEmpty) continue;
        final name = rows[i].payee.trim().toLowerCase();
        final at = byName ? left.indexWhere((n) => sameName(n, name)) : 0;
        if (at < 0) continue;
        left.removeAt(at);
        repeats.add(i);
      }
    }
    final used = <int>{};
    // Every bank row with a typed row of its amount on its own day takes it
    // first, so an earlier row in the file can't take it from days away. The
    // names aren't compared (owner, 2026-12-26, #927: "the name is often
    // wrong. Day and amount is enough"). Of two such typed rows, the one
    // nearest in time where the bank gives one (#909); never a reason not
    // to match.
    final sameDay = <int, QueryRow>{};
    for (var i = 0; i < rows.length; i++) {
      if (known.contains(keys[i]) || repeats.contains(i)) continue;
      final day = dateKey(dateOnly(rows[i].date));
      final at = rows[i].time;
      QueryRow? nearest;
      int? nearestGap;
      for (final t in typed) {
        if (t.read<int>('amount') != rows[i].amount ||
            t.read<String>('date') != day ||
            used.contains(t.read<int>('entry_id'))) {
          continue;
        }
        final time = t.read<String?>('time');
        final gap = at == null || time == null
            ? null
            : (minutesOf(at) - minutesOf(time)).abs();
        if (nearest == null ||
            gap != null && (nearestGap == null || gap < nearestGap)) {
          nearest = t;
          nearestGap = gap;
        }
      }
      if (nearest != null) {
        used.add(nearest.read<int>('entry_id'));
        sameDay[i] = nearest;
      }
    }
    final plan = <ImportPlanRow>[];
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      if (known.contains(keys[i])) {
        plan.add(ImportPlanRow(row: r, key: keys[i], fate: ImportFate.already));
        continue;
      }
      final bankDay = dateOnly(r.date);
      if (repeats.contains(i)) {
        plan.add(
          ImportPlanRow(
            row: r,
            key: keys[i],
            fate: ImportFate.leftOut,
            repeat: true,
          ),
        );
        continue;
      }
      var best = sameDay[i];
      var bestGap = 1 << 30;
      for (final t in best == null ? typed : const <QueryRow>[]) {
        if (used.contains(t.read<int>('entry_id'))) continue;
        if (t.read<int>('amount') != r.amount) continue;
        // The bank posts on the day or a few days after; rarely before.
        final gap = bankDay
            .difference(parseDateKey(t.read<String>('date')))
            .inDays;
        if (gap < -matchDaysBefore || gap > matchDaysAfter) continue;
        if (gap.abs() < bestGap) {
          bestGap = gap.abs();
          best = t;
        }
      }
      if (best == null) {
        final said = PayeeRuleInfo.pick(
          billRules,
          accountId,
          r.payee,
          r.memo,
          amount: r.amount,
        )?.categoryId;
        // The oldest bill already due is paid first, so a bill left past
        // its date isn't skipped for the next one; failing that, the
        // nearest one a few days ahead.
        QueryRow? bill;
        int? billGap;
        for (final b in bills) {
          if (used.contains(b.read<int>('entry_id'))) continue;
          if (b.read<int>('amount') != r.amount) continue;
          if (said != null && b.read<int?>('other_id') != said) continue;
          final gap = bankDay
              .difference(parseDateKey(b.read<String>('date')))
              .inDays;
          if (gap < -matchDaysBefore || gap > matchDaysAfter) continue;
          final g = billGap;
          final better =
              g == null ||
              (gap >= 0 && (g < 0 || gap > g)) ||
              (gap < 0 && g < 0 && gap > g);
          if (better) {
            billGap = gap;
            bill = b;
          }
        }
        if (bill != null) {
          used.add(bill.read<int>('entry_id'));
          plan.add(
            ImportPlanRow(
              row: r,
              key: keys[i],
              fate: ImportFate.match,
              match: TypedMatch(
                transactionId: bill.read<int>('txn_id'),
                entryId: bill.read<int>('entry_id'),
                date: parseDateKey(bill.read<String>('date')),
                payee:
                    bill.read<String?>('payee') ??
                    bill.read<String?>('other_name') ??
                    '',
                cleared: Cleared.values[bill.read<int>('cleared')],
                hasMemo: (bill.read<String?>('memo') ?? '').trim().isNotEmpty,
                bill: true,
                planCategoryId: bill.read<int?>('plan'),
              ),
            ),
          );
          continue;
        }
        plan.add(ImportPlanRow(row: r, key: keys[i], fate: ImportFate.add));
        continue;
      }
      used.add(best.read<int>('entry_id'));
      final txnId = best.read<int>('txn_id');
      plan.add(
        ImportPlanRow(
          row: r,
          key: keys[i],
          fate: ImportFate.match,
          match: TypedMatch(
            transactionId: txnId,
            entryId: best.read<int>('entry_id'),
            date: parseDateKey(best.read<String>('date')),
            payee: best.read<String?>('payee') ?? '',
            cleared: Cleared.values[best.read<int>('cleared')],
            hasMemo: (best.read<String?>('memo') ?? '').trim().isNotEmpty,
            reconciledElsewhere: (await _reconciledAmong([txnId])).isNotEmpty,
          ),
        ),
      );
    }

    final opening = await _openingOf(accountId);
    // A reconciled opening balance can't move, so the new rows it already
    // counts are skipped: brought in, they'd count twice.
    if (opening != null && opening.locked) {
      for (var i = 0; i < plan.length; i++) {
        final p = plan[i];
        if (p.fate == ImportFate.add && opening.holds(p.row.date, p.row.time)) {
          plan[i] = ImportPlanRow(
            row: p.row,
            key: p.key,
            fate: ImportFate.leftOut,
            held: true,
          );
        }
      }
    }
    // Before anything is offered or counted from the rows that come in.
    final kept = settled(plan);
    plan
      ..clear()
      ..addAll(kept);
    final fresh = plan
        .where((p) => p.fate != ImportFate.already && !p.repeat && !p.held)
        .toList();
    if (fresh.isEmpty) return ImportPlan(rows: plan, opening: opening);
    var first = dateOnly(fresh.first.row.date);
    var last = first;
    for (final p in fresh) {
      final d = dateOnly(p.row.date);
      if (d.isBefore(first)) first = d;
      if (d.isAfter(last)) last = d;
    }
    bool within(DateTime d) => !d.isBefore(first) && !d.isAfter(last);
    final unmatched = [
      for (final t in typed)
        if (!used.contains(t.read<int>('entry_id')) &&
            Cleared.values[t.read<int>('cleared')] == Cleared.uncleared &&
            within(parseDateKey(t.read<String>('date'))))
          UnmatchedTyped(
            parseDateKey(t.read<String>('date')),
            t.read<String?>('payee') ?? '',
            t.read<int>('amount'),
            entryId: t.read<int>('entry_id'),
          ),
    ]..sort((a, b) => a.date.compareTo(b.date));
    // Maybe the same purchase at another amount: a new bank row and an
    // uncleared typed row of one category (never a transfer or exchange,
    // whose other side is another account's), near in date, the same name
    // or within a tenth of the amount. The same name first, then the
    // nearest amount, then the nearest day. Each typed row offered once.
    // The same name is also one payee the person keeps both spellings
    // under, or one name in Latin and Cyrillic ("Nomin", "НОМИН"; #488).
    final offered = <int>{};
    final nameRules = [
      for (final r in await allPayeeRules())
        if (!r.deleted && r.accountIds.contains(accountId)) r,
    ];
    for (var i = 0; i < plan.length; i++) {
      final p = plan[i];
      if (p.fate != ImportFate.add || p.repeat) continue;
      final bankDay = dateOnly(p.row.date);
      final name = p.row.payee.trim().toLowerCase();
      final bankPayee = PayeeRuleInfo.pick(
        nameRules,
        accountId,
        p.row.payee,
        p.row.memo,
        amount: p.row.amount,
      );
      QueryRow? best;
      (int, int, int)? bestRank;
      for (final t in typed) {
        final entry = t.read<int>('entry_id');
        final amount = t.read<int>('amount');
        if (used.contains(entry) ||
            offered.contains(entry) ||
            t.read<int>('sides') != 2 ||
            !const {
              'income',
              'expense',
            }.contains(t.read<String?>('other_type')) ||
            Cleared.values[t.read<int>('cleared')] != Cleared.uncleared ||
            amount == p.row.amount ||
            amount.sign != p.row.amount.sign) {
          continue;
        }
        final gap = bankDay
            .difference(parseDateKey(t.read<String>('date')))
            .inDays;
        if (gap < -matchDaysBefore || gap > matchDaysAfter) continue;
        final payee = (t.read<String?>('payee') ?? '').trim().toLowerCase();
        // One name only by its spelling in the other alphabet, or by a
        // payee both are written under: for between half and twice the
        // amount, as a recurring payment's match, and never when the bank
        // row's payee files it under another category than the typed
        // row's, so "Nomin" groceries isn't offered as the bank's "НОМИН
        // ДААТГАЛ" kept as Insurance (budget review, #488). The typed
        // row's own memo isn't looked in: it is the person's note.
        final halfToTwice =
            amount.abs() * 2 >= p.row.amount.abs() &&
            amount.abs() <= p.row.amount.abs() * 2;
        final sameCategory =
            bankPayee == null ||
            bankPayee.categoryId == t.read<int?>('other_id');
        final sameName =
            payee.length >= 3 && name.isNotEmpty && name.contains(payee) ||
            name.length >= 3 && payee.contains(name) ||
            halfToTwice &&
                sameCategory &&
                (samePayeeName(name, payee) ||
                    bankPayee != null && bankPayee.fits(payee, null));
        // By amount alone, under another name: only within a few days, or
        // two coffees a week apart would be offered as one.
        final close =
            (amount - p.row.amount).abs() * 10 <= p.row.amount.abs() &&
            gap.abs() <= 3;
        if (!sameName && !close) continue;
        final rank = (
          sameName ? 0 : 1,
          (amount - p.row.amount).abs(),
          gap.abs(),
        );
        final b = bestRank;
        if (b == null ||
            rank.$1 < b.$1 ||
            (rank.$1 == b.$1 &&
                (rank.$2 < b.$2 || (rank.$2 == b.$2 && rank.$3 < b.$3)))) {
          bestRank = rank;
          best = t;
        }
      }
      if (best == null) continue;
      offered.add(best.read<int>('entry_id'));
      final txnId = best.read<int>('txn_id');
      plan[i] = ImportPlanRow(
        row: p.row,
        key: p.key,
        fate: p.fate,
        near: TypedMatch(
          transactionId: txnId,
          entryId: best.read<int>('entry_id'),
          date: parseDateKey(best.read<String>('date')),
          payee: best.read<String?>('payee') ?? '',
          cleared: Cleared.uncleared,
          hasMemo: (best.read<String?>('memo') ?? '').trim().isNotEmpty,
          reconciledElsewhere: (await _reconciledAmong([txnId])).isNotEmpty,
          amount: best.read<int>('amount'),
        ),
      );
    }
    // Rows this file's own keys name are its "already in", not another file.
    final before = await customSelect(
      'SELECT e.import_key AS key FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'WHERE e.account_id = ? AND e.import_key IS NOT NULL '
      'AND t.deleted_at IS NULL AND t.date BETWEEN ? AND ?',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(dateKey(first)),
        Variable.withString(dateKey(last)),
      ],
      readsFrom: {entries, transactions},
    ).get();
    return ImportPlan(
      rows: plan,
      unmatched: unmatched,
      importedBefore: before
          .where((r) => !mine.contains(r.read<String>('key')))
          .length,
      firstDay: first,
      lastDay: last,
      opening: opening,
      afterFile: opening == null || !opening.asOf.isAfter(last)
          ? 0
          : await _rowsBetween(
              accountId,
              after: last,
              through: opening.asOf,
              until: opening.typed,
              leaving: opening.transactionId,
            ),
      beforeFile: opening == null
          ? 0
          : await _rowsBetween(
              accountId,
              after: opening.date,
              through: first.subtract(const Duration(days: 1)),
              leaving: opening.transactionId,
            ),
    );
  }

  /// What [accountId]'s rows dated after [after] and on or before
  /// [through] come to, scheduled ones and [leaving]'s left out, and those
  /// on [through] with a time after [until].
  Future<int> _rowsBetween(
    int accountId, {
    required DateTime after,
    required DateTime through,
    String? until,
    required int leaving,
  }) async {
    final row = await customSelect(
      'SELECT COALESCE(SUM(e.amount_minor), 0) AS total FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'WHERE e.account_id = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      'AND t.id != ? AND t.date > ? AND t.date <= ?'
      "${until == null ? '' : ' AND NOT (t.date = ? AND COALESCE(t.time, \'\') > ?)'}",
      variables: [
        Variable.withInt(accountId),
        Variable.withInt(leaving),
        Variable.withString(dateKey(after)),
        Variable.withString(dateKey(through)),
        if (until != null) ...[
          Variable.withString(dateKey(through)),
          Variable.withString(until),
        ],
      ],
      readsFrom: {entries, transactions},
    ).getSingle();
    return row.read<int>('total');
  }

  /// [accountId]'s starting balance when a row dated [date] is one it
  /// already holds: on or before the day the balance was true for (not one
  /// whose [time] is after it was typed, [openingHolds]), and not
  /// locked by a reconcile. Null otherwise.
  Future<OpeningBalance?> openingHolding(
    int accountId,
    DateTime date, {
    String? time,
  }) async {
    final o = await _openingOf(accountId);
    if (o == null || o.locked) return null;
    final day = openingAsOf(
      await preference(openingAsOfKey(accountId)),
      o.transactionId,
      o.date,
    );
    final typed = openingTypedAt(
      await preference(openingTypedKey(accountId)),
      o.transactionId,
      day,
    );
    return openingHolds(day, typed, date: date, time: time) ? o : null;
  }

  /// Takes a row of [amount], dated [date], out of [accountId]'s starting
  /// balance, which already counted it (owner, 2026-10-23): the balance
  /// moves to the day before the row if it isn't before it already, less
  /// what the row did, so the account's balance today is as it was. Null
  /// when the balance doesn't hold the row (any more).
  /// [rowId] is the row taken out, kept under [openingTakenKey] so deleting
  /// it can put its money back.
  Future<OpeningTake?> takeOutOfOpening({
    required int accountId,
    required DateTime date,
    required int amount,
    int? rowId,
  }) => transaction(() async {
    final o = await openingHolding(accountId, date);
    if (o == null) return null;
    final key = openingAsOfKey(accountId);
    final asOfBefore = await preference(key);
    final asOf = openingAsOf(asOfBefore, o.transactionId, o.date);
    final dayBefore = dateOnly(date).subtract(const Duration(days: 1));
    final move = (
      transactionId: o.transactionId,
      fromDate: o.date,
      fromAmount: o.amount,
      toDate: dayBefore.isBefore(o.date) ? dayBefore : o.date,
      toAmount: o.amount - amount,
    );
    final takenBefore = await preference(openingTakenKey(accountId));
    final taken = {...openingTaken(takenBefore, o.transactionId)};
    if (rowId != null) taken[rowId] = (taken[rowId] ?? 0) + amount;
    final takenAfter = rowId == null
        ? takenBefore
        : openingTakenValue(o.transactionId, taken);
    final done = (
      move: move,
      asOfBefore: asOfBefore,
      asOfAfter: openingAsOfValue(o.transactionId, asOf),
      takenBefore: takenBefore,
      takenAfter: takenAfter,
    );
    await redoTakeOutOfOpening(accountId, done);
    return done;
  });

  /// Undoes [takeOutOfOpening] or [putBackInOpening] ([back]), or does it
  /// again.
  Future<void> redoTakeOutOfOpening(
    int accountId,
    OpeningTake done, {
    bool back = false,
  }) => transaction(() async {
    // Reconciled since (another computer's statement): it stays.
    if ((await _openingOf(accountId))?.locked ?? false) {
      throw LockedException(DbProblem.reconciled);
    }
    final m = done.move;
    await _setOpening(
      m.transactionId,
      back ? m.fromDate : m.toDate,
      back ? m.fromAmount : m.toAmount,
    );
    await setPreference(
      openingAsOfKey(accountId),
      back ? done.asOfBefore : done.asOfAfter,
    );
    await setPreference(
      openingTakenKey(accountId),
      back ? done.takenBefore : done.takenAfter,
    );
  });

  /// Row [rowId], taken out of [accountId]'s opening balance, was deleted
  /// or changed and now does [now] to the account: the balance takes back
  /// what was taken out for it, less [now], so it is as if [now] had been
  /// taken out (#260). Gone ([now] 0), the row is no longer kept. Null when
  /// the balance no longer holds it, or nothing changes.
  Future<OpeningTake?> putBackInOpening({
    required int accountId,
    required int rowId,
    required int now,
  }) => transaction(() async {
    final o = await _openingOf(accountId);
    if (o == null || o.locked) return null;
    final key = openingTakenKey(accountId);
    final takenBefore = await preference(key);
    final taken = {...openingTaken(takenBefore, o.transactionId)};
    final was = taken[rowId];
    if (was == null || was == now) return null;
    if (now == 0) {
      taken.remove(rowId);
    } else {
      taken[rowId] = now;
    }
    final asOf = await preference(openingAsOfKey(accountId));
    final done = (
      move: (
        transactionId: o.transactionId,
        fromDate: o.date,
        fromAmount: o.amount,
        toDate: o.date,
        toAmount: o.amount + was - now,
      ),
      asOfBefore: asOf,
      asOfAfter: asOf,
      takenBefore: takenBefore,
      takenAfter: openingTakenValue(o.transactionId, taken),
    );
    await redoTakeOutOfOpening(accountId, done);
    return done;
  });

  /// [accountId]'s opening balance (its earliest row against Opening
  /// balances), or null.
  Future<OpeningBalance?> _openingOf(int accountId) async {
    final row = await customSelect(
      'SELECT t.id AS txn_id, t.date AS date, e.amount_minor AS amount, '
      'e.cleared AS cleared FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'JOIN entries o ON o.transaction_id = t.id AND o.id != e.id '
      'JOIN accounts a ON a.id = o.account_id '
      "WHERE e.account_id = ? AND t.deleted_at IS NULL AND a.type = 'equity' "
      'AND a.name = ? ORDER BY t.date, t.id LIMIT 1',
      variables: [
        Variable.withInt(accountId),
        Variable.withString(openingBalancesName),
      ],
      readsFrom: {entries, transactions, accounts},
    ).getSingleOrNull();
    if (row == null) return null;
    final id = row.read<int>('txn_id');
    final date = parseDateKey(row.read<String>('date'));
    final amount = row.read<int>('amount');
    final taken = openingTaken(
      await preference(openingTakenKey(accountId)),
      id,
    );
    final asOf = openingAsOf(
      await preference(openingAsOfKey(accountId)),
      id,
      date,
    );
    return OpeningBalance(
      transactionId: id,
      date: date,
      asOf: asOf,
      typed: openingTypedAt(
        await preference(openingTypedKey(accountId)),
        id,
        asOf,
      ),
      amount: amount,
      given: amount + taken.values.fold(0, (a, b) => a + b),
      locked: row.read<int>('cleared') == Cleared.reconciled.index,
    );
  }

  Future<void> _setOpening(int transactionId, DateTime date, int amount) async {
    await (update(
      transactions,
    )..where((t) => t.id.equals(transactionId))).write(
      TransactionsCompanion(date: Value(dateKey(date)), updatedAt: Value(_now)),
    );
    final rows = await (select(
      entries,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    final types = await _accountTypes();
    for (final e in rows) {
      final equity = types[e.accountId] == AccountType.equity;
      await (update(entries)..where((x) => x.id.equals(e.id))).write(
        EntriesCompanion(amountMinor: Value(equity ? -amount : amount)),
      );
    }
    await _assertBalanced(transactionId);
  }

  /// How far a typed row's date may be from the bank's and still match.
  static const matchDaysBefore = bankDaysBefore, matchDaysAfter = bankDaysAfter;

  /// Writes [plan] to [accountId] in one go: new rows come in cleared, with
  /// the category (income or spending, never another account) last used for
  /// their payee here, else the holding category found by any of
  /// [uncategorizedNames] or made as the first. Matched rows take the bank's
  /// key, become cleared, and keep the bank's text as a memo if they had
  /// none. Rows already in or left out are untouched. With [start], a new
  /// account is being answered by its bank file: what it held before the
  /// file's first row goes in as its opening balance, in the same write.
  /// Its `asOf`, the day a typed balance was for, is kept as the day the
  /// balance was true for (#751), as a balance typed then moved back is.
  Future<ImportRecord> applyImport({
    required int accountId,
    required List<ImportPlanRow> plan,
    required List<String> uncategorizedNames,
    ({DateTime date, int amount})? moveOpening,
    ({DateTime date, int amount, DateTime? asOf})? start,
    DateTime? today,
    bool keepStated = false,
  }) => transaction(() async {
    await _assertLive(accountId);
    // A bank row deleted here and coming in again (#664): with nothing typed
    // to match, the deleted row itself comes back, as it was, key and all
    // (one row on every computer, never a second with the same key); matched
    // to a typed row, the key moves off the deleted row onto that one.
    final gone = await _deletedHolders(accountId, [
      for (final p in plan)
        if (p.fate == ImportFate.add || p.fate == ImportFate.match) p.key,
    ]);
    final revived = <int>[];
    final revivedKeys = <String>{};
    final freed = <int, String>{};
    for (final p in plan) {
      final g = gone[p.key];
      if (g == null) continue;
      if (p.fate == ImportFate.add) {
        revived.add(g.txnId);
        revivedKeys.add(p.key);
      } else if (p.fate == ImportFate.match) {
        freed[g.entryId] = p.key;
      }
    }
    await restoreMany(revived);
    // The bank has it: cleared, as a bank row coming in is.
    final cleared = await _clearHolders(gone, revivedKeys);
    if (freed.isNotEmpty) {
      await (update(entries)..where((e) => e.id.isIn(freed.keys))).write(
        const EntriesCompanion(importKey: Value(null)),
      );
    }
    // A zero opening still goes in when it holds the day a typed balance
    // was for (#751): without it, a later file's row from between the two
    // days would count twice.
    final openingId = start == null || (start.amount == 0 && start.asOf == null)
        ? null
        : await postOpeningBalance(
            accountId: accountId,
            date: start.date,
            balance: start.amount,
            asOf: start.asOf,
          );
    final importing = await (select(
      accounts,
    )..where((a) => a.id.equals(accountId))).getSingle();
    final here = importing.currency;
    // The categories a row on this account can go to: open, in its budget
    // (Income is every budget's, #675), and in its
    // currency (Income and Not categorized take any).
    final categories = {
      for (final a
          in await (select(accounts)..where(
                (a) =>
                    a.deletedAt.isNull() &
                    a.archivedAt.isNull() &
                    a.type.isInValues([
                      AccountType.income,
                      AccountType.expense,
                    ]),
              ))
              .get())
        if (a.type == AccountType.income ||
            (a.budgetId == importing.budgetId &&
                (uncategorizedNames.contains(a.name) || a.currency == here)))
          a.id,
    };
    // The accounts a payee can say its rows are money moved to (#117):
    // open, another one, in this account's currency (an exchange asks for
    // both amounts, which a bank row doesn't have).
    final transfers = {
      for (final a
          in await (select(accounts)..where(
                (a) =>
                    a.deletedAt.isNull() &
                    a.archivedAt.isNull() &
                    a.type.isInValues([
                      AccountType.asset,
                      AccountType.liability,
                    ]),
              ))
              .get())
        if (a.id != accountId && a.currency == here) a.id,
    };
    final holdingIds = {
      for (final a
          in await (select(accounts)..where(
                (a) =>
                    a.name.isIn(uncategorizedNames) &
                    a.type.equalsValue(AccountType.expense) &
                    a.deletedAt.isNull(),
              ))
              .get())
        a.id,
    };
    final joined = <JoinedImport>[];
    final doubts = <TransferDoubt>[];
    int? made;
    int? fallback;
    var holding = 0;
    Future<int> uncategorized() async {
      holding++;
      if (fallback != null) return fallback!;
      // The importing account's budget's own Not categorized (#675).
      final budget = (await (select(
        accounts,
      )..where((a) => a.id.equals(accountId))).getSingleOrNull())?.budgetId;
      final existing =
          await (select(accounts)..where(
                (a) =>
                    a.name.isIn(uncategorizedNames) &
                    a.type.equalsValue(AccountType.expense) &
                    a.deletedAt.isNull() &
                    a.archivedAt.isNull() &
                    (budget == null
                        ? a.budgetId.isNull()
                        : a.budgetId.equals(budget)),
              ))
              .get();
      if (existing.isNotEmpty) return fallback = existing.first.id;
      return fallback = made = await createCategory(
        uncategorizedNames.first,
        budget: budget,
      );
    }

    final rules = [
      for (final r in await allPayeeRules())
        if (r.accountIds.contains(accountId)) r,
    ];
    // The regular incomes into this account, and what is Income.
    final payIds = {
      for (final p
          in await (select(paySchedules)..where(
                (p) => p.accountId.equals(accountId) & p.deletedAt.isNull(),
              ))
              .get())
        p.id,
    };
    final incomeIds = {
      for (final a in await (select(
        accounts,
      )..where((a) => a.type.equalsValue(AccountType.income))).get())
        a.id,
    };
    final asked = <int>[];
    final added = <int, String>{};
    final addedOn = <int, ({DateTime date, String? time, int amount})>{};
    final fixes = <(int, OpeningTake)>[];
    final matched = <MatchedImport>[];
    final nextBills = <(int, List<int>)>[];
    for (final p in plan) {
      switch (p.fate) {
        case ImportFate.already || ImportFate.leftOut:
          continue;
        case ImportFate.add:
          // Back already, as it was; counted as one of the file's rows for
          // a starting balance that moves before them.
          if (revivedKeys.contains(p.key)) {
            final g = gone[p.key]!;
            addedOn[g.txnId] = (
              date: dateOnly(p.row.date),
              time: p.row.time,
              amount: p.row.amount,
            );
            continue;
          }
          final payee = p.row.payee;
          final memo = p.row.memo;
          final rule = PayeeRuleInfo.pick(
            rules,
            accountId,
            payee,
            memo,
            amount: p.row.amount,
          );
          // What the person said goes for this payee, in a category this
          // account's currency takes; nothing else is guessed (owner,
          // 2026-10-26).
          final said = rule?.categoryId;
          final moved = said != null && transfers.contains(said);
          if (moved) {
            // The other account's file brought this money in already and
            // left it in Not categorized: that row is the transfer, or the
            // other account would have it twice.
            final other = await _joinableSide(
              otherAccountId: said,
              holdingIds: holdingIds,
              date: dateOnly(p.row.date),
              amount: -p.row.amount,
              taken: {for (final j in joined) j.transactionId},
            );
            if (other != null) {
              final j = JoinedImport(
                transactionId: other.transactionId,
                entryId: other.entryId,
                categoryId: other.categoryId,
                key: p.key,
                date: dateOnly(p.row.date),
                amount: p.row.amount,
                otherAccountId: said,
                memoBefore: other.memo,
                memoAfter: _memoAdding(other.memo, memoKeeping(payee, memo)),
              );
              joined.add(j);
              addedOn[j.transactionId] = (
                date: j.date,
                time: p.row.time,
                amount: j.amount,
              );
              continue;
            }
            final filed = await _filedThere(
              otherAccountId: said,
              date: dateOnly(p.row.date),
              amount: -p.row.amount,
              taken: {for (final d in doubts) d.transactionId},
            );
            if (filed != null) doubts.add(filed);
          }
          final category = moved
              ? said
              : said != null && categories.contains(said)
              ? said
              : await uncategorized();
          // A payee with a name: the row shows it, and the bank's own
          // words are kept in the memo (#117).
          // The bank's "UNITEL" under a payee named "Unitel" is the name
          // already: nothing to keep. A transfer's row shows the other
          // account's name, so the bank's words go in the memo too.
          final shown = rule?.shownAs.trim() ?? '';
          final named =
              moved ||
              shown.isNotEmpty && payeeWords(shown) != payeeWords(payee);
          final id = await postTransaction(
            date: dateOnly(p.row.date),
            time: p.row.time,
            payee: shown.isEmpty ? payee : shown,
            memo: named ? memoKeeping(payee, memo) : p.row.memo,
            bankPayee: named ? payee.trim() : null,
            // The same row on every computer that imports this bank row.
            shared: SharedKey('bank', p.key),
            how: MadeHow.imported,
            lines: [
              (
                accountId: accountId,
                amount: p.row.amount,
                cleared: Cleared.cleared,
              ),
              (
                accountId: category,
                amount: -p.row.amount,
                cleared: Cleared.uncleared,
              ),
            ],
          );
          added[id] = p.key;
          addedOn[id] = (
            date: dateOnly(p.row.date),
            time: p.row.time,
            amount: p.row.amount,
          );
          // Money in under Income is asked about on its row, as income typed
          // by hand is: the paycheck, or extra money (owner, 2026-12-26).
          if (p.row.amount > 0 &&
              payIds.isNotEmpty &&
              incomeIds.contains(category)) {
            final from = rule?.payId;
            await setPreference(
              incomeAskKey(id),
              incomeSource(payIds.contains(from) ? from : null),
            );
            asked.add(id);
          }
        case ImportFate.match:
          final m = p.match!;
          final text = p.row.memo ?? p.row.payee;
          // A bill is paid on the day the bank paid it.
          final redated = m.bill
              ? dateOnly(p.row.date)
              : matchedDate(m, p.row.date);
          matched.add(
            MatchedImport(
              m.transactionId,
              m.entryId,
              m.cleared,
              p.key,
              dateBefore: redated == m.date ? null : m.date,
              dateAfter: redated == m.date ? null : redated,
              timeBefore: redated == m.date
                  ? null
                  : (await (select(transactions)
                              ..where((t) => t.id.equals(m.transactionId)))
                            .getSingle())
                        .time,
              timeAfter: redated == m.date ? null : p.row.time,
              amountBefore: m.amount != null && m.amount != p.row.amount
                  ? m.amount
                  : null,
              amountAfter: m.amount != null && m.amount != p.row.amount
                  ? p.row.amount
                  : null,
              confirmed: m.bill,
              // A reconciled row is locked: it takes the key and nothing else.
              memo:
                  m.hasMemo ||
                      m.cleared == Cleared.reconciled ||
                      text.trim().isEmpty
                  ? null
                  : text.trim(),
            ),
          );
      }
    }
    OpeningMove? openingMove;
    ({
      int accountId,
      String? asOfBefore,
      String? asOfAfter,
      String? takenBefore,
      String? takenAfter,
      String? statedBefore,
      String? statedAfter,
    })?
    openingKept;
    final opening = moveOpening == null ? null : await _openingOf(accountId);
    if (moveOpening != null && opening != null && !opening.locked) {
      openingMove = (
        transactionId: opening.transactionId,
        fromDate: opening.date,
        fromAmount: opening.amount,
        toDate: dateOnly(moveOpening.date),
        toAmount: moveOpening.amount,
      );
      await _setOpening(
        opening.transactionId,
        openingMove.toDate,
        openingMove.toAmount,
      );
      // The day the balance was true for, so a row typed later between the
      // two days is known to be in it too.
      final key = openingAsOfKey(accountId);
      final asOfBefore = await preference(key);
      final asOf = openingAsOf(asOfBefore, opening.transactionId, opening.date);
      // The rows it now leaves out, so deleting one can put it back (#260).
      final takenKey = openingTakenKey(accountId);
      final takenBefore = await preference(takenKey);
      // The balance it stood for, when the account now starts where the
      // file does and the file ended before that day (#700): the account's
      // page says how far apart they are until the rows between come in.
      final statedKey = statedBalanceKey(accountId);
      final statedBefore = await preference(statedKey);
      // Started where the file does, the balance holds nothing after its
      // own day: the rows up to the old one are in the ledger, not in it.
      openingKept = (
        accountId: accountId,
        asOfBefore: asOfBefore,
        asOfAfter: keepStated
            ? null
            : openingAsOfValue(opening.transactionId, asOf),
        takenBefore: takenBefore,
        takenAfter: keepStated
            ? null
            : openingTakenValue(opening.transactionId, {
                ...openingTaken(takenBefore, opening.transactionId),
                for (final MapEntry(:key, :value) in addedOn.entries)
                  if (opening.holds(value.date, value.time)) key: value.amount,
              }),
        statedBefore: statedBefore,
        statedAfter: keepStated
            ? statedBalanceValue(asOf, opening.given)
            : statedBefore,
      );
      await setPreference(key, openingKept.asOfAfter);
      await setPreference(takenKey, openingKept.takenAfter);
      if (openingKept.statedAfter != statedBefore) {
        await setPreference(statedKey, openingKept.statedAfter);
      }
    }
    // A new account's balance typed for today, worked back to before the
    // file's first row (#751): kept as true for today, the file's rows as
    // ones it counted, so a later file's row from between the two days
    // (the bank's balance had it, this file didn't) is known to be in it
    // and moves it, never counted twice.
    if (start?.asOf case final asOf?
        when openingId != null && openingKept == null) {
      final key = openingAsOfKey(accountId);
      final takenKey = openingTakenKey(accountId);
      final statedKey = statedBalanceKey(accountId);
      final asOfBefore = await preference(key);
      final takenBefore = await preference(takenKey);
      final statedBefore = await preference(statedKey);
      openingKept = (
        accountId: accountId,
        asOfBefore: asOfBefore,
        asOfAfter: openingAsOfValue(openingId, asOf),
        takenBefore: takenBefore,
        takenAfter: openingTakenValue(openingId, {
          for (final MapEntry(:key, :value) in addedOn.entries)
            if (!value.date.isAfter(asOf)) key: value.amount,
        }),
        statedBefore: statedBefore,
        statedAfter: statedBefore,
      );
      await setPreference(key, openingKept.asOfAfter);
      await setPreference(takenKey, openingKept.takenAfter);
    }
    final record = ImportRecord(
      freed: freed,
      revived: revived,
      revivedCleared: cleared,
      added: added,
      matched: matched,
      madeCategory: made,
      uncategorizedCount: holding,
      openingMove: openingMove,
      openingId: openingId,
      asked: asked,
      openingFixes: fixes,
      openingKept: openingKept,
      joined: joined,
      doubts: doubts,
      nextBills: nextBills,
    );
    await _keyAdded(accountId, record);
    await _applyJoins(accountId, record);
    await _applyMatches(record);
    // A bill paid: its category's next one, as Confirm schedules it.
    final paidPlans = <int>{
      for (final p in plan)
        if (p.fate == ImportFate.match && (p.match?.bill ?? false))
          ?p.match!.planCategoryId,
    };
    for (final c in paidPlans) {
      final made = await ensurePlanBills(
        dateOnly(today ?? DateTime.now()),
        only: c,
      );
      if (made.isNotEmpty) nextBills.add((c, made));
    }
    // A typed row taken out of the opening balance, now at the bank's
    // amount: the balance takes out that instead, or the account is off
    // the bank by the difference.
    for (final m in matched) {
      if (m.amountAfter case final to?) {
        final fix = await putBackInOpening(
          accountId: accountId,
          rowId: m.transactionId,
          now: to,
        );
        if (fix != null) fixes.add((accountId, fix));
      }
    }
    return record;
  });

  /// The last day a reconcile of [accountId] covers; null when none has.
  Future<DateTime?> _reconciledThrough(int accountId) async {
    final row = await customSelect(
      'SELECT MAX(statement_date) AS d FROM reconciliations WHERE account_id = ?',
      variables: [Variable.withInt(accountId)],
      readsFrom: {reconciliations},
    ).getSingle();
    final d = row.read<String?>('d');
    return d == null ? null : parseDateKey(d);
  }

  /// Clears the entries holding [keys] among [gone] that are uncleared;
  /// returns them.
  Future<List<int>> _clearHolders(
    Map<String, ({int entryId, int txnId})> gone,
    Set<String> keys,
  ) async {
    final ids = [
      for (final k in keys)
        if (gone[k] case final g?) g.entryId,
    ];
    if (ids.isEmpty) return const [];
    final was =
        await (select(entries)..where(
              (e) => e.id.isIn(ids) & e.cleared.equalsValue(Cleared.uncleared),
            ))
            .get();
    final cleared = [for (final e in was) e.id];
    if (cleared.isNotEmpty) {
      await (update(entries)..where((e) => e.id.isIn(cleared))).write(
        const EntriesCompanion(cleared: Value(Cleared.cleared)),
      );
    }
    return cleared;
  }

  /// The deleted rows that hold any of the bank's [keys], by key: the
  /// entry and its transaction.
  Future<Map<String, ({int entryId, int txnId})>> _deletedHolders(
    int accountId,
    Iterable<String> keys,
  ) async {
    final found = <String, ({int entryId, int txnId})>{};
    final all = keys.toList();
    for (var i = 0; i < all.length; i += 500) {
      final chunk = all.sublist(i, (i + 500).clamp(0, all.length));
      final rows =
          await (select(entries).join([
                innerJoin(
                  transactions,
                  transactions.id.equalsExp(entries.transactionId),
                ),
              ])..where(
                entries.importKey.isIn(chunk) &
                    entries.accountId.equals(accountId) &
                    transactions.deletedAt.isNotNull(),
              ))
              .get();
      for (final r in rows) {
        final e = r.readTable(entries);
        found[e.importKey!] = (entryId: e.id, txnId: e.transactionId);
      }
    }
    return found;
  }

  /// [memo] with [words] after it, unless it holds them already.
  static String? _memoAdding(String? memo, String? words) {
    final m = (memo ?? '').trim(), w = (words ?? '').trim();
    if (w.isEmpty) return memo;
    if (m.isEmpty) return w;
    if (payeeWords(m).contains(payeeWords(w))) return memo;
    return '$m · $w';
  }

  /// The side in Not categorized of a row [otherAccountId]'s own bank file
  /// brought in: two-sided, of [amount] there, near [date], with nothing
  /// reconciled. Only when exactly one fits: two of one round amount
  /// (a relative's ₮500,000 and the move to savings) aren't guessed
  /// between, the transfer is made apart (budget review, 2026-11-18).
  Future<
    ({
      int transactionId,
      int entryId,
      int categoryId,
      int bankEntryId,
      String? key,
      Cleared cleared,
      String? memo,
      String? payee,
    })?
  >
  _joinableSide({
    required int otherAccountId,
    required Set<int> holdingIds,
    required DateTime date,
    required int amount,
    required Set<int> taken,
  }) async {
    if (holdingIds.isEmpty) return null;
    final rows = await customSelect(
      'SELECT t.id AS txn_id, c.id AS entry_id, c.account_id AS category, '
      't.date AS date, t.memo AS memo, e.id AS bank_entry, '
      'e.import_key AS key, e.cleared AS cleared, '
      'COALESCE(t.bank_payee, p.name) AS payee FROM entries e '
      'JOIN transactions t ON t.id = e.transaction_id '
      'JOIN entries c ON c.transaction_id = t.id AND c.id != e.id '
      'LEFT JOIN payees p ON p.id = t.payee_id '
      'WHERE e.account_id = ? AND e.import_key IS NOT NULL '
      'AND e.amount_minor = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      'AND c.account_id IN (${holdingIds.join(',')}) '
      'AND e.cleared != ? AND c.cleared != ? '
      'AND (SELECT COUNT(*) FROM entries x WHERE x.transaction_id = t.id) = 2 '
      'AND t.date BETWEEN ? AND ? ORDER BY t.date, t.id',
      variables: [
        Variable.withInt(otherAccountId),
        Variable.withInt(amount),
        Variable.withInt(Cleared.reconciled.index),
        Variable.withInt(Cleared.reconciled.index),
        Variable.withString(
          dateKey(date.subtract(const Duration(days: matchDaysAfter))),
        ),
        Variable.withString(
          dateKey(date.add(const Duration(days: matchDaysAfter))),
        ),
      ],
      readsFrom: {entries, transactions, payees},
    ).get();
    final free = [
      for (final r in rows)
        if (!taken.contains(r.read<int>('txn_id'))) r,
    ];
    if (free.length != 1) return null;
    final r = free.single;
    return (
      transactionId: r.read<int>('txn_id'),
      entryId: r.read<int>('entry_id'),
      categoryId: r.read<int>('category'),
      bankEntryId: r.read<int>('bank_entry'),
      key: r.read<String?>('key'),
      cleared: Cleared.values[r.read<int>('cleared')],
      memo: r.read<String?>('memo'),
      payee: r.read<String?>('payee'),
    );
  }

  /// A row [otherAccountId]'s own bank file brought in, of [amount] there,
  /// near [date], filed under a category: perhaps the money a transfer
  /// moved there. The nearest day, then the first made. Null when none.
  Future<TransferDoubt?> _filedThere({
    required int otherAccountId,
    required DateTime date,
    required int amount,
    required Set<int> taken,
  }) async {
    final rows = await customSelect(
      'SELECT t.id AS txn_id, t.date AS date, a.name AS category '
      'FROM entries e JOIN transactions t ON t.id = e.transaction_id '
      'JOIN entries c ON c.transaction_id = t.id AND c.id != e.id '
      'JOIN accounts a ON a.id = c.account_id '
      'WHERE e.account_id = ? AND e.import_key IS NOT NULL '
      'AND e.amount_minor = ? AND t.deleted_at IS NULL AND t.scheduled = 0 '
      "AND a.type IN ('income', 'expense') "
      'AND (SELECT COUNT(*) FROM entries x WHERE x.transaction_id = t.id) = 2 '
      'AND t.date BETWEEN ? AND ? ORDER BY t.date, t.id',
      variables: [
        Variable.withInt(otherAccountId),
        Variable.withInt(amount),
        Variable.withString(
          dateKey(date.subtract(const Duration(days: matchDaysAfter))),
        ),
        Variable.withString(
          dateKey(date.add(const Duration(days: matchDaysAfter))),
        ),
      ],
      readsFrom: {entries, transactions, accounts},
    ).get();
    TransferDoubt? best;
    var bestGap = 1 << 30;
    for (final r in rows) {
      final id = r.read<int>('txn_id');
      if (taken.contains(id)) continue;
      final day = parseDateKey(r.read<String>('date'));
      final gap = day.difference(date).inDays.abs();
      if (gap < bestGap) {
        bestGap = gap;
        best = TransferDoubt(
          accountId: otherAccountId,
          transactionId: id,
          date: day,
          amount: amount,
          category: r.read<String>('category'),
        );
      }
    }
    return best;
  }

  /// Moves each joined row's Not categorized side to [accountId], cleared,
  /// with the bank's key.
  Future<void> _applyJoins(int accountId, ImportRecord r) async {
    for (final j in r.joined) {
      // On redo: a statement since holds it, or it was filed since.
      if ((await _reconciledAmong([j.transactionId])).isNotEmpty) {
        throw LockedException(DbProblem.reconciled);
      }
      final side = await (select(
        entries,
      )..where((e) => e.id.equals(j.entryId))).getSingleOrNull();
      if (side == null || side.accountId != j.categoryId) {
        throw NotFoundException(DbProblem.notSingleCategory);
      }
      if (j.memoAfter != j.memoBefore) {
        await (update(transactions)..where((t) => t.id.equals(j.transactionId)))
            .write(TransactionsCompanion(memo: Value(j.memoAfter)));
      }
      await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
        EntriesCompanion(
          accountId: Value(accountId),
          cleared: const Value(Cleared.cleared),
          importKey: Value(j.key),
        ),
      );
      await _touch(j.transactionId);
      await _assertBalanced(j.transactionId);
    }
  }

  Future<void> _keyAdded(int accountId, ImportRecord r) async {
    for (final e in r.added.entries) {
      await (update(entries)..where(
            (x) =>
                x.transactionId.equals(e.key) & x.accountId.equals(accountId),
          ))
          .write(EntriesCompanion(importKey: Value(e.value)));
    }
  }

  Future<void> _applyMatches(ImportRecord r) async {
    for (final m in r.matched) {
      if (m.amountAfter case final to?) await _setTwoSided(m, to);
      await (update(entries)..where((e) => e.id.equals(m.entryId))).write(
        EntriesCompanion(importKey: Value(m.key)),
      );
      if (m.before == Cleared.uncleared) {
        await (update(entries)..where(
              (e) =>
                  e.id.equals(m.entryId) &
                  e.cleared.equalsValue(Cleared.uncleared),
            ))
            .write(const EntriesCompanion(cleared: Value(Cleared.cleared)));
      }
      if (m.dateAfter case final to?) {
        final header = await (select(
          transactions,
        )..where((t) => t.id.equals(m.transactionId))).getSingle();
        await _keepBill(header, to);
      }
      await (update(
        transactions,
      )..where((t) => t.id.equals(m.transactionId))).write(
        TransactionsCompanion(
          memo: m.memo == null ? const Value.absent() : Value(m.memo),
          date: m.dateAfter == null
              ? const Value.absent()
              : Value(dateKey(m.dateAfter!)),
          time: m.dateAfter == null ? const Value.absent() : Value(m.timeAfter),
          scheduled: m.confirmed ? const Value(false) : const Value.absent(),
          updatedAt: Value(_now),
        ),
      );
    }
  }

  /// A "same purchase": the typed row, one account and one category, takes
  /// [amount] on the account, and its category the other side.
  Future<void> _setTwoSided(MatchedImport m, int amount) async {
    // A statement holds it: never rewritten under it.
    if ((await _reconciledAmong([m.transactionId])).isNotEmpty) {
      throw LockedException(DbProblem.reconciled);
    }
    final sides = await (select(
      entries,
    )..where((e) => e.transactionId.equals(m.transactionId))).get();
    for (final e in sides) {
      await (update(entries)..where((x) => x.id.equals(e.id))).write(
        EntriesCompanion(
          amountMinor: Value(e.id == m.entryId ? amount : -amount),
        ),
      );
    }
    await _assertBalanced(m.transactionId);
  }

  /// Takes an import back: its new rows go (their keys freed, so the same
  /// file can come in again), matched rows lose the key, their memo from the
  /// bank, and go back to uncleared; a category it made goes if nothing else
  /// uses it.
  Future<void> undoImport(ImportRecord r) => transaction(() async {
    for (final (_, made) in r.nextBills) {
      await _dropPlanBills(made);
    }
    for (final (a, f) in r.openingFixes.reversed) {
      await redoTakeOutOfOpening(a, f, back: true);
    }
    // A joined row goes back to the other account's row in Not
    // categorized; one reconciled since stays.
    for (final j in r.joined.reversed) {
      if ((await _reconciledAmong([j.transactionId])).isNotEmpty) {
        throw LockedException(DbProblem.reconciled);
      }
      await (update(entries)..where((e) => e.id.equals(j.entryId))).write(
        EntriesCompanion(
          accountId: Value(j.categoryId),
          cleared: const Value(Cleared.uncleared),
          importKey: const Value(null),
        ),
      );
      // The memo back, unless it was changed since.
      if (j.memoAfter != j.memoBefore) {
        await (update(transactions)..where(
              (t) =>
                  t.id.equals(j.transactionId) &
                  (j.memoAfter == null
                      ? t.memo.isNull()
                      : t.memo.equals(j.memoAfter!)),
            ))
            .write(TransactionsCompanion(memo: Value(j.memoBefore)));
      }
      await _touch(j.transactionId);
    }
    final ids = r.added.keys.toList();
    await _deleteUnlocked(ids);
    await (update(entries)..where((e) => e.transactionId.isIn(ids))).write(
      const EntriesCompanion(importKey: Value(null)),
    );
    for (final m in r.matched) {
      await (update(entries)..where((e) => e.id.equals(m.entryId))).write(
        const EntriesCompanion(importKey: Value(null)),
      );
      // Only a row still cleared goes back: one reconciled since stays.
      if (m.before == Cleared.uncleared) {
        await (update(entries)..where(
              (e) =>
                  e.id.equals(m.entryId) &
                  e.cleared.equalsValue(Cleared.cleared),
            ))
            .write(const EntriesCompanion(cleared: Value(Cleared.uncleared)));
      }
      if (m.memo != null) {
        await (update(transactions)..where(
              (t) => t.id.equals(m.transactionId) & t.memo.equals(m.memo!),
            ))
            .write(const TransactionsCompanion(memo: Value(null)));
      }
      if (m.dateBefore != null) {
        await (update(
          transactions,
        )..where((t) => t.id.equals(m.transactionId))).write(
          TransactionsCompanion(
            date: Value(dateKey(m.dateBefore!)),
            time: Value(m.timeBefore),
          ),
        );
      }
      // A bill it paid waits for Confirm again; one reconciled since stays.
      if (m.confirmed &&
          (await _reconciledAmong([m.transactionId])).isNotEmpty) {
        throw LockedException(DbProblem.reconciled);
      }
      if (m.confirmed) {
        await (update(transactions)..where((t) => t.id.equals(m.transactionId)))
            .write(const TransactionsCompanion(scheduled: Value(true)));
      }
      // The typed amount back; a statement since holds the bank's.
      if (m.amountBefore case final a?) {
        if ((await _reconciledAmong([m.transactionId])).isNotEmpty) {
          throw LockedException(DbProblem.reconciled);
        }
        await _setTwoSided(m, a);
      }
    }
    if (r.openingMove case final o?) {
      await _setOpening(o.transactionId, o.fromDate, o.fromAmount);
    }
    if (r.openingKept case final k?) {
      await setPreference(openingAsOfKey(k.accountId), k.asOfBefore);
      await setPreference(openingTakenKey(k.accountId), k.takenBefore);
      await setPreference(statedBalanceKey(k.accountId), k.statedBefore);
    }
    if (r.openingId case final o?) {
      await _deleteUnlocked([o]);
    }
    if (r.madeCategory case final c?) await deleteEmptyAccount(c);
    // Brought back: deleted again, as they were.
    if (r.revived.isNotEmpty) {
      if (r.revivedCleared.isNotEmpty) {
        await (update(entries)..where(
              (e) =>
                  e.id.isIn(r.revivedCleared) &
                  e.cleared.equalsValue(Cleared.cleared),
            ))
            .write(const EntriesCompanion(cleared: Value(Cleared.uncleared)));
      }
      await _deleteUnlocked(r.revived);
    }
    // The deleted rows hold their bank's keys again, now nothing else does.
    for (final MapEntry(key: entry, value: key) in r.freed.entries) {
      await (update(entries)..where((e) => e.id.equals(entry))).write(
        EntriesCompanion(importKey: Value(key)),
      );
    }
  });

  Future<void> redoImport(ImportRecord r, int accountId) =>
      transaction(() async {
        if (r.freed.isNotEmpty) {
          await (update(entries)..where((e) => e.id.isIn(r.freed.keys))).write(
            const EntriesCompanion(importKey: Value(null)),
          );
        }
        await restoreMany(r.revived);
        if (r.revivedCleared.isNotEmpty) {
          await (update(entries)..where((e) => e.id.isIn(r.revivedCleared)))
              .write(const EntriesCompanion(cleared: Value(Cleared.cleared)));
        }
        if (r.madeCategory case final c?) {
          await undeleteAccount(DeletedAccount(c, const []));
        }
        await restoreMany([...r.added.keys, ?r.openingId]);
        await _keyAdded(accountId, r);
        await _applyJoins(accountId, r);
        await _applyMatches(r);
        if (r.openingMove case final o?) {
          await _setOpening(o.transactionId, o.toDate, o.toAmount);
        }
        if (r.openingKept case final k?) {
          await setPreference(openingAsOfKey(k.accountId), k.asOfAfter);
          await setPreference(openingTakenKey(k.accountId), k.takenAfter);
          await setPreference(statedBalanceKey(k.accountId), k.statedAfter);
        }
        for (final (a, f) in r.openingFixes) {
          await redoTakeOutOfOpening(a, f);
        }
        for (final (c, made) in r.nextBills) {
          await bringBackPlanBills(made, c);
        }
      });

  Future<int?> _payeeId(String? name) async {
    final n = name?.trim();
    if (n == null || n.isEmpty) return null;
    final existing = await (select(
      payees,
    )..where((p) => p.name.equals(n))).getSingleOrNull();
    if (existing != null) return existing.id;
    // A payee is its name: one row on every computer that types it.
    return into(payees).insert(
      PayeesCompanion.insert(
        id: await _freeId(payees, SharedKey('payee', n)),
        name: n,
      ),
    );
  }

  /// Each currency's entries add up to zero on their own (ROADMAP E).
  Future<void> _assertBalanced(int txnId) async {
    final rows = await customSelect(
      'SELECT currency, COALESCE(SUM(amount_minor), 0) AS s, COUNT(*) AS n '
      'FROM entries WHERE transaction_id = ? GROUP BY currency',
      variables: [Variable.withInt(txnId)],
    ).get();
    final count = rows.fold(0, (n, r) => n + r.read<int>('n'));
    final off = rows.where((r) => r.read<int>('s') != 0).firstOrNull;
    if (off != null || count < 2) {
      throw UnbalancedTransactionException(txnId, off?.read<int>('s') ?? 0);
    }
  }

  Future<void> _touch(int txnId) =>
      (update(transactions)..where((t) => t.id.equals(txnId))).write(
        TransactionsCompanion(updatedAt: Value(_now)),
      );
}
