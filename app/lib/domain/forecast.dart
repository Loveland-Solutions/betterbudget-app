import 'budget.dart'
    show
        Budget,
        BudgetSpan,
        CategoryType,
        nextBudgetPeriod,
        previousBudgetPeriod,
        typeOf;
import 'income_ask.dart';
import 'ledger.dart';
import 'loan_by_hand.dart';
import 'pay.dart';
import 'readiness.dart' show ReadyKeys, isSafetyNet, parseGoalMoved;

/// How far the forecast looks (owner's request, 2026-10-05): through the
/// next pay period, as it always has, a fixed span from today, or a day
/// the person picked (owner, 2026-11-08, #397: "a custom option with a
/// date picker"). One choice for every account, kept in the ledger's
/// preferences.
///
/// The two pay spans are named for what they show (owner, 2026-12-15: "the
/// buttons we have should tell the truth"): [nextPay] runs to the next
/// paycheck, [payPeriod] on to the one after, and each draws the paycheck it
/// ends at arriving.
enum ForecastSpan {
  nextPay,
  payPeriod,
  days30,
  days60,
  days90,
  months6,
  year,
  custom;

  static const prefKey = 'forecast.span';

  /// The day [custom] runs to, beside [prefKey]: one choice for every
  /// account, as the lengths are. Stored as a date; a date that has since
  /// gone by reads as none, and the forecast falls back to 30 days the way
  /// it does for a pay period with no payday ahead.
  static const customEndKey = 'forecast.customEnd';

  static ForecastSpan parse(String? stored) =>
      values.where((s) => s.name == stored).firstOrNull ?? payPeriod;

  /// The furthest day [custom] can run to: two years out. Past that the
  /// paydays and bills a forecast projects run out before the end does, so
  /// the line would flatten and say less than the truth
  /// (owner's reason for the choice, #397: a date months ahead — Tsagaan
  /// Sar savings, school fees, the winter coal — not a decade).
  static DateTime lastCustom(DateTime start) {
    final d = dateOnly(start);
    return DateTime(d.year + 2, d.month, d.day);
  }

  /// The first day that can be picked: tomorrow. A day already picked
  /// stays good through the day itself ([parseCustomEnd]); picking today
  /// is choosing a forecast with nothing ahead in it.
  static DateTime firstCustom(DateTime start) {
    final d = dateOnly(start);
    return DateTime(d.year, d.month, d.day + 1);
  }

  /// A stored [customEndKey], as a day the forecast can run to, or null
  /// when there is none, it can't be read, or it has gone by.
  static DateTime? parseCustomEnd(String? stored, DateTime today) {
    final read = stored == null ? null : DateTime.tryParse(stored);
    if (read == null) return null;
    final day = dateOnly(read);
    // Through the day itself: the day someone picked in the autumn is the
    // one day they most want to see when it comes.
    if (day.isBefore(dateOnly(today))) return null;
    final last = lastCustom(today);
    return day.isAfter(last) ? last : day;
  }

  /// The last day a fixed span covers, from [start]; null for the pay
  /// period, which the forecast works out from the paydays. [customEnd] is
  /// the day picked for [custom] ([parseCustomEnd]); without one, [custom]
  /// looks 30 days ahead, so a date that has gone by still draws.
  DateTime? endFrom(DateTime start, {DateTime? customEnd}) {
    final d = dateOnly(start);
    return switch (this) {
      nextPay || payPeriod => null,
      days30 => DateTime(d.year, d.month, d.day + 30),
      days60 => DateTime(d.year, d.month, d.day + 60),
      days90 => DateTime(d.year, d.month, d.day + 90),
      months6 => DateTime(d.year, d.month + 6, d.day),
      year => DateTime(d.year + 1, d.month, d.day),
      custom => customEnd ?? days30.endFrom(d),
    };
  }
}

/// The forecast's two worst-case switches (owner, 2026-12-15, #760: "What
/// if we spent all of our grocery money at once? I want the forecast to show
/// worst case scenario"). Both start off; each is one choice for every
/// account, kept in the ledger's preferences like [ForecastSpan], so the
/// phone and the sidebar's "Runs out on …" follow the same choice.
abstract final class ForecastWorst {
  /// What's left in each day-to-day category goes out on the first day of
  /// its period (today, for the one today is in), not a day at a time.
  static const atOnceKey = 'forecast.atOnce';

  /// What's in each Fund and Goal paid from the account goes out today too.
  /// Off, the forecast leaves that money in the account until a row spends
  /// it.
  static const fundsKey = 'forecast.funds';

  static bool atOnce(LedgerData data) => data.prefs[atOnceKey] == 'yes';
  static bool funds(LedgerData data) => data.prefs[fundsKey] == 'yes';
}

/// Only the next payday of a pay schedule, and the next bill of a plan,
/// is ever scheduled. A forecast that looks further needs the ones after:
/// each as a copy of its scheduled row, dated when it will come, through
/// [until] (a click on one opens the scheduled row it continues). Paydays
/// follow the schedule's dates and amounts; bills follow the plan's.
List<RegisterRow> projectScheduled(
  List<RegisterRow> scheduled, {
  required DateTime until,
  required PaySchedule? Function(int? id) payById,
  required CategoryPlan? Function(int categoryId) planOf,
  Set<DateTime> Function(CategoryPlan plan)? skipped,

  /// The payday a paycheck typed by hand is ([saidPayday]).
  DateTime? Function(int txnId)? said,

  /// The pays still going: one that was stopped has no paydays after those
  /// already scheduled.
  List<PaySchedule>? pays,
}) {
  const atMost = 400;
  // From the latest scheduled one of each: an overdue payday beside the
  // next one mustn't project the same dates twice.
  // A paycheck typed for a payday further on holds its own day only, and
  // the ones before it still come.
  final paydays = <int, RegisterRow>{}, held = <int, Set<DateTime>>{};
  final bills = <int, RegisterRow>{};
  for (final r in scheduled) {
    if (r.payScheduleId case final id? when r.amount > 0) {
      final day = said?.call(r.txnId);
      if (day != null) {
        (held[id] ??= {}).add(payById(id)?.plannedFor(day) ?? day);
      }
      final was = paydays[id];
      final typed = day != null;
      final wasTyped = was != null && said?.call(was.txnId) != null;
      if (was == null ||
          (typed == wasTyped
              // Of two typed, the paydays go on from the first.
              ? (typed ? r.date.isBefore(was.date) : was.date.isBefore(r.date))
              : wasTyped)) {
        paydays[id] = r;
      }
    } else if (r.planCategoryId case final id? when r.amount < 0) {
      if ((bills[id]?.date.isBefore(r.date)) ?? true) bills[id] = r;
    }
  }
  final out = <RegisterRow>[];
  for (final MapEntry(key: id, value: r) in paydays.entries) {
    final pay = payById(id);
    if (pay == null || !(pays?.any((p) => p.id == id) ?? true)) continue;
    // Typed before the pay went into another account: the paydays after it
    // go there.
    if (said?.call(r.txnId) != null && pay.accountId != r.accountId) continue;
    // From the payday it was planned as, like the one the app schedules
    // after it's confirmed.
    final own = said?.call(r.txnId);
    var d = own == null
        ? pay.plannedFor(r.date, paid: r.amount)
        : pay.plannedFor(own);
    for (var i = 0; i < atMost; i++) {
      d = pay.comingAfter(d);
      if (d.isAfter(until)) break;
      if (own == null && !d.isAfter(r.date)) continue;
      if (held[id]?.contains(d) ?? false) continue;
      out.add(r.copyWith(date: d, amount: pay.amountOn(d), projected: true));
    }
  }
  for (final MapEntry(key: id, value: r) in bills.entries) {
    final plan = planOf(id);
    if (plan == null || !plan.repeats) continue;
    final pay = payById(plan.payScheduleId);
    if (plan.payScheduleId != null && pay == null) continue;
    final last = Budget.lastDue(plan, pay: pay);
    // A bill further ahead that was skipped (#357) won't come.
    final skip = skipped?.call(plan) ?? const <DateTime>{};
    for (var n = 0; n < atMost; n++) {
      final d = Budget.dueAfter(plan, n, pay: pay);
      if (d.isAfter(until) || (last != null && d.isAfter(last))) break;
      if (!d.isAfter(r.date) || skip.contains(d)) continue;
      out.add(r.copyWith(date: d, projected: true));
    }
  }
  return out;
}

/// One day's share of one category's money, or of what one wallet or card
/// takes from the bank: the account it is for, the day and how much,
/// positive.
typedef SpendDay = void Function(int id, DateTime date, int amount);

