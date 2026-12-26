// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/budget.dart'
    show BudgetKeys, CategoryType, Importance;
import 'package:betterbudget/domain/budget_amounts.dart';
import 'package:betterbudget/domain/ledger.dart'
    show
        AccountInfo,
        AccountType,
        dateKey,
        Cleared,
        CategoryPlan,
        LedgerData,
        PlanKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show PayRule, noRegularPayKey;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/readiness.dart' show ReadyKeys;
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/category_types.dart' show TypeCards;
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('Every payday is not offered', (tester) async {
    final data = (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      final payroll = await db.addAccount(
        name: 'Payroll',
        type: AccountType.asset,
      );
      await db.savePaySchedule(
        accountId: payroll,
        amount: 105000000,
        rule: PayRule.monthly,
        day1: 25,
        name: 'Salary',
        today: phoneNow,
      );
      final data = await db.loadLedger();
      await db.close();
      return data;
    }))!;
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    final add = find.byKey(const ValueKey('budget-new-category'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    final payday = find.textContaining('payday');
    for (final type in [CategoryType.bill, CategoryType.goal]) {
      await pickType(tester, type);
      await scrollTo(tester, const ValueKey('plan-repeat'));
      await tester.tap(find.byKey(const ValueKey('plan-repeat')));
      await tester.pumpAndSettle();
      expect(payday, findsNothing);
      await tester.tap(find.text('Every year').last);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the sum\'s Income line opens a page of the period\'s paydays by '
      'date, each came, still to come or didn\'t come (#528)', (tester) async {
    final data = (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      // New accounts, so the demo's own income rows tie to neither pay.
      final payroll = await db.addAccount(
        name: 'Payroll',
        type: AccountType.asset,
      );
      final bank = await db.addAccount(
        name: 'Support',
        type: AccountType.asset,
      );
      final job = await db.savePaySchedule(
        accountId: payroll,
        amount: 105000000,
        rule: PayRule.twiceMonthly,
        day1: 25,
        day2: 10,
        name: 'Jenny’s job',
        today: phoneNow,
      );
      final support = await db.savePaySchedule(
        accountId: bank,
        amount: 40000000,
        rule: PayRule.monthly,
        day1: 5,
        name: 'Child support',
        today: phoneNow,
      );
      final income = await db.incomeCategory();
      await db.postTransaction(
        date: DateTime(2026, 10, 5),
        payScheduleId: support.after.id,
        lines: [
          (accountId: bank, amount: 40000000, cleared: Cleared.cleared),
          (accountId: income, amount: -40000000, cleared: Cleared.cleared),
        ],
      );
      expect(job.after.id, isNot(support.after.id));
      final data = await db.loadLedger();
      await db.close();
      return data;
    }))!;
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-income-open')));
    await tester.pumpAndSettle();
    expect(find.text('Income in October'), findsOneWidget);
    expect(find.byKey(const ValueKey('income-page')), findsOneWidget);
    // Child support came on the 5th; Jenny's job is paid on the 9th (the
    // 10th is a Saturday) and the 23rd, both still ahead on the 7th.
    final rows = [
      for (final k in [
        '10-5-Child support',
        '10-9-Jenny’s job',
        '10-23-Jenny’s job',
      ])
        find.byKey(ValueKey('payday-$k')),
    ];
    for (final r in rows) {
      expect(r, findsOneWidget);
    }
    expect(
      find.descendant(of: rows[0], matching: find.text('came')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rows[1], matching: find.text('still to come')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(rows[0]).dy,
      lessThan(tester.getTopLeft(rows[1]).dy),
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_income.png'),
    );
    // Back to Budget.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sum-line')), findsOneWidget);
  }, tags: 'picture');

  testWidgets('Add regular income on the Income page saves the pay form into '
      'the ledger, Edit changes it, Stop asks first, each with Undo (#528)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-income-open')));
    await tester.pumpAndSettle();
    // None yet: Add your regular income, and the way to say there is none.
    expect(find.byKey(const ValueKey('income-no-pay')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('income-no-pay')));
    await settle();
    expect(data.prefs[noRegularPayKey], '1');
    expect(find.text('Ask me again'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.prefs[noRegularPayKey], isNull);
    await tester.tap(find.byKey(const ValueKey('income-add-pay')));
    await tester.pumpAndSettle();
    // Save with nothing typed: said above Save, and the name takes the cursor.
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await tester.pumpAndSettle();
    expect(find.text('Type a name.'), findsOneWidget);
    expect(data.paySchedules, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('pay-name')),
      'Jenny’s job',
    );
    await tester.enterText(find.byKey(const ValueKey('pay-amount')), '1050000');
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('pay-page')),
      const Offset(0, 800),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_pay.png'),
    );
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await settle();
    expect(data.paySchedules, hasLength(1));
    final pay = data.paySchedules.single;
    expect(
      (pay.name, pay.amount, pay.rule),
      ('Jenny’s job', 105000000, PayRule.monthly),
    );
    expect(find.byKey(const ValueKey('pay-done')), findsOneWidget);
    expect(find.byKey(ValueKey('regular-${pay.id}')), findsOneWidget);
    // Undo takes it back out.
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.paySchedules, isEmpty);
    await tester.tap(find.byKey(const ValueKey('income-add-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pay-name')),
      'Jenny’s job',
    );
    await tester.enterText(find.byKey(const ValueKey('pay-amount')), '1050000');
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await settle();
    final id = data.paySchedules.single.id;

    // Edit: the form opens filled in, and leaving it changed asks first.
    await tester.tap(find.byKey(ValueKey('edit-pay-$id')));
    await tester.pumpAndSettle();
    expect(find.text('1,050,000'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('pay-amount')), '1200000');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pay-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pay-leave-ask')), findsOneWidget);
    await drawing(tester, 'phone_pay_leave_ask');
    await tester.tap(find.byKey(const ValueKey('pay-keep-editing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pay-page')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await settle();
    expect(data.paySchedules.single.amount, 120000000);

    // Stop: asked first, with this income's own figures, then goes ahead.
    await tester.tap(find.byKey(ValueKey('edit-pay-$id')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pay-stop')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('pay-stop')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stop-pay-ask')), findsOneWidget);
    await drawing(tester, 'phone_pay_stop_ask');
    expect(find.textContaining('Jenny’s job stops.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stop-pay-cancel')));
    await tester.pumpAndSettle();
    expect(data.paySchedules, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('pay-stop')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stop-pay-confirm')));
    await settle();
    expect(data.paySchedules, isEmpty);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.paySchedules, hasLength(1));
  }, tags: 'picture');

  testWidgets('First payday moved later asks about the paychecks still '
      'waiting before it (#923)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int pay;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final into = (await db.loadLedger()).openAccounts.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      pay = (await db.savePaySchedule(
        accountId: into.id,
        name: 'Altan Gadas',
        amount: 200000000,
        rule: PayRule.monthly,
        day1: 25,
        anchor: DateTime(2026, 9, 25),
        today: DateTime(2026, 9, 20),
      )).after.id;
      await db.ensurePaydays(phoneNow);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    List<DateTime> waiting() => [
      for (final t in data.txns)
        if (t.scheduled && t.payScheduleId == pay) t.date,
    ]..sort();
    // October's falls on a Sunday, and comes the Friday before.
    final old = [DateTime(2026, 9, 25), DateTime(2026, 10, 23)];
    expect(waiting(), old);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sum-income-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('edit-pay-$pay')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('pay-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pay-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await tester.pumpAndSettle();
    expect(find.text('Remove the paychecks before 11.25?'), findsOneWidget);
    await drawing(tester, 'phone_old_paychecks');
    await tester.tap(find.byKey(const ValueKey('old-paychecks-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pay-page')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pay-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('old-paychecks-remove')));
    await settle();
    expect(waiting(), [DateTime(2026, 11, 25)]);
    expect(find.textContaining('2 paychecks removed. The next'), findsOne);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(waiting(), old);
  });

  testWidgets('a category that began the period overspent says so on its '
      'assigned line (#885)', (tester) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(
            id: 'f',
            name: 'Fuel',
            leftMinor: 0,
            fromBeforeMinor: -5000000,
            assignedMinor: 7000000,
            spentMinor: 2000000,
            hadMinor: 2000000,
          ),
          PhoneCategory(
            id: 'g',
            name: 'Gifts',
            leftMinor: 5000000,
            fromBeforeMinor: 5000000,
            hadMinor: 5000000,
          ),
          // Nothing since: Available says the same amount by itself.
          PhoneCategory(
            id: 'h',
            name: 'Health',
            leftMinor: -3000000,
            fromBeforeMinor: -3000000,
            hadMinor: -3000000,
          ),
        ],
      ),
    );
    await toBudget(tester);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('beside-assigned-f'))).data,
      'started ${formatGlance(-5000000)}',
    );
    expect(find.byKey(const ValueKey('beside-assigned-g')), findsNothing);
    expect(find.byKey(const ValueKey('beside-assigned-h')), findsNothing);
  });

  testWidgets('a reconcile adjustment is a line in the sum (#902)', (
    tester,
  ) async {
    final data = (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final bank = (await db.loadLedger()).accounts.values.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final cleared = (await db.loadLedger()).summaryFor(bank.id).cleared;
      final food = (await db.loadLedger()).categories.firstWhere(
        (c) => c.name == 'Groceries',
      );
      await db.setBudgetAmount(
        food.id,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        60000000,
      );
      await db.reconcile(
        accountId: bank.id,
        statementDate: phoneNow,
        today: phoneNow,
        balance: cleared - 20000000,
        adjust: true,
      );
      final data = await db.loadLedger();
      await db.close();
      return data;
    }))!;
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    expect(find.text('Balance adjustments'), findsOneWidget);
    expect(find.text('₮200,000'), findsOneWidget);
  });

  testWidgets('Budget opens with the sum, the computer\'s terms with their '
      'signs, above the step and the categories (#528)', (tester) async {
    final (data, _) = await stepLedger(tester);
    final snapshot = snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    await pumpPhone(tester, snapshot: snapshot);
    await toBudget(tester);
    final sum = find.byKey(const ValueKey('budget-sum'));
    // One line until it's opened (#856).
    expect(sum, findsNothing);
    expect(find.byKey(const ValueKey('sum-line-amount')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sum-line')));
    await tester.pumpAndSettle();
    expect(sum, findsOneWidget);
    expect(
      tester.getTopLeft(sum).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('step-band'))).dy),
    );
    expect(find.text('Income'), findsWidgets);
    final pool = snapshot.sums.first.pool;
    final terms = snapshot.sums.first;
    expect(
      pool.income +
          pool.toCome +
          pool.fromBefore +
          pool.hadBefore +
          pool.added +
          pool.exchanged -
          terms.given -
          terms.aside -
          terms.overspent -
          pool.loose,
      pool.notAssigned,
    );
    expect(
      find.descendant(
        of: sum,
        matching: find.byKey(
          ValueKey(terms.over ? 'assigned-over' : 'not-assigned'),
        ),
      ),
      findsOneWidget,
    );
    // Under the result, the computer's line: what went out this period
    // (#668).
    final spent = find.descendant(
      of: sum,
      matching: find.byKey(const ValueKey('sum-spent')),
    );
    expect(terms.spent, greaterThan(0));
    const month = 'October';
    final loose = formatShort(pool.loose);
    expect(
      tester.widget<Text>(spent).data,
      pool.loose > 0
          ? 'Spent in $month: ${formatShort(terms.spent)}, $loose of it not '
                'yet in a category'
          : 'Spent in $month: ${formatShort(terms.spent)}',
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_budget_sum.png'),
    );
  }, tags: 'picture');

  testWidgets('Budget is in the computer\'s sections: As needed, Recurring '
      'payments, Savings goals, Saved', (tester) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: [
          PhoneCategory(
            id: 's',
            name: 'Safety net',
            leftMinor: 50000000,
            // Given a date on the phone: still under Saved, and what it asks
            // is not a recurring payment's.
            type: CategoryType.bill,
            saved: true,
            due: DateTime(2026, 12, 1),
            plannedMinor: 10000000,
          ),
          PhoneCategory(
            id: 'w',
            name: 'Wedding',
            leftMinor: 10000000,
            type: CategoryType.goal,
            goal: true,
            behind: true,
            due: DateTime(2027, 6, 1),
          ),
          PhoneCategory(
            id: 'x',
            name: 'Christmas',
            leftMinor: 45000000,
            type: CategoryType.goal,
            goal: true,
            due: DateTime(2026, 12, 20),
          ),
          PhoneCategory(
            id: 'l',
            name: 'Laptop',
            leftMinor: 20000000,
            type: CategoryType.goal,
            goal: true,
            due: DateTime(2026, 11, 20),
          ),
          PhoneCategory(
            id: 'r',
            name: 'Rent',
            leftMinor: 90000000,
            type: CategoryType.bill,
            due: DateTime(2026, 10, 20),
          ),
          const PhoneCategory(
            id: 'c',
            name: 'Car repairs',
            leftMinor: 30000000,
            type: CategoryType.fund,
          ),
          const PhoneCategory(
            id: 'e',
            name: 'Eating out',
            leftMinor: 4000000,
            group: 'Food',
          ),
          const PhoneCategory(id: 'g', name: 'Groceries', leftMinor: 12000000),
        ],
      ),
    );
    await toBudget(tester);
    const order = [
      'As needed',
      'Car repairs',
      'Groceries',
      'Food',
      'Eating out',
      '+ New category',
      'Recurring payments',
      'Rent',
      'Savings goals',
      'Wedding',
      'Laptop',
      'Christmas',
      'Saved',
      'Safety net',
    ];
    // Read while scrolling: the list builds only what is near the screen.
    final seen = <String>[];
    void look() {
      final here = [
        for (final name in order)
          if (find.text(name).evaluate().isNotEmpty)
            (tester.getTopLeft(find.text(name).first).dy, name),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      for (final (_, name) in here) {
        if (!seen.contains(name)) seen.add(name);
      }
    }

    look();
    expect(find.byKey(const ValueKey('recurring-to-set-aside')), findsNothing);
    await expectLater(
      find.byType(PhoneHome),
      matchesGoldenFile('goldens/phone_budget_sections.png'),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    look();
    expect(seen, order);
  }, tags: 'picture');

  testWidgets('a category on Budget opens where it is, with its figures', (
    tester,
  ) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(
            id: 'g',
            name: 'Groceries',
            leftMinor: 14800000,
            assignedMinor: 20000000,
            spentMinor: 5200000,
          ),
          PhoneCategory(id: 't', name: 'Transport', leftMinor: 100000),
        ],
      ),
    );
    await toBudget(tester);
    expect(find.text('Add a transaction'), findsNothing);
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-assigned-g')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('open-assigned-g'))).data,
      '₮200,000.00',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('open-spent-g'))).data,
      '₮52,000.00',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('open-left-g'))).data,
      '₮148,000.00',
    );
    // One at a time; a second tap closes it.
    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-row-g')), findsNothing);
    expect(find.byKey(const ValueKey('open-row-t')), findsOneWidget);
    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    expect(find.text('Add a transaction'), findsNothing);
  });

  testWidgets('an opened category says what it brought in from the month '
      'before, over Assigned, so it adds up (#672)', (tester) async {
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: DateTime(2026, 10, 7, 8, 10),
        beforeMonth: 9,
        accounts: const [
          PhoneAccount(id: 'a', name: 'TDB Checking', balanceMinor: 0),
        ],
        categories: const [
          PhoneCategory(
            id: 't',
            name: 'Transport',
            leftMinor: -3000000,
            assignedMinor: 70000000,
            spentMinor: 70000000,
            fromBeforeMinor: -3000000,
          ),
          PhoneCategory(
            id: 'g',
            name: 'Groceries',
            leftMinor: 14800000,
            assignedMinor: 20000000,
            spentMinor: 5200000,
          ),
        ],
      ),
    );
    await toBudget(tester);
    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    final from = find.byKey(const ValueKey('open-from-t'));
    expect(tester.widget<Text>(from).data, '−₮30,000.00');
    expect(tester.widget<Text>(from).style!.color, Mid.coral);
    expect(find.text('From September'), findsOneWidget);
    // Over Assigned, as the computer's column stands before it.
    expect(
      tester.getTopLeft(from).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('open-assigned-t'))).dy,
      ),
    );
    // A category that brought nothing in has no such line.
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-from-g')), findsNothing);
    expect(find.text('From September'), findsNothing);
  });

  testWidgets('a category on Budget takes an Assigned amount, Fill '
      'category and Clear Assigned, each with Undo (#528)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      await db.setCategoryPlan(
        groceries,
        CategoryPlan(
          categoryId: groceries,
          kind: PlanKind.each,
          amount: 30000000,
          start: DateTime(2026, 10),
        ),
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    int assigned() => snapshotOf(
      data,
      today: phoneNow,
      madeAt: phoneNow,
    ).categories.firstWhere((c) => c.id == '$groceries').assignedMinor;
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    // Below the fold, past the sum and the step band: built once scrolled to.
    await tester.dragUntilVisible(
      find.text('Groceries'),
      find.byKey(const ValueKey('step-band')),
      const Offset(0, -100),
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Groceries')),
      alignment: 0.2,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    final before = assigned();
    // A typed amount, kept when the keyboard's Done is pressed.
    await tester.enterText(
      find.byKey(ValueKey('open-assigned-field-$groceries')),
      '123456',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    expect(assigned(), 12345600);
    expect(find.byKey(const ValueKey('assign-done')), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(assigned(), before);
    // Fill category sets it to its plan's amount, Undo undoes it.
    await tester.tap(find.byKey(ValueKey('open-planned-$groceries')));
    await settle();
    expect(assigned(), 30000000);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(assigned(), before);
    // Typed again, then Clear Assigned takes it to nothing; Undo puts it back.
    await tester.enterText(
      find.byKey(ValueKey('open-assigned-field-$groceries')),
      '123456',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    await tester.tap(find.byKey(ValueKey('open-clear-$groceries')));
    await settle();
    expect(assigned(), 0);
    expect(find.text('Cleared Groceries’s Assigned'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(assigned(), 12345600);
  });

  testWidgets('an overspent row with nothing left to assign has the button '
      'that covers it (#871)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int id;
    final oct = DateTime(2026, 10), octEnd = DateTime(2026, 10, 31);
    PhoneSnapshot now() => snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    int left() => now().sums.first.pool.notAssigned;
    PhoneCategory category() =>
        now().categories.firstWhere((c) => c.id == '$id');
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      await db.setPreference(BudgetKeys.began, '2026-10-01');
      data = await db.loadLedger();
      int named(String name) =>
          data.accounts.values.firstWhere((a) => a.name == name).id;
      id = named('Phone & internet');
      // ₮50,000 a month, ₮30,000 of it spent and nothing assigned.
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.each,
          amount: 5000000,
          start: oct,
        ),
      );
      for (final c in now().categories) {
        if (c.id == '$id' || c.leftMinor >= 0) continue;
        await db.setBudgetAmount(
          int.parse(c.id),
          oct,
          octEnd,
          c.assignedMinor - c.leftMinor,
        );
      }
      data = await db.loadLedger();
      // Clothing takes all there is.
      await db.setBudgetAmount(named('Clothing'), oct, octEnd, left());
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    expect(left(), 0);
    expect(category().leftMinor, -3000000);
    final store = await pumpPhone(tester, snapshot: now());
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    final row = find.text('Phone & internet');
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.textContaining('to be on track'), findsNothing);
    expect(find.byKey(ValueKey('open-assign-limit-$id')), findsNothing);
    expect(
      find.text('Covers what was overspent. ₮0 is still left to assign.'),
      findsOneWidget,
    );
    expect(find.text('Assign ₮30,000'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('open-planned-$id')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(category().leftMinor, 0);
    expect(left(), 0);
  });

  testWidgets('Assign in an opened row stops at what is left to assign, and '
      'says so (#858)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int trip, groceries;
    final oct = DateTime(2026, 10), octEnd = DateTime(2026, 10, 31);
    PhoneSnapshot now() => snapshotOf(data, today: phoneNow, madeAt: phoneNow);
    int left() => now().sums.first.pool.notAssigned;
    int assigned(int id) =>
        now().categories.firstWhere((c) => c.id == '$id').assignedMinor;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      await db.setPreference(BudgetKeys.began, '2026-10-01');
      trip = await db.createCategory('Trip');
      await db.setPreference(ReadyKeys.goal(trip), 'yes');
      await db.setCategoryPlan(
        trip,
        CategoryPlan(
          categoryId: trip,
          kind: PlanKind.byDate,
          amount: 60000000,
          start: oct,
          due: DateTime(2026, 12, 25),
        ),
      );
      data = await db.loadLedger();
      // Groceries takes all but ₮20,000: twice, since the first covers
      // what it overspent.
      for (var i = 0; i < 2; i++) {
        await db.setBudgetAmount(
          groceries,
          oct,
          octEnd,
          assigned(groceries) + left() - 2000000,
        );
        data = await db.loadLedger();
      }
    });
    addTearDown(() => tester.runAsync(db.close));
    expect(left(), 2000000);
    final store = await pumpPhone(tester, snapshot: now());
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.text('Trip'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Trip')),
      alignment: 0.2,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    expect(
      find.text('Assign an additional ₮200,000 to be on track'),
      findsOneWidget,
    );
    expect(find.text('Only ₮20,000 is left to assign'), findsOneWidget);
    expect(find.text('Assign ₮20,000'), findsOneWidget);
    await Scrollable.ensureVisible(
      tester.element(find.byKey(ValueKey('open-planned-$trip'))),
      alignment: 0.7,
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_budget_only_left.png'),
    );
    await tester.tap(find.byKey(ValueKey('open-planned-$trip')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(assigned(trip), 2000000);
    expect(left(), 0);
    // None left: it says so, and there's no button.
    expect(find.text('Nothing is left to assign'), findsOneWidget);
    expect(find.byKey(ValueKey('open-planned-$trip')), findsNothing);
  }, tags: 'picture');

  testWidgets('Move money on a Budget row moves between two categories or '
      'back to Not assigned, warns past what is there, and Undo takes it back '
      '(#528)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries, other;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final cats = data.accounts.values.where((a) => a.isCategory).toList();
      groceries = cats.firstWhere((a) => a.name == 'Groceries').id;
      other = cats.firstWhere((a) => a.id != groceries && !a.isIncome).id;
      await db.setBudgetAmount(
        groceries,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        30000000,
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    int assigned(int id) => snapshotOf(
      data,
      today: phoneNow,
      madeAt: phoneNow,
    ).categories.firstWhere((c) => c.id == '$id').assignedMinor;
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.text('Groceries'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-move-$groceries')));
    await tester.pumpAndSettle();
    // Out of Groceries into another category: one tap on its line.
    await tester.tap(find.byKey(const ValueKey('move-out')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('move-amount')), '1000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-warning')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('move-choice-$other')),
        matching: find.textContaining('then'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(ValueKey('move-choice-$other')));
    await tester.tap(find.byKey(ValueKey('move-choice-$other')));
    await settle();
    expect(assigned(groceries), 29900000);
    expect(assigned(other), 100000);
    expect(find.byKey(const ValueKey('move-done')), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(assigned(groceries), 30000000);
    expect(assigned(other), 0);
    // More than it has: said first, and Move still goes ahead.
    await tester.tap(find.byKey(ValueKey('open-move-$groceries')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('move-out')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('move-amount')),
      '999999999',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-warning')), findsOneWidget);
    // Cancel closes it, and nothing moves.
    await tester.tap(find.byKey(const ValueKey('move-cancel')));
    await tester.pumpAndSettle();
    expect(assigned(groceries), 30000000);
  });

  testWidgets('a payment on Budget says how much is set aside, a '
      'row that needs money asks on the row, and the move sheet moves money '
      'with one tap (#774)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int rent, dining;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final checking = data.balanceSheetAccounts.first.id;
      rent = await db.createCategory('Rent');
      await db.setCategoryPlan(
        rent,
        CategoryPlan(
          categoryId: rent,
          kind: PlanKind.byDate,
          amount: 150000000,
          start: DateTime(2026, 9, 1),
          due: DateTime(2026, 11, 20),
          everyMonths: 3,
          paidFrom: checking,
        ),
      );
      await db.ensurePlanBills(phoneNow, only: rent);
      await db.setBudgetAmount(
        rent,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        50000000,
      );
      data = await db.loadLedger();
      dining = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Dining out')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    final rentRow = store.categories.firstWhere((c) => c.id == '$rent');
    expect(rentRow.ready, isNotNull);
    expect(rentRow.ready!.whole, 150000000);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('amount-$rent')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(ValueKey('amount-$rent')))
          .textSpan!
          .toPlainText(),
      '₮500,000 of ₮1,500,000',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_budget_ready.png'),
    );
    // Rent has ₮500,000 in and still wants the rest of its part, but
    // Not assigned covers it, so the row says nothing (owner, 2026-12-24:
    // an Assign link "clutters things up"). Tapped open, it has Assign
    // what's planned.
    final rentNeed = rentRow.needMinor;
    expect(rentNeed, greaterThan(0));
    expect(find.byKey(ValueKey('ask-$rent')), findsNothing);
    expect(find.textContaining('Assign ₮'), findsNothing);
    int assigned(int id) => snapshotOf(
      data,
      today: phoneNow,
      madeAt: phoneNow,
    ).categories.firstWhere((c) => c.id == '$id').assignedMinor;
    await tester.tap(find.text('Rent').first);
    await tester.pumpAndSettle();
    final rest = formatGlance(rentNeed, up: true);
    expect(
      find.text('Assign an additional $rest to be on track'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.byKey(ValueKey('open-planned-$rent')));
    // The difference, not the whole part (#856).
    expect(
      find.descendant(
        of: find.byKey(ValueKey('open-planned-$rent')),
        matching: find.text('Assign $rest'),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    // From inside the field: leaving it afterwards doesn't write its old
    // amount back.
    await tester.tap(find.byKey(ValueKey('open-assigned-field-$rent')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('open-planned-$rent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-planned-$rent')));
    await settle();
    FocusManager.instance.primaryFocus?.unfocus();
    await settle();
    expect(assigned(rent), 50000000 + rentNeed);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(assigned(rent), 50000000);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    // Dining out is overspent: Move money in its opened row.
    final diningRow = store.categories.firstWhere((c) => c.id == '$dining');
    expect(diningRow.needMinor, greaterThan(0));
    await tester.scrollUntilVisible(
      find.text('Dining out'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dining out').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ValueKey('open-move-$dining')));
    await tester.tap(find.byKey(ValueKey('open-move-$dining')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-into')), findsOneWidget);
    // What a tap does, with the amount, before anything is tapped.
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('move-heading'))).data,
      startsWith('Tap where the ₮'),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_move_sheet.png'),
    );
    // One tap on a line moves what the row needs into it.
    final before = leftNow(
      store.categories.firstWhere((c) => c.id == '$dining'),
      store.waiting,
    );
    await tester.tap(find.byKey(ValueKey('move-choice-$rent')));
    await settle();
    expect(find.byKey(const ValueKey('move-done')), findsOneWidget);
    expect(
      leftNow(
        store.categories.firstWhere((c) => c.id == '$dining'),
        store.waiting,
      ),
      before + diningRow.needMinor,
    );
    await tester.tap(find.text('Undo'));
    await settle();
    expect(
      leftNow(
        store.categories.firstWhere((c) => c.id == '$dining'),
        store.waiting,
      ),
      before,
    );
  }, tags: 'picture');

  testWidgets('Edit on a Budget row opens the category on its type cards, '
      'saves a new name into the ledger, and Undo takes it back (#528)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Groceries')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    String nameOf() => data.accounts[groceries]!.name;
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.text('Groceries'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-edit-$groceries')));
    await tester.pumpAndSettle();
    expect(find.text('Edit Groceries'), findsOneWidget);
    expect(find.byType(TypeCards), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Food',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle();
    expect(nameOf(), 'Food');
    expect(find.byKey(const ValueKey('edit-done')), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(nameOf(), 'Groceries');
  });

  testWidgets('How important is it? on the phone: Must have to begin with, '
      'and Edit saves what is picked (#901)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Groceries')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    PhoneRowAct? sent;
    store.actRowIn = (act) {
      sent = act;
      return source.act(act);
    };
    const means = 'When money is short, take from this one first.';
    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('budget-new-category')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Coffee',
    );
    await scrollTo(tester, const ValueKey('plan-importance-canWait'));
    expect(find.text('How important is it?'), findsOneWidget);
    expect(find.text(means), findsNothing);
    await tester.tap(find.byKey(const ValueKey('plan-importance-canWait')));
    await tester.pumpAndSettle();
    expect(find.text(means), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('new-category-cancel')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Groceries'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-edit-$groceries')));
    await tester.pumpAndSettle();
    await scrollTo(tester, const ValueKey('plan-importance-important'));
    await tester.tap(find.byKey(const ValueKey('plan-importance-important')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect((sent! as PhoneEditCategory).importance, Importance.important);
  });

  testWidgets('the Undo bar after an Edit clears by itself, with no swipe', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Groceries')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.text('Groceries'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-edit-$groceries')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Food',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('edit-done')), findsOneWidget);
    // Flutter keeps a snack bar with an action until it is swiped away,
    // unless told it may go.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-done')), findsNothing);
  });

  testWidgets('Edit has a Note and a Group saved with Save, and Archive and '
      'Delete…, each with Undo (#528)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Groceries')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    store.categoryRowsIn = db.categoryEntryCount;
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    var onBudget = false;
    Future<void> openEdit() async {
      if (!onBudget) await toBudget(tester);
      onBudget = true;
      final edit = find.byKey(ValueKey('open-edit-$groceries'));
      if (edit.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text('Groceries'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Groceries'));
        await tester.pumpAndSettle();
      }
      await tester.tap(edit);
      await tester.pumpAndSettle();
    }

    Future<void> see(String key) async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            )
            .last,
      );
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await openEdit();
    await see('category-note');
    await tester.enterText(
      find.byKey(const ValueKey('category-note')),
      'Weekly shop',
    );
    // Typed here and not kept by Archive or Delete: said, not stopped.
    await see('edit-archive');
    expect(find.byKey(const ValueKey('edit-unsaved')), findsOneWidget);
    await see('category-group');
    await tester.tap(find.byKey(const ValueKey('category-group')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New group…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('category-new-group')),
      'Home',
    );
    await drawing(tester, 'phone_new_group', after: const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('category-new-group-ok')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle();
    expect(data.accounts[groceries]!.note, 'Weekly shop');
    expect(data.accounts[groceries]!.budgetGroup, 'Home');
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.accounts[groceries]!.note, isNull);
    expect(data.accounts[groceries]!.budgetGroup, isNull);

    // Archive asks nothing.
    await openEdit();
    await see('edit-archive');
    await tester.tap(find.byKey(const ValueKey('edit-archive')));
    await settle();
    expect(data.accounts[groceries]!.archived, isTrue);
    expect(find.textContaining('Groceries archived'), findsOneWidget);
    // It is brought back from Budget's Show archived, with Undo.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('budget-archived')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // To the list's end, clear of the snack bar over its last lines.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('budget-archived')));
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('unarchive-category-$groceries')));
    await settle();
    expect(data.accounts[groceries]!.archived, isFalse);
    expect(find.text('Groceries'), findsNothing);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.accounts[groceries]!.archived, isTrue);
    await tester.tap(find.byKey(ValueKey('unarchive-category-$groceries')));
    await settle();
    expect(data.accounts[groceries]!.archived, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Delete asks where its rows go (the demo has no Not categorized to
    // start with, so one is picked).
    await openEdit();
    await see('category-delete');
    await tester.tap(find.byKey(const ValueKey('category-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Groceries?'), findsOneWidget);
    expect(find.byKey(const ValueKey('delete-category-into')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('warning-cancel')));
    await tester.pumpAndSettle();
    expect(data.categories.any((a) => a.id == groceries), isTrue);
    await tester.tap(find.byKey(const ValueKey('category-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-category-into')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-into-0')));
    await tester.pumpAndSettle();
    // Moved into a category of its own currency, its money moves with the
    // rows: nothing goes back to Not assigned.
    expect(find.byKey(const ValueKey('delete-money-back')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('warning-confirm')));
    await settle();
    expect(data.categories.any((a) => a.id == groceries), isFalse);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.categories.any((a) => a.id == groceries), isTrue);
  });

  testWidgets('Delete says its money going back before it goes, a category '
      'with nothing in it just goes, and a refusal is said (#528)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int groceries;
    late int empty;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      await db.incomeCategory();
      data = await db.loadLedger();
      groceries = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Groceries')
          .id;
      empty = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Tuition')
          .id;
      // Money assigned to it, which Delete gives back.
      await ActingSource(
        db,
        () => phoneNow,
        (d) => data = d,
      ).act(PhoneAssign(groceries, 20000000));
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    var refuse = false;
    store.actRowIn = (act) =>
        refuse ? throw StateError('refused') : source.act(act);
    store.categoryRowsIn = db.categoryEntryCount;
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openEdit(String name, int id) async {
      final edit = find.byKey(ValueKey('open-edit-$id'));
      if (edit.evaluate().isEmpty) {
        // From the top: the list builds its rows as it scrolls.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
        await tester.pumpAndSettle();
        for (var i = 0; i < 12 && find.text(name).evaluate().isEmpty; i++) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -300),
          );
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }
      await tester.tap(edit);
      await tester.pumpAndSettle();
    }

    Future<void> see(String key) async {
      // The page builds its rows as it scrolls.
      final page = find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .last;
      for (
        var i = 0;
        i < 12 && find.byKey(ValueKey(key)).evaluate().isEmpty;
        i++
      ) {
        await tester.drag(page, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    // Its rows into Income: its money goes back, and the dialog says so.
    await openEdit('Groceries', groceries);
    await see('category-delete');
    await tester.tap(find.byKey(const ValueKey('category-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-category-into')));
    await tester.pumpAndSettle();
    final incomeAt = data.categories
        .where((a) => a.id != groceries)
        .toList()
        .indexWhere((a) => a.isIncome);
    final income = find.byKey(ValueKey('delete-into-$incomeAt'));
    // The list builds its rows as it scrolls.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(income);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-money-back')), findsOneWidget);
    await expectLater(
      find.byType(AlertDialog),
      matchesGoldenFile('goldens/phone_delete_money.png'),
    );
    await tester.tap(find.byKey(const ValueKey('warning-cancel')));
    await tester.pumpAndSettle();
    expect(data.categories.any((a) => a.id == groceries), isTrue);

    // A refusal from the ledger is said, and nothing changes.
    refuse = true;
    await tester.tap(find.byKey(const ValueKey('edit-archive')));
    await settle();
    expect(find.byKey(const ValueKey('edit-category-refused')), findsOneWidget);
    expect(data.accounts[groceries]!.archived, isFalse);
    refuse = false;
    await tester.tap(find.byKey(const ValueKey('new-category-cancel')));
    await tester.pumpAndSettle();

    // Nothing filed, nothing assigned: no question, it goes, with Undo.
    await openEdit('Tuition', empty);
    await see('category-delete');
    await tester.tap(find.byKey(const ValueKey('category-delete')));
    await settle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(data.categories.any((a) => a.id == empty), isFalse);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.categories.any((a) => a.id == empty), isTrue);
  }, tags: 'picture');

  testWidgets('Delete counts the rows when it is tapped: one filed after the '
      'page was drawn is asked about, never refused (#528)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int empty;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      empty = data.accounts.values
          .firstWhere((a) => a.isCategory && a.name == 'Tuition')
          .id;
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    store.categoryRowsIn = db.categoryEntryCount;
    await toBudget(tester);
    for (var i = 0; i < 12 && find.text('Tuition').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Tuition'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tuition'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-edit-$empty')));
    await tester.pumpAndSettle();
    final page = find
        .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
        .last;
    for (
      var i = 0;
      i < 12 &&
          find.byKey(const ValueKey('category-delete')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(page, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byKey(const ValueKey('category-delete')));
    await tester.pumpAndSettle();
    // A row another computer filed since the page was drawn.
    await tester.runAsync(() async {
      final bank = data.accounts.values
          .firstWhere((a) => a.isBalanceSheet && !a.archived)
          .id;
      await db.postSimple(
        accountId: bank,
        date: phoneNow,
        today: phoneNow,
        payee: 'School',
        counterAccountId: empty,
        amount: -100000,
      );
    });
    await tester.tap(find.byKey(const ValueKey('category-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Tuition?'), findsOneWidget);
    expect(find.byKey(const ValueKey('delete-category-into')), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-category-refused')), findsNothing);
  });

  testWidgets('Edit on a bill has a switch for this period\'s bill, and Save '
      'skips it, with Undo (#365)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late AccountInfo bill;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final id = await db.createCategory('Gym');
      await db.changeCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 5000000,
          start: phoneNow,
          due: DateTime(phoneNow.year, phoneNow.month, phoneNow.day + 3),
          everyMonths: 1,
        ),
        phoneNow,
      );
      data = await db.loadLedger();
      bill = data.accounts[id]!;
    });
    addTearDown(() => tester.runAsync(db.close));
    final day = billSwitches(data, bill.id, phoneNow).first.date;
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    PhoneEditCategory? got;
    store.actRowIn = (act) {
      if (act is PhoneEditCategory) got = act;
      return source.act(act);
    };
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.text(bill.name),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(bill.name));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('open-edit-${bill.id}')));
    await tester.pumpAndSettle();
    final switchKey = ValueKey('bill-switch-${dateKey(day)}');
    await tester.scrollUntilVisible(
      find.byKey(switchKey),
      200,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .last,
    );
    await tester.ensureVisible(find.byKey(switchKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('new-category-add')),
      -200,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .last,
    );
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle();
    // What the skip does, and its Undo, is in phone_sync_test.
    expect(got?.skip, [day]);
    expect(got?.back, isEmpty);
  });

  testWidgets('a yearly goal after its date: what is left of it, and '
      '"I\'m done spending" moves what\'s left, with Undo (#425)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int xmas;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final checking = data.balanceSheetAccounts.first.id;
      xmas = await db.createCategory('Christmas');
      await db.setPreference(BudgetKeys.began, dateKey(DateTime(2026, 7)));
      await db.setPreference(ReadyKeys.goal(xmas), 'yes');
      await db.setCategoryPlan(
        xmas,
        CategoryPlan(
          categoryId: xmas,
          kind: PlanKind.byDate,
          amount: 120000000,
          start: DateTime(2026, 7),
          due: DateTime(2026, 9, 1),
          everyMonths: 12,
          paidFrom: checking,
        ),
      );
      for (final m in [7, 8]) {
        await db.setBudgetAmount(
          xmas,
          DateTime(2026, m),
          DateTime(2026, m + 1, 0),
          60000000,
        );
      }
      await db.postTransaction(
        date: DateTime(2026, 9, 10),
        payee: 'Presents',
        lines: [
          (accountId: checking, amount: -100000000, cleared: Cleared.cleared),
          (accountId: xmas, amount: 100000000, cleared: Cleared.cleared),
        ],
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    final row = store.categories.firstWhere((c) => c.id == '$xmas');
    expect(row.goalAfter?.left, 20000000);
    final left = find.byKey(ValueKey('goal-left-$xmas'));
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('goal-done-spending-$xmas')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(left).data,
      '₮200,000 left to spend on Christmas this year',
    );
    // What is saved for the next one, not the whole of it (#856).
    expect(
      tester
          .widget<Text>(find.byKey(ValueKey('amount-$xmas')))
          .textSpan!
          .toPlainText(),
      '₮0',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_budget_goal_after_date.png'),
    );

    // The sheet: what moves and the new part; Cancel changes nothing.
    await tester.tap(find.byKey(ValueKey('goal-done-spending-$xmas')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Move what\'s left from Christmas this year to Christmas next year?',
      ),
      findsOneWidget,
    );
    await drawing(tester, 'phone_goal_move');
    expect(find.byKey(const ValueKey('goal-move-needs')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('goal-move-cancel')));
    await tester.pumpAndSettle();
    expect(left, findsOneWidget);

    await tester.tap(find.byKey(ValueKey('goal-done-spending-$xmas')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('goal-move-confirm')));
    await settle();
    expect(find.text('Moved ₮200,000 to Christmas next year'), findsOneWidget);
    expect(left, findsNothing);
    expect(
      store.categories.firstWhere((c) => c.id == '$xmas').goalAfter,
      isNull,
    );
    await tester.tap(find.text('Undo'));
    await settle();
    expect(
      store.categories.firstWhere((c) => c.id == '$xmas').goalAfter?.left,
      20000000,
    );
  }, tags: 'picture');
  testWidgets('a yearly goal after its date with nothing of it left: the '
      'forecast still expects the rest, and "I\'m done spending" ends it, '
      'with Undo (#819)', (tester) async {
    late AppDatabase db;
    late LedgerData data;
    late int xmas;
    late String bank;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      data = await db.loadLedger();
      final checking = data.balanceSheetAccounts.first.id;
      bank = data.balanceSheetAccounts.first.name;
      xmas = await db.createCategory('Christmas');
      await db.setPreference(BudgetKeys.began, dateKey(DateTime(2026, 7)));
      await db.setPreference(ReadyKeys.goal(xmas), 'yes');
      await db.setCategoryPlan(
        xmas,
        CategoryPlan(
          categoryId: xmas,
          kind: PlanKind.byDate,
          amount: 120000000,
          start: DateTime(2026, 7),
          due: DateTime(2026, 9, 1),
          everyMonths: 12,
          paidFrom: checking,
        ),
      );
      // Half of it put aside, and all of that spent.
      await db.setBudgetAmount(
        xmas,
        DateTime(2026, 7),
        DateTime(2026, 7, 31),
        60000000,
      );
      await db.postTransaction(
        date: DateTime(2026, 9, 10),
        payee: 'Presents',
        lines: [
          (accountId: checking, amount: -60000000, cleared: Cleared.cleared),
          (accountId: xmas, amount: 60000000, cleared: Cleared.cleared),
        ],
      );
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await toBudget(tester);
    GoalAfter? after() =>
        store.categories.firstWhere((c) => c.id == '$xmas').goalAfter;
    expect(after()?.left, 0);
    expect(after()?.still, 60000000);
    final left = find.byKey(ValueKey('goal-left-$xmas'));
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('goal-done-spending-$xmas')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(left).data,
      '$bank’s forecast still expects you to spend ₮600,000 more on '
      'Christmas this year.',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/phone_budget_goal_still_expected.png'),
    );

    // Nothing to move, so no sheet: a snack bar says it, with Undo.
    await tester.tap(find.byKey(ValueKey('goal-done-spending-$xmas')));
    await settle();
    expect(find.byKey(const ValueKey('goal-move-title')), findsNothing);
    expect(
      find.text(
        '$bank’s forecast stopped expecting you to spend ₮600,000 more on '
        'Christmas this year',
      ),
      findsOneWidget,
    );
    expect(left, findsNothing);
    expect(after(), isNull);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(after()?.still, 60000000);
  }, tags: 'picture');
}
