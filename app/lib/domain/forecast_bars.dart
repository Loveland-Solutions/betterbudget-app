import 'forecast.dart';
import 'ledger.dart';

// The Forecast page's bars (owner, 2026-12-24, #405, #830): what is left in
// a bank account just before each date money is expected in. All the money
// planned for a stretch is taken out at its start, so the day it is really
// spent on doesn't matter, and the balance only falls until the next money
// comes: a bar is the least its stretch holds, never a height in the middle.

/// One line of a bar's sum.
class BarLine {
  const BarLine.row(this.date, RegisterRow this.row, {this.isGoal = false})
    : spentOn = const [],
      _spent = 0;
  const BarLine.spending(this.date, this.spentOn, this._spent)
    : row = null,
      isGoal = false;

  final DateTime date;

  /// The row that moves the money; null for the budget's spending. A
  /// [RegisterRow.projected] one stands for a later copy of the scheduled
  /// row it continues.
  final RegisterRow? row;

  /// A savings goal's money: no transaction is behind [row].
  final bool isGoal;

  /// The categories (or the wallet or card the account fills) the spending
  /// is for, most first.
  final List<int> spentOn;
  final int _spent;

  /// Signed, as the account sees it.
  int get amount => row?.amount ?? -_spent;
}

/// A stretch from one date money comes in to the day before the next.
class ForecastBar {
  const ForecastBar({
    required this.from,
    required this.to,
    required this.opening,
    required this.lines,
    required this.left,
    required this.shortOn,
    required this.shortAt,
    required this.falls,
  });

  final DateTime from, to;

  /// The balance before anything in [lines].
  final int opening;
  final List<BarLine> lines;

  /// What is left on [to], the bar's height.
  final int left;

  /// The day the balance reaches nothing or less, and the balance then.
  final DateTime? shortOn;
  final int shortAt;

  /// The balance after each day money goes out, with the planned spending
  /// a day at a time: which day it gets anywhere, not how low.
  final List<({DateTime date, int balance})> falls;
}

/// What ends each bar, for the chart's title.
enum BarsBy {
  payday,
  moneyIn,
  month,

  /// Money comes in, and some bars end with a month instead.
  mixed,
}

class ForecastBars {
  const ForecastBars({
    required this.today,
    required this.working,
    required this.behind,
    required this.ahead,
    required this.by,
    required this.late,
    required this.beyond,
    required this.needsPay,
  });

  final DateTime today;
  final int working;

  /// What really was left, oldest first.
  final List<({DateTime date, int left})> behind;

  /// Never empty; the first starts today.
  final List<ForecastBar> ahead;
  final BarsBy by;

  /// Income past due and not confirmed: in no bar until it arrives.
  final List<RegisterRow> late;

  /// The bars past [ahead], through a year from today: not drawn, but a
  /// shortfall there is said.
  final List<ForecastBar> beyond;

  /// The first bill due on the day money comes in that what was left the
  /// day before can't pay: the bar counts the money first.
  final BarLine? needsPay;

  /// The first bar past the ones drawn that runs out; null while one of
  /// those does.
  ForecastBar? get shortBeyond => ahead.any((b) => b.shortOn != null)
      ? null
      : beyond.where((b) => b.shortOn != null).firstOrNull;

  /// As [shortBeyond], for the amount the person asked to be warned under:
  /// the day; null while a bar drawn is under it already.
  DateTime? underBeyond(int floor) {
    if (floor <= 0 || ahead.any((b) => b.left < floor)) return null;
    for (final b in beyond) {
      for (final d in b.falls) {
        if (d.balance < floor) return d.date;
      }
    }
    return null;
  }

  /// The first bar that runs out, else the one with the least left.
  int get telling {
    final short = ahead.indexWhere((b) => b.shortOn != null);
    if (short >= 0) return short;
    var least = 0;
    for (var i = 1; i < ahead.length; i++) {
      if (ahead[i].left < ahead[least].left) least = i;
    }
    return least;
  }