/// What the budget expects spent from [accountId], day by day, from [today]
/// through [until] (owner, 2026-10-27, #179: the forecast "should also take
/// out what's budgeted for groceries, transport and the rest"; "you'd
/// pro-rate it"). From each category paid from it (#180) whose set amount
/// goes back when its period ends, so is spent within it: each period at
/// its plan's pace, by the day. In the period today is in, only the days
/// left, and never more than it still has: its Left once anything is
/// assigned, else the plan less what it spent (so the first of the month,
/// before assigning, still counts the month; and an underspent one doesn't
/// pile its Left onto the last days). Rows already scheduled in it (one
/// typed with a later date) come on their own dates, so they're taken off
/// what's spread. A bill comes on its date, and one that builds up (car
/// repairs) isn't spent by the day, so neither is here.
///
/// [atOnce] (the forecast's first worst-case switch, #760; the ledger's
/// choice, [ForecastWorst.atOnce], when null): what's left this period comes
/// out today, every later period's whole amount on its first day, and the
/// pace no longer caps it: all of what's left, not the days' share.
/// [byCategory], when given, gets what each category comes to.
///
/// [wholeLeft] (the Ledger's bars, #830): all of what this period
/// still has is spent by its end, however far behind the pace the
/// household is, so an underspent month doesn't read as money to spare.
/// It also counts what the line above leaves out: money assigned past the
/// plan, or short of it, a category with money and no plan, and one with
/// no Paid from, out of the account pay goes into. And it is the worst case:
/// before payday only what's available is spent, including rollover.
/// A plan can add to that once the pay is in.
/// [each], when given, gets every day's share of every category.
List<({DateTime date, int amount})> projectSpending(
  LedgerData data, {
  required int accountId,
  required DateTime today,
  required DateTime until,
  bool? atOnce,
  Map<int, int>? byCategory,
  bool wholeLeft = false,
  SpendDay? each,
}) {
  final allAtOnce = atOnce ?? ForecastWorst.atOnce(data);
  final account = data.accounts[accountId];
  if (account == null) return const [];
  final start = dateOnly(today), end = dateOnly(until);
  if (end.isBefore(start)) return const [];
  final byDay = <DateTime, int>{};
  var spreading = 0;
  void spread(int amount, DateTime from, DateTime to, int days) {
    // [amount] over the [days] the period has, for those from [from]
    // through [to]; what rounding leaves goes on its last day.
    if (amount <= 0 || days <= 0) return;
    var given = 0, n = 0;
    for (
      var d = from;
      !d.isAfter(to);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      n++;
      final share = n == days ? amount - given : amount ~/ days;
      given += share;
      if (share != 0) {
        byDay[d] = (byDay[d] ?? 0) - share;
        if (byCategory != null) {
          byCategory[spreading] = (byCategory[spreading] ?? 0) + share;
        }
        each?.call(spreading, d, share);
      }
    }
  }

  int daysIn(DateTime a, DateTime b) =>
      DateTime.utc(
        b.year,
        b.month,
        b.day,
      ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
      1;
  final comes = wholeLeft ? _moneyIn(data, account, start, end) : null;
  // A dated purchase already takes its share of the available balance.
  // Don't reserve next payday's purchases or spend unconfirmed refunds.
  final payday = comes?.pay.firstOrNull;
  bool beforePay(DateTime d) => payday == null || d.isBefore(payday);

  // [amount] gone by the day before any more money comes in, so the bar
  // there holds none of it.
  void soon(int amount, DateTime from, DateTime periodEnd) {
    final next = comes!.any.where((d) => d.isAfter(from)).firstOrNull;
    final last = next == null || next.isAfter(periodEnd)
        ? periodEnd
        : DateTime(next.year, next.month, next.day - 1);
    spread(amount, from, last.isAfter(end) ? end : last, daysIn(from, last));
  }

  // A ledger without a budget or regular pay has no assignment to use.
  // Keep its plan-based forecast until the first allocation.
  final planOnly =
      wholeLeft &&
      !comes!.regular &&
      Budget.firstDayOf(data, account.currency) == null;

  // Before payday, spend everything available, including rollover. A
  // monthly target isn't extra cash (#930). Once pay arrives the rest of
  // the plan can be funded. Later periods still use their planned pace.
  void worst(
    int total,
    BudgetSpan p, {
    required int plan,
    int held = 0,
    bool loan = false,
  }) {
    final now = !p.start.isAfter(start);
    final from = now ? start : p.start;
    final payday = comes!.pay
        .where((d) => !d.isBefore(from) && !d.isAfter(p.end))
        .firstOrNull;
    final available = held > 0 ? held : 0;
    final need = total > available ? total : available;
    if (need == 0) return;
    if (payday == from) return soon(need, from, p.end);
    final last = payday == null
        ? p.end
        : DateTime(payday.year, payday.month, payday.day - 1);
    soon(available, from, last);
    var before = available;
    if (loan ||
        planOnly ||
        (!now && (comes.pay.isEmpty || comes.pay.first.isBefore(from)))) {
      final share = payday == null
          ? need
          : plan * daysIn(p.start, last) ~/ daysIn(p.start, p.end);
      if (share > before) {
        final amount = share < need ? share : need;
        spread(
          amount - before,
          from,
          last.isAfter(end) ? end : last,
          daysIn(from, last),
        );
        before = amount;
      }
    }
    if (payday != null && !payday.isAfter(end)) {
      soon(need - before, payday, p.end);
    }
  }

  // One budget per period the categories run by, for what each has left.
  final budgets = <(DateTime, DateTime), Budget>{};
  final paidHere = [
    for (final MapEntry(:key, :value) in data.paidFrom.entries)
      if (value == accountId) key,
    if (wholeLeft && fundingAccount(data, account) == accountId)
      for (final c in data.categories)
        if (c.type == AccountType.expense &&
            c.budgetId == account.budgetId &&
            !data.paidFrom.containsKey(c.id))
          c.id,
  ];
  for (final id in paidHere) {
    final category = data.accounts[id];
    final plan = data.plans[id];
    if (category == null ||
        category.deleted ||
        category.archived ||
        category.currency != account.currency) {
      continue;
    }
    if (wholeLeft &&
        plan == null &&
        typeOf(data, id) == CategoryType.dayToDay) {
      // Money given to it and no plan: what it has goes by the period's
      // end. Nothing says what a later period will have.
      spreading = id;
      final p = budgetPeriod(start, null);
      final line = budgets.putIfAbsent(
        (p.start, p.end),
        () => Budget.of(data, start: p.start, end: p.end, today: start),
      ).lines[id];
      var due = 0;
      for (final t in data.txns) {
        if (!t.scheduled || dateOnly(t.date).isAfter(p.end)) continue;
        for (final e in t.entries) {
          if (e.accountId == id &&
              e.amount > 0 &&
              beforePay(dateOnly(t.date))) {
            due += e.amount;
          }
        }
      }
      // What its loans are to be paid by hand comes out on their own days.
      for (final loan in loansOfCategory(data, id)) {
        for (final x in loanPayments(data, loan, start: start, until: p.end)) {
          due += x.amount;
        }
      }
      soon((line?.left ?? 0) - (due > 0 ? due : 0), start, p.end);
      continue;
    }
    if (plan == null ||
        plan.kind != PlanKind.each ||
        // Money built up for something later sits in the account until a
        // bill or a row spends it; only what goes out within its period
        // comes off the line (#404). Until v25 this read the carry-over
        // answer, which says nothing about whether the money goes out.
        !plan.spentEach) {
      continue;
    }
    spreading = id;
    int assignedIn(BudgetSpan p) => data.budgetAmounts
        .where(
          (b) =>
              b.categoryId == id &&
              !dateOnly(b.date).isBefore(p.start) &&
              !dateOnly(b.date).isAfter(p.end) &&
              (payday == null ||
                  !payday.isAfter(p.start) ||
                  beforePay(dateOnly(b.date))),
        )
        .fold(0, (a, b) => a + b.amount);
    final own = data.payScheduleById(plan.payScheduleId);
    // Its rows already scheduled, by day; one late is due today, as the
    // forecast counts it (code review, #760: skipped, it was counted twice).
    var p = budgetPeriod(start, own);
    final scheduled = <DateTime, int>{};
    var beforePayDue = 0;
    for (final t in data.txns) {
      if (!t.scheduled) continue;
      final on = dateOnly(t.date);
      final d = on.isBefore(start) ? start : on;
      for (final e in t.entries) {
        if (e.accountId != id) continue;
        if (wholeLeft && e.amount < 0) continue;
        scheduled[d] = (scheduled[d] ?? 0) + e.amount;
        if (wholeLeft && beforePay(d) && !d.isAfter(p.end)) {
          beforePayDue += e.amount;
        }
      }
    }
    int scheduledIn(DateTime from, DateTime to) => scheduled.entries
        .where((x) => !x.key.isBefore(from) && !x.key.isAfter(to))
        .fold(0, (sum, x) => sum + x.value);
    final budget = budgets.putIfAbsent((
      p.start,
      p.end,
    ), () => Budget.of(data, start: p.start, end: p.end, today: start));
    final line = budget.lines[id];
    final days = daysIn(p.start, p.end), left = daysIn(start, p.end);
    final pace = plan.amountIn(p.start) * left ~/ days;
    // Never more than this period's own money still unspent. A category
    // that carries over holds what earlier periods left in it, and that
    // money isn't this period's to spend: without the second half, a
    // household that had already spent all of October's groceries still
    // had another month's worth taken off the line, out of what September
    // left behind (code review, #404).
    final left0 = line == null ? 0 : plan.amountIn(p.start) - line.counted;
    final int has;
    if (line == null || line.assigned == 0) {
      has = left0;
    } else if (wholeLeft) {
      // The plan or what was assigned, whichever is more: a category half
      // assigned is still going to cost its plan, and one given more than
      // its plan was given it to spend.
      final given = line.assigned - line.counted;
      has = given > left0 ? given : left0;
    } else {
      has = line.left < left0 ? line.left : left0;
    }
    // Not before the plan began.
    final begun = !p.end.isBefore(dateOnly(plan.start));
    if (allAtOnce) {
      // The worst case (#760): all of what's left goes today, not the
      // days' share of it, so an underspent month doesn't hide half its
      // money from the line.
      if (begun) spread(has - scheduledIn(start, p.end), start, start, 1);
    } else if (wholeLeft) {
      final due = scheduledIn(start, p.end);
      final holds = (line?.left ?? 0) - beforePayDue;
      if (begun) {
        // And what rolled over into it, past what was assigned.
        final given = (line?.assigned ?? 0) - (line?.counted ?? 0);
        final rolled = (line?.left ?? 0) - given;
        final target = has - due + (rolled > 0 ? rolled : 0);
        // Money owed on a loan is still due without an assignment.
        worst(
          target,
          p,
          plan: plan.amountIn(p.start),
          held: holds,
          loan: loansOfCategory(data, id).isNotEmpty,
        );
      } else {
        // A plan that begins later says nothing of this period: what the
        // category has now is spent in it all the same, as with no plan.
        soon(holds, start, p.end);
      }
    } else {
      final now = (pace >= has ? has : pace) - scheduledIn(start, p.end);
      spread(begun ? now : 0, start, p.end.isAfter(end) ? end : p.end, left);
    }
    for (var walked = 0; walked < 400; walked++) {
      final next = nextBudgetPeriod(p, own);
      if (!next.start.isAfter(p.start) || next.start.isAfter(end)) break;
      p = next;
      if (p.end.isBefore(dateOnly(plan.start))) continue;
      if (wholeLeft && !allAtOnce) {
        final due = scheduledIn(p.start, p.end), all = plan.amountIn(p.start);
        worst(all - due, p, plan: all, held: assignedIn(p) - due);
        continue;
      }
      final to = p.end.isAfter(end) ? end : p.end;
      spread(
        plan.amountIn(p.start) - scheduledIn(p.start, p.end),
        p.start,
        allAtOnce ? p.start : to,
        allAtOnce ? 1 : daysIn(p.start, p.end),
      );
    }
  }
  return [
    for (final d in byDay.keys.toList()..sort()) (date: d, amount: byDay[d]!),
  ];
}

/// The days money comes into the bank that pays [account]'s spending, and
/// into [account] itself: [any], where the bars are cut, and [pay], the
/// paydays among them (any income where no pay is set up).
typedef _MoneyIn = ({List<DateTime> any, List<DateTime> pay, bool regular});

final _moneyInMemo = Expando<Map<(int, DateTime, DateTime), _MoneyIn>>();

_MoneyIn _moneyIn(
  LedgerData data,
  AccountInfo account,
  DateTime start,
  DateTime end,
) => (_moneyInMemo[data] ??= {})[(account.id, start, end)] ??= () {
  final ids = {?fundingAccount(data, account), ?payerOf(data, account)};
  if (!account.isOwed && !account.isCash) ids.add(account.id);
  final schedules = [
    for (final p in data.paySchedules)
      if (ids.contains(p.accountId)) p,
  ];
  final any = <DateTime>{}, pay = <DateTime>{};
  for (final id in ids) {
    final expected = withoutAsked(
      data,
      data.registerFor(id).scheduled,
      today: start,
    );
    for (final r in [
      ...withoutMaybeIn(data, id, expected, today: start),
      ...projectScheduled(
        expected,
        until: end,
        payById: data.payScheduleById,
        planOf: (_) => null,
        said: (id) => saidPayday(data.prefs, id),
        pays: data.paySchedules,
      ),
    ]) {
      if (r.amount <= 0) continue;
      final d = dateOnly(r.date);
      if (!d.isAfter(start) || d.isAfter(end)) continue;
      any.add(d);
      if (schedules.isEmpty ? r.isIncome : r.payScheduleId != null) pay.add(d);
    }
  }
  return (
    any: any.toList()..sort(),
    pay: pay.toList()..sort(),
    regular: schedules.isNotEmpty,
  );
}();

/// The forecast's second worst-case switch (#760): what's in each Fund
/// and Goal paid from [accountId] (car repairs, Tsagaan Sar, the Safety
/// net), all of it spent [today]. Only what's in it now: a later month's
/// set-aside stays in the account, so a long range doesn't spend the same
/// Fund twelve times. Its rows already scheduled come on their own dates,
/// so they're taken off. [byCategory], when given, gets each one's amount.
List<({DateTime date, int amount})> projectFunds(
  LedgerData data, {
  required int accountId,
  required DateTime today,
  Map<int, int>? byCategory,
}) {
  final account = data.accounts[accountId];
  if (account == null) return const [];
  final start = dateOnly(today);
  final budgets = <(DateTime, DateTime), Budget>{};
  var total = 0;
  for (final MapEntry(key: id, value: paidFrom) in data.paidFrom.entries) {
    if (paidFrom != accountId) continue;
    final category = data.accounts[id];
    if (category == null ||
        category.deleted ||
        category.archived ||
        category.currency != account.currency) {
      continue;
    }
    final type = typeOf(data, id);
    if (type != CategoryType.fund && type != CategoryType.goal) continue;
    // The Safety net is the money that covers a shortfall, not money saved
    // up to be spent (budget-app review, #760).
    if (isSafetyNet(category)) continue;
    final own = data.payScheduleById(data.plans[id]?.payScheduleId);
    final p = budgetPeriod(start, own);
    final budget = budgets.putIfAbsent((
      p.start,
      p.end,
    ), () => Budget.of(data, start: p.start, end: p.end, today: start));
    // Its scheduled rows come on their own dates, a late one today.
    var scheduled = 0;
    for (final t in data.txns) {
      // Not the payment an older version scheduled for a goal (#418).
      if (!t.scheduled ||
          (type == CategoryType.goal && t.planCategoryId == id)) {
        continue;
      }
      for (final e in t.entries) {
        if (e.accountId == id) scheduled += e.amount;
      }
    }
    final amount = (budget.lines[id]?.left ?? 0) - scheduled;
    if (amount <= 0) continue;
    total += amount;
    if (byCategory != null) byCategory[id] = amount;
  }
  return total == 0 ? const [] : [(date: start, amount: -total)];
}

/// Money put aside for later that an account's forecast counts as there
/// ([builtUpIn]): how much and in which categories, largest first; and in
/// [noAccount] a Safety net that has money and no Paid from, so nothing
/// says which of several bank accounts holds it.
typedef BuiltUp = ({
  int amount,
  List<String> names,
  Map<int, int> byCategory,
  ({int id, String name, int amount})? noAccount,
});

// A budget is slow to work out and the header asks on each build.
final _builtUpMemo =
    Expando<Map<(int, DateTime, DateTime, bool), (BuiltUp?,)>>();

/// Money built up for later that the line of [account] still counts at
/// [until] (#417): what the Safety net, the costs that come up, the savings
/// goals and the dated costs being saved for hold today, less what the
/// forecast already takes out of them by then, so no tugrik is both spent
/// on the line and said to be kept. The line counts this money as there,
/// which is true of the account and wrong about what can be spent. With the
/// second worst-case switch on ([funds]; the ledger's choice when null) the
/// money that switch spends today is left out. Null with none, and on a
/// card, whose line is what's owed.
///
/// Which account holds the money is the category's Paid from: the budget
/// doesn't follow it from one account to another, so a transfer changes
/// nothing here. Money for something a card or a wallet pays is still in
/// the bank account that fills them ([fundingAccount]), past what the
/// wallet has in it. What is still to be put aside by [until] isn't in it.
BuiltUp? builtUpIn(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  required DateTime until,
  bool? funds,
}) {
  if (account.isOwed) return null;
  final start = dateOnly(today), end = dateOnly(until);
  final withFunds = funds ?? ForecastWorst.funds(data);
  final memo = _builtUpMemo[data] ??= {};
  return (memo[(account.id, start, end, withFunds)] ??= (
    _builtUp(data, account, start: start, end: end, withFunds: withFunds),
  )).$1;
}

