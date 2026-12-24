import 'package:betterbudget/domain/forecast.dart'
    show ForecastWorst, cardsNotCounted;
import 'package:betterbudget/domain/forecast_bars.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Forecast page's bars (#405, #830): what is left just before each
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
    for (final x in b.ahead) {
      expect(x.opening, from);
      expect(x.opening + x.lines.fold(0, (a, l) => a + l.amount), x.left);
      expect(
        x.lines.where((l) => l.amount > 0).map((l) => l.date),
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
      expect(b.by, BarsBy.payday);
      expect(b.ahead.map((x) => (x.to, x.left)).take(3), [
        (DateTime(2026, 9, 30), 50000000),
        (DateTime(2026, 10, 14), -10000000),
        (DateTime(2026, 10, 31), 90000000),
      ]);
      expect(b.telling, 1);
      expect(b.shortSoon, (date: DateTime(2026, 10, 12), low: -10000000));
    },
  );

  test('a monthly amount is shared between the month\'s paydays by days, '
      'taken out at the start of each', () {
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
      for (final x in b.ahead.take(3))
        x.lines.where((l) => l.row == null).single.amount,
    ];
    // Nothing of September's is spent: all of it counts by the 30th, not
    // the nine days' share of it.
    expect(spent, [-31000000, -15000000, -16000000]);
    expect(
      b.ahead[1].lines.where((l) => l.row == null).single.date,
      DateTime(2026, 10),
    );
    expect(b.ahead[1].lines.last.spentOn, [food]);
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
      bars(d({ForecastWorst.atOnceKey: 'yes'})).ahead.map((x) => x.left),
      bars(d(const {})).ahead.map((x) => x.left),
    );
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
    expect(b.ahead.first.left, -20000000);
    expect(b.ahead.first.shortOn, today);
    expect(b.ahead.first.to, DateTime(2026, 10, 19));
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
    expect(b.ahead[0].left, 10000000);
    expect(b.ahead[1].left, 60000000);
    expect(b.ahead[1].lines.map((l) => l.amount), [200000000, -150000000]);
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
    expect(b.by, BarsBy.mixed);
    expect(b.ahead.first.to, DateTime(2026, 10, 4));
    // After it nothing is expected: a bar a month.
    expect(b.ahead[1].to, DateTime(2026, 10, 31));
    expect(b.ahead[2].to, DateTime(2026, 11, 30));
  });

  test('nothing coming in: a bar a month, those behind too', () {
    final b = bars(ledger());
    adds(b);
    expect(b.by, BarsBy.month);
    // As far as the sidebar warns, and no further: nothing is known there.
    expect(b.ahead, hasLength(3));
    expect(b.ahead.first.to, DateTime(2026, 9, 30));
    expect(b.behind.map((x) => x.date), [
      DateTime(2026, 7, 31),
      DateTime(2026, 8, 31),
    ]);
  });

  test('behind: what was really there the day before each pay', () {
    final b = bars(
      ledger(
        has: 70000000,
        pays: [pay(1, 1, 100000000)],
        rows: [
          move(DateTime(2026, 8, 1), salary, checking, 100000000),
          move(DateTime(2026, 8, 20), checking, food, 90000000),
          move(DateTime(2026, 9, 1), salary, checking, 100000000),
          move(DateTime(2026, 9, 1), checking, rent, 10000000),
          move(
            DateTime(2026, 10, 1),
            salary,
            checking,
            100000000,
            scheduled: true,
            pay: 1,
          ),
        ],
      ),
    );
    expect(b.behind, [
      (date: DateTime(2026, 7, 31), left: 70000000),
      (date: DateTime(2026, 8, 31), left: 80000000),
    ]);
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
    expect(bars(ledger(rows: [out])).shortSoon, (
      date: DateTime(2026, 9, 25),
      low: 0,
    ));
    final under = bars(ledger(has: -500000));
    expect(under.ahead.first.shortOn, today);
    expect(under.shortSoon, isNull);
  });

  test('a shortfall months away is on the page, not in the sidebar', () {
    final b = bars(
      ledger(
        rows: [
          move(
            DateTime(2026, 12, 20),
            checking,
            rent,
            200000000,
            scheduled: true,
          ),
        ],
      ),
    );
    expect(b.ahead[b.telling].shortOn, DateTime(2026, 12, 20));
    expect(b.shortSoon, isNull);
    expect(b.shortBeyond, isNull);
  });

  test('under the amount the person set: the day it gets there', () {
    final b = bars(
      ledger(
        rows: [
          move(
            DateTime(2026, 9, 25),
            checking,
            rent,
            60000000,
            scheduled: true,
          ),
        ],
      ),
    );
    expect(b.underSoon(50000000), (date: DateTime(2026, 9, 25), low: 40000000));
    expect(b.underSoon(30000000), isNull);
    expect(b.underSoon(0), isNull);
  });

  test('weekly pay: enough bars to cover the sidebar\'s sixty days', () {
    final b = bars(
      ledger(
        pays: [
          PaySchedule(
            id: 1,
            categoryId: salary,
            accountId: checking,
            amount: 10000000,
            rule: PayRule.everyWeeks,
            weeks: 1,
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
      ),
    );
    adds(b);
    expect(b.ahead.length, inInclusiveRange(9, 10));
    expect(b.ahead.last.to.isBefore(warnUntil(today)), isFalse);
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
      expect(b.ahead.take(2).map((x) => x.left), [40000000, -20000000]);
      expect(b.ahead.first.lines.single.spentOn, [from]);
      expect(b.shortSoon, (date: DateTime(2026, 10, 28), low: -20000000));
    });
  }

  test('groceries paid from the card or the wallet: the same bars as from '
      'the bank', () {
    final fromBank = bars(ledger(groceries: 31000000));
    for (final from in [card, wallet]) {
      final b = bars(ledger(groceries: 31000000, foodFrom: from));
      adds(b);
      expect(b.ahead.map((x) => x.left), fromBank.ahead.map((x) => x.left));
    }
    // And with no Paid from at all.
    final none = bars(ledger(groceries: 31000000, foodFrom: null));
    expect(none.ahead.map((x) => x.left), fromBank.ahead.map((x) => x.left));
  });

  test('this month takes the plan or what was assigned, whichever is more, '
      'less what is spent', () {
    int left({int plan = 50000000, int assigned = 0, int spent = 0}) => bars(
      ledger(
        groceries: plan,
        assigned: assigned,
        rows: [
          if (spent > 0) move(DateTime(2026, 9, 10), checking, food, spent),
        ],
      ),
    ).ahead.first.left;
    expect(left(), 50000000);
    // A little assigned doesn't make the forecast rosier.
    expect(left(assigned: 10000000), 50000000);
    expect(left(assigned: 80000000), 20000000);
    // The money spent is out of the bank already.
    expect(left(assigned: 80000000, spent: 30000000), 20000000);
  });

  test('money assigned to a category with no plan is spent this month', () {
    final b = bars(ledger(assigned: 50000000));
    adds(b);
    expect(b.ahead.take(2).map((x) => x.left), [50000000, 50000000]);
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
    expect(b.ahead.first.left, -20000000);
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
    expect(b.by, BarsBy.mixed);
    expect(b.ahead.first.to, DateTime(2026, 9, 30));
    expect(b.ahead.first.left, 35000000);
    expect(b.shortSoon, isNull);
    // Day by day: ₮50,000 is left for January, half of what it needs.
    expect(b.ahead[b.telling].shortOn!.month, 1);
  });

  test('a shortfall past the bars drawn is still said, for a year', () {
    final b = bars(
      ledger(
        pays: [pay(1, 1, 100000000)],
        rows: [
          move(
            DateTime(2026, 10, 1),
            salary,
            checking,
            100000000,
            scheduled: true,
            pay: 1,
          ),
          move(
            DateTime(2027, 4, 20),
            checking,
            rent,
            2000000000,
            scheduled: true,
          ),
        ],
      ),
    );
    expect(b.ahead, hasLength(6));
    expect(b.ahead.every((x) => x.shortOn == null), isTrue);
    expect(b.shortBeyond!.shortOn, DateTime(2027, 4, 20));
    expect(b.underBeyond(5000000), DateTime(2027, 4, 20));
    // Under it on the page already: the bars say so.
    expect(b.underBeyond(150000000), isNull);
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

  test('what a card owes with no payment scheduled is said', () {
    final owes = move(DateTime(2026, 9, 1), card, food, 64000000);
    int? said(List<TxnData> rows) =>
        cardsNotCounted(ledger(rows: rows), checking).firstOrNull?.amount;
    expect(said([]), isNull);
    expect(said([owes]), 64000000);
    TxnData pays(int amount) =>
        move(DateTime(2026, 9, 28), checking, card, amount, scheduled: true);
    expect(said([owes, pays(64000000)]), isNull);
    expect(said([owes, pays(4000000)]), 60000000);
    expect(cardsNotCounted(ledger(rows: [owes]), savings), isEmpty);
  });

  test('a card and a wallet have no bars', () {
    final d = ledger();
    expect(hasForecastBars(d.accounts[card]!), isFalse);
    expect(hasForecastBars(d.accounts[checking]!), isTrue);
  });
}
