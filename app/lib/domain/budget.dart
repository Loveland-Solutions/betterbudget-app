import 'dart:math';

import 'income_ask.dart';
import 'ledger.dart';
import 'money.dart';
import 'pay.dart';
import 'payee_rules.dart' show payeeWords;
import 'readiness.dart'
    show
        GoalMoved,
        ReadyKeys,
        isGoal,
        isSafetyNet,
        mainCurrency,
        parseGoalMoved;

part 'account_funding.dart';

/// The budget's envelopes (ADR 0004 rule 26). Each spending category keeps
/// its own balance from period to period, below zero too: every amount
/// assigned, less what it spent since the budget began. The money not
/// assigned is what the user has (cash and bank, less what cards owe) less
/// what sits in the categories, so a card purchase moves money from a
/// category and nothing else, and paying the card moves nothing.

/// The budget's settings, kept in preferences.
abstract final class BudgetKeys {
  /// `YYYY-MM-DD`: the day the budget began, set when the first amount is
  /// assigned. It never moves on its own; only the first-month offer or
  /// the user moves it.
  static const began = 'budget.began';

  // Cleared spending is already charged to the pool. Keep the amount
  // that was covered before Clear from consuming a later reservation.
  static const closedPrefix = 'budget.clearedSpend.';
  static String closed(int category, DateTime end) =>
      '$closedPrefix$category.${dateKey(end)}';

  /// [began] for a currency other than the budget's own, by its code
  /// (`budget.began.USD`): dollars assigned first don't start the tugrik
  /// budget, nor the other way round (#163). Without one, [began].
  static String beganIn(Currency c) => '$began.${c.code}';

  /// The currency amounts are in, set with [began], so adding accounts in
  /// the other currency can't change what the amounts mean.
  static const currency = 'budget.currency';

  /// The pay the Budget page was last viewed by, which a month's Assigned
  /// is split by (#468).
  static const splitBy = 'budget.splitBy';

  /// Set once the months already assigned from this month on were split by
  /// paycheck, at the first launch with #468 (owner's pick).
  static const splitOnce = 'budget.splitOnce';

  /// '1' once the first-month offer was answered with "Keep".
  static const keptStart = 'budget.keptStart';

  /// '1': the budget uses all of the money in its bank and cash accounts
  /// (owner, 2026-12-26: "Every dollar has a job"): what they held when it
  /// began, and what an account added since held when it was added
  /// ([hadOf]). Set by setup, and once for a budget from before
  /// (`correctHadBefore`).
  static const hadAll = 'budget.hadAll';

  /// The day setup's balances are as of (owner, 2026-11-23, #618): opening
  /// balances up to it are what the household had when the budget began.
  static String hadFrom(Currency c) => 'budget.hadFrom.${c.code}';

  /// Before [hadAll]: what the household had when the budget began, as an
  /// amount in the currency's smallest units (#461), typed in Settings or
  /// kept by setup. Read only where neither of the two above is set.
  static String hadBefore(Currency c) => 'budget.hadBefore.${c.code}';

  /// 'yes': a category picked as a Fund with no amount set (#429). With no
  /// plan to say its money is built up, this keeps it on the Fund card;
  /// it changes no figure.
  static String fund(int categoryId) => 'budget.fund.$categoryId';

  /// How important a category is to its owner (#901), then its id: an
  /// [Importance]'s name. Unset is [Importance.mustHave] (owner,
  /// 2026-12-26: "By default, they should all be 'Must have' unless the
  /// user changes it"), so a ledger from before needs no upgrade.
  static const importancePrefix = 'budget.importance.';
  static String importance(int categoryId) => '$importancePrefix$categoryId';

  /// Prefix, then a spending category's id: `YYYY-MM-DD`, the day its
  /// spending counts from when that's later than [began]. Set when its
  /// currency is changed, to the start of that period: what was paid in
  /// the new currency before then was never counted against it, and
  /// doesn't start it off overspent.
  static const fromPrefix = 'budget.from.';

  /// Prefix, then a mortgage or student loan's id: the spending category
  /// its payments come out of.
  static const loanPrefix = 'budget.loan.';
}

/// A category's type, as the New category window's cards and Edit name it
/// (owner, 2026-11-13, #429). Not stored on the computer: it comes from the
/// answers a category already has (a due date or not, spent each period or
/// built up, shown on Savings as a goal, [BudgetKeys.fund]). A phone sends
/// the one picked for a category it made, for what a plan can't say.
enum CategoryType { dayToDay, fund, bill, goal }

/// The type category [id] is now, from its answers, as Edit opens on it
/// (#429) and the Budget page sections it (#469): a due date is a bill, or
/// a goal when it's shown on Savings as one (never the Safety net);
/// otherwise money spent within its period is day-to-day and money built
/// up is a fund. One with no plan is a fund when it was picked as one
/// ([BudgetKeys.fund]) or is the Safety net, which Edit opens as built up.
CategoryType typeOf(LedgerData data, int id) {
  final p = data.plans[id];
  final account = data.accounts[id];
  final safetyNet = account != null && isSafetyNet(account);
  if (p == null) {
    return safetyNet || data.prefs[BudgetKeys.fund(id)] == 'yes'
        ? CategoryType.fund
        : CategoryType.dayToDay;
  }
  if (p.kind == PlanKind.byDate) {
    return data.prefs[ReadyKeys.goal(id)] == 'yes' && !safetyNet
        ? CategoryType.goal
        : CategoryType.bill;
  }
  return p.spentEach ? CategoryType.dayToDay : CategoryType.fund;
}

/// How important a category is, most important first (#901, the owner's
/// pick of three levels over one ranked list). When money is short,
/// Fix over-allocation takes from the last of these first, and Fill
/// categories gives to the first of them first.
enum Importance {
  mustHave,
  important,
  canWait;

  /// What [BudgetKeys.importance] holds: nothing for the default.
  String? get stored => this == mustHave ? null : name;

  static Importance read(String? stored) =>
      values.where((x) => x.name == stored).firstOrNull ?? mustHave;
}

Importance importanceOf(LedgerData data, int id) =>
    Importance.read(data.prefs[BudgetKeys.importance(id)]);

/// [xs] by how important each is, the most important first; those alike
/// keep the order they came in.
List<AccountInfo> byImportance(LedgerData data, List<AccountInfo> xs) => [
  for (final level in Importance.values)
    ...xs.where((x) => importanceOf(data, x.id) == level),
];

/// Whether category [id]'s money is built up for something later, and
/// stays when a period ends: its Budget row says so, on the computer and
/// the phone. Not the Safety net, which has a place of its own.
bool isBuildingUp(LedgerData data, int id) {
  final account = data.accounts[id];
  return account != null &&
      !isSafetyNet(account) &&
      typeOf(data, id) == CategoryType.fund &&
      (data.plans[id]?.rollover ?? true);
}

bool isUncategorized(AccountInfo a) =>
    a.type == AccountType.expense && uncategorizedNames.contains(a.name);

/// Whether a row in [currency] filed under [category] is counted there
/// (rule 28): a spending category is in one currency; Income and "Not
/// categorized" take any. The ledger's dropdowns offer only these.
bool categoryTakes(AccountInfo category, Currency currency) =>
    category.isIncome ||
    isUncategorized(category) ||
    category.currency == currency;

/// The pay a month's Assigned is split by (owner, 2026-11-15, #468): the
/// one the Budget page is viewed by, else the one last viewed by
/// ([BudgetKeys.splitBy]) while it's still a pay, else the first pay.
/// Null with no pay: a deleted one doesn't split anything (code review).
PaySchedule? splitScheduleOf(LedgerData data) =>
    data.periodSchedule ??
    data.paySchedules
        .where((p) => '${p.id}' == data.prefs[BudgetKeys.splitBy])
        .firstOrNull ??
    data.paySchedules.firstOrNull;

/// The next expected paycheck in each pool. Prefer the actual scheduled
/// date, including changes made in the register.
Map<Currency, DateTime> nextPaydaysByCurrency(LedgerData data, DateTime day) {
  final next = <Currency, DateTime>{};
  for (final pay in data.paySchedules) {
    final bank = data.accounts[pay.accountId];
    if (bank == null || bank.archived || bank.deleted) continue;
    final scheduled =
        data
            .registerFor(bank.id)
            .scheduled
            .where(
              (r) =>
                  r.payScheduleId == pay.id &&
                  r.amount > 0 &&
                  !dateOnly(r.date).isBefore(day),
            )
            .map((r) => dateOnly(r.date))
            .toList()
          ..sort();
    final date = scheduled.firstOrNull ?? pay.comingAfter(day);
    if (date.isBefore(next[bank.currency] ?? payNever)) {
      next[bank.currency] = date;
    }
  }
  return next;
}

/// One spending category in one period.
class EnvelopeLine {
  const EnvelopeLine({
    required this.assigned,
    required this.spent,
    required this.left,
    required this.fromBefore,
    this.currency = Currency.mnt,
    this.plan,
    this.otherRows = 0,
    this.otherAmount = 0,
    this.otherCurrency,
    this.paidOn,
    this.billPaymentsDue = const {},
    this.nextBill,
    this.nextAssigned = 0,
    this.counted = 0,
  });

  /// This period's spending that counts against it: since the budget
  /// began, in its currency. [spent] shows the whole period's.
  final int counted;

  /// The currency the category is in (rule 28): its amounts, its plan,
  /// and the only spending that counts against it.
  final Currency currency;

  /// The day the bill that counts in this period was last paid, when it
  /// has one and a row was tied to it (a scheduled bill confirmed, or a
  /// payment taken as the bill; ADR 0004 "A bill paid another way"). The
  /// bill's date places it, as [spent] counts it: rent for 11.01 paid
  /// 10.30 is November's. Null otherwise. For "paid 10.30" on its line
  /// (#274).
  final DateTime? paidOn;

  /// Actual due dates in the viewed span and whether each has been paid.
  /// A plan's funding period can start a month before the bill is due.
  final Map<DateTime, bool> billPaymentsDue;

  /// A payment due next month but funded before the next paycheck.
  /// Its assignment belongs to the due month, outside this line's Assigned.
  final BudgetSpan? nextBill;
  final int nextAssigned;
  int get laterNeed => max(0, (plan?.later ?? 0) - nextAssigned);

  /// Older ledgers kept both installments together. Preserve the part
  /// above this month's need when clearing or separating those dates.
  int get carriedBill => nextBill == null
      ? 0
      : min(laterNeed, max(0, assigned - max(0, plan!.planned - plan!.later)));

  /// What it had this period to spend: what's left plus what it spent
  /// that counted, so it agrees with Left however Left was reached (money
  /// from before, nothing assigned, the period the budget began in, where
  /// Spent shows the whole period's spending and Left counts only what
  /// came after). For a category that doesn't carry over, what went back
  /// to not assigned inside the period is out (code review).
  int get had => left + counted;

  /// What of that is used: the spending that counted, never below zero.
  int get used => counted < 0 ? 0 : counted;

  /// Rows filed under it in another currency since the budget began,
  /// which aren't counted (they stay until they're fixed): how many, what
  /// they add up to, and in what.
  final int otherRows;
  final int otherAmount;
  final Currency? otherCurrency;

  /// Assigned for this period.
  final int assigned;

  /// Spent in this period: positive is spending, a refund takes it down.
  final int spent;

  /// What the category holds at the period's end (today, for this one).
  final int left;

  /// What it held when the period began.
  final int fromBefore;

  /// Its plan worked out for this period, when it has one (rule 27).
  final PlanLine? plan;

  /// What its plan still wants assigned this period.
  int get toAssign {
    final p = plan;
    return p == null
        ? 0
        : max(0, p.planned - assigned - min(nextAssigned, p.later));
  }

  /// How much of [toAssign] should already have been in before this
  /// period: what "short" names.
  int get short {
    final p = plan;
    return p == null ? 0 : (toAssign < p.overdue ? toAssign : p.overdue);
  }
}

/// A category's plan in one period (rule 27).
class PlanLine {
  const PlanLine({
    required this.plan,
    required this.each,
    required this.planned,
    this.overdue = 0,
    this.due,
    this.done = false,
    this.wentBack = 0,
    this.waiting = false,
    this.lastPeriod = false,
    this.billsLeft = false,
    this.ended = false,
    this.approx = false,
    this.shares = const [],
    this.held = const [],
    this.wentBackOn,
    this.once = false,
    this.onceFrom,
    this.usual = 0,
    this.late = false,
    this.toward = 0,
    this.pastDate = false,
    this.finished = false,
    this.noBills = const [],
    this.dueHere = false,
    this.unpaidBefore,
    this.owed = 0,
    this.later = 0,
    this.bills = const [],
    this.unpaidHere = const [],
    this.goalLeft = 0,
    this.goalLeftOf,
    this.overrun = 0,
    this.wasEach,
    this.eachIfMoved,
    this.goalShown = false,
  });

  /// A repeating goal's row says its two figures apart (#425): something
  /// is left from [goalLeftOf], it ran over this period, or what ran over
  /// still has the category below zero. The bar names the next date then,
  /// on the computer and the phone alike.
  final bool goalShown;

  /// What [each] would be with [goalLeft] counted toward the next one now
  /// ("I'm done spending", #425): the message says it before it's done.
  final int? eachIfMoved;

  /// A repeating goal after a date (#425): what is left to spend from the
  /// one at [goalLeftOf], kept apart from what's saved for the next
  /// ([toward]). 0 once it's spent, moved, or counted toward the next one
  /// ([ReadyKeys.goalMoved]).
  final int goalLeft;

  /// The date gone by that [goalLeft] or [overrun] is from.
  final DateTime? goalLeftOf;

  /// A repeating goal: what spending ran past the money of the date gone
  /// by, in the period it ran out. It comes out of the next one's, so
  /// [toward] is that much less and the part is worked out again (#425).
  final int overrun;

  /// The part this period would have asked without the [overrun] that
  /// came this period: "was ₮583,400". Null when nothing ran over here.
  final int? wasEach;

  /// The bill before the one this period saves for, when there was one
  /// and no payment has been entered for it: its money is still in the
  /// category, kept apart from what the next one asks (#357). The row
  /// stays on it until its row is in (owner, 2026-12-14, #764). Null once
  /// it's paid, when it was skipped, and before the plan's first bill.
  final DateTime? unpaidBefore;

  /// What payments from an earlier period's part still lack here (#922): an
  /// earlier period was to set it aside and didn't, and the payment is
  /// still to make, or was made in this period. In [planned].
  final int owed;

  /// What of [planned] is for each payment, by its due date, where it is
  /// for more than one.
  final List<({DateTime date, int amount})> bills;

  /// The part of [planned] that is for payments due after this period ends:
  /// Fill categories gives it last (#929).
  final int later;

  /// The bills due in this period with no payment entered (#924).
  final List<DateTime> unpaidHere;

  final CategoryPlan plan;

  /// The bills that fell in this period and won't come, soonest first
  /// (#357): said on the line, each with Bring it back. Not one paid ahead
  /// with the bill before it: that one did come.
  final List<DateTime> noBills;

  /// Beside [shares], what this span already holds of each, in the same
  /// order: the row names only the part still to come in (#468).
  final List<int> held;

  /// The bill [due] counts in the period on screen: the one Skip this bill
  /// would skip there.
  final bool dueHere;

  /// A once-only amount by a date: the part each period asks while it's
  /// kept up with, from the plan's first period to its date.
  final int usual;

  /// A goal whose date has passed short, still asking its [usual] part
  /// rather than all of the rest at once ([ReadyKeys.goalLate]).
  final bool late;

  /// An amount by a date: what counts toward it through this period, as
  /// the parts are worked out: what the category held when the plan began
  /// (one that repeats: what it carried toward this date), and every
  /// amount assigned since. Spending on the thing itself doesn't take it
  /// down (owner, 2026-11-13: presents bought early aren't falling behind).
  final int toward;

  /// A once-only amount whose date is before this period: a bill would be
  /// overdue now.
  final bool pastDate;

  /// A goal past its date that the person said is done: it asks for
  /// nothing more, short or not.
  final bool finished;

  /// A set amount seen by its own period, which was given an amount of its
  /// own ([CategoryPlan.once]): [each] is that one, not the plan's.
  final bool once;

  /// The day the own period [once] is about starts.
  final DateTime? onceFrom;

  /// [planned] is a share, by days, of what the plan's own period still
  /// wants: the period on screen isn't the plan's (a monthly allowance
  /// seen by a fortnight's pay, or the other way round). Said as "about".
  final bool approx;

  /// A set amount seen by another period than its own: what each of its
  /// own periods the span touches wants in the span, dated where that
  /// period and the span first overlap. They add up to [planned]. Money
  /// assigned from this view is dated by them, so each period keeps its
  /// own ([Budget.spread]). Empty when the span is the plan's own period.
  final List<({DateTime date, int amount})> shares;

  /// When [wentBack] went back: the latest of the category's own period
  /// ends in the span, or at its start. Null when nothing went back.
  final DateTime? wentBackOn;

  /// A repeating plan past its last bill (Custom…'s Ends): it asks for
  /// nothing more, and [due] is that last bill.
  final bool ended;

  /// What goes in each period: the set amount, or a dated plan's part,
  /// worked out from what's still missing and the periods left. 0 when
  /// nothing more is asked (a date passed, an amount reached or a cap
  /// held, a period before the plan).
  final int each;

  /// What Assigned should come to this period: [each], plus any more
  /// bills due before the period ends; for a capped plan, no more than
  /// the cap leaves room for.
  final int planned;

  /// What should have been in before this period and wasn't: what
  /// "short" names. For a plan whose date has passed, all of it.
  final int overdue;

  /// The date this period is saving for: the bill's due date, or the day
  /// a one-time amount is wanted by.
  final DateTime? due;

  /// A one-time amount reached (or its date passed), or a capped plan
  /// holding its cap.
  final bool done;

  /// A period before the plan began: it asks for nothing yet.
  final bool waiting;

  /// A dated plan in the last period before its date: [each] is the
  /// rest, said as "this month" rather than "a month".
  final bool lastPeriod;

  /// A period with several of its bills, some paid: [due] is the first of
  /// those still to pay, and the line doesn't say paid yet.
  final bool billsLeft;

  /// A category that doesn't carry over: what was left when the period
  /// before this one ended, which went back to the money not assigned.
  final int wentBack;
}