BuiltUp? _builtUp(
  LedgerData data,
  AccountInfo account, {
  required DateTime start,
  required DateTime end,
  required bool withFunds,
}) {
  Map<int, int> keptBy(int? payer) => _keptBy(
    data,
    payer,
    like: account,
    start: start,
    end: end,
    withFunds: withFunds,
  );
  // A wallet holds no more than what is in it: the rest of what its
  // categories have is still in the bank.
  (Map<int, int> here, Map<int, int> rest) wallet(int id) {
    var room = data.summaryFor(id).working;
    final here = <int, int>{}, rest = <int, int>{};
    for (final MapEntry(key: c, value: v) in keptBy(id).entries) {
      final fits = room <= 0 ? 0 : (v < room ? v : room);
      room -= fits;
      if (fits > 0) here[c] = fits;
      if (v > fits) rest[c] = v - fits;
    }
    return (here, rest);
  }

  final kept = <int, int>{};
  ({int id, String name, int amount})? noAccount;
  if (account.isCash) {
    kept.addAll(wallet(account.id).$1);
  } else {
    kept.addAll(keptBy(account.id));
    for (final a in data.openAccounts) {
      if (!fundedWith(a, account) || payerOf(data, a) != account.id) {
        continue;
      }
      if (a.isOwed) kept.addAll(keptBy(a.id));
      if (a.isCash) kept.addAll(wallet(a.id).$2);
    }
    if (fundingAccount(data, account) == account.id) {
      // A Safety net starts with no Paid from. With one bank account the
      // money can only be there; with more, only the person knows.
      final banks = data.openAccounts.where(
        (a) =>
            a.type == AccountType.asset && !a.isCash && fundedWith(a, account),
      );
      // Any other category with none is taken to be here, as its spending
      // is (code review, #405).
      final none = keptBy(null);
      final net = {
        for (final e in none.entries)
          if (isSafetyNet(data.accounts[e.key]!)) e.key: e.value,
      };
      for (final e in none.entries) {
        if (!net.containsKey(e.key)) kept[e.key] = e.value;
      }
      if (banks.length < 2) {
        kept.addAll(net);
      } else if (net.entries.firstOrNull case final n?) {
        noAccount = (
          id: n.key,
          name: data.accounts[n.key]!.name,
          amount: n.value,
        );
      }
    }
  }
  if (kept.isEmpty && noAccount == null) return null;
  final byAmount = kept.entries.toList()
    ..sort((a, b) {
      final o = b.value.compareTo(a.value);
      return o != 0
          ? o
          : data.accounts[a.key]!.name.compareTo(data.accounts[b.key]!.name);
    });
  return (
    amount: byAmount.fold(0, (a, e) => a + e.value),
    names: [for (final e in byAmount) data.accounts[e.key]!.name],
    byCategory: kept,
    noAccount: noAccount,
  );
}

/// What each category paid from [payer] keeps for later, as [builtUpIn]
/// counts it, by category; with [payer] null, the ones with no Paid from.
Map<int, int> _keptBy(
  LedgerData data,
  int? payer, {
  required AccountInfo like,
  required DateTime start,
  required DateTime end,
  required bool withFunds,
}) {
  // What the savings goals take out by then, on their dates.
  final goals = <int, int>{};
  if (payer != null) {
    for (final g in projectGoals(
      data,
      accountId: payer,
      today: start,
      until: end,
      funds: withFunds,
    )) {
      goals.update(g.category, (v) => v - g.amount, ifAbsent: () => -g.amount);
    }
  }
  final budgets = <(DateTime, DateTime), Budget>{};
  final kept = <int, int>{};
  for (final category in data.accounts.values) {
    final id = category.id;
    if (category.type != AccountType.expense ||
        category.deleted ||
        category.archived ||
        category.currency != like.currency ||
        payer == null && category.budgetId != like.budgetId ||
        data.paidFrom[id] != payer) {
      continue;
    }
    final net = isSafetyNet(category);
    final type = typeOf(data, id);
    if (type == CategoryType.dayToDay) continue;
    final own = data.payScheduleById(data.plans[id]?.payScheduleId);
    final p = budgetPeriod(start, own);
    final budget = budgets.putIfAbsent((
      p.start,
      p.end,
    ), () => Budget.of(data, start: p.start, end: p.end, today: start));
    final left = budget.lines[id]?.left ?? 0;
    if (left <= 0) continue;
    // Its rows still to come: all of them, and those the line takes out by
    // [end]. Money coming back isn't put aside yet, and a late refund isn't
    // on the line at all.
    var scheduled = 0, by = 0;
    for (final t in data.txns) {
      if (!t.scheduled ||
          (type == CategoryType.goal && t.planCategoryId == id)) {
        continue;
      }
      for (final e in t.entries) {
        if (e.accountId != id) continue;
        scheduled += e.amount;
        if (e.amount > 0 && !dateOnly(t.date).isAfter(end)) by += e.amount;
      }
    }
    // What the second switch spends today, as [projectFunds] counts it.
    final today =
        withFunds &&
            !net &&
            (type == CategoryType.fund || type == CategoryType.goal) &&
            left > scheduled
        ? left - scheduled
        : 0;
    final amount = left - today - by - (goals[id] ?? 0);
    if (amount > 0) kept[id] = amount;
  }
  return kept;
}

/// A savings goal's money as the forecast expects it spent (#418, the
/// owner's pick of sketch A, 2026-12-19: "all of it on the Ready by date"):
/// [date] is the goal's date, kept as it is when it has gone by, which the
/// forecast counts as today; [amount] is minus what is expected.
typedef GoalSpend = ({DateTime date, int amount, int category});

final _goalsMemo =
    Expando<Map<(int, DateTime, DateTime, bool), List<GoalSpend>>>();

// A budget per period is slow, and the sidebar asks for every account on
// each build: kept with the ledger it was worked out from.
final _goalBudgets = Expando<Map<(DateTime, DateTime, DateTime), Budget>>();

final _goalDatesMemo = Expando<Map<(int, DateTime, DateTime), _GoalDates>>();

/// A goal's dates as the forecast expects them, soonest first, before what
/// comes anyway is taken off: [items] hold what is expected of each, and
/// [goneBy] is the one among them the Budget row has moved on from (a
/// repeating goal's date gone by, the row now saving for the date after);
/// [held] is what its category holds today, never below 0.
typedef _GoalDates = ({
  List<({DateTime date, int amount})> items,
  ({DateTime date, int amount})? goneBy,
  int held,
});

/// Whether the forecast of [account] expects the Savings goal [id].
bool _forecastGoal(LedgerData data, int id, AccountInfo account) {
  final c = data.accounts[id];
  return c != null &&
      data.plans[id] != null &&
      !c.deleted &&
      !c.archived &&
      c.currency == account.currency &&
      typeOf(data, id) == CategoryType.goal;
}

/// What is expected of each date of the goal [id] from [start] through
/// [end], as [projectGoals] says.
_GoalDates _goalDates(
  LedgerData data,
  int id, {
  required DateTime start,
  required DateTime end,
}) {
  final memo = _goalDatesMemo[data] ??= {};
  return memo[(id, start, end)] ??= () {
    const _GoalDates none = (items: [], goneBy: null, held: 0);
    final budgets = _goalBudgets[data] ??= {};
    Budget budgetOf(BudgetSpan s) => budgets.putIfAbsent((
      s.start,
      s.end,
      start,
    ), () => Budget.of(data, start: s.start, end: s.end, today: start));
    // The period the Budget page shows today.
    final by = data.periodSchedule;
    final p = budgetPeriod(start, by);
    final plan = data.plans[id]!;
    final pay = data.payScheduleById(plan.payScheduleId);
    final line = budgetOf(p).lines[id];
    final pl = line?.plan;
    if (line == null || pl == null || pl.finished) return none;
    final held = line.left > 0 ? line.left : 0;
    // What was bought after [day]: its own rows, not those typed with a
    // later date, which come on their own dates.
    int boughtAfter(DateTime day) {
      var sum = 0;
      for (final t in data.txns) {
        if (t.scheduled || !dateOnly(t.date).isAfter(day)) continue;
        for (final e in t.entries) {
          if (e.accountId == id) sum += e.amount;
        }
      }
      return sum;
    }

    // What was bought for [date], which the row has moved on from: read
    // from the last period that saved for it (put toward it and no longer
    // in the category), with what was bought since. Null when no period
    // saved for it.
    int? boughtFor(DateTime date) {
      var q = p;
      for (var back = 0, looked = 0; back < 400 && looked < 4; back++) {
        q = previousBudgetPeriod(q, by);
        if (q.start.isAfter(date)) continue;
        looked++;
        final was = budgetOf(q).lines[id];
        if (was?.plan case final x?
            when x.due == date && !x.pastDate && !x.ended) {
          return x.toward - was!.left + boughtAfter(q.end);
        }
      }
      return null;
    }

    // The goal's own dates, as typed: those from the period today is in
    // through [end], and the last one in a period gone by. The Budget
    // row counts a date in the period of the payday before it, which
    // says which month saves for it, not whether the day has come (code
    // review): with pay on the 25th, a date on the 10th must not leave
    // the forecast on the 1st.
    final skip = Budget.skippedBills(data, plan);
    final here = <DateTime>[];
    DateTime? before;
    for (var n = 0; n < 5200 && here.length < 400; n++) {
      final d = Budget.dueAfter(plan, n, pay: pay);
      if (d.isAfter(end) || Budget.over(plan, d, pay: pay)) break;
      if (!skip.contains(d)) {
        if (d.isBefore(p.start)) {
          before = d;
        } else {
          here.add(d);
        }
      }
      if (!plan.repeats) break;
    }
    final items = <({DateTime date, int amount})>[];
    ({DateTime date, int amount})? goneBy;
    final first = here.firstOrNull;
    // "I'm done spending" was said of this date.
    final done = parseGoalMoved(data.prefs[ReadyKeys.goalMoved(id)])?.due;
    // The row is still saving for the first of them.
    final saving =
        first == null || (pl.due == first && !pl.pastDate && !pl.ended);
    if (saving) {
      // What the row keeps apart from a date in a period gone by.
      var leftover = 0;
      // What was bought past the whole of that date, while it is counted:
      // only that much was bought for the date after.
      int? spare;
      if (plan.repeats && !pl.ended) {
        leftover = pl.goalLeft > held ? held : pl.goalLeft;
        final bought = before == null || done == before
            ? null
            : boughtFor(before);
        if (bought != null) {
          // The whole of it less what was bought, whatever was put aside,
          // until it is all bought or "I'm done spending" is said (owner,
          // 2026-12-19, #819).
          spare = bought > plan.amount ? bought - plan.amount : 0;
          final rest = plan.amount - bought.clamp(0, plan.amount);
          if (rest > 0) {
            goneBy = (date: before!, amount: rest);
            items.add(goneBy);
          }
        } else if (leftover > 0) {
          // No period saved for that date: what the row says is left.
          items.add((date: pl.goalLeftOf ?? before ?? start, amount: leftover));
        }
      } else if (first == null && before != null) {
        if (plan.repeats) {
          // Its last date gone (Ends): what the category still holds,
          // which Move money on Budget takes out.
          if (held > 0) items.add((date: before, amount: held));
        } else {
          // Once: the whole of it less what was bought since the plan
          // began, until it is all bought or "It's done" is said (#819).
          final bought = pl.toward - line.left;
          final rest = plan.amount - bought.clamp(0, plan.amount);
          if (rest > 0) items.add((date: before, amount: rest));
        }
      }
      if (first != null) {
        // Put toward it and no longer in the category: bought for it.
        var bought = (pl.toward - (line.left - leftover)).clamp(0, plan.amount);
        if (spare != null && bought > spare) bought = spare;
        items.add((date: first, amount: plan.amount - bought));
      }
    } else if (done != first) {
      // The row has moved on to the date after: what was bought for this
      // one is read from the last period that saved for it, with what
      // was bought since. "I'm done spending" ends it.
      final bought =
          boughtFor(first) ??
          boughtAfter(DateTime(p.start.year, p.start.month, p.start.day - 1));
      final rest = plan.amount - bought.clamp(0, plan.amount);
      if (rest > 0 && plan.repeats) goneBy = (date: first, amount: rest);
      items.add((date: first, amount: rest));
    }
    // The later dates, whole.
    for (final d in here.skip(1)) {
      items.add((date: d, amount: plan.amount));
    }
    items.sort((a, b) => a.date.compareTo(b.date));
    return (items: items, goneBy: goneBy, held: held);
  }();
}

