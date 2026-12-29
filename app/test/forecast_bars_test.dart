import 'package:betterbudget/domain/budget.dart' show BudgetKeys;
import 'package:betterbudget/domain/forecast.dart'
    show ForecastWorst, ForecastSpan, forecastOf;
import 'package:betterbudget/domain/forecast_bars.dart';
import 'package:betterbudget/domain/income_ask.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart' show ReadyKeys;
import 'package:flutter_test/flutter_test.dart';

/// The Projected Balance bars (#405, #830): what is left just before each
/// date money comes in, with everything planned until then taken out.
/// Amounts are in minor units, so whole tugrik end in two zeros.
void main() {
  final today = DateTime(2026, 9, 22);
  const checking = 1, savings = 2, card = 3, wallet = 4;
  const salary = 20, food = 10, rent = 11, opening = 30;
  var nextId = 100;

  AccountInfo acct(int id, String name, AccountType t, {String? group}) =>
      AccountInfo(
        id: id,
        name: name,
        type: t,
        currency: Currency.mnt,
        group: group,
      );

  TxnData move(
    DateTime date,
    int from,
    int to,
    int amount, {
    bool scheduled = false,
    int? plan,
    int? pay,
  }) => TxnData(
    id: nextId++,
    date: date,
    scheduled: scheduled,
    planCategoryId: plan,
    payScheduleId: pay,
    entries: [
      for (final (id, v) in [(from, -amount), (to, amount)])
        EntryData(
          id: nextId++,
          accountId: id,
          amount: v,
          currency: Currency.mnt,
        ),
    ],
  );

  PaySchedule pay(int id, int day, int amount) => PaySchedule(
    id: id,
    categoryId: salary,
    accountId: checking,
    amount: amount,
    rule: PayRule.monthly,
    day1: day,
    weekend: PayWeekend.keep,
  );

  LedgerData ledger({
    int has = 100000000,
    List<TxnData> rows = const [],
    List<PaySchedule> pays = const [],
    int groceries = 0,
    Map<String, String> prefs = const {},
    int? foodFrom = checking,
    int assigned = 0,
    List<CategoryPlan> plans = const [],
  }) => LedgerData(
    prefs: prefs,
    plans: [
      if (groceries > 0)
        CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: groceries,
          start: DateTime(2026, 9),
          spentEach: true,
          paidFrom: foodFrom,
        ),
      ...plans,
    ],
    paySchedules: pays,
    paidFrom: {food: ?foodFrom},
    accounts: [
      acct(checking, 'Checking', AccountType.asset),
      acct(savings, 'Savings', AccountType.asset),
      acct(card, 'Card', AccountType.liability, group: LedgerGroups.credit),
      acct(wallet, 'Wallet', AccountType.asset, group: LedgerGroups.cash),
      acct(salary, 'Salary', AccountType.income),
      acct(food, 'Groceries', AccountType.expense),
      acct(rent, 'Rent', AccountType.expense),
      acct(opening, 'Opening balances', AccountType.equity),
    ],
    txns: [move(DateTime(2026, 7, 1), opening, checking, has), ...rows],
    budgetAmounts: [
      if (assigned > 0)
        BudgetAmount(
          categoryId: food,
          date: DateTime(2026, 9),
          amount: assigned,
        ),
    ],
  );

  ForecastBars bars(LedgerData d, {int account = checking}) =>
      forecastBars(d, d.accounts[account]!, today: today);

  /// Every bar's sum adds up to its height, each starts where the last one
  /// ended, and no money comes in after its first day.
  void adds(ForecastBars b) {
    var from = b.working;
    DateTime? last;
    for (final x in b.stretches) {
      expect(x.opening, from);
      expect(x.opening + x.lines.fold(0, (a, l) => a + l.amount), x.left);
      expect(
        x.lines
            .where((l) => l.kind == BarLineKind.row && l.amount > 0)
            .map((l) => l.date),
        everyElement(x.from),
      );
      if (last != null) {
        expect(x.from, DateTime(last.year, last.month, last.day + 1));
      }
      from = x.left;
      last = x.to;
    }
  }

  test(
    'two incomes on different dates: a dip between them has its own bar',
    () {
      final b = bars(
        ledger(
          has: 50000000,
          pays: [pay(1, 1, 200000000), pay(2, 15, 100000000)],
          rows: [
            move(
              DateTime(2026, 10, 1),
              salary,
              checking,
              200000000,
              scheduled: true,
              pay: 1,
            ),
            move(
              DateTime(2026, 10, 15),
              salary,
              checking,
              100000000,
              scheduled: true,
              pay: 2,
            ),
            move(
              DateTime(2026, 10, 12),
              checking,
              rent,
              260000000,
              scheduled: true,
            ),
          ],
        ),
      );
      adds(b);
      expect(b.stretches.map((x) => (x.to, x.left)).take(3), [
        (DateTime(2026, 9, 30), 50000000),
        (DateTime(2026, 10, 14), -10000000),
        (DateTime(2026, 10, 31), 90000000),
      ]);
      expect(b.runsOut, (date: DateTime(2026, 10, 12), low: -10000000));
    },
  );

  test('all of a month\'s amount is out by its first payday, not shared with '
      'the second', () {
    final b = bars(
      ledger(
        groceries: 31000000,
        pays: [pay(1, 1, 50000000), pay(2, 16, 50000000)],
        rows: [
          move(
            DateTime(2026, 10, 1),
            salary,
            checking,
            50000000,
            scheduled: true,
            pay: 1,
          ),
          move(
            DateTime(2026, 10, 16),
            salary,
            checking,
            50000000,
            scheduled: true,
            pay: 2,
          ),
        ],
      ),
    );
    adds(b);
    final spent = [
      for (final x in b.stretches.take(3))
        for (final l in x.lines)
          if (l.row == null) l.amount,
    ];
    // Nothing assigned in September. October's plan is funded on payday.
    expect(spent, [-31000000]);
    expect(
      b.stretches[1].lines.where((l) => l.row == null).single.date,
      DateTime(2026, 10),
    );
    expect(b.stretches[1].lines.last.of, [food]);
  });

  group('groceries at their worst (owner, 2026-12-25)', () {
    // Paid on [days] of each month, October's groceries seen from
    // its 1st; ₮930,000, so a day is ₮30,000.
    ForecastBars of(
      List<int> days, {
      DateTime? on,
      int assigned = 0,
      int spent = 0,
      int rolled = 0,
      List<TxnData> more = const [],
      Map<String, String> prefs = const {},
    }) {
      final now = on ?? DateTime(2026, 10);
      final pays = [
        for (final (i, d) in days.indexed)
          pay(i + 1, d, 200000000 ~/ days.length),
      ];
      final d = LedgerData(
        prefs: prefs,
        plans: [
          CategoryPlan(
            categoryId: food,
            kind: PlanKind.each,
            amount: 93000000,
            start: DateTime(2026, 10),
            spentEach: true,
          ),
        ],
        paySchedules: pays,
        paidFrom: {food: checking},
        accounts: [
          acct(checking, 'Checking', AccountType.asset),
          acct(salary, 'Salary', AccountType.income),
          acct(food, 'Groceries', AccountType.expense),
          acct(rent, 'Rent', AccountType.expense),
          acct(opening, 'Opening balances', AccountType.equity),
        ],
        txns: [
          move(DateTime(2026, 7), opening, checking, 100000100),
          move(DateTime(2026, 9, 5), checking, food, 100),
          if (spent > 0) move(now, checking, food, spent),
          for (final p in pays)
            move(
              p.nextAfter(now),
              salary,
              checking,
              p.amount,
              scheduled: true,
              pay: p.id,
            ),
          ...more,
        ],
        budgetAmounts: [
          // The budget began in September, or spending wouldn't count.
          BudgetAmount(
            categoryId: food,
            date: DateTime(2026, 9),
            amount: 100 + rolled,
          ),
          if (assigned > 0)
            BudgetAmount(
              categoryId: food,
              date: DateTime(2026, 10),
              amount: assigned,
            ),
        ],
      );
      final b = forecastBars(d, d.accounts[checking]!, today: now);
      adds(b);
      return b;
    }

    int first(ForecastBars b) => b.stretches.first.left;

    test('before payday only available money goes, even below plan (#930)', () {
      expect(first(of([5])), 100000000);
      expect(of([5]).runsOut, isNull);
      expect(first(of([5], assigned: 40000000)), 60000000);
      expect(first(of([5], assigned: 5000000)), 95000000);
      // By the next payday, the whole month and November's four days.
      expect(of([5]).stretches[1].left, 194600000);
    });

    test(
      'October walkthrough reaches zero after rent, even after shopping (#930)',
      () {
        for (final shop in [0, 12000000]) {
          final b = of(
            [23],
            on: DateTime(2026, 10, 7),
            assigned: 40000000,
            spent: shop,
            more: [
              move(DateTime(2026, 10, 7), opening, checking, 20000000),
              move(
                DateTime(2026, 10, 15),
                checking,
                rent,
                80000000,
                scheduled: true,
              ),
            ],
          );
          expect(b.stretches.first.to, DateTime(2026, 10, 22));
          expect(b.stretches.first.left, 0);
          expect(b.runsOut, (date: DateTime(2026, 10, 22), low: 0));
          expect(
            b.stretches.first.lines
                .singleWhere((l) => l.kind == BarLineKind.spending)
                .amount,
            shop - 40000000,
          );
        }
        expect(
          first(of([23], on: DateTime(2026, 10, 31), assigned: 5000000)),
          95000000,
        );
      },
    );

    test(
      'only scheduled purchases before payday use available money (#930)',
      () {
        for (final day in [12, 23, 26]) {
          final b = of(
            [23],
            on: DateTime(2026, 10, 7),
            assigned: 40000000,
            more: [
              move(
                DateTime(2026, 10, day),
                checking,
                food,
                10000000,
                scheduled: true,
              ),
            ],
          );
          expect(first(b), 60000000, reason: 'day $day');
        }
        final refund = of(
          [23],
          on: DateTime(2026, 10, 7),
          assigned: 40000000,
          more: [
            move(
              DateTime(2026, 10, 14),
              food,
              checking,
              10000000,
              scheduled: true,
            ),
          ],
        );
        expect(first(refund), 60000000);
      },
    );

    test('what rolled over is spent too, on top of what is assigned', () {
      final b = of([5], assigned: 20000000, rolled: 5000000);
      expect(first(b), 75000000);
      // And the rest of the plan once paid.
      expect(b.stretches[1].left, 189600000);
    });

    test('a shop uses the assignment once, including when overspent', () {
      expect(first(of([5], assigned: 40000000, spent: 10000000)), 60000000);
      expect(first(of([5], spent: 10000000)), 90000000);
      expect(first(of([5], spent: 40000000)), 60000000);
    });

    test('paid twice a month: all of it is out before the second', () {
      final b = of([10, 25]);
      expect(first(b), 100000000);
      expect(b.stretches[1].left, 107000000);
    });

    test('past pay does not fund an unassigned plan before the next pay', () {
      final b = of([10, 25], on: DateTime(2026, 10, 12), spent: 20000000);
      expect(first(b), 80000000);
      // Money of any kind that comes in cuts a bar: none of it is in the
      // bar before.
      final row = move(
        DateTime(2026, 10, 20),
        salary,
        checking,
        1000000,
        scheduled: true,
      );
      final gift = of(
        [10],
        on: DateTime(2026, 10, 12),
        more: [row],
        prefs: {incomeExtraKey(row.id): incomeNoPay},
      );
      expect(first(gift), 100000000);
    });
  });

  test('the old switch for spending it all at once changes nothing', () {
    LedgerData d(Map<String, String> prefs) => ledger(
      groceries: 31000000,
      pays: [pay(1, 16, 50000000)],
      prefs: prefs,
      rows: [
        move(
          DateTime(2026, 10, 16),
          salary,
          checking,
          50000000,
          scheduled: true,
          pay: 1,
        ),
      ],
    );
    expect(
      bars(d({ForecastWorst.atOnceKey: 'yes'})).stretches.map((x) => x.left),
      bars(d(const {})).stretches.map((x) => x.left),
    );
  });

  test('pay due today is distinguished from late pay and transfers (#930)', () {
    final b = bars(
      ledger(
        has: 10000000,
        pays: [pay(1, 22, 200000000)],
        rows: [
          move(today, salary, checking, 200000000, scheduled: true, pay: 1),
          move(
            DateTime(2026, 9, 21),
            salary,
            checking,
            10000000,
            scheduled: true,
          ),
          move(today, savings, checking, 9000000, scheduled: true),
          move(
            DateTime(2026, 9, 23),
            checking,
            rent,
            30000000,
            scheduled: true,
          ),
        ],
      ),
    );
    expect(b.payDueToday, 200000000);
    expect(b.stretches.first.left, -20000000);
    adds(b);
  });

  test('late pay is in no bar; a late bill is due today', () {
    final b = bars(
      ledger(
        has: 10000000,
        pays: [pay(1, 20, 200000000)],
        rows: [
          move(
            DateTime(2026, 9, 20),
            salary,
            checking,
            200000000,
            scheduled: true,
            pay: 1,
          ),
          move(
            DateTime(2026, 9, 18),
            checking,
            rent,
            30000000,
            scheduled: true,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.late.single.amount, 200000000);
    expect(b.payDueToday, 0);
    expect(b.stretches.first.left, -20000000);
    expect(b.stretches.first.shortOn, today);
    expect(b.stretches.first.to, DateTime(2026, 10, 19));
  });

  test('a bill due on a payday counts after the pay', () {
    final b = bars(
      ledger(
        has: 10000000,
        pays: [pay(1, 1, 200000000)],
        rows: [
          move(
            DateTime(2026, 10, 1),
            salary,
            checking,
            200000000,
            scheduled: true,
            pay: 1,
          ),
          move(
            DateTime(2026, 10, 1),
            checking,
            rent,
            150000000,
            scheduled: true,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.stretches[0].left, 10000000);
    expect(b.stretches[1].left, 60000000);
    expect(b.stretches[1].lines.map((l) => l.amount), [200000000, -150000000]);
  });

  test('money moved in starts a bar too, and the title says so', () {
    final b = bars(
      ledger(
        rows: [
          move(
            DateTime(2026, 10, 5),
            savings,
            checking,
            5000000,
            scheduled: true,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.stretches.first.to, DateTime(2026, 10, 4));
    // After it nothing is expected: a bar a month.
    expect(b.stretches[1].to, DateTime(2026, 10, 31));
    expect(b.stretches[2].to, DateTime(2026, 11, 30));
  });

  test('nothing coming in: a bar a month', () {
    final b = bars(ledger());
    adds(b);
    expect(b.stretches.first.to, DateTime(2026, 9, 30));
    expect(b.stretches[1].to, DateTime(2026, 10, 31));
    expect(b.view(const BarsAhead.months(1)), hasLength(2));
  });

  test('reaching exactly nothing is running out; below zero already is '
      'said by the balance', () {
    final out = move(
      DateTime(2026, 9, 25),
      checking,
      rent,
      100000000,
      scheduled: true,
    );
    expect(bars(ledger(rows: [out])).runsOut, (
      date: DateTime(2026, 9, 25),
      low: 0,
    ));
    final under = bars(ledger(has: -500000));
    expect(under.stretches.first.shortOn, today);
    expect(under.runsOut, isNull);
  });

  test('a shortfall months away is said in every view', () {
    final b = bars(
      ledger(
        rows: [
          move(
            DateTime(2027, 4, 20),
            checking,
            rent,
            200000000,
            scheduled: true,
          ),
        ],
      ),
    );
    expect(b.runsOut, (date: DateTime(2027, 4, 20), low: -100000000));
    expect(b.view(BarsAhead.usual).every((x) => x.shortOn == null), isTrue);
  });

  LedgerData weekly(int weeks) => ledger(
    pays: [
      PaySchedule(
        id: 1,
        categoryId: salary,
        accountId: checking,
        amount: 10000000,
        rule: PayRule.everyWeeks,
        weeks: weeks,
        anchor: DateTime(2026, 9, 25),
        weekend: PayWeekend.keep,
      ),
    ],
    rows: [
      move(
        DateTime(2026, 9, 25),
        salary,
        checking,
        10000000,
        scheduled: true,
        pay: 1,
      ),
    ],
  );

  test('a bar for each payday through the day picked, the last one whole', () {
    final b = bars(weekly(2));
    adds(b);
    expect(b.view(const BarsAhead.months(1)).map((x) => x.to), [
      DateTime(2026, 9, 24),
      DateTime(2026, 10, 8),
      DateTime(2026, 10, 22),
    ]);
    expect(b.view(BarsAhead.usual), hasLength(8));
    expect(
      b.view(BarsAhead.until(DateTime(2026, 10, 1))).last.to,
      DateTime(2026, 10, 8),
    );
    // Past three months, a bar for each month at its lowest point: the day
    // before a payday, not the month's end.
    final months = b.view(const BarsAhead.months(6));
    expect(months.map((x) => x.month!.month), [9, 10, 11, 12, 1, 2, 3]);
    expect(months.first.to, DateTime(2026, 9, 24));
    expect(months[1].to, DateTime(2026, 10, 8));
    // Fourteen weekly bars still read, and no more.
    expect(bars(weekly(1)).view(BarsAhead.usual), hasLength(14));
  });

  test('a month\'s bar adds up like any other', () {
    final b = bars(weekly(1));
    var from = b.working;
    for (final x in b.view(const BarsAhead.months(12))) {
      expect(x.opening, from);
      expect(x.opening + x.lines.fold(0, (a, l) => a + l.amount), x.left);
      from = x.left;
    }
  });

  test('the choice as it is stored; a day gone by is three months', () {
    for (final a in [
      const BarsAhead.months(12),
      BarsAhead.until(DateTime(2027, 10, 15)),
    ]) {
      final back = BarsAhead.parse(a.stored, today);
      expect((back.months, back.until), (a.months, a.until));
    }
    for (final bad in [null, '2', 'x', '2026-09-01']) {
      expect(BarsAhead.parse(bad, today).months, 3);
    }
  });

  /// A bill every month on the 28th, its next one scheduled in [from].
  (CategoryPlan, TxnData) bill(int from, int amount) => (
    CategoryPlan(
      categoryId: rent,
      kind: PlanKind.byDate,
      amount: amount,
      start: DateTime(2026, 9),
      due: DateTime(2026, 9, 28),
      everyMonths: 1,
      paidFrom: from,
    ),
    move(
      DateTime(2026, 9, 28),
      from,
      rent,
      amount,
      scheduled: true,
      plan: rent,
    ),
  );

  for (final (name, from) in [('card', card), ('wallet', wallet)]) {
    test('a bill paid from the $name comes out of the bank every month, with '
        'nothing else paid from it', () {
      final (plan, row) = bill(from, 60000000);
      final b = bars(ledger(plans: [plan], rows: [row]));
      adds(b);
      expect(b.stretches.take(2).map((x) => x.left), [40000000, -20000000]);
      expect(b.stretches.first.lines.single.of, [from]);
      expect(b.runsOut, (date: DateTime(2026, 10, 28), low: -20000000));
    });
  }

  test('groceries paid from the card or the wallet: the same bars as from '
      'the bank', () {
    final fromBank = bars(ledger(groceries: 31000000));
    for (final from in [card, wallet]) {
      final b = bars(ledger(groceries: 31000000, foodFrom: from));
      adds(b);
      expect(
        b.stretches.map((x) => x.left),
        fromBank.stretches.map((x) => x.left),
      );
    }
    // And with no Paid from at all.
    final none = bars(ledger(groceries: 31000000, foodFrom: null));
    expect(
      none.stretches.map((x) => x.left),
      fromBank.stretches.map((x) => x.left),
    );
  });

  test('before budgeting use the plan, then spend the available amount', () {
    int left({int plan = 50000000, int assigned = 0, int spent = 0}) => bars(
      ledger(
        groceries: plan,
        assigned: assigned,
        rows: [
          if (spent > 0) move(DateTime(2026, 9, 10), checking, food, spent),
        ],
      ),
    ).stretches.first.left;
    expect(left(), 50000000);
    // A partial assignment counts in full, without the unfunded target.
    expect(left(assigned: 10000000), 90000000);
    expect(left(assigned: 80000000), 20000000);
    // The money spent is out of the bank already.
    expect(left(assigned: 80000000, spent: 30000000), 20000000);
  });

  test('money held before its plan begins is spent this month', () {
    final b = bars(
      ledger(
        assigned: 30000000,
        plans: [
          CategoryPlan(
            categoryId: food,
            kind: PlanKind.each,
            amount: 50000000,
            start: DateTime(2026, 10),
            spentEach: true,
            paidFrom: checking,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.stretches.first.left, 70000000);
    // From October on, its plan.
    expect(b.stretches[1].left, 20000000);
  });

  test('money assigned to a category with no plan is spent this month', () {
    final b = bars(ledger(assigned: 50000000));
    adds(b);
    expect(b.stretches.take(2).map((x) => x.left), [50000000, 50000000]);
  });

  test('money due to be moved in by today is not here until it is', () {
    final b = bars(
      ledger(
        has: 10000000,
        rows: [
          move(
            DateTime(2026, 9, 10),
            savings,
            checking,
            50000000,
            scheduled: true,
          ),
          move(
            DateTime(2026, 9, 25),
            checking,
            rent,
            30000000,
            scheduled: true,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.late.single.amount, 50000000);
    expect(b.stretches.first.left, -20000000);
  });

  test('a small income months away makes no false alarm: a bar a month until '
      'then', () {
    final b = bars(
      ledger(
        has: 45000000,
        groceries: 10000000,
        rows: [
          move(
            DateTime(2027, 2, 20),
            salary,
            checking,
            5000000,
            scheduled: true,
          ),
        ],
      ),
    );
    adds(b);
    expect(b.stretches.first.to, DateTime(2026, 9, 30));
    expect(b.stretches.first.left, 35000000);
    // Day by day: ₮50,000 is left for January, half of what it needs.
    expect(b.runsOut!.date.month, 1);
  });

  test('a bill on payday that only the pay can cover is named', () {
    LedgerData d(int has) => ledger(
      has: has,
      pays: [pay(1, 1, 200000000)],
      rows: [
        move(
          DateTime(2026, 10, 1),
          salary,
          checking,
          200000000,
          scheduled: true,
          pay: 1,
        ),
        move(DateTime(2026, 10, 1), checking, rent, 150000000, scheduled: true),
      ],
    );
    expect(bars(d(10000000)).needsPay!.date, DateTime(2026, 10, 1));
    expect(bars(d(160000000)).needsPay, isNull);
  });

  /// The amount of the [kind] line in the first bar; 0 with none.
  int line(ForecastBars b, BarLineKind kind) => b.stretches.first.lines
      .where((l) => l.kind == kind)
      .fold(0, (a, l) => a + l.amount);

  test('what a card owes is taken out, less what is scheduled to pay it', () {
    final owes = move(DateTime(2026, 9, 1), card, food, 64000000);
    TxnData pays(int amount) =>
        move(DateTime(2026, 9, 28), checking, card, amount, scheduled: true);
    (int, int) of(List<TxnData> rows) {
      final b = bars(ledger(rows: rows));
      adds(b);
      return (line(b, BarLineKind.owed), b.stretches.first.left);
    }

    expect(of([]), (0, 100000000));
    expect(of([owes]), (-64000000, 36000000));
    // However it is paid, the bank is out what was owed.
    expect(of([owes, pays(64000000)]), (0, 36000000));
    expect(of([owes, pays(4000000)]), (-60000000, 36000000));
    // Only the account that pays the card.
    final other = bars(ledger(rows: [owes]), account: savings);
    expect(other.stretches.first.lines, isEmpty);
  });

  test('a small payment to a card doesn\'t hide what goes on it', () {
    final pays = move(
      DateTime(2026, 9, 28),
      checking,
      card,
      1000000,
      scheduled: true,
    );
    int left(List<TxnData> rows) =>
        bars(ledger(groceries: 31000000, foodFrom: card, rows: rows))
            .stretches[1]
            .left;
    // Two months of groceries, paid by the card, however it is paid.
    expect(left([]), 38000000);
    // The payment is September's groceries, not more on top of them.
    expect(left([pays]), 38000000);
    // A payment later than the spending covers it, on its own date.
    final whole = move(
      DateTime(2026, 10, 31),
      checking,
      card,
      62000000,
      scheduled: true,
    );
    final b = bars(ledger(groceries: 31000000, foodFrom: card, rows: [whole]));
    expect(b.stretches.first.left, 100000000);
    // And the last day's, charged after it.
    expect(b.stretches[1].left, 37000000);
  });

  group('money put aside for later', () {
    const repairs = 11;
    LedgerData d({int has = 100000000, List<TxnData> rows = const []}) =>
        LedgerData(
          plans: [
            CategoryPlan(
              categoryId: repairs,
              kind: PlanKind.each,
              amount: 40000000,
              start: DateTime(2026, 9),
              spentEach: false,
            ),
          ],
          paidFrom: {repairs: checking},
          accounts: [
            acct(checking, 'Checking', AccountType.asset),
            acct(repairs, 'Car repairs', AccountType.expense),
            acct(opening, 'Opening balances', AccountType.equity),
          ],
          txns: [move(DateTime(2026, 7), opening, checking, has), ...rows],
          budgetAmounts: [
            BudgetAmount(
              categoryId: repairs,
              date: DateTime(2026, 9),
              amount: 40000000,
            ),
          ],
        );

    test('is out of every bar, and out of the first one\'s sum', () {
      final b = bars(d());
      adds(b);
      expect(b.stretches.map((x) => x.left).toSet(), {60000000});
      final l = b.stretches.first.lines.single;
      expect((l.kind, l.amount), (BarLineKind.putAside, -40000000));
      expect(l.of, [repairs]);
    });

    test('pays for its own bill: nothing more comes off', () {
      final bill = move(
        DateTime(2026, 10, 5),
        checking,
        repairs,
        50000000,
        scheduled: true,
      );
      final b = bars(d(rows: [bill]));
      adds(b);
      expect(b.stretches.take(2).map((x) => x.left), [60000000, 50000000]);
      expect(b.stretches[1].lines.map((l) => (l.kind, l.amount)), [
        (BarLineKind.row, -50000000),
        (BarLineKind.fromPutAside, 40000000),
      ]);
    });

    test('is never more than the account has', () {
      final b = bars(d(has: 30000000));
      adds(b);
      expect(b.stretches.first.left, 0);
      // Nothing goes out, so it doesn't run out.
      expect(b.runsOut, isNull);
    });
  });

  group('what the plan puts aside later (code review, #405)', () {
    const fund = 12, loanOf = 13;
    CategoryPlan saves(int amount, {int? upTo}) => CategoryPlan(
      categoryId: fund,
      kind: PlanKind.each,
      amount: amount,
      start: DateTime(2026, 9),
      spentEach: false,
      upTo: upTo,
    );
    LedgerData d({
      int has = 100000000,
      int? from = checking,
      int inFund = 40000000,
      int inLoan = 0,
      List<CategoryPlan>? plans,
      List<TxnData> rows = const [],
      List<PaySchedule> pays = const [],
    }) => LedgerData(
      prefs: {
        BudgetKeys.fund(fund): 'yes',
        '${BudgetKeys.loanPrefix}$card': '$loanOf',
        BudgetKeys.fund(loanOf): 'yes',
      },
      plans: plans ?? const [],
      paySchedules: pays,
      paidFrom: {fund: ?from, loanOf: checking},
      accounts: [
        acct(checking, 'Checking', AccountType.asset),
        acct(card, 'Card', AccountType.liability, group: LedgerGroups.credit),
        acct(salary, 'Salary', AccountType.income),
        acct(rent, 'Rent', AccountType.expense),
        acct(fund, 'Car', AccountType.expense),
        acct(loanOf, 'Card payment', AccountType.expense),
        acct(opening, 'Opening balances', AccountType.equity),
      ],
      txns: [move(DateTime(2026, 7), opening, checking, has), ...rows],
      budgetAmounts: [
        for (final (id, v) in [(fund, inFund), (loanOf, inLoan)])
          if (v > 0)
            BudgetAmount(categoryId: id, date: DateTime(2026, 9), amount: v),
      ],
    );
    TxnData paid(DateTime on, {int amount = 200000000}) =>
        move(on, salary, checking, amount, scheduled: true, pay: 1);
    final monthly = [pay(1, 15, 200000000)];

    test('each payday puts aside what the plan asks', () {
      final b = bars(
        d(
          plans: [saves(40000000)],
          pays: monthly,
          rows: [paid(DateTime(2026, 10, 15))],
        ),
      );
      adds(b);
      expect(b.stretches.take(4).map((x) => x.left), [
        60000000,
        220000000,
        380000000,
        540000000,
      ]);
    });

    test('up to the most it holds', () {
      final b = bars(
        d(
          plans: [saves(40000000, upTo: 60000000)],
          pays: monthly,
          rows: [paid(DateTime(2026, 10, 15))],
        ),
      );
      adds(b);
      expect(b.stretches.take(3).map((x) => x.left), [
        60000000,
        240000000,
        440000000,
      ]);
    });

    test('a yearly bill is saved for before it is due, and paid from that', () {
      final b = bars(
        d(
          inFund: 0,
          plans: [
            CategoryPlan(
              categoryId: fund,
              kind: PlanKind.byDate,
              amount: 60000000,
              start: DateTime(2026, 9),
              due: DateTime(2026, 12, 20),
              everyMonths: 12,
            ),
          ],
          pays: monthly,
          rows: [
            paid(DateTime(2026, 10, 15)),
            move(
              DateTime(2026, 12, 20),
              checking,
              fund,
              60000000,
              scheduled: true,
              plan: fund,
            ),
          ],
        ),
      );
      adds(b);
      // Before it is due, less than the account has; once it is paid, the
      // whole of it is out once.
      expect(b.stretches[1].left, lessThan(300000000));
      expect(b.stretches[2].left, lessThan(500000000));
      expect(b.stretches[3].left, 700000000 - 60000000);
    });

    test('another bill doesn\'t free it; the card\'s payment does', () {
      final b = bars(
        d(
          from: card,
          pays: monthly,
          rows: [
            paid(DateTime(2026, 10, 15)),
            move(DateTime(2026, 10, 5), card, fund, 40000000, scheduled: true),
            move(
              DateTime(2026, 10, 10),
              checking,
              rent,
              30000000,
              scheduled: true,
            ),
            move(
              DateTime(2026, 10, 25),
              checking,
              card,
              40000000,
              scheduled: true,
            ),
          ],
        ),
      );
      adds(b);
      expect(b.stretches.first.left, 30000000);
      expect(b.stretches[1].left, 230000000);
      for (final l in b.stretches.expand((x) => x.lines)) {
        expect(l.kind == BarLineKind.row || l.of.isNotEmpty, isTrue);
      }
    });

    test('with no Paid from it is out all the same', () {
      expect(bars(d(from: null)).stretches.first.left, 60000000);
    });

    test('a card\'s payment is taken out once', () {
      final owes = move(DateTime(2026, 9, 1), card, rent, 20000000);
      LedgerData with_(List<TxnData> rows) =>
          d(has: 35000000, inFund: 0, inLoan: 20000000, rows: [owes, ...rows]);
      final open = bars(with_([]));
      adds(open);
      expect(open.stretches.first.left, 15000000);
      expect(open.runsOut, isNull);
      final due = bars(
        with_([
          move(
            DateTime(2026, 9, 28),
            checking,
            card,
            20000000,
            scheduled: true,
            plan: loanOf,
          ),
        ]),
      );
      adds(due);
      expect(due.stretches.first.left, 15000000);
      expect(due.runsOut, isNull);
    });

    test('every tugrik given a job isn\'t running out', () {
      final b = bars(
        d(
          has: 60000000,
          rows: [
            move(
              DateTime(2026, 9, 25),
              checking,
              rent,
              20000000,
              scheduled: true,
            ),
          ],
        ),
      );
      adds(b);
      expect(b.stretches.first.left, 0);
      expect(b.runsOut, isNull);
    });
  });

  group('money the bars couldn\'t tell is spoken for (#860)', () {
    const net = 14, loan = 5, payment = 15, fund = 16;
    LedgerData d({
      int inChecking = 100000000,
      int inSavings = 0,
      Map<String, String> prefs = const {},
      Map<int, int> from = const {},
      Map<int, int> assigned = const {},
      List<CategoryPlan> plans = const [],
      List<TxnData> rows = const [],
      List<PaySchedule> pays = const [],
    }) => LedgerData(
      prefs: {BudgetKeys.fund(fund): 'yes', ...prefs},
      plans: plans,
      paySchedules: pays,
      paidFrom: from,
      accounts: [
        acct(checking, 'Checking', AccountType.asset),
        acct(savings, 'Savings', AccountType.asset),
        acct(card, 'Card', AccountType.liability, group: LedgerGroups.credit),
        acct(
          loan,
          'Car loan',
          AccountType.liability,
          // Where the app puts every debt, a card or a loan.
          group: LedgerGroups.credit,
        ),
        acct(salary, 'Salary', AccountType.income),
        acct(food, 'Groceries', AccountType.expense),
        acct(rent, 'Rent', AccountType.expense),
        const AccountInfo(
          id: net,
          name: 'Safety net',
          type: AccountType.expense,
          currency: Currency.mnt,
          role: AccountRole.emergencyFund,
        ),
        acct(payment, 'Car payment', AccountType.expense),
        acct(fund, 'Car repairs', AccountType.expense),
        acct(opening, 'Opening balances', AccountType.equity),
      ],
      txns: [
        move(DateTime(2026, 5), opening, checking, inChecking),
        if (inSavings > 0) move(DateTime(2026, 5), opening, savings, inSavings),
        ...rows,
      ],
      budgetAmounts: [
        for (final e in assigned.entries)
          BudgetAmount(
            categoryId: e.key,
            date: DateTime(2026, 9),
            amount: e.value,
          ),
      ],
    );
    CategoryPlan monthly(int id, int amount, {bool spent = true}) =>
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.each,
          amount: amount,
          start: DateTime(2026, 9),
          spentEach: spent,
        );
    TxnData owes(int amount) => move(DateTime(2026, 5), loan, opening, amount);
    List<int> lefts(ForecastBars b, [int n = 3]) {
      adds(b);
      return [for (final x in b.stretches.take(n)) x.left];
    }

    group('a Safety net with no Paid from', () {
      test('is out of the account with room for it', () {
        final here = d(inSavings: 10000000, assigned: {net: 60000000});
        expect(lefts(bars(here)), [40000000, 40000000, 40000000]);
        expect(line(bars(here), BarLineKind.putAside), -60000000);
        expect(lefts(bars(here, account: savings), 1), [10000000]);
        // In Savings when that holds the most: no false alarm in Checking.
        final there = d(inSavings: 300000000, assigned: {net: 60000000});
        expect(lefts(bars(there), 1), [100000000]);
        expect(lefts(bars(there, account: savings), 1), [240000000]);
      });

      test('is out of both when neither has room for all of it', () {
        final x = d(inSavings: 50000000, assigned: {net: 120000000});
        expect(lefts(bars(x), 1), [0]);
        expect(lefts(bars(x, account: savings), 1), [30000000]);
        expect(bars(x).runsOut, isNull);
      });

      test('stays where money put aside by name leaves room', () {
        final x = d(
          inSavings: 100000000,
          from: {fund: savings},
          assigned: {net: 50000000, fund: 70000000},
        );
        expect(lefts(bars(x), 1), [50000000]);
        expect(lefts(bars(x, account: savings), 1), [30000000]);
      });
    });

    group('planned card payments stop at payoff (#925)', () {
      LedgerData example(
        List<TxnData> rows, {
        int debt = card,
        int balance = 100000000,
        List<CategoryPlan> extra = const [],
      }) => d(
        inChecking: balance,
        prefs: {'${BudgetKeys.loanPrefix}$debt': '$payment'},
        from: {payment: checking, if (debt == card) food: card},
        plans: [
          ...extra,
          CategoryPlan(
            categoryId: payment,
            kind: PlanKind.byDate,
            amount: 30000000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 9, 28),
            everyMonths: 1,
          ),
        ],
        rows: [
          ...rows,
          move(
            DateTime(2026, 9, 28),
            checking,
            debt,
            30000000,
            scheduled: true,
            plan: payment,
          ),
        ],
      );

      int end(LedgerData data, int account) => forecastOf(
        data,
        data.accounts[account]!,
        today: today,
        span: ForecastSpan.days90,
      ).endBalance;

      test('two payments clear the remaining debt and the bars stay level', () {
        final data = example([
          move(DateTime(2026, 5), card, opening, 90000000),
          move(DateTime(2026, 9, 2), card, food, 44500000),
          move(DateTime(2026, 9, 3), checking, card, 30000000),
          move(DateTime(2026, 9, 4), checking, card, 44500000),
        ], balance: 194500000);
        final b = bars(data);
        expect(lefts(b), [90000000, 60000000, 60000000]);
        expect(b.stretches.skip(1).map((x) => x.left), everyElement(60000000));
        expect(b.runsOut, isNull);
        expect(end(data, card), 0);
      });

      test(
        'a manual payment from another bank takes priority on the same day',
        () {
          final data = example([
            move(DateTime(2026, 5), opening, savings, 20000000),
            move(DateTime(2026, 5), card, opening, 25000000),
            move(
              DateTime(2026, 9, 28),
              savings,
              card,
              10000000,
              scheduled: true,
            ),
          ]);
          expect(lefts(bars(data)), [85000000, 85000000, 85000000]);
          expect(lefts(bars(data, account: savings)), [
            10000000,
            10000000,
            10000000,
          ]);
          expect(end(data, card), 0);
        },
      );

      test('a merchant refund reduces the payment on both sides', () {
        final data = example([
          move(DateTime(2026, 5), card, opening, 10000000),
          move(DateTime(2026, 9, 24), food, card, 4000000, scheduled: true),
        ]);
        expect(lefts(bars(data)), [94000000, 94000000, 94000000]);
        expect(end(data, checking), 94000000);
        expect(end(data, card), 0);
      });

      test('only the part of a split that goes to the card pays it', () {
        final data = example([
          move(DateTime(2026, 5), card, opening, 10000000),
          TxnData(
            id: nextId++,
            date: DateTime(2026, 9, 24),
            scheduled: true,
            entries: [
              for (final (id, amount) in [
                (checking, -8000000),
                (card, 3000000),
                (rent, 5000000),
              ])
                EntryData(
                  id: nextId++,
                  accountId: id,
                  amount: amount,
                  currency: Currency.mnt,
                ),
            ],
          ),
        ]);
        expect(lefts(bars(data)), [85000000, 85000000, 85000000]);
        expect(end(data, card), 0);
      });

      test('a recurring subscription brings payments back in fixed spans', () {
        final data = example(
          [
            move(
              DateTime(2026, 9, 24),
              card,
              food,
              4000000,
              scheduled: true,
              plan: food,
            ),
          ],
          extra: [
            CategoryPlan(
              categoryId: food,
              kind: PlanKind.byDate,
              amount: 4000000,
              start: DateTime(2026, 9),
              due: DateTime(2026, 9, 24),
              everyMonths: 1,
            ),
          ],
        );
        expect(lefts(bars(data)), [96000000, 92000000, 88000000]);
        expect(end(data, checking), 88000000);
        expect(end(data, card), 0);
      });

      test('the last payment can be smaller, without editing the schedule', () {
        final data = example([
          move(DateTime(2026, 5), card, opening, 44500000),
        ]);
        expect(lefts(bars(data)), [70000000, 55500000, 55500000]);
        expect(end(data, card), 0);
        expect(data.registerFor(checking).scheduled.single.amount, -30000000);
      });

      test('a paid card needs nothing until it is used again', () {
        final data = example([
          move(DateTime(2026, 9, 1), card, food, 44500000),
          move(DateTime(2026, 9, 2), checking, card, 44500000),
          move(DateTime(2026, 10, 5), card, food, 12000000, scheduled: true),
        ]);
        expect(lefts(bars(data)), [55500000, 43500000, 43500000]);
      });

      test('a hand-entered transfer still goes through', () {
        final data = example([
          move(
            DateTime(2026, 9, 25),
            checking,
            card,
            10000000,
            scheduled: true,
          ),
        ]);
        expect(lefts(bars(data)), [90000000, 90000000, 90000000]);
      });

      test('a loan still pays even if its balance is missing', () {
        expect(lefts(bars(example([], debt: loan))), [
          70000000,
          40000000,
          10000000,
        ]);
      });
    });

    group('a debt added as "Credit card or loan" (#905)', () {
      final plan = CategoryPlan(
        categoryId: payment,
        kind: PlanKind.byDate,
        amount: 10000000,
        start: DateTime(2026, 9),
        due: DateTime(2026, 9, 25),
        everyMonths: 1,
      );
      TxnData monthlyPayment() => move(
        DateTime(2026, 9, 25),
        checking,
        loan,
        10000000,
        scheduled: true,
        plan: payment,
      );
      int owed(ForecastBars b) => [
        for (final l in b.stretches.first.lines)
          if (l.kind == BarLineKind.owed) l.amount,
      ].fold(0, (a, x) => a + x);

      test('with a monthly payment scheduled: only its payments come out', () {
        final b = bars(
          d(plans: [plan], rows: [owes(1800000000), monthlyPayment()]),
        );
        expect(owed(b), 0);
        expect(lefts(b), [90000000, 80000000, 70000000]);
      });

      test(
        'once something is bought on it, all of it is due, as a card\'s',
        () {
          final b = bars(
            d(
              plans: [plan],
              rows: [
                owes(50000000),
                move(DateTime(2026, 9, 2), loan, food, 5000000),
              ],
            ),
          );
          expect(owed(b), -55000000);
        },
      );

      test('with no payment known, all of it, as before', () {
        expect(owed(bars(d(rows: [owes(50000000)]))), -50000000);
      });

      test('one payment made says nothing; one in each of two months does', () {
        TxnData paid(int month) =>
            move(DateTime(2026, month, 5), checking, loan, 10000000);
        expect(owed(bars(d(rows: [owes(90000000), paid(9)]))), -80000000);
        expect(owed(bars(d(rows: [owes(90000000), paid(8), paid(9)]))), 0);
      });

      test('one payment scheduled by itself doesn\'t make a card a loan', () {
        final once = move(
          DateTime(2026, 9, 28),
          checking,
          loan,
          10000000,
          scheduled: true,
        );
        expect(owed(bars(d(rows: [owes(50000000), once]))), -40000000);
      });
    });

    group('a loan paid by hand', () {
      test('comes out each month as it was paid lately', () {
        final x = d(
          rows: [
            owes(500000000),
            for (final m in [6, 7, 8])
              move(DateTime(2026, m, 25), checking, loan, 10000000),
          ],
        );
        // ₮300,000 is paid; the bank has ₮700,000 before September's.
        final b = bars(x);
        expect(lefts(b), [60000000, 50000000, 40000000]);
        final l = b.stretches[1].lines.single;
        expect((l.kind, l.amount), (BarLineKind.spending, -10000000));
        expect(l.of, [loan]);
        expect(lefts(bars(x, account: savings), 1), [0]);
      });

      test('as typed on its line, less what is paid or scheduled', () {
        final typed = {ReadyKeys.pay(loan): '10000000'};
        expect(lefts(bars(d(prefs: typed, rows: [owes(500000000)]))), [
          90000000,
          80000000,
          70000000,
        ]);
        final x = d(
          prefs: typed,
          rows: [
            owes(500000000),
            move(DateTime(2026, 9, 5), checking, loan, 10000000),
            move(
              DateTime(2026, 10, 5),
              checking,
              loan,
              4000000,
              scheduled: true,
            ),
          ],
        );
        expect(lefts(bars(x)), [90000000, 80000000, 70000000]);
      });

      test('no further than what is owed', () {
        final x = d(
          prefs: {ReadyKeys.pay(loan): '10000000'},
          rows: [owes(15000000)],
        );
        expect(lefts(bars(x), 4), [90000000, 85000000, 85000000, 85000000]);
      });

      test('once, with a plan for its payment or money in its category', () {
        final prefs = {
          ReadyKeys.pay(loan): '10000000',
          '${BudgetKeys.loanPrefix}$loan': '$payment',
        };
        final planned = d(
          prefs: prefs,
          from: {payment: checking},
          plans: [monthly(payment, 10000000)],
          rows: [owes(500000000)],
        );
        expect(lefts(bars(planned)), [90000000, 80000000, 70000000]);
        for (final kept in [false, true]) {
          final assigned = d(
            prefs: {...prefs, if (kept) BudgetKeys.fund(payment): 'yes'},
            from: {payment: checking},
            assigned: {payment: 10000000},
            rows: [owes(500000000)],
          );
          expect(lefts(bars(assigned)), [90000000, 80000000, 70000000]);
        }
      });
    });

    group('paid from a second bank with no transfer to it', () {
      test('comes out of the account pay goes into once the other is '
          'empty', () {
        final x = d(
          inSavings: 40000000,
          from: {food: savings},
          plans: [monthly(food, 30000000)],
        );
        expect(lefts(bars(x)), [100000000, 80000000, 50000000]);
        final l = bars(x).stretches[1].lines.single;
        expect(l.kind, BarLineKind.spending);
        expect(l.of, [savings]);
        // Savings still says it runs out: nothing is scheduled to fill it.
        expect(bars(x, account: savings).runsOut!.date.month, 10);
      });

      test('not twice, with the transfer scheduled or due today', () {
        for (final on in [DateTime(2026, 9, 25), today]) {
          final x = d(
            inSavings: 10000000,
            from: {food: savings},
            plans: [monthly(food, 30000000)],
            rows: [move(on, checking, savings, 90000000, scheduled: true)],
          );
          final b = bars(x);
          adds(b);
          expect(b.stretches[1].left, 10000000, reason: '$on');
        }
      });

      test('a transfer from it that hasn\'t come takes nothing more', () {
        TxnData back(DateTime on) =>
            move(on, savings, checking, 20000000, scheduled: true);
        expect(lefts(bars(d(rows: [back(DateTime(2026, 9, 10))])), 1), [
          100000000,
        ]);
        // One to come that Savings can't make isn't money to count on.
        expect(
          bars(d(rows: [back(DateTime(2026, 10, 5))])).stretches[1].left,
          100000000,
        );
      });

      test('a bill there with money put aside in Checking', () {
        final x = d(
          from: {fund: savings},
          assigned: {fund: 40000000},
          rows: [
            move(
              DateTime(2026, 10, 5),
              savings,
              fund,
              40000000,
              scheduled: true,
            ),
          ],
        );
        expect(lefts(bars(x)), [60000000, 60000000, 60000000]);
      });

      test('what its plan puts aside comes out of the pay', () {
        final x = d(
          from: {fund: savings},
          plans: [monthly(fund, 10000000, spent: false)],
          pays: [pay(1, 1, 50000000)],
          rows: [
            move(
              DateTime(2026, 10),
              salary,
              checking,
              50000000,
              scheduled: true,
              pay: 1,
            ),
          ],
        );
        final b = bars(x);
        adds(b);
        // September's part too, out of the next pay.
        expect(b.stretches[1].left, 130000000);
        expect(b.stretches[2].left, 170000000);
      });
    });

    group('a card paid from the second bank', () {
      final owed = move(DateTime(2026, 9), card, rent, 30000000);
      final paid = move(DateTime(2026, 8, 5), savings, card, 1000000);
      final ahead = move(DateTime(2026, 7), card, rent, 1000000);

      test('its debt comes out there, by the last payment or Paid from', () {
        for (final x in [
          d(inSavings: 51000000, rows: [ahead, paid, owed]),
          d(
            inSavings: 50000000,
            prefs: {'${BudgetKeys.loanPrefix}$card': '$payment'},
            from: {payment: savings},
            rows: [owed],
          ),
        ]) {
          expect(lefts(bars(x), 1), [100000000]);
          final s = bars(x, account: savings);
          expect(lefts(s, 1), [20000000]);
          expect(line(s, BarLineKind.owed), -30000000);
        }
      });

      test('what that bank can\'t pay comes out of Checking', () {
        final x = d(inSavings: 11000000, rows: [ahead, paid, owed]);
        expect(lefts(bars(x), 1), [80000000]);
      });
    });

    group('found in review', () {
      TxnData toLoan(int m, int day, int amount, {int from = checking}) =>
          move(DateTime(2026, m, day), from, loan, amount);
      TxnData payOn(DateTime on, int amount) =>
          move(on, salary, checking, amount, scheduled: true, pay: 1);
      final loanOf = {'${BudgetKeys.loanPrefix}$loan': '$payment'};

      test('a net in Savings isn\'t taken from Checking just after payday', () {
        final x = d(
          inChecking: 320000000,
          inSavings: 300000000,
          assigned: {net: 300000000},
          rows: [
            move(DateTime(2026, 10), checking, rent, 80000000, scheduled: true),
          ],
        );
        expect(lefts(bars(x), 2), [320000000, 240000000]);
        expect(bars(x).runsOut, isNull);
        expect(lefts(bars(x, account: savings), 1), [0]);
      });

      test('a loan paid twice a month: each on its own day', () {
        final x = d(
          inChecking: 380000000,
          pays: [pay(1, 25, 150000000)],
          rows: [
            owes(5000000000),
            for (final m in [6, 7, 8]) ...[
              toLoan(m, 10, 50000000),
              toLoan(m, 25, 50000000),
            ],
            toLoan(9, 10, 50000000),
            payOn(DateTime(2026, 9, 25), 150000000),
          ],
        );
        final b = bars(x);
        // Nothing is due before the pay; then the 25th's and the 10th's.
        expect(lefts(b, 2), [30000000, 80000000]);
        expect(b.runsOut, isNull);
      });

      test('one extra payment, or one a day late, doesn\'t change the '
          'month\'s', () {
        final extra = d(
          inChecking: 580000000,
          rows: [
            owes(5000000000),
            for (final m in [6, 7, 8, 9]) toLoan(m, 5, 50000000),
            toLoan(7, 20, 300000000),
          ],
        );
        expect(lefts(bars(extra)), [80000000, 30000000, -20000000]);
        final late = d(
          inChecking: 380000000,
          rows: [
            owes(5000000000),
            toLoan(6, 30, 60000000),
            toLoan(7, 31, 60000000),
            toLoan(9, 1, 60000000),
          ],
        );
        // September's own is still to come.
        expect(lefts(bars(late)), [140000000, 80000000, 20000000]);
      });

      test('the interest entered apart: a typed month is paid once its usual '
          'payment is', () {
        final x = d(
          inChecking: 200000000,
          prefs: {ReadyKeys.pay(loan): '120000000'},
          rows: [
            owes(5000000000),
            for (final m in [6, 7, 8, 9]) toLoan(m, 5, 30000000),
          ],
        );
        expect(lefts(bars(x), 1), [80000000]);
        expect(lefts(bars(x), 2).last, -40000000);
      });

      test('a payment filed under its category is a payment', () {
        final x = d(
          inChecking: 120000000,
          prefs: {...loanOf, ReadyKeys.pay(loan): '60000000'},
          from: {payment: checking},
          rows: [
            owes(5000000000),
            move(DateTime(2026, 9, 5), checking, payment, 60000000),
          ],
        );
        expect(lefts(bars(x), 2), [60000000, 0]);
      });

      test('money assigned to the category of two loans is taken once', () {
        LedgerData two(int first, int assigned) {
          final base = d(
            prefs: {
              ...loanOf,
              '${BudgetKeys.loanPrefix}$card': '$payment',
              ReadyKeys.pay(loan): '10000000',
              ReadyKeys.pay(card): '5000000',
            },
            from: {payment: checking},
            assigned: {payment: assigned},
            rows: [
              if (first > 0) owes(first),
              move(DateTime(2026, 5), card, opening, 500000000),
            ],
          );
          return LedgerData(
            prefs: base.prefs,
            paidFrom: base.paidFrom,
            accounts: [
              for (final a in base.accounts.values)
                a.id == card
                    ? acct(card, 'House loan', AccountType.liability)
                    : a,
            ],
            txns: base.txns,
            budgetAmounts: base.budgetAmounts,
          );
        }

        expect(lefts(bars(two(500000000, 15000000))), [
          85000000,
          70000000,
          55000000,
        ]);
        // The first is paid off.
        expect(lefts(bars(two(0, 5000000))), [95000000, 90000000, 85000000]);
      });

      test('money assigned past what the loan owes is still spent', () {
        final x = d(
          prefs: {...loanOf, ReadyKeys.pay(loan): '20000000'},
          from: {payment: checking},
          assigned: {payment: 30000000},
          rows: [owes(15000000)],
        );
        expect(lefts(bars(x), 1), [70000000]);
      });

      test('a little money into Savings doesn\'t hide what its plan puts '
          'aside', () {
        List<int> of(int into) => lefts(
          bars(
            d(
              from: {fund: savings},
              plans: [monthly(fund, 10000000, spent: false)],
              pays: [pay(1, 1, 50000000)],
              rows: [
                payOn(DateTime(2026, 10), 50000000),
                if (into > 0)
                  move(
                    DateTime(2026, 10, 30),
                    salary,
                    savings,
                    into,
                    scheduled: true,
                  ),
              ],
            ),
          ),
          5,
        );
        expect(of(0), [100000000, 130000000, 170000000, 210000000, 250000000]);
        // Savings puts aside the 1,000 of October's that came in there.
        expect(of(1000), [
          100000000,
          130001000,
          170001000,
          210001000,
          250001000,
        ]);
      });

      test('money put aside for what a second bank\'s card or loan pays is '
          'let go when it is paid', () {
        final byCard = d(
          prefs: {'${BudgetKeys.loanPrefix}$card': '$payment'},
          from: {payment: savings, fund: card},
          assigned: {fund: 40000000},
          rows: [
            move(DateTime(2026, 10, 5), card, fund, 40000000, scheduled: true),
          ],
        );
        expect(lefts(bars(byCard)), [60000000, 60000000, 60000000]);
        final byLoan = d(
          prefs: {
            ...loanOf,
            BudgetKeys.fund(payment): 'yes',
            ReadyKeys.pay(loan): '10000000',
          },
          from: {payment: savings},
          assigned: {payment: 10000000},
          rows: [owes(10000000)],
        );
        expect(lefts(bars(byLoan)), [90000000, 90000000, 90000000]);
      });

      test('another budget\'s pay and accounts stay out of this one\'s', () {
        AccountInfo shop(int id, String name, AccountType t, {String? group}) =>
            AccountInfo(
              id: id,
              name: name,
              type: t,
              currency: Currency.mnt,
              group: group,
              budgetId: 7,
            );
        final x = LedgerData(
          paySchedules: [pay(1, 1, 50000000)],
          accounts: [
            acct(checking, 'Checking', AccountType.asset),
            acct(salary, 'Salary', AccountType.income),
            acct(opening, 'Opening balances', AccountType.equity),
            shop(savings, 'Shop bank', AccountType.asset),
            shop(
              card,
              'Shop card',
              AccountType.liability,
              group: LedgerGroups.credit,
            ),
            shop(rent, 'Shop rent', AccountType.expense),
          ],
          txns: [
            move(DateTime(2026, 5), opening, checking, 100000000),
            move(DateTime(2026, 5), opening, savings, 100000000),
            move(DateTime(2026, 9), card, rent, 30000000),
            move(
              DateTime(2026, 9, 28),
              savings,
              rent,
              90000000,
              scheduled: true,
            ),
          ],
        );
        // The phone has every budget at once, the computer one.
        for (final view in [null, (id: 7)]) {
          x.viewing = view;
          expect(lefts(bars(x, account: savings), 1), [-20000000]);
        }
        x.viewing = null;
        expect(lefts(bars(x), 1), [100000000]);
      });
    });
  });

  test('a card and a wallet have no bars', () {
    final d = ledger();
    expect(hasForecastBars(d.accounts[card]!), isFalse);
    expect(hasForecastBars(d.accounts[checking]!), isTrue);
  });
}
