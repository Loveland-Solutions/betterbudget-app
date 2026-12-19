import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// A savings goal's money in the forecast (#418, the owner's pick
/// 2026-12-19: "all of it on the Ready by date"): an amount expected on the
/// goal's date, with no row to confirm.
void main() {
  final today = DateTime(2026, 10, 20);
  final oct = DateTime(2026, 10, 1);
  const checking = 1, wallet = 2, trip = 12, food = 10, opening = 30;
  const salary = 20;
  var nextId = 100;

  AccountInfo acct(int id, String name, AccountType t, {String? group}) =>
      AccountInfo(
        id: id,
        name: name,
        type: t,
        currency: Currency.mnt,
        group: group,
      );

  /// Paid on the 25th, the budget by calendar month.
  const pay25 = PaySchedule(
    id: 1,
    categoryId: salary,
    accountId: checking,
    amount: 150000000,
    rule: PayRule.monthly,
    day1: 25,
    weekend: PayWeekend.keep,
  );

  TxnData move(
    DateTime date,
    int from,
    int to,
    int amount, {
    bool scheduled = false,
    int? plan,
  }) => TxnData(
    id: nextId++,
    date: date,
    scheduled: scheduled,
    planCategoryId: plan,
    entries: [
      EntryData(
        id: nextId++,
        accountId: from,
        amount: -amount,
        currency: Currency.mnt,
      ),
      EntryData(
        id: nextId++,
        accountId: to,
        amount: amount,
        currency: Currency.mnt,
      ),
    ],
  );

  BudgetAmount put(DateTime date, int amount) =>
      BudgetAmount(categoryId: trip, date: date, amount: amount);

  /// ₮2,000,000 to have ready for a trip, paid from checking.
  CategoryPlan goal(DateTime due, {int? every}) => CategoryPlan(
    categoryId: trip,
    kind: PlanKind.byDate,
    amount: 200000000,
    start: DateTime(2026, 8, 1),
    due: due,
    everyMonths: every,
    paidFrom: checking,
  );

  /// ₮5,000,000 in checking and the trip's goal.
  LedgerData ledger(
    CategoryPlan plan, {
    List<TxnData> rows = const [],
    List<BudgetAmount> amounts = const [],
    Map<String, String> prefs = const {},
    bool isGoal = true,
    List<PaySchedule> pay = const [],
    int paidFrom = checking,
  }) => LedgerData(
    prefs: {if (isGoal) ReadyKeys.goal(trip): 'yes', ...prefs},
    plans: [plan],
    paySchedules: pay,
    paidFrom: {trip: paidFrom},
    accounts: [
      acct(checking, 'Checking', AccountType.asset),
      acct(wallet, 'Cash', AccountType.asset, group: LedgerGroups.cash),
      acct(salary, 'Salary', AccountType.income),
      acct(food, 'Groceries', AccountType.expense),
      acct(trip, 'Trip', AccountType.expense),
      acct(opening, 'Opening balances', AccountType.equity),
    ],
    txns: [move(DateTime(2026, 8, 1), opening, checking, 500000000), ...rows],
    budgetAmounts: amounts,
  );

  List<(DateTime, int)> goals(
    LedgerData d, {
    DateTime? until,
    bool funds = false,
    DateTime? on,
  }) => [
    for (final g in projectGoals(
      d,
      accountId: checking,
      today: on ?? today,
      until: until ?? DateTime(2027, 2, 17),
      funds: funds,
    ))
      (g.date, g.amount),
  ];

  final nov15 = DateTime(2026, 11, 15);

  test('before its date: the amount to have ready, whatever is put aside', () {
    expect(goals(ledger(goal(nov15))), [(nov15, -200000000)]);
    // ₮500,000 put aside so far: the forecast still expects all of it.
    expect(goals(ledger(goal(nov15), amounts: [put(oct, 50000000)])), [
      (nov15, -200000000),
    ]);
    // A date past the stretch asked for: nothing yet.
    expect(goals(ledger(goal(nov15)), until: DateTime(2026, 11, 14)), isEmpty);
  });

  test('each purchase entered for it makes the amount smaller', () {
    final d = ledger(
      goal(nov15),
      amounts: [put(oct, 50000000)],
      rows: [move(DateTime(2026, 10, 12), checking, trip, 30000000)],
    );
    expect(goals(d), [(nov15, -170000000)]);
  });

  test('a purchase typed with a later date comes on its own date', () {
    final d = ledger(
      goal(nov15),
      amounts: [put(oct, 50000000)],
      rows: [
        move(DateTime(2026, 11, 20), checking, trip, 40000000, scheduled: true),
      ],
    );
    expect(goals(d), [(nov15, -160000000)]);
  });

  test('its date gone by this month: counted today until it is spent', () {
    final due = DateTime(2026, 10, 10);
    var d = ledger(goal(due), amounts: [put(oct, 200000000)]);
    expect(goals(d), [(due, -200000000)]);
    // The forecast takes it out today, as it does a late bill.
    final f = forecastOf(d, d.accounts[checking]!, today: today);
    expect(f.goalsTotal, 200000000);
    expect(f.steps.single.date, today);
    expect(f.steps.single.balance, 300000000);
    expect(f.isGoal(f.steps.single.row), isTrue);
    // ₮1,500,000 of it bought since.
    d = ledger(
      goal(due),
      amounts: [put(oct, 200000000)],
      rows: [move(DateTime(2026, 10, 15), checking, trip, 150000000)],
    );
    expect(goals(d), [(due, -50000000)]);
  });

  test('once, its date in a month gone by: less what was bought', () {
    final due = DateTime(2026, 9, 10);
    final sep = DateTime(2026, 9, 1);
    var d = ledger(
      goal(due),
      amounts: [put(sep, 200000000)],
      rows: [move(DateTime(2026, 9, 12), checking, trip, 120000000)],
    );
    expect(goals(d), [(due, -80000000)]);
    // All of it spent: nothing more is expected.
    d = ledger(
      goal(due),
      amounts: [put(sep, 200000000)],
      rows: [move(DateTime(2026, 9, 12), checking, trip, 200000000)],
    );
    expect(goals(d), isEmpty);
  });

  test('one that repeats: each later date, whole', () {
    final d = ledger(goal(nov15, every: 12));
    expect(goals(d, until: DateTime(2028, 1, 1)), [
      (nov15, -200000000),
      (DateTime(2027, 11, 15), -200000000),
    ]);
  });

  test('one that repeats, after a date: what is left of it, and the next', () {
    final due = DateTime(2026, 9, 10);
    final d = ledger(
      goal(due, every: 12),
      amounts: [put(DateTime(2026, 9, 1), 200000000)],
      rows: [move(DateTime(2026, 9, 12), checking, trip, 120000000)],
    );
    expect(goals(d, until: DateTime(2027, 10, 1)), [
      (due, -80000000),
      (DateTime(2027, 9, 10), -200000000),
    ]);
  });

  group('after the date’s month, behind on the goal (#819)', () {
    final due = DateTime(2026, 9, 10);
    final sep = DateTime(2026, 9, 1);
    final next = DateTime(2027, 9, 10);
    final until = DateTime(2027, 10, 1);
    // ₮500,000 put aside, ₮300,000 bought two days after the date.
    final bought = move(DateTime(2026, 9, 12), checking, trip, 30000000);

    test('once: the whole amount less what was bought, not what is left', () {
      var d = ledger(goal(due), amounts: [put(sep, 50000000)], rows: [bought]);
      expect(goals(d), [(due, -170000000)]);
      // A happens-once goal has no "I'm done spending" on its Budget row.
      expect(goalStillExpected(d, trip, today: today), isNull);
      // "It's done" on the Savings page ends it.
      d = ledger(
        goal(due),
        amounts: [put(sep, 50000000)],
        rows: [bought],
        prefs: {ReadyKeys.goalLate(trip): 'done'},
      );
      expect(goals(d), isEmpty);
    });

    test('every year: the whole amount less what was bought', () {
      final d = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000)],
        rows: [bought],
      );
      expect(goals(d, until: until), [(due, -170000000), (next, -200000000)]);
      expect(goalStillExpected(d, trip, today: today), (
        date: due,
        amount: 170000000,
      ));
    });

    test('every year: still expected once nothing of it is left', () {
      // All ₮500,000 put aside is spent: the Budget row has nothing left
      // from the date, and the forecast still expects ₮1,500,000.
      var d = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000)],
        rows: [bought, move(DateTime(2026, 9, 20), checking, trip, 20000000)],
      );
      expect(goals(d, until: until), [(due, -150000000), (next, -200000000)]);
      expect(goalStillExpected(d, trip, today: today)?.amount, 150000000);
      // A purchase in October, with money put aside for next year by then,
      // counts for the date gone by first: next year's stays whole.
      d = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000), put(oct, 20000000)],
        rows: [
          bought,
          move(DateTime(2026, 9, 20), checking, trip, 20000000),
          move(DateTime(2026, 10, 5), checking, trip, 10000000),
        ],
      );
      expect(goals(d, until: until), [(due, -140000000), (next, -200000000)]);
    });

    test('every year: all of it bought ends it', () {
      final d = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000)],
        rows: [bought, move(DateTime(2026, 10, 5), checking, trip, 170000000)],
      );
      expect(goals(d, until: until), [(next, -200000000)]);
      expect(goalStillExpected(d, trip, today: today), isNull);
    });

    test('every year: “I’m done spending” ends it', () {
      final d = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000)],
        rows: [bought],
        prefs: {
          ReadyKeys.goalMoved(trip): goalMovedValue(
            due,
            DateTime(2026, 10, 5),
            20000000,
          ),
        },
      );
      expect(goals(d, until: until), [(next, -200000000)]);
      expect(goalStillExpected(d, trip, today: today), isNull);
      // Said with nothing left to move, too.
      final none = ledger(
        goal(due, every: 12),
        amounts: [put(sep, 50000000)],
        rows: [bought, move(DateTime(2026, 9, 20), checking, trip, 20000000)],
        prefs: {
          ReadyKeys.goalMoved(trip): goalMovedValue(
            due,
            DateTime(2026, 10, 5),
            0,
          ),
        },
      );
      expect(goals(none, until: until), [(next, -200000000)]);
      expect(goalStillExpected(none, trip, today: today), isNull);
    });

    test('a goal with no account to pay from has nothing expected', () {
      final d = LedgerData(
        prefs: {ReadyKeys.goal(trip): 'yes'},
        plans: [goal(due, every: 12)],
        accounts: [
          acct(checking, 'Checking', AccountType.asset),
          acct(trip, 'Trip', AccountType.expense),
          acct(opening, 'Opening balances', AccountType.equity),
        ],
        txns: [
          move(DateTime(2026, 8, 1), opening, checking, 500000000),
          bought,
        ],
        budgetAmounts: [put(sep, 50000000)],
      );
      expect(goalStillExpected(d, trip, today: today), isNull);
    });
  });

  test('a purchase past what was put aside still makes it smaller', () {
    // Nothing put aside, ₮300,000 bought (in a budget that has begun:
    // Groceries was given money in September).
    var d = ledger(
      goal(nov15),
      amounts: [
        BudgetAmount(
          categoryId: food,
          date: DateTime(2026, 9, 1),
          amount: 10000000,
        ),
      ],
      rows: [move(DateTime(2026, 10, 12), checking, trip, 30000000)],
    );
    expect(goals(d), [(nov15, -170000000)]);
    // ₮200,000 put aside, ₮500,000 bought.
    d = ledger(
      goal(nov15),
      amounts: [put(oct, 20000000)],
      rows: [move(DateTime(2026, 10, 12), checking, trip, 50000000)],
    );
    expect(goals(d), [(nov15, -150000000)]);
  });

  group('a payday before the date, in the month before (code review)', () {
    final nov10 = DateTime(2026, 11, 10);
    final nov = DateTime(2026, 11, 1);
    for (final every in [null, 12]) {
      final kind = every == null ? 'once' : 'every year';
      test('$kind: the whole amount stays until its date', () {
        final d = ledger(
          goal(nov10, every: every),
          pay: const [pay25],
          amounts: [put(oct, 50000000)],
        );
        final until = DateTime(2027, 2, 1);
        expect(goals(d, on: DateTime(2026, 10, 31), until: until), [
          (nov10, -200000000),
        ]);
        expect(goals(d, on: DateTime(2026, 11, 2), until: until), [
          (nov10, -200000000),
        ]);
        // With nothing put aside too.
        final none = ledger(goal(nov10, every: every), pay: const [pay25]);
        expect(goals(none, on: DateTime(2026, 11, 2), until: until), [
          (nov10, -200000000),
        ]);
      });

      test('$kind: after the date that month, less what was bought', () {
        final on = DateTime(2026, 11, 12);
        final until = DateTime(2027, 2, 1);
        var d = ledger(
          goal(nov10, every: every),
          pay: const [pay25],
          amounts: [put(oct, 50000000)],
        );
        expect(goals(d, on: on, until: until), [(nov10, -200000000)]);
        // ₮200,000 bought in October, ₮300,000 on the 11th.
        d = ledger(
          goal(nov10, every: every),
          pay: const [pay25],
          amounts: [put(oct, 50000000)],
          rows: [
            move(DateTime(2026, 10, 20), checking, trip, 20000000),
            move(DateTime(2026, 11, 11), checking, trip, 30000000),
          ],
        );
        expect(goals(d, on: on, until: until), [(nov10, -150000000)]);
      });
    }

    test('“I’m done spending” ends what is expected of that date', () {
      final d = ledger(
        goal(nov10, every: 12),
        pay: const [pay25],
        amounts: [put(oct, 50000000)],
        prefs: {
          ReadyKeys.goalMoved(trip): goalMovedValue(
            nov10,
            DateTime(2026, 11, 11),
            50000000,
          ),
        },
      );
      expect(
        goals(d, on: DateTime(2026, 11, 12), until: DateTime(2027, 2, 1)),
        isEmpty,
      );
      expect(nov.isBefore(nov10), isTrue);
    });
  });

  test('a goal paid from the wallet reaches the bank’s forecast', () {
    final d = ledger(goal(nov15), paidFrom: wallet);
    // The wallet is empty: all of it is taken out of the bank that day.
    expect(
      projectFunding(
        d,
        accountId: checking,
        today: today,
        until: DateTime(2027, 2, 17),
      ),
      [(date: nov15, amount: -200000000)],
    );
    final f = forecastOf(
      d,
      d.accounts[checking]!,
      today: today,
      span: ForecastSpan.days90,
    );
    expect(f.low, 300000000);
  });

  test('put aside and a purchase typed ahead, with the switch on', () {
    // ₮500,000 held and ₮400,000 typed for 11.20: ₮100,000 goes today, the
    // row on its date, and the rest of the ₮2,000,000 on the goal's.
    final d = ledger(
      goal(nov15),
      amounts: [put(oct, 50000000)],
      rows: [
        move(DateTime(2026, 11, 20), checking, trip, 40000000, scheduled: true),
      ],
    );
    expect(goals(d, funds: true), [(nov15, -150000000)]);
    expect(projectFunds(d, accountId: checking, today: today), [
      (date: today, amount: -10000000),
    ]);
  });

  test('money put aside counted as spent today is not counted twice', () {
    final d = ledger(goal(nov15), amounts: [put(oct, 50000000)]);
    expect(goals(d, funds: true), [(nov15, -150000000)]);
  });

  test('a category that is not a savings goal has none', () {
    expect(goals(ledger(goal(nov15), isGoal: false)), isEmpty);
  });

  test('a payment an older version scheduled for it is not counted too', () {
    final d = ledger(
      goal(nov15),
      rows: [
        move(nov15, checking, trip, 200000000, scheduled: true, plan: trip),
      ],
    );
    final f = forecastOf(d, d.accounts[checking]!, today: today);
    expect(
      [for (final s in f.steps) (s.date, s.balance)],
      [(nov15, 300000000)],
    );
    expect(f.goalsTotal, 200000000);
    expect(f.billCount, 0);
    expect(f.low, 300000000);
  });

  group('the ledger schedules no payment for a savings goal', () {
    late AppDatabase db;
    late int bank, category;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
      category = await db.createCategory('Trip');
      await db.setCategoryPlan(
        category,
        CategoryPlan(
          categoryId: category,
          kind: PlanKind.byDate,
          amount: 200000000,
          start: today,
          due: nov15,
          paidFrom: bank,
        ),
      );
    });

    Future<List<TxnData>> bills() async => (await db.loadLedger()).txns
        .where((x) => x.planCategoryId == category && x.scheduled)
        .toList();

    test('none is made, and one already there goes', () async {
      // As an older version left it: a payment waiting on the date.
      await db.ensurePlanBills(today);
      expect(await bills(), hasLength(1));
      await db.setPreference(ReadyKeys.goal(category), 'yes');
      expect(await db.ensurePlanBills(today), isEmpty);
      expect(await bills(), isEmpty);
      // The forecast expects it all the same.
      final data = await db.loadLedger();
      final f = forecastOf(data, data.accounts[bank]!, today: today);
      expect(f.goalsTotal, 200000000);
    });

    test('Edit turning a category into a goal can be undone', () async {
      await db.ensurePlanBills(today);
      final before = await bills();
      final dropped = await db.dropGoalBills(category);
      expect(dropped, [before.single.id]);
      expect(await bills(), isEmpty);
      await db.bringBackPlanBills(dropped, category);
      expect([for (final b in await bills()) b.id], [before.single.id]);
    });
  });
}