/// One currency's count on the Budget page, for the period on screen
/// (owner, 2026-11-14, #461): income in, less money out, from the day the
/// budget began. Never the bank: what will happen to an account is the
/// Ledger's to say. The sum the page draws, which always adds up:
/// [income] + [fromBefore] − what was assigned in the period
/// (less what went back) − [overspent] − [loose] − [later] =
/// [notAssigned]. Income
/// that hasn't come ([toCome]) is no part of it.
class BudgetPool {
  const BudgetPool({
    required this.currency,
    required this.notAssigned,
    this.overspent = 0,
    this.loose = 0,
    this.income = 0,
    this.toCome = 0,
    this.fromBefore = 0,
    this.hadBefore = 0,
    this.added = 0,
    this.exchanged = 0,
    this.adjusted = 0,
    this.later = 0,
    this.oldDebt = 0,
  });
  final Currency currency;

  /// What the bank and cash accounts held when the budget began ([hadOf]),
  /// in the period it began in; in a later one it is part of [fromBefore].
  /// Counted as income on that day (owner, 2026-11-17, #461).
  final int hadBefore;

  /// What the accounts added in the period held when they were added
  /// (owner, 2026-12-26); below zero, overdrawn. Earlier periods' is in
  /// [fromBefore].
  final int added;

  /// Money exchanged into this currency in the period, less money
  /// exchanged out of it: gone from one currency's count and come into the
  /// other's (owner, 2026-11-17, #461). Earlier periods' is in
  /// [fromBefore].
  final int exchanged;

  /// What reconcile adjustments in the period did to the accounts, for
  /// Left to assign follows them (#902, "agreed", 2026-12-26). Neither
  /// spent nor income, so Reports leaves it out. Earlier periods' is in
  /// [fromBefore].
  final int adjusted;

  /// Filed under Income in the period, since the budget began.
  final int income;

  /// Regular income the schedules still expect in the period, from today
  /// on. Not counted in [notAssigned] until it arrives, late or not (owner,
  /// 2026-12-24: "the absolute worst" a budget can do "is to make them
  /// think they have more money than they do").
  final int toCome;

  /// What the periods before left: income since the budget began that
  /// wasn't given to a category, less money that went out with no
  /// category. Below zero when more was given out than came in, and it
  /// stays there until later income makes it up.
  final int fromBefore;

  /// What is left to give out at the period's end; below zero, how much
  /// too much was assigned or spent. An overspent category's minus comes
  /// off it: that money went out with nothing behind it.
  final int notAssigned;

  /// Money of this period that later periods were already given: taken off
  /// [notAssigned], so it isn't offered twice (2026-12-24, along the
  /// owner's rule that a budget never makes them think they have more
  /// money than they do). When this period is over, what the ones since
  /// have used of what it left.
  final int later;

  /// The part of [loose] that paid what a credit card or loan with no
  /// payment category already owed when the budget began. It isn't waiting
  /// for a category, so it is named on its own.
  final int oldDebt;

  /// What this currency's overspent categories are over by at the
  /// period's end, together: the coral Left amounts of the list. Covering
  /// an overspend later moves nothing: Assigned goes up and this comes
  /// down by the same amount.
  final int overspent;

  /// Money out in the period with no category behind it: still Not
  /// categorized, in a category since deleted, or a long loan with no
  /// category paid by a plain transfer. Its own figure, so [overspent] can
  /// be checked against the list (budget review).
  final int loose;

  /// What the period's assignments come to in the sum: the amounts
  /// assigned in it, less what went back to not assigned inside it.
  int get assigned =>
      income +
      fromBefore +
      hadBefore +
      added +
      exchanged +
      adjusted -
      overspent -
      loose -
      later -
      notAssigned;

  /// With [notAssigned] below zero, what made it, part by part (#470),
  /// each named by a box of the top card. The parts add up to
  /// −[notAssigned]; all are zero when nothing is short.
  ///
  /// This period's income pays off what the periods before left short
  /// first: what it can't is [ShortBy.carried]. Then what was given out
  /// (Assigned and Saved) past what is left is [ShortBy.assigned]. The
  /// rest is spending the money not assigned couldn't cover. That money
  /// covers overspent categories first, so what's left uncovered is money
  /// out with no category ([ShortBy.loose]) before overspent categories
  /// ([ShortBy.spent]): filing it under a category is its fix. [ahead], by a paycheck, is spending its month
  /// still covers ([spentAhead]): the page counts it with Assigned, not
  /// Overspent.
  ShortBy shortBy({int ahead = 0}) {
    if (notAssigned >= 0) return const ShortBy();
    final short = -notAssigned;
    // Money exchanged out is its own cause, after what the periods before
    // left short (budget review): not "short from October".
    final out = exchanged < 0 ? -exchanged : 0;
    // So is starting overdrawn (#617): not "short from October" in a
    // budget's first period, which had no October. This period's income
    // covers it first.
    final had = hadBefore + added;
    final od = had < 0 ? -had : 0;
    final off = adjusted < 0 ? -adjusted : 0;
    final there =
        income + fromBefore + had + exchanged + out + adjusted + off + od;
    final carried = there < 0 ? min(-there, short) : 0;
    final overdrawnPart = (od - max(there, 0))
        .clamp(0, short - carried)
        .toInt();
    final available = max(max(there, 0) - od, 0);
    final exchangedPart = (out - available)
        .clamp(0, short - carried - overdrawnPart)
        .toInt();
    final kept = max(available - out, 0);
    final adjustedPart = (off - kept)
        .clamp(0, short - carried - overdrawnPart - exchangedPart)
        .toInt();
    final left = max(kept - off, 0);
    final named = carried + overdrawnPart + exchangedPart + adjustedPart;
    final past = (assigned + later + ahead - left)
        .clamp(0, short - named)
        .toInt();
    final rest = short - named - past;
    final loosePart = min(rest, loose);
    return ShortBy(
      carried: carried,
      overdrawn: overdrawnPart,
      exchanged: exchangedPart,
      adjusted: adjustedPart,
      assigned: past,
      spent: rest - loosePart,
      loose: loosePart,
    );
  }
}

/// What made a [BudgetPool]'s result short ([BudgetPool.shortBy]).
class ShortBy {
  const ShortBy({
    this.carried = 0,
    this.overdrawn = 0,
    this.assigned = 0,
    this.spent = 0,
    this.loose = 0,
    this.exchanged = 0,
    this.adjusted = 0,
  });

  /// Money exchanged into another currency, past what there was (#461).
  final int exchanged;

  /// Taken off by reconcile adjustments, past what there was (#902).
  final int adjusted;

  /// The accounts were overdrawn when the budget began, past what came in
  /// since (#617).
  final int overdrawn;

  /// Left short by the periods before, more than this period's income.
  final int carried;

  /// Given out past what there is.
  final int assigned;

  /// Overspent categories, past what wasn't assigned.
  final int spent;

  /// Money out with no category, past what wasn't assigned.
  final int loose;

  int get total =>
      carried + overdrawn + exchanged + adjusted + assigned + spent + loose;

  /// How many of them are in it.
  int get causes => [
    carried,
    overdrawn,
    exchanged,
    adjusted,
    assigned,
    spent,
    loose,
  ].where((v) => v > 0).length;

  @override
  bool operator ==(Object other) =>
      other is ShortBy &&
      other.carried == carried &&
      other.overdrawn == overdrawn &&
      other.exchanged == exchanged &&
      other.adjusted == adjusted &&
      other.assigned == assigned &&
      other.spent == spent &&
      other.loose == loose;

  @override
  int get hashCode => Object.hash(
    carried,
    overdrawn,
    exchanged,
    adjusted,
    assigned,
    spent,
    loose,
  );

  @override
  String toString() =>
      'ShortBy(carried: $carried, exchanged: $exchanged, adjusted: $adjusted, '
      'assigned: $assigned, '
      'spent: $spent, '
      'loose: $loose)';
}

/// What "Assign what's planned" gives each of [ids], as its new Assigned
/// (owner, 2026-12-24: the button stops when the money runs out). First
/// each one's overspending is covered, which takes nothing from [free],
/// since it already came off; then, in the order given, the rest of each
/// plan for as long as there is money. So a small overspend covers itself
/// and doesn't put the rest of that category's plan ahead of rent. A
/// category whose amount wouldn't change is left out.
///
/// Where a later period already gave a category the money, covering it here
/// does take from [free] (#871): [covers] then says how much of a
/// category's overspending is still free to cover, and the rest of it
/// waits its turn with the rest of the plans.
///
/// Among categories of the same [importance], what this period needs comes
/// before payments due after it ends ([PlanLine.later]): next month's rent
/// doesn't take this month's food (owner, 2026-12-26, #929).
Map<int, int> assignWithin(
  Budget budget,
  Iterable<int> ids,
  int free, {
  Map<int, int> covers = const {},
  Importance Function(int id)? importance,
  int Function(List<int> ids, int left)? reserveAhead,
  int Function(int category, int amount)? takeFromAccount,
}) {
  var left = max(free, 0);
  final given = <int, int>{};
  // What each still wants, less its overspending: what's due after the
  // period ends, and the rest.
  final wants = <int, ({int now, int later})>{};
  for (final id in ids) {
    final line = budget.lines[id];
    if (line == null || (line.toAssign <= 0 && reserveAhead == null)) continue;
    final covered = covers[id] ?? min(max(-line.left, 0), line.toAssign);
    given[id] = covered;
    final rest = line.toAssign - covered;
    final later = min(line.laterNeed, rest);
    wants[id] = (now: rest - later, later: later);
  }
  void give(int id, int most) {
    final wanted = min(most, left);
    final more = takeFromAccount?.call(id, wanted) ?? wanted;
    left -= more;
    given[id] = given[id]! + more;
  }

  final groups = <Importance?, List<int>>{};
  for (final id in wants.keys) {
    (groups[importance?.call(id)] ??= []).add(id);
  }
  for (final group in groups.values) {
    for (final id in group) {
      give(id, wants[id]!.now);
    }
    for (final id in group) {
      give(id, wants[id]!.later);
    }
    if (left > 0 && reserveAhead != null) left -= reserveAhead(group, left);
  }
  return {
    for (final MapEntry(key: id, value: v) in given.entries)
      if (v > 0) id: budget.lines[id]!.assigned + v,
  };
}

/// Spent ahead (owner, 2026-11-16, #468: "Say it's ahead, not red"): by a
/// paycheck, a monthly category spent past its part while its month still
/// has money took it from the month's next part. Not red, and the top
/// card counts it with Assigned. By category id, for [budget], the period
/// ending [periodEnd]; empty by month. The Budget page and the popup after
/// another computer's changes both use it, so they name a shortfall alike.
Map<int, int> spentAhead(
  LedgerData data,
  Budget budget, {
  required DateTime periodEnd,
  required DateTime today,
}) {
  if (data.periodSchedule == null) return const {};
  final m = budgetPeriod(periodEnd, null);
  final month = Budget.of(data, start: m.start, end: m.end, today: today);
  return {
    for (final MapEntry(key: id, value: line) in budget.lines.entries)
      if (line.left < 0 &&
          switch (data.plans[id]) {
            null => true,
            final p => p.kind == PlanKind.each && p.payScheduleId == null,
          } &&
          (month.lines[id]?.left ?? -1) >= 0)
        id: -line.left,
  };
}

/// One currency's sum on the Budget page as its boxes read (#461, #470),
/// worked out once so the computer's page and the phone's show the same
/// figures and both add up: the income that has come, less what
/// was [given] (Assigned, with spent ahead counted in), put [aside]
/// (Saved) and [overspent], is [BudgetPool.notAssigned].
class BudgetSum {
  const BudgetSum({
    required this.pool,
    required this.given,
    required this.aside,
    required this.ahead,
    required this.overspent,
    required this.cause,
    required this.spent,
  });
  final BudgetPool pool;

  /// What went out in the period (owner, 2026-11-26, #668): every
  /// category's Spent, Saved's too, and the money out with no category
  /// yet ([BudgetPool.loose]), which the line under the sum names.
  final int spent;

  /// Assigned, less what sits under Saved, with spent ahead counted in.
  final int given;

  /// Put aside in the period: what sits under Saved in the list, in its
  /// own box so Assigned is the Total row's.
  final int aside;

  /// Spent ahead in this currency: not overspent (owner, 2026-11-16).
  final int ahead;

  /// What the overspent categories are over by, less what is spent ahead.
  final int overspent;

  /// What made the result short, below zero (#470).
  final ShortBy cause;

  /// More was given out or spent than there is: the result is coral.
  bool get over => pool.notAssigned < 0;

  /// The sum for [pool], from [budget]'s lines for the [spending]
  /// categories, [saved] the ones under Saved and [aheadBy] from
  /// [spentAhead].
  factory BudgetSum.of(
    BudgetPool pool, {
    required Budget budget,
    required Iterable<AccountInfo> spending,
    required Set<int> saved,
    required Map<int, int> aheadBy,
  }) {
    final c = pool.currency;
    var aside = 0;
    for (final x in spending) {
      if (x.currency == c && saved.contains(x.id)) {
        aside += budget.lines[x.id]?.assigned ?? 0;
      }
    }
    if (aside < 0) aside = 0;
    var ahead = 0;
    for (final x in spending) {
      if (x.currency == c) ahead += aheadBy[x.id] ?? 0;
    }
    if (ahead > pool.overspent) ahead = pool.overspent;
    // Every category's, archived ones too: an archived category's money
    // went out all the same, and the Reports page counts it (#704 review).
    var spent = pool.loose;
    for (final line in budget.lines.values) {
      if (line.currency == c) spent += line.spent;
    }
    return BudgetSum(
      pool: pool,
      given: pool.assigned - aside + ahead,
      aside: aside,
      ahead: ahead,
      overspent: pool.overspent - ahead,
      cause: pool.shortBy(ahead: ahead),
      spent: spent,
    );
  }
}

enum _DebtChange { purchase, payment, adjustment }

typedef _DebtEvent = ({
  DateTime d,
  String time,
  int id,
  int amount,
  _DebtChange kind,
});

class Budget {
  Budget._({
    required this.currency,
    required this.began,
    required this.lines,
    required this.cameIn,
    required this.cameInUncategorized,
    required this.pools,
    required this.unassignedSpent,
    required this.oldDebts,
    required this._funding,
  });

  final AccountFunding Function(BudgetPool) _funding;
  final _byAccount = <Currency, AccountFunding>{};
  AccountFunding byAccount(BudgetPool pool) =>
      _byAccount.putIfAbsent(pool.currency, () => _funding(pool));

  /// The budget's first currency: new categories start in it, and its
  /// pool comes first.
  final Currency currency;

  /// Each currency with accounts or categories in it, [currency] first.
  final List<BudgetPool> pools;

  BudgetPool get _main => pools.first;

  /// The day the budget began; null until an amount is assigned.
  final DateTime? began;

  /// Each spending category (archived ones included: money can still sit
  /// in one), for the period asked for. Not "Not categorized".
  final Map<int, EnvelopeLine> lines;

  /// Each income category: what came in during the period.
  final Map<int, Map<Currency, int>> cameIn;

  /// Money that came in during the period and is still in Not categorized
  /// (imported pay waits there), by currency: said beside Income, which
  /// doesn't count it (owner, 2026-10-28, #182).
  final Map<Currency, int> cameInUncategorized;

  /// In [currency]: income since the budget began, less what was given to
  /// categories or went out with nothing behind it, through the period's
  /// end ([BudgetPool.notAssigned]). Negative when more was given out
  /// than came in.
  int get notAssigned => _main.notAssigned;

  /// Each credit card or consumer loan with no payment category, by
  /// account: how much of what it owed when the budget began is still
  /// owed, and how much was paid off in the period. Paying that off is
  /// money out with nothing behind it ([BudgetPool.oldDebt]).
  final Map<int, ({int owed, int paid})> oldDebts;

  /// This period's spending since the budget began in categories nothing
  /// was assigned to: what the first-month offer names.
  final ({int count, int amount}) unassignedSpent;

  /// Accounts whose balance counts as money to budget: cash and bank, and
  /// nothing else (ADR 0004, "What's owed is not the Budget page's job").
  /// What a credit card or loan owes is tracked on the Savings page; here
  /// only its payment matters, which is budgeted as a category like rent.
  static bool counts(AccountInfo a, Currency main) =>
      a.type == AccountType.asset && !a.deleted && a.currency == main;

  /// Accounts a category can be spent from: cash, bank and credit cards (a
  /// card is an account; if they plan to pay with it, let them — ADR 0004).
  /// Wider than [counts], which is only about where money sits: a card holds
  /// none but is spent from all the time. A mortgage or student loan is
  /// neither, so it's out of both.
  static bool spendable(AccountInfo a, Currency c) =>
      a.isBalanceSheet && !a.deleted && a.currency == c && !isLongLoan(a);

  static bool isLongLoan(AccountInfo a) =>
      a.role == AccountRole.mortgage || a.role == AccountRole.studentLoan;

  /// The currency the budget counts in: the one it began in, for as long
  /// as an account or a category is in it. Once the last of those is gone
  /// (every dollar account deleted), it's the currency the accounts are in,
  /// so the Budget page doesn't lead with a currency nothing is in.
  static Currency currencyOf(LedgerData whole) {
    final data = whole.budgetView();
    final code = data.prefs[BudgetKeys.currency];
    if (code != null) {
      final began = Currency.fromCode(code);
      final inUse = data.accounts.values.any(
        (a) =>
            !a.deleted &&
            a.currency == began &&
            (a.isBalanceSheet ||
                (a.isCategory && !a.isIncome && !isUncategorized(a))),
      );
      if (inUse) return began;
    }
    return mainCurrency(data);
  }

  /// The day the budget began in its own currency: its key, else the
  /// first amount assigned in that currency; null before any.
  static DateTime? beganOf(LedgerData whole) {
    final data = whole.budgetView();
    if (data.prefs[BudgetKeys.began] case final String day) {
      return parseDateKey(day);
    }
    final main = currencyOf(data);
    DateTime? first;
    for (final b in data.budgetAmounts) {
      final a = data.accounts[b.categoryId];
      if (a == null || a.deleted || a.currency != main) continue;
      final d = dateOnly(b.date);
      if (first == null || d.isBefore(first)) first = d;
    }
    return first;
  }

  /// The day the budget began in [c]: its own key, else the budget's, else
  /// the first amount assigned in it; null before any.
  static DateTime? firstDayOf(LedgerData whole, Currency c) {
    final data = whole.budgetView();
    if (c == currencyOf(data)) return beganOf(data);
    final stored =
        data.prefs[BudgetKeys.beganIn(c)] ?? data.prefs[BudgetKeys.began];
    if (stored != null) return parseDateKey(stored);
    DateTime? first;
    for (final b in data.budgetAmounts) {
      final a = data.accounts[b.categoryId];
      if (a == null || a.deleted || a.currency != c) continue;
      final d = dateOnly(b.date);
      if (first == null || d.isBefore(first)) first = d;
    }
    return first;
  }

