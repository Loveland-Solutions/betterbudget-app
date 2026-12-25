// Finishing first-time setup (ADR 0004, "The first-time walkthrough", #475):
// what the budget uses of the money already in the accounts, the day the
// budget began, the Safety net's money, and that setup is done, in one write
// and one undo. The computer's setup and the phone's (#534) both call it.
import 'package:drift/drift.dart' show Variable;

import '../domain/budget.dart' show Budget, BudgetKeys, HadPart, hadBeforeOf;
import '../domain/budget_amounts.dart' show BudgetBegan, beganBy, budgetRows;
import '../domain/ledger.dart';
import '../domain/money.dart' show Currency;
import '../domain/pay.dart' show budgetPeriod;
import '../domain/readiness.dart' show mainCurrency;
import '../domain/setup.dart' show SetupKeys, WalkKeys, setupHeld;
import 'database.dart' show AppDatabase, OwnChanges;

/// The undo and redo of a finished setup.
typedef SetupDone = ({
  Future<void> Function() undo,
  Future<void> Function() redo,
});

/// Ends setup in [db] as of [today]. [had] is what the budget uses of each
/// currency's money in the accounts, below zero when they're overdrawn
/// (#617); a currency in [follows] (All of it, or overdrawn) keeps
/// following the accounts from setup's balances' day as rows are added
/// before the budget began (#618) or come out of the opening balances
/// (#881). The others keep the amount, which only rows out of the opening
/// balances change, when setup's balances are from inside the budget's
/// first period (#881). [emergency],
/// in [saveIn] (the currency picked on Money you have, #616; else the one
/// most accounts are in), is assigned to the Safety net, made as
/// [safetyNetName] when there is none; [saveIn] picked becomes the budget's
/// own currency. The Safety net, once made, is kept on undo: there is only
/// ever one. Throws what the ledger refuses; nothing of the finish is then
/// written. [budget] is the budget being set up (null: the first; #675):
/// its accounts, under its own keys.
Future<SetupDone> finishSetup(
  AppDatabase db, {
  int? budget,
  required Map<Currency, int> had,
  required int emergency,
  required DateTime today,
  required String safetyNetName,
  Set<Currency> follows = const {},
  Currency? saveIn,
}) async {
  String own(String key) => BudgetListKeys.own(key, budget);
  var data = (await db.loadLedger()).viewOfBudget(budget);
  final asOf = data.prefs[SetupKeys.date] ?? dateKey(today);
  final period = budgetPeriod(today, data.periodSchedule);
  final start = period.start, end = period.end;
  final main = saveIn ?? mainCurrency(data);
  // An amount out of balances from inside the first period is kept with
  // what it was part of: a bank file's rows for the days before, out of the
  // opening balance, count in the period and must come off it (#881).
  final asOfDay = parseDateKey(asOf);
  final held = setupHeld(data);
  final parts = {
    if (!asOfDay.isBefore(start))
      for (final e in had.entries)
        if (e.value != 0 && !follows.contains(e.key))
          e.key: HadPart(asOf: asOfDay, held: held[e.key] ?? 0, used: e.value),
  };
  // The currency picked is the budget's own, fixed here as the first
  // amount would fix it.
  final fixCurrency =
      saveIn != null && data.prefs[BudgetKeys.currency] != saveIn.code;
  final using = {
    for (final e in had.entries)
      if (e.value != 0) e.key,
    if (emergency > 0) main,
  };
  final keys = [
    SetupKeys.done,
    WalkKeys.started,
    BudgetKeys.keptStart,
    BudgetKeys.hadOnce,
    if (fixCurrency) BudgetKeys.currency,
    for (final c in had.keys) ...[
      BudgetKeys.hadBefore(c),
      BudgetKeys.hadFrom(c),
      BudgetKeys.hadOf(c),
    ],
  ];
  final old = {for (final k in keys) own(k): data.prefs[k]};
  var began = beganBy(data, start, using);
  int? net;
  var before = const <BudgetAmount>[];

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
    for (final e in had.entries) {
      final follow = follows.contains(e.key);
      await db.setPreference(
        own(BudgetKeys.hadBefore(e.key)),
        !follow && e.value != 0 ? '${e.value}' : null,
      );
      await db.setPreference(
        own(BudgetKeys.hadFrom(e.key)),
        follow ? asOf : null,
      );
      await db.setPreference(own(BudgetKeys.hadOf(e.key)), parts[e.key]?.value);
    }
    await writeBegan(began);
    // Setup said where the budget starts: the first-period offer to start
    // next period instead isn't asked (it would leave Had before counted a
    // period late).
    await db.setPreference(own(BudgetKeys.keptStart), '1');
    await db.setPreference(own(BudgetKeys.hadOnce), '1');
    if (net case final id?) {
      final fresh = (await db.loadLedger()).viewOfBudget(budget);
      final c = fresh.accounts[id]!;
      final rows = budgetRows(
        fresh,
        Budget.of(fresh, start: start, end: end, today: today),
        c,
        period,
        emergency,
        today: today,
      );
      before = await db.setBudgetAmount(id, start, end, emergency, rows: rows);
    }
    // The Budget page walks a ledger set up from now on through its first
    // steps (#475); one set up before is never walked.
    await db.setPreference(own(WalkKeys.started), dateKey(today));
    await db.setPreference(own(SetupKeys.done), '1');
  });

  // Built in, as Income is; made here rather than after setup, since its
  // money is assigned now.
  try {
    // Written first, so the day the budget began is worked out in its
    // own currency; taken back with the rest if the finish fails.
    if (fixCurrency) {
      await db.setPreference(own(BudgetKeys.currency), saveIn.code);
      data = (await db.loadLedger()).viewOfBudget(budget);
      began = beganBy(data, start, using);
    }
    if (emergency > 0) {
      net = await db.safetyNetCategory(name: safetyNetName, currency: main);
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
      if (net case final id?) {
        await db.restoreBudgetAmounts(id, start, end, before);
      }
      await writeBegan(began, back: true);
      for (final e in old.entries) {
        await db.setPreference(e.key, e.value);
      }
    },
    redo: write,
  );
}

