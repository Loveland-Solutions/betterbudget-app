/// Turns double-entry storage (ADR 0003) into what the register shows.
/// Pure Dart: no database, no Flutter.
library;

export 'category_emoji.dart';

import 'category_emoji.dart';
import 'money.dart';
import 'pay.dart';
import 'payee_rules.dart';

enum AccountType { asset, liability, income, expense, equity }

/// The sidebar buckets the app makes itself. They double as the Type the
/// user picked on Add account: cash and a bank account are both
/// [AccountType.asset] to the ledger, and only this tells them apart
/// (ADR 0004, "Cash is its own Type"). Anything else in the column is a
/// group the ledger came with, and is shown as it's stored.
abstract final class LedgerGroups {
  static const cash = 'Cash';
  static const bank = 'Bank';
  static const credit = 'Credit';
}

enum Cleared { uncleared, cleared, reconciled }

/// What an account is for on the Savings steps (ADR 0004, rule 25). A bank
/// account can hold the emergency fund; a card or loan is consumer debt
/// unless it's one of the others.
enum AccountRole { emergencyFund, mortgage, studentLoan, paidMonthly }

enum RowKind { simple, split, transfer, opening }

/// The equity accounts the app makes itself, by the name each is stored
/// under. The names are in English; `rowCategory` in ui/data_words.dart
/// words them for the screen.
const openingBalancesAccountName = 'Opening balances';
const balanceAdjustmentsName = 'Balance adjustments';

/// Where a transfer between currencies passes through, so each currency's
/// entries still add up to zero with no rate stored (ROADMAP E).
const currencyExchangeName = 'Currency exchange';

/// The category imported rows wait in, by the names the import gives it.
/// It holds no money: its rows count straight in the money not assigned
/// until they're categorized (owner's call, 2026-09-30).
const uncategorizedNames = {'Not categorized', 'Ангилаагүй'};

/// The one income category, which the app makes itself (rule 30): money
/// coming in that isn't a refund is filed under it. Stored under this name;
/// [LedgerData.withIncomeNamed] gives it the user's word on screen.
const incomeAccountName = 'Income';

/// Income's name in every language the app speaks: no category of the
/// user's own may be called any of them.
const incomeNames = {'Income', 'Орлого'};

/// An emoji before it doesn't make it another name: "💰 Орлого" is Income.
bool isIncomeName(String name) =>
    incomeNames.any((n) => n.toLowerCase() == nameKey(name));

/// The payee a reconcile adjustment is stored with (`rowPayee` words it).
const reconcileAdjustmentPayee = 'Reconcile adjustment';

/// An opening row against one of the app's own equity accounts: a starting
/// balance, or the difference a reconcile posted to match a statement.
enum AppEquity { openingBalances, adjustments }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A register's order: by date, and within a day money in before money
/// out, then as the rows were made. A bank file's rows and the app's
/// paydays and bills have ids that don't say which came first, and a
/// running balance that dips below zero between a day's pay and its rent
/// never happened; the day ends on the same balance either way.
int registerOrder(RegisterRow a, RegisterRow b) {
  final c = a.date.compareTo(b.date);
  if (c != 0) return c;
  final inFirst = (b.amount > 0 ? 1 : 0) - (a.amount > 0 ? 1 : 0);
  return inFirst != 0 ? inFirst : a.txnId.compareTo(b.txnId);
}

/// The setting holding the day [accountId]'s opening balance was true for,
/// kept once the balance has moved back before rows it already held, so a
/// row typed later, between the two days, is still known to be in it.
String openingAsOfKey(int accountId) => 'opening.asOf.$accountId';

/// The value kept under [openingAsOfKey]: the opening balance's row with
/// its day, so a balance moved or entered again by hand isn't judged by a
/// day kept for another.
String openingAsOfValue(int transactionId, DateTime day) =>
    '$transactionId|${dateKey(day)}';

/// The day an opening balance (row [transactionId], dated [date]) was true
/// for: the day [kept] for it, or its own date when none was or the one
/// kept was another row's. Never before its own date.
DateTime openingAsOf(String? kept, int transactionId, DateTime date) {
  final parts = kept?.split('|');
  if (parts == null || parts.length != 2 || parts[0] != '$transactionId') {
    return date;
  }
  final day = parseDateKey(parts[1]);
  return day.isBefore(date) ? date : day;
}

/// The setting holding when [accountId]'s opening balance was typed, kept
/// when it was typed on the day it was true for (#909): a row that day with
/// a later time isn't in it.
String openingTypedKey(int accountId) => '$openingTypedPrefix$accountId';
const openingTypedPrefix = 'opening.typed.';

/// The value kept under [openingTypedKey]: the opening balance's row, the
/// day and the time.
String openingTypedValue(int transactionId, DateTime at) =>
    '$transactionId|${dateKey(at)}|${timeKey(at)}';

/// The time an opening balance (row [transactionId]) true for [asOf] was
/// typed that day; null when it was typed another day, or nobody knows.
String? openingTypedAt(String? kept, int transactionId, DateTime asOf) {
  final parts = kept?.split('|');
  return parts != null &&
          parts.length == 3 &&
          parts[0] == '$transactionId' &&
          parts[1] == dateKey(asOf)
      ? parts[2]
      : null;
}

/// Whether an opening balance true for [asOf], typed at [typed] that day,
/// already holds a row of [date] at [time] (owner, 2026-12-26: "If the
/// purchase was made after the balance was established, yes. If not, no"):
/// one before that day, or that day unless both times are known and the
/// row's is later.
bool openingHolds(
  DateTime asOf,
  String? typed, {
  required DateTime date,
  String? time,
}) {
  final day = dateOnly(date);
  if (day.isAfter(asOf)) return false;
  if (day.isBefore(asOf) || typed == null || time == null) return true;
  return time.compareTo(typed) <= 0;
}

/// The setting holding the rows taken out of [accountId]'s opening balance
/// (Take it out of the opening balance), each with what was taken out for
/// it, so deleting one, or changing its amount, can put the balance right
/// however many changes since (#260).
String openingTakenKey(int accountId) => 'opening.taken.$accountId';

/// The rows [kept] under [openingTakenKey] for opening balance
/// [transactionId], each with the amount taken out for it (signed as the
/// row was on the account); none when kept for another balance's row.
Map<int, int> openingTaken(String? kept, int transactionId) {
  final parts = kept?.split('|');
  if (parts == null || parts.length != 2 || parts[0] != '$transactionId') {
    return const {};
  }
  final rows = <int, int>{};
  for (final pair in parts[1].split(',')) {
    final [id, amount] = pair.split(':').followedBy(['']).take(2).toList();
    if ((int.tryParse(id), int.tryParse(amount)) case (final i?, final a?)) {
      rows[i] = a;
    }
  }
  return rows;
}

/// The setting holding the balance [accountId]'s opening balance stood for
/// before an import started the account where its bank file starts (#700):
/// that file ended before the balance's day, so the rows between are still
/// to come in, and the account's page says so until they agree.
String statedBalanceKey(int accountId) => 'opening.stated.$accountId';

/// The value kept under [statedBalanceKey]: the day and the amount, on the
/// account's side.
String statedBalanceValue(DateTime day, int amount) =>
    '${dateKey(day)}|$amount';

/// [kept], read back: null when there's none or it can't be read.
({DateTime day, int amount})? statedBalance(String? kept) {
  final parts = kept?.split('|');
  if (parts == null || parts.length != 2) return null;
  final amount = int.tryParse(parts[1]);
  final ymd = parts[0].split('-').map(int.tryParse).toList();
  if (amount == null || ymd.length != 3 || ymd.contains(null)) return null;
  return (day: DateTime(ymd[0]!, ymd[1]!, ymd[2]!), amount: amount);
}

/// The value kept under [openingTakenKey]: null for no rows.
String? openingTakenValue(int transactionId, Map<int, int> rows) => rows.isEmpty
    ? null
    : '$transactionId|${[for (final MapEntry(:key, :value) in rows.entries) '$key:$value'].join(',')}';

