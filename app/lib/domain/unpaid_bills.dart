import 'budget.dart';
import 'ledger.dart';
import 'pay.dart';

// A bill still to pay that nothing schedules (#924): rent confirmed, then
// its row deleted because that was a mistake. Budget says it isn't paid yet,
// but its scheduled row is gone and only the next bill has one, so the
// Projected Balance bars would count the money as free. Nothing is written:
// the bars read the ledger with those payments in it.

final _memo = Expando<Map<DateTime, LedgerData>>();

/// [data] with a payment scheduled for each bill whose row was deleted while
/// Budget says it isn't paid yet; [data] itself when there are none. Only
/// those: a date the app never scheduled (before the plan was made, or whose
/// row the person moved to another day) is no payment to come. The rows
/// have ids below zero: there is no row in the ledger to open.
LedgerData withUnpaidBills(LedgerData data, DateTime today) {
  final day = dateOnly(today);
  final memo = _memo[data] ??= {};
  return memo[day] ??= () {
    final rows = _unpaid(data, day);
    return rows.isEmpty ? data : data.withRows(rows);
  }();
}

List<TxnData> _unpaid(LedgerData data, DateTime today) {
  if (data.billsDeleted.isEmpty) return const [];
  // Each as its own budget's page says it, whichever one is open.
  final budgets = <int?, Budget>{};
  final out = <TxnData>[];
  for (final MapEntry(key: id, value: plan) in data.plans.entries) {
    final gone = data.billsDeleted.where((x) => x.category == id).toList();
    if (gone.isEmpty) continue;
    final category = data.accounts[id];
    final from = data.accounts[plan.paidFrom];
    if (plan.kind != PlanKind.byDate ||
        category == null ||
        category.deleted ||
        category.archived ||
        typeOf(data, id) != CategoryType.bill ||
        from == null ||
        from.deleted ||
        from.archived ||
        from.currency != category.currency) {
      continue;
    }
    final line = (budgets[category.budgetId] ??= () {
      final its = data.viewOfBudget(category.budgetId);
      final p = budgetPeriod(today, its.periodSchedule);
      return Budget.of(its, start: p.start, end: p.end, today: today);
    }()).lines[id];
    final its = line?.plan;
    if (its == null) continue;
    final pay = data.payScheduleById(plan.payScheduleId);
    final skipped = Budget.skippedBills(data, plan);
    final had = {
      for (final x in gone)
        Budget.billOf(
          data.prefs,
          x.row,
          plan,
          x.date,
          pay: pay,
          skipped: skipped,
        ),
    };
    // As the Budget page says it: an earlier one while its money is still
    // there, and those of the period today is in.
    final due = <DateTime>{
      if (its.unpaidBefore case final d? when line!.left > 0) d,
      ...its.unpaidHere,
    }.where(had.contains).toSet();
    if (due.isEmpty) continue;
    final loan = switch (data.accounts[Budget.loanOfCategory(data, id)]) {
      final a?
          when !a.deleted && !a.archived && a.currency == category.currency =>
        a.id,
      _ => null,
    };
    // Paid nearest each bill without being said to pay it: a part of it,
    // as is money moved to the loan it pays.
    final typed = <DateTime, int>{};
    for (final t in data.txns) {
      final own = t.planCategoryId == id;
      final into = t.entries
          .where((e) => e.accountId == id || e.accountId == loan)
          .fold(0, (a, e) => a + e.amount);
      if (!own && into <= 0) continue;
      final d = dateOnly(t.date);
      final bill = Budget.billOf(
        data.prefs,
        t.id,
        plan,
        d,
        pay: pay,
        skipped: skipped,
      );
      if (!t.scheduled) {
        if (!own && bill != null) typed[bill] = (typed[bill] ?? 0) + into;
        continue;
      }
      due.remove(d);
      due.remove(bill);
    }
    for (final d in due) {
      final amount = plan.amount - (typed[d] ?? 0);
      // Nine tenths of a bill pays it ([BillFit.paid]).
      if (amount * 10 <= plan.amount) continue;
      final n = 3 * out.length + 1;
      out.add(
        TxnData(
          id: -n,
          date: d,
          scheduled: true,
          planCategoryId: id,
          entries: [
            for (final (i, (account, amount)) in [
              (from.id, -amount),
              (loan ?? id, amount),
            ].indexed)
              EntryData(
                id: -n - i - 1,
                accountId: account,
                amount: amount,
                currency: from.currency,
              ),
          ],
        ),
      );
    }
  }
  return out;
}
