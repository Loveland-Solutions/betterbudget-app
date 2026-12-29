import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/ui/balance_header.dart';
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/register.dart' show RegisterPanel, SmoothHeight;
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  // Budget also lists Cash wallet in the Left to assign breakdown.
  Finder sidebarWallet() => find.descendant(
    of: find.byKey(const ValueKey('sidebar-accounts')),
    matching: find.text('Cash wallet'),
  );

  testWidgets('the search box shows its hint whole, beside Ctrl F too (#883)', (
    tester,
  ) async {
    final db = await pumpLedger(tester, size: const Size(1360, 760));
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('Payee, memo, amount'))
          .didExceedMaxLines,
      isFalse,
    );
    await tidy(tester, db);
  });

  testWidgets('ledger renders balances and register', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);
    // The forecast is on its own page (#405).
    expect(find.byKey(const ValueKey('forecast-events')), findsNothing);
    // Header sum: cleared + uncleared = working; reconciled shows only when.
    expect(find.text('−'), findsOneWidget); // the sum's sign, by itself
    expect(find.text('₮116,400.00'), findsOneWidget);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    expect(find.text('Номин супермаркет'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger.png'),
    );
    await tidy(tester, db);
  }, tags: 'picture');

  // The Mac window stops at 1360 wide (MainFlutterWindow.swift): there the
  // account page shows everything. A smaller screen squeezes it instead of
  // running out of room (an overflow fails the test).
  for (final (name, size) in [
    ('the smallest window', const Size(1360, 760)),
    ('a screen smaller than that', const Size(1100, 700)),
  ]) {
    testWidgets('an account page fits $name', (tester) async {
      final db = await pumpLedger(tester, size: size);
      expect(find.text('Last reconciled on 09.10'), findsOneWidget);
      // The count is the Uncleared (2) button's alone now.
      expect(find.text('2 not cleared yet'), findsNothing);
      await expectLater(
        find.byType(FitWindow),
        matchesGoldenFile(
          size.width >= FitWindow.smallest.width
              ? 'goldens/ledger_smallest_window.png'
              : 'goldens/ledger_small_screen.png',
        ),
      );
      await openEntry(tester);
      await tester.tap(find.byKey(const ValueKey('reconcile')));
      await tester.pumpAndSettle();
      // In the smallest window the sidebar's sections are a scroll away.
      await reveal(tester, find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Savings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Savings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    }, tags: 'picture');
  }

  testWidgets('sidebar sections: the one you are in expands', (tester) async {
    final db = await pumpLedger(tester);
    expect(sidebarWallet(), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    expect(find.text('Spending'), findsOneWidget); // the categories
    expect(sidebarWallet(), findsNothing); // Ledger collapsed
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/section_budget.png'),
    );

    await tester.tap(find.text('Ledger'));
    await tester.pumpAndSettle();
    expect(sidebarWallet(), findsOneWidget);
    expect(find.text('Spending'), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('in the smallest window every page is in sight under the '
      'accounts, which scroll by themselves', (tester) async {
    final db = await pumpLedger(tester, size: const Size(1360, 760));
    for (final page in ['budget', 'savings', 'payees', 'spending']) {
      expect(
        find.byKey(ValueKey('section-$page')).hitTestable(),
        findsOneWidget,
      );
    }
    final before = tester.getTopLeft(
      find.byKey(const ValueKey('section-savings')),
    );
    // The last account is a scroll away, and the pages stay put.
    expect(find.text('Golomt Visa').hitTestable(), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey('sidebar-accounts')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(find.text('Golomt Visa').hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('section-savings'))),
      before,
    );
    // On another page the accounts fold up and leave no gap.
    await tester.tap(find.byKey(const ValueKey('section-savings')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('section-savings'))).dy,
      lessThan(before.dy),
    );
    await tidy(tester, db);
  });

  testWidgets('the ledger section spills open and closes quicker', (
    tester,
  ) async {
    // Tall enough for every account, so the pages move with them.
    final db = await pumpLedger(tester, size: const Size(1440, 1100));
    double savingsTop() => tester.getTopLeft(find.text('Savings')).dy;
    final open = savingsTop();

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(savingsTop(), inExclusiveRange(0, open)); // still closing
    await tester.pump(const Duration(milliseconds: 120));
    expect(sidebarWallet(), findsNothing); // closed within 200 ms
    final closed = savingsTop();

    await tester.tap(find.text('Ledger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(savingsTop(), inExclusiveRange(closed, open)); // making room
    Opacity fade(String account) => tester.widget<Opacity>(
      find
          .ancestor(of: find.text(account), matching: find.byType(Opacity))
          .first,
    );
    // Accounts higher up are further along than the ones below.
    expect(
      fade('TDB Checking').opacity,
      greaterThan(fade('Golomt Visa').opacity),
    );
    await tester.pumpAndSettle();
    expect(savingsTop(), open);
    await tidy(tester, db);
  });

  testWidgets('reduced motion opens a row into the editor instantly', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.pump();
    final row = find.ancestor(
      of: find.text('Save'),
      matching: find.byType(SmoothHeight),
    );
    final now = tester.getSize(row).height;
    await tester.pumpAndSettle();
    expect(tester.getSize(row).height, now);
    await tidy(tester, db);
  });

  testWidgets('reduced motion opens sections instantly', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final db = await pumpLedger(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pump();
    expect(sidebarWallet(), findsNothing);
    await tester.tap(find.text('Ledger'));
    await tester.pump();
    expect(sidebarWallet(), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Cash wallet'),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    await tidy(tester, db);
  });

  testWidgets('the new-transaction row opens from Add and closes when empty', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final payee = find.widgetWithText(TextField, 'New transaction — payee');
    expect(payee, findsNothing);

    await openEntry(tester);
    expect(tester.widget<TextField>(payee).focusNode!.hasFocus, isTrue);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/entry_open.png'),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(payee, findsNothing);

    // Clicking away closes an empty row, but not one with something typed.
    await openEntry(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    expect(payee, findsNothing);
    await openEntry(tester);
    await tester.enterText(payee, 'Sak');
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Sak'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('the date field opens a calendar; typing still works', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    final date = find.widgetWithText(TextField, '2026.09.16');
    final payee = find.widgetWithText(TextField, 'New transaction — payee');
    expect(find.text('September 2026'), findsNothing);

    await tester.tap(date);
    await tester.pumpAndSettle();
    expect(find.text('September 2026'), findsOneWidget);

    // Future days explain that they schedule the transaction.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('24')));
    await tester.pumpAndSettle();
    expect(find.text('After today · it will be scheduled'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp), // the calendar lives in the app's overlay
      matchesGoldenFile('goldens/date_picker.png'),
    );
    await mouse.removePointer();

    // Clicking a day fills the date and moves on to the payee.
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(find.text('September 2026'), findsNothing);
    expect(find.widgetWithText(TextField, '2026.09.12'), findsOneWidget);
    expect(tester.widget<TextField>(payee).focusNode!.hasFocus, isTrue);

    // Typing a date jumps the calendar to its month.
    await tester.tap(find.widgetWithText(TextField, '2026.09.12'));
    await tester.enterText(
      find.widgetWithText(TextField, '2026.09.12'),
      '2026.10.03',
    );
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);

    // Esc closes the calendar first, and leaves the typed date alone.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsNothing);
    expect(find.widgetWithText(TextField, '2026.10.03'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets(
    'Confirm opens the payment to check its amount; early posts today',
    (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump();
      // Dated today (it happened now), the amount selected, ready to change.
      final focused = tester.widget<EditableText>(
        find.byWidgetPredicate(
          (w) => w is EditableText && w.focusNode.hasFocus,
        ),
      );
      expect(focused.controller.text, '1,800,000');
      expect(focused.controller.selection.extentOffset, 9);
      expect(find.widgetWithText(TextField, '2026.09.16'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget); // the row's button
      await tester.pump(
        const Duration(milliseconds: 200),
      ); // row finishes growing
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/confirm_open.png'),
      );
      tester.testTextInput.enterText('1850000');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(
        find.text(
          'Zaisan Residence confirmed early · ₮1,850,000, planned ₮1,800,000 · entered today, 09.16',
        ),
        findsOneWidget,
      );
      final box = tester.widget<Container>(
        find
            .ancestor(
              of: find.textContaining('confirmed early'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((box.decoration as BoxDecoration).color, Mid.toast);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/confirm_early.png'),
      );
      // Confirm can be undone like everything else: back to scheduled, and
      // back to its planned amount.
      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Undone · Zaisan Residence confirmed'), findsOneWidget);
      expect(find.textContaining('next of 4 scheduled'), findsOneWidget);
      await tidy(tester, db);
    },
    tags: 'picture',
  );

  testWidgets('a toast can only undo while its action is the newest', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text(
        'Zaisan Residence confirmed early · ₮1,800,000 · entered today, 09.16',
      ),
      findsOneWidget,
    );

    // A quiet change after it: the confirm toast is still up.
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is Text && w.data == 'Sakura Coffee' && w.style?.fontSize == 14.5,
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Mark cleared'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Undo the newer changes first · Ctrl+Z'), findsOneWidget);
    // Neither change was touched.
    expect(find.text('Mark cleared'), findsOneWidget);
    expect(find.textContaining('next of 4 scheduled'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('cash is offered neither Reconcile nor Import', (tester) async {
    final db = await pumpLedger(tester);
    // The ledger opens on a bank account, which has both.
    expect(find.byKey(const ValueKey('reconcile')), findsOneWidget);
    expect(find.byKey(const ValueKey('import')), findsOneWidget);
    expect(find.textContaining('reconciled'), findsWidgets);

    await tester.tap(find.text('Cash wallet'));
    await tester.pumpAndSettle();
    // A wallet has no statement to be checked against and no bank file, so
    // neither the buttons nor the reconciled line means anything (ADR 0004).
    expect(find.byKey(const ValueKey('reconcile')), findsNothing);
    expect(find.byKey(const ValueKey('import')), findsNothing);
    expect(find.textContaining('reconciled'), findsNothing);
    // It is still money, and still in the sidebar under its own heading.
    expect(find.text('Cash'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets('the forecast offers no clicks while reconciling', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // A card is reconciled and has its forecast beside it.
    await tester.ensureVisible(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();
    final payment = find.byKey(const ValueKey('forecast-event-2026.09.25'));
    final card = find.byKey(const ValueKey('forecast-bill-card'));
    // The chart still reads: the bill still shows under the pointer.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(payment));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Card payment')),
      findsOneWidget,
    );
    // A click there goes nowhere, and nothing is reported: the register
    // hides scheduled rows while reconciling, so there was nothing to
    // offer in the first place (#395).
    await tester.tapAt(tester.getCenter(payment));
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await mouse.removePointer();
    expect(find.text('Edit'), findsNothing);
    expect(find.textContaining('Finish'), findsNothing);
    // The bill list still unfolds, and its lines lead nowhere either.
    await tester.tap(find.byKey(const ValueKey('forecast-bills')));
    await tester.pumpAndSettle();
    expect(find.text('Owed after'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-bill-line')).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Owed after'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('the forecast chart snaps to the nearest event', (tester) async {
    final db = await pumpLedger(tester);
    await asWallet(tester, db);
    final card = find.byKey(const ValueKey('forecast-bill-card'));
    final rent = tester
        .getCenter(find.byKey(const ValueKey('forecast-event-2026.09.20')))
        .dx;
    final visa = tester
        .getCenter(find.byKey(const ValueKey('forecast-event-2026.09.25')))
        .dx;
    final y = tester
        .getCenter(find.byKey(const ValueKey('forecast-event-2026.09.20')))
        .dy;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);

    // Well off the rent's own pixel and still the rent: the nearest event
    // owns the space around it, so two a day apart are both reachable
    // instead of only the one laid out last (#393).
    await mouse.moveTo(Offset(rent + 16, y));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Zaisan Residence')),
      findsOneWidget,
    );
    // Between the two, out of reach of both, the pointer is reading a day:
    // no bill's card, only that day's balance drawn on the chart.
    await mouse.moveTo(Offset((rent + visa) / 2, y));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    // Near the next one, and it answers.
    await mouse.moveTo(Offset(visa - 16, y));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Zaisan Residence')),
      findsNothing,
    );
    expect(
      find.descendant(of: card, matching: find.text('Card payment')),
      findsOneWidget,
    );
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await mouse.removePointer();
    expect(card, findsNothing);
    await tidy(tester, db);
  });

  testWidgets('the forecast chart is one focus stop, stepped with arrows', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await asWallet(tester, db);
    final card = find.byKey(const ValueKey('forecast-bill-card'));
    // Tab onto it lands on the first event, so the keyboard alone shows
    // where focus is (#394).
    expect(find.byKey(const ValueKey('forecast-events')), findsOneWidget);
    focusNamed(tester, 'forecast-chart').requestFocus();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Zaisan Residence')),
      findsOneWidget,
    );
    // → and ← walk the events; one stop for the chart, not one per event,
    // whose count changes with the range.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Card payment')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Zaisan Residence')),
      findsOneWidget,
    );
    // Esc puts the card away without leaving the chart.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    // Enter opens the one it is on.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('the bills line is reached by Tab and hands focus back', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await asWallet(tester, db);
    expect(find.byKey(const ValueKey('forecast-bills')), findsOneWidget);
    // Opened from the keyboard, Esc comes back to the line, not to the
    // register (#394).
    final line = focusNamed(tester, 'forecast-bills-line');
    line.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Balance after'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Balance after'), findsNothing);
    expect(line.hasFocus, isTrue);
    // Enter opens it again from there.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Balance after'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('forecast events show their bill and open it', (tester) async {
    final db = await pumpLedger(tester);
    await asWallet(tester, db);
    final dot = find.byKey(const ValueKey('forecast-event-2026.09.20'));
    expect(find.text('Balance after'), findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(dot));
    await tester.pumpAndSettle();
    expect(find.text('Balance after'), findsOneWidget);
    expect(find.text('Rent'), findsWidgets); // the rent's memo, in the card
    await expectLater(
      find.byType(MaterialApp), // the card lives in the app's overlay
      matchesGoldenFile('goldens/forecast_card.png'),
    );

    // Clicking goes to the transaction: Scheduled tab, row selected. The
    // marker takes no pointer — the one owner over the plot does the
    // hitting, and snaps to the nearest event (#393).
    await mouse.moveTo(tester.getCenter(dot));
    await tester.tapAt(tester.getCenter(dot));
    await tester.pumpAndSettle();
    await mouse.removePointer();
    expect(find.text('Balance after'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Nothing scheduled'), findsNothing);
    expect(find.text('Sakura Coffee'), findsNothing); // posted rows hidden
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('the bill count lists every bill before payday', (tester) async {
    final db = await pumpLedger(tester);
    await asWallet(tester, db);
    final link = find.byKey(const ValueKey('forecast-bills'));
    expect(find.text('Money out −₮2,790,200'), findsOneWidget);
    await tester.tap(link);
    await tester.pumpAndSettle();
    // Each bill with the balance after it, then the income that ends it.
    expect(find.text('Zaisan Residence'), findsNWidgets(2));
    expect(find.text('+₮2,500,000'), findsOneWidget);
    // Money out with its minus, as in the register.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('forecast-bill-line')),
        matching: find.textContaining(RegExp('^−₮')),
      ),
      findsNWidgets(3),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/forecast_bills.png'),
    );

    // Esc closes it; clicking a bill opens that transaction.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('+₮2,500,000'), findsNothing);
    await tester.tap(link);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('forecast-bill-line')).first);
    await tester.pumpAndSettle();
    expect(find.text('+₮2,500,000'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a category typed without its emoji is the one with it (#486)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      final id = data.categories.firstWhere((c) => c.name == 'Groceries').id;
      await db.renameAccount(id, '🛒 Groceries');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'groceries',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '5000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('No account'), findsNothing);
    final data = (await tester.runAsync(db.loadLedger))!;
    // Filed under it, not a second Groceries.
    expect(
      data.categories.where((c) => sameName(c.name, 'Groceries')),
      hasLength(1),
    );
    expect(find.text('🛒 Groceries'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets('uncleared money coming in shows with a plus', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    // An uncleared ₮500,000 deposit outweighs the ₮116,400 uncleared spending.
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Refund',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Salary',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '+500000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // Its sign stands by itself in the header's sum.
    expect(find.text('+'), findsOneWidget);
    expect(find.text('₮383,600.00'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('sum-total')))
          .textSpan!
          .toPlainText(),
      '₮4,682,450.00',
    );
    await tidy(tester, db);
  });

  testWidgets('the header is the key to the row symbols', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('Uncleared'), findsWidgets);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Uncleared Transactions')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_key_hover.png'),
    );
    await mouse.removePointer();
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a balance too wide for the sum shrinks all three amounts', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    double size(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).style!.fontSize!;
    final full = size('sum-account');
    expect(full, greaterThan(16));
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Refund',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Salary',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '₮0.00'),
      '+98765432109',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // Nothing overflows (that alone fails a test), the two parts are one
    // size, and the answer a little larger.
    expect(size('sum-account'), lessThan(full));
    expect(size('sum-uncleared'), size('sum-account'));
    final total =
        tester.widget<Text>(find.byKey(const ValueKey('sum-total'))).textSpan!
            as TextSpan;
    expect(
      (total.children!.first as TextSpan).style!.fontSize,
      closeTo(size('sum-account') * 7 / 6, 0.01),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('sum-total'))).right,
      closeTo(
        tester.getRect(find.byKey(const ValueKey('sum-account'))).right,
        0.01,
      ),
    );
    await tidy(tester, db);
  });

  testWidgets('the balance sum lines up at its end', (tester) async {
    final db = await pumpLedger(tester);
    Rect at(String key) => tester.getRect(find.byKey(ValueKey(key)));
    // Every amount ends at the same place.
    expect(at('sum-total').right, closeTo(at('sum-account').right, 0.01));
    expect(at('sum-uncleared').right, closeTo(at('sum-account').right, 0.01));
    expect(at('sum-line').right, closeTo(at('sum-account').right, 0.01));
    expect(at('sum-account').top, lessThan(at('sum-uncleared').top));
    expect(at('sum-uncleared').top, lessThan(at('sum-line').top));
    expect(at('sum-line').top, lessThan(at('sum-total').top));
    await tidy(tester, db);
  });

  testWidgets('in a currency that leaves out ,00 the sum shows cents on all '
      'three amounts once one has some', (tester) async {
    final db = await pumpLedger(tester);
    String said(String key) {
      final text = tester.widget<Text>(find.byKey(ValueKey(key)));
      return text.data ?? text.textSpan!.toPlainText();
    }

    Future<void> run(String sql) async {
      await tester.runAsync(() async {
        await db.customUpdate(sql, updates: {db.accounts, db.entries});
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    await run("UPDATE accounts SET currency = 'IDR'");
    await run("UPDATE entries SET currency = 'IDR'");
    const keys = ['sum-account', 'sum-uncleared', 'sum-total'];
    for (final key in keys) {
      expect(said(key), isNot(contains(',')));
    }
    // Fifty cents on one uncleared row.
    await run(
      'UPDATE entries SET amount_minor = amount_minor - 50 WHERE id = (SELECT e.id FROM '
      'entries e JOIN accounts a ON a.id = e.account_id WHERE '
      "a.name = 'TDB Checking' AND e.cleared = ${Cleared.uncleared.index} LIMIT 1)",
    );
    expect(said('sum-account'), endsWith(',00'));
    expect(said('sum-uncleared'), endsWith(',50'));
    expect(said('sum-total'), endsWith(',50'));
    await tidy(tester, db);
  });

  testWidgets('Account Balance shows every row in its amount, reconciled ones '
      'too, under a tab of that name', (tester) async {
    final db = await pumpLedger(tester);
    int marks(Cleared c) => tester
        .widgetList<StatusGlyph>(
          find.descendant(
            of: find.byType(RegisterPanel),
            matching: find.byType(StatusGlyph),
          ),
        )
        .where((g) => g.status == c)
        .length;
    double lit(Cleared c) => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.descendant(
                  of: find.byType(RegisterPanel),
                  matching: find.byWidgetPredicate(
                    (w) => w is StatusGlyph && w.status == c,
                  ),
                ),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;
    expect(marks(Cleared.uncleared), greaterThan(0));

    // Pointing at it lights both kinds and dims the uncleared.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Account Balance')));
    await tester.pumpAndSettle();
    expect(lit(Cleared.uncleared), lessThan(1));
    expect(lit(Cleared.cleared), 1);
    expect(lit(Cleared.reconciled), 1);
    await mouse.moveTo(Offset.zero);
    await mouse.removePointer();

    final tab = tester.getRect(find.text('Uncleared'));
    await tester.tap(find.text('Account Balance'));
    await tester.pumpAndSettle();
    expect(find.text('In Account Balance'), findsOneWidget);
    // On its own line: the other tabs neither shrink nor move.
    // ("All" is no longer bold, so by a hair.)
    final after = tester.getRect(find.text('Uncleared'));
    expect(after.left, closeTo(tab.left, 1));
    expect(after.width, closeTo(tab.width, 1));
    expect(find.text('Cleared'), findsNothing);
    expect(marks(Cleared.uncleared), 0);
    expect(marks(Cleared.cleared), greaterThan(1));
    expect(marks(Cleared.reconciled), greaterThan(0));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_in_account_balance.png'),
    );

    // A click on the tab goes back to every row.
    await tester.tap(find.text('In Account Balance'));
    await tester.pumpAndSettle();
    expect(marks(Cleared.uncleared), greaterThan(0));

    // The date's line still shows the reconciled ones alone.
    await tester.tap(find.text('Last reconciled on 09.10'));
    await tester.pumpAndSettle();
    expect(find.text('In Account Balance'), findsNothing);
    expect(marks(Cleared.cleared), 0);
    expect(marks(Cleared.reconciled), greaterThan(0));
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('the line chosen and the line pointed at look different; cash '
      'has one number', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Uncleared Transactions'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Account Balance')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(BalanceHeader),
      matchesGoldenFile('goldens/header_chosen.png'),
    );
    await mouse.moveTo(Offset.zero);
    await tester.tap(find.text('Cash wallet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sum-box')), findsNothing);
    await expectLater(
      find.byType(BalanceHeader),
      matchesGoldenFile('goldens/header_cash.png'),
    );
    await mouse.removePointer();
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('rows in Not categorized get a tab while there are any', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    const tab = ValueKey('tab-uncategorized');
    expect(find.byKey(tab), findsNothing);

    late int checking, txn;
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      checking = ledger.balanceSheetAccounts.first.id;
      final waiting = await db.createCategory('Not categorized');
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        payee: 'POS 4417',
        counterAccountId: waiting,
        amount: -1250000,
      );
      // One from before this budget period (September): not the tab's.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 8, 20),
        today: DateTime(2026, 9, 16),
        payee: 'POS 0820',
        counterAccountId: waiting,
        amount: -30000,
      );
      txn = (await db.loadLedger()).txns
          .firstWhere((t) => t.payee == 'POS 4417')
          .id;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(tab), matching: find.text('(1)')),
      findsOneWidget,
    );

    // All four filters at once, each in its own color (owner, 2026-11-07):
    // All in the page's ink, Uncleared blue, Scheduled gold, Not categorized
    // coral. The widest the row ever gets.
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_tabs_four.png'),
    );

    // The tab shows just those rows.
    await tester.tap(find.byKey(tab));
    await tester.pumpAndSettle();
    expect(find.text('POS 4417'), findsOneWidget);
    expect(find.text('POS 0820'), findsNothing);
    expect(find.text('Sakura Coffee'), findsNothing);

    // The last one categorized: the tab goes and every row is back.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      await db.setCategory(
        transactionId: txn,
        accountId: checking,
        categoryId: ledger.categories
            .firstWhere((c) => c.name == 'Dining out')
            .id,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(tab), findsNothing);
    expect(find.text('POS 4417'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsWidgets);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('clicking a row shows its actions under it', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    // Uncleared, so only Mark cleared applies.
    expect(find.text('Mark cleared'), findsOneWidget);
    expect(find.text('Mark uncleared'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Delete')).dy,
      greaterThan(tester.getBottomLeft(find.text('Unitel')).dy),
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/row_actions.png'),
    );

    // Another row moves the actions there; one row at a time.
    await tester.tap(find.text('Sakura Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Mark uncleared'), findsOneWidget);

    // Clicking it again, or Esc, closes them. Past a double-click, which
    // would open the editor, and its own Delete (#776).
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.tap(find.text('Sakura Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('no key deletes a row; Delete on its bar or its right-click '
      'menu does, and a reconciled row offers neither (#750)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    // Backspace and Delete with the row chosen: nothing goes.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(tester);
    expect(find.text('Unitel deleted'), findsNothing);
    expect(find.text('Unitel'), findsOneWidget);
    expect(find.text('Mark cleared'), findsOneWidget); // still chosen

    // The bar's Delete deletes it.
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Unitel deleted'), findsOneWidget);
    expect(find.text('Unitel'), findsNothing);

    // Right-click another row: its menu's Delete deletes it.
    await tester.tap(
      find.text('Sakura Coffee'),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('row-menu-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-menu-cleared')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('row-menu-delete')));
    await settle(tester);
    expect(find.text('Sakura Coffee deleted'), findsOneWidget);
    // Its menu has closed and the row has gone out.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Sakura Coffee'), findsNothing);

    // A reconciled row: no Delete on its bar or in its menu.
    final salary = find.text('Altan Gadas LLC', skipOffstage: false);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(find.textContaining('can still change'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    await tester.tap(salary, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('row-menu-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('row-menu-delete')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(salary, findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('delete and C type into fields, not into row shortcuts', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final payee = find.widgetWithText(TextField, 'New transaction — payee');
    // A selected row is exactly when the shortcuts would steal the keys.
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    expect(find.text('Mark cleared'), findsOneWidget);
    await openEntry(tester);

    await tester.enterText(payee, 'Sakura');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await settle(tester);

    expect(tester.widget<TextField>(payee).controller!.text, 'Sakur');
    expect(find.text('Unitel'), findsOneWidget); // not deleted
    expect(find.text('Mark cleared'), findsOneWidget); // still selected
    expect(find.textContaining('marked'), findsNothing); // C didn't clear it

    // Clicking a row leaves the field; then the keys act on the selection.
    // The payee suggestions also list "Sakura Coffee"; tap the register row,
    // brought into sight under the open entry row.
    final sakura = find.byWidgetPredicate(
      (w) =>
          w is Text && w.data == 'Sakura Coffee' && w.style?.fontSize == 14.5,
    );
    await tester.scrollUntilVisible(
      sakura,
      100,
      scrollable: find
          .ancestor(of: find.text('Unitel'), matching: find.byType(Scrollable))
          .first,
    );
    await tester.tap(sakura);
    await tester.pumpAndSettle();
    expect(find.text('Mark uncleared'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // Clearing is quiet: the symbol changing is the confirmation.
    expect(find.text('Mark cleared'), findsOneWidget);
    expect(find.textContaining('marked'), findsNothing);
    expect(tester.widget<TextField>(payee).controller!.text, 'Sakur');

    // Ctrl+Z (⌘Z on a Mac) undoes it.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Undone · Sakura Coffee marked uncleared'),
      findsOneWidget,
    );
    expect(find.text('Mark uncleared'), findsOneWidget);

    // In a text field it undoes typing, not the ledger.
    await tester.tap(payee);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Nothing to undo'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a row typed before the opening balance offers to come out of '
      'it, with undo', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Khan Savings').first);
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, '2026.09.16'),
      '08.30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'ATM',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Household',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '50000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'it’s dated on or before the opening balance (₮12,100,000 on 09.01), '
        'which already counts it',
      ),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Take it out of the opening balance'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Opening balance now ₮12,150,000 on 08.29'),
      findsOneWidget,
    );
    // Today's balance is the bank's: ₮12,100,000 less what was moved out
    // since (the demo's ₮500,000 in, on 09.15).
    expect(find.text('₮12,600,000.00'), findsWidgets);
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.text('₮12,550,000.00'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets('a row taken out of the opening balance, deleted, offers to '
      'put it back', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Khan Savings').first);
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, '2026.09.16'),
      '08.30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'ATM',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Household',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '50000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Take it out of the opening balance'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final atm = find.text('ATM', skipOffstage: false);
    await reveal(tester, atm);
    await tester.pumpAndSettle();
    await tester.tap(atm);
    await tester.pumpAndSettle();
    // A new amount: the popup says where the balance would come to.
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '50,000'), '30000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Changes saved · it was taken out of the opening balance'),
      findsOneWidget,
    );
    expect(find.text('Make the opening balance ₮12,130,000'), findsOneWidget);
    // Not clicked: the popup goes. Today's balance is over by ₮20,000.
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('₮12,620,000.00'), findsWidgets);
    // Still chosen after Save.
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(
      find.text('ATM deleted · it was taken out of the opening balance'),
      findsOneWidget,
    );
    // Gone, the ₮50,000 taken out is counted nowhere.
    expect(find.text('₮12,650,000.00'), findsWidgets);
    await tester.runAsync(() async {
      await tester.tap(find.text('Opening balance back to ₮12,100,000'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Opening balance now ₮12,100,000 on 08.29'),
      findsOneWidget,
    );
    // Back where it was before the row, though its popup was missed.
    expect(find.text('₮12,600,000.00'), findsWidgets);
    // A second Delete pressed at once recorded nothing: undo takes back the
    // put-back, the delete, then the edit.
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
    }
    expect(find.text('Undone · ATM edited'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a transfer before both accounts\' opening balances comes out '
      'of both, in one undo', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Khan Savings').first);
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, '2026.09.16'),
      '08.30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      '→ Cash wallet',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '50000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'it’s dated on or before the opening balance (₮12,100,000 on 09.01), '
        'which already counts it · it’s dated on or before the opening '
        'balance of Cash wallet (₮86,500 on 09.01), which already counts it',
      ),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Take it out of both opening balances'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Opening balance of Khan Savings now ₮12,150,000 on 08.29 · '
        'Opening balance of Cash wallet now ₮36,500 on 08.29',
      ),
      findsOneWidget,
    );
    Future<int> balance(String name) => tester
        .runAsync(() async {
          final data = await db.loadLedger();
          final a = data.accounts.values.firstWhere((a) => a.name == name);
          return data.summaryFor(a.id).working;
        })
        .then((v) => v!);
    // Today's balances are as before the transfer: the bank's.
    final cash = await balance('Cash wallet');
    expect(await balance('Khan Savings'), 1260000000);
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(await balance('Cash wallet'), cash + 5000000);
    expect(await balance('Khan Savings'), 1260000000 - 5000000);
    await tidy(tester, db);
  });

  testWidgets('a row changed to a transfer the other account\'s opening '
      'balance counts is offered to come out of it (#890)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Khan Savings').first);
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, '2026.09.16'),
      '08.30',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'ATM',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Household',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '50000');
    Future<void> save() async {
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
    }

    Future<int> cash() => tester
        .runAsync(() async {
          final data = await db.loadLedger();
          final a = data.accounts.values.firstWhere(
            (a) => a.name == 'Cash wallet',
          );
          return data.summaryFor(a.id).working;
        })
        .then((v) => v!);
    await save();
    await tester.pump(const Duration(seconds: 20));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final before = await cash();
    final atm = find.text('ATM', skipOffstage: false);
    await reveal(tester, atm);
    await tester.pumpAndSettle();
    await tester.tap(atm);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Household'),
      '→ Cash wallet',
    );
    await save();
    expect(
      find.textContaining(
        'Changes saved · it’s dated on or before the opening balance of Cash '
        'wallet (₮86,500 on 09.01), which already counts it',
      ),
      findsOneWidget,
    );
    expect(await cash(), before + 5000000);
    await tester.runAsync(() async {
      await tester.tap(find.text('Take it out of the opening balance'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.text('Opening balance now ₮36,500 on 08.29'), findsOneWidget);
    expect(await cash(), before);
    Future<void> undo() async {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
    }

    await undo();
    expect(await cash(), before + 5000000);
    await undo();
    expect(await cash(), before);
    await tidy(tester, db);
  });

  testWidgets('Change the amount… opens on a reconciled split, whose lines '
      'must add up, and on a transfer reconciled on one side only', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      int named(String n) =>
          data.accounts.values.firstWhere((a) => a.name == n).id;
      final tdb = named('TDB Checking');
      final txn = await db.postSplit(
        accountId: tdb,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'Номин',
        splits: [
          (categoryId: named('Groceries'), amount: -6000000),
          (categoryId: named('Clothing'), amount: -2000000),
        ],
      );
      final row = (await db.loadLedger())
          .registerFor(tdb)
          .posted
          .firstWhere((r) => r.txnId == txn);
      await db.toggleCleared(row.entryId);
      await db.reconcile(
        accountId: tdb,
        statementDate: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        balance: (await db.loadLedger()).summaryFor(tdb).cleared,
        adjust: true,
      );
    });
    await settle(tester);
    final nomin = find.text('Номин', skipOffstage: false);
    await reveal(tester, nomin);
    await tester.pumpAndSettle();
    await tester.tap(nomin);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('change-locked-amount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '80,000'), '90000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    // A new total opens the lines, which must add up to it.
    expect(find.text('₮10,000.00 left'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '60,000'), '70000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    // The lines add up: the card closes, and Enter saves.
    expect(find.byKey(const ValueKey('split-card')), findsNothing);
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('1 reconciliation undone'), findsOneWidget);
    Future<RegisterRow> row(String payee) async => (await tester.runAsync(
      () async =>
          checking(await db.loadLedger()).posted
              .firstWhere((r) => r.payee == payee),
    ))!;
    expect((await row('Номин')).amount, -9000000);
    expect((await row('Номин')).cleared, Cleared.cleared);
    expect(
      (await row('Номин')).splitLines.map((l) => l.amount),
      unorderedEquals([-7000000, -2000000]),
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect((await row('Номин')).amount, -8000000);
    expect((await row('Номин')).cleared, Cleared.reconciled);

    // The card payment: reconciled in TDB Checking, only cleared in Golomt
    // Visa. A new amount changes both sides.
    final before = (await tester.runAsync(
      () async =>
          checking(await db.loadLedger()).posted
              .firstWhere((r) => r.kind == RowKind.transfer && r.locked),
    ))!;
    final card = find.byKey(ValueKey('row-${before.txnId}'));
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('change-locked-amount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '350,000'), '300000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('reconcile'), findsWidgets);
    final payment = (await tester.runAsync(
      () async =>
          checking(await db.loadLedger()).posted
              .firstWhere((r) => r.txnId == before.txnId),
    ))!;
    expect(payment.amount, -30000000);
    final visa = await tester.runAsync(() async {
      final data = await db.loadLedger();
      return data.txns
          .firstWhere((x) => x.id == payment.txnId)
          .entries
          .firstWhere((e) => e.accountId != payment.accountId);
    });
    expect(visa!.amount, 30000000);
    await tidy(tester, db);
  });

  testWidgets('a reconciled row says what can still change; Change the '
      'amount… takes back its reconcile on Save, and undo locks it again', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    Future<void> toRow() => tester.scrollUntilVisible(
      find.text('Өргөө кино театр'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await toRow();
    await tester.tap(find.text('Өргөө кино театр'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Reconciled on 09.10 · its category, payee and memo can still change',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('change-locked-amount')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('change-locked-amount')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Saving undoes the reconciliation of 09.10, and you’ll need to '
        'reconcile that statement again.',
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/change_locked_amount.png'),
    );
    await tester.enterText(find.widgetWithText(TextField, '48,000'), '40000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('1 reconciliation undone'), findsOneWidget);
    Future<RegisterRow> cinema() async => (await tester.runAsync(
      () async =>
          checking(await db.loadLedger()).posted
              .firstWhere((r) => r.payee == 'Өргөө кино театр'),
    ))!;
    expect((await cinema()).amount, -4000000);
    expect((await cinema()).cleared, Cleared.cleared);
    expect(find.text('Never reconciled'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    expect((await cinema()).amount, -4800000);
    expect((await cinema()).cleared, Cleared.reconciled);
    // Redo takes it back again, with the new amount.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect((await cinema()).amount, -4000000);
    expect(find.text('Never reconciled'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect((await cinema()).cleared, Cleared.reconciled);

    // Esc before saving changes nothing. A double-click opens Edit.
    await toRow();
    await tester.tap(find.text('Өргөө кино театр'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Өргөө кино театр'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('change-locked-amount')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  group('keys and the mouse (#162)', () {
    Future<void> undoKey(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
      await tester.runAsync(() async {
        await tester.sendKeyEvent(k);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('⌘Z right after Add undoes the Add', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      final payee = find.widgetWithText(TextField, 'New transaction — payee');
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Dining out',
      );
      await tester.enterText(payee, 'Modern Nomads');
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '42000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.text('Modern Nomads'), findsOneWidget);
      // Focus is in the next row's empty payee.
      await undoKey(tester);
      expect(find.text('Modern Nomads'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('⌘Z while typing on another page leaves the last Add alone '
        '(#907)', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Dining out',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Modern Nomads',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '42000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      Future<bool> there() async {
        final data = (await tester.runAsync(db.loadLedger))!;
        return data.txns.any((t) => t.payee == 'Modern Nomads');
      }

      expect(await there(), isTrue);
      await openSection(tester, 'payees');
      await tester.tap(find.byKey(const ValueKey('payee-add')));
      await tester.pumpAndSettle();
      final name = find.byKey(const ValueKey('payee-name'));
      await tester.tap(name);
      await tester.enterText(name, 'Nomin');
      await tester.pump();
      await undoKey(tester);
      expect(await there(), isTrue);
      await tester.tap(find.byKey(const ValueKey('payee-cancel')));
      await tester.pumpAndSettle();
      // Back on Ledger, in the empty row, it undoes the Add as before.
      await openSection(tester, 'ledger');
      if (find
          .widgetWithText(TextField, 'New transaction — payee')
          .evaluate()
          .isEmpty) {
        await openEntry(tester);
      }
      await tester.tap(
        find.widgetWithText(TextField, 'New transaction — payee'),
      );
      await tester.pumpAndSettle();
      await undoKey(tester);
      expect(await there(), isFalse);
      await tidy(tester, db);
    });

    testWidgets('a typed new row has Cancel, stays when another account is '
        'clicked, and Esc from the register closes it', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      final payee = find.widgetWithText(TextField, 'New transaction — payee');
      expect(find.byKey(const ValueKey('cancel-entry')), findsNothing);
      await tester.enterText(payee, 'Nomin');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cancel-entry')), findsOneWidget);

      await tester.tap(find.text('Khan Savings').first); // the sidebar
      await tester.pumpAndSettle();
      expect(find.text('Save or cancel the open row first'), findsOneWidget);
      expect(find.text('TDB Checking'), findsWidgets);
      expect(find.widgetWithText(TextField, 'Nomin'), findsOneWidget);

      // Focus leaves the row; Esc still closes it.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await key(tester, LogicalKeyboardKey.escape);
      expect(find.widgetWithText(TextField, 'Nomin'), findsNothing);

      // And Cancel does too.
      await openEntry(tester);
      await tester.enterText(payee, 'Nomin');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cancel-entry')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Nomin'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('an open Edit keeps Delete and C from its row; Esc closes it '
        'after focus has left', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cancel-edit')), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await key(tester, LogicalKeyboardKey.backspace);
      await key(tester, LogicalKeyboardKey.keyC);
      expect(find.textContaining('Deleted'), findsNothing);
      expect(find.textContaining('marked'), findsNothing);
      await key(tester, LogicalKeyboardKey.escape);
      expect(find.byKey(const ValueKey('cancel-edit')), findsNothing);
      expect(find.text('Unitel'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('Tab reaches the register\'s tabs and a row\'s buttons; '
        'Enter and Space press them', (tester) async {
      final db = await pumpLedger(tester);
      // The words on whatever has focus now.
      String focused() {
        final c = FocusManager.instance.primaryFocus?.context;
        if (c == null) return '';
        final words = <String>[];
        void visit(Element e) {
          if (e.widget case Text(:final data?)) words.add(data);
          e.visitChildren(visit);
        }

        c.visitChildElements(visit);
        return words.join(' ');
      }

      Future<void> tabTo(String label) async {
        for (var i = 0; i < 40; i++) {
          if (focused() == label) return;
          await key(tester, LogicalKeyboardKey.tab);
        }
        fail('Tab never reached $label');
      }

      await tabTo('Uncleared (2)');
      await key(tester, LogicalKeyboardKey.enter);
      // The Uncleared tab: a cleared row isn't in it.
      expect(find.text('Unitel'), findsOneWidget);
      expect(find.text('Altan Gadas LLC'), findsNothing);

      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tabTo('Mark cleared');
      await key(tester, LogicalKeyboardKey.space);
      // Cleared: it leaves the Uncleared tab.
      expect(find.text('Unitel'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('Tab from a date goes on to the next field, past its '
        'calendar', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.tap(find.widgetWithText(TextField, '2026.09.16'));
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.tab);
      final payee = tester.widget<TextField>(
        find.widgetWithText(TextField, 'New transaction — payee'),
      );
      expect(payee.focusNode?.hasFocus ?? false, isTrue);
      await tidy(tester, db);
    });

    testWidgets('keys act only on a row the tab shows; ↓ and ↑ choose rows', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // The tab, under the header's Uncleared line.
      await tester.tap(find.text('Uncleared').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      // C clears it, and it leaves the Uncleared tab.
      await key(tester, LogicalKeyboardKey.keyC);
      expect(find.text('Unitel'), findsNothing);
      // Delete now finds no row on screen to act on.
      await key(tester, LogicalKeyboardKey.backspace);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Unitel'), findsOneWidget);

      // ↓ chooses the first row on screen, and again the next.
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.escape); // let it go
      expect(find.text('Mark uncleared'), findsNothing);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.arrowDown);
      // The third row on screen: Unitel, under the next bill and Nomin.
      expect(find.text('Mark uncleared'), findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(find.text('Mark uncleared'), findsNothing);
      await tidy(tester, db);
    });
  });

  testWidgets('search finds an amount typed with the minus its row shows', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final search = find.widgetWithText(TextField, 'Payee, memo, amount');
    expect(find.text('Unitel'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsWidgets);
    // As the row reads, and as a person types it.
    for (final typed in ['−30,000', '-30000', '+30000']) {
      await tester.enterText(search, typed);
      await tester.pumpAndSettle();
      expect(find.text('Unitel'), findsOneWidget, reason: typed);
      expect(find.text('Sakura Coffee'), findsNothing, reason: typed);
    }
    await tidy(tester, db);
  });

  testWidgets('money out is plain with a minus, money in green with a plus', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    Money amountOf(String payee) => tester.widget<Money>(
      find
          .descendant(
            of: find.ancestor(
              of: find.text(payee),
              matching: find.byWidgetPredicate(
                (w) => '${w.runtimeType}' == '_PostedRow',
              ),
            ),
            matching: find.byType(Money),
          )
          .first,
    );
    final out = amountOf('Unitel');
    expect(out.minor, lessThan(0));
    // Ordinary ink, not red (owner, 2026-10-09): the minus says which way.
    expect(out.color, Mid.ink);
    expect(out.sign, MoneySign.plusForPositive); // a minus below zero
    final shown = formatMoney(out.minor);
    expect(shown, startsWith('−₮'));
    expect(find.text(shown, findRichText: true), findsWidgets);
    final income = tester
        .widgetList<Money>(find.byType(Money))
        .firstWhere((m) => m.minor > 0 && m.sign == MoneySign.plusForPositive);
    expect(income.color, Mid.green);
    await tidy(tester, db);
  });

  group('Bulk actions (#776)', () {
    /// Ticks [payee]'s box: in the header box's column, on the row's line.
    Future<void> tick(
      WidgetTester tester,
      String payee, {
      bool shift = false,
    }) async {
      final x = tester.getCenter(find.byKey(const ValueKey('check-all'))).dx;
      // The register's, after the sidebar's of the same name.
      final y = tester.getCenter(find.text(payee).last).dy;
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tapAt(Offset(x, y));
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
    }

    Future<void> bulk(WidgetTester tester, String item) async {
      await tester.tap(find.byKey(const ValueKey('bulk-actions')));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text(item));
    }

    testWidgets('ticked rows go in one Delete and come back in one undo; a '
        'reconciled one is kept and said', (tester) async {
      final db = await pumpLedger(tester);
      expect(find.text('Bulk actions'), findsOneWidget);
      await tick(tester, 'Unitel');
      await tick(tester, 'Sakura Coffee');
      expect(find.text('Bulk actions (2)'), findsOneWidget);
      // Ticking isn't choosing: no bar opens.
      expect(find.text('Mark cleared'), findsNothing);

      await bulk(tester, 'Delete 2 transactions');
      expect(find.text('2 transactions deleted'), findsOneWidget);
      expect(find.text('Unitel'), findsNothing);
      expect(find.text('Sakura Coffee'), findsNothing);
      expect(find.text('Bulk actions'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Unitel'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // A reconciled row ticked with another: the other goes, it stays.
      final salary = find.text('Altan Gadas LLC', skipOffstage: false);
      await reveal(tester, salary);
      await tester.pumpAndSettle();
      await tick(tester, 'Altan Gadas LLC');
      await reveal(tester, find.text('Unitel', skipOffstage: false));
      await tester.pumpAndSettle();
      await tick(tester, 'Unitel');
      await bulk(tester, 'Delete 1 transaction');
      expect(
        find.text('1 transaction deleted · 1 reconciled transaction kept'),
        findsOneWidget,
      );
      expect(find.text('Unitel'), findsNothing);
      await reveal(tester, salary);
      expect(salary, findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('Move takes the ticked rows to another account in one undo; '
        'ticks go with another account', (tester) async {
      final db = await pumpLedger(tester);
      await tick(tester, 'TDB');
      await tick(tester, 'Sakura Coffee');
      await bulk(tester, 'Move 2 transactions to…');
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Cash wallet'),
        ),
      );
      expect(
        find.textContaining('2 transactions moved to Cash wallet'),
        findsOneWidget,
      );
      expect(find.text('Sakura Coffee'), findsNothing);
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // Ticked here, then another account and back: none ticked.
      await tick(tester, 'Unitel');
      expect(find.text('Bulk actions (1)'), findsOneWidget);
      await tester.tap(find.text('Khan Savings').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('TDB Checking').first);
      await tester.pumpAndSettle();
      expect(find.text('Bulk actions'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('Shift-click ticks a range, the header box all or none; the '
        'menu offers what the ticked rows can take', (tester) async {
      final db = await pumpLedger(tester);
      await tick(tester, 'Unitel');
      await tick(tester, 'Sakura Coffee', shift: true);
      // Unitel, the transfer, TDB and Sakura Coffee.
      expect(find.text('Bulk actions (4)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bulk-actions')));
      await tester.pumpAndSettle();
      // Only Unitel is uncleared; the transfer has no one category.
      expect(find.text('Mark 1 transaction cleared'), findsOneWidget);
      expect(find.text('Mark 3 transactions uncleared'), findsOneWidget);
      expect(find.text('Categorize 3 transactions…'), findsOneWidget);
      expect(find.text('Delete 4 transactions'), findsOneWidget);
      await tapAndWait(tester, find.text('Mark 1 transaction cleared'));
      expect(find.text('1 transaction marked cleared'), findsOneWidget);
      expect(find.text('Bulk actions'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('check-all')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp(r'^Bulk actions \(\d+\)$')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('check-all')));
      await tester.pumpAndSettle();
      expect(find.text('Bulk actions'), findsOneWidget);

      // Categorize: the transfer is left and said.
      await tick(tester, 'TDB');
      await tick(tester, 'Sakura Coffee');
      await tick(tester, 'Khan Savings');
      await bulk(tester, 'Categorize 2 transactions…');
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
      expect(
        find.text(
          '2 transactions filed under Groceries · '
          '1 split or transfer left as it was',
        ),
        findsOneWidget,
      );
      await tidy(tester, db);
    });
  });

  testWidgets('Delete… on a reconciled row names the reconciles it takes '
      'back, deletes in one write and comes back locked in one undo (#778)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final salary = find.text('Altan Gadas LLC', skipOffstage: false);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('delete-locked')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Altan Gadas LLC?'), findsOneWidget);
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/delete_locked.png'),
    );
    expect(
      find.textContaining(
        'Altan Gadas LLC is part of the statement you reconciled on 09.10.',
      ),
      findsOneWidget,
    );
    // Cancel leaves it as it was.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(salary, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('delete-locked')));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.textContaining('Delete and undo'));
    expect(
      find.textContaining(
        RegExp(r'^Altan Gadas LLC deleted · \d+ reconciliations? undone'),
      ),
      findsOneWidget,
    );
    expect(salary, findsNothing);

    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    // Back, chosen as it was, and locked by its statement again.
    expect(find.textContaining('can still change'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');
}
