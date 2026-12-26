import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/income_ask.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/ui/amount_input.dart';
import 'package:betterbudget/ui/entry_row.dart' show startsFirst;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/money_way_switch.dart';
import 'package:betterbudget/ui/register.dart' show SmoothHeight;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show SqliteException;

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  group('the time (#909)', () {
    final time = find.byKey(const ValueKey('entry-time'));
    String said(WidgetTester tester) => tester
        .widget<EditableText>(
          find.descendant(of: time, matching: find.byType(EditableText)),
        )
        .controller
        .text;
    Future<void> add(WidgetTester tester, {String? date, String? at}) async {
      await openEntry(tester);
      if (date != null) {
        await tester.enterText(
          find.widgetWithText(TextField, '2026.09.16'),
          date,
        );
      }
      if (at != null) await tester.enterText(time, at);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Zaya',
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
    }

    Future<void> save(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
    }

    Future<String?> kept(WidgetTester tester, AppDatabase db) async =>
        (await tester.runAsync(db.loadLedger))!.txns
            .singleWhere((t) => t.payee == 'Zaya')
            .time;

    testWidgets('starts at the time now, is empty for another day, and one '
        'typed stays', (tester) async {
      final db = await pumpLedger(tester);
      expect(time, findsNothing);
      await openEntry(tester);
      expect(said(tester), '10:00');
      final date = find.widgetWithText(TextField, '2026.09.16');
      await tester.enterText(date, '09.15');
      await tester.pump();
      expect(said(tester), '');
      final other = find.widgetWithText(TextField, '09.15');
      await tester.enterText(other, '09.16');
      await tester.pump();
      expect(said(tester), '10:00');
      await tester.enterText(time, '8.30');
      await tester.enterText(find.widgetWithText(TextField, '09.16'), '09.15');
      await tester.pump();
      expect(said(tester), '8.30');
      await tidy(tester, db);
    });

    testWidgets('left as it is, it is kept with the row; Edit changes it, '
        'and undo puts it back', (tester) async {
      final db = await pumpLedger(tester);
      await add(tester);
      expect(await kept(tester, db), '10:00');
      await tester.tap(find.text('Zaya'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Zaya'));
      await tester.pumpAndSettle();
      expect(said(tester), '10:00');
      await tester.enterText(time, '25:00');
      await save(tester);
      expect(find.text('Enter the time like 14:05'), findsOneWidget);
      await tester.enterText(time, '1845');
      await save(tester);
      expect(await kept(tester, db), '18:45');
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
      expect(await kept(tester, db), '10:00');
      await tidy(tester, db);
    });

    testWidgets('typed in an edit, it stays when Date is clicked or changed', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await add(tester);
      await tester.tap(find.text('Zaya'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Zaya'));
      await tester.pumpAndSettle();
      await tester.enterText(time, '18:45');
      final date = find.widgetWithText(TextField, '2026.09.16');
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(said(tester), '18:45');
      await tester.enterText(date, '2026.09.15');
      await tester.pump();
      expect(said(tester), '18:45');
      await tidy(tester, db);
    });

    testWidgets('left as it was offered on the day of the opening balance, it '
        'is no proof of when: still offered; and one taken out, corrected to '
        'after, is put back', (tester) async {
      final db = await pumpLedger(tester);
      late int savings;
      await tester.runAsync(() async {
        db.clock = () => DateTime(2026, 9, 16, 9, 30);
        final data = await db.loadLedger();
        savings = await db.createAccount(
          name: 'New savings',
          type: AccountType.asset,
        );
        await db.postOpeningBalance(
          accountId: savings,
          date: DateTime(2026, 9, 16),
          balance: 50000000,
        );
        expect(data.txns, isNotEmpty);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('New savings').first);
      await tester.pumpAndSettle();
      await add(tester);
      expect(await kept(tester, db), '10:00');
      await tester.runAsync(() async {
        await tester.tap(find.text('Take it out of the opening balance'));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
      Future<int> balance() async =>
          (await tester.runAsync(db.loadLedger))!.balanceOf(savings);
      expect(await balance(), 50000000);
      await tester.tap(find.text('Zaya'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Zaya'));
      await tester.pumpAndSettle();
      await tester.enterText(time, '20:00');
      await save(tester);
      await tester.runAsync(() async {
        await tester.tap(find.textContaining('Opening balance back to'));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
      expect(await balance(), 45000000);
      await tidy(tester, db);
    });

    for (final (at, offered) in [('09:00', true), ('14:05', false)]) {
      testWidgets('on the day the opening balance was typed, a row at $at is '
          '${offered ? '' : 'not '}offered to come out of it', (tester) async {
        final db = await pumpLedger(tester);
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          final savings = data.accounts.values
              .singleWhere((a) => a.name == 'Khan Savings')
              .id;
          final o = data.openingHolding(savings, DateTime(2026, 9))!;
          await db.setPreference(
            openingTypedKey(savings),
            openingTypedValue(o.txnId, DateTime(2026, 9, 1, 9, 30)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text('Khan Savings').first);
        await tester.pumpAndSettle();
        await add(tester, date: '09.01', at: at);
        expect(await kept(tester, db), at);
        expect(
          find.text('Take it out of the opening balance'),
          offered ? findsOneWidget : findsNothing,
        );
        // Corrected to the other side of it, the offer is the other way.
        await tester.tap(find.text('Zaya'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('Zaya'));
        await tester.pumpAndSettle();
        await tester.enterText(time, offered ? '20:00' : '08:00');
        await save(tester);
        expect(
          find.text('Take it out of the opening balance'),
          offered ? findsNothing : findsOneWidget,
        );
        await tidy(tester, db);
      });
    }
  });

  group('adding a transaction in any order', () {
    Finder field(String hint) => find.widgetWithText(TextField, hint);
    bool focused(WidgetTester tester, String hint) => tester
        .widget<EditableText>(
          find.descendant(of: field(hint), matching: find.byType(EditableText)),
        )
        .focusNode
        .hasFocus;

    Future<void> enter(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('Enter with fields missing goes to the first one missing', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(field('₮0.00'), '8000');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300)); // border fade-in
      expect(find.text('2 more to fill in'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/entry_needs.png'),
      );
      await drawing(tester, 'entry_needs', after: const Duration(seconds: 1));
      await enter(tester);
      expect(focused(tester, 'New transaction — payee'), isTrue);
      // And the popup says what's missing, as a person would.
      expect(find.text('Enter a payee'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget); // nothing added yet
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('amount first, payee last, Enter in payee adds it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // Remembered on the Payees page: the only way a category fills.
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        await db.addPayeeRule(
          name: 'Sakura Coffee',
          anywhere: false,
          categoryId: data.categories
              .firstWhere((c) => c.name == 'Dining out')
              .id,
          accountIds: {
            data.accounts.values.firstWhere((a) => a.name == 'TDB Checking').id,
          },
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await openEntry(tester);
      await tester.enterText(field('₮0.00'), '8000');
      await tester.enterText(field('New transaction — payee'), 'Sakura Coffee');
      await enter(tester); // category is filled from the remembered payee
      expect(find.text('Sakura Coffee'), findsNWidgets(2));
      expect(find.text('₮4,174,450.00'), findsWidgets);
      await tidy(tester, db);
    });

    testWidgets('the Add button adds a complete row, memo included', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      // The memo line shows while the row is in use.
      await tester.enterText(field('Memo'), 'Lunch with Bat');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.text('Modern Nomads'), findsOneWidget);
      expect(find.text('Lunch with Bat'), findsOneWidget); // saved, row reset
      await tidy(tester, db);
    });

    testWidgets('with the computer’s disk full a transaction isn’t added, a '
        'popup says so, and what was typed stays (#298)', (tester) async {
      final db = await pumpLedger(tester);
      // SQLite's own "disk is full": the file may not grow, and what room
      // was left in it is used up.
      Future<void> most(int pages) =>
          db.customStatement('PRAGMA max_page_count = $pages');
      await tester.runAsync(() async {
        final now = await db.customSelect('PRAGMA page_count').getSingle();
        await most(now.data.values.single as int);
        for (final size in [2000, 20]) {
          for (var i = 0; i < 5000; i++) {
            try {
              await db.setPreference('fill.$size.$i', 'x' * size);
            } on SqliteException catch (e) {
              expect(e.resultCode, 13);
              break;
            }
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      Future<void> add() async {
        await tester.runAsync(() async {
          await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      await openEntry(tester);
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      final memo = List.filled(400, 'Lunch with Bat').join(' ');
      await tester.enterText(field('Memo'), memo);
      await tester.pump();
      await add();
      expect(find.text('Couldn’t save that change'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(field('New transaction — payee'))
            .controller!
            .text,
        'Modern Nomads',
      );
      expect(
        tester.widget<TextField>(field('₮0.00')).controller!.text,
        '42,000',
      );

      // Room again: the same Add.
      await tester.runAsync(() => most(1000000));
      await add();
      expect(find.text('Modern Nomads'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('a row just added lands lit in gold, then fades (#546)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final lit = find.ancestor(
        of: find.text('Modern Nomads'),
        matching: litGlowFinder,
      );
      expect(lit, findsOneWidget);
      // Only that row: the others stay as they were.
      expect(litGlowFinder, findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/row_just_added.png'),
      );
      // Within about a second it is an ordinary row again.
      // (The fade starts once the row is drawn, from the write's real time.)
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      expect(litGlowFinder, findsNothing);
      expect(find.text('Modern Nomads'), findsOneWidget);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('a row saved from Edit lights up too (#546)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pump();
      await tester.pump();
      tester.testTextInput.enterText('Unitel LLC');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.ancestor(of: find.text('Unitel LLC'), matching: litGlowFinder),
        findsOneWidget,
      );
      await settle(tester);
      expect(litGlowFinder, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('Undo right after a save puts the gold out (#546)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pump();
      await tester.pump();
      tester.testTextInput.enterText('Unitel LLC');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(litGlowFinder, findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      expect(find.text('Unitel'), findsOneWidget);
      expect(litGlowFinder, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('a row added far down the list is scrolled to, lit (#546)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 760));
      await openEntry(tester);
      await tester.enterText(field('2026.09.16'), '2026.09.11');
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      // The scroll waits on frames from the write's own (real) time.
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      final lit = find.ancestor(
        of: find.text('Modern Nomads'),
        matching: litGlowFinder,
      );
      expect(lit, findsOneWidget);
      // In the window, not under its foot.
      final box = tester.getRect(lit);
      expect(box.top, greaterThan(0));
      expect(box.bottom, lessThanOrEqualTo(760));
      await settle(tester);
      expect(litGlowFinder, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('a row added under a filter tab that won\'t list it says so', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Scheduled').first);
      await tester.pumpAndSettle();
      await openEntry(tester);
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // Dated today, so not a scheduled row: saved, and not in this view.
      expect(
        find.textContaining('Modern Nomads added · not in this view'),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('a long memo is whole on the row, which grows to hold it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(field('Category'), 'Dining out');
      await tester.enterText(field('New transaction — payee'), 'Modern Nomads');
      await tester.enterText(field('₮0.00'), '42000');
      await tester.pump();
      final memo = List.filled(12, 'Lunch with the whole team').join(' ');
      await tester.enterText(field('Memo'), memo);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(GestureDetector, 'Add').last);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      final line = find.text(memo);
      expect(line, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(line).didExceedMaxLines,
        false,
      );
      expect(tester.getSize(line).height, greaterThan(40));
      await tidy(tester, db);
    });
  });

  group('editing an existing transaction', () {
    Future<void> save(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    testWidgets(
      'double-click the amount, change it, Enter saves, Undo restores',
      (tester) async {
        final db = await pumpLedger(tester);
        final amount = find
            .text('−₮30,000.00', findRichText: true)
            .first; // Unitel
        await tester.tap(amount);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(amount);
        await tester.pump();
        await tester.pump();
        expect(find.text('Save'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 200)); // done growing
        await expectLater(
          find.byType(LedgerScreen),
          matchesGoldenFile('goldens/edit_row.png'),
        );

        // The double-clicked amount has the cursor, with its text selected.
        final focused = tester.widget<EditableText>(
          find.byWidgetPredicate(
            (w) => w is EditableText && w.focusNode.hasFocus,
          ),
        );
        expect(focused.controller.text, '30,000');
        tester.testTextInput.enterText('35000');
        await tester.pump();
        await save(tester);
        expect(find.text('Changes saved'), findsOneWidget);
        expect(find.text('−₮35,000.00', findRichText: true), findsWidgets);

        await tester.runAsync(() async {
          await tester.tap(find.text('Undo'));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        expect(find.text('−₮30,000.00', findRichText: true), findsWidgets);
        await tidy(tester, db);
      },
      tags: 'picture',
    );

    testWidgets('a row opening into the editor grows, then shrinks back', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      Finder rowOf(String text) => find.ancestor(
        of: find.text(text),
        matching: find.byType(SmoothHeight),
      );
      final closed = tester.getSize(rowOf('Unitel')).height;

      // A double-click: the first click opens the action bar, the second the
      // editor, mid-way. It still eases the whole way.
      await tester.tap(find.text('Unitel'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Unitel'));
      await tester.pump();
      await tester.pump();
      final heights = <double>[];
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        heights.add(tester.getSize(rowOf('Save')).height);
      }
      await tester.pumpAndSettle();
      final open = tester.getSize(rowOf('Save')).height;
      expect(heights.first, greaterThan(closed));
      expect(heights.first, lessThan(open));
      for (var i = 1; i < heights.length; i++) {
        expect(heights[i], greaterThanOrEqualTo(heights[i - 1]));
      }
      expect(heights.last, open);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final shrinking = tester.getSize(rowOf('Unitel')).height;
      expect(shrinking, lessThan(open));
      expect(shrinking, greaterThan(closed));
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('Enter on a selected row opens it; Esc cancels', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Sakura Coffee'));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(find.text('Save'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.text('Sakura Coffee'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('a reconciled row edits its payee; date and amount stay', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Payee, memo, amount'),
        'Altan',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Altan Gadas LLC'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Altan Gadas LLC'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      // Date and amount show as text; time, payee, memo and category are
      // fields.
      final fields = find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey &&
              '${(w.key as ValueKey).value}'.startsWith('edit-'),
        ),
        matching: find.byType(EditableText),
      );
      expect(fields, findsNWidgets(4));
      expect(find.text('2026.09.10'), findsOneWidget);
      // The double-clicked payee has the cursor. (A name that isn't a
      // suggestion, so Enter saves instead of picking one.)
      tester.testTextInput.enterText('Алтан Гадас');
      await tester.pump();
      await save(tester);
      expect(find.text('Changes saved'), findsOneWidget);
      final saved = await tester.runAsync(
        () async =>
            (await db.loadLedger()).txns.where((t) => t.payee == 'Алтан Гадас'),
      );
      expect(saved, hasLength(1));
      expect(saved!.single.entries.first.cleared, Cleared.reconciled);
      await tidy(tester, db);
    });
  });

  testWidgets(
    'the search key works again after clicking out of search',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final db = await pumpLedger(tester);
      final search = find.widgetWithText(TextField, 'Payee, memo, amount');
      bool searching() => tester.widget<TextField>(search).focusNode!.hasFocus;
      await chord(tester, LogicalKeyboardKey.keyF, meta: true);
      await tester.pumpAndSettle();
      expect(searching(), isTrue);
      // A click on nothing in particular (on a Mac that takes focus out of
      // the field): it must not fall where the screen's keys can't hear it.
      await tester.tapAt(const Offset(760, 70));
      await tester.pumpAndSettle();
      expect(searching(), isFalse);
      await chord(tester, LogicalKeyboardKey.keyF, meta: true);
      await tester.pumpAndSettle();
      expect(searching(), isTrue);
      await tidy(tester, db);
    },
  );

  testWidgets('only one row is open for typing at a time', (tester) async {
    final db = await pumpLedger(tester);
    final newPayee = find.widgetWithText(TextField, 'New transaction — payee');
    // Clicking the selected row again closes its actions, so click until
    // Edit shows.
    Future<void> rowActions() async {
      for (var i = 0; i < 2 && find.text('Edit').evaluate().isEmpty; i++) {
        await tester.tap(find.text('Unitel'));
        await tester.pumpAndSettle();
      }
    }

    // Add while a row's Edit is open (nothing changed in it): Edit closes.
    await rowActions();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cancel-edit')), findsOneWidget);
    await openEntry(tester);
    expect(newPayee, findsOneWidget);
    expect(find.byKey(const ValueKey('cancel-edit')), findsNothing);

    // Edit while the new row holds typing: it stays, and Edit doesn't open.
    await tester.enterText(newPayee, 'Nomin');
    await tester.pumpAndSettle();
    await rowActions();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cancel-edit')), findsNothing);
    expect(find.widgetWithText(TextField, 'Nomin'), findsOneWidget);
    expect(find.text('Save or cancel the open row first'), findsOneWidget);

    // Add while an Edit holds changes: Edit stays, and no new row opens.
    await tester.enterText(find.widgetWithText(TextField, 'Nomin'), '');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await rowActions();
    await tester.tap(find.text('Edit'));
    await tester.pump();
    await tester.pump();
    tester.testTextInput.enterText('Unitel LLC');
    await tester.pump();
    await openEntry(tester);
    expect(find.byKey(const ValueKey('cancel-edit')), findsOneWidget);
    expect(newPayee, findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'an Edit closes with the mouse: Cancel, or a click away when untouched',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final db = await pumpLedger(tester);
      final cancel = find.byKey(const ValueKey('cancel-edit'));
      Future<void> edit() async {
        for (var i = 0; i < 2 && find.text('Edit').evaluate().isEmpty; i++) {
          await tester.tap(find.text('Unitel'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(cancel, findsOneWidget);
      }

      // Untouched: a click on nothing in particular closes it.
      await edit();
      await tester.tapAt(const Offset(760, 70));
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);

      // A click inside the row isn't a click away: on its pencil (so its
      // buttons get their click before the row could close), or its Memo.
      await edit();
      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);
      await tester.tap(find.widgetWithText(TextField, 'Postpaid'));
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);

      // With a change it stays through a click away, and Cancel drops it.
      tester.testTextInput.enterText('Postpaid plan');
      await tester.pump();
      await tester.tapAt(const Offset(760, 70));
      await tester.pumpAndSettle();
      expect(cancel, findsOneWidget);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      expect(find.text('Postpaid plan'), findsNothing);
      expect(find.text('Postpaid'), findsOneWidget);

      // Its amount opens grouped, as it's typed (#324), so a key and
      // Backspace leave it untouched and a click away still closes it.
      await edit();
      final amount = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            RegExp(r'^\+?\d{1,3}(,\d{3})+(\.\d+)?$')
                .hasMatch(w.controller?.text ?? ''),
      );
      expect(amount, findsOneWidget);
      await tester.tap(amount);
      await tester.pumpAndSettle();
      final c = tester.widget<TextField>(amount).controller!;
      final had = c.text;
      c.selection = TextSelection.collapsed(offset: had.length);
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '${had}1',
          selection: TextSelection.collapsed(offset: had.length + 1),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(c.text, had);
      await tester.tapAt(const Offset(760, 70));
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      await tidy(tester, db);
    },
  );

  testWidgets('Split is first in the Category list, with its icon; typing '
      'and Enter still picks a category', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    // Above every category, as on the phone (owner, 2026-10-17).
    final split = tester.getTopLeft(find.text('Split')).dy;
    expect(split, lessThan(tester.getTopLeft(find.text('Childcare')).dy));
    // New category above it, with its plus (owner, 2026-10-22).
    expect(tester.getTopLeft(find.text('New category')).dy, lessThan(split));
    expect(find.byIcon(Icons.add_rounded), findsWidgets);
    expect(
      find.ancestor(
        of: find.byIcon(Icons.call_split_rounded),
        matching: find.ancestor(
          of: find.text('Split'),
          matching: find.byType(Row),
        ),
      ),
      findsWidgets,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/split_at_top.png'),
    );

    // The highlight starts on the first match, not on Split.
    await tester.enterText(find.widgetWithText(TextField, 'Category'), 'Gro');
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-card')), findsNothing);
    expect(find.widgetWithText(TextField, 'Groceries'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('the Category list opens whole on every click, narrows as '
      'typed, and closes on a click off it or Esc (#548, #555)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    final box = find.byWidgetPredicate(
      (w) => w is TextField && w.focusNode?.debugLabel == 'entry-category',
    );
    TextEditingController text() => tester.widget<TextField>(box).controller!;
    // The list builds only the rows that fit: Bank fees and Childcare
    // lead it, Split is pinned above it.
    bool listed(String name) => find
        .descendant(
          of: find.byKey(const ValueKey('choice-list')),
          matching: find.text(name),
        )
        .evaluate()
        .isNotEmpty;
    bool open() => listed('Bank fees') && listed('Childcare');

    // A box built empty: the first click opens the whole list.
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(open(), isTrue);

    // A click off the list, on the row's own empty space, closes it.
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const ValueKey('add-transaction'))) -
          const Offset(0, 40),
    );
    await tester.pumpAndSettle();
    expect(open(), isFalse);

    // A click on the box that still has focus opens it again.
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(open(), isTrue);

    // Esc closes the list and leaves the row open.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(open(), isFalse);
    expect(box, findsOneWidget);

    // Pick one: a click on the box after it opens the whole list, not
    // only the name it holds, and the name is selected so the first key
    // typed replaces it.
    // Nothing is lit until a key: Down lights the first, Down again the
    // second, and Enter takes it.
    await tester.tap(box);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(text().text, 'Childcare');
    expect(open(), isFalse);
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(open(), isTrue);
    expect(
      text().selection,
      const TextSelection(baseOffset: 0, extentOffset: 'Childcare'.length),
    );

    // Typing narrows it; Tab takes the match lit and moves on.
    await tester.enterText(box, 'din');
    await tester.pumpAndSettle();
    expect(open(), isFalse);
    expect(listed('Dining out'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(text().text, 'Dining out');
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      isNot('entry-category'),
    );
    await tidy(tester, db);
  });

  testWidgets("a split part's Category box opens whole on a click, even "
      'holding a name (#548)', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    final part = find
        .byWidgetPredicate(
          (w) => w is TextField && w.focusNode?.debugLabel == 'split-category',
        )
        .first;
    bool listed(String name) => find
        .descendant(
          of: find.byKey(const ValueKey('choice-list')),
          matching: find.text(name),
        )
        .evaluate()
        .isNotEmpty;

    await tester.tap(part);
    await tester.pumpAndSettle();
    expect(listed('Bank fees'), isTrue);
    await tester.enterText(part, 'Childcare');
    await tester.pumpAndSettle();
    expect(listed('Bank fees'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(part);
    await tester.pumpAndSettle();
    expect(listed('Bank fees'), isTrue);
    expect(listed('Childcare'), isTrue);
    await tidy(tester, db);
  });

  testWidgets('a click in the payee box after typing keeps its '
      'suggestions, and Enter takes one (#548)', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    final payee = find.byWidgetPredicate(
      (w) => w is TextField && w.focusNode?.debugLabel == 'entry-payee',
    );
    await tester.enterText(payee, 'Saku');
    await tester.pumpAndSettle();
    bool listed(String name) => find
        .descendant(
          of: find.byKey(const ValueKey('choice-list')),
          matching: find.text(name),
        )
        .evaluate()
        .isNotEmpty;
    expect(listed('Sakura Coffee'), isTrue);
    await tester.tap(payee);
    await tester.pumpAndSettle();
    expect(listed('Sakura Coffee'), isTrue);
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(payee).controller!.text, 'Sakura Coffee');
    await tidy(tester, db);
  });

  test('a list lights first what starts with what is typed (#548)', () {
    expect(startsFirst(['Vegas trip', 'Gas', 'Big gas bill'], 'ga', (s) => s), [
      'Gas',
      'Vegas trip',
      'Big gas bill',
    ]);
    expect(startsFirst(['B', 'A'], '', (s) => s), ['B', 'A']);
    expect(startsFirst(['Car insurance', 'Car'], 'car', (s) => s), [
      'Car',
      'Car insurance',
    ]);
  });

  testWidgets('a rupiah account reads and types as Indonesians write it '
      '(#621)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final bca = await db.createAccount(
        name: 'BCA Tabungan',
        type: AccountType.asset,
        currency: Currency.fromCode('IDR'),
      );
      await db.postOpeningBalance(
        accountId: bca,
        date: DateTime(2026, 9, 1),
        balance: 1250000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('BCA Tabungan').first);
    await settle(tester);
    // No ,00 on an amount with no cents.
    expect(find.textContaining('12.500.000'), findsWidgets);
    expect(find.textContaining('12.500.000,00'), findsNothing);

    await openEntry(tester);
    final amount = find.widgetWithText(TextField, 'Rp 0');
    await tester.tap(amount);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(amount);
    // A key at a time, the point key as an Indonesian types it.
    for (final k in '50.000'.split('')) {
      await tester.enterText(amount, '${field.controller!.text}$k');
    }
    await tester.pump();
    expect(field.controller!.text, '50.000');
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/rupiah_entry.png'),
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a sum in Amount: Add with a payee missing keeps saying so, '
      'and the box shows the answer (#547)', (tester) async {
    SumAnswers.watch();
    final db = await pumpLedger(tester);
    await openEntry(tester);
    final amount = find.widgetWithText(TextField, '₮0.00');
    await tester.enterText(amount, '22+2');
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('entry-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // Focus went to Payee: the sum is its answer, and the problem stays.
    expect(find.text('Enter a payee'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byType(TextField).at(amountAt(tester)))
          .controller!
          .text,
      '24',
    );
    await tidy(tester, db);
  });

  testWidgets('Money in under Amount puts the + in, Money out takes it out, '
      'and a refund is saved as money in (#781)', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    String amount() => tester
        .widget<TextField>(find.widgetWithText(TextField, '₮0.00'))
        .controller!
        .text;
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'groceries',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '12500');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pump();
    expect(amount(), '+12,500');
    await tester.tap(find.byKey(const ValueKey('money-out')));
    await tester.pump();
    expect(amount(), '12,500');
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('entry-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    final row = checking((await tester.runAsync(() => db.loadLedger()))!).posted
        .firstWhere((r) => r.payee == 'Nomin');
    expect(row.amount, 1250000);
    await tidy(tester, db);
  });

  testWidgets('money in that comes to below zero is not saved as money in '
      '(#547)', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'groceries',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '+20-30');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('entry-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('“+20-30” isn’t an amount'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('one receipt split over categories: the parts in the row, '
      'one Add, edit', (tester) async {
    final db = await pumpLedger(tester);
    Finder inCard(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('split-card')),
      matching: f,
    );
    Finder lineCategory(int i) => inCard(find.byType(TextField)).at(i * 2);
    Finder lineAmount(int i) => inCard(find.byType(TextField)).at(i * 2 + 1);
    String text(Finder f) => tester.widget<TextField>(f).controller!.text;
    Future<void> add() async {
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('entry-submit')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
    }

    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '135500');
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    // The parts open in the row itself: no card, no Done (#545).
    expect(find.byKey(const ValueKey('split-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('split-done')), findsNothing);
    expect(inCard(find.byType(TextField)), findsNWidgets(4));

    await tester.enterText(lineCategory(0), 'Groceries');
    await tester.enterText(lineAmount(0), '98000');
    await tester.pumpAndSettle();
    // While the amount is typed, the left figure holds still; it catches
    // up when the box is left (#542).
    expect(find.text('₮135,500.00 left'), findsOneWidget);
    await tester.tap(lineCategory(0));
    await tester.pumpAndSettle();
    expect(find.text('₮37,500.00 left'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // the list
    await tester.pumpAndSettle();
    // The empty part offers to take what's left (#543).
    expect(find.text('Put ₮37,500 here'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/split_card.png'),
    );

    // Add waits while some of the total has no category (owner, 2026-10-17).
    await add();
    expect(find.text('Place the last ₮37,500.00'), findsOneWidget);
    expect(find.byKey(const ValueKey('split-card')), findsOneWidget);

    // The button puts it there; the part says it has no category once
    // it's left.
    await tester.tap(find.byKey(const ValueKey('split-fill')));
    await tester.pumpAndSettle();
    expect(text(lineAmount(1)), '37,500');
    expect(find.byKey(const ValueKey('split-left')), findsNothing);
    expect(find.byKey(const ValueKey('split-fill')), findsNothing);
    await tester.tap(lineAmount(0));
    await tester.pumpAndSettle();
    expect(find.text('Which category is ₮37,500.00 for?'), findsOneWidget);
    await tester.enterText(lineCategory(1), 'Clothing');
    await tester.pumpAndSettle();
    expect(find.text('Which category is ₮37,500.00 for?'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // the list
    await tester.pumpAndSettle();
    await add();

    RegisterRow nomin(LedgerData d) =>
        checking(d).posted.firstWhere((r) => r.payee == 'Nomin');
    var row = nomin((await tester.runAsync(() => db.loadLedger()))!);
    expect(row.kind, RowKind.split);
    expect(row.amount, -13550000);
    expect(row.splitLines.map((l) => (l.name, l.amount)), [
      ('Groceries', -9800000),
      ('Clothing', -3750000),
    ]);

    // Edit: the parts are in the row; Esc leaves the row as it was.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nomin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(text(lineCategory(0)), 'Groceries');
    await tester.enterText(lineAmount(0), '1');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-card')), findsNothing);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(text(lineAmount(0)), '98,000');
    await tester.enterText(lineAmount(0), '88000');
    await tester.enterText(lineAmount(1), '37500+10000');
    await add();
    expect(find.byKey(const ValueKey('entry-submit')), findsNothing);
    row = nomin((await tester.runAsync(() => db.loadLedger()))!);
    expect(row.amount, -13550000);
    expect(row.splitLines.map((l) => (l.name, l.amount)), [
      ('Groceries', -8800000),
      ('Clothing', -4750000),
    ]);

    // Undo puts the lines back as they were.
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    row = nomin((await tester.runAsync(() => db.loadLedger()))!);
    expect(row.splitLines.map((l) => l.amount), [-9800000, -3750000]);

    // Brought down to one category: ✕ on Clothing, Groceries takes it all.
    // Still picked after the undo: its actions are open under it.
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(inCard(find.byIcon(Icons.close_rounded)).last);
    await tester.pumpAndSettle();
    expect(inCard(find.byIcon(Icons.close_rounded)), findsNothing);
    await tester.enterText(lineAmount(0), '135500');
    await add();
    row = nomin((await tester.runAsync(() => db.loadLedger()))!);
    expect(row.kind, RowKind.simple);
    expect(row.categoryLabel, 'Groceries');
    expect(row.amount, -13550000);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('split parts: a failed Add leaves Amount as it was; the fill '
      'waits while another part is typed; Enter in the last part adds '
      '(#543, #545)', (tester) async {
    final db = await pumpLedger(tester);
    Finder inCard(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('split-card')),
      matching: f,
    );
    Finder lineCategory(int i) => inCard(find.byType(TextField)).at(i * 2);
    Finder lineAmount(int i) => inCard(find.byType(TextField)).at(i * 2 + 1);
    final amount = find.byWidgetPredicate(
      (w) => w is TextField && w.focusNode?.debugLabel == 'entry-amount',
    );
    String text(Finder f) => tester.widget<TextField>(f).controller!.text;

    await openEntry(tester);
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    await tester.enterText(lineCategory(0), 'Groceries');
    await tester.enterText(lineAmount(0), '10000');
    await tester.enterText(lineCategory(1), 'Clothing');
    await tester.enterText(lineAmount(1), '5000');
    await tester.tap(lineCategory(0));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // the list
    await tester.pumpAndSettle();

    // No payee: Add says so, and Amount stays empty, the way still open.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('entry-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Enter a payee'), findsOneWidget);
    expect(text(amount), '');
    expect(find.byKey(const ValueKey('split-switch-way')), findsOneWidget);

    // A total typed, a third part: its fill waits while another part's
    // amount is being typed, so its figure doesn't move.
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(amount, '20000');
    await tester.tap(find.byKey(const ValueKey('split-another')));
    await tester.pumpAndSettle();
    await tester.enterText(lineAmount(0), '1000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-fill')), findsNothing);
    await tester.enterText(lineAmount(0), '10000');
    await tester.tap(lineCategory(2));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // the list
    await tester.pumpAndSettle();
    expect(find.text('Put ₮5,000 here'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('split-fill')));
    await tester.pumpAndSettle();
    expect(text(lineAmount(2)), '5,000');
    await tester.enterText(lineCategory(2), 'Household');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // the list

    // Enter in the last part, nothing left to place: the row is added.
    await tester.tap(lineAmount(2));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    final d = (await tester.runAsync(() => db.loadLedger()))!;
    final row = checking(d).posted.firstWhere((r) => r.payee == 'Nomin');
    expect(row.amount, -2000000);
    expect(row.splitLines.map((l) => (l.name, l.amount)), [
      ('Groceries', -1000000),
      ('Clothing', -500000),
      ('Household', -500000),
    ]);
    await tidy(tester, db);
  });

  testWidgets('Enter in the split card goes on to the line still missing', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    Finder inCard(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('split-card')),
      matching: f,
    );
    FocusNode? focused() => FocusManager.instance.primaryFocus;
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '135500');
    // Category already names one: the option is still offered, and the
    // first line starts from it.
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Groceries',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    final fields = inCard(find.byType(TextField));
    expect(
      tester.widget<TextField>(fields.at(0)).controller!.text,
      'Groceries',
    );
    expect(focused(), tester.widget<TextField>(fields.at(1)).focusNode);
    tester.testTextInput.enterText('98000');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('split-card')), findsOneWidget);
    expect(focused(), tester.widget<TextField>(fields.at(2)).focusNode);

    // A split names each category once (owner, 2026-10-17).
    await tester.enterText(fields.at(2), 'Groceries');
    await tester.enterText(fields.at(3), '37500');
    await tester.tap(find.byKey(const ValueKey('entry-submit')));
    await settle(tester);
    expect(find.text('“Groceries” is already on another line'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a split line\'s + New category opens the New category '
      'window; each is its own undo', (tester) async {
    final db = await pumpLedger(tester);
    Finder inCard(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('split-card')),
      matching: f,
    );
    Finder lineCategory(int i) => inCard(find.byType(TextField)).at(i * 2);
    Finder lineAmount(int i) => inCard(find.byType(TextField)).at(i * 2 + 1);
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Nomin',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '135500');
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    await tester.enterText(lineCategory(0), 'Groceries');
    await tester.enterText(lineAmount(0), '98000');
    await tester.enterText(lineCategory(1), 'Toys');
    await tester.pumpAndSettle();
    // The same line the row's own list has; it opens the window, with
    // the name typed and no Add another (owner, 2026-10-22, #237).
    await tester.tap(find.text('+ New category “Toys”'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('edit-name')))
          .controller!
          .text,
      'Toys',
    );
    expect(find.byKey(const ValueKey('new-category-another')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle(tester);
    expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
    var d = (await tester.runAsync(() => db.loadLedger()))!;
    final toys = d.categories.singleWhere((c) => c.name == 'Toys');
    expect(toys.currency, Currency.mnt);
    expect(tester.widget<TextField>(lineCategory(1)).controller!.text, 'Toys');

    await tester.enterText(lineAmount(1), '37500');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('entry-submit')));
    await settle(tester);
    // Made already: the row doesn't make it again.
    expect(find.textContaining('new category “Toys”'), findsNothing);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(d.categories.where((c) => c.name == 'Toys'), hasLength(1));
    final row = checking(d).posted.firstWhere((r) => r.payee == 'Nomin');
    expect(row.splitLines.map((l) => (l.name, l.amount)), [
      ('Groceries', -9800000),
      ('Toys', -3750000),
    ]);

    // The row's ⌘Z, then the category's; redo brings them back in turn.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(checking(d).posted.where((r) => r.payee == 'Nomin'), isEmpty);
    expect(
      d.categories.where((c) => c.name == 'Toys' && !c.deleted),
      hasLength(1),
    );
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(d.categories.where((c) => c.name == 'Toys' && !c.deleted), isEmpty);
    await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(
      d.categories.where((c) => c.name == 'Toys' && !c.deleted),
      hasLength(1),
    );
    expect(checking(d).posted.where((r) => r.payee == 'Nomin'), hasLength(1));
    await tidy(tester, db);
  });

  testWidgets('Category\'s + New category opens the New category window, '
      'and what it adds is in the row', (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    // Found by its controller: the hint that names it goes once it's typed.
    final typed = tester
        .widget<TextField>(find.widgetWithText(TextField, 'Category'))
        .controller!;
    final field = find.byWidgetPredicate(
      (w) => w is TextField && w.controller == typed,
    );
    Future<void> pick(String name) async {
      await tester.enterText(field, '');
      await tester.enterText(field, name);
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ New category “$name”'));
      await tester.pumpAndSettle();
    }

    String category() => typed.text;

    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'Mobicom',
    );

    // With nothing typed, it's at the top of the list beside Split, and
    // the window opens with no name (owner, 2026-10-22: "I don't see a
    // new category option").
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('edit-name')))
          .controller!
          .text,
      '',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
    expect(category(), '');

    // Cancel: nothing made, and the name stays typed.
    await pick('Phone');
    expect(find.byKey(const ValueKey('new-category-another')), findsNothing);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
    expect(category(), 'Phone');
    var d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(d.categories.where((c) => c.name == 'Phone'), isEmpty);

    // A name that's already a category says so, and Add puts that one in.
    await pick('Phone');
    await tester.enterText(
      find.byKey(const ValueKey('edit-name')),
      'groceries',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      find.text('Groceries is already a category. Add puts it in this row.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle(tester);
    expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
    expect(category(), 'Groceries');
    d = (await tester.runAsync(() => db.loadLedger()))!;
    expect(d.categories.where((c) => c.name == 'groceries'), isEmpty);

    // Added: made with what the window set, in the row's currency, and
    // the row is filed under it.
    await pick('Phone');
    await tester.tap(find.byKey(const ValueKey('plan-type-bill')));
    await settle(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('plan-amount')),
        matching: find.byType(EditableText),
        matchRoot: true,
      ),
      '65000',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-repeat')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('plan-repeat-1')));
    await settle(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('plan-date')),
        matching: find.byType(EditableText),
        matchRoot: true,
      ),
      '10.15',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('new-category-add')));
    await settle(tester);
    expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
    expect(category(), 'Phone');
    expect(find.text('new category'), findsNothing);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    final phone = d.categories.singleWhere((c) => c.name == 'Phone');
    expect(phone.currency, Currency.mnt);
    expect(d.plans[phone.id]?.amount, parseAmount('65000'));

    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '65000');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('entry-submit')));
    await settle(tester);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    final row = checking(d).posted.firstWhere((r) => r.payee == 'Mobicom');
    expect(row.categoryLabel, 'Phone');
    expect(d.categories.where((c) => c.name == 'Phone'), hasLength(1));
    await tidy(tester, db);
  });

  testWidgets('the split card says which way the lines go; an even exchange '
      'adds at 0', (tester) async {
    final db = await pumpLedger(tester);
    Finder inCard(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('split-card')),
      matching: f,
    );
    Finder lineCategory(int i) => inCard(find.byType(TextField)).at(i * 2);
    Finder lineAmount(int i) => inCard(find.byType(TextField)).at(i * 2 + 1);
    Future<void> startSplit() async {
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Nomin',
      );
      await tester.tap(find.widgetWithText(TextField, 'Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Split'));
      await tester.pumpAndSettle();
    }

    // Amount empty, lines typed: money out unless switched, said before Add.
    await startSplit();
    await tester.enterText(lineCategory(0), 'Groceries');
    await tester.enterText(lineAmount(0), '98000');
    await tester.enterText(lineCategory(1), 'Clothing');
    await tester.enterText(lineAmount(1), '37500');
    await tester.pumpAndSettle();
    expect(find.text('The total is money out.'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/split_card_way.png'),
    );
    // The switch under Amount and the card's link are one choice (#781):
    // each follows the other, and Add goes the way both show.
    bool switchSaysIn() =>
        tester.widget<MoneyWaySwitch>(find.byType(MoneyWaySwitch)).moneyIn;
    expect(switchSaysIn(), isFalse);
    await tester.tap(find.byKey(const ValueKey('split-switch-way')));
    await tester.pumpAndSettle();
    expect(find.text('The total is money in.'), findsOneWidget);
    expect(switchSaysIn(), isTrue);
    await tester.tap(find.byKey(const ValueKey('money-out')));
    await tester.pumpAndSettle();
    expect(find.text('The total is money out.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('money-in')));
    await tester.pumpAndSettle();
    expect(find.text('The total is money in.'), findsOneWidget);
    // Add puts the parts' sum in Amount that way, and saves (#545).
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('entry-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    var d = (await tester.runAsync(() => db.loadLedger()))!;
    var row = checking(d).posted.firstWhere((r) => r.payee == 'Nomin');
    expect(row.amount, 13550000);
    await tester.runAsync(() => db.softDelete(row.txnId));
    await settle(tester);
    // The row stays open after an Add: closed, and opened afresh.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // A ₮37,500 shirt returned for ₮37,500 of groceries: 0, both ways.
    await startSplit();
    await tester.enterText(lineCategory(0), 'Groceries');
    await tester.enterText(lineAmount(0), '37500');
    await tester.enterText(lineCategory(1), 'Clothing');
    await tester.enterText(lineAmount(1), '-37500');
    await tester.pumpAndSettle();
    expect(
      find.text('The lines even out, so the account’s balance doesn’t change.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('split-switch-way')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('entry-submit')));
    await settle(tester);
    d = (await tester.runAsync(() => db.loadLedger()))!;
    row = checking(d).posted.firstWhere((r) => r.payee == 'Nomin');
    expect(row.kind, RowKind.split);
    expect(row.amount, 0);
    expect(row.splitLines.map((l) => (l.name, l.amount)), [
      ('Groceries', -3750000),
      ('Clothing', 3750000),
    ]);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a split shows its shares unrounded, then its memo; search '
      'finds it by a line', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final d = await db.loadLedger();
      int id(String name) => d.categories.firstWhere((c) => c.name == name).id;
      await db.postSplit(
        accountId: d.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'Emart',
        memo: 'birthday',
        splits: [
          (categoryId: id('Groceries'), amount: -9800050),
          (categoryId: id('Clothing'), amount: -3750000),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Groceries\u00A0₮98,000.50 · Clothing\u00A0₮37,500 · birthday'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Payee, memo, amount'),
      'cloth',
    );
    await tester.pumpAndSettle();
    expect(find.text('Emart'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a transfer says which way it goes before it is added', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      '→ Golomt Visa',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '640200');
    await tester.pump();
    expect(
      find.text('₮640,200.00 from TDB Checking to Golomt Visa'),
      findsOneWidget,
    );
    // Entered from the account the money lands in, Swap turns it around.
    await tester.tap(find.byKey(const ValueKey('transfer-swap')));
    await tester.pump();
    expect(
      find.text('₮640,200.00 from Golomt Visa to TDB Checking'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, '+640,200'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/entry_transfer.png'),
    );
    await drawing(tester, 'entry_transfer', after: const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('transfer-swap')));
    await tester.pump();
    expect(find.widgetWithText(TextField, '640,200'), findsOneWidget);

    // Swap before any amount still needs one.
    await tester.enterText(find.widgetWithText(TextField, '640,200'), '');
    await tester.tap(find.byKey(const ValueKey('transfer-swap')));
    await tester.pump();
    expect(find.text('From Golomt Visa to TDB Checking'), findsOneWidget);
    expect(find.text('Type a payee'), findsNothing); // transfers need none
    expect(find.text('Type an amount'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('Move to puts a row in another account, and undoes', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(payeeCell);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('move-to')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp), // the menu lives in the overlay
      matchesGoldenFile('goldens/move_to.png'),
    );
    await tapAndWait(tester, find.text('Cash wallet').last);
    expect(
      find.text(
        'Sakura Coffee moved to Cash wallet · uncleared there until it clears',
      ),
      findsOneWidget,
    );
    expect(payeeCell, findsNothing);

    // Show goes to where it went, with the row chosen.
    await tapAndWait(tester, find.text('Show'));
    expect(payeeCell, findsOneWidget);
    expect(find.text('Mark cleared'), findsOneWidget);
    expect(find.text('Show'), findsNothing);
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(payeeCell, findsOneWidget);
    await tester.tap(payeeCell);
    await tester.pumpAndSettle();
    expect(find.text('Mark uncleared'), findsOneWidget); // cleared, as before

    // Reconciled rows can't move.
    final salary = find.text('Altan Gadas LLC', skipOffstage: false);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-to')), findsNothing);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('the editor has Delete in its bottom right corner; a '
      'reconciled row\'s asks first (#776, #778)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Unitel'));
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    final delete = find.byKey(const ValueKey('editor-delete'));
    expect(delete, findsOneWidget);
    // Right of Save, under it.
    final save = find.byKey(const ValueKey('entry-submit'));
    expect(
      tester.getTopLeft(delete).dy,
      greaterThan(tester.getBottomLeft(save).dy),
    );
    expect(
      tester.getTopRight(delete).dx,
      greaterThan(tester.getTopLeft(save).dx),
    );
    await tapAndWait(tester, delete);
    expect(find.text('Unitel deleted'), findsOneWidget);
    expect(find.text('Unitel'), findsNothing);
    expect(delete, findsNothing);

    final salary = find.text('Altan Gadas LLC', skipOffstage: false);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry-submit')), findsOneWidget);
    // Reconciled: Delete… asks first which reconciles go (#778).
    expect(
      find.descendant(of: delete, matching: find.text('Delete…')),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  group('expected paycheck, or extra money? (owner, 2026-12-26)', () {
    Finder field(String hint) => find.widgetWithText(TextField, hint);
    late AppDatabase db;
    late int checking, pay;

    /// The demo ledger with one regular income, and none typed ahead.
    Future<void> open(WidgetTester tester, {bool two = false}) async {
      db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        checking = data.balanceSheetAccounts.first.id;
        await db.softDeleteMany([
          for (final r in data.registerFor(checking).scheduled) r.txnId,
        ]);
        Future<int> regular(String name, int amount) async =>
            (await db.savePaySchedule(
              accountId: checking,
              amount: amount,
              rule: PayRule.monthly,
              day1: 25,
              payee: name,
              today: DateTime(2026, 9, 16),
            )).after.id;
        pay = await regular('Altan Gadas', 200000000);
        if (two) await regular('Nomin', 90000000);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    Future<void> type(
      WidgetTester tester, {
      String date = '2026.09.24',
      String amount = '+2000000',
      String category = 'Income · Altan Gadas',
    }) async {
      await openEntry(tester);
      await tester.enterText(field('2026.09.16').first, date);
      await tester.enterText(field('New transaction — payee'), 'Altan Gadas');
      await tester.enterText(field('Category'), category);
      await tester.enterText(field('₮0.00'), amount);
      await tester.pumpAndSettle();
    }

    Future<List<(DateTime, int, int?)>> scheduled(WidgetTester tester) async =>
        [
          for (final r in (await tester.runAsync(
            db.loadLedger,
          ))!.registerFor(checking).scheduled)
            (r.date, r.amount, r.payScheduleId),
        ];

    testWidgets('the buttons take the place of Add; the paycheck takes its '
        'payday’s place, once; ⌘Z', (tester) async {
      await open(tester);
      await type(tester);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/income_ask.png'),
      );
      expect(
        find.text('Is this your expected paycheck, or extra money?'),
        findsOneWidget,
      );
      expect(find.text('Add'), findsNothing);
      expect(find.text('Cancel'), findsOneWidget);
      // Spending isn't asked about.
      await tester.enterText(field('Category'), 'Groceries');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(find.text('Add'), findsOneWidget);
      await tester.enterText(field('Category'), 'Income · Altan Gadas');
      await tester.pumpAndSettle();

      await tapAndWrite(tester, find.text('Expected paycheck, 09.25'));
      expect(find.text('This is your 09.25 paycheck'), findsOneWidget);
      expect(await scheduled(tester), [
        (DateTime(2026, 9, 24), 200000000, pay),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await scheduled(tester), [
        (DateTime(2026, 9, 25), 200000000, pay),
      ]);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('extra money: both stay, and it still says who it is from', (
      tester,
    ) async {
      await open(tester);
      await type(tester, amount: '+500000');
      await tapAndWrite(tester, find.text('Extra money'));
      expect(await scheduled(tester), [
        (DateTime(2026, 9, 24), 50000000, null),
        (DateTime(2026, 9, 25), 200000000, pay),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scheduled').first);
      await tester.pumpAndSettle();
      expect(find.text('Income · Altan Gadas'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('two incomes: a button for each, and only its own when '
        'Category names one', (tester) async {
      await open(tester, two: true);
      await type(tester, category: 'Income');
      expect(
        find.text('Expected paycheck from Altan Gadas, 09.25'),
        findsOneWidget,
      );
      expect(find.text('Expected paycheck from Nomin, 09.25'), findsOneWidget);
      await tester.enterText(field('Category'), 'Income · Nomin');
      await tester.pumpAndSettle();
      expect(find.text('Expected paycheck, 09.25'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('typed ahead with no payday left it could be: nothing is '
        'asked, and it says who it is from', (tester) async {
      await open(tester);
      await tester.runAsync(() async {
        for (final (day, payday) in [
          (DateTime(2026, 9, 24), DateTime(2026, 9, 25)),
          (DateTime(2026, 10, 22), DateTime(2026, 10, 23)),
        ]) {
          await db.takeAsPay(
            transactionId: await db.postSimple(
              accountId: checking,
              date: day,
              today: DateTime(2026, 9, 16),
              payee: 'Altan Gadas',
              counterAccountId: await db.incomeCategory(),
              amount: 200000000,
            ),
            accountId: checking,
            scheduleId: pay,
            today: DateTime(2026, 9, 16),
            payday: payday,
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await type(tester, date: '2026.10.05', amount: '+500000');
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      await tapAndWrite(tester, find.text('Add'));
      expect(
        await scheduled(tester),
        contains((DateTime(2026, 10, 5), 50000000, null)),
      );
      final data = (await tester.runAsync(db.loadLedger))!;
      final row = data
          .registerFor(checking)
          .scheduled
          .singleWhere((r) => r.amount == 50000000);
      expect(incomeFrom(data, row), pay);
      await tidy(tester, db);
    });

    testWidgets('a missing amount is said, not saved', (tester) async {
      await open(tester);
      await type(tester, amount: '');
      await tapAndWrite(tester, find.text('Extra money'));
      expect(await scheduled(tester), hasLength(1));
      expect(find.byKey(const ValueKey('income-ask')), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('typed before it was asked: asked on its row in Scheduled, '
        'and still after it is confirmed', (tester) async {
      await open(tester);
      await tester.runAsync(() async {
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 24),
          today: DateTime(2026, 9, 16),
          payee: 'Typed before',
          counterAccountId: await db.incomeCategory(),
          amount: 200000000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('income-ask')), findsOneWidget);
      await tester.tap(find.text('Confirm').first);
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.text('Confirm').last);
      expect(find.byKey(const ValueKey('income-ask')), findsOneWidget);
      await tapAndWrite(tester, find.text('Expected paycheck, 09.25'));
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(await scheduled(tester), [
        (DateTime(2026, 10, 23), 200000000, pay),
      ]);
      await tidy(tester, db);
    });
  });
}
