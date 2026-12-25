// What Move to budget… will do, said before it does it (#685, ADR 0004
// "Move an account to another budget"): how many rows go with the account
// and what they spent under each category, which of those the other budget
// has already and which it will make, the rows from before the other budget
// began, the Income and the money moved between the two that changes sides,
// and which of the budget it leaves' categories were paid from it.

import 'budget.dart' show BudgetKeys, HadPart, hadInAccounts, isUncategorized;
import 'ledger.dart';
import 'money.dart';

/// One of the budget it leaves' categories that [AccountMovePlan.account]
/// paid, and the account that will pay it instead (null: none in its
/// currency is left there). [recurring]: it has a recurring payment, which
/// the window offers to move with the account.
typedef RepaidCategory = ({
  AccountInfo category,
  AccountInfo? paidBy,
  bool recurring,
});

/// A category the account's rows are in: what they spent there, in its
/// currency, and whether the other budget gets one made.
/// What a budget had before it began, as the move changes it (#719):
/// [held] is what the account held on [budget]'s first day. [typed] null:
/// the budget follows its accounts, so the figure moves by [held]; else
/// it is the figure typed in Settings, which stays.
typedef HadBeforeMove = ({int? budget, int held, int? typed});

typedef MovedCategory = ({
  String name,
  int rows,
  int amount,
  Currency currency,
  bool made,
});

class AccountMovePlan {
  const AccountMovePlan({
    required this.account,
    required this.rows,
    required this.categories,
    required this.repaid,
    this.income = 0,
    this.before,
    this.paymentsIn = 0,
    this.paymentsInAmount = 0,
    this.paymentsCategory,
    this.between = 0,
    this.betweenAmount = 0,
    this.had = const [],
    this.pays = 0,
    this.noPayLeft = false,
    this.onPayday = const [],
  });

  /// The paychecks set up to come into it, which count in the other budget
  /// from now on (owner's pick, 2026-12-04, #719: said, then moved);
  /// [noPayLeft]: the budget it leaves has no other. [onPayday]: that
  /// budget's recurring payments that come on one of those paydays.
  final int pays;
  final bool noPayLeft;
  final List<AccountInfo> onPayday;

  /// The budget it leaves, then the one it goes into, where the money it
  /// held changes Had before the budget, or would if it weren't typed.
  final List<HadBeforeMove> had;

  final AccountInfo account;

  /// Its rows (scheduled and deleted ones aside), every one of which moves.
  final int rows;

  /// The categories its rows are in, by name.
  final List<MovedCategory> categories;

  /// The budget it leaves' categories it paid.
  final List<RepaidCategory> repaid;

  /// The Income it received, in its currency: it counts in the other
  /// budget from now on.
  final int income;

  /// Its rows from before the other budget began, which count in neither
  /// until that budget starts earlier: how many, what they moved (in its
  /// currency), the day it began and the oldest row's day.
  final ({int rows, int amount, DateTime began, DateTime first})? before;

  /// Payments into it from the budget it leaves' accounts: spent there
  /// under [paymentsCategory] (the card's payment category), or with no
  /// category yet when it has none.
  final int paymentsIn;
  final int paymentsInAmount;
  final AccountInfo? paymentsCategory;

  /// Money it sends to the budget it leaves' accounts: spent in the other
  /// budget, with no category yet, and Income in the one it leaves.
  final int between;
  final int betweenAmount;
}

