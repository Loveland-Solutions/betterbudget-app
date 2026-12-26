// What a phone holds (ADR 0005): the Mac's snapshot of budgets and balances, and
// the entries made on phones that the Mac hasn't taken in yet. Pure Dart; the
// files these travel in aren't decided here.
import 'dart:convert';
import 'dart:math' show max;

import 'budget.dart';
import 'budget_amounts.dart'
    show AssignRoom, OnceAssigned, RoomIs, assignRoomOf, onceAssigned;
import 'forecast.dart' show goalStillExpected;
import 'income_ask.dart';
import 'ledger.dart';
import 'money.dart';
import 'pay.dart';
import 'payee_rules.dart';
import 'readiness.dart' show fundCategoryIds, isSafetyNet, savingsCurrency;
import 'row_ready.dart';
import 'setup.dart' show Walk, walkOf;
import 'sync.dart' show MadeHow;

/// What a phone files money in under when it is the app's one Income (rule
/// 30) and not a refund. A word, not the ledger's id for it: the ledger
/// makes its Income the first time it is wanted, so there may be none to
/// read yet.
const phoneIncomeId = 'income';

/// What a phone files money in under when it is one pay's paycheck (#187):
/// this, then the pay's id. The computer makes the row that pay's, so the
/// payday it stands for stops being expected. A computer too old to know
/// of it leaves the entry with the phone rather than filing it wrong.
const phonePayPrefix = 'pay:';

String phonePayId(int payId) => '$phonePayPrefix$payId';

/// The pay [id] names, or null when it isn't one.
int? phonePayOf(String id) => id.startsWith(phonePayPrefix)
    ? int.tryParse(id.substring(phonePayPrefix.length))
    : null;

/// What a phone entry shared over categories is filed under: its lines say
/// where the money went. A word no category or account has, so a computer
/// too old to know of splits leaves the entry with the phone rather than
/// filing it wrong.
const phoneSplitId = 'split';

/// One category of a phone entry shared over several: signed as the entry
/// is, the lines adding up to it.
typedef PhoneSplitLine = ({String categoryId, int amountMinor});

/// A repeating goal after a date (#425), as its Budget row says it: what's
/// [left] to spend from the date [goneBy], or what spending ran [over] it,
/// with the part [each], the one it [was] before that, and what it would
/// be [ifMoved] with what's left counted toward [next] now; [toward] is
/// what's saved for [next] (never below 0). [still] is what the forecast of
/// its Paid from account, [account], still expects spent of [goneBy]
/// (#819, [goalStillExpected]): "I'm done spending" is offered for it too.
typedef GoalAfter = ({
  CategoryPlan plan,
  DateTime goneBy,
  DateTime next,
  int left,
  int over,
  int each,
  int? was,
  int? ifMoved,
  int toward,
  int still,
  String account,
});

/// A spending category as the Mac last reported it.
class PhoneCategory {
  const PhoneCategory({
    required this.id,
    required this.name,
    required this.leftMinor,
    this.currency = Currency.mnt,
    this.paidFromId,
    this.recentPayees = const [],
    this.due,
    this.madeHere = false,
    this.transfer = false,
    this.plan,
    this.off = const {},
    this.group,
    this.note,
    this.onceMinor,
    this.usualMinor,
    this.payInto,
    this.type,
    this.outOfMonth = false,
    this.importance = Importance.mustHave,
    this.paysLoan,
    this.coverMinor = 0,
    this.coverMonth,
    this.assignedMinor = 0,
    this.spentMinor = 0,
    this.fromBeforeMinor = 0,
    this.plannedMinor,
    this.room = (most: 0, of: RoomIs.left),
    this.repeat,
    this.repeatAt,
    this.goal = false,
    this.saved = false,
    this.behind = false,
    this.ready,
    this.tone = RowTone.plain,
    this.askedMinor,
    this.towardMinor = 0,
    this.hadMinor = 0,
    this.paidOn,
    this.skipped = false,
    this.notPaid = false,
    this.needMinor = 0,
    this.planNeedMinor = 0,
    this.goalAfter,
    this.builtUp,
  });

  /// A payment or goal being saved for (#774, the computer's #764): how
  /// much of the whole payment is ready, for the bar and words on its
  /// Budget row. Null on any other row.
  final RowReady? ready;

  /// The ledger's answer to [buildingUp] (`isBuildingUp`); null on one
  /// made here, whose [plan] says it.
  final bool? builtUp;

  /// Built up for something later: what it holds isn't this month's to
  /// spend, and its row says so.
  bool get buildingUp =>
      builtUp ??
      (!saved && kind == CategoryType.fund && (plan?.rollover ?? true));

  /// What its amounts say about its plan, and what this period was to
  /// assign to it, as the computer's row has them (#856).
  final RowTone tone;
  final int? askedMinor;

  /// What has gone toward the payment or goal, spent since or not
  /// ([asideOf]).
  final int towardMinor;

  /// What it had this period to spend (`EnvelopeLine.had`), for its bar
  /// ([leftBarOf]), which counts what's left now, waiting entries too.
  final int hadMinor;

  /// This period's payment is made, on this day; or it is [skipped]. Said
  /// where its date stands, as the computer's row says it.
  final DateTime? paidOn;
  final bool skipped;

  /// Its date has gone by and no payment is in: the bar isn't full and
  /// there's no tick, which would read as done.
  final bool notPaid;

  /// What the row needs now: its plan's part not assigned yet, or what
  /// it's overspent (`needOf`). 0: nothing.
  final int needMinor;

  /// Of [needMinor], what is its plan's part (`planNeedOf`): Assign sets
  /// Assigned for that, and covers overspending otherwise.
  final int planNeedMinor;

  /// A repeating goal after a date (#425): the line under its row.
  final GoalAfter? goalAfter;

  /// How often a recurring payment comes, and where it sits in its group,
  /// for Budget's groups under Recurring payments as the computer has them
  /// (owner, 2026-12-02); null for any other category. Its own fields, not
  /// [plan], which only a category made here carries.
  final RepeatKey? repeat;
  final DateTime? repeatAt;

  /// A goal: dated, but not a recurring payment, so not in their groups or
  /// their total.
  final bool goal;

  /// The safety net: kept, not spent, so last on Budget under **Saved**.
  final bool saved;

  /// Short of what its plan needs by now (`EnvelopeLine.short`): a savings
  /// goal like this is listed first, as on the computer.
  final bool behind;

  /// The section it's in on Budget, as on the computer (#426): its [type],
  /// else worked out from what it carries (a phone's file before 0.89.0).
  CategoryType get kind =>
      type ??
      (goal
          ? CategoryType.goal
          : due != null || plan?.kind == PlanKind.byDate
          ? CategoryType.bill
          : plan != null && !plan!.spentEach
          ? CategoryType.fund
          : CategoryType.dayToDay);