  /// The spending category a long loan's payments come out of, if any.
  static int? loanCategory(LedgerData data, int loanId) =>
      int.tryParse(data.prefs['${BudgetKeys.loanPrefix}$loanId'] ?? '');

  /// The card or loan whose payments come out of category [categoryId], if
  /// any: skipping its bill leaves the balance owing (#363).
  static int? loanOfCategory(LedgerData data, int categoryId) {
    for (final e in data.prefs.entries) {
      if (!e.key.startsWith(BudgetKeys.loanPrefix)) continue;
      if (int.tryParse(e.value) != categoryId) continue;
      final loan = int.tryParse(e.key.substring(BudgetKeys.loanPrefix.length));
      if (loan != null) return loan;
    }
    return null;
  }

  /// The budget for the period [start]–[end], as of [today].
  static Budget of(
    LedgerData whole, {
    required DateTime start,
    required DateTime end,
    required DateTime today,
  }) => _of(whole, start: start, end: end, today: today, lookAhead: true);

  /// [lookAhead]: take what later periods were given off this one's count
  /// ([BudgetPool.later]). Off for those later periods themselves, whose
  /// own counts it reads.
  static Budget _of(
    LedgerData whole, {
    required DateTime start,
    required DateTime end,
    required DateTime today,
    required bool lookAhead,
  }) {
    // The budget open on the screen, counted on its own (#675).
    final data = whole.budgetView();
    final main = currencyOf(data);
    final s = dateOnly(start), e = dateOnly(end);
    bool within(DateTime d) => !d.isBefore(s) && !d.isAfter(e);

    // Spending categories that still exist; a deleted one's money goes
    // back to not assigned (a merge moved its amounts first).
    final envelopes = {
      for (final a in data.accounts.values)
        if (a.type == AccountType.expense && !a.deleted && !isUncategorized(a))
          a.id,
    };
    final uncategorized = {
      for (final a in data.accounts.values)
        if (!a.deleted && isUncategorized(a)) a.id,
    };
    Currency currencyOfCategory(int id) => data.accounts[id]!.currency;
    // Paying a credit card or loan is its category's spending, when the two
    // are in the same currency: the payment is budgeted like rent, and what's
    // owed is the Savings page's business.
    final loans = <int, int>{};
    // A deleted card that was paid off counts as it did (#890).
    bool gone(AccountInfo a) => a.deleted && !data.paidOffCards.contains(a.id);
    for (final a in data.accounts.values) {
      if (gone(a) || !a.isOwed) continue;
      final c = loanCategory(data, a.id);
      if (c != null &&
          envelopes.contains(c) &&
          currencyOfCategory(c) == a.currency) {
        loans[a.id] = c;
      }
    }

    final by = data.periodSchedule;
    final plans = {
      for (final p in data.plans.values)
        if (envelopes.contains(p.categoryId)) p.categoryId: p,
    };
    // Categories whose balance on a given day matters: one that doesn't
    // carry over is emptied at each period's end, and a bill or goal
    // starts from what the category held when its plan began.
    final dated = <int, List<({DateTime date, int amount})>>{
      for (final p in plans.values) p.categoryId: [],
    };

    final earliest = <Currency, DateTime>{};
    final assigned = <int, int>{}, assignedBy = <int, int>{};
    for (final b in data.budgetAmounts) {
      if (!envelopes.contains(b.categoryId)) continue;
      final d = dateOnly(b.date);
      dated[b.categoryId]?.add((date: d, amount: b.amount));
      final c = currencyOfCategory(b.categoryId);
      if (earliest[c] == null || d.isBefore(earliest[c]!)) earliest[c] = d;
      if (!d.isAfter(e)) {
        assignedBy[b.categoryId] = (assignedBy[b.categoryId] ?? 0) + b.amount;
      }
      if (within(d)) {
        assigned[b.categoryId] = (assigned[b.categoryId] ?? 0) + b.amount;
      }
    }
    final stored = data.prefs[BudgetKeys.began];
    final began = stored != null ? parseDateKey(stored) : earliest[main];
    // Each currency's own first day: its key, else the budget's, else its
    // first amount.
    DateTime? beganFor(Currency c) {
      if (c == main) return began;
      final own = data.prefs[BudgetKeys.beganIn(c)];
      if (own != null) return parseDateKey(own);
      return stored != null ? parseDateKey(stored) : earliest[c];
    }

    // Money out is counted once, when it's spent (owner's pick,
    // 2026-11-17, #461): what was bought on a credit card or loan since
    // the budget began was counted in its category when it was bought, so
    // paying the card counts in its payment category only for what the
    // card already owed when the budget began. Cover purchases already
    // counted by the budget before applying the rest to old debt (#925).
    // A card or loan with no payment category counts the same part, as
    // money out with nothing behind it: that money is gone (2026-12-24).
    final loanPart = <int, Map<int, int>>{};
    final stillOwed = <int, int>{}, oldPaid = <int, int>{};
    final givenBack = <int, int>{};
    final cardPurchases = <int, int>{};
    final openings = _openings(data);
    final owing = [
      ...loans.keys,
      for (final a in data.accounts.values)
        if (a.isOwed && !gone(a) && !isLongLoan(a) && loans[a.id] == null) a.id,
    ];
    for (final loan in owing) {
      final c = data.accounts[loan]!.currency;
      final starts = beganFor(c);
      if (starts == null) continue;
      var owed = 0;
      final card = !isLongLoan(data.accounts[loan]!);
      final activity = <_DebtEvent>[];
      for (final t in data.countedTxns) {
        if (t.scheduled) continue;
        final d = dateOnly(t.date);
        // An opening balance is owed from before, whatever day it's dated:
        // setup dates it the day it's typed, often after the budget's
        // first day (budget review).
        final opening = t.entries.any(
          (x) =>
              data.accounts[x.accountId]?.name == openingBalancesAccountName &&
              data.accounts[x.accountId]?.type == AccountType.equity,
        );
        final money = t.entries.any((x) {
          final a = data.accounts[x.accountId];
          return x.amount < 0 && x.currency == c && a != null && counts(a, c);
        });
        // A long loan's changes nothing (#902).
        final adjusted = card && _isAdjustment(data, t);
        for (final x in t.entries) {
          if (x.accountId != loan || x.currency != c) continue;
          if (!opening && !d.isBefore(starts) && !d.isAfter(e) && card) {
            cardPurchases[loan] = (cardPurchases[loan] ?? 0) - x.amount;
          }
          if (d.isBefore(starts) || opening) {
            owed -= x.amount;
          } else if (x.amount > 0 && (money || adjusted)) {
            activity.add((
              d: d,
              time: t.time ?? '',
              id: t.id,
              amount: x.amount,
              kind: adjusted ? _DebtChange.adjustment : _DebtChange.payment,
            ));
          } else if (card) {
            // Match the outflows charged below, including expenses without
            // a live category and an increase in debt at reconciliation.
            // A receipt still in Not categorized isn't a refund yet.
            var purchases = adjusted ? -x.amount : 0;
            if (!adjusted) {
              for (final line in t.entries) {
                if (line.currency != c ||
                    data.accounts[line.accountId]?.type !=
                        AccountType.expense ||
                    (line.amount < 0 &&
                        uncategorized.contains(line.accountId))) {
                  continue;
                }
                purchases += line.amount;
              }
            }
            if (purchases != 0) {
              activity.add((
                d: d,
                time: t.time ?? '',
                id: t.id,
                amount: purchases.clamp(min(0, -x.amount), max(0, -x.amount)),
                kind: _DebtChange.purchase,
              ));
            }
          }
          // A payment out of the bank's opening balance but still in this
          // one's: what the card or loan is said to have owed was already
          // less by it, so it owed that much more before.
          if (x.amount > 0 &&
              !opening &&
              hadAsOf(data.prefs, c, starts) != null &&
              _stillInside(openings, t, x)) {
            owed += x.amount;
          }
        }
      }
      // Imports can insert older purchases. Never charge a payment for
      // something bought later, even in the same budget period.
      activity.sort((a, b) {
        final byDay = a.d.compareTo(b.d);
        if (byDay != 0) return byDay;
        final byTime = a.time.compareTo(b.time);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
      final parts = loanPart[loan] = {};
      var unpaid = 0, coveredPurchases = 0;
      for (final p in activity) {
        var towardDebt = p.amount;
        if (p.kind == _DebtChange.purchase) {
          unpaid += p.amount;
          if (unpaid >= 0) continue;
          // A refund after payment frees part of the earlier payment
          // for old debt. Recognize it on the refund day so a later
          // return can't rewrite a previous period or create bank cash.
          towardDebt = min(-unpaid, coveredPurchases);
          unpaid = 0;
          coveredPurchases -= towardDebt;
          if (towardDebt == 0) continue;
        } else if (p.kind == _DebtChange.payment) {
          final covered = min(unpaid, p.amount);
          unpaid -= covered;
          coveredPurchases += covered;
          towardDebt -= covered;
        }
        final part = min(towardDebt, max(owed, 0));
        owed -= part;
        if (!p.d.isAfter(e) && cardPurchases.containsKey(loan)) {
          cardPurchases[loan] = cardPurchases[loan]! + part;
        }
        // An adjustment that owes less takes off the old debt first, which
        // was never counted; only the rest gives money back.
        if (p.kind == _DebtChange.adjustment) {
          givenBack[p.id] = p.amount - part;
          unpaid = max(0, unpaid - (p.amount - part));
          continue;
        }
        parts[p.id] = (parts[p.id] ?? 0) + part;
      }
      if (loans[loan] == null) stillOwed[loan] = max(owed, 0);
    }

    final spent = <int, int>{}, spentCounted = <int, int>{};
    final spentBy = <int, int>{};
    final cameIn = <int, Map<Currency, int>>{};
    final cameInUncategorized = <Currency, int>{};
    final otherRows = <int, int>{}, otherAmount = <int, int>{};
    final otherCurrency = <int, Currency>{};
    // What was spent in a repeating plan's category by rows that aren't
    // tied to one of its payments, on the day it was spent.
    final untied = <int, List<({DateTime date, int amount})>>{};
    // [on]: the day the plan counts it, when that isn't [d] (a bill the
    // bank took a day before its date).
    void spend(int id, DateTime d, int amount, bool counted, {DateTime? on}) {
      if (within(d)) {
        spent[id] = (spent[id] ?? 0) + amount;
        if (counted) spentCounted[id] = (spentCounted[id] ?? 0) + amount;
      }
      if (counted) {
        if (!d.isAfter(e)) spentBy[id] = (spentBy[id] ?? 0) + amount;
        dated[id]?.add((date: on ?? d, amount: -amount));
      }
    }

    // A category whose currency was changed counts from that period on.
    final countsFrom = <int, DateTime>{
      for (final id in envelopes)
        if (data.prefs['${BudgetKeys.fromPrefix}$id'] case final String day)
          id: parseDateKey(day),
    };

    // The bills paid with the one before them: skipped, but their money
    // went.
    final paidAhead = <int>{
      for (final e in data.prefs.entries)
        if (e.key.startsWith(billPaidPrefix))
          ...?decodeBillPaid(e.value)?.skipped,
    };
    // Each bill plan's bills there won't be (#357): all of them, and those
    // the person skipped (not paid ahead with the bill before).
    final skippedOf = <int, Set<DateTime>>{}, absentOf = <int, Set<DateTime>>{};
    for (final MapEntry(key: id, value: p) in plans.entries) {
      if (p.kind != PlanKind.byDate) continue;
      final all = skippedBills(data, p);
      if (all.isEmpty) continue;
      skippedOf[id] = all;
      absentOf[id] = all.difference(skippedBills(data, p, only: paidAhead));
    }
    // By category, the day of the last payment of a bill that counts in
    // this period, for "paid 10.30" on its line (#274).
    final paidOn = <int, DateTime>{};
    // And which of its bills those were; and every bill paid, in any
    // period.
    final billsPaid = <int, Set<DateTime>>{}, paidEver = <int, Set<DateTime>>{};
    // Skipped, then paid after all: a payment in its category nearest it
    // ends the skip (owner, 2026-10-21: any payment in a bill's category
    // pays that bill).
    final paidAfterAll = <int, Set<DateTime>>{};
    // The bill a row tied to [category] paid, dated as its spending is
    // counted: the bill it was taken as paid for, else the plan's bill
    // nearest the row, one there won't be passed over.
    DateTime? billDateOf(TxnData t, int category, DateTime d) =>
        decodeBillPaid(data.prefs[billPaidKey(t.id)])?.date ??
        switch (plans[category]) {
          final p? when p.kind == PlanKind.byDate => billDate(
            p,
            d,
            pay: data.payScheduleById(p.payScheduleId),
            skipped: absentOf[category] ?? const {},
          ),
          _ => null,
        };
    // The skipped bill a payment not tied to any bill is nearest, if any.
    DateTime? skippedPaid(int category, DateTime d) {
      final absent = absentOf[category];
      final p = plans[category];
      if (absent == null || p == null) return null;
      final bill = billDate(p, d, pay: data.payScheduleById(p.payScheduleId));
      return absent.contains(bill) ? bill : null;
    }

    // A bill paid: kept on the line of the period the bill counts in
    // (rent for 11.01 paid 10.30 is November's), said by the day it was
    // paid; the latest when there are two.
    // A goal is never "paid": it's spent in several purchases, and a bill
    // is paid once (owner, 2026-11-13, #429).
    // By category, the day each of its bills was paid with money that
    // counted there: a card's payment for what was counted when it was
    // bought took nothing from it.
    final paidDay = <int, Map<DateTime, DateTime>>{};
    void notePaid(
      int category,
      DateTime d,
      DateTime? bill, {
      DateTime? of,
      bool spent = true,
    }) {
      if (bill == null) return;
      (paidEver[category] ??= {}).add(of ?? bill);
      if (spent) (paidDay[category] ??= {})[of ?? bill] = d;
      if (!within(bill) || isGoal(data, category)) return;
      (billsPaid[category] ??= {}).add(of ?? bill);
      final was = paidOn[category];
      if (was == null || d.isAfter(was)) paidOn[category] = d;
    }

    // Payments still to make: a scheduled row waits for each (#922).
    final billsWaiting = <int, Set<DateTime>>{};
    for (final t in data.countedTxns) {
      final id = t.planCategoryId;
      if (!t.scheduled || id == null || isGoal(data, id)) continue;
      final bill = billDateOf(t, id, dateOnly(t.date));
      if (bill != null) (billsWaiting[id] ??= {}).add(bill);
    }

    // What Not assigned is counted from (owner, 2026-11-14, #461: "a
    // budget shouldn't care how much they have in the bank. We should care
    // how much they're getting in vs what they're spending"): income in,
    // less money out, from the day the budget began. By currency, before
    // the period on screen and in it: what was filed under Income, and
    // money out with no category behind it (still Not categorized, in a
    // category since deleted, or a long loan paid by a plain transfer).
    // Before any amount is assigned, the count is the period's own
    // income, and no spending counts yet, in a category or out of one.
    final incomeBefore = <Currency, int>{}, incomeIn = <Currency, int>{};
    final looseBefore = <Currency, int>{}, looseIn = <Currency, int>{};
    final oldDebtIn = <Currency, int>{};
    // Money exchanged from one currency to another: gone from the one,
    // come into the other (owner, 2026-11-17, #461). Signed, in is plus.
    final exchBefore = <Currency, int>{}, exchIn = <Currency, int>{};
    // What reconcile adjustments did to the accounts (#902).
    final adjBefore = <Currency, int>{}, adjIn = <Currency, int>{};
    void tally(
      Map<Currency, int> before,
      Map<Currency, int> inside,
      Currency c,
      DateTime d,
      int v, {
      bool out = false,
    }) {
      final began = beganFor(c);
      if (out && began == null) return;
      final starts = began ?? s;
      if (d.isBefore(starts) || d.isAfter(e)) return;
      final m = d.isBefore(s) ? before : inside;
      m[c] = (m[c] ?? 0) + v;
    }

    for (final t in data.countedTxns) {
      if (t.scheduled) continue;
      final d = dateOnly(t.date);
      // Paid out of money that counts, in this currency.
      bool fromMoney(Currency c) => t.entries.any((x) {
        final a = data.accounts[x.accountId];
        return x.amount < 0 && x.currency == c && a != null && counts(a, c);
      });
      for (final x in t.entries) {
        final a = data.accounts[x.accountId];
        if (a == null) continue;
        if (gone(a)) {
          // Spent all the same, with no category left to hold it.
          if (a.type == AccountType.expense) {
            tally(looseBefore, looseIn, x.currency, d, x.amount, out: true);
          }
          continue;
        }
        // A reconcile adjustment: Left to assign follows the account. One
        // that owes more on a card was bought on it, whatever it was. A
        // long loan isn't money to spend, and neither is its balance.
        if (a.isBalanceSheet &&
            a.currency == x.currency &&
            !isLongLoan(a) &&
            _isAdjustment(data, t)) {
          final v = a.isOwed && x.amount > 0 ? givenBack[t.id] ?? 0 : x.amount;
          tally(adjBefore, adjIn, x.currency, d, v, out: true);
          continue;
        }
        if (a.type == AccountType.equity && a.name == currencyExchangeName) {
          // Into the exchange is out of this currency, and out of it is in;
          // but not when it lands on a credit card or loan: that pays what
          // is owed, and nothing comes in to give out (code review).
          final paysDebt =
              x.amount < 0 &&
              t.entries.any(
                (o) =>
                    o.amount > 0 &&
                    o.currency == x.currency &&
                    data.accounts[o.accountId]?.type == AccountType.liability,
              );
          if (!paysDebt) {
            tally(
              exchBefore,
              exchIn,
              x.currency,
              d,
              -x.amount,
              out: x.amount > 0,
            );
          }
          continue;
        }
        if (a.type == AccountType.income) {
          // Each currency on its own: pay in dollars is dollars.
          if (within(d)) {
            final came = cameIn.putIfAbsent(a.id, () => {});
            came[x.currency] = (came[x.currency] ?? 0) - x.amount;
          }
          tally(incomeBefore, incomeIn, x.currency, d, -x.amount);
        } else if (uncategorized.contains(a.id)) {
          // Money in there is said beside Income and isn't counted until
          // it's filed; money out was spent, whatever it turns out to be.
          if (within(d) && x.amount < 0 && !_betweenOwn(data, t, d)) {
            cameInUncategorized[x.currency] =
                (cameInUncategorized[x.currency] ?? 0) - x.amount;
          }
          if (x.amount > 0) {
            tally(looseBefore, looseIn, x.currency, d, x.amount, out: true);
          }
        } else if (envelopes.contains(a.id)) {
          final from = countsFrom[a.id];
          final starts = beganFor(a.currency);
          final budgetBegun = starts != null && !d.isBefore(starts);
          final counted = budgetBegun && (from == null || !d.isBefore(from));
          if (x.currency != a.currency) {
            // In the other currency: it can't be counted against this
            // category's amounts, so the line says it's there. It went
            // out all the same, in the currency it was paid in, with no
            // category behind it (code review).
            tally(looseBefore, looseIn, x.currency, d, x.amount, out: true);
            if (counted) {
              otherRows[a.id] = (otherRows[a.id] ?? 0) + 1;
              otherAmount[a.id] = (otherAmount[a.id] ?? 0) + x.amount;
              otherCurrency[a.id] = x.currency;
            }
            continue;
          }
          // After the budget began, before the category counts (its
          // currency was changed later): no category holds it either.
          if (budgetBegun && !counted) {
            tally(looseBefore, looseIn, x.currency, d, x.amount, out: true);
          }
          // A bill the plan itself scheduled counts on the date it was
          // for: taken on the 30th instead of the 1st, it's still that
          // month's bill, not an extra one the month before.
          // A row taken as a bill paid counts on that bill's date, however
          // late ([billPaidKey]).
          var planned = t.planCategoryId == a.id
              ? billDateOf(t, a.id, d)
              : null;
          // Or one part of a split taken as this category's (#714).
          planned ??= decodeBillPaid(data.prefs[billPartKey(t.id, a.id)])?.date;
          if (planned == null && t.planCategoryId == null && x.amount > 0) {
            if (skippedPaid(a.id, d) case final bill?) {
              planned = bill;
              (paidAfterAll[a.id] ??= {}).add(bill);
            }
          }
          spend(a.id, d, x.amount, counted, on: planned);
          if (planned == null && counted && plans[a.id]?.repeats == true) {
            (untied[a.id] ??= []).add((date: d, amount: x.amount));
          }
          notePaid(a.id, d, planned);
        } else if (loans[a.id] case final c?
            when x.amount > 0 &&
                (fromMoney(x.currency) || loanPart[a.id]?[t.id] != null)) {
          // A payment, or the part that now covers debt after a refund.
          final from = countsFrom[c];
          final starts = beganFor(x.currency);
          final begun = starts != null && !d.isBefore(starts);
          // Since the budget began, only the part paying off what was
          // owed before it counts: the rest was counted when bought.
          var amount = x.amount;
          if (begun) {
            final parts = loanPart[a.id] ?? {};
            amount = min(x.amount, parts[t.id] ?? 0);
            parts[t.id] = (parts[t.id] ?? 0) - amount;
          }
          if (amount > 0) {
            spend(c, d, amount, begun && (from == null || !d.isBefore(from)));
          }
          // The loan's bill paid by it: counted on its own day, so said
          // on that day's period (code review).
          if (t.planCategoryId == c) {
            notePaid(c, d, d, of: billDateOf(t, c, d), spent: amount > 0);
          }
        } else if (isLongLoan(a) &&
            loans[a.id] == null &&
            x.amount > 0 &&
            fromMoney(x.currency)) {
          // A long loan with no category, paid by a plain transfer: it
          // left all the same (owner, 2026-10-27).
          tally(looseBefore, looseIn, x.currency, d, x.amount, out: true);
        } else if (loanPart[a.id] case final parts?
            when loans[a.id] == null &&
                x.amount > 0 &&
                parts.containsKey(t.id)) {
          // A credit card or consumer loan with no payment category: only
          // the part paying what it owed when the budget began. The rest
          // was counted when it was bought.
          final part = min(x.amount, parts[t.id] ?? 0);
          if (part > 0) {
            parts[t.id] = parts[t.id]! - part;
            tally(looseBefore, looseIn, x.currency, d, part, out: true);
            if (within(d)) {
              oldDebtIn[x.currency] = (oldDebtIn[x.currency] ?? 0) + part;
              oldPaid[a.id] = (oldPaid[a.id] ?? 0) + part;
            }
          }
        }
      }
    }

    // Recompute each closed month's uncovered portion after edits or
    // refunds. This never creates positive carry-in, and ordinary
    // overspending (including spending after Clear) still carries.
    final closed = <int, List<({DateTime end, int limit})>>{};
    for (final e in data.prefs.entries) {
      if (!e.key.startsWith(BudgetKeys.closedPrefix)) continue;
      final parts = e.key.substring(BudgetKeys.closedPrefix.length).split('.');
      if (parts.length != 2) continue;
      final id = int.tryParse(parts.first),
          day = DateTime.tryParse(parts.last),
          limit = int.tryParse(e.value);
      if (id == null ||
          day == null ||
          limit == null ||
          limit <= 0 ||
          !day.isBefore(s)) {
        continue;
      }
      (closed[id] ??= []).add((end: day, limit: limit));
    }
    final settled = <int, int>{};
    for (final e in closed.entries) {
      final changes = dated[e.key];
      if (changes == null) continue;
      e.value.sort((a, b) => a.end.compareTo(b.end));
      for (final item in e.value) {
        final balance = changes
            .where((x) => !x.date.isAfter(item.end))
            .fold<int>(0, (v, x) => v + x.amount);
        final given = data.budgetAmounts
            .where(
              (b) =>
                  b.categoryId == e.key &&
                  b.date.year == item.end.year &&
                  b.date.month == item.end.month,
            )
            .fold<int>(0, (v, b) => v + b.amount);
        final covered = min<int>(
          max(0, -balance),
          max(0, item.limit - max(0, given)),
        );
        if (covered == 0) continue;
        changes.add((date: item.end, amount: covered));
        settled[e.key] = (settled[e.key] ?? 0) + covered;
      }
    }
    for (final changes in dated.values) {
      changes.sort((a, b) => a.date.compareTo(b.date));
    }
    final BudgetSpan viewed = (start: s, end: e, label: '');

    final lines = <int, EnvelopeLine>{};
    // For the count: by currency, what the categories held when the
    // period began plus what they had spent by then (which is what had
    // been given to them and stayed), all they have spent by its end, and
    // what they hold or are over by at its end.
    final givenBefore = <Currency, int>{}, spentThrough = <Currency, int>{};
    final heldThen = <Currency, int>{}, overThen = <Currency, int>{};
    var unassignedCount = 0, unassignedAmount = 0;
    for (final id in envelopes) {
      final currency = currencyOfCategory(id);
      final counted = spentCounted[id] ?? 0;
      final plan = plans[id];
      final changes = dated[id] ?? const [];
      var left =
          (assignedBy[id] ?? 0) - (spentBy[id] ?? 0) + (settled[id] ?? 0);
      var fromBefore = left - (assigned[id] ?? 0) + counted;
      var wentBack = 0;
      DateTime? wentBackOn;
      // The period the category itself runs by: a set amount's month or
      // pay (its own choice, in its plan); a bill divides over whatever
      // periods are on screen. [by] is only the view.
      final own = plan != null && plan.kind == PlanKind.each
          ? data.payScheduleById(plan.payScheduleId)
          : by;
      if (plan != null && _emptied(plan)) {
        // Emptied at the end of each of its own periods: before the span
        // on screen, so it begins with nothing (or what it overspent),
        // and at any of its period ends inside the span, when the span
        // is longer than its period.
        final walk = _emptying(changes, plan.start, s, e, own, today: today);
        fromBefore = walk.atStart;
        wentBack = walk.emptiedAtStart + walk.emptiedInside;
        wentBackOn = walk.lastOn;
        left = fromBefore + (assigned[id] ?? 0) - counted - walk.emptiedInside;
      }
      final planLine = plan == null
          ? null
          : _planLine(
              plan,
              data.budgetAmounts,
              changes,
              viewed,
              by,
              pay: data.payScheduleById(plan.payScheduleId),
              began: beganFor(currency),
              assigned: assigned[id] ?? 0,
              left: left,
              spent: counted,
              wentBack: wentBack,
              wentBackOn: wentBackOn,
              skipped: (skippedOf[id] ?? const {}).difference(
                paidAfterAll[id] ?? const {},
              ),
              paidAhead: (skippedOf[id] ?? const {}).difference(
                absentOf[id] ?? const {},
              ),
              paidEver: paidEver[id] ?? const {},
              pays: data.paySchedules,
              lateWay: isGoal(data, id)
                  ? data.prefs[ReadyKeys.goalLate(id)] ?? 'keep'
                  : 'all',
              goal: isGoal(data, id),
              moved: parseGoalMoved(data.prefs[ReadyKeys.goalMoved(id)]),
              paid: billsPaid[id] ?? const {},
              waiting: billsWaiting[id] ?? const {},
              paidDay: paidDay[id] ?? const {},
              untied: untied[id] ?? const [],
              today: today,
              currency: currency,
            );
      BudgetSpan? nextBill;
      var nextAssigned = 0;
      if (by == null &&
          planLine != null &&
          planLine.later > 0 &&
          !isGoal(data, id) &&
          s.day == 1 &&
          e == DateTime(s.year, s.month + 1, 0)) {
        final dates = planLine.bills.isEmpty
            ? [if (planLine.due != null) planLine.due!]
            : planLine.bills
                  .where((b) => b.date.isAfter(e))
                  .map((b) => b.date)
                  .toList();
        if (dates.length == 1 && dates.single.isAfter(e)) {
          final due = dates.single;
          final first = DateTime(due.year, due.month);
          nextBill = (start: first, end: due, label: monthLabel);
          final held = data.budgetAmounts
              .where(
                (b) =>
                    b.categoryId == id &&
                    !b.date.isBefore(first) &&
                    !b.date.isAfter(due),
              )
              .fold<int>(0, (sum, b) => sum + b.amount);
          nextAssigned = max(0, held);
        }
      }
      final dueDates = <DateTime, bool>{};
      if (planLine != null &&
          planLine.plan.kind == PlanKind.byDate &&
          !isGoal(data, id)) {
        final dates = <DateTime>{
          ...?billsWaiting[id],
          ...?paidEver[id],
          ?planLine.unpaidBefore,
          if (planLine.dueHere) ...[
            ?planLine.due,
            ...planLine.bills.map((b) => b.date),
          ],
        };
        for (final d in dates.where(within).toList()..sort()) {
          final paid = paidEver[id]?.contains(d) ?? false;
          if (!paid && (absentOf[id]?.contains(d) ?? false)) continue;
          dueDates[d] = paid;
        }
      }
      lines[id] = EnvelopeLine(
        billPaymentsDue: dueDates,
        nextBill: nextBill,
        nextAssigned: nextAssigned,
        assigned: assigned[id] ?? 0,
        spent: spent[id] ?? 0,
        left: left,
        fromBefore: fromBefore,
        currency: currency,
        counted: counted,
        paidOn: planLine?.billsLeft ?? false ? null : paidOn[id],
        otherRows: otherRows[id] ?? 0,
        otherAmount: otherAmount[id] ?? 0,
        otherCurrency: otherCurrency[id],
        plan: planLine,
      );
      final through = spentBy[id] ?? 0;
      givenBefore[currency] =
          (givenBefore[currency] ?? 0) + (through - counted) + fromBefore;
      spentThrough[currency] = (spentThrough[currency] ?? 0) + through;
      if (left > 0) {
        heldThen[currency] = (heldThen[currency] ?? 0) + left;
      } else {
        overThen[currency] = (overThen[currency] ?? 0) - left;
      }
      if (currency == main && (assignedBy[id] ?? 0) == 0 && counted > 0) {
        unassignedCount++;
        unassignedAmount += counted;
      }
    }

    // A pool for each currency with money or a category in it.
    final currencies = <Currency>[main];
    for (final a in data.accounts.values) {
      final inUse =
          (counts(a, a.currency) && !a.archived) || envelopes.contains(a.id);
      if (inUse && !currencies.contains(a.currency)) {
        currencies.add(a.currency);
      }
    }
    // Regular income still expected in the period is said, never counted
    // (owner, 2026-12-22 and 2026-12-24: only budget what you have); this
    // took the place of counting it from the period's first day.
    final toCome = periodPay(data, start: s, end: e, today: today).toCome;
    // The periods after this one that were given money, whose counts say
    // how much of this one's is really still there. A period that is over
    // is read against today's too: what it left may have been given since.
    final finished = e.isBefore(dateOnly(today));
    final after = <DateTime, BudgetSpan>{};
    // Today's day-to-day cash could all be spent. Don't offer the same
    // money twice by counting a possible month-end release against the
    // amount set aside to live on before the next paycheck.
    final reserved = <Currency, int>{};
    final reservedByCategory = <int, int>{};
    if (lookAhead) {
      final next = by == null && within(dateOnly(today))
          ? nextPaydaysByCurrency(data, dateOnly(today))
          : const <Currency, DateTime>{};
      for (final b in data.budgetAmounts) {
        final d = dateOnly(b.date);
        if (!d.isAfter(e) || !envelopes.contains(b.categoryId)) continue;
        final p = budgetPeriod(d, by);
        after[p.start] = p;
        final c = currencyOfCategory(b.categoryId);
        final payday = next[c];
        final plan = plans[b.categoryId];
        if (payday != null &&
            d.isBefore(payday) &&
            plan != null &&
            plan.kind == PlanKind.each &&
            plan.spentEach &&
            plan.payScheduleId == null) {
          reserved[c] = (reserved[c] ?? 0) + b.amount;
          reservedByCategory[b.categoryId] =
              (reservedByCategory[b.categoryId] ?? 0) + b.amount;
        }
      }
      if (finished) {
        final p = budgetPeriod(dateOnly(today), by);
        after[p.start] = p;
      }
    }
    // A paid but unassigned expense has already left the account.
    // It cannot consume the next payment's reserve a second time.
    if (lookAhead && within(dateOnly(today))) {
      for (final entry in lines.entries) {
        final l = entry.value;
        if (l.nextAssigned > 0) {
          reservedByCategory[entry.key] = l.nextAssigned;
          reserved[l.currency] = (reserved[l.currency] ?? 0) + l.nextAssigned;
        }
      }
    }
    final afterCounts = [
      for (final p in after.values)
        _of(whole, start: p.start, end: p.end, today: today, lookAhead: false),
    ];
    // How much of [raw], this period's count in [c], the later ones used.
    int laterOf(Currency c, int raw) {
      final starts = beganFor(c);
      if (starts == null || starts.isAfter(e)) return 0;
      if (finished && raw <= 0) return 0;
      var least = raw;
      for (final b in afterCounts) {
        for (final p in b.pools) {
          if (p.currency == c) least = min(least, p.notAssigned);
        }
      }
      return max(reserved[c] ?? 0, raw - (finished ? max(least, 0) : least));
    }

    final pools = [
      for (final c in currencies)
        () {
          // What they had when the budget began counts as income that
          // day: in the period it began in, its own term; later, part of
          // what the periods before left.
          final starts = beganFor(c);
          // What an account added since held counts the day it was added.
          final had = hadOf(data, c, starts);
          var hadIn = 0, hadEarlier = 0, addedIn = 0;
          if (starts != null && !starts.isAfter(e)) {
            if (starts.isBefore(s)) {
              hadEarlier = had.began;
            } else {
              hadIn = had.began;
            }
            for (final MapEntry(key: day, value: v) in had.added.entries) {
              if (day.isBefore(s)) {
                hadEarlier += v;
              } else if (!day.isAfter(e)) {
                addedIn += v;
              }
            }
          }
          final before =
              (incomeBefore[c] ?? 0) +
              (exchBefore[c] ?? 0) +
              (adjBefore[c] ?? 0) +
              hadEarlier -
              (looseBefore[c] ?? 0);
          final income = incomeIn[c] ?? 0;
          final loose = looseIn[c] ?? 0, exchanged = exchIn[c] ?? 0;
          final adjusted = adjIn[c] ?? 0;
          final raw =
              before +
              income +
              hadIn +
              addedIn +
              exchanged +
              adjusted -
              loose -
              (spentThrough[c] ?? 0) -
              (heldThen[c] ?? 0);
          final later = laterOf(c, raw);
          return BudgetPool(
            currency: c,
            income: income,
            toCome: toCome[c] ?? 0,
            fromBefore: before - (givenBefore[c] ?? 0),
            hadBefore: hadIn,
            added: addedIn,
            exchanged: exchanged,
            adjusted: adjusted,
            // A shortfall carries: nothing here is reset at a period's
            // end (owner, 2026-11-14: "If you overspend, you have to make
            // up for it. Otherwise, what is the point of a budget??").
            notAssigned: raw - later,
            later: later,
            overspent: overThen[c] ?? 0,
            loose: loose,
            oldDebt: oldDebtIn[c] ?? 0,
          );
        }(),
    ];

    return Budget._(
      funding: (pool) => AccountFunding._calculate(
        data,
        pool,
        lines,
        s,
        e,
        beganFor(pool.currency),
        cardPurchases,
        reservedByCategory,
      ),
      currency: main,
      began: began,
      lines: lines,
      cameIn: cameIn,
      cameInUncategorized: cameInUncategorized,
      pools: pools,
      unassignedSpent: (count: unassignedCount, amount: unassignedAmount),
      oldDebts: {
        for (final MapEntry(key: id, value: owed) in stillOwed.entries)
          id: (owed: owed, paid: oldPaid[id] ?? 0),
      },
    );
  }

  /// A plan's part is rounded up to one whole unit of the currency (both
  /// have two decimals), so a bill in seven parts isn't ₮171,428.57 each.
  static const _unit = 100;

  /// The dates of [plan]'s bills there won't be, as the person said
  /// ("No bill this time", or a payment for more than one): kept as
  /// settings ([billSkippedKey]). A bill deleted any other way isn't one.
  /// With [only], just the ones of those bills' ids.
  static Set<DateTime> skippedBills(
    LedgerData data,
    CategoryPlan plan, {
    Set<int>? only,
  }) {
    final out = <DateTime>{};
    for (final e in data.prefs.entries) {
      if (!e.key.startsWith(billSkippedPrefix)) continue;
      final id = int.tryParse(e.key.substring(billSkippedPrefix.length));
      if (only != null && !only.contains(id)) continue;
      final skip = decodeBillSkipped(e.value);
      if (skip?.category == plan.categoryId) out.add(skip!.date);
    }
    return out;
  }

  /// [plan]'s first bill after [after] that isn't one of [skipped]; null
  /// past its last.
  static DateTime? nextBill(
    CategoryPlan plan,
    DateTime after, {
    Set<DateTime> skipped = const {},
    PaySchedule? pay,
  }) {
    if (!plan.repeats) return null;
    for (var n = 0; n < _mostPeriods; n++) {
      final d = dueAfter(plan, n, pay: pay);
      if (over(plan, d, pay: pay)) return null;
      if (d.isAfter(after) && !skipped.contains(d)) return d;
    }
    return null;
  }

  /// An each-period category that doesn't carry over.
  static bool _emptied(CategoryPlan p) =>
      p.kind == PlanKind.each && !p.rollover;

  static int _ceilTo(int amount, int unit) =>
      amount <= 0 ? 0 : ((amount + unit - 1) ~/ unit) * unit;

  /// The date of [plan]'s bill that a row dated [d] paid: the nearest of
  /// its dates. Null when [d] is more than half a gap before the first,
  /// which was some earlier plan's bill, not this one's. A plan that
  /// doesn't repeat has one date.
  /// With [skipped], a bill there won't be isn't one: the nearest that
  /// is (a later bill confirmed early, across a skipped one, #357).
  static DateTime? billDate(
    CategoryPlan plan,
    DateTime d, {
    PaySchedule? pay,
    Set<DateTime> skipped = const {},
  }) {
    if (plan.due == null && plan.payScheduleId == null) return null;
    final first = dueAfter(plan, 0, pay: pay);
    if (!plan.repeats) return first;
    var n = 0;
    while (dueAfter(plan, n, pay: pay).isBefore(d) && n < _mostPeriods) {
      n++;
    }
    if (skipped.isNotEmpty) {
      DateTime? before, after;
      for (var k = n - 1; k >= 0 && before == null; k--) {
        final x = dueAfter(plan, k, pay: pay);
        if (!skipped.contains(x)) before = x;
      }
      for (var k = n; k - n < _mostPeriods && after == null; k++) {
        final x = dueAfter(plan, k, pay: pay);
        if (over(plan, x, pay: pay)) break;
        if (!skipped.contains(x)) after = x;
      }
      if (before == null || after == null) return before ?? after;
      return d.difference(before) < after.difference(d) ? before : after;
    }
    final after = dueAfter(plan, n, pay: pay);
    if (n == 0) {
      final gap = dueAfter(plan, 1, pay: pay).difference(first);
      return first.difference(d) * 2 > gap ? null : first;
    }
    final before = dueAfter(plan, n - 1, pay: pay);
    return d.difference(before) < after.difference(d) ? before : after;
  }

  /// The date of [plan]'s bill that row [txnId], dated [d], is: the one
  /// kept on the row ([billPaidKey]), else the nearest ([billDate]).
  static DateTime? billOf(
    Map<String, String> prefs,
    int txnId,
    CategoryPlan plan,
    DateTime d, {
    PaySchedule? pay,
    Set<DateTime> skipped = const {},
  }) =>
      decodeBillPaid(prefs[billPaidKey(txnId)])?.date ??
      billDate(plan, d, pay: pay, skipped: skipped);

  /// The date of [plan]'s bill number [n], counting from its first: by
  /// months, by days, through its list of dates each year, by its days of
  /// the month, or payday by payday ([pay] is its schedule; without it, the first date stands
  /// alone). Moved off a weekend by the plan's rule.
  static DateTime dueAfter(CategoryPlan plan, int n, {PaySchedule? pay}) {
    final first = dateOnly(plan.due ?? plan.start);
    DateTime shift(DateTime d) => offWeekend(d, plan.weekend);
    if (plan.payScheduleId != null && pay != null) {
      var d = DateTime(plan.start.year, plan.start.month, plan.start.day - 1);
      for (var i = 0; i <= n; i++) {
        d = pay.nextAfter(d);
      }
      return DateTime(d.year, d.month, d.day + plan.daysAfterPay);
    }
    if (plan.onDates case final dates? when dates.isNotEmpty) {
      final sorted = [...dates]
        ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
      // The first is the date in the list [first] falls on, or the next
      // one after it.
      var i0 = sorted.indexWhere(
        (x) => x.$1 > first.month || (x.$1 == first.month && x.$2 >= first.day),
      );
      var year = first.year;
      if (i0 < 0) {
        i0 = 0;
        year++;
      }
      final k = i0 + n;
      final y = year + k ~/ sorted.length;
      final (m, d) = sorted[k % sorted.length];
      final last = DateTime(y, m + 1, 0).day;
      return shift(DateTime(y, m, d < last ? d : last));
    }
    if (plan.monthDays case final days? when days.isNotEmpty) {
      final bills = _monthDayBills[plan] ??= _MonthDayBills();
      while (bills.dates.length <= n) {
        final month = first.month + bills.months++;
        final end = DateTime(first.year, month + 1, 0).day;
        // Days a short month doesn't have land on its last, and two that
        // meet there, or on a weekend's Friday or Monday, are one bill.
        for (final d in {for (final d in days) d < end ? d : end}) {
          final on = DateTime(first.year, month, d);
          if (on.isBefore(first)) continue;
          final moved = shift(on);
          if (bills.dates.isEmpty || bills.dates.last != moved) {
            bills.dates.add(moved);
          }
        }
      }
      return bills.dates[n];
    }
    if (plan.everyDays case final days?) {
      // Every so many weeks on chosen weekdays: the dates in the first
      // date's week from it on, then each chosen week's.
      if (days % 7 == 0 && (plan.weekdays?.isNotEmpty ?? false)) {
        final wds = [...plan.weekdays!]..sort();
        final weeks = days ~/ 7;
        final monday = DateTime(
          first.year,
          first.month,
          first.day - (first.weekday - 1),
        );
        DateTime day(int w, int wd) =>
            DateTime(monday.year, monday.month, monday.day + 7 * w + wd - 1);
        final week0 = [
          for (final wd in wds)
            if (!day(0, wd).isBefore(first)) day(0, wd),
        ];
        if (n < week0.length) return shift(week0[n]);
        final m = n - week0.length;
        return shift(day(weeks * (1 + m ~/ wds.length), wds[m % wds.length]));
      }
      return shift(DateTime(first.year, first.month, first.day + days * n));
    }
    if (plan.everyMonths case final every?) {
      // The nth weekday of the month: the first date's month, or the step
      // after when that month's is already before the date.
      if (plan.nth case final nth? when plan.nthWeekday != null) {
        final wd = plan.nthWeekday!;
        final k0 = nthWeekday(first.year, first.month, nth, wd).isBefore(first)
            ? 1
            : 0;
        final base = _monthsAfter(first, every, n + k0);
        return shift(nthWeekday(base.year, base.month, nth, wd));
      }
      return shift(_monthsAfter(first, every, n));
    }
    return first;
  }

  /// The [nth] (1 to 4, or -1 for the last) [weekday] (Monday 1 … Sunday
  /// 7) of the month.
  static DateTime nthWeekday(int y, int m, int nth, int weekday) {
    if (nth > 0) {
      final first = DateTime(y, m, 1);
      final offset = (weekday - first.weekday + 7) % 7;
      return DateTime(y, m, 1 + offset + 7 * (nth - 1));
    }
    final last = DateTime(y, m + 1, 0);
    final back = (last.weekday - weekday + 7) % 7;
    return DateTime(y, m, last.day - back);
  }

  /// A repeating plan's last bill, when it ends (Custom…'s Ends): by
  /// count, or the last on or before its end date (the end date itself
  /// when the first bill is already past it). Null: it goes on.
  static DateTime? lastDue(CategoryPlan plan, {PaySchedule? pay}) {
    if (!plan.repeats) return null;
    if (plan.endCount case final c? when c > 0) {
      return dueAfter(plan, c - 1, pay: pay);
    }
    if (plan.endDate case final end?) {
      final e = dateOnly(end);
      if (dueAfter(plan, 0, pay: pay).isAfter(e)) return e;
      var n = 0;
      while (n < _mostPeriods && !dueAfter(plan, n + 1, pay: pay).isAfter(e)) {
        n++;
      }
      return dueAfter(plan, n, pay: pay);
    }
    return null;
  }

  /// The plan's first bill on [today] or after; when there is none, its
  /// last, already passed (a once-only one taken in late, #244).
  static ({DateTime date, bool passed}) nextDue(
    CategoryPlan plan,
    DateTime today, {
    PaySchedule? pay,
    Set<DateTime> skipped = const {},
  }) {
    final day = dateOnly(today);
    final last = plan.repeats
        ? lastDue(plan, pay: pay)
        : dueAfter(plan, 0, pay: pay);
    var n = 0;
    while (n < _mostPeriods) {
      final d = dueAfter(plan, n, pay: pay);
      if (last != null && d.isAfter(last)) break;
      if (!d.isBefore(day) && !skipped.contains(d)) {
        return (date: d, passed: false);
      }
      if (!plan.repeats) break;
      n++;
    }
    final at = last ?? dueAfter(plan, n, pay: pay);
    // An end typed before the first bill is the date it stops, which can
    // still be ahead.
    return (date: at, passed: at.isBefore(day));
  }

  /// [date] is past the plan's last bill.
  static bool over(CategoryPlan plan, DateTime date, {PaySchedule? pay}) =>
      switch (lastDue(plan, pay: pay)) {
        final last? => date.isAfter(last),
        null => false,
      };

  /// The day [n] steps of [every] months after [first], kept on the same
  /// day of the month where the month has it.
  static DateTime _monthsAfter(DateTime first, int every, int n) {
    final months = first.month - 1 + every * n;
    final y = first.year + months ~/ 12, m = months % 12 + 1;
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, first.day < last ? first.day : last);
  }

  /// How many periods from [from] through the one [day] is in; 1 when
  /// [day] is in [from] or before it.
  static int _periodsThrough(BudgetSpan from, DateTime day, PaySchedule? by) {
    var n = 1;
    var p = from;
    while (p.end.isBefore(day) && n < _mostPeriods) {
      final next = nextBudgetPeriod(p, by);
      if (!next.start.isAfter(p.start)) break;
      p = next;
      n++;
      // A weekly payday always lands on the same weekday, even when moved
      // off a weekend. Step once to respect a partial span or a future
      // first payday. From this period's end the intervals are uniform.
      if (by != null &&
          by.rule == PayRule.everyWeeks &&
          by.anchor != null &&
          by.weeks > 0) {
        final days = _daysThrough(p.end, day) - 1;
        if (days <= 0) return n;
        final step = 7 * by.weeks;
        return min(_mostPeriods, n + (days + step - 1) ~/ step);
      }
    }
    return n;
  }

  /// A stop for the walks through periods, far past any real plan (a
  /// pay period every week for a hundred years).
  static const _mostPeriods = 5200;

  /// A category that doesn't carry over, walked period by period: at
  /// each of its periods' ends, whatever is left goes back to the money
  /// not assigned, and what's overspent carries. Only from the period
  /// [since] is in (the day the plan was made): what it held before then
  /// stays, so choosing this doesn't reach into the past. [changes] are
  /// its amounts and spending in date order.
  ///
  /// For the span [start]–[end] on screen: what it held as the span began
  /// (emptied at a period end falling on [start] too), what went back
  /// then, and what went back at period ends inside the span, when the
  /// span is longer than the category's period. Inside the span only
  /// period ends up to [today] count: one still ahead hasn't emptied
  /// anything yet (budget review, 2026-10-05). [lastOn] is the latest
  /// period end that emptied something, at the start or inside.
  static ({
    int atStart,
    int emptiedAtStart,
    int emptiedInside,
    DateTime? lastOn,
  })
  _emptying(
    List<({DateTime date, int amount})> changes,
    DateTime since,
    DateTime start,
    DateTime end,
    PaySchedule? by, {
    required DateTime today,
  }) {
    var p = budgetPeriod(since, by);
    var balance = 0, i = 0, walked = 0;
    var emptiedAtStart = 0, emptiedInside = 0;
    DateTime? lastOn;
    void take(DateTime before) {
      while (i < changes.length && changes[i].date.isBefore(before)) {
        balance += changes[i++].amount;
      }
    }

    // The period after [p], or null when the schedule can't step on.
    BudgetSpan? step() {
      final next = nextBudgetPeriod(p, by);
      return next.start.isAfter(p.start) ? next : null;
    }

    // A period ends where the next begins: emptied there.
    int emptyAt(DateTime boundary) {
      take(boundary);
      final emptied = balance > 0 ? balance : 0;
      balance -= emptied;
      return emptied;
    }

    while (walked++ < _mostPeriods) {
      final next = step();
      if (next == null || next.start.isAfter(start)) break;
      final emptied = emptyAt(next.start);
      if (emptied > 0) lastOn = next.start;
      if (next.start.isAtSameMomentAs(start)) emptiedAtStart = emptied;
      p = next;
    }
    take(start);
    final atStart = balance;
    final t = dateOnly(today);
    while (walked++ < _mostPeriods) {
      final next = step();
      if (next == null || next.start.isAfter(end) || next.start.isAfter(t)) {
        break;
      }
      final emptied = emptyAt(next.start);
      if (emptied > 0) lastOn = next.start;
      emptiedInside += emptied;
      p = next;
    }
    return (
      atStart: atStart,
      emptiedAtStart: emptiedAtStart,
      emptiedInside: emptiedInside,
      lastOn: lastOn,
    );
  }

  /// A set amount's share rounds to ₮100, or one whole unit of another
  /// currency ($1): a day's share shown to the tugrik would read as exact
  /// (code review, #468: dollars rounded to $100).
  static int _shareUnitOf(Currency c) =>
      c.scale * (c == Currency.mnt ? 100 : 1);

  /// [whole]'s share for the first [n] of [days] days, rounded up to
  /// [currency]'s share unit; the whole at or past the last day. A
  /// paycheck asks the difference of two of these, and a month typed on
  /// the month's page is stored by the same ones, so the two agree to the
  /// möngö (#468).
  static int byDays(int whole, int n, int days, Currency currency) =>
      n >= days || days == 0
      ? whole
      : n <= 0
      ? 0
      : _ceilTo(whole * n ~/ days, _shareUnitOf(currency));

  /// [amount] for the month [span], kept where each of [pay]'s paychecks
  /// in it begins (or the month's first day), by days, with the rounding
  /// a paycheck's ask uses; the last takes what's left (#468).
  static List<({DateTime date, int amount})> byPaychecks({
    required BudgetSpan span,
    required PaySchedule pay,
    required int amount,
    required Currency currency,
    DateTime? notBefore,
  }) {
    final start = dateOnly(span.start), end = dateOnly(span.end);
    final days = _daysThrough(start, end);
    final cuts = <({DateTime date, int n})>[];
    var q = budgetPeriod(start, pay);
    var walked = 0;
    while (!q.start.isAfter(end) && walked++ < _mostPeriods) {
      final from = q.start.isBefore(start) ? start : q.start;
      final to = q.end.isBefore(end) ? q.end : end;
      cuts.add((date: from, n: _daysThrough(start, to)));
      final next = nextBudgetPeriod(q, pay);
      if (!next.start.isAfter(q.start)) break;
      q = next;
    }
    // Only paychecks still running take it (a change typed late in the
    // month): the days of those before go to the first of them.
    DateTime endOf(int i) => i + 1 < cuts.length
        ? cuts[i + 1].date.subtract(const Duration(days: 1))
        : end;
    final open = [
      for (final (i, c) in cuts.indexed)
        if (notBefore == null ||
            i == cuts.length - 1 ||
            !endOf(i).isBefore(dateOnly(notBefore)))
          c,
    ];
    final rows = <({DateTime date, int amount})>[];
    var given = 0;
    var prev = 0;
    for (final (i, c) in open.indexed) {
      final last = i == open.length - 1;
      final upTo = byDays(amount, c.n, days, currency);
      final part = last ? amount - given : upTo - (i == 0 ? 0 : prev);
      prev = upTo;
      given += part;
      if (part != 0) rows.add((date: c.date, amount: part));
    }
    return rows;
  }

  /// How an amount assigned from the span on screen is dated for a
  /// category whose own period isn't the span's (budget review,
  /// 2026-10-05: one row at the span's start landed in one of its
  /// periods, and an emptying category gave it back at the next payday).
  /// [delta] (what's being added, or taken out when negative) is split
  /// over the category's own periods the span touches, by [shares] (what
  /// the plan says each still wants) where those add up to anything, else
  /// by days; the rounding lands on the last. Each row is dated where its
  /// period and the span first overlap. Rows of zero are left out.
  static List<({DateTime date, int amount})> spread({
    required BudgetSpan span,
    required PaySchedule? own,
    required List<({DateTime date, int amount})> shares,
    required int delta,
  }) {
    if (delta == 0) return const [];
    final periods = <({DateTime date, int weight})>[];
    var p = budgetPeriod(span.start, own);
    var walked = 0;
    var total = 0;
    final byShare = shares.fold(0, (sum, x) => sum + x.amount) > 0;
    while (!p.start.isAfter(span.end) && walked++ < _mostPeriods) {
      final from = p.start.isBefore(span.start) ? span.start : p.start;
      final to = p.end.isBefore(span.end) ? p.end : span.end;
      final weight = byShare
          ? shares
                .where((x) => x.date.isAtSameMomentAs(from))
                .fold(0, (sum, x) => sum + x.amount)
          : _daysThrough(from, to);
      periods.add((date: from, weight: weight));
      total += weight;
      final next = nextBudgetPeriod(p, own);
      if (!next.start.isAfter(p.start)) break;
      p = next;
    }
    if (periods.isEmpty || total == 0) {
      return [(date: span.start, amount: delta)];
    }
    final rows = <({DateTime date, int amount})>[];
    var given = 0;
    for (var i = 0; i < periods.length; i++) {
      final last = i == periods.length - 1;
      final amount = last
          ? delta - given
          : (delta * periods[i].weight) ~/ total;
      given += amount;
      if (amount != 0) rows.add((date: periods[i].date, amount: amount));
    }
    return rows;
  }

  /// Calendar days from [a] through [b], both whole dates; 0 when [b] is
  /// before [a]. In UTC, so a daylight-saving day still counts as one.
  static int _daysThrough(DateTime a, DateTime b) {
    final n =
        DateTime.utc(
          b.year,
          b.month,
          b.day,
        ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
        1;
    return n < 0 ? 0 : n;
  }

  /// [plan] worked out for the period [p] (rule 27). [assigned], [left]
  /// and [spent] are the category's own for that period. [by] is the
  /// period on screen; [pay] is the plan's own pay: the one a set amount
  /// is per (null: per month), or the one a bill follows payday by payday.
  static PlanLine _planLine(
    CategoryPlan plan,
    List<BudgetAmount> amounts,
    List<({DateTime date, int amount})> changes,
    BudgetSpan p,
    PaySchedule? by, {
    required PaySchedule? pay,
    required DateTime? began,
    required int assigned,
    required int left,
    required int spent,
    required int wentBack,
    DateTime? wentBackOn,
    Set<DateTime> skipped = const {},
    Set<DateTime> paidAhead = const {},
    List<PaySchedule> pays = const [],
    String lateWay = 'all',
    Set<DateTime> paid = const {},
    Set<DateTime> paidEver = const {},
    Set<DateTime> waiting = const {},
    Map<DateTime, DateTime> paidDay = const {},
    List<({DateTime date, int amount})> untied = const [],
    DateTime? today,
    Currency currency = Currency.mnt,
    bool goal = false,
    GoalMoved? moved,
  }) {
    // The day a bill is counted in: the last payday on or before it is
    // due, since that pay is what has to cover it (owner, 2026-10-24).
    // Rent due 11.01 after the 10.25 pay is asked for in October. With no
    // pay set up, its own date. In a pay period view it lands in the same
    // period either way.
    DateTime asked(DateTime due) {
      DateTime? last;
      for (final s in pays) {
        final d = s.lastOnOrBefore(due);
        if (d != null && (last == null || d.isAfter(last))) last = d;
      }
      return last ?? due;
    }

    // What it held at the start of [day], and what was assigned from
    // [from] up to [to].
    int heldBefore(DateTime day) {
      var sum = 0;
      for (final c in changes) {
        if (c.date.isBefore(day)) sum += c.amount;
      }
      return sum;
    }

    int assignedIn(DateTime from, DateTime to) {
      var sum = 0;
      for (final b in amounts) {
        if (b.categoryId != plan.categoryId) continue;
        final d = dateOnly(b.date);
        if (!d.isBefore(from) && d.isBefore(to)) sum += b.amount;
      }
      return sum;
    }

    int ceilDiv(int amount, int n) => _ceilTo((amount + n - 1) ~/ n, _unit);
    int atLeast0(int v) => v < 0 ? 0 : v;

    if (plan.kind == PlanKind.each) {
      final cap = plan.rollover ? plan.upTo : null;
      // What one of its own periods wants, counting from what it held
      // when that period began: a capped one asks only for the room
      // left, so a repair this period is asked for from the next one on,
      // not twice over.
      // A period given its own amount asks for that one (#100).
      // A period that ended before the plan began asks nothing, as a
      // dated plan's don't and the forecast counts it (#804): ₮100,000
      // each month from April asks nothing in January.
      final planStart = dateOnly(plan.start);
      // A period already over keeps what it asked before: Edit starts a
      // plan over on the day it changes, and the months behind it were
      // planned all the same (budget app review).
      // A period given its own amount (Just for) has started (code review).
      bool notYet(DateTime start, DateTime end) =>
          dateOnly(end).isBefore(planStart) &&
          !plan.once.containsKey(dateOnly(start)) &&
          !(today != null && dateOnly(end).isBefore(dateOnly(today)));
      int wanted(int before, DateTime start) {
        final amount = plan.amountIn(dateOnly(start));
        if (cap == null) return amount;
        final room = cap - before;
        return room <= 0
            ? 0
            : room < amount
            ? room
            : amount;
      }

      // Seen by its own period (the month, or its pay): exact.
      if (pay?.id == by?.id) {
        final start = dateOnly(p.start);
        if (notYet(p.start, p.end)) {
          return PlanLine(
            plan: plan,
            each: plan.amount,
            planned: 0,
            waiting: true,
            wentBack: wentBack,
            wentBackOn: wentBackOn,
            onceFrom: start,
          );
        }
        return PlanLine(
          plan: plan,
          each: plan.amountIn(start),
          planned: wanted(left - assigned + spent, start),
          done: cap != null && left >= cap,
          wentBack: wentBack,
          wentBackOn: wentBackOn,
          once: plan.once.containsKey(start),
          onceFrom: start,
        );
      }
      // Seen by another period (owner, 2026-10-05: a monthly allowance by
      // a fortnight's pay, or a fortnightly one by the month): the span
      // asks each of its own periods it touches for its days' share of
      // what that period wants, less what was put in that period ahead of
      // the span beyond the days before it (owner, 2026-11-15, #468: a
      // paycheck holding a month's last two days asked that month's whole
      // plan again). A part an earlier span left unfilled isn't asked
      // again: the days are gone, and what they overspent carries as
      // "from before". A period that has ended asks nothing. So a span
      // never asks more than its periods' amounts, and a period already
      // filled asks nothing more.
      var planned = 0, shared = false;
      final shares = <({DateTime date, int amount})>[];
      final held = <int>[];
      var own = budgetPeriod(p.start, pay);
      var walked = 0;
      while (!own.start.isAfter(p.end) && walked++ < _mostPeriods) {
        final from = own.start.isBefore(p.start) ? p.start : own.start;
        final to = own.end.isBefore(p.end) ? own.end : p.end;
        final whole = notYet(own.start, own.end)
            ? 0
            : atLeast0(wanted(heldBefore(own.start), own.start));
        final days = _daysThrough(own.start, own.end);
        final share = _daysThrough(from, to);
        final before = _daysThrough(own.start, from) - 1;
        int byDays(int n) => Budget.byDays(whole, n, days, currency);
        final ended = today != null && own.end.isBefore(dateOnly(today));
        final ahead = assignedIn(own.start, from) - byDays(before);
        final given = assignedIn(from, to.add(const Duration(days: 1)));
        final int part;
        if (ended) {
          // An ended period asks what it was given: its rows in the span
          // neither ask nor count toward what's running (code review).
          planned += given;
          shares.add((date: from, amount: 0));
          held.add(0);
          final next = nextBudgetPeriod(own, pay);
          if (!next.start.isAfter(own.start)) break;
          own = next;
          continue;
        } else if (whole == 0) {
          part = 0;
        } else {
          final mine = byDays(before + share) - byDays(before);
          final left = atLeast0(whole - assignedIn(own.start, from));
          final asked = atLeast0(mine - atLeast0(ahead));
          part = asked > left ? left : asked;
          if (share < days) shared = true;
        }
        planned += part;
        shares.add((date: from, amount: part));
        held.add(given);
        final next = nextBudgetPeriod(own, pay);
        if (!next.start.isAfter(own.start)) break;
        own = next;
      }
      // A monthly amount seen by a pay: its month's own amount, when it
      // has one, is said as on the month's page (budget review).
      final monthStart = budgetPeriod(p.start, pay).start;
      final monthOnce = pay == null && plan.once.containsKey(monthStart);
      final last = budgetPeriod(p.end, pay);
      final waiting = notYet(last.start, last.end);
      return PlanLine(
        waiting: waiting,
        plan: plan,
        each: monthOnce ? plan.amountIn(monthStart) : plan.amount,
        planned: planned,
        once: monthOnce,
        onceFrom: monthStart,
        done: cap != null && left >= cap,
        wentBack: wentBack,
        wentBackOn: wentBackOn,
        // Only a cut share is "about"; the whole of a period's rest is
        // exact.
        approx: shared,
        shares: shares,
        held: held,
      );
    }
    final repeats = plan.repeats;
    DateTime dueOf(int n) => dueAfter(plan, n, pay: pay);
    final first = dueOf(0);

    // The plan counts from the period it was made in, or the budget's
    // first if that's later (the budget's start can be moved on).
    final planStart = dateOnly(plan.start);
    var begins = budgetPeriod(
      began != null && began.isAfter(planStart) ? began : planStart,
      by,
    );
    // The day a bill is counted in, for the plan: with the pay before it
    // earlier than the plan, a bill that's the plan's own stays in the
    // plan's first period, since no earlier one can be asked for it (#342).
    // Its own: its first date, as typed, or one on or after the day it was
    // made; one between them was some earlier plan's.
    final firstStart = begins.start;
    final firstDue = dueOf(0);
    DateTime counted(DateTime due) {
      final day = asked(due);
      // A payment funded on its own month's page stays on that date.
      // The preceding month can still ask for it before payday.
      if (by == null &&
          !goal &&
          repeats &&
          day.isBefore(p.start) &&
          !due.isBefore(p.start) &&
          !due.isAfter(p.end) &&
          assignedIn(p.start, DateTime(due.year, due.month, due.day + 1)) > 0 &&
          heldBefore(p.start) <= 0) {
        return due;
      }
      // The first as typed: a weekend rule may have moved it back a month.
      final on = due == firstDue ? dateOnly(plan.due ?? due) : due;
      final own = due == firstDue || !due.isBefore(planStart);
      return day.isBefore(firstStart) && !on.isBefore(firstStart) && own
          ? firstStart
          : day;
    }

    // Made late in a period whose money was already assigned elsewhere:
    // with nothing put in that period (and something still to save), the
    // parts start with the next, so a new plan isn't "short" through no
    // fault of anyone's.
    if (p.start.isAfter(begins.end) &&
        heldBefore(begins.start) < plan.amount &&
        assignedIn(begins.start, nextBudgetPeriod(begins, by).start) == 0) {
      begins = nextBudgetPeriod(begins, by);
    }
    if (p.end.isBefore(begins.start)) {
      return PlanLine(
        plan: plan,
        each: 0,
        planned: 0,
        due: first,
        waiting: true,
      );
    }
    // What the category held when the plan began counts toward it.
    final base = heldBefore(begins.start);
    final bill = plan.amount;
    // Bills are numbered from the first the plan could save for: the
    // first due in its first period or later.
    var n0 = 0;
    if (repeats) {
      while (counted(dueOf(n0)).isBefore(begins.start) && n0 < _mostPeriods) {
        n0++;
      }
      // A goal made, or changed, in the period right after one of its
      // dates: that date is still being spent on, so it is the plan's too,
      // and what is spent on it isn't saved for the next.
      if (goal &&
          n0 > 0 &&
          nextBudgetPeriod(
            budgetPeriod(counted(dueOf(n0 - 1)), by),
            by,
          ).start.isAtSameMomentAs(begins.start)) {
        n0--;
      }
    }
    // A once-only bill from before the plan, paid on its date: its own
    // payment isn't a minus to find on top of it.
    final paidBefore = !repeats && base < 0 && first.isBefore(planStart);
    final firstNeed = atLeast0(bill - (paidBefore ? 0 : base));
    // Once: the part it asks when kept up with, from its first period.
    final usual = repeats
        ? 0
        : ceilDiv(firstNeed, _periodsThrough(begins, counted(first), by));
    // Once, its date gone: whatever is still missing is wanted now. A goal
    // can keep asking its usual part instead, the person's choice.
    if (!repeats && counted(first).isBefore(p.start)) {
      final put = assignedIn(begins.start, p.start);
      final missing = atLeast0(firstNeed - put);
      final toward = base + put + assigned;
      if (lateWay == 'done') {
        return PlanLine(
          plan: plan,
          each: 0,
          planned: 0,
          due: first,
          done: true,
          usual: usual,
          toward: toward,
          pastDate: true,
          finished: true,
        );
      }
      if (lateWay == 'keep' && missing > 0) {
        final part = usual < missing ? usual : missing;
        return PlanLine(
          plan: plan,
          each: part,
          planned: part,
          due: first,
          usual: usual,
          late: true,
          toward: toward,
          pastDate: true,
        );
      }
      return PlanLine(
        plan: plan,
        each: 0,
        planned: missing,
        overdue: missing,
        due: first,
        done: true,
        usual: usual,
        toward: toward,
        pastDate: true,
      );
    }
    // Bills there won't be, as the person said; one paid ahead with the
    // bill before it did come.
    final absent = skipped.difference(paidAhead);
    // Those that fell here. A date the plan no longer has (its day was
    // changed since) is nothing to say.
    final noBills = !repeats
        ? const <DateTime>[]
        : ([
            for (final d in absent)
              if (!counted(d).isBefore(p.start) &&
                  !counted(d).isAfter(p.end) &&
                  billDate(plan, d, pay: pay) == d)
                d,
          ]..sort());
    // The bill this period saves for: the first due on or after it
    // starts.
    var n = n0;
    if (repeats) {
      while (counted(dueOf(n)).isBefore(p.start) && n - n0 < _mostPeriods) {
        n++;
      }
      // A bill there won't be ("No bill this time", or paid ahead with
      // the one before): the period saves for the next.
      while (skipped.contains(dueOf(n)) && n - n0 < _mostPeriods) {
        n++;
      }
    }
    final due = dueOf(n);
    // Past its last bill, the plan asks for nothing more.
    if (repeats && over(plan, due, pay: pay)) {
      return PlanLine(
        plan: plan,
        each: 0,
        planned: 0,
        due: lastDue(plan, pay: pay),
        done: true,
        ended: true,
        noBills: noBills,
      );
    }
    // A period whose bill won't come asks nothing for the next one, which
    // is saved for from the period after (owner, 2026-11-03, #357).
    if (noBills.isNotEmpty && counted(due).isAfter(p.end)) {
      return PlanLine(
        plan: plan,
        each: 0,
        planned: 0,
        due: due,
        noBills: noBills,
      );
    }
    // Each bill is counted on its own, from the plan's first period or
    // from the period after the one before it was due. So a bill skipped
    // and never owed isn't asked for again, and "short" never grows past
    // one bill.
    // The last bill before it that there was: a skipped one counts from
    // the one before.
    var kept = n - 1;
    while (kept >= n0 && skipped.contains(dueOf(kept))) {
      kept--;
    }
    // Saving for it starts after the last bill before it: one there was,
    // or one that won't come, whose period asked nothing.
    var since = kept;
    for (var k = n - 1; k > kept; k--) {
      if (absent.contains(dueOf(k))) {
        since = k;
        break;
      }
    }
    final from = since < n0
        ? begins
        : nextBudgetPeriod(budgetPeriod(counted(dueOf(since)), by), by);
    // Payments an earlier period was to set the money aside for, still to
    // make now or made since this one's saving began: what they lack is
    // this period's to find, or rent due in days is on no page (owner,
    // 2026-12-26, #922). From the period the plan was made in, even where
    // its parts start with the next.
    final now = today == null ? null : dateOnly(today);
    final here =
        now != null && !now.isBefore(p.start) && !now.isAfter(dateOnly(p.end));
    final last = dateOnly(p.end);
    final earlier = !repeats || goal
        ? const <DateTime>[]
        : ([
            for (final d in {
              if (here) ...waiting,
              for (final MapEntry(key: bill, value: on) in paidDay.entries)
                if (!on.isBefore(from.start) && !on.isAfter(last)) bill,
            })
              if (!d.isBefore(firstDue) &&
                  !counted(d).isBefore(firstStart) &&
                  counted(d).isBefore(from.start) &&
                  !skipped.contains(d))
                d,
          ]..sort());
    // What it held then is theirs first, then what was assigned since; only
    // the rest is toward the next one.
    final int heldForEarlier = min(
      bill * earlier.length,
      atLeast0(heldBefore(from.start)),
    );
    final givenSince = assignedIn(from.start, p.start);
    final towardEarlier =
        heldForEarlier +
        min<int>(bill * earlier.length - heldForEarlier, atLeast0(givenSince));
    final owed = bill * earlier.length - towardEarlier;
    // What it held then, less a whole bill while the one before is still
    // to pay: that money is the earlier bill's (budget review, #357).
    int free(int held) =>
        kept < n0 || held <= 0 || paidEver.contains(dueOf(kept))
        ? held
        : atLeast0(held - bill);
    var need = 0;
    if (kept < n0 && since == kept) {
      // What it held is the earlier payment's first.
      need = firstNeed + heldForEarlier;
    } else if (kept < n - 1) {
      // Bills skipped since: what the category holds is all toward this
      // one. Left from a bill that didn't come counts for the next (owner,
      // 2026-10-21); a minus from paying ahead is made up by the periods
      // up to it, a bill's worth each.
      need = atLeast0(bill - free(heldBefore(from.start)));
    } else {
      // What a later bill starts from. A minus (the last one cost more
      // than was saved) is added to this one. What's left over isn't
      // counted, since it may be the last bill not paid yet; only what
      // the category held beyond a whole bill when the plan began is.
      final carried = heldBefore(from.start);
      final extra = base - bill * (n - n0);
      need = atLeast0(bill + atLeast0(-carried) - atLeast0(extra));
    }
    // Bought since for the payment before (last winter's meat, in
    // November): a purchase counts for the date it is nearest, as a
    // payment does. Past what was held for that one, the money given to
    // cover it is gone, not set aside for the next.
    var ranOver = 0, ranOverHere = 0;
    if (repeats && !goal && untied.isNotEmpty) {
      final held = heldBefore(from.start);
      final int spare;
      if (kept < n0 && since == kept) {
        spare = atLeast0(base - bill);
      } else if (kept < n - 1) {
        spare = held - free(held) + atLeast0(free(held) - bill);
      } else {
        spare = atLeast0(held - atLeast0(base - bill * (n - n0)));
      }
      // What payments still to make ask for is asked for by them ([owed]).
      final int covered = max(spare, bill * earlier.length);
      int spentOnLast(DateTime until) {
        var sum = 0;
        for (final x in untied) {
          if (x.date.isBefore(from.start) || !x.date.isBefore(until)) continue;
          final nearest = billDate(plan, x.date, pay: pay, skipped: absent);
          if (nearest == null || nearest.isBefore(due)) sum += x.amount;
        }
        return atLeast0(sum - covered);
      }

      ranOver = spentOnLast(nextBudgetPeriod(p, by).start);
      ranOverHere = ranOver - spentOnLast(p.start);
      need += ranOver;
    }
    // What was assigned toward it before this period, and what's still
    // missing. Counted by what was assigned, not what's left: spending
    // the money on the thing itself (a gift bought early) isn't falling
    // behind.
    var before = givenSince - (towardEarlier - heldForEarlier);
    // What this period's own assigning added toward it: [assigned], less
    // what a repeating goal's move out took from the next one's (#425).
    var put = assigned;
    // A repeating goal after a date (#425, owner, 2026-11-11): what the
    // category held when that date's period ended is that one's, and
    // spending comes out of it first; what's assigned since is the next
    // one's. Spending past it comes out of the next one's, in the first
    // period after the date's and until money first goes toward the next
    // one; after that, buying early for the next one isn't falling behind
    // (owner, 2026-11-13). "I'm done spending" counts what was left toward
    // the next one. Walked by date, so what's spent after "I'm done" doesn't
    // take from what moved (the two reviews).
    var goalLeft = 0, overrun = 0, overrunHere = 0;
    final walking =
        goal && repeats && kept >= n0 && kept == n - 1 && since == kept;
    final goneBy = walking ? dueOf(kept) : null;
    final carried = heldBefore(from.start);
    // Said after the date gone by: a date edited since keeps it (review).
    final movedHere = moved != null && !moved.on.isBefore(from.start)
        ? moved
        : null;
    final firstEnd = nextBudgetPeriod(from, by).start;
    // The category's own money, by date: what was assigned, dated at its
    // period's start, and what was spent, which is every other change.
    final putOn = <({DateTime date, int amount})>[];
    final spentOn = <({DateTime date, int amount})>[];
    if (walking) {
      final pending = <({DateTime date, int amount})>[
        for (final b in amounts)
          if (b.categoryId == plan.categoryId &&
              !dateOnly(b.date).isBefore(from.start))
            (date: dateOnly(b.date), amount: b.amount),
      ];
      putOn.addAll(pending);
      for (final c in changes) {
        if (c.date.isBefore(from.start)) continue;
        final i = pending.indexWhere(
          (x) => x.date == c.date && x.amount == c.amount,
        );
        if (i >= 0) {
          pending.removeAt(i);
        } else {
          // A change is minus what was spent.
          spentOn.add((date: c.date, amount: -c.amount));
        }
      }
      putOn.sort((x, y) => x.date.compareTo(y.date));
      spentOn.sort((x, y) => x.date.compareTo(y.date));
    }
    // Up to [until]: what's left of the date gone by, what's saved toward
    // the next one, what ran over, and what assigning from [putFrom] on
    // added toward it.
    ({int left, int saved, int over, int put}) walk(
      DateTime until,
      DateTime putFrom,
    ) {
      var left = carried > 0 ? carried : 0;
      var saved = 0, over = 0, put = 0, savedIn = 0;
      var done = false;
      final m = movedHere;
      void count(int amount, DateTime date) {
        if (amount >= 0) {
          saved += amount;
          savedIn += amount;
          if (!date.isBefore(putFrom)) put += amount;
          return;
        }
        // Moved out: from what's left of the date gone by first.
        final take = done ? 0 : min(left, -amount);
        left -= take;
        final rest = amount + take;
        saved += rest;
        if (!date.isBefore(putFrom)) put += rest;
      }

      void spend(int amount, DateTime date) {
        if (done) {
          // A refund after "I'm done" goes where the rest went.
          if (amount < 0) saved -= amount;
          return;
        }
        if (amount < 0) {
          left -= amount;
          return;
        }
        final take = min(left, amount);
        left -= take;
        final open = date.isBefore(firstEnd) || savedIn <= 0;
        if (open) over += amount - take;
      }

      void finish() {
        saved += left;
        left = 0;
        done = true;
      }

      var i = 0, j = 0;
      while (true) {
        final a = i < putOn.length && putOn[i].date.isBefore(until)
            ? putOn[i]
            : null;
        final sp = j < spentOn.length && spentOn[j].date.isBefore(until)
            ? spentOn[j]
            : null;
        final next = a != null && (sp == null || !sp.date.isBefore(a.date))
            ? a.date
            : sp?.date;
        if (m != null &&
            !done &&
            m.on.isBefore(until) &&
            (next == null || next.isAfter(m.on))) {
          finish();
          continue;
        }
        if (next == null) break;
        if (a != null && a.date == next) {
          count(a.amount, a.date);
          i++;
        } else {
          spend(sp!.amount, sp.date);
          j++;
        }
      }
      return (left: left, saved: saved, over: over, put: put);
    }

    if (walking) {
      final end = nextBudgetPeriod(p, by).start;
      final w = walk(end, p.start);
      final overBefore = walk(p.start, p.start).over;
      overrun = w.over;
      overrunHere = w.over - overBefore;
      goalLeft = min(w.left, left > 0 ? left : 0);
      final extra = base - bill * (n - n0);
      need = atLeast0(bill + overrun + atLeast0(-carried) - atLeast0(extra));
      put = w.put;
      // What was saved toward it before this period's assigning, with an
      // "I'm done" said this period already in.
      before = w.saved - w.put;
    }
    final missing = atLeast0(need - before);
    // What's missing, split over the periods left through the date: a
    // thin period spreads over the rest instead of being asked for all
    // at once. With one period left, that is the rest.
    int partIn(BudgetSpan span, int missing) {
      final part = ceilDiv(missing, _periodsThrough(span, counted(due), by));
      return part > missing ? missing : part;
    }

    final lastPeriod = _periodsThrough(p, counted(due), by) == 1;

    var each = partIn(p, missing);
    // Behind by what last period asked for and didn't get: how far the
    // part had to rise. Kept up with, a part that rose isn't "short"
    // again. The first period has nothing behind it.
    var behind = 0;
    final prev = previousBudgetPeriod(p, by);
    if (!prev.start.isBefore(from.start)) {
      if (walking) {
        // As last period counted it: what ran over through it, and what
        // was saved before its own assigning, an "I'm done" in it counted.
        final w = walk(p.start, prev.start);
        final prevBefore = w.saved - w.put;
        final needPrev = need - overrunHere;
        final asked = partIn(prev, atLeast0(needPrev - prevBefore));
        behind = atLeast0(prevBefore + asked - before);
      } else {
        final beforePrev = assignedIn(from.start, prev.start);
        // What ran over only this period, last period didn't ask for.
        final asked = partIn(prev, atLeast0(need - ranOverHere - beforePrev));
        behind = atLeast0(beforePrev + asked - before);
      }
    }
    final wasEach = overrunHere > 0
        ? partIn(p, atLeast0(need - overrunHere - before))
        : null;
    // More bills due before this period ends (a monthly bill just before
    // a payday that a weekend moved): each is wanted whole.
    var wanted = each;
    final partHere = each;
    final billsHere = [due];
    if (repeats) {
      var more = 0;
      var moved = counted(due).isAfter(asked(due)) ? 1 : 0;
      for (
        var k = n + 1;
        !counted(dueOf(k)).isAfter(p.end) &&
            !over(plan, dueOf(k), pay: pay) &&
            k - n < _mostPeriods;
        k++
      ) {
        // One that won't come asks for nothing. One paid ahead in this
        // period did come: its money left with the one before.
        if (skipped.contains(dueOf(k)) && !paidAhead.contains(dueOf(k))) {
          continue;
        }
        billsHere.add(dueOf(k));
        more++;
        if (counted(dueOf(k)).isAfter(asked(dueOf(k)))) moved++;
      }
      wanted += bill * more;
      // Bills their pay came too early for: this period has them to find
      // as well, and what a period sets aside doesn't count them.
      final usual = wanted - bill * moved;
      if (usual > each) each = usual;
    }
    var short = towardEarlier;
    final bills = [
      if (owed > 0)
        for (final d in earlier)
          () {
            final held = min(short, bill);
            short -= held;
            return (date: d, amount: bill - held);
          }(),
      for (final d in billsHere) (date: d, amount: d == due ? partHere : bill),
    ];
    if (owed > 0) {
      billsHere.insertAll(0, earlier);
      wanted += owed;
    }
    // For payments due only after this period ends.
    final end = dateOnly(p.end);
    var later = repeats && !counted(due).isAfter(p.end) && due.isAfter(end)
        ? partHere
        : 0;
    for (final d in billsHere) {
      if (d != due && d.isAfter(end)) later += bill;
    }
    // Several bills here: the line names the first still to pay, the last
    // once all are.
    final unpaid = billsHere.where(
      (d) => !paidEver.contains(d) && !paidAhead.contains(d),
    );
    final several = billsHere.length > 1 && paid.any(billsHere.contains);
    return PlanLine(
      plan: plan,
      each: each,
      planned: wanted,
      overdue: behind + owed,
      due: several ? unpaid.firstOrNull ?? billsHere.last : due,
      billsLeft: several && unpaid.isNotEmpty,
      // Once: it had all of it already, or this period's amount
      // completes it. A bill that comes again is never done.
      done: !repeats && missing - assigned <= 0,
      lastPeriod: lastPeriod,
      usual: usual,
      // One that repeats: what this date started from (what carried from
      // the last, or less a minus it left), then every amount since.
      toward: repeats ? bill - need + before + put : base + before + assigned,
      goalLeft: goalLeft,
      goalLeftOf: goalLeft > 0 || overrun > 0 ? goneBy : null,
      overrun: overrun,
      wasEach: wasEach == null || wasEach == each ? null : wasEach,
      goalShown:
          goalLeft > 0 ||
          (wasEach != null && wasEach != each) ||
          (overrun > 0 && left < 0),
      eachIfMoved: goalLeft > 0
          ? partIn(p, atLeast0(need - before - goalLeft))
          : null,
      noBills: noBills,
      dueHere: !counted(due).isAfter(p.end),
      unpaidBefore:
          earlier.where((d) => !paidEver.contains(d)).firstOrNull ??
          (repeats && kept >= n0 && !paidEver.contains(dueOf(kept))
              ? dueOf(kept)
              : null),
      owed: owed,
      later: later,
      bills: bills.length > 1 ? bills : const [],
      unpaidHere: counted(due).isAfter(p.end) ? const [] : unpaid.toList(),
    );
  }
}

/// A budget period: a calendar month, or a pay period of the schedule the
/// budget runs by.
typedef BudgetSpan = ({DateTime start, DateTime end, String label});

/// The period after [p].
BudgetSpan nextBudgetPeriod(BudgetSpan p, PaySchedule? by) =>
    budgetPeriod(DateTime(p.end.year, p.end.month, p.end.day + 1), by);

/// The period before [p].
BudgetSpan previousBudgetPeriod(BudgetSpan p, PaySchedule? by) =>
    budgetPeriod(DateTime(p.start.year, p.start.month, p.start.day - 1), by);

/// How a payment stands against the bill it pays (ADR 0004, "A bill paid
/// another way"): near enough to be the bill, which is taken as paid
/// without asking; for part of it; far less or far more, where the person
/// is asked; or two or three bills' worth at once.
enum BillFit { paid, part, small, more, several }

/// [paid] against a bill of [bill], both in minor units of one currency.
/// Paid is from nine tenths of the bill (a bill a little low owes nothing
/// more) to half again over it (a winter electricity bill); part is from
/// half; two or three bills' worth is within a tenth of that many.
({BillFit fit, int bills}) billFit(int bill, int paid) {
  final b = bill.abs(), p = paid.abs();
  if (b == 0) return (fit: BillFit.paid, bills: 1);
  for (final n in const [2, 3]) {
    if ((p - b * n).abs() * 10 <= b) return (fit: BillFit.several, bills: n);
  }
  if (p * 10 >= b * 9 && p * 2 <= b * 3) return (fit: BillFit.paid, bills: 1);
  if (p * 2 >= b && p < b) return (fit: BillFit.part, bills: 1);
  return (fit: p < b ? BillFit.small : BillFit.more, bills: 1);
}

/// A scheduled bill and the row already in that pays it.
typedef BillPayment = ({
  RegisterRow bill,
  RegisterRow row,
  BillFit fit,
  int bills,
});

/// A category's bill found by a row still in Not categorized, by its amount
/// alone (#558): it is asked about, never paid without asking, and Yes
/// files the row under the bill's category.
bool billFoundByAmount(BillPayment p) =>
    p.bill.planCategoryId != null &&
    p.row.kind == RowKind.simple &&
    p.row.categoryId != p.bill.planCategoryId;

/// What [p]'s row paid toward its bill: a split's line in the bill's
/// category, else the whole row.
int billPaidPart(BillPayment p) {
  final planned = p.bill.planCategoryId;
  if (p.row.kind != RowKind.split || planned == null) return p.row.amount;
  final part = _amountIn(p.row, planned);
  return part == 0 ? p.row.amount : part;
}

/// Whether [r], taken as [categoryId]'s bill paid, is tied to its plan: any
/// row but a split with no line there. A transfer is: into the card or loan
/// the bill is for, as that bill confirmed is, or money moved to another
/// budget or exchanged that is spent under the category (#725).
bool billTiesRow(RegisterRow r, int categoryId) =>
    r.kind != RowKind.split ||
    r.splitLines.any((l) => l.accountId == categoryId);

/// What part of [r] is in [categoryId]: the row, or its line there.
int _amountIn(RegisterRow r, int categoryId) {
  if (r.categoryId == categoryId || r.spentAs == categoryId) return r.amount;
  for (final l in r.splitLines) {
    if (l.accountId == categoryId) {
      return r.amount < 0 ? -l.amount.abs() : l.amount.abs();
    }
  }
  return 0;
}

/// A plan's bills on days of the month, worked out as far as they've been
/// asked for: the months have no sum to jump by, and they're asked for one
/// after another.
class _MonthDayBills {
  final dates = <DateTime>[];
  int months = 0;
}

final _monthDayBills = Expando<_MonthDayBills>();

final _billPaymentsMemo =
    Expando<Map<(DateTime, int?), Map<int, BillPayment>>>();

/// Each scheduled bill that a row already in pays, by the bill's
/// transaction (owner, 2026-10-21: "Electricity bills only come once per
/// time period. Really any bills. So if any transaction in that category
/// takes place, it should be assumed to be paying that bill"). For a
/// category's bill, the first money-out row in that category (or with a
/// line in it), in any account in its currency, whose date is that bill's
/// ([Budget.billDate], the nearest of the plan's dates), or, the bill
/// being late, any day from the bill's date up to the next bill's. For a
/// bill scheduled by hand, the row [alreadyIn] finds. Soonest bill first.
/// A row pays one bill, but a split pays one in each of its categories
/// (#714). Money moved to another budget or exchanged pays the bill of the
/// category it is spent under (#725). Never a row already tied to that
/// category's bill, one the person said isn't it ([billNotIt]), any other
/// transfer or a payday.
Map<int, BillPayment> billPayments(
  LedgerData data,
  DateTime today, {
  int? uncategorizedId,
}) {
  final memo = _billPaymentsMemo[data] ??= {};
  return memo[(dateOnly(today), uncategorizedId)] ??= () {
    final bills = <RegisterRow>[];
    final posted = <RegisterRow>[];
    for (final a in data.accounts.values) {
      if (a.deleted ||
          (a.type != AccountType.asset && a.type != AccountType.liability)) {
        continue;
      }
      final r = data.registerFor(a.id);
      posted.addAll(r.posted);
      bills.addAll(
        r.scheduled.where(
          (b) =>
              b.amount < 0 &&
              // A card's or loan's payment, scheduled by its category's
              // plan, is a transfer to it.
              (b.kind != RowKind.transfer || b.planCategoryId != null) &&
              b.payScheduleId == null,
        ),
      );
    }
    int byDate(RegisterRow a, RegisterRow b) {
      final c = a.date.compareTo(b.date);
      if (c != 0) return c;
      final id = a.txnId.compareTo(b.txnId);
      // A transfer's side the money leaves first: it holds the category.
      return id != 0 ? id : a.amount.compareTo(b.amount);
    }

    bills.sort(byDate);
    posted.sort(byDate);
    final loanOf = <int, int>{};
    for (final a in data.accounts.values) {
      final c = a.deleted || !a.isOwed ? null : Budget.loanCategory(data, a.id);
      if (c != null) loanOf[c] = a.id;
    }
    final start = dateOnly(today);
    // The rows that have paid a bill here, with the categories they did it
    // under (null for a bill typed by hand).
    final taken = <int, Set<int?>>{};
    bool free(RegisterRow r, int category) {
      final here = taken[r.txnId];
      if (here != null &&
          (r.kind != RowKind.split ||
              here.contains(null) ||
              here.contains(category))) {
        return false;
      }
      if (data.prefs.containsKey(billPartKey(r.txnId, category))) return false;
      // A transfer into a card taken as its payment before 0.194.1 was tied
      // to no plan: what it paid is on it all the same.
      if (r.kind != RowKind.split &&
          data.prefs.containsKey(billPaidKey(r.txnId))) {
        return false;
      }
      return r.planCategoryId == null ||
          (r.kind == RowKind.split && r.planCategoryId != category);
    }

    // Money moved into a card but spent under a category picked for it pays
    // that category's bill, not the card's.
    final filed = {for (final r in posted) r.txnId: ?r.spentAs};

    final out = <int, BillPayment>{};
    for (final b in bills) {
      final notIt = billNotIt(data.prefs, b.txnId);
      final plan = switch (b.planCategoryId) {
        final id? => data.plans[id],
        null => null,
      };
      RegisterRow? found;
      var amount = 0;
      if (plan != null && plan.kind == PlanKind.byDate) {
        final pay = data.payScheduleById(plan.payScheduleId);
        // The bill after this one, for how late a late one can be paid, and
        // the one before.
        DateTime? next, before;
        if (plan.repeats) {
          // A bill that won't come isn't the one after: a payment past its
          // date is still this bill's (#363).
          final skipped = Budget.skippedBills(data, plan);
          for (var n = 0; n < 400; n++) {
            final d = Budget.dueAfter(plan, n, pay: pay);
            if (d.isAfter(b.date) && !skipped.contains(d)) {
              next = d;
              break;
            }
            if (d.isBefore(b.date)) before = d;
          }
        }
        // Twice a month the bills are close: once the one before is settled,
        // a row since is this one's, however early (a payday well ahead).
        final after =
            plan.monthDays == null ||
                bills.any(
                  (o) =>
                      o.planCategoryId == b.planCategoryId &&
                      o.date.isBefore(b.date),
                )
            ? null
            : before;
        // Paying the card or loan whose payments come out of the category
        // pays its bill, as the budget counts it (seen from the card: money
        // in).
        final loan = loanOf[plan.categoryId];
        for (final r in posted) {
          final toLoan =
              loan != null &&
              r.kind == RowKind.transfer &&
              r.accountId == loan &&
              r.amount > 0 &&
              (filed[r.txnId] ?? plan.categoryId) == plan.categoryId;
          if (!free(r, plan.categoryId) ||
              r.projected ||
              r.currency != b.currency ||
              (r.kind == RowKind.transfer &&
                  !toLoan &&
                  r.spentAs != plan.categoryId) ||
              r.kind == RowKind.opening ||
              r.payScheduleId != null ||
              notIt.contains(r.txnId)) {
            continue;
          }
          final part = toLoan ? -r.amount : _amountIn(r, plan.categoryId);
          if (part >= 0) continue;
          final late =
              b.date.isBefore(start) &&
              !r.date.isBefore(b.date) &&
              (next == null || r.date.isBefore(next));
          final early =
              after != null &&
              !r.date.isBefore(after) &&
              r.date.isBefore(b.date);
          if (late ||
              early ||
              Budget.billDate(plan, r.date, pay: pay) == b.date) {
            found = r;
            amount = part;
            break;
          }
        }
        // Nothing filed under it: a row the bank's file brought in, still in
        // Not categorized, of exactly the bill's amount, in the bill's
        // account and in the days a bank's row takes (#558; as an import
        // pays one, #597). Only the amount says so, so it is asked about.
        if (found == null && uncategorizedId != null) {
          for (final r in posted) {
            if (r.categoryId != uncategorizedId ||
                r.kind != RowKind.simple ||
                r.accountId != b.accountId ||
                r.amount != b.amount ||
                !free(r, plan.categoryId) ||
                r.projected ||
                r.payScheduleId != null ||
                notIt.contains(r.txnId)) {
              continue;
            }
            final since = daysBefore(b.date, r.date);
            if (since < -bankDaysBefore || since > bankDaysAfter) continue;
            found = r;
            amount = r.amount;
            break;
          }
        }
      } else {
        found = alreadyIn(
          b,
          posted.where(
            (p) =>
                !taken.containsKey(p.txnId) &&
                !billTies(data.prefs, p).any((t) => t.part),
          ),
          today,
          uncategorizedId: uncategorizedId,
          notIt: notIt,
        );
        amount = found?.amount ?? 0;
      }
      if (found == null) continue;
      var fit = billFit(b.amount, amount);
      // Only a category's bill has bills after it to pay ahead.
      if (fit.fit == BillFit.several && (plan == null || !plan.repeats)) {
        fit = (fit: BillFit.more, bills: 1);
      }
      out[b.txnId] = (bill: b, row: found, fit: fit.fit, bills: fit.bills);
      (taken[found.txnId] ??= {}).add(plan?.categoryId);
    }
    return out;
  }();
}

/// A period's pay by currency (#163): what the schedules expect in it,
/// and what has come. Any row filed under a pay's category counts as
/// come, not only a payday the app scheduled, so pay typed or imported
/// is "received" too, as the Income line counts it. [toCome] is what's
/// still expected from [today] on (#234): a payday that passed without its
/// pay isn't counted on, and pay that came early isn't counted twice.
typedef PeriodPay = ({
  Map<Currency, int> expected,
  Map<Currency, int> came,
  Map<Currency, int> toCome,
});

PeriodPay periodPay(
  LedgerData whole, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final data = whole.budgetView();
  final day = dateOnly(today);
  final expected = <Currency, int>{}, toCome = <Currency, int>{};
  final tied = _payTied(data, start: start, end: end);
  for (final p in data.paySchedules) {
    final c = data.accounts[p.accountId]?.currency ?? Currency.mnt;
    var all = 0, ahead = 0, came = tied[p.id] ?? 0;
    var d = p.nextAfter(DateTime(start.year, start.month, start.day - 1));
    for (var i = 0; i < 40 && !d.isAfter(end); i++) {
      // Before the first payday nothing is coming; pay that came is counted.
      if (came > 0 || !p.beforeFirst(d)) {
        came -= p.amountOn(d);
        all += p.amountOn(d);
        if (!d.isBefore(day)) ahead += p.amountOn(d);
      }
      d = p.nextAfter(d);
    }
    expected[c] = (expected[c] ?? 0) + all;
    final owed = min(ahead, max(all - (tied[p.id] ?? 0), 0));
    if (owed > 0) toCome[c] = (toCome[c] ?? 0) + owed;
  }
  final moneyIds = {for (final a in data.balanceSheetAccounts) a.id};
  final payCategories = {for (final p in data.paySchedules) p.categoryId};
  final came = <Currency, int>{};
  for (final x in data.txns) {
    if (x.scheduled) continue;
    if (x.payScheduleId == null &&
        !x.entries.any((e) => payCategories.contains(e.accountId))) {
      continue;
    }
    if (x.date.isBefore(start) || x.date.isAfter(end)) continue;
    for (final e in x.entries) {
      if (e.amount > 0 && moneyIds.contains(e.accountId)) {
        came[e.currency] = (came[e.currency] ?? 0) + e.amount;
      }
    }
  }
  return (expected: expected, came: came, toCome: toCome);
}

/// Where one payday stands (#528): its pay [came], is still [ahead], or
/// the day [missed] went by without it (the sum doesn't count on it, #234).
enum PaydayState { came, ahead, missed }

typedef Payday = ({
  DateTime date,
  PaySchedule pay,
  int amount,
  PaydayState state,
});

/// Every payday of every pay in the period, by date, each marked as the
/// sum at the top counts it ([periodPay]): the pay that has come is spent
/// on a schedule's paydays in date order, then a payday before [today] with
/// none left is missed and the rest are ahead.
List<Payday> paydaysIn(
  LedgerData data, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final day = dateOnly(today);
  final tied = _payTied(data, start: start, end: end);
  final out = <Payday>[];
  for (final p in data.paySchedules) {
    var came = tied[p.id] ?? 0;
    var d = p.nextAfter(DateTime(start.year, start.month, start.day - 1));
    for (var i = 0; i < 40 && !d.isAfter(end); i++) {
      if (came <= 0 && p.beforeFirst(d)) {
        d = p.nextAfter(d);
        continue;
      }
      final amount = p.amountOn(d);
      final PaydayState state;
      if (came > 0) {
        came -= amount;
        state = PaydayState.came;
      } else {
        state = d.isBefore(day) ? PaydayState.missed : PaydayState.ahead;
      }
      out.add((date: d, pay: p, amount: amount, state: state));
      d = p.nextAfter(d);
    }
  }
  out.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.pay.id.compareTo(b.pay.id);
  });
  return out;
}