/// What moving [accountId] into budget [to] (null: the first) would do, as
/// [AppDatabase.moveAccountToBudget] does it.
AccountMovePlan accountMovePlan(LedgerData data, int accountId, int? to) {
  final account = data.accounts[accountId]!;
  final from = account.budgetId;
  final theirs = [
    for (final a in data.inBudget(to))
      if (a.type == AccountType.expense && !a.deleted && !a.archived) a,
  ];
  bool hasOwn(AccountInfo c) => theirs.any(
    (a) => isUncategorized(c)
        ? isUncategorized(a)
        : a.currency == c.currency &&
              a.name.trim().toLowerCase() == c.name.trim().toLowerCase(),
  );
  final began = DateTime.tryParse(
    data.viewOfBudget(to).prefs[BudgetKeys.began] ?? '',
  );
  final cardCategory =
      data.accounts[int.tryParse(
        data.prefs['${BudgetKeys.loanPrefix}$accountId'] ?? '',
      )];
  final paidUnder =
      account.isOwed &&
          cardCategory != null &&
          !cardCategory.deleted &&
          cardCategory.budgetId == from &&
          cardCategory.currency == account.currency
      ? cardCategory
      : null;

  var rows = 0, income = 0;
  var older = 0, olderAmount = 0;
  DateTime? first;
  var paymentsIn = 0, paymentsInAmount = 0, between = 0, betweenAmount = 0;
  // Categories whose recurring payment the move reschedules: their coming
  // bills on it go, rather than move (as the move does it).
  final rescheduled = {
    for (final c in data.inBudget(from))
      if (c.type == AccountType.expense &&
          !c.deleted &&
          data.plans[c.id] != null &&
          (data.paidFrom[c.id] == accountId ||
              data.plans[c.id]!.paidFrom == accountId))
        c.id,
  };
  final spent = <int, ({int rows, int amount})>{};
  for (final t in data.txns) {
    final own = t.entries.where((e) => e.accountId == accountId).firstOrNull;
    if (own == null) continue;
    if (t.scheduled) {
      // A scheduled row moves, and its category with it, unless it is
      // a recurring payment's bill the move reschedules.
      if (rescheduled.contains(t.planCategoryId)) continue;
      for (final e in t.entries) {
        final c = data.accounts[e.accountId];
        if (c == null || c.type != AccountType.expense || c.budgetId != from) {
          continue;
        }
        spent[c.id] ??= (rows: 0, amount: 0);
      }
      continue;
    }
    rows++;
    if (began != null && t.date.isBefore(began)) {
      older++;
      olderAmount += own.amount.abs();
      if (first == null || t.date.isBefore(first)) first = t.date;
    }
    for (final e in t.entries) {
      final c = data.accounts[e.accountId];
      if (c == null || e.accountId == accountId) continue;
      if (c.isIncome) {
        income -= e.amount;
      } else if (c.type == AccountType.expense && c.budgetId == from) {
        final was = spent[c.id] ?? (rows: 0, amount: 0);
        spent[c.id] = (rows: was.rows + 1, amount: was.amount + e.amount);
      } else if (c.isBalanceSheet &&
          c.budgetId != from &&
          c.budgetId != to &&
          own.amount < 0) {
        // Sent to a third budget: the category picked on the row goes
        // with it (#719).
        final picked =
            data.accounts[int.tryParse(data.prefs[spentAsKey(t.id)] ?? '')];
        if (picked != null &&
            picked.type == AccountType.expense &&
            picked.budgetId == from) {
          final was = spent[picked.id] ?? (rows: 0, amount: 0);
          spent[picked.id] = (
            rows: was.rows + 1,
            amount: was.amount - own.amount,
          );
        }
      } else if (c.isBalanceSheet && c.budgetId == from && !c.deleted) {
        if (e.amount < 0) {
          paymentsIn++;
          paymentsInAmount += own.amount;
        } else {
          between++;
          betweenAmount -= own.amount;
        }
      }
    }
  }
  final categories = [
    for (final MapEntry(:key, :value) in spent.entries)
      (
        name: data.accounts[key]!.name,
        rows: value.rows,
        amount: value.amount,
        currency: data.accounts[key]!.currency,
        made: !hasOwn(data.accounts[key]!),
      ),
  ]..sort((a, b) => compareNames(a.name, b.name));

  // The account that pays them next: the budget's first in the currency,
  // by its order, as the move picks it (the account pay goes into first).
  final repaid = <RepaidCategory>[];
  for (final c in data.inBudget(from)) {
    if (c.type != AccountType.expense || c.deleted) continue;
    final plan = data.plans[c.id];
    final pays =
        data.paidFrom[c.id] == accountId || plan?.paidFrom == accountId;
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
    final pay = [
      for (final p in [
        ...data.paySchedules,
      ]..sort((a, b) => a.id.compareTo(b.id)))
        if (here.any((a) => a.id == p.accountId)) p.accountId,
    ].firstOrNull;
    final next = pay == null ? here.firstOrNull : data.accounts[pay];
    repaid.add((category: c, paidBy: next, recurring: plan != null));
  }
  repaid.sort((a, b) => compareNames(a.category.name, b.category.name));
  final pays = [
    for (final p in data.paySchedules)
      if (p.accountId == accountId) p,
  ];
  return AccountMovePlan(
    account: account,
    rows: rows,
    categories: categories,
    repaid: repaid,
    income: income,
    before: older == 0 || began == null || first == null
        ? null
        : (rows: older, amount: olderAmount, began: began, first: first),
    paymentsIn: paymentsIn,
    paymentsInAmount: paymentsInAmount,
    paymentsCategory: paidUnder,
    between: between,
    betweenAmount: betweenAmount,
    had: [
      for (final b in [from, to]) ?_hadBefore(data, account, b),
    ],
    pays: pays.length,
    noPayLeft:
        pays.isNotEmpty &&
        !data.paySchedules.any(
          (p) =>
              p.accountId != accountId &&
              data.accounts[p.accountId]?.budgetId == from,
        ),
    onPayday: [
      for (final c in data.inBudget(from))
        if (c.type == AccountType.expense &&
            !c.deleted &&
            pays.any((p) => p.id == data.plans[c.id]?.payScheduleId))
          c,
    ]..sort((a, b) => compareNames(a.name, b.name)),
  );
}

