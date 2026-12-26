import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/forecast_bars.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/unpaid_bills.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Projected Balance after a payment's row is deleted, and once pay is in
/// (#924), through the steps the app takes.
void main() {
  final today = DateTime(2026, 11, 12);
  final november = DateTime(2026, 11);
  late AppDatabase db;
  late int bank, rent;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    bank = await db.addAccount(name: 'Bank', type: AccountType.asset);
    final from = await db.addAccount(name: 'Start', type: AccountType.equity);
    await db.postTransaction(
      date: DateTime(2026, 10),
      lines: [
        (accountId: bank, amount: 200000000, cleared: Cleared.cleared),
        (accountId: from, amount: -200000000, cleared: Cleared.uncleared),
      ],
    );
    rent = await db.createCategory('Rent');
  });
  tearDown(() => db.close());

  Future<ForecastBars> bars([DateTime? on]) async {
    final data = await db.loadLedger();
    return forecastBars(data, data.accounts[bank]!, today: on ?? today);
  }

  Future<List<int>> lefts([DateTime? on]) async => [
    for (final b in (await bars(on)).stretches.take(4)) b.left,
  ];

  Future<void> plan(
    int category, {
    int amount = 50000000,
    DateTime? due,
    int? months = 1,
    int? days,
    DateTime? start,
  }) => db.changeCategoryPlan(
    category,
    CategoryPlan(
      categoryId: category,
      kind: PlanKind.byDate,
      amount: amount,
      start: start ?? november,
      due: due ?? DateTime(2026, 11, 10),
      everyMonths: months,
      everyDays: days,
      paidFrom: bank,
    ),
    start ?? november,
  );

  Future<RegisterRow> next(int category) async => (await db.loadLedger())
      .registerFor(bank)
      .scheduled
      .firstWhere((r) => r.planCategoryId == category);

  /// Confirms [category]'s bill on [today] and deletes the row, as the
  /// Ledger does; the next one is scheduled either way.
  Future<int> confirm(int category) async {
    final r = await next(category);
    await db.editTransaction(
      transactionId: r.txnId,
      accountId: bank,
      date: today,
      today: today,
      confirm: true,
    );
    await db.ensurePlanBills(today);
    return r.txnId;
  }

  for (final assigned in [0, 50000000]) {
    test('rent paid, then its row deleted, is out of every bar again '
        '($assigned assigned)', () async {
      await plan(rent);
      if (assigned > 0) {
        await db.setBudgetAmount(
          rent,
          november,
          DateTime(2026, 11, 30),
          assigned,
        );
      }
      await db.ensurePlanBills(today);
      final due = await lefts();
      expect(due.first, 150000000);
      final row = await confirm(rent);
      expect(await lefts(), due);
      expect(withUnpaidBills(await db.loadLedger(), today).txns, isNotEmpty);
      await db.softDeleteMany([row]);
      expect(await lefts(), due);
      // It is due today, as a late one that is scheduled is, and there is no
      // row to open.
      final line = (await bars()).stretches.first.lines.singleWhere(
        (l) => l.row?.planCategoryId == rent,
      );
      expect(line.amount, -50000000);
      expect(line.date, today);
      expect(line.row!.txnId, isNegative);
      // The row back: paid once, not twice.
      await db.restoreMany([row]);
      expect(await lefts(), due);
    });
  }

  test('with nothing unpaid the ledger is read as it is', () async {
    await plan(rent);
    await db.ensurePlanBills(today);
    var data = await db.loadLedger();
    expect(withUnpaidBills(data, today), same(data));
    final row = await confirm(rent);
    data = await db.loadLedger();
    expect(withUnpaidBills(data, today), same(data));
    // No bill this time is an answer: nothing comes back.
    await db.softDeleteMany([row]);
    await db.setPreference(
      billSkippedKey(row),
      billSkippedValue(rent, DateTime(2026, 11, 10)),
    );
    data = await db.loadLedger();
    expect(withUnpaidBills(data, today), same(data));
  });

  test('typed in the category instead: only the rest of it is out', () async {
    await plan(rent);
    await db.ensurePlanBills(today);
    final due = await lefts();
    await db.softDeleteMany([await confirm(rent)]);
    Future<int> typed(int amount) => db.postTransaction(
      date: DateTime(2026, 11, 11),
      lines: [
        (accountId: bank, amount: -amount, cleared: Cleared.uncleared),
        (accountId: rent, amount: amount, cleared: Cleared.uncleared),
      ],
    );
    final part = await typed(20000000);
    expect(await lefts(), due);
    await db.softDeleteMany([part]);
    await typed(50000000);
    expect(await lefts(), due);
  });

  test('a payment that comes once, and one every week', () async {
    await plan(rent, months: null);
    final gym = await db.createCategory('Gym');
    await plan(gym, amount: 1000000, months: null, days: 7);
    await db.ensurePlanBills(today);
    final due = await lefts();
    await db.softDeleteMany([await confirm(rent), await confirm(gym)]);
    expect(await lefts(), due);
  });

  test('a loan\'s payment comes back as money to the loan', () async {
    final loan = await db.addAccount(name: 'Loan', type: AccountType.liability);
    final start = (await db.loadLedger()).accounts.values
        .firstWhere((a) => a.name == 'Start')
        .id;
    await db.postTransaction(
      date: DateTime(2026, 10),
      lines: [
        (accountId: loan, amount: -500000000, cleared: Cleared.cleared),
        (accountId: start, amount: 500000000, cleared: Cleared.uncleared),
      ],
    );
    await db.setPreference('${BudgetKeys.loanPrefix}$loan', '$rent');
    await plan(rent);
    await db.ensurePlanBills(today);
    final due = await lefts();
    await db.softDeleteMany([await confirm(rent)]);
    expect(await lefts(), due);
    // The bank's own row for it, a transfer nobody tied to the payment.
    await db.postTransaction(
      date: DateTime(2026, 11, 11),
      lines: [
        (accountId: bank, amount: -50000000, cleared: Cleared.cleared),
        (accountId: loan, amount: 50000000, cleared: Cleared.uncleared),
      ],
    );
    expect(await lefts(), due);
  });

  test('a date the app never scheduled, or whose row was moved, is no '
      'payment to come', () async {
    // Made today with a first date gone by: October's and December's are
    // scheduled, November's isn't.
    await plan(rent, due: DateTime(2026, 10, 5), start: today);
    await db.ensurePlanBills(today);
    var data = await db.loadLedger();
    expect(withUnpaidBills(data, today), same(data));
    final gym = await db.createCategory('Gym');
    await plan(gym, amount: 1000000, months: null, days: 7);
    await db.ensurePlanBills(november);
    final r = await next(gym);
    await db.editTransaction(
      transactionId: r.txnId,
      accountId: bank,
      date: DateTime(2026, 11, 17),
      today: today,
    );
    data = await db.loadLedger();
    expect(withUnpaidBills(data, today), same(data));
  });

  test('next month it is still out while its money is there', () async {
    await plan(rent);
    await db.setBudgetAmount(rent, november, DateTime(2026, 11, 30), 50000000);
    await db.ensurePlanBills(today);
    await db.softDeleteMany([await confirm(rent)]);
    final december = DateTime(2026, 12, 3);
    final its = (await bars(december)).stretches.first.lines
        .where((l) => l.row?.planCategoryId == rent);
    expect(its.map((l) => l.date), [december, DateTime(2026, 12, 10)]);
  });

  group('a savings goal\'s money (#924)', () {
    final payday = DateTime(2026, 11, 15);
    late int trip;

    /// ₮1,000,000 comes on the 15th; ₮600,000 is wanted by [due].
    Future<void> goal(DateTime due) async {
      trip = await db.createCategory('Trip');
      await db.setPreference(ReadyKeys.goal(trip), 'yes');
      await db.savePaySchedule(
        accountId: bank,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 15,
        weekend: PayWeekend.keep,
        today: today,
      );
      await plan(trip, amount: 60000000, due: due, months: null);
    }

    Future<void> payArrives() async {
      final r = (await db.loadLedger())
          .registerFor(bank)
          .scheduled
          .firstWhere((r) => r.payScheduleId != null);
      expect(r.date, payday);
      await db.editTransaction(
        transactionId: r.txnId,
        accountId: bank,
        date: payday,
        today: payday,
        confirm: true,
      );
      await db.ensurePaydays(payday);
    }

    test('stays out when the month\'s pay is in', () async {
      await goal(DateTime(2027, 1, 20));
      final waiting = await lefts();
      // November's part, ₮200,000, out of the ₮1,000,000.
      expect(waiting[1], 200000000 + 100000000 - 20000000);
      await payArrives();
      expect((await lefts(payday)).take(3), waiting.skip(1));
      final first = (await bars(payday)).stretches.first;
      expect(
        first.lines.singleWhere((l) => l.kind == BarLineKind.putAside).amount,
        -20000000,
      );
      // Assigned as Budget asks: the same money, out once.
      await db.setBudgetAmount(
        trip,
        november,
        DateTime(2026, 11, 30),
        20000000,
      );
      expect((await lefts(payday)).take(3), waiting.skip(1));
    });

    test('is not taken from money that has another job', () async {
      await goal(DateTime(2027, 1, 20));
      await payArrives();
      final food = await db.createCategory('Groceries');
      await db.setBudgetAmount(
        food,
        november,
        DateTime(2026, 11, 30),
        90000000,
      );
      final first = (await bars(payday)).stretches.first;
      // ₮100,000 is left to assign, so that is all of the goal's there is.
      expect(first.left, 300000000 - 90000000 - 10000000);
    });

    test('is out once, however many banks there are', () async {
      await goal(DateTime(2027, 1, 20));
      final second = await db.addAccount(
        name: 'Second bank',
        type: AccountType.asset,
      );
      await db.setCategoryMoney(trip, currency: Currency.mnt, paidFrom: second);
      await payArrives();
      // ₮300,000 moved there for everything it pays.
      await db.postTransaction(
        date: payday,
        lines: [
          (accountId: bank, amount: -30000000, cleared: Cleared.uncleared),
          (accountId: second, amount: 30000000, cleared: Cleared.uncleared),
        ],
      );
      final data = await db.loadLedger();
      int left(int id) => forecastBars(
        data,
        data.accounts[id]!,
        today: payday,
      ).stretches.first.left;
      expect(left(second), 30000000);
      expect(left(bank), 300000000 - 30000000 - 20000000);
    });

    test('due just after New Year is split over the pays before it, as '
        'Budget asks for it', () async {
      await goal(DateTime(2027, 2, 1));
      Future<int> asks(int month) async => Budget.of(
        await db.loadLedger(),
        start: DateTime(2026, month),
        end: DateTime(2026, month + 1, 0),
        today: today,
      ).lines[trip]!.plan!.planned;
      expect(await asks(11), 20000000);
      final all = (await bars()).stretches;
      int aside(int i) => all[i].lines
          .where((l) => l.kind == BarLineKind.putAside)
          .fold(0, (a, l) => a - l.amount);
      // November, December and January: nothing waits for February's pay.
      expect([aside(1), aside(2)], [20000000, 20000000]);
    });
  });
}