/// Each schedule's pay that came in the period, by schedule id: rows tied
/// to it, into any of its currency's money (#461: pay picked on a row that
/// went into savings isn't still expected), and money filed under its
/// category into its own account, as typed or imported pay is. Plain
/// Income into another account, a gift, takes nothing off the pay still
/// due: every pay files under the one Income category (budget review).
/// Nor does Income into its own account from someone other than its payer
/// (#766: money moved in from elsewhere was taken for half a paycheck, and
/// "still to come" came out that much too low).
Map<int, int> _payTied(
  LedgerData data, {
  required DateTime start,
  required DateTime end,
}) {
  final tied = <int, int>{};
  final moneyAt = {for (final a in data.balanceSheetAccounts) a.id: a};
  Currency? currencyOf(PaySchedule p) => data.accounts[p.accountId]?.currency;
  for (final x in data.txns) {
    if (x.scheduled || x.date.isBefore(start) || x.date.isAfter(end)) {
      continue;
    }
    if (x.payScheduleId case final id?) {
      final p = data.payScheduleById(id);
      if (p == null) continue;
      for (final e in x.entries) {
        if (e.amount > 0 &&
            moneyAt[e.accountId] != null &&
            e.currency == currencyOf(p)) {
          tied[p.id] = (tied[p.id] ?? 0) + e.amount;
        }
      }
      continue;
    }
    final mine = [
      for (final p in data.paySchedules)
        if (x.entries.any((e) => e.accountId == p.categoryId)) p,
    ];
    // Extra money, a bonus: it came, and the pay is still due.
    if (saidExtra(data.prefs, x.id) != null) continue;
    // Still to be asked about, and said to be from a pay: until it is
    // answered it may be that pay's, so the pay isn't also to come.
    final from = int.tryParse(incomeSourceAsked(data.prefs, x.id) ?? '');
    if (mine.isEmpty) continue;
    for (final e in x.entries) {
      if (e.amount <= 0 || moneyAt[e.accountId] == null) continue;
      final p = mine
          .where(
            (p) =>
                p.accountId == e.accountId &&
                (p.id == from || _fromItsPayer(x, p)),
          )
          .firstOrNull;
      if (p != null) tied[p.id] = (tied[p.id] ?? 0) + e.amount;
    }
  }
  return tied;
}

