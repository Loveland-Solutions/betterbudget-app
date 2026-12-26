// Finishing first-time setup (ADR 0004, "The first-time walkthrough", #475):
// what the budget uses of the money already in the accounts, the day the
// budget began, the Safety net, and that setup is done, in one write and one
// undo. The computer's setup and the phone's (#534) both call it.
import 'package:drift/drift.dart' show Variable;

import '../domain/budget.dart' show Budget, BudgetKeys, hadOf;
import '../domain/budget_amounts.dart' show BudgetBegan, beganBy;
import '../domain/ledger.dart';
import '../domain/money.dart' show Currency;
import '../domain/pay.dart' show budgetPeriod;
import '../domain/readiness.dart' show ReadyKeys, isSafetyNet;
import '../domain/setup.dart' show SetupKeys, WalkKeys, inSetup, setupHeld;
import 'database.dart' show AppDatabase, OwnChanges;

/// The undo and redo of a finished setup.
typedef SetupDone = ({
  Future<void> Function() undo,
  Future<void> Function() redo,
});

/// Ends setup in [db] as of [today]. The budget uses all of the money in the
/// accounts (owner, 2026-12-26: "Every dollar has a job. If they don't want
/// it in some category, then they should move it to savings"), below zero
/// when they're overdrawn (#617), and follows them from setup's balances'
/// day as rows are added before the budget began (#618) or come out of the
/// opening balances (#881). The first budget gets its Safety net, called
/// [safetyNetName], in [saveIn] (the currency picked on Accounts, #616; else
/// the budget's own), and Budget's first step asks what to put in it.
/// [saveIn] picked becomes the budget's own currency. The Safety net, once
/// made, is kept on undo: there is only ever one. Throws what the ledger
/// refuses; nothing of the finish is then written. [budget] is the budget
/// being set up (null: the first; #675): its accounts, under its own keys.
Future<SetupDone> finishSetup(
  AppDatabase db, {
  int? budget,
  required DateTime today,
  required String safetyNetName,
  Currency? saveIn,
}) async {
  String own(String key) => BudgetListKeys.own(key, budget);
  var data = (await db.loadLedger()).viewOfBudget(budget);
  final asOf = data.prefs[SetupKeys.date] ?? dateKey(today);
  final period = budgetPeriod(today, data.periodSchedule);
  final start = period.start;
  final held = setupHeld(data).keys.toList();
  // The currency picked is the budget's own, fixed here as the first
  // amount would fix it.
  final fixCurrency =
      saveIn != null && data.prefs[BudgetKeys.currency] != saveIn.code;
  // Asked on Budget while there's money it could be about; the Safety net,
  // and Savings, are the first budget's only.
  final main = saveIn ?? Budget.currencyOf(data);
  final asksEmergency = budget == null && (setupHeld(data)[main] ?? 0) > 0;
  // It begins in its own currency with nothing in the accounts too, or money
  // that comes later would be left out until something is assigned.
  final using = {...held, main};
  final keys = [
    SetupKeys.done,
    WalkKeys.started,
    WalkKeys.asksEmergency,
    BudgetKeys.keptStart,
    BudgetKeys.hadAll,
    if (fixCurrency) BudgetKeys.currency,
    for (final c in held) ...[BudgetKeys.hadBefore(c), BudgetKeys.hadFrom(c)],
  ];
  final old = {for (final k in keys) own(k): data.prefs[k]};
  var began = beganBy(data, start, using);

  Future<void> writeBegan(List<BudgetBegan> began, {bool back = false}) async {
    for (final b in began) {
      await db.setPreference(b.key, back ? b.was : b.now);
      if (b.currency != null) {
        await db.setPreference(b.currencyKey, back ? null : b.currency);
      }
    }
  }

  // All of it or none of it: a half-written finish would leave Had before
  // and the day it began with nothing to undo them (code review).
  Future<void> write() => db.transaction(() async {
    if (fixCurrency) {
      await db.setPreference(own(BudgetKeys.currency), saveIn.code);
    }
    for (final c in held) {
      await db.setPreference(own(BudgetKeys.hadBefore(c)), null);
      await db.setPreference(own(BudgetKeys.hadFrom(c)), asOf);
    }
    await writeBegan(began);
    // Setup said where the budget starts: the first-period offer to start
    // next period instead isn't asked (it would leave Had before counted a
    // period late).
    await db.setPreference(own(BudgetKeys.keptStart), '1');
    await db.setPreference(own(BudgetKeys.hadAll), '1');
    // The Budget page walks a ledger set up from now on through its first
    // steps (#475); one set up before is never walked.
    await db.setPreference(own(WalkKeys.started), dateKey(today));
    if (asksEmergency) {
      await db.setPreference(own(WalkKeys.asksEmergency), '1');
    }
    await db.setPreference(own(SetupKeys.done), '1');
  });

  try {
    // Written first, so the day the budget began is worked out in its
    // own currency; taken back with the rest if the finish fails.
    if (fixCurrency) {
      await db.setPreference(own(BudgetKeys.currency), saveIn.code);
      data = (await db.loadLedger()).viewOfBudget(budget);
      began = beganBy(data, start, using);
    }
    // Built in, as Income is: there from the first look at Budget, on a
    // phone with no computer too.
    if (budget == null) {
      await ensureSafetyNet(db, data, safetyNetName, currency: saveIn);
    }
    await write();
  } catch (_) {
    if (fixCurrency) {
      await db.setPreference(
        own(BudgetKeys.currency),
        old[own(BudgetKeys.currency)],
      );
    }
    rethrow;
  }
  return (
    undo: () async {
      await writeBegan(began, back: true);
      for (final e in old.entries) {
        await db.setPreference(e.key, e.value);
      }
    },
    redo: write,
  );
}

