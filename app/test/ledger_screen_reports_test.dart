import 'package:betterbudget/domain/spending.dart';
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  group('the Spending page (#704)', () {
    Future<void> openSpending(WidgetTester tester) async {
      // Under the accounts, scrolled to as the demo's list is long.
      await tester.ensureVisible(
        find.byKey(const ValueKey('section-spending')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-spending')));
      await tester.pumpAndSettle();
    }

    String spanShown(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const ValueKey('spending-span'))).data!;

    testWidgets('every category that spent, most first, as Budget counts '
        'it; a click shows one alone, and Esc goes back', (tester) async {
      final db = await pumpLedger(tester);
      await openSpending(tester);
      expect(spanShown(tester), 'September 2026');
      expect(find.text('Spent in September 2026'), findsOneWidget);
      final data = (await tester.runAsync(db.loadLedger))!;
      final lines = spendingOf(
        data,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: DateTime(2026, 9, 16),
      ).first.lines;
      expect(lines.length, greaterThan(2));
      double top(int id) =>
          tester.getTopLeft(find.byKey(ValueKey('spending-line-$id'))).dy;
      for (var i = 1; i < lines.length; i++) {
        expect(top(lines[i - 1].id), lessThan(top(lines[i].id)));
      }
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/spending.png'),
      );

      final first = lines.first;
      await tester.tap(find.byKey(ValueKey('spending-line-${first.id}')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('spending-title'))).data,
        first.name,
      );
      expect(find.text('Spent on ${first.name} in September 2026'), findsOne);
      // September in weeks from the 1st.
      expect(find.text('1–7'), findsOneWidget);
      expect(find.text('29–30'), findsOneWidget);
      expect(find.byKey(const ValueKey('spending-rows')), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/spending_category.png'),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('spending-all')), findsNothing);
      expect(find.text('Spent in September 2026'), findsOneWidget);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('Pie: the five biggest a slice each, the rest together '
        'and opened from their line; a category is a pie of its payees; '
        'the view is kept (#704)', (tester) async {
      final db = await pumpLedger(tester);
      await openSpending(tester);
      await tester.tap(find.byKey(const ValueKey('spending-view-pie')));
      await settle(tester);
      expect(find.byKey(const ValueKey('spending-pie-MNT')), findsOneWidget);
      final data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs[SyncKeys.reportsView], 'pie');
      final lines = spendingOf(
        data,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: DateTime(2026, 9, 16),
      ).first.lines;
      expect(lines.length, greaterThan(6));
      // The sixth on is in Everything else until its line is clicked.
      expect(
        find.byKey(ValueKey('spending-line-${lines[5].id}')),
        findsNothing,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/spending_pie.png'),
      );
      await tester.tap(find.byKey(const ValueKey('spending-rest-MNT')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('spending-line-${lines[5].id}')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(ValueKey('spending-line-${lines[0].id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('spending-payee-pie')), findsOneWidget);
      expect(find.text('Where it went'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/spending_category_pie.png'),
      );

      // Away and back: still Pie.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await openSpending(tester);
      expect(find.byKey(const ValueKey('spending-pie-MNT')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('spending-view-bars')));
      await settle(tester);
      expect(find.byKey(const ValueKey('spending-pie-MNT')), findsNothing);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('Over time: the span\'s weeks or months as columns over '
        'the list, with the average (#704)', (tester) async {
      final db = await pumpLedger(tester);
      await openSpending(tester);
      await tester.tap(find.byKey(const ValueKey('spending-view-time')));
      await settle(tester);
      expect(find.byKey(const ValueKey('spending-time-MNT')), findsOneWidget);
      // September in weeks, to today (the 16th).
      expect(find.byKey(const ValueKey('time-column-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('time-column-3')), findsNothing);
      expect(find.textContaining('a week on average'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('spending-kind-quarter')));
      await tester.pumpAndSettle();
      expect(find.text('Jul'), findsOneWidget);
      expect(find.textContaining('a month on average'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/spending_time.png'),
      );
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('the span moves by its own length and not past today; Show '
        'the rows opens them in All accounts', (tester) async {
      final db = await pumpLedger(tester);
      await openSpending(tester);
      // Nothing after today is spent yet.
      await tester.tap(find.byKey(const ValueKey('spending-later')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'September 2026');
      await tester.tap(find.byKey(const ValueKey('spending-earlier')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'August 2026');
      await tester.tap(find.byKey(const ValueKey('spending-kind-quarter')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'June – August 2026');
      await tester.tap(find.byKey(const ValueKey('spending-kind-year')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), '2026');
      await tester.tap(find.byKey(const ValueKey('spending-kind-month')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'August 2026');

      await tester.tap(find.byKey(const ValueKey('spending-later')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'September 2026');

      // Custom… starts from the span shown, and takes days typed.
      await tester.tap(find.byKey(const ValueKey('spending-kind-custom')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('spending-span')), findsNothing);
      expect(find.text('Spent in 2026.09.01 – 2026.09.30'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('spending-from')),
          matching: find.byType(TextField),
        ),
        '2026.09.10',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('2026.09.10 – 2026.09.30'), findsOneWidget);
      expect(find.textContaining('2026.09.01'), findsNothing);

      // Back to a month: the one Custom… ended in.
      await tester.tap(find.byKey(const ValueKey('spending-kind-month')));
      await tester.pumpAndSettle();
      expect(spanShown(tester), 'September 2026');
      final data = (await tester.runAsync(db.loadLedger))!;
      final first = spendingOf(
        data,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: DateTime(2026, 9, 16),
      ).first.lines.first;
      await tester.tap(find.byKey(ValueKey('spending-line-${first.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('spending-rows')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('period-chip')),
          matching: find.text('September 2026'),
        ),
        findsOneWidget,
      );
      // And back: the page is as it was left.
      await openSpending(tester);
      expect(find.byKey(const ValueKey('spending-all')), findsOneWidget);
      await tidy(tester, db);
    });
  });
}
