import 'package:betterbudget/domain/budget.dart'
    show Budget, BudgetKeys, ShortBy;
import 'package:betterbudget/domain/forecast.dart' show goalStillExpected;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show PayRule;
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/row_ready.dart' show LeftTone;
import 'package:betterbudget/ui/budget_figures.dart' show LeftBar;
import 'package:betterbudget/ui/entry_row.dart' show Calendar;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('Assign names the empty bank when another has a surplus', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final data = (await tester.runAsync(db.loadLedger))!;
    final bank = data.openAccounts
        .singleWhere((a) => a.name == 'Khan Savings')
        .id;
    final gifts = data.categories.singleWhere((c) => c.name == 'Gifts').id;
    final childcare = data.categories
        .singleWhere((c) => c.name == 'Childcare')
        .id;
    final start = DateTime(2026, 9);
    await tester.runAsync(() async {
      for (final id in [childcare, gifts]) {
        await db.setCategoryMoney(id, currency: Currency.mnt, paidFrom: bank);
      }
      await db.setBudgetAmount(gifts, start, DateTime(2026, 9, 30), 50000000);
      await db.setCategoryPlan(
        childcare,
        CategoryPlan(
          categoryId: childcare,
          kind: PlanKind.each,
          amount: 6000000,
          start: start,
        ),
      );
    });
    await openBudget(tester);
    await settle(tester);
    await shown(tester, find.byKey(ValueKey('category-row-$childcare')));
    await tester.tap(find.byKey(ValueKey('assigned-$childcare')));
    await tester.pumpAndSettle();
    expect(
      find.text('Nothing is left to assign in Khan Savings'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('assign-rest')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'Choose account assigns an existing commitment once and supports undo',
    (tester) async {
      final db = await pumpLedger(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      final gifts = data.categories.singleWhere((c) => c.name == 'Gifts').id;
      final bank = data.balanceSheetAccounts
          .singleWhere((a) => a.name == 'Khan Savings')
          .id;
      await tester.runAsync(() async {
        await db.setCategoryMoney(
          gifts,
          currency: Currency.mnt,
          paidFrom: null,
        );
        await db.setBudgetAmount(
          gifts,
          DateTime(2026, 9),
          DateTime(2026, 9, 30),
          10000000,
        );
      });
      await openBudget(tester);
      await settle(tester);
      final choice = find.byKey(ValueKey('choose-account-$gifts'));
      final left = find.byKey(ValueKey('left-in-account-$bank'));
      String total() =>
          tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data!;
      final before = total();
      expect(choice, findsOneWidget);
      expect(left, findsNothing);
      await tester.tap(choice);
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text('Khan Savings').last);
      await settle(tester);
      expect(choice, findsNothing);
      expect(total(), before);
      expect(tester.widget<Text>(left).data, formatShort(40000000));
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(choice, findsOneWidget);
      expect(total(), before);
      await tidy(tester, db);
    },
  );

  testWidgets(
    'Fill categories reserves the next month and undoes both months together',
    (tester) async {
      final db = await pumpLedger(tester);
      final today = DateTime(2026, 9, 16);
      final ledger = (await tester.runAsync(db.loadLedger))!;
      final bank = ledger.balanceSheetAccounts.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final id = await tester.runAsync(() async {
        final id = await db.createCategory('Market');
        await db.savePaySchedule(
          accountId: bank.id,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 12,
          today: today,
        );
        await db.setCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.each,
            amount: 3100000,
            start: today,
            paidFrom: bank.id,
          ),
        );
        return id;
      });
      await settle(tester);
      await openBudget(tester);
      final fill = find.byKey(const ValueKey('fill-categories'));
      final key = 'reserve-2026-10-01-$id';
      await tapAndWrite(tester, fill);
      expect(amountOf(tester, key), '₮11,000 of ₮11,000');
      expect(await septemberLeft(tester, db, id!), 3100000);
      final field = find.byKey(ValueKey('assigned-$id'));
      expect(
        find.descendant(of: field, matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget,
      );
      await chord(tester, LogicalKeyboardKey.keyZ, meta: true);
      await settle(tester);
      expect(amountOf(tester, key), '₮0 of ₮11,000');
      expect(await septemberLeft(tester, db, id), 0);
      expect(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.text('₮11,000 still needed'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: field, matching: find.text('₮31,000 still needed')),
        findsOneWidget,
      );
      await chord(tester, LogicalKeyboardKey.keyZ, meta: true, shift: true);
      await settle(tester);
      expect(amountOf(tester, key), '₮11,000 of ₮11,000');
      expect(await septemberLeft(tester, db, id), 3100000);
      const rollover = 'Includes ₮31,000 from September';
      expect(find.text(rollover), findsNothing);
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await settle(tester);
      expect(find.text(rollover), findsOneWidget);
      expect(amountOf(tester, 'left-$id'), '₮42,000');
      await tidy(tester, db);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  group('categories', () {
    testWidgets('an emoji picked before a row\'s name renames it, with undo '
        'and redo (#486)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      Future<String> nameOf(int id) async =>
          (await tester.runAsync(db.loadLedger))!.accounts[id]!.name;
      final groceries = (await tester.runAsync(db.loadLedger))!.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      final row = find.byKey(ValueKey('category-$groceries'));
      final spot = find.byKey(ValueKey('emoji-$groceries'));
      await reveal(tester, row);
      await tester.pumpAndSettle();
      // With none, the spot is empty until the pointer is on the row.
      final button = find.descendant(
        of: spot,
        matching: find.byKey(const ValueKey('emoji-button')),
      );
      expect(button, findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.text('Groceries')),
      );
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      // Nothing to take off yet.
      expect(find.byKey(const ValueKey('emoji-none')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('emoji-🛒')));
      await settle(tester);
      expect(await nameOf(groceries), '🛒 Groceries');
      // The name keeps its words; the emoji is drawn in the spot.
      expect(
        find.descendant(of: row, matching: find.text('Groceries')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: spot, matching: find.text('🛒')),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(await nameOf(groceries), 'Groceries');
      await redo(tester);
      expect(await nameOf(groceries), '🛒 Groceries');

      // Every emoji, found by English or Mongolian words: Enter takes the
      // first.
      await tester.tap(button);
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('emoji-list')),
        matchesGoldenFile('goldens/emoji_list.png'),
      );
      await tester.enterText(find.byKey(const ValueKey('emoji-find')), 'стейк');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('emoji-🥩')), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(await nameOf(groceries), '🥩 Groceries');
      // Esc closes it as it was.
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('emoji-list')), findsNothing);
      expect(await nameOf(groceries), '🥩 Groceries');

      // In Edit it's in the square, and No emoji takes it off.
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('edit-name')))
            .controller!
            .text,
        'Groceries',
      );
      // While Edit is open the row's spot only shows the emoji: Edit's
      // square picks, so its Save can't undo a pick made on the row.
      expect(button, findsNothing);
      expect(
        find.descendant(of: spot, matching: find.text('🥩')),
        findsOneWidget,
      );
      final square = find.descendant(
        of: find.byKey(const ValueKey('edit-emoji')),
        matching: find.byKey(const ValueKey('emoji-button')),
      );
      await reveal(tester, square);
      await tester.pumpAndSettle();
      await tester.tap(square);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-none')));
      await tester.pumpAndSettle();
      // An emoji typed at the start of the name goes into the square.
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        '🍎 Groceries',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('edit-name')))
            .controller!
            .text,
        'Groceries',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(await nameOf(groceries), '🍎 Groceries');
      await mouse.removePointer();
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets("the figure at the top of Budget can be highlighted with "
        'the mouse and copied; a click elsewhere lets go of it (owner, '
        '2026-12-01)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      final copied = catchClipboard(tester);
      final figure = find.byKey(const ValueKey('not-assigned'));
      final words = tester.widget<Text>(figure).data!;
      final box = tester.getRect(figure);
      final mouse = await tester.startGesture(
        box.centerLeft + const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await mouse.moveTo(box.center);
      await tester.pump();
      await mouse.moveTo(box.centerRight - const Offset(1, 0));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(copied, [words]);
      // A click on the page's name lets go: nothing is left to copy, and
      // the page's keys are the screen's again.
      await tester.tapAt(tester.getCenter(find.text('Left to assign')));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'register');
      await chord(tester, LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(copied, [words]);
      await mouse.removePointer();
      await tidy(tester, db);
    });

    testWidgets('envelopes: put in, spent and left; Tab goes on; ⌘Z; periods', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), health = id('Health');
      String notAssigned() =>
          tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data!;
      final before = notAssigned();
      expect(before, startsWith('₮'));
      expect(find.text('Left to assign'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);

      // Type Groceries' amount, Tab to the next category, type, Enter.
      await tester.tap(find.byKey(ValueKey('assigned-$groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '900000',
      );
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '100000+50000',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(
        {for (final b in data.budgetAmounts) b.categoryId: b.amount},
        {groceries: 90000000, health: 15000000},
      );
      // Groceries spent ₮276,650.50 this month.
      // The heading says what the money is and until when (#856).
      expect(find.text('Available'), findsOneWidget);
      expect(amountOf(tester, 'left-$groceries'), '₮623,349');
      // Option B keeps the left edge fixed as spending reduces the fill.
      LeftBar bar(int id) => tester.widget(find.byKey(ValueKey('bar-$id')));
      expect(toneIn(tester, 'left-$groceries'), Mid.gold);
      expect(bar(groceries).tone, LeftTone.some);
      expect(bar(groceries).share, closeTo(0.6926, 0.0001));
      final track = tester.getRect(find.byKey(ValueKey('bar-$groceries')));
      final part = tester.getRect(
        find
            .descendant(
              of: find.byKey(ValueKey('bar-$groceries')),
              matching: find.byType(DecoratedBox),
            )
            .last,
      );
      expect(part.left, track.left);
      expect(part.right, lessThan(track.right));
      expect(part.width, closeTo(track.width * 0.6926, 0.1));
      expect(toneIn(tester, 'left-$health'), Mid.green);
      expect(bar(health).tone, LeftTone.all);
      // Overspent: empty. Nothing in it and nothing planned: no bar.
      expect(bar(id('Transport')).tone, LeftTone.none);
      expect(bar(id('Transport')).share, 0);
      expect(find.byKey(ValueKey('bar-${id('Clothing')}')), findsNothing);
      expect(notAssigned(), isNot(before));
      // Quiet: no toast for an amount.
      expect(find.textContaining('Put ₮'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_envelopes.png'),
      );

      // Not an amount: the field stays, outlined, and nothing is saved.
      await tester.tap(find.byKey(ValueKey('assigned-$health')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('assign-field')), 'abc');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byKey(const ValueKey('assign-field')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assign-field')), findsNothing);

      // ⌘Z takes back Health's.
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.map((b) => b.categoryId), [groceries]);

      // October: what Groceries didn't spend carries in.
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
      expect(find.text('October 2026'), findsOneWidget);
      // The monthly view explains rollover directly below Available.
      expect(find.text('Includes ₮623,349 from September'), findsOneWidget);
      expect(find.textContaining('from before'), findsNothing);
      expect(amountOf(tester, 'left-$groceries'), '₮623,349');
      await tester.tap(find.byKey(const ValueKey('period-today')));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);

      // Started partway through September, with spending in categories
      // nothing was assigned to: the offer to start in October.
      expect(find.byKey(const ValueKey('start-offer')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('start-later')));
      await settle(tester);
      expect(find.text('October 2026'), findsOneWidget);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.single.date, DateTime(2026, 10));
      expect(data.prefs[BudgetKeys.began], '2026-10-01');
      expect(find.byKey(const ValueKey('start-offer')), findsNothing);
      // One ⌘Z puts it back in September.
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.single.date, DateTime(2026, 9));
      expect(data.prefs[BudgetKeys.began], '2026-09-01');

      // Typing, then an arrow: what was typed is saved in the period it
      // was typed in.
      await tester.tap(find.byKey(const ValueKey('period-today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('assigned-$health')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '70000',
      );
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      final h = data.budgetAmounts.firstWhere((b) => b.categoryId == health);
      expect((h.amount, h.date), (7000000, DateTime(2026, 9)));
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('the Spending tab in sections by type, bills soonest due '
        'first (#469)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 2400));
      late int fund, rent, internet, laptop;
      await tester.runAsync(() async {
        fund = await db.createCategory('Car repairs');
        await db.setCategoryPlan(
          fund,
          CategoryPlan(
            categoryId: fund,
            kind: PlanKind.each,
            amount: 5000000,
            start: DateTime(2026, 9),
            spentEach: false,
          ),
        );
        CategoryPlan bill(int id, DateTime due) => CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 10000000,
          start: DateTime(2026, 9),
          due: due,
          everyMonths: 1,
        );
        // Rent typed first, but Internet is due sooner.
        rent = await db.createCategory('Rent');
        await db.setCategoryPlan(rent, bill(rent, DateTime(2026, 9, 28)));
        internet = await db.createCategory('Internet');
        await db.setCategoryPlan(
          internet,
          bill(internet, DateTime(2026, 9, 22)),
        );
        laptop = await db.createCategory('Laptop');
        await db.setCategoryPlan(
          laptop,
          CategoryPlan(
            categoryId: laptop,
            kind: PlanKind.byDate,
            amount: 30000000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 12, 31),
          ),
        );
        await db.setPreference(ReadyKeys.goal(laptop), 'yes');
      });
      await settle(tester);
      await openBudget(tester);
      double top(Key k) => tester.getTopLeft(find.byKey(k)).dy;
      final order = [
        const ValueKey('budget-section-dayToDay'),
        ValueKey('category-row-$fund'),
        const ValueKey('budget-section-bill'),
        ValueKey('category-row-$internet'),
        ValueKey('category-row-$rent'),
        const ValueKey('budget-section-goal'),
        ValueKey('category-row-$laptop'),
        const ValueKey('budget-saved'),
      ];
      // A section's name is above its first row (#489), and they start at
      // the same place across.
      for (var i = 1; i < order.length; i++) {
        expect(
          top(order[i - 1]),
          lessThanOrEqualTo(top(order[i])),
          reason: '$i',
        );
      }
      expect(
        tester.getTopLeft(find.byKey(order[0])).dx,
        tester.getTopLeft(find.byKey(order[1])).dx,
      );
      expect(top(order[1]), lessThan(top(order[2])));
      expect(top(order[2]), lessThan(top(order[3])));
      // No line under a name says what its Left is (#482).
      expect(find.textContaining('Left is what'), findsNothing);
      expect(find.text('Bills'), findsOneWidget);
      expect(find.text('Savings goal needs funding'), findsOneWidget);
      await tester.runAsync(
        () => db.setBudgetAmount(
          laptop,
          DateTime(2026, 9),
          DateTime(2026, 9, 30),
          7500000,
        ),
      );
      await settle(tester);
      expect(find.text('Savings goal on track'), findsOneWidget);
      // Money built up has a Group as any As needed category does.
      await editCategory(tester, 'Car repairs');
      expect(find.byKey(const ValueKey('category-group')), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('a day-to-day category under its plan with money already in '
        'says how much of it is in, and asks nothing (#764, #856)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1728, 1000));
      var data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await tester.runAsync(
        () => db.changeCategoryPlan(
          groceries,
          CategoryPlan(
            categoryId: groceries,
            kind: PlanKind.each,
            amount: 90000000,
            start: DateTime(2026, 9, 1),
          ),
          DateTime(2026, 9, 16),
        ),
      );
      await settle(tester);
      await openBudget(tester);
      // Nothing in yet: it's short of its plan.
      expect(amountOf(tester, 'assigned-$groceries'), '₮0 of ₮900,000');
      expect(toneIn(tester, 'assigned-$groceries'), Mid.gold);
      expect(find.textContaining('Assign ₮'), findsNothing);
      expect(saidOnPoint('Planned ₮900,000 a month'), findsWidgets);
      // ₮892,000 of it assigned, as after ₮8,000 moved to another
      // category: the rest isn't asked back in blue all month.
      await tester.tap(find.byKey(ValueKey('assigned-$groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '892000',
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(amountOf(tester, 'assigned-$groceries'), '₮892,000 of ₮900,000');
      expect(toneIn(tester, 'assigned-$groceries'), Mid.ink2);
      expect(saidOnPoint('to be on track'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('plans: the four kinds, Assign, the top button, ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), gifts = id('Gifts');
      final tuition = id('Tuition'), clothing = id('Clothing');
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      String preview() =>
          tester.widget<Text>(find.byKey(const ValueKey('plan-preview'))).data!;
      Future<void> type(String key, String text) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          text,
        );
        // What was typed can add a line: Edit scrolls until Save shows.
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      // A click that writes to the database: in real time, so each write
      // in a chain gets its turn.
      Future<void> click(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey(key)));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      Future<void> save() => click('edit-save');

      // A choice that makes Edit taller: it scrolls until Save is in view.
      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      // No plans yet: nothing to assign at the top.
      expect(find.byKey(const ValueKey('fill-categories')), findsNothing);

      // Groceries, spent through the month: Edit in its menu opens it
      // under the row, with no plan to begin with; the line says what a
      // plan comes to; Enter saves.
      await editCategory(tester, 'Groceries');
      expect(
        find.byKey(ValueKey('category-editor-$groceries')),
        findsOneWidget,
      );
      // No due date, and an amount each month.
      await type('plan-amount', '900000');
      expect(preview(), '₮900,000 a month');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('category-editor-$groceries')), findsNothing);
      await reload();
      expect(data.plans[groceries]!.kind, PlanKind.each);
      expect(data.plans[groceries]!.amount, 90000000);
      // Nothing assigned yet, so the line is named as the plan, apart
      // from the Assigned beside it (#467).
      expect(saidOnPoint('Planned ₮900,000 a month'), findsWidgets);

      // Once the plan's part is in, Assigned says what the line said, so
      // the line goes (#467).
      await assignOnRow(tester, groceries, '900000');
      await reload();
      expect(data.budgetAmounts.single.amount, 90000000);
      expect(amountOf(tester, 'assigned-$groceries'), '₮900,000 of ₮900,000');
      expect(find.textContaining('₮900,000 a month'), findsNothing);

      // Tuition, a bill due on a date. September to January is five parts.
      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '2000000');
      // The date is still missing: Save outlines it and stays.
      await save();
      expect(find.byKey(ValueKey('category-editor-$tuition')), findsOneWidget);
      await type('plan-date', '2027.01.15');
      expect(preview(), '₮2,000,000 by 2027.01.15 · ₮400,000 a month');
      // The example reads as the row will (#856).
      String will(String key) => tester
          .widget<Text>(find.byKey(ValueKey('preview-$key')))
          .textSpan!
          .toPlainText();
      expect(will('left'), '₮0 of ₮2,000,000');
      expect(will('assigned'), '₮0 of ₮400,000');
      expect(will('spent'), '₮0');
      // Nothing else beside it: no "Assign ₮400,000" (owner, 2026-12-24).
      expect(find.textContaining('Assign ₮'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('plan-repeat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-repeat-12')));
      await tester.pumpAndSettle();
      expect(find.text('Every year'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_open.png'),
      );
      await save();
      await reload();
      expect(data.plans[tuition]!.due, DateTime(2027, 1, 15));
      expect(data.plans[tuition]!.everyMonths, 12);
      expect(data.plans[tuition]!.start, DateTime(2026, 9, 16));

      // Gifts, a set amount that builds.
      await editCategory(tester, 'Gifts');
      await type('plan-amount', '50000');
      await save();
      expect(saidOnPoint('Planned ₮50,000 a month'), findsWidgets);

      // Clothing, an amount by a date, once: September to December is
      // four parts.
      await editCategory(tester, 'Clothing');
      await pick('plan-type-bill');
      await type('plan-amount', '600000');
      await type('plan-date', '2026.12.31');
      expect(preview(), '₮600,000 by 12.31 · ₮150,000 a month');
      await save();

      // Tuition is paid from savings. The three additional plans fit
      // across the two banks but would exceed Checking alone.
      await tester.runAsync(
        () => db.setCategoryMoney(
          tuition,
          currency: Currency.mnt,
          paidFrom: data.openAccounts
              .singleWhere((a) => a.name == 'Khan Savings')
              .id,
        ),
      );
      await settle(tester);

      // The top button does it, in one undo; no amounts in it.
      expect(find.text('Fill categories'), findsOneWidget);
      // Back to the top of the list: opening Tuition's plan scrolled it.
      await reveal(tester, find.byKey(ValueKey('category-row-$groceries')));
      await tester.pumpAndSettle();
      // The top is one number: September's income, less what was assigned
      // and what categories overspent. No bank figure is in it: ₮16,868,950
      // sits in the accounts, and it isn't on this page. What made it is on
      // the rows (owner, 2026-12-24). ₮350,000 of it paid what the Visa
      // already owed when the budget began.
      expect(find.byKey(const ValueKey('budget-sum')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data,
        // Whole tugriks, rounded down.
        '₮954,909',
      );
      expect(find.text('Income'), findsWidgets);
      expect(find.byKey(const ValueKey('you-have')), findsNothing);
      expect(find.text('Cash & bank'), findsNothing);
      expect(find.text('In categories'), findsNothing);
      expect(find.textContaining('16,868,950'), findsNothing);
      // The button stands beside Add category, level with it (owner,
      // 2026-12-24).
      final fill = tester.getRect(
        find.byKey(const ValueKey('fill-categories')),
      );
      final add = tester.getRect(find.byKey(const ValueKey('add-category')));
      expect(add.left - fill.right, 10);
      expect((fill.top, fill.bottom), (add.top, add.bottom));
      // What the month's recurring payments still ask, below the rows.
      expect(
        find.text('₮550,000 still to set aside in September'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plans.png'),
      );
      await click('fill-categories');
      await reload();
      expect(
        {for (final b in data.budgetAmounts) b.categoryId: b.amount},
        {
          groceries: 90000000,
          tuition: 40000000,
          gifts: 5000000,
          clothing: 15000000,
        },
      );
      expect(find.text('Assigned ₮600,000 to 3 categories'), findsOneWidget);
      expect(find.byKey(const ValueKey('fill-categories')), findsNothing);
      // A bill on track says nothing: one line, a word only when it matters
      // (#365).
      expect(find.byKey(ValueKey('plan-state-$tuition')), findsNothing);
      expect(find.textContaining('on track'), findsNothing);
      // No words beside the amounts (#856): what's left to spend, what's
      // set aside of a payment, what's saved. A bar only on money to spend.
      expect(amountOf(tester, 'left-$groceries'), '₮623,349');
      expect(toneIn(tester, 'left-$groceries'), Mid.gold);
      expect(find.byKey(ValueKey('bar-$groceries')), findsOneWidget);
      expect(find.byKey(ValueKey('bar-$clothing')), findsNothing);
      expect(amountOf(tester, 'left-$clothing'), '₮150,000 of ₮600,000');
      expect(amountOf(tester, 'assigned-$clothing'), '₮150,000 of ₮150,000');
      expect(amountOf(tester, 'left-${id('Transport')}'), '₮120,000 overspent');
      expect(toneIn(tester, 'left-${id('Transport')}'), Mid.coral);
      // The list at its top, where no section's name is stuck over rows.
      await shown(tester, find.byKey(ValueKey('category-row-$groceries')));
      double top(Key k) => tester.getTopLeft(find.byKey(k)).dy;
      // In sections by type (#469): As needed, then Bills,
      // grouped by how often (owner, 2026-12-02): Tuition, every year,
      // before Clothing, once, which comes last. No funds or goals: no
      // heading.
      const bills = ValueKey('budget-section-bill');
      expect(
        top(const ValueKey('budget-section-dayToDay')),
        lessThanOrEqualTo(top(ValueKey('category-row-$groceries'))),
      );
      // What a bill's Left is, is said when it's pointed at, not on a line
      // under the heading (#482).
      expect(find.textContaining('Left is what'), findsNothing);
      expect(find.byKey(const ValueKey('budget-section-fund')), findsNothing);
      expect(find.byKey(const ValueKey('budget-section-goal')), findsNothing);
      expect(top(ValueKey('category-row-$groceries')), lessThan(top(bills)));
      expect(
        top(bills),
        lessThanOrEqualTo(top(ValueKey('category-row-$tuition'))),
      );
      expect(
        top(ValueKey('category-row-$tuition')),
        lessThan(top(ValueKey('category-row-$clothing'))),
      );
      expect(find.text('EVERY YEAR'), findsOneWidget);
      expect(find.text('ONCE'), findsOneWidget);
      expect(find.byKey(ValueKey('due-$tuition')), findsOneWidget);

      expect(
        top(ValueKey('category-row-$clothing')),
        lessThan(top(const ValueKey('budget-saved'))),
      );
      // Under them, the month's totals (#273): what was assigned, and what
      // every category spent.
      expect(amountOf(tester, 'total-assigned-MNT'), '₮1,500,000');
      final sept = Budget.of(
        data,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: DateTime(2026, 9, 16),
      );
      expect(
        amountOf(tester, 'total-spent-MNT'),
        formatGlance(
          sept.lines.values.fold(0, (s, l) => s + l.spent),
          up: true,
        ),
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plans_assigned.png'),
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.budgetAmounts.map((b) => b.categoryId), [groceries]);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      await reload();
      expect(data.budgetAmounts, hasLength(4));

      // Edit, from the menu (the line under the name is gone now that
      // Assigned says it, #467); saving No plan says so, and ⌘Z
      // brings it back. The toast goes first: it sits over the rows.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await editCategory(tester, 'Gifts');
      // An empty amount is no plan.
      await type('plan-amount', '');
      await save();
      await reload();
      expect(data.plans[gifts], isNull);
      expect(find.text('Remove the plan for Gifts'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[gifts]!.kind, PlanKind.each);

      // Rollover? is the one question about what a month leaves (owner,
      // 2026-12-24). A category saved before then as built up for later
      // stays one when its Edit is saved, with its limit in view: nothing
      // asks about it, so nothing may change it unseen.
      await tester.runAsync(
        () => db.changeCategoryPlan(
          groceries,
          CategoryPlan(
            categoryId: groceries,
            kind: PlanKind.each,
            amount: 90000000,
            start: data.plans[groceries]!.start,
            spentEach: false,
            upTo: 300000000,
          ),
          DateTime(2026, 9, 16),
        ),
      );
      await settle(tester);
      Future<void> press(String key) async {
        await reveal(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      await editCategory(tester, 'Groceries');
      expect(find.text('Rollover?'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-up-to')), findsOneWidget);
      // No and back to Yes leaves it as it was.
      await press('plan-carry-off');
      await press('plan-carry-on');
      await type('plan-amount', '800000');
      await save();
      await reload();
      expect(data.plans[groceries]!.amount, 80000000);
      expect(data.plans[groceries]!.spentEach, isFalse);
      expect(data.plans[groceries]!.rollover, isTrue);

      // No: it goes back when the month ends, so the forecast takes it out
      // day by day. Yes again keeps it, and the forecast still does.
      await editCategory(tester, 'Groceries');
      await press('plan-carry-off');
      await type('plan-amount', '900000');
      await save();
      await reload();
      expect(data.plans[groceries]!.spentEach, isTrue);
      expect(data.plans[groceries]!.rollover, isFalse);
      // Assigned already says ₮900,000: only what the plan adds (#467).
      expect(
        saidOnPoint('what’s left goes back to Left to assign'),
        findsWidgets,
      );
      // Clothing saves for a date, so it sits under Bills, lower down.
      await openEdit(tester, clothing);
      await type('plan-amount', '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byKey(ValueKey('category-editor-$clothing')), findsNothing);
      await reload();
      expect(data.plans[clothing]!.amount, 60000000);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('Custom…: the second Tuesday of the month, three times', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final clothing = data.categories
          .firstWhere((c) => c.name == 'Clothing')
          .id;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      Future<void> type(String key, String text) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          text,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      await editCategory(tester, 'Clothing');
      await pick('plan-type-bill');
      await type('plan-amount', '300000');
      await type('plan-date', '2026.10.15');
      // Custom… opens the block: every 1 month, on a weekday, ends after
      // 3 times.
      await pick('plan-repeat');
      await pick('plan-repeat-custom');
      expect(find.byKey(const ValueKey('plan-every-n')), findsOneWidget);
      expect(find.text('Day of the month'), findsOneWidget);
      // Picking A weekday starts from the date: 10.15 is the third
      // Thursday.
      await pick('plan-nth-on');
      expect(find.text('third'), findsOneWidget);
      expect(find.text('Thursday'), findsOneWidget);
      await pick('plan-nth');
      await pick('plan-nth-2');
      await pick('plan-nth-weekday');
      await pick('plan-nth-weekday-2');
      await pick('plan-ends-count');
      await type('plan-end-count', '3');
      // The whole panel in the picture, from its heading.
      await reveal(tester, find.byKey(const ValueKey('edit-name')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_custom.png'),
      );
      await reveal(tester, find.byKey(const ValueKey('edit-save')));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await reload();
      final plan = data.plans[clothing]!;
      expect((plan.everyMonths, plan.nth, plan.nthWeekday), (1, 2, 2));
      expect(plan.endCount, 3);
      // October's second Tuesday (10.13) is before 10.15: the bills are
      // November's, December's and January's, then no more.
      expect(Budget.dueAfter(plan, 0), DateTime(2026, 11, 10));
      expect(Budget.lastDue(plan), DateTime(2027, 1, 12));
      // Opened again, the block shows what was saved.
      await editCategory(tester, 'Clothing');
      expect(find.text('second'), findsOneWidget);
      expect(find.text('Tuesday'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-end-count')), findsOneWidget);
      // Every 2 weeks on Monday and Thursday instead.
      await pick('plan-every-unit');
      await pick('plan-every-unit-weeks');
      await type('plan-every-n', '2');
      await pick('plan-weekday-1');
      await pick('plan-weekday-4');
      await pick('plan-ends-never');
      await reveal(tester, find.byKey(const ValueKey('edit-save')));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await reload();
      final weekly = data.plans[clothing]!;
      expect(weekly.everyDays, 14);
      expect(weekly.weekdays, [1, 4]);
      expect(weekly.endCount, isNull);
      expect(Budget.dueAfter(weekly, 0), DateTime(2026, 10, 15));
      expect(Budget.dueAfter(weekly, 1), DateTime(2026, 10, 26));
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('a bill twice a month: both days asked for, and shown again', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final tuition = data.categories.firstWhere((c) => c.name == 'Tuition').id;
      final checking = data.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> type(String key, String text) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          text,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '500000');
      await pick('money-accounts');
      await pick('money-account-$checking');
      await pick('plan-repeat');
      await pick('plan-repeat-twice');
      // The days replace the date, and there's nothing in them to begin
      // with.
      expect(find.byKey(const ValueKey('plan-date')), findsNothing);
      expect(find.text('Twice a month'), findsOneWidget);
      // When it starts may be left empty: this month (#356).
      expect(find.byKey(const ValueKey('plan-start')), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);
      await save();
      // Without them Save doesn't save.
      expect(find.byKey(const ValueKey('edit-save')), findsOneWidget);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.plans[tuition], isNull);
      await type('plan-day1', '1');
      await type('plan-day2', '15');
      // The window keeps up as they're typed: what each month sets aside
      // is on the row's own line, nowhere else (owner, 2026-12-24).
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('plan-preview'))).data,
        '₮500,000 due 09.01 · ₮1,000,000 this month',
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_twice.png'),
      );
      await save();
      data = (await tester.runAsync(db.loadLedger))!;
      final plan = data.plans[tuition]!;
      expect(plan.monthDays, [1, 15]);
      expect(plan.everyMonths, isNull);
      expect(plan.due!.day, 1);
      expect(plan.paidFrom, checking);
      // Open again: the same days, under the same choice.
      await editCategory(tester, 'Tuition');
      expect(find.text('Twice a month'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-day2')))
            .controller!
            .text,
        '15',
      );
      // Starts later: its first bill is the first of its days from then.
      final y = plan.due!.year + 1;
      await type('plan-start', '$y.03.05');
      await save();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.plans[tuition]!.due, DateTime(y, 3, 15));
      expect(data.plans[tuition]!.monthDays, [1, 15]);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets(
      'an end before the first payment is said under it, and still saves (#800)',
      (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        var data = (await tester.runAsync(db.loadLedger))!;
        final tuition = data.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id;
        Future<void> pick(String key) async {
          await shown(tester, find.byKey(ValueKey(key)));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey(key)));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pumpAndSettle();
        }

        Future<void> type(String key, String text) async {
          await shown(tester, find.byKey(ValueKey(key)));
          await tester.enterText(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(EditableText),
              matchRoot: true,
            ),
            text,
          );
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pumpAndSettle();
        }

        await editCategory(tester, 'Tuition');
        await pick('plan-type-bill');
        await type('plan-amount', '500000');
        await pick('plan-repeat');
        await pick('plan-repeat-twice');
        await type('plan-day1', '1');
        await type('plan-day2', '16');
        await type('plan-start', '2030.01.01');
        await pick('plan-ends-date');
        // The year left a year early: no payment would ever come.
        await type('plan-end-date', '2029.03.16');
        final note = find.byKey(const ValueKey('plan-end-note'));
        expect(note, findsOneWidget);
        expect(
          find.text(
            'This ends on 2029.03.16, before the first payment on '
            '2030.01.01, so no payments will be scheduled.',
          ),
          findsOneWidget,
        );
        // The right year: nothing to say.
        await type('plan-end-date', '2030.03.16');
        expect(note, findsNothing);
        // A calendar beside it, on the month typed, as Due has: a day
        // clicked fills it in and closes it.
        expect(find.text('March 2030'), findsOneWidget);
        await tester.tap(
          find.descendant(of: find.byType(Calendar), matching: find.text('20')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Calendar), findsNothing);
        expect(find.text('2030.03.20'), findsOneWidget);
        // Warn, don't block: it saves as typed.
        await type('plan-end-date', '2029.03.16');
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.plans[tuition]!.endDate, DateTime(2029, 3, 16));
        await tidy(tester, db);
      },
    );

    testWidgets('a plan paid from an account schedules its bill; a cap; ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final tuition = id('Tuition'), gifts = id('Gifts');
      final checking = data.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      Future<void> type(String key, String text) async {
        // With the step band over the tabs (#487) the list is two rows
        // shorter: a field low in Edit may not be built until it's
        // scrolled to.
        if (find.byKey(ValueKey(key)).evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -200));
          await tester.pumpAndSettle();
        }
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          text,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        // The panel can reach past the window's edge (the goal question
        // makes it taller).
        await reveal(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        // The panel can have grown past the window's edge (Custom…).
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      Iterable<TxnData> bills() =>
          data.txns.where((x) => x.planCategoryId == tuition && x.scheduled);

      // Tuition on 01.15, paid from TDB Checking: a scheduled row there,
      // named by its category.
      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '2000000');
      await type('plan-date', '2027.01.15');
      // Opened low in the list, the panel's lower rows can sit under the
      // window's edge until it scrolls.
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      // One control for the account (#180): TDB Checking, its Paid
      // from, is where the bill is scheduled.
      await pick('money-accounts');
      await pick('money-account-$checking');
      expect(
        find.textContaining('The payment shows in TDB Checking'),
        findsOneWidget,
      );
      // Every six months, typed under "Every…" (a gap the presets don't
      // offer).
      await pick('plan-repeat');
      await pick('plan-repeat-custom');
      await type('plan-every-n', '6');
      await pick('plan-every-unit');
      await pick('plan-every-unit-months');
      expect(find.text('Custom'), findsOneWidget);
      await save();
      await reload();
      expect(data.plans[tuition]!.everyMonths, 6);
      final bill = bills().single;
      expect(bill.date, DateTime(2027, 1, 15));
      expect(
        bill.entries.singleWhere((e) => e.accountId == checking).amount,
        -200000000,
      );
      expect(
        data.registerFor(checking).scheduled.map((r) => r.payee),
        contains('Tuition'),
      );
      // ⌘Z takes the plan and its bill away together.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[tuition], isNull);
      expect(bills(), isEmpty);

      // Gifts, saved as built up for later: a set amount up to what it holds
      // at most.
      await tester.runAsync(
        () => db.setPreference(BudgetKeys.fund(gifts), 'yes'),
      );
      await settle(tester);
      await editCategory(tester, 'Gifts');
      // With the step band over the tabs (#487) the list is two rows
      // shorter, and the card can sit under the section's name.
      await type('plan-amount', '50000');
      await type('plan-up-to', '200000');
      await save();
      await reload();
      expect(data.plans[gifts]!.upTo, 20000000);
      expect(saidOnPoint('₮50,000 a month · up to ₮200,000'), findsWidgets);
      await tidy(tester, db);
    });

    testWidgets('a budget line: a group, a note, one month of its own, and '
        'clearing a month, each undone with ⌘Z (#100)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final gifts = id('Gifts'), clothing = id('Clothing');
      final sep = DateTime(2026, 9);
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      Future<void> type(String key, String text) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          text,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      // Gifts: ₮50,000 a month, ₮80,000 just for September, in a new
      // group, with a note.
      await editCategory(tester, 'Gifts');
      // Asked only once there's a set amount.
      expect(find.byKey(const ValueKey('plan-once')), findsNothing);
      await type('plan-amount', '50000');
      expect(find.text('Just for September'), findsOneWidget);
      await type('plan-once', '80000');
      expect(find.text('Back to ₮50,000 in October.'), findsOneWidget);
      await pick('category-group');
      await pick('category-group-new');
      await type('category-new-group', 'Family');
      await type('category-note', 'Birthdays and Tsagaan Sar');
      await reveal(tester, find.byKey(const ValueKey('edit-name')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_line_edit.png'),
      );
      await save();
      await reload();
      expect(data.plans[gifts]!.amount, 5000000);
      expect(data.plans[gifts]!.once, {sep: 8000000});
      expect(data.accounts[gifts]!.budgetGroup, 'Family');
      expect(data.accounts[gifts]!.note, 'Birthdays and Tsagaan Sar');
      expect(
        saidOnPoint('₮80,000 in September only, then ₮50,000 a month'),
        findsWidgets,
      );
      expect(find.byKey(const ValueKey('budget-group-Family')), findsOneWidget);
      // The note is a mark after the name, whole when pointed at, and the
      // row is as tall as one with nothing to say (#483).
      expect(find.byKey(ValueKey('category-note-$gifts')), findsOneWidget);
      expect(find.text('Birthdays and Tsagaan Sar'), findsNothing);
      expect(find.byTooltip('Birthdays and Tsagaan Sar'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(ValueKey('category-$gifts'))).height,
        tester.getSize(find.byKey(ValueKey('category-$clothing'))).height,
      );
      expect(
        tester.getSize(find.byKey(ValueKey('category-$gifts'))).height,
        40,
      );
      // Clothing joins the group from the list: one heading over both.
      await editCategory(tester, 'Clothing');
      await pick('category-group');
      await pick('category-group-Family');
      await save();
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, 'Family');
      expect(find.byKey(const ValueKey('budget-group-Family')), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_line_group.png'),
      );
      // Under it, after the categories in no group.
      final heading = tester.getTopLeft(
        find.byKey(const ValueKey('budget-group-Family')),
      );
      expect(tester.getTopLeft(find.text('Gifts')).dy, greaterThan(heading.dy));
      expect(
        tester.getTopLeft(find.text('Groceries')).dy,
        lessThan(heading.dy),
      );
      // ⌘Z takes Clothing out of it again.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, isNull);
      // ⌘⇧Z puts it back in.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, 'Family');

      // Skip September instead: nothing asked, the line says what comes
      // after.
      await editCategory(tester, 'Gifts');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-once')))
            .controller!
            .text,
        '80,000',
      );
      await pick('plan-once-skip');
      expect(
        find.text(
          'Nothing set aside in September. Back to ₮50,000 in October.',
        ),
        findsOneWidget,
      );
      // Use ₮50,000 goes back to the plan's by the mouse alone.
      expect(find.byKey(const ValueKey('plan-once-usual')), findsOneWidget);
      await save();
      await reload();
      expect(data.plans[gifts]!.once, {sep: 0});
      expect(
        saidOnPoint('Skipped in September, then ₮50,000 a month'),
        findsWidgets,
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[gifts]!.once, {sep: 8000000});

      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets(
      'clearing a month from the period menu, undone with ⌘Z (#100, #762)',
      (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        var data = (await tester.runAsync(db.loadLedger))!;
        int id(String name) =>
            data.categories.firstWhere((c) => c.name == name).id;
        final gifts = id('Gifts'), clothing = id('Clothing');
        final sep = DateTime(2026, 9);
        Future<void> reload() async =>
            data = (await tester.runAsync(db.loadLedger))!;
        // Clear September's Assigned: the window says how much and which
        // end short; Cancel leaves it, Clear takes it, ⌘Z puts it back.
        await tester.runAsync(() async {
          await db.setBudgetAmount(gifts, sep, DateTime(2026, 9, 30), 3000000);
          await db.setBudgetAmount(
            clothing,
            sep,
            DateTime(2026, 9, 30),
            2000000,
          );
          // As the first amount typed on the page records it.
          await db.setPreference(BudgetKeys.began, '2026-09-01');
          // Groceries spent more than this: cleared, it ends September short.
          await db.setBudgetAmount(
            id('Groceries'),
            sep,
            DateTime(2026, 9, 30),
            10000000,
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        await reload();
        int assigned() => data.budgetAmounts
            .where((b) => !b.date.isBefore(sep) && b.date.month == 9)
            .fold<int>(0, (sum, b) => sum + b.amount);
        final before = assigned();
        expect(before, greaterThan(0));
        final menu = find.byKey(const ValueKey('period-menu'));
        await tester.tap(menu);
        await tester.pumpAndSettle();
        final clear = find.byKey(const ValueKey('clear-assigned'));
        expect(clear, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('budget-total-MNT')),
            matching: clear,
          ),
          findsNothing,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: clear, matching: find.byType(Text)),
              )
              .data,
          'Clear September’s Assigned…',
        );
        await tester.ensureVisible(clear);
        await tester.pumpAndSettle();
        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(find.text('Clear September’s Assigned?'), findsOneWidget);
        // Groceries had spent more than its ₮100,000: that much was
        // covering its spending, and only ₮50,000 comes back (budget
        // review).
        expect(
          find.text('₮150,000.00 comes out of 3 categories.'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Left to assign goes up ₮50,000.00; ₮100,000.00 was covering what '
            'was already spent.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('176,650.50 → '), findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/budget_clear_window.png'),
        );
        await tester.tap(find.byKey(const ValueKey('clear-assigned-cancel')));
        await tester.pumpAndSettle();
        await reload();
        expect(assigned(), before);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('clear-assigned-confirm')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        await reload();
        expect(assigned(), 0);
        expect(clear, findsNothing);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await reload();
        expect(assigned(), before);
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        await reload();
        expect(assigned(), 0);
        await tidy(tester, db);
      },
      tags: 'picture',
    );

    testWidgets(
      'Clear on a second currency in the menu clears only that currency (#753)',
      (tester) async {
        final db = await pumpLedger(tester);
        final sep = DateTime(2026, 9), end = DateTime(2026, 9, 30);
        late int travel, gifts, groceries;
        await tester.runAsync(() async {
          final usd = await db.createAccount(
            name: 'Dollar account',
            type: AccountType.asset,
            currency: Currency.usd,
          );
          await db.postOpeningBalance(
            accountId: usd,
            date: sep,
            balance: 50000,
          );
          travel = await db.createCategory('Travel', currency: Currency.usd);
          await db.setBudgetAmount(travel, sep, end, 20000);
          await db.setPreference(BudgetKeys.began, '2026-09-01');
          groceries = (await db.loadLedger()).categories
              .firstWhere((c) => c.name == 'Groceries')
              .id;
          await db.setBudgetAmount(groceries, sep, end, 10000000);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await openBudget(tester);
        // The menu also works with a single category and no Total.
        final menu = find.byKey(const ValueKey('period-menu'));
        await tester.tap(menu);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('clear-assigned-USD')),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          gifts = await db.createCategory('Gifts', currency: Currency.usd);
          await db.setBudgetAmount(gifts, sep, end, 5000);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        final clearUsd = find.byKey(const ValueKey('clear-assigned-USD'));
        expect(find.textContaining('· USD'), findsWidgets);
        await tester.ensureVisible(clearUsd);
        await tester.pumpAndSettle();
        await tester.tap(clearUsd);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('clear-assigned-confirm')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        final data = (await tester.runAsync(db.loadLedger))!;
        int assigned(int id) => data.budgetAmounts
            .where((b) => b.categoryId == id && b.date.month == 9)
            .fold<int>(0, (sum, b) => sum + b.amount);
        expect(assigned(travel), 0);
        expect(assigned(gifts), 0);
        // The tugrik's Assigned is untouched, and its Clear still there.
        expect(assigned(groceries), 10000000);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('clear-assigned')), findsOneWidget);
        expect(clearUsd, findsNothing);
        await tidy(tester, db);
      },
    );

    testWidgets('Fill categories stops when the money runs out, and ⌘Z '
        'takes it back (owner, 2026-12-24)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      // ₮20,000,000 a month for Groceries, with September's ₮2,500,000 of
      // income to give out (what the accounts hold is no part of it).
      await tester.runAsync(
        () => db.setCategoryPlan(
          groceries,
          CategoryPlan(
            categoryId: groceries,
            kind: PlanKind.each,
            amount: 2000000000,
            start: DateTime(2026, 9, 1),
          ),
        ),
      );
      await openBudget(tester);
      await settle(tester);
      Future<int> given() async =>
          (await tester.runAsync(db.loadLedger))!.budgetAmounts
              .where((b) => b.categoryId == groceries)
              .fold<int>(0, (sum, b) => sum + b.amount);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('fill-categories')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // Never more than there is: the ₮2,500,000 less the ₮295,090.50 other
      // categories had already spent, which counts from the first amount,
      // the ₮350,000 paid on what the Visa owed before, and the ₮500,000
      // transferred to savings. Only Checking pays for Groceries.
      expect(await given(), 250000000 - 29509050 - 35000000 - 50000000);
      String left(String name) {
        final id = data.balanceSheetAccounts
            .singleWhere((a) => a.name == name)
            .id;
        return tester
            .widget<Text>(find.byKey(ValueKey('left-in-account-$id')))
            .data!;
      }

      expect(left('Khan Savings'), formatShort(50000000));
      expect(left('TDB Checking'), formatShort(0));
      expect(find.byKey(const ValueKey('assigned-over')), findsNothing);
      // Nothing is left for the button to do.
      expect(find.byKey(const ValueKey('fill-categories')), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await given(), 0);
      expect(find.byKey(const ValueKey('fill-categories')), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('Fix over-allocation opens filled in from what can wait, and a '
        'Must have is left alone (#901)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final gifts = id('Gifts'), tuition = id('Tuition');
      final sep = DateTime(2026, 9, 1), end = DateTime(2026, 9, 30);
      // Over-allocated by ₮350,000, as in the next test.
      await tester.runAsync(() async {
        await db.setPreference(BudgetKeys.began, '2026-09-01');
        await db.setBudgetAmount(tuition, sep, end, 165000000);
        await db.setBudgetAmount(gifts, sep, end, 27825900);
        await db.setPreference(BudgetKeys.importance(gifts), 'canWait');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await openBudget(tester);
      await settle(tester);
      String typed(int c) => tester
          .widget<TextField>(find.byKey(ValueKey('take-back-$c')))
          .controller!
          .text;
      String after() => tester
          .widget<Text>(find.byKey(const ValueKey('take-back-after')))
          .data!;
      double top(Finder f) => tester.getTopLeft(f).dy;
      Finder level(String x) => find.byKey(ValueKey('take-back-level-$x'));
      await tester.tap(find.byKey(const ValueKey('take-back')));
      await tester.pumpAndSettle();
      // All Gifts has goes, and the rest is the person's to pick.
      expect(typed(gifts), '278,259');
      expect(typed(tuition), '');
      expect(after(), 'Still over-allocated by ₮71,741');
      expect(
        top(level('canWait')),
        lessThan(top(find.byKey(ValueKey('take-back-$gifts')))),
      );
      expect(
        top(level('mustHave')),
        greaterThan(top(find.byKey(ValueKey('take-back-$gifts')))),
      );
      expect(level('important'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('take-back-cancel')));
      await tester.pumpAndSettle();
      // An Important one is next, for only what is still needed.
      await tester.runAsync(() async {
        await db.setPreference(BudgetKeys.importance(tuition), 'important');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('take-back')));
      await tester.pumpAndSettle();
      expect(typed(gifts), '278,259');
      expect(typed(tuition), '71,741');
      expect(after(), 'No longer over-allocated');
      await tester.tap(find.byKey(const ValueKey('take-back-cancel')));
      await tester.pumpAndSettle();
      // A payment still due this month is left to the person, whatever its
      // level.
      await tester.runAsync(() async {
        await db.setCategoryPlan(
          tuition,
          CategoryPlan(
            categoryId: tuition,
            kind: PlanKind.byDate,
            amount: 165000000,
            start: sep,
            due: DateTime(2026, 9, 29),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('take-back')));
      await tester.pumpAndSettle();
      expect(typed(gifts), '278,259');
      expect(typed(tuition), '');
      await tester.tap(find.byKey(const ValueKey('take-back-cancel')));
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('Fill categories gives to a Must have before one that can '
        'wait (#901)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), gifts = id('Gifts');
      // Each asks for more than there is.
      await tester.runAsync(() async {
        for (final c in [groceries, gifts]) {
          await db.setCategoryPlan(
            c,
            CategoryPlan(
              categoryId: c,
              kind: PlanKind.each,
              amount: 2000000000,
              start: DateTime(2026, 9, 1),
            ),
          );
        }
      });
      Future<int> given(int c) async =>
          (await tester.runAsync(db.loadLedger))!.budgetAmounts
              .where((b) => b.categoryId == c)
              .fold<int>(0, (sum, b) => sum + b.amount);
      await openBudget(tester);
      for (final (wait, first) in [(groceries, gifts), (gifts, groceries)]) {
        await tester.runAsync(() async {
          await db.setPreference(BudgetKeys.importance(wait), 'canWait');
          await db.setPreference(BudgetKeys.importance(first), null);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('fill-categories')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        expect(await given(first), greaterThan(0));
        // Only what it had already spent, which takes nothing from what's
        // left to assign: Groceries' ₮276,650.50, and nothing in Gifts.
        expect(await given(wait), wait == groceries ? 27665050 : 0);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
      }
      // The Safety net still comes last: Groceries, which can wait here,
      // gets the money before it.
      final net = data.accounts.values.firstWhere(isSafetyNet).id;
      await tester.runAsync(() async {
        await db.setCategoryPlan(gifts, null);
        await db.setPreference(BudgetKeys.importance(groceries), 'canWait');
        await db.setCategoryPlan(
          net,
          CategoryPlan(
            categoryId: net,
            kind: PlanKind.each,
            amount: 2000000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('fill-categories')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(await given(groceries), greaterThan(27665050));
      expect(await given(net), 0);
      await tidy(tester, db);
    });

    testWidgets(
      'Over-allocated: Fix over-allocation takes money back from the ones '
      'picked, with one undo (owner, 2026-12-24)',
      (tester) async {
        final db = await pumpLedger(tester, size: const Size(1440, 960));
        var data = (await tester.runAsync(db.loadLedger))!;
        int id(String name) =>
            data.categories.firstWhere((c) => c.name == name).id;
        final gifts = id('Gifts'), tuition = id('Tuition');
        final sep = DateTime(2026, 9, 1), end = DateTime(2026, 9, 30);
        // ₮2,500,000 came in; ₮1,928,259 is given out, ₮571,741 overspent
        // and ₮350,000 paid on what the Visa owed before.
        await tester.runAsync(() async {
          await db.setPreference(BudgetKeys.began, '2026-09-01');
          await db.setBudgetAmount(tuition, sep, end, 165000000);
          await db.setBudgetAmount(gifts, sep, end, 27825900);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await openBudget(tester);
        await settle(tester);
        String over() => tester
            .widget<Text>(find.byKey(const ValueKey('assigned-over')))
            .data!;
        expect(find.text('Over-allocated'), findsOneWidget);
        expect(over(), '₮350,000');
        expect(find.byKey(const ValueKey('fill-categories')), findsNothing);
        // Nothing of it is spent: green on the row, over-allocated or not
        // (owner, 2026-12-25). The total is coral.
        expect(toneIn(tester, 'left-$gifts'), Mid.green);
        expect(toneIn(tester, 'total-left-MNT'), Mid.coral);
        await expectLater(
          find.byType(LedgerScreen),
          matchesGoldenFile('goldens/budget_short.png'),
        );

        final button = find.byKey(const ValueKey('take-back'));
        // Beside Add category, where Fill categories is while there's money
        // left (owner, 2026-12-24).
        expect(
          tester.getRect(find.byKey(const ValueKey('add-category'))).left -
              tester.getRect(button).right,
          10,
        );
        Finder left(int c) => find.byKey(ValueKey('take-back-left-$c'));
        String after() => tester
            .widget<Text>(find.byKey(const ValueKey('take-back-after')))
            .data!;
        // Cancel changes nothing.
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(after(), 'Still over-allocated by ₮350,000');
        await tester.tap(find.byKey(const ValueKey('take-back-cancel')));
        await tester.pumpAndSettle();
        expect(over(), '₮350,000');

        await tester.tap(button);
        await tester.pumpAndSettle();
        // Only what has money left, never one at zero.
        expect(left(id('Health')), findsNothing);
        // Past what it has is said, not stopped, and counts only as far as
        // what it has.
        await tester.enterText(
          find.byKey(ValueKey('take-back-$gifts')),
          '900000',
        );
        await tester.pumpAndSettle();
        expect(find.text('₮621,741 more than it has left'), findsOneWidget);
        expect(after(), 'Still over-allocated by ₮71,741');
        await tester.enterText(
          find.byKey(ValueKey('take-back-$gifts')),
          '100000',
        );
        await tester.pumpAndSettle();
        expect(after(), 'Still over-allocated by ₮250,000');
        // A click on what Tuition has fills in the rest.
        await tester.tap(left(tuition));
        await tester.pumpAndSettle();
        expect(after(), 'No longer over-allocated');
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/budget_take_back.png'),
        );
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('take-back-confirm')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        Future<int> given(int c) async {
          data = (await tester.runAsync(db.loadLedger))!;
          return data.budgetAmounts
              .where((b) => b.categoryId == c)
              .fold<int>(0, (sum, b) => sum + b.amount);
        }

        expect(await given(gifts), 17825900);
        expect(await given(tuition), 140000000);
        expect(find.text('Reduced 2 categories by ₮350,000'), findsOneWidget);
        expect(find.text('Left to assign'), findsOneWidget);
        expect(button, findsNothing);
        expect(toneIn(tester, 'left-$gifts'), Mid.green);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(await given(gifts), 27825900);
        expect(await given(tuition), 165000000);
        expect(over(), '₮350,000');
        await tidy(tester, db);
      },
      tags: 'picture',
    );

    testWidgets('transactions with no category are counted beside Ledger, and '
        'the count opens them (owner, 2026-12-24)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      final count = find.byKey(const ValueKey('waiting-count'));
      expect(count, findsNothing);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final none = await db.createAccount(
          name: 'Not categorized',
          type: AccountType.expense,
        );
        final checking = data.balanceSheetAccounts.first.id;
        for (final (day, payee) in [(12, 'Nomin'), (13, 'Taxi')]) {
          await db.postTransaction(
            date: DateTime(2026, 9, day),
            payee: payee,
            lines: [
              (accountId: checking, amount: -1800000, cleared: Cleared.cleared),
              (accountId: none, amount: 1800000, cleared: Cleared.cleared),
            ],
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(
        find.descendant(of: count, matching: find.text('2')),
        findsOneWidget,
      );
      // A circle, not stretched to the row (owner, 2026-12-24).
      expect(tester.getSize(count), const Size(20, 20));
      // The page says nothing about them itself.
      expect(find.text('Not categorized'), findsNothing);
      await tester.tap(count);
      await tester.pumpAndSettle();
      expect(find.text('All accounts'), findsWidgets);
      expect(find.text('Nomin'), findsOneWidget);
      expect(find.text('Taxi'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('a goal short of its part is gold: pointing at it says what '
        'to assign, a click offers it on a button, ⌘Z takes it back (owner, '
        '2026-12-25, #856)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 1200));
      // ₮600,000 by 12.25: September to December asks ₮150,000 a month.
      final trip = (await tester.runAsync(() async {
        final id = await db.createCategory('Trip');
        await db.setPreference(ReadyKeys.goal(id), 'yes');
        await db.setCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.byDate,
            amount: 60000000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 12, 25),
          ),
        );
        await db.setBudgetAmount(
          id,
          DateTime(2026, 9),
          DateTime(2026, 9, 30),
          9000000,
        );
        return id;
      }))!;
      await settle(tester);
      await openBudget(tester);
      await shown(tester, find.byKey(ValueKey('category-row-$trip')));
      Future<int> given() async =>
          (await tester.runAsync(db.loadLedger))!.budgetAmounts
              .where((b) => b.categoryId == trip)
              .fold<int>(0, (s, b) => s + b.amount);

      // Only what's saved, never the whole goal.
      expect(amountOf(tester, 'left-$trip'), '₮90,000');
      expect(amountOf(tester, 'assigned-$trip'), '₮90,000 of ₮150,000');
      expect(toneIn(tester, 'left-$trip'), Mid.gold);
      expect(toneIn(tester, 'assigned-$trip'), Mid.gold);

      // Pointed at, either amount says the one sentence, beside itself.
      const says = 'Assign an additional ₮60,000 to be on track';
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final key in ['fix-$trip', 'assigned-$trip']) {
        final amount = find.byKey(ValueKey(key));
        await mouse.moveTo(tester.getCenter(amount));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(find.text(says), findsOneWidget, reason: key);
        expect(
          tester.getRect(find.text(says)).overlaps(tester.getRect(amount)),
          isFalse,
          reason: key,
        );
        if (key == 'fix-$trip') {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/budget_gold_hover.png'),
          );
        }
        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text(says), findsNothing);
      }
      await mouse.removePointer();

      // A click opens Assigned, with the same sentence and its button. Esc
      // closes it and changes nothing.
      await tester.tap(find.byKey(ValueKey('fix-$trip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assign-field')), findsOneWidget);
      expect(find.text(says), findsOneWidget);
      expect(find.text('Assign ₮60,000'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/budget_gold_open.png'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byKey(const ValueKey('assign-more')), findsNothing);
      expect(await given(), 9000000);

      // Typing an amount of their own takes the button away.
      await tester.tap(find.byKey(ValueKey('assigned-$trip')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '300000',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assign-rest')), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      await tester.tap(find.byKey(ValueKey('assigned-$trip')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('assign-rest')));
      await settle(tester);
      expect(await given(), 15000000);
      expect(find.byKey(const ValueKey('assign-field')), findsNothing);
      expect(toneIn(tester, 'left-$trip'), Mid.green);
      expect(toneIn(tester, 'assigned-$trip'), Mid.green);
      expect(find.byKey(ValueKey('fix-$trip')), findsNothing);
      expect(saidOnPoint(says), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await given(), 9000000);
      await redo(tester);
      await settle(tester);
      expect(await given(), 15000000);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('Assign on a gold row stops at what is left to assign, says '
        'so, and Tab reaches it (#858)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 1200));
      final data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      final sep = DateTime(2026, 9), sepEnd = DateTime(2026, 9, 30);
      late int trip;
      Future<LedgerData> now() async => (await tester.runAsync(db.loadLedger))!;
      Future<int> given() async => (await now()).budgetAmounts
          .where((b) => b.categoryId == trip)
          .fold<int>(0, (s, b) => s + b.amount);
      Future<Budget> budget() async => Budget.of(
        await now(),
        start: sep,
        end: sepEnd,
        today: DateTime(2026, 9, 30),
      );
      await tester.runAsync(() async {
        // ₮600,000 by 12.25 asks ₮150,000 a month, ₮90,000 of it in.
        trip = await db.createCategory('Trip');
        // Keep the row and the whole currency at the same limit for
        // this keyboard test. The demo moved ₮500,000 to Savings.
        int bank(String name) =>
            data.balanceSheetAccounts.singleWhere((a) => a.name == name).id;
        final checking = bank('TDB Checking');
        await db.postTransaction(
          date: DateTime(2026, 9, 16),
          lines: [
            (
              accountId: bank('Khan Savings'),
              amount: -50000000,
              cleared: Cleared.cleared,
            ),
            (accountId: checking, amount: 50000000, cleared: Cleared.cleared),
          ],
        );
        await db.setCategoryMoney(
          trip,
          currency: Currency.mnt,
          paidFrom: checking,
        );
        await db.setPreference(ReadyKeys.goal(trip), 'yes');
        await db.setCategoryPlan(
          trip,
          CategoryPlan(
            categoryId: trip,
            kind: PlanKind.byDate,
            amount: 60000000,
            start: sep,
            due: DateTime(2026, 12, 25),
          ),
        );
        await db.setBudgetAmount(trip, sep, sepEnd, 9000000);
        await db.setPreference(BudgetKeys.began, '2026-09-01');
      });
      // Groceries takes all but [left].
      Future<void> leave(int left) async {
        // Twice: the first covers what Groceries overspent, which takes
        // nothing from what is left.
        for (var i = 0; i < 2; i++) {
          final b = await budget();
          final free = b.pools.first.notAssigned;
          await tester.runAsync(
            () => db.setBudgetAmount(
              groceries,
              sep,
              sepEnd,
              b.lines[groceries]!.assigned + free - left,
            ),
          );
        }
        expect((await budget()).pools.first.notAssigned, left);
        await settle(tester);
      }

      await leave(2000050);
      await openBudget(tester);
      await shown(tester, find.byKey(ValueKey('category-row-$trip')));
      final field = find.byKey(const ValueKey('assign-field'));
      final button = find.byKey(const ValueKey('assign-rest'));
      Future<void> open() async {
        await tester.tap(find.byKey(ValueKey('fix-$trip')));
        await tester.pumpAndSettle();
      }

      await open();
      expect(
        find.text('Assign an additional ₮60,000 to be on track'),
        findsOneWidget,
      );
      expect(find.text('Only ₮20,000 is left to assign'), findsOneWidget);
      expect(find.text('Assign ₮20,000'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/budget_gold_only_left.png'),
      );

      // Tab goes to the button, Shift+Tab back, and Esc from it changes
      // nothing. Enter on it assigns.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'assign-rest');
      expect(field, findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'put-in');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(field, findsNothing);
      expect(await given(), 9000000);

      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // All there was, and not over-allocated.
      expect(await given(), 11000050);
      expect((await budget()).pools.first.notAssigned, 0);
      expect(find.byKey(const ValueKey('assigned-over')), findsNothing);

      // Nothing left: it says so, with no button, and Tab goes on.
      await open();
      expect(find.text('Nothing is left to assign'), findsOneWidget);
      expect(button, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'put-in');
      expect(find.text('Nothing is left to assign'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      // ⌘Z from the button takes back what the last one gave, and going on
      // with Tab doesn't write it in again.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await given(), 9000000);
      await redo(tester);
      await settle(tester);
      expect(await given(), 11000050);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await tester.tap(find.byKey(ValueKey('assigned-$trip')));
      await tester.pumpAndSettle();
      await tester.enterText(field, '100000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(await given(), 10000000);
      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await given(), 9000000);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(tester);
      expect(await given(), 9000000);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      // From the button, a click away closes it, and changes nothing.
      await open();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(900, 40), kind: PointerDeviceKind.mouse);
      await settle(tester);
      expect(field, findsNothing);
      expect(button, findsNothing);
      expect(await given(), 9000000);

      // Typing more still works.
      await open();
      await tester.enterText(field, '150000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(await given(), 15000000);
      expect(find.byKey(const ValueKey('assigned-over')), findsOneWidget);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('an overspent row with nothing left to assign offers to cover '
        'it (#871)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1200, 1150));
      final data = (await tester.runAsync(db.loadLedger))!;
      int idOf(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final phone = idOf('Phone & internet'), clothing = idOf('Clothing');
      final sep = DateTime(2026, 9), sepEnd = DateTime(2026, 9, 30);
      Future<Budget> budget() async => Budget.of(
        (await tester.runAsync(db.loadLedger))!,
        start: sep,
        end: sepEnd,
        today: DateTime(2026, 9, 30),
      );
      await tester.runAsync(() async {
        await db.setPreference(BudgetKeys.began, '2026-09-01');
        // ₮50,000 a month, ₮30,000 of it spent and nothing assigned.
        await db.setCategoryPlan(
          phone,
          CategoryPlan(
            categoryId: phone,
            kind: PlanKind.each,
            amount: 5000000,
            start: sep,
          ),
        );
      });
      final before = await budget();
      for (final c in data.categories) {
        final line = before.lines[c.id];
        if (c.id == phone || line == null || line.left >= 0) continue;
        await tester.runAsync(
          () =>
              db.setBudgetAmount(c.id, sep, sepEnd, line.assigned - line.left),
        );
      }
      // Clothing takes all there is.
      final free = (await budget()).pools.first.notAssigned;
      await tester.runAsync(
        () => db.setBudgetAmount(clothing, sep, sepEnd, free),
      );
      expect((await budget()).pools.first.notAssigned, 0);
      expect((await budget()).lines[phone]!.left, -3000000);
      await settle(tester);
      await openBudget(tester);
      await shown(tester, find.byKey(ValueKey('category-row-$phone')));
      final field = find.byKey(const ValueKey('assign-field'));
      Future<void> open() async {
        await tester.tap(find.byKey(ValueKey('assigned-$phone')));
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('Assign ₮30,000'), findsOneWidget);
      expect(
        find.text('Covers what was overspent. ₮0 is still left to assign.'),
        findsOneWidget,
      );
      expect(find.textContaining('to be on track'), findsNothing);
      expect(find.byKey(const ValueKey('assign-limit')), findsNothing);

      // Tab goes to the button, and Esc from it changes nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'assign-rest');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(field, findsNothing);
      expect((await budget()).lines[phone]!.left, -3000000);

      // Assign covers it, and nothing comes off what is left.
      await open();
      await tapAndWrite(tester, find.byKey(const ValueKey('assign-rest')));
      await settle(tester);
      expect((await budget()).lines[phone]!.left, 0);
      expect((await budget()).pools.first.notAssigned, 0);
      await tidy(tester, db);
    });

    testWidgets('what a row brought in from the month before is said when '
        'what’s left is pointed at, with no column (#856)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await tester.runAsync(
        () => db.setPreference(BudgetKeys.began, '2026-09-01'),
      );
      // September's Groceries spent ₮276,650.50 and is given ₮276,000:
      // October starts ₮650.50 short.
      await tester.runAsync(
        () => db.setBudgetAmount(
          groceries,
          DateTime(2026, 9, 1),
          DateTime(2026, 9, 30),
          27600000,
        ),
      );
      await openBudget(tester);
      await settle(tester);
      expect(amountOf(tester, 'left-$groceries'), '₮651 overspent');
      expect(
        saidOnPoint('₮651 of overspending from before 09.01 is taken off'),
        findsNothing,
      );
      expect(find.byKey(ValueKey('started-$groceries')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('From September'), findsNothing);
      // It began overspent, which Available still says by itself.
      expect(find.textContaining('started '), findsNothing);
      expect(
        saidOnPoint('₮651 of overspending from before 10.01 is taken off'),
        findsWidgets,
      );
      // Assigned to since: Assigned less Spent isn't Available, so what it
      // began with is said after its name, and on no other row.
      await assignOnRow(tester, groceries, '1000');
      expect(amountOf(tester, 'left-$groceries'), '₮349');
      expect(find.textContaining('started '), findsOneWidget);
      expect(amountOf(tester, 'started-$groceries'), contains('651'));
      await tidy(tester, db);
    });

    testWidgets('a little over is said in coral, its Assigned stays plain, and '
        'nothing is green while more is given out than came in (#856)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), gifts = id('Gifts');
      final sep = DateTime(2026, 9, 1), end = DateTime(2026, 9, 30);
      await tester.runAsync(
        () => db.setBudgetAmount(groceries, sep, end, 27600000),
      );
      await tester.runAsync(() => db.setBudgetAmount(gifts, sep, end, 5000000));
      await openBudget(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(amountOf(tester, 'left-$groceries'), '₮651 overspent');
      expect(toneIn(tester, 'left-$groceries'), Mid.coral);
      expect(amountOf(tester, 'left-$gifts'), '₮50,000');
      expect(toneIn(tester, 'left-$gifts'), Mid.green);
      // Gifts is given more than the month's income.
      await tester.runAsync(
        () => db.setBudgetAmount(gifts, sep, end, 500000000),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(toneIn(tester, 'left-$gifts'), Mid.green);
      // ₮5,276,000 given out against September's ₮2,500,000, and
      // categories overspent besides: Short takes Left to assign's place,
      // whatever made it (owner, 2026-12-24).
      Future<ShortBy> short() async {
        final now = (await tester.runAsync(db.loadLedger))!;
        return Budget.of(
          now,
          start: sep,
          end: end,
          today: DateTime(2026, 9, 16),
        ).pools.first.shortBy();
      }

      String tg(int v) => formatShort(v, currency: Currency.mnt);
      final both = await short();
      expect(both.assigned, greaterThan(0));
      expect(both.spent, greaterThan(65050));
      expect(both.carried, 0);
      expect(find.text('Over-allocated'), findsOneWidget);
      expect(find.text('Left to assign'), findsNothing);
      expect(find.byKey(const ValueKey('assigned-over')), findsOneWidget);
      // Gifts given ₮10 less than there is: what was assigned fits, and
      // the overspending is what's short. It isn't named assigning (the
      // first-time reader: "The problem is spending, not assigning").
      await tester.runAsync(
        () => db.setBudgetAmount(
          gifts,
          sep,
          end,
          500000000 - both.assigned - 1000,
        ),
      );
      await settle(tester);
      final rest = both.spent + both.loose - 1000;
      final loose = rest < both.loose ? rest : both.loose;
      expect(await short(), ShortBy(spent: rest - loose, loose: loose));
      expect(loose, 35000000, reason: 'the Visa’s old debt paid');
      expect(find.text('Over-allocated'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('assigned-over'))).data,
        tg(rest),
      );
      await tidy(tester, db);
    });

    testWidgets('a category’s currency and accounts: two pools, the checklist', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // A dollar account, and $2,500 of income paid into it in
      // September: what there is to assign in dollars is the dollars
      // that came in, never what an account holds (#461).
      await tester.runAsync(() async {
        final afcu = await db.createAccount(
          name: 'AFCU Checking',
          type: AccountType.asset,
          currency: Currency.usd,
        );
        await db.postOpeningBalance(
          accountId: afcu,
          date: DateTime(2026, 9, 1),
          balance: 900000,
        );
        await db.postSimple(
          accountId: afcu,
          date: DateTime(2026, 9, 5),
          today: DateTime(2026, 9, 16),
          payee: 'Consulting',
          counterAccountId: await db.incomeCategory(),
          amount: 250000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      int account(String name) =>
          data.openAccounts.firstWhere((a) => a.name == name).id;
      Future<void> click(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey(key)));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      String text(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key))).data!;

      // Each currency has its own sum in the top card.
      expect(text('not-assigned'), startsWith('₮'));
      expect(text('not-assigned-USD'), r'$2,500');

      // A new category in dollars.
      await tester.tap(find.byKey(const ValueKey('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        'Car insurance',
      );
      // No currency to choose: the account picked sets it, and an amount
      // typed in the other one goes.
      expect(find.byKey(const ValueKey('money-currency')), findsNothing);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('plan-amount')),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        '65000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          ValueKey(
            'money-account-${data.openAccounts.firstWhere((a) => a.currency == Currency.usd).id}',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(const ValueKey('plan-amount')),
                matching: find.byType(EditableText),
                matchRoot: true,
              ),
            )
            .controller
            .text,
        '',
      );
      await tester.tap(find.byKey(const ValueKey('new-category-add')));
      await settle(tester);
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await tester.pumpAndSettle();
      await reload();
      final insurance = id('Car insurance');
      expect(find.byKey(ValueKey('category-editor-$insurance')), findsNothing);
      expect(data.accounts[insurance]!.currency, Currency.usd);

      // Assigned in dollars, out of the dollar pool only.
      await tester.tap(find.byKey(ValueKey('assigned-$insurance')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('assign-field')), '120');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(text('not-assigned-USD'), r'$2,380');
      // The tugrik line is its own: no dollars in it.
      expect(text('not-assigned'), startsWith('₮'));

      // More assigned than came in: never a minus beside Left to assign;
      // Short takes its place, for that currency only.
      Future<void> assign(String amount) async {
        await tester.tap(find.byKey(ValueKey('assigned-$insurance')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          amount,
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      expect(find.text('Over-allocated'), findsNothing);
      await assign('3000');
      // Dollars are short: no Left to assign for them.
      expect(find.byKey(const ValueKey('not-assigned-USD')), findsNothing);
      expect(text('assigned-over-USD'), r'$500');
      expect(find.text('Over-allocated'), findsOneWidget);
      expect(find.text('Left to assign'), findsOneWidget);
      expect(find.byKey(const ValueKey('assigned-over')), findsNothing);
      expect(text('not-assigned'), startsWith('₮'));
      // Money still to give out is green, and what was assigned too
      // much is coral (#327).
      Color? inkOf(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key))).style!.color;
      expect(inkOf('not-assigned'), Mid.green);
      expect(inkOf('assigned-over-USD'), Mid.coral);
      await assign('120');
      expect(find.text('Over-allocated'), findsNothing);
      expect(text('not-assigned-USD'), r'$2,380');
      expect(inkOf('not-assigned-USD'), Mid.green);

      // Its accounts: the one dollar account, checked. Groceries lists
      // the tugrik ones; unchecking all but Khan Savings says so on the
      // line.
      final groceries = id('Groceries');
      await editCategory(tester, 'Car insurance');
      expect(
        find.byKey(ValueKey('category-editor-$insurance')),
        findsOneWidget,
      );
      // Paid from is a dropdown of the accounts in its currency (#180):
      // with one dollar account it's that one.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('money-accounts')),
          matching: find.text('AFCU Checking'),
        ),
        findsOneWidget,
      );
      expect(find.text('All accounts'), findsNothing);
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('money-account-${account('AFCU Checking')}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('money-account-${account('TDB Checking')}')),
        findsNothing,
      );
      // Esc closes the dropdown first, then Edit.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('money-account-${account('AFCU Checking')}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('category-editor-$insurance')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('edit-cancel')));
      await tester.pumpAndSettle();
      await editCategory(tester, 'Groceries');
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      // Cards are accounts too: the Visa is in the list.
      expect(
        find.byKey(ValueKey('money-account-${account('Golomt Visa')}')),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/budget_accounts_open.png'),
      );
      final was = data.paidFrom[groceries];
      // Picking one closes it, and the button names it.
      await tester.tap(
        find.byKey(ValueKey('money-account-${account('Khan Savings')}')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('money-accounts')),
          matching: find.text('Khan Savings'),
        ),
        findsOneWidget,
      );
      // Only dollars were assigned so far: the tugrik budget begins with
      // September, so its spending counts (each currency has its own
      // start, #163).
      await tester.runAsync(
        () => db.setPreference(BudgetKeys.began, '2026-09-01'),
      );
      await click('edit-save');
      await reload();
      expect(data.paidFrom[groceries], account('Khan Savings'));
      // September's groceries were paid from other accounts: that's
      // allowed, and nothing is said about it.
      expect(
        find.textContaining('which this category doesn’t use'),
        findsNothing,
      );
      // The sticky heading can cover Groceries after the editor closes.
      await shown(tester, find.byKey(ValueKey('category-row-$groceries')));
      await tester.drag(
        find.byKey(ValueKey('category-row-$groceries')),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      // Two currencies are two figures side by side, each with its name.
      final mnt = tester.getRect(find.byKey(const ValueKey('not-assigned')));
      final usd = tester.getRect(
        find.byKey(const ValueKey('not-assigned-USD')),
      );
      expect(usd.left, greaterThan(mnt.right));
      expect((usd.center.dy - mnt.center.dy).abs(), lessThan(2));
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_currencies.png'),
      );
      // ⌘Z puts its Paid from back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.paidFrom[groceries], was);

      // Changing Car insurance to tugrik says what it takes back first.
      await editCategory(tester, 'Car insurance');
      // An amount typed in dollars is emptied for the new currency.
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('plan-amount')),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        '120',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-amount')))
            .controller!
            .text,
        '120',
      );
      // Edit is taller than the window now: its heading row is above.
      await reveal(tester, find.byKey(const ValueKey('money-currency')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-currency')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-currency-MNT')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-amount')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        text('money-change'),
        r'Changing the currency sends the $120.00 assigned to it back to '
        'Left to assign',
      );
      // In tugrik it's paid from a tugrik account, asked for again.
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(find.text('Choose an account'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('money-account-${account('TDB Checking')}')),
      );
      await tester.pumpAndSettle();
      await click('edit-save');
      await reload();
      expect(data.accounts[insurance]!.currency, Currency.mnt);
      expect(data.budgetAmounts, isEmpty);
      // It counts from this period on in its new currency.
      expect(data.prefs['budget.from.$insurance'], '2026-09-01');
      expect(text('not-assigned-USD'), r'$2,500');
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.accounts[insurance]!.currency, Currency.usd);
      expect(data.budgetAmounts.single.amount, 12000);
      expect(data.prefs['budget.from.$insurance'], isNull);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('money in still in Not categorized is said under Income, and '
        'shows its rows (#182)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 15),
          today: DateTime(2026, 9, 16),
          payee: 'LoveSol',
          counterAccountId: await db.createCategory('Not categorized'),
          amount: 250000000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await openBudget(tester);
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '₮2,500,000.00 more came in and is still in Not categorized: '
          'file it under Income to count it here.',
        ),
        findsOneWidget,
      );
      // The amount that came in is green; the word before it isn't (#327).
      final line = tester
          .widget<RichText>(
            find.descendant(
              of: find.byKey(const ValueKey('income-line')),
              matching: find.byType(RichText),
            ),
          )
          .text;
      final green = <String>[], plain = <String>[];
      line.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          (span.style?.color == Mid.green ? green : plain).add(span.text!);
        }
        return true;
      });
      expect(green, hasLength(1));
      expect(green.single, startsWith('₮'));
      expect(plain.join(), 'Income: ');
      await tester.tap(find.byKey(const ValueKey('income-waiting')));
      await settle(tester);
      expect(find.text('LoveSol'), findsWidgets);
      await tidy(tester, db);
    });
  });

  testWidgets('a yearly goal after its date: what\'s left from this year '
      'apart from next year\'s, and "I\'m done spending" moves it (#425)', (
    tester,
  ) async {
    final db = await pumpLedger(
      tester,
      size: const Size(1728, 1000),
      today: DateTime(2026, 12, 16, 10),
    );
    final id = (await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final id = await db.createCategory('Christmas');
      await db.setPreference(BudgetKeys.began, dateKey(DateTime(2026, 9)));
      await db.setPreference(ReadyKeys.goal(id), 'yes');
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 700000000,
          start: DateTime(2026, 9),
          due: DateTime(2026, 11, 1),
          everyMonths: 12,
          paidFrom: checking,
        ),
      );
      for (final m in [9, 10]) {
        await db.setBudgetAmount(
          id,
          DateTime(2026, m),
          DateTime(2026, m + 1, 0),
          350000000,
        );
      }
      await db.postTransaction(
        date: DateTime(2026, 11, 20),
        payee: 'Presents',
        lines: [
          (accountId: checking, amount: -650000000, cleared: Cleared.cleared),
          (accountId: id, amount: 650000000, cleared: Cleared.cleared),
        ],
      );
      return id;
    }))!;
    await settle(tester);
    await openBudget(tester);
    await settle(tester);
    Future<void> show() async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('category-row-$id')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    // A goal's row says what is saved for the next one, not the whole (#856).
    String words() => amountOf(tester, 'left-$id');
    final left = find.byKey(ValueKey('goal-left-text-$id'));
    final done = find.byKey(ValueKey('goal-done-spending-$id'));

    await show();
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_goal_after_date.png'),
    );
    expect(words(), '₮0');
    expect(
      tester.widget<Text>(left).data,
      '₮500,000 left to spend on Christmas this year',
    );
    expect(find.text('I\'m done spending on Christmas this year'), findsOne);

    // The message: what moves, the new part. Esc changes nothing.
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Move what\'s left from Christmas this year to Christmas next year?',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'The ₮500,000 left from Christmas this year will count toward '
        'Christmas next year, which will then have ₮500,000 of '
        '₮7,000,000 ready.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Christmas next year will need ₮541,667 a month instead of '
        '₮583,334.',
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/budget_goal_move.png'),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goal-move-title')), findsNothing);
    expect(left, findsOneWidget);

    // Moved: one figure again, the next year's, asking less; a toast.
    await tester.tap(done);
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.byKey(const ValueKey('goal-move-confirm')));
    await settle(tester);
    expect(find.text('Moved ₮500,000 to Christmas next year'), findsWidgets);
    await show();
    expect(left, findsNothing);
    expect(words(), '₮500,000');

    // Undo puts it back; redo moves it again.
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    await show();
    expect(left, findsOneWidget);
    expect(words(), '₮0');
    await redo(tester);
    await show();
    expect(left, findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');
  testWidgets('a yearly goal after its date with nothing of it left: the '
      'forecast still expects the rest, and "I\'m done spending" ends it '
      '(#819)', (tester) async {
    final db = await pumpLedger(
      tester,
      size: const Size(1728, 1000),
      today: DateTime(2026, 12, 16, 10),
    );
    late String bank;
    late int checking;
    final id = (await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      checking = ledger.balanceSheetAccounts.first.id;
      bank = ledger.balanceSheetAccounts.first.name;
      final id = await db.createCategory('Christmas');
      await db.setPreference(BudgetKeys.began, dateKey(DateTime(2026, 9)));
      await db.setPreference(ReadyKeys.goal(id), 'yes');
      await db.setCategoryPlan(
        id,
        CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 700000000,
          start: DateTime(2026, 9),
          due: DateTime(2026, 11, 1),
          everyMonths: 12,
          paidFrom: checking,
        ),
      );
      // Half of it put aside, and all of that spent.
      await db.setBudgetAmount(
        id,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        350000000,
      );
      await db.postTransaction(
        date: DateTime(2026, 11, 20),
        payee: 'Presents',
        lines: [
          (accountId: checking, amount: -350000000, cleared: Cleared.cleared),
          (accountId: id, amount: 350000000, cleared: Cleared.cleared),
        ],
      );
      return id;
    }))!;
    await settle(tester);
    await openBudget(tester);
    await settle(tester);
    Future<void> show() async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('category-row-$id')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    Future<int?> expected() async => (await tester.runAsync<int?>(() async {
      final data = await db.loadLedger();
      return goalStillExpected(data, id, today: DateTime(2026, 12, 16))?.amount;
    }));
    final left = find.byKey(ValueKey('goal-left-text-$id'));
    final done = find.byKey(ValueKey('goal-done-spending-$id'));

    await show();
    expect(await expected(), 350000000);
    expect(
      tester.widget<Text>(left).data,
      '$bank’s forecast still expects you to spend ₮3,500,000 more on '
      'Christmas this year.',
    );
    expect(find.text('I\'m done spending on Christmas this year'), findsOne);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_goal_still_expected.png'),
    );

    // Nothing to move, so no message: said in a toast, and the line goes.
    await tapAndWrite(tester, done);
    await settle(tester);
    expect(find.byKey(const ValueKey('goal-move-title')), findsNothing);
    expect(
      find.text(
        '$bank’s forecast stopped expecting you to spend ₮3,500,000 more '
        'on Christmas this year',
      ),
      findsWidgets,
    );
    await show();
    expect(left, findsNothing);
    expect(await expected(), isNull);

    // Undo brings the line and what the forecast expects back; redo ends
    // it again.
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    await show();
    expect(left, findsOneWidget);
    expect(await expected(), 350000000);
    await redo(tester);
    await show();
    expect(left, findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');
}
