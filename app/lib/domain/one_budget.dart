/// What moving a budget into the first (#933) has to change beside the
/// accounts, so that every category holds afterward what it held before,
/// and Left to assign is the two budgets' added up.
library;

import 'budget.dart';
import 'ledger.dart';
import 'money.dart';

/// For each spending category of budget [id] whose budget began after the
/// first one did: the day its spending counts from ([BudgetKeys.fromPrefix]),
/// so what it spent before anything was assigned to it doesn't start it off
/// overspent. By category.
Map<int, DateTime> countsFromOwnStart(LedgerData before, int id) {
  final first = before.viewOfBudget(null), own = before.viewOfBudget(id);
  return {
    for (final c in own.accounts.values)
      if (c.type == AccountType.expense && c.budgetId == id && !c.deleted)
        if (Budget.firstDayOf(own, c.currency) case final day?)
          if (Budget.firstDayOf(first, c.currency)?.isBefore(day) ?? false)
            if (_from(before, c.id)?.isBefore(day) ?? true) c.id: day,
  };
}

DateTime? _from(LedgerData data, int category) =>
    switch (data.prefs['${BudgetKeys.fromPrefix}$category']) {
      final String day => parseDateKey(day),
      null => null,
    };

/// The amounts that take back what was assigned for spending that no longer
/// counts once budget [id] is in the first: money sent between the two was
/// spent under a category and is a plain transfer now, and what [id] spent
/// before the first budget began isn't counted. Left in place, that
/// assigned money would show as left over with nothing behind it. One for a
/// category and day, on the day of the spending; by its date, category and
/// nothing else, so two devices that both move it come to the same.
///
/// [before] has the two budgets, [after] the same ledger with one.
List<BudgetAmount> noLongerSpent(
  LedgerData before,
  LedgerData after,
  int id, {
  required DateTime today,
}) {
  final off = <(int, DateTime), int>{};
  void take(int category, DateTime day, int amount) {
    if (amount == 0) return;
    final key = (category, dateOnly(day));
    off[key] = (off[key] ?? 0) + amount;
  }

  final first = before.viewOfBudget(null), own = before.viewOfBudget(id);

  /// What counted against [category] from [start] to [end] in [data].
  int counted(LedgerData data, int category, DateTime start, DateTime end) =>
      Budget.of(
        data,
        start: start,
        end: end,
        today: today,
      ).lines[category]?.counted ??
      0;

  // Each currency's days before the first budget began, as one: what the
  // category had left then is what it starts with.
  final windows = <Currency, ({DateTime start, DateTime end})>{};
  final moving = [
    for (final c in own.accounts.values)
      if (c.type == AccountType.expense &&
          c.budgetId == id &&
          !c.deleted &&
          !isUncategorized(c))
        c,
  ];
  for (final c in moving) {
    final began = Budget.firstDayOf(own, c.currency);
    final starts = Budget.firstDayOf(first, c.currency);
    if (began == null || starts == null || !began.isBefore(starts)) continue;
    final window = windows[c.currency] ??= (
      start: began,
      end: DateTime(starts.year, starts.month, starts.day - 1),
    );
    take(
      c.id,
      window.end,
      counted(own, c.id, window.start, window.end) -
          counted(after, c.id, window.start, window.end),
    );
  }

  // Money sent between the two, spent under a category where it left.
  final paid = <(int, DateTime, bool)>{};
  for (final t in before.txns) {
    if (t.scheduled || !before.betweenBudgets(t) || before.isExchange(t)) {
      continue;
    }
    final sides = {
      for (final e in t.entries) before.accounts[e.accountId]?.budgetId,
    };
    if (!sides.contains(null) || !sides.contains(id)) continue;
    final c = before.accounts[before.spentAsOf(t)];
    if (c == null || isUncategorized(c)) continue;
    final day = dateOnly(t.date);
    final starts = Budget.firstDayOf(
      c.budgetId == null ? first : own,
      c.currency,
    );
    if (starts == null || day.isBefore(starts)) continue;
    if (_from(before, c.id)?.isAfter(day) ?? false) continue;
    // Counted above.
    if (c.budgetId == id && !(windows[c.currency]?.end.isBefore(day) ?? true)) {
      continue;
    }
    final into = t.entries.firstWhere((e) => e.amount > 0);
    if (before.accounts[into.accountId]!.isOwed) {
      // A card's or loan's payment may still count in part, for what it
      // owed when the budget began: worked out by the day.
      paid.add((c.id, day, c.budgetId == null));
    } else {
      take(c.id, day, into.amount);
    }
  }
  for (final (category, day, firsts) in paid) {
    final was = counted(firsts ? first : own, category, day, day);
    // Any other money sent that day is taken off already.
    final had = off[(category, day)] ?? 0;
    take(category, day, was - had - counted(after, category, day, day));
  }
  final days = off.keys.toList()
    ..sort((a, b) {
      final byDay = a.$2.compareTo(b.$2);
      return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
    });
  return [
    for (final k in days)
      if (off[k] != 0)
        BudgetAmount(categoryId: k.$1, date: k.$2, amount: -off[k]!),
  ];
}
