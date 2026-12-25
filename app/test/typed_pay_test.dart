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

  Future<int> save({
    bool varies = false,
    int amount = 250000000,
    PayRule rule = PayRule.twiceMonthly,
    int? id,
  }) => db
      .savePaySchedule(
        id: id,
        accountId: bank,
        payee: payer,
        amount: amount,
        varies: varies,
        rule: rule,
        weeks: 1,
        anchor: DateTime(2026, 9, 18),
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

  /// Pay that came on [date], today, as the paycheck.
  Future<void> came(DateTime date, int amount) async {
    final id = await db.postSimple(
      accountId: bank,
      date: date,
      today: date,
      payee: payer,
      counterAccountId: income,
      amount: amount,
    );
    await db.takeAsPay(
      transactionId: id,
      accountId: bank,
      scheduleId: pay,
      today: date,
    );
  }

  Future<List<DateTime>> waiting() async => [
    for (final r in (await db.loadLedger()).registerFor(bank).scheduled)
      if (r.payScheduleId == pay) r.date,
  ];

  /// The row [txn] confirmed on [on], as Confirm does; the paydays waiting.
  Future<List<DateTime>> confirm(int txn, DateTime on) async {
    final data = await db.loadLedger();
    final row = data
        .registerFor(bank)
        .scheduled
        .firstWhere((r) => r.txnId == txn);
    final to = payArriving(data, row, today: on)!;
    await db.editTransaction(
      transactionId: txn,
      accountId: bank,
      date: on,
      today: on,
      confirm: true,
    );
    final before = await waiting();
    final taken = await db.takeAsPay(
      transactionId: txn,
      accountId: bank,
      scheduleId: to.pay,
      payday: to.payday,
      today: on,
    );
    final after = await waiting();
    await db.undoTakeAsPay(taken);
    expect(await waiting(), before);
    await db.redoTakeAsPay(taken);
    expect(await waiting(), after);
    return after;
  }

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
  Future<List<(DateTime, int)>> expected({DateTime? on, DateTime? to}) async {
    final data = await db.loadLedger();
    final f = forecastOf(
      data,
      data.accounts[bank]!,
      today: on ?? today,
      to: to ?? DateTime(2026, 10, 31),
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

  test('about its amount it is once, at the smaller; far from it, or its '
      'amount from another name, it is asked about and counted', () async {
    Future<TypedPay> said(int id) async =>
        typedPays(await db.loadLedger(), bank, today: today)[id]!;
    final id = await typed(DateTime(2026, 10, 9), 240000000);
    expect(await expected(), [sep25, (oct9.$1, 240000000), oct23]);
    expect((await said(id)).same, isTrue);
    await db.softDeleteMany([id]);
    for (final (amount, payee) in [(150000000, payer), (250000000, 'Цалин')]) {
      final id = await typed(oct9.$1, amount, payee: payee);
      expect(await expected(), hasLength(4));
      expect((await said(id)).same, isFalse);
      expect((await said(id)).payday, oct9.$1);
      await db.setPreference(payForKey(id), '$pay');
      expect(await expected(), [sep25, (oct9.$1, amount), oct23]);
      await db.softDeleteMany([id]);
    }
    // Capitals and spaces don't make another name.
    await typed(oct9.$1, 250000000, payee: 'ALTAN GADAS llc ');
    expect(await expected(), hasLength(3));
  });

  test('picked, it is the nearest payday still to come, however far, and '
      'though the forecast stops before that payday', () async {
    await save(id: pay, rule: PayRule.monthly);
    final far = (DateTime(2026, 10, 12), 250000000);
    final id = await typed(far.$1, far.$2);
    expect(await expected(), [sep25, far, oct23]);
    await db.setPreference(payForKey(id), '$pay');
    expect(await expected(), [sep25, far]);
    expect(await expected(to: DateTime(2026, 10, 15)), [sep25, far]);
    await db.softDeleteMany([id]);
    // Just after a payday that came: the next one, paid early.
    await came(sep25.$1, 250000000);
    final early = (DateTime(2026, 10, 1), 250000000);
    final soon = await typed(early.$1, early.$2);
    await db.setPreference(payForKey(soon), '$pay');
    expect(await expected(on: sep25.$1), [early]);
    expect(await confirm(soon, early.$1), [DateTime(2026, 11, 25)]);
  });

  test('split pay typed late is the part it is the amount of', () async {
    await db.savePaySchedule(
      id: pay,
      accountId: bank,
      payee: payer,
      amount: 150000000,
      amount2: 100000000,
      rule: PayRule.twiceMonthly,
      day1: 25,
      day2: 10,
      today: today,
    );
    await typed(DateTime(2026, 10, 16), 150000000);
    expect(await expected(), [
      (sep25.$1, 150000000),
      (oct9.$1, 100000000),
      (DateTime(2026, 10, 16), 150000000),
    ]);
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

  test('confirmed late or early, it takes the payday it was typed for, and '
      'the next is still expected once', () async {
    await save(id: pay, rule: PayRule.everyWeeks, amount: 50000000);
    final first = await typed(DateTime(2026, 9, 18), 50000000);
    // Tuesday is nearer the 25th than the 18th.
    final tuesday = DateTime(2026, 9, 22);
    await db.ensurePaydays(tuesday);
    expect(await waiting(), [DateTime(2026, 9, 18), DateTime(2026, 9, 25)]);
    expect(await confirm(first, tuesday), [DateTime(2026, 9, 25)]);
    // Monday is nearer the 18th, which has come.
    final monday = DateTime(2026, 9, 21);
    final next = await typed(DateTime(2026, 9, 25), 50000000);
    expect(await confirm(next, monday), [DateTime(2026, 10, 2)]);
  });

  test('a bonus typed beside pay that varies is still counted once the pay '
      'has come', () async {
    await save(id: pay, varies: true, amount: 200000000);
    await came(sep25.$1, 230000000);
    final bonus = (DateTime(2026, 9, 30), 300000000);
    await typed(bonus.$1, bonus.$2);
    expect(await expected(on: sep25.$1), contains(bonus));
  });
}