  /// This period's Assigned and Spent as the budget read them when the
  /// snapshot was made (#528), for a row opened on Budget; [spentNow]
  /// counts the entries still waiting.
  final int assignedMinor;
  final int spentMinor;

  /// What it held when the period began (#672): above Assigned in a row
  /// opened on Budget, "From October", so the row adds up. 0 says nothing.
  final int fromBeforeMinor;

  /// What its plan asks this period, while some of that isn't assigned
  /// yet (#528): what Assign what's planned sets Assigned to. Null when
  /// there is nothing to assign.
  final int? plannedMinor;

  /// The most its Assign button gives, so that it never over-allocates
  /// (#858).
  final AssignRoom room;

  /// By a paycheck, what of its month's money lies outside this one, for
  /// a monthly category (#468, owner 2026-11-16: "Say it's ahead, not
  /// red"): spending past this paycheck's part that this still covers
  /// isn't overspent. 0 otherwise.
  final int coverMinor;

  /// That month (1–12), named in what's said; null with no cover.
  final int? coverMonth;

  /// Whether [left] is really short: past what its month still covers.
  // A repeating goal's run over is the next one's, worked out again: no
  // shortfall (#425).
  bool overAt(int left) => left + coverMinor + (goalAfter?.over ?? 0) < 0;

  /// The ledger's type for it (`typeOf`). Made here: the type its New
  /// category page picked (#429), for what its plan can't say: a goal, or
  /// a cost that comes up with no amount yet. Null from a phone before
  /// 0.89.0.
  final CategoryType? type;

  /// Made by Savings' Add a goal (#533): left out of a month of expenses
  /// when the phone's ledger takes it in, as the computer's Add a goal
  /// leaves it. Only while it waits to be taken in, which is at once; not
  /// kept in the phone's file.
  final bool outOfMonth;

  /// Made here: how important its New category page says it is (#901).
  /// Only while it waits to be taken in, as [outOfMonth]; not kept in the
  /// phone's file.
  final Importance importance;

  /// Made by the walkthrough's Add the bill that pays a credit card or
  /// loan (#475): that account's id, whose payments come out of this one
  /// once the phone's ledger takes it in, in the same undo. Only while it
  /// waits to be taken in, as [outOfMonth]; not kept in the phone's file.
  final int? paysLoan;

  /// A pay's paycheck, offered for money in as Income is (#187): the
  /// account the pay goes into, the only one it can come into.
  final String? payInto;

  /// Its group, a heading on Budget as on the computer (#100); none for
  /// a bill or the Safety net, which have their own places.
  final String? group;

  /// What was written about it on the computer, under its name.
  final String? note;

  /// This period has an amount of its own ("Just for September", #100):
  /// that amount, 0 when skipped, and the plan's usual one. Null otherwise.
  final int? onceMinor;
  final int? usualMinor;

  /// Made here: the plan its New category page set (its categoryId
  /// means nothing until the computer makes it), which the computer gives it when it comes in.
  final CategoryPlan? plan;

  /// Made here: the accounts in its currency it isn't paid from, by the
  /// ledger's id, as Paid from on the computer keeps them (rule 28).
  final Set<String> off;

  /// Not a category: another of the ledger's accounts, picked in the
  /// Category list to move money to it (cash from an ATM, a card paid).
  /// [id] is the account's.
  final bool transfer;

  /// Made on this phone and not in the ledger yet (owner, 2026-10-08: "in a
  /// pinch, if they're out of the house, they should be able to create a new
  /// category"). Nothing is assigned to it until that is done on the computer.
  final bool madeHere;

  /// The day the bill this category is saving for is due, when it has one
  /// and it isn't paid yet: its money is spoken for.
  final DateTime? due;

  final String id;
  final String name;

  /// The app's Income, or one pay of it, offered for money in: it holds no
  /// budget, so nothing is left in it or overspent.
  bool get isIncome => id == phoneIncomeId || payInto != null;

  /// What was left when the snapshot was made; below zero when overspent.
  final int leftMinor;
  final Currency currency;

  /// The account an entry here starts with: the category's Paid from, or the
  /// one its rows were last paid from. Null: the first account in its currency.
  final String? paidFromId;

  /// Payees of this category's rows, newest first, each once: offered
  /// first as a payee is typed.
  final List<String> recentPayees;
}

class PhoneAccount {
  const PhoneAccount({
    required this.id,
    required this.name,
    required this.balanceMinor,
    this.currency = Currency.mnt,
    this.owes = false,
    this.cash = false,
    this.opened = true,
    this.ahead = const [],
  });

  final String id;
  final String name;

  /// Rows dated after the day the copy was made, signed as [balanceMinor]
  /// is: a count leaves out those after its day, as the computer's does.
  final List<({DateTime date, int amountMinor})> ahead;

  /// Cash in hand (#119): counted, not reconciled.
  final bool cash;

  /// It has an opening balance. A count of one that hasn't, finding more
  /// than its rows, makes that its opening balance, as on the computer.
  final bool opened;

  /// The working balance; for a card or loan, what is owed, as a positive.
  final int balanceMinor;
  final Currency currency;

  /// A credit card or loan: its balance reads "Owed".
  final bool owes;
}

/// A pay set up on the computer, which the forecast expects (#187): a
/// phone offers it by name for money in.
class PhonePay {
  const PhonePay({required this.id, required this.accountId, this.name});

  /// [phonePayId] of the ledger's id.
  final String id;

  /// The account it goes into.
  final String accountId;

  /// What the person called it (or, from before every pay had one, who
  /// pays it); null when neither.
  final String? name;
}

/// One payday of the period for the Income page (#528): what is expected
/// or came, by its date, named as the computer's Income tab names its pay.
class PhonePayday {
  const PhonePayday({
    required this.date,
    required this.amount,
    required this.currency,
    required this.state,
    this.title,
    this.account = '',
    this.alone = true,
  });
  final DateTime date;
  final int amount;
  final Currency currency;
  final PaydayState state;

  /// What the person called the pay, else who pays it; null when neither,
  /// when the page says Income, or the account it goes into if [alone] is
  /// false (`payTitle`).
  final String? title;

  /// The account it is paid into.
  final String account;

  /// Whether this is the ledger's only pay.
  final bool alone;
}

/// What the phone's Income page shows besides the sum's own figures.
class PhoneIncome {
  const PhoneIncome({
    this.paydays = const [],
    this.waiting = const [],
    this.saidNone = false,
  });

  /// The period's paydays, by date.
  final List<PhonePayday> paydays;

  /// Money in this period still in Not categorized, which the sum's Income
  /// doesn't count: one amount per currency.
  final List<(Currency, int)> waiting;

  /// "I don't have regular income" was said on a computer.
  final bool saidNone;
}