  /// The first day the account runs out, within the sidebar's sixty days;
  /// null while it holds up, or already below zero (its balance says so).
  ({DateTime date, int low})? get shortSoon {
    if (working < 0) return null;
    final b = ahead.where((b) => b.shortOn != null).firstOrNull;
    if (b == null || b.shortOn!.isAfter(warnUntil(today))) return null;
    return (date: b.shortOn!, low: b.left);
  }

  /// As [shortSoon], for the amount the person asked to be warned under
  /// ([ForecastFloor], #407).
  ({DateTime date, int low})? underSoon(int floor) {
    if (floor <= 0 || working < floor) return null;
    for (final b in ahead) {
      for (final d in b.falls) {
        if (d.balance >= floor) continue;
        if (d.date.isAfter(warnUntil(today))) return null;
        return (date: d.date, low: b.left);
      }
    }
    return null;
  }
}

/// How far the sidebar warns: sixty days, as [forecastWarnSpan].
DateTime warnUntil(DateTime today) => forecastWarnSpan.endFrom(today)!;

/// The Forecast page is for money in a bank: a card's forecast is what is
/// owed, and a wallet is filled from the bank.
bool hasForecastBars(AccountInfo a) =>
    a.type == AccountType.asset && !a.isOwed && !a.isCash;

const _leastAhead = 6, _mostBehind = 3;

/// A month's pay moved off a weekend at both ends is still one stretch.
const _longest = 35;

final _memo = Expando<Map<(int, DateTime), ForecastBars>>();

/// The bars of [account], worked out once per ledger read.
ForecastBars forecastBars(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
}) => (_memo[data] ??= {}).putIfAbsent((
  account.id,
  dateOnly(today),
), () => _build(data, account, dateOnly(today)));

