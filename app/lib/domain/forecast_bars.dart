import 'forecast.dart';
import 'ledger.dart';
import 'put_aside.dart';
import 'unpaid_bills.dart';

// The Projected Balance bars at the top of a bank account's Ledger (owner,
// 2026-12-25, #405, #830): what is left in it just before each date money is
// expected in, or at the lowest point of each month for a longer look. All
// that is planned until then is taken out, and so is what isn't free to
// spend: money put aside for later, and a card's debt nothing is scheduled
// to pay. A bar errs low, never high.

/// What a line of a bar's sum is.
enum BarLineKind {
  /// A dated row: [BarLine.row].
  row,

  /// A savings goal's money, on its date: no transaction is behind the row.
  goal,

  /// The budget's spending, from the categories (or for the wallet, card,
  /// loan or second bank the account fills) in [BarLine.of].
  spending,

  /// What the card in [BarLine.of] owes today with nothing scheduled to pay
  /// it.
  owed,

  /// Money put aside for later in the categories in [BarLine.of].
  putAside,

  /// Money that was put aside in an earlier bar and is spent in this one:
  /// the only line but income that adds.
  fromPutAside,
}

/// One line of a bar's sum.
class BarLine {
  const BarLine(
    this.kind,
    this.date,
    this.amount, {
    this.row,
    this.of = const [],
  });

  final BarLineKind kind;
  final DateTime date;

  /// Signed, as the account sees it.
  final int amount;

  /// The row that moves the money, for [BarLineKind.row] and
  /// [BarLineKind.goal]. A [RegisterRow.projected] one stands for a later
  /// copy of the scheduled row it continues.
  final RegisterRow? row;

  /// Categories or accounts, most first.
  final List<int> of;
}

/// A stretch of days, and what is left on its last one.
class ForecastBar {
  const ForecastBar({
    required this.from,
    required this.to,
    required this.opening,
    required this.lines,
    required this.left,
    required this.shortOn,
    this.month,
  });

  final DateTime from, to;

  /// The balance before anything in [lines].
  final int opening;
  final List<BarLine> lines;

  /// What is left on [to], the bar's height.
  final int left;

  /// The first day the account has nothing left or less.
  final DateTime? shortOn;

  /// The first day of the month this bar is the lowest point of; null for a
  /// bar that ends the day before money comes in.
  final DateTime? month;

  bool has(DateTime day) => !day.isBefore(from) && !day.isAfter(to);
}

/// How far ahead the bars look: the owner's list, 2026-12-25 ("Let's do
/// 1, 3, 6 months and one year, then a custom date picker"). One choice for
/// every account, kept in the ledger's preferences.
class BarsAhead {
  const BarsAhead.months(int this.months) : until = null;
  const BarsAhead.until(DateTime this.until) : months = null;

  final int? months;
  final DateTime? until;

  static const prefKey = 'forecast.ahead';
  static const offered = [1, 3, 6, 12];
  static const usual = BarsAhead.months(3);

  /// A day picked that has gone by reads as the usual three months.
  static BarsAhead parse(String? stored, DateTime today) {
    if (stored == null) return usual;
    final n = int.tryParse(stored);
    if (n != null) return offered.contains(n) ? BarsAhead.months(n) : usual;
    final day = ForecastSpan.parseCustomEnd(stored, today);
    return day == null ? usual : BarsAhead.until(day);
  }

  String get stored => until == null
      ? '$months'
      : dateOnly(until!).toIso8601String().substring(0, 10);

  DateTime endFrom(DateTime today) =>
      until ?? DateTime(today.year, today.month + months!, today.day);
}

class ForecastBars {
  ForecastBars._(this._days, this.stretches, this.late, this.needsPay);

  final _Days _days;

  /// A bar for each stretch until money comes in (or a month ends, where
  /// none does for longer than one), as far as anything is worked out.
  /// Never empty; the first starts today.
  final List<ForecastBar> stretches;

  /// Income past due and not confirmed: in no bar until it arrives.
  final List<RegisterRow> late;

  /// Scheduled pay due today stays out of every bar until confirmed.
  /// A late paycheck, refund or transfer isn't today's pay.
  late final int payDueToday = late
      .where(
        (r) =>
            r.payScheduleId != null &&
            r.amount > 0 &&
            dateOnly(r.date) == today,
      )
      .fold<int>(0, (sum, r) => sum + r.amount);

  /// The first bill due on the day money comes in that what was left the
  /// day before can't pay: the bar counts the money first.
  final BarLine? needsPay;

  DateTime get today => _days.today;
  int get working => _days.working;

  /// The bar whose days hold the day the account runs out, however far
  /// ahead; null while it holds up.
  late final ForecastBar? shortBar = stretches
      .where((b) => b.shortOn != null)
      .firstOrNull;