class PhoneSnapshot {
  const PhoneSnapshot({
    required this.madeAt,
    required this.categories,
    required this.accounts,
    this.pays = const [],
    this.periodEnd,
    this.payees = const [],
    this.taken = const {},
    this.data,
    this.mine = const [],
    this.sums = const [],
    this.beforeMonth,
    this.budgetCurrency,
    this.income = const PhoneIncome(),
    this.walk,
    this.onItsOwn = false,
    this.catchingUp = false,
    this.differs = false,
  });

  /// This phone and another device have read the same changes and hold
  /// something differently ([FolderStanding.differs]).
  final bool differs;

  /// The figures are from the folder's whole ledger, up to a day old, while
  /// what was changed since is still coming (#865): a phone just set up.
  final bool catchingUp;

  /// The phone holds the only ledger, kept in no folder (#534): no line says
  /// when a computer's copy came, and nothing waits for a computer.
  final bool onItsOwn;

  /// The first steps after setup (#475), as the computer's Budget page
  /// shows them: null when this ledger isn't walked or the steps are done.
  final Walk? walk;

  /// The Income page's paydays and the money in waiting to be filed.
  final PhoneIncome income;

  /// The Budget page's sum for each currency worth showing, worked out as
  /// the computer's is so the phone's adds up the same (#528).
  final List<BudgetSum> sums;

  /// The month the period before this one began in, for "From October".
  final int? beforeMonth;

  /// The budget's own currency: its sum shows even when it holds nothing.
  final Currency? budgetCurrency;

  /// What this phone entered that the computers haven't applied yet: rows of
  /// its own ledger, each named `row:<id>` ([phoneRowPrefix]), so one can be
  /// fixed or deleted until a computer has it (#526 piece 4).
  final List<PhoneEntry> mine;

  /// The ledger the snapshot was made from: the New category page works
  /// out a plan from it as the computer does, with its pays and periods.
  /// Null for figures made up (the preview, tests).
  final LedgerData? data;

  /// What the computer has taken in from each phone, by the phone's name
  /// for itself: a phone drops these from what it has waiting.
  final Map<String, PhoneTaken> taken;

  /// Every payee in the ledger, newest first, each once.
  final List<String> payees;

  /// Payees from the ledger's history that fit what has been [typed] for an
  /// entry in [category] (null while none is chosen): none until something is typed (owner, 2026-10-07:
  /// no payee filled in, no row of ready-made ones), then this category's
  /// own before the rest, and names that begin with it before names that
  /// only hold it.
  List<String> payeesMatching(String typed, PhoneCategory? category) {
    final want = typed.trim().toLowerCase();
    if (want.isEmpty) return const [];
    final begins = <String>[], holds = <String>[];
    for (final p in [...?category?.recentPayees, ...payees]) {
      final name = p.toLowerCase();
      if (begins.contains(p) || holds.contains(p)) continue;
      if (name.startsWith(want)) {
        begins.add(p);
      } else if (name.contains(want)) {
        holds.add(p);
      }
    }
    return [...begins, ...holds].take(5).toList();
  }

  /// The last day of the budget period the figures are for, when the budget
  /// runs by pay periods; null when it runs by calendar months.
  final DateTime? periodEnd;

  /// When the Mac wrote it; the phone shows this, since its figures are only
  /// as fresh as the last copy to arrive.
  final DateTime madeAt;
  final List<PhoneCategory> categories;
  final List<PhoneAccount> accounts;

  /// The pays the forecast expects, into an account the phone lists.
  final List<PhonePay> pays;

  /// The category the household remembered for [payee] on [accountId], on
  /// the Payees page (owner, 2026-10-26: the phone fills it, as the
  /// computer does; it's their own decision, not a guess). Null when none
  /// is, or the category isn't one the phone lists. A spelling looked
  /// for as "contains" reads [memo] too, as on the computer (#284).
  PhoneCategory? rememberedFor(
    String payee,
    String? accountId, {
    String? memo,
  }) {
    final rules = data?.payeeRules;
    final account = int.tryParse(accountId ?? '');
    if (rules == null || account == null) return null;
    final id = PayeeRuleInfo.pick(rules, account, payee, memo)?.categoryId;
    return id == null
        ? null
        : categories.where((c) => c.id == '$id').firstOrNull;
  }

  /// The account [e] moved money to, when it is a transfer; otherwise null.
  PhoneAccount? transferTo(PhoneEntry e) {
    for (final a in accounts) {
      if (a.id == e.categoryId) return a;
    }
    return null;
  }

  /// The accounts money can be moved to from [from]: the others in its
  /// currency (between two currencies takes both amounts, on the computer).
  List<PhoneAccount> transferTargets(PhoneAccount from) => [
    for (final a in accounts)
      if (a.id != from.id && a.currency == from.currency) a,
  ];

  /// The accounts an entry in [category] can be paid from: those in its
  /// currency.
  List<PhoneAccount> accountsFor(PhoneCategory category) => [
    for (final a in accounts)
      if (a.currency == category.currency) a,
  ];
}

/// One transaction typed on a phone, waiting for the Mac.
class PhoneEntry {
  const PhoneEntry({
    required this.id,
    required this.categoryId,
    required this.accountId,
    required this.payee,
    required this.amountMinor,
    required this.date,
    required this.madeAt,
    this.lines = const [],
    this.remember = false,
    this.memo,
    this.time,
    this.payday,
    this.extra,
    this.replaces,
  });

  /// "Expected paycheck": the payday this is the pay of; [categoryId] says
  /// whose ([phonePayId]).
  final DateTime? payday;

  /// "Extra money": what it came from, as [incomeSource] has it.
  /// [categoryId] is then [phoneIncomeId], so a computer from before the
  /// question takes it in as Income and still expects the paycheck.
  final String? extra;

  /// The entry this one corrects, by its row in the phone's ledger
  /// ([phoneRowOf]) or its own id: taking this one in takes that one out in
  /// the same step, so an app closed in between can't leave both (#298).
  final String? replaces;

  /// What she wrote under Memo (#386): the row's memo once taken in. Null
  /// when nothing was.
  final String? memo;

  /// The time of day (#909), [timeKey]; null when there is none.
  final String? time;

  /// The box under the category was ticked: the ledger remembers the
  /// category for the payee when it takes the entry in (#403).
  final bool remember;

  /// One receipt over several categories (owner, 2026-10-17): each one and
  /// its share. [categoryId] is then [phoneSplitId]. Empty otherwise.
  final List<PhoneSplitLine> lines;

  bool get isSplit => lines.isNotEmpty;

  /// The categories it is filed in: its lines', or its own.
  Iterable<String> get categoryIds =>
      isSplit ? lines.map((l) => l.categoryId) : [categoryId];