/// Makes the Safety net, called [name], where [data] (the whole ledger, or
/// the first budget's) has none: it is built in (ADR 0004 "Four Savings
/// steps"). A category the person made for it under an older version, or one
/// already called that, becomes it. In [currency], else the budget's own: the
/// one setup was told is saved in (#616), or the one most accounts are in.
Future<void> ensureSafetyNet(
  AppDatabase db,
  LedgerData data,
  String name, {
  Currency? currency,
}) async {
  if (data.accounts.values.where(isSafetyNet).firstOrNull case final net?) {
    // Kept when setup was undone: in the currency picked now, while nothing
    // is in it.
    if (currency != null &&
        net.currency != currency &&
        !data.budgetAmounts.any((b) => b.categoryId == net.id) &&
        !data.txns.any((t) => t.entries.any((e) => e.accountId == net.id))) {
      await db.setCategoryMoney(net.id, currency: currency, paidFrom: null);
    }
    return;
  }
  bool own(AccountInfo? a) =>
      a != null && a.type == AccountType.expense && !a.deleted;
  final made =
      data.accounts[int.tryParse(data.prefs[ReadyKeys.fundCategories] ?? '')];
  final named = data.accounts.values
      .where((a) => own(a) && sameName(a.name, name))
      .firstOrNull;
  await db.safetyNetCategory(
    name: name,
    currency: currency ?? Budget.currencyOf(data.viewOfBudget(null)),
    adopt: own(made) ? made!.id : named?.id,
  );
}

/// What [correctHadBefore] made of a budget's Left to assign in [currency].
/// [twice]: an earlier version counted the difference twice; else it left
/// money in the accounts out, or had a figure typed. [budget] is whose, when
/// the ledger has several.
typedef HadCorrected = ({
  Currency currency,
  bool twice,
  int leftWas,
  int leftNow,
  BudgetInfo? budget,
});