  /// The first day the account has nothing left, and how short it is by the
  /// time more money comes; null while it holds up, or already below zero
  /// (its balance says so).
  late final ({DateTime date, int low})? runsOut = working < 0
      ? null
      : switch (shortBar) {
          final b? => (date: b.shortOn!, low: b.left),
          null => null,
        };

  /// The bars to draw for [ahead]: one before each payday up to three
  /// months, one for each month past that. The last one is whole, so what
  /// falls just past the day picked isn't left out of it.
  late final _views = <String, List<ForecastBar>>{};
  List<ForecastBar> view(BarsAhead ahead) =>
      _views[ahead.stored] ??= _view(ahead.endFrom(today));

  static const _most = 14;

  List<ForecastBar> _view(DateTime end) {
    if (!end.isAfter(DateTime(today.year, today.month + 3, today.day))) {
      final near = [
        stretches.first,
        ...stretches.skip(1).where((b) => b.from.isBefore(end)),
      ];
      // Someone paid every few days gets months: more bars than this no
      // longer read.
      if (near.length <= _most) return near;
    }
    final out = <ForecastBar>[];
    var from = today;
    // This month, unless nothing comes in before it ends: the balance is
    // still on its way down then, and next month's bar has its lowest point.
    for (
      var m = DateTime(
        today.year,
        today.month +
            (stretches.first.to.isAfter(
                  DateTime(today.year, today.month + 1, 0),
                )
                ? 1
                : 0),
      );
      !m.isAfter(end) || out.isEmpty;
      m = DateTime(m.year, m.month + 1)
    ) {
      final low = _days.lowest(m, DateTime(m.year, m.month + 1, 0));
      out.add(_days.bar(from, low, month: m));
      from = _after(low);
    }
    return out;
  }
}

/// The bars are for money in a bank: a card's forecast is what is owed, and
/// a wallet is filled from the bank.
bool hasForecastBars(AccountInfo a) =>
    a.type == AccountType.asset && !a.isOwed && !a.isCash;

/// A month's pay moved off a weekend at both ends is still one stretch.
const _longest = 35;

final _memo = Expando<Map<(int, DateTime, DateTime), ForecastBars>>();

/// The bars of [account], worked out once per ledger read, through a year
/// from today and, when that is further, the month [until] is in.
ForecastBars forecastBars(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  DateTime? until,
}) {
  final start = dateOnly(today);
  final year = DateTime(start.year, start.month + 13, 0);
  final last = until == null ? year : DateTime(until.year, until.month + 1, 0);
  final horizon = last.isAfter(year) ? last : year;
  // Not putIfAbsent: one account's bars can ask for another's.
  final memo = _memo[data] ??= {};
  return memo[(account.id, start, horizon)] ??= _build(
    // With the bills still to pay that nothing schedules (#924).
    withUnpaidBills(data, start),
    account,
    start,
    horizon,
  );
}

/// What the account pay goes into, [from], has to move to the second bank
/// account whose bars are [there] to keep it from going below zero, day by
/// day (#860): its categories can't be paid otherwise. A transfer between
/// the two that is due by today and not made is left out: it is out of the
/// one it leaves and not yet in the other.
List<({DateTime date, int amount})> _fillsFor(ForecastBars there, int from) {
  var was = there.working;
  int bal = was;
  for (final r in [
    ...there.late,
    for (final r in there._days.rows)
      if (r.date == there.today) r.row,
  ]) {
    if (r.otherAccountId == from) bal += r.amount.abs();
  }
  final out = <({DateTime date, int amount})>[];
  for (final s in there._days.steps) {
    bal += s.balance - was;
    was = s.balance;
    if (bal >= 0) continue;
    out.add((date: s.date, amount: -bal));
    bal = 0;
  }
  return out;
}

/// Everything known to happen in the account, day by day.
class _Days {
  _Days({
    required this.today,
    required this.horizon,
    required this.working,
    required this.rows,
    required this.goals,
    required this.spent,
    required this.owed,
    required this.aside,
    required this._isAccount,
  }) {
    final byDay = <DateTime, ({int amount, bool out})>{
      today: (amount: -(aside.first.amount), out: false),
    };
    void add(DateTime d, int amount) {
      final was = byDay[d] ?? (amount: 0, out: false);
      byDay[d] = (amount: was.amount + amount, out: was.out || amount < 0);
    }

    for (final r in rows) {
      add(r.date, r.row.amount);
    }
    for (final x in spent) {
      add(x.date, -x.amount);
    }
    for (final v in owed.values) {
      add(today, -v);
    }
    for (var i = 1; i < aside.length; i++) {
      add(aside[i].date, aside[i - 1].amount - aside[i].amount);
    }
    var bal = working;
    for (final d in byDay.keys.toList()..sort()) {
      bal += byDay[d]!.amount;
      steps.add((date: d, balance: bal, out: byDay[d]!.out));
    }
  }

