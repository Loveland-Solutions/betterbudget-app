part of 'budget.dart';

/// A breakdown of one currency pool, in minor units. An unresolved reservation
/// is still deducted from the pool. Never publish a guessed bank balance.
class AccountFunding {
  AccountFunding._(
    this.accounts,
    this._sources,
    this.unresolved,
    this.unlinkedCards,
    this._free,
    this.complete,
  );

  final List<AccountInfo> accounts;
  Iterable<AccountInfo> get eligible => accounts.where((a) => !a.archived);
  final Set<int> unlinkedCards;
  final Map<int, int> _sources;
  final Set<int> unresolved;
  final Map<int, int> _free;
  final bool complete;

  int? sourceOf(int category) => _sources[category];
  int? leftIn(int account) => complete ? _free[account] : null;
  int? forCategory(int category) => complete ? _free[sourceOf(category)] : null;

  static AccountFunding _calculate(
    LedgerData data,
    BudgetPool pool,
    Map<int, EnvelopeLine> lines,
    DateTime start,
    DateTime end,
    DateTime? began,
    Map<int, int> cardPurchases,
    Map<int, int> reserved,
  ) {
    final currency = pool.currency;
    final accounts = data.balanceSheetAccounts
        .where((a) => Budget.counts(a, currency))
        .toList();
    // Archived balances still belong to the pool, but cannot back new plans.
    final open = accounts.where((a) => !a.archived).map((a) => a.id).toSet();
    final unlinked = <int>{};
    final free = {for (final a in accounts) a.id: 0};
    final sources = <int, int>{};
    final missing = <int>{};

    int? bank(int? id) {
      if (open.contains(id)) return id;
      if (id != null && data.accounts[id]?.isOwed != true) return null;
      if (id != null && data.accounts[id]?.isOwed == true) {
        final payment = Budget.loanCategory(data, id);
        final from = data.paidFrom[payment];
        if (from != null) return open.contains(from) ? from : null;
      }
      return open.length == 1 ? open.single : null;
    }

    for (final entry in lines.entries) {
      if (entry.value.currency != currency) continue;
      final from = bank(data.paidFrom[entry.key]);
      if (from != null) sources[entry.key] = from;
    }
    if (accounts.length == 1 &&
        open.isNotEmpty &&
        lines.keys.every(
          (id) => lines[id]!.currency != currency || sources.containsKey(id),
        )) {
      free[accounts.single.id] = pool.notAssigned;
      return AccountFunding._(accounts, sources, missing, unlinked, free, true);
    }
    // Match the period of the pool. A pre-#881 budget can start later
    // than the bank ledger. Only its counted money belongs here.
    final opening = hadAsOf(data.prefs, currency, began) != null;
    for (final txn in data.countedTxns) {
      if (txn.scheduled) continue;
      final day = dateOnly(txn.date);
      if (day.isAfter(end)) continue;
      final before = day.isBefore(began ?? start);
      if (!opening &&
          (before ||
              txn.entries.any(
                (e) =>
                    data.accounts[e.accountId]?.name ==
                        openingBalancesAccountName &&
                    data.accounts[e.accountId]?.type == AccountType.equity,
              ))) {
        continue;
      }
      // A same-currency transfer moves income even before the first assignment.
      if (began == null &&
          !txn.entries.every(
            (e) => e.currency == currency && free.containsKey(e.accountId),
          ) &&
          !txn.entries.any(
            (e) => data.accounts[e.accountId]?.type == AccountType.income,
          )) {
        continue;
      }
      // A positive, uncategorized receipt has not been accepted as income.
      var pending = before
          ? 0
          : txn.entries
                .where(
                  (e) =>
                      e.currency == currency &&
                      e.amount < 0 &&
                      data.accounts[e.accountId] != null &&
                      isUncategorized(data.accounts[e.accountId]!),
                )
                .fold<int>(0, (v, e) => v - e.amount);
      for (final e in txn.entries) {
        if (e.currency != currency || !free.containsKey(e.accountId)) continue;
        final withheld = min(pending, max(e.amount, 0));
        pending -= withheld;
        free[e.accountId] = free[e.accountId]! + e.amount - withheld;
      }
    }
    void needPayment(int card) {
      final id = Budget.loanCategory(data, card);
      if (id != null && lines[id]?.currency == currency) {
        missing.add(id);
      } else {
        unlinked.add(card);
      }
    }

    // Card spending has already consumed its category. Keep just the
    // unpaid post-start purchases at the bank that pays the card.
    for (final entry in cardPurchases.entries) {
      if (entry.value == 0 || data.accounts[entry.key]?.currency != currency) {
        continue;
      }
      final from = bank(entry.key);
      if (from != null) {
        free[from] = free[from]! - entry.value;
      } else {
        needPayment(entry.key);
      }
    }
    void hold(int category, int amount) {
      if (amount <= 0) return;
      final from = sources[category];
      if (from == null) {
        final payer = data.paidFrom[category];
        if (payer != null && data.accounts[payer]?.isOwed == true) {
          needPayment(payer);
        } else {
          missing.add(category);
        }
      } else {
        free[from] = free[from]! - amount;
      }
    }

    for (final e in lines.entries) {
      if (e.value.currency == currency) hold(e.key, e.value.left);
    }

    // The pool has already combined next payday's shares, bills and
    // later dated assignments. Attribute the same reservation only once.
    if (pool.later > 0) {
      final future = <int, int>{};
      for (final b in data.budgetAmounts) {
        if (lines[b.categoryId]?.currency != currency ||
            !dateOnly(b.date).isAfter(end)) {
          continue;
        }
        future[b.categoryId] = (future[b.categoryId] ?? 0) + b.amount;
      }
      final minimum = <int, int>{
        for (final e in reserved.entries)
          if (lines[e.key]?.currency == currency && e.value > 0) e.key: e.value,
      };
      final amounts = {...minimum};
      for (final entry in future.entries) {
        final id = entry.key;
        final extra = entry.value + min<int>(0, lines[id]!.left);
        amounts[id] = max(reserved[id] ?? 0, max(0, extra));
      }
      final total = amounts.values.fold<int>(0, (a, b) => a + b);
      if (minimum.values.fold<int>(0, (a, b) => a + b) == pool.later) {
        // A later reset can release other assignments. When the explicit
        // reserves explain the full deduction, their sources are known.
        minimum.forEach(hold);
      } else if (total == pool.later) {
        amounts.forEach(hold);
      } else {
        final ids = amounts.keys.where((id) => amounts[id]! > 0).toList();
        final banks = ids.map((id) => sources[id]).toSet();
        if (banks.length == 1 && ids.isNotEmpty) {
          hold(ids.first, pool.later);
        } else {
          for (final id in ids) {
            if (sources[id] == null) hold(id, amounts[id]!);
          }
        }
      }
    }
    final sum = free.values.fold<int>(0, (a, b) => a + b);
    return AccountFunding._(
      accounts,
      sources,
      missing,
      unlinked,
      free,
      missing.isEmpty && unlinked.isEmpty && sum == pool.notAssigned,
    );
  }
}