  /// The same entry, in the place of [old].
  PhoneEntry inPlaceOf(String? old) => PhoneEntry(
    id: id,
    categoryId: categoryId,
    accountId: accountId,
    payee: payee,
    amountMinor: amountMinor,
    date: date,
    madeAt: madeAt,
    lines: lines,
    remember: remember,
    memo: memo,
    time: time,
    payday: payday,
    extra: extra,
    replaces: old,
  );

  /// The same entry under another id: a new one, in no other's place.
  PhoneEntry withId(String id) => PhoneEntry(
    id: id,
    categoryId: categoryId,
    accountId: accountId,
    payee: payee,
    amountMinor: amountMinor,
    date: date,
    madeAt: madeAt,
    lines: lines,
    remember: remember,
    memo: memo,
    time: time,
    payday: payday,
    extra: extra,
  );

  /// The same entry with a category made on the phone named by the
  /// ledger's id for it, now the computer has it.
  PhoneEntry withCategory(String from, String to) => PhoneEntry(
    id: id,
    categoryId: categoryId == from ? to : categoryId,
    accountId: accountId,
    payee: payee,
    amountMinor: amountMinor,
    date: date,
    madeAt: madeAt,
    remember: remember,
    memo: memo,
    time: time,
    payday: payday,
    extra: extra,
    replaces: replaces,
    lines: [
      for (final l in lines)
        (
          categoryId: l.categoryId == from ? to : l.categoryId,
          amountMinor: l.amountMinor,
        ),
    ],
  );

  /// Random, so the Mac never takes the same entry in twice.
  final String id;

  /// The category, or for a transfer the account the money went to: the
  /// ledger keeps both in one list, so an id names one or the other
  /// ([PhoneSnapshot.transferTo]). A computer too old to know of transfers
  /// leaves such an entry with the phone.
  final String categoryId;
  final String accountId;
  final String payee;

  /// Money out is negative, as in the ledger; money in (a refund to its
  /// category, or income) is positive. A transfer is what left [accountId],
  /// negative.
  final int amountMinor;
  final DateTime date;
  final DateTime madeAt;
}

/// A cash account counted on a phone (#119): what was in it. The computer
/// saves the difference from its rows as its own Count does, against
/// [categoryId] (null: Not categorized), in the order the phone's entries
/// were made, so a purchase typed after the count isn't in it.
class PhoneCount {
  const PhoneCount({
    required this.id,
    required this.accountId,
    required this.countedMinor,
    required this.date,
    required this.madeAt,
    required this.heldMinor,
    this.categoryId,
  });

  /// Random, as an entry's; the computer keeps it with the entries taken.
  final String id;
  final String accountId;
  final int countedMinor;

  /// What the phone said the account held when it was counted: the phone
  /// shows the account as counted from then on ([balanceNow]), even after
  /// a newer copy of the ledger arrives.
  final int heldMinor;
  final DateTime date;
  final DateTime madeAt;
  final String? categoryId;

  PhoneCount withCategory(String from, String to) => PhoneCount(
    id: id,
    accountId: accountId,
    countedMinor: countedMinor,
    date: date,
    madeAt: madeAt,
    heldMinor: heldMinor,
    categoryId: categoryId == from ? to : categoryId,
  );

  /// The same count with its difference to Not categorized.
  PhoneCount uncategorized() => PhoneCount(
    id: id,
    accountId: accountId,
    countedMinor: countedMinor,
    date: date,
    madeAt: madeAt,
    heldMinor: heldMinor,
  );
}

/// What of [inbox] goes to the folder now (#119): for each cash account
/// counted here, its first waiting count goes, with the entries made before
/// it or dated before its day; the entries touching that account typed
/// after it, and its later counts, stay on the phone until the computer has
/// taken that count. So no computer, of any version, takes in spending
/// from after a count before the count itself. A count of an account the
/// computer won't take ([countable] false) holds nothing back.
PhoneInbox sendingOf(
  PhoneInbox inbox,
  bool Function(String accountId) countable,
) {
  final first = <String, PhoneCount>{};
  for (final c in inbox.counts) {
    if (!countable(c.accountId)) continue;
    final was = first[c.accountId];
    if (was == null || c.madeAt.isBefore(was.madeAt)) first[c.accountId] = c;
  }
  if (first.isEmpty) return inbox;
  bool held(PhoneEntry e) {
    for (final c in first.values) {
      final touches = e.accountId == c.accountId || e.categoryId == c.accountId;
      if (touches &&
          e.madeAt.isAfter(c.madeAt) &&
          !dateOnly(e.date).isBefore(dateOnly(c.date))) {
        return true;
      }
    }
    return false;
  }

  return PhoneInbox(
    device: inbox.device,
    categories: inbox.categories,
    entries: [
      for (final e in inbox.entries)
        if (!held(e)) e,
    ],
    counts: [
      for (final c in inbox.counts)
        if (!countable(c.accountId) || identical(first[c.accountId], c)) c,
    ],
  );
}

/// What one phone has written to the folder for the computer: its entries
/// and the categories it made, until the computer's ledger says they are in.
class PhoneInbox {
  const PhoneInbox({
    required this.device,
    this.entries = const [],
    this.categories = const [],
    this.counts = const [],
  });

  /// Cash counted here (#119). A computer before 0.108.0 doesn't read them,
  /// and they wait.
  final List<PhoneCount> counts;

  /// Random, made once on the phone: it names the phone's file and its
  /// part of [PhoneTaken].
  final String device;
  final List<PhoneEntry> entries;
  final List<PhoneCategory> categories;
}

/// The preference the computer keeps what it has taken from the phones in.
const phoneTakenKey = 'phone.taken';

/// A phone's name, as the person gave it: `phone.name.<device>`. The phone
/// itself only has a random id.
const phoneNamePrefix = 'phone.name.';

/// A computer's name, as the person gave it (or the system's, until then):
/// `computer.name.<id>`, the id being the one its change file is named by.
/// A row keeps the id, so a rename shows on every row.
const computerNamePrefix = 'computer.name.';

/// The Mac a computer is, as every account on it shares one:
/// `computer.machine.<id>`. A row made under another account of this Mac
/// reads as made here.
const computerMachinePrefix = 'computer.machine.';

/// The register's Source column is shown unless this is `0` (a view, like the
/// forecast's span).
const showSourceKey = 'register.source';

/// What the computer has taken in from one phone, kept for good: an older
/// copy of the phone's file turning up in the folder must not bring an
/// entry in a second time.
class PhoneTaken {
  const PhoneTaken({
    this.entries = const {},
    this.categories = const {},
    this.seen = const {},
  });

  /// The ids of the entries that are in the ledger.
  final Set<String> entries;

  /// The id a phone gave a category it made, to the id the ledger gave it.
  final Map<String, String> categories;

  /// Each taken category as the phone's file had it when last read (its
  /// name, currency, plan and accounts, in one string): one the phone
  /// changes after the computer took it in is said, not applied (#243).
  /// None for a category taken by an older version: read again, it's
  /// recorded with nothing said.
  final Map<String, String> seen;

