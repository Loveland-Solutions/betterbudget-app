// Several budgets on the phone (#675, piece 5): the phone keeps which budget
// it has open as a computer does, shows that budget's accounts, categories
// and sum, and what it makes goes into that budget. Through the acts the
// phone's ledger runs.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/budget.dart' show BudgetKeys;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show noRegularPayKey;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final today = DateTime(2026, 11, 16);
  // As the phone's ledger makes it: viewing the budget open here.
  Future<PhoneSnapshot> again() async {
    final data = await db.loadLedger();
    data.viewing = (id: data.openHere);
    return snapshotOf(data, today: today, madeAt: today);
  }

  late int business, home, work, groceries, fuel;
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
    final income = await db.incomeCategory();
    for (final (to, amount) in [(home, 300000000), (work, 800000000)]) {
      await db.postTransaction(
        date: DateTime(2026, 11, 2),
        lines: [
          (accountId: income, amount: -amount, cleared: Cleared.uncleared),
          (accountId: to, amount: amount, cleared: Cleared.uncleared),
        ],
      );
    }
  });

  Future<void> open(int? id) => actOnOpenBudget(db, PhoneOpenBudget(id), again);

  test('the first budget shows until another is opened, then that one: its '
      'accounts and categories only', () async {
    var s = await again();
    expect(s.accounts.map((a) => a.name), ['Household bank']);
    expect(s.categories.map((c) => c.id), contains('$groceries'));
    expect(s.categories.map((c) => c.id), isNot(contains('$fuel')));

    await open(business);
    s = await again();
    expect(s.accounts.map((a) => a.name), ['Business bank']);
    expect(s.categories.map((c) => c.id), ['$fuel']);
    expect(s.data!.viewing?.id, business);
    // Its sum is its own: the 800,000 that came into it.
    expect(s.sums.single.pool.income, 800000000);
  });

  test('which budget is open is this phone\'s own: kept with the sync '
      'settings, which no change file carries, and undone by opening the '
      'one before', () async {
    final done = await actOnOpenBudget(db, PhoneOpenBudget(business), again);
    expect((await db.loadLedger()).prefs[SyncKeys.openBudget], '$business');
    await done.undo();
    expect((await db.loadLedger()).prefs[SyncKeys.openBudget], isNull);
    // A budget no longer there opens the first.
    await db.setPreference(SyncKeys.openBudget, '999');
    expect((await db.loadLedger()).openHere, isNull);
  });

  test('an account added, and settings changed, go into the budget open '
      'here; the household\'s stay as they were', () async {
    await open(business);
    final add = PhoneAddAccount(
      name: 'Business cash',
      type: AccountType.asset,
      currency: Currency.mnt,
      cash: true,
      date: DateTime(2026, 11, 1),
    );
    await actOnAccount(db, add, today, again);
    var data = await db.loadLedger();
    expect(data.accounts[add.made]!.budgetId, business);

    await actOnPrefs(
      db,
      PhoneSetPrefs({BudgetKeys.hadBefore(Currency.mnt): '5000000'}),
      today,
      again,
    );
    await actOnPay(db, const PhoneNoPay(true), today, again);
    data = await db.loadLedger();
    expect(
      data.prefs['budgets.$business.${BudgetKeys.hadBefore(Currency.mnt)}'],
      '5000000',
    );
    expect(data.prefs['budgets.$business.$noRegularPayKey'], '1');
    expect(data.prefs[BudgetKeys.hadBefore(Currency.mnt)], isNull);
    expect(data.prefs[noRegularPayKey], isNull);
  });

  test('a category made on the phone goes into the budget open here, even '
      'when the household has one of that name', () async {
    await db.createCategory('Fuel');
    final took = await db.takePhoneEntries(
      [
        PhoneInbox(
          device: 'pixel',
          entries: [
            PhoneEntry(
              id: 'e-1',
              categoryId: 'new-1',
              accountId: '$work',
              payee: 'Petrovis',
              amountMinor: 5000000,
              date: DateTime(2026, 11, 10),
              madeAt: DateTime(2026, 11, 10, 9),
            ),
          ],
          categories: const [
            PhoneCategory(id: 'new-1', name: 'Fuel', leftMinor: 0),
          ],
        ),
      ],
      today: today,
      budget: business,
    );
    expect(took, isNotNull);
    final data = await db.loadLedger();
    final fuels = data.accounts.values.where((a) => a.name == 'Fuel');
    // The business's own Fuel is found, not the household's, and none made.
    expect(fuels.length, 2);
    expect(fuels.where((a) => a.budgetId == business).single.id, fuel);
    final row = data.txns.singleWhere((t) => t.payee == 'Petrovis');
    expect(row.entries.map((e) => e.accountId), contains(fuel));
  });

  // The phone makes and names budgets, and moves an account (#691).
  test('New budget… on the phone makes it and opens it; Undo takes it out '
      'and opens the one before', () async {
    final act = PhoneNewBudget('Rental flat');
    final done = await actOnBudgets(db, act, again);
    var data = await db.loadLedger();
    expect(data.budgets.last.name, 'Rental flat');
    expect(data.openHere, act.made);
    await done.undo();
    data = await db.loadLedger();
    expect(data.budgets.map((b) => b.name), isNot(contains('Rental flat')));
    expect(data.openHere, isNull);
    await done.redo();
    data = await db.loadLedger();
    expect(data.budgets.last.id, act.made);
    expect(data.openHere, act.made);
  });

  test(
    "a budget's name typed on the phone, with undo; the first's too",
    () async {
      final done = await actOnBudgets(
        db,
        const PhoneRenameBudget(null, 'Home'),
        again,
      );
      expect((await db.loadLedger()).budgets.first.name, 'Home');
      await done.undo();
      expect((await db.loadLedger()).budgets.first.name, isNull);
      await actOnBudgets(db, PhoneRenameBudget(business, 'Shop'), again);
      expect(
        (await db.loadLedger()).budgets
            .singleWhere((b) => b.id == business)
            .name,
        'Shop',
      );
    },
  );

  test('Move to budget… on the phone moves the account with its rows, as '
      "the computer's does, with undo", () async {
    await db.postTransaction(
      date: DateTime(2026, 11, 5),
      lines: [
        (accountId: home, amount: -4000000, cleared: Cleared.uncleared),
        (accountId: groceries, amount: 4000000, cleared: Cleared.uncleared),
      ],
    );
    final done = await actOnAccount(
      db,
      PhoneMoveAccountToBudget(home, business),
      today,
      again,
    );
    var data = await db.loadLedger();
    expect(data.accounts[home]!.budgetId, business);
    final row = data.txns.singleWhere(
      (t) => t.entries.any((e) => e.amount == 4000000),
    );
    final c =
        data.accounts[row.entries
            .firstWhere((e) => e.accountId != home)
            .accountId]!;
    expect(c.name, 'Groceries');
    expect(c.budgetId, business);
    await done.undo();
    data = await db.loadLedger();
    expect(data.accounts[home]!.budgetId, isNull);
    expect(
      data.txns
          .singleWhere((t) => t.id == row.id)
          .entries
          .map((e) => e.accountId),
      contains(groceries),
    );
  });
}