/// Whether [t], money in still in Not categorized, is no income: into a card
/// or a loan (a payment, a refund), or moved from another of the person's own
/// accounts, whose own bank row of it is in Not categorized too (owner,
/// 2026-12-26, #928).
bool _betweenOwn(LedgerData data, TxnData t, DateTime date) {
  final into = [
    for (final e in t.entries)
      if (e.amount > 0 && (data.accounts[e.accountId]?.isBalanceSheet ?? false))
        e,
  ];
  if (into.any(
    (e) => data.accounts[e.accountId]!.type == AccountType.liability,
  )) {
    return true;
  }
  return into.any(
    (e) => data.txns.any(
      (o) =>
          !o.scheduled &&
          o.id != t.id &&
          o.date.difference(date).inDays.abs() <= bankDaysAfter &&
          o.entries.any(
            (x) =>
                x.amount == -e.amount &&
                x.currency == e.currency &&
                x.accountId != e.accountId &&
                (data.accounts[x.accountId]?.isBalanceSheet ?? false),
          ) &&
          o.entries.any(
            (x) => switch (data.accounts[x.accountId]) {
              final a? => isUncategorized(a),
              null => false,
            },
          ),
    ),
  );
}

/// Whether an untied row of Income could be [p]'s pay, by who it is from
/// (#766). A pay with no payer set, and a row with no payee, can't be told
/// apart from it, so they count as before; otherwise the row's payee (the
/// bank's own words for it too, and its memo) has to name the payer, or be
/// the start of the payer's name typed short.
bool _fromItsPayer(TxnData x, PaySchedule p) {
  final payer = payeeWords(p.payee ?? '');
  if (payer.isEmpty) return true;
  final from = [
    for (final w in [x.payee, x.bankPayee])
      if (payeeWords(w ?? '') case final w when w.isNotEmpty) w,
  ];
  if (from.isEmpty) return true;
  return from.any((w) => w.contains(payer) || payer.startsWith(w)) ||
      payeeWords(x.memo ?? '').contains(payer);
}