/// Once per budget: from here on it uses all of the money in its bank and
/// cash accounts ([BudgetKeys.hadAll]; owner, 2026-12-26), as one set up now
/// does. An earlier version kept an amount, setup's or typed in Settings,
/// which rows a bank file brought out of an opening balance were counted in
/// and again as rows (#881), and left out an account added after setup.
/// Returns what changed in [today]'s period, to be said: it is done without
/// asking (owner, 2026-12-26: "then don't ask. Just fix it").
Future<List<HadCorrected>> correctHadBefore(
  AppDatabase db,
  DateTime today,
) => db.transaction(() async {
  // The whole ledger is read only while a budget waits to be looked at:
  // this runs at every launch, before the first page. The first budget may
  // be from before there was a setup; every other has had one.
  final waits = await db
      .customSelect(
        'SELECT 1 WHERE (EXISTS (SELECT 1 FROM accounts) AND NOT EXISTS '
        '(SELECT 1 FROM preferences WHERE key = ?3)) '
        'OR EXISTS (SELECT 1 FROM preferences d WHERE d.key LIKE ?2 '
        'AND NOT EXISTS (SELECT 1 FROM preferences o '
        'WHERE o.key = REPLACE(d.key, ?1, ?3)))',
        variables: [
          Variable.withString(SetupKeys.done),
          Variable.withString('budgets.%.${SetupKeys.done}'),
          Variable.withString(BudgetKeys.hadAll),
        ],
      )
      .get();
  if (waits.isEmpty) return const [];
  final data = await db.loadLedger();
  final changed = <HadCorrected>[];
  for (final b in data.budgets) {
    final view = data.viewOfBudget(b.id);
    final prefs = view.prefs;
    // One still in setup is looked at once it's through.
    if (prefs[BudgetKeys.hadAll] != null || inSetup(view)) continue;
    Future<void> write(String key, String? value) =>
        db.setPreference(BudgetListKeys.own(key, b.id), value);
    await write(BudgetKeys.hadAll, '1');
    // Setup keeps the balances' day; unset, it was the day it ended.
    final day = prefs[SetupKeys.date] ?? prefs[WalkKeys.started];
    // Set up with nothing in its accounts, and nothing assigned since: it
    // never began, so what came in later was left out.
    String? begins;
    if (prefs[SetupKeys.done] != null &&
        day != null &&
        prefs[BudgetKeys.began] == null &&
        view.budgetAmounts.isEmpty) {
      final start = budgetPeriod(parseDateKey(day), view.periodSchedule).start;
      for (final x in beganBy(view, start, [Budget.currencyOf(view)])) {
        begins = x.now;
        await db.setPreference(x.key, x.now);
        if (x.currency != null) {
          await db.setPreference(x.currencyKey, x.currency);
        }
      }
    }
    final twice = <Currency>{};
    for (final c in Currency.values) {
      final kept =
          prefs[BudgetKeys.beganIn(c)] ?? prefs[BudgetKeys.began] ?? begins;
      final typed = int.tryParse(prefs[BudgetKeys.hadBefore(c)] ?? '');
      if (typed != null) await write(BudgetKeys.hadBefore(c), null);
      if (kept == null || prefs[BudgetKeys.hadFrom(c)] != null) continue;
      final began = parseDateKey(kept);
      final asOf = day == null
          ? DateTime(began.year, began.month, began.day - 1)
          : parseDateKey(day);
      // Written out, so a computer still on an older version follows the
      // accounts too.
      await write(BudgetKeys.hadFrom(c), dateKey(asOf));
      if (typed != null &&
          typed != 0 &&
          day != null &&
          !asOf.isBefore(began) &&
          (typed == _heldAtSetup(view, c, asOf) ||
              typed == _heldOn(view, c, asOf))) {
        twice.add(c);
      }
    }
    final after = (await db.loadLedger()).viewOfBudget(b.id);
    final period = budgetPeriod(today, view.periodSchedule);
    Map<Currency, int> left(LedgerData data) => {
      for (final p in Budget.of(
        data,
        start: period.start,
        end: period.end,
        today: today,
      ).pools)
        p.currency: p.notAssigned,
    };
    final was = left(view), now = left(after);
    for (final MapEntry(key: c, value: leftNow) in now.entries) {
      final leftWas = was[c] ?? 0;
      if (leftNow == leftWas) continue;
      final kept =
          after.prefs[BudgetKeys.beganIn(c)] ?? after.prefs[BudgetKeys.began];
      changed.add((
        currency: c,
        twice:
            twice.contains(c) &&
            hadOf(
              after,
              c,
              kept == null ? null : parseDateKey(kept),
            ).added.isEmpty,
        leftWas: leftWas,
        leftNow: leftNow,
        budget: data.budgets.length > 1 ? b : null,
      ));
    }
  }
  return changed;
});

