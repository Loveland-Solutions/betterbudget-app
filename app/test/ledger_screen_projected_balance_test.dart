import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/forecast.dart' show ForecastFloor;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/ui/balance_header.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

/// Projected Balance (#405): the bars beside a bank account's balances, and
/// a bar's sum in place of the transactions. The figures themselves are in `forecast_bars_test.dart`.
void main() {
  setUpLedgerTests();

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

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> tuition(WidgetTester tester, AppDatabase db, DateTime on) async {
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      await db.postSimple(
        accountId: data.accounts.values
            .firstWhere((a) => a.name == 'TDB Checking')
            .id,
        date: on,
        today: DateTime(2026, 9, 16),
        payee: 'School tuition',
        counterAccountId: data.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -2850000000,
      );
    });
    await settle(tester);
  }

  testWidgets('the balances take a third and the bars the rest; the dropdown '
      'looks further ahead, and a day can be picked', (tester) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    expect(find.text('Projected Balance*'), findsOneWidget);
    expect(find.text('*Based on budgeted spending'), findsOneWidget);
    expect(key('section-forecast'), findsNothing);
    final card = tester.getSize(find.byType(BalanceHeader)).width;
    expect(tester.getSize(key('sum-box')).width, closeTo(card / 3, 1));
    // Three months, a bar the day before each payday.
    expect(find.text('3 months'), findsOneWidget);
    expect(find.text('09.24'), findsOneWidget);
    expect(find.text('12.09'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance.png'),
    );
    await tester.tap(key('projected-ahead'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/projected_balance_menu.png'),
    );
    await tapAndWait(tester, key('projected-ahead-12'));
    expect(find.text('1 year'), findsOneWidget);
    expect(find.text('Sep'), findsNWidgets(2));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_year.png'),
    );
    await tester.tap(key('projected-ahead'));
    await tester.pumpAndSettle();
    await tester.tap(key('projected-ahead-custom'));
    await tester.pumpAndSettle();
    expect(key('projected-calendar'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key('projected-calendar'), findsNothing);
    await tester.tap(key('projected-ahead'));
    await tester.pumpAndSettle();
    await tester.tap(key('projected-ahead-custom'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: key('projected-calendar'), matching: find.text('28')),
    );
    await settle(tester);
    expect(find.text('Until 2026.09.28'), findsOneWidget);
    expect(key('forecast-pick-1'), findsOneWidget);
    expect(key('forecast-pick-2'), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a click on a bar shows its sum in place of the transactions, '
      'and another brings them back', (tester) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    final list = key('add-transaction');
    expect(list, findsOneWidget);
    await tester.tap(key('forecast-pick-0'));
    await tester.pumpAndSettle();
    expect(list, findsNothing);
    expect(inSum('Working Balance today'), findsOneWidget);
    await tester.tap(key('forecast-pick-1'));
    await tester.pumpAndSettle();
    expect(inSum('Left on 09.24'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_sum.png'),
    );
    await tester.tap(key('forecast-pick-1'));
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    // Esc and the button do too.
    await tester.tap(key('forecast-pick-1'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    await tester.tap(key('forecast-pick-1'));
    await tester.pumpAndSettle();
    await tester.tap(key('forecast-back'));
    await tester.pumpAndSettle();
    expect(list, findsOneWidget);
    // Not over a row half typed.
    await openEntry(tester);
    await tester.enterText(find.byType(EditableText).last, '5');
    await tester.pump();
    await tester.tap(key('forecast-pick-1'));
    await tester.pumpAndSettle();
    expect(key('forecast-sum'), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a payment of millions: said under the bars, under the account '
      'and beside Ledger from another page', (tester) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    await tuition(tester, db, DateTime(2026, 11, 5));
    expect(find.text('Runs out on 11.05'), findsNWidgets(2));
    expect(key('section-tag'), findsNothing);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_short.png'),
    );
    final checking = (await tester.runAsync(db.loadLedger))!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    await tester.tap(key('runs-out-$checking'));
    await tester.pumpAndSettle();
    expect(inSum('−₮28,500,000'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_short_sum.png'),
    );
    // Its line opens the scheduled payment in the list.
    await tester.tap(inSum('School tuition'));
    await tester.pumpAndSettle();
    expect(key('forecast-sum'), findsNothing);
    expect(key('add-transaction'), findsOneWidget);
    // Beside the count of rows with no category, too.
    await tester.runAsync(() async {
      final none = await db.createAccount(
        name: 'Not categorized',
        type: AccountType.expense,
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'Nomin',
        counterAccountId: none,
        amount: -100000,
      );
    });
    await settle(tester);
    await openSection(tester, 'budget');
    expect((tester.widget(key('section-tag')) as Text).data, 'Runs out 11.05');
    expect(key('waiting-count'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_runs_out_tag.png'),
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a shortfall past the bars shown is still said', (tester) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    await tuition(tester, db, DateTime(2027, 2, 3));
    expect(find.textContaining('Runs out on'), findsNWidgets(2));
    await tapAndWait(tester, key('projected-says'));
    expect(key('forecast-sum'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a nearer day under the amount is said before the day it runs '
      'out, and each opens its own sum (#874)', (tester) async {
    final db = await pumpLedger(tester, size: const Size(1360, 760));
    await paid(tester, db);
    await tuition(tester, db, DateTime(2027, 2, 3));
    final checking = (await tester.runAsync(db.loadLedger))!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    await tester.runAsync(
      () => db.setPreference(ForecastFloor.keyOf(checking), '350000000'),
    );
    await settle(tester);
    // Under the bars and in the sidebar, whole in the smallest window.
    expect(find.textContaining('Under ₮3,500,000 '), findsNWidgets(2));
    expect(find.textContaining('Runs out on'), findsNWidgets(2));
    for (final name in ['projected-under', 'projected-says']) {
      final line = tester.renderObject<RenderParagraph>(
        find.descendant(of: key(name), matching: find.byType(RichText)),
      );
      expect(line.didExceedMaxLines, isFalse);
    }
    expect(
      tester.getTopLeft(key('runs-under-$checking')).dy,
      lessThan(tester.getTopLeft(key('runs-out-$checking')).dy),
    );
    // The tuition is in the sum of the day it runs out, not the nearer one.
    await tapAndWait(tester, key('runs-under-$checking'));
    expect(key('forecast-sum'), findsOneWidget);
    expect(inSum('School tuition'), findsNothing);
    await tapAndWait(tester, key('runs-out-$checking'));
    expect(inSum('School tuition'), findsOneWidget);
    await tapAndWait(tester, key('projected-under'));
    expect(inSum('School tuition'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('another account, and no regular income yet', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.byKey(const ValueKey('add-pay')), findsNothing);
    await tester.tap(find.text('Khan Savings').first);
    await tester.pumpAndSettle();
    expect(find.text('Projected Balance*'), findsOneWidget);
    expect(find.text('Add your regular income'), findsOneWidget);
    // A card and a wallet keep their own forecast.
    await tester.ensureVisible(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    expect(find.text('Projected Balance*'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('in light colors, and in the smallest window', (tester) async {
    Mid.palette = Palette.light;
    final db = await pumpLedger(tester, size: const Size(1360, 760));
    await paid(tester, db);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_small.png'),
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('warn under an amount: the bar turns amber (#407)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await paid(tester, db);
    final checking = (await tester.runAsync(db.loadLedger))!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    await tester.tap(key('forecast-pick-0'));
    await tester.pumpAndSettle();
    await tester.tap(key('forecast-warn-under'));
    await tester.pumpAndSettle();
    await tester.enterText(key('forecast-warn-under-field'), '3500000');
    await tester.tap(key('forecast-warn-under-save'));
    await settle(tester);
    expect(
      (await tester.runAsync(db.loadLedger))!
          .prefs[ForecastFloor.keyOf(checking)],
      '350000000',
    );
    // Under the account in the sidebar, and under the bars.
    expect(find.textContaining('Under ₮3,500,000 '), findsNWidgets(2));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/projected_balance_warn.png'),
    );
    // Undo takes it away, redo sets it again, and the box turns it off.
    await tapAndWait(tester, find.text('Undo'));
    expect(find.text('Warn under…'), findsOneWidget);
    await redo(tester);
    await tapAndWait(tester, find.text('Warn under ₮3,500,000'));
    await tapAndWait(tester, find.text('Turn off the warning'));
    expect(find.text('Warn under…'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');
}