  final DateTime today, horizon;
  final int working;
  final List<({DateTime date, RegisterRow row})> rows;

  /// Those of [rows] that are a savings goal's money.
  final Set<RegisterRow> goals;
  final List<({int id, DateTime date, int amount})> spent;

  /// By card.
  final Map<int, int> owed;

  /// What is put aside from each date on, the first from today.
  final List<Aside> aside;
  final bool Function(int id) _isAccount;

  /// The balance after each day something happens, and whether money goes
  /// out that day.
  final steps = <({DateTime date, int balance, bool out})>[];

  /// At the end of [day].
  int on(DateTime day) =>
      steps.where((s) => !s.date.isAfter(day)).lastOrNull?.balance ?? working;

  /// The last day of [from]–[to] the balance is at its lowest.
  DateTime lowest(DateTime from, DateTime to) {
    final first = from.isBefore(today) ? today : from;
    var least = on(first), at = to;
    for (final s in steps) {
      if (s.date.isAfter(to)) break;
      if (!s.date.isAfter(first)) continue;
      if (s.balance <= least) {
        least = s.balance;
        at = to;
      } else if (at == to) {
        // It held until money came in this day.
        at = _before(s.date);
      }
    }
    return at;
  }

  Map<int, int> _asideOn(DateTime day) =>
      aside.where((a) => !a.date.isAfter(day)).last.of;

  bool _isOut(({DateTime date, int balance, bool out}) s) =>
      s.balance < 0 || s.balance == 0 && _asideOn(s.date).isEmpty;

