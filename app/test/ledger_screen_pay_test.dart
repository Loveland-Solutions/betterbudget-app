import 'package:betterbudget/domain/budget.dart' show BudgetKeys, hadOf;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/setup.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  group('pay', () {
    testWidgets('no payday ahead: the forecast asks for pay, and it’s saved', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // Cash wallet has no payday to run to.
      await tester.tap(find.text('Cash wallet').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-pay')), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('Add your regular income'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pay-varies')));
      await tester.pumpAndSettle();
      expect(find.text('Expect at least'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount')),
        '2100000',
      );
      await howOften(tester, 'plan-repeat-d14');
      await tester.enterText(
        find.byKey(const ValueKey('plan-date')),
        '2026.09.11',
      );
      await tester.pumpAndSettle();
      // Clicking elsewhere closes the calendar.
      await tester.tap(find.text('Add your regular income'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-26')), findsOneWidget);
      expect(
        find.text(
          'Next payday 2026.09.25 · ₮2,100,000 or more · '
          'about ₮4,550,000 a month',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/pay_setup.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
      expect(
        find.text('Regular income saved · next payday 2026.09.25'),
        findsOneWidget,
      );
      // The forecast runs through the period that paycheck starts, to the
      // one after it (every 2 weeks: 10.09).
      expect(find.byKey(const ValueKey('add-pay')), findsNothing);
      // Pay but no bills: in words, not a flat chart (owner, 2026-09-30).
      expect(find.text('Forecast'), findsOneWidget);
      expect(find.byKey(const ValueKey('forecast-known')), findsOneWidget);
      expect(find.text('Today’s balance'), findsOneWidget);
      // Both paydays, each with what the plan expects.
      expect(find.text('Expected income'), findsNWidgets(2));
      expect(find.text('+₮2,100,000'), findsNWidgets(2));
      expect(find.text('10.09'), findsOneWidget);
      expect(
        find.text('Fill in your budget and the forecast appears here.'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_pay_period.png'),
      );
      // With an amount assigned, that would be wrong; the line above
      // already says there are no bills (#129).
      final withCategories = await tester.runAsync(db.loadLedger);
      final food = withCategories!.categories.first.id;
      final today = DateTime.now();
      final month = (
        start: DateTime(today.year, today.month),
        end: DateTime(today.year, today.month + 1, 0),
      );
      await tester.runAsync(
        () => db.setBudgetAmount(food, month.start, month.end, 50000000),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('forecast-known')), findsOneWidget);
      expect(find.textContaining('Fill in your budget'), findsNothing);
      await tester.runAsync(
        () => db.setBudgetAmount(food, month.start, month.end, 0),
      );
      await settle(tester);
      expect(find.textContaining('Fill in your budget'), findsOneWidget);

      // The pay is listed on the Budget page's Income tab, with its next
      // payday; Settings keeps only Budget by.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(find.text('Income'), findsWidgets);
      expect(
        find.text(
          '₮2,100,000 or more · every 2 weeks · into Cash wallet · next 09.25',
        ),
        findsOneWidget,
      );
      // 09.11 went by
      // with nothing into Cash wallet, so only 09.25 is still to come
      // (#461).
      expect(
        find.text('₮2,500,000 received · ₮2,100,000 still to come'),
        findsOneWidget,
      );
      expect(find.textContaining('₮2,100,000 still to come'), findsOneWidget);
      // At the top it isn't counted, or said: it isn't here yet (owner,
      // 2026-12-24).
      expect(find.byKey(const ValueKey('budget-sum')), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_income_pay.png'),
      );
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-add-pay')), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/settings_budget.png'),
      );
      // Undo takes it all back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      expect(ledger!.paySchedules, isEmpty);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('what the budget plans to spend is a band on the chart '
        'and its own part of the key line', (tester) async {
      final db = await pumpLedger(tester);
      await asWallet(tester, db);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: DateTime(2026, 9, 16),
        );
        // Groceries the way most categories are set: a set amount each
        // month, left over stays here, paid from checking (#404).
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      });
      await settle(tester);
      // Its own whole part of the line under the chart, beside the bills
      // and the income: the card's arithmetic ties again (#398).
      expect(find.textContaining('Spending −'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_budgeted.png'),
      );
      // The bill list carries it as lines of its own between the bills, so
      // no balance falls by more than the line above it says (#398). Any
      // chip but Spending opens it: that one is the worst case (#760).
      await tester.tap(find.textContaining('Money out'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('forecast-spending-line')),
        findsWidgets,
      );
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('the Spending chip opens the worst case: what is left '
        'goes out at once (#760)', (tester) async {
      final db = await pumpLedger(tester);
      await asWallet(tester, db);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: DateTime(2026, 9, 16),
        );
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      });
      await settle(tester);
      final chip = find.byKey(const ValueKey('forecast-worst-chip'));
      expect(chip, findsOneWidget);
      expect(find.textContaining('all at once'), findsNothing);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text("Spend what's left today"), findsOneWidget);
      // Groceries by name, with what's left of it today.
      expect(find.textContaining('Groceries: '), findsOneWidget);
      // Off as it starts, and nothing written until a box is ticked.
      var data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs['forecast.atOnce'], isNull);
      await tester.tap(find.byKey(const ValueKey('forecast-worst-at-once')));
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs['forecast.atOnce'], 'yes');
      // The chip says the switch is on, and the box stays open over the
      // chart that has just changed behind it.
      expect(find.textContaining('all at once'), findsOneWidget);
      expect(find.text("Spend what's left today"), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/forecast_worst_case.png'),
      );
      // Esc closes it; another tick puts it back as it was.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text("Spend what's left today"), findsNothing);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('forecast-worst-at-once')));
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs['forecast.atOnce'], isNull);
      expect(find.textContaining('all at once'), findsNothing);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('the Funds box: the keyboard ticks, and the band lists what '
        'it holds (#760)', (tester) async {
      final db = await pumpLedger(tester);
      await asWallet(tester, db);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: checking,
        );
        // Car repairs holds more than the account.
        final car = await db.createCategory('Car repairs');
        await db.setCategoryPlan(
          car,
          CategoryPlan(
            categoryId: car,
            kind: PlanKind.each,
            amount: 900000000,
            start: DateTime(2026, 9, 1),
            spentEach: false,
          ),
        );
        await db.setCategoryMoney(
          car,
          currency: Currency.mnt,
          paidFrom: checking,
        );
        await db.setBudgetAmount(
          car,
          DateTime(2026, 9, 1),
          DateTime(2026, 9, 30),
          900000000,
        );
      });
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('forecast-worst-chip')));
      await tester.pumpAndSettle();
      expect(
        find.text('Count the money put aside as spent today'),
        findsOneWidget,
      );
      expect(find.textContaining('Car repairs: '), findsOneWidget);
      // The keyboard reaches the boxes: Tab to the first, Space ticks it.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs['forecast.atOnce'], 'yes');
      await tester.tap(find.byKey(const ValueKey('forecast-worst-at-once')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('forecast-worst-funds')));
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs['forecast.atOnce'], isNull);
      expect(data.prefs['forecast.funds'], 'yes');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.textContaining('Money put aside −'), findsOneWidget);
      // Pointing at the band lists what it holds.
      final chart = find.byKey(const ValueKey('forecast-events'));
      final box = tester.getRect(chart);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: box.center);
      addTearDown(mouse.removePointer);
      var found = false;
      for (final fx in [0.2, 0.45, 0.6, 0.7]) {
        for (final fy in [0.15, 0.3, 0.45, 0.6]) {
          await mouse.moveTo(
            Offset(box.left + box.width * fx, box.top + box.height * fy),
          );
          await tester.pump();
          if (find
              .byKey(const ValueKey('forecast-band-card'))
              .evaluate()
              .isNotEmpty) {
            found = true;
            break;
          }
        }
        if (found) break;
      }
      expect(found, isTrue);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('forecast-band-card')),
          matching: find.text('Car repairs'),
        ),
        findsOneWidget,
      );
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tidy(tester, db);
    });

    testWidgets('on a card, the band is drawn the way the card runs', (
      tester,
    ) async {
      // A card's steps are what's owed, so budgeted spending takes the
      // line up and the dated-rows-only line runs below it. The band is
      // what the two don't share, either way round (code review, #398).
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final card = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'Golomt Visa')
            .id;
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: card,
        );
      });
      await settle(tester);
      // Its accounts scroll, and the last ones can start out of sight.
      await tester.ensureVisible(find.text('Golomt Visa').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Golomt Visa').first); // the sidebar
      await settle(tester);
      // A card's own line is a sentence, not the key to a rail, so the
      // figure is carried by the label inside the band itself.
      expect(find.textContaining('to spend'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_budgeted_card.png'),
      );
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('with bills, the chart names its amounts', (tester) async {
      final db = await pumpLedger(tester);
      await asWallet(tester, db);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: DateTime(2026, 9, 16),
        );
      });
      await settle(tester);
      expect(find.text('Two paychecks'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_labeled.png'),
      );
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('twice a month: an advance, then the rest', (tester) async {
      final db = await pumpLedger(tester);
      // Pay is set up from the Budget page's Income tab.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-category')), findsOneWidget);
      // Add category is on the tabs' row, at its right end, as wide as its
      // words (owner, 2026-11-14).
      final add = tester.getRect(find.byKey(const ValueKey('add-category')));
      final spendingTab = tester.getRect(
        find.byKey(const ValueKey('budget-tab-spending')),
      );
      expect(add.top, spendingTab.top);
      expect(add.left, greaterThan(spendingTab.right + 400));
      expect(add.width, lessThan(200));
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      // Add category belongs to Spending; Add regular income sits under the
      // incomes, below the tabs, not in the page's top row (#435, #436).
      expect(find.byKey(const ValueKey('add-category')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('income-add-pay'))).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('budget-tab-income')))
              .dy,
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('income-add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      await howOften(tester, 'plan-repeat-twice');
      await tester.enterText(find.byKey(const ValueKey('plan-day1')), '10');
      await tester.enterText(find.byKey(const ValueKey('plan-day2')), '25');
      await tester.pumpAndSettle();
      // The same both days until asked otherwise.
      expect(find.byKey(const ValueKey('pay-amount2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pay-amount-split')));
      await tester.pumpAndSettle();
      expect(find.text('On the 10th'), findsOneWidget);
      expect(find.text('On the 25th'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount')),
        '500000',
      );
      await tester.pumpAndSettle();
      expect(find.text('Type how much comes in on the 25th'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount2')),
        '1600000',
      );
      await tester.pumpAndSettle();
      // Today is 09.16: the rest on the 25th comes next.
      expect(
        find.text(
          'Next payday 2026.09.25 · ₮1,600,000 · about ₮2,100,000 a month',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/pay_setup_split.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
      expect(
        find.textContaining(
          '₮500,000 on the 10th and ₮1,600,000 on the 25th · '
          'into TDB Checking',
        ),
        findsOneWidget,
      );
      // Editing it back to one amount keeps the larger, not the advance.
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(
            ValueKey(
              'edit-pay-${(await db.loadLedger()).paySchedules.single.id}',
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('On the 10th'), findsOneWidget);
      await howOften(tester, 'plan-repeat-1');
      expect(find.text('Each payday'), findsOneWidget);
      expect(find.text('1,600,000'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pay-cancel')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final pay = ledger!.paySchedules.single;
      expect(pay.byDay, [
        (day: 10, amount: 50000000),
        (day: 25, amount: 160000000),
      ]);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets(
      '“I don’t have regular pay” stops the asking; Settings undoes it',
      (tester) async {
        final db = await pumpLedger(tester);
        await tester.tap(find.text('Cash wallet').first);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('add-pay')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        await tapAndWait(tester, find.byKey(const ValueKey('pay-none')));
        expect(
          find.text(
            'No regular income · the app won’t ask for it · the Budget page’s Income tab changes this',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('add-pay')), findsNothing);
        await tester.ensureVisible(
          find.byKey(const ValueKey('section-budget')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('section-budget')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('income-no-pay')), findsOneWidget);
        await tapAndWait(tester, find.byKey(const ValueKey('income-ask-pay')));
        expect(find.byKey(const ValueKey('income-no-pay')), findsNothing);
        expect(find.byKey(const ValueKey('income-not-set-up')), findsOneWidget);
        // ⌘Z puts "no regular pay" back.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(find.byKey(const ValueKey('income-no-pay')), findsOneWidget);
        // Adding pay anyway: the saying goes with it, and comes back on undo.
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('income-add-pay')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-none')), findsNothing);
        await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
        await tester.enterText(
          find.byKey(const ValueKey('pay-amount')),
          '2000000',
        );
        await tester.pumpAndSettle();
        await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
        expect(
          (await tester.runAsync(db.loadLedger))!.prefs[noRegularPayKey],
          isNull,
        );
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(
          (await tester.runAsync(db.loadLedger))!.prefs[noRegularPayKey],
          '1',
        );
        await tidy(tester, db);
      },
    );

    testWidgets('First payday moved later asks about the paychecks still '
        'waiting before it (#923)', (tester) async {
      final db = await pumpLedger(tester);
      final today = DateTime(2026, 9, 16);
      late int pay;
      await tester.runAsync(() async {
        final into = (await db.loadLedger()).openAccounts.firstWhere(
          (a) => a.name == 'TDB Checking',
        );
        pay = (await db.savePaySchedule(
          accountId: into.id,
          name: 'Altan Gadas',
          amount: 200000000,
          rule: PayRule.monthly,
          day1: 25,
          anchor: DateTime(2026, 8, 25),
          today: DateTime(2026, 8, 20),
        )).after.id;
        await db.ensurePaydays(today);
      });
      Future<List<DateTime>> waiting() async => [
        for (final t in (await tester.runAsync(db.loadLedger))!.txns)
          if (t.scheduled && t.payScheduleId == pay) t.date,
      ]..sort();
      final aug = DateTime(2026, 8, 25), sep = DateTime(2026, 9, 25);
      final nov = DateTime(2026, 11, 25);
      expect(await waiting(), [aug, sep]);
      await settle(tester);
      await openBudget(tester);
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      Future<void> moveIt() async {
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('edit-pay-$pay')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('plan-date')),
          '2026.11.25',
        );
        await tester.pumpAndSettle();
        // Clicking elsewhere closes the calendar.
        await tester.tap(find.byKey(const ValueKey('pay-name')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay-save')));
        await tester.pumpAndSettle();
      }

      await moveIt();
      expect(find.text('Remove the paychecks before 11.25?'), findsOneWidget);
      expect(find.text('These are still waiting in Scheduled.'), findsOne);
      final asked = find.byKey(const ValueKey('old-paychecks'));
      for (final said in ['2026.08.25', '2026.09.25']) {
        expect(
          find.descendant(of: asked, matching: find.text(said)),
          findsOneWidget,
        );
      }
      await drawing(tester, 'pay_old_paychecks');
      // Cancel goes back to the form with nothing saved.
      await tester.tap(find.byKey(const ValueKey('old-paychecks-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-save')), findsOneWidget);
      expect(await waiting(), [aug, sep]);
      await tester.tap(find.byKey(const ValueKey('pay-save')));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('old-paychecks-remove')),
      );
      expect(await waiting(), [nov]);
      expect(
        find.text('2 paychecks removed. The next one is on 2026.11.25.'),
        findsOneWidget,
      );
      await drawing(tester, 'pay_old_paychecks_removed');
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await waiting(), [aug, sep]);
      await moveIt();
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('old-paychecks-keep')),
      );
      expect(await waiting(), [aug, sep, nov]);
      // Kept is kept: another change to the pay doesn't ask again.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey('edit-pay-$pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount')),
        '2100000',
      );
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
      expect(find.byKey(const ValueKey('old-paychecks')), findsNothing);
      expect(await waiting(), [aug, sep, nov]);
      await tidy(tester, db);
    });

    testWidgets('the Budget screen says the income and what pay is set up', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      // The Income tab carries a blue dot while pay isn't set up; on it,
      // the demo's salary this month, and that pay isn't set up.
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(find.text('Income: ₮2,500,000.00'), findsOneWidget);
      expect(find.text('Regular income not set up'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_income.png'),
      );
      // Add your pay opens the pay setup, which doesn't ask for a category.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('income-add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-amount')), findsOneWidget);
      expect(find.byKey(const ValueKey('pay-category')), findsNothing);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('pay that varies, confirmed under the estimate', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      final checking = ledger!.openAccounts.first.id;
      await tester.runAsync(
        () => db.savePaySchedule(
          accountId: checking,
          amount: 210000000,
          varies: true,
          rule: PayRule.monthly,
          day1: 17,
          today: DateTime(2026, 9, 16),
        ),
      );
      await settle(tester);
      final payday = find.text('Income').first;
      expect(payday, findsWidgets);
      final row = (await tester.runAsync(db.loadLedger))!
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.estimate != null);
      await tester.runAsync(
        () => db.editTransaction(
          transactionId: row.txnId,
          accountId: checking,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          amount: 200000000,
          confirm: true,
        ),
      );
      final next = await tester.runAsync(
        () => db.ensurePaydays(DateTime(2026, 9, 16)),
      );
      expect(next, hasLength(1));
      // Paid a day early for the 17th: the next is October's (the 17th is a
      // Saturday, so Friday the 16th), not the 17th again.
      final after = await tester.runAsync(db.loadLedger);
      expect(
        after!.txns.firstWhere((t) => t.id == next!.single).date,
        DateTime(2026, 10, 16),
      );
      await tidy(tester, db);
    });
  });

  group('categories', () {
    group('by keys alone (#163)', () {
      // Whether focus is on, or inside, the widget keyed [k].
      bool focusIn(Key k) {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key == k) found = true;
          return !found;
        });
        return found;
      }

      bool focusInKeyStarting(String prefix) {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key case ValueKey<String>(:final value)
              when value.startsWith(prefix)) {
            found = true;
          }
          return !found;
        });
        return found;
      }

      Future<void> press(WidgetTester tester, LogicalKeyboardKey k) async {
        await tester.runAsync(() async {
          await tester.sendKeyEvent(k);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
      }

      Future<void> tabTo(WidgetTester tester, Key k) async {
        for (var i = 0; i < 120; i++) {
          if (focusIn(k)) return;
          await press(tester, LogicalKeyboardKey.tab);
        }
        fail('Tab never reached $k');
      }

      testWidgets('a category\'s ⋯ opens its menu with the first item '
          'focused; Edit, then Esc, comes back to the ⋯', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final id = (await tester.runAsync(db.loadLedger))!.categories
            .firstWhere((c) => c.name == 'Groceries')
            .id;
        final dots = ValueKey('category-menu-$id');
        await tabTo(tester, dots);
        await press(tester, LogicalKeyboardKey.enter);
        expect(focusIn(const ValueKey('category-edit')), isTrue);
        await press(tester, LogicalKeyboardKey.enter);
        expect(find.byKey(ValueKey('category-editor-$id')), findsOneWidget);
        // Tab goes round Edit, not on to the rows under it.
        for (var i = 0; i < 30; i++) {
          await press(tester, LogicalKeyboardKey.tab);
          expect(
            focusInKeyStarting('category-editor-'),
            isTrue,
            reason: 'Tab $i left Edit',
          );
        }
        await press(tester, LogicalKeyboardKey.escape);
        expect(find.byKey(ValueKey('category-editor-$id')), findsNothing);
        expect(focusIn(dots), isTrue);
        await tidy(tester, db);
      });

      testWidgets('an amount typed in Assigned and Enter: focus is back on '
          'that amount', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final id = (await tester.runAsync(db.loadLedger))!.categories
            .firstWhere((c) => c.name == 'Groceries')
            .id;
        final cell = ValueKey('assigned-$id');
        await tabTo(tester, cell);
        await press(tester, LogicalKeyboardKey.enter);
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          '50000',
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('assign-field')), findsNothing);
        expect(focusIn(cell), isTrue);
        await tidy(tester, db);
      });

      testWidgets('on the Income tab, Tab never reaches the hidden Spending '
          'rows; an open Edit stays open across ‹ ›', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 40; i++) {
          await press(tester, LogicalKeyboardKey.tab);
          expect(focusInKeyStarting('assigned-'), isFalse);
          expect(focusInKeyStarting('category-menu-'), isFalse);
        }
        await tester.tap(find.text('Spending').first);
        await tester.pumpAndSettle();
        await editCategory(tester, 'Groceries');
        expect(find.byKey(const ValueKey('plan-preview')), findsNothing);
        final editor = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('category-editor-'),
        );
        expect(editor, findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('period-next')));
        await tester.pumpAndSettle();
        expect(editor, findsOneWidget);
        await tidy(tester, db);
      });

      testWidgets('Shift+Tab in Assigned keeps the amount and goes to the '
          'row before', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final data = (await tester.runAsync(db.loadLedger))!;
        final rows = [
          for (final c in data.categories)
            if (find.byKey(ValueKey('assigned-${c.id}')).evaluate().isNotEmpty)
              c,
        ];
        rows.sort(
          (a, b) => tester
              .getTopLeft(find.byKey(ValueKey('assigned-${a.id}')))
              .dy
              .compareTo(
                tester.getTopLeft(find.byKey(ValueKey('assigned-${b.id}'))).dy,
              ),
        );
        final second = rows[1], first = rows[0];
        await tester.tap(find.byKey(ValueKey('assigned-${second.id}')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          '7000',
        );
        await tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await settle(tester);
        final field = find.byKey(const ValueKey('assign-field'));
        expect(field, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('assigned-${first.id}')),
            matching: field,
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(ValueKey('assigned-${second.id}')),
            matching: find.textContaining('7,000'),
          ),
          findsOneWidget,
        );
        await tidy(tester, db);
      });

      testWidgets('an Edit left open with changes is there, as typed, after '
          'the Ledger and back', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        await editCategory(tester, 'Groceries');
        await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Food');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ledger'));
        await tester.pumpAndSettle();
        await openBudget(tester);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('edit-name')),
            matching: find.text('Food'),
          ),
          findsOneWidget,
        );
        // Cancel drops it, and the next Edit starts from what's saved.
        await press(tester, LogicalKeyboardKey.escape);
        expect(find.byKey(const ValueKey('edit-name')), findsNothing);
        await tester.tap(find.text('Ledger'));
        await tester.pumpAndSettle();
        await openBudget(tester);
        expect(find.byKey(const ValueKey('edit-name')), findsNothing);
        await editCategory(tester, 'Groceries');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('edit-name')),
            matching: find.text('Groceries'),
          ),
          findsOneWidget,
        );
        await tidy(tester, db);
      });
    });

    testWidgets('a month assigned on the month view is kept where each '
        'paycheck is; a paycheck asks its days and says whose month (#468)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      late int jenny;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        int account(String name) =>
            data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
        jenny = (await db.savePaySchedule(
          accountId: account('Khan Savings'),
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        )).after.id;
      });
      await settle(tester);
      await openBudget(tester);
      Future<LedgerData> load() async =>
          (await tester.runAsync(db.loadLedger))!;
      final groceries = (await load()).accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      // ₮900,000 a month, assigned on September's page.
      await editCategory(tester, 'Groceries');
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('plan-amount')),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        '900000',
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // With the step band over the tabs (#487) the list is two rows
      // shorter, and the row can sit under its section's name.
      await assignOnRow(tester, groceries, '900000');
      // Kept by Jenny's paychecks, by days: 09.01–09.10, 09.11–09.24 and
      // 09.25–09.30 (10, 14 and 6 of 30), not all on the 1st.
      expect(
        {
          for (final b in (await load()).budgetAmounts)
            if (b.categoryId == groceries) dateOnly(b.date): b.amount,
        },
        {
          DateTime(2026, 9, 1): 30000000,
          DateTime(2026, 9, 11): 42000000,
          DateTime(2026, 9, 25): 18000000,
        },
      );
      // The month's page still says ₮900,000.
      expect(
        find.descendant(
          of: find.byKey(ValueKey('category-row-$groceries')),
          matching: find.text('₮900,000 of ₮900,000', findRichText: true),
        ),
        findsOneWidget,
      );
      // By Jenny's paycheck: its own ₮420,000, which the line doesn't say
      // again.
      await budgetBy(tester, jenny);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('category-row-$groceries')),
          matching: find.text('₮420,000 of ₮420,000', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(saidOnPoint('₮900,000 a month'), findsWidgets);
      // A big shop early in the paycheck, past its ₮420,000 while
      // September still covers it: not red, said under Left, and the row
      // isn't Overspent (owner, 2026-11-16).
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts.first.id;
        await db.postTransaction(
          date: DateTime(2026, 9, 12),
          payee: 'Nomin',
          lines: [
            (accountId: checking, amount: -50000000, cleared: Cleared.cleared),
            (accountId: groceries, amount: 50000000, cleared: Cleared.cleared),
          ],
        );
      });
      await settle(tester);
      // Said when Left is pointed at, not on a line under it.
      expect(
        tester
            .widget<Tooltip>(find.byKey(ValueKey('left-says-$groceries')))
            .message,
        '₮56,650.50 past this pay period’s part, which September’s money '
        'still covers\n'
        'Includes ₮300,000 from before 09.11\n'
        'Click to move money in from another category',
      );
      expect(find.textContaining('past this pay period’s part'), findsNothing);
      expect(toneIn(tester, 'left-$groceries'), isNot(Mid.coral));
      expect(
        find.descendant(
          of: find.byKey(ValueKey('category-row-$groceries')),
          matching: find.text('Overspent'),
        ),
        findsNothing,
      );
      // A paycheck that runs into October: each month's part by its name.
      // September's last 6 days are held already, so only October's first
      // 8 of 31 are said (budget app review).
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
      expect(
        saidOnPoint(
          '₮900,000 a month · about ₮232,300 of October’s this pay period',
        ),
        findsWidgets,
      );
      // A finished paycheck only shows what happened: no Assign.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const ValueKey('period-prev')));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const ValueKey('fill-categories')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('once, at the first launch with #468, months already '
        'assigned from this one on are kept by paycheck, with a copy kept '
        'first', (tester) async {
      final db = await pumpLedger(tester);
      late int groceries;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        groceries = data.accounts.values
            .firstWhere((a) => a.name == 'Groceries')
            .id;
        await db.savePaySchedule(
          accountId: data.balanceSheetAccounts.first.id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        );
        // As a build before kept it: all of September on its 1st, and
        // August's, finished, too.
        for (final m in [8, 9]) {
          await db.setBudgetAmount(
            groceries,
            DateTime(2026, m, 1),
            DateTime(2026, m + 1, 0),
            90000000,
          );
        }
        await db.setPreference(BudgetKeys.splitOnce, null);
      });
      final backups = KeptBackups(db);
      Future<void> launch() => tester.runAsync(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: LedgerScreen(
              demo: true,
              db: db,
              backups: backups,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 600));
        await tester.pump();
      });
      Future<Map<DateTime, int>> kept() async => {
        for (final b in (await tester.runAsync(db.loadLedger))!.budgetAmounts)
          if (b.categoryId == groceries) dateOnly(b.date): b.amount,
      };
      await launch();
      await tester.pump();
      expect(backups.kept, 1);
      expect(await kept(), {
        DateTime(2026, 8, 1): 90000000,
        DateTime(2026, 9, 1): 30000000,
        DateTime(2026, 9, 11): 42000000,
        DateTime(2026, 9, 25): 18000000,
      });
      expect(find.textContaining('now kept by paycheck'), findsOneWidget);
      // Only once.
      await launch();
      expect(backups.kept, 1);
      await tidy(tester, db);
    });

    testWidgets('once, at the first launch with #881, Had before the budget '
        'that counted money twice is put right, and said', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        // As a build before finished setup on Sep 15 with ₮800,000 in the
        // bank, then took ₮500,000 of September's pay out of the balance.
        final bank = await db.createAccount(
          name: 'Khan',
          type: AccountType.asset,
          currency: Currency.usd,
        );
        await db.postOpeningBalance(
          accountId: bank,
          date: DateTime(2026, 9, 15),
          balance: 80000,
        );
        await db.setPreference(SetupKeys.date, '2026-09-15');
        await db.setPreference(SetupKeys.done, '1');
        await db.setPreference(BudgetKeys.beganIn(Currency.usd), '2026-09-01');
        await db.setPreference(BudgetKeys.hadBefore(Currency.usd), '80000');
        final row = await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 10),
          today: DateTime(2026, 9, 16),
          payee: 'Pay',
          counterAccountId: await db.incomeCategory(),
          amount: 50000,
        );
        await db.takeOutOfOpening(
          accountId: bank,
          date: DateTime(2026, 9, 10),
          amount: 50000,
          rowId: row,
        );
        await db.setPreference(BudgetKeys.hadAll, null);
      });
      Future<void> launch() => tester.runAsync(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: LedgerScreen(
              demo: false,
              db: db,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 600));
        await tester.pump();
      });
      await launch();
      await tester.pump();
      expect(find.textContaining('A mistake in BetterBudget'), findsOneWidget);
      final data = (await tester.runAsync(db.loadLedger))!;
      expect(hadOf(data, Currency.usd, DateTime(2026, 9)).began, 30000);
      await launch();
      await tester.pump();
      expect(find.textContaining('A mistake in BetterBudget'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('a bill assigned on the month view fills its paychecks in '
        'order, so the one it is due in is full (#468, code review)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // Netflix ₮20,000 due 09.20.
      final bill = await billPlan(
        tester,
        db,
        'Netflix',
        2000000,
        DateTime(2026, 9, 20),
      );
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        await db.savePaySchedule(
          accountId: data.balanceSheetAccounts.first.id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        );
      });
      await settle(tester);
      await openBudget(tester);
      await assignOnRow(tester, bill.category, '20000');
      final rows = [
        for (final b in (await tester.runAsync(db.loadLedger))!.budgetAmounts)
          if (b.categoryId == bill.category) (dateOnly(b.date), b.amount),
      ];
      // Each paycheck what it asks: by paycheck a bill is saved for in
      // parts, 09.01–09.10 and 09.11 (the one it's due in) half each.
      expect(rows, [
        (DateTime(2026, 9, 1), 1000000),
        (DateTime(2026, 9, 11), 1000000),
      ]);
      await tidy(tester, db);
    });

    testWidgets(
      'two earners: named pays, the view by one, an amount per the other',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jenny;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: DateTime(2026, 9, 16),
          );
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.everyWeeks,
            weeks: 2,
            anchor: DateTime(2026, 9, 11),
            weekend: PayWeekend.keep,
            today: DateTime(2026, 9, 16),
          )).after.id;
        });
        await settle(tester);
        await openBudget(tester);
        String title() => tester
            .widget<Text>(find.byKey(const ValueKey('period-title')))
            .data!;
        // By month, or by either pay, each by its name: in Settings, not
        // beside the period (owner, 2026-11-16, #474).
        expect(title(), 'September 2026');
        expect(find.byKey(const ValueKey('budget-view')), findsNothing);
        await tester.tap(find.text('Settings').first);
        await tester.pumpAndSettle();
        expect(find.text('By Jeff’s paychecks'), findsOneWidget);
        expect(find.text('By Jenny’s paychecks'), findsOneWidget);
        await budgetBy(tester, jenny);
        expect(title(), 'This pay period · 09.11–09.24');
        // A view, not a change: no toast.
        expect(find.byKey(const ValueKey('toast')), findsNothing);

        // As needed asks how much per month, whichever pay the budget is
        // seen by, and offers no pay period (owner, 2026-12-24).
        await editCategory(tester, 'Groceries');
        expect(find.text('Amount per month'), findsOneWidget);
        expect(find.byKey(const ValueKey('plan-each-period')), findsNothing);
        await shown(tester, find.byKey(const ValueKey('edit-cancel')));
        await tester.tap(find.byKey(const ValueKey('edit-cancel')));
        await tester.pumpAndSettle();

        // One saved per a pay's periods before then keeps its period, and
        // says it in Edit: an Edit saved as it was changes nothing.
        Future<CategoryPlan> each() async =>
            (await tester.runAsync(db.loadLedger))!.plans.values
                .firstWhere((p) => p.kind == PlanKind.each);
        await tester.runAsync(() async {
          final groceries = (await db.loadLedger()).categories
              .firstWhere((c) => c.name == 'Groceries')
              .id;
          await db.changeCategoryPlan(
            groceries,
            CategoryPlan(
              categoryId: groceries,
              kind: PlanKind.each,
              amount: 50000000,
              start: DateTime(2026, 9, 16),
              payScheduleId: jenny,
            ),
            DateTime(2026, 9, 16),
          );
        });
        await settle(tester);
        await editCategory(tester, 'Groceries');
        expect(find.text('How often you set this money aside'), findsOneWidget);
        await shown(tester, find.byKey(const ValueKey('edit-save')));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        expect((await each()).payScheduleId, jenny);
        expect((await each()).amount, 50000000);

        // Changed to Jeff's, seen here by Jenny's periods as about a share.
        await editCategory(tester, 'Groceries');
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('plan-amount')),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          '600000',
        );
        await tester.pumpAndSettle();
        expect(find.text('Amount'), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsOneWidget);
        await shown(tester, find.byKey(const ValueKey('plan-each-period')));
        await tester.tap(find.byKey(const ValueKey('plan-each-period')));
        await tester.pumpAndSettle();
        expect(find.text('Every month'), findsWidgets);
        expect(find.text('Every pay period · Jeff'), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsNWidgets(2));
        final jeff = (await tester.runAsync(db.loadLedger))!.paySchedules
            .firstWhere((p) => p.name == 'Jeff')
            .id;
        await tester.tap(find.byKey(ValueKey('plan-each-pay-$jeff')));
        await tester.pumpAndSettle();
        expect(find.text('Amount'), findsOneWidget);
        expect(find.text('Rollover?'), findsOneWidget);
        final preview = tester
            .widget<Text>(find.byKey(const ValueKey('plan-preview')))
            .data!;
        // Jeff's period (08.25–09.24) ends with Jenny's: her 14 of its 31
        // days, as about. Its first 17, never filled, aren't asked again
        // (owner, 2026-11-15, #468).
        expect(
          preview,
          '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
        );
        await shown(tester, find.byKey(const ValueKey('edit-save')));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        final plan = (await tester.runAsync(db.loadLedger))!.plans.values
            .firstWhere((p) => p.kind == PlanKind.each);
        expect(plan.payScheduleId, jeff);
        // Seen by Jenny's pay, not its own: Assigned is her period's, so
        // the line is the plan as it was, not set against it (#467).
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
          ),
          findsWidgets,
        );
        // Nothing is left to assign and no category has money to give,
        // so the row doesn't offer to move any here (#764).
        expect(find.textContaining('here…'), findsNothing);
        // A period later, Jeff's next (09.25–10.22: the 25th is a Sunday,
        // paid the Friday before) is cut by Jenny's (09.25–10.08): 14 of
        // its 28 days, said as about.
        await tester.tap(find.byKey(const ValueKey('period-next')));
        await tester.pumpAndSettle();
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮300,000 this pay period',
          ),
          findsWidgets,
        );
        // Jenny's 11.20–12.03 holds the last 5 days of Jeff's 10.23–11.24
        // and 9 of his next 30: each its days' share, ₮90,900 and
        // ₮180,000. The 28 days before, never filled, aren't asked again
        // (owner, 2026-11-15, #468; it was "₮600,000 still to assign for
        // 10.23–11.24").
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.byKey(const ValueKey('period-next')));
          await tester.pumpAndSettle();
        }
        expect(title(), 'Pay period · 11.20–12.03');
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
          ),
          findsWidgets,
        );
        await tester.tap(find.byKey(const ValueKey('period-today')));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(LedgerScreen),
          matchesGoldenFile('goldens/budget_two_earners.png'),
        );
        // Both pays on the Income tab, by name (the view says Jenny too).
        await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        for (final (id, name) in [(jeff, 'Jeff'), (jenny, 'Jenny')]) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey('pay-row-$id')),
              matching: find.text(name),
            ),
            findsOneWidget,
          );
        }
        // ⌘Z undoes newest first: the plan, then the view; ⇧⌘Z redoes.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(title(), 'September 2026');
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        expect(title(), 'This pay period · 09.11–09.24');
        await tidy(tester, db);
      },
      tags: 'picture',
    );

    testWidgets(
      'stopping a pay moves the categories per it, and ⌘Z puts all back',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jeff, jenny, groceries, housing;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          int category(String name) =>
              data.categories.firstWhere((c) => c.name == name).id;
          groceries = category('Groceries');
          housing = category('Housing');
          final today = DateTime(2026, 9, 16);
          jeff = (await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: today,
          )).after.id;
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.everyWeeks,
            weeks: 2,
            anchor: DateTime(2026, 9, 11),
            weekend: PayWeekend.keep,
            today: today,
          )).after.id;
          // A set amount per Jeff's pay, and a bill every payday of it.
          await db.changeCategoryPlan(
            groceries,
            CategoryPlan(
              categoryId: groceries,
              kind: PlanKind.each,
              amount: 60000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
          await db.changeCategoryPlan(
            housing,
            CategoryPlan(
              categoryId: housing,
              kind: PlanKind.byDate,
              amount: 180000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
        });
        await settle(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('edit-pay-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        // Stop: the categories per Jeff are named, and the one other pay is
        // the offered answer; Every month is the other.
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('pay-stop')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(
          find.text(
            '2 categories are set by this income’s pay periods: Groceries, Housing',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('stop-move-month')), findsOneWidget);
        expect(find.byKey(ValueKey('stop-move-$jenny')), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsOneWidget);
        await drawing(tester, 'pay_stop_window');
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('stop-pay-confirm')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        expect(
          find.textContaining(RegExp(r'^Jeff stopped\. .* won’t be expected')),
          findsOneWidget,
        );
        expect(
          find.text('2 categories are now Every pay period · Jenny.'),
          findsOneWidget,
        );
        var data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        expect(data.plans[housing]!.payScheduleId, jenny);
        expect(data.plans[housing]!.kind, PlanKind.byDate);
        // One ⌘Z: Jeff's pay back, and both categories per it again.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jeff);
        expect(data.plans[housing]!.payScheduleId, jeff);
        await tidy(tester, db);
      },
    );

    testWidgets(
      'right-clicking a regular income opens Edit… and Delete, with ⌘Z (#339)',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jeff, jenny, groceries;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          groceries = data.categories
              .firstWhere((c) => c.name == 'Groceries')
              .id;
          final today = DateTime(2026, 9, 16);
          jeff = (await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: today,
          )).after.id;
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.monthly,
            day1: 10,
            // The Budget page runs by Jenny's pay periods.
            definesPeriod: true,
            today: today,
          )).after.id;
          await db.changeCategoryPlan(
            groceries,
            CategoryPlan(
              categoryId: groceries,
              kind: PlanKind.each,
              amount: 60000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
        });
        await settle(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        Future<void> rightClick(int id) async {
          await tester.tap(
            find.byKey(ValueKey('pay-row-$id')),
            buttons: kSecondaryButton,
          );
          await tester.pumpAndSettle();
        }

        // Edit… opens its form, as the row's Edit does.
        await rightClick(jenny);
        expect(find.text('Edit…'), findsOneWidget);
        // Nothing is budgeted per Jenny: Delete goes ahead with no popup.
        expect(find.text('Delete'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-edit-$jenny')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-stop')), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-stop')), findsNothing);

        await rightClick(jenny);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jenny')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        // The toast names it, and the money no longer expected.
        expect(
          find.textContaining(
            RegExp(
              r'^Jenny stopped\. ₮1,200,000 still to come on .* won’t be expected\. Paydays that came stay\.$',
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('The budget now goes by month.'), findsOneWidget);
        var data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff']);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);

        // Groceries is per Jeff: Delete… asks where it goes first, and
        // Cancel leaves everything as it was.
        await rightClick(jeff);
        expect(find.text('Delete…'), findsOneWidget);
        await drawing(tester, 'pay_right_click');
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(
          find.text(
            '1 category is set by this income’s pay periods: Groceries',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('stop-pay-cancel')));
        await tester.pumpAndSettle();
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);

        await rightClick(jeff);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('stop-pay-confirm')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jeff);
        // ⇧⌘Z stops it again, Groceries with it.
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        // Esc closes the menu a right-click opened.
        await rightClick(jenny);
        expect(find.text('Edit…'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Edit…'), findsNothing);
        await tidy(tester, db);
      },
    );

    testWidgets('Left moves money out, or in when short; warns; ⌘Z (#99)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), health = id('Health');
      final dining = id('Dining out');
      // Groceries ₮900,000, Tab, Health ₮100,000, as on payday.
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
        '100000',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      Map<int, int> amounts() => {
        for (final b in data.budgetAmounts) b.categoryId: b.amount,
      };
      Future<void> tapKey(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        // The list under a row scrolls into view once the row has grown.
        if (find.byKey(const ValueKey('move-strip')).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pumpAndSettle();
        }
      }

      // Pointing anywhere on a row outlines its Left, and says no "Move
      // money" (owner, 2026-12-24).
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getTopLeft(find.byKey(ValueKey('category-$groceries'))) +
            const Offset(60, 20),
      );
      await tester.pumpAndSettle();
      expect(find.text('Move money'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_move_hover.png'),
      );
      await mouse.removePointer();
      await tester.pumpAndSettle();

      // A click on a line that writes to the ledger.
      // A long list scrolls in its own room.
      Future<void> showLine(Object id) async {
        // The last scrollable in it: the amount's field is one too.
        final list = find
            .descendant(
              of: find.byKey(const ValueKey('move-strip')),
              matching: find.byType(Scrollable),
            )
            .last;
        final line = find.byKey(ValueKey('move-choice-$id'));
        final position = tester.state<ScrollableState>(list).position;
        final box = tester.renderObject(line);
        position.jumpTo(
          RenderAbstractViewport.of(box)
              .getOffsetToReveal(box, 0.5)
              .offset
              .clamp(position.minScrollExtent, position.maxScrollExtent),
        );
        await tester.pumpAndSettle();
      }

      Future<void> tapLine(Object id) async {
        await showLine(id);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('move-choice-$id')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
      }

      Finder onLine(Object id, String text) => find.descendant(
        of: find.byKey(ValueKey('move-choice-$id')),
        matching: find.text(text),
      );
      String mnt(int minor) => formatMoney(minor, currency: Currency.mnt);

      // Groceries has money: the list under its row moves it out (#764).
      // The categories that need money come first, under their own name.
      await tapKey('move-left-$groceries');
      expect(find.byKey(const ValueKey('move-strip')), findsOneWidget);
      expect(find.text('Out of Groceries'), findsOneWidget);
      expect(find.text('Needs money'), findsOneWidget);
      // A line that needs nothing, clicked with no amount: nothing moves,
      // and it says so.
      await showLine(health);
      await tapKey('move-choice-$health');
      expect(find.text('Enter an amount'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-strip')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '200000',
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount'), findsNothing);
      expect(find.byKey(const ValueKey('move-warning')), findsNothing);
      // Each line says what its category will have: Health's ₮100,000 and
      // this ₮200,000.
      await showLine(health);
      expect(onLine(health, 'then ${mnt(30000000)} left'), findsOneWidget);
      // One click on the line moves it.
      await tapLine(health);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 70000000, health: 30000000});
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      expect(
        find.textContaining(
          'Moved ${mnt(20000000)} '
          'from Groceries to Health',
        ),
        findsOneWidget,
      );

      // One ⌘Z puts both back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 10000000});

      // More than Groceries has: said with the numbers; Esc moves nothing.
      final has = await septemberLeft(tester, db, groceries);
      final typed = has ~/ 100 + 10000;
      await tapKey('move-left-$groceries');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '$typed',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('move-warning'))).data,
        'Groceries has ${mnt(has)} left. '
        'After this, it will be '
        '${mnt(typed * 100 - has)} overspent.',
      );
      // Back to Not assigned, only what Groceries has arrives: the rest
      // leaves it overspent, which comes off again (code review).
      expect(
        onLine('none', 'then ${mnt(85490950 + has)} left to assign'),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 10000000});

      // Dining out spent with nothing assigned. There's money not
      // assigned to cover it, so its row asks nothing; its Left opens the
      // list with money coming in, the shortfall filled in.
      final short = -await septemberLeft(tester, db, dining);
      expect(short, greaterThan(0));
      // Typed into Assigned, it's covered, and Not assigned stays where it
      // was: the spending had already come off it. ⌘Z takes it back.
      String notAssigned() =>
          tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data!;
      final free = notAssigned();
      await assignOnRow(
        tester,
        dining,
        formatShort(short, currency: Currency.mnt).substring(1),
      );
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[dining], short);
      expect(notAssigned(), free);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[dining], isNull);
      await tapKey('move-left-$dining');
      expect(find.text('Into Dining out'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('move-amount')))
            .controller!
            .text,
        typedAmount(short, Currency.mnt),
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_move.png'),
      );
      // Only what holds money is offered: Childcare, at ₮0, isn't. Each
      // line says what it has and what it will have.
      expect(
        find.byKey(ValueKey('move-choice-${id('Childcare')}')),
        findsNothing,
      );
      expect(
        onLine(groceries, 'then ${mnt(has - short)} left'),
        findsOneWidget,
      );
      // Not assigned stays where it is, and its line says why: what was
      // overspent came off when it was spent (owner, 2026-12-14).
      final covered = formatShort(short, currency: Currency.mnt);
      expect(
        onLine(
          'none',
          'stays ${mnt(85490950)}: this $covered came off when it was spent',
        ),
        findsOneWidget,
      );
      // Typing more than Health has: its line says so, and still works.
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '150000',
      );
      await tester.pumpAndSettle();
      // More than was overspent: only the rest comes off Not assigned.
      expect(
        onLine(
          'none',
          'then ${mnt(85490950 - (15000000 - short))} left to assign: '
              '$covered of it came off when it was spent',
        ),
        findsOneWidget,
      );
      await showLine(health);
      expect(onLine(health, 'then ${mnt(5000000)} overspent'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        typedAmount(short, Currency.mnt),
      );
      await tester.pumpAndSettle();
      // Not assigned is the first line.
      await tapLine('none');
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[dining], short);
      expect(amountOf(tester, 'left-$dining'), '₮0');
      expect(find.textContaining('more to Dining out'), findsOneWidget);

      // Health's money back to not assigned: only Health changes; ⌘Z.
      await tapKey('move-left-$health');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '30000',
      );
      await tester.pumpAndSettle();
      // Enter in the amount goes to the first line, Not assigned, and
      // Enter there moves the money: no mouse.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-strip')), findsOneWidget);
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 7000000, dining: short});
      expect(
        find.textContaining('from Health back to Left to assign'),
        findsOneWidget,
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[health], 10000000);

      // The other way: Groceries has money, and money can still come in
      // to it (owner, 2026-10-23).
      await tapKey('move-left-$groceries');
      await tapKey('move-way-in');
      expect(find.text('From'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '10000',
      );
      await tester.pumpAndSettle();
      await tapLine(health);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[groceries], 91000000);
      expect(amounts()[health], 9000000);
      expect(find.textContaining('from Health to Groceries'), findsOneWidget);

      // A second click on Left closes the list; so does a click away, and
      // Cancel.
      await tapKey('move-left-$groceries');
      expect(find.byKey(const ValueKey('move-strip')), findsOneWidget);
      await tapKey('move-left-$groceries');
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      await tapKey('move-left-$groceries');
      await tester.tapAt(tester.getCenter(find.text('September 2026')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      await tapKey('move-left-$groceries');
      await tapKey('move-cancel');
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[groceries], 91000000);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('a move to a category by a pay lands in one of its pays', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final gifts = data.categories.firstWhere((c) => c.name == 'Gifts').id;
      await tester.runAsync(() async {
        final today = DateTime(2026, 9, 16);
        final jenny = (await db.savePaySchedule(
          accountId: data.openAccounts
              .firstWhere((a) => a.name == 'Khan Savings')
              .id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: today,
        )).after.id;
        await db.changeCategoryPlan(
          gifts,
          CategoryPlan(
            categoryId: gifts,
            kind: PlanKind.each,
            amount: 10000000,
            start: today,
            payScheduleId: jenny,
          ),
          today,
        );
      });
      await settle(tester);
      await openBudget(tester);
      // The month on screen holds three of Jenny's pays; the move goes in
      // the one today is in (09.11–09.24), not spread over all three.
      await tester.tap(find.byKey(ValueKey('move-left-$gifts')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '50000',
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-choice-none')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(
        [
          for (final b in data.budgetAmounts)
            if (b.categoryId == gifts) (dateKey(b.date), b.amount),
        ],
        [('2026-09-11', 5000000)],
      );
      await tidy(tester, db);
    });

    testWidgets('a row short of money that Not assigned can’t give: Left '
        'opens the list, filled in, and one click moves it (#764)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1728, 1000));
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), dining = id('Dining out');
      String mnt(int minor) => formatMoney(minor, currency: Currency.mnt);
      // Everything, and more, goes to Groceries: nothing is left to assign.
      await tester.tap(find.byKey(ValueKey('assigned-$groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '2300000',
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final short = -await septemberLeft(tester, db, dining);
      expect(short, greaterThan(0));
      // The row has no link of its own (owner, 2026-12-24); its Left opens
      // the list under it, the amount filled in.
      expect(find.textContaining('here…'), findsNothing);
      final door = find.byKey(ValueKey('move-left-$dining'));
      await shown(tester, door);
      await tester.tap(door);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Into Dining out'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('move-amount')))
            .controller!
            .text,
        typedAmount(short, Currency.mnt),
      );
      // Nothing is left to assign, so Not assigned isn't on the list;
      // Groceries is, with what it will have.
      expect(find.byKey(const ValueKey('move-choice-none')), findsNothing);
      final has = await septemberLeft(tester, db, groceries);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('move-choice-$groceries')),
          matching: find.text('then ${mnt(has - short)} left'),
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_move_here_open.png'),
      );
      // One click on the line moves it.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey('move-choice-$groceries')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      Map<int, int> amounts() => {
        for (final b in data.budgetAmounts) b.categoryId: b.amount,
      };
      expect(amounts(), {groceries: 230000000 - short, dining: short});
      expect(find.byKey(const ValueKey('move-strip')), findsNothing);
      expect(
        find.textContaining('Moved ${mnt(short)} from Groceries to Dining out'),
        findsOneWidget,
      );
      // ⌘Z puts it back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 230000000});
      await tidy(tester, db);
    }, tags: 'picture');
  });
}