ForecastBars _build(LedgerData data, AccountInfo account, DateTime today) {
  // A year of whole months, as far as the old warnings looked.
  final horizon = DateTime(today.year, today.month + 13, 0);
  final spent = <({int id, DateTime date, int amount})>[];
  final spending = forecastSpending(
    data,
    account,
    today: today,
    until: horizon,
    atOnce: false,
    funds: false,
    wholeLeft: true,
    each: (id, date, amount) => spent.add((id: id, date: date, amount: amount)),
  );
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
      if (!waits(s.row, s.date)) s,
  ];
  final late = [
    ...f.late,
    for (final s in f.rowSteps)
      if (waits(s.row, s.date)) s.row,
  ];

  final incomes = <DateTime>{
    for (final s in rows)
      if (s.row.amount > 0 && s.date.isAfter(today)) dateOnly(s.date),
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
  final starts = cuts.toList()..sort();

  final all = <ForecastBar>[];
  var opening = f.startBalance;
  for (var i = 0; i <= starts.length; i++) {
    final from = i == 0 ? today : starts[i - 1];
    final to = i == starts.length ? horizon : _before(starts[i]);
    bool here(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
    final byId = <int, int>{};
    for (final x in spent) {
      if (here(x.date)) byId[x.id] = (byId[x.id] ?? 0) + x.amount;
    }
    // What a wallet takes and what goes on a card each have a line, the
    // categories one between them.
    final ids = byId.keys.toList()
      ..sort((a, b) => byId[b]!.compareTo(byId[a]!));
    bool isAccount(int id) => data.accounts[id]?.isBalanceSheet ?? false;
    final categories = ids.where((id) => !isAccount(id)).toList();
    final mine = [
      for (final s in rows)
        if (here(s.date))
          BarLine.row(dateOnly(s.date), s.row, isGoal: f.isGoal(s.row)),
    ];
    final lines = [
      // The money that starts the stretch, what is due the same day, the
      // stretch's spending, then the rest on their dates.
      ...mine.where((l) => l.amount > 0),
      ...mine.where((l) => l.amount <= 0 && l.date == from),
      if (categories.isNotEmpty)
        BarLine.spending(
          from,
          categories,
          categories.fold(0, (a, id) => a + byId[id]!),
        ),
      for (final id in ids.where(isAccount))
        BarLine.spending(from, [id], byId[id]!),
      ...mine.where((l) => l.amount <= 0 && l.date != from),
    ];
    // Below zero from the first day when the money that came in doesn't
    // bring it back; else from the day it gets there, with the spending a
    // day at a time.
    var bal = opening;
    final out = <DateTime, int>{};
    for (final l in lines) {
      if (l.amount > 0) {
        bal += l.amount;
      } else if (l.row != null) {
        out[l.date] = (out[l.date] ?? 0) + l.amount;
      }
    }
    for (final x in spent) {
      if (here(x.date)) out[x.date] = (out[x.date] ?? 0) - x.amount;
    }
    DateTime? shortOn = bal < 0 ? from : null;
    var shortAt = bal < 0 ? bal : 0;
    final falls = <({DateTime date, int balance})>[];
    for (final d in out.keys.toList()..sort()) {
      bal += out[d]!;
      falls.add((date: d, balance: bal));
      if (bal <= 0 && shortOn == null) {
        shortOn = d;
        shortAt = bal;
      }
    }
    all.add(
      ForecastBar(
        from: from,
        to: to,
        opening: opening,
        lines: lines,
        left: bal,
        shortOn: shortOn,
        shortAt: shortAt,
        falls: falls,
      ),
    );
    opening = bal;
  }

  // Six bars, more when they don't reach as far as the sidebar warns; fewer
  // when nothing is known past them: the same bar again and again would say
  // the money lasts, when it's only that nothing was typed.
  var drawn = 0;
  while (drawn < all.length) {
    final covered = drawn > 0 && !all[drawn - 1].to.isBefore(warnUntil(today));
    if (covered &&
        (drawn >= _leastAhead ||
            all.skip(drawn).every((b) => b.lines.isEmpty))) {
      break;
    }
    drawn++;
  }
  final ahead = all.sublist(0, drawn);

  final by = incomes.isEmpty
      ? BarsBy.month
      : ahead.any((b) => !incomes.contains(_after(b.to)))
      ? BarsBy.mixed
      : rows.every(
          (s) => s.row.amount <= 0 || !s.date.isAfter(today) || s.row.isIncome,
        )
      ? BarsBy.payday
      : BarsBy.moneyIn;

  BarLine? needsPay;
  for (final b in ahead.skip(1)) {
    if (b.opening < 0 || !b.lines.any((l) => l.amount > 0)) continue;
    var bal = b.opening;
    for (final l in b.lines) {
      if (l.row == null || l.amount >= 0 || l.date != b.from) continue;
      bal += l.amount;
      if (bal < 0) needsPay ??= l;
    }
    if (needsPay != null) break;
  }

  return ForecastBars(
    today: today,
    working: f.startBalance,
    behind: _behind(data, account, today, by),
    ahead: ahead,
    by: by,
    late: late,
    beyond: all.sublist(drawn),
    needsPay: needsPay,
  );
}

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime _after(DateTime d) => DateTime(d.year, d.month, d.day + 1);
DateTime _before(DateTime d) => DateTime(d.year, d.month, d.day - 1);

/// The balance the day before each of the last incomes (or month starts),
/// from the rows already in.
List<({DateTime date, int left})> _behind(
  LedgerData data,
  AccountInfo account,
  DateTime today,
  BarsBy by,
) {
  final posted = data.registerFor(account.id).posted;
  if (posted.isEmpty) return const [];
  final first = posted
      .map((r) => dateOnly(r.date))
      .reduce((a, b) => a.isBefore(b) ? a : b);
  final starts = by == BarsBy.month
      ? [
          for (var i = 0; i < _mostBehind; i++)
            DateTime(today.year, today.month - i),
        ]
      : ({
          for (final r in posted)
            if (r.isIncome && r.amount > 0 && !dateOnly(r.date).isAfter(today))
              dateOnly(r.date),
        }.toList()..sort((a, b) => b.compareTo(a)));
  final working = data.summaryFor(account.id).working;
  return [
    for (final d in starts.where((d) => d.isAfter(first)).take(_mostBehind))
      (
        date: _before(d),
        left:
            working -
            posted
                .where((r) => !dateOnly(r.date).isBefore(d))
                .fold<int>(0, (a, r) => a + r.amount),
      ),
  ].reversed.toList();
}
