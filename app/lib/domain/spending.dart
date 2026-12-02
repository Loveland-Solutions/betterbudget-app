import 'budget.dart';
import 'ledger.dart';
import 'money.dart';

/// What went out over any span of days, by category (#704; ADR 0004 "The
/// Spending page"). The figures are the Budget page's own: each category's
/// Spent and the money out with no category yet ([BudgetPool.loose]), from
/// [Budget.of] over the span, so a month here is the "Spent in November"
/// line under Budget's sum, to the tugrik.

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
  });
  final Currency currency;

  /// Every category that spent or took a refund, most spent first.
  final List<SpendingLine> lines;

  /// Money out with no category yet: still in Not categorized, in a
  /// category since deleted, or a loan paid by a plain transfer.
  final int loose;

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

/// The span [start]–[end] (both whole days) of the budget open on the
/// screen: one pool per currency that spent anything, the budget's own
/// first.
List<SpendingPool> spendingOf(
  LedgerData data, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final view = data.budgetView();
  final budget = Budget.of(view, start: start, end: end, today: today);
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
      SpendingPool(currency: pool.currency, lines: lines, loose: pool.loose),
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
  const SpendingPayee({required this.name, required this.amount, this.loan});

  /// The payee as the row names it; null for rows with none.
  final String? name;
  final int amount;

  /// The card or loan this is the category's payments on (a credit card's
  /// bill), when it isn't a payee: [name] is then its name.
  final int? loan;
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

  /// How many rows were filed under it in the span.
  final int rows;
  final List<SpendingPart> parts;

  /// Most first; together they make [amount].
  final List<SpendingPayee> payees;
}

/// The span cut for a category's picture: up to 31 days in weeks from its
/// first day (1–7, 8–14, …, the last one short), longer by calendar month.
List<({DateTime start, DateTime end, bool byMonth})> spendingCuts(
  DateTime start,
  DateTime end,
) {
  final s = dateOnly(start), e = dateOnly(end);
  final cuts = <({DateTime start, DateTime end, bool byMonth})>[];
  final days = e.difference(s).inDays + 1;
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

/// Category [id] over [start]–[end]; null when it isn't one of the open
/// budget's spending categories.
CategorySpending? categorySpendingOf(
  LedgerData data,
  int id, {
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final view = data.budgetView();
  final whole = Budget.of(view, start: start, end: end, today: today);
  final line = whole.lines[id];
  final a = view.accounts[id];
  if (line == null || a == null) return null;
  final s = dateOnly(start), e = dateOnly(end);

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
      if (x.accountId != id) continue;
      here = true;
      if (x.currency != a.currency) continue;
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
  // is filed under it: they are the card's.
  final rest = line.spent - payeesSum;
  if (rest != 0) {
    final loan = Budget.loanOfCategory(view, id);
    payees.add(
      SpendingPayee(
        name: loan == null ? null : view.accounts[loan]?.name,
        amount: rest,
        loan: loan,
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
