// Several budgets in one ledger (#675, ADR 0004 "Several budgets in one
// ledger"): the first budget is every account with no budget; a budget made
// later is a row of its own, and its accounts and categories name it.

import 'dart:convert';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/phone_sync.dart' show PhoneBillPaid, tieBill;
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/budget_amounts.dart'
    show beganBy, budgetRows;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/setup.dart';
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:betterbudget/ui/extra_budget_ask.dart' show budgetReach;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // One row opens a second ledger beside the first, on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('a new ledger has one budget, the first, with no name yet', () async {
    final data = await db.loadLedger();
    expect(data.budgets, hasLength(1));
    expect(data.budgets.single.isFirst, isTrue);
    expect(data.budgets.single.name, isNull);
  });

  test('a budget made later comes after the first, in the order made, and '
      'each can be named', () async {
    final business = await db.createBudget(' Business ');
    final rental = await db.createBudget('Rental flat');
    await db.renameBudget(null, 'Home');
    await db.renameBudget(rental, 'The flat');

    final data = await db.loadLedger();
    expect(data.budgets.map((b) => b.id), [null, business, rental]);
    expect(data.budgets.map((b) => b.name), ['Home', 'Business', 'The flat']);
  });

  test('an account and a category go into the budget they are made in; one '
      'made without a budget is in the first', () async {
    final business = await db.createBudget('Business');
    final home = await db.createAccount(
      name: 'TDB Checking',
      type: AccountType.asset,
    );
    final work = await db.createAccount(
      name: 'Business checking',
      type: AccountType.asset,
      budget: business,
    );
    final groceries = await db.createCategory('Groceries');
    final fuel = await db.createCategory('Fuel', budget: business);

    final data = await db.loadLedger();
    expect(data.accounts[home]!.budgetId, isNull);
    expect(data.accounts[groceries]!.budgetId, isNull);
    expect(data.accounts[work]!.budgetId, business);
    expect(data.accounts[fuel]!.budgetId, business);
    expect(
      data.inBudget(null).map((a) => a.id),
      containsAll([home, groceries]),
    );
    expect(
      data.inBudget(business).map((a) => a.id),
      unorderedEquals([work, fuel]),
    );
  });

  test('a category is paid from an account in its own budget, never '
      "another budget's", () async {
    final business = await db.createBudget('Business');
    final home = await db.createAccount(
      name: 'TDB Checking',
      type: AccountType.asset,
    );
    final work = await db.createAccount(
      name: 'Business checking',
      type: AccountType.asset,
      budget: business,
    );
    final groceries = await db.createCategory('Groceries');
    final fuel = await db.createCategory('Fuel', budget: business);

    final data = await db.loadLedger();
    expect(data.paidFrom[groceries], home);
    expect(data.paidFrom[fuel], work);
  });

  test('a category of one name in two budgets is two categories, and the '
      "first budget's keeps the id it would always have had", () async {
    // The first budget's id comes from its name and currency alone, so a
    // ledger upgraded to v29 and another computer still making it agree.
    final firstHere = await db.createCategory('Fuel');
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    expect(await other.createCategory('Fuel'), firstHere);

    final business = await db.createBudget('Business');
    final fuel = await db.createCategory('Fuel', budget: business);
    expect(fuel, isNot(firstHere));
    final data = await db.loadLedger();
    expect(data.categories.where((c) => c.name == 'Fuel'), hasLength(2));
  });

  test('a budget made here is recorded for the other computers, as any row '
      'is', () async {
    final business = await db.createBudget('Business');
    final logged = await db
        .customSelect("SELECT pk, op, after FROM changes WHERE tbl = 'budgets'")
        .get();
    expect(logged, hasLength(1));
    expect(logged.single.read<String>('op'), 'insert');
    expect(jsonDecode(logged.single.read<String>('pk')), {'id': business});
    expect(
      (jsonDecode(logged.single.read<String>('after')) as Map)['name'],
      'Business',
    );
  });

  // ---------- piece 3: each budget's own Budget page ----------

  group("each budget's own sum (pieces 3 and 4)", () {
    final today = DateTime(2026, 11, 16);
    final start = DateTime(2026, 11), end = DateTime(2026, 11, 30);
    late int business, home, work, groceries, fuel, income;

    setUp(() async {
      business = await db.createBudget('Business');
      home = await db.createAccount(
        name: 'Household bank',
        type: AccountType.asset,
      );
      work = await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      groceries = await db.createCategory('Groceries');
      fuel = await db.createCategory('Fuel', budget: business);
      income = await db.incomeCategory();
      // Pay into each budget's bank, and spending in each.
      Future<void> post(int from, int to, int amount, int day) =>
          db.postTransaction(
            date: DateTime(2026, 11, day),
            lines: [
              (accountId: from, amount: -amount, cleared: Cleared.uncleared),
              (accountId: to, amount: amount, cleared: Cleared.uncleared),
            ],
          );
      await post(income, home, 300000000, 1);
      await post(income, work, 800000000, 2);
      await post(home, groceries, 40000000, 3);
      await post(work, fuel, 60000000, 4);
      await db.setBudgetAmount(groceries, start, end, 100000000);
      await db.setBudgetAmount(fuel, start, end, 150000000);
    });

    Future<Budget> november(int? budget) async => Budget.of(
      (await db.loadLedger())..viewing = (id: budget),
      start: start,
      end: end,
      today: today,
    );

    test("income into a budget's account, and its categories, count in "
        'that budget only', () async {
      final h = await november(null), b = await november(business);
      expect(h.pools.first.income, 300000000);
      expect(b.pools.first.income, 800000000);
      expect(h.lines.keys, contains(groceries));
      expect(h.lines.keys, isNot(contains(fuel)));
      expect(b.lines.keys, [fuel]);
      expect(h.lines[groceries]!.spent, 40000000);
      expect(b.lines[fuel]!.spent, 60000000);
      // What wasn't given to a category: each budget's own.
      expect(h.notAssigned, 300000000 - 100000000);
      expect(b.notAssigned, 800000000 - 150000000);
    });

    // Paying yourself (piece 4, owner's pick): money moved from one
    // budget's account into another's is spent in the one it leaves, under
    // a category picked for it, and Income in the one it goes into.
    Future<int> pay(int from, int to, int amount) => db.postTransaction(
      date: DateTime(2026, 11, 10),
      lines: [
        (accountId: from, amount: -amount, cleared: Cleared.uncleared),
        (accountId: to, amount: amount, cleared: Cleared.uncleared),
      ],
    );

    test('money moved from one budget to the other is Income in the one '
        'it goes into and spent, in no category yet, in the one it '
        'leaves', () async {
      final h0 = await november(null), b0 = await november(business);
      await pay(work, home, 20000000);
      final h = await november(null), b = await november(business);
      expect(h.pools.first.income, h0.pools.first.income + 20000000);
      expect(h.notAssigned, h0.notAssigned + 20000000);
      expect(b.pools.first.income, b0.pools.first.income);
      expect(b.pools.first.loose, b0.pools.first.loose + 20000000);
      expect(b.notAssigned, b0.notAssigned - 20000000);
      // Each budget's accounts hold what they hold, as before.
      final data = await db.loadLedger();
      expect(
        data.viewOfBudget(null).balanceOf(home),
        300000000 - 40000000 + 20000000,
      );
      expect(
        data.viewOfBudget(business).balanceOf(work),
        800000000 - 60000000 - 20000000,
      );
      // The row itself is the plain transfer it was.
      final row = data.txns.singleWhere(
        (t) => t.entries.any((e) => e.amount == 20000000),
      );
      expect(
        row.entries.map((e) => e.accountId),
        unorderedEquals([work, home]),
      );
    });

    test('the category picked for it is where it is spent', () async {
      final b0 = await november(business);
      final id = await pay(work, home, 20000000);
      await db.setPreference(spentAsKey(id), '$fuel');
      final b = await november(business);
      expect(b.lines[fuel]!.spent, 60000000 + 20000000);
      expect(b.pools.first.loose, b0.pools.first.loose);
      // Spent out of what Fuel was given, so nothing more is short.
      expect(b.notAssigned, b0.notAssigned);
      // The household's isn't touched by the business's category.
      expect((await november(null)).lines.keys, isNot(contains(fuel)));
    });

    test('money moved to the other budget and filed under a recurring payment '
        'pays it: its scheduled row goes and the next comes (#725)', () async {
      final fee = await db.createCategory('Office fee', budget: business);
      await db.changeCategoryPlan(
        fee,
        CategoryPlan(
          categoryId: fee,
          kind: PlanKind.byDate,
          amount: 20000000,
          start: start,
          due: DateTime(2026, 11, 12),
          everyMonths: 1,
          paidFrom: work,
        ),
        start,
      );
      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(work).scheduled)
          if (r.planCategoryId == fee) r.date,
      ];
      expect(await coming(), [DateTime(2026, 11, 12)]);
      final id = await pay(work, home, 20000000);
      // In no category yet, it is nobody's payment.
      expect(billPayments(await db.loadLedger(), today), isEmpty);

      await db.setPreference(spentAsKey(id), '$fee');
      final found = billPayments(await db.loadLedger(), today).values.single;
      expect(found.row.txnId, id);
      expect(found.fit, BillFit.paid);
      expect(billPaidPart(found), -20000000);
      expect(billTiesRow(found.row, fee), isTrue);

      final tied = await tieBill(
        db,
        PhoneBillPaid(found.bill, found.row),
        today,
      );
      expect(await coming(), [DateTime(2026, 12, 12)]);
      final b = await november(business);
      expect(b.lines[fee]!.spent, 20000000);
      expect(b.lines[fee]!.paidOn, DateTime(2026, 11, 10));
      // "Not this payment" is there to say it wasn't.
      final data = await db.loadLedger();
      final row = data
          .registerFor(work)
          .posted
          .singleWhere((r) => r.txnId == id);
      expect(billTies(data.prefs, row).single.category, fee);

      await tied.undo();
      expect(await coming(), [DateTime(2026, 11, 12)]);
      await tied.redo();
      expect(await coming(), [DateTime(2026, 12, 12)]);
    });

    test('filed under another recurring payment after it paid one, the first '
        'is to pay again and the second is paid by it (#725)', () async {
      Future<int> monthly(String name, int day) async {
        final id = await db.createCategory(name, budget: business);
        await db.changeCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.byDate,
            amount: 20000000,
            start: start,
            due: DateTime(2026, 11, day),
            everyMonths: 1,
            paidFrom: work,
          ),
          start,
        );
        return id;
      }

      final fee = await monthly('Office fee', 12);
      final tuition = await monthly('Tuition', 14);
      Future<List<DateTime>> coming(int category) async => [
        for (final r in (await db.loadLedger()).registerFor(work).scheduled)
          if (r.planCategoryId == category) r.date,
      ];
      final id = await pay(work, home, 20000000);
      Future<void> settle() async {
        for (final p in billPayments(await db.loadLedger(), today).values) {
          await tieBill(db, PhoneBillPaid(p.bill, p.row), today);
        }
      }

      final first = await db.fileMoved(
        transactionId: id,
        categoryId: fee,
        today: today,
      );
      expect(first.bills, isEmpty);
      await settle();
      expect(await coming(fee), [DateTime(2026, 12, 12)]);
      expect(await coming(tuition), [DateTime(2026, 11, 14)]);

      final second = await db.fileMoved(
        transactionId: id,
        categoryId: tuition,
        today: today,
      );
      expect(
        [for (final b in second.bills) (b.category, b.date)],
        [(fee, DateTime(2026, 11, 12))],
      );
      expect(await coming(fee), contains(DateTime(2026, 11, 12)));
      final filed = (await db.loadLedger()).prefs;
      await second.undo();
      expect(await coming(fee), [DateTime(2026, 12, 12)]);
      final back = (await db.loadLedger()).prefs;
      expect(back[spentAsKey(id)], '$fee');
      expect(back, contains(billPaidKey(id)));
      await second.redo();
      expect((await db.loadLedger()).prefs, filed);
      expect(await coming(fee), contains(DateTime(2026, 11, 12)));

      await settle();
      expect(await coming(tuition), [DateTime(2026, 12, 14)]);
      expect((await november(business)).lines[tuition]!.spent, 20000000);
    });

    test('money moved that paid a payment, then made something bought or moved '
        'within its own budget: the payment is to pay again (#824)', () async {
      final fee = await db.createCategory('Office fee', budget: business);
      final paper = await db.createCategory('Paper', budget: business);
      final savings = await db.createAccount(
        name: 'Business savings',
        type: AccountType.asset,
        budget: business,
      );
      final due = DateTime(2026, 11, 12);
      await db.changeCategoryPlan(
        fee,
        CategoryPlan(
          categoryId: fee,
          kind: PlanKind.byDate,
          amount: 20000000,
          start: start,
          due: due,
          everyMonths: 1,
          paidFrom: work,
        ),
        start,
      );
      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(work).scheduled)
          if (r.planCategoryId == fee) r.date,
      ];
      final id = await pay(work, home, 20000000);
      await db.fileMoved(transactionId: id, categoryId: fee, today: today);
      final p = billPayments(await db.loadLedger(), today).values.single;
      await tieBill(db, PhoneBillPaid(p.bill, p.row), today);
      expect(await coming(), [DateTime(2026, 12, 12)]);
      final before = await db.snapshot(id);
      for (final to in [paper, savings]) {
        final (done: _, :owed) = await db.refiling(
          [id],
          () => db.editTransaction(
            transactionId: id,
            accountId: work,
            date: DateTime(2026, 11, 10),
            today: today,
            counterAccountId: to,
          ),
          today: today,
        );
        expect(
          [for (final b in owed.bills) (b.category, b.date)],
          [(fee, due)],
        );
        expect(await coming(), [due, DateTime(2026, 12, 12)]);
        await owed.undo();
        await db.restoreSnapshot(before);
        expect(await coming(), [DateTime(2026, 12, 12)]);
      }
    });

    test("money moved into the other budget's card and filed under a payment "
        "of its own pays that, not the card's (#725)", () async {
      final visa = await db.createAccount(
        name: 'Business Visa',
        type: AccountType.liability,
        budget: business,
      );
      Future<int> monthly(String name, int day) async {
        final id = await db.createCategory(name);
        await db.changeCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: start,
            due: DateTime(2026, 11, day),
            everyMonths: 1,
            paidFrom: home,
          ),
          start,
        );
        return id;
      }

      final card = await monthly('Visa payment', 11);
      final fee = await monthly('Club fee', 12);
      await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$card');
      final id = await pay(home, visa, 5000000);
      Future<List<int?>> paid() async => [
        for (final p in billPayments(await db.loadLedger(), today).values)
          if (p.row.txnId == id) p.bill.planCategoryId,
      ];
      // None picked: the card's payment, as it is spent under.
      expect(await paid(), [card]);
      await db.setPreference(spentAsKey(id), '$fee');
      expect(await paid(), [fee]);
    });

    test('a category of the other budget, or in another currency, is not '
        'one it can be spent under', () async {
      final id = await pay(work, home, 20000000);
      final usd = await db.createCategory(
        'Imports',
        budget: business,
        currency: Currency.usd,
      );
      for (final wrong in [groceries, usd]) {
        await db.setPreference(spentAsKey(id), '$wrong');
        final data = await db.loadLedger();
        expect(data.spentAsOf(data.txns.firstWhere((t) => t.id == id)), isNull);
      }
    });

    test('the other way, the household pays into the business: spent in the '
        'household, Income in the business', () async {
      final h0 = await november(null), b0 = await november(business);
      final id = await pay(home, work, 5000000);
      await db.setPreference(spentAsKey(id), '$groceries');
      final h = await november(null), b = await november(business);
      expect(h.lines[groceries]!.spent, 40000000 + 5000000);
      expect(h.pools.first.income, h0.pools.first.income);
      expect(b.pools.first.income, b0.pools.first.income + 5000000);
    });

    test("each side's row says it: the side it leaves picks a category, "
        'the side it comes into is Income; a transfer inside one budget '
        'is neither', () async {
      final id = await pay(work, home, 20000000);
      final save = await db.createAccount(
        name: 'Household savings',
        type: AccountType.asset,
      );
      await pay(home, save, 1000000);
      await db.setPreference(spentAsKey(id), '$fuel');
      final data = await db.loadLedger();
      final out = data
          .registerFor(work)
          .posted
          .singleWhere((r) => r.txnId == id);
      final into = data
          .registerFor(home)
          .posted
          .singleWhere((r) => r.txnId == id);
      expect(out.betweenBudgets, isTrue);
      expect(out.spentAs, fuel);
      expect(out.categoryLabel, 'Fuel');
      expect(into.betweenBudgets, isTrue);
      expect(into.spentAs, isNull);
      final inside = data.registerFor(save).posted.single;
      expect(inside.kind, RowKind.transfer);
      expect(inside.betweenBudgets, isFalse);
    });

    test("a category's rows list the transfers spent under it, from the "
        "side they left; Income's those that came in", () async {
      final id = await pay(work, home, 20000000);
      await db.setPreference(spentAsKey(id), '$fuel');
      final data = await db.loadLedger();
      final inFuel = (data..viewing = (id: business))
          .registerAll(categoryId: fuel)
          .posted;
      expect(inFuel.where((r) => r.txnId == id).single.accountId, work);
      final home0 = await db.loadLedger();
      final inIncome = (home0..viewing = (id: null))
          .registerAll(categoryId: income)
          .posted;
      expect(inIncome.where((r) => r.txnId == id).single.accountId, home);
      final business0 = await db.loadLedger();
      expect(
        (business0..viewing = (id: business))
            .registerAll(categoryId: income)
            .posted
            .where((r) => r.txnId == id),
        isEmpty,
      );
    });

    group('Delete a budget (piece 6)', () {
      test('moving its accounts and categories into the first keeps every '
          'row, and its own settings go; Undo puts it all back', () async {
        await db.setPreference(
          'budgets.$business.${BudgetKeys.began}',
          '2026-11-01',
        );
        await db.setPreference(SyncKeys.openBudget, '$business');
        final done = await db.deleteBudget(business, keep: true);
        var data = await db.loadLedger();
        expect(data.budgets.length, 1);
        expect(data.accounts[work]!.budgetId, isNull);
        expect(data.accounts[fuel]!.budgetId, isNull);
        expect(data.accounts[work]!.deleted, isFalse);
        expect(data.balanceOf(work), 800000000 - 60000000);
        expect(data.prefs['budgets.$business.${BudgetKeys.began}'], isNull);
        // The household counts it all now.
        expect((await november(null)).lines.keys, contains(fuel));

        await db.restoreBudget(done);
        data = await db.loadLedger();
        expect(data.budgets.length, 2);
        expect(data.accounts[work]!.budgetId, business);
        expect(data.accounts[fuel]!.budgetId, business);
        expect(
          data.prefs['budgets.$business.${BudgetKeys.began}'],
          '2026-11-01',
        );
        expect(data.prefs[SyncKeys.openBudget], '$business');
      });

      test('deleting them too takes its accounts, rows and categories; a '
          "transfer to the household keeps the household's side, and a "
          'category with a household row in it moves instead', () async {
        final id = await pay(work, home, 20000000);
        // A household row filed under the business's Fuel.
        await db.postTransaction(
          date: DateTime(2026, 11, 12),
          lines: [
            (accountId: home, amount: -1000000, cleared: Cleared.uncleared),
            (accountId: fuel, amount: 1000000, cleared: Cleared.uncleared),
          ],
        );
        final tools = await db.createCategory('Tools', budget: business);
        final done = await db.deleteBudget(business, keep: false);
        var data = await db.loadLedger();
        expect(data.budgets.length, 1);
        expect(data.accounts[work]!.deleted, isTrue);
        expect(data.accounts[tools]!.deleted, isTrue);
        expect(data.accounts[fuel]!.deleted, isFalse);
        expect(data.accounts[fuel]!.budgetId, isNull);
        // The household still has the 20,000,000 it was paid.
        expect(data.txns.any((t) => t.id == id), isTrue);
        expect(data.balanceOf(home), 300000000 - 40000000 + 20000000 - 1000000);

        await db.restoreBudget(done);
        data = await db.loadLedger();
        expect(data.accounts[work]!.deleted, isFalse);
        expect(data.accounts[tools]!.deleted, isFalse);
        expect(data.accounts[fuel]!.budgetId, business);
        expect(data.balanceOf(work), 800000000 - 60000000 - 20000000);
      });
    });

    test('moved into the first, the two budgets\' money left to assign and '
        'what is assigned add up in one (#933)', () async {
      final apart = [await november(null), await november(business)];
      await db.deleteBudget(business, keep: true);
      final one = await november(null);
      expect(one.notAssigned, apart[0].notAssigned + apart[1].notAssigned);
      expect(one.lines[fuel]!.assigned, 150000000);
      expect(one.lines[fuel]!.spent, 60000000);
      expect(one.lines[groceries]!.spent, 40000000);
    });

    test('a transfer between the two becomes a plain transfer: no longer '
        'Income, nor spent under its category (#933)', () async {
      final id = await pay(work, home, 20000000);
      await db.setPreference(spentAsKey(id), '$fuel');
      expect((await november(null)).pools.single.income, 320000000);
      await db.deleteBudget(business, keep: true);
      final data = await db.loadLedger();
      expect(
        data.betweenBudgets(data.txns.singleWhere((t) => t.id == id)),
        isFalse,
      );
      final one = await november(null);
      expect(one.pools.single.income, 300000000 + 800000000);
      expect(one.lines[fuel]!.spent, 60000000);
    });

    test('three budgets are answered one by one (#933)', () async {
      final flat = await db.createBudget('Rental flat');
      final rent = await db.createAccount(
        name: 'Rent bank',
        type: AccountType.asset,
        budget: flat,
      );
      await db.deleteBudget(business, keep: true);
      var data = await db.loadLedger();
      expect(data.budgets.map((b) => b.id), [null, flat]);
      expect(data.accounts[rent]!.budgetId, flat);
      await db.deleteBudget(flat, keep: false);
      data = await db.loadLedger();
      expect(data.budgets, hasLength(1));
      expect(data.accounts[rent]!.deleted, isTrue);
      expect(data.accounts[work]!.deleted, isFalse);
    });

    test('what the question says goes is what goes: a category with a '
        "household row in it stays, and so does the household's side of a "
        'transfer (#933)', () async {
      await db.createCategory('Tools', budget: business);
      await pay(work, home, 20000000);
      await db.postTransaction(
        date: DateTime(2026, 11, 12),
        lines: [
          (accountId: home, amount: -1000000, cleared: Cleared.uncleared),
          (accountId: fuel, amount: 1000000, cleared: Cleared.uncleared),
        ],
      );
      final before = await db.loadLedger();
      final reach = budgetReach(before, before.budgets.last);
      final done = await db.deleteBudget(business, keep: false);
      expect(reach.accounts.map((a) => a.id), [work]);
      expect(reach.categories, done.categories.length);
      expect(
        reach.rows,
        before.txns.length - (await db.loadLedger()).txns.length,
      );
    });

    test('Start over leaves one budget, open', () async {
      await db.setPreference(SyncKeys.openBudget, '$business');
      await db.startNewLedger(today, keepCategories: true);
      final data = await db.loadLedger();
      expect(data.budgets.length, 1);
      expect(data.accounts[fuel], isNull);
      expect(data.accounts[groceries], isNotNull);
    });

    test("each budget's own day it began, Had before the budget, and "
        'I don\'t have regular income, under its own keys', () async {
      await db.setPreference(BudgetKeys.hadBefore(Currency.mnt), '5000000');
      await db.setPreference(
        BudgetListKeys.own(BudgetKeys.hadBefore(Currency.mnt), business),
        '7000000',
      );
      await db.setPreference(
        BudgetListKeys.own(noRegularPayKey, business),
        '1',
      );
      final data = await db.loadLedger();
      expect(data.viewOfBudget(null).prefs[noRegularPayKey], isNull);
      expect(data.viewOfBudget(business).prefs[noRegularPayKey], '1');
      final h = await november(null), b = await november(business);
      expect(h.pools.first.hadBefore, 5000000);
      expect(b.pools.first.hadBefore, 7000000);
      // The household's first day was moved back to October; the
      // business's is still its first amount's, November.
      await db.setPreference(BudgetKeys.began, '2026-10-01');
      final moved = await db.loadLedger();
      expect(moved.viewOfBudget(business).prefs[BudgetKeys.began], isNull);
      expect(Budget.beganOf(moved..viewing = (id: null)), DateTime(2026, 10));
      expect(Budget.beganOf(moved..viewing = (id: business)), start);
    });

    test('writing an amount in a budget keeps its first day under its own '
        "key, and the household's stays where it was", () async {
      final fresh = await db.createBudget('Rental flat');
      final rent = await db.createCategory('Repairs', budget: fresh);
      final data = (await db.loadLedger())..viewing = (id: fresh);
      final began = beganBy(data, DateTime(2026, 10), [Currency.mnt]);
      expect(began.single.key, 'budgets.$fresh.${BudgetKeys.began}');
      expect(began.single.currencyKey, 'budgets.$fresh.${BudgetKeys.currency}');
      expect(rent, isNot(groceries));
    });

    test("each budget runs by its own pay, and picking one doesn't change "
        "another's", () async {
      final homePay = await db.savePaySchedule(
        accountId: home,
        amount: 300000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
        definesPeriod: true,
      );
      final workPay = await db.savePaySchedule(
        accountId: work,
        amount: 800000000,
        rule: PayRule.monthly,
        day1: 5,
        today: today,
      );
      await db.setPeriodSchedule(workPay.after.id, budget: business);
      final data = await db.loadLedger();
      expect((data..viewing = (id: null)).periodSchedule?.id, homePay.after.id);
      expect(
        (data..viewing = (id: business)).periodSchedule?.id,
        workPay.after.id,
      );
      expect(data.viewOfBudget(business).paySchedules.map((p) => p.id), [
        workPay.after.id,
      ]);
      // By month in the business: the household's pay still runs its own.
      await db.setPeriodSchedule(null, budget: business);
      final after = await db.loadLedger();
      expect(
        (after..viewing = (id: null)).periodSchedule?.id,
        homePay.after.id,
      );
      expect((after..viewing = (id: business)).periodSchedule, isNull);
    });

    test(
      "starting a budget a period later moves its own amounts only",
      () async {
        final moved = await db.moveBudgetAmounts(
          start,
          end,
          DateTime(2026, 12),
          budget: business,
        );
        expect(moved.map((b) => b.categoryId), [fuel]);
        final data = await db.loadLedger();
        final dates = {
          for (final b in data.budgetAmounts) b.categoryId: b.date,
        };
        expect(dates[fuel], DateTime(2026, 12));
        expect(dates[groceries], start);
      },
    );

    test("Savings counts the first budget's, whichever is open", () async {
      final data = await db.loadLedger();
      final asHome = Readiness.of(data..viewing = (id: null), today);
      final asWork = Readiness.of(data..viewing = (id: business), today);
      expect(asWork.month.amount, asHome.month.amount);
    });

    test("a budget made later is in its own setup until it's done; the "
        "first budget's setup is the ledger's", () async {
      final data = await db.loadLedger();
      expect(inSetup(data..viewing = (id: null)), isFalse);
      // Its accounts are there: setup was left the way a ledger from
      // before setup existed never sees it.
      expect(inSetup(data..viewing = (id: business)), isFalse);
      final fresh = await db.createBudget('Rental flat');
      final next = await db.loadLedger();
      expect(inSetup(next..viewing = (id: fresh)), isTrue);
      await db.setPreference(BudgetListKeys.own(SetupKeys.done, fresh), '1');
      expect(inSetup((await db.loadLedger())..viewing = (id: fresh)), isFalse);
    });
  });

  test("assigning in a second budget writes by its own pay, not the "
      "household's paychecks", () {
    const home = 1, salary = 2, biz = 3, fuel = 4, income = 5;
    const pay = PaySchedule(
      id: 9,
      categoryId: salary,
      accountId: home,
      amount: 100,
      rule: PayRule.twiceMonthly,
      day1: 10,
      day2: 25,
      weekend: PayWeekend.keep,
    );
    final whole = LedgerData(
      accounts: const [
        AccountInfo(id: home, name: 'Home', type: AccountType.asset),
        AccountInfo(id: salary, name: 'Salary', type: AccountType.expense),
        AccountInfo(id: income, name: 'Income', type: AccountType.income),
        AccountInfo(
          id: biz,
          name: 'Biz',
          type: AccountType.asset,
          budgetId: 77,
        ),
        AccountInfo(
          id: fuel,
          name: 'Fuel',
          type: AccountType.expense,
          budgetId: 77,
        ),
      ],
      txns: const [],
      paySchedules: const [pay],
      prefs: {BudgetKeys.splitBy: '9'},
      otherBudgets: const [BudgetInfo(id: 77, name: 'Business')],
    )..viewing = (id: 77);
    final today = DateTime(2026, 12, 1);
    final period = budgetPeriod(today, whole.periodSchedule);
    final b = Budget.of(
      whole,
      start: period.start,
      end: period.end,
      today: today,
    );
    final rows = budgetRows(
      whole,
      b,
      whole.accounts[fuel]!,
      period,
      100000,
      today: today,
    );
    expect(rows, [(date: period.start, amount: 100000)]);
  });

  test("a ledger with one budget is its own view, so nothing it counts "
      'changes', () async {
    await db.createAccount(name: 'TDB Checking', type: AccountType.asset);
    final data = await db.loadLedger();
    expect(identical(data.viewOfBudget(null), data), isTrue);
    expect(identical(data.budgetView(), data), isTrue);
  });

  test("the settings each budget keeps for itself are the budget page's "
      'own, and no others', () {
    const c = Currency.mnt;
    for (final key in [
      BudgetKeys.began,
      BudgetKeys.beganIn(Currency.usd),
      BudgetKeys.currency,
      BudgetKeys.splitBy,
      BudgetKeys.keptStart,
      BudgetKeys.hadBefore(c),
      BudgetKeys.hadFrom(c),
      BudgetKeys.hadAll,
      SetupKeys.date,
      SetupKeys.done,
      SetupKeys.step,
      SetupKeys.had(c),
      SetupKeys.saveIn,
      SetupKeys.emergency,
      SetupKeys.everyday,
      WalkKeys.started,
      WalkKeys.passed(WalkStep.values.first),
      WalkKeys.debtPassed(7),
      noRegularPayKey,
    ]) {
      expect(BudgetListKeys.isOwn(key), isTrue, reason: key);
      expect(BudgetListKeys.own(key, 12), 'budgets.12.$key');
      expect(BudgetListKeys.own(key, null), key);
    }
    for (final key in [
      SetupKeys.backupOffer,
      BudgetKeys.splitOnce,
      '${BudgetKeys.loanPrefix}7',
      '${BudgetKeys.fromPrefix}7',
      BudgetKeys.fund(7),
      BudgetListKeys.firstName,
      ReadyKeys.month,
    ]) {
      expect(BudgetListKeys.isOwn(key), isFalse, reason: key);
      expect(BudgetListKeys.own(key, 12), key);
    }
  });

  // Move to budget… (#685, the owner's pick: every row moves with it).
  group('an account moved to another budget', () {
    final today = DateTime(2026, 11, 16);
    final start = DateTime(2026, 11), end = DateTime(2026, 11, 30);
    late int business, home, card, groceries, fuel, theirFuel, internet;
    late int split, holding;

    Future<int> post(List<(int, int)> lines) => db.postTransaction(
      date: DateTime(2026, 11, 5),
      lines: [
        for (final (id, amount) in lines)
          (accountId: id, amount: amount, cleared: Cleared.uncleared),
      ],
    );

    setUp(() async {
      business = await db.createBudget('Business');
      home = await db.createAccount(
        name: 'Household bank',
        type: AccountType.asset,
      );
      card = await db.createAccount(name: 'Visa', type: AccountType.liability);
      await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      groceries = await db.createCategory('Groceries', paidFrom: home);
      fuel = await db.createCategory('Fuel', paidFrom: home);
      theirFuel = await db.createCategory('fuel', budget: business);
      internet = await db.createCategory('Internet', paidFrom: card);
      holding = await db.createCategory('Not categorized');
      await post([(card, -10000000), (groceries, 10000000)]);
      split = await post([
        (card, -9000000),
        (groceries, 4000000),
        (fuel, 5000000),
      ]);
      await post([(card, -2000000), (holding, 2000000)]);
      // Paid off from the household's bank: a transfer, which stays one.
      await post([(home, -5000000), (card, 5000000)]);
      // The household's own row in Groceries stays there.
      await post([(home, -3000000), (groceries, 3000000)]);
      await db.setBudgetAmount(groceries, start, end, 20000000);
    });

    Future<Budget> november(LedgerData d, int? budget) async => Budget.of(
      d..viewing = (id: budget),
      start: start,
      end: end,
      today: today,
    );

    test("its rows go under the other budget's categories of the same name, "
        "made there when it has none, and the household's are as if it was "
        'never there; Undo puts it all back', () async {
      final before = await db.loadLedger();
      final m = await db.moveAccountToBudget(card, business, today: today);
      var data = await db.loadLedger();
      expect(data.accounts[card]!.budgetId, business);

      final theirs = data.inBudget(business).where((a) => a.isCategory);
      final theirGroceries = theirs.singleWhere((a) => a.name == 'Groceries');
      final theirHolding = theirs.singleWhere(isUncategorized);
      expect(m.made, unorderedEquals([theirGroceries.id, theirHolding.id]));
      // Fuel was the business's already: "fuel" takes the row.
      final row = data.txns.singleWhere((t) => t.id == split);
      expect(
        row.entries.map((e) => e.accountId),
        unorderedEquals([card, theirGroceries.id, theirFuel]),
      );
      // Its own categories no longer hold any of the card's rows.
      for (final t in data.txns) {
        if (!t.entries.any((e) => e.accountId == card)) continue;
        for (final e in t.entries) {
          expect([groceries, fuel, holding], isNot(contains(e.accountId)));
        }
      }
      // Internet was paid from the card: the household's bank pays it now.
      expect(data.paidFrom[internet], home);

      final h = await november(data, null), b = await november(data, business);
      expect(h.lines[groceries]!.spent, 3000000);
      expect(h.lines[groceries]!.assigned, 20000000);
      expect(b.lines[theirGroceries.id]!.spent, 14000000);
      expect(b.lines[theirFuel]!.spent, 5000000);
      // Paying the card from the household is now money moved between
      // budgets: spent in the household, Income in the business.
      expect(
        h.pools.first.loose,
        (await november(before, null)).pools.first.loose - 2000000 + 5000000,
      );

      await db.undoAccountMove(m);
      data = await db.loadLedger();
      expect(data.accounts[card]!.budgetId, isNull);
      expect(data.paidFrom[internet], card);
      expect(data.accounts[theirGroceries.id]!.deleted, isTrue);
      expect(data.accounts[theirHolding.id]!.deleted, isTrue);
      expect(
        data.txns
            .singleWhere((t) => t.id == split)
            .entries
            .map((e) => e.accountId),
        unorderedEquals([card, groceries, fuel]),
      );
      final again = await november(data, null);
      final was = await november(before, null);
      expect(again.notAssigned, was.notAssigned);
      expect(again.lines[groceries]!.spent, was.lines[groceries]!.spent);

      // Redo brings back the very categories it made.
      final m2 = await db.moveAccountToBudget(
        card,
        business,
        today: today,
        redoOf: m,
      );
      expect(m2.made, unorderedEquals(m.made));
      data = await db.loadLedger();
      expect(
        data.inBudget(business).where((a) => a.isCategory && !a.deleted),
        hasLength(3),
      );
    });

    test('a recurring payment ticked to go with it moves to the other '
        "budget's category of the same name, still paid from it; Undo puts "
        "it back on the household's", () async {
      final bill = CategoryPlan(
        categoryId: internet,
        kind: PlanKind.byDate,
        amount: 6000000,
        start: DateTime(2026, 11, 1),
        due: DateTime(2026, 11, 20),
        everyMonths: 1,
        paidFrom: card,
      );
      await db.changeCategoryPlan(internet, bill, today);
      final m = await db.moveAccountToBudget(
        card,
        business,
        today: today,
        plansWith: {internet},
      );
      var data = await db.loadLedger();
      final theirs = data
          .inBudget(business)
          .singleWhere((a) => a.name == 'Internet');
      expect(data.plans[internet], isNull);
      expect(data.plans[theirs.id]!.paidFrom, card);
      expect(data.plans[theirs.id]!.amount, 6000000);
      expect(data.paidFrom[theirs.id], card);
      // Its coming bill is the business's, from the card.
      final coming = data.txns.where(
        (t) => t.scheduled && t.planCategoryId != null,
      );
      expect(coming, isNotEmpty);
      for (final t in coming) {
        expect(t.planCategoryId, theirs.id);
      }
      final bills = {for (final t in coming) t.id};

      await db.undoAccountMove(m);
      data = await db.loadLedger();
      expect(data.plans[internet]!.paidFrom, card);
      expect(data.paidFrom[internet], card);
      expect(data.plans[theirs.id], isNull);
      expect(data.accounts[theirs.id]!.deleted, isTrue);
      for (final t in data.txns.where((t) => t.scheduled)) {
        expect(t.planCategoryId, isNot(theirs.id));
      }

      // Redo brings back the very bills it made, not new ones (#719).
      final rows = data.txns.length;
      await db.moveAccountToBudget(
        card,
        business,
        today: today,
        plansWith: {internet},
        redoOf: m,
      );
      data = await db.loadLedger();
      expect(data.txns, hasLength(rows));
      expect({
        for (final t in data.txns)
          if (t.scheduled && t.planCategoryId == theirs.id) t.id,
      }, bills);
    });

    // What an account that moves had paid (#826).
    group('its recurring payments already paid', () {
      final fifth = DateTime(2026, 11, 5), next = DateTime(2026, 12, 5);
      CategoryPlan monthly(int category, {DateTime? due, DateTime? from}) =>
          CategoryPlan(
            categoryId: category,
            kind: PlanKind.byDate,
            amount: 6000000,
            start: from ?? start,
            due: due ?? fifth,
            everyMonths: 1,
            paidFrom: card,
          );
      Future<List<String>> state() async {
        final d = await db.loadLedger();
        return [
          for (final t in d.txns)
            '${t.id} ${t.date} ${t.scheduled} ${t.planCategoryId} '
                '${[for (final e in t.entries) '${e.accountId} ${e.amount}']..sort()}',
          for (final e in d.prefs.entries)
            if (e.key.startsWith('bill.')) '$e',
        ]..sort();
      }

      Future<List<(int?, DateTime, int)>> coming(int account) async => [
        for (final r in (await db.loadLedger()).registerFor(account).scheduled)
          (r.planCategoryId, r.date, r.amount),
      ];
      Future<int> pay(int amount, {bool keepRest = false}) async {
        final on = DateTime(2026, 11, 6);
        final row = await db.postSimple(
          accountId: card,
          date: on,
          today: on,
          payee: 'Shop',
          counterAccountId: internet,
          amount: -amount,
        );
        final p = billPayments(await db.loadLedger(), on).values.single;
        await tieBill(db, PhoneBillPaid(p.bill, p.row, keepRest: keepRest), on);
        return row;
      }

      Future<void> confirm(DateTime on) async {
        final bill = (await db.loadLedger()).registerFor(card).scheduled.first;
        await db.editTransaction(
          transactionId: bill.txnId,
          accountId: card,
          date: on,
          today: on,
          confirm: true,
        );
        await db.ensurePlanBills(on);
      }

      Future<void> skip() async {
        final bill = (await db.loadLedger()).registerFor(card).scheduled.first;
        await db.softDeleteMany([bill.txnId]);
        await db.setPreference(
          billSkippedKey(bill.txnId),
          billSkippedValue(internet, bill.date),
        );
        await db.ensurePlanBills(today);
      }

      Future<int> theirs() async => (await db.loadLedger())
          .inBudget(business)
          .singleWhere((a) => a.isCategory && a.name == 'Internet')
          .id;

      for (final (how, act) in [
        ('by a row', () => pay(6000000)),
        ('on its own row', () => confirm(DateTime(2026, 11, 6))),
        ('on its own row, late', () => confirm(DateTime(2026, 11, 28))),
        ('not at all: no payment that time', skip),
      ]) {
        test('$how: gone with the account, only the next is to pay; undone '
            'and done again', () async {
          await db.changeCategoryPlan(internet, monthly(internet), start);
          await act();
          expect(await coming(card), [(internet, next, -6000000)]);
          final before = await state();
          final m = await db.moveAccountToBudget(
            card,
            business,
            today: today,
            plansWith: {internet},
          );
          final there = await theirs();
          expect(await coming(card), [(there, next, -6000000)]);
          // Nor later: nothing the app schedules by itself brings it back.
          expect(await db.ensurePlanBills(today), isEmpty);
          final data = await db.loadLedger();
          expect(data.txns.where((t) => t.planCategoryId == internet), isEmpty);
          final line = (await november(data, business)).lines[there]!;
          if (how.startsWith('not')) {
            expect(line.plan!.noBills, [fifth]);
          } else {
            expect(line.paidOn, isNotNull);
          }
          final after = await state();
          await db.undoAccountMove(m);
          expect(await state(), before);
          await db.moveAccountToBudget(
            card,
            business,
            today: today,
            plansWith: {internet},
            redoOf: m,
          );
          expect(await state(), after);
        });
      }

      test('a part of one: what was left goes with the account, and "Not this '
          'payment" there leaves the whole to pay', () async {
        await db.changeCategoryPlan(internet, monthly(internet), start);
        final row = await pay(2000000, keepRest: true);
        final before = await state();
        final m = await db.moveAccountToBudget(
          card,
          business,
          today: today,
          plansWith: {internet},
        );
        final there = await theirs();
        expect(await coming(card), contains((there, fifth, -4000000)));
        final ledger = await db.loadLedger();
        final r = ledger
            .registerFor(card)
            .posted
            .singleWhere((r) => r.txnId == row);
        final tie = billTies(ledger.prefs, r).single;
        expect((tie.category, tie.record.date), (there, fifth));
        final owed = await db.notTheBill(
          rowId: row,
          planCategoryId: there,
          today: today,
        );
        expect(await coming(card), contains((there, fifth, -6000000)));
        await owed.undo();
        expect(await coming(card), contains((there, fifth, -4000000)));
        await db.undoAccountMove(m);
        expect(await state(), before);
      });

      test("the first date of a plan long under way isn't due again", () async {
        final first = DateTime(2025, 3, 5);
        await db.changeCategoryPlan(
          internet,
          monthly(internet, due: first, from: first),
          fifth,
        );
        // That very first one was put in, as a date typed is, and taken out.
        await skip();
        final waiting = await coming(card);
        await db.moveAccountToBudget(
          card,
          business,
          today: today,
          plansWith: {internet},
        );
        final there = await theirs();
        expect(await coming(card), [
          for (final (_, date, amount) in waiting) (there, date, amount),
        ]);
      });

      test('a savings goal that goes with it is still one, with no payment '
          'to make', () async {
        await db.setPreference(ReadyKeys.goal(internet), 'yes');
        await db.setPreference(ReadyKeys.goalLate(internet), 'all');
        await db.changeCategoryPlan(
          internet,
          monthly(internet, due: DateTime(2027, 3, 5)),
          start,
        );
        expect(await coming(card), isEmpty);
        final m = await db.moveAccountToBudget(
          card,
          business,
          today: today,
          plansWith: {internet},
        );
        final there = await theirs();
        expect(await coming(card), isEmpty);
        var data = await db.loadLedger();
        expect(isGoal(data, there), isTrue);
        expect(data.prefs[ReadyKeys.goalLate(there)], 'all');
        await db.undoAccountMove(m);
        data = await db.loadLedger();
        expect(isGoal(data, internet), isTrue);
        expect(data.prefs[ReadyKeys.goal(there)], isNull);
        expect(await coming(card), isEmpty);
      });

      // One confirmed before its day: only its own row says it was paid.
      for (final (how, months, days) in [
        ('happens once', null, <DateTime>[]),
        ('repeats', 1, [DateTime(2026, 12, 25)]),
      ]) {
        test('one that $how, confirmed early and staying behind, is not '
            'scheduled again', () async {
          final due = DateTime(2026, 11, 25);
          CategoryPlan plan(int from) => CategoryPlan(
            categoryId: internet,
            kind: PlanKind.byDate,
            amount: 6000000,
            start: start,
            due: due,
            everyMonths: months,
            paidFrom: from,
          );
          await db.changeCategoryPlan(internet, plan(card), start);
          await confirm(DateTime(2026, 11, 15));
          final before = await state();
          final m = await db.moveAccountToBudget(card, business, today: today);
          expect([for (final (_, d, _) in await coming(home)) d], days);
          await db.ensurePlanBills(today);
          expect([for (final (_, d, _) in await coming(home)) d], days);
          // Nor when another account pays it from then on.
          final other = await db.createAccount(
            name: 'Second bank',
            type: AccountType.asset,
          );
          final change = await db.changeCategoryPlan(
            internet,
            plan(other),
            today,
          );
          expect([for (final (_, d, _) in await coming(other)) d], days);
          await db.undoPlanChange(internet, change);
          await db.undoAccountMove(m);
          expect(await state(), before);
        });
      }

      test("skipped ahead of time, the other budget's plan skips it too, "
          'under its own category', () async {
        await db.changeCategoryPlan(internet, monthly(internet), start);
        final january = DateTime(2027, 1, 5);
        await db.setPreference(
          billSkippedDayKey(internet, january),
          billSkippedValue(internet, january),
        );
        final before = await state();
        final m = await db.moveAccountToBudget(
          card,
          business,
          today: today,
          plansWith: {internet},
        );
        final there = await theirs();
        final prefs = (await db.loadLedger()).prefs;
        expect(prefs[billSkippedDayKey(internet, january)], isNull);
        expect(
          prefs[billSkippedDayKey(there, january)],
          billSkippedValue(there, january),
        );
        await db.undoAccountMove(m);
        expect(await state(), before);
      });

      // A laptop that hadn't heard of the move: what it did comes in tied
      // to the household's category.
      test('one confirmed and one scheduled elsewhere before the move was '
          "heard of are the business's, each day once", () async {
        await db.changeCategoryPlan(internet, monthly(internet), start);
        await db.moveAccountToBudget(
          card,
          business,
          today: today,
          plansWith: {internet},
        );
        final there = await theirs();
        final theirsToCome = [
          (there, fifth, -6000000),
          (there, next, -6000000),
        ];
        expect(await coming(card), theirsToCome);
        Future<int> comes(DateTime date, {required bool scheduled}) =>
            db.postTransaction(
              date: date,
              scheduled: scheduled,
              planCategoryId: internet,
              lines: [
                (accountId: card, amount: -6000000, cleared: Cleared.uncleared),
                (
                  accountId: internet,
                  amount: 6000000,
                  cleared: Cleared.uncleared,
                ),
              ],
            );
        await comes(fifth, scheduled: true);
        final paid = await comes(DateTime(2027, 1, 4), scheduled: false);
        await comes(DateTime(2027, 2, 5), scheduled: true);
        await db.refileAcrossBudgets();
        expect(await coming(card), [
          ...theirsToCome,
          (there, DateTime(2027, 2, 5), -6000000),
        ]);
        final data = await db.loadLedger();
        expect(
          data.txns.singleWhere((t) => t.id == paid).planCategoryId,
          there,
        );
        expect(data.txns.where((t) => t.planCategoryId == internet), isEmpty);
        expect(await db.refileAcrossBudgets(), 0);
      });

      test('with the payment staying behind, it stays paid there and the row '
          "can pay the other budget's", () async {
        final there = await db.createCategory('Internet', budget: business);
        await db.changeCategoryPlan(internet, monthly(internet), start);
        final row = await pay(6000000);
        final before = await state();
        final m = await db.moveAccountToBudget(card, business, today: today);
        expect(await coming(home), [(internet, next, -6000000)]);
        var data = await db.loadLedger();
        final moved = data.txns.singleWhere((t) => t.id == row);
        expect(moved.planCategoryId, isNull);
        expect(data.prefs.keys.where((k) => k.startsWith('bill.')), isEmpty);
        // The business has the same payment, due the 8th.
        final plan = await db.changeCategoryPlan(
          there,
          monthly(there, due: DateTime(2026, 11, 8)),
          start,
        );
        data = await db.loadLedger();
        final asked = billPayments(data, today).values.single;
        expect((asked.row.txnId, asked.bill.planCategoryId), (row, there));
        await db.undoPlanChange(there, plan);
        await db.undoAccountMove(m);
        expect(await state(), before);
      });
    });

    test("the other budget's first "
        'day moves back to the oldest when asked, with undo', () async {
      await db.setPreference(
        BudgetListKeys.own(BudgetKeys.began, business),
        '2026-11-10',
      );
      final m = await db.moveAccountToBudget(
        card,
        business,
        today: today,
        startOn: DateTime(2026, 11, 5),
      );
      var data = await db.loadLedger();
      expect(data.prefs['budgets.$business.budget.began'], '2026-11-05');
      await db.undoAccountMove(m);
      data = await db.loadLedger();
      expect(data.prefs['budgets.$business.budget.began'], '2026-11-10');
    });

    test("the household's card payment category counts its payments into "
        'the card once the card is the business\'s', () async {
      final payment = await db.createCategory('Visa payment', paidFrom: home);
      await db.setPreference('${BudgetKeys.loanPrefix}$card', '$payment');
      await db.moveAccountToBudget(card, business, today: today);
      final data = await db.loadLedger();
      final h = await november(data, null);
      expect(h.lines[payment]!.spent, 5000000);
    });

    test(
      "an archived category of the same name isn't where its rows go",
      () async {
        final old = await db.createCategory('Groceries', budget: business);
        await db.setArchived(old, true);
        final m = await db.moveAccountToBudget(card, business, today: today);
        expect(m.made, isNot(contains(old)));
      },
    );

    test("money it sent to a third budget keeps the category picked for it, "
        "the business's of the same name, made there; "
        'Undo puts the pick back (#719)', () async {
      final rental = await db.createBudget('Rental');
      final flat = await db.createAccount(
        name: 'Rental savings',
        type: AccountType.asset,
        budget: rental,
      );
      final transfers = await db.createCategory('Transfers', paidFrom: home);
      final sent = await post([(card, -1500000), (flat, 1500000)]);
      await db.setPreference(spentAsKey(sent), '$transfers');
      var data = await db.loadLedger();
      expect(
        data.spentAsOf(data.txns.singleWhere((t) => t.id == sent)),
        transfers,
      );

      final m = await db.moveAccountToBudget(card, business, today: today);
      data = await db.loadLedger();
      final theirs = data
          .inBudget(business)
          .singleWhere((a) => a.isCategory && a.name == 'Transfers');
      expect(m.made, contains(theirs.id));
      expect(
        data.spentAsOf(data.txns.singleWhere((t) => t.id == sent)),
        theirs.id,
      );

      await db.undoAccountMove(m);
      data = await db.loadLedger();
      expect(data.prefs[spentAsKey(sent)], '$transfers');
      expect(
        data.spentAsOf(data.txns.singleWhere((t) => t.id == sent)),
        transfers,
      );
    });

    test("a category it makes in the business takes the household's group, "
        'note, fund pick and each-period plan, not one with a due date '
        '(#719)', () async {
      await db.setCategoryDetails(groceries, group: 'Food', note: 'Weekly');
      await db.setCategoryPlan(
        groceries,
        CategoryPlan(
          categoryId: groceries,
          kind: PlanKind.each,
          amount: 9000000,
          start: DateTime(2026, 11),
          rollover: false,
        ),
      );
      await db.setPreference(BudgetKeys.fund(holding), 'yes');
      await db.changeCategoryPlan(
        internet,
        CategoryPlan(
          categoryId: internet,
          kind: PlanKind.byDate,
          amount: 6000000,
          start: DateTime(2026, 11, 1),
          due: DateTime(2026, 11, 20),
          everyMonths: 1,
          paidFrom: card,
        ),
        today,
      );
      await post([(card, -6000000), (internet, 6000000)]);
      await db.moveAccountToBudget(card, business, today: today);
      final data = await db.loadLedger();
      AccountInfo theirs(String name) => data
          .inBudget(business)
          .singleWhere((a) => a.isCategory && a.name == name);
      final g = theirs('Groceries');
      expect(g.budgetGroup, 'Food');
      expect(g.note, 'Weekly');
      expect(data.plans[g.id]!.amount, 9000000);
      expect(data.plans[g.id]!.rollover, isFalse);
      expect(data.plans[g.id]!.categoryId, g.id);
      // Not categorized is the business's own, nothing copied.
      expect(data.prefs[BudgetKeys.fund(theirs('Not categorized').id)], isNull);
      // Internet's payment stays the household's: no second one.
      expect(data.plans[theirs('Internet').id], isNull);
    });

    test('a budget deleted meanwhile is refused, and nothing moves', () async {
      await db.deleteBudget(business, keep: true);
      await expectLater(
        db.moveAccountToBudget(card, business, today: today),
        throwsA(isA<NotFoundException>()),
      );
      final data = await db.loadLedger();
      expect(data.accounts[card]!.budgetId, isNull);
    });

    test('a row typed elsewhere before the move was heard of, on the card '
        "under the household's categories, is filed under the business's "
        'Groceries, or its Not categorized where it has none, as a change the '
        'others take (#719)', () async {
      await db.moveAccountToBudget(card, business, today: today);
      // As a phone that still showed Visa in the household sends them.
      final late = await post([(card, -700000), (groceries, 700000)]);
      final noTwin = await post([(card, -400000), (internet, 400000)]);
      final mine = await post([(home, -100000), (groceries, 100000)]);
      final paid = await post([(home, -50000), (card, 50000)]);
      final seq = await db.lastChangeSeq();

      expect(await db.refileAcrossBudgets(), 2);
      expect(await db.lastChangeSeq(), greaterThan(seq));
      final data = await db.loadLedger();
      final theirs = data.inBudget(business).where((a) => a.isCategory);
      final theirGroceries = theirs.singleWhere((a) => a.name == 'Groceries');
      final theirHolding = theirs.singleWhere(isUncategorized);
      List<int> sides(int id) => data.txns
          .singleWhere((t) => t.id == id)
          .entries
          .map((e) => e.accountId)
          .toList();
      expect(sides(late), unorderedEquals([card, theirGroceries.id]));
      expect(sides(noTwin), unorderedEquals([card, theirHolding.id]));
      // The household's own row, and money between the two, stay.
      expect(sides(mine), unorderedEquals([home, groceries]));
      expect(sides(paid), unorderedEquals([home, card]));
      // Nothing left to file.
      expect(await db.refileAcrossBudgets(), 0);
    });

    test("a payment made that way is let go of: it can be the business's "
        '(#826)', () async {
      await db.moveAccountToBudget(card, business, today: today);
      final late = await post([(card, -400000), (internet, 400000)]);
      final split = await post([
        (card, -900000),
        (groceries, 500000),
        (internet, 400000),
      ]);
      // As the phone tied them.
      for (final id in [late, split]) {
        await db.setPlanBill(id, internet);
        await db.setPreference(billPaidKey(id), '7;;;2026-11-05');
      }
      await db.setPreference(billPartKey(split, groceries), '8;;;2026-11-05');
      final mine = await post([(home, -100000), (internet, 100000)]);
      await db.setPlanBill(mine, internet);
      await db.setPreference(billPaidKey(mine), '9;;;2026-11-05');
      expect(await db.refileAcrossBudgets(), 3);
      final data = await db.loadLedger();
      expect(
        [
          for (final t in data.txns)
            if (t.planCategoryId != null) (t.id, t.planCategoryId),
        ],
        [(mine, internet)],
      );
      expect(data.prefs.keys.where((k) => k.startsWith('bill.')), [
        billPaidKey(mine),
      ]);
    });
  });

  // ---------- one budget: the figures after the answer (#933) ----------

  group('after an extra budget is moved or deleted, every figure stays what '
      'it was (#933)', () {
    final today = DateTime(2026, 11, 16);
    late int business, home, work, food, pay, materials, income;

    setUp(() async {
      business = await db.createBudget('Business');
      home = await db.createAccount(
        name: 'Household bank',
        type: AccountType.asset,
      );
      work = await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      food = await db.createCategory('Food');
      pay = await db.createCategory("Owner's pay", budget: business);
      materials = await db.createCategory('Materials', budget: business);
      income = await db.incomeCategory();
    });

    Future<int> post(int from, int to, int amount, DateTime day) =>
        db.postTransaction(
          date: day,
          lines: [
            (accountId: from, amount: -amount, cleared: Cleared.uncleared),
            (accountId: to, amount: amount, cleared: Cleared.uncleared),
          ],
        );
    Future<void> assign(int category, int month, int amount) =>
        db.setBudgetAmount(
          category,
          DateTime(2026, month),
          DateTime(2026, month + 1, 0),
          amount,
        );
    Future<Budget> november([int? budget]) async => Budget.of(
      (await db.loadLedger())..viewing = (id: budget),
      start: DateTime(2026, 11),
      end: DateTime(2026, 11, 30),
      today: today,
    );

    /// ₮5M in, ₮3M of materials and ₮2M to the household, who spends it.
    Future<void> month(int m) async {
      await post(income, work, 500000000, DateTime(2026, m, 1));
      await assign(materials, m, 300000000);
      await assign(pay, m, 200000000);
      await post(work, materials, 300000000, DateTime(2026, m, 5));
      final id = await post(work, home, 200000000, DateTime(2026, m, 6));
      await db.setPreference(spentAsKey(id), '$pay');
      await assign(food, m, 200000000);
      await post(home, food, 200000000, DateTime(2026, m, 7));
    }

    test("owner's pay sent every month: moved, nothing is left over in it, "
        'and nothing is over-allocated; Undo and doing it again', () async {
      for (final m in [9, 10, 11]) {
        await month(m);
      }
      final before = await db.loadLedger();
      final b = await november(business);
      expect(b.notAssigned, 0);
      expect(b.lines[pay]!.left, 0);

      Future<void> one() async {
        final after = await november();
        expect(after.notAssigned, 0);
        expect(after.lines[pay]!.left, 0);
        expect(after.lines[materials]!.left, 0);
        expect(after.lines[food]!.left, 0);
        expect(after.pools.single.income, 500000000);
      }

      var done = await db.deleteBudget(business, keep: true);
      await one();
      await db.restoreBudget(done);
      final back = await db.loadLedger();
      expect(back.budgetAmounts.length, before.budgetAmounts.length);
      expect((await november(business)).lines[pay]!.spent, 200000000);
      done = await db.deleteBudget(business, keep: true);
      await one();
    });

    test('money the household put into the business is the same the other '
        'way', () async {
      final into = await db.createCategory('Into business');
      await post(income, home, 300000000, DateTime(2026, 11, 1));
      await assign(into, 11, 200000000);
      final id = await post(home, work, 200000000, DateTime(2026, 11, 3));
      await db.setPreference(spentAsKey(id), '$into');
      await assign(materials, 11, 50000000);
      final h = await november(), b = await november(business);
      await db.deleteBudget(business, keep: true);
      final one = await november();
      expect(one.lines[into]!.left, h.lines[into]!.left);
      expect(one.notAssigned, h.notAssigned + b.notAssigned);
    });

    test('a business that began first: what was spent before the household '
        'began is not left over', () async {
      for (final m in [6, 7, 8]) {
        await post(income, work, 100000000, DateTime(2026, m, 1));
        await assign(materials, m, 100000000);
        await post(work, materials, 90000000, DateTime(2026, m, 5));
      }
      for (final m in [9, 10, 11]) {
        await month(m);
      }
      final h = await november(), b = await november(business);
      expect(b.lines[materials]!.left, 30000000);
      await db.deleteBudget(business, keep: true);
      final one = await november();
      expect(one.lines[materials]!.left, 30000000);
      expect(one.lines[pay]!.left, 0);
      expect(one.notAssigned, h.notAssigned + b.notAssigned);
    });

    test('a business that began later: what it spent before anything was '
        'assigned does not start it off overspent', () async {
      for (final m in [6, 7, 8]) {
        await post(income, home, 100000000, DateTime(2026, m, 1));
        await assign(food, m, 100000000);
        await post(home, food, 100000000, DateTime(2026, m, 5));
        await post(income, work, 100000000, DateTime(2026, m, 1));
        await post(work, materials, 100000000, DateTime(2026, m, 5));
      }
      for (final m in [9, 10, 11]) {
        await month(m);
      }
      final h = await november(), b = await november(business);
      expect(b.lines[materials]!.left, 0);
      final done = await db.deleteBudget(business, keep: true);
      final one = await november();
      expect(one.lines[materials]!.left, 0);
      expect(one.notAssigned, h.notAssigned + b.notAssigned);
      await db.restoreBudget(done);
      expect(
        (await db.loadLedger()).prefs['${BudgetKeys.fromPrefix}$materials'],
        isNull,
      );
    });

    test('the household paying the business card: what the payment category '
        'and the sum hold is right after the move', () async {
      final card = await db.createAccount(
        name: 'Business Visa',
        type: AccountType.liability,
        budget: business,
      );
      final cardPay = await db.createCategory('Card payment');
      await db.setPreference('${BudgetKeys.loanPrefix}$card', '$cardPay');
      await post(income, home, 300000000, DateTime(2026, 11, 1));
      await assign(cardPay, 11, 100000000);
      await assign(materials, 11, 100000000);
      await post(card, materials, 100000000, DateTime(2026, 11, 2));
      await post(home, card, 100000000, DateTime(2026, 11, 3));
      final h = await november(), b = await november(business);
      expect(h.lines[cardPay]!.left, 0);
      await db.deleteBudget(business, keep: true);
      final one = await november();
      expect(one.lines[cardPay]!.left, 0);
      expect(one.lines[materials]!.left, 0);
      expect(one.notAssigned, h.notAssigned + b.notAssigned);
      expect(one.notAssigned, 200000000);
    });

    test("deleted: the household's own figures are what they were, the money "
        'sent still spent and the money that came still Income', () async {
      final into = await db.createCategory('Into business');
      await month(11);
      await post(income, home, 300000000, DateTime(2026, 11, 1));
      await assign(into, 11, 250000000);
      final id = await post(home, work, 200000000, DateTime(2026, 11, 3));
      await db.setPreference(spentAsKey(id), '$into');
      final h = await november();
      expect(h.pools.single.income, 500000000);
      final done = await db.deleteBudget(business, keep: false);
      final one = await november();
      expect(one.pools.single.income, h.pools.single.income);
      expect(one.lines[into]!.left, h.lines[into]!.left);
      expect(one.notAssigned, h.notAssigned);
      await db.restoreBudget(done);
      expect((await november()).notAssigned, h.notAssigned);
    });

    test("the Budget page keeps the household's periods, by month or by its "
        'own pay, and Undo gives the business its back', () async {
      Future<int> paid(int account, int day) async => (await db.savePaySchedule(
        accountId: account,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: day,
        today: today,
        definesPeriod: true,
      )).after.id;
      final theirs = await paid(work, 10);
      var done = await db.deleteBudget(business, keep: true);
      expect((await db.loadLedger()).periodSchedule, isNull);
      await db.restoreBudget(done);
      LedgerData data = (await db.loadLedger())..viewing = (id: business);
      expect(data.periodSchedule!.id, theirs);
      final ours = await paid(home, 25);
      done = await db.deleteBudget(business, keep: true);
      expect((await db.loadLedger()).periodSchedule!.id, ours);
    });

    test('an account an older version left in a budget that is gone comes '
        'into the first as the ledger opens', () async {
      await db.deleteBudget(business, keep: true);
      final till = await db.createAccount(
        name: 'Till',
        type: AccountType.asset,
        budget: business,
      );
      await db.refileStrays();
      expect((await db.loadLedger()).accounts[till]!.budgetId, isNull);
      expect(await db.hasStrays(), isFalse);
    });
  });
}