/// A figure [correctHadBefore] put right: what Had before the budget was in
/// [currency], and is, and what that made of the period's Left to assign
/// ([leftWas], [leftNow]), which is the figure people see. [budget] is
/// whose, when the ledger has several.
typedef HadCorrected = ({
  Currency currency,
  int was,
  int now,
  int leftWas,
  int leftNow,
  BudgetInfo? budget,
});

/// Once per budget: an earlier version kept what the budget had as an
/// amount when setup's balances were from inside the budget's first period,
/// so rows a bank file (or Take it out of the opening balance) brought out
/// of the opening balance were counted in it and again as rows (#881). It
/// follows the accounts from here on, as a setup finished now. Only a
/// figure that is still setup's own is changed: another, typed in Settings
/// since, stays as typed. Returns the figures that changed, with what is
/// left to assign in [today]'s period. Done without asking, and said
/// (owner, 2026-12-26: "then don't ask. Just fix it").
Future<List<HadCorrected>> correctHadBefore(
  AppDatabase db,
  DateTime today,
) => db.transaction(() async {
  // The whole ledger is read only while a budget waits to be looked at:
  // this runs at every launch, before the first page.
  final waits = await db
      .customSelect(
        'SELECT 1 FROM preferences d WHERE (d.key = ?1 OR d.key LIKE ?2) '
        'AND NOT EXISTS (SELECT 1 FROM preferences o '
        'WHERE o.key = REPLACE(d.key, ?1, ?3)) LIMIT 1',
        variables: [
          Variable.withString(SetupKeys.done),
          Variable.withString('budgets.%.${SetupKeys.done}'),
          Variable.withString(BudgetKeys.hadOnce),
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
    if (prefs[SetupKeys.done] == null || prefs[BudgetKeys.hadOnce] != null) {
      continue;
    }
    Future<void> write(String key, String? value) =>
        db.setPreference(BudgetListKeys.own(key, b.id), value);
    await write(BudgetKeys.hadOnce, '1');
    // Setup keeps the balances' day; unset, it was the day it ended.
    final day = prefs[SetupKeys.date] ?? prefs[WalkKeys.started];
    if (day == null) continue;
    final asOf = parseDateKey(day);
    for (final c in Currency.values) {
      final kept = prefs[BudgetKeys.beganIn(c)] ?? prefs[BudgetKeys.began];
      final typed = int.tryParse(prefs[BudgetKeys.hadBefore(c)] ?? '');
      if (kept == null || typed == null || typed == 0) continue;
      final began = parseDateKey(kept);
      if (prefs[BudgetKeys.hadFrom(c)] != null ||
          prefs[BudgetKeys.hadOf(c)] != null ||
          asOf.isBefore(began)) {
        continue;
      }
      final before = (await db.loadLedger()).viewOfBudget(b.id);
      final held = _heldAtSetup(view, c, asOf);
      final choice = prefs[SetupKeys.had(c)];
      final all = typed < 0 || choice == null || choice == SetupKeys.hadAll;
      if (all && (typed == held || typed == _heldOn(view, c, asOf))) {
        await write(BudgetKeys.hadBefore(c), null);
        await write(BudgetKeys.hadFrom(c), dateKey(asOf));
      } else if (!all && choice == '$typed') {
        await write(
          BudgetKeys.hadOf(c),
          HadPart(asOf: asOf, held: held, used: typed).value,
        );
      } else {
        continue;
      }
      final after = (await db.loadLedger()).viewOfBudget(b.id);
      final had = hadBeforeOf(after, c, began) ?? 0;
      if (had != typed) {
        final period = budgetPeriod(today, view.periodSchedule);
        int left(LedgerData data) => Budget.of(
          data,
          start: period.start,
          end: period.end,
          today: today,
        ).pools.where((p) => p.currency == c).fold(0, (s, p) => p.notAssigned);
        changed.add((
          currency: c,
          was: typed,
          now: had,
          leftWas: left(before),
          leftNow: left(after),
          budget: data.budgets.length > 1 ? b : null,
        ));
      }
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
