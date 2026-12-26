import 'dart:math' show max, min;

import 'ledger.dart';
import 'money.dart';
import 'pay.dart';
import 'budget.dart';

/// How an Assigned amount is written, shared by the computer's Budget and
/// the phone's, so both keep it the same way (#528).

/// The day the budget began, before and after an amount moved it, and
/// the currency fixed with the first amount ever (null after that).
/// [key] and [currencyKey] are the budget's own (#675).
typedef BudgetBegan = ({
  String key,
  String? was,
  String now,
  bool moved,
  String? currency,
  String currencyKey,
});

/// How a new Assigned [amount] for [period] is written for [c]: one row
/// at the period's start, or, when the category's own period (its set
/// amount's month or pay) isn't the one on screen and the span holds
/// more than one of them, the rows already dated in the span kept and
/// the difference spread over its periods ([Budget.spread]), so an
/// emptying category isn't handed the lot in its first period.
List<({DateTime date, int amount})> budgetRows(
  LedgerData whole,
  Budget budget,
  AccountInfo c,
  BudgetSpan period,
  int amount, {
  required DateTime today,
}) {
  // The open budget's own pay and split (#675), not the first's.
  final data = whole.budgetView();
  final plan = data.plans[c.id];
  final own = plan?.kind == PlanKind.each
      ? data.payScheduleById(plan!.payScheduleId)
      : data.periodSchedule;
  final onePeriod =
      own?.id == data.periodSchedule?.id ||
      !budgetPeriod(period.start, own).end.isBefore(period.end);
  // A month's Assigned, typed on the month's page, is kept where each
  // paycheck it pays for is (owner, 2026-11-15, #468), so the paycheck
  // holding the 1st isn't handed the whole month: Day-to-day and Funds
  // by days, a bill or goal by what each paycheck asks toward it.
  final split = splitScheduleOf(data);
  if (onePeriod &&
      own == null &&
      split != null &&
      data.periodSchedule == null &&
      period.label != payPeriodLabel) {
    return byPaychecks(data, c, period, split, amount, today: today);
  }
  if (onePeriod) return [(date: period.start, amount: amount)];
  final kept = [
    for (final b in data.budgetAmounts)
      if (b.categoryId == c.id &&
          !b.date.isBefore(period.start) &&
          !b.date.isAfter(period.end))
        (date: dateOnly(b.date), amount: b.amount),
  ];
  final have = kept.fold(0, (sum, r) => sum + r.amount);
  return [
    ...kept,
    ...Budget.spread(
      span: period,
      own: own,
      shares: budget.lines[c.id]?.plan?.shares ?? const [],
      delta: amount - have,
    ),
  ];
}