/// A calendar date as stored: `YYYY-MM-DD` (ADR 0001).
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A time of day as stored: `HH:MM` on a 24-hour clock (#909). Two of them
/// compare as text.
String timeKey(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// A stored time in minutes after midnight.
int minutesOf(String time) {
  final p = time.split(':').map(int.parse).toList();
  return p[0] * 60 + p[1];
}

/// A time as someone types it: `14:05`, `14.05`, `1405`, `9:30`, `9`, or
/// `2:05 pm`. Null when it isn't one.
String? parseTime(String input) {
  final m = RegExp(
    r'^(\d{1,2})(?:[:. ]?(\d{2}))?\s*([ap])?\.?(?:m\.?)?$',
    caseSensitive: false,
  ).firstMatch(input.trim());
  if (m == null) return null;
  var hour = int.parse(m[1]!);
  final minute = int.parse(m[2] ?? '0');
  if (m[3] case final half?) {
    if (hour < 1 || hour > 12) return null;
    hour = hour % 12 + (half.toLowerCase() == 'p' ? 12 : 0);
  }
  if (hour > 23 || minute > 59) return null;
  return timeKey(DateTime(2000, 1, 1, hour, minute));
}

DateTime parseDateKey(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// One of a ledger's budgets (#675; ADR 0004, "Several budgets in one
/// ledger"). The first has a null [id] and no row of its own: it is every
/// account with no budget, and keeps the Savings steps. Its [name] is null
/// until the person names it, and the screen then says "Household".
class BudgetInfo {
  const BudgetInfo({required this.id, required this.name, this.sortOrder = 0});

  /// The ledger's first budget, named [name] (null: not named yet).
  const BudgetInfo.first(this.name) : id = null, sortOrder = -1;

  final int? id;
  final String? name;
  final int sortOrder;

  bool get isFirst => id == null;
}

/// The settings kept for the budgets (#675), synced like any other.
abstract final class BudgetListKeys {
  /// The first budget's name, once the person gives it one.
  static const firstName = 'budgets.firstName';

  /// The settings each budget keeps for itself (#675, piece 3): when it
  /// began, its currency, the pay it's split by, Had before the budget,
  /// its setup and its first steps, and "I don't have regular income". The
  /// first budget keeps them under their own keys, as a ledger always has,
  /// so nothing in a ledger already there moves; another keeps them under
  /// [own]. The names are spelled out here rather than taken from
  /// `BudgetKeys`, `SetupKeys` and `WalkKeys`, which import this file;
  /// budgets_test holds each of those to this list.
  static bool isOwn(String key) =>
      key == 'budget.began' ||
      key.startsWith('budget.began.') ||
      key == 'budget.currency' ||
      key == 'budget.splitBy' ||
      key == 'budget.keptStart' ||
      key.startsWith('budget.hadBefore.') ||
      key.startsWith('budget.hadFrom.') ||
      key == 'budget.hadAll' ||
      (key.startsWith('setup.') && key != 'setup.backupOffer') ||
      key.startsWith('walk.') ||
      key == 'pay.none';

  /// The key [key] is kept under for budget [budget] (null: the first,
  /// whose keys are as they always were). Worked out when a change is made,
  /// not when it's undone, so an Undo after switching budgets still undoes
  /// the budget it was made in.
  static String own(String key, int? budget) =>
      budget == null || !isOwn(key) ? key : 'budgets.$budget.$key';
}

class AccountInfo {
  const AccountInfo({
    required this.id,
    required this.name,
    required this.type,
    this.institution,
    this.mask,
    this.group,
    this.sortOrder = 0,
    this.archived = false,
    this.deleted = false,
    this.role,
    this.currency = Currency.mnt,
    this.budgetGroup,
    this.note,
    this.budgetId,
  });

  /// The budget it belongs to (#675): a [BudgetInfo]'s id, or null for the
  /// ledger's first budget, which every account made before v29 is in.
  final int? budgetId;

  /// A spending category's group on the Budget page (#100): a heading
  /// over it. Null: none.
  final String? budgetGroup;

  /// What the person wrote about a category, under its name on Budget.
  final String? note;

  /// What its money is in. A spending category has one too (rule 28): its
  /// amounts are in it, and the ledger's lists offer it to rows in it.
  final Currency currency;

  /// What it's for on the Savings steps; null for most accounts.
  final AccountRole? role;

  final int id;
  final String name;
  final AccountType type;
  final String? institution;
  final String? mask;
  final String? group;

  /// Cash in hand, not money in a bank: nothing to reconcile against and no
  /// file to import. Still an asset, and still counts as money to budget.
  bool get isCash => group == LedgerGroups.cash;
  final int sortOrder;

  /// Out of the sidebar and the account lists, still in net worth.
  final bool archived;

  /// Deleted with its own rows. What's left of it is the far side of
  /// transfers kept on other accounts, so it counts nowhere.
  final bool deleted;

  /// Accounts the user holds money in, as opposed to categories.
  bool get isBalanceSheet =>
      type == AccountType.asset || type == AccountType.liability;

  /// How other accounts' rows name it, in English (`accountLabel` in
  /// ui/data_words.dart words it for the screen).
  String get label => deleted ? '$name (deleted)' : name;

  /// A credit account: what's owed reads as a positive amount, the way the
  /// bank shows it, and owing is never a warning.
  bool get isOwed => type == AccountType.liability;

  /// The app's one income category (rule 30).
  bool get isIncome => type == AccountType.income;
  bool get isCategory =>
      type == AccountType.income || type == AccountType.expense;
}

class EntryData {
  const EntryData({
    required this.id,
    required this.accountId,
    required this.amount,
    this.cleared = Cleared.uncleared,
    this.reconciliationId,
    this.currency = Currency.mnt,
    this.inBankFile = false,
    this.bankDay,
    this.bankAmount,
  });

  final int id;
  final int accountId;
  final Currency currency;

  /// A bank's file has this entry: it came from one, or an import matched
  /// it to a row the person typed (its import key is set, #557).
  final bool inBankFile;

  /// The day the bank's file gave it, when its key says (not for a bank
  /// that names rows by its own id).
  final DateTime? bankDay;

  /// The amount the bank's file gave, when its key says.
  final int? bankAmount;

  /// The reconcile that locked this entry.
  final int? reconciliationId;

  /// Signed minor units from the perspective of [accountId].
  final int amount;
  final Cleared cleared;
}

class TxnData {
  const TxnData({
    required this.id,
    required this.date,
    required this.entries,
    this.payee,
    this.memo,
    this.scheduled = false,
    this.payScheduleId,
    this.planCategoryId,
    this.madeHow,
    this.madeOn,
    this.bankPayee,
    this.time,
    this.counted,
  });

  /// A count of a cash account: what was counted, the row's amount being
  /// the difference (v28, #119). Null on every other row.
  final int? counted;

  /// How it came to be ([MadeHow]) and where: a computer's name, or a
  /// phone's id. Null for a row from before this was kept.
  final String? madeHow;
  final String? madeOn;

  /// What the bank wrote as its payee, on a row that shows a payee's name
  /// instead (v27); null on every other row.
  final String? bankPayee;

  /// The time of day, [timeKey]; null when nobody said.
  final String? time;

  /// A payday a pay schedule scheduled.
  final int? payScheduleId;

  /// A bill a category's plan scheduled (rule 27), by the category.
  final int? planCategoryId;
  final int id;
  final DateTime date;
  final String? payee;
  final String? memo;

  /// Pending: not yet happened or not yet confirmed. Excluded from balances.
  final bool scheduled;
  final List<EntryData> entries;

  /// This row with only [entries]: one budget's sides of it (#675).
  TxnData withEntries(List<EntryData> entries) => TxnData(
    id: id,
    date: date,
    entries: entries,
    payee: payee,
    memo: memo,
    scheduled: scheduled,
    payScheduleId: payScheduleId,
    planCategoryId: planCategoryId,
    madeHow: madeHow,
    madeOn: madeOn,
    bankPayee: bankPayee,
    time: time,
    counted: counted,
  );
}

class Reconciliation {
  const Reconciliation({
    this.id = 0,
    required this.accountId,
    required this.statementDate,
    required this.balance,
  });

  final int id;
  final int accountId;
  final DateTime statementDate;
  final int balance;
}

/// One category of a split row, in the row's sign convention. [deleted] is
/// the account's plain name when it's been deleted ([name] then says so in
/// English).
typedef SplitLine = ({int accountId, String name, int amount, String? deleted});

class RegisterRow {
  const RegisterRow({
    required this.txnId,
    required this.entryId,
    required this.date,
    required this.payee,
    required this.memo,
    required this.amount,
    required this.cleared,
    required this.scheduled,
    required this.kind,
    required this.categoryLabel,
    required this.categoryId,
    required this.splitLines,
    this.txnPayee,
    this.payName,
    this.lockedIn,
    this.reconciledOn,
    this.latestReconcile = false,
    this.incomeCategory = false,
    this.otherClosed = false,
    this.deletedOther,
    this.equity,
    this.accountId = 0,
    this.clearedIn,
    this.estimate,
    this.payScheduleId,
    this.planCategoryId,
    this.balance = 0,
    this.clearedBalance = 0,
    this.currency = Currency.mnt,
    this.otherAmount,
    this.otherCurrency,
    this.projected = false,
    this.madeHow,
    this.madeOn,
    this.bankPayee,
    this.time,
    this.counted,
    this.inBankFile = false,
    this.bankDay,
    this.bankAmount,
    this.betweenBudgets = false,
    this.exchangeOut = false,
    this.spentAs,
    this.otherAccountId,
  });

  /// A transfer's other account, by id: two accounts can share a name
  /// ("Cash" in tugrik and in dollars, #656). Null on other rows.
  final int? otherAccountId;

  /// A transfer from one budget's account into another's (#675, piece 4):
  /// spent in the budget it leaves, Income in the one it goes into.
  final bool betweenBudgets;

  /// The side of an exchange between currencies within one budget the
  /// money leaves: its chip can pick a category it's spent from (#497).
  final bool exchangeOut;

  /// On the side of [betweenBudgets] the money leaves: the category it is
  /// spent under there ([LedgerData.spentAsOf]); null while none is.
  final int? spentAs;

  /// A count of a cash account: what was counted on the row's day; the
  /// row's amount is the difference (#119). Null on every other row.
  final int? counted;

  /// A bank's file has this side of the row, and the day it gave (#557):
  /// see [EntryData.inBankFile].
  final bool inBankFile;
  final DateTime? bankDay;
  final int? bankAmount;

  /// Where the transaction came from, as [TxnData] holds it.
  final String? madeHow;
  final String? madeOn;

  /// What the bank wrote as its payee, when the row shows a payee's name
  /// instead; null otherwise.
  final String? bankPayee;

  /// The time of day, as [TxnData.time].
  final String? time;

  /// What a remembered payee's spellings are looked for in: the bank's own
  /// words when the row shows a name in their place, so the row stays that
  /// payee's whatever the name is changed to.
  String? get payeeWritten => bankPayee ?? txnPayee;

  /// Not a row in the ledger: a payday or a plan's bill the forecast
  /// expects after the scheduled one, drawn from it ([copyWith]).
  final bool projected;

  /// What [amount] and the balances are in: the account's currency.
  final Currency currency;

  /// A transfer between currencies: what the other account sent or got, in
  /// its own currency, from its own side.
  final int? otherAmount;
  final Currency? otherCurrency;

  final int txnId;
  final int entryId;
  final DateTime date;
  final String payee;
  final String memo;
  final int amount;
  final Cleared cleared;
  final bool scheduled;
  final RowKind kind;

  /// "Transfer" and "3 categories" are in English here; `rowCategory` in
  /// ui/data_words.dart words them for the screen, as `rowPayee` does an
  /// opening balance's "Opening balance".
  final String categoryLabel;

  /// Set only for simple rows, where the category can be edited inline.
  final int? categoryId;

  /// [SplitLine.name] is in English for a deleted account; its
  /// [SplitLine.deleted] holds the plain name, for the UI to word.
  final List<SplitLine> splitLines;

  /// A transfer whose other account is deleted: that account's name. [payee]
  /// then reads "… (deleted)" in English; the UI words it from this.
  final String? deletedOther;

  /// An opening row against an equity account the app made: which one.
  /// [categoryLabel] then holds its stored English name, for the UI to word.
  final AppEquity? equity;

  /// The payee as stored. [payee] is what the row shows, which for a
  /// transfer is the other account.
  final String? txnPayee;

  /// A payday still scheduled with nobody it is from: what the person named
  /// the pay, which the row shows (owner, 2026-12-26).
  final String? payName;

  /// A transfer reconciled on the other account's side: this side can still
  /// be cleared, but not edited or deleted. Names that account.
  final String? lockedIn;

  /// The statement date of the reconcile that locked this row, if known.
  final DateTime? reconciledOn;

  /// Locked by the account's most recent reconcile, which can be taken back.
  final bool latestReconcile;

  /// Filed under Income, not a refund or a transfer.
  final bool incomeCategory;

  /// A transfer whose other account is archived or deleted: that side stays
  /// where it is.
  final bool otherClosed;

  /// The account this row is seen from: its own register's, or in All
  /// accounts the one it belongs to.
  final int accountId;

  /// All accounts: the cleared state shown is this account's side of the
  /// transfer (less settled than the side the money left).
  final String? clearedIn;

  /// A payday a pay schedule scheduled.
  final int? payScheduleId;

  /// A bill a category's plan scheduled (rule 27), by the category.
  final int? planCategoryId;

  /// A payday from pay that varies: the least it's likely to be. Coming in
  /// under it isn't "still owed", and the forecast calls it an estimate.
  final int? estimate;
  final int balance;

  /// Running total of cleared and reconciled rows only, in date order: what a
  /// statement's running balance should read after this row.
  final int clearedBalance;

  /// Matches a bank statement: its date, amount and accounts can't change and
  /// it can't be deleted, from either side. Payee, memo and category still
  /// can, since a statement doesn't confirm them.
  bool get locked => cleared == Cleared.reconciled || lockedIn != null;

  /// Income that ends a forecast: money in, filed under an income category.
  bool get isIncome => kind == RowKind.simple && amount > 0 && incomeCategory;

  /// The same row with another side's cleared state (All accounts).
  RegisterRow withSide({
    required int entryId,
    required Cleared cleared,
    required String clearedIn,
    required bool inBankFile,
    DateTime? bankDay,
    int? bankAmount,
  }) => RegisterRow(
    txnId: txnId,
    entryId: entryId,
    date: date,
    payee: payee,
    memo: memo,
    amount: amount,
    cleared: cleared,
    scheduled: scheduled,
    kind: kind,
    categoryLabel: categoryLabel,
    categoryId: categoryId,
    otherAccountId: otherAccountId,
    splitLines: splitLines,
    txnPayee: txnPayee,
    payName: payName,
    lockedIn: lockedIn,
    reconciledOn: reconciledOn,
    latestReconcile: latestReconcile,
    incomeCategory: incomeCategory,
    otherClosed: otherClosed,
    deletedOther: deletedOther,
    equity: equity,
    accountId: accountId,
    clearedIn: clearedIn,
    estimate: estimate,
    payScheduleId: payScheduleId,
    planCategoryId: planCategoryId,
    balance: balance,
    clearedBalance: clearedBalance,
    currency: currency,
    otherAmount: otherAmount,
    otherCurrency: otherCurrency,
    madeHow: madeHow,
    madeOn: madeOn,
    bankPayee: bankPayee,
    time: time,
    counted: counted,
    inBankFile: inBankFile,
    bankDay: bankDay,
    bankAmount: bankAmount,
    betweenBudgets: betweenBudgets,
    exchangeOut: exchangeOut,
    spentAs: spentAs,
  );

  /// The same row on another day, or for another amount: a payday or a
  /// plan's bill the forecast projects past the one that's scheduled.
  RegisterRow copyWith({DateTime? date, int? amount, bool? projected}) =>
      RegisterRow(
        txnId: txnId,
        entryId: entryId,
        date: date ?? this.date,
        payee: payee,
        memo: memo,
        amount: amount ?? this.amount,
        cleared: cleared,
        scheduled: scheduled,
        kind: kind,
        categoryLabel: categoryLabel,
        categoryId: categoryId,
        otherAccountId: otherAccountId,
        splitLines: splitLines,
        txnPayee: txnPayee,
        payName: payName,
        lockedIn: lockedIn,
        reconciledOn: reconciledOn,
        latestReconcile: latestReconcile,
        incomeCategory: incomeCategory,
        otherClosed: otherClosed,
        deletedOther: deletedOther,
        equity: equity,
        accountId: accountId,
        clearedIn: clearedIn,
        estimate: estimate,
        payScheduleId: payScheduleId,
        planCategoryId: planCategoryId,
        balance: balance,
        clearedBalance: clearedBalance,
        currency: currency,
        otherAmount: otherAmount,
        otherCurrency: otherCurrency,
        projected: projected ?? this.projected,
        madeHow: madeHow,
        madeOn: madeOn,
        bankPayee: bankPayee,
        time: time,
        counted: counted,
        inBankFile: inBankFile,
        bankDay: bankDay,
        bankAmount: bankAmount,
        betweenBudgets: betweenBudgets,
        exchangeOut: exchangeOut,
        spentAs: spentAs,
      );

  RegisterRow withBalance(int b, {int clearedTotal = 0}) => RegisterRow(
    txnId: txnId,
    entryId: entryId,
    date: date,
    payee: payee,
    memo: memo,
    amount: amount,
    cleared: cleared,
    scheduled: scheduled,
    kind: kind,
    categoryLabel: categoryLabel,
    categoryId: categoryId,
    otherAccountId: otherAccountId,
    splitLines: splitLines,
    txnPayee: txnPayee,
    payName: payName,
    lockedIn: lockedIn,
    reconciledOn: reconciledOn,
    latestReconcile: latestReconcile,
    incomeCategory: incomeCategory,
    otherClosed: otherClosed,
    deletedOther: deletedOther,
    equity: equity,
    accountId: accountId,
    estimate: estimate,
    payScheduleId: payScheduleId,
    planCategoryId: planCategoryId,
    balance: b,
    clearedBalance: clearedTotal,
    currency: currency,
    otherAmount: otherAmount,
    otherCurrency: otherCurrency,
    madeHow: madeHow,
    madeOn: madeOn,
    bankPayee: bankPayee,
    time: time,
    counted: counted,
    inBankFile: inBankFile,
    bankDay: bankDay,
    bankAmount: bankAmount,
    betweenBudgets: betweenBudgets,
    exchangeOut: exchangeOut,
    spentAs: spentAs,
  );
}

/// Uncleared this long in an account never reconciled, a row says so:
/// longer than a card hold usually lasts, so it may never have happened
/// (cancelled, or entered twice), yet it still counts in Working.
const staleUnclearedDays = 14;

/// On a card or loan a hold from abroad sits 20 to 30 days before it
/// clears, so its rows wait longer before they say anything.
const staleUnclearedDaysOwed = 30;

/// A row this close before a statement is likely a hold the statement was
/// too early for, not a row the bank never had.
const statementGraceDays = 3;

/// Past its account's last statement, a row says its age only this late:
/// longer than a month between reconciles and a hold together, so someone
/// who reconciles monthly never sees it.
const staleAfterStatementDays = 45;

/// What an account's uncleared rows are held against (ADR 0004 rule 20):
/// its last statement once it has been reconciled, and their age, counted
/// longer where it's [owed]. Null for cash: nothing ever clears it.
typedef UnclearedCheck = ({DateTime? statement, bool owed});

/// Whole days from [date] to [today].
int daysBefore(DateTime date, DateTime today) =>
    // In UTC: across a daylight-saving change local days are 23 or 25 hours.
    DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;

/// Why an uncleared row may be wrong, if it may be: it is dated long enough
/// before [statement] that the statement should have had it, or it has
/// waited [days] with no statement to go by. Otherwise null.
({DateTime? statement, int? days})? unclearedDoubt(
  RegisterRow r,
  DateTime today,
  UnclearedCheck? check,
) {
  if (check == null || r.scheduled || r.cleared != Cleared.uncleared) {
    return null;
  }
  final hold = check.owed ? staleUnclearedDaysOwed : staleUnclearedDays;
  final days = daysBefore(r.date, today);
  final statement = check.statement;
  if (statement == null) {
    return days >= hold ? (statement: null, days: days) : null;
  }
  final grace = check.owed ? staleUnclearedDaysOwed : statementGraceDays;
  if (daysBefore(r.date, statement) >= grace) {
    return (statement: statement, days: null);
  }
  return days >= staleAfterStatementDays ? (statement: null, days: days) : null;
}

/// Days a scheduled row is past its date (it isn't in Working until it's
/// confirmed); otherwise null.
int? overdueDays(RegisterRow r, DateTime today) {
  if (!r.scheduled) return null;
  final days = daysBefore(r.date, today);
  return days <= 0 ? null : days;
}

/// "due 7 days ago" ([overdueDays]), in English; the UI words it with
/// `overdueNoteIn` (ui/data_words.dart).
String? overdueNote(RegisterRow r, DateTime today) =>
    switch (overdueDays(r, today)) {
      1 => 'due yesterday',
      final days? => 'due $days days ago',
      null => null,
    };

/// The setting that keeps the rows the person said didn't pay scheduled
/// bill [txnId] ("Not it"), as their ids joined by commas.
String billNotItKey(int txnId) => '$billNotItPrefix$txnId';

/// What every [billNotItKey] starts with.
const billNotItPrefix = 'bill.notIt.';

/// What every setting about bills starts with: their values hold rows'
/// ids, the same on every computer.
const billPrefsPrefix = 'bill.';

/// The setting that marks scheduled bill [txnId] as one there won't be
/// ("No bill this time", or paid ahead with the one before), as its
/// category's id and date: `12;2026-10-15`. The budget asks nothing for it.
String billSkippedKey(int txnId) => 'bill.skipped.$txnId';

/// What every [billSkippedKey] starts with.
const billSkippedPrefix = 'bill.skipped.';

/// The setting that marks a bill with no row yet as one there won't be
/// (Skip this bill on the Budget page, #357), with the value of
/// [billSkippedValue]. A bill further ahead has no row to go by.
String billSkippedDayKey(int categoryId, DateTime date) =>
    '${billSkippedPrefix}day.$categoryId.${dateKey(date)}';

/// What a skipped bill's setting holds: `12;2026-10-15`.
String billSkippedValue(int categoryId, DateTime date) =>
    '$categoryId;${dateKey(date)}';

/// The category and date in a [billSkippedValue].
({int category, DateTime date})? decodeBillSkipped(String value) {
  final parts = value.split(';');
  final category = parts.length == 2 ? int.tryParse(parts[0]) : null;
  if (category == null) return null;
  try {
    return (category: category, date: parseDateKey(parts[1]));
  } catch (_) {
    return null;
  }
}

/// The setting on a row taken as a bill paid ([AppDatabase.payBill]):
/// which bill, what it was for before a part payment left the rest
/// (empty when it went), and the bills after it paid with it. "Not this
/// bill" puts back exactly that.
///
/// A plan's own bill dated nearer another bill than itself (due 10.01,
/// confirmed with the day it was really paid, 10.20) keeps its date here
/// too, with itself as the bill (#344). That stays true of the row whatever
/// is done to it, so nothing takes it off.
String billPaidKey(int rowTxnId) => 'bill.paid.$rowTxnId';

/// What every [billPaidKey] starts with.
const billPaidPrefix = 'bill.paid.';

/// The same setting for a further payment one split row made, under
/// [categoryId] (#714: a receipt split over Tithing and Fast offering
/// pays both). The row's own tie holds one category; each other part's is
/// kept here. [billPaidKey]'s values, under the same prefix.
String billPartKey(int rowTxnId, int categoryId) =>
    '$billPaidPrefix$rowTxnId.$categoryId';

/// A payment a row was taken to have made: [category] it counts in (null
/// for a bill typed by hand), and [part] true when it is kept under
/// [billPartKey] and not as the row's own tie.
typedef BillTie = ({int? category, bool part, BillPaidRecord record});

/// The payments [r] was taken to have made, the row's own first. A bill
/// that only keeps its own date (#344) was taken as nothing.
List<BillTie> billTies(Map<String, String> prefs, RegisterRow r) => [
  if (decodeBillPaid(prefs[billPaidKey(r.txnId)]) case final record?
      when record.bill != r.txnId)
    (category: r.planCategoryId, part: false, record: record),
  for (final id in <int>{
    ?r.categoryId,
    for (final l in r.splitLines) l.accountId,
  })
    if (decodeBillPaid(prefs[billPartKey(r.txnId, id)]) case final record?)
      (category: id, part: true, record: record),
];

/// The setting on a transfer from one budget's account into another's
/// (#675, piece 4): the category, in the budget the money leaves, it is
/// spent under there. With none it is spent with no category yet; in the
/// budget it goes into, it is Income either way.
const spentAsPrefix = 'transfer.spentAs.';
String spentAsKey(int txnId) => '$spentAsPrefix$txnId';

/// The account a budget's view files a transfer to another budget under
/// while no category is picked: deleted, so it is spent with nothing
/// behind it and is offered nowhere.
const notYetCategorizedId = -1;

/// A [billPaidKey]'s value: the bill, its date (the budget counts the row
/// on it, however late it was paid), what it was for before a part
/// payment, and the bills skipped with it.
typedef BillPaidRecord = ({
  int bill,
  DateTime? date,
  int? amount,
  List<int> skipped,
});

String encodeBillPaid(BillPaidRecord r) =>
    '${r.bill};${r.amount ?? ''};${r.skipped.join(',')};'
    '${r.date == null ? '' : dateKey(r.date!)}';

BillPaidRecord? decodeBillPaid(String? s) {
  final parts = (s ?? '').split(';');
  final bill = int.tryParse(parts.first);
  if (bill == null) return null;
  DateTime? date;
  if (parts.length > 3 && parts[3].isNotEmpty) {
    try {
      date = parseDateKey(parts[3]);
    } catch (_) {}
  }
  return (
    bill: bill,
    date: date,
    amount: parts.length > 1 ? int.tryParse(parts[1]) : null,
    skipped: [
      if (parts.length > 2)
        for (final x in parts[2].split(',')) ?int.tryParse(x),
    ],
  );
}

/// The rows said not to have paid bill [txnId] ([billNotItKey]).
Set<int> billNotIt(Map<String, String> prefs, int txnId) => {
  for (final part in (prefs[billNotItKey(txnId)] ?? '').split(','))
    ?int.tryParse(part),
};

/// A scheduled row and one already in this near in date may be the same
/// bill. Under a week, so a weekly bill doesn't find last week's.
const alreadyInDays = 6;

/// How far a bank's row may be dated from a row typed or a bill and still
/// be it: up to [bankDaysBefore] days before, [bankDaysAfter] after (a
/// card's row posts days late).
const bankDaysBefore = 3, bankDaysAfter = 10;

/// A split is the same kind of row as one with a single category, for
/// telling that a bill is already in: a receipt typed over two categories
/// is still the bill paid.
RowKind _kindFor(RowKind k) => k == RowKind.split ? RowKind.simple : k;

const _latinFor = {
  'а': 'a',
  'б': 'b',
  'в': 'v',
  'г': 'g',
  'д': 'd',
  'е': 'e',
  'ё': 'io',
  'ж': 'j',
  'з': 'z',
  'и': 'i',
  'й': 'i',
  'к': 'k',
  'л': 'l',
  'м': 'm',
  'н': 'n',
  'о': 'o',
  'ө': 'o',
  'п': 'p',
  'р': 'r',
  'с': 's',
  'т': 't',
  'у': 'u',
  'ү': 'u',
  'ф': 'f',
  'х': 'h',
  'ц': 'ts',
  'ч': 'ch',
  'ш': 'sh',
  'щ': 'sh',
  'ъ': '',
  'ы': 'i',
  'ь': '',
  'э': 'e',
  'ю': 'iu',
  'я': 'ia',
};

/// A payee reduced to what two spellings of one name share, to tell that
/// the bank's "МОБИКОМ КОРПОРАЦИ ХХК" is a bill called "Mobicom": lower
/// case, Cyrillic in Latin letters, the letters people swap made one (c and
/// k, kh and h, w and v, y and i), and nothing but letters and digits.
String payeeKey(String payee) {
  final latin = StringBuffer();
  for (final rune in payee.trim().toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    latin.write(_latinFor[c] ?? c);
  }
  return latin
      .toString()
      .replaceAll('kh', 'h')
      .replaceAll(RegExp('c(?!h)'), 'k')
      .replaceAll('w', 'v')
      .replaceAll('y', 'i')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}

/// Two payees are the same name: one's [payeeKey] holds the other's. A
/// name under four letters has to be the whole of the other, since "TDB"
/// is inside too many.
bool samePayeeName(String a, String b) {
  final x = payeeKey(a), y = payeeKey(b);
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;
  final (short, long) = x.length <= y.length ? (x, y) : (y, x);
  return short.length >= 4 && long.contains(short);
}

/// The row already in [posted] that [scheduled] looks to be, so that
/// confirming would put it in twice (typed from the bank app, entered on
/// the phone, or imported, before the bill was confirmed): in any account
/// of the same currency (a bill scheduled in one account is often paid
/// from another), the same way, dated within [alreadyInDays] of the bill,
/// or up to [today] for a late one (paid late, it is dated late). What
/// makes it the bill, the surest first, each for between half and twice
/// the amount: the same payee as typed; the same name in another spelling
/// ([samePayeeName]); for a category's bill, a row in that category. Last,
/// a row still in [uncategorizedId] (as an import leaves it, under the
/// bank's own name) for exactly the amount. Among equals one in the bill's own
/// account, then the nearest in date; null when there is none. A row
/// already tied to a plan's bill paid that bill, not this one, and one in
/// [notIt] the person said isn't it. Not for a payday: money in is made a
/// pay's paycheck from its own row.
/// A split (one receipt over several categories) is found as an ordinary
/// row with the same payee, dates and total would be.
RegisterRow? alreadyIn(
  RegisterRow scheduled,
  Iterable<RegisterRow> posted,
  DateTime today, {
  int? uncategorizedId,
  Set<int> notIt = const {},
}) {
  if (scheduled.payScheduleId != null) return null;
  final payee = scheduled.payee.trim().toLowerCase();
  final plan = scheduled.planCategoryId;
  final late = daysBefore(scheduled.date, today);
  final after = late > alreadyInDays ? late : alreadyInDays;
  RegisterRow? found;
  var foundSure = 0;
  var foundHere = false;
  var nearest = 0;
  for (final r in posted) {
    if (r.scheduled ||
        r.projected ||
        r.currency != scheduled.currency ||
        _kindFor(r.kind) != _kindFor(scheduled.kind) ||
        (r.amount < 0) != (scheduled.amount < 0) ||
        r.planCategoryId != null ||
        r.payScheduleId != null ||
        notIt.contains(r.txnId)) {
      continue;
    }
    final since = daysBefore(scheduled.date, r.date);
    if (since < -alreadyInDays || since > after) continue;
    // About the bill's size: rent paid in halves is, a ₮5,000 top-up
    // against a ₮41,500 phone bill isn't, nor a phone bought at Mobicom.
    final about =
        r.amount.abs() * 2 >= scheduled.amount.abs() &&
        r.amount.abs() <= scheduled.amount.abs() * 2;
    final int sure;
    if (!about && r.categoryId != uncategorizedId) {
      continue;
    } else if (about &&
        payee.isNotEmpty &&
        r.payee.trim().toLowerCase() == payee) {
      sure = 4;
    } else if (about && samePayeeName(r.payee, scheduled.payee)) {
      sure = 3;
    } else if (about && plan != null && r.categoryId == plan) {
      sure = 2;
    } else if (uncategorizedId != null &&
        r.categoryId == uncategorizedId &&
        r.amount == scheduled.amount) {
      sure = 1;
    } else {
      continue;
    }
    final apart = since.abs();
    final here = r.accountId == scheduled.accountId;
    if (found == null ||
        sure > foundSure ||
        (sure == foundSure &&
            ((here && !foundHere) ||
                (here == foundHere &&
                    (apart < nearest ||
                        (apart == nearest && r.date.isAfter(found.date))))))) {
      found = r;
      foundSure = sure;
      foundHere = here;
      nearest = apart;
    }
  }
  return found;
}

enum ReconcileCause { notCleared, datedAfter, clearedEarly }

/// [row] is the row as its register shows it, for the UI to name.
typedef ReconcileHint = ({
  int txnId,
  DateTime date,
  RegisterRow row,
  ReconcileCause cause,
});

/// What changing [accountId] between a bank account and a card or loan
/// turns round: its opening balances not yet reconciled, in its own sign
/// (`AppDatabase.setAccountType` flips their sign, since they were typed in
/// the kind's own sign). 0 when there is none. Net worth moves by twice it.
int openingThatFlips(LedgerData data, int accountId) {
  var sum = 0;
  for (final t in data.txns) {
    if (t.entries.length != 2) continue;
    final mine = [
      for (final e in t.entries)
        if (e.accountId == accountId) e,
    ];
    if (mine.length != 1) continue;
    final other = t.entries.firstWhere((e) => e.accountId != accountId);
    final o = data.accounts[other.accountId];
    if (o == null ||
        o.type != AccountType.equity ||
        o.name != openingBalancesAccountName) {
      continue;
    }
    if (mine.single.cleared == Cleared.reconciled) continue;
    sum += mine.single.amount;
  }
  return sum;
}

class AccountSummary {
  const AccountSummary({
    required this.working,
    required this.cleared,
    this.unclearedCount = 0,
    this.reconciledOn,
  });

  final int working;
  final int cleared;
  final int unclearedCount;

  /// Not settled at the bank yet: why working and cleared differ.
  int get uncleared => working - cleared;

  /// Date of the last statement reconciled against.
  final DateTime? reconciledOn;
}

typedef CategoryUsage = ({int rows, int scheduled, DateTime? last});

typedef AccountDeletePreview = ({
  /// Rows that go with the account, and how many of those were reconciled.
  int rows,
  int reconciled,

  /// Transfers that stay, by the other account (two may share a name).
  Map<AccountInfo, int> keptOn,

  /// Scheduled transfers that stay on another account's forecast, by date.
  List<({String on, DateTime date})> keptScheduled,

  /// The names of the pay that goes into it, then of the categories paid
  /// from it.
  List<String> usedBy,
});

/// Case-insensitive, so "coffee" sits beside "Coffee" and a duplicate shows.
int _byName(AccountInfo a, AccountInfo b) => compareNames(a.name, b.name);

/// Money put into a spending category for the budget period starting
/// [date] (rule 26).
class BudgetAmount {
  const BudgetAmount({
    required this.categoryId,
    required this.date,
    required this.amount,
    this.id,
  });

  /// Its row, so an undo puts back the same one (a merge's undo finds it).
  final int? id;
  final int categoryId;
  final DateTime date;
  final int amount;
}

/// What a spending category is for, which decides how much it should be
/// assigned each period (rule 27).
enum PlanKind {
  /// Money goes out any time: a set amount each period, spent down
  /// (groceries) or built up until it's needed (car repairs).
  each,

  /// Money goes out on a date: an amount by a date, once (a birthday) or
  /// again every so many months (a bill), saved for in parts.
  byDate,
}

/// A spending category's plan (rule 27). One per category at most.
class CategoryPlan {
  const CategoryPlan({
    required this.categoryId,
    required this.kind,
    required this.amount,
    required this.start,
    this.due,
    this.everyMonths,
    this.everyDays,
    this.onDates,
    this.monthDays,
    this.payScheduleId,
    this.daysAfterPay = 0,
    this.weekend = PayWeekend.keep,
    this.weekdays,
    this.nth,
    this.nthWeekday,
    this.endDate,
    this.endCount,
    this.rollover = true,
    this.spentEach = true,
    this.upTo,
    this.paidFrom,
    this.once = const {},
  });

  final int categoryId;
  final PlanKind kind;

  /// [PlanKind.each]: what goes in each period. [PlanKind.byDate]: the
  /// amount wanted by the date.
  final int amount;

  /// The day the plan was made: a bill's parts count from the period
  /// this day is in.
  final DateTime start;

  /// [PlanKind.byDate]: the date, or the first of them when it repeats;
  /// null when it follows paydays.
  final DateTime? due;

  /// [PlanKind.byDate]: it comes again every this many months (12 a
  /// year, 3 a quarter). One of the five ways to repeat, or none: once.
  final int? everyMonths;

  /// [PlanKind.byDate]: every this many days (7 a week, 14 every two).
  final int? everyDays;

  /// [PlanKind.byDate]: on these dates each year, as (month, day), when
  /// the gaps aren't even (taxes four times a year).
  final List<(int, int)>? onDates;

  /// [PlanKind.byDate]: each month on these days, earliest first (twice a
  /// month, the 1st and the 15th). Days past a month's end land on its
  /// last day.
  final List<int>? monthDays;

  /// [PlanKind.byDate]: every payday of this pay schedule, [daysAfterPay]
  /// days after it (0: on the day).
  final int? payScheduleId;
  final int daysAfterPay;

  /// A date that lands on a weekend: paid before it, after it, or on the
  /// day. Paydays bring their own rule.
  final PayWeekend weekend;

  /// Every so many weeks, on these weekdays (Monday 1 … Sunday 7), in
  /// order; null when it's the due date's own weekday (Custom…, v16).
  final List<int>? weekdays;

  /// Every so many months or years: on the [nth] [nthWeekday] of the
  /// month (1 to 4, or -1 for the last; Monday 1 … Sunday 7) instead of
  /// the due date's day of the month. Null: the day of the month.
  final int? nth;
  final int? nthWeekday;

  /// One that repeats stops: no bill after this date, or after this many
  /// bills. Null: it goes on.
  final DateTime? endDate;
  final int? endCount;

  /// It comes again, one way or another.
  /// This plan with its pay changed to [payId] (null: no pay). A set
  /// amount is then per that pay's periods, or per month. A bill every
  /// payday follows the new pay's paydays, or, with none, comes monthly
  /// from [nextPayday] (the stopped pay's next, plus its days after).
  /// Owner, 2026-10-05: stopping a pay offers to move what was per it.
  CategoryPlan movedToPay(int? payId, {required DateTime nextPayday}) {
    final bill = kind == PlanKind.byDate && payScheduleId != null;
    final monthly = bill && payId == null;
    return CategoryPlan(
      categoryId: categoryId,
      kind: kind,
      amount: amount,
      start: start,
      due: monthly
          ? DateTime(
              nextPayday.year,
              nextPayday.month,
              nextPayday.day + daysAfterPay,
            )
          : due,
      everyMonths: monthly ? 1 : everyMonths,
      everyDays: everyDays,
      onDates: onDates,
      monthDays: monthDays,
      payScheduleId: payScheduleId == null ? null : payId,
      daysAfterPay: monthly ? 0 : daysAfterPay,
      weekend: weekend,
      weekdays: weekdays,
      nth: nth,
      nthWeekday: nthWeekday,
      endDate: endDate,
      endCount: endCount,
      rollover: rollover,
      spentEach: spentEach,
      upTo: upTo,
      paidFrom: paidFrom,
    );
  }

  /// This plan with its bill paid from [account].
  CategoryPlan withPaidFrom(int? account) => CategoryPlan(
    categoryId: categoryId,
    kind: kind,
    amount: amount,
    start: start,
    due: due,
    everyMonths: everyMonths,
    everyDays: everyDays,
    onDates: onDates,
    monthDays: monthDays,
    payScheduleId: payScheduleId,
    daysAfterPay: daysAfterPay,
    weekend: weekend,
    weekdays: weekdays,
    nth: nth,
    nthWeekday: nthWeekday,
    endDate: endDate,
    endCount: endCount,
    rollover: rollover,
    spentEach: spentEach,
    upTo: upTo,
    paidFrom: account,
    once: once,
  );

  bool get repeats =>
      everyMonths != null ||
      everyDays != null ||
      onDates != null ||
      monthDays != null ||
      payScheduleId != null;

  /// The same dates as [o]: how often, from where, and the weekend rule.
  bool sameRepeat(CategoryPlan o) =>
      due == o.due &&
      everyMonths == o.everyMonths &&
      everyDays == o.everyDays &&
      _sameDates(onDates, o.onDates) &&
      _sameInts(monthDays, o.monthDays) &&
      payScheduleId == o.payScheduleId &&
      daysAfterPay == o.daysAfterPay &&
      weekend == o.weekend &&
      _sameInts(weekdays, o.weekdays) &&
      nth == o.nth &&
      nthWeekday == o.nthWeekday &&
      endDate == o.endDate &&
      endCount == o.endCount;

  static bool _sameInts(List<int>? a, List<int>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameDates(List<(int, int)>? a, List<(int, int)>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// [PlanKind.each]: what's left when a period ends stays in the
  /// category. False sends it back to the money not assigned; what's
  /// overspent carries either way.
  final bool rollover;

  /// [PlanKind.each]: the money goes out within the period it's assigned
  /// in (groceries, gas, household), so the forecast takes it out of the
  /// account a day at a time. False is money built up for something later
  /// (car repairs, a new fridge), which the forecast leaves alone: it sits
  /// in the account until a bill or a row spends it (v25, #404). Nothing
  /// about [rollover] decides this: that answer is about what wasn't
  /// spent.
  final bool spentEach;

  /// [PlanKind.each] that carries over: once the category holds this
  /// much, the plan stops asking until some is spent. Null: no cap.
  final int? upTo;

  /// [PlanKind.byDate]: the account the bill is paid from. With one, the
  /// bill is kept scheduled there, so that account's forecast counts it.
  final int? paidFrom;

  /// [PlanKind.each]: what one of its own periods asks for in place of
  /// [amount], by the day that period starts (#100, "Just for December").
  /// 0 skips it. The plan goes back to [amount] after.
  final Map<DateTime, int> once;

  /// What its own period starting [start] asks for.
  int amountIn(DateTime start) => once[start] ?? amount;

  static bool _sameOnce(Map<DateTime, int> a, Map<DateTime, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  /// This plan as [id]'s: the phone works a plan out for a stand-in
  /// category, and the ledger's own gets it under its own id (#528). With
  /// [once], its own periods' amounts are those (a program's Just for, #801).
  CategoryPlan forCategory(int id, {Map<DateTime, int>? once}) => CategoryPlan(
    categoryId: id,
    kind: kind,
    amount: amount,
    start: start,
    due: due,
    everyMonths: everyMonths,
    everyDays: everyDays,
    onDates: onDates,
    monthDays: monthDays,
    payScheduleId: payScheduleId,
    daysAfterPay: daysAfterPay,
    weekend: weekend,
    weekdays: weekdays,
    nth: nth,
    nthWeekday: nthWeekday,
    endDate: endDate,
    endCount: endCount,
    rollover: rollover,
    spentEach: spentEach,
    upTo: upTo,
    paidFrom: paidFrom,
    once: once ?? this.once,
  );

  @override
  bool operator ==(Object other) =>
      other is CategoryPlan &&
      other.categoryId == categoryId &&
      other.kind == kind &&
      other.amount == amount &&
      other.start == start &&
      sameRepeat(other) &&
      other.rollover == rollover &&
      other.spentEach == spentEach &&
      other.upTo == upTo &&
      other.paidFrom == paidFrom &&
      _sameOnce(other.once, once);

  @override
  int get hashCode => Object.hash(
    categoryId,
    kind,
    amount,
    start,
    due,
    everyMonths,
    everyDays,
    onDates?.length,
    monthDays?.length,
    payScheduleId,
    daysAfterPay,
    weekend,
    rollover,
    spentEach,
    upTo,
    paidFrom,
  );
}

class LedgerData {
  LedgerData({
    required List<AccountInfo> accounts,
    required this.txns,
    this.reconciliations = const [],
    this.paySchedules = const [],
    this.payeeRules = const [],
    this.stoppedPaySchedules = const [],
    this.prefs = const {},
    this.deletedWithCards = const [],
    this.budgetAmounts = const [],
    List<CategoryPlan> plans = const [],
    this.paidFrom = const {},
    List<BudgetInfo> otherBudgets = const [],
    bool holdCurrencies = true,
  }) : accounts = {for (final a in accounts) a.id: a},
       budgets = [
         BudgetInfo.first(prefs[BudgetListKeys.firstName]),
         ...([...otherBudgets]..sort((a, b) {
           final o = a.sortOrder.compareTo(b.sortOrder);
           return o != 0 ? o : a.id!.compareTo(b.id!);
         })),
       ],
       plans = {for (final p in plans) p.categoryId: p} {
    // Amounts tell two currencies with one symbol apart only while both
    // are held: the whole ledger's, never one budget's view of it.
    if (!holdCurrencies) return;
    Currency.hold({
      for (final a in accounts)
        if (a.isBalanceSheet && !a.deleted) a.currency,
    });
  }

  /// The ledger's budgets, the first one first (#675): it has a null id,
  /// and the others follow in the order they were made.
  final List<BudgetInfo> budgets;

  /// The accounts and categories in budget [id] (null: the first), deleted
  /// ones included, as [accounts] has them.
  Iterable<AccountInfo> inBudget(int? id) =>
      accounts.values.where((a) => a.budgetId == id);

  /// This ledger as the budget [viewing] shows counts it (#675, piece 3):
  /// [viewOfBudget] of that budget. With nothing viewed (the data layer,
  /// the phone until piece 5), the first: budgets are never added together.
  LedgerData budgetView() => viewOfBudget(viewing?.id);

  /// This ledger as budget [id] (null: the first) counts it, for its Budget
  /// page, its sum and its setup: its own accounts and categories, with
  /// the Income category and the ledger's own (opening balances, currency
  /// exchange) that every budget shares; the rows that touch one of its
  /// accounts or categories, each with only its own sides, so a transfer to
  /// another budget's account is money gone from this one's; their
  /// amounts, plans, pay and reconciles; and its own settings
  /// ([BudgetListKeys.own]) under the keys the first budget's are kept by,
  /// so everything that reads them counts one budget without knowing there
  /// are others. A ledger with one budget is itself, unless it had another
  /// that was deleted with its accounts (#933): the money sent to it left,
  /// and the money that came from it came in, and both still count so.
  LedgerData viewOfBudget(int? id) {
    if (_viewOf case final v? when v.id == id) return this;
    if (id == null && budgets.length < 2 && !_hadOthers) return this;
    return _views[id] ??= _view(id);
  }

  late final _hadOthers = accounts.values.any((a) => a.budgetId != null);

  /// Each budget's view, made once: a ledger's rows don't change.
  final _views = <int?, LedgerData>{};

  LedgerData _view(int? id) {
    bool shared(AccountInfo a) =>
        a.type == AccountType.income || a.type == AccountType.equity;
    bool owned(AccountInfo? a) => a != null && !shared(a) && a.budgetId == id;
    bool kept(AccountInfo? a) => a != null && (shared(a) || a.budgetId == id);
    final income = accounts.values
        .where((a) => a.type == AccountType.income && !a.deleted)
        .firstOrNull
        ?.id;
    // Money moved into another budget's account is spent here, under the
    // category picked for it or none yet; money moved in from one is
    // Income here, as a paycheck is (owner's pick, #675 piece 4). Only
    // this budget's side stays, with what it counts as beside it, so the
    // exchange between currencies drops out too.
    TxnData counted(TxnData t) {
      final spentAs = spentAsOf(t);
      return t.withEntries([
        for (final e in t.entries)
          if (owned(accounts[e.accountId])) ...[
            e,
            if (!accounts[e.accountId]!.deleted)
              if (e.amount < 0 || income != null)
                EntryData(
                  id: -e.id,
                  accountId: e.amount < 0
                      ? spentAs ?? notYetCategorizedId
                      : income!,
                  amount: -e.amount,
                  currency: e.currency,
                  cleared: e.cleared,
                ),
          ],
      ]);
    }

    List<TxnData> viewed(List<TxnData> txns) => [
      for (final t in txns)
        if (t.entries.any((e) => owned(accounts[e.accountId])))
          if (betweenBudgets(t))
            counted(t)
          else if (t.entries.every((e) => kept(accounts[e.accountId])))
            t
          else
            t.withEntries([
              for (final e in t.entries)
                if (kept(accounts[e.accountId])) e,
            ]),
    ];
    final viewTxns = viewed(txns);
    final loose = viewTxns.any(
      (t) => t.entries.any((e) => e.accountId == notYetCategorizedId),
    );
    final view = LedgerData(
      accounts: [
        for (final a in accounts.values)
          if (kept(a)) a,
        if (loose)
          AccountInfo(
            id: notYetCategorizedId,
            name: 'Not categorized',
            type: AccountType.expense,
            deleted: true,
            budgetId: id,
          ),
      ],
      txns: viewTxns,
      deletedWithCards: viewed(deletedWithCards),
      reconciliations: [
        for (final r in reconciliations)
          if (owned(accounts[r.accountId])) r,
      ],
      paySchedules: [
        for (final p in paySchedules)
          if (owned(accounts[p.accountId])) p,
      ],
      stoppedPaySchedules: [
        for (final p in stoppedPaySchedules)
          if (owned(accounts[p.accountId])) p,
      ],
      payeeRules: payeeRules,
      prefs: id == null
          ? prefs
          : {
              for (final e in prefs.entries)
                if (!BudgetListKeys.isOwn(e.key))
                  if (e.key.startsWith('budgets.$id.'))
                    e.key.substring('budgets.$id.'.length): e.value
                  else
                    e.key: e.value,
            },
      budgetAmounts: [
        for (final b in budgetAmounts)
          if (owned(accounts[b.categoryId])) b,
      ],
      paidFrom: {
        for (final e in paidFrom.entries)
          if (owned(accounts[e.key])) e.key: e.value,
      },
      plans: [
        for (final p in plans.values)
          if (owned(accounts[p.categoryId])) p,
      ],
      otherBudgets: [
        for (final b in budgets)
          if (!b.isFirst) b,
      ],
      holdCurrencies: false,
    );
    return view
      ..viewing = (id: id)
      .._viewOf = (id: id)
      ..billsDeleted = billsDeleted;
  }

  /// The budget this is [viewOfBudget] of; null for a whole ledger.
  ({int? id})? _viewOf;

  List<BudgetInfo> get _others => [
    for (final b in budgets)
      if (!b.isFirst) b,
  ];

  /// A copy made from [from] shows what it showed.
  void _carry(LedgerData from) {
    viewing = from.viewing;
    _viewOf = from._viewOf;
    billsDeleted = from.billsDeleted;
  }

  /// The rows deleted that had been entered as paying a plan's bill (#924),
  /// by row, its category and its date: nothing schedules that bill again.
  List<({int row, int category, DateTime date})> billsDeleted = const [];

  /// By spending category, the account it's paid from (#180): its bills
  /// are scheduled there and its forecast spending comes out of it. Any
  /// account in its currency may pay it.
  final Map<int, int> paidFrom;

  /// Each spending category's plan, by category (rule 27).
  final Map<int, CategoryPlan> plans;

  /// What's been put into each spending category, by period (rule 26).
  final List<BudgetAmount> budgetAmounts;

  /// The user's small settings by key, such as the Savings answers.
  final Map<String, String> prefs;

  /// Active pay schedules (rule 24).
  final List<PaySchedule> paySchedules;

  /// The payees the app remembers a category for, deleted ones left out.
  final List<PayeeRuleInfo> payeeRules;

  /// Stopped ones: their overdue paydays are still estimates.
  final List<PaySchedule> stoppedPaySchedules;

  /// A pay schedule by id, stopped ones included; null for none.
  PaySchedule? payScheduleById(int? id) => _schedulesById[id];

  late final Map<int, PaySchedule> _schedulesById = {
    for (final p in [...stoppedPaySchedules, ...paySchedules]) p.id: p,
  };

  /// This ledger with [plan] as [categoryId]'s plan (none with null):
  /// what a plan being typed, or removed, would do before it's saved.
  LedgerData withPlan(int categoryId, CategoryPlan? plan) => LedgerData(
    accounts: accounts.values.toList(),
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: budgetAmounts,
    paidFrom: paidFrom,
    plans: [
      for (final p in plans.values)
        if (p.categoryId != categoryId) p,
      ?plan,
    ],
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// This ledger with [more] among its rows: a payment that is still to
  /// come and has no row of its own.
  LedgerData withRows(List<TxnData> more) => LedgerData(
    accounts: accounts.values.toList(),
    txns: [...txns, ...more],
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: budgetAmounts,
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// This ledger with [more] among its settings: what one of them would do
  /// before it's saved.
  LedgerData withPrefs(Map<String, String> more) => LedgerData(
    accounts: accounts.values.toList(),
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: {...prefs, ...more},
    budgetAmounts: budgetAmounts,
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// This ledger without [categories]' amounts dated [start]–[end]: what
  /// clearing that period's Assigned would leave (#100), worked out before
  /// it's done.
  LedgerData withoutAmounts(
    Set<int> categories,
    DateTime start,
    DateTime end,
  ) => LedgerData(
    accounts: accounts.values.toList(),
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: [
      for (final b in budgetAmounts)
        if (!categories.contains(b.categoryId) ||
            b.date.isBefore(dateOnly(start)) ||
            b.date.isAfter(dateOnly(end)))
          b,
    ],
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// This ledger with [category] in it: a category not made yet, so the
  /// window that's making it can draw its row as it will read.
  /// [payingAccount] previews a change of Paid from without saving it.
  LedgerData withCategory(AccountInfo category, {int? payingAccount}) =>
      LedgerData(
        accounts: [
          for (final a in accounts.values)
            if (a.id != category.id) a,
          category,
        ],
        txns: txns,
        deletedWithCards: deletedWithCards,
        reconciliations: reconciliations,
        paySchedules: paySchedules,
        payeeRules: payeeRules,
        stoppedPaySchedules: stoppedPaySchedules,
        prefs: prefs,
        budgetAmounts: budgetAmounts,
        paidFrom: payingAccount == null
            ? paidFrom
            : {...paidFrom, category.id: payingAccount},
        plans: plans.values.toList(),
        otherBudgets: _others,
        holdCurrencies: _viewOf == null,
      ).._carry(this);

  /// This ledger with the app's Income category called [name]: the word
  /// for it in the user's language, so menus, rows and typed names all use
  /// it.
  LedgerData withIncomeNamed(String name) => LedgerData(
    accounts: [
      for (final a in accounts.values)
        if (a.isIncome)
          AccountInfo(
            id: a.id,
            name: name,
            type: a.type,
            sortOrder: a.sortOrder,
            archived: a.archived,
            deleted: a.deleted,
            currency: a.currency,
          )
        else
          a,
    ],
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: budgetAmounts,
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// The app's one income category (rule 30); null in a ledger built
  /// without one.
  late final AccountInfo? income = accounts.values
      .where((a) => a.isIncome && !a.deleted)
      .firstOrNull;

  /// The schedule the budget runs by, or null for calendar months.
  /// Each budget runs by its own (#675): the one [viewing] shows, else the
  /// first.
  PaySchedule? get periodSchedule => paySchedules
      .where(
        (p) =>
            p.definesPeriod && accounts[p.accountId]?.budgetId == viewing?.id,
      )
      .firstOrNull;

  /// This ledger with [more] amounts added: what a write would leave,
  /// worked out before it's done (#468).
  LedgerData withAmounts(List<BudgetAmount> more) => LedgerData(
    accounts: accounts.values.toList(),
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: paySchedules,
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: [...budgetAmounts, ...more],
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  /// This ledger as the Budget page sees it by [schedule]'s pay periods
  /// (by month with null): what a paycheck asks, worked out from the
  /// month's page.
  LedgerData viewedBy(PaySchedule? schedule) => LedgerData(
    accounts: accounts.values.toList(),
    txns: txns,
    deletedWithCards: deletedWithCards,
    reconciliations: reconciliations,
    paySchedules: [
      for (final p in paySchedules) p.withDefinesPeriod(p.id == schedule?.id),
    ],
    payeeRules: payeeRules,
    stoppedPaySchedules: stoppedPaySchedules,
    prefs: prefs,
    budgetAmounts: budgetAmounts,
    paidFrom: paidFrom,
    plans: plans.values.toList(),
    otherBudgets: _others,
    holdCurrencies: _viewOf == null,
  ).._carry(this);

  final Map<int, AccountInfo> accounts;
  final List<TxnData> txns;

  /// The rows that were deleted with a credit card or loan, as the ledger
  /// keeps them. They show nowhere; [paidOffCards]' still count as spent.
  final List<TxnData> deletedWithCards;
  final List<Reconciliation> reconciliations;

  /// Deleted cards whose purchases still count as spent, and whose payments
  /// count as they did (#890, the owner's pick, 2026-12-26): those a bank or
  /// cash account still here paid off, for that money did leave. A card that
  /// still owed counts nowhere, as before, and so does one deleted as a
  /// mistake (a second copy, or a bank account set up as a card), whose
  /// money came from rows of its own; or one whose bank went first, taking
  /// what it held out of the budget.
  late final Set<int> paidOffCards = () {
    if (deletedWithCards.isEmpty) return const <int>{};
    final owes = <int, int>{}, paid = <int, int>{};
    final bought = <int>{};
    bool category(EntryData e) {
      final a = accounts[e.accountId];
      return a != null &&
          a.type == AccountType.expense &&
          !uncategorizedNames.contains(a.name);
    }

    for (final t in [...txns, ...deletedWithCards]) {
      if (t.scheduled) continue;
      for (final e in t.entries) {
        final a = accounts[e.accountId];
        if (a == null || !a.deleted || !a.isOwed) continue;
        if (e.amount < 0) {
          owes[a.id] = (owes[a.id] ?? 0) - e.amount;
          if (t.entries.any(
            (x) =>
                x.amount > 0 &&
                accounts[x.accountId]?.type == AccountType.expense,
          )) {
            bought.add(a.id);
          }
        } else if (t.entries.any((x) {
          final from = accounts[x.accountId];
          return x.amount < 0 &&
              from != null &&
              from.type == AccountType.asset &&
              !from.deleted;
        })) {
          paid[a.id] = (paid[a.id] ?? 0) + e.amount;
        } else if (t.entries.any(
          (x) =>
              x.amount < 0 &&
              (category(x) ||
                  accounts[x.accountId]?.type == AccountType.equity &&
                      accounts[x.accountId]?.name == balanceAdjustmentsName),
        )) {
          // A refund, or a reconcile that found it owed less.
          owes[a.id] = (owes[a.id] ?? 0) - e.amount;
        }
      }
    }
    return {
      for (final id in bought)
        if ((paid[id] ?? 0) >= owes[id]!) id,
    };
  }();

  /// [txns], and [paidOffCards]' own rows with them: what the budget and
  /// Reports count from.
  late final List<TxnData> txnsWithPaidOffCards = paidOffCards.isEmpty
      ? txns
      : [
          ...txns,
          for (final t in deletedWithCards)
            if (t.entries.any((e) => paidOffCards.contains(e.accountId))) t,
        ];

  late final Set<int> _deletedRows = {for (final t in deletedWithCards) t.id};

  /// [accountId]'s opening balance when a row dated [date] is one it
  /// already holds (owner, 2026-10-23): on or before the day the balance
  /// was true for ([openingAsOfKey]), unless its [time] says it came after
  /// the balance was typed ([openingHolds]), and not locked by a reconcile.
  /// Null otherwise.
  RegisterRow? openingHolding(int accountId, DateTime date, {String? time}) {
    final o = registerFor(accountId).posted
        .where(
          (r) =>
              r.kind == RowKind.opening &&
              r.equity == AppEquity.openingBalances,
        )
        .firstOrNull;
    if (o == null || o.locked) return null;
    final day = openingAsOf(prefs[openingAsOfKey(accountId)], o.txnId, o.date);
    final typed = openingTypedAt(
      prefs[openingTypedKey(accountId)],
      o.txnId,
      day,
    );
    return openingHolds(day, typed, date: date, time: time) ? o : null;
  }

  /// [accountId]'s opening balance, and what was taken out of it for row
  /// [transactionId], when it was and the balance isn't locked by a
  /// reconcile since. Null otherwise.
  ({RegisterRow opening, int taken})? openingTook(
    int accountId,
    int transactionId,
  ) {
    final o = registerFor(accountId).posted
        .where(
          (r) =>
              r.kind == RowKind.opening &&
              r.equity == AppEquity.openingBalances,
        )
        .firstOrNull;
    if (o == null || o.locked) return null;
    final taken = openingTaken(prefs[openingTakenKey(accountId)], o.txnId);
    return switch (taken[transactionId]) {
      final t? => (opening: o, taken: t),
      null => null,
    };
  }

  /// The budget the computer's screen shows (#675), set by the screen after
  /// each load: [balanceSheetAccounts], [openAccounts], [categories] and the
  /// lists built on them are that budget's (`(id: null)`, the first). Null,
  /// as every load starts: every budget, which is what the data layer, the
  /// backups and the phone read. [accounts] always holds every account, so
  /// a row that names another budget's account (paying yourself) still
  /// finds it.
  ({int? id})? viewing;

  /// Whether [a] is in the budget [viewing] shows. The one Income category
  /// is every budget's.
  bool _shown(AccountInfo a) =>
      viewing == null || a.isIncome || a.budgetId == viewing!.id;

  /// Every account that still exists, archived ones included: net worth.
  List<AccountInfo> get balanceSheetAccounts =>
      accounts.values
          .where((a) => a.isBalanceSheet && !a.deleted && _shown(a))
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  /// The accounts in use in every budget, whatever [viewing] shows: where a
  /// transfer can go, since paying yourself moves money from one budget's
  /// account into another's (#675).
  List<AccountInfo> get openAccountsInEveryBudget =>
      accounts.values
          .where((a) => a.isBalanceSheet && !a.deleted && !a.archived)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  /// The accounts in use: the sidebar, transfers and Move to.
  List<AccountInfo> get openAccounts =>
      balanceSheetAccounts.where((a) => !a.archived).toList();

  List<AccountInfo> get archivedAccounts =>
      balanceSheetAccounts.where((a) => a.archived).toList();

  /// Categories in use: the menus and the entry row.
  List<AccountInfo> get categories =>
      accounts.values
          .where((a) => a.isCategory && !a.archived && !a.deleted && _shown(a))
          .toList()
        ..sort(_byName);

  /// Every category a row can still be filed under, archived included: the
  /// entry row knows them all and lists only [categories].
  List<AccountInfo> get knownCategories => [
    ...categories,
    ...archivedCategories,
  ];

  List<AccountInfo> get archivedCategories =>
      accounts.values
          .where((a) => a.isCategory && a.archived && !a.deleted && _shown(a))
          .toList()
        ..sort(_byName);

  /// How many live rows use each category (posted, and scheduled apart),
  /// and the latest posted date: what decides whether to keep, merge or
  /// archive it.
  late final Map<int, CategoryUsage> categoryUsage = () {
    final out = <int, CategoryUsage>{};
    for (final t in txns) {
      for (final id in {
        for (final e in t.entries)
          if (accounts[e.accountId]!.isCategory) e.accountId,
      }) {
        final u = out[id] ?? (rows: 0, scheduled: 0, last: null);
        final last = u.last;
        out[id] = t.scheduled
            ? (rows: u.rows, scheduled: u.scheduled + 1, last: last)
            : (
                rows: u.rows + 1,
                scheduled: u.scheduled,
                last: last != null && !t.date.isAfter(last) ? last : t.date,
              );
      }
    }
    return out;
  }();

  /// What deleting [accountId] takes with it, worked out the way the
  /// database does it: every row that is only its own goes; a transfer with
  /// another account stays on that account.
  AccountDeletePreview deletePreview(int accountId) {
    var rows = 0, reconciled = 0;
    final kept = <int, int>{};
    final keptScheduled = <({String on, DateTime date})>[];
    for (final t in txns) {
      final mine = t.entries.where((e) => e.accountId == accountId);
      if (mine.isEmpty) continue;
      final others = {
        for (final e in t.entries)
          if (e.accountId != accountId) accounts[e.accountId]!,
      }.where((a) => a.isBalanceSheet && !a.deleted).toList();
      if (others.isEmpty) {
        rows++;
        if (mine.any((e) => e.cleared == Cleared.reconciled)) reconciled++;
      } else {
        for (final a in others) {
          kept[a.id] = (kept[a.id] ?? 0) + 1;
          if (t.scheduled) keptScheduled.add((on: a.name, date: t.date));
        }
      }
    }
    keptScheduled.sort((a, b) => a.date.compareTo(b.date));
    return (
      rows: rows,
      reconciled: reconciled,
      keptOn: {for (final e in kept.entries) accounts[e.key]!: e.value},
      keptScheduled: keptScheduled,
      usedBy: [
        for (final p in paySchedules)
          if (p.accountId == accountId)
            p.name ?? accounts[p.categoryId]?.name ?? '',
        for (final c in paidFrom.keys)
          if (paidFrom[c] == accountId)
            if (accounts[c] case final a? when !a.deleted && !a.archived)
              a.name,
      ],
    );
  }

  // LedgerData is rebuilt on every database change and never mutated, so
  // what the screen asks for on each rebuild (every keystroke in search) is
  // worked out once per account and kept.
  final _balances = <int, int>{};
  final _summaries = <int, AccountSummary>{};
  final _registers =
      <int, ({List<RegisterRow> posted, List<RegisterRow> scheduled})>{};
  final _latest = <(int, bool), Reconciliation?>{};
  late final Map<int, Reconciliation> _reconciliationsById = {
    for (final r in reconciliations) r.id: r,
  };

  /// Reconciles that locked at least one entry.
  late final Set<int> _usedReconciliations = {
    for (final t in txns)
      for (final e in t.entries)
        if (e.reconciliationId != null) e.reconciliationId!,
  };

  int balanceOf(int accountId) => _balances.putIfAbsent(accountId, () {
    var sum = 0;
    for (final t in txns) {
      if (t.scheduled) continue;
      for (final e in t.entries) {
        if (e.accountId == accountId) sum += e.amount;
      }
    }
    return sum;
  });

  /// [accountId]'s most recent reconcile; with [lockedRows], the most recent
  /// that locked any, which is the one taken back first.
  Reconciliation? latestReconciliation(
    int accountId, {
    bool lockedRows = false,
  }) => _latest.putIfAbsent((accountId, lockedRows), () {
    final recs =
        reconciliations
            .where(
              (r) =>
                  r.accountId == accountId &&
                  (!lockedRows || _usedReconciliations.contains(r.id)),
            )
            .toList()
          ..sort((a, b) {
            final c = a.statementDate.compareTo(b.statementDate);
            return c != 0 ? c : a.id.compareTo(b.id);
          });
    return recs.lastOrNull;
  });

  AccountSummary summaryFor(int accountId) =>
      _summaries.putIfAbsent(accountId, () => _summary(accountId));

  /// What [accountId]'s uncleared rows are held against; null for cash.
  UnclearedCheck? unclearedCheck(int accountId) {
    final account = accounts[accountId];
    if (account == null || account.isCash) return null;
    return (
      statement: latestReconciliation(accountId)?.statementDate,
      owed: account.isOwed,
    );
  }

  /// The balance kept under [statedBalanceKey] for [accountId] ([given] on
  /// [day]) against what its rows up to that day come to ([here]: every row
  /// here, typed or the bank's, since a typed one isn't missing), with the
  /// day of the newest row from a bank's file up to then (#700). Null with
  /// no balance kept, once either the rows or the cleared ones come to it,
  /// or once a reconcile reaches the day: the bank's statement has the
  /// last word.
  ({DateTime day, int given, int here, DateTime? lastBankDay})? statedApart(
    int accountId,
  ) {
    final kept = statedBalance(prefs[statedBalanceKey(accountId)]);
    if (kept == null || !accounts.containsKey(accountId)) return null;
    final reconciled = latestReconciliation(accountId)?.statementDate;
    if (reconciled != null && !reconciled.isBefore(kept.day)) return null;
    var here = 0, cleared = 0;
    DateTime? last;
    for (final t in txns) {
      final day = dateOnly(t.date);
      if (t.scheduled || day.isAfter(kept.day)) continue;
      for (final e in t.entries.where((e) => e.accountId == accountId)) {
        here += e.amount;
        if (e.cleared != Cleared.uncleared) cleared += e.amount;
        if (e.inBankFile && (last == null || day.isAfter(last))) last = day;
      }
    }
    if (here == kept.amount || cleared == kept.amount) return null;
    return (day: kept.day, given: kept.amount, here: here, lastBankDay: last);
  }

  AccountSummary _summary(int accountId) {
    var working = 0, cleared = 0, unclearedCount = 0;
    for (final t in txns) {
      if (t.scheduled) continue;
      for (final e in t.entries.where((e) => e.accountId == accountId)) {
        working += e.amount;
        if (e.cleared == Cleared.uncleared) unclearedCount++;
        if (e.cleared != Cleared.uncleared) {
          cleared += e.amount;
        }
      }
    }
    return AccountSummary(
      working: working,
      cleared: cleared,
      unclearedCount: unclearedCount,
      reconciledOn: latestReconciliation(accountId)?.statementDate,
    );
  }

  /// The newest count of cash account [accountId] (#119): its day and what
  /// was counted. Null before the first.
  ({DateTime date, int counted})? lastCount(int accountId) {
    RegisterRow? last;
    for (final r in registerFor(accountId).posted) {
      if (r.counted == null) continue;
      if (last == null ||
          r.date.isAfter(last.date) ||
          (r.date == last.date && r.txnId > last.txnId)) {
        last = r;
      }
    }
    return last == null ? null : (date: last.date, counted: last.counted!);
  }

  /// What the bank should show on [date] if the cleared rows are right:
  /// cleared and reconciled entries dated on or before it.
  ({int balance, int toLock}) clearedThrough(int accountId, DateTime date) {
    var balance = 0, toLock = 0;
    final through = dateOnly(date);
    for (final t in txns) {
      if (t.scheduled || t.date.isAfter(through)) continue;
      for (final e in t.entries.where((e) => e.accountId == accountId)) {
        if (e.cleared == Cleared.uncleared) continue;
        balance += e.amount;
        if (e.cleared == Cleared.cleared) toLock++;
      }
    }
    return (balance: balance, toLock: toLock);
  }

  /// What the rows dated on or before [through] and not cleared yet come
  /// to, money in and out added up as amounts: the first thing to look at when a statement doesn't match.
  int unclearedThrough(int accountId, DateTime through) {
    final end = dateOnly(through);
    var sum = 0;
    for (final t in txns) {
      if (t.scheduled || t.date.isAfter(end)) continue;
      for (final e in t.entries) {
        if (e.accountId == accountId && e.cleared == Cleared.uncleared) {
          sum += e.amount.abs();
        }
      }
    }
    return sum;
  }

  /// A likely cause when a statement is [off] (statement minus cleared) from
  /// the rows cleared through [through]: one row whose amount is exactly the
  /// difference. Null when nothing matches, or when several do.
  ReconcileHint? reconcileHint(int accountId, DateTime through, int off) {
    if (off == 0) return null;
    final end = dateOnly(through);
    final found = <ReconcileHint>[];
    for (final t in txns) {
      if (t.scheduled) continue;
      for (final e in t.entries.where((e) => e.accountId == accountId)) {
        final after = t.date.isAfter(end);
        final ReconcileCause? cause = switch (e.cleared) {
          // Clearing it would close the gap.
          Cleared.uncleared when !after && e.amount == off =>
            ReconcileCause.notCleared,
          // Cleared, but dated after the statement, so not counted.
          Cleared.cleared when after && e.amount == off =>
            ReconcileCause.datedAfter,
          // Cleared here, but not at the bank yet (or entered twice).
          Cleared.cleared when !after && e.amount == -off =>
            ReconcileCause.clearedEarly,
          _ => null,
        };
        if (cause != null) {
          found.add((txnId: t.id, date: t.date, row: _row(t, e), cause: cause));
        }
      }
    }
    return found.length == 1 ? found.single : null;
  }

  /// Posted rows oldest first with running balances, and scheduled rows
  /// soonest first (their balance is projected on from the working balance).
  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) registerFor(
    int accountId,
  ) => _registers.putIfAbsent(accountId, () => _register(accountId));

  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) _register(
    int accountId,
  ) {
    final posted = <RegisterRow>[];
    final scheduled = <RegisterRow>[];
    for (final t in txns) {
      for (final e in t.entries.where((e) => e.accountId == accountId)) {
        (t.scheduled ? scheduled : posted).add(_row(t, e));
      }
    }
    int byDate(RegisterRow a, RegisterRow b) => registerOrder(a, b);

    posted.sort(byDate);
    scheduled.sort(byDate);
    var bal = 0, clr = 0;
    final withBal = List<RegisterRow>.unmodifiable([
      for (final r in posted)
        r.withBalance(
          bal += r.amount,
          clearedTotal: r.cleared == Cleared.uncleared ? clr : clr += r.amount,
        ),
    ]);
    // Kept and handed out on every rebuild, so nobody may reorder them.
    final projected = List<RegisterRow>.unmodifiable([
      for (final r in scheduled) r.withBalance(bal += r.amount),
    ]);
    return (posted: withBal, scheduled: projected);
  }

  /// Every account's rows in one list (All accounts), oldest first. A
  /// transfer shows once, from the side the money leaves. With [categoryId],
  /// only rows filed (wholly or as a split line) under that category.
  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) registerAll({
    int? categoryId,
  }) => _allRegisters.putIfAbsent(categoryId, () => _registerAll(categoryId));

  final _allRegisters =
      <int?, ({List<RegisterRow> posted, List<RegisterRow> scheduled})>{};

  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) _registerAll(
    int? categoryId,
  ) {
    final posted = <RegisterRow>[];
    final scheduled = <RegisterRow>[];
    final category = accounts[categoryId];
    for (final t in txns) {
      // A transfer between budgets counts in the category it's spent under
      // on the side it leaves, and in Income on the side it comes into
      // (#675, piece 4): listed there from that side only.
      var sign = 0;
      if (categoryId != null &&
          !t.entries.any((e) => e.accountId == categoryId)) {
        // An exchange spent from a category is listed there, from the side
        // the money leaves (#497).
        if (category == null || !(betweenBudgets(t) || exchangeSpends(t))) {
          continue;
        }
        if (category.isIncome) {
          if (!betweenBudgets(t)) continue;
          sign = 1;
        } else if (spentAsOf(t) == categoryId) {
          sign = -1;
        } else {
          continue;
        }
      }
      // An open account's side before an archived one's (it has no register
      // to edit it from), then the side money leaves.
      final sides =
          t.entries.where((e) {
            final a = accounts[e.accountId]!;
            // The open budget's accounts only (#675): paying yourself shows
            // in each budget from its own side.
            return a.isBalanceSheet &&
                !a.deleted &&
                _shown(a) &&
                (sign == 0 || e.amount.sign == sign);
          }).toList()..sort((a, b) {
            final x = accounts[a.accountId]!.archived ? 1 : 0;
            final y = accounts[b.accountId]!.archived ? 1 : 0;
            return x != y ? x - y : a.amount.compareTo(b.amount);
          });
      if (sides.isEmpty) continue;
      var row = _row(t, sides.first);
      // A transfer shows once, so it shows the side least settled: a card
      // payment that left the bank but hasn't reached the card reads
      // uncleared, and clearing it clears the card's side.
      if (sides.length == 2 && !t.scheduled) {
        final other = sides[1];
        if (other.cleared.index < row.cleared.index) {
          row = row.withSide(
            entryId: other.id,
            cleared: other.cleared,
            clearedIn: accounts[other.accountId]!.name,
            // The bank stays if either side's file has it (#557).
            inBankFile: other.inBankFile || row.inBankFile,
            bankDay: other.inBankFile ? other.bankDay : row.bankDay,
            bankAmount: other.inBankFile ? other.bankAmount : row.bankAmount,
          );
        }
      }
      (t.scheduled ? scheduled : posted).add(row);
    }
    int byDate(RegisterRow a, RegisterRow b) => registerOrder(a, b);

    return (
      posted: List.unmodifiable(posted..sort(byDate)),
      scheduled: List.unmodifiable(scheduled..sort(byDate)),
    );
  }

  /// What's filed under [categoryId], posted rows only, in each currency it
  /// has (never added across them): spent for spending (positive), received
  /// for income (positive). MNT alone when there's nothing.
  Map<Currency, int> categoryTotals(
    int categoryId, {
    DateTime? from,
    DateTime? to,
  }) {
    final sums = <Currency, int>{};
    for (final t in countedTxns) {
      // Only rows that show: this is said over the rows themselves.
      if (t.scheduled || _deletedRows.contains(t.id)) continue;
      if (from != null && t.date.isBefore(from)) continue;
      if (to != null && t.date.isAfter(to)) continue;
      for (final e in t.entries) {
        if (e.accountId == categoryId) {
          sums[e.currency] = (sums[e.currency] ?? 0) + e.amount;
        }
      }
    }
    final income = accounts[categoryId]?.isIncome ?? false;
    if (sums.isEmpty) return {Currency.mnt: 0};
    return {
      for (final c in Currency.values)
        if (sums[c] case final v?) c: income ? -v : v,
    };
  }

  /// What the accounts in [of] hold, by currency (net worth, and archived
  /// money in it). Each currency on its own; a currency nobody holds is left
  /// out, and MNT stands alone when there are none.
  Map<Currency, int> balancesByCurrency(Iterable<AccountInfo> of) {
    final out = <Currency, int>{};
    for (final a in of) {
      out[a.currency] = (out[a.currency] ?? 0) + balanceOf(a.id);
    }
    if (out.isEmpty) return {Currency.mnt: 0};
    return {for (final c in Currency.values) c: ?out[c]};
  }

  /// The hidden account a transfer between currencies passes through.
  late final int? _exchangeId = accounts.values
      .where(
        (a) => a.type == AccountType.equity && a.name == currencyExchangeName,
      )
      .firstOrNull
      ?.id;

  /// A transfer between currencies (it passes through the exchange account).
  bool isExchange(TxnData t) =>
      _exchangeId != null && t.entries.any((e) => e.accountId == _exchangeId);

  /// Whether [t] moves money from one budget's account into another's
  /// (#675, piece 4): its sides, the exchange left out, are two accounts
  /// of different budgets.
  bool betweenBudgets(TxnData t) {
    final sides = [
      for (final e in t.entries)
        if (e.accountId != _exchangeId) accounts[e.accountId],
    ];
    return sides.length == 2 &&
        sides.every((a) => a != null && a.isBalanceSheet) &&
        sides[0]!.budgetId != sides[1]!.budgetId;
  }

  /// Money exchanged into another currency within one budget, with a
  /// category picked for it on its row ([spentAsKey], #497, owner's pick):
  /// money set aside in "Trip" and then changed into dollars is spent from
  /// Trip, not Exchanged, so Trip's Left goes down and the sum still adds
  /// up. Only the side the money leaves changes; the other currency still
  /// counts it as Exchanged in.
  bool exchangeSpends(TxnData t) =>
      isExchange(t) && !betweenBudgets(t) && spentAsOf(t) != null;

  /// [txns] as the budget, Reports and a category's totals count them: an
  /// exchange that [exchangeSpends] has its side through the exchange, in
  /// the currency the money leaves, under the category picked instead.
  late final List<TxnData> countedTxns = [
    for (final t in txnsWithPaidOffCards)
      if (exchangeSpends(t)) _spentExchange(t) else t,
  ];

  TxnData _spentExchange(TxnData t) {
    final category = spentAsOf(t)!;
    final c = accounts[category]!.currency;
    return t.withEntries([
      for (final e in t.entries)
        if (e.accountId == _exchangeId && e.amount > 0 && e.currency == c)
          EntryData(
            id: e.id,
            accountId: category,
            amount: e.amount,
            cleared: e.cleared,
            reconciliationId: e.reconciliationId,
            currency: e.currency,
          )
        else
          e,
    ]);
  }

  /// The category a transfer between budgets is spent under in the budget
  /// the money leaves ([spentAsKey]), while it is still one of that
  /// budget's spending categories in the money's currency; else null. An
  /// exchange within one budget has one only when picked
  /// ([exchangeSpends]).
  ///
  /// With none picked, a payment into a card or loan of another budget is
  /// spent under that card's payment category, when it is the budget's the
  /// money leaves (owner, 2026-12-03, #685: a card moved to Business keeps
  /// Household's "Visa payment", and Household's payments into it are
  /// spent under it, as before the move).
  int? spentAsOf(TxnData t) {
    final from = t.entries
        .where((e) => e.amount < 0 && e.accountId != _exchangeId)
        .firstOrNull;
    final leaves = accounts[from?.accountId];
    if (leaves == null || from == null) return null;
    bool fits(AccountInfo? c) =>
        c != null &&
        c.type == AccountType.expense &&
        !c.deleted &&
        c.budgetId == leaves.budgetId &&
        c.currency == from.currency;
    final picked = accounts[int.tryParse(prefs[spentAsKey(t.id)] ?? '')];
    if (fits(picked)) return picked!.id;
    // Money exchanged within one budget is spent only under the category
    // picked for it (#497); with none, it is Exchanged.
    if (!betweenBudgets(t)) return null;
    final into = t.entries
        .where((e) => e.amount > 0 && e.accountId != _exchangeId)
        .map((e) => accounts[e.accountId])
        .firstOrNull;
    if (into == null || !into.isOwed) return null;
    final card =
        accounts[int.tryParse(
          // BudgetKeys.loanPrefix, which imports this file.
          prefs['budget.loan.${into.id}'] ?? '',
        )];
    return fits(card) ? card!.id : null;
  }

  RegisterRow _row(TxnData t, EntryData e) {
    final others = t.entries
        .where((o) => o.id != e.id && o.accountId != _exchangeId)
        .toList();
    final exchanged = isExchange(t) && others.length == 1
        ? others.single
        : null;
    var kind = RowKind.simple;
    var payee = t.payee ?? '';
    var label = '';
    var incomeCategory = false;
    var otherClosed = false;
    int? categoryId;
    int? otherAccountId;
    String? deletedOther;
    AppEquity? equity;
    var lines = <SplitLine>[];

    if (others.length == 1) {
      final other = accounts[others.single.accountId]!;
      if (other.type == AccountType.equity) {
        kind = RowKind.opening;
        payee = payee.isEmpty ? 'Opening balance' : payee;
        label = other.name;
        equity = switch (other.name) {
          openingBalancesAccountName => AppEquity.openingBalances,
          balanceAdjustmentsName => AppEquity.adjustments,
          _ => null,
        };
      } else if (other.isBalanceSheet) {
        kind = RowKind.transfer;
        payee = other.label;
        otherAccountId = other.id;
        label = 'Transfer';
        if (other.deleted) deletedOther = other.name;
        // Not in the account lists, so the editor can't name it again.
        otherClosed = other.archived || other.deleted;
      } else {
        label = other.name;
        categoryId = other.id;
        incomeCategory = other.isIncome;
        // Pay set up with no "who from", and a bill a plan scheduled, are
        // named by their category.
        if (payee.isEmpty &&
            (t.payScheduleId != null || t.planCategoryId != null)) {
          payee = other.name;
        }
      }
    } else {
      kind = RowKind.split;
      // Split lines in this account's sign convention, so they sum to [amount].
      lines = [
        for (final o in others)
          (
            accountId: o.accountId,
            name: accounts[o.accountId]!.label,
            amount: -o.amount,
            deleted: accounts[o.accountId]!.deleted
                ? accounts[o.accountId]!.name
                : null,
          ),
      ];
      label = '${others.length} categories';
    }

    final rec = _reconciliationsById[e.reconciliationId];
    final between = kind == RowKind.transfer && betweenBudgets(t);
    // Money exchanged within one budget can be spent from a category on
    // the side it leaves (#497).
    final exchangeOut =
        kind == RowKind.transfer &&
        !between &&
        exchanged != null &&
        e.amount < 0;
    final spentAs = (between || exchangeOut) && e.amount < 0
        ? spentAsOf(t)
        : null;
    if (spentAs != null) label = accounts[spentAs]!.label;
    return RegisterRow(
      currency: accounts[e.accountId]!.isBalanceSheet
          ? accounts[e.accountId]!.currency
          : e.currency,
      otherAmount: exchanged?.amount,
      otherCurrency: exchanged?.currency,
      reconciledOn: rec?.statementDate,
      latestReconcile:
          rec != null &&
          latestReconciliation(e.accountId, lockedRows: true)?.id == rec.id,
      txnId: t.id,
      entryId: e.id,
      date: t.date,
      payee: payee,
      memo: t.memo ?? '',
      amount: e.amount,
      cleared: e.cleared,
      scheduled: t.scheduled,
      kind: kind,
      categoryLabel: label,
      categoryId: categoryId,
      otherAccountId: otherAccountId,
      splitLines: lines,
      txnPayee: t.payee,
      payName: t.scheduled && (t.payee ?? '').isEmpty
          ? _schedulesById[t.payScheduleId]?.name
          : null,
      incomeCategory: incomeCategory,
      otherClosed: otherClosed,
      deletedOther: deletedOther,
      equity: equity,
      accountId: e.accountId,
      payScheduleId: t.payScheduleId,
      // A plan's bill confirmed as a split is still that bill while one
      // of its lines is in the bill's category; once none is, it isn't.
      planCategoryId:
          kind == RowKind.split &&
              !lines.any((l) => l.accountId == t.planCategoryId)
          ? null
          : t.planCategoryId,
      madeHow: t.madeHow,
      madeOn: t.madeOn,
      bankPayee: t.bankPayee,
      time: t.time,
      counted: t.counted,
      inBankFile: e.inBankFile,
      bankDay: e.bankDay,
      bankAmount: e.bankAmount,
      betweenBudgets: between,
      exchangeOut: exchangeOut,
      spentAs: spentAs,
      estimate: switch (_schedulesById[t.payScheduleId]) {
        final p? when p.varies => p.amountOn(t.date),
        _ => null,
      },
      lockedIn: e.cleared == Cleared.reconciled
          ? null
          : others
                .where((o) => o.cleared == Cleared.reconciled)
                .map((o) => accounts[o.accountId]!)
                // A deleted account's statements no longer hold anything.
                .where((a) => a.isBalanceSheet && !a.deleted)
                .firstOrNull
                ?.name,
    );
  }
}
