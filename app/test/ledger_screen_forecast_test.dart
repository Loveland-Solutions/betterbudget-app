import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/ui/appearance.dart';
import 'package:betterbudget/ui/balance_header.dart' show ForecastPanel;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('on payday the warning waits for the salary', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    // The seed's salary is due 10.10; it's 10.10 and a ₮2,000,000 bill is due
    // on 10.15.
    await tester.runAsync(() async {
      await seedDemoIfEmpty(db, DateTime(2026, 9, 16));
      final ledger = await db.loadLedger();
      await db.postSimple(
        accountId: ledger.balanceSheetAccounts.first.id,
        date: DateTime(2026, 10, 15),
        today: DateTime(2026, 10, 10),
        payee: 'МУИС',
        counterAccountId: ledger.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -200000000,
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 10, 10, 9),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Runs out 10.15 unless ₮2,500,000 due today comes'),
      findsOneWidget,
    );
    expect(find.text('+₮2,500,000 in, due today'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('warn under an amount: the line turns amber (#407)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    expect(find.text('Warn under…'), findsOneWidget);
    await tapAndWait(tester, find.text('Warn under…'));
    expect(
      find.text('Warn me before TDB Checking goes under:'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('forecast-warn-under-field')),
      '2000000',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text('Warning set: TDB Checking under ₮2,000,000'),
      findsOneWidget,
    );
    expect(find.text('Warn under ₮2,000,000'), findsOneWidget);
    // The sidebar says the day, in amber, under the balance.
    expect(find.textContaining('Under ₮2,000,000 on '), findsOneWidget);
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_warn_under.png'),
    );
    // Undo takes it away again.
    await tapAndWait(tester, find.text('Undo'));
    expect(find.text('Warn under…'), findsOneWidget);
    expect(find.textContaining('Under ₮2,000,000 on '), findsNothing);
    await redo(tester);
    expect(find.text('Warn under ₮2,000,000'), findsOneWidget);
    // Turn off the warning, from the same box.
    await tapAndWait(tester, find.text('Warn under ₮2,000,000'));
    await tapAndWait(tester, find.text('Turn off the warning'));
    expect(find.text('Warn under…'), findsOneWidget);
    expect(find.text('Warning turned off for TDB Checking'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('money put aside for later is said under the chart (#417)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final said = find.byKey(const ValueKey('forecast-put-aside'));
    expect(said, findsNothing);
    late int car;
    Future<void> hold(int amount) => tester.runAsync(() async {
      await db.setBudgetAmount(
        car,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        amount,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.runAsync(() async {
      final checking = (await db.loadLedger()).balanceSheetAccounts.first;
      car = await db.createCategory('Car repairs');
      await db.setCategoryPlan(
        car,
        CategoryPlan(
          categoryId: car,
          kind: PlanKind.each,
          amount: 100000000,
          start: DateTime(2026, 9),
          spentEach: false,
        ),
      );
      await db.setCategoryMoney(
        car,
        currency: Currency.mnt,
        paidFrom: checking.id,
      );
    });
    await hold(100000000);
    await settle(tester);
    expect(
      find.text(
        '₮1,000,000 of the money in this forecast is put aside for later: '
        'Car repairs.',
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_put_aside.png'),
    );
    // More than the account has is said as that.
    await hold(900000000);
    await settle(tester);
    expect(
      find.text(
        '₮9,000,000 is put aside for later in Car repairs, more than '
        'TDB Checking holds today. If the money is in another account, '
        'change “Account paid from”.',
      ),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('a savings goal: its amount expected on its date, with no row '
      'to confirm (#418)', (tester) async {
    final db = await pumpLedger(tester);
    late int goal;
    await tester.runAsync(() async {
      final checking = (await db.loadLedger()).balanceSheetAccounts.first;
      goal = await db.createCategory('Tsagaan Sar');
      await db.setPreference(ReadyKeys.goal(goal), 'yes');
      await db.setCategoryPlan(
        goal,
        CategoryPlan(
          categoryId: goal,
          kind: PlanKind.byDate,
          amount: 200000000,
          start: DateTime(2026, 9),
          due: DateTime(2026, 9, 18),
          paidFrom: checking.id,
        ),
      );
      await db.setPreference('forecast.customEnd', '2026-09-24T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The key names what the goals take, apart from the rows waiting.
    expect(find.text('Savings goals −₮2,000,000'), findsOneWidget);
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_savings_goal.png'),
    );
    // No payment is scheduled for it.
    final data = (await tester.runAsync(() async {
      await db.ensurePlanBills(DateTime(2026, 9, 16));
      return db.loadLedger();
    }))!;
    expect(data.txns.where((x) => x.planCategoryId == goal), isEmpty);
    // The list of what's coming says what it is, and a click opens nothing.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    final line = find.textContaining('savings goal, to spend from 09.18');
    expect(line, findsOneWidget);
    await tapAndWait(tester, line);
    expect(line, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('under water the whole time: ₮0 stays on the chart', (
    tester,
  ) async {
    // The chart is framed on the money that moves, so an account whose every
    // balance is negative has no ₮0 inside its own range. Without forcing it
    // in, the zero line, the coral fill and the coral half of the stroke all
    // went, and a drowning account drew exactly like a healthy one.
    // The open row's cursor shows, held still, so the picture doesn't hang
    // on where its blink is.
    EditableText.debugDeterministicCursor = true;
    addTearDown(() => EditableText.debugDeterministicCursor = false);
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'МУИС',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Tuition',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '5000000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // Today is already below zero, and every day after it is too.
    expect(find.textContaining('−₮817,550'), findsWidgets);
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_under_water.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('a future bill turns the forecast into a warning', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.tap(find.widgetWithText(TextField, 'Date'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Date'), '09.30');
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'МУИС',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Tuition',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '₮0.00'),
      '2000000+100000',
    );
    // The write is real SQLite I/O, so let it run outside the fake clock.
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // No headline: the chart says it, going coral under ₮0 with the dip's
    // own figure (ADR 0004, "The forecast's chart does the talking"). The
    // sidebar carries the words, for an account you aren't on: a line
    // under the account's balance (owner, 2026-11-14, #461).
    final short = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('runs-out-'),
    );
    expect(short, findsOneWidget);
    expect(tester.widget<Text>(short).data, 'Runs out on 09.30');
    expect(find.textContaining('Runs out on'), findsOneWidget);
    // Its tooltip names the first dip, what it would take to stay above
    // zero that day; the headline keeps the lowest point.
    expect(
      find.byTooltip('Runs out on 09.30 · ₮357,750 short'),
      findsOneWidget,
    );
    // The entry row stays open with a blinking cursor; hold it steady so the
    // capture doesn't depend on when it's taken.
    EditableText.debugDeterministicCursor = true;
    addTearDown(() => EditableText.debugDeterministicCursor = false);
    // The row refocuses its payee once the save has come back.
    await settle(tester);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_short.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('a late bill bigger than the balance: the sidebar says the '
      'account runs out today (#461)', (tester) async {
    final db = await pumpLedger(tester);
    // A scheduled ₮5,000,000 bill a week late, against ₮4,182,450: the
    // forecast counts a late bill as due today, so today is the day.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final tuition = ledger.categories
          .firstWhere((c) => c.name == 'Tuition')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'МУИС',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -500000000, cleared: Cleared.uncleared),
          (accountId: tuition, amount: 500000000, cleared: Cleared.uncleared),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    final short = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('runs-out-'),
    );
    expect(short, findsOneWidget);
    // Not "Runs out on 09.16", today's own date.
    expect(tester.widget<Text>(short).data, 'Runs out today');
    expect(find.byTooltip('Runs out today · ₮817,550 short'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('trouble past the view is said above the forecast', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Pay on the 10th into TDB Checking (it takes over the demo's salary
    // typed for 10.10), so the account is looked at a year of paychecks
    // ahead; and a bill on 11.20, past the pay period the forecast shows
    // (to the 11.10 paycheck), bigger than what's there by then.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await db.savePaySchedule(
        accountId: checking,
        amount: 250000000,
        rule: PayRule.monthly,
        day1: 10,
        today: DateTime(2026, 9, 16),
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 11, 20),
        today: DateTime(2026, 9, 16),
        payee: 'МУИС',
        counterAccountId: ledger.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -800000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The headline is calm; the line above the title isn't. It names the
    // first dip: what it would take to stay above zero that day. The
    // sidebar says nothing yet: it looks 60 days ahead, and 11.20 is 65
    // days off (owner, 2026-11-14, #461).
    expect(find.text('Two paychecks'), findsOneWidget);
    expect(
      find.text('After 11.10: runs out on 11.20 · ₮1,607,750 short'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('runs-out-'),
      ),
      findsNothing,
    );
    // A click looks that far: 90 days reaches 11.20, 60 don't. The
    // December paycheck is expected, not a row.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-short-ahead')),
    );
    // The 90 days button is the one filled now, and the shortfall is the
    // chart's to say: the line goes coral under ₮0 and the dip carries the
    // figure, so no sentence repeats it.
    expect(find.text('90 days'), findsOneWidget);
    expect(find.textContaining('Runs out'), findsNothing);
    expect(find.byKey(const ValueKey('forecast-short-ahead')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('how far ahead the forecast looks is a row of buttons', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Every length is on the card, in one click, with the one you're on
    // filled: no menu to open first, and no sentence naming the end date,
    // which the chart already carries (ADR 0004, 2026-11-08).
    expect(find.text('Two paychecks'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('90 days'), findsOneWidget);
    expect(find.text('1 year'), findsOneWidget);
    expect(find.textContaining('Until your income'), findsNothing);
    // 60 days and 6 months went with the dropdown.
    expect(find.text('60 days'), findsNothing);
    expect(find.text('6 months'), findsNothing);
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-days90')),
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_span_90.png'),
    );
    // One choice for every account, kept in the ledger.
    var data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'days90');
    // And back to the pay period, in one click.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-payPeriod')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'payPeriod');
    await tidy(tester, db);
  });

  testWidgets('Custom… picks the day the forecast runs to', (tester) async {
    final db = await pumpLedger(tester);
    // The row ends with Custom…, after the lengths (#397). It says a word,
    // not a date, until a day is picked.
    expect(find.text('Custom…'), findsOneWidget);
    expect(find.byTooltip('Choose the day the forecast runs to.'), findsOne);
    // It opens the app's own calendar, on the month today is in.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    final calendar = find.byKey(const ValueKey('forecast-span-calendar'));
    expect(calendar, findsOneWidget);
    // Nothing here schedules a transaction, so the row's line about that
    // stays away.
    expect(
      find.textContaining('after today', findRichText: true),
      findsNothing,
    );
    // Esc closes the calendar and hands focus back, without picking
    // anything: the ledger screen's own Esc must not get it first.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(calendar, findsNothing);
    var kept = (await tester.runAsync(db.loadLedger))!;
    expect(kept.prefs['forecast.span'], isNot('custom'));
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    expect(calendar, findsOneWidget);
    // Today is 09.16: a day in the past can't be picked, a later one can.
    await tapAndWait(
      tester,
      find.descendant(of: calendar, matching: find.text('10')),
    );
    var data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], isNot('custom'));
    await tapAndWait(
      tester,
      find.descendant(of: calendar, matching: find.text('20')),
    );
    // The calendar closes, and the day is kept beside the choice: one
    // choice for every account, as the lengths are.
    expect(calendar, findsNothing);
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'custom');
    expect(data.prefs['forecast.customEnd'], startsWith('2026-09-20'));
    // The filled button says the date, so the row still names the range
    // drawn, and the bill list runs to that day.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('forecast-horizon')),
        matching: find.text('2026.09.20'),
      ),
      findsOneWidget,
    );
    expect(find.text('Custom…'), findsNothing);
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 09.20'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_span_custom.png'),
    );
    // Another length, and the button keeps the day it says: one click goes
    // back to it, as every other button in the row takes one click.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-days30')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'days30');
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'custom');
    await tidy(tester, db);
  });

  testWidgets('money due on the day picked waits, as on a payday', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Today is 09.16, the demo's salary is scheduled 10.10. Picking 10.10 is
    // picking the day something has to be paid, so the salary due that day
    // isn't counted as arrived (owner, 2026-11-09, #410) — the balance the
    // chart names for the day is what the household has if it hasn't landed.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-10-10T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The key under the rail says money out alone: no tick came in.
    expect(find.textContaining('Money in +₮'), findsNothing);
    expect(find.textContaining('Money out −₮'), findsOneWidget);
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 10.10'), findsOneWidget);
    // The paycheck still closes the list, past the end, the way it does
    // when a pay period ends on it: the money is seen coming, the line
    // doesn't lean on it. The list's header names 10.10 too, so a line
    // says why that one has a balance of its own.
    expect(find.text('+₮2,500,000'), findsOneWidget);
    expect(find.byKey(const ValueKey('forecast-not-counted')), findsOneWidget);
    expect(
      find.text('Not counted: it may arrive after the payments go out.'),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    // One day further and it has arrived: the income is a tick of its own.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-10-11T00:00:00.000');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.textContaining('Money in +₮2,500,000'), findsOneWidget);
    // Arrived, so nothing is held back and the list says nothing about it.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.byKey(const ValueKey('forecast-not-counted')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('a day that has gone by falls back to 30 days', (tester) async {
    final db = await pumpLedger(tester);
    // A day picked last autumn, opened again in the spring: the forecast
    // can't draw backwards, so it falls back the way a pay period with no
    // payday ahead does — and says so by filling 30 days.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-08-01T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The word comes back on the last button: there is no day to show.
    expect(find.text('Custom…'), findsOneWidget);
    expect(find.text('2026.08.01'), findsNothing);
    // And the bill list runs 30 days out, not to a day that has passed.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 10.16'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('a day more than a year out draws, and says the year', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Picked through the calendar this is a year of clicks, so it's set
    // the way the app stores it. Today is 09.16.2026.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2027-12-20T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('forecast-horizon')),
        matching: find.text('2027.12.20'),
      ),
      findsOneWidget,
    );
    // Every monthly bill now falls on two 02.16s, so the chart's dots and
    // the bill list both have to tell the years apart.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 2027.12.20'), findsOneWidget);
    expect(find.text('2026.10.01'), findsWidgets);
    expect(find.text('10.01'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('the ⓘ says what the forecast is', (tester) async {
    final db = await pumpLedger(tester);
    // The one place on the card where language lives.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-what')));
    // Each sentence is its own message; they sit in one paragraph.
    expect(
      find.text(
        'The forecast shows your financial short-term future if the budget '
        'is followed. It puts scheduled payments and income on a timeline.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'It starts with today’s working balance. You can change how far '
        'ahead it looks with the buttons above.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text('Drag across the chart to look closer at those days.'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('drag across the chart to look closer; Zoom out goes back', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final chart = find.byKey(const ValueKey('forecast-events'));
    final zoomOut = find.byKey(const ValueKey('forecast-zoom-out'));
    final days = find.byKey(const ValueKey('forecast-zoomed-days'));
    final box = tester.getRect(chart);
    Future<void> drag(double from, double by) async {
      final g = await tester.startGesture(
        box.centerLeft + Offset(box.width * from, 0),
        kind: PointerDeviceKind.mouse,
      );
      await g.moveBy(Offset(box.width * by / 2, 0));
      await tester.pump();
      await g.moveBy(Offset(box.width * by / 2, 0));
      await tester.pump();
      await g.up();
      await settle(tester);
    }

    expect(zoomOut, findsNothing);
    // While the button is down, the days being picked are washed in blue
    // with their first and last dates under them.
    final g = await tester.startGesture(
      box.centerLeft + Offset(box.width * 0.2, 0),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    await g.moveBy(Offset(box.width * 0.4 - 20, 0));
    await tester.pump();
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_zoom_pick.png'),
    );
    await g.up();
    await settle(tester);
    expect(zoomOut, findsOneWidget);
    expect(find.text('Zoom out'), findsOneWidget);
    expect(tester.widget<Text>(days).data, '09.21–10.02');
    // The chips count the days in view: one bill in them, and no pay.
    expect(find.textContaining('Money in'), findsNothing);
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_zoomed.png'),
    );
    await tapAndWait(tester, zoomOut);
    expect(zoomOut, findsNothing);
    expect(find.textContaining('Money in'), findsOneWidget);

    // Right to left picks the same way, and Esc goes back with no click
    // on the chart first.
    await drag(0.7, -0.4);
    expect(zoomOut, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(zoomOut, findsNothing);

    // Another range drops the zoom.
    await drag(0.2, 0.4);
    expect(zoomOut, findsOneWidget);
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-days90')),
    );
    expect(zoomOut, findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a click on a bill that wobbles still opens it', (tester) async {
    final db = await pumpLedger(tester);
    final rent = find.byKey(const ValueKey('forecast-event-2026.09.20'));
    // A trackpad's press drifts a few points: still a click, not a zoom.
    final g = await tester.startGesture(
      tester.getCenter(rent) + const Offset(0, -6),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(3, 0));
    await tester.pump();
    await g.moveBy(const Offset(2, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('forecast-zoom-out')), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    await tidy(tester, db);
  });

  group('accounts', () {
    Future<void> menu(WidgetTester tester, String item) async {
      await tester.tap(find.byKey(const ValueKey('account-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(item)));
      await tester.pumpAndSettle();
    }

    testWidgets('add a card, answer what is owed, and it starts there', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-account-name')),
        'Khan Visa',
      );
      await tester.tap(find.byKey(const ValueKey('kind-liability')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/account_new.png'),
      );
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('new-account-create')),
      );

      expect(find.text('What do you owe on it today?'), findsOneWidget);
      expect(
        find.text(
          'What you’ve used, not the available limit · empty starts at ₮0',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('start-balance')),
        '500000',
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/account_start.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('start-account')));
      expect(find.text('₮500,000.00 owed'), findsOneWidget); // sidebar
      // Payee and category both say it, singular (owner, 2026-09-30).
      expect(find.text('Opening balance'), findsNWidgets(2));
      expect(find.text('Opening balances'), findsNothing);
      // Only what hasn't cleared is left to type, so the entry row is open,
      // with no toast: the account was just made (owner, 2026-09-30).
      expect(find.textContaining('Started at'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'New transaction — payee'),
        findsOneWidget,
      );

      // ⌘Z takes the balance back (no toast to click), then the account.
      // Esc closes the entry row and leaves ⌘Z working, no click needed.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('What do you owe on it today?'), findsOneWidget);
      await tester.tap(find.text('What do you owe on it today?'));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Khan Visa'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('empty starts at ₮0 with the entry row open', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('new-account-create')),
      );
      expect(find.text('New account'), findsWidgets);
      await tapAndWait(tester, find.byKey(const ValueKey('start-account')));
      expect(find.byKey(const ValueKey('account-start')), findsNothing);
      expect(
        find.widgetWithText(TextField, 'New transaction — payee'),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('click the name to rename it', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('account-name')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-name-field')),
        'TDB Salary',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('TDB Salary'), findsNWidgets(2)); // title, sidebar
      await tapAndWait(tester, find.text('Undo'));
      expect(find.text('TDB Salary'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('right-click an account in the sidebar for its menu', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final savings = find.text('Khan Savings').first;
      await tester.tap(savings, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('menu-archive')), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_right_click.png'),
      );
      // Edit… opens with its name, type, and a Save (owner, 2026-11-21).
      await tester.tap(find.byKey(const ValueKey('menu-edit')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('edit-account-name'));
      expect(tester.widget<TextField>(field).controller!.text, 'Khan Savings');
      await drawing(tester, 'account_edit');
      await tester.enterText(field, 'Khan Goal');
      await tester.tap(find.byKey(const ValueKey('edit-account-save')));
      await settle(tester);
      expect(find.text('Khan Goal'), findsWidgets); // sidebar, and the toast

      // Archive from the menu, on an account that isn't open.
      await tester.tap(find.text('Cash wallet'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-archive')));
      await tester.pumpAndSettle();
      expect(find.text('Archive Cash wallet?'), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      expect(find.text('Cash wallet'), findsNothing);
      expect(find.text('Khan Goal'), findsNWidgets(2)); // still open
      await tidy(tester, db);
    });

    testWidgets('archive says what it leaves; Settings brings it back', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await menu(tester, 'menu-archive');
      expect(find.textContaining('₮4,182,450 is still in it'), findsOneWidget);
      expect(
        find.textContaining('3 scheduled rows (Zaisan Residence 09.20'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '1 scheduled transfer stays on the other account’s forecast '
          '(Golomt Visa 09.25)',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_archive.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      // Gone from the sidebar; the next account opens; net worth unchanged.
      expect(find.text('₮4,182,450'), findsNothing);
      expect(find.text('Khan Savings'), findsNWidgets(2)); // title, sidebar
      expect(find.text('₮16,228,750.00'), findsOneWidget);
      expect(find.text('incl. ₮4,182,450 in archived'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.text('Archived accounts'), findsOneWidget);
      // Below the fold since Settings has its Budgets card (#675).
      await tester.ensureVisible(find.textContaining('Show in sidebar'));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.textContaining('Show in sidebar'));
      expect(find.text('₮4,182,450.00'), findsOneWidget);
      expect(find.text('TDB Checking'), findsNWidgets(2)); // title, sidebar
      await tidy(tester, db);
    });

    testWidgets('delete says what goes and what stays, then does it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await menu(tester, 'menu-delete');
      expect(find.text('Delete TDB Checking?'), findsOneWidget);
      expect(
        find.textContaining(
          'Its transfers stay on the other accounts as “TDB Checking (deleted)”: '
          '2 on Golomt Visa, 1 on Khan Savings.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'This deletes the account and its 13 rows, 4 of them reconciled.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Net worth goes down by ₮4,182,450'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_delete.png'),
      );
      // Enter doesn't delete: the dialog is read, then clicked.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Delete TDB Checking?'), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));

      expect(find.text('TDB Checking deleted'), findsOneWidget);
      // Undo on its toast, as the phone's has (owner, 2026-11-21).
      expect(find.text('Undo'), findsOneWidget);
      await tester.tap(find.text('Khan Savings').first);
      await tester.pumpAndSettle();
      expect(find.text('TDB Checking (deleted)'), findsWidgets);

      // ⌘Z still works, as for everything this session.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('TDB Checking'), findsWidgets);
      expect(find.text('TDB Checking (deleted)'), findsNothing);

      // Redo deletes it again, with the same rows.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('TDB Checking (deleted)'), findsWidgets);
      final ledger = await tester.runAsync(db.loadLedger);
      final checking = ledger!.accounts.values.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      expect(checking.deleted, isTrue);
      await tidy(tester, db);
    });
  });

  group('all accounts', () {
    testWidgets('every account in one register, each row naming its account', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      expect(find.text('All accounts'), findsWidgets);
      expect(find.text('Account'), findsOneWidget); // the last column
      // A transfer shows once, from the account the money leaves.
      final ledger = await tester.runAsync(db.loadLedger);
      final savings = ledger!.registerAll().posted.firstWhere(
        (r) => r.payee == 'Khan Savings',
      );
      expect(ledger.accounts[savings.accountId]!.name, 'TDB Checking');
      expect(savings.amount, isNegative);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('a new row goes in the account picked in the row', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      await openEntry(tester);
      // It starts on the account that was open.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('entry-account')),
          matching: find.text('TDB Checking'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('entry-account')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final wallet = ledger!.openAccounts.firstWhere(
        (a) => a.name == 'Cash wallet',
      );
      await tester.tap(find.byKey(ValueKey('pick-account-${wallet.id}')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Хүнсний дэлгүүр',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Groceries',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '12000');
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts_entry.png'),
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final after = await tester.runAsync(db.loadLedger);
      final row = after!
          .registerFor(wallet.id)
          .posted
          .where((r) => r.payee == 'Хүнсний дэлгүүр');
      expect(row, hasLength(1));
      await tidy(tester, db);
    });

    testWidgets('a category’s Spent opens its rows, with a total', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final groceries = ledger!.categories.firstWhere(
        (c) => c.name == 'Groceries',
      );
      await tester.tap(find.byKey(ValueKey('spent-${groceries.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Category: Groceries'), findsOneWidget);
      // The budget's period: this month, which the chip names.
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('2 rows · ₮276,650.50 spent'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsNothing); // Dining out
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts_category.png'),
      );
      // Esc takes the filter off.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('filter-chip')), findsNothing);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // The usage, at the bottom of Edit (here from ⋯), opens every row,
      // all time.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await reveal(
        tester,
        find.byKey(ValueKey('category-menu-${groceries.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('category-menu-${groceries.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-edit')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 rows · last'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-rows')));
      await tester.pumpAndSettle();
      expect(find.text('Category: Groceries'), findsOneWidget);
      expect(find.byKey(const ValueKey('period-chip')), findsNothing);

      // The totals row's Spent opens the period's rows, every category's
      // (#273).
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('total-spent-MNT')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('total-spent-MNT')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
      expect(find.byKey(const ValueKey('filter-chip')), findsNothing);
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // The line under the sum says the same Spent as the Total row, in a
      // sentence, and opens the same rows.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      final line = find.byKey(const ValueKey('sum-spent'));
      expect(line, findsOneWidget);
      final total = tester.widget<Money>(
        find.descendant(
          of: find.byKey(const ValueKey('total-spent-MNT')),
          matching: find.byType(Money),
        ),
      );
      final words = tester
          .widget<Text>(find.descendant(of: line, matching: find.byType(Text)))
          .data!;
      // Nothing waits in Not categorized and Saved spent nothing here, so
      // it is the Total row's figure, alone (#668).
      expect(find.byKey(const ValueKey('sum-loose')), findsNothing);
      expect(
        words,
        'Spent in September: '
        '${formatShort(total.minor, currency: Currency.mnt)}',
      );
      await tester.tap(line);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets(
      'a batch stays on the picked account; hovering its list keeps the row',
      (tester) async {
        final db = await pumpLedger(tester);
        await tester.tap(find.byKey(const ValueKey('all-accounts')));
        await tester.pumpAndSettle();
        await openEntry(tester);
        final ledger = await tester.runAsync(db.loadLedger);
        final wallet = ledger!.openAccounts.firstWhere(
          (a) => a.name == 'Cash wallet',
        );
        // Open the list and move a real mouse over it, before typing.
        await tester.tap(find.byKey(const ValueKey('entry-account')));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(
          tester.getCenter(find.byKey(ValueKey('pick-account-${wallet.id}'))),
        );
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(ValueKey('pick-account-${wallet.id}')));
        await tester.pumpAndSettle();
        await mouse.removePointer();

        Future<void> add(String payee) async {
          await tester.enterText(
            find.widgetWithText(TextField, 'New transaction — payee'),
            payee,
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Category'),
            'Groceries',
          );
          await tester.enterText(
            find.widgetWithText(TextField, '₮0.00'),
            '5000',
          );
          await tester.runAsync(() async {
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await Future<void>.delayed(const Duration(milliseconds: 300));
          });
          await settle(tester);
        }

        await add('Market one');
        await add('Market two');
        final after = await tester.runAsync(db.loadLedger);
        final inWallet = after!
            .registerFor(wallet.id)
            .posted
            .map((r) => r.payee)
            .toSet();
        expect(inWallet, containsAll(['Market one', 'Market two']));
        await tidy(tester, db);
      },
    );

    testWidgets('Edit… from the sidebar opens with that account\'s name', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('Khan Savings').first,
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-edit')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('edit-account-name'));
      expect(tester.widget<TextField>(field).controller!.text, 'Khan Savings');
      await tidy(tester, db);
    });

    testWidgets('a card payment not yet on the card reads uncleared', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      final ids = {for (final a in ledger!.openAccounts) a.name: a.id};
      late int txn;
      await tester.runAsync(() async {
        txn = await db.postSimple(
          accountId: ids['TDB Checking']!,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          payee: 'Card payment',
          counterAccountId: ids['Golomt Visa']!,
          amount: -10000000,
        );
        final bank = (await db.loadLedger())
            .registerFor(ids['TDB Checking']!)
            .posted
            .firstWhere((r) => r.txnId == txn);
        await db.toggleCleared(bank.entryId); // left the bank
      });
      final after = await tester.runAsync(db.loadLedger);
      final row = after!.registerAll().posted.firstWhere((r) => r.txnId == txn);
      expect(row.cleared, Cleared.uncleared);
      expect(row.clearedIn, 'Golomt Visa');
      await tidy(tester, db);
    });
  });

  testWidgets('the popup in light mode: gold with dark text, the payee on '
      'its own line, the offer a button', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final db = AppDatabase(NativeDatabase.memory());
    final appearance = AppearanceController();
    await tester.runAsync(() async {
      await tester.pumpWidget(
        AppearanceScope(
          controller: appearance,
          child: Builder(
            builder: (_) => MaterialApp(
              debugShowCheckedModeBanner: false,
              themeAnimationDuration: Duration.zero,
              theme: appTheme(),
              home: LedgerScreen(
                demo: true,
                db: db,
                clock: () => DateTime(2026, 9, 16, 10),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // A bank's long payee, with another row of it still waiting.
      final data = await db.loadLedger();
      final checking = data.balanceSheetAccounts.first.id;
      final waiting = await db.createCategory('Not categorized');
      for (final day in [14, 15]) {
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, day),
          today: DateTime(2026, 9, 16),
          payee: 'IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4',
          counterAccountId: waiting,
          amount: -20000,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(Mid.isLight, isTrue);
    await tester.tap(
      find.text('IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    final fees = find.descendant(
      of: find.byType(MenuItemButton),
      matching: find.text('Bank fees'),
    );
    await reveal(tester, fees);
    await tester.pumpAndSettle();
    await tapAndWait(tester, fees);
    expect(find.text('Filed under Bank fees'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('toast-detail'))).data,
      '09.15 · −₮200 · IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4',
    );
    expect(
      find.text('Remember this for next time, and file 1 more row now'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/popup_offer_light.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('the popup stays while the pointer is on it', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    await tapAndWait(
      tester,
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Groceries'),
      ),
    );
    final popup = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast');
    expect(popup, findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(popup));
    await tester.pump();
    // Well past when it would have gone.
    await tester.pump(const Duration(seconds: 30));
    expect(popup, findsOneWidget);
    // Off it: a few seconds more, then gone.
    await mouse.moveTo(const Offset(600, 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(popup, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(popup, findsNothing);
    await tidy(tester, db);
  });

  group('the popup and the pointer', () {
    final popup = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast');

    Future<void> file(WidgetTester tester) async {
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
    }

    Future<TestGesture> pointer(WidgetTester tester, Offset at) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: at);
      addTearDown(mouse.removePointer);
      return mouse;
    }

    testWidgets('crossing an offer on the way elsewhere keeps its time', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await file(tester);
      expect(find.byKey(const ValueKey('toast-more')), findsOneWidget);
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(tester.getCenter(popup));
      await tester.pump();
      await mouse.moveTo(const Offset(600, 200));
      await tester.pump();
      // Five of its twelve seconds: it used to be gone by now.
      await tester.pump(const Duration(seconds: 5));
      expect(popup, findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('one that takes the place of a popup the pointer is on '
        'stays under it', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(tester.getCenter(popup));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(find.text('Undone · Filed under Groceries'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(popup, findsOneWidget);
      // Off it, it leaves as any popup does.
      await mouse.moveTo(const Offset(600, 200));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('after its offer is clicked, the popup that answers stays '
        'under the pointer', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final at = tester.getCenter(find.byKey(const ValueKey('toast-more')));
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(at);
      await tester.pump();
      await mouse.down(at);
      await mouse.up();
      await tester.pump();
      await settle(tester);
      await settle(tester);
      expect(
        find.textContaining('Groceries remembered for next time'),
        findsOneWidget,
      );
      expect(tester.getRect(popup).contains(at), isTrue);
      await tester.pump(const Duration(seconds: 30));
      expect(popup, findsOneWidget);
      // Taken back, the popup doesn't go on saying rows were filed.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(
        find.text('Undone · Groceries remembered for next time'),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('the mouse wheel over it scrolls the list under it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final list = tester.state<ScrollableState>(find.byType(Scrollable).last);
      expect(list.position.maxScrollExtent, greaterThan(0));
      expect(list.position.pixels, 0);
      final at = tester.getCenter(popup);
      await pointer(tester, at);
      await tester.pump();
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: at,
          kind: PointerDeviceKind.mouse,
          scrollDelta: const Offset(0, 120),
        ),
      );
      await tester.pumpAndSettle();
      expect(list.position.pixels, greaterThan(0));
      await tidy(tester, db);
    });

    testWidgets('remembering another category for a payee says what it was '
        'before', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      await settle(tester);
      expect(
        find.textContaining('Groceries remembered for next time'),
        findsOneWidget,
      );
      // Still chosen: its Categorize again.
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Dining out'),
        ),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      await settle(tester);
      expect(
        find.text(
          'Dining out remembered for next time · it was Groceries before',
        ),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('one that appears under a pointer left in the corner leaves '
        'in its own time', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final where = tester.getCenter(popup);
      await tester.tap(
        find.descendant(of: popup, matching: find.byIcon(Icons.close_rounded)),
      );
      await tester.pump();
      expect(popup, findsNothing);
      await pointer(tester, where);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(popup, findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    // On a Mac a click outside a text field takes the cursor out of it.
    testWidgets(
      'a click on the popup is not a click away from a new row',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final db = await pumpLedger(tester);
        await file(tester);
        await openEntry(tester);
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: popup,
            matching: find.byIcon(Icons.close_rounded),
          ),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(popup, findsNothing);
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tidy(tester, db);
      },
    );

    testWidgets('opening a row to edit puts the popup away', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      expect(popup, findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      // ⌘Z still takes back what it said, once the Edit is closed.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(find.text('Undone · Filed under Groceries'), findsOneWidget);
      await tidy(tester, db);
    });

    // A Mac draws buttons smaller than the tests' own platform does, and
    // Undo sat higher than the sentence beside it (owner's screenshot,
    // 2026-10-07).
    testWidgets(
      'on a Mac, Undo is level with the sentence and the offer keeps its '
      'height',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final db = await pumpLedger(tester);
        await file(tester);
        final said = tester.getCenter(
          find.byKey(const ValueKey('toast-message')),
        );
        final undo = tester.getCenter(
          find.descendant(of: popup, matching: find.text('Undo')),
        );
        final close = tester.getCenter(
          find.descendant(
            of: popup,
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        expect(undo.dy, moreOrLessEquals(said.dy, epsilon: 1));
        expect(close.dy, moreOrLessEquals(said.dy, epsilon: 1));
        expect(
          tester.getSize(find.byKey(const ValueKey('toast-more'))).height,
          greaterThanOrEqualTo(34),
        );
        await tidy(tester, db);
      },
    );

    testWidgets('a row with no payee has no place for one', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        await db.postSimple(
          accountId: data.balanceSheetAccounts.first.id,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          payee: '',
          counterAccountId: await db.createCategory('Odds'),
          amount: -12345,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('−₮123.45', findRichText: true).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
      // Which row it was still says, without an empty place for the payee.
      expect(find.text('Filed under Groceries'), findsOneWidget);
      expect(find.text('09.16 · −₮123.45'), findsOneWidget);
      await tidy(tester, db);
    });
  });
}
