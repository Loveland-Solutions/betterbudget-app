// Finishing first-time setup (ADR 0004, "The first-time walkthrough", #475):
// what the budget uses of the money already in the accounts, the day the
// budget began, the Safety net's money, and that setup is done, in one write
// and one undo. The computer's setup and the phone's (#534) both call it.
import '../domain/budget.dart' show Budget, BudgetKeys;
import '../domain/budget_amounts.dart' show BudgetBegan, beganBy, budgetRows;
import '../domain/ledger.dart'
    show BudgetAmount, BudgetListKeys, dateKey, parseDateKey;
import '../domain/money.dart' show Currency;
import '../domain/pay.dart' show budgetPeriod;
import '../domain/readiness.dart' show mainCurrency;
import '../domain/setup.dart' show SetupKeys, WalkKeys;
import 'database.dart' show AppDatabase;

/// The undo and redo of a finished setup.
typedef SetupDone = ({
  Future<void> Function() undo,
  Future<void> Function() redo,
});

/// Ends setup in [db] as of [today]. [had] is what the budget uses of each
/// currency's money in the accounts, below zero when they're overdrawn
/// (#617); a currency in [follows] (All of it, or overdrawn) keeps
/// following the accounts from setup's balances' day as rows are added
/// before the budget began (#618), the others keep the amount. [emergency],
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
  // Followed only while the balances are from before the budget's first
  // day: from it on, the rows typed count in the periods themselves, and
  // following them too would count them twice (code review).
  final following = parseDateKey(asOf).isBefore(start)
      ? follows
      : const <Currency>{};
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
    if (fixCurrency) BudgetKeys.currency,
    for (final c in had.keys) ...[
      BudgetKeys.hadBefore(c),
      BudgetKeys.hadFrom(c),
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
      final follow = following.contains(e.key);
      await db.setPreference(
        own(BudgetKeys.hadBefore(e.key)),
        !follow && e.value != 0 ? '${e.value}' : null,
      );
      await db.setPreference(
        own(BudgetKeys.hadFrom(e.key)),
        follow ? asOf : null,
      );
    }
    await writeBegan(began);
    // Setup said where the budget starts: the first-period offer to start
    // next period instead isn't asked (it would leave Had before counted a
    // period late).
    await db.setPreference(own(BudgetKeys.keptStart), '1');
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