  static Map<String, PhoneTaken> decode(String? json) {
    if (json == null) return {};
    try {
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(json) as Map).entries)
          '$key': PhoneTaken(
            entries: {for (final id in value['entries'] as List) '$id'},
            categories: {
              for (final MapEntry(:key, :value)
                  in (value['categories'] as Map).entries)
                '$key': '$value',
            },
            seen: {
              for (final MapEntry(:key, :value)
                  in ((value['seen'] as Map?) ?? const {}).entries)
                '$key': '$value',
            },
          ),
      };
    } catch (_) {
      return {};
    }
  }

  static String encode(Map<String, PhoneTaken> taken) => jsonEncode({
    for (final device in taken.keys.toList()..sort())
      device: {
        'entries': taken[device]!.entries.toList()..sort(),
        'categories': {
          for (final id in taken[device]!.categories.keys.toList()..sort())
            id: taken[device]!.categories[id],
        },
        if (taken[device]!.seen.isNotEmpty)
          'seen': {
            for (final id in taken[device]!.seen.keys.toList()..sort())
              id: taken[device]!.seen[id],
          },
      },
  });
}

/// What [category] has spent this period once the [waiting] entries are
/// counted: the snapshot's figure plus money out, less a refund, as
/// [leftNow] moves Left by the same amounts.
int spentNow(PhoneCategory category, Iterable<PhoneEntry> waiting) =>
    category.spentMinor + category.leftMinor - leftNow(category, waiting);

int leftNow(PhoneCategory category, Iterable<PhoneEntry> waiting) {
  var left = category.leftMinor;
  for (final e in waiting) {
    if (e.categoryId == category.id) left += e.amountMinor;
    for (final l in e.lines) {
      if (l.categoryId == category.id) left += l.amountMinor;
    }
  }
  return left;
}

/// The [PhoneCategory.room] of [category] once the entries still waiting
/// make its Left [left] (#871), with [free] left to assign in its currency:
/// overspending past what is left will have come off it too, so covering
/// that takes nothing more.
AssignRoom roomNow(
  PhoneCategory category, {
  required int left,
  required int free,
}) {
  final room = category.room;
  final more = max<int>(-left, 0) - max<int>(-category.leftMinor, 0);
  final past = more - max<int>(free, 0);
  return past <= 0 ? room : (most: room.most + past, of: RoomIs.covers);
}

/// The [categories] that fit what has been [typed] in the category list: all
/// of them, in their own order, until something is typed; then names that
/// begin with it before names that only hold it.
List<PhoneCategory> categoriesMatching(
  Iterable<PhoneCategory> categories,
  String typed,
) {
  final want = typed.trim().toLowerCase();
  if (want.isEmpty) return categories.toList();
  final begins = <PhoneCategory>[], holds = <PhoneCategory>[];
  for (final c in categories) {
    final name = nameKey(c.name);
    if (name.startsWith(want)) {
      begins.add(c);
    } else if (name.contains(want)) {
      holds.add(c);
    }
  }
  return [...begins, ...holds];
}

/// The category already called [name], whatever its capitals: a second one
/// by the same name is never made.
PhoneCategory? categoryNamed(Iterable<PhoneCategory> categories, String name) {
  for (final c in categories) {
    if (sameName(c.name, name)) return c;
  }
  return null;
}

/// The signs the amount pad types between numbers (#547), as they're kept
/// in its text: add, take away, times and divide.
const padSigns = ['+', '-', '*', '/'];

/// The amount pad's text after [key] is pressed: a digit, `.`, `<` for
/// delete, or a sign of [padSigns] (#547). Each number in a sum keeps the
/// rules one amount has: a second point, digits past the currency's cents,
/// and a leading zero before another digit are left out. A sign needs a
/// number before it, and one pressed after another takes its place.
String pressAmountKey(String typed, String key, Currency currency) {
  if (key == '<') {
    return typed.isEmpty ? typed : typed.substring(0, typed.length - 1);
  }
  if (padSigns.contains(key)) {
    if (typed.isEmpty) return typed;
    var before = typed;
    if (before.endsWith('.')) before = before.substring(0, before.length - 1);
    if (padSigns.contains(before[before.length - 1])) {
      before = before.substring(0, before.length - 1);
    }
    return before.isEmpty ? before : '$before$key';
  }
  // The number being typed: after the last sign.
  final start = typed.lastIndexOf(RegExp(r'[+\-*/]')) + 1;
  final head = typed.substring(0, start);
  final number = typed.substring(start);
  final point = number.indexOf('.');
  if (key == '.') {
    if (currency.decimals == 0 || point >= 0) return typed;
    return number.isEmpty ? '${head}0.' : '$typed.';
  }
  if (point >= 0 && number.length - point - 1 >= currency.decimals) {
    return typed;
  }
  if (number == '0') return '$head$key';
  // Twelve whole digits is past any household amount and well inside an int.
  if (point < 0 && number.length >= 12) return typed;
  return '$typed$key';
}

/// The pad's text is a sum: a sign of [padSigns] in it.
bool isPadSum(String typed) => typed.contains(RegExp(r'[+\-*/]'));

/// Why the pad's sum doesn't work out (#547).
enum PadProblem { byZero, belowZero, tooBig }

/// What the pad's sum comes to, in minor units, with a sign last pressed
/// and nothing after it left out: `22+2` and `22+2+` are 24 whole units.
/// Null when it doesn't work out ([padProblem]); the pad has its own key
/// for money in or out, so below zero is one of those. Not a sum: the
/// amount itself.
int? padAnswer(String typed, Currency currency) =>
    _padWorked(typed, currency).$1;

/// Why the pad's sum doesn't work out, or null when it does.
PadProblem? padProblem(String typed, Currency currency) =>
    _padWorked(typed, currency).$2;

(int?, PadProblem?) _padWorked(String typed, Currency currency) {
  var t = typed;
  while (t.isNotEmpty &&
      (padSigns.contains(t[t.length - 1]) || t.endsWith('.'))) {
    t = t.substring(0, t.length - 1);
  }
  if (t.isEmpty) return (0, null);
  if (!isPadSum(t)) return (_plainMinor(t, currency), null);
  // As the computer's boxes: ₮999 trillion at most, at every step.
  final most = 999999999999999.0 * currency.scale;
  // Times and divide before add and take away, as the computer's boxes.
  (int?, PadProblem?) term(String s) {
    final parts = s.split(RegExp(r'(?=[*/])|(?<=[*/])'));
    var acc = _plainMinor(parts[0], currency).toDouble();
    for (var i = 1; i + 1 < parts.length; i += 2) {
      final rhs = _plainMinor(parts[i + 1], currency);
      if (parts[i] == '/') {
        if (rhs == 0) return (null, PadProblem.byZero);
        acc = acc * currency.scale / rhs;
      } else {
        acc = acc * rhs / currency.scale;
      }
      if (acc.abs() > most) return (null, PadProblem.tooBig);
      acc = acc.roundToDouble();
    }
    return (acc.round(), null);
  }

  var total = 0;
  for (final m in RegExp(r'([+\-]?)([^+\-]+)').allMatches(t)) {
    final (v, problem) = term(m.group(2)!);
    if (v == null) return (null, problem);
    total += m.group(1) == '-' ? -v : v;
    if (total.abs() > most) return (null, PadProblem.tooBig);
  }
  return total < 0 ? (null, PadProblem.belowZero) : (total, null);
}

