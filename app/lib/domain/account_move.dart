// What Move to budget… will do, said before it does it (#685, ADR 0004
// "Move an account to another budget"): how many rows go with the account,
// which of their categories the other budget has already and which it will
// make, and which of the budget it leaves were paid from it.

import 'budget.dart' show isUncategorized;
import 'ledger.dart';

/// One of the budget it leaves' categories that [AccountMovePlan.account]
/// paid, and the account that will pay it instead (null: none in its
/// currency is left there).
typedef RepaidCategory = ({AccountInfo category, AccountInfo? paidBy});

class AccountMovePlan {
  const AccountMovePlan({
    required this.account,
    required this.rows,
    required this.filedUnder,
    required this.made,
    required this.repaid,
  });

  final AccountInfo account;

  /// Its rows (scheduled ones aside), every one of which moves with it.
  final int rows;

  /// Names of categories its rows are in that the other budget already has.
  final List<String> filedUnder;

  /// Names of categories the other budget will have made for its rows.
  final List<String> made;

  /// The budget it leaves' categories it paid.
  final List<RepaidCategory> repaid;
}

/// What moving [accountId] into budget [to] (null: the first) would do, as
/// [AppDatabase.moveAccountToBudget] does it.
AccountMovePlan accountMovePlan(LedgerData data, int accountId, int? to) {
  final account = data.accounts[accountId]!;
  final from = account.budgetId;
  final theirs = [
    for (final a in data.inBudget(to))
      if (a.type == AccountType.expense && !a.deleted) a,
  ];
  bool hasOwn(AccountInfo c) => theirs.any(
    (a) => isUncategorized(c)
        ? isUncategorized(a)
        : a.currency == c.currency &&
              a.name.trim().toLowerCase() == c.name.trim().toLowerCase(),
  );
  var rows = 0;
  final used = <int>{};
  for (final t in data.txns) {
    if (!t.entries.any((e) => e.accountId == accountId)) continue;
    if (!t.scheduled) rows++;
    for (final e in t.entries) {
      final c = data.accounts[e.accountId];
      if (c != null && c.type == AccountType.expense && c.budgetId == from) {
        used.add(c.id);
      }
    }
  }
  String name(AccountInfo c) => c.name;
  final cats = [for (final id in used) data.accounts[id]!]
    ..sort((a, b) => compareNames(a.name, b.name));
  // The account that pays them next: the budget's first in the currency,
  // by its order, as the move picks it (the account pay goes into first).
  final repaid = <RepaidCategory>[];
  for (final c in data.inBudget(from)) {
    if (c.type != AccountType.expense || c.deleted) continue;
    final pays =
        data.paidFrom[c.id] == accountId ||
        data.plans[c.id]?.paidFrom == accountId;
    if (!pays) continue;
    final here =
        data
            .inBudget(from)
            .where(
              (a) =>
                  a.id != accountId &&
                  a.isBalanceSheet &&
                  !a.deleted &&
                  !a.archived &&
                  a.currency == c.currency &&
                  a.role != AccountRole.mortgage &&
                  a.role != AccountRole.studentLoan,
            )
            .toList()
          ..sort((a, b) {
            final o = a.sortOrder.compareTo(b.sortOrder);
            return o != 0 ? o : a.id.compareTo(b.id);
          });
    // The account pay goes into first, as a new category's Paid from.
    final pay = [
      for (final p in [
        ...data.paySchedules,
      ]..sort((a, b) => a.id.compareTo(b.id)))
        if (here.any((a) => a.id == p.accountId)) p.accountId,
    ].firstOrNull;
    final next = pay == null ? here.firstOrNull : data.accounts[pay];
    repaid.add((category: c, paidBy: next));
  }
  repaid.sort((a, b) => compareNames(a.category.name, b.category.name));
  return AccountMovePlan(
    account: account,
    rows: rows,
    filedUnder: [
      for (final c in cats)
        if (hasOwn(c)) name(c),
    ],
    made: [
      for (final c in cats)
        if (!hasOwn(c)) name(c),
    ],
    repaid: repaid,
  );
}
