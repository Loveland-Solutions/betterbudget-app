// Had before the budget when setup's balances are from inside the budget's
// first period (#881): what the opening balance counted and now stands as
// rows of its own is counted once, by an import, by a row typed and taken
// out of it, and in a ledger an earlier version left counting it twice.
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/setup_finish.dart';
import 'package:betterbudget/domain/account_move.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/data/import_figures.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/setup.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:betterbudget/l10n/app_localizations.dart';
import 'package:betterbudget/ui/data_words.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const c = Currency.mnt;
  final today = DateTime(2026, 11, 3);
  final began = DateTime(2026, 11, 1);

  late AppDatabase db;
  late int bank, income, food;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bank = await db.createAccount(name: 'Khan', type: AccountType.asset);
    income = await db.incomeCategory();
    food = await db.createAccount(name: 'Food', type: AccountType.expense);
    await db.setPreference(SetupKeys.date, dateKey(today));
    await db.setPreference(BudgetKeys.currency, c.code);
  });
  tearDown(() => db.close());

  Future<void> opening([int balance = 80000000]) =>
      db.postOpeningBalance(accountId: bank, date: today, balance: balance);

  /// Setup finished using [used] of what the accounts hold, or all of it.
  Future<SetupDone> finish({int? used, int? budget}) async {
    final data = (await db.loadLedger()).viewOfBudget(budget);
    final held = setupHeld(data)[c] ?? 0;
    if (used != null) {
      await db.setPreference(
        BudgetListKeys.own(SetupKeys.had(c), budget),
        '$used',
      );
    }
    return finishSetup(
      db,
      budget: budget,
      had: {c: used ?? held},
      emergency: 0,
      today: today,
      safetyNetName: 'Safety net',
      follows: {if (used == null) c},
    );
  }

  /// As an earlier version finished it: an amount, whatever comes later.
  Future<void> finishedBefore(int had, {String? choice}) async {
    await db.setPreference(BudgetKeys.hadBefore(c), '$had');
    await db.setPreference(SetupKeys.had(c), choice);
    await db.setPreference(BudgetKeys.began, dateKey(began));
    await db.setPreference(SetupKeys.done, '1');
  }

  Future<int> typed(int amount, int day, int category) => db.postSimple(
    accountId: bank,
    date: DateTime(2026, 11, day),
    today: today,
    payee: 'Row',
    counterAccountId: category,
    amount: amount,
  );

  Future<OpeningTake?> takeOut(int row, int amount, int day) =>
      db.takeOutOfOpening(
        accountId: bank,
        date: DateTime(2026, 11, day),
        amount: amount,
        rowId: row,
      );

  /// The bank's file for Nov 1 to 3, ₮500,000 of pay and ₮100,000 spent,
  /// with the import window's own answer: the balance goes before it.
  Future<ImportRecord> import() async {
    final rows = [
      ImportRow(
        sourceRow: 1,
        date: DateTime(2026, 11, 1),
        amount: 50000000,
        payee: 'Pay',
      ),
      ImportRow(
        sourceRow: 2,
        date: DateTime(2026, 11, 2),
        amount: -10000000,
        payee: 'Shop',
      ),
    ];
    final plan = await db.planImport(bank, rows, importKeys(bank, rows));
    final held = heldByOpening(plan)!;
    final done = await db.applyImport(
      accountId: bank,
      plan: plan.rows,
      uncategorizedNames: ['Not categorized'],
      moveOpening: (date: held.date, amount: held.amount),
    );
    // The pay is filed under Income, as the person does next; until then
    // it isn't counted at all.
    await db.customStatement(
      'UPDATE entries SET account_id = ? WHERE amount_minor = -50000000 '
      'AND transaction_id IN (SELECT transaction_id FROM entries '
      'WHERE account_id = ? AND amount_minor = 50000000)',
      [income, bank],
    );
    return done;
  }

  Future<LedgerData> load() => db.loadLedger();

  Future<BudgetPool> pool({int? budget}) async => Budget.of(
    (await load()).viewOfBudget(budget),
    start: began,
    end: DateTime(2026, 11, 30),
    today: today,
  ).pools.singleWhere((p) => p.currency == c);

  test('a bank file for the days before setup counts once', () async {
    await opening();
    await finish();
    expect((await pool()).notAssigned, 80000000);
    final done = await import();
    expect((await load()).balanceOf(bank), 80000000);
    var p = await pool();
    expect(p.hadBefore, 40000000);
    expect(p.notAssigned, 80000000);
    await db.undoImport(done);
    p = await pool();
    expect((p.hadBefore, p.notAssigned), (80000000, 80000000));
    await db.redoImport(done, bank);
    expect((await pool()).notAssigned, 80000000);
  });

  test('Settings shows all of the money as the budget counts it', () async {
    await opening();
    await finish();
    await import();
    expect(hadShown(await load(), c, began), 40000000);
  });

  test('what the app corrected is said as Left to assign, in both '
      'languages', () {
    final en = lookupWords(const Locale('en'));
    HadCorrected fixed(int was, int now, {BudgetInfo? budget}) => (
      currency: c,
      was: 0,
      now: 0,
      leftWas: was,
      leftNow: now,
      budget: budget,
    );
    expect(
      hadCorrectedLabel(en, [fixed(120000000, 80000000)]),
      'A mistake in BetterBudget counted ₮400,000 twice. You have ₮800,000 '
      'left to assign, not ₮1,200,000.',
    );
    expect(
      hadCorrectedLabel(en, [fixed(30000000, -10000000)]),
      'A mistake in BetterBudget counted ₮400,000 twice. Your budget is '
      'over-allocated by ₮100,000.',
    );
    expect(
      hadCorrectedLabel(en, [fixed(70000000, 80000000)]),
      'A mistake in BetterBudget took off ₮100,000 twice. You have ₮800,000 '
      'left to assign, not ₮700,000.',
    );
    expect(hadCorrectedLabel(en, [fixed(80000000, 80000000)]), isNull);
    expect(
      hadCorrectedLabel(lookupWords(const Locale('mn')), [
        fixed(120000000, 80000000),
      ]),
      contains('₮1,200,000'),
    );
  });

  test('a row typed and taken out of the opening balance counts once, and '
      'its undo puts it back', () async {
    await opening();
    await finish();
    final row = await typed(50000000, 2, income);
    final take = await takeOut(row, 50000000, 2);
    var p = await pool();
    expect((p.hadBefore, p.income), (30000000, 50000000));
    expect(p.notAssigned, 80000000);
    await db.redoTakeOutOfOpening(bank, take!, back: true);
    expect((await pool()).hadBefore, 80000000);
  });

  test('some of the money used stays that much, whatever comes out of the '
      'opening balance', () async {
    await opening();
    await finish(used: 50000000);
    expect((await pool()).notAssigned, 50000000);
    final done = await import();
    var p = await pool();
    // ₮400,000 at the start, ₮300,000 of it kept out, and ₮400,000 more
    // came in than went out.
    expect((p.hadBefore, p.notAssigned), (10000000, 50000000));
    // Settings keeps the amount picked (owner, 2026-12-25).
    expect(hadShown(await load(), c, began), 50000000);
    // One typed there since is that figure, in both.
    final of = await db.preference(BudgetKeys.hadOf(c));
    await db.setPreference(BudgetKeys.hadBefore(c), '20000000');
    await db.setPreference(BudgetKeys.hadOf(c), null);
    expect(hadShown(await load(), c, began), 20000000);
    expect((await pool()).hadBefore, 20000000);
    await db.setPreference(BudgetKeys.hadBefore(c), '50000000');
    await db.setPreference(BudgetKeys.hadOf(c), of);
    await db.undoImport(done);
    p = await pool();
    expect((p.hadBefore, p.notAssigned), (50000000, 50000000));
  });

  test('some of it, with more pay in the file than was in the bank when '
      'the budget began: never overdrawn by what was kept out', () async {
    await opening();
    await finish(used: 50000000);
    final row = await typed(70000000, 1, income);
    await takeOut(row, 70000000, 1);
    final p = await pool();
    expect(p.hadBefore, 0);
    expect(p.notAssigned, 70000000);
    expect(p.notAssigned, lessThanOrEqualTo((await load()).balanceOf(bank)));
  });

  test('spending taken out of the opening balance counts once too', () async {
    await opening();
    await finish();
    final row = await typed(-10000000, 2, food);
    await takeOut(row, -10000000, 2);
    final p = await pool();
    expect(p.hadBefore, 90000000);
    // The food is Over budget until money is assigned to it.
    expect(p.notAssigned, 80000000);
  });

  test('a row from the first period not taken out of the opening balance '
      'counts in the period alone', () async {
    await opening();
    await finish();
    await typed(5000000, 3, income);
    final p = await pool();
    expect((p.hadBefore, p.income), (80000000, 5000000));
    expect(p.notAssigned, (await load()).balanceOf(bank));
  });

  test(
    'rows already here from this month when setup ends count once',
    () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 10, 20),
        balance: 40000000,
      );
      await typed(50000000, 1, income);
      await typed(-10000000, 2, food);
      await finish();
      final p = await pool();
      expect((p.hadBefore, p.income), (40000000, 50000000));
      expect(p.notAssigned, 80000000);
    },
  );

  test('a new budget whose first money came from another budget the same '
      'day counts it once (#693)', () async {
    await opening(1500000000);
    await finish();
    final business = await db.createBudget('Business');
    final till = await db.createAccount(
      name: 'Till',
      type: AccountType.asset,
      budget: business,
    );
    await db.setPreference(
      BudgetListKeys.own(SetupKeys.date, business),
      dateKey(today),
    );
    await db.postOpeningBalance(accountId: till, date: today, balance: 0);
    await db.postTransaction(
      date: today,
      lines: [
        (accountId: bank, amount: -1000000000, cleared: Cleared.cleared),
        (accountId: till, amount: 1000000000, cleared: Cleared.cleared),
      ],
    );
    await finish(budget: business);
    final p = await pool(budget: business);
    expect(p.hadBefore + p.income + p.exchanged, 1000000000);
    expect(p.notAssigned, 1000000000);
  });

  test('moving the account says what the figure goes down by', () async {
    await opening();
    await finish(used: 50000000);
    final business = await db.createBudget('Business');
    expect(accountMovePlan(await load(), bank, business).had, [
      (budget: null, held: 50000000, typed: null),
    ]);
  });

  group('a ledger an earlier version set up', () {
    test('with a bank file in since: put right once, and said', () async {
      await opening();
      await finishedBefore(80000000);
      await import();
      expect((await pool()).notAssigned, 120000000);
      expect(await correctHadBefore(db, today), [
        (
          currency: c,
          was: 80000000,
          now: 40000000,
          leftWas: 120000000,
          leftNow: 80000000,
          budget: null,
        ),
      ]);
      expect((await pool()).notAssigned, 80000000);
      expect(await correctHadBefore(db, today), isEmpty);
    });

    test('with other rows typed since from setup\'s own day', () async {
      await opening();
      await finishedBefore(80000000);
      await import();
      await typed(-1000000, 3, food);
      await correctHadBefore(db, today);
      expect((await pool()).hadBefore, 40000000);
    });

    test('with rows of the month here before setup ended', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 10, 20),
        balance: 40000000,
      );
      await typed(40000000, 1, income);
      await finishedBefore(80000000);
      await correctHadBefore(db, today);
      expect((await pool()).notAssigned, 80000000);
    });

    test('using some of its money', () async {
      await opening();
      await finishedBefore(50000000, choice: '50000000');
      await import();
      expect((await pool()).notAssigned, 90000000);
      await correctHadBefore(db, today);
      expect((await pool()).notAssigned, 50000000);
    });

    test('nothing brought in yet: the same figure, and right from then '
        'on', () async {
      await opening();
      await finishedBefore(80000000);
      expect(await correctHadBefore(db, today), isEmpty);
      expect((await pool()).hadBefore, 80000000);
      await import();
      expect((await pool()).notAssigned, 80000000);
    });

    test('a figure typed in Settings since stays as typed', () async {
      await opening();
      await finishedBefore(40000000);
      await import();
      expect(await correctHadBefore(db, today), isEmpty);
      expect(await db.preference(BudgetKeys.hadBefore(c)), '40000000');
      expect((await pool()).notAssigned, 80000000);
    });

    test('with an account that started before setup\'s day', () async {
      final tdb = await db.createAccount(name: 'TDB', type: AccountType.asset);
      await db.postOpeningBalance(
        accountId: tdb,
        date: DateTime(2026, 10, 20),
        balance: 10000000,
      );
      await opening();
      await finishedBefore(90000000);
      await import();
      await typed(-1000000, 3, food);
      await correctHadBefore(db, today);
      expect((await pool()).notAssigned, 89000000);
    });

    test('using some of the money of an account that started before '
        'setup\'s day', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 10, 20),
        balance: 40000000,
      );
      await typed(50000000, 1, income);
      await typed(-10000000, 2, food);
      await finishedBefore(50000000, choice: '50000000');
      expect((await pool()).notAssigned, 90000000);
      await correctHadBefore(db, today);
      expect((await pool()).notAssigned, 50000000);
    });

    test('a second budget set up by an older app after the first was put '
        'right', () async {
      await opening();
      await finish();
      final business = await db.createBudget('Business');
      final till = await db.createAccount(
        name: 'Till',
        type: AccountType.asset,
        budget: business,
      );
      await db.postOpeningBalance(
        accountId: till,
        date: today,
        balance: 80000000,
      );
      for (final MapEntry(:key, :value) in {
        SetupKeys.date: dateKey(today),
        SetupKeys.done: '1',
        BudgetKeys.currency: c.code,
        BudgetKeys.began: dateKey(began),
        BudgetKeys.hadBefore(c): '80000000',
      }.entries) {
        await db.setPreference(BudgetListKeys.own(key, business), value);
      }
      final row = await db.postSimple(
        accountId: till,
        date: DateTime(2026, 11, 2),
        today: today,
        payee: 'Sale',
        counterAccountId: income,
        amount: 50000000,
      );
      await db.takeOutOfOpening(
        accountId: till,
        date: DateTime(2026, 11, 2),
        amount: 50000000,
        rowId: row,
      );
      final done = await correctHadBefore(db, today);
      expect(done.single.budget?.id, business);
      expect(done.single.now, 30000000);
      expect((await pool(budget: business)).notAssigned, 80000000);
    });

    test('restored over a typed figure: undoing the restore brings the '
        'typed figure back', () async {
      await opening();
      await finishedBefore(80000000);
      await import();
      await correctHadBefore(db, today);
      await db.setPreference(BudgetKeys.hadFrom(c), null);
      await db.setPreference(BudgetKeys.hadBefore(c), '30000000');
      // The restore, as the ledger's own changes.
      final from = await db.lastChangeSeq();
      await db.setPreference(BudgetKeys.hadBefore(c), '80000000');
      await db.setPreference(BudgetKeys.hadOnce, null);
      final changes = await correctRestored(
        db,
        await db.changesSince(from),
        today,
      );
      expect((await pool()).hadBefore, 40000000);
      final undone = await db.revertChanges(changes!);
      expect((await pool()).hadBefore, 30000000);
      await db.revertChanges(undone);
      expect((await pool()).hadBefore, 40000000);
    });

    test('still in setup: looked at again once it\'s through', () async {
      await opening();
      expect(await correctHadBefore(db, today), isEmpty);
      expect(await db.preference(BudgetKeys.hadOnce), isNull);
    });
  });

  test('the same amount typed in Settings after setup stays at the next '
      'launch', () async {
    await opening();
    await finish();
    await import();
    await db.setPreference(BudgetKeys.hadFrom(c), null);
    await db.setPreference(BudgetKeys.hadBefore(c), '80000000');
    expect(await correctHadBefore(db, today), isEmpty);
    expect((await pool()).hadBefore, 80000000);
  });

  group('money moved between accounts, out of one opening balance only', () {
    Future<int> move(int to, int amount) async {
      final row = await db.postTransaction(
        date: DateTime(2026, 11, 2),
        lines: [
          (accountId: bank, amount: -amount, cleared: Cleared.cleared),
          (accountId: to, amount: amount, cleared: Cleared.cleared),
        ],
      );
      await takeOut(row, -amount, 2);
      return row;
    }

    test('cash from the bank isn\'t counted twice', () async {
      await opening();
      final cash = await db.createAccount(
        name: 'Cash',
        type: AccountType.asset,
        cash: true,
      );
      await db.postOpeningBalance(
        accountId: cash,
        date: today,
        balance: 20000000,
      );
      await finish();
      final row = await move(cash, 10000000);
      expect((await pool()).notAssigned, 100000000);
      // Out of both: the same.
      await db.takeOutOfOpening(
        accountId: cash,
        date: DateTime(2026, 11, 2),
        amount: 10000000,
        rowId: row,
      );
      expect((await pool()).notAssigned, 100000000);
    });

    test('a card paid never leaves more than the bank holds', () async {
      await opening();
      final card = await db.createAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: card,
        date: today,
        balance: -30000000,
      );
      await finish();
      final row = await move(card, 50000000);
      expect((await pool()).notAssigned, lessThanOrEqualTo(80000000));
      await db.takeOutOfOpening(
        accountId: card,
        date: DateTime(2026, 11, 2),
        amount: 50000000,
        rowId: row,
      );
      expect((await pool()).notAssigned, 80000000);
    });
  });

  test('a file that ends before setup\'s day counts what it brought once '
      '(#700)', () async {
    await opening();
    await finish();
    final rows = [
      ImportRow(
        sourceRow: 1,
        date: DateTime(2026, 11, 1),
        amount: 50000000,
        payee: 'Pay',
      ),
    ];
    final plan = await db.planImport(bank, rows, importKeys(bank, rows));
    await db.applyImport(
      accountId: bank,
      plan: plan.rows,
      uncategorizedNames: ['Not categorized'],
      moveOpening: (date: DateTime(2026, 10, 31), amount: 10000000),
      keepStated: true,
    );
    expect((await pool()).hadBefore, 10000000);
  });

  test('a figure typed over some of it is that figure', () async {
    await opening();
    await finish(used: 50000000);
    await import();
    // As an older app on another computer writes it: the amount alone.
    await db.setPreference(BudgetKeys.hadBefore(c), '20000000');
    expect((await pool()).hadBefore, 20000000);
  });
}
