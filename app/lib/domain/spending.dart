import 'budget.dart';
import 'ledger.dart';
import 'money.dart';

/// What went out over any span of days, by category (#704; ADR 0004 "The
/// Reports page: what was spent"). The figures are the Budget page's own:
/// each category's Spent and the money out with no category yet
/// ([BudgetPool.loose]), from [Budget.of] over the span, so a month here is
/// the "Spent in November" line under Budget's sum, to the tugrik.
///
/// Before the budget began, Budget counts money out unevenly (money with no
/// category isn't counted, a card's payment is counted whole beside what
/// was bought on the card), so a span starts no earlier than the budget's
/// first day ([spendingFrom]) and the page says so (#704 reviews).

/// One category's spending over the span.
class SpendingLine {
  const SpendingLine({
    required this.id,
    required this.name,
    required this.amount,
  });
  final int id;
  final String name;

  /// Positive is money out; a refund takes it down, below zero when more
  /// came back than went.
  final int amount;
}

/// One currency's spending over the span.
class SpendingPool {
  const SpendingPool({
    required this.currency,
    required this.lines,
    required this.loose,
    this.looseIsUncategorized = false,
  });
  final Currency currency;

  /// Every category that spent or took a refund, most spent first.
  final List<SpendingLine> lines;

  /// Money out with no category yet: still in Not categorized, in a
  /// category since deleted, in a category's other currency, or a loan
  /// paid by a plain transfer.
  final int loose;

  /// All of [loose] is money out still in Not categorized, so that tab's
  /// rows in the span are what makes it up, and a click can show them.
  final bool looseIsUncategorized;

  /// What went out: [lines] and [loose] together, as Budget's line says.
  int get total => lines.fold(loose, (s, l) => s + l.amount);

  /// The largest single figure, which a bar the whole width stands for.
  int get largest {
    var m = loose;
    for (final l in lines) {
      if (l.amount > m) m = l.amount;
    }
    return m;
  }
}

/// The first day the open budget's spending is counted from: the day it
/// began. Null before it began, when Budget counts category spending on
/// any day and nothing else, which is all a span then shows.
DateTime? spendingFrom(LedgerData data) => Budget.beganOf(data.budgetView());

/// [start] moved up to the budget's first day; null when the whole span is
/// before it.
DateTime? _clipped(LedgerData view, DateTime start, DateTime end) {
  final began = Budget.beganOf(view);
  final s = dateOnly(start);
  if (began == null || !s.isBefore(began)) return s;
  return began.isAfter(dateOnly(end)) ? null : began;
}

/// Worked out once per ledger read: the page asks again on every redraw.
final _cache = Expando<Map<String, Object?>>('spending');

T _remembered<T>(LedgerData view, String key, T Function() make) {
  final m = _cache[view] ??= {};
  if (m.containsKey(key)) return m[key] as T;
  final v = make();
  m[key] = v;
  return v;
}

String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// The span [start]–[end] (both whole days) of the budget open on the
/// screen, from the budget's first day at the earliest: one pool per
/// currency that spent anything, the budget's own first.
List<SpendingPool> spendingOf(
  LedgerData data, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final view = data.budgetView();
  return _remembered(
    view,
    'all ${_day(start)} ${_day(end)} ${_day(today)}',
    () => _spendingOf(view, start, end, today),
  );
}

List<SpendingPool> _spendingOf(
  LedgerData view,
  DateTime start,
  DateTime end,
  DateTime today,
) {
  final from = _clipped(view, start, end);
  if (from == null) return const [];
  final e = dateOnly(end);
  final budget = Budget.of(view, start: from, end: e, today: today);
  // Money out into Not categorized in the span, by currency, as Budget
  // counts it into [BudgetPool.loose].
  final waiting = <Currency, int>{};
  final began = Budget.beganOf(view);
  for (final t in view.txns) {
    if (t.scheduled) continue;
    final d = dateOnly(t.date);
    if (d.isBefore(from) || d.isAfter(e)) continue;
    for (final x in t.entries) {
      final a = view.accounts[x.accountId];
      if (a == null || a.deleted || !isUncategorized(a) || x.amount <= 0) {
        continue;
      }
      waiting[x.currency] = (waiting[x.currency] ?? 0) + x.amount;
    }
  }
  final pools = <SpendingPool>[];
  for (final pool in budget.pools) {
    final lines = <SpendingLine>[];
    for (final MapEntry(key: id, value: line) in budget.lines.entries) {
      if (line.currency != pool.currency || line.spent == 0) continue;
      final a = view.accounts[id];
      if (a == null) continue;
      lines.add(SpendingLine(id: id, name: a.name, amount: line.spent));
    }
    lines.sort((a, b) {
      final by = b.amount.compareTo(a.amount);
      return by != 0 ? by : compareNames(a.name, b.name);
    });
    if (lines.isEmpty && pool.loose == 0) continue;
    pools.add(
      SpendingPool(
        currency: pool.currency,
        lines: lines,
        loose: pool.loose,
        looseIsUncategorized:
            began != null &&
            pool.loose > 0 &&
            pool.loose == (waiting[pool.currency] ?? 0),
      ),
    );
  }
  return pools;
}

/// One stretch of a category's span: a week of a month, or a month of a
/// longer span.
class SpendingPart {
  const SpendingPart({
    required this.start,
    required this.end,
    required this.amount,
    required this.byMonth,
  });
  final DateTime start, end;
  final int amount;

  /// A calendar month (or the part of one inside the span), not a week.
  final bool byMonth;
}

/// Who a category's money went to over the span.
class SpendingPayee {
  const SpendingPayee({
    required this.name,
    required this.amount,
    this.cards = false,
  });

  /// The payee as the row names it, or the card or loan whose payments are
  /// counted in the category; null for rows with no payee, or [cards].
  final String? name;
  final int amount;

