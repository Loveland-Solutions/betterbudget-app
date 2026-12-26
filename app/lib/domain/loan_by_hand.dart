import 'budget.dart';
import 'forecast.dart' show isCard, paymentsInto;
import 'ledger.dart';
import 'readiness.dart' show ReadyKeys;

// A loan with no payment scheduled and no plan for one (#860): what is
// expected to be paid into it, for the Projected Balance bars.

typedef LoanPayment = ({DateTime date, int amount});

/// The cards and loans whose payments come out of the category [id]: more
/// than one can share it.
List<AccountInfo> loansOfCategory(LedgerData data, int id) => [
  for (final a in data.openAccountsInEveryBudget)
    if (a.isOwed && Budget.loanCategory(data, a.id) == id) a,
];

final _memo = Expando<Map<(int, DateTime, DateTime), List<LoanPayment>>>();

/// The payments to come on [loan] from [start] through [until], until
/// nothing is owed. They follow the month it was paid in lately: the same
/// amounts on the same days of the month, for what is typed on its line on
/// Savings where there is that. With no such month, a typed amount is due on
/// the 1st. What is paid already this month, or scheduled in a month, is
/// taken off; one whose day has gone by is due today. None for a card, or
/// where a plan already pays it.
List<LoanPayment> loanPayments(
  LedgerData data,
  AccountInfo loan, {
  required DateTime start,
  required DateTime until,
}) => (_memo[data] ??= {})[(loan.id, start, until)] ??= _payments(
  data,
  loan,
  start,
  until,
);

List<LoanPayment> _payments(
  LedgerData data,
  AccountInfo loan,
  DateTime start,
  DateTime until,
) {
  if (!loan.isOwed || isCard(data, loan) || loan.archived || loan.deleted) {
    return const [];
  }
  var owed = -data.summaryFor(loan.id).working;
  if (owed <= 0) return const [];
  final category = data.accounts[Budget.loanCategory(data, loan.id)];
  if (category != null &&
      !category.deleted &&
      !category.archived &&
      data.plans[category.id] != null) {
    return const [];
  }

  final paid = _paidByMonth(data, loan, category, start);
  final typed = int.tryParse(data.prefs[ReadyKeys.pay(loan.id)] ?? '') ?? 0;
  final like = _usualMonth(paid, start, typed: typed > 0);
  final usual = like.fold(0, (a, p) => a + p.amount);
  if (typed <= 0 && usual <= 0) return const [];
  // Each payment of a month: its day, what is expected, and what one that
  // was made looks like. They differ where the interest is entered apart.
  final each = <({int day, int amount, int seen})>[];
  if (usual <= 0) {
    each.add((day: 1, amount: typed, seen: typed));
  } else {
    var left = typed;
    for (final (i, p) in like.indexed) {
      final amount = typed <= 0
          ? p.amount
          : i == like.length - 1
          ? left
          : (typed * (p.amount / usual)).round();
      left -= amount;
      each.add((day: p.date.day, amount: amount, seen: p.amount));
    }
  }

  final scheduled = paymentsInto(data, loan, start: start, until: until);
  final out = <LoanPayment>[];
  for (
    var m = DateTime(start.year, start.month);
    owed > 0 && !m.isAfter(until);
    m = DateTime(m.year, m.month + 1)
  ) {
    final end = DateTime(m.year, m.month + 1, 0);
    var comes = scheduled
        .where((p) => !p.date.isBefore(m) && !p.date.isAfter(end))
        .fold(0, (a, p) => a + p.amount);
    owed -= comes;
    var made = (paid[m] ?? const <LoanPayment>[]).fold(
      0,
      (a, p) => a + p.amount,
    );
    for (final x in each) {
      final done = made < x.seen ? made : x.seen;
      made -= done;
      var rest = x.amount - (x.amount * (done / x.seen)).round();
      final covered = comes < rest ? comes : rest;
      comes -= covered;
      rest -= covered;
      if (rest > owed) rest = owed;
      if (rest <= 0) continue;
      owed -= rest;
      final on = DateTime(m.year, m.month, x.day < end.day ? x.day : end.day);
      final date = on.isBefore(start) ? start : on;
      if (!date.isAfter(until)) out.add((date: date, amount: rest));
    }
  }
  return out;
}

/// What was paid into [loan], oldest first, by the month it was for: one
/// made in the first days of a month is the month before's when that had
/// none and the one before it was paid at its end (a payday on a weekend). A
/// row filed under the [category] its payments come out of, and not moved
/// into the loan, is a payment too, where no other loan shares it.
Map<DateTime, List<LoanPayment>> _paidByMonth(
  LedgerData data,
  AccountInfo loan,
  AccountInfo? category,
  DateTime today,
) {
  final own = category != null && loansOfCategory(data, category.id).length == 1
      ? category.id
      : null;
  final all = <LoanPayment>[];
  for (final t in data.txns) {
    if (t.scheduled || dateOnly(t.date).isAfter(today)) continue;
    var into = 0, filed = 0, touches = false, moved = false;
    for (final e in t.entries) {
      if (e.accountId == loan.id) {
        touches = true;
        if (e.amount > 0) into += e.amount;
      } else if (e.accountId == own) {
        filed += e.amount;
      } else if (e.amount < 0 &&
          (data.accounts[e.accountId]?.isBalanceSheet ?? false)) {
        moved = true;
      }
    }
    final amount = touches ? (moved ? into : 0) : filed;
    if (amount > 0) all.add((date: dateOnly(t.date), amount: amount));
  }
  all.sort((a, b) => a.date.compareTo(b.date));
  final out = <DateTime, List<LoanPayment>>{};
  LoanPayment? last;
  for (final p in all) {
    var month = DateTime(p.date.year, p.date.month);
    final before = DateTime(month.year, month.month - 1);
    final slipped =
        p.date.day <= 5 &&
        out[before] == null &&
        last != null &&
        last.date.day >= 25 &&
        DateTime(last.date.year, last.date.month + 1) == before;
    if (slipped) month = before;
    // Due when it usually is, at the month's end.
    (out[month] ??= []).add(slipped ? (date: last.date, amount: p.amount) : p);
    last = p;
  }
  return out;
}

/// The month whose payments the ones to come follow: of the last three whole
/// months, the one in the middle by how much was paid, so one extra payment
/// or a month missed doesn't change it. For a [typed] amount only the days
/// are needed, so the latest month with any. This month where there is no
/// other.
List<LoanPayment> _usualMonth(
  Map<DateTime, List<LoanPayment>> paid,
  DateTime today, {
  required bool typed,
}) {
  final current = DateTime(today.year, today.month);
  int sum(List<LoanPayment> of) => of.fold(0, (a, p) => a + p.amount);
  final months = [
    for (var back = 1; back <= 3; back++)
      ?paid[DateTime(current.year, current.month - back)],
  ];
  if (months.isEmpty) return paid[current] ?? const [];
  if (typed) return months.first;
  // Of two, the larger: it errs low.
  final byAmount = [...months]..sort((a, b) => sum(a).compareTo(sum(b)));
  return byAmount[byAmount.length ~/ 2];
}
