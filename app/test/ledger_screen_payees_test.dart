import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/payee_rules.dart'
    show PayeeMatch, PayeeSpelling;
import 'package:betterbudget/domain/sync.dart' show MadeHow;
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  group('payees', () {
    // Night, whatever an earlier test left showing.
    setUp(() => Mid.palette = Palette.of(defaultScheme, Brightness.dark));

    final popup = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast');

    Future<void> closePopup(WidgetTester tester) async {
      await tester.tap(
        find.descendant(of: popup, matching: find.byIcon(Icons.close_rounded)),
      );
      await tester.pumpAndSettle();
    }

    /// Unitel remembered under Utilities, by the popup's offer, and the
    /// Payees page open.
    Future<AppDatabase> withRule(WidgetTester tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Utilities'),
        ),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      await closePopup(tester);
      await tester.ensureVisible(find.text('Payees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payees'));
      await tester.pumpAndSettle();
      return db;
    }

    Future<int> accountId(
      WidgetTester tester,
      AppDatabase db,
      String name,
    ) async {
      final data = (await tester.runAsync(db.loadLedger))!;
      return data.accounts.values.singleWhere((a) => a.name == name).id;
    }

    Future<List<RegisterRow>> rowsOf(
      WidgetTester tester,
      AppDatabase db,
      bool Function(RegisterRow) where,
    ) async {
      final data = (await tester.runAsync(db.loadLedger))!;
      return checking(data).posted.where(where).toList();
    }

    testWidgets('the section is under Savings and says how a payee gets '
        'there', (tester) async {
      final db = await pumpLedger(tester);
      expect(
        tester.getTopLeft(find.text('Payees')).dy,
        greaterThan(tester.getTopLeft(find.text('Savings')).dy),
      );
      await tester.ensureVisible(find.text('Payees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payees'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payees-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('payee-add')), findsOneWidget);
      expect(find.byKey(const ValueKey('payee-delete')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('its Edit by keys and mouse: kept across pages, Enter in a '
        'list picks, an unchanged Save just closes', (tester) async {
      final db = await withRule(tester);
      final line = find.text('Unitel', findRichText: true);
      await tester.tap(line);
      await tester.pumpAndSettle();
      final words = find.byKey(const ValueKey('payee-words'));
      await tester.enterText(words, 'Unitel LLC');
      await tester.pumpAndSettle();

      // Another page and back: still open, as typed.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Payees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payees'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(words).controller!.text, 'Unitel LLC');

      // ⌘N doesn't throw it away: it says so.
      await chord(tester, LogicalKeyboardKey.keyN);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(words).controller!.text, 'Unitel LLC');
      expect(find.byKey(const ValueKey('payee-edit-new')), findsNothing);

      // Enter on an item in Category picks it.
      await tester.enterText(words, 'Unitel');
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      final phone = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Phone & internet'),
      );
      await reveal(tester, phone);
      await tester.pumpAndSettle();
      Focus.of(tester.element(phone)).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('payee-category')),
          matching: find.text('Phone & internet'),
        ),
        findsOneWidget,
      );
      // A click away from an open list closes the list, not the Edit.
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(1200, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);

      // Esc closes it; focus is back on its line.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        startsWith('payee-line-'),
      );

      // Opened and saved with nothing changed: no popup, no new undo.
      await tester.tap(line);
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect(find.text('Utilities remembered for next time'), findsNothing);
      final rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.categoryId, isNot(0));
      await tidy(tester, db);
    });

    testWidgets('a remembered payee is a line by its name, the row\'s own '
        'words', (tester) async {
      final db = await withRule(tester);
      expect(find.byKey(const ValueKey('payees-empty')), findsNothing);
      expect(find.text('Payee'), findsOneWidget);
      expect(find.text('Accounts'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      // As the row wrote it, not as it is kept for matching.
      expect(find.text('Unitel', findRichText: true), findsOneWidget);
      expect(find.text('Utilities'), findsOneWidget);
      final rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.words, 'unitel');
      expect(rule.name, 'Unitel');
      // Named as the row calls it (owner, 2026-11-18: every payee has one).
      expect(rule.shownAs, 'Unitel');
      expect(rule.anywhere, isFalse);
      expect(rule.accountIds, {await accountId(tester, db, 'TDB Checking')});
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/payees.png'),
      );
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('Delete stops it; rows already filed stay; undo and redo', (
      tester,
    ) async {
      final db = await withRule(tester);
      await tapAndWait(tester, find.byKey(const ValueKey('payee-delete')));
      expect(
        find.text('Deleted · Utilities no longer remembered for next time'),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('toast-detail'))).data,
        'Unitel',
      );
      expect(find.byKey(const ValueKey('payees-empty')), findsOneWidget);
      expect(await tester.runAsync(db.allPayeeRules), isEmpty);
      // Kept as deleted, so an import doesn't put Unitel back by itself.
      final gone = (await tester.runAsync(
        () => db.allPayeeRules(deletedToo: true),
      ))!;
      expect(gone.single.deleted, isTrue);
      // The row filed when it was remembered stays where it is.
      final unitel = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(unitel.first.categoryLabel, 'Utilities');
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), hasLength(1));
      expect(find.byKey(const ValueKey('payee-delete')), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), isEmpty);
      await tidy(tester, db);
    });

    testWidgets('its Edit: words anywhere, another category, and the popup '
        'offers to file the rows still waiting', (tester) async {
      final db = await withRule(tester);
      late int waiting;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final account = data.accounts.values.singleWhere(
          (a) => a.name == 'TDB Checking',
        );
        waiting = await db.createCategory('Not categorized');
        // One with the word after a number, one with it only in the
        // bank's description.
        await db.postSimple(
          accountId: account.id,
          date: DateTime(2026, 9, 12),
          today: DateTime(2026, 9, 16),
          payee: 'POS 12345678: UNI SHOP',
          counterAccountId: waiting,
          amount: -1500,
        );
        await db.postSimple(
          accountId: account.id,
          date: DateTime(2026, 9, 13),
          today: DateTime(2026, 9, 16),
          payee: 'QPay',
          memo: 'QPAY*UNI MART 0412',
          counterAccountId: waiting,
          amount: -2500,
        );
        // Last year's: not this period, so not filed (owner, 2026-10-26).
        await db.postSimple(
          accountId: account.id,
          date: DateTime(2025, 3, 4),
          today: DateTime(2026, 9, 16),
          payee: 'UNI SHOP',
          counterAccountId: waiting,
          amount: -900,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      // As it is: one row starts with Unitel, in the category chosen. Its
      // one spelling says so on its own line, too.
      expect(
        find.text('1 row so far is written this way · 1 already in Utilities'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('payee-how')),
          matching: find.text('starts with'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('payee-rows'))).data,
        '1 row',
      );
      // Another name, so rows that show "Unitel" don't fit by their name.
      await tester.enterText(find.byKey(const ValueKey('payee-name')), 'Uni');
      await tester.enterText(find.byKey(const ValueKey('payee-words')), 'UNI');
      await tester.pumpAndSettle();
      // Last year's UNI SHOP fits, and stays where it is.
      expect(
        find.text(
          '2 rows so far are written this way · 1 more in Not categorized '
          'stays there · 1 already in Utilities',
        ),
        findsOneWidget,
      );
      // Two ways of writing it are found: both are said under the spelling,
      // so a short word that takes in another shop shows it (#488).
      String note() =>
          tester.widget<Text>(find.byKey(const ValueKey('payee-note-0'))).data!;
      expect(note(), startsWith('Its rows are written 2 ways: '));
      expect(note(), contains('«Unitel»'));
      expect(note(), contains('«UNI SHOP»'));
      // Contains would take two more, from the middle and the memo.
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('payee-note-1'))).data,
        '2 more have «UNI» further in. Contains would take them.',
      );
      // "contains" finds it in the middle of the bank's words and in the
      // memo; the spelling's own count follows.
      await tester.tap(find.byKey(const ValueKey('payee-how')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-how-contains')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '4 rows so far are written this way · 2 still in Not categorized · '
          '1 more in Not categorized stays there · 1 already in Utilities',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('payee-rows'))).data,
        '4 rows',
      );
      // The memo's words stand for a row only the memo has them in, and
      // a word with a digit (a terminal, a reference) is left out.
      expect(note(), startsWith('Its rows are written 4 ways: '));
      expect(note(), contains('«QPAY*UNI MART»'));
      expect(note(), endsWith(' and 1 more'));
      // "is exactly" finds none: no row's payee is just UNI.
      await tester.tap(find.byKey(const ValueKey('payee-how')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-how-exactly')));
      await tester.pumpAndSettle();
      expect(find.text('No row is written this way yet'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('payee-rows'))).data,
        'no row yet',
      );
      // And why: the rows start with the words, where starts with looks.
      expect(
        note(),
        'No row is just «UNI», but 2 start with it. '
        'Starts with would take them.',
      );
      // Rows written one way only: no line.
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'Unitel',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-note-0')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('payee-words')), 'UNI');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-how')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-how-contains')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      final phone = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Phone & internet'),
      );
      await reveal(tester, phone);
      await tester.pumpAndSettle();
      await tester.tap(phone);
      await tester.pumpAndSettle();
      // The Unitel row in Utilities is said, and never moved.
      expect(
        find.text(
          '4 rows so far are written this way · 2 still in Not categorized · '
          '1 more in Not categorized stays there · 1 in another category',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('payee-example')), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect(
        find.text('Phone & internet remembered for next time'),
        findsOneWidget,
      );
      expect(find.text('Uni'), findsWidgets);
      var rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.words, 'uni');
      expect(rule.name, 'UNI');
      expect(rule.anywhere, isTrue);
      expect(find.text('File the 2 still in Not categorized'), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      expect(find.text('2 rows filed under Phone & internet'), findsOneWidget);
      var filed = await rowsOf(
        tester,
        db,
        (r) => r.txnPayee == 'POS 12345678: UNI SHOP' || r.txnPayee == 'QPay',
      );
      expect(filed.map((r) => r.categoryLabel), [
        'Phone & internet',
        'Phone & internet',
      ]);
      expect(
        (await rowsOf(
          tester,
          db,
          (r) => r.txnPayee == 'Unitel',
        )).first.categoryLabel,
        'Utilities',
      );
      // One undo takes the rows back and leaves the payee as saved.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      filed = await rowsOf(
        tester,
        db,
        (r) => r.txnPayee == 'POS 12345678: UNI SHOP' || r.txnPayee == 'QPay',
      );
      expect(filed.every((r) => r.categoryId == waiting), isTrue);
      rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.anywhere, isTrue);
      // The next undo takes back the change itself.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.words, 'unitel');
      expect(rule.anywhere, isFalse);
      await tidy(tester, db);
    });

    testWidgets('a payee takes a name and another spelling; rows already in '
        'show the name only when asked, with undo (#117)', (tester) async {
      final db = await withRule(tester);
      // One row of it from a bank file, beside the one typed by hand.
      final checkingId = await accountId(tester, db, 'TDB Checking');
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        await db.postSimple(
          accountId: checkingId,
          date: DateTime(2026, 9, 10),
          today: DateTime(2026, 9, 16),
          payee: 'UNITEL 0412 UB',
          counterAccountId: data.categories
              .firstWhere((c) => c.name == 'Utilities')
              .id,
          amount: -30000,
          how: MadeHow.imported,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      // A payee saved before names were required has none.
      await tester.runAsync(() async {
        final rule = (await db.allPayeeRules()).single;
        await db.putPayeeRule(rule.copyWith(shownAs: ''));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('starts with «Unitel»', findRichText: true));
      await tester.pumpAndSettle();
      // No name yet: the row reads the same as the bank sends it.
      final shows = find.byKey(const ValueKey('payee-example'));
      expect(
        find.descendant(
          of: shows,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Text && (w.data ?? '').toLowerCase().startsWith('unitel'),
          ),
        ),
        findsOneWidget,
      );
      // Nothing to offer for a payee with no name.
      expect(find.byKey(const ValueKey('payee-show-name')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('payee-name')),
        'Unitel Mobile',
      );
      await tester.pumpAndSettle();
      // The ledger's row shows the name, the bank's words under it.
      expect(
        find.descendant(of: shows, matching: find.text('Unitel Mobile')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: shows,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Text &&
                w.data != 'Unitel Mobile' &&
                (w.data ?? '').toLowerCase().startsWith('unitel'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('payee-bank-row')),
          matching: find.text('Unitel Mobile'),
        ),
        findsNothing,
      );
      // Another spelling on the empty line: a new empty line follows it.
      expect(find.byKey(const ValueKey('payee-words-2')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('payee-words-1')),
        'Юнител',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-words-2')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('payee-rows-1'))).data,
        'no row yet',
      );
      // One typed by mistake comes off by its x.
      await tester.enterText(
        find.byKey(const ValueKey('payee-words-2')),
        'Oops',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-remove-2')));
      await tester.pumpAndSettle();
      expect(find.text('Oops'), findsNothing);
      expect(find.byKey(const ValueKey('payee-words-3')), findsNothing);

      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      var rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.shownAs, 'Unitel Mobile');
      expect(rule.spellings, const [
        PayeeSpelling(PayeeMatch.starts, 'Unitel'),
        PayeeSpelling(PayeeMatch.contains, 'Юнител'),
      ]);
      // Its line: the name, then how the bank writes it.
      expect(
        find.text('Unitel Mobile   Unitel · Юнител', findRichText: true),
        findsOneWidget,
      );
      // Save renamed nothing: it offers, for the row from the bank file.
      // The one typed by hand says what the person wrote, and isn't counted.
      Future<List<RegisterRow>> bankRows() =>
          rowsOf(tester, db, (r) => r.txnPayee == 'UNITEL 0412 UB');
      expect(await bankRows(), hasLength(1));
      expect(
        find.text('Show «Unitel Mobile» on the 1 row already in'),
        findsOneWidget,
      );
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      expect(find.text('1 row now shows «Unitel Mobile»'), findsOneWidget);
      var shown = await rowsOf(
        tester,
        db,
        (r) => r.txnPayee == 'Unitel Mobile',
      );
      expect(shown, hasLength(1));
      expect(shown.single.memo, 'UNITEL 0412 UB');
      expect(shown.single.categoryLabel, 'Utilities');
      expect(await bankRows(), isEmpty);
      expect(
        await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel'),
        hasLength(1),
      );
      // One undo: the row under the bank's words again, the payee as saved.
      await closePopup(tester);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await bankRows(), hasLength(1));
      rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.shownAs, 'Unitel Mobile');
      // The popup is gone; the offer is in the payee's Edit while there is
      // a row for it, and not once there is none.
      await tester.tap(
        find.text('Unitel Mobile   Unitel · Юнител', findRichText: true),
      );
      await tester.pumpAndSettle();
      final offer = find.byKey(const ValueKey('payee-show-name'));
      expect(
        find.descendant(
          of: offer,
          matching: find.text('Show «Unitel Mobile» on the 1 row already in'),
        ),
        findsOneWidget,
      );
      await tapAndWait(tester, offer);
      shown = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel Mobile');
      expect(shown.single.memo, 'UNITEL 0412 UB');
      expect(offer, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await bankRows(), hasLength(1));
      // The next undo: the payee as it was, one spelling and no name.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.shownAs, isEmpty);
      expect(rule.spellings, const [
        PayeeSpelling(PayeeMatch.starts, 'Unitel'),
      ]);
      expect(
        find.text('starts with «Unitel»', findRichText: true),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('Add a payee: Save says what is missing, then a payee on a '
        'chosen account is listed', (tester) async {
      final db = await withRule(tester);
      final checkingId = await accountId(tester, db, 'TDB Checking');
      await tester.tap(find.byKey(const ValueKey('payee-add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      // Nothing is filled in: no account, no category.
      expect(find.text('Pick an account'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payee-save')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Type a name · Type how the bank writes it · Pick an account · '
          'Pick a category',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('payee-name')),
        'Sakura',
      );
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'Sakura',
      );
      await tester.pumpAndSettle();
      // Nothing counts until an account is picked, and it says so, once:
      // on the button, and in the red line, not again in grey.
      expect(find.text('Pick an account'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payee-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('payee-account-$checkingId')));
      await tester.pumpAndSettle();
      expect(
        find.text('1 row so far is written this way · 1 in another category'),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // Esc closed the dropdown, not the Edit.
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      // Typed, not scrolled to: the list opens with the cursor in its box.
      final find_ = find.byKey(const ValueKey('menu-find'));
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: find_, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasPrimaryFocus,
        isTrue,
      );
      await tester.enterText(find_, 'din');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Dining out'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('1 row so far is written this way · 1 already in Dining out'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/payees_edit.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(find.text('Dining out remembered for next time'), findsOneWidget);
      // Nothing waits, so nothing is offered.
      expect(find.byKey(const ValueKey('toast-more')), findsNothing);
      // Listed by its name.
      expect(find.text('Sakura'), findsWidgets);
      final rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules, hasLength(2));
      final sakura = rules.singleWhere((r) => r.words == 'sakura');
      expect(sakura.accountIds, {checkingId});
      // The same words again on that account aren't saved.
      await tester.tap(find.byKey(const ValueKey('payee-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payee-name')),
        'Sakura',
      );
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'SAKURA',
      );
      await tester.tap(find.byKey(const ValueKey('payee-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('payee-account-$checkingId')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      // Scrolled to this time: under the box, the line is below the fold.
      final diningOut = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Dining out'),
      );
      await tester.ensureVisible(diningOut);
      await tester.pumpAndSettle();
      await tester.tap(diningOut);
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(
        find.text('«Sakura» is already in the list, with Dining out'),
        findsOneWidget,
      );
      // The Edit stays, with what was typed.
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      expect(find.text('SAKURA'), findsOneWidget);
      expect(await tester.runAsync(db.allPayeeRules), hasLength(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('a payee can be money moved to another account: its list '
        'offers the others, not its own, and Save says so (#117)', (
      tester,
    ) async {
      final db = await withRule(tester);
      final checkingId = await accountId(tester, db, 'TDB Checking');
      final savingsId = await accountId(tester, db, 'Khan Savings');
      await tester.tap(find.byKey(const ValueKey('payee-add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payee-name')),
        'Savings',
      );
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'TO KHAN',
      );
      await tester.tap(find.byKey(const ValueKey('payee-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('payee-account-$checkingId')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      Finder choice(String label) => find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text(label),
      );
      expect(choice('→ Khan Savings'), findsOneWidget);
      expect(choice('→ Cash wallet'), findsOneWidget);
      // Not the account the payee is on.
      expect(choice('→ TDB Checking'), findsNothing);
      // After every category, as in the entry row's list.
      await tester.ensureVisible(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      await tester.tap(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('payee-category')),
          matching: find.text('→ Khan Savings'),
        ),
        findsOneWidget,
      );
      await tapAndWait(tester, find.byKey(const ValueKey('payee-save')));
      expect(
        find.text('Transfers with Khan Savings remembered for next time'),
        findsOneWidget,
      );
      final rule = (await tester.runAsync(db.allPayeeRules))!
          .singleWhere((r) => r.words == 'to khan');
      expect(rule.categoryId, savingsId);
      // Ticking the account it moves to as one it's on lets the pick go.
      expect(rule.shownAs, 'Savings');
      await tester.tap(find.text('Savings   TO KHAN'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('payee-account-$savingsId')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('payee-category')),
          matching: find.text('Pick a category'),
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('remembered again under another category from a row, the '
        'payee is changed, not doubled', (tester) async {
      final db = await withRule(tester);
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final phone = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Phone & internet'),
      );
      await reveal(tester, phone);
      await tester.pumpAndSettle();
      await tapAndWait(tester, phone);
      expect(find.byKey(const ValueKey('toast-more')), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      var rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules, hasLength(1));
      final data = (await tester.runAsync(db.loadLedger))!;
      expect(data.accounts[rules.single.categoryId]!.name, 'Phone & internet');
      await closePopup(tester);
      // Filed where a payee is already remembered: nothing to offer. (The
      // row may still be the chosen one, with its buttons out.)
      if (find.text('Categorize').evaluate().isEmpty) {
        await tester.tap(find.text('Unitel'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await reveal(tester, phone);
      await tester.pumpAndSettle();
      await tapAndWait(tester, phone);
      expect(find.byKey(const ValueKey('toast-more')), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(data.accounts[rules.single.categoryId]!.name, 'Utilities');
      await tidy(tester, db);
    });

    testWidgets('Enter saves after a dropdown pick; Esc closes the dropdown '
        'first', (tester) async {
      final db = await withRule(tester);
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      final household = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Household'),
      );
      await reveal(tester, household);
      await tester.pumpAndSettle();
      await tester.tap(household);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payee-name')),
        'Unitel',
      );
      await tester.pumpAndSettle();
      // Back on the list's chip, as after the pick: Enter there saves.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await settle(tester);
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect(find.text('Household remembered for next time'), findsOneWidget);
      await tidy(tester, db);
    });

    /// The key of the nearest keyed widget around what has the keys.
    String? focusedKey() {
      String? found;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        final k = e.widget.key;
        if (k is ValueKey<String>) {
          found = k.value;
          return false;
        }
        return true;
      });
      return found;
    }

    testWidgets('Tab goes round a payee\'s Edit and stays in it, Delete '
        'last (#284)', (tester) async {
      final db = await withRule(tester);
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      expect(focusedKey(), 'payee-name');
      final seen = <String?>[];
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        seen.add(focusedKey());
      }
      expect(seen, [
        // Its one spelling: how, the words, its x.
        'payee-how',
        'payee-words',
        'payee-remove',
        // The empty line for the next: nothing to remove.
        'payee-how-1',
        'payee-words-1',
        'payee-accounts',
        'payee-category',
        'payee-cancel',
        'payee-save',
        'payee-edit-delete',
        // Round again, not into the lines below.
        'payee-name',
        'payee-how',
      ]);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(focusedKey(), 'payee-name');
      // Shift+Tab from the name goes round backwards, to Delete, the last.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(focusedKey(), 'payee-edit-delete');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focusedKey(), 'payee-name');
      // By keys alone: Category, Space opens it, Enter picks, and Tab goes
      // on to the buttons. Enter on a button presses it: Cancel throws the
      // change away.
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'Unitel LLC',
      );
      await tester.pumpAndSettle();
      while (focusedKey() != 'payee-category') {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsWidgets);
      // The cursor is in the list's box: Enter there takes the first line.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(focusedKey(), 'payee-category');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      // The first line isn't Unitel's category: the button that shows its
      // row in that one is next (#135), then Cancel.
      expect(focusedKey(), 'payee-show-elsewhere');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focusedKey(), 'payee-cancel');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await settle(tester);
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect((await tester.runAsync(db.allPayeeRules))!.single.words, 'unitel');
      await tidy(tester, db);
    });

    testWidgets('the box at the foot of a row\'s Category list: the row '
        'filed and the payee remembered, in one undo (#117)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final box = find.byKey(const ValueKey('menu-remember'));
      await reveal(tester, box);
      await tester.pumpAndSettle();
      await tester.tap(box);
      await tester.pumpAndSettle();
      // Ticked, and the list still open.
      expect(
        find.descendant(
          of: box,
          matching: find.byIcon(Icons.check_box_rounded),
        ),
        findsOneWidget,
      );
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Utilities'),
        ),
      );
      expect(
        find.textContaining('Utilities remembered for next time'),
        findsOneWidget,
      );
      expect(find.text('Filed under Utilities'), findsNothing);
      final rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules.single.words, 'unitel');
      final utilities = (await tester.runAsync(db.loadLedger))!.accounts.values
          .singleWhere((a) => a.name == 'Utilities')
          .id;
      expect(rules.single.categoryId, utilities);
      final unitel = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(unitel.every((r) => r.categoryId == utilities), isTrue);

      // One ⌘Z: the payee forgotten and the row back where it was.
      await closePopup(tester);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), isEmpty);
      final back = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(back.any((r) => r.categoryId == utilities), isFalse);
      // And redo puts both back.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), hasLength(1));
      final again = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(again.every((r) => r.categoryId == utilities), isTrue);

      // Opened again, the box starts unticked: a plain pick is a plain pick.
      if (find.text('Categorize').evaluate().isEmpty) {
        await tester.tap(find.text('Unitel').first);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await reveal(tester, box);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: box,
          matching: find.byIcon(Icons.check_box_outline_blank_rounded),
        ),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('the box under a row is a Tab stop: Space ticks it, Enter '
        'saves the row (#284)', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Gobi',
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Clothing',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.controller?.text.isEmpty == true &&
              (w.decoration?.hintText ?? '').contains('0'),
        ),
        '120000',
      );
      await tester.pumpAndSettle();
      // From the amount, Tab reaches the box.
      for (var i = 0; i < 4 && focusedKey() != 'remember-line'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(focusedKey(), 'remember-line');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      final box = find.descendant(
        of: find.byKey(const ValueKey('remember-line')),
        matching: find.byIcon(Icons.check_box_rounded),
      );
      expect(box, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await settle(tester);
      expect(
        find.text('Gobi added · Clothing remembered for next time'),
        findsOneWidget,
      );
      expect((await tester.runAsync(db.allPayeeRules))!.single.words, 'gobi');
      await tidy(tester, db);
    });

    testWidgets('the box under a new row remembers the category for the '
        'payee, in one undo with the row', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      // No payee yet: nothing to remember.
      expect(find.byKey(const ValueKey('remember-line')), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Gobi',
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Clothing',
      );
      await tester.pumpAndSettle();
      // Tab out of the category field: its suggestions were over the box.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('remember-line')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('remember-line')));
      await tester.pumpAndSettle();
      // The amount field is the empty one whose hint is a zero.
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.controller?.text.isEmpty == true &&
              (w.decoration?.hintText ?? '').contains('0'),
        ),
        '120000',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await settle(tester);
      expect(
        find.text('Gobi added · Clothing remembered for next time'),
        findsOneWidget,
      );
      var rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules.single.words, 'gobi');
      expect(rules.single.accountIds, {
        await accountId(tester, db, 'TDB Checking'),
      });
      expect(
        await rowsOf(tester, db, (r) => r.txnPayee == 'Gobi'),
        hasLength(1),
      );
      // Leave the row (⌘Z there undoes typing), then undo from the register:
      // one undo for the row and what was remembered.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), isEmpty);
      expect(await rowsOf(tester, db, (r) => r.txnPayee == 'Gobi'), isEmpty);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), hasLength(1));
      expect(
        await rowsOf(tester, db, (r) => r.txnPayee == 'Gobi'),
        hasLength(1),
      );
      await tidy(tester, db);
    });

    testWidgets('cash is counted: the sentence says the numbers, the '
        'difference goes to Not categorized, and one Undo takes it back '
        '(#119)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Cash wallet'));
      await tester.pumpAndSettle();
      // Nothing clears cash: no Uncleared tab, no Cleared line; a count.
      expect(find.text('Uncleared'), findsNothing);
      expect(find.byKey(const ValueKey('count-last')), findsNothing);
      final data = (await tester.runAsync(db.loadLedger))!;
      final wallet = data.balanceSheetAccounts.firstWhere(
        (a) => a.name == 'Cash wallet',
      );
      final held = data.balanceOf(wallet.id);
      await tester.tap(find.byKey(const ValueKey('count')));
      await tester.pumpAndSettle();
      expect(find.text('Count the cash'), findsOneWidget);
      await drawing(tester, 'count_cash');
      // Save with nothing typed says what's missing.
      await tester.tap(find.byKey(const ValueKey('count-save')));
      await tester.pumpAndSettle();
      expect(find.text('Type how much cash you counted'), findsOneWidget);
      final counted = held - 1700000;
      await tester.enterText(
        find.byKey(const ValueKey('count-counted')),
        '${counted ~/ 100}',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('count-sentence')), findsOneWidget);
      expect(find.text('₮17,000 less than the rows'), findsOneWidget);
      expect(
        find.text('Put −₮17,000 in Not categorized and save the count'),
        findsOneWidget,
      );
      await tapAndWait(tester, find.byKey(const ValueKey('count-save')));
      expect(
        find.text('Cash wallet counted · −₮17,000 to Not categorized'),
        findsOneWidget,
      );
      // The header says the count; the register has its row.
      expect(find.byKey(const ValueKey('count-last')), findsOneWidget);
      expect(find.text('Cash count'), findsOneWidget);
      var now = (await tester.runAsync(db.loadLedger))!;
      expect(now.balanceOf(wallet.id), counted);
      // One Undo: the count is gone, the balance as it was.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      now = (await tester.runAsync(db.loadLedger))!;
      expect(now.balanceOf(wallet.id), held);
      expect(find.byKey(const ValueKey('count-last')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('the box under a transfer row remembers the payee as money '
        'moved to that account (#117, #516)', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'ATM 0042',
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        '→ Cash wallet',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('remember-line')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('remember-line')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.controller?.text.isEmpty == true &&
              (w.decoration?.hintText ?? '').contains('0'),
        ),
        '100000',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await settle(tester);
      expect(
        find.textContaining(
          'Transfers with Cash wallet remembered for next time',
        ),
        findsOneWidget,
      );
      final rule = (await tester.runAsync(db.allPayeeRules))!.single;
      expect(rule.categoryId, await accountId(tester, db, 'Cash wallet'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('the box in a row’s Edit; not offered once it is remembered '
        'so', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Sakura Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('remember-line')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('remember-line')));
      await tester.pumpAndSettle();
      // The write starts from the click: inside real time, as a row's Enter.
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await settle(tester);
      expect(
        find.text('Changes saved · Dining out remembered for next time'),
        findsOneWidget,
      );
      final rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules.single.words, 'sakura coffee');
      // Remembered so already: the box isn't offered again. (The row may
      // still be the chosen one, with its buttons out.)
      await closePopup(tester);
      if (find.text('Edit').evaluate().isEmpty) {
        await tester.tap(find.text('Sakura Coffee'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('remember-line')), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('Esc and a click away close the Edit without saving', (
      tester,
    ) async {
      final db = await withRule(tester);
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('payee-words')),
        'Something else',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect(find.text('Unitel', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      // Below the list, on the page.
      await tester.tapAt(const Offset(800, 860));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsNothing);
      expect((await tester.runAsync(db.allPayeeRules))!.single.words, 'unitel');
      await tidy(tester, db);
    });

    testWidgets('the rows in another category open in the Ledger from the '
        'payee\'s card, and the Edit waits on the page (#135)', (tester) async {
      final db = await withRule(tester);
      await tester.tap(find.text('Unitel', findRichText: true));
      await tester.pumpAndSettle();
      // In the category chosen: nothing to show.
      expect(find.byKey(const ValueKey('payee-show-elsewhere')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('payee-category')));
      await tester.pumpAndSettle();
      final phone = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Phone & internet'),
      );
      await reveal(tester, phone);
      await tester.pumpAndSettle();
      await tester.tap(phone);
      await tester.pumpAndSettle();
      expect(find.text('Show the 1 in another category'), findsOneWidget);
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('payee-show-elsewhere')),
      );
      expect(find.byKey(const ValueKey('rows-chip')), findsOneWidget);
      expect(
        find.text('«Unitel» rows not in Phone & internet'),
        findsOneWidget,
      );
      expect(find.text('Unitel'), findsWidgets);
      expect(find.text('Sakura Coffee'), findsNothing);
      // Esc takes the chip off: every row again.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rows-chip')), findsNothing);
      expect(find.text('Sakura Coffee'), findsWidgets);
      // Back on Payees, the Edit holds what was picked.
      await tester.ensureVisible(find.text('Payees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Payees'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payee-editor')), findsOneWidget);
      expect(find.text('Show the 1 in another category'), findsOneWidget);
      await tidy(tester, db);
    });
  });
}