/// What [account] held when budget [budget] began, as Had before the
/// budget counts it (`hadBeforeOf`): a bank or cash account only. When the
/// figure follows the accounts, what it goes up or down by; else what the
/// account held the day before, beside the amount typed. Null when it held
/// nothing then, or the budget has no such figure.
HadBeforeMove? _hadBefore(LedgerData data, AccountInfo account, int? budget) {
  if (account.type != AccountType.asset) return null;
  final view = data.viewOfBudget(budget);
  final prefs = view.prefs;
  final c = account.currency;
  final began = DateTime.tryParse(
    prefs[BudgetKeys.beganIn(c)] ?? prefs[BudgetKeys.began] ?? '',
  );
  final typed = int.tryParse(prefs[BudgetKeys.hadBefore(c)] ?? '');
  int held(DateTime asOf) =>
      hadInAccounts(data, {account.id}, asOf: asOf, began: began);
  if (prefs[BudgetKeys.hadFrom(c)] case final String from) {
    final h = held(parseDateKey(from));
    return h == 0 ? null : (budget: budget, held: h, typed: null);
  }
  if (HadPart.of(prefs[BudgetKeys.hadOf(c)], typed) case final part?) {
    // Some of it: the figure moves by what's left once what was kept out
    // of it still is.
    final all = hadInAccounts(
      view,
      {
        for (final a in view.accounts.values)
          if (!a.deleted && a.type == AccountType.asset && a.currency == c)
            a.id,
      },
      asOf: part.asOf,
      began: began,
    );
    final h = held(part.asOf);
    final moved = budget == account.budgetId
        ? part.partOf(all) - part.partOf(all - h)
        : part.partOf(all + h) - part.partOf(all);
    return moved == 0 ? null : (budget: budget, held: moved, typed: null);
  }
  if (typed == null || began == null) return null;
  final h = held(DateTime(began.year, began.month, began.day - 1));
  return h == 0 ? null : (budget: budget, held: h, typed: typed);
}

/// What Move to budget…'s window hands back: the budget, the recurring
/// payments that go with the account, and the day to start that budget on
/// instead (null: its own).
typedef AccountMoveChoice = ({
  BudgetInfo to,
  Set<int> plansWith,
  DateTime? startOn,
});