/// The pad's text as minor units: `12500` is 1250000 in tugrik, `12.5` is
/// 1250, and a sum is its answer ([padAnswer]), 0 when it doesn't work out.
int typedAmountMinor(String typed, Currency currency) =>
    padAnswer(typed, currency) ?? 0;

int _plainMinor(String typed, Currency currency) {
  if (typed.isEmpty) return 0;
  final parts = typed.split('.');
  final whole = int.parse(parts[0].isEmpty ? '0' : parts[0]);
  final cents = parts.length > 1
      ? parts[1].padRight(currency.decimals, '0')
      : '0' * currency.decimals;
  return whole * currency.scale + (cents.isEmpty ? 0 : int.parse(cents));
}

/// The pad's sum as it was pressed, each number grouped and the signs as
/// people write them: `22,000 + 2,000`, `3 × 4,500`. Null when it's no sum.
String? padSumShown(String typed, Currency currency) {
  if (!isPadSum(typed)) return null;
  const said = {'+': '+', '-': '−', '*': '×', '/': '÷'};
  return [
    for (final m in RegExp(r'[+\-*/]|[^+\-*/]+').allMatches(typed))
      switch (said[m.group(0)]) {
        final sign? => ' $sign ',
        null => _groupedNumber(m.group(0)!, currency),
      },
  ].join().trim();
}

String _groupedNumber(String n, Currency currency) {
  final parts = n.split('.');
  final whole = int.parse(parts[0].isEmpty ? '0' : parts[0]);
  return '${formatWhole(whole * currency.scale, currency)}'
      '${parts.length > 1 ? '${currency.point}${parts[1]}' : ''}';
}

/// [minor] as the pad would have it typed: `135500`, `12.5`. Unsigned.
String typedOfMinor(int minor, Currency currency) {
  final m = minor.abs();
  final whole = m ~/ currency.scale;
  final cents = m % currency.scale;
  if (cents == 0) return '$whole';
  final text = '$cents'.padLeft(currency.decimals, '0');
  return '$whole.${text.replaceFirst(RegExp(r'0+$'), '')}';
}

/// [minor] as an amount field on the phone starts out, grouped and with the
/// currency's own point: `12,500.5`, `12.500,5` in rupiah (#621).
String fieldTextOf(int minor, Currency currency) => groupTyped(
  typedOfMinor(minor, currency).replaceFirst('.', currency.point),
  const [],
  currency,
).text;

/// The pad's text as it reads above the keys, grouped in thousands with the
/// currency in front, as its people write it: `₮12,500`, `$12.5`,
/// `Rp 12.500,5` (#621).
///
/// A sum shows what it comes to, which is what's saved; the sum itself is
/// [padSumShown].
String typedAmountShown(String typed, Currency currency) {
  if (isPadSum(typed)) {
    typed = typedOfMinor(padAnswer(typed, currency) ?? 0, currency);
  }
  final parts = typed.split('.');
  final whole = int.parse(parts[0].isEmpty ? '0' : parts[0]);
  final grouped = formatWhole(whole * currency.scale, currency);
  return '${currency.prefix}$grouped'
      '${parts.length > 1 ? '${currency.point}${parts[1]}' : ''}';
}

