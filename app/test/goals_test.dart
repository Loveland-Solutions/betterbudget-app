import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/goals.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/row_ready.dart';
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/plan_form.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// Goals on Savings (#101, #102): an "On a date" line marked a goal,
/// counted by what was put toward it; one that repeats, by what it holds
/// (#429).
void main() {
  const checking = 1, wedding = 2, opening = 3;
  var nextId = 100;

  /// ₮12,000 wanted by 12.31, planned from September: four months of
  /// ₮3,000. [assigned] is what went in each month, by month number
  /// (13 is January 2027).
  LedgerData ledger({
    Map<int, int> assigned = const {},
    Map<String, String>? prefs,
    CategoryPlan? plan,
  }) => LedgerData(
    accounts: [
      AccountInfo(id: checking, name: 'Checking', type: AccountType.asset),
      AccountInfo(id: wedding, name: 'Wedding', type: AccountType.expense),
      AccountInfo(id: opening, name: 'Opening', type: AccountType.equity),
    ],
    txns: [
      TxnData(
        id: nextId++,
        date: DateTime(2026, 9),
        entries: [
          EntryData(id: nextId++, accountId: opening, amount: -10000000),
          EntryData(id: nextId++, accountId: checking, amount: 10000000),
        ],
      ),
    ],
    prefs: prefs ?? {ReadyKeys.goal(wedding): 'yes'},
    plans: [
      plan ??
          CategoryPlan(
            categoryId: wedding,
            kind: PlanKind.byDate,
            amount: 1200000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 12, 31),
          ),
    ],
    budgetAmounts: [
      for (final MapEntry(key: m, value: v) in assigned.entries)
        BudgetAmount(categoryId: wedding, date: DateTime(2026, m), amount: v),
    ],
  );

  Goal goalOn(LedgerData data, DateTime today) =>
      goalsOf(data, monthBudget(data, today), today).single;

  test('kept up with: on track, asking its usual part', () {
    final g = goalOn(
      ledger(assigned: {9: 300000, 10: 300000}),
      DateTime(2026, 10, 16),
    );
    expect(g.saved, 600000);
    expect(g.usual, 300000);
    expect(g.asks, 300000);
    expect(g.behind, 0);
    expect(g.ready, isFalse);
    expect(g.late, isFalse);
  });

  test('a month missed: behind, the part rises, and when the usual ends', () {
    final g = goalOn(ledger(assigned: {9: 300000}), DateTime(2026, 11, 10));
    expect(g.behind, 300000);
    // ₮9,000 still to go over November and December.
    expect(g.asks, 450000);
    // At ₮3,000 a month from November: three months.
    expect(g.readyAtUsual, DateTime(2027, 1));
  });

  test('all put in: ready, nothing more asked', () {
    final g = goalOn(
      ledger(assigned: {9: 300000, 10: 900000}),
      DateTime(2026, 10, 20),
    );
    expect(g.ready, isTrue);
    expect(g.readyAtUsual, isNull);
  });

  test('spending on the thing itself is still saved toward it', () {
    final data = ledger(assigned: {9: 300000, 10: 300000});
    final paid = LedgerData(
      accounts: data.accounts.values.toList(),
      txns: [
        ...data.txns,
        TxnData(
          id: nextId++,
          date: DateTime(2026, 10, 5),
          entries: [
            EntryData(id: nextId++, accountId: checking, amount: -200000),
            EntryData(id: nextId++, accountId: wedding, amount: 200000),
          ],
        ),
      ],
      prefs: data.prefs,
      plans: data.plans.values.toList(),
      budgetAmounts: data.budgetAmounts,
    );
    final g = goalOn(paid, DateTime(2026, 10, 16));
    expect(g.saved, 600000);
    expect(g.behind, 0);
  });

  group('its date passed short', () {
    final late = DateTime(2027, 1, 10);

    test('keeps asking its usual part until the person picks', () {
      final data = ledger(assigned: {9: 300000});
      final g = goalOn(data, late);
      expect(g.late, isTrue);
      expect(g.askAll, isFalse);
      expect(g.asks, 300000);
      final line = monthBudget(data, late).lines[wedding]!;
      expect(line.plan!.late, isTrue);
      expect(line.short, 0);
    });

    test('asks for all of the rest when the person picks that', () {
      final data = ledger(
        assigned: {9: 300000},
        prefs: {
          ReadyKeys.goal(wedding): 'yes',
          ReadyKeys.goalLate(wedding): 'all',
        },
      );
      final g = goalOn(data, late);
      expect(g.askAll, isTrue);
      expect(g.asks, 900000);
    });

    test('a line that isn\'t a goal asks for all of it, as before', () {
      final data = ledger(assigned: {9: 300000}, prefs: const {});
      expect(goalsOf(data, monthBudget(data, late), late), isEmpty);
      final line = monthBudget(data, late).lines[wedding]!;
      expect(line.plan!.planned, 900000);
      expect(line.short, 900000);
    });
  });

  test('a goal can repeat: shown by what was put toward it, against its '
      'next date '
      '(#429)', () {
    final yearly = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 1200000,
      start: DateTime(2026, 9),
      due: DateTime(2026, 12, 31),
      everyMonths: 12,
    );
    final repeating = ledger(plan: yearly, assigned: {9: 300000, 10: 300000});
    expect(isGoal(repeating, wedding), isTrue);
    expect(isGoal(ledger(), wedding), isTrue);
    expect(isGoal(ledger(prefs: const {}), wedding), isFalse);
    final g = goalOn(repeating, DateTime(2026, 10, 16));
    expect(g.saved, 600000);
    expect(g.due, DateTime(2026, 12, 31));
    expect(g.late, isFalse);
    // Its date gone by: the next one.
    final next = goalOn(repeating, DateTime(2027, 1, 10));
    expect(next.due, DateTime(2027, 12, 31));
  });

  test('moving the date keeps its day where the month has it', () {
    final g = goalOn(ledger(assigned: {9: 300000}), DateTime(2026, 11, 10));
    expect(g.movedTo(DateTime(2027, 2)).due, DateTime(2027, 2, 28));
    expect(g.movedTo(DateTime(2027, 3)).due, DateTime(2027, 3, 31));
    expect(g.movedTo(DateTime(2027, 3)).amount, 1200000);
  });

  /// [ledger] with ₮[amount] spent from Wedding on [day].
  LedgerData spend(LedgerData data, DateTime day, int amount) => LedgerData(
    accounts: data.accounts.values.toList(),
    txns: [
      ...data.txns,
      TxnData(
        id: nextId++,
        date: day,
        entries: [
          EntryData(id: nextId++, accountId: checking, amount: -amount),
          EntryData(id: nextId++, accountId: wedding, amount: amount),
        ],
      ),
    ],
    prefs: data.prefs,
    plans: data.plans.values.toList(),
    budgetAmounts: data.budgetAmounts,
  );

  test('a repeating goal counts what was put toward this date: presents '
      'bought early don\'t take it down (owner, 2026-11-13)', () {
    final yearly = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 1200000,
      start: DateTime(2026, 9),
      due: DateTime(2026, 12, 31),
      everyMonths: 12,
    );
    final bought = spend(
      ledger(plan: yearly, assigned: {9: 300000, 10: 300000}),
      DateTime(2026, 10, 5),
      200000,
    );
    final g = goalOn(bought, DateTime(2026, 10, 16));
    expect(g.saved, 600000);
    expect(g.left, 400000);
    // A goal's purchases never mark its date paid, as a bill's do: not
    // even one taken as its bill.
    final tied = LedgerData(
      accounts: bought.accounts.values.toList(),
      txns: [
        ...bought.txns,
        TxnData(
          id: nextId++,
          date: DateTime(2026, 12, 20),
          planCategoryId: wedding,
          entries: [
            EntryData(id: nextId++, accountId: checking, amount: -300000),
            EntryData(id: nextId++, accountId: wedding, amount: 300000),
          ],
        ),
      ],
      prefs: bought.prefs,
      plans: bought.plans.values.toList(),
      budgetAmounts: bought.budgetAmounts,
    );
    final day = DateTime(2026, 12, 22);
    expect(monthBudget(tied, day).lines[wedding]!.paidOn, isNull);
    final bill = LedgerData(
      accounts: tied.accounts.values.toList(),
      txns: tied.txns,
      prefs: const {},
      plans: tied.plans.values.toList(),
      budgetAmounts: tied.budgetAmounts,
    );
    expect(
      monthBudget(bill, day).lines[wedding]!.paidOn,
      DateTime(2026, 12, 20),
    );
  });

  test('a category with a past, made a goal, counts only what it held', () {
    // Assigned and spent on repairs before the plan began in October.
    final before = spend(
      ledger(
        assigned: {7: 500000, 8: 500000},
        plan: CategoryPlan(
          categoryId: wedding,
          kind: PlanKind.byDate,
          amount: 1200000,
          start: DateTime(2026, 10),
          due: DateTime(2026, 12, 31),
        ),
      ),
      DateTime(2026, 8, 20),
      800000,
    );
    final g = goalOn(before, DateTime(2026, 10, 16));
    // ₮2,000 held when it began, not the ₮10,000 ever assigned.
    expect(g.saved, 200000);
    expect(g.ready, isFalse);
  });

  test('its date passed earlier this month: not late until next month', () {
    final data = ledger(
      assigned: {9: 300000},
      plan: CategoryPlan(
        categoryId: wedding,
        kind: PlanKind.byDate,
        amount: 1200000,
        start: DateTime(2026, 9),
        due: DateTime(2026, 10, 10),
      ),
    );
    final g = goalOn(data, DateTime(2026, 10, 20));
    expect(g.late, isFalse);
    // Budget asks the rest in its last month, and the card says so.
    expect(g.asks, 900000);
  });

  test('ready, past its date and spent: left off Savings', () {
    final data = spend(
      ledger(assigned: {9: 1200000}),
      DateTime(2026, 12, 20),
      1200000,
    );
    expect(
      goalsOf(
        data,
        monthBudget(data, DateTime(2027, 1, 5)),
        DateTime(2027, 1, 5),
      ),
      isEmpty,
    );
    // Still there while it holds money.
    final kept = ledger(assigned: {9: 1200000});
    expect(
      goalsOf(
        kept,
        monthBudget(kept, DateTime(2027, 1, 5)),
        DateTime(2027, 1, 5),
      ),
      hasLength(1),
    );
  });

  test('a goal\'s Edit keeps where it began through a new amount', () {
    final old = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 1200000,
      start: DateTime(2026, 9),
      due: DateTime(2026, 12, 31),
    );
    final p = PlanAnswers(today: DateTime(2026, 10, 16), currency: Currency.mnt)
      ..show(old);
    p.amount.text = '15000';
    expect(
      p.draft(categoryId: wedding, old: old, keepOnceStart: true)!.start,
      DateTime(2026, 9),
    );
    // A line that isn't a goal starts over, as before.
    expect(
      p.draft(categoryId: wedding, old: old)!.start,
      DateTime(2026, 10, 16),
    );
    p.dispose();
  });

  test('a date stays where it\'s typed (#342)', () {
    final today = DateTime(2026, 11, 2);
    final old = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 4000000,
      start: DateTime(2026, 9, 1),
      due: DateTime(2026, 9, 15),
      everyMonths: 1,
    );
    final p = PlanAnswers(today: today, currency: Currency.mnt)..show(old);

    // A monthly bill, typed for yesterday, with or without the year.
    for (final text in ['11.01', '2026.11.01', '11/01']) {
      p.date.text = text;
      expect(p.typedDate, DateTime(2026, 11, 1));
      final plan = p.draft(categoryId: wedding, old: old)!;
      expect(plan.due, DateTime(2026, 11, 1));
      expect(plan.start, today);
    }
    p.dispose();

    DateTime? read(String text, DateTime on) {
      final a = PlanAnswers(today: on, currency: Currency.mnt)
        ..hasDate = true
        ..date.text = text;
      final d = a.typedDate;
      a.dispose();
      return d;
    }

    // On these dates: one gone by this month stays; last month's is next
    // year's.
    final a = PlanAnswers(today: today, currency: Currency.mnt);
    expect(a.firstOfDates(const [(11, 1), (5, 1)]), DateTime(2026, 11, 1));
    expect(a.firstOfDates(const [(5, 1)]), DateTime(2027, 5, 1));
    a.dispose();

    // Once-only too, and with no year, this year's while that's near.
    expect(read('03.15', DateTime(2026, 10, 2)), DateTime(2026, 3, 15));
    expect(read('12.31', DateTime(2026, 1, 2)), DateTime(2026, 12, 31));
    // A new year's date typed in December is the one coming.
    expect(read('01.05', DateTime(2026, 12, 28)), DateTime(2027, 1, 5));
  });

  test('twice a month: two days, from this month, kept while they stay', () {
    PlanAnswers on(DateTime day) =>
        PlanAnswers(today: day, currency: Currency.mnt)..hasDate = true;

    final a = on(DateTime(2026, 11, 20))
      ..repeat = PlanRepeat.twice
      ..amount.text = '50000';
    expect(a.missing, PlanMissing.days);
    a.day1.text = '15';
    expect(a.missing, PlanMissing.days);
    a.day2.text = '15';
    expect(a.missing, PlanMissing.days, reason: 'one day, not two');
    a.day2.text = '32';
    expect(a.missing, PlanMissing.days, reason: 'not a day of a month');
    // Either order; one gone by this month stays there, like a date.
    a.day2.text = '1';
    expect(a.missing, isNull);
    final p = a.draft(categoryId: wedding)!;
    expect(p.monthDays, [1, 15]);
    expect(p.due, DateTime(2026, 11, 1));
    a.dispose();

    // Opened later and saved as it is: nothing about it changes.
    final later = on(DateTime(2026, 12, 20))..show(p);
    expect(later.repeat, PlanRepeat.twice);
    expect((later.day1.text, later.day2.text), ('1', '15'));
    expect(later.draft(categoryId: wedding, old: p), p);
    // Other days come from today on: this month's bills were the old
    // days'.
    later.day2.text = '25';
    final moved = later.draft(categoryId: wedding, old: p)!;
    expect(moved.monthDays, [1, 25]);
    expect(moved.due, DateTime(2026, 12, 25));
    expect(moved.start, DateTime(2026, 12, 20));
    later.day2.text = '10';
    expect(later.draft(categoryId: wedding, old: p)!.due, DateTime(2027, 1, 1));
    later.dispose();

    // Ends is asked, as for every other repeat by the month.
    final ending = on(DateTime(2027, 2, 2))
      ..repeat = PlanRepeat.twice
      ..amount.text = '50000'
      ..day1.text = '30'
      ..day2.text = '31'
      ..ends = PlanEnds.count;
    expect(ending.endsOn, isTrue);
    final q = ending.draft(categoryId: wedding)!;
    expect(q.endCount, 12);
    // A day past the month's end: its last.
    expect(q.due, DateTime(2027, 2, 28));
    ending.dispose();
  });

  test('twice a month can start later: its first bill is the first of its '
      'days from then on (#356)', () {
    PlanAnswers on(DateTime day) =>
        PlanAnswers(today: day, currency: Currency.mnt)
          ..askStart = true
          ..hasDate = true;

    // Made on 11.20 for a bill that starts in December: nothing in
    // November.
    final a = on(DateTime(2026, 11, 20))
      ..repeat = PlanRepeat.twice
      ..amount.text = '50000'
      ..day1.text = '1'
      ..day2.text = '15';
    // Left empty, it starts this month, as before.
    expect(a.draft(categoryId: wedding)!.due, DateTime(2026, 11, 1));
    a.start.text = '2026.12.01';
    final p = a.draft(categoryId: wedding)!;
    expect(p.due, DateTime(2026, 12, 1));
    // A day between the two: the next of them.
    a.start.text = '2026.12.03';
    expect(a.draft(categoryId: wedding)!.due, DateTime(2026, 12, 15));
    // Something that isn't a date is asked about again.
    a.start.text = 'soon';
    expect(a.missing, PlanMissing.date);
    a.dispose();

    // Opened again, its first bill is its Starts, and saved as it is
    // nothing changes.
    final later = on(DateTime(2026, 11, 25))..show(p);
    expect(later.typedStart, DateTime(2026, 12, 1));
    expect(later.draft(categoryId: wedding, old: p), p);
    // Other days, Starts left as it was: from that first bill, since it's
    // still ahead (code review: not from today).
    later.day2.text = '20';
    expect(
      later.draft(categoryId: wedding, old: p)!.due,
      DateTime(2026, 12, 1),
    );
    later.day1.text = '5';
    expect(
      later.draft(categoryId: wedding, old: p)!.due,
      DateTime(2026, 12, 5),
    );
    // A new Starts typed: from it.
    later.start.text = '2027.01.10';
    expect(
      later.draft(categoryId: wedding, old: p)!.due,
      DateTime(2027, 1, 20),
    );
    // Emptied: this month, as "This month" says (code review).
    later
      ..start.clear()
      ..day1.text = '1'
      ..day2.text = '15';
    expect(
      later.draft(categoryId: wedding, old: p)!.due,
      DateTime(2026, 11, 1),
    );
    later.dispose();

    // One whose first bill has gone by: emptied or left, it keeps it;
    // other days come from today on, as before.
    final old = on(DateTime(2026, 8, 1))
      ..repeat = PlanRepeat.twice
      ..amount.text = '50000'
      ..day1.text = '1'
      ..day2.text = '15';
    final august = old.draft(categoryId: wedding)!;
    old.dispose();
    final now = on(DateTime(2026, 11, 20))..show(august);
    expect(now.draft(categoryId: wedding, old: august), august);
    now.start.clear();
    expect(now.draft(categoryId: wedding, old: august)!.due, august.due);
    now.day2.text = '25';
    expect(
      now.draft(categoryId: wedding, old: august)!.due,
      DateTime(2026, 11, 25),
    );
    now.dispose();

    // Every month's date carries over as the start while it's ahead; one
    // gone by would bring back months of bills, so Starts stays empty and
    // the date is kept for when Every month is picked again.
    final switched = on(DateTime(2026, 11, 20))
      ..amount.text = '50000'
      ..day1.text = '1'
      ..day2.text = '15'
      ..preset(1, PlanUnit.months)
      ..date.text = '2026.12.05';
    switched.toTwice();
    expect(switched.draft(categoryId: wedding)!.due, DateTime(2026, 12, 15));
    switched
      ..start.clear()
      ..preset(1, PlanUnit.months)
      ..date.text = '2026.09.05'
      ..toTwice();
    expect(switched.start.text, isEmpty);
    expect(switched.draft(categoryId: wedding)!.due, DateTime(2026, 11, 1));
    switched.preset(1, PlanUnit.months);
    expect(switched.typedDate, DateTime(2026, 9, 5));
    switched.dispose();

    // Regular income isn't asked: a look at Twice a month leaves its date,
    // and a date left from another choice is ignored there.
    final pay =
        PlanAnswers(today: DateTime(2026, 11, 20), currency: Currency.mnt)
          ..hasDate = true
          ..preset(2, PlanUnit.weeks)
          ..date.text = '2026.03.06'
          ..amount.text = '50000'
          ..day1.text = '1'
          ..day2.text = '15';
    pay.toTwice();
    expect(pay.start.text, isEmpty);
    expect(pay.missing, isNull);
    expect(pay.draft(categoryId: wedding)!.due, DateTime(2026, 11, 1));
    pay.preset(2, PlanUnit.weeks);
    expect(pay.typedDate, DateTime(2026, 3, 6));
    pay.dispose();
  });

  test('Starts says what bills come before today, and the first bill when '
      'it moves (#356)', () {
    final t = lookupWords(const Locale('en'));
    String say(int v) => formatShort(v, currency: Currency.mnt);
    final a = PlanAnswers(today: DateTime(2026, 11, 20), currency: Currency.mnt)
      ..askStart = true
      ..hasDate = true
      ..repeat = PlanRepeat.twice
      ..amount.text = '50000'
      ..day1.text = '1'
      ..day2.text = '15';
    String? note({CategoryPlan? old}) => a.startNote(
      t,
      a.draft(categoryId: wedding, old: old),
      say,
      old: old,
    );
    // Empty on the 20th: this month's two have gone by.
    expect(
      note(),
      '2 payments, 11.01 to 11.15, are before today, so they show as overdue: '
      '${say(10000000)} in all.',
    );
    a.start.text = '2026.11.10';
    expect(
      note(),
      'The payment on 11.15 is before today, so it shows as overdue: '
      '${say(5000000)}.',
    );
    a.start.text = '2026.12.03';
    expect(note(), 'First payment 12.15');
    a.start.text = '2026.12.01';
    expect(note(), isNull);
    // Opened again on a bill whose first date has gone by: those were
    // seen to, so nothing is said.
    final saved = a.draft(categoryId: wedding)!;
    final b = PlanAnswers(today: DateTime(2027, 2, 2), currency: Currency.mnt)
      ..askStart = true
      ..show(saved);
    expect(
      b.startNote(
        t,
        b.draft(categoryId: wedding, old: saved),
        say,
        old: saved,
      ),
      isNull,
    );
    a.dispose();
    b.dispose();
  });

  test('a late goal marked done asks nothing more, and goes when spent', () {
    final late = DateTime(2027, 1, 10);
    final prefs = {
      ReadyKeys.goal(wedding): 'yes',
      ReadyKeys.goalLate(wedding): 'done',
    };
    final data = ledger(assigned: {9: 300000}, prefs: prefs);
    final g = goalOn(data, late);
    expect(g.finished, isTrue);
    expect(g.asks, 0);
    expect(g.left, 300000);
    final line = monthBudget(data, late).lines[wedding]!;
    expect(line.plan!.finished, isTrue);
    expect(line.short, 0);
    // Spent on the wedding: nothing left to say.
    final spent = spend(data, DateTime(2026, 12, 20), 300000);
    expect(goalsOf(spent, monthBudget(spent, late), late), isEmpty);
  });

  test('a category\'s type comes from its answers (#469)', () {
    final each = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.each,
      amount: 100000,
      start: DateTime(2026, 9),
    );
    expect(typeOf(ledger(), wedding), CategoryType.goal);
    expect(typeOf(ledger(prefs: const {}), wedding), CategoryType.bill);
    expect(typeOf(ledger(plan: each), wedding), CategoryType.dayToDay);
    expect(
      typeOf(
        ledger(
          plan: CategoryPlan(
            categoryId: wedding,
            kind: PlanKind.each,
            amount: 100000,
            start: DateTime(2026, 9),
            spentEach: false,
          ),
        ),
        wedding,
      ),
      CategoryType.fund,
    );
    // No plan: day-to-day, unless it was picked as a fund.
    expect(typeOf(ledger(), opening), CategoryType.dayToDay);
    expect(
      typeOf(ledger(prefs: {BudgetKeys.fund(opening): 'yes'}), opening),
      CategoryType.fund,
    );
    // The Safety net: built up with no plan, as Edit opens it; with a date
    // and the goal mark, still never a goal.
    LedgerData net({CategoryPlan? plan}) => LedgerData(
      accounts: [
        AccountInfo(
          id: wedding,
          name: 'Safety net',
          type: AccountType.expense,
          role: AccountRole.emergencyFund,
        ),
      ],
      txns: const [],
      prefs: {ReadyKeys.goal(wedding): 'yes'},
      plans: [?plan],
      budgetAmounts: const [],
    );
    expect(typeOf(net(), wedding), CategoryType.fund);
    expect(
      typeOf(
        net(
          plan: CategoryPlan(
            categoryId: wedding,
            kind: PlanKind.byDate,
            amount: 1200000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 12, 31),
          ),
        ),
        wedding,
      ),
      CategoryType.bill,
    );
  });

  group('a repeating goal after its date (#425)', () {
    // Christmas, ₮70,000 by 11.01 every year, put in ₮5,834 a month from
    // 2025.11 through 2026.10.
    final christmas = CategoryPlan(
      categoryId: wedding,
      kind: PlanKind.byDate,
      amount: 7000000,
      start: DateTime(2025, 11),
      due: DateTime(2026, 11, 1),
      everyMonths: 12,
    );
    LedgerData xmas({
      List<(DateTime, int)> spends = const [],
      Map<DateTime, int> more = const {},
      String? moved,
      CategoryPlan? plan,
    }) {
      var data = LedgerData(
        accounts: [
          AccountInfo(id: checking, name: 'Checking', type: AccountType.asset),
          AccountInfo(
            id: wedding,
            name: 'Christmas',
            type: AccountType.expense,
          ),
          AccountInfo(id: opening, name: 'Opening', type: AccountType.equity),
        ],
        txns: [
          TxnData(
            id: nextId++,
            date: DateTime(2025, 10),
            entries: [
              EntryData(id: nextId++, accountId: opening, amount: -100000000),
              EntryData(id: nextId++, accountId: checking, amount: 100000000),
            ],
          ),
        ],
        prefs: {
          ReadyKeys.goal(wedding): 'yes',
          ReadyKeys.goalMoved(wedding): ?moved,
        },
        plans: [plan ?? christmas],
        budgetAmounts: [
          for (var m = 0; m < 12; m++)
            BudgetAmount(
              categoryId: wedding,
              date: DateTime(2025, 11 + m),
              amount: 583400,
            ),
          for (final MapEntry(key: d, value: v) in more.entries)
            BudgetAmount(categoryId: wedding, date: d, amount: v),
        ],
      );
      for (final (day, amount) in spends) {
        data = spend(data, day, amount);
      }
      return data;
    }

    PlanLine line(LedgerData d, DateTime today) =>
        monthBudget(d, today).lines[wedding]!.plan!;

    test('money left from this one is kept apart from the next one\'s', () {
      final d = xmas(
        spends: [
          (DateTime(2026, 10, 25), 2000000),
          (DateTime(2026, 11, 20), 4500000),
        ],
      );
      final dec = line(d, DateTime(2026, 12, 15));
      expect(dec.goalLeft, 500800);
      expect(dec.goalLeftOf, DateTime(2026, 11, 1));
      expect(dec.toward, 0);
      expect(dec.planned, 583400);
      // Spent in December: from this one's first.
      final spentDec = spend(d, DateTime(2026, 12, 10), 300000);
      expect(line(spentDec, DateTime(2026, 12, 15)).goalLeft, 200800);
      expect(line(spentDec, DateTime(2026, 12, 15)).toward, 0);
      // Assigned in December: the next one's.
      final put = xmas(
        spends: [
          (DateTime(2026, 10, 25), 2000000),
          (DateTime(2026, 11, 20), 4500000),
        ],
        more: {DateTime(2026, 12): 583400},
      );
      expect(line(put, DateTime(2026, 12, 15)).goalLeft, 500800);
      expect(line(put, DateTime(2026, 12, 15)).toward, 583400);
      // The next date gone by: what was never spent is that one's now.
      final later = line(d, DateTime(2027, 12, 15));
      expect(later.goalLeftOf, DateTime(2027, 11, 1));
      expect(later.goalLeft, 500800);
    });

    test('"I\'m done spending" counts what\'s left toward the next one, '
        'and the part is worked out again', () {
      final spends = [
        (DateTime(2026, 10, 25), 2000000),
        (DateTime(2026, 11, 20), 4500000),
      ];
      final done = xmas(
        spends: spends,
        moved: goalMovedValue(
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 16),
          500800,
        ),
      );
      final dec = line(done, DateTime(2026, 12, 16));
      expect(dec.goalLeft, 0);
      expect(dec.goalLeftOf, isNull);
      expect(dec.toward, 500800);
      // ₮64,992 over the twelve months to 2027.11.01, rounded up.
      expect(dec.planned, 541600);
      // Nothing more spent after: January keeps it, and isn't behind for
      // December's.
      final jan = line(
        xmas(
          spends: spends,
          more: {DateTime(2026, 12): 541600},
          moved: goalMovedValue(
            DateTime(2026, 11, 1),
            DateTime(2026, 12, 16),
            500800,
          ),
        ),
        DateTime(2027, 1, 10),
      );
      expect(jan.toward, 500800 + 541600);
      expect(jan.overdue, 0);
      // One that names an earlier date gone by means nothing.
      final old = xmas(
        spends: spends,
        moved: goalMovedValue(
          DateTime(2025, 11, 1),
          DateTime(2025, 12, 16),
          500800,
        ),
      );
      expect(line(old, DateTime(2026, 12, 16)).goalLeft, 500800);
    });

    test('spending past this one\'s money comes out of the next one\'s', () {
      final d = xmas(
        spends: [
          (DateTime(2026, 10, 25), 2000000),
          (DateTime(2026, 11, 20), 4500000),
          (DateTime(2026, 12, 10), 1300800),
        ],
      );
      final dec = line(d, DateTime(2026, 12, 15));
      expect(dec.goalLeft, 0);
      expect(dec.overrun, 800000);
      expect(dec.goalLeftOf, DateTime(2026, 11, 1));
      expect(dec.toward, -800000);
      // ₮78,000 over twelve months; was ₮5,834.
      expect(dec.planned, 650000);
      expect(dec.wasEach, 583400);
      // January: the new amount, not marked again, not behind for it.
      final jan = line(
        xmas(
          spends: [
            (DateTime(2026, 10, 25), 2000000),
            (DateTime(2026, 11, 20), 4500000),
            (DateTime(2026, 12, 10), 1300800),
          ],
          more: {DateTime(2026, 12): 650000},
        ),
        DateTime(2027, 1, 10),
      );
      expect(jan.wasEach, isNull);
      expect(jan.overdue, 0);
      expect(jan.planned, 650000);
      // Presents for next year bought in February aren't spending past
      // this one's: what's saved stays.
      final early = line(
        spend(
          xmas(
            spends: [
              (DateTime(2026, 10, 25), 2000000),
              (DateTime(2026, 11, 20), 4500000),
              (DateTime(2026, 12, 10), 1300800),
            ],
            more: {
              DateTime(2026, 12): 650000,
              DateTime(2027, 1): 650000,
              DateTime(2027, 2): 650000,
            },
          ),
          DateTime(2027, 2, 14),
          400000,
        ),
        DateTime(2027, 2, 20),
      );
      expect(early.overrun, 800000);
      expect(early.toward, 650000 * 3 - 800000);
      expect(early.wasEach, isNull);
    });

    test('changed in the month after its date: what is still bought for '
        'that one isn\'t saved for the next', () {
      final changed = CategoryPlan(
        categoryId: wedding,
        kind: PlanKind.byDate,
        amount: 7000000,
        start: DateTime(2026, 12, 3),
        due: DateTime(2026, 11, 1),
        everyMonths: 12,
      );
      // ₮70,008 held, all spent in November, then ₮4,000 more in December
      // and covered.
      final d = xmas(
        plan: changed,
        spends: [
          (DateTime(2026, 11, 20), 583400 * 12),
          (DateTime(2026, 12, 10), 400000),
        ],
        more: {DateTime(2026, 12): 400000},
      );
      expect(line(d, DateTime(2026, 12, 15)).toward, 0);
      expect(line(d, DateTime(2027, 1, 10)).planned, 636400);
    });

    final spent2026 = [
      (DateTime(2026, 10, 25), 2000000),
      (DateTime(2026, 11, 20), 4500000),
    ];

    test('a leftover never moved doesn\'t make next year\'s early presents '
        'run over (code review)', () {
      final d = xmas(
        spends: [...spent2026, (DateTime(2027, 10, 5), 3000000)],
        more: {for (var m = 12; m <= 21; m++) DateTime(2026, m): 583400},
      );
      final oct = line(d, DateTime(2027, 10, 15));
      expect(oct.overrun, 0);
      expect(oct.wasEach, isNull);
      expect(oct.goalLeft, 0);
      expect(oct.goalShown, isFalse);
    });

    test('spending after "I\'m done" doesn\'t take from what moved', () {
      final d = xmas(
        spends: [...spent2026, (DateTime(2026, 12, 20), 700000)],
        moved: goalMovedValue(
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 5),
          500800,
        ),
      );
      final dec = line(d, DateTime(2026, 12, 22));
      expect(dec.toward, 500800);
      expect(dec.overrun, 0);
      // The goal's date edited since: still done.
      final edited = xmas(
        spends: spent2026,
        moved: goalMovedValue(
          DateTime(2026, 10, 31),
          DateTime(2026, 12, 5),
          500800,
        ),
      );
      expect(line(edited, DateTime(2026, 12, 22)).toward, 500800);
    });

    test('the month after "I\'m done" is behind by the part it asked', () {
      final d = xmas(
        spends: spent2026,
        moved: goalMovedValue(
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 16),
          500800,
        ),
      );
      expect(line(d, DateTime(2027, 1, 10)).overdue, 541600);
    });

    test('run out in December, more spent in January before anything went '
        'toward next year: that ran over too', () {
      final d = xmas(
        spends: [
          ...spent2026,
          (DateTime(2026, 12, 10), 500800),
          (DateTime(2027, 1, 5), 200000),
        ],
      );
      final jan = line(d, DateTime(2027, 1, 10));
      expect(jan.overrun, 200000);
      expect(jan.wasEach, isNotNull);
      expect(jan.goalShown, isTrue);
    });

    test('what ran over isn\'t asked for at once: only the new part', () {
      final d = xmas(spends: [...spent2026, (DateTime(2026, 12, 10), 1300800)]);
      final day = DateTime(2026, 12, 15);
      final b = monthBudget(d, day);
      expect(needOf(d, b, wedding, finished: false, ahead: false), 650000);
    });

    test('moving money out takes it from this one\'s first', () {
      final d = xmas(
        spends: [
          (DateTime(2026, 10, 25), 2000000),
          (DateTime(2026, 11, 20), 4500000),
        ],
        more: {DateTime(2026, 12): -300000},
      );
      final dec = line(d, DateTime(2026, 12, 15));
      expect(dec.goalLeft, 200800);
      expect(dec.toward, 0);
    });
  });

  test('a row’s color: gold is short of its part, green has it, and a '
      'category with no plan says nothing (#856)', () {
    final today = DateTime(2026, 9, 16);
    RowTone tone(LedgerData data, {bool finished = false}) =>
        toneOf(data, monthBudget(data, today), wedding, finished: finished);
    int? asked(LedgerData data) => askedOf(monthBudget(data, today), wedding);

    expect(tone(ledger()), RowTone.short);
    expect(asked(ledger()), 300000);
    // Some of a goal's part is in: still short of it.
    expect(tone(ledger(assigned: {9: 100000})), RowTone.short);
    expect(tone(ledger(assigned: {9: 300000})), RowTone.enough);
    expect(tone(ledger(assigned: {9: 500000})), RowTone.enough);
    // A period that is over asks nothing back.
    expect(tone(ledger(assigned: {9: 100000}), finished: true), RowTone.plain);

    LedgerData everyMonth(Map<int, int> assigned) => ledger(
      assigned: assigned,
      prefs: const {},
      plan: CategoryPlan(
        categoryId: wedding,
        kind: PlanKind.each,
        amount: 300000,
        start: DateTime(2026, 9),
      ),
    );
    // As needed: gold with nothing in, and with some in it asks no more.
    expect(tone(everyMonth({})), RowTone.short);
    expect(tone(everyMonth({9: 100000})), RowTone.plain);
    expect(asked(everyMonth({9: 100000})), 300000);
    expect(tone(everyMonth({9: 300000})), RowTone.enough);
  });

  test('what is set aside: never more than is there, green only when it is '
      'all there (#856)', () {
    ({int amount, RowTone tone}) aside(
      int left, {
      int ready = 500,
      int toward = 500,
      bool payment = true,
      RowTone tone = RowTone.enough,
      DateTime? unpaid,
    }) => asideOf(
      (ready: ready, whole: 1000, unpaid: unpaid),
      left: left,
      toward: toward,
      payment: payment,
      tone: tone,
    );
    expect(aside(500), (amount: 500, tone: RowTone.enough));
    // Money spent out of a payment's: its part went in, and it's short.
    expect(aside(200, ready: 200), (amount: 200, tone: RowTone.plain));
    // An entry still waiting on the phone, which `ready` doesn't know of.
    expect(aside(0), (amount: 0, tone: RowTone.plain));
    // The last payment, not made yet, is all here though this part isn't.
    expect(
      aside(
        1000,
        ready: 1000,
        tone: RowTone.short,
        unpaid: DateTime(2026, 8, 20),
      ),
      (amount: 1000, tone: RowTone.enough),
    );
    // A goal some of which is bought: what's still there, on track.
    expect(aside(300, payment: false), (amount: 300, tone: RowTone.enough));
    expect(aside(-50, payment: false).amount, 0);

    // Overspent past its part: the rest alone wouldn't put it right.
    expect(restOf(part: 200, over: 350), 350);
    expect(restOf(part: 200, over: -100), 200);
  });

  test('the bar of what is left to spend: whole, part, empty, or none '
      '(owner, 2026-12-25)', () {
    ({LeftTone tone, double share})? bar(
      int left,
      int had, {
      bool asked = true,
      bool ahead = false,
    }) => leftBarOf(left: left, had: had, asked: asked, ahead: ahead);
    expect(bar(100, 100), (tone: LeftTone.all, share: 1.0));
    expect(bar(120, 100), (tone: LeftTone.all, share: 1.0));
    expect(bar(25, 100), (tone: LeftTone.some, share: 0.25));
    expect(bar(0, 100), (tone: LeftTone.none, share: 0.0));
    expect(bar(-30, 100), (tone: LeftTone.none, share: 0.0));
    // Planned, and nothing assigned yet: there is nothing to spend.
    expect(bar(0, 0), (tone: LeftTone.none, share: 0.0));
    expect(bar(0, 0, asked: false), isNull);
    // Past this paycheck's part, but the month's money covers it (#468).
    expect(bar(-30, 100, ahead: true), (tone: LeftTone.ahead, share: 0.0));
  });
}