/// What bank and cash accounts brought a budget: [began], what they held
/// when it began, and [added], by day, what the ones added since held.
typedef Had = ({int began, Map<DateTime, int> added});

/// What [accounts] brought a budget that began on [began]: every row through
/// the day before it, and the opening balances since. Those up to [asOf],
/// the day of setup's balances, are what it began with; a later one is an
/// account added since, and counts on its own day. Other rows from the first
/// day on count in the periods themselves, so they are never in it: money
/// that comes out of an opening balance as a row of its own counts once
/// (#881).
///
/// Money moved between two accounts that comes out of only one's opening
/// balance is still inside the other's (cash taken from the bank before the
/// cash was counted): until it's out of both, what the other account shows
/// has it twice, and it is left out here so the budget doesn't.
///
/// [gone] are deleted accounts: what they held went with their rows, but what
/// was moved from them is in the others still, so it is what the budget had.
Had hadInAccounts(
  LedgerData data,
  Set<int> accounts, {
  Set<int> gone = const {},
  required DateTime asOf,
  required DateTime? began,
}) {
  final eve = began == null
      ? asOf
      : DateTime(began.year, began.month, began.day - 1);
  var first = 0;
  final added = <DateTime, int>{};
  void count(DateTime day, int amount) {
    if (day.isAfter(eve) && day.isAfter(asOf)) {
      added[day] = (added[day] ?? 0) + amount;
    } else {
      first += amount;
    }
  }

  for (final t in data.txns) {
    if (t.scheduled) continue;
    final day = dateOnly(t.date);
    final opening = _isOpening(data, t);
    if (opening || !day.isAfter(eve)) {
      for (final e in t.entries) {
        if (accounts.contains(e.accountId)) count(day, e.amount);
      }
    }
    if (opening || !day.isAfter(eve)) continue;
    if (!t.entries.any((e) => gone.contains(e.accountId))) continue;
    for (final e in t.entries) {
      // A card or loan it paid isn't money anyone still holds.
      if (gone.contains(e.accountId) ||
          (data.accounts[e.accountId]?.isOwed ?? false)) {
        first -= e.amount;
      }
    }
  }
  final openings = _openings(data);
  if (openings.values.any((o) => o.taken.isNotEmpty)) {
    for (final t in data.txns) {
      if (t.scheduled || t.entries.length < 2) continue;
      final day = dateOnly(t.date);
      if (!day.isAfter(eve)) continue;
      for (final e in t.entries) {
        if (accounts.contains(e.accountId) && _stillInside(openings, t, e)) {
          count(openings[e.accountId]!.dated, -e.amount);
        }
      }
    }
  }
  added.removeWhere((_, v) => v == 0);
  return (began: first, added: added);
}