/// What the forecast still expects to be spent of a repeating Savings
/// goal's date gone by, after its Budget row has moved on to the date
/// after: the whole amount less what was bought for it (#819). The Budget
/// row offers "I'm done spending" for as long as this is something, also
/// once nothing of that date is left in the category. Null when nothing is
/// expected: all of it bought, "I'm done spending" said, or no account
/// whose forecast counts it.
({DateTime date, int amount})? goalStillExpected(
  LedgerData data,
  int categoryId, {
  required DateTime today,
}) {
  final account = data.accounts[data.paidFrom[categoryId]];
  if (account == null || !_forecastGoal(data, categoryId, account)) {
    return null;
  }
  final day = dateOnly(today);
  return _goalDates(data, categoryId, start: day, end: day).goneBy;
}

/// What each Savings goal paid from [accountId] is expected to take out of
/// it from [today] through [until] (#418). A goal is spent by the household
/// itself in several purchases, so it has no row to confirm: the forecast
/// expects the whole of it on its date, the day the spending starts, which
/// can show the money leaving early and never late.
///
/// - Before its date: the amount to have ready, less what was already
///   bought for it (what was put toward it and is no longer in the
///   category). The plan, not what was put aside so far: the later months
///   are asked to catch up, and a skipped month must not brighten the line.
/// - Its date gone by: the same figure, counted today, as a late bill is,
///   in the date's budget period and after it, until it is all bought or
///   the person says they are done: "I'm done spending" on the Budget row
///   of one that repeats, "It's done" on the Savings page for one that
///   happens once (owner, 2026-12-19, #819: the forecast never brightens on
///   its own). While it is counted, purchases count for it first, and the
///   date after stays whole.
/// - One whose repeats have ended: what its category still holds.
/// - One that repeats: each later date through [until], whole.
///
/// Rows typed in its category with a later date come on their own dates, so
/// they're taken off. With the second worst-case switch on ([funds]; the
/// ledger's choice when null), what the goal holds is spent today by
/// [projectFunds], so only the rest is expected here.
List<GoalSpend> projectGoals(
  LedgerData data, {
  required int accountId,
  required DateTime today,
  required DateTime until,
  bool? funds,
}) {
  final account = data.accounts[accountId];
  if (account == null) return const [];
  final start = dateOnly(today), end = dateOnly(until);
  final withFunds = funds ?? ForecastWorst.funds(data);
  final goals = [
    for (final MapEntry(key: id, value: paidFrom) in data.paidFrom.entries)
      if (paidFrom == accountId && _forecastGoal(data, id, account)) id,
  ];
  if (goals.isEmpty) return const [];
  final memo = _goalsMemo[data] ??= {};
  return memo[(accountId, start, end, withFunds)] ??= () {
    final out = <GoalSpend>[];
    for (final id in goals) {
      final (:items, :held, goneBy: _) = _goalDates(
        data,
        id,
        start: start,
        end: end,
      );
      if (items.isEmpty) continue;
      // Its own rows typed with a later date (never the payment an older
      // version scheduled for it).
      var scheduled = 0;
      for (final t in data.txns) {
        if (!t.scheduled || t.planCategoryId == id) continue;
        for (final e in t.entries) {
          if (e.accountId == id) scheduled += e.amount;
        }
      }
      // What comes anyway is taken off the soonest first: a row typed with
      // a later date, on its date, and with the switch on what the
      // category holds, today ([projectFunds] takes it less those rows).
      final typed = scheduled > 0 ? scheduled : 0;
      var cover = withFunds && held > typed ? held : typed;
      for (final x in items) {
        final take = cover < x.amount ? cover : x.amount;
        cover -= take;
        if (x.amount - take > 0) {
          out.add((date: x.date, amount: take - x.amount, category: id));
        }
      }
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }();
}

// The payment cap and the allowance for unpaid spending must use the
// same charges, including the later occurrences of bills on the card.
({List<({DateTime date, int amount})> days, List<RegisterRow> rows})
_fundedActivity(
  LedgerData data,
  AccountInfo a,
  DateTime start,
  DateTime end, {
  required bool? atOnce,
  required bool withFunds,
  required bool wholeLeft,
}) {
  final days = [
    ...projectSpending(
      data,
      accountId: a.id,
      today: start,
      until: end,
      atOnce: atOnce,
      wholeLeft: wholeLeft,
    ),
    // A Fund paid from the wallet or a card reaches the bank the same
    // way (code review, #760).
    if (withFunds) ...projectFunds(data, accountId: a.id, today: start),
    // A savings goal paid from the wallet or a card, on its date; one
    // gone by, today (#418).
    for (final g in projectGoals(
      data,
      accountId: a.id,
      today: start,
      until: end,
      funds: withFunds,
    ))
      (date: g.date.isBefore(start) ? start : g.date, amount: g.amount),
  ];
  // Only the next bill is scheduled. Include its later copies in the
  // bars (#405) and when calculating a card's recurring payments (#925).
  final waiting = withoutAsked(
    data,
    data.registerFor(a.id).scheduled,
    today: start,
  );
  final rows = withoutMaybeIn(data, a.id, waiting, today: start);
  final bills = !wholeLeft && _cardPlan(data, a) == null
      ? (a.isCash ? rows : const <RegisterRow>[])
      : [
          for (final r in rows)
            if (r.kind == RowKind.transfer ||
                r.amount < 0 ||
                r.date.isAfter(start))
              r,
          ...projectScheduled(
            waiting,
            until: end,
            payById: data.payScheduleById,
            planOf: (id) =>
                data.accounts[id]?.deleted ?? false ? null : data.plans[id],
            skipped: (plan) => Budget.skippedBills(data, plan),
            said: (id) => saidPayday(data.prefs, id),
            pays: data.paySchedules,
          ),
        ];

  return (days: days, rows: bills);
}

List<({DateTime date, int amount})> _charges(
  LedgerData data,
  AccountInfo a,
  DateTime start,
  DateTime end,
  List<({DateTime date, int amount})> days,
  List<RegisterRow> bills,
) {
  return [
    for (final x in days)
      if (x.amount < 0) (date: x.date, amount: -x.amount),
    if (isCard(data, a))
      for (final r in bills)
        if (r.amount < 0 &&
            (r.planCategoryId == null ||
                typeOf(data, r.planCategoryId!) != CategoryType.goal))
          (
            date: r.date.isBefore(start) ? start : dateOnly(r.date),
            amount: -r.amount,
          ),
  ].where((x) => !x.date.isAfter(end)).toList();
}

/// What the account pay goes into ([accountId]) will pay out for the
/// others, day by day, from [today] through [until] (owner, 2026-10-28):
/// cash taken out to fill a wallet the budget's spending would take below
/// zero, and the part of a card's spending no scheduled payment into the
/// card covers (the rest is counted through that payment, on its date).
/// Only accounts in its currency, and only for the one account pay goes
/// into there (else its first bank account). [owedToday], when given, gets
/// what each card owes already that no scheduled payment covers.
///
/// With [wholeLeft] (the Ledger's bars), a card's money comes out of the
/// account that pays it ([payerOf]), and so does a loan's next payment when
/// it is paid by hand (#860).
List<({DateTime date, int amount})> projectFunding(
  LedgerData data, {
  required int accountId,
  required DateTime today,
  required DateTime until,
  bool? atOnce,
  bool? funds,
  Map<int, int>? byAccount,
  Map<int, int>? owedToday,
  bool wholeLeft = false,
  SpendDay? each,
}) {
  final withFunds = funds ?? ForecastWorst.funds(data);
  final here = data.accounts[accountId];
  if (here == null || !here.isBalanceSheet || here.isOwed || here.isCash) {
    return const [];
  }
  final funding = fundingAccount(data, here) == accountId;
  if (!funding && !wholeLeft) return const [];
  final start = dateOnly(today), end = dateOnly(until);
  final byDay = <DateTime, int>{};
  for (final a in data.openAccounts) {
    if (a.id == accountId || !fundedWith(a, here)) continue;
    if (wholeLeft && payerOf(data, a) != accountId) continue;
    final (:days, :rows) = _fundedActivity(
      data,
      a,
      start,
      end,
      atOnce: atOnce,
      withFunds: withFunds,
      wholeLeft: wholeLeft,
    );
    if (!a.isOwed && days.isEmpty && rows.isEmpty) continue;
    if (a.isCash) {
      // The wallet as it goes, with what's scheduled in it: what would take
      // it below zero is taken out of the bank that day.
      final events = <DateTime, int>{};
      for (final r in rows) {
        // Not the payment an older version scheduled for a goal.
        if (r.planCategoryId case final id?
            when typeOf(data, id) == CategoryType.goal) {
          continue;
        }
        final d = r.date.isBefore(start) ? start : dateOnly(r.date);
        if (!d.isAfter(end)) events[d] = (events[d] ?? 0) + r.amount;
      }
      for (final x in days) {
        events[x.date] = (events[x.date] ?? 0) + x.amount;
      }
      var bal = data.summaryFor(a.id).working;
      for (final d in events.keys.toList()..sort()) {
        bal += events[d]!;
        if (bal < 0) {
          byDay[d] = (byDay[d] ?? 0) + bal;
          if (byAccount != null) byAccount[a.id] = (byAccount[a.id] ?? 0) - bal;
          each?.call(a.id, d, -bal);
          bal = 0;
        }
      }
    } else if (a.isOwed) {
      // What goes on the card, and what is charged to it on a date.
      final charged = _charges(data, a, start, end, days, rows);
      final left = _notPaidByBills(data, a, charged, start: start, until: end);
      if (left.today > 0) owedToday?[a.id] = left.today;
      for (final x in left.charged) {
        byDay[x.date] = (byDay[x.date] ?? 0) - x.amount;
        if (byAccount != null) {
          byAccount[a.id] = (byAccount[a.id] ?? 0) + x.amount;
        }
        each?.call(a.id, x.date, x.amount);
      }
      if (!wholeLeft) continue;
      for (final x in loanPayments(data, a, start: start, until: end)) {
        byDay[x.date] = (byDay[x.date] ?? 0) - x.amount;
        if (byAccount != null) {
          byAccount[a.id] = (byAccount[a.id] ?? 0) + x.amount;
        }
        each?.call(a.id, x.date, x.amount);
      }
    }
  }
  return [
    for (final d in byDay.keys.toList()..sort()) (date: d, amount: byDay[d]!),
  ];
}

/// The account money for cash and cards comes from, in the budget and
/// currency of [like]: the one pay goes into, else the first bank account.
int? fundingAccount(LedgerData data, AccountInfo like) {
  final banks = [
    for (final a in data.openAccountsInEveryBudget)
      if (a.type == AccountType.asset && !a.isCash && fundedWith(a, like)) a.id,
  ];
  for (final p in data.paySchedules) {
    if (banks.contains(p.accountId)) return p.accountId;
  }
  return banks.firstOrNull;
}

/// Whether [a]'s money can pay for [b]'s: in its budget, in its currency.
bool fundedWith(AccountInfo a, AccountInfo b) =>
    a.currency == b.currency && a.budgetId == b.budgetId;

final _payerMemo = Expando<Map<int, int?>>();

/// The bank account that pays [account], a wallet, card or loan: the Paid
/// from of the category its payments come out of, else the one the next
/// scheduled payment into it comes from, else the last one made (#860: a
/// card paid from a second bank isn't paid out of the one pay goes into).
/// A wallet is filled from the [fundingAccount], and so is paid whatever
/// nothing says the payer of. Null for a bank account.
int? payerOf(LedgerData data, AccountInfo account) {
  if (!account.isOwed && !account.isCash) return null;
  return (_payerMemo[data] ??= {})[account.id] ??= () {
    if (account.isOwed) {
      bool pays(int? id) {
        final a = data.accounts[id];
        return a != null &&
            a.type == AccountType.asset &&
            !a.isCash &&
            !a.archived &&
            !a.deleted &&
            fundedWith(a, account);
      }

      final category = data.accounts[Budget.loanCategory(data, account.id)];
      if (category != null && !category.deleted) {
        final from = data.paidFrom[category.id];
        if (pays(from)) return from;
      }
      TxnData? next, last;
      int? nextFrom, lastFrom;
      for (final t in data.txns) {
        if (!t.entries.any((e) => e.accountId == account.id && e.amount > 0)) {
          continue;
        }
        final from = t.entries
            .where((e) => e.amount < 0 && pays(e.accountId))
            .firstOrNull
            ?.accountId;
        if (from == null) continue;
        if (t.scheduled) {
          if (next == null || t.date.isBefore(next.date)) {
            next = t;
            nextFrom = from;
          }
        } else if (last == null || !t.date.isBefore(last.date)) {
          last = t;
          lastFrom = from;
        }
      }
      if (nextFrom ?? lastFrom case final from?) return from;
    }
    return fundingAccount(data, account);
  }();
}

final _cardMemo = Expando<Map<int, bool>>();

/// A credit card, whose whole balance falls due, not a loan, whose payments
/// do (#905). Both are added as "Credit card or loan", and nothing stored
/// says which, so it goes by how the debt is used: a loan is one that nothing
/// was bought on, or is going to be, and that has a payment known ([_repaid]).
/// With neither it is taken for a card, which errs low. What it is on
/// Savings, where the person said, comes first.
bool isCard(LedgerData data, AccountInfo a) {
  if (!a.isOwed) return false;
  return (_cardMemo[data] ??= {})[a.id] ??= switch (a.role) {
    AccountRole.mortgage || AccountRole.studentLoan => false,
    AccountRole.paidMonthly => true,
    _ => _boughtOn(data, a) || !_repaid(data, a),
  };
}

/// Whether anything was bought on [debt], or is planned to be. A row under
/// the category its own payments come out of is no purchase.
bool _boughtOn(LedgerData data, AccountInfo debt) {
  for (final e in data.paidFrom.entries) {
    if (e.value == debt.id && !(data.accounts[e.key]?.deleted ?? true)) {
      return true;
    }
  }
  final own = Budget.loanCategory(data, debt.id);
  return data.txns.any(
    (t) =>
        t.entries.any((e) => e.accountId == debt.id && e.amount < 0) &&
        t.entries.any(
          (e) =>
              e.amount > 0 &&
              e.accountId != own &&
              data.accounts[e.accountId]?.type == AccountType.expense,
        ),
  );
}

/// Whether payments on [debt] are known: planned, typed on its line on
/// Savings, scheduled to repeat, or made in two months. One made or scheduled
/// by itself says nothing of how the rest is paid: it can be a card's, whose
/// purchases weren't entered.
bool _repaid(LedgerData data, AccountInfo debt) {
  final typed = int.tryParse(data.prefs[ReadyKeys.pay(debt.id)] ?? '') ?? 0;
  if (typed > 0) return true;
  final category = data.accounts[Budget.loanCategory(data, debt.id)];
  final own = category == null || category.deleted ? null : category.id;
  if (own != null && !category!.archived && data.plans[own] != null) {
    return true;
  }
  final months = <DateTime>{};
  for (final t in data.txns) {
    if (t.scheduled && t.planCategoryId == null) continue;
    final into =
        t.entries.any((e) => e.accountId == debt.id && e.amount > 0) &&
        t.entries.any(
          (e) =>
              e.amount < 0 &&
              (data.accounts[e.accountId]?.isBalanceSheet ?? false),
        );
    if (into && t.scheduled) return true;
    if (into ||
        !t.scheduled &&
            t.entries.any((e) => e.accountId == own && e.amount > 0)) {
      months.add(DateTime(t.date.year, t.date.month));
    }
  }
  return months.length > 1;
}

/// The payments scheduled into [card], a card or loan, with the later copies
/// of its bill through [until]; one gone by counts as [start]'s.
List<({DateTime date, int amount})> paymentsInto(
  LedgerData data,
  AccountInfo card, {
  required DateTime start,
  required DateTime until,
}) {
  if (_cardPlan(data, card) != null) {
    return [
      for (final r in _cardCredits(data, card, start, until))
        (
          date: r.date.isBefore(start) ? start : dateOnly(r.date),
          amount: r.amount,
        ),
    ];
  }
  final into = {
    for (final t in data.txns)
      if (t.scheduled &&
          t.entries.any((e) => e.accountId == card.id && e.amount > 0))
        t.id,
  };
  final payments = <({DateTime date, int amount})>[];
  for (final from in data.openAccountsInEveryBudget) {
    if (from.id == card.id) continue;
    final rows = [
      for (final r in data.registerFor(from.id).scheduled)
        if (r.amount < 0 && into.contains(r.txnId)) r,
    ];
    for (final r in [
      ...rows,
      ...projectScheduled(
        rows,
        until: until,
        payById: data.payScheduleById,
        planOf: (id) =>
            data.accounts[id]?.deleted ?? false ? null : data.plans[id],
        skipped: (plan) => Budget.skippedBills(data, plan),
      ),
    ]) {
      payments.add((
        date: r.date.isBefore(start) ? start : dateOnly(r.date),
        amount: -r.amount,
      ));
    }
  }
  return payments;
}

int? _cardPlan(LedgerData data, AccountInfo account) =>
    isCard(data, account) ? Budget.loanCategory(data, account.id) : null;

bool _plannedPayment(RegisterRow r, int? category) =>
    category != null &&
    r.kind == RowKind.transfer &&
    r.planCategoryId == category &&
    !r.betweenBudgets &&
    r.otherCurrency == null;

// Use the card's own entries. A bank split can include other spending,
// and a merchant refund reduces the debt without going through the bank.
// Mirror repeats from each payer, preserving the card row's identity.
List<RegisterRow> _cardCredits(
  LedgerData data,
  AccountInfo card,
  DateTime start,
  DateTime end,
) {
  final category = _cardPlan(data, card);
  final credits = [
    for (final r in withoutAsked(
      data,
      data.registerFor(card.id).scheduled,
      today: start,
    ))
      if (r.amount > 0) r,
  ];
  final plans = {
    for (final r in credits)
      if (_plannedPayment(r, category)) r.txnId: r,
  };
  return [
    ...credits,
    for (final bank in plans.values.map((r) => r.otherAccountId).toSet())
      if (bank != null)
        for (final r in projectScheduled(
          data.registerFor(bank).scheduled,
          until: end,
          payById: data.payScheduleById,
          planOf: (id) =>
              id == category && !(data.accounts[id]?.deleted ?? true)
              ? data.plans[id]
              : null,
          skipped: (plan) => Budget.skippedBills(data, plan),
        ))
          if (plans[r.txnId] case final credit?)
            credit.copyWith(date: r.date, projected: true),
  ];
}

// A card's planned payment is an upper bound, not a new expense (#925).
// Walk all paying banks together. A manual transfer stays as entered and
// takes priority over the plan on the same day. As in _notPaidByBills,
// today's charges can only be paid by a later day's payment.
Map<(int, DateTime), int> _cardLimits(
  LedgerData data,
  AccountInfo card,
  DateTime start,
  DateTime end, {
  required bool atOnce,
  required bool withFunds,
  required bool wholeLeft,
}) {
  final category = Budget.loanCategory(data, card.id);
  final (:days, :rows) = _fundedActivity(
    data,
    card,
    start,
    end,
    atOnce: atOnce,
    withFunds: withFunds,
    wholeLeft: wholeLeft,
  );
  final charges = _charges(data, card, start, end, days, rows)
    ..sort((a, b) => a.date.compareTo(b.date));
  bool planned(RegisterRow r) => _plannedPayment(r, category);
  DateTime day(RegisterRow r) =>
      r.date.isBefore(start) ? start : dateOnly(r.date);
  final payments = _cardCredits(data, card, start, end)
    ..sort((a, b) {
      final byDay = day(a).compareTo(day(b));
      if (byDay != 0) return byDay;
      if (planned(a) != planned(b)) return planned(a) ? 1 : -1;
      return a.txnId.compareTo(b.txnId);
    });
  final limits = <(int, DateTime), int>{};
  var owed = -data.summaryFor(card.id).working, next = 0;
  for (final r in payments) {
    final date = day(r);
    if (date.isAfter(end)) break;
    while (next < charges.length && charges[next].date.isBefore(date)) {
      owed += charges[next++].amount;
    }
    var amount = r.amount;
    if (planned(r)) {
      amount = owed.clamp(0, amount);
      limits[(r.txnId, dateOnly(r.date))] = amount;
    }
    owed -= amount;
  }
  return limits;
}

/// The part of what is owed on [card] today, and of what is still to be
/// [charged] to it, that no payment scheduled into it covers. A payment
/// pays for what was on the card before its date, whatever its size: a small
/// one leaves the rest to come out of the bank all the same. The latest
/// charges are matched with the latest payments first, so as much as can be
/// is covered.
({int today, List<({DateTime date, int amount})> charged}) _notPaidByBills(
  LedgerData data,
  AccountInfo card,
  List<({DateTime date, int amount})> charged, {
  required DateTime start,
  required DateTime until,
}) {
  // Past [until] too: what is charged in the last weeks is paid after it.
  final last = DateTime(until.year, until.month, until.day + 62);
  final payments = paymentsInto(data, card, start: start, until: last)
    ..sort((a, b) => b.date.compareTo(a.date));
  final byDate = [...charged]..sort((a, b) => b.date.compareTo(a.date));
  final owed = -data.summaryFor(card.id).working;
  // A card paid ahead has that much more to go on it.
  var pool = owed < 0 ? -owed : 0, next = 0;
  int cover(int amount, {DateTime? after}) {
    while (next < payments.length &&
        (after == null || payments[next].date.isAfter(after))) {
      pool += payments[next++].amount;
    }
    final covered = amount < pool ? amount : pool;
    pool -= covered;
    return amount - covered;
  }

  final left = [
    for (final x in byDate)
      if (cover(x.amount, after: x.date) case final rest when rest > 0)
        (date: x.date, amount: rest),
  ];
  return (
    today: owed > 0 && isCard(data, card) ? cover(owed) : 0,
    charged: left.reversed.toList(),
  );
}

/// Answers "will this account make it through the next pay period?" from
/// scheduled transactions and the pay plan. Deterministic and local: no
/// history, no guessing.
///
/// With the payday after the next one known ([nextPayday]), it runs through
/// the whole period that the next paycheck starts: the paycheck is a step,
/// and the forecast ends as the one after lands (owner, 2026-09-30: payday
/// tomorrow used to show one day). Without it, it ends at the next payday.
///
/// On a credit account ([owed]) it answers "what will I owe?" instead:
/// balances are what's owed, positive, and owing is never a shortfall.
class Forecast {
  const Forecast({
    required this.start,
    required this.startBalance,
    required this.end,
    required this.steps,
    required this.payday,
    required this.low,
    required this.lowDate,
    this.fixedEnd = false,
    required this.firstShort,
    this.firstShortBalance = 0,
    this.expectedBills = 0,
    this.spendingTotal = 0,
    this.fundsTotal = 0,
    this.fundsRows = const [],
    this.goalsTotal = 0,
    this.goalRows = const [],
    this.spendingAtOnce = false,
    this.takeOut = 0,
    this.takeOutBy,
    required this.billTotal,
    required this.billCount,
    required this.inTotal,
    this.moveOut = 0,
    this.moveOutCount = 0,
    this.moveIn = 0,
    this.moveInCount = 0,
    this.late = const [],
    this.heldBack = const [],
    this.owed = false,
    this.nextPayday,
    this.nextPayAmount,
    this.endPay,
    this.owedAccounts = const {},
    this.mineAtStart,
  });

  /// On a zoomed forecast (#805), what was still left on its first day of
  /// the money in the account today ([mineLeft]); null on the whole one,
  /// where it is [startBalance].
  final int? mineAtStart;

  /// What's left, after each of [steps], of the money in the account today
  /// (#803, the owner's sketch C): everything going out (bills, the
  /// budget's spending, money moved to another account) is taken from it,
  /// and nothing coming in adds to it, not pay, a refund or money moved in
  /// from another account. The one exception is a day's own money in: what
  /// goes out on a payday comes from that day's pay first, so a bill or a
  /// move to savings on payday doesn't spend today's money (budget app
  /// review). The rest of each step's balance came in after today. Empty
  /// on an account that is owed, and on one with nothing in it today.
  List<int> mineLeft() {
    final first = mineAtStart ?? startBalance;
    if (owed || first <= 0) return const [];
    // Each day's money in, which that day's money out takes from first.
    final cover = <DateTime, int>{};
    var prev = startBalance;
    for (final s in steps) {
      final delta = s.balance - prev;
      prev = s.balance;
      if (delta > 0) cover[s.date] = (cover[s.date] ?? 0) + delta;
    }
    var left = first;
    prev = startBalance;
    return [
      for (final s in steps)
        () {
          final delta = s.balance - prev;
          prev = s.balance;
          if (delta < 0) {
            final day = cover[s.date] ?? 0;
            final fromDay = day < -delta ? day : -delta;
            cover[s.date] = day - fromDay;
            left = (left + delta + fromDay).clamp(0, left);
          }
          return left;
        }(),
    ];
  }

  /// The step at which the money in the account today is all spent, if
  /// that comes before [end] (#803): the first [mineLeft] reaches nothing.
  /// Several rows can share its day, so the chart needs the step, not the
  /// date.
  int? get mineSpentAt {
    final left = mineLeft();
    final i = left.indexOf(0);
    return i < 0 ? null : i;
  }

  /// The day of [mineSpentAt].
  DateTime? get mineSpentBy =>
      mineSpentAt == null ? null : steps[mineSpentAt!].date;

  /// The accounts that are owed (cards, loans), as [buildForecast] was
  /// given them: a transfer into one is paying it off, money gone, not
  /// money moved. Kept so [zoomed] sorts its steps the same way.
  final Set<String> owedAccounts;

  final DateTime start;

  /// On a credit account, what's owed today.
  final int startBalance;

  /// The payday after [payday] when it's known, else [payday]'s date, else
  /// the fallback horizon.
  final DateTime end;

  /// Balance after each scheduled bill or money coming in, in date order,
  /// with the row that caused it. With [nextPayday], the next paycheck is a
  /// step too; without it, payday ends the forecast and isn't one.
  final List<ForecastStep> steps;

  /// The next paycheck.
  final RegisterRow? payday;

  /// The payday after [payday], from its pay plan: where the forecast ends.
  final DateTime? nextPayday;

  /// The forecast runs to a date from the span buttons, not to a payday:
  /// the end is just where it stops looking. It does not say whether that
  /// date is a length or a day the person picked — [heldBack] is what
  /// answers how the last day was treated (#410).
  final bool fixedEnd;

  /// What the plan expects on [nextPayday] (not counted: it ends the
  /// forecast).
  final int? nextPayAmount;

  /// The paycheck on [nextPayday], counted as a step (Two paychecks); null
  /// where the forecast stops short of it.
  final RegisterRow? endPay;

  /// Runs through the pay period [payday] starts, not just up to it.
  bool get throughPeriod => payday != null && nextPayday != null;

  /// The next paycheck is one of the steps: through the pay period it
  /// always is; with a fixed end, when it comes before that end.
  bool get paydayCounted =>
      payday != null && steps.any((s) => identical(s.row, payday));

  final int low;
  final DateTime lowDate;

  /// First day the balance is below zero, if it is before [end]. Today when
  /// the account is already under. Never set on a credit account.
  final DateTime? firstShort;

  /// The balance that day: what it would take to stay above zero there
  /// (the first dip, not the lowest point).
  final int firstShortBalance;

  /// How many of the bills are expected (projected), not scheduled rows.
  final int expectedBills;

  /// What the budget expects spent before [end], day by day
  /// ([projectSpending]); not in [billTotal]. Its steps are [ForecastStep]
  /// with `spending` set.
  final int spendingTotal;

  /// What's in the Funds and Goals paid from the account, spent today: only
  /// with the second worst-case switch on (#760, [projectFunds]). Its steps
  /// are [ForecastStep] with `spending` set, like [spendingTotal]'s, so the
  /// chart's band holds both; not in [spendingTotal].
  final int fundsTotal;

  /// The rows that stand in for [fundsTotal] among the steps.
  final List<RegisterRow> fundsRows;

  /// [s] is what the Funds hold, not a day of the budget's spending.
  bool isFunds(ForecastStep s) => fundsRows.any((r) => identical(r, s.row));

  /// What the Savings goals paid from the account are expected to take
  /// out before [end] (#418, [projectGoals]): each whole on its date, or
  /// today once that has gone by. Not in [billTotal]: a goal is spent in
  /// several purchases and has no row to confirm.
  final int goalsTotal;

  /// The rows that stand in for [goalsTotal] among the steps: no
  /// transaction is behind one, so there is nothing to open.
  final List<RegisterRow> goalRows;

  /// [row] is a savings goal's money expected to be spent, not a row of
  /// the ledger.
  bool isGoal(RegisterRow row) => goalRows.any((r) => identical(r, row));

  /// The first worst-case switch is on (#760): the budget's spending comes
  /// out on the first day of each period, so the chart draws it as a drop,
  /// not a slope.
  final bool spendingAtOnce;

  /// Everything the band between the line and the dashed one holds.
  int get bandTotal => spendingTotal + fundsTotal;

  /// Cash: how much has to be taken out to keep it from going below zero
  /// before [end], and the first day it's needed (owner, 2026-10-28: the
  /// wallet is filled from the bank, so that isn't a shortfall). 0 and null
  /// otherwise; a cash forecast is never [isShort] for it.
  final int takeOut;
  final DateTime? takeOutBy;

  /// Money going out before [end], and how many rows. Transfers between the
  /// person's own accounts are not in it: they are [moveOut] and [moveIn].
  final int billTotal;
  final int billCount;

  /// Money moved to and from the person's own other accounts before [end],
  /// and how many rows each way (owner, 2026-11-09: "Money In / Money Out /
  /// Transfer"). Neither owed to anyone nor earned, so counted apart from
  /// both: a standing amount into savings is not a bill, and taking it back
  /// out again is not a paycheck.
  final int moveOut;
  final int moveOutCount;
  final int moveIn;
  final int moveInCount;

  /// Money coming in before [end] other than the next paycheck: transfers
  /// from another account, refunds. Late money in isn't in it (see [late]).
  final int inTotal;

  /// Money in due today or earlier and not confirmed (a late salary, a
  /// refund that hasn't come): left out until it arrives, so a forecast never
  /// leans on money that may be late again. Bills past their date still
  /// count, as due today, and so do transfers between the user's own
  /// accounts, which count on both sides.
  final List<RegisterRow> late;

  /// Money in dated the forecast's last day and left out of it: the
  /// paycheck a pay period stops at, and on a day picked with Custom…
  /// everything money in that falls there — a projected paycheck, income
  /// typed by hand, a refund (owner, 2026-11-09, #410). It may land after
  /// the day's bills go out, so the balance is worked out without it; the
  /// card still names each one past the end, in the order the walk would
  /// have taken them, so the money is seen coming. Transfers are not in it:
  /// the household's own money moving counts on both sides.
  final List<RegisterRow> heldBack;

  final bool owed;

  bool get isShort => firstShort != null;

  /// Below zero before any scheduled bill lands.
  bool get shortNow => !owed && startBalance < 0;

  /// The steps that are rows (bills, money in), not a day's spending.
  List<ForecastStep> get rowSteps => [
    for (final s in steps)
      if (!s.spending) s,
  ];

  /// The balance once every step has happened.
  int get endBalance => steps.isEmpty ? startBalance : steps.last.balance;

  /// The days [from] through [to] of this forecast, as the chart draws them
  /// when the person drags across it to look closer (#805): it starts at
  /// the balance [from] begins with and keeps only the steps between, so
  /// its lowest point, its first shortfall, its last figure and the totals
  /// the key names are those of the days in view, counted as
  /// [buildForecast] counts them. What a wallet needs taken out and the
  /// rows late are the whole forecast's; rows held back past the end belong
  /// to it only when [to] is the end.
  Forecast zoomed(DateTime from, DateTime to) {
    if (from.isBefore(start)) from = start;
    if (to.isAfter(end)) to = end;
    var opening = startBalance;
    final mine = mineLeft();
    int? mineOpening = mine.isEmpty ? null : (mineAtStart ?? startBalance);
    final kept = <ForecastStep>[];
    for (var i = 0; i < steps.length; i++) {
      final s = steps[i];
      if (s.date.isBefore(from)) {
        opening = s.balance;
        if (mine.isNotEmpty) mineOpening = mine[i];
      } else if (!s.date.isAfter(to)) {
        kept.add(s);
      }
    }
    var low = opening, lowDate = from;
    // Only a forecast that is short somewhere can be short in part of it;
    // that also leaves out cash, which is filled from the bank. Today at
    // exactly nothing isn't short until something takes it lower, as
    // [buildForecast] has it; a later day at nothing is.
    DateTime? firstShort =
        isShort && (from == start ? opening < 0 : opening <= 0) ? from : null;
    var firstShortBalance = firstShort == null ? 0 : opening;
    var billTotal = 0, billCount = 0, inTotal = 0, expectedBills = 0;
    var spendingTotal = 0, fundsTotal = 0, goalsTotal = 0;
    var moveOut = 0, moveOutCount = 0, moveIn = 0, moveInCount = 0;
    for (final s in kept) {
      if (!owed && s.balance < low) {
        low = s.balance;
        lowDate = s.date;
      }
      if (isShort && s.balance <= 0 && firstShort == null) {
        firstShort = s.date;
        firstShortBalance = s.balance;
      }
      // The same sorting as [buildForecast]'s walk.
      final r = s.row;
      final move =
          r.kind == RowKind.transfer &&
          !owed &&
          !owedAccounts.contains(r.payee);
      if (isFunds(s)) {
        fundsTotal -= r.amount;
      } else if (s.spending) {
        spendingTotal -= r.amount;
      } else if (isGoal(r)) {
        goalsTotal -= r.amount;
      } else if (move && r.amount < 0) {
        moveOut -= r.amount;
        moveOutCount++;
      } else if (move) {
        moveIn += r.amount;
        moveInCount++;
      } else if (r.amount < 0) {
        billTotal -= r.amount;
        billCount++;
        if (r.projected) expectedBills++;
      } else if (!identical(r, payday) && !identical(r, endPay)) {
        inTotal += r.amount;
      }
    }
    return Forecast(
      start: from,
      startBalance: opening,
      end: to,
      steps: kept,
      payday: payday,
      low: low,
      lowDate: lowDate,
      fixedEnd: fixedEnd,
      firstShort: firstShort,
      firstShortBalance: firstShortBalance,
      expectedBills: expectedBills,
      spendingTotal: spendingTotal,
      fundsTotal: fundsTotal,
      fundsRows: fundsRows,
      goalsTotal: goalsTotal,
      goalRows: goalRows,
      spendingAtOnce: spendingAtOnce,
      takeOut: takeOut,
      takeOutBy: takeOutBy,
      billTotal: billTotal,
      billCount: billCount,
      inTotal: inTotal,
      moveOut: moveOut,
      moveOutCount: moveOutCount,
      moveIn: moveIn,
      moveInCount: moveInCount,
      late: late,
      owedAccounts: owedAccounts,
      heldBack: to == end ? heldBack : const [],
      owed: owed,
      nextPayday: nextPayday,
      nextPayAmount: nextPayAmount,
      endPay: endPay,
      // Nothing left of today's money is no money of today's to show; a
      // zoomed line that starts at or under nothing has none either.
      mineAtStart: mineOpening == null || opening <= 0 ? 0 : mineOpening,
    );
  }

  /// What the band between the line and the dashed one already holds on
  /// the morning of [day]: the budget's spending before it. A zoomed chart
  /// starts its dashed line this far from the solid one, so the band keeps
  /// the width it had at that day instead of starting again from nothing.
  int bandBefore(DateTime day) {
    var band = 0, prev = startBalance;
    for (final s in steps) {
      if (!s.date.isBefore(day)) break;
      if (s.spending) band += s.balance - prev;
      prev = s.balance;
    }
    return band;
  }
}

/// [spending]: a day of what the budget expects spent ([projectSpending]),
/// not a row: its [row] stands in, with only the date and amount.
typedef ForecastStep = ({
  DateTime date,
  int balance,
  String label,
  RegisterRow row,
  bool spending,
});

/// A day's spending from the budget as a row the walk can sort.
RegisterRow _spendingRow(DateTime date, int amount) => RegisterRow(
  txnId: 0,
  entryId: 0,
  date: date,
  payee: '',
  memo: '',
  amount: amount,
  cleared: Cleared.uncleared,
  scheduled: true,
  kind: RowKind.simple,
  categoryLabel: '',
  categoryId: null,
  splitLines: const [],
  projected: true,
);

/// A savings goal's expected spending ([projectGoals]) as a row the walk
/// can sort and the list can name: the goal's name, no transaction.
RegisterRow goalRow(GoalSpend g, String name) => RegisterRow(
  txnId: 0,
  entryId: 0,
  date: g.date,
  payee: name,
  memo: '',
  amount: g.amount,
  cleared: Cleared.uncleared,
  scheduled: true,
  kind: RowKind.simple,
  categoryLabel: name,
  categoryId: g.category,
  splitLines: const [],
  projected: true,
);

const _fallbackHorizon = Duration(days: 30);
const _paydayLookahead = Duration(days: 45);

Forecast buildForecast({
  required int working,
  required DateTime today,
  required List<RegisterRow> scheduled,
  bool owed = false,
  ({DateTime date, int amount})? Function(RegisterRow payday)? paydayAfter,
  bool payIsSetUp = false,
  DateTime? until,

  /// [until] is a day the person picked themselves (Custom…), not the end of
  /// a fixed length. A day gets picked because something has to be paid
  /// that day, so money due on it is treated the way a pay period treats
  /// its last day: not counted as arrived (owner, 2026-11-09, #410).
  bool untilChosen = false,

  /// A pay span: the paycheck the forecast ends at is counted, drawn
  /// arriving after that day's bills, so "Two paychecks" shows two (owner,
  /// 2026-12-15: "the buttons we have should tell the truth").
  bool endPayCounts = false,

  /// Next paycheck: the forecast stops at the next payday, not the one
  /// after it.
  bool nextPayOnly = false,
  List<RegisterRow> projected = const [],
  List<({DateTime date, int amount})> spending = const [],
  List<({DateTime date, int amount})> funds = const [],

  /// What the savings goals are expected to take out ([goalRows], #418):
  /// one dated before today counts today, as an overdue bill does.
  List<RegisterRow> goals = const [],
  bool spendingAtOnce = false,
  bool cash = false,
  Set<String> owedAccounts = const {},

  /// What the person asked to be warned under (#407); 0 for none.
}) {
  final start = dateOnly(today);
  // Overdue bills still have to be paid; treat them as due today.
  DateTime when(RegisterRow r) => r.date.isBefore(start) ? start : r.date;

  // Money in due today or earlier isn't counted until it's confirmed: a
  // salary on payday morning may still be late. A transfer is the user's
  // own doing and counts on both sides, as due today. (On a card, owing is
  // never a warning, so a late payment still counts.)
  final late = <RegisterRow>[], counted = <RegisterRow>[];
  for (final r in scheduled) {
    final waiting =
        !owed &&
        r.amount > 0 &&
        r.kind != RowKind.transfer &&
        !r.date.isAfter(start);
    (waiting ? late : counted).add(r);
  }

  // A card has no payday: it looks 30 days out. A late salary isn't payday:
  // the forecast runs on to the next one.
  // Pay that was set up is the payday. Income typed by hand ends the
  // forecast only when no pay is set up anywhere ([payIsSetUp], rule 30):
  // with pay set up it's money in like any other, so an allowance before
  // rent, or on the morning the paycheck is late, doesn't hide the bills
  // after it.
  final coming = owed
      ? const <RegisterRow>[]
      : counted
            .where(
              (r) =>
                  r.isIncome && !when(r).isAfter(start.add(_paydayLookahead)),
            )
            .toList();
  final payday =
      coming.where((r) => r.payScheduleId != null).firstOrNull ??
      (payIsSetUp ? null : coming.firstOrNull);
  // The payday after it, from its pay plan: only the next payday of a plan
  // is ever scheduled.
  var after = payday == null || nextPayOnly ? null : paydayAfter?.call(payday);
  if (payday != null && after != null && !after.date.isAfter(when(payday))) {
    after = null;
  }
  // To a chosen date, the paydays after the next come as projected rows,
  // not as the period's end.
  final nextPayday = until == null ? after?.date : null;
  final end =
      until ??
      nextPayday ??
      (payday != null ? when(payday) : start.add(_fallbackHorizon));
  // A day's spending counts through the last day, as a bill does.
  final spent = [
    for (final x in spending)
      if (!x.date.isBefore(start) && !x.date.isAfter(end))
        _spendingRow(x.date, x.amount),
  ];
  // The paycheck after the next one, where Two paychecks ends: only the
  // next payday is ever scheduled, so it stands in as a projected copy.
  final endPay = endPayCounts && nextPayday != null && after != null
      ? payday!.copyWith(
          date: after.date,
          amount: after.amount,
          projected: true,
        )
      : null;
  final fromFunds = [
    for (final x in funds)
      if (!x.date.isBefore(start) && !x.date.isAfter(end))
        _spendingRow(x.date, x.amount),
  ];
  final isSpending = Set<RegisterRow>.identity()
    ..addAll(spent)
    ..addAll(fromFunds);
  final isFunds = Set<RegisterRow>.identity()..addAll(fromFunds);
  final isGoals = Set<RegisterRow>.identity()..addAll(goals);
  final rows = [
    ...counted,
    ...goals,
    if (until != null) ...projected,
    ?endPay,
    ...fromFunds,
    ...spent,
  ];

  // Bills on the last day count; money in on it doesn't (like the paycheck
  // that ends it, it may land after them), except a transfer, the user's own
  // doing. The next paycheck counts only when the forecast runs past it.
  //
  // A day picked with Custom… is held back the same way (owner, 2026-11-09,
  // #410): the day is picked because something has to be paid that day, so a
  // salary or a refund due the same day can't be leaned on. A fixed length
  // (30 days, 90 days, a year) stops on whatever day it stops on, and nobody
  // reads that day as a deadline, so everything through it counts.
  //
  // Only an end that means something holds money back: a payday, or a day
  // the person picked. The fallback horizon when no payday is known is the
  // app's own 30 days, as much nobody's deadline as a length is. On a card
  // nothing is held back at all: owing is never a warning there, so a
  // payment arriving late only ever helps.
  final holdLastDay =
      !owed &&
      (untilChosen || (until == null && payday != null && !endPayCounts));
  bool counts(RegisterRow r) {
    if (when(r).isAfter(end)) return false;
    // A new period's money all at once on the day the forecast stops at
    // waits with that day's pay: it is spent after the pay lands.
    if (holdLastDay &&
        spendingAtOnce &&
        isSpending.contains(r) &&
        !isFunds.contains(r) &&
        !when(r).isBefore(end) &&
        when(r).isAfter(start)) {
      return false;
    }
    if (!holdLastDay) return true;
    // The paycheck a pay period ends at is a step only when the forecast
    // runs past it.
    if (until == null && identical(r, payday)) return nextPayday != null;
    final lastDayIn =
        r.amount > 0 && r.kind != RowKind.transfer && !when(r).isBefore(end);
    return !lastDayIn;
  }

  // In date order; on a payday its bills count before the paycheck (they may
  // go out first), which is the conservative order.
  // All at once (#760), a later period's money goes after that day's
  // income: it is the new period's, and the pay that starts it comes
  // first (budget-app review: before it, every payday read as short).
  int paidLast(RegisterRow r) => r.isIncome
      ? 1
      : spendingAtOnce && isSpending.contains(r) && when(r).isAfter(start)
      ? 2
      : 0;
  final inRange =
      [
        for (final (i, r) in rows.indexed)
          if (counts(r)) (i: i, r: r),
      ]..sort((a, b) {
        final d = when(a.r).compareTo(when(b.r));
        if (d != 0) return d;
        final o = paidLast(a.r).compareTo(paidLast(b.r));
        return o != 0 ? o : a.i.compareTo(b.i);
      });

  // The money in the forecast left out of its last day, in the order the
  // walk would have taken it: not only the paycheck a pay period stops at,
  // but a projected paycheck, income typed by hand, a refund. The card
  // names all of it past the end, so none of it just disappears from a
  // screen the household reads a figure off (#410).
  final heldBack = !holdLastDay
      ? const <RegisterRow>[]
      : ([
              for (final (i, r) in rows.indexed)
                if (!when(r).isAfter(end) &&
                    !counts(r) &&
                    !isSpending.contains(r))
                  (i: i, r: r),
            ]..sort((a, b) {
              final o = paidLast(a.r).compareTo(paidLast(b.r));
              return o != 0 ? o : a.i.compareTo(b.i);
            }))
            .map((x) => x.r)
            .toList();

  // On a card, balances are shown as what's owed.
  int shown(int v) => owed ? -v : v;
  var bal = working, billTotal = 0, billCount = 0, inTotal = 0;
  var expectedBills = 0, spendingTotal = 0, fundsTotal = 0, goalsTotal = 0;
  var moveOut = 0, moveOutCount = 0, moveIn = 0, moveInCount = 0;
  DateTime? takeOutBy;
  var firstShortBalance = !owed && working < 0 ? working : 0;
  var low = shown(working);
  var lowDate = start;
  DateTime? firstShort = !owed && working < 0 ? start : null;
  final steps = <ForecastStep>[];

  for (final (i: _, :r) in inRange) {
    bal += r.amount;
    final day = isSpending.contains(r);
    // Money moved between the household's own accounts is neither a bill
    // nor money earned (owner, 2026-11-09: "Money In / Money Out /
    // Transfer"). Counted with the bills, a standing ₮500,000 into savings
    // read as a fifth creditor; counted as money in, a drawdown back out of
    // it read as a small paycheck.
    //
    // Two transfers are not that. Paying a card off is money gone, settling
    // what the bank is owed, and a household looks for it among its bills
    // ([owedAccounts] names the accounts that are owed). And on a card's own
    // forecast every side is a transfer, so splitting there would empty the
    // charges and payments the card already says.
    final move =
        r.kind == RowKind.transfer && !owed && !owedAccounts.contains(r.payee);
    if (isFunds.contains(r)) {
      fundsTotal -= r.amount;
    } else if (day) {
      spendingTotal -= r.amount;
    } else if (isGoals.contains(r)) {
      goalsTotal -= r.amount;
    } else if (move && r.amount < 0) {
      moveOut -= r.amount;
      moveOutCount++;
    } else if (move) {
      moveIn += r.amount;
      moveInCount++;
    } else if (r.amount < 0) {
      billTotal -= r.amount;
      billCount++;
      if (r.projected) expectedBills++;
    } else if (!identical(r, payday) && !identical(r, endPay)) {
      inTotal += r.amount;
    }
    final label = r.kind == RowKind.transfer ? r.payee : r.categoryLabel;
    steps.add((
      date: when(r),
      balance: shown(bal),
      label: label,
      row: r,
      spending: day,
    ));
    if (!owed && bal < low) {
      low = bal;
      lowDate = when(r);
    }
    // Cash below zero is filled from the bank, not short.
    if (cash && bal < 0) takeOutBy ??= when(r);
    // To zero or below (owner, 2026-10-05): nothing left is already short.
    if (!owed && !cash && bal <= 0 && firstShort == null) {
      firstShort = when(r);
      firstShortBalance = bal;
    }
  }

  return Forecast(
    start: start,
    startBalance: shown(working),
    end: end,
    steps: steps,
    payday: payday,
    low: low,
    lowDate: lowDate,
    firstShort: firstShort,
    firstShortBalance: firstShortBalance,
    expectedBills: expectedBills,
    spendingTotal: spendingTotal,
    fundsTotal: fundsTotal,
    fundsRows: fromFunds,
    goalsTotal: goalsTotal,
    goalRows: goals,
    spendingAtOnce: spendingAtOnce,
    takeOut: cash && low < 0 ? -low : 0,
    takeOutBy: takeOutBy,
    billTotal: billTotal,
    billCount: billCount,
    inTotal: inTotal,
    moveOut: moveOut,
    moveOutCount: moveOutCount,
    moveIn: moveIn,
    moveInCount: moveInCount,
    late: late,
    heldBack: heldBack,
    owed: owed,
    nextPayday: nextPayday,
    endPay: endPay,
    nextPayAmount: until == null ? after?.amount : null,
    fixedEnd: until != null,
    owedAccounts: owedAccounts,
  );
}

/// How far the sidebar's "Runs out on …" looks: sixty days.
const forecastWarnSpan = ForecastSpan.days60;

/// The next payday after [row], a paycheck row of a pay schedule: its date
/// and amount, or null when the pay is stopped or ends.
({DateTime date, int amount})? paydayAfter(LedgerData data, RegisterRow row) {
  final plan = data.paySchedules
      .where((p) => p.id == row.payScheduleId)
      .firstOrNull;
  if (plan == null) return null;
  // From the payday it was planned as, by amount for split pay: one moved
  // a few days by hand mustn't make that same payday the next.
  final next = plan.comingAfter(paydayOf(data, plan, row));
  // A pay that ends has no next payday after its last.
  if (next == payNever) return null;
  // Typed by hand already: on its day, for its amount.
  for (final r in data.registerFor(row.accountId).scheduled) {
    if (r.payScheduleId == plan.id &&
        saidPayday(data.prefs, r.txnId) != null &&
        paydayOf(data, plan, r) == next) {
      return (date: r.date, amount: r.amount);
    }
  }
  return (date: next, amount: plan.amountOn(next));
}

/// What the budget expects spent from [account], and what it expects to
/// fund it, day by day through [until] (the next four months when null):
/// the forecast's spending (#179). Slow enough to keep once per ledger.
List<({DateTime date, int amount})> forecastSpending(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  DateTime? until,
  bool? atOnce,
  bool? funds,
  bool wholeLeft = false,
  Map<int, int>? owedToday,
  SpendDay? each,
}) {
  final to = until ?? today.add(const Duration(days: 120));
  return [
    ...projectSpending(
      data,
      accountId: account.id,
      today: today,
      until: to,
      atOnce: atOnce,
      wholeLeft: wholeLeft,
      each: each,
    ),
    ...projectFunding(
      data,
      accountId: account.id,
      today: today,
      until: to,
      atOnce: atOnce,
      funds: funds,
      wholeLeft: wholeLeft,
      owedToday: owedToday,
      each: each,
    ),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// What the forecast's band is made of from [today] through [until] (#760:
/// pointing at the band lists it): each day-to-day category paid from
/// [account], each wallet or card it fills, and with the second switch on
/// each Fund and Goal. Largest first, by name.
List<({String name, int amount})> forecastBand(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  required DateTime until,
}) {
  final categories = <int, int>{}, accounts = <int, int>{};
  projectSpending(
    data,
    accountId: account.id,
    today: today,
    until: until,
    byCategory: categories,
  );
  projectFunding(
    data,
    accountId: account.id,
    today: today,
    until: until,
    byAccount: accounts,
  );
  if (ForecastWorst.funds(data)) {
    projectFunds(
      data,
      accountId: account.id,
      today: today,
      byCategory: categories,
    );
  }
  return [
    for (final MapEntry(key: id, value: v) in {
      ...categories,
      ...accounts,
    }.entries)
      if (v > 0 && data.accounts[id] != null)
        (name: data.accounts[id]!.name, amount: v),
  ]..sort((a, b) {
    final o = b.amount.compareTo(a.amount);
    return o != 0 ? o : a.name.compareTo(b.name);
  });
}

typedef WorstToday = ({
  List<String> dayToDay,
  int dayToDayToday,
  bool byPay,
  List<String> funds,
  int fundsToday,
});

/// What the worst-case switches would take out of [account] today (#760),
/// for the words beside each: the day-to-day categories and what's left in
/// them, whether any of them runs by paycheck rather than by month, and
/// the Funds and Goals with what's in them. Names largest first.
WorstToday worstCaseToday(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
}) {
  final spent = <int, int>{}, kept = <int, int>{};
  projectSpending(
    data,
    accountId: account.id,
    today: today,
    until: today,
    atOnce: true,
    byCategory: spent,
  );
  projectFunds(data, accountId: account.id, today: today, byCategory: kept);
  // What it fills a wallet or pays a card with today, as the chip counts
  // it (code review, #760): by the account's name.
  final filled = <int, int>{};
  projectFunding(
    data,
    accountId: account.id,
    today: today,
    until: today,
    atOnce: true,
    funds: false,
    byAccount: filled,
  );
  List<String> names(Map<int, int> m) =>
      (m.entries.where((e) => e.value > 0).toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .map((e) => data.accounts[e.key]?.name)
          .whereType<String>()
          .toList();
  // Every day-to-day category it pays, not only those with money left
  // today: the switch takes each later month's whole amount too.
  final daily = [
    for (final MapEntry(key: id, value: from) in data.paidFrom.entries)
      if (from == account.id)
        if ((data.accounts[id], data.plans[id]) case (final c?, final p?)
            when !c.deleted &&
                !c.archived &&
                c.currency == account.currency &&
                p.kind == PlanKind.each &&
                p.spentEach)
          id,
  ];
  daily.sort((a, b) {
    final o = (spent[b] ?? 0).compareTo(spent[a] ?? 0);
    return o != 0
        ? o
        : data.accounts[a]!.name.compareTo(data.accounts[b]!.name);
  });
  final spentNames = [
    for (final id in daily) data.accounts[id]!.name,
    ...names(filled),
  ];
  final byPay = daily.any((id) => data.plans[id]?.payScheduleId != null);
  return (
    dayToDay: spentNames,
    dayToDayToday:
        spent.values.fold(0, (a, b) => a + b) +
        filled.values.fold(0, (a, b) => a + b),
    byPay: byPay,
    funds: names(kept),
    fundsToday: kept.values.fold(0, (a, b) => a + b),
  );
}

/// An account's forecast, as its header shows it: through the next pay
/// period, or to the date the chosen span ends on ([span] overrides the
/// ledger's choice), with the paydays and plan bills after the scheduled
/// ones projected that far. [spending] is [forecastSpending] when the
/// caller keeps it; worked out here when null.
Forecast forecastOf(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  ForecastSpan? span,
  List<({DateTime date, int amount})>? Function(DateTime? until)? spending,

  /// The worst-case switches as given, not as the ledger has them (#760):
  /// the forecast without them, to tell a shortfall they make from one that
  /// is there anyway. [spending] is not used when [atOnce] is given.
  bool? atOnce,
  bool? funds,

  /// The day it runs to, whatever the ledger's choice, with [spendingGiven]
  /// as the budget's spending: the Ledger's bars.
  DateTime? to,
  List<({DateTime date, int amount})>? spendingGiven,
}) {
  // The payment an older version scheduled on a goal's date is not
  // counted beside what is expected of the goal (#418): the computer takes
  // those rows away, and a phone may still hold one.
  final scheduled = [
    for (final r in withoutAsked(
      data,
      data.registerFor(account.id).scheduled,
      today: today,
    ))
      if (r.planCategoryId case final id?
          when typeOf(data, id) == CategoryType.goal)
        ...const <RegisterRow>[]
      else
        r,
  ];
  final allAtOnce = atOnce ?? ForecastWorst.atOnce(data);
  final withFunds = funds ?? ForecastWorst.funds(data);
  final chosen = span ?? ForecastSpan.parse(data.prefs[ForecastSpan.prefKey]);
  final customEnd = ForecastSpan.parseCustomEnd(
    data.prefs[ForecastSpan.customEndKey],
    today,
  );
  final until = to ?? chosen.endFrom(today, customEnd: customEnd);
  // A day picked with Custom… is a day something has to be paid, so money
  // due that day isn't counted as arrived (#410). Without a day picked,
  // Custom… looks 30 days ahead, and that end is nobody's deadline.
  final untilChosen =
      to == null && chosen == ForecastSpan.custom && customEnd != null;
  // Apply the cap after expanding the original rows. Even if today's
  // payment is zero, a later purchase can make the next one necessary.
  final limits = <int, Map<(int, DateTime), int>>{};
  List<RegisterRow> capped(List<RegisterRow> rows) {
    final out = <RegisterRow>[];
    for (final r in rows) {
      final card = r.amount > 0 ? account : data.accounts[r.otherAccountId];
      if (r.planCategoryId == null ||
          card == null ||
          !_plannedPayment(r, _cardPlan(data, card))) {
        out.add(r);
        continue;
      }
      final byDate = limits[card.id] ??= _cardLimits(
        data,
        card,
        dateOnly(today),
        until ?? today.add(const Duration(days: 120)),
        atOnce: allAtOnce,
        withFunds: withFunds,
        wholeLeft: to != null,
      );
      final amount = byDate[(r.txnId, dateOnly(r.date))];
      if (amount == null) {
        out.add(r);
      } else if (amount > 0) {
        out.add(r.copyWith(amount: r.amount > 0 ? amount : -amount));
      }
    }
    return out;
  }

  return buildForecast(
    working: data.summaryFor(account.id).working,
    today: today,
    scheduled: capped(
      withoutMaybeIn(data, account.id, scheduled, today: today),
    ),
    owed: account.isOwed,
    owedAccounts: {
      for (final a in data.balanceSheetAccounts)
        if (a.isOwed) a.name,
    },
    paydayAfter: (row) => paydayAfter(data, row),
    payIsSetUp: data.paySchedules.isNotEmpty,
    until: until,
    untilChosen: untilChosen,
    endPayCounts:
        chosen == ForecastSpan.nextPay || chosen == ForecastSpan.payPeriod,
    nextPayOnly: chosen == ForecastSpan.nextPay,
    projected: until == null
        ? const []
        : capped([
            ...projectScheduled(
              scheduled,
              until: until,
              payById: data.payScheduleById,
              // A category deleted has no more to come than what's scheduled.
              planOf: (id) =>
                  data.accounts[id]?.deleted ?? false ? null : data.plans[id],
              skipped: (plan) => Budget.skippedBills(data, plan),
              said: (id) => saidPayday(data.prefs, id),
              pays: data.paySchedules,
            ),
            if (_cardPlan(data, account) != null)
              for (final r in _cardCredits(
                data,
                account,
                dateOnly(today),
                until,
              ))
                if (r.projected) r,
          ]),
    // What the budget expects spent from it (#179): far enough for any pay
    // period; the forecast stops at its own end. The account pay goes into
    // also pays out for the wallet and a card nothing scheduled pays.
    spending:
        spendingGiven ??
        (atOnce == null ? spending?.call(until) : null) ??
        forecastSpending(
          data,
          account,
          today: today,
          until: until,
          atOnce: allAtOnce,
          funds: withFunds,
        ),
    funds: withFunds
        ? projectFunds(data, accountId: account.id, today: today)
        : const [],
    goals: [
      for (final g in projectGoals(
        data,
        accountId: account.id,
        today: today,
        until: until ?? today.add(const Duration(days: 120)),
        funds: withFunds,
      ))
        goalRow(g, data.accounts[g.category]?.name ?? ''),
    ],
    spendingAtOnce: allAtOnce,
    cash: account.isCash,
  );
}

