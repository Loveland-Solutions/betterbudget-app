import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/forecast.dart' show ForecastFloor;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

/// The Forecast page (#405): the bars of one bank account and the sum of
/// the bar picked. The figures themselves are in `forecast_bars_test.dart`.
void main() {
  setUpLedgerTests();

  Future<void> openForecast(WidgetTester tester) =>
      openSection(tester, 'forecast');

  /// A household paid twice a month, with two pays behind it and a budget
  /// for groceries, transport and dining out.
  Future<void> paid(WidgetTester tester, AppDatabase db) async {
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      final checking = data.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      int category(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      // The demo's own next pay, which the schedule takes the place of.
      await db.softDeleteMany([
        for (final r in data.registerFor(checking).scheduled)
          if (r.amount > 0) r.txnId,
      ]);
      await db.savePaySchedule(
        accountId: checking,
        amount: 250000000,
        payee: 'Altan Gadas LLC',
        rule: PayRule.twiceMonthly,
        day1: 10,
        day2: 25,
        today: DateTime(2026, 9, 16),
      );
      final salary = await db.incomeCategory();
      for (final (date, id, amount) in [
        (DateTime(2026, 8, 10), salary, 250000000),
        (DateTime(2026, 8, 12), category('Housing'), -180000000),
        (DateTime(2026, 8, 25), salary, 250000000),
        (DateTime(2026, 8, 27), category('Groceries'), -120000000),
      ]) {
        await db.postSimple(
          accountId: checking,
          date: date,
          today: DateTime(2026, 9, 16),
          payee: 'Earlier',
          counterAccountId: id,
          amount: amount,
        );
      }
      for (final (name, amount) in [
        ('Groceries', 160000000),
        ('Transport', 60000000),
        ('Dining out', 40000000),
      ]) {
        await db.setCategoryPlan(
          category(name),
          CategoryPlan(
            categoryId: category(name),
            kind: PlanKind.each,
            amount: amount,
            start: DateTime(2026, 9),
            spentEach: true,
            paidFrom: checking,
          ),
        );
      }
      // Rent every month, in place of the demo's one.
      await db.softDeleteMany([
        for (final r in data.registerFor(checking).scheduled)
          if (r.payee == 'Zaisan Residence') r.txnId,
      ]);
      await db.setCategoryPlan(
        category('Housing'),
        CategoryPlan(
          categoryId: category('Housing'),
          kind: PlanKind.byDate,
          amount: 180000000,
          start: DateTime(2026, 9),
          due: DateTime(2026, 9, 20),
          everyMonths: 1,
          paidFrom: checking,
        ),
      );
      await db.ensurePlanBills(
        DateTime(2026, 9, 16),
        only: category('Housing'),
      );
    });
    await settle(tester);
  }

  Finder inSum(String text) => find.descendant(
    of: find.byKey(const ValueKey('forecast-sum')),
    matching: find.textContaining(text, findRichText: true),
  );

  testWidgets('the bars, the least left, and a click shows another sum', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    await openForecast(tester);
    expect(find.byKey(const ValueKey('forecast-headline')), findsOneWidget);
    expect(find.text('Left in the bank before each payday'), findsOneWidget);
    expect(find.text('Expected'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_page.png'),
    );
    await tester.tap(find.byKey(const ValueKey('forecast-pick-0')));
    await tester.pumpAndSettle();
    expect(inSum('Working Balance today'), findsOneWidget);
    // → goes to the next bar, once the chart has the keyboard.
    Focus.of(tester.element(find.byKey(const ValueKey('forecast-bar-0'))))
        .requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(inSum('Left on 09.24'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a payment of millions: short, said beside Forecast on every '
      'page and under the account, and each opens it', (tester) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    final data = (await tester.runAsync(db.loadLedger))!;
    final checking = data.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    await tester.runAsync(
      () => db.postSimple(
        accountId: checking,
        date: DateTime(2026, 11, 5),
        today: DateTime(2026, 9, 16),
        payee: 'School tuition',
        counterAccountId: data.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -2850000000,
      ),
    );
    await settle(tester);
    final tag = find.byKey(const ValueKey('section-tag'));
    expect(tag, findsOneWidget);
    expect((tester.widget(tag) as Text).data, 'Runs out 11.05');
    final under = find.byKey(ValueKey('runs-out-$checking'));
    expect((tester.widget(under) as Text).data, 'Runs out on 11.05');
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_runs_out.png'),
    );
    await tester.tap(under);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Short on 11.09, if you spend everything you planned. '
        'Runs out on 11.05.',
      ),
      findsOneWidget,
    );
    expect(inSum('School tuition'), findsOneWidget);
    expect(inSum('−₮28,500,000'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_page_short.png'),
    );
    // Its line opens the scheduled payment in the Ledger.
    await tester.tap(inSum('School tuition'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reconcile')), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('another account, and no regular income yet', (tester) async {
    final db = await pumpLedger(tester);
    await openForecast(tester);
    // No pay set up: the page asks, and still counts the pay typed.
    expect(find.byKey(const ValueKey('add-pay')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-account')));
    await tester.pumpAndSettle();
    // Banks only: a card's and a wallet's forecast is beside its balance.
    expect(find.text('Golomt Visa'), findsNothing);
    expect(find.text('Cash wallet'), findsNothing);
    await tester.tap(find.text('Khan Savings'));
    await tester.pumpAndSettle();
    expect(find.text('Left in the bank before each payday'), findsNothing);
    expect(inSum('Working Balance today'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('in light colors, and in the smallest window', (tester) async {
    Mid.palette = Palette.light;
    final db = await pumpLedger(tester, size: const Size(1000, 640));
    await paid(tester, db);
    await openForecast(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_page_small.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('warn under an amount: the bar turns amber (#407)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    final checking = (await tester.runAsync(db.loadLedger))!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    await openForecast(tester);
    await tester.tap(find.byKey(const ValueKey('forecast-warn-under')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('forecast-warn-under-field')),
      '3500000',
    );
    await tester.tap(find.byKey(const ValueKey('forecast-warn-under-save')));
    await settle(tester);
    expect(
      (await tester.runAsync(db.loadLedger))!
          .prefs[ForecastFloor.keyOf(checking)],
      '350000000',
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_page_warn.png'),
    );
    // Undo takes it away, redo sets it again, and the box turns it off.
    await tapAndWait(tester, find.text('Undo'));
    expect(find.text('Warn under…'), findsOneWidget);
    await redo(tester);
    expect(find.text('Warn under ₮3,500,000'), findsOneWidget);
    // Under the account in the sidebar too.
    await openSection(tester, 'ledger');
    expect(find.textContaining('Under ₮3,500,000 '), findsOneWidget);
    await openForecast(tester);
    await tapAndWait(tester, find.text('Warn under ₮3,500,000'));
    await tapAndWait(tester, find.text('Turn off the warning'));
    expect(find.text('Warn under…'), findsOneWidget);
    await tidy(tester, db);
  });
}
