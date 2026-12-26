import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Money built up for later that sits in the account the forecast is of
/// (#417): the line counts it, so the card says how much it is.
void main() {
  final today = DateTime(2026, 9, 16);
  final september = (DateTime(2026, 9), DateTime(2026, 9, 30));
  late AppDatabase db;
  late int checking, wallet;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedDemoIfEmpty(db, today);
    final accounts = (await db.loadLedger()).balanceSheetAccounts;
    checking = accounts.firstWhere((a) => a.name == 'TDB Checking').id;
    wallet = accounts.firstWhere((a) => a.name == 'Cash wallet').id;
  });
  tearDown(() => db.close());

  Future<int> category(
    String name,
    int held, {
    bool spentEach = false,
    DateTime? due,
    int? from,
  }) async {
    final id = await db.createCategory(name);
    if (due != null) await db.setPreference(ReadyKeys.goal(id), 'yes');
    await db.setCategoryPlan(
      id,
      CategoryPlan(
        categoryId: id,
        kind: due == null ? PlanKind.each : PlanKind.byDate,
        amount: held,
        start: september.$1,
        due: due,
        spentEach: spentEach,
        paidFrom: due == null ? null : from ?? checking,
      ),
    );
    await db.setCategoryMoney(
      id,
      currency: Currency.mnt,
      paidFrom: from ?? checking,
    );
    await db.setBudgetAmount(id, september.$1, september.$2, held);
    return id;
  }

  Future<BuiltUp?> builtUp({int? account, DateTime? until, bool? funds}) async {
    final data = await db.loadLedger();
    return builtUpIn(
      data,
      data.accounts[account ?? checking]!,
      today: today,
      until: until ?? DateTime(2026, 10, 14),
      funds: funds,
    );
  }

  test('the Safety net and costs that come up, not day-to-day', () async {
    expect(await builtUp(), isNull);
    final net = (await db.loadLedger()).accounts.values
        .firstWhere(isSafetyNet)
        .id;
    await db.setCategoryMoney(net, currency: Currency.mnt, paidFrom: checking);
    await db.setBudgetAmount(net, september.$1, september.$2, 50000000);
    await category('Car repairs', 30000000);
    await category('Bus fare', 9000000, spentEach: true);
    await category('Haircuts', 4000000, from: wallet);
    final said = (await builtUp())!;
    expect(said.amount, 80000000);
    expect(said.names, ['Safety net', 'Car repairs']);
    expect((await builtUp(account: wallet))!.names, ['Haircuts']);
    // The switch that spends the money put aside today leaves the net.
    expect((await builtUp(funds: true))!.names, ['Safety net']);
  });

  test('what the line already takes out is not said to be kept', () async {
    final car = await category('Car repairs', 30000000);
    await db.postTransaction(
      date: DateTime(2026, 9, 28),
      scheduled: true,
      lines: [
        (accountId: checking, amount: -10000000, cleared: Cleared.uncleared),
        (accountId: car, amount: 10000000, cleared: Cleared.uncleared),
      ],
    );
    expect((await builtUp())!.amount, 20000000);
    // Before the row's date it is all still there.
    expect((await builtUp(until: DateTime(2026, 9, 27)))!.amount, 30000000);
  });

  test('a savings goal counts until its Ready by date', () async {
    await category('Trip', 40000000, due: DateTime(2026, 9, 25));
    expect((await builtUp(until: DateTime(2026, 9, 24)))!.amount, 40000000);
    expect(await builtUp(until: DateTime(2026, 9, 25)), isNull);
  });

  test('a goal dated after the days asked for is still in the line', () async {
    await category('Trip', 40000000, due: DateTime(2026, 9, 25));
    expect((await builtUp(until: DateTime(2026, 9, 22)))!.names, ['Trip']);
  });

  test('a new Safety net has no Paid from: said apart, or placed where '
      'there is one bank account', () async {
    final data = await db.loadLedger();
    final net = data.accounts.values.firstWhere(isSafetyNet).id;
    expect(data.paidFrom[net], isNull);
    await db.setBudgetAmount(net, september.$1, september.$2, 500000000);
    final said = (await builtUp())!;
    expect(said.amount, 0);
    expect(said.noAccount, (id: net, name: 'Safety net', amount: 500000000));
    final savings = data.balanceSheetAccounts
        .firstWhere((a) => a.name == 'Khan Savings')
        .id;
    expect(await builtUp(account: savings), isNull);
    // Its account picked: said there, and no more asked here.
    await db.setCategoryMoney(net, currency: Currency.mnt, paidFrom: savings);
    expect(await builtUp(), isNull);
    expect((await builtUp(account: savings))!.amount, 500000000);
  });

  test('money saved toward a dated cost due after the range', () async {
    final id = await category('School fees', 200000000);
    await db.setCategoryPlan(
      id,
      CategoryPlan(
        categoryId: id,
        kind: PlanKind.byDate,
        amount: 300000000,
        start: september.$1,
        due: DateTime(2027, 5, 20),
        paidFrom: checking,
      ),
    );
    expect((await builtUp())!.amount, 200000000);
    expect((await builtUp())!.names, ['School fees']);
  });

  test('money a card or a wallet will spend is still in the bank', () async {
    final data = await db.loadLedger();
    final card = data.balanceSheetAccounts.firstWhere((a) => a.isOwed).id;
    final holds = data.summaryFor(wallet).working;
    await category('Car repairs', 30000000, from: card);
    await category('Haircuts', holds + 5000000, from: wallet);
    final said = (await builtUp())!;
    expect(said.names, ['Car repairs', 'Haircuts']);
    expect(said.amount, 35000000);
    expect((await builtUp(account: wallet))!.amount, holds);
    expect(await builtUp(account: card), isNull);
  });

  test('a late refund adds nothing, and with the switch on a row after the '
      'range is still in the line', () async {
    final car = await category('Car repairs', 30000000);
    Future<void> row(DateTime date, int spent) => db.postTransaction(
      date: date,
      scheduled: true,
      lines: [
        (accountId: checking, amount: -spent, cleared: Cleared.uncleared),
        (accountId: car, amount: spent, cleared: Cleared.uncleared),
      ],
    );
    await row(DateTime(2026, 9, 15), -5000000);
    expect((await builtUp())!.amount, 30000000);
    await row(DateTime(2026, 12), 15000000);
    expect((await builtUp())!.amount, 30000000);
    // The switch leaves the 12.01 row less the refund for later.
    expect((await builtUp(funds: true))!.amount, 10000000);
  });

  test('none on a card', () async {
    final data = await db.loadLedger();
    final card = data.balanceSheetAccounts.firstWhere((a) => a.isOwed);
    expect(await builtUp(account: card.id), isNull);
  });
}
