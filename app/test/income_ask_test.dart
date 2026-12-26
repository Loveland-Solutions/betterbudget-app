import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/budget.dart'
    show Payday, PaydayState, paydaysIn, periodPay;
import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/income_ask.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart' show Currency;
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/setup.dart' show nextPayday;
import 'package:betterbudget/l10n/app_localizations_en.dart';
import 'package:betterbudget/ui/data_words.dart' show rowPayee;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// "Is this your expected paycheck, or extra money?" (owner, 2026-12-26).
void main() {
  final today = DateTime(2026, 9, 16);
  late AppDatabase db;
  late int checking, income, pay;

  Future<LedgerData> load() => db.loadLedger();
  Future<int> type(DateTime date, int amount, {String payee = 'Altan Gadas'}) =>
      db.postSimple(
        accountId: checking,
        date: date,
        today: today,
        payee: payee,
        counterAccountId: income,
        amount: amount,
      );
  Future<int> salary({
    String name = 'Altan Gadas',
    int day = 25,
    int amount = 200000000,
    int? id,
    PayRule rule = PayRule.monthly,
  }) async => (await db.savePaySchedule(
    id: id,
    accountId: checking,
    payee: name,
    amount: amount,
    rule: rule,
    day1: day,
    today: today,
  )).after.id;

  /// What the forecast counts coming into the account through October.
  Future<List<(DateTime, int)>> coming() async {
    final data = await load();
    final waiting = withoutAsked(
      data,
      data.registerFor(checking).scheduled,
      today: today,
    );
    return [
      for (final r in [
        ...withoutMaybeIn(data, checking, waiting, today: today),
        ...projectScheduled(
          waiting,
          until: DateTime(2026, 11, 30),
          payById: data.payScheduleById,
          planOf: (id) => data.plans[id],
          said: (id) => saidPayday(data.prefs, id),
          pays: data.paySchedules,
        ),
      ])
        if (r.amount > 0) (r.date, r.amount),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
  }

  Future<List<DateTime>> asked(int id) async {
    final data = await load();
    final all = data.registerFor(checking);
    final row = [
      ...all.posted,
      ...all.scheduled,
    ].firstWhere((r) => r.txnId == id);
    return [for (final c in incomeAsked(data, row, today: today)) c.payday];
  }

  Future<PayTaken> expected(int id, DateTime payday, {int? of}) => db.takeAsPay(
    transactionId: id,
    accountId: checking,
    scheduleId: of ?? pay,
    today: today,
    payday: payday,
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    checking = await db.createAccount(
      name: 'TDB Checking',
      type: AccountType.asset,
    );
    income = await db.incomeCategory();
    pay = await salary();
  });
  tearDown(() => db.close());

  final sep = DateTime(2026, 9, 25);
  final oct = DateTime(2026, 10, 23); // the 25th is a Sunday
  final nov = DateTime(2026, 11, 25);
  const full = 200000000;

  test(
    'typed ahead, it is asked about and not counted until answered',
    () async {
      final id = await type(DateTime(2026, 9, 24), full);
      expect(await asked(id), [sep]);
      expect(await coming(), [(sep, full), (oct, full), (nov, full)]);
    },
  );

  test('the expected paycheck takes the payday’s place, on its own date and '
      'amount; undo and redo', () async {
    final id = await type(DateTime(2026, 9, 24), 190000000);
    final before = await coming();
    final taken = await expected(id, sep);
    final after = [
      (DateTime(2026, 9, 24), 190000000),
      (oct, full),
      (nov, full),
    ];
    expect(await coming(), after);
    expect(await asked(id), isEmpty);
    // Opening the app schedules nothing more beside it.
    expect(await db.ensurePaydays(today), isEmpty);
    expect(await db.ensurePaydays(DateTime(2026, 9, 24)), isEmpty);
    await db.undoTakeAsPay(taken);
    expect(await coming(), before);
    expect(await asked(id), [sep]);
    await db.redoTakeAsPay(taken);
    expect(await coming(), after);

    // Its day past and not confirmed: the next one is scheduled behind it.
    expect(await db.ensurePaydays(DateTime(2026, 9, 26)), hasLength(1));
    expect(await coming(), after);
  });

  test('typed for a later payday, the ones before it still come', () async {
    final id = await type(DateTime(2026, 10, 25), full);
    expect(await asked(id), [oct]);
    await expected(id, oct);
    expect(await coming(), [
      (sep, full),
      (DateTime(2026, 10, 25), full),
      (nov, full),
    ]);
    // The first one comes: the one typed is next, not another beside it.
    final came = await type(DateTime(2026, 9, 16), full);
    await expected(came, sep);
    expect(await coming(), [(DateTime(2026, 10, 25), full), (nov, full)]);
    final data = await load();
    final row = data
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.txnId == came);
    expect(paydayAfter(data, row)?.date, DateTime(2026, 10, 25));
  });

  test('extra money keeps where it came from, and both are counted', () async {
    final id = await type(DateTime(2026, 9, 24), 50000000);
    await db.sayPreferences({incomeExtraKey(id): incomeSource(pay)});
    expect(await asked(id), isEmpty);
    expect(await coming(), [
      (DateTime(2026, 9, 24), 50000000),
      (sep, full),
      (oct, full),
      (nov, full),
    ]);
    final data = await load();
    final row = data
        .registerFor(checking)
        .scheduled
        .firstWhere((r) => r.txnId == id);
    expect(incomeFrom(data, row), pay);
    expect(row.payScheduleId, isNull);
  });

  test('money already in: marked as income it is asked, and the paycheck it '
      'may be isn’t counted as well', () async {
    final id = await type(DateTime(2026, 9, 15), full);
    // Income from before this was asked stays as it is.
    expect(await asked(id), isEmpty);
    await db.sayPreferences({incomeAskKey(id): incomeSource(pay)});
    expect(await asked(id), [sep]);
    expect(await coming(), [(oct, full), (nov, full)]);
    await db.sayPreferences({
      incomeAskKey(id): null,
      incomeExtraKey(id): incomeSource(pay),
    });
    expect(await coming(), [(sep, full), (oct, full), (nov, full)]);
  });

  test('extra money is received on top of the pay still to come, and is not '
      'one of the last few paychecks', () async {
    final id = await type(DateTime(2026, 9, 15), 50000000);
    Future<({int came, int toCome})> budget() async {
      final p = periodPay(
        await load(),
        start: DateTime(2026, 9),
        end: DateTime(2026, 9, 30),
        today: today,
      );
      return (
        came: p.came[Currency.mnt] ?? 0,
        toCome: p.toCome[Currency.mnt] ?? 0,
      );
    }

    expect(await db.payHistory(checking, payee: 'Altan Gadas'), [50000000]);
    await db.sayPreferences({incomeExtraKey(id): incomeSource(pay)});
    expect(await budget(), (came: 50000000, toCome: full));
    expect(
      await db.payHistory(checking, scheduleId: pay, payee: 'Altan Gadas'),
      isEmpty,
    );
  });

  test('that payday’s pay in: the next one is offered; both taken, nothing '
      'is asked', () async {
    await expected(await type(DateTime(2026, 9, 16), full), sep);
    final next = await type(DateTime(2026, 9, 24), full);
    expect(await asked(next), [oct]);
    await expected(next, oct);
    expect(await asked(await type(DateTime(2026, 9, 26), 1000)), isEmpty);
    // Arrived, it takes the place of the one typed ahead.
    final came = await type(DateTime(2026, 9, 16), full);
    final data = await load();
    expect(
      incomeChoices(
        data,
        accountId: checking,
        date: DateTime(2026, 9, 16),
        today: today,
        but: came,
      ).single.payday,
      oct,
    );
    await expected(came, oct);
    expect(await coming(), [(DateTime(2026, 9, 26), 1000), (nov, full)]);
  });

  test('two incomes: a paycheck of each, or only the one named', () async {
    final other = await salary(name: 'Nomin', day: 30, amount: 90000000);
    final data = await load();
    List<int> of({int? from}) => [
      for (final c in incomeChoices(
        data,
        accountId: checking,
        date: DateTime(2026, 9, 24),
        today: today,
        from: from,
      ))
        c.pay.id,
    ];
    expect(of(), unorderedEquals([pay, other]));
    expect(of(from: other), [other]);
  });

  test(
    'changing or stopping the regular income leaves what was typed',
    () async {
      final id = await type(DateTime(2026, 9, 24), 190000000);
      await expected(id, sep);
      await salary(id: pay, amount: 210000000);
      expect(await coming(), [
        (DateTime(2026, 9, 24), 190000000),
        (oct, 210000000),
        (nov, 210000000),
      ]);
      // Paid the day before now: still that payday's.
      await salary(id: pay, day: 24, amount: 210000000);
      expect((await coming()).take(2), [
        (DateTime(2026, 9, 24), 190000000),
        (oct, 210000000),
      ]);
      await db.stopPaySchedule(pay, today);
      expect(await coming(), [(DateTime(2026, 9, 24), 190000000)]);
    },
  );

  test('filed elsewhere, it stops being the paycheck, which is expected '
      'again; undo', () async {
    final id = await type(DateTime(2026, 9, 24), full);
    await expected(id, sep);
    final left = await db.leavePay(
      transactionId: id,
      accountId: checking,
      scheduleId: pay,
      today: today,
    );
    expect(await coming(), [(sep, full), (oct, full), (nov, full)]);
    await db.undoLeavePay(left);
    expect(await coming(), [
      (DateTime(2026, 9, 24), full),
      (oct, full),
      (nov, full),
    ]);
  });

  test('deleted, that paycheck is skipped, as deleting a payday does; undone '
      'it is back', () async {
    final id = await type(DateTime(2026, 9, 24), full);
    await expected(id, sep);
    await db.softDelete(id);
    final made = await db.ensurePaydays(today);
    expect(await coming(), [(oct, full), (nov, full)]);
    await db.dropPaydays(made);
    await db.restoreMany([id]);
    expect((await coming()).first, (DateTime(2026, 9, 24), full));
  });

  test('typed on the phone: its answer comes with it, and one with no answer '
      'is asked here', () async {
    PhoneEntry entry(
      String id,
      int amount, {
      DateTime? payday,
      String? extra,
    }) => PhoneEntry(
      id: id,
      categoryId: payday == null ? phoneIncomeId : phonePayId(pay),
      accountId: '$checking',
      payee: 'Altan Gadas',
      amountMinor: amount,
      date: today,
      madeAt: today,
      payday: payday,
      extra: extra,
    );
    final take = (await db.takePhoneEntries([
      PhoneInbox(
        device: 'ab12',
        entries: [
          entry('check', full, payday: sep),
          entry('bonus', 50000000, extra: '$pay'),
          entry('gift', 1000000, extra: incomeNoPay),
          entry('old', 2000000),
        ],
      ),
    ], today: today))!;
    final [check, bonus, gift, old] = take.transactionIds;
    // The one still to answer may be October's: it isn't counted on.
    expect(await coming(), [(nov, full)]);
    final data = await load();
    RegisterRow row(int id) =>
        data.registerFor(checking).posted.singleWhere((r) => r.txnId == id);
    expect(row(check).payScheduleId, pay);
    expect(incomeFrom(data, row(bonus)), pay);
    expect(row(bonus).payScheduleId, isNull);
    expect(incomeFrom(data, row(gift)), isNull);
    expect(await asked(bonus), isEmpty);
    expect(await asked(gift), isEmpty);
    expect(await asked(old), [oct]);
    await db.undoPhoneTake(take);
    expect(await coming(), [(sep, full), (oct, full), (nov, full)]);
  });

  Future<RegisterRow> payday() async => (await load())
      .registerFor(checking)
      .scheduled
      .singleWhere((r) => r.payScheduleId == pay);

  test('a payday moved a few days by hand gives way all the same', () async {
    final row = await payday();
    await db.editTransaction(
      transactionId: row.txnId,
      accountId: checking,
      date: DateTime(2026, 9, 24),
      today: today,
    );
    final id = await type(DateTime(2026, 9, 23), full);
    final taken = await expected(id, sep);
    final after = [(DateTime(2026, 9, 23), full), (oct, full), (nov, full)];
    expect(await coming(), after);
    await db.undoTakeAsPay(taken);
    expect((await payday()).date, DateTime(2026, 9, 24));
    await db.redoTakeAsPay(taken);
    expect(await coming(), after);
  });

  test('answered before the pay’s day was changed, it is the nearest of the '
      'new ones', () async {
    final id = await type(today, full);
    await salary(id: pay, day: 24);
    await expected(id, sep);
    expect(
      (await coming()).map((c) => c.$1),
      isNot(contains(DateTime(2026, 9, 24))),
    );
  });

  test('the pay goes into another account: a paycheck typed stays, the ones '
      'after it go to the new one', () async {
    final id = await type(DateTime(2026, 9, 24), full);
    await expected(id, sep);
    final khan = await db.createAccount(name: 'Khan', type: AccountType.asset);
    await db.savePaySchedule(
      id: pay,
      accountId: khan,
      payee: 'Altan Gadas',
      amount: full,
      rule: PayRule.monthly,
      day1: 25,
      today: today,
    );
    expect(await coming(), [(DateTime(2026, 9, 24), full)]);
    expect(
      [
        for (final r in (await load()).registerFor(khan).scheduled)
          (r.date, r.amount),
      ],
      [(oct, full)],
    );
  });

  test('late pay is offered as the payday still waiting for it, unless it '
      'comes on another payday', () async {
    // Halves on the 10th and 25th; 09.25's still waits.
    await db.savePaySchedule(
      id: pay,
      accountId: checking,
      payee: 'Altan Gadas',
      amount: full,
      rule: PayRule.twiceMonthly,
      day1: 10,
      day2: 25,
      today: today,
    );
    final data = await load();
    List<DateTime> at(DateTime day) => [
      for (final c in incomeChoices(
        data,
        accountId: checking,
        date: day,
        today: day,
        amount: full,
      ))
        c.payday,
    ];
    expect(at(DateTime(2026, 10, 5)), [sep]);
    expect(at(DateTime(2026, 10, 9)), [DateTime(2026, 10, 9)]);
  });

  test('what was answered in 0.207 is kept', () async {
    final extra = await type(DateTime(2026, 9, 24), 50000000);
    await db.setPreference('income.payFor.$extra', '0');
    final picked = await type(DateTime(2026, 9, 24), full);
    await db.setPreference('income.payFor.$picked', '$pay');
    expect(await asked(extra), isEmpty);
    expect(await asked(picked), [sep]);
    final data = await load();
    final row = data
        .registerFor(checking)
        .scheduled
        .singleWhere((r) => r.txnId == picked);
    expect(incomeFrom(data, row), pay);
    expect(incomeSourceAsked(data.prefs, picked), '$pay');
  });

  test('the rest of a paycheck still owed isn’t asked about', () async {
    final row = await payday();
    final rest = await db.editTransaction(
      transactionId: row.txnId,
      accountId: checking,
      date: today,
      today: today,
      amount: 150000000,
      confirm: true,
      keepOwed: true,
    );
    expect(await asked(rest!), isEmpty);
    await db.ensurePaydays(today);
    expect(await coming(), [(sep, 50000000), (oct, full), (nov, full)]);
  });

  group('a payday dated far from its day keeps it (#910)', () {
    // October's pay is in, and November's waits.
    final early = DateTime(2026, 11, 5);
    late RegisterRow waiting;
    setUp(() async {
      final row = await payday();
      await db.editTransaction(
        transactionId: row.txnId,
        accountId: checking,
        date: sep,
        today: sep,
        confirm: true,
      );
      await db.ensurePaydays(sep, only: pay);
      final next = await payday();
      await db.editTransaction(
        transactionId: next.txnId,
        accountId: checking,
        date: oct,
        today: oct,
        confirm: true,
      );
      await db.ensurePaydays(oct, only: pay);
      waiting = await payday();
      expect(waiting.date, nov);
    });
    Future<List<DateTime>> scheduled() async => [
      for (final r in (await load()).registerFor(checking).scheduled) r.date,
    ];
    Future<void> confirm(DateTime on, {int? amount}) => db.editTransaction(
      transactionId: waiting.txnId,
      accountId: checking,
      date: on,
      today: on,
      amount: amount,
      confirm: true,
    );
    final dec = DateTime(2026, 12, 25);

    test('confirmed well ahead, it isn’t expected again', () async {
      final before = await db.snapshot(waiting.txnId);
      await confirm(early);
      final next = await db.ensurePaydays(early, only: pay);
      expect(await scheduled(), [dec]);
      final data = await load();
      final row = data
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == waiting.txnId);
      expect(paydayOf(data, data.paySchedules.single, row), nov);
      expect(await db.ensurePaydays(early), isEmpty);

      // Undone, it waits as it did, and is confirmed on its day like any.
      await db.dropPaydays(next);
      await db.restoreSnapshot(before);
      expect(await scheduled(), [nov]);
      expect(await db.ensurePaydays(early), isEmpty);
      await confirm(nov);
      await db.ensurePaydays(nov, only: pay);
      expect(await scheduled(), [dec]);
    });

    test('confirmed very late, the payday after it still comes', () async {
      final late = DateTime(2026, 12, 18);
      await confirm(late);
      await db.ensurePaydays(late, only: pay);
      expect(await scheduled(), [dec]);
    });

    test('moved ahead and then confirmed, it is still November’s', () async {
      final today = DateTime(2026, 10, 26);
      await db.editTransaction(
        transactionId: waiting.txnId,
        accountId: checking,
        date: early,
        today: today,
      );
      expect(await db.ensurePaydays(today), isEmpty);
      final data = await load();
      final rows = projectScheduled(
        data.registerFor(checking).scheduled,
        until: dec,
        payById: data.payScheduleById,
        planOf: (id) => data.plans[id],
        said: (id) => saidPayday(data.prefs, id),
        pays: data.paySchedules,
      );
      expect([for (final r in rows) r.date], [dec]);
      // The app's own payday still: a change to the pay replaces it.
      expect(typedAhead(data.prefs, waiting), isFalse);
      await db.savePaySchedule(
        id: pay,
        accountId: checking,
        payee: 'Altan Gadas',
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      final row = await payday();
      expect((row.date, row.amount), (nov, 210000000));

      await db.editTransaction(
        transactionId: row.txnId,
        accountId: checking,
        date: early,
        today: today,
      );
      await db.editTransaction(
        transactionId: row.txnId,
        accountId: checking,
        date: early,
        today: early,
        confirm: true,
      );
      await db.ensurePaydays(early, only: pay);
      expect(await scheduled(), [dec]);
    });

    Future<void> move(DateTime to, DateTime today) => db.editTransaction(
      transactionId: waiting.txnId,
      accountId: checking,
      date: to,
      today: today,
    );
    Future<List<DateTime>> forecast(DateTime until) async {
      final data = await load();
      return [
        for (final r in projectScheduled(
          data.registerFor(checking).scheduled,
          until: until,
          payById: data.payScheduleById,
          planOf: (id) => data.plans[id],
          said: (id) => saidPayday(data.prefs, id),
          pays: data.paySchedules,
        ))
          r.date,
      ];
    }

    final jan = DateTime(2027, 1, 25);

    test('moved ahead and then onto the next payday, it is that one', () async {
      final today = DateTime(2026, 10, 26);
      await move(early, today);
      final ahead = await db.snapshot(waiting.txnId);
      await move(dec, today);
      expect(await forecast(jan), [jan]);
      final onDec = await db.snapshot(waiting.txnId);

      // Undone it is November's again, and redone December's.
      await db.restoreSnapshot(ahead);
      expect(saidPayday((await load()).prefs, waiting.txnId), nov);
      await db.restoreSnapshot(onDec);
      expect(await forecast(jan), [jan]);
      await confirm(dec);
      await db.ensurePaydays(dec, only: pay);
      expect(await scheduled(), [jan]);
    });

    test('an undone confirm leaves no day behind', () async {
      final before = await db.snapshot(waiting.txnId);
      await confirm(early);
      final after = await db.snapshot(waiting.txnId);
      await db.restoreSnapshot(before);
      expect(saidPayday((await load()).prefs, waiting.txnId), isNull);
      await db.restoreSnapshot(after);
      expect(saidPayday((await load()).prefs, waiting.txnId), nov);
    });

    test('late pay still to come stays when the pay is changed', () async {
      final late = DateTime(2026, 12, 12);
      await move(late, nov);
      final today = DateTime(2026, 12);
      await db.ensurePaydays(today, only: pay);
      expect(await scheduled(), unorderedEquals([late, dec]));
      await db.savePaySchedule(
        id: pay,
        accountId: checking,
        payee: 'Altan Gadas',
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      expect(await scheduled(), unorderedEquals([late, dec]));
    });
  });

  group('the first payday is the date typed (#923)', () {
    final today = DateTime(2026, 11, 10);
    final first = DateTime(2026, 12, 25);
    Future<List<DateTime>> scheduled() async => [
      for (final r in (await load()).registerFor(checking).scheduled) r.date,
    ];
    setUp(() async {
      await db.stopPaySchedule(pay, sep);
      await db.softDeleteMany([
        for (final r in (await load()).registerFor(checking).scheduled) r.txnId,
      ]);
      pay = (await db.savePaySchedule(
        accountId: checking,
        name: 'Jenny',
        amount: 200000000,
        rule: PayRule.monthly,
        day1: 25,
        anchor: first,
        today: today,
      )).after.id;
    });

    test('nothing is expected before it', () async {
      expect(await scheduled(), [first]);
      final data = await load();
      expect(nextPayday(data, today), first);
      expect(
        paydaysIn(
          data,
          start: DateTime(2026, 11),
          end: DateTime(2026, 11, 30),
          today: today,
        ),
        isEmpty,
      );
      // Money in November isn't offered as a paycheck that isn't coming.
      final choice = incomeChoices(
        data,
        accountId: checking,
        date: DateTime(2026, 11, 24),
        today: today,
      ).single;
      expect(choice.payday, first);
      // The form opens on the date typed.
      expect(data.paySchedules.single.asPlan(today).due, first);
    });

    test('a payday before it never "didn\'t come", and pay that came is still '
        'counted', () async {
      final late = DateTime(2026, 11, 28);
      List<Payday> november(LedgerData data) => paydaysIn(
        data,
        start: DateTime(2026, 11),
        end: DateTime(2026, 11, 30),
        today: late,
      );
      expect(november(await load()), isEmpty);
      final id = await type(DateTime(2026, 11, 25), 200000000);
      await db.editTransaction(
        transactionId: id,
        accountId: checking,
        date: DateTime(2026, 11, 25),
        today: late,
        confirm: true,
      );
      await db.takeAsPay(
        transactionId: id,
        accountId: checking,
        scheduleId: pay,
        today: late,
        payday: DateTime(2026, 11, 25),
      );
      expect(november(await load()).single.state, PaydayState.came);
    });

    test('a pay with a name and nobody it is from shows its name', () async {
      final row = (await load()).registerFor(checking).scheduled.single;
      expect(rowPayee(WordsEn(), row), 'Jenny');
      expect(row.txnPayee, isNull);
    });
  });

  group('first payday moved later while paychecks still wait (#923)', () {
    final today = DateTime(2026, 11, 10);
    final later = DateTime(2026, 12, 25);
    final oct = DateTime(2026, 10, 23), nov = DateTime(2026, 11, 25);
    Future<List<DateTime>> scheduled() async =>
        [for (final r in (await load()).registerFor(checking).scheduled) r.date]
          ..sort();
    Future<PayChange> save({
      DateTime? anchor,
      bool? removeOld,
      int amount = 200000000,
      int day1 = 25,
    }) => db.savePaySchedule(
      id: pay,
      accountId: checking,
      name: 'Jenny',
      amount: amount,
      rule: PayRule.monthly,
      day1: day1,
      anchor: anchor ?? later,
      removeOld: removeOld,
      today: today,
    );
    setUp(() async {
      await db.stopPaySchedule(pay, sep);
      await db.softDeleteMany([
        for (final r in (await load()).registerFor(checking).scheduled) r.txnId,
      ]);
      pay = (await db.savePaySchedule(
        accountId: checking,
        name: 'Jenny',
        amount: 200000000,
        rule: PayRule.monthly,
        day1: 25,
        anchor: DateTime(2026, 10, 25),
        today: DateTime(2026, 10, 10),
      )).after.id;
      await db.ensurePaydays(today);
      expect(await scheduled(), [oct, nov]);
    });

    test('asked about only when other paydays are picked', () async {
      final data = await load();
      final p = data.paySchedules.single;
      final plan = p.asPlan(today);
      CategoryPlan first(DateTime d) => CategoryPlan(
        categoryId: 1,
        kind: PlanKind.byDate,
        amount: plan.amount,
        start: today,
        due: d,
        everyMonths: 1,
      );
      expect(p.newFirst(plan, today), isNull);
      expect(p.newFirst(first(later), today), later);
      // Earlier than the form showed too: late pay may be waiting.
      expect(
        p.newFirst(first(DateTime(2026, 11, 20)), today),
        DateTime(2026, 11, 20),
      );
      // On dates, the form's first one moves on by itself.
      PaySchedule dates(DateTime anchor) => PaySchedule(
        id: 1,
        categoryId: 1,
        accountId: 1,
        amount: 100,
        rule: PayRule.custom,
        anchor: anchor,
        repeat: const PayRepeat(onDates: [(3, 15), (9, 15)]),
      );
      expect(
        dates(DateTime(2026, 3, 15))
            .newFirst(dates(DateTime(2027, 3, 15)).asPlan(today), today),
        isNull,
      );
      expect(
        [for (final t in paychecksBefore(data, p, later)) t.date],
        [oct, nov],
      );
      expect(paychecksBefore(data, p, oct), isEmpty);
    });

    test('Remove takes the late one and the coming one, with undo and '
        'redo', () async {
      final c = await save(removeOld: true);
      expect(await scheduled(), [later]);
      await db.ensurePaydays(today);
      expect(await scheduled(), [later]);
      await db.undoPayChange(c);
      expect(await scheduled(), [oct, nov]);
      await db.redoPayChange(c);
      expect(await scheduled(), [later]);
    });

    test('Keep leaves both beside the new one, and a later change does '
        'too', () async {
      final c = await save(removeOld: false);
      expect(await scheduled(), [oct, nov, later]);
      await db.ensurePaydays(today);
      expect(await scheduled(), [oct, nov, later]);
      final again = await save(amount: 210000000);
      expect(await scheduled(), [oct, nov, later]);
      await db.undoPayChange(again);
      await db.undoPayChange(c);
      expect(await scheduled(), [oct, nov]);
      expect((await load()).prefs.keys.where((k) => k.contains('payday')), []);
      await db.redoPayChange(c);
      expect(await scheduled(), [oct, nov, later]);
    });

    test('one kept is its own, not the First payday\'s, when the day of the '
        'month changes', () async {
      final fifth = DateTime(2026, 12, 4);
      await save(anchor: DateTime(2026, 12, 5), day1: 5, removeOld: false);
      expect(await scheduled(), [oct, nov, fifth]);
      var data = await load();
      final until = DateTime(2027, 1, 10);
      List<DateTime> ahead(LedgerData data) => [
        for (final r in projectScheduled(
          data.registerFor(checking).scheduled,
          until: until,
          payById: data.payScheduleById,
          planOf: (_) => null,
          said: (id) => saidPayday(data.prefs, id),
        ))
          r.date,
      ];
      expect(ahead(data), [DateTime(2027, 1, 5)]);
      // Budget's November expects it.
      final days = paydaysIn(
        data,
        start: DateTime(2026, 11),
        end: DateTime(2026, 11, 30),
        today: today,
      );
      expect([for (final d in days) d.date], [nov]);
      expect(
        periodPay(
          data,
          start: DateTime(2026, 11),
          end: DateTime(2026, 11, 30),
          today: today,
        ).toCome[Currency.mnt],
        200000000,
      );
      // Money that comes for it is asked about as it.
      expect(
        incomeChoices(
          data,
          accountId: checking,
          date: nov,
          today: nov,
        ).single.payday,
        nov,
      );
      final row = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.date == nov);
      await db.editTransaction(
        transactionId: row.txnId,
        accountId: checking,
        date: nov,
        today: nov,
        confirm: true,
      );
      await db.ensurePaydays(nov);
      expect(await scheduled(), [oct, fifth]);
    });

    test('only the weekend changed: the one waiting moves with it', () async {
      final sunday = DateTime(2026, 10, 25);
      final from = DateTime(2026, 10, 12);
      await db.softDeleteMany([
        for (final r in (await load()).registerFor(checking).scheduled) r.txnId,
      ]);
      pay = (await db.savePaySchedule(
        accountId: checking,
        name: 'Jeff',
        amount: 100000000,
        rule: PayRule.monthly,
        anchor: sunday,
        today: from,
      )).after.id;
      expect(await scheduled(), [oct]);
      await db.savePaySchedule(
        id: pay,
        accountId: checking,
        name: 'Jeff',
        amount: 100000000,
        rule: PayRule.monthly,
        anchor: sunday,
        weekend: PayWeekend.after,
        today: from,
      );
      expect(await scheduled(), [DateTime(2026, 10, 26)]);
    });
  });

  test('a changed pay keeps its first payday until another is picked', () {
    final today = DateTime(2026, 11, 10);
    final p = PaySchedule(
      id: 1,
      categoryId: 1,
      accountId: 1,
      amount: 100,
      rule: PayRule.monthly,
      day1: 31,
      anchor: DateTime(2026, 8, 31),
    );
    // The form shows a month that has a 31st; November's still comes.
    final shown = p.asPlan(today);
    expect(shown.due, DateTime(2026, 12, 31));
    expect(p.firstKept(shown, today), DateTime(2026, 8, 31));
    expect(p.comingAfter(today), DateTime(2026, 11, 30));
    final later = CategoryPlan(
      categoryId: 1,
      kind: PlanKind.byDate,
      amount: 100,
      start: today,
      due: DateTime(2027, 1, 31),
      everyMonths: 1,
    );
    expect(p.firstKept(later, today), DateTime(2027, 1, 31));
  });

  test(
    'a first payday on a weekend is paid the Friday before, not skipped',
    () {
      for (final rule in [PayRule.monthly, PayRule.everyWeeks]) {
        final p = PaySchedule(
          id: 1,
          categoryId: 1,
          accountId: 1,
          amount: 100,
          rule: rule,
          day1: 10,
          anchor: DateTime(2026, 10, 10), // a Saturday
        );
        expect(p.comingAfter(DateTime(2026, 9, 20)), DateTime(2026, 10, 9));
      }
    },
  );

  test('until it is answered, money said to be from a pay is not also still to '
      'come', () async {
    final id = await type(sep, 200000000, payee: 'ALTANGADAS LLC');
    int toCome(LedgerData d) =>
        periodPay(
          d,
          start: DateTime(2026, 9),
          end: DateTime(2026, 9, 30),
          today: today,
        ).toCome[Currency.mnt] ??
        0;
    await db.sayPreferences({incomeAskKey(id): '$pay'});
    // Dated ahead, so still scheduled; in, it is that pay's.
    await db.editTransaction(
      transactionId: id,
      accountId: checking,
      date: today,
      today: today,
      confirm: true,
    );
    expect(toCome(await load()), 0);
    await db.sayPreferences({
      incomeAskKey(id): null,
      incomeExtraKey(id): '$pay',
    });
    expect(toCome(await load()), greaterThan(0));
  });
}
