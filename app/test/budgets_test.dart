// Several budgets in one ledger (#675, ADR 0004 "Several budgets in one
// ledger"): the first budget is every account with no budget; a budget made
// later is a row of its own, and its accounts and categories name it.

import 'dart:convert';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/ledger.dart';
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
    expect(data.inBudget(null).map((a) => a.id), containsAll([home, groceries]));
    expect(data.inBudget(business).map((a) => a.id), unorderedEquals([work, fuel]));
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
}
