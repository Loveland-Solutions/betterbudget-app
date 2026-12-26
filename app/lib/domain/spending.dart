import 'budget.dart';
import 'ledger.dart';
import 'money.dart';
import 'readiness.dart' show fundCategoryIds, savingsCurrency;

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
    this.otherCurrency = false,
  });
  final int id;
  final String name;

  /// Rows filed under the category in this pool's currency, which isn't
  /// the category's own: shown in the currency the money left the bank in
  /// (owner, 2026-12-02), not as money with no category.
  final bool otherCurrency;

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
    this.saved = const [],
    this.looseIsUncategorized = false,
  });
  final Currency currency;

  /// Every category that spent or took a refund, most spent first, but the
  /// Safety net.
  final List<SpendingLine> lines;

  /// What was spent out of savings, set apart under its own heading
  /// (owner, 2026-12-02: "If it's budgeted from savings, use it; otherwise
  /// it's set apart"): the Safety net, which Budget lists under Saved. A
  /// Fund or Goal is budgeted spending and is among [lines].
  final List<SpendingLine> saved;

  /// Money out with no category yet: still in Not categorized, in a
  /// category since deleted, in a category's other currency, or a loan
  /// paid by a plain transfer.
  final int loose;

  /// All of [loose] is money out still in Not categorized, so that tab's
  /// rows in the span are what makes it up, and a click can show them.
  final bool looseIsUncategorized;

  /// What went out: [lines], [saved] and [loose] together, as Budget's
  /// line says.
  int get total => [...lines, ...saved].fold(loose, (s, l) => s + l.amount);

  /// The largest everyday figure, which a bar the whole width stands for:
  /// a hospital bill from savings doesn't shrink the groceries.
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
  for (final t in view.countedTxns) {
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
  // Rows filed under a category in another currency than its own (a won
  // purchase under the tugrik Groceries): Budget can't count them against
  // the category and leaves them in money with no category. Here they are
  // the category's, in the currency they left the bank in.
  final other = <Currency, Map<int, int>>{};
  for (final t in view.countedTxns) {
    if (t.scheduled) continue;
    final d = dateOnly(t.date);
    if (d.isBefore(from) || d.isAfter(e)) continue;
    for (final x in t.entries) {
      final a = view.accounts[x.accountId];
      if (a == null ||
          a.deleted ||
          a.type != AccountType.expense ||
          isUncategorized(a) ||
          x.currency == a.currency) {
        continue;
      }
      final m = other[x.currency] ??= {};
      m[a.id] = (m[a.id] ?? 0) + x.amount;
    }
  }
  final safety = fundCategoryIds(view, savingsCurrency(view));
  int order(SpendingLine a, SpendingLine b) {
    final by = b.amount.compareTo(a.amount);
    return by != 0 ? by : compareNames(a.name, b.name);
  }

  final pools = <SpendingPool>[];
  for (final pool in budget.pools) {
    final c = pool.currency;
    final lines = <SpendingLine>[], saved = <SpendingLine>[];
    for (final MapEntry(key: id, value: line) in budget.lines.entries) {
      if (line.currency != c || line.spent == 0) continue;
      final a = view.accounts[id];
      if (a == null) continue;
      (safety.contains(id) ? saved : lines).add(
        SpendingLine(id: id, name: a.name, amount: line.spent),
      );
    }
    var foreign = 0;
    for (final MapEntry(key: id, value: amount) in (other[c] ?? {}).entries) {
      if (amount == 0) continue;
      foreign += amount;
      lines.add(
        SpendingLine(
          id: id,
          name: view.accounts[id]!.name,
          amount: amount,
          otherCurrency: true,
        ),
      );
    }
    lines.sort(order);
    saved.sort(order);
    final loose = pool.loose - foreign < 0 ? 0 : pool.loose - foreign;
    if (lines.isEmpty && saved.isEmpty && loose == 0) continue;
    pools.add(
      SpendingPool(
        currency: c,
        lines: lines,
        saved: saved,
        loose: loose,
        looseIsUncategorized:
            began != null && loose > 0 && loose == (waiting[c] ?? 0),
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
///
/// [currency]: its rows in a currency other than its own, as the line in
/// that currency's list shows them; null: its own.
CategorySpending? categorySpendingOf(
  LedgerData data,
  int id, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
  Currency? currency,
}) {
  final view = data.budgetView();
  final own = view.accounts[id]?.currency;
  final other = currency != null && currency != own ? currency : null;
  return _remembered(
    view,
    'one $id ${other?.code} ${_day(start)} ${_day(end)} ${_day(today)}',
    () => other == null
        ? _categorySpendingOf(view, id, start, end, today)
        : _foreignSpendingOf(view, id, other, start, end),
  );
}

/// Who a category's rows in [c] went to, and how many rows: rows in its own
/// currency when [c] is that, else those in [c].
({int rows, int sum, List<SpendingPayee> payees}) _payeesOf(
  LedgerData view,
  int id,
  Currency c,
  DateTime s,
  DateTime e,
) {
  var rows = 0, sum = 0;
  final byPayee = <String, int>{};
  final shown = <String, String?>{};
  for (final t in view.countedTxns) {
    if (t.scheduled) continue;
    final d = dateOnly(t.date);
    if (d.isBefore(s) || d.isAfter(e)) continue;
    var here = false;
    for (final x in t.entries) {
      if (x.accountId != id || x.currency != c) continue;
      here = true;
      final name = t.payee?.trim();
      final key = name == null || name.isEmpty ? '' : nameKey(name);
      byPayee[key] = (byPayee[key] ?? 0) + x.amount;
      shown.putIfAbsent(key, () => key.isEmpty ? null : name);
      sum += x.amount;
    }
    if (here) rows++;
  }
  return (
    rows: rows,
    sum: sum,
    payees: [
      for (final MapEntry(key: k, value: v) in byPayee.entries)
        if (v != 0) SpendingPayee(name: shown[k], amount: v),
    ],
  );
}

void _sortPayees(List<SpendingPayee> payees) => payees.sort((x, y) {
  final by = y.amount.compareTo(x.amount);
  if (by != 0) return by;
  if (x.name == null) return 1;
  if (y.name == null) return -1;
  return compareNames(x.name!, y.name!);
});

/// A category's rows in [c], not its own currency: summed as they are, with
/// nothing assigned to them.
CategorySpending? _foreignSpendingOf(
  LedgerData view,
  int id,
  Currency c,
  DateTime start,
  DateTime end,
) {
  final s = _clipped(view, start, end);
  final a = view.accounts[id];
  if (s == null || a == null || a.deleted) return null;
  final e = dateOnly(end);
  final cuts = spendingCuts(s, e);
  final amounts = List.filled(cuts.length, 0);
  for (final t in view.countedTxns) {
    if (t.scheduled) continue;
    final d = dateOnly(t.date);
    if (d.isBefore(s) || d.isAfter(e)) continue;
    for (final x in t.entries) {
      if (x.accountId != id || x.currency != c) continue;
      final i = cuts.indexWhere((k) => !d.isAfter(k.end));
      if (i >= 0) amounts[i] += x.amount;
    }
  }
  final (:rows, :sum, :payees) = _payeesOf(view, id, c, s, e);
  _sortPayees(payees);
  return CategorySpending(
    id: id,
    name: a.name,
    currency: c,
    amount: sum,
    assigned: 0,
    rows: rows,
    parts: [
      for (final (i, k) in cuts.indexed)
        SpendingPart(
          start: k.start,
          end: k.end,
          byMonth: k.byMonth,
          amount: amounts[i],
        ),
    ],
    payees: payees,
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
  final (:rows, sum: payeesSum, :payees) = _payeesOf(
    view,
    id,
    a.currency,
    s,
    e,
  );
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
    ].where((l) => !l.deleted || view.paidOffCards.contains(l.id)).toList();
    payees.add(
      SpendingPayee(
        name: loans.length == 1 ? loans.single.name : null,
        amount: rest,
        cards: loans.length > 1,
      ),
    );
  }
  _sortPayees(payees);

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

/// [items], most first, as a pie shows them: the first [keep] with money
/// out, each a slice, and the rest together, unless the rest is one, which
/// is a slice of its own: at most [keep] + 1 slices. A refund (below zero)
/// has no slice and is among the rest.
({List<T> top, List<T> rest}) pieOf<T>(
  List<T> items,
  int Function(T) amount, {
  int keep = 5,
}) {
  final top = <T>[], rest = <T>[];
  for (final x in items) {
    (top.length < keep && amount(x) > 0 ? top : rest).add(x);
  }
  if (rest.length == 1 && amount(rest.single) > 0) {
    top.add(rest.single);
    rest.clear();
  }
  return (top: top, rest: rest);
}

/// One stretch of the span over time (a week, or a month of a longer
/// span): everyday spending, and what came straight out of savings, which
/// the chart stacks on top, lighter (owner, 2026-12-02: set apart).
class SpendingTime {
  const SpendingTime({
    required this.start,
    required this.end,
    required this.byMonth,
    required this.everyday,
    required this.saved,
  });
  final DateTime start, end;
  final bool byMonth;
  final int everyday, saved;
  int get total => everyday + saved;
}

/// The span over time for each currency that spent in it (#704, Over
/// time): cut as a category's picture is (`spendingCuts`), from the
/// budget's first day at the earliest and no later than [today], since
/// nothing after it is spent yet. Every currency has every stretch.
Map<Currency, List<SpendingTime>> spendingOverTime(
  LedgerData data, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final view = data.budgetView();
  var e = dateOnly(end);
  if (e.isAfter(dateOnly(today))) e = dateOnly(today);
  final s = _clipped(view, start, e);
  if (s == null || s.isAfter(e)) return const {};
  final cuts = spendingCuts(s, e);
  final per = [
    for (final c in cuts)
      spendingOf(data, start: c.start, end: c.end, today: today),
  ];
  final currencies = <Currency>{
    for (final pools in per)
      for (final p in pools) p.currency,
  };
  return {
    for (final c in currencies)
      c: [
        for (final (i, cut) in cuts.indexed)
          () {
            final p = per[i].where((x) => x.currency == c).firstOrNull;
            final saved = p == null
                ? 0
                : p.saved.fold(0, (n, l) => n + l.amount);
            return SpendingTime(
              start: cut.start,
              end: cut.end,
              byMonth: cut.byMonth,
              everyday: (p?.total ?? 0) - saved,
              saved: saved,
            );
          }(),
      ],
  };
}