/// A month's Assigned typed on the month's page, kept by [split]'s
/// paychecks (#468). The first time, or over rows all on the 1st (from
/// before), the whole by days; after that the rows there stay and only
/// the difference goes, by days, to the paychecks still running (code
/// review: a retyped month wiped what was set per paycheck). A bill or
/// goal fills its paychecks in order, each what it asks.
List<({DateTime date, int amount})> byPaychecks(
  LedgerData whole,
  AccountInfo c,
  BudgetSpan period,
  PaySchedule split,
  int amount, {
  required DateTime today,
}) {
  final data = whole.budgetView();
  final start = dateOnly(period.start), end = dateOnly(period.end);
  final kept = <DateTime, int>{};
  for (final b in data.budgetAmounts) {
    if (b.categoryId != c.id) continue;
    final d = dateOnly(b.date);
    if (d.isBefore(start) || d.isAfter(end)) continue;
    kept[d] = (kept[d] ?? 0) + b.amount;
  }
  if (data.plans[c.id]?.kind == PlanKind.byDate) {
    final base = data.withoutAmounts({c.id}, start, end).viewedBy(split);
    final rows = <({DateTime date, int amount})>[];
    var given = 0;
    final paychecks = <BudgetSpan>[];
    for (
      var q = budgetPeriod(start, split);
      !q.start.isAfter(end) && paychecks.length < 40;
      q = nextBudgetPeriod(q, split)
    ) {
      paychecks.add(q);
    }
    for (final (i, q) in paychecks.indexed) {
      final from = q.start.isBefore(start) ? start : dateOnly(q.start);
      final rest = amount - given;
      final int part;
      if (i == paychecks.length - 1 || rest <= 0) {
        part = rest;
      } else {
        final ask =
            Budget.of(
              base.withAmounts([
                for (final r in rows)
                  BudgetAmount(
                    categoryId: c.id,
                    date: r.date,
                    amount: r.amount,
                  ),
              ]),
              start: q.start,
              end: q.end,
              today: today,
            ).lines[c.id]?.toAssign ??
            0;
        part = ask < rest ? ask : rest;
      }
      given += part;
      if (part != 0) rows.add((date: from, amount: part));
      if (given == amount) break;
    }
    return rows;
  }
  final have = kept.values.fold(0, (sum, v) => sum + v);
  final fromBefore = kept.keys.every((d) => d == start);
  if (have == 0 || fromBefore) {
    return Budget.byPaychecks(
      span: period,
      pay: split,
      amount: amount,
      currency: c.currency,
    );
  }
  final running = !today.isBefore(start) && !today.isAfter(end);
  for (final r in Budget.byPaychecks(
    span: period,
    pay: split,
    amount: amount - have,
    currency: c.currency,
    notBefore: running || today.isAfter(end) ? today : null,
  )) {
    kept[r.date] = (kept[r.date] ?? 0) + r.amount;
  }
  return [
    for (final e in kept.entries)
      if (e.value != 0) (date: e.key, amount: e.value),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// What "Assign what's planned" gives in [period], as [assignWithin] says
/// it, to [categories] of [currency] in the order the money should run out
/// in. The first amount
/// ever begins the budget, and from then on what was already spent counts,
/// so it is worked out as it will be once that has happened: the button
/// must not make the budget short itself, and gives nothing where beginning
/// alone would.
Map<int, int> assignPlannedWithin(
  LedgerData data,
  Budget budget,
  BudgetSpan period,
  Currency currency,
  List<int> categories, {
  required DateTime today,
}) {
  final (data: once, budget: b, :begins) = onceAssigned(
    data,
    budget,
    period,
    currency,
    today: today,
  );
  final pool = b.pools.where((p) => p.currency == currency).firstOrNull;
  if (pool == null || (begins && pool.notAssigned < 0)) return const {};
  // A later period's money may cover an overspent category already, and
  // then covering it here takes from what is left (#871). Tried one after
  // another, each with the ones before it in: together they can use up what
  // each alone would leave.
  final covers = <int, int>{};
  final tried = <BudgetAmount>[];
  var left = pool.notAssigned;
  for (final id in categories) {
    final line = b.lines[id];
    if (line == null || line.left >= 0 || line.toAssign <= 0) continue;
    if (!once.budgetAmounts.any(
      (x) => x.categoryId == id && dateOnly(x.date).isAfter(period.end),
    )) {
      continue;
    }
    BudgetAmount put(int amount) =>
        BudgetAmount(categoryId: id, date: period.start, amount: amount);
    final all = min<int>(-line.left, line.toAssign);
    final then = Budget.of(
      once.withAmounts([...tried, put(all)]),
      start: period.start,
      end: period.end,
      today: today,
    ).pools.firstWhere((p) => p.currency == currency).notAssigned;
    final free = max<int>(all - (left - then), 0);
    covers[id] = free;
    if (free > 0) tried.add(put(free));
  }
  return assignWithin(
    b,
    categories,
    pool.notAssigned,
    covers: covers,
    importance: (id) => importanceOf(data, id),
  );
}

/// [budget] as it will be once an amount in [currency] is assigned in
/// [period], and the [data] it is worked out from: the first one ever
/// [begins] the budget, and from then on what was already spent counts.
typedef OnceAssigned = ({LedgerData data, Budget budget, bool begins});

OnceAssigned onceAssigned(
  LedgerData data,
  Budget budget,
  BudgetSpan period,
  Currency currency, {
  required DateTime today,
}) {
  if (beganBy(data, period.start, [currency]).isEmpty) {
    return (data: data, budget: budget, begins: false);
  }
  final begun = data.withPrefs({
    currency == Budget.currencyOf(data)
        ? BudgetKeys.began
        : BudgetKeys.beganIn(currency): dateKey(
      period.start,
    ),
  });
  return (
    data: begun,
    budget: Budget.of(
      begun,
      start: period.start,
      end: period.end,
      today: today,
    ),
    begins: true,
  );
}

/// What makes an [AssignRoom] what it is, for the words beside it.
enum RoomIs {
  /// What the page says is left to assign.
  left,

  /// That, and what covers the category's own overspending, which already
  /// came off it.
  leftAndCovers,

  /// Only what covers the overspending: nothing is left to assign.
  covers,

  /// What is left once what was spent before the budget began counts,
  /// which the page doesn't count until something is assigned.
  afterSpent,
}

/// The most a row's Assign button gives a category (#858), and what it is.
typedef AssignRoom = ({int most, RoomIs of});

/// The [AssignRoom] of the category [id] in [period], from [once].
/// Less than one tugrik is nothing, as the page shows it.
AssignRoom assignRoomOf(
  OnceAssigned once,
  BudgetSpan period,
  int id, {
  required DateTime today,
}) {
  final (:data, :budget, :begins) = once;
  final line = budget.lines[id];
  int leftIn(Budget b) => line == null
      ? 0
      : b.pools
                .where((p) => p.currency == line.currency)
                .firstOrNull
                ?.notAssigned ??
            0;
  final now = leftIn(budget);
  if (line == null || (begins && now < 0)) {
    return (most: 0, of: begins ? RoomIs.afterSpent : RoomIs.left);
  }
  final free = max<int>(now, 0);
  final covers = max<int>(-line.left, 0);
  var most = free + covers;
  if (covers > 0) {
    // Money a later period gave the category may cover it already, and
    // then this takes from what is left after all: tried, and what goes
    // below zero, or further below, is taken off.
    final then = Budget.of(
      data.withAmounts([
        BudgetAmount(categoryId: id, date: period.start, amount: most),
      ]),
      start: period.start,
      end: period.end,
      today: today,
    );
    most = max<int>(most - max<int>(min<int>(now, 0) - leftIn(then), 0), 0);
  }
  if (line.currency == Currency.mnt && most < 100) most = 0;
  return (
    most: most,
    of: begins
        ? RoomIs.afterSpent
        : most <= free
        ? RoomIs.left
        : free == 0
        ? RoomIs.covers
        : RoomIs.leftAndCovers,
  );
}

/// What a write into the period starting [start] does to the day the
/// budget began: the first amount ever fixes it (with its currency), and
/// one put in a period before it moves it back there, so that period's
/// spending counts against its categories as its amounts say (#163).
/// Null when it stays.
/// Each currency has its own first day: dollars assigned don't start the
/// tugrik budget (#163). [currencies] are those of the categories
/// written to.
List<BudgetBegan> beganBy(
  LedgerData whole,
  DateTime start,
  Iterable<Currency> currencies,
) {
  // The open budget's own first day (#675), kept under its own keys.
  final data = whole.budgetView();
  String own(String key) => BudgetListKeys.own(key, data.viewing?.id);
  final main = Budget.currencyOf(data);
  final shared = data.prefs[BudgetKeys.began];
  // The budget's own currency, fixed with the first amount ever.
  final fixes = data.prefs[BudgetKeys.currency] == null;
  return [
    for (final c in currencies.toSet())
      if ((c == main ? BudgetKeys.began : BudgetKeys.beganIn(c)) case final key)
        if (c == main ? shared : (data.prefs[key] ?? shared) case final was
            when was == null || dateOnly(start).isBefore(parseDateKey(was)))
          (
            key: own(key),
            was: data.prefs[key],
            now: dateKey(start),
            moved: was != null,
            currency: fixes ? main.code : null,
            currencyKey: own(BudgetKeys.currency),
          ),
  ];
}

/// What moving [amount] from [from] to [to] (a null side is Not assigned)
/// writes in [period]: each side's rows, by category id (#99, #528).
Map<int, List<({DateTime date, int amount})>> moveRows(
  LedgerData whole,
  Budget b,
  BudgetSpan period, {
  required AccountInfo? from,
  required AccountInfo? to,
  required int amount,
  required DateTime today,
}) {
  final data = whole.budgetView();
  final start = period.start, end = period.end;
  int assigned(AccountInfo c) => b.lines[c.id]?.assigned ?? 0;
  // A category whose own period isn't the page's (a pay seen by month)
  // takes the whole move in one of its own periods, not spread over
  // every pay in the month (budget review): the one today is in, or the
  // last one that starts in the span.
  List<({DateTime date, int amount})> rows(AccountInfo c, int delta) {
    final plan = data.plans[c.id];
    final own = plan?.kind == PlanKind.each
        ? data.payScheduleById(plan!.payScheduleId)
        : data.periodSchedule;
    if (own?.id == data.periodSchedule?.id ||
        !budgetPeriod(start, own).end.isBefore(end)) {
      return budgetRows(data, b, c, period, assigned(c) + delta, today: today);
    }
    final now = !today.isBefore(start) && !today.isAfter(end);
    var day = budgetPeriod(now ? today : end, own).start;
    if (day.isBefore(start)) day = dateOnly(start);
    final byDay = <DateTime, int>{};
    for (final a in data.budgetAmounts) {
      if (a.categoryId != c.id) continue;
      final d = dateOnly(a.date);
      if (d.isBefore(start) || d.isAfter(end)) continue;
      byDay[d] = (byDay[d] ?? 0) + a.amount;
    }
    byDay[day] = (byDay[day] ?? 0) + delta;
    return [
      for (final e in byDay.entries)
        if (e.value != 0) (date: e.key, amount: e.value),
    ];
  }

  return {
    if (from != null) from.id: rows(from, -amount),
    if (to != null) to.id: rows(to, amount),
  };
}

/// The bills of this period that can be skipped or brought back, each a
/// switch in a category's Edit (#365): the one due here, and the skipped
/// ones, by date. Shared by the computer's Budget and the phone's.
List<({DateTime date, bool skipped})> billSwitches(
  LedgerData data,
  int categoryId,
  DateTime now,
) {
  final today = dateOnly(now);
  final period = budgetPeriod(today, data.periodSchedule);
  final line = Budget.of(
    data,
    start: period.start,
    end: period.end,
    today: today,
  ).lines[categoryId];
  final planLine = line?.plan;
  final due = planLine?.due;
  final skippable =
      planLine != null &&
      due != null &&
      planLine.plan.kind == PlanKind.byDate &&
      planLine.plan.repeats &&
      planLine.dueHere &&
      !planLine.ended &&
      !planLine.waiting &&
      line?.paidOn == null;
  return [
    if (skippable) (date: due, skipped: false),
    for (final d in planLine?.noBills ?? const <DateTime>[])
      (date: d, skipped: true),
  ]..sort((a, b) => a.date.compareTo(b.date));
}
