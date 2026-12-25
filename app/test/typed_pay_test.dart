import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/typed_pay.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// Pay typed by hand for a payday the app expects by itself (#867). Today is
// Wednesday 09.16; pay is ₮2,500,000 on the 10th and 25th, so 09.25, 10.09
// (the 10th is a Saturday) and 10.23.
void main() {
  late AppDatabase db;
  late int bank, income, pay;
  final today = DateTime(2026, 9, 16);
  const payer = 'Altan Gadas LLC';

  Future<int> save({bool varies = false, int amount = 250000000, int? id}) => db
      .savePaySchedule(
        id: id,
        accountId: bank,
        payee: payer,
        amount: amount,
        varies: varies,
        rule: PayRule.twiceMonthly,
        day1: 25,
        day2: 10,
        today: today,
      )
      .then((c) => c.after.id);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
    income = await db.incomeCategory();
    pay = await save();
  });
  tearDown(() => db.close());

  Future<int> typed(DateTime date, int amount, {String payee = payer}) =>
      db.postSimple(
        accountId: bank,
        date: date,
        today: today,
        payee: payee,
        counterAccountId: income,
        amount: amount,
      );

  /// The money in the forecast expects through 10.31.
  Future<List<(DateTime, int)>> expected({DateTime? on}) async {
    final data = await db.loadLedger();
    final f = forecastOf(
      data,
      data.accounts[bank]!,
      today: on ?? today,
      to: DateTime(2026, 10, 31),
    );
    return [
      for (final s in f.steps)
        if (s.row.amount > 0) (s.date, s.row.amount),
    ];
  }

  final sep25 = (DateTime(2026, 9, 25), 250000000);
  final oct9 = (DateTime(2026, 10, 9), 250000000);
  final oct23 = (DateTime(2026, 10, 23), 250000000);

  test('typed for the next payday or a later one, it is expected once, on '
      'the day typed; deleted, its payday is back', () async {
    expect(await expected(), [sep25, oct9, oct23]);
    final a = await typed(DateTime(2026, 10, 10), 250000000);
    expect(await expected(), [
      sep25,
      (DateTime(2026, 10, 10), 250000000),
      oct23,
    ]);
    final b = await typed(DateTime(2026, 9, 28), 250000000, payee: '');
    expect(await expected(), [
      (DateTime(2026, 9, 28), 250000000),
      (DateTime(2026, 10, 10), 250000000),
      oct23,
    ]);
    await db.softDeleteMany([a, b]);
    expect(await expected(), [sep25, oct9, oct23]);
  });

  test('two paychecks ahead, the last of them typed, is once too', () async {
    await typed(DateTime(2026, 10, 8), 250000000);
    final data = await db.loadLedger();
    final f = forecastOf(
      data,
      data.accounts[bank]!,
      today: today,
      span: ForecastSpan.payPeriod,
    );
    expect(
      [
        for (final s in f.steps)
          if (s.row.amount > 0) (s.date, s.row.amount),
      ],
      [sep25, (DateTime(2026, 10, 8), 250000000)],
    );
  });

  test('other money is still more: another payer, a bonus, a second row, a '
      'day no payday is near, and what they said is extra', () async {
    await typed(DateTime(2026, 10, 9), 250000000, payee: 'Хүүхдийн мөнгө');
    expect(await expected(), hasLength(4));
    await typed(DateTime(2026, 10, 9), 90000000);
    expect(await expected(), hasLength(5));
    final one = await typed(DateTime(2026, 10, 9), 250000000);
    expect(await expected(), hasLength(5));
    final two = await typed(DateTime(2026, 10, 10), 250000000);
    expect(await expected(), hasLength(6));
    await db.softDeleteMany([two]);
    await db.setPreference(payForKey(one), payIsExtra);
    expect(await expected(), hasLength(6));
  });

  test('the pay picked counts once at the amount typed; not picked, one near '
      'it is asked about and counted', () async {
    final id = await typed(DateTime(2026, 10, 9), 240000000);
    expect(await expected(), hasLength(4));
    var said = typedPays(await db.loadLedger(), bank, today: today)[id]!;
    expect((said.same, said.payday), (false, DateTime(2026, 10, 9)));
    await db.setPreference(payForKey(id), '$pay');
    expect(await expected(), [
      sep25,
      (DateTime(2026, 10, 9), 240000000),
      oct23,
    ]);
    said = typedPays(await db.loadLedger(), bank, today: today)[id]!;
    expect((said.same, said.picked), (true, true));
  });

  test(
    'a pay that varies is known by its payer, and counted at its least',
    () async {
      await save(id: pay, varies: true, amount: 200000000);
      await typed(DateTime(2026, 10, 9), 230000000);
      expect(await expected(), [
        (DateTime(2026, 9, 25), 200000000),
        (DateTime(2026, 10, 9), 200000000),
        (DateTime(2026, 10, 23), 200000000),
      ]);
    },
  );

  test('a payday that didn’t come hides nothing, and one that came already '
      'is not expected again', () async {
    await typed(DateTime(2026, 9, 29), 250000000);
    // The 25th went by with no pay: they say Tuesday.
    final late = DateTime(2026, 9, 28);
    await db.ensurePaydays(late);
    expect(await expected(on: late), [
      (DateTime(2026, 9, 29), 250000000),
      oct9,
      oct23,
    ]);
    // It came on Monday after all.
    final id = await db.postSimple(
      accountId: bank,
      date: late,
      today: late,
      payee: payer,
      counterAccountId: income,
      amount: 250000000,
    );
    await db.takeAsPay(
      transactionId: id,
      accountId: bank,
      scheduleId: pay,
      today: late,
    );
    expect(await expected(on: late), [oct9, oct23]);
  });

  test('confirmed, whose paycheck it is, on time, late or picked', () async {
    final id = await typed(DateTime(2026, 9, 24), 250000000);
    final far = await typed(DateTime(2026, 10, 1), 90000000);
    Future<int?> whose(int txn, DateTime on) async {
      final data = await db.loadLedger();
      final row = data
          .registerFor(bank)
          .scheduled
          .firstWhere((r) => r.txnId == txn);
      return payArriving(data, row, today: on);
    }

    expect(await whose(id, DateTime(2026, 9, 24)), pay);
    expect(await whose(id, DateTime(2026, 9, 30)), pay);
    expect(await whose(far, today), isNull);
    await db.setPreference(payForKey(far), '$pay');
    expect(await whose(far, today), pay);
  });
}
