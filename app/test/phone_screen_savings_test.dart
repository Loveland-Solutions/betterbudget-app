// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/setup.dart' show WalkKeys, WalkStep;
import 'package:betterbudget/domain/ledger.dart'
    show AccountRole, AccountType, Cleared, CategoryPlan, LedgerData, PlanKind;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/readiness.dart' show ReadyKeys;
import 'package:betterbudget/phone_preview.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/category_types.dart' show TypeCards;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('Budget opens with the Savings step and its progress, and no '
      'button (#487)', (tester) async {
    final (data, _) = await stepLedger(tester);
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await toBudget(tester);
    final band = find.byKey(const ValueKey('step-band'));
    expect(band, findsOneWidget);
    // First in the list after the sum, above the categories (the sum is
    // tall enough that the first category is below the fold).
    expect(find.text('Groceries'), findsNothing);
    expect(
      find.descendant(of: band, matching: find.text('Build a safety net')),
      findsOneWidget,
    );
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Step 1 of 4')), findsOneWidget);
    semantics.dispose();
    expect(
      find.descendant(
        of: band,
        matching: find.text('₮800,000 of ₮2,000,000 · ₮1,200,000 to go'),
      ),
      findsOneWidget,
    );
    // The phone records and checks: money is assigned on the computer.
    expect(
      find.descendant(of: band, matching: find.byType(TextButton)),
      findsNothing,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_budget_step.png'),
    );
  }, tags: 'picture');

  testWidgets('Savings is a third tab: it opens on the step they are on, '
      'and a tap on a stop shows that one (#533)', (tester) async {
    final data = (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final net = await db.safetyNetCategory(
        name: 'Safety net',
        currency: Currency.mnt,
      );
      await db.setBudgetAmount(
        net,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        80000000,
      );
      await db.setPreference(ReadyKeys.month, '200000000');
      final visa = (await db.loadLedger()).openAccounts.firstWhere(
        (a) => a.name == 'Golomt Visa',
      );
      await db.setPreference(ReadyKeys.rate(visa.id), '3 month');
      final data = await db.loadLedger();
      await db.close();
      return data;
    }))!;
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    await tester.tap(find.byKey(const ValueKey('to-savings')));
    await tester.pumpAndSettle();
    // Step 1, the one they're on, with the computer's words.
    expect(
      find.byKey(const ValueKey('savings-oneMonth-progress')),
      findsOneWidget,
    );
    expect(
      find.text('₮800,000 of ₮2,000,000 · ₮1,200,000 to go'),
      findsOneWidget,
    );
    expect(find.text('Now'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_savings.png'),
    );
    // Step 2's debts, each a card with its rate.
    await tester.tap(find.byKey(const ValueKey('savings-stop-consumerDebt')));
    await tester.pumpAndSettle();
    final visa = data.openAccounts.firstWhere((a) => a.name == 'Golomt Visa');
    final card = find.byKey(ValueKey('savings-debt-${visa.id}'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('savings-debt-${visa.id}-rate')),
        matching: find.textContaining('3% a month · about '),
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_savings_debt.png'),
    );
    // A swipe goes on to the next.
    await tester.drag(
      find.byKey(const ValueKey('savings-pages')),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('savings-page-moreMonths')),
      findsOneWidget,
    );
    // Goals, the fifth stop.
    await tester.tap(find.byKey(const ValueKey('savings-stop-goals')));
    await tester.pumpAndSettle();
    expect(
      find.text('Things with a date: a wedding, school, a car, a home.'),
      findsOneWidget,
    );
    // Back goes to Ledger, as it does from Budget.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('savings-pages')), findsNothing);
  }, tags: 'picture');

  testWidgets('Savings: the month of expenses, Assign to Safety net, skip a '
      'step, three to six months and step 4, each with Undo (#533)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int net;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      net = await db.safetyNetCategory(
        name: 'Safety net',
        currency: Currency.mnt,
      );
      await db.setBudgetAmount(
        net,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        80000000,
      );
      await db.setPreference(ReadyKeys.month, '200000000');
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

    Future<String?> pref(String key) async =>
        tester.runAsync<String?>(() => db.preference(key));
    Future<void> undo() async {
      await tester.tap(find.text('Undo'));
      await settle();
    }

    Future<void> tap(Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await settle();
    }

    await tester.tap(find.byKey(const ValueKey('to-savings')));
    await tester.pumpAndSettle();

    // A month of expenses typed, then put back by Undo.
    await tap(const ValueKey('savings-month-edit'));
    await tester.enterText(
      find.byKey(const ValueKey('savings-month-field')),
      '2500000',
    );
    await tap(const ValueKey('savings-month-save'));
    expect(await pref(ReadyKeys.month), 'MNT:250000000');
    expect(
      find.text('₮800,000 of ₮2,500,000 · ₮1,700,000 to go'),
      findsOneWidget,
    );
    await undo();
    expect(await pref(ReadyKeys.month), '200000000');

    // Something not a number is said under the field, and nothing saved.
    await tap(const ValueKey('savings-month-edit'));
    await tester.enterText(
      find.byKey(const ValueKey('savings-month-field')),
      'abc',
    );
    await tap(const ValueKey('savings-month-save'));
    expect(find.byKey(const ValueKey('savings-month-wrong')), findsOneWidget);
    await tap(const ValueKey('savings-month-cancel'));
    expect(await pref(ReadyKeys.month), '200000000');

    // What isn't assigned goes to the Safety net, as much as fills it.
    int assigned() => snapshotOf(
      data,
      today: phoneNow,
      madeAt: phoneNow,
    ).categories.firstWhere((c) => c.id == '$net').assignedMinor;
    await tap(const ValueKey('savings-assign-oneMonth'));
    expect(assigned(), greaterThan(80000000));
    await undo();
    expect(assigned(), 80000000);

    // Skip this step for now, and Undo.
    await tester.tap(find.byKey(const ValueKey('savings-oneMonth-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('savings-oneMonth-aside')));
    await settle();
    expect(await pref(ReadyKeys.setAside), 'oneMonth');
    expect(find.text('Skipped for now'), findsOneWidget);
    await undo();
    expect(await pref(ReadyKeys.setAside), isNull);

    // Step 3 aims for five months.
    await tester.tap(find.byKey(const ValueKey('savings-stop-moreMonths')));
    await tester.pumpAndSettle();
    await tap(const ValueKey('savings-months-5'));
    expect(await pref(ReadyKeys.months), '5');
    // Two quick taps: the second waits for the first, so the Undo shown is
    // the real one and puts back five.
    await tester.tap(find.byKey(const ValueKey('savings-months-4')));
    await tester.tap(find.byKey(const ValueKey('savings-months-4')));
    await settle();
    expect(await pref(ReadyKeys.months), '4');
    await undo();
    expect(await pref(ReadyKeys.months), '5');

    // Step 4's answers.
    await tester.tap(find.byKey(const ValueKey('savings-stop-future')));
    await tester.pumpAndSettle();
    await tap(const ValueKey('savings-retirement-yes'));
    expect(await pref(ReadyKeys.retirement), 'yes');
    await tap(const ValueKey('savings-longLoans-none'));
    expect(await pref(ReadyKeys.longLoans), 'none');
    await undo();
    expect(await pref(ReadyKeys.longLoans), isNull);
    expect(await pref(ReadyKeys.retirement), 'yes');
  });

  testWidgets('Savings step 2: a debt’s rate, payment and what it counts as, '
      'Extra each month, and Compare the two ways, each with Undo (#533)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int visa, loan;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final first = await db.loadLedger();
      visa = first.openAccounts.firstWhere((a) => a.name == 'Golomt Visa').id;
      final checking = first.openAccounts.first.id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      // Borrowed into checking: the loan owes ₮5,000,000.
      await db.postTransaction(
        date: DateTime(2026, 8, 1),
        lines: [
          (accountId: loan, amount: -500000000, cleared: Cleared.cleared),
          (accountId: checking, amount: 500000000, cleared: Cleared.cleared),
        ],
      );
      await db.setPreference(ReadyKeys.rate(visa), '3 month');
      await db.setPreference(ReadyKeys.rate(loan), '4 month');
      await db.setPreference(ReadyKeys.pay(visa), '10000000');
      await db.setPreference(ReadyKeys.pay(loan), '50000000');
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

    Future<String?> pref(String key) async =>
        tester.runAsync<String?>(() => db.preference(key));
    Future<void> undo() async {
      await tester.tap(find.text('Undo'));
      await settle();
    }

    Future<void> tap(Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await settle();
    }

    await tester.tap(find.byKey(const ValueKey('to-savings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('savings-stop-consumerDebt')));
    await tester.pumpAndSettle();

    // The way followed, smallest first until picked, and Compare.
    expect(find.byKey(const ValueKey('savings-way-smallest')), findsOneWidget);
    await tap(const ValueKey('savings-compare'));
    expect(
      find.byKey(const ValueKey('savings-way-highestRate')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('savings-payoff-difference')),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_savings_compare.png'),
    );
    await tap(const ValueKey('savings-way-highestRate'));
    expect(await pref(ReadyKeys.method), 'rate');
    await undo();
    expect(await pref(ReadyKeys.method), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A rate that looks like a year's is said, and saved as typed.
    await tap(ValueKey('savings-debt-$loan-rate'));
    await tester.enterText(
      find.byKey(ValueKey('savings-debt-$loan-rate-field')),
      '30',
    );
    await tester.pump();
    expect(
      find.byKey(ValueKey('savings-debt-$loan-rate-warning')),
      findsOneWidget,
    );
    await tap(ValueKey('savings-debt-$loan-rate-save'));
    expect(await pref(ReadyKeys.rate(loan)), '30 month');
    await undo();
    expect(await pref(ReadyKeys.rate(loan)), '4 month');

    // What's paid a month.
    await tap(ValueKey('savings-debt-$visa-pay'));
    await tester.enterText(
      find.byKey(ValueKey('savings-debt-$visa-pay-field')),
      '150000',
    );
    await tap(ValueKey('savings-debt-$visa-pay-save'));
    expect(await pref(ReadyKeys.pay(visa)), '15000000');

    // Extra each month.
    await tap(const ValueKey('savings-extra-edit'));
    await tester.enterText(
      find.byKey(const ValueKey('savings-extra-field')),
      '200000',
    );
    await tap(const ValueKey('savings-extra-save'));
    expect(await pref(ReadyKeys.extra), 'MNT:20000000');

    // Pay extra on the loan first, then the Visa counted as paid in full.
    await tap(ValueKey('savings-debt-$loan-menu'));
    await tap(ValueKey('savings-debt-$loan-target'));
    expect(await pref(ReadyKeys.target), '$loan');
    await tap(ValueKey('savings-debt-$visa-menu'));
    await tap(ValueKey('savings-debt-$visa-paidMonthly'));
    expect(data.accounts[visa]!.role, AccountRole.paidMonthly);
    await undo();
    expect(data.accounts[visa]!.role, isNull);
  }, tags: 'picture');

  testWidgets('Savings goals: a date passed short asks what to do, Move the '
      'date, Edit, and Add a goal opening on its Goal card (#533)', (
    tester,
  ) async {
    late AppDatabase db;
    late LedgerData data;
    late int wedding, school;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      wedding = await db.createCategory('Wedding');
      await db.setCategoryPlan(
        wedding,
        CategoryPlan(
          categoryId: wedding,
          kind: PlanKind.byDate,
          amount: 300000000,
          start: DateTime(2026, 6, 1),
          due: DateTime(2026, 9, 30),
        ),
      );
      await db.setPreference(ReadyKeys.goal(wedding), 'yes');
      school = await db.createCategory('University');
      await db.setCategoryPlan(
        school,
        CategoryPlan(
          categoryId: school,
          kind: PlanKind.byDate,
          amount: 1000000000,
          start: DateTime(2026, 9, 1),
          due: DateTime(2027, 6, 30),
        ),
      );
      await db.setPreference(ReadyKeys.goal(school), 'yes');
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

    Future<String?> pref(String key) async =>
        tester.runAsync<String?>(() => db.preference(key));
    Future<void> tap(Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await settle();
    }

    await tester.tap(find.byKey(const ValueKey('to-savings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('savings-stop-goals')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('savings-goal-$wedding')), findsOneWidget);
    expect(find.byKey(ValueKey('savings-goal-$school')), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_savings_goals.png'),
    );

    // The wedding happened, the family covering the rest.
    await tap(ValueKey('savings-goal-done-$wedding'));
    expect(await pref(ReadyKeys.goalLate(wedding)), 'done');
    await tester.tap(find.text('Undo'));
    await settle();
    expect(await pref(ReadyKeys.goalLate(wedding)), isNull);

    // Its date moved to when the usual amount has it ready.
    final due = data.plans[wedding]!.due;
    await tap(ValueKey('savings-goal-move-$wedding'));
    expect(data.plans[wedding]!.due!.isAfter(due!), isTrue);
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.plans[wedding]!.due, due);

    // Edit opens the category's Edit, as on Budget.
    await tap(ValueKey('savings-goal-edit-$school'));
    expect(find.text('University'), findsWidgets);
    await tap(const ValueKey('new-category-cancel'));

    // Add a goal opens New category on its Goal card.
    await tap(const ValueKey('savings-goal-add'));
    final goal = find.byKey(const ValueKey('plan-type-goal'));
    expect(goal, findsOneWidget);
    expect(
      tester.widget<TypeCards>(find.byType(TypeCards)).type,
      CategoryType.goal,
    );
  }, tags: 'picture');

  testWidgets('Budget: a tap on the step band opens Savings on that step '
      '(#533)', (tester) async {
    final (data, _) = await stepLedger(tester);
    await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    // Savings left on another stop: the band still opens on its own step.
    await tester.tap(find.byKey(const ValueKey('to-savings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('savings-stop-goals')));
    await tester.pumpAndSettle();
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('step-band')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('savings-oneMonth-progress')),
      findsOneWidget,
    );
  });

  testWidgets('No Savings tab without a ledger behind the figures: the demo '
      '(#533)', (tester) async {
    await pumpPhone(tester);
    expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
    expect(find.byKey(const ValueKey('to-savings')), findsNothing);
  });

  testWidgets('Budget: the step band counts what this phone took from the '
      'Safety net, as its row does (#487)', (tester) async {
    final (data, net) = await stepLedger(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = PhoneStore(
      snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      waiting: [
        PhoneEntry(
          id: 'e1',
          categoryId: '$net',
          accountId: '${data.openAccounts.first.id}',
          payee: 'Repair',
          amountMinor: -5000000,
          date: phoneNow,
          madeAt: phoneNow,
        ),
      ],
    );
    await tester.pumpWidget(PhoneApp(store: store, now: () => phoneNow));
    await tester.pumpAndSettle();
    await toBudget(tester);
    expect(
      find.text('₮750,000 of ₮2,000,000 · ₮1,250,000 to go'),
      findsOneWidget,
    );
  });

  testWidgets('Budget: the first steps after setup take the step band’s '
      'spot, one at a time, each passed with Undo (#475)', (tester) async {
    var (db, data, _) = await walkLedger(tester);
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
    expect(find.byKey(const ValueKey('walk-band')), findsOneWidget);
    expect(find.byKey(const ValueKey('step-band')), findsNothing);
    expect(
      find.text(
        'Start with the payments you make on a set date, such as Rent, СӨХ or '
        'a Storepay instalment.',
      ),
      findsOneWidget,
    );
    // The card's step is coming, so the bills' line says so.
    expect(
      find.text(
        'Each one is a category with its date, so the forecast plans for it. '
        'Credit card and loan payments come next.',
      ),
      findsOneWidget,
    );
    for (final s in ['bills', 'debts', 'dayToDay', 'assign']) {
      expect(find.byKey(ValueKey('walk-step-$s')), findsOneWidget);
    }
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_walk.png'),
    );

    // Not now is their own answer: said, with Undo.
    await tester.tap(find.byKey(const ValueKey('walk-pass')));
    await settle();
    expect(data.prefs[WalkKeys.passed(WalkStep.bills)], 'yes');
    expect(find.text('“Recurring payments” skipped for now'), findsOneWidget);
    expect(
      find.text(
        'Golomt Visa owes ₮300,000. Add the payment that pays it off, so your '
        'budget plans for it.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Undo'));
    await settle();
    expect(data.prefs[WalkKeys.passed(WalkStep.bills)], isNull);
    expect(find.byKey(const ValueKey('walk-add-bill')), findsOneWidget);

    // Bills, the card (that one only), day-to-day: with nothing planned
    // there's nothing to assign, and the band is gone.
    await tester.tap(find.byKey(const ValueKey('walk-pass')));
    await settle();
    await tester.tap(find.byKey(const ValueKey('walk-pass')));
    await settle();
    expect(
      data.prefs.keys.where((k) => k.startsWith('walk.debt.')),
      hasLength(1),
    );
    expect(data.prefs[WalkKeys.passed(WalkStep.debts)], isNull);
    expect(
      find.text('Then everyday spending, such as groceries and bus fare.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('walk-pass')));
    await settle();
    expect(find.byKey(const ValueKey('walk-band')), findsNothing);
  }, tags: 'picture');

  testWidgets('Budget: the walk’s buttons open New category on its card; the '
      'card’s bill has no Add another and comes in paying the card (#475)', (
    tester,
  ) async {
    var (db, data, card) = await walkLedger(tester);
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('walk-add-bill')));
    await tester.pumpAndSettle();
    // On the Bill card: its date is asked.
    expect(find.byKey(const ValueKey('plan-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('new-category-another')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('new-category-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('walk-pass')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add the payment for Golomt Visa'), findsOneWidget);
    // Not now's snack bar gone, so it doesn't cover the page's Add.
    await tester.pump(phoneSnackTime + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('walk-add-debt-bill')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('new-category-another')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Card payment',
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, const ValueKey('plan-amount'));
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '50000');
    await tester.tap(find.byKey(const ValueKey('plan-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await openPaidFrom(tester);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await tester.pumpAndSettle();
    final made = store.made.single;
    expect(made.name, 'Card payment');
    expect(made.paysLoan, card);
    expect(made.type, CategoryType.bill);
  });

  testWidgets('Budget: with no ledger behind the figures (the preview), no '
      'step band', (tester) async {
    await pumpPhone(tester);
    await toBudget(tester);
    expect(find.byKey(const ValueKey('step-band')), findsNothing);
  });

  testWidgets('Budget: a group under its heading, a month of its own, a '
      'note, as on the computer (#100)', (tester) async {
    final base = previewSnapshot(DateTime(2026, 10, 7, 8, 10));
    PhoneCategory grouped(
      PhoneCategory c, {
      String? group,
      String? note,
      int? once,
      int? usual,
    }) => PhoneCategory(
      id: c.id,
      name: c.name,
      leftMinor: c.leftMinor,
      paidFromId: c.paidFromId,
      recentPayees: c.recentPayees,
      due: c.due,
      group: group,
      note: note,
      onceMinor: once,
      usualMinor: usual,
    );
    await pumpPhone(
      tester,
      snapshot: PhoneSnapshot(
        madeAt: base.madeAt,
        payees: base.payees,
        accounts: base.accounts,
        categories: [
          for (final c in base.categories)
            switch (c.id) {
              'groceries' => grouped(
                c,
                group: 'Home',
                once: 120000000,
                usual: 90000000,
              ),
              'utilities' => grouped(c, group: 'Home'),
              'clothing' => grouped(
                c,
                note: 'School uniforms in August',
                once: 0,
                usual: 8000000,
              ),
              _ => c,
            },
        ],
      ),
    );
    await toBudget(tester);
    expect(find.byKey(const ValueKey('group-heading-Home')), findsOneWidget);
    // The group comes after the categories in no group, before Bills.
    final heading = tester
        .getTopLeft(find.byKey(const ValueKey('group-heading-Home')))
        .dy;
    expect(tester.getTopLeft(find.text('Groceries')).dy, greaterThan(heading));
    expect(tester.getTopLeft(find.text('Transport')).dy, lessThan(heading));
    expect(
      find.text('₮1,200,000 in October only, then ₮900,000 a month'),
      findsOneWidget,
    );
    expect(
      find.text('Skipped in October, then ₮80,000 a month'),
      findsOneWidget,
    );
    expect(find.text('School uniforms in August'), findsOneWidget);
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_budget_groups.png'),
    );
  }, tags: 'picture');
}