/// [correctHadBefore] on a ledger just restored, whose restore wrote
/// [changes] (null: it was put in whole): what the restore's undo takes
/// back, with the correction's own writes, or a figure typed before the
/// restore wouldn't come back.
Future<OwnChanges?> correctRestored(
  AppDatabase db,
  OwnChanges? changes,
  DateTime today,
) async {
  final from = await db.lastChangeSeq();
  await correctHadBefore(db, today);
  return changes == null ? null : [...changes, ...await db.changesSince(from)];
}

Iterable<AccountInfo> _bankAndCash(LedgerData data, Currency c) => data
    .accounts
    .values
    .where((a) => !a.deleted && a.type == AccountType.asset && a.currency == c);

/// What the bank and cash accounts in [c] held when setup ended, with
/// balances from [asOf]: an opening balance from that day as it was before
/// any row came out of it, whatever was typed on the day since; an account
/// that started earlier, by its rows. One added after setup isn't in it.
int _heldAtSetup(LedgerData data, Currency c, DateTime asOf) {
  var sum = 0;
  for (final a in _bankAndCash(data, c)) {
    // Started where a bank file does, with the balance it stood for kept
    // apart (#700).
    if (statedBalance(data.prefs[statedBalanceKey(a.id)]) case final s?
        when s.day == asOf) {
      sum += s.amount;
      continue;
    }
    final o = data
        .registerFor(a.id)
        .posted
        .where(
          (r) =>
              r.kind == RowKind.opening &&
              r.equity == AppEquity.openingBalances,
        )
        .firstOrNull;
    final day = o == null
        ? null
        : openingAsOf(
            data.prefs[openingAsOfKey(a.id)],
            o.txnId,
            dateOnly(o.date),
          );
    if (o == null || day!.isBefore(asOf)) {
      sum += _through(data, {a.id}, asOf);
    } else if (day == asOf) {
      final taken = openingTaken(data.prefs[openingTakenKey(a.id)], o.txnId);
      sum += o.amount + taken.values.fold(0, (s, v) => s + v);
    }
  }
  return sum;
}

/// What the bank and cash accounts in [c] held at the end of [day].
int _heldOn(LedgerData data, Currency c, DateTime day) =>
    _through(data, {for (final a in _bankAndCash(data, c)) a.id}, day);

int _through(LedgerData data, Set<int> accounts, DateTime day) {
  var sum = 0;
  for (final t in data.txns) {
    if (t.scheduled || dateOnly(t.date).isAfter(day)) continue;
    for (final e in t.entries) {
      if (accounts.contains(e.accountId)) sum += e.amount;
    }
  }
  return sum;
}

/// Splits the moves between currencies still scheduled in a ledger just
/// restored ([AppDatabase.unlinkScheduledExchanges]), with its own writes
/// added to [changes] as [correctRestored] does, so the restore's undo
/// takes them back too. Before anything else is scheduled.
Future<OwnChanges?> unlinkRestored(AppDatabase db, OwnChanges? changes) async {
  final from = await db.lastChangeSeq();
  await db.unlinkScheduledExchanges();
  return changes == null ? null : [...changes, ...await db.changesSince(from)];
}