/// Each account's opening balance: the day it is dated, the day it was true
/// for, and the rows taken out of it, from the settings kept with it.
typedef _Openings =
    Map<
      int,
      ({DateTime dated, DateTime day, String? typed, Map<int, int> taken})
    >;

_Openings _openings(LedgerData data) {
  final _Openings openings = {};
  for (final t in data.txnsWithPaidOffCards) {
    if (t.scheduled || !_isOpening(data, t)) continue;
    final day = dateOnly(t.date);
    for (final e in t.entries) {
      if (!(data.accounts[e.accountId]?.isBalanceSheet ?? false)) continue;
      final asOf = openingAsOf(
        data.prefs[openingAsOfKey(e.accountId)],
        t.id,
        day,
      );
      openings[e.accountId] ??= (
        dated: day,
        day: asOf,
        typed: openingTypedAt(
          data.prefs[openingTypedKey(e.accountId)],
          t.id,
          asOf,
        ),
        taken: openingTaken(data.prefs[openingTakenKey(e.accountId)], t.id),
      );
    }
  }
  return openings;
}

/// Whether [e], a side of [t], is still inside its account's opening balance
/// though the other side of [t] came out of its own.
bool _stillInside(_Openings openings, TxnData t, EntryData e) {
  final o = openings[e.accountId];
  return o != null &&
      !o.taken.containsKey(t.id) &&
      openingHolds(o.day, o.typed, date: t.date, time: t.time) &&
      t.entries.any(
        (x) => openings[x.accountId]?.taken.containsKey(t.id) ?? false,
      );
}

