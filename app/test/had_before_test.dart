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

  Future<SetupDone> finish({int? budget}) => finishSetup(
    db,
    budget: budget,
    today: today,
    safetyNetName: 'Safety net',
  );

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

  test('what the app corrected is said as Left to assign, in both '
      'languages', () {
    final en = lookupWords(const Locale('en'));
    HadCorrected fixed(int was, int now, {bool twice = true}) =>
        (currency: c, twice: twice, leftWas: was, leftNow: now, budget: null);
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
    expect(
      hadCorrectedLabel(en, [fixed(50000000, 80000000, twice: false)]),
      'Your budget now uses all the money in your accounts. You have ₮800,000 '
      'left to assign, not ₮500,000.',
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

  test('an account added after setup brings its money the day it is added, '
      'and rows out of its opening balance count once', () async {
    await opening();
    await finish();
    final late = await db.createAccount(name: 'TDB', type: AccountType.asset);
    final day = DateTime(2026, 11, 10);
    await db.postOpeningBalance(accountId: late, date: day, balance: 100000000);
    var p = await pool();
    expect((p.hadBefore, p.added), (80000000, 100000000));
    expect(p.notAssigned, 180000000);
    // ₮300,000 of pay on the 8th was in it.
    final row = await db.postSimple(
      accountId: late,
      date: DateTime(2026, 11, 8),
      today: day,
      payee: 'Pay',
      counterAccountId: income,
      amount: 30000000,
    );
    await db.takeOutOfOpening(
      accountId: late,
      date: DateTime(2026, 11, 8),
      amount: 30000000,
      rowId: row,
    );
    p = await pool();
    expect((p.added, p.income), (70000000, 30000000));
    expect(p.notAssigned, 180000000);
    // The month after, it is part of what November left.
    final dec = Budget.of(
      await load(),
      start: DateTime(2026, 12),
      end: DateTime(2026, 12, 31),
      today: DateTime(2026, 12, 2),
    ).pools.first;
    expect((dec.hadBefore, dec.added), (0, 0));
    expect((dec.fromBefore, dec.notAssigned), (180000000, 180000000));
  });

  test('an account added in a later month counts from that month, and an '
      'overdrawn one takes it down', () async {
    await opening();
    await finish();
    for (final (name, day, balance) in [
      ('TDB', 4, 100000000),
      ('Golomt', 5, -30000000),
    ]) {
      await db.postOpeningBalance(
        accountId: await db.createAccount(name: name, type: AccountType.asset),
        date: DateTime(2026, 12, day),
        balance: balance,
      );
    }
    expect((await pool()).notAssigned, 80000000);
    final dec = Budget.of(
      await load(),
      start: DateTime(2026, 12),
      end: DateTime(2026, 12, 31),
      today: DateTime(2026, 12, 6),
    ).pools.first;
    expect((dec.fromBefore, dec.added), (80000000, 70000000));
    expect(dec.notAssigned, 150000000);
    expect(dec.assigned, 0);
  });

  test('the first account in another currency, added after setup, brings its '
      'money too', () async {
    await opening();
    await finish();
    await db.postOpeningBalance(
      accountId: await db.createAccount(
        name: 'Dollars',
        type: AccountType.asset,
        currency: Currency.usd,
      ),
      date: DateTime(2026, 11, 10),
      balance: 50000,
    );
    final pools = Budget.of(
      await load(),
      start: began,
      end: DateTime(2026, 11, 30),
      today: DateTime(2026, 11, 10),
    ).pools;
    expect(
      pools.singleWhere((p) => p.currency == Currency.usd).notAssigned,
      50000,
    );
    expect(pools.singleWhere((p) => p.currency == c).notAssigned, 80000000);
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
    await finish();
    final business = await db.createBudget('Business');
    expect(accountMovePlan(await load(), bank, business).had, [
      (budget: null, held: 80000000),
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
          twice: true,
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

    test('using some of its money: all of it from now on', () async {
      await opening();
      await finishedBefore(50000000, choice: '50000000');
      await import();
      expect((await pool()).notAssigned, 90000000);
      expect(await correctHadBefore(db, today), [
        (
          currency: c,
          twice: false,
          leftWas: 90000000,
          leftNow: 80000000,
          budget: null,
        ),
      ]);
      expect((await pool()).notAssigned, 80000000);
    });

    test('using none of its money: all of it from now on', () async {
      await opening();
      await finishedBefore(0, choice: 'none');
      expect((await pool()).notAssigned, 0);
      final done = await correctHadBefore(db, today);
      expect((done.single.twice, done.single.leftNow), (false, 80000000));
      expect((await pool()).notAssigned, 80000000);
    });

    test('with an account added since: its money comes in, said', () async {
      await opening();
      await finish();
      await db.setPreference(BudgetKeys.hadAll, null);
      await db.postOpeningBalance(
        accountId: await db.createAccount(name: 'TDB', type: AccountType.asset),
        date: DateTime(2026, 11, 10),
        balance: 100000000,
      );
      expect((await pool()).notAssigned, 80000000);
      final done = await correctHadBefore(db, today);
      expect((done.single.twice, done.single.leftNow), (false, 180000000));
    });

    test('begun before there was a setup: what its accounts held', () async {
      await db.setPreference(SetupKeys.date, null);
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 10, 20),
        balance: 40000000,
      );
      await typed(50000000, 1, income);
      await db.setPreference(BudgetKeys.began, dateKey(began));
      expect((await pool()).notAssigned, 50000000);
      final done = await correctHadBefore(db, today);
      expect((done.single.twice, done.single.leftNow), (false, 90000000));
      expect((await load()).balanceOf(bank), 90000000);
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

    test('a figure typed in Settings gives way to the accounts', () async {
      await opening();
      await finishedBefore(30000000);
      await import();
      final done = await correctHadBefore(db, today);
      expect((done.single.twice, done.single.leftNow), (false, 80000000));
      expect(await db.preference(BudgetKeys.hadBefore(c)), isNull);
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
      expect(done.single.leftNow, 80000000);
      expect((await pool(budget: business)).notAssigned, 80000000);
    });

    test('restored over a budget already put right: undoing the restore '
        'brings it back', () async {
      await opening();
      await finish();
      await import();
      // The restore, as the ledger's own changes.
      final from = await db.lastChangeSeq();
      await db.setPreference(BudgetKeys.hadBefore(c), '80000000');
      await db.setPreference(BudgetKeys.hadFrom(c), null);
      await db.setPreference(BudgetKeys.hadAll, null);
      expect((await pool()).hadBefore, 80000000);
      final changes = await correctRestored(
        db,
        await db.changesSince(from),
        today,
      );
      expect((await pool()).hadBefore, 40000000);
      await db.revertChanges(changes!);
      expect(await db.preference(BudgetKeys.hadAll), '1');
      expect((await pool()).hadBefore, 40000000);
    });

    test('still in setup: looked at again once it\'s through', () async {
      await opening();
      expect(await correctHadBefore(db, today), isEmpty);
      expect(await db.preference(BudgetKeys.hadAll), isNull);
    });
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

    test('a card paid counts once, whatever it owed', () async {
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
      expect((await pool()).notAssigned, 80000000);
      await db.takeOutOfOpening(
        accountId: card,
        date: DateTime(2026, 11, 2),
        amount: 50000000,
        rowId: row,
      );
      expect((await pool()).notAssigned, 80000000);
    });

    test('a card owing more than was paid, or a loan paid with interest, '
        'counts once too', () async {
      await opening();
      final visa = await db.createAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      final loan = await db.createAccount(
        name: 'Loan',
        type: AccountType.liability,
      );
      for (final id in [visa, loan]) {
        await db.postOpeningBalance(
          accountId: id,
          date: today,
          balance: -100000000,
        );
      }
      await finish();
      await move(visa, 50000000);
      expect((await pool()).notAssigned, 80000000);
      final interest = await db.createCategory('Interest');
      final row = await db.postTransaction(
        date: DateTime(2026, 11, 2),
        lines: [
          (accountId: bank, amount: -100000000, cleared: Cleared.cleared),
          (accountId: loan, amount: 90000000, cleared: Cleared.cleared),
          (accountId: interest, amount: 10000000, cleared: Cleared.cleared),
        ],
      );
      await takeOut(row, -100000000, 2);
      // The bank holds ₮800,000.
      final p = await pool();
      expect(p.notAssigned, 80000000);
      // What the card still owes comes off when it's paid, whole.
      await db.postTransaction(
        date: DateTime(2026, 11, 5),
        lines: [
          (accountId: bank, amount: -20000000, cleared: Cleared.cleared),
          (accountId: visa, amount: 20000000, cleared: Cleared.cleared),
        ],
      );
      final after = await pool();
      expect(after.notAssigned, 60000000);
    });
  });

  group('a deleted account whose money was moved', () {
    late int other;
    Future<void> moved({int card = 0}) async {
      other = await db.createAccount(name: 'TDB', type: AccountType.asset);
      if (card > 0) {
        final visa = await db.createAccount(
          name: 'Visa',
          type: AccountType.liability,
        );
        await db.postOpeningBalance(
          accountId: visa,
          date: today,
          balance: -card,
        );
        await db.postTransaction(
          date: DateTime(2026, 11, 5),
          lines: [
            (accountId: bank, amount: -card, cleared: Cleared.cleared),
            (accountId: visa, amount: card, cleared: Cleared.cleared),
          ],
        );
      }
      await db.postTransaction(
        date: DateTime(2026, 11, 5),
        lines: [
          (accountId: bank, amount: card - 80000000, cleared: Cleared.cleared),
          (accountId: other, amount: 80000000 - card, cleared: Cleared.cleared),
        ],
      );
      await db.deleteAccount(bank);
    }

    test('stays in the budget', () async {
      await opening();
      await finish();
      await moved();
      final p = await pool();
      expect((p.hadBefore, p.added, p.notAssigned), (80000000, 0, 80000000));
    });

    test('less what it paid on a card', () async {
      await opening();
      await finish();
      await moved(card: 30000000);
      expect((await pool()).notAssigned, 50000000);
    });

    test('and a budget from before isn\'t corrected out of it', () async {
      await opening();
      await finishedBefore(80000000);
      await db.setPreference(SetupKeys.date, dateKey(today));
      await moved();
      expect((await pool()).notAssigned, 80000000);
      expect(await correctHadBefore(db, today), isEmpty);
      expect((await pool()).notAssigned, 80000000);
    });
  });

  group('a reconcile adjustment (#902)', () {
    Future<ReconcileRecord> adjusted(int account, int balance) => db.reconcile(
      accountId: account,
      statementDate: DateTime(2026, 11, 6),
      today: DateTime(2026, 11, 6),
      balance: balance,
      adjust: true,
    );

    test('takes off Left to assign, and gives it back with undo', () async {
      await opening(100000000);
      await finish();
      final done = await adjusted(bank, 80000000);
      final p = await pool();
      expect((p.adjusted, p.loose, p.notAssigned), (-20000000, 0, 80000000));
      await db.unreconcile(done);
      expect((await pool()).notAssigned, 100000000);
    });

    test(
      'adds to it, and in the next month is part of what was left',
      () async {
        await opening(80000000);
        await finish();
        await adjusted(bank, 100000000);
        expect((await pool()).notAssigned, 100000000);
        final next = Budget.of(
          await load(),
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 31),
          today: DateTime(2026, 12, 1),
        ).pools.single;
        expect(
          (next.fromBefore, next.adjusted, next.notAssigned),
          (100000000, 0, 100000000),
        );
      },
    );

    test('that leaves it short is its own cause', () async {
      await opening(80000000);
      await finish();
      await db.setBudgetAmount(food, began, DateTime(2026, 11, 30), 80000000);
      await adjusted(bank, 60000000);
      final p = await pool();
      expect(p.notAssigned, -20000000);
      expect(p.shortBy().total, 20000000);
      expect(p.assigned, 80000000);
    });

    test('on a card counts once, however it is paid after', () async {
      await opening(80000000);
      final visa = await db.createAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: visa,
        date: today,
        balance: -10000000,
      );
      await finish();
      // It owes ₮50,000 more than the rows say, then ₮80,000 less.
      await adjusted(visa, -15000000);
      expect((await pool()).notAssigned, 75000000);
      await db.reconcile(
        accountId: visa,
        statementDate: DateTime(2026, 11, 7),
        today: DateTime(2026, 11, 7),
        balance: -7000000,
        adjust: true,
      );
      await db.postTransaction(
        date: DateTime(2026, 11, 8),
        lines: [
          (accountId: bank, amount: -7000000, cleared: Cleared.cleared),
          (accountId: visa, amount: 7000000, cleared: Cleared.cleared),
        ],
      );
      // Nothing owed any more: what the bank holds.
      expect((await load()).balanceOf(visa), 0);
      expect((await pool()).notAssigned, 73000000);
    });

    test('on a mortgage changes nothing, nor what paying it counts', () async {
      await opening(100000000);
      final loan = await db.createAccount(
        name: 'Mortgage',
        type: AccountType.liability,
      );
      await db.setAccountRole(loan, AccountRole.mortgage);
      await db.postOpeningBalance(
        accountId: loan,
        date: today,
        balance: -50000000,
      );
      final pays = await db.createCategory('Mortgage payment');
      await db.setPreference('${BudgetKeys.loanPrefix}$loan', '$pays');
      await finish();
      await adjusted(loan, -40000000);
      await adjusted(loan, -50000000);
      expect((await pool()).notAssigned, 100000000);
      await db.postTransaction(
        date: DateTime(2026, 11, 8),
        lines: [
          (accountId: bank, amount: -50000000, cleared: Cleared.cleared),
          (accountId: loan, amount: 50000000, cleared: Cleared.cleared),
        ],
      );
      expect((await pool()).notAssigned, 50000000);
    });
  });

  group('a deleted card that was paid off (#890)', () {
    late int visa;
    const bought = 30000000;
    Future<void> card({int owed = 0}) async {
      visa = await db.createAccount(name: 'Visa', type: AccountType.liability);
      if (owed > 0) {
        await db.postOpeningBalance(
          accountId: visa,
          date: today,
          balance: -owed,
        );
      }
    }

    Future<int> buy() => db.postSimple(
      accountId: visa,
      date: DateTime(2026, 11, 4),
      today: DateTime(2026, 11, 6),
      payee: 'Shop',
      counterAccountId: food,
      amount: -bought,
    );

    Future<void> pay(int amount) => db.postTransaction(
      date: DateTime(2026, 11, 5),
      lines: [
        (accountId: bank, amount: -amount, cleared: Cleared.cleared),
        (accountId: visa, amount: amount, cleared: Cleared.cleared),
      ],
    );

    Future<(int, int?)> counted() async {
      final b = Budget.of(
        await load(),
        start: began,
        end: DateTime(2026, 11, 30),
        today: today,
      );
      return (b.notAssigned, b.lines[food]?.left);
    }

    for (final given in [0, bought]) {
      test('its purchases still count, with $given assigned, and through '
          'undo', () async {
        await opening();
        await card();
        await finish();
        if (given > 0) {
          await db.setBudgetAmount(food, began, DateTime(2026, 11, 30), given);
        }
        await buy();
        await pay(bought);
        final before = await counted();
        expect(before, (50000000, given - bought));
        final gone = await db.deleteAccount(visa);
        expect(await counted(), before);
        // Nothing of it shows as a row, nor in the total over the rows.
        expect((await load()).categoryTotals(food), {c: 0});
        expect(
          (await load()).txns.where(
            (t) => t.entries.any((e) => e.accountId == food),
          ),
          isEmpty,
        );
        await db.undeleteAccount(gone);
        expect(await counted(), before);
      });
    }

    test('what it owed at setup still counts as paid', () async {
      await opening();
      await card(owed: 10000000);
      await finish();
      await buy();
      await pay(bought + 10000000);
      final before = await counted();
      expect(before.$1, 40000000);
      await db.deleteAccount(visa);
      expect(await counted(), before);
    });

    test('its payment category keeps what it paid', () async {
      await opening();
      await card(owed: 10000000);
      final pays = await db.createCategory('Visa payment');
      await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$pays');
      await finish();
      await buy();
      await pay(bought + 10000000);
      Future<int?> left() async => Budget.of(
        await load(),
        start: began,
        end: DateTime(2026, 11, 30),
        today: today,
      ).lines[pays]?.left;
      final before = (await counted(), await left());
      expect(before.$2, -10000000);
      await db.deleteAccount(visa);
      expect((await counted(), await left()), before);
    });

    test('a row deleted by itself before the card stays deleted', () async {
      await opening();
      await card();
      await finish();
      await buy();
      final mistake = await buy();
      await pay(bought);
      await db.softDeleteMany([mistake]);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final before = await counted();
      await db.deleteAccount(visa);
      expect(await counted(), before);
    });

    test('one that still owed counts as it did before', () async {
      await opening();
      await card();
      await finish();
      await buy();
      await db.deleteAccount(visa);
      expect(await counted(), (80000000, 0));
    });

    test('a second copy of the card, deleted, counts nowhere', () async {
      await opening();
      await card();
      await finish();
      await buy();
      await pay(bought);
      final before = await counted();
      final waiting = await db.createCategory('Not categorized');
      await card();
      await buy();
      await db.postSimple(
        accountId: visa,
        date: DateTime(2026, 11, 5),
        today: DateTime(2026, 11, 6),
        payee: 'Payment',
        counterAccountId: waiting,
        amount: bought,
      );
      await db.deleteAccount(visa);
      expect(await counted(), before);
    });

    test('a bank account set up as a card, deleted, counts nowhere', () async {
      await opening();
      await finish();
      await card();
      await buy();
      await db.postSimple(
        accountId: visa,
        date: DateTime(2026, 11, 5),
        today: DateTime(2026, 11, 6),
        payee: 'Pay',
        counterAccountId: income,
        amount: bought * 2,
      );
      await db.deleteAccount(visa);
      expect(await counted(), (80000000, 0));
    });

    test('a refund on it is off what it owed', () async {
      await opening();
      await card();
      await finish();
      await buy();
      await db.postSimple(
        accountId: visa,
        date: DateTime(2026, 11, 5),
        today: DateTime(2026, 11, 6),
        payee: 'Shop',
        counterAccountId: food,
        amount: 10000000,
      );
      await pay(20000000);
      final before = await counted();
      expect(before, (60000000, -20000000));
      await db.deleteAccount(visa);
      expect(await counted(), before);
    });

    for (final bankFirst in [true, false]) {
      test('with its bank deleted too, bank first $bankFirst: what is left '
          'is in the other bank', () async {
        await opening();
        final tdb = await db.createAccount(
          name: 'TDB',
          type: AccountType.asset,
        );
        await db.postOpeningBalance(
          accountId: tdb,
          date: today,
          balance: 10000000,
        );
        await card();
        await finish();
        await buy();
        await pay(bought);
        for (final id in bankFirst ? [bank, visa] : [visa, bank]) {
          await db.deleteAccount(id);
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(await counted(), (10000000, 0));
      });
    }

    test('in another budget, that budget keeps it', () async {
      await opening();
      await finish();
      final business = await db.createBudget('Business');
      await card();
      await buy();
      await pay(bought);
      final before = (await pool()).notAssigned;
      await db.deleteAccount(visa);
      expect((await pool()).notAssigned, before);
      expect((await pool(budget: business)).notAssigned, 0);
    });
  });

  group('set up with nothing in the accounts', () {
    Future<void> paid() async {
      final row = await db.createAccount(name: 'TDB', type: AccountType.asset);
      await db.postOpeningBalance(
        accountId: row,
        date: DateTime(2026, 11, 10),
        balance: 80000000,
      );
    }

    test('money that comes later is left to assign', () async {
      await finish();
      await paid();
      expect((await pool()).notAssigned, 80000000);
    });

    test('and a budget from before that never began is corrected', () async {
      await db.setPreference(SetupKeys.date, dateKey(today));
      await db.setPreference(SetupKeys.done, '1');
      await paid();
      expect((await pool()).notAssigned, 0);
      final said = await correctHadBefore(db, today);
      expect((said.single.leftWas, said.single.leftNow), (0, 80000000));
      expect(said.single.twice, isFalse);
      expect(await db.preference(BudgetKeys.began), dateKey(began));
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
}
