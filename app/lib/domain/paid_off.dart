import 'budget.dart';
import 'ledger.dart';

// A card or loan that owes nothing (owner, 2026-12-26, #925): what its
// category still holds goes back to Left to assign, and its payments stop
// until it owes again.

/// The days the cards and loans [debts] together came to owe nothing,
/// soonest first, and whether they owe nothing now. What was owed when they
/// were added comes first, whatever day it is dated. Debts that never owed
/// anything aren't paid off: what they owe may not have been typed yet.
({List<DateTime> days, bool now}) paidOffDays(
  LedgerData data,
  Iterable<int> debts,
) {
  final byDay = <DateTime, Map<int, int>>{};
  final balance = {for (final d in debts) d: 0};
  for (final t in data.txns) {
    if (t.scheduled) continue;
    final opening = t.entries.any((e) {
      final a = data.accounts[e.accountId];
      return a?.type == AccountType.equity &&
          a?.name == openingBalancesAccountName;
    });
    for (final e in t.entries) {
      final was = balance[e.accountId];
      if (was == null || e.currency != data.accounts[e.accountId]?.currency) {
        continue;
      }
      if (opening) {
        balance[e.accountId] = was + e.amount;
      } else {
        final day = byDay[dateOnly(t.date)] ??= {};
        day[e.accountId] = (day[e.accountId] ?? 0) + e.amount;
      }
    }
  }
  bool owes() => balance.values.any((b) => b < 0);
  var owing = owes();
  final days = <DateTime>[];
  for (final day in byDay.keys.toList()..sort()) {
    for (final MapEntry(key: id, value: v) in byDay[day]!.entries) {
      balance[id] = balance[id]! + v;
    }
    if (owing && !owes()) days.add(day);
    owing = owes();
  }
  return (days: days, now: days.isNotEmpty && !owing);
}

final _memo = Expando<Map<int, ({List<DateTime> days, bool now})>>();

/// [paidOffDays] of each category that pays a card or loan.
Map<int, ({List<DateTime> days, bool now})> paidOffByCategory(
  LedgerData data,
) => _memo[data] ??= {
  for (final MapEntry(key: category, value: debts) in debtsByCategory(
    data,
  ).entries)
    category: paidOffDays(data, debts),
};

/// The cards and loans still here, by the category their payments come out
/// of, in the category's currency.
Map<int, List<int>> debtsByCategory(LedgerData data) {
  final out = <int, List<int>>{};
  for (final a in data.accounts.values) {
    if (a.deleted || !a.isOwed) continue;
    final c = data.accounts[Budget.loanCategory(data, a.id)];
    if (c == null || c.deleted || c.currency != a.currency) continue;
    (out[c.id] ??= []).add(a.id);
  }
  return out;
}

/// [data] without the payments waiting for cards and loans that owe
/// nothing: they are kept in the ledger, and are here again once the debt
/// owes again.
LedgerData withoutPaidOffPayments(LedgerData data) {
  final done = {
    for (final b in data.budgets)
      for (final e in paidOffByCategory(data.viewOfBudget(b.id)).entries)
        if (e.value.now) e.key,
  };
  if (done.isEmpty) return data;
  return data.withTxns([
    for (final t in data.txns)
      if (!t.scheduled || !done.contains(t.planCategoryId)) t,
  ]);
}