  /// The payments on more than one card or loan counted in this category,
  /// together: no one name fits them.
  final bool cards;
}

/// One category's spending over the span: its total, what was assigned to
/// it in the span, its rows, the span cut into weeks or months, and who it
/// went to.
class CategorySpending {
  const CategorySpending({
    required this.id,
    required this.name,
    required this.currency,
    required this.amount,
    required this.assigned,
    required this.rows,
    required this.parts,
    required this.payees,
  });
  final int id;
  final String name;
  final Currency currency;
  final int amount;
  final int assigned;

  /// How many rows were filed under it in the span, in its own currency.
  final int rows;
  final List<SpendingPart> parts;

  /// Most first; together they make [amount].
  final List<SpendingPayee> payees;
}

/// Whole days from [a] to [b], counted on the calendar: a day a clock
/// moves for summer time is still one day.
int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// The span cut for a category's picture: up to 31 days in weeks from its
/// first day (1–7, 8–14, …, the last one short), longer by calendar month.
List<({DateTime start, DateTime end, bool byMonth})> spendingCuts(
  DateTime start,
  DateTime end,
) {
  final s = dateOnly(start), e = dateOnly(end);
  final cuts = <({DateTime start, DateTime end, bool byMonth})>[];
  final days = _daysBetween(s, e) + 1;
  if (days <= 31) {
    var from = s;
    while (!from.isAfter(e)) {
      var to = DateTime(from.year, from.month, from.day + 6);
      if (to.isAfter(e)) to = e;
      cuts.add((start: from, end: to, byMonth: false));
      from = DateTime(to.year, to.month, to.day + 1);
    }
    return cuts;
  }
  var from = s;
  while (!from.isAfter(e)) {
    var to = DateTime(from.year, from.month + 1, 0);
    if (to.isAfter(e)) to = e;
    cuts.add((start: from, end: to, byMonth: true));
    from = DateTime(to.year, to.month, to.day + 1);
  }
  return cuts;
}

/// [start]–[end] moved by its own length, [by] times (−1 is the span just
/// before it), counted in calendar days.
({DateTime start, DateTime end}) spendingShift(
  DateTime start,
  DateTime end,
  int by,
) {
  final days = _daysBetween(start, end) + 1;
  return (
    start: DateTime(start.year, start.month, start.day + by * days),
    end: DateTime(end.year, end.month, end.day + by * days),
  );
}

/// Category [id] over [start]–[end], from the budget's first day at the
/// earliest; null when it isn't one of the open budget's spending
/// categories, or the whole span is before the budget began.
CategorySpending? categorySpendingOf(
  LedgerData data,
  int id, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final view = data.budgetView();
  return _remembered(
    view,
    'one $id ${_day(start)} ${_day(end)} ${_day(today)}',
    () => _categorySpendingOf(view, id, start, end, today),
  );
}

CategorySpending? _categorySpendingOf(
  LedgerData view,
  int id,
  DateTime start,
  DateTime end,
  DateTime today,
) {
  final s = _clipped(view, start, end);
  if (s == null) return null;
  final e = dateOnly(end);
  final whole = Budget.of(view, start: s, end: e, today: today);
  final line = whole.lines[id];
  final a = view.accounts[id];
  if (line == null || a == null) return null;

  final parts = [
    for (final c in spendingCuts(s, e))
      SpendingPart(
        start: c.start,
        end: c.end,
        byMonth: c.byMonth,
        amount:
            Budget.of(
              view,
              start: c.start,
              end: c.end,
              today: today,
            ).lines[id]?.spent ??
            0,
      ),
  ];

  // Who it went to: the rows filed under it in its own currency, as Spent
  // counts them.
  var rows = 0;
  final byPayee = <String, int>{};
  final shown = <String, String?>{};
  var payeesSum = 0;
  for (final t in view.txns) {
    if (t.scheduled) continue;
    final d = dateOnly(t.date);
    if (d.isBefore(s) || d.isAfter(e)) continue;
    var here = false;
    for (final x in t.entries) {
      if (x.accountId != id || x.currency != a.currency) continue;
      here = true;
      final name = t.payee?.trim();
      final key = name == null || name.isEmpty ? '' : nameKey(name);
      byPayee[key] = (byPayee[key] ?? 0) + x.amount;
      shown.putIfAbsent(key, () => key.isEmpty ? null : name);
      payeesSum += x.amount;
    }
    if (here) rows++;
  }
  final payees = [
    for (final MapEntry(key: k, value: v) in byPayee.entries)
      if (v != 0) SpendingPayee(name: shown[k], amount: v),
  ];
  // A card's or loan's payments counted in it are Spent too, though no row
  // is filed under it: named by the card, or together when it pays more
  // than one.
  final rest = line.spent - payeesSum;
  if (rest != 0) {
    final loans = [
      for (final e in view.prefs.entries)
        if (e.key.startsWith(BudgetKeys.loanPrefix) && e.value == '$id')
          ?view.accounts[int.tryParse(
            e.key.substring(BudgetKeys.loanPrefix.length),
          )],
    ].where((l) => !l.deleted).toList();
    payees.add(
      SpendingPayee(
        name: loans.length == 1 ? loans.single.name : null,
        amount: rest,
        cards: loans.length > 1,
      ),
    );
  }
  payees.sort((x, y) {
    final by = y.amount.compareTo(x.amount);
    if (by != 0) return by;
    if (x.name == null) return 1;
    if (y.name == null) return -1;
    return compareNames(x.name!, y.name!);
  });

  return CategorySpending(
    id: id,
    name: a.name,
    currency: a.currency,
    amount: line.spent,
    assigned: line.assigned,
    rows: rows,
    parts: parts,
    payees: payees,
  );
}