/// What a phone shows of [data], the ledger as the computer last stored it:
/// what each spending category holds as of [today], each account's balance,
/// and the payees and account its latest rows used, so an entry starts with
/// them. [madeAt] is when that copy of the ledger was written.
///
/// With several budgets, everything it shows is the budget [whole] has
/// open ([LedgerData.viewing]): its accounts, categories, sum and pay
/// (#675, piece 5); [PhoneSnapshot.data] is the whole ledger, viewing it.
PhoneSnapshot snapshotOf(
  LedgerData whole, {
  required DateTime today,
  required DateTime madeAt,
  Set<int> mineIds = const {},
  String? device,
  bool onItsOwn = false,
  bool catchingUp = false,
  bool differs = false,
}) {
  final data = whole.budgetView();
  // The period the Mac's Budget page opens on, so the two agree.
  final by = data.periodSchedule;
  final period = budgetPeriod(today, by);
  final budget = Budget.of(
    data,
    start: period.start,
    end: period.end,
    today: today,
  );
  List<AccountInfo> sorted(Iterable<AccountInfo> accounts) =>
      accounts.toList()..sort((a, b) {
        final order = a.sortOrder.compareTo(b.sortOrder);
        return order != 0 ? order : compareNames(a.name, b.name);
      });

  // Newest first, to find what each category's latest rows used.
  final rows =
      [
        for (final t in data.txns)
          if (!t.scheduled) t,
      ]..sort((a, b) {
        final day = b.date.compareTo(a.date);
        return day != 0 ? day : b.id.compareTo(a.id);
      });
  final payees = <int, List<String>>{};
  final everyPayee = <String>[];
  final paidFrom = <int, int>{};
  for (final t in rows) {
    final payee = t.payee?.trim() ?? '';
    if (payee.isNotEmpty &&
        everyPayee.length < 500 &&
        !everyPayee.contains(payee)) {
      everyPayee.add(payee);
    }
    for (final e in t.entries) {
      if (!budget.lines.containsKey(e.accountId)) continue;
      final seen = payees.putIfAbsent(e.accountId, () => []);
      if (payee.isNotEmpty && seen.length < 50 && !seen.contains(payee)) {
        seen.add(payee);
      }
      // A count of cash says nothing about where a category is paid from.
      if (t.counted != null) continue;
      for (final other in t.entries) {
        final account = data.accounts[other.accountId];
        if (account != null && account.isBalanceSheet && !account.deleted) {
          paidFrom.putIfAbsent(e.accountId, () => account.id);
        }
      }
    }
  }

  DateTime? dueOf(int id) {
    final plan = budget.lines[id]!.plan;
    return plan == null || plan.done || plan.ended ? null : plan.due;
  }

  // By a paycheck, a monthly category's month still covering it (#468).
  final month = by == null ? null : budgetPeriod(period.end, null);
  final monthBudget = month == null
      ? null
      : Budget.of(data, start: month.start, end: month.end, today: today);
  int coverOf(int id) {
    final plan = data.plans[id];
    if (monthBudget == null) return 0;
    if (plan != null &&
        (plan.kind != PlanKind.each || plan.payScheduleId != null)) {
      return 0;
    }
    final m = monthBudget.lines[id];
    if (m == null || m.left < 0) return 0;
    final rest = m.left - budget.lines[id]!.left;
    return rest > 0 ? rest : 0;
  }

  final spending = [for (final id in budget.lines.keys) ?data.accounts[id]];
  final aheadBy = spentAhead(data, budget, periodEnd: period.end, today: today);
  // What each Budget row says about its money, as the computer's rows
  // say it (#774, the computer's #764).
  final finished = period.end.isBefore(dateOnly(today));
  final rowSays =
      <
        int,
        ({
          RowReady? ready,
          RowTone tone,
          int? asked,
          bool notPaid,
          int need,
          int planNeed,
        })
      >{};
  ({
    RowReady? ready,
    RowTone tone,
    int? asked,
    bool notPaid,
    int need,
    int planNeed,
  })
  rowsOf(int id) => rowSays.putIfAbsent(id, () {
    final line = budget.lines[id]!;
    final plan = line.plan;
    final ready = readyOf(data, budget, id);
    final stoodOn =
        ready?.unpaid ?? (plan?.dueHere ?? false ? plan!.due : null);
    final planNeed = planNeedOf(data, budget, id, finished: finished);
    final need = needOf(
      data,
      budget,
      id,
      finished: finished,
      ahead: aheadBy[id] != null,
    );
    return (
      ready: ready,
      tone: toneOf(data, budget, id, finished: finished),
      asked: askedOf(budget, id),
      notPaid:
          ready != null &&
          typeOf(data, id) == CategoryType.bill &&
          stoodOn != null &&
          stoodOn.isBefore(dateOnly(today)),
      need: need,
      planNeed: planNeed,
    );
  });
  final once = <Currency, OnceAssigned>{};
  OnceAssigned onceIn(Currency c) => once.putIfAbsent(
    c,
    () => onceAssigned(data, budget, period, c, today: today),
  );
  final saved = fundCategoryIds(data, savingsCurrency(data));
  return PhoneSnapshot(
    madeAt: madeAt,
    data: whole,
    sums: [
      for (final p in budget.pools)
        if (p.currency == budget.currency ||
            p.income != 0 ||
            p.toCome != 0 ||
            p.fromBefore != 0 ||
            p.hadBefore != 0 ||
            p.added != 0 ||
            p.exchanged != 0 ||
            p.adjusted != 0 ||
            p.assigned != 0 ||
            p.overspent != 0 ||
            p.loose != 0)
          BudgetSum.of(
            p,
            budget: budget,
            spending: spending,
            saved: saved,
            aheadBy: aheadBy,
          ),
    ],
    beforeMonth: previousBudgetPeriod(period, by).start.month,
    budgetCurrency: budget.currency,
    income: PhoneIncome(
      saidNone: data.prefs[noRegularPayKey] == '1',
      waiting: [
        for (final c in Currency.values)
          if ((budget.cameInUncategorized[c] ?? 0) > 0)
            (c, budget.cameInUncategorized[c]!),
      ],
      paydays: [
        for (final d in paydaysIn(
          data,
          start: period.start,
          end: period.end,
          today: today,
        ))
          PhonePayday(
            date: d.date,
            amount: d.amount,
            currency: data.accounts[d.pay.accountId]?.currency ?? Currency.mnt,
            state: d.state,
            title: [d.pay.name, d.pay.payee]
                .map((n) => n?.trim() ?? '')
                .where((n) => n.isNotEmpty)
                .firstOrNull,
            account: data.accounts[d.pay.accountId]?.name ?? '',
            alone: data.paySchedules.length < 2,
          ),
      ],
    ),
    mine: device == null || onItsOwn
        ? const []
        : ownEntriesOf(whole, mineIds, device),
    onItsOwn: onItsOwn,
    catchingUp: catchingUp,
    differs: differs,
    taken: PhoneTaken.decode(whole.prefs[phoneTakenKey]),
    periodEnd: by == null ? null : period.end,
    walk: walkOf(data, budget, today),
    payees: everyPayee,
    categories: [
      for (final c in sorted([
        for (final id in budget.lines.keys) data.accounts[id]!,
      ]))
        // An archived category shows only while money still sits in it.
        if (!c.archived || budget.lines[c.id]!.left != 0)
          PhoneCategory(
            id: '${c.id}',
            name: c.name,
            leftMinor: budget.lines[c.id]!.left,
            assignedMinor: budget.lines[c.id]!.assigned,
            spentMinor: budget.lines[c.id]!.spent,
            fromBeforeMinor: budget.lines[c.id]!.fromBefore,
            plannedMinor: budget.lines[c.id]!.toAssign > 0
                ? budget.lines[c.id]!.plan!.planned
                : null,
            room: budget.lines[c.id]!.toAssign > 0
                ? assignRoomOf(onceIn(c.currency), period, c.id, today: today)
                : (most: 0, of: RoomIs.left),
            repeat: switch (budget.lines[c.id]!.plan) {
              final l? when l.plan.kind == PlanKind.byDate => repeatOf(l.plan),
              _ => null,
            },
            repeatAt: switch (budget.lines[c.id]!.plan) {
              final l? when l.plan.kind == PlanKind.byDate => repeatPlace(
                l.plan,
                due: l.due,
              ),
              _ => null,
            },
            goal: typeOf(data, c.id) == CategoryType.goal,
            type: typeOf(data, c.id),
            builtUp: isBuildingUp(data, c.id),
            saved: saved.contains(c.id),
            behind: budget.lines[c.id]!.short > 0,
            ready: rowsOf(c.id).ready,
            tone: rowsOf(c.id).tone,
            askedMinor: rowsOf(c.id).asked,
            towardMinor: budget.lines[c.id]!.plan?.toward ?? 0,
            hadMinor: budget.lines[c.id]!.had,
            paidOn: typeOf(data, c.id) == CategoryType.bill
                ? budget.lines[c.id]!.paidOn
                : null,
            skipped:
                typeOf(data, c.id) == CategoryType.bill &&
                (budget.lines[c.id]!.plan?.noBills.isNotEmpty ?? false),
            notPaid: rowsOf(c.id).notPaid,
            needMinor: rowsOf(c.id).need,
            planNeedMinor: rowsOf(c.id).planNeed,
            goalAfter: switch ((
              budget.lines[c.id]!.plan,
              goalStillExpected(data, c.id, today: today),
            )) {
              (final l?, final still)
                  when typeOf(data, c.id) == CategoryType.goal &&
                      l.due != null &&
                      ((l.goalLeftOf != null && l.goalShown) ||
                          still != null) =>
                (
                  plan: l.plan,
                  goneBy: l.goalLeftOf ?? still!.date,
                  still: still?.amount ?? 0,
                  account: data.accounts[data.paidFrom[c.id]]?.name ?? '',
                  next: l.due!,
                  left: l.goalLeft,
                  over: l.overrun,
                  each: l.each,
                  was: l.wasEach,
                  ifMoved: l.eachIfMoved,
                  toward: l.toward > 0 ? l.toward : 0,
                ),
              _ => null,
            },
            currency: budget.lines[c.id]!.currency,
            // Its own Paid from (#180), else where its last row was paid.
            paidFromId: (data.paidFrom[c.id] ?? paidFrom[c.id])?.toString(),
            recentPayees: payees[c.id] ?? const [],
            due: dueOf(c.id),
            coverMinor: coverOf(c.id),
            coverMonth: coverOf(c.id) > 0 ? month!.start.month : null,
            group:
                budget.lines[c.id]!.plan?.plan.kind == PlanKind.byDate ||
                    isSafetyNet(c)
                ? null
                : c.budgetGroup,
            note: c.note,
            onceMinor: switch (budget.lines[c.id]!.plan) {
              final p? when p.once => p.each,
              _ => null,
            },
            usualMinor: switch (budget.lines[c.id]!.plan) {
              final p? when p.once => p.plan.amount,
              _ => null,
            },
          ),
    ],
    pays: [
      for (final p in data.paySchedules)
        if (data.accounts[p.accountId] case final a?
            when !a.deleted && !a.archived)
          PhonePay(
            id: phonePayId(p.id),
            accountId: '${p.accountId}',
            name: [p.name, p.payee]
                .map((n) => n?.trim() ?? '')
                .where((n) => n.isNotEmpty)
                .firstOrNull,
          ),
    ],
    accounts: [
      for (final a in sorted(data.accounts.values))
        if (a.isBalanceSheet && !a.deleted && !a.archived)
          PhoneAccount(
            id: '${a.id}',
            name: a.name,
            // What's owed reads as a positive amount, the way the bank shows it.
            balanceMinor: a.isOwed
                ? -data.balanceOf(a.id)
                : data.balanceOf(a.id),
            currency: a.currency,
            owes: a.isOwed,
            cash: a.isCash,
            ahead: [
              for (final t in data.txns)
                if (!t.scheduled && t.date.isAfter(today))
                  for (final e in t.entries)
                    if (e.accountId == a.id)
                      (
                        date: t.date,
                        amountMinor: a.isOwed ? -e.amount : e.amount,
                      ),
            ],
            opened:
                !a.isCash ||
                data
                    .registerFor(a.id)
                    .posted
                    .any(
                      (r) =>
                          r.kind == RowKind.opening &&
                          r.equity == AppEquity.openingBalances,
                    ),
          ),
    ],
  );
}