bool _isOpening(LedgerData data, TxnData t) => t.entries.any((e) {
  final a = data.accounts[e.accountId];
  return a != null &&
      a.type == AccountType.equity &&
      a.name == openingBalancesAccountName;
});

/// Whether a reconcile posted [t] to make the account match its statement.
bool _isAdjustment(LedgerData data, TxnData t) => t.entries.any((e) {
  final a = data.accounts[e.accountId];
  return a != null &&
      a.type == AccountType.equity &&
      a.name == balanceAdjustmentsName;
});

/// The day up to which opening balances are what a budget keeping [prefs]
/// had when it began ([began]) in [c]; null when it doesn't follow its
/// accounts ([BudgetKeys.hadAll]).
DateTime? hadAsOf(Map<String, String> prefs, Currency c, DateTime? began) {
  if (prefs[BudgetKeys.hadFrom(c)] case final String from) {
    return parseDateKey(from);
  }
  if (prefs[BudgetKeys.hadAll] == null || began == null) return null;
  return DateTime(began.year, began.month, began.day - 1);
}

/// What the household had in [c] when the budget began ([began]), counted
/// as income that day (#461), and what accounts added since held
/// ([BudgetKeys.hadAll]). It follows the bank and cash accounts in [c]
/// ([hadInAccounts]), so a row typed later from before the budget began
/// changes it, as it changed the bank's balance.
Had hadOf(LedgerData whole, Currency c, DateTime? began) {
  final data = whole.budgetView();
  final asOf = hadAsOf(data.prefs, c, began);
  if (asOf == null) {
    final kept = int.tryParse(data.prefs[BudgetKeys.hadBefore(c)] ?? '');
    return (began: kept ?? 0, added: const {});
  }
  final had = hadInAccounts(
    data,
    {
      for (final a in data.accounts.values)
        if (!a.deleted && a.type == AccountType.asset && a.currency == c) a.id,
    },
    gone: data.prefs[BudgetKeys.hadAll] == null
        ? const {}
        : {
            for (final a in data.accounts.values)
              if (a.deleted && a.type == AccountType.asset && a.currency == c)
                a.id,
          },
    asOf: asOf,
    began: began,
  );
  // A budget from before is looked at once ([correctHadBefore]) and said.
  return data.prefs[BudgetKeys.hadAll] == null
      ? (began: had.began, added: const {})
      : had;
}

/// How often a recurring payment comes, for the groups under Recurring
/// payments on the Budget page (owner, 2026-12-02: "the bills should be
/// subcategories … of when they'll next be paid", sketch A of two), in the
/// order the groups come: every month first, as the owner's note has it.
enum RepeatGroup { month, twice, days, payday, months, years, dates, once }

/// A payment's group: [n] is how many (weeks or days as days, months,
/// years, dates a year), [pay] the pay schedule a payday one follows.
typedef RepeatKey = ({RepeatGroup group, int n, int? pay});

/// [p]'s group, from how its dates repeat.
RepeatKey repeatOf(CategoryPlan p) {
  if (p.payScheduleId case final pay?) {
    return (group: RepeatGroup.payday, n: 1, pay: pay);
  }
  if (p.monthDays case final d? when d.length == 2) {
    return (group: RepeatGroup.twice, n: 2, pay: null);
  }
  if (p.monthDays case final d? when d.isNotEmpty) {
    return (group: RepeatGroup.month, n: 1, pay: null);
  }
  if (p.onDates case final d? when d.isNotEmpty) {
    return (group: RepeatGroup.dates, n: d.length, pay: null);
  }
  if (p.everyDays case final d?) {
    return (group: RepeatGroup.days, n: d, pay: null);
  }
  if (p.everyMonths case final m?) {
    if (m == 1) return (group: RepeatGroup.month, n: 1, pay: null);
    if (m % 12 == 0) return (group: RepeatGroup.years, n: m ~/ 12, pay: null);
    return (group: RepeatGroup.months, n: m, pay: null);
  }
  return (group: RepeatGroup.once, n: 1, pay: null);
}

/// The groups' order: by kind, then the shorter repeat first (every week
/// before every 2 weeks), then by pay.
int compareRepeat(RepeatKey a, RepeatKey b) {
  final g = a.group.index.compareTo(b.group.index);
  if (g != 0) return g;
  final n = a.n.compareTo(b.n);
  if (n != 0) return n;
  return (a.pay ?? 0).compareTo(b.pay ?? 0);
}

/// Where a payment sits inside its group, which doesn't move as the month
/// goes on (the committee: rows that stay put while money is assigned down
/// the list): by the day of the month for every month and twice a month,
/// else by [due], the date this period waits on, falling back to the
/// plan's own.
DateTime repeatPlace(CategoryPlan p, {DateTime? due}) {
  final k = repeatOf(p);
  final day = switch (k.group) {
    RepeatGroup.twice => p.monthDays!.first,
    RepeatGroup.month => p.monthDays?.firstOrNull ?? p.due?.day,
    _ => null,
  };
  if (day != null) return DateTime(2000, 1, day);
  return due ?? p.due ?? p.start;
}