  ForecastBar bar(DateTime from, DateTime to, {DateTime? month}) {
    bool here(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
    final first = from == today;
    final opening = first ? working : on(_before(from));
    final byId = <int, int>{};
    for (final x in spent) {
      if (here(x.date)) byId[x.id] = (byId[x.id] ?? 0) + x.amount;
    }
    final ids = byId.keys.toList()
      ..sort((a, b) => byId[b]!.compareTo(byId[a]!));
    final categories = ids.where((id) => !_isAccount(id)).toList();
    final mine = [
      for (final s in rows)
        if (here(s.date))
          BarLine(
            goals.contains(s.row) ? BarLineKind.goal : BarLineKind.row,
            s.date,
            s.row.amount,
            row: s.row,
          ),
    ];
    // Each category by itself: one can fill up while another is spent.
    final was = first ? const <int, int>{} : _asideOn(_before(from));
    final now = _asideOn(to);
    final more = <int, int>{
      for (final e in now.entries)
        if (e.value > (was[e.key] ?? 0)) e.key: e.value - (was[e.key] ?? 0),
    };
    final less = <int, int>{
      for (final e in was.entries)
        if (e.value > (now[e.key] ?? 0)) e.key: e.value - (now[e.key] ?? 0),
    };
    int sum(Map<int, int> of) => of.values.fold(0, (a, v) => a + v);
    List<int> mostFirst(Map<int, int> of) =>
        of.keys.toList()..sort((a, b) => of[b]!.compareTo(of[a]!));
    final lines = [
      // The money that starts the stretch, what is due the same day, the
      // stretch's spending, then the rest on their dates.
      ...mine.where((l) => l.amount > 0),
      ...mine.where((l) => l.amount <= 0 && l.date == from),
      if (first)
        for (final e in owed.entries)
          BarLine(BarLineKind.owed, from, -e.value, of: [e.key]),
      if (more.isNotEmpty)
        BarLine(BarLineKind.putAside, from, -sum(more), of: mostFirst(more)),
      if (categories.isNotEmpty)
        BarLine(
          BarLineKind.spending,
          from,
          -categories.fold(0, (a, id) => a + byId[id]!),
          of: categories,
        ),
      // What a wallet takes, what goes on a card, and what a loan or a
      // second bank needs each have a line.
      for (final id in ids.where(_isAccount))
        BarLine(BarLineKind.spending, from, -byId[id]!, of: [id]),
      ...mine.where((l) => l.amount <= 0 && l.date != from),
      if (less.isNotEmpty)
        BarLine(BarLineKind.fromPutAside, to, sum(less), of: mostFirst(less)),
    ];
    // Below zero from the first day when the money that came in doesn't
    // bring it back; else the day it gets there. Exactly nothing left to
    // spend isn't running out while there is money put aside in it.
    final shortOn = on(from) < 0
        ? from
        : steps
              .where((s) => here(s.date) && s.out && _isOut(s))
              .firstOrNull
              ?.date;
    return ForecastBar(
      from: from,
      to: to,
      opening: opening,
      lines: lines,
      left: on(to),
      shortOn: shortOn,
      month: month,
    );
  }
}

ForecastBars _build(
  LedgerData data,
  AccountInfo account,
  DateTime today,
  DateTime horizon,
) {
  final spent = <({int id, DateTime date, int amount})>[];
  final owed = <int, int>{};
  final spending = forecastSpending(
    data,
    account,
    today: today,
    until: horizon,
    atOnce: false,
    funds: false,
    wholeLeft: true,
    owedToday: owed,
    each: (id, date, amount) =>
        spent.add((id: id, date: dateOnly(date), amount: amount)),
  );
  // The second banks it fills.
  final banks = <int, FilledBank>{};
  if (fundingAccount(data, account) == account.id) {
    for (final a in data.openAccounts) {
      if (a.id == account.id ||
          !fundedWith(a, account) ||
          !hasForecastBars(a)) {
        continue;
      }
      final there = forecastBars(data, a, today: today, until: horizon);
      banks[a.id] = (
        comesIn: [
          for (final r in there._days.rows)
            if (r.row.amount > 0 && r.date.isAfter(today))
              (date: r.date, amount: r.row.amount),
        ],
        spent: there._days.spent,
        owed: there._days.owed,
      );
      for (final x in _fillsFor(there, account.id)) {
        spent.add((id: a.id, date: x.date, amount: x.amount));
      }
    }
  }
  final f = forecastOf(
    data,
    account,
    today: today,
    to: horizon,
    atOnce: false,
    funds: false,
    spendingGiven: spending,
  );
  // Money moved in waits like pay until it is here: the forecast's line
  // counts it as the person's own doing, but it isn't in the bank.
  bool waits(RegisterRow r, DateTime on) => r.amount > 0 && !on.isAfter(today);
  final rows = [
    for (final s in f.rowSteps)
      if (!waits(s.row, s.date)) (date: dateOnly(s.date), row: s.row),
  ];
  final late = [
    ...f.late,
    for (final s in f.rowSteps)
      if (waits(s.row, s.date)) s.row,
  ];

  final dueToday = rows
      .where((r) => r.date == today && r.row.amount < 0)
      .fold(0, (a, r) => a - r.row.amount);
  final has = f.startBalance - dueToday;
  final days = _Days(
    today: today,
    horizon: horizon,
    working: f.startBalance,
    rows: rows,
    goals: {
      for (final r in rows)
        if (f.isGoal(r.row)) r.row,
    },
    spent: spent,
    owed: owed,
    aside: asidesOf(
      data,
      account,
      today: today,
      horizon: horizon,
      most: has < 0 ? 0 : has,
      rows: rows,
      spent: spent,
      owed: owed,
      banks: banks,
    ),
    isAccount: (id) => data.accounts[id]?.isBalanceSheet ?? false,
  );

  final incomes = <DateTime>{
    for (final s in rows)
      if (s.row.amount > 0 && s.date.isAfter(today)) s.date,
  }.toList()..sort();
  // A bar for each month where nothing comes in for longer than one, and
  // after the last money expected.
  final cuts = {...incomes};
  for (var i = 0; i <= incomes.length; i++) {
    final from = i == 0 ? today : incomes[i - 1];
    final last = i == incomes.length;
    final to = last ? horizon : incomes[i];
    if (!last && _daysBetween(from, to) <= _longest) continue;
    for (
      var d = DateTime(from.year, from.month + 1);
      d.isBefore(to);
      d = DateTime(d.year, d.month + 1)
    ) {
      cuts.add(d);
    }
  }
  final starts = [today, ...cuts.toList()..sort()];
  final stretches = [
    for (final (i, from) in starts.indexed)
      days.bar(from, i + 1 == starts.length ? horizon : _before(starts[i + 1])),
  ];

  BarLine? needsPay;
  for (final b in stretches.skip(1)) {
    if (b.opening < 0 || !b.lines.any((l) => l.row != null && l.amount > 0)) {
      continue;
    }
    var bal = b.opening;
    for (final l in b.lines) {
      if (l.row == null || l.amount >= 0 || l.date != b.from) continue;
      bal += l.amount;
      if (bal < 0) needsPay ??= l;
    }
    if (needsPay != null) break;
  }
  return ForecastBars._(days, stretches, late, needsPay);
}

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime _after(DateTime d) => DateTime(d.year, d.month, d.day + 1);
DateTime _before(DateTime d) => DateTime(d.year, d.month, d.day - 1);