/// [account]'s balance once the [waiting] entries paid from it, and the
/// transfers into it, are counted. What is owed on a card grows as money
/// goes out and shrinks as a payment comes in. A cash account counted here
/// ([counts]) is off from it by what each count found: counted, the moment
/// it is saved, and what is typed after it. With [through], only what is
/// dated through that day: what a count there measures, as the computer's
/// does.
int balanceNow(
  PhoneAccount account,
  Iterable<PhoneEntry> waiting, [
  Iterable<PhoneCount> counts = const [],
  DateTime? through,
]) {
  bool later(DateTime d) => through != null && d.isAfter(through);
  var balance = account.balanceMinor;
  for (final r in account.ahead) {
    if (later(r.date)) balance -= r.amountMinor;
  }
  for (final e in waiting) {
    if (later(e.date)) continue;
    final change = e.accountId == account.id
        ? e.amountMinor
        : e.categoryId == account.id
        ? -e.amountMinor
        : 0;
    balance += account.owes ? -change : change;
  }
  for (final c in counts) {
    if (c.accountId == account.id && !later(c.date)) {
      balance += c.countedMinor - c.heldMinor;
    }
  }
  return balance;
}

/// What names an entry that is a row of the phone's own ledger, not one
/// waiting: `row:` and the transaction's id.
const phoneRowPrefix = 'row:';

/// The id of the ledger row a phone entry names, or null for a waiting one.
int? phoneRowOf(String id) => id.startsWith(phoneRowPrefix)
    ? int.tryParse(id.substring(phoneRowPrefix.length))
    : null;

/// The rows [ids] of [data] that this phone ([device]) made, as entries a
/// person can open again: money out of one account to a category, money in,
/// a transfer (its "category" is the account it went to), or one receipt
/// over several categories. A count is not an entry, and a row made
/// elsewhere isn't this phone's.
List<PhoneEntry> ownEntriesOf(LedgerData data, Set<int> ids, String device) {
  bool holds(int account) => switch (data.accounts[account]?.type) {
    AccountType.asset || AccountType.liability => true,
    _ => false,
  };
  final out = <PhoneEntry>[];
  for (final t in data.txns) {
    if (!ids.contains(t.id) ||
        t.madeHow != MadeHow.phone ||
        t.madeOn != device ||
        t.counted != null ||
        t.scheduled) {
      continue;
    }
    final mine = [
      for (final e in t.entries)
        if (holds(e.accountId)) e,
    ];
    final others = [
      for (final e in t.entries)
        if (!holds(e.accountId)) e,
    ];
    // A transfer has two accounts and no category: the one money left is
    // where it was paid from.
    final account = mine.length == 2
        ? mine.firstWhere((e) => e.amount < 0, orElse: () => mine.first)
        : mine.singleOrNull;
    if (account == null) continue;
    final to = mine.length == 2
        ? mine.firstWhere((e) => !identical(e, account))
        : null;
    String category(EntryData e) =>
        data.accounts[e.accountId]?.type == AccountType.income
        ? phoneIncomeId
        : '${e.accountId}';
    if (to == null && others.isEmpty) continue;
    final split = to == null && others.length > 1;
    out.add(
      PhoneEntry(
        id: '$phoneRowPrefix${t.id}',
        categoryId: split
            ? phoneSplitId
            : to != null
            ? '${to.accountId}'
            : data.payScheduleById(t.payScheduleId) != null
            ? phonePayId(t.payScheduleId!)
            : category(others.single),
        payday: data.payScheduleById(t.payScheduleId) == null
            ? null
            : saidPayday(data.prefs, t.id),
        extra: saidExtra(data.prefs, t.id),
        accountId: '${account.accountId}',
        payee: to != null ? '' : t.payee ?? '',
        amountMinor: account.amount,
        date: t.date,
        madeAt: t.date,
        memo: t.memo,
        time: t.time,
        lines: split
            ? [
                for (final e in others)
                  (categoryId: category(e), amountMinor: -e.amount),
              ]
            : const [],
      ),
    );
  }
  return out;
}