/// The first day within [forecastWarnSpan] an open account's balance goes
/// to zero or below, and the balance that day; null for a card, an account
/// already below zero (its balance says so) or one that holds up.
({DateTime date, int low, bool ifAllNow})? shortSoon(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  List<({DateTime date, int amount})>? Function(DateTime? until)? spending,
}) {
  if (account.isOwed) return null;
  // With a worst-case switch on, a shortfall that comes anyway is said as
  // it is, and one only the switches make says so (budget-app review,
  // #760): the two never pass for each other.
  if (ForecastWorst.atOnce(data) || ForecastWorst.funds(data)) {
    final plain = forecastOf(
      data,
      account,
      today: today,
      span: forecastWarnSpan,
      atOnce: false,
      funds: false,
    );
    if (plain.isShort && !plain.shortNow) {
      return (
        date: plain.firstShort!,
        low: plain.firstShortBalance,
        ifAllNow: false,
      );
    }
    if (plain.shortNow) return null;
  }
  final f = forecastOf(
    data,
    account,
    today: today,
    span: forecastWarnSpan,
    spending: spending,
  );
  if (!f.isShort || f.shortNow) return null;
  return (
    date: f.firstShort!,
    low: f.firstShortBalance,
    ifAllNow: ForecastWorst.atOnce(data) || ForecastWorst.funds(data),
  );
}
