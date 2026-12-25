import 'package:betterbudget/domain/budget.dart'
    show BudgetKeys, Importance, importanceOf;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/ui/entry_row.dart' show Calendar;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('the category lists offer only the row’s currency: Categorize '
      'on a saved row and the list in the entry row', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final tdb = (await db.loadLedger()).balanceSheetAccounts.first.id;
      final afcu = await db.createAccount(
        name: 'AFCU Checking',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      final insurance = await db.createCategory(
        'Car insurance',
        currency: Currency.usd,
      );
      await db.createCategory('Not categorized');
      await db.postSimple(
        accountId: afcu,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'State Farm',
        counterAccountId: insurance,
        amount: -12000,
      );
      // Filed under the dollar category before now, from tugrik.
      await db.postSimple(
        accountId: tdb,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        payee: 'Mixed up',
        counterAccountId: insurance,
        amount: -30000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    Future<List<String>> offeredFor(String payee) async {
      await tester.tap(find.text(payee));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final names = [
        for (final b in tester.widgetList<MenuItemButton>(
          find.byType(MenuItemButton),
        ))
          (b.child! as Text).data!,
      ];
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      return names;
    }

    // A tugrik row: the tugrik categories, Income and Not categorized.
    var names = await offeredFor('Sakura Coffee');
    expect(names, containsAll(['Groceries', 'Income', 'Not categorized']));
    expect(names, isNot(contains('Car insurance')));
    // The row that's already under the dollar one still shows where it is.
    expect(await offeredFor('Mixed up'), contains('Car insurance'));

    // Typing a new tugrik row: the dollar category isn't in the list.
    await openEntry(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Category'), 'insur');
    await tester.pumpAndSettle();
    expect(find.text('+ New category “insur”'), findsOneWidget);
    // Only the "Mixed up" row's chip: not a choice in the list.
    expect(find.text('Car insurance'), findsOneWidget);
    // Esc closes the list first, then the row (#548).
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('+ New category “insur”'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // A dollar row: the dollar category, and none of the tugrik ones.
    await tester.tap(find.text('AFCU Checking').first);
    await tester.pumpAndSettle();
    names = await offeredFor('State Farm');
    expect(names, containsAll(['Car insurance', 'Income', 'Not categorized']));
    expect(names, isNot(contains('Groceries')));
    await openEntry(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Category'), 'insur');
    await tester.pumpAndSettle();
    expect(find.text('Car insurance'), findsNWidgets(2)); // the chip, the list
    await tidy(tester, db);
  });

  group('categories', () {
    testWidgets('How important is it? starts on Must have, and New category '
        'and Edit save it, with Undo (#901)', (tester) async {
      final db = await pumpLedger(tester);
      Future<Importance?> now() async {
        final data = (await tester.runAsync(db.loadLedger))!;
        final c = data.categories.where((c) => c.name == 'Coffee').firstOrNull;
        return c == null ? null : importanceOf(data, c.id);
      }

      Future<void> tap(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await settle(tester);
      }

      const means = 'When money is short, take from this one first.';
      final tdb = (await tester.runAsync(db.loadLedger))!.balanceSheetAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await openBudget(tester);
      await tap('add-category');
      await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Coffee');
      await tester.pumpAndSettle();
      expect(find.text('How important is it?'), findsOneWidget);
      expect(find.text(means), findsNothing);
      await tap('plan-importance-canWait');
      expect(find.text(means), findsOneWidget);
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await tap('new-category-add');
      expect(await now(), Importance.canWait);

      await reveal(tester, find.text('Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      // Edit opens on what it is.
      await shown(tester, find.byKey(const ValueKey('edit-save')));
      await tester.pumpAndSettle();
      expect(find.text(means), findsOneWidget);
      await tap('plan-importance-important');
      await tap('edit-save');
      expect(await now(), Importance.important);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await now(), Importance.canWait);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await now(), isNull);

      // An archived one comes back as the window shows it, not as it was.
      late int gifts;
      await tester.runAsync(() async {
        gifts = (await db.loadLedger()).categories
            .firstWhere((c) => c.name == 'Gifts')
            .id;
        await db.setPreference(BudgetKeys.importance(gifts), 'canWait');
        await db.setArchived(gifts, true);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      await tap('add-category');
      await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Gifts');
      await tester.pumpAndSettle();
      await tap('new-category-add');
      final data = (await tester.runAsync(db.loadLedger))!;
      expect(data.accounts[gifts]!.archived, isFalse);
      expect(importanceOf(data, gifts), Importance.mustHave);
      await tidy(tester, db);
    });

    testWidgets('the Budget screen lists categories with how they are used', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      // Income isn't a category in the list: the Income tab says the
      // period's income.
      expect(find.byKey(const ValueKey('income-line')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('income-line')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('budget-tab-spending')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Coffee');
      await tester.pumpAndSettle();
      // The window is over the screen, so the picture is the whole app.
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/budget_categories.png'),
      );
      // Enter with no Paid from yet says so, and opens the list (#180).
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(
        find.text(
          'Choose the account it’s paid from. Any account in its currency '
          'can still pay it.',
        ),
        findsOneWidget,
      );
      final tdb = (await tester.runAsync(db.loadLedger))!.balanceSheetAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await tester.tap(find.byKey(ValueKey('money-account-$tdb')));
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byKey(const ValueKey('edit-name')));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      // Added from the window, which closes: everything was set in it, so
      // nothing opens under the row.
      expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
      expect(find.byKey(const ValueKey('edit-name')), findsNothing);
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsOneWidget);
      // The same name again says so while it's typed, and Add opens the
      // one there is.
      await tester.tap(find.byKey(const ValueKey('add-category')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('edit-name')), 'coffee');
      await tester.pumpAndSettle();
      expect(
        find.text('Coffee is already a category. Add opens it.'),
        findsOneWidget,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('edit-name')))
            .controller!
            .text,
        'Coffee',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Its menu, from a right-click or ⋯, is Edit, Move money (a click on a
      // gold amount assigns instead, #856) and Delete.
      await reveal(tester, find.text('Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(3));
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Move money'), findsOneWidget);
      expect(find.text('Delete…'), findsOneWidget);
      await tester.tapAt(const Offset(700, 20));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);

      // A double-click opens Edit with the name selected: typing renames.
      expect(find.byKey(const ValueKey('edit-name')), findsNothing);
      await tester.tap(find.text('Coffee'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Coffee'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        'Coffee & tea',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byKey(const ValueKey('edit-name')), findsNothing);
      expect(find.text('Coffee & tea'), findsOneWidget);
      expect(find.text('Renamed Coffee to Coffee & tea'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await tester.pumpAndSettle();

      // A second double-click on the open row closes Edit. So does Esc,
      // after a click on a choice in it or on the page outside it.
      final coffee = (await tester.runAsync(db.loadLedger))!.categories
          .firstWhere((c) => c.name == 'Coffee & tea')
          .id;
      final row = find.byKey(ValueKey('category-$coffee'));
      final edit = find.byKey(ValueKey('category-editor-$coffee'));
      Future<void> doubleClick() async {
        // Edit, taller with its type cards, can leave the row scrolled away.
        await reveal(tester, row);
        await tester.pumpAndSettle();
        // On its name: with the sections' margin (#482) the row's middle
        // is its Assigned, where a click types an amount.
        final at = tester.getTopLeft(row) + const Offset(60, 20);
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(at);
        await tester.pumpAndSettle();
      }

      await doubleClick();
      expect(edit, findsOneWidget);
      await doubleClick();
      expect(edit, findsNothing);
      // Esc straight after opening, with nothing clicked or typed.
      await doubleClick();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(edit, findsNothing);
      await doubleClick();
      await shown(tester, find.byKey(const ValueKey('plan-type-bill')));
      await tester.tap(find.byKey(const ValueKey('plan-type-bill')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(edit, findsNothing);
      await doubleClick();
      await tester.tap(find.byKey(const ValueKey('period-title')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(edit, findsNothing);

      // Archive, in Edit: out of the list, into Archived, and back.
      await editCategory(tester, 'Coffee & tea');
      await tester.tap(find.byKey(const ValueKey('edit-archive')));
      await settle(tester);
      expect(find.text('Coffee & tea'), findsNothing);
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await reveal(
        tester,
        find.byKey(const ValueKey('show-archived-categories')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('show-archived-categories')));
      await tester.pumpAndSettle();
      expect(find.text('Coffee & tea'), findsOneWidget);
      // Under the key card the list runs past the window: scrolled to.
      await reveal(tester, find.text('Show in menus'));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text('Show in menus'));
      expect(
        find.byKey(const ValueKey('show-archived-categories')),
        findsNothing,
      );
      expect(find.text('Coffee & tea'), findsOneWidget);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('deleting a category whose rows are all deleted asks nothing', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // As after deleting the account its rows were in.
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final dining = data.categories
            .firstWhere((c) => c.name == 'Dining out')
            .id;
        await db.softDeleteMany([
          for (final a in data.openAccounts)
            for (final r in [
              ...data.registerFor(a.id).posted,
              ...data.registerFor(a.id).scheduled,
            ])
              if (r.categoryId == dining) r.txnId,
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await openBudget(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('Dining out'), buttons: kSecondaryButton);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('category-delete')));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await tester.pumpAndSettle();
      expect(find.text('Delete Dining out?'), findsNothing);
      expect(find.byKey(const ValueKey('delete-category-into')), findsNothing);
      expect(find.textContaining('Dining out deleted'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Dining out'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('deleting a category with rows moves them first; undo', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      await categoryMenu(tester, 'Dining out', 'category-delete');
      expect(find.text('Delete Dining out?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('delete-category-into')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries').last);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/budget_delete.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      expect(find.text('Dining out'), findsNothing);
      expect(
        find.text('Dining out deleted · 1 row moved to Groceries'),
        findsOneWidget,
      );

      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      expect(find.text('Dining out'), findsNothing); // Sakura Coffee's chip
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Dining out'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true); // redo
      await settle(tester);
      expect(find.text('Dining out'), findsNothing);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('money in on a new category says, on its own line, it is a '
        'refund', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Nomin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Returns',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '6500');
      await tester.pumpAndSettle();
      // Beside Add, only the short note; no + yet, so no refund line.
      expect(find.text('new category'), findsOneWidget);
      expect(find.byKey(const ValueKey('refund-line')), findsNothing);

      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '+6500');
      await tester.pumpAndSettle();
      expect(find.text('new category'), findsOneWidget);
      expect(
        find.text(
          'Money in counts as a refund to Returns. If it’s income, pick Income.',
        ),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('a new name in the entry row becomes a category', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Nomin Coffee',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Category'), 'Cof');
      await tester.pumpAndSettle();
      expect(find.text('+ New category “Cof”'), findsOneWidget);
      expect(find.text('new category'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Coffee',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '6500');
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/entry_new_category.png'),
      );
      // Saving writes to the database: outside the fake clock.
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(
        find.text('Nomin Coffee added · new category “Coffee”'),
        findsOneWidget,
      );
      expect(find.text('Coffee'), findsOneWidget); // the row's chip

      // One undo takes both.
      await tapAndWait(tester, find.text('Undo'));
      final ledger = await tester.runAsync(db.loadLedger);
      expect(ledger!.categories.map((c) => c.name), isNot(contains('Coffee')));
      expect(find.text('Nomin Coffee'), findsNothing);
      await tidy(tester, db);
    }, tags: 'picture');

    testWidgets('typing part of a name and Enter picks it, not a new one', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      final category = find.widgetWithText(TextField, 'Category');
      await tester.enterText(category, 'Gro');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(category).controller!.text, 'Groceries');
      await tidy(tester, db);
    });

    testWidgets('Edit saves several changes at once, and ⌘Z undoes them all', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      final gifts = data.categories.firstWhere((c) => c.name == 'Gifts').id;
      final wallet = data.openAccounts
          .firstWhere((a) => a.name == 'Cash wallet')
          .id;
      await editCategory(tester, 'Gifts');
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        'Presents',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('plan-amount')),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        '50000',
      );
      // The panel scrolls itself into view a moment after it grows.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await shown(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      final was = data.paidFrom[gifts];
      await tester.tap(find.byKey(ValueKey('money-account-$wallet')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('money-accounts')),
          matching: find.text('Cash wallet'),
        ),
        findsOneWidget,
      );
      await shown(tester, find.byKey(const ValueKey('edit-save')));
      await tapAndWait(tester, find.byKey(const ValueKey('edit-save')));
      await reload();
      expect(data.accounts[gifts]!.name, 'Presents');
      expect(data.plans[gifts]!.kind, PlanKind.each);
      expect(data.plans[gifts]!.amount, 5000000);
      expect(data.paidFrom[gifts], wallet);
      expect(find.text('Changes to Presents'), findsOneWidget);

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.accounts[gifts]!.name, 'Gifts');
      expect(data.plans[gifts], isNull);
      expect(data.paidFrom[gifts], was);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      await reload();
      expect(data.accounts[gifts]!.name, 'Presents');
      expect(data.plans[gifts]!.amount, 5000000);
      expect(data.paidFrom[gifts], wallet);

      // Spending or income isn't a choice: income is the app's own.
      await editCategory(tester, 'Presents');
      expect(find.byKey(const ValueKey('edit-kind-income')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('renaming onto another name offers the merge', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      await editCategory(tester, 'Gifts');
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        'entertainment',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('Merge Gifts into Entertainment?'), findsOneWidget);
      await drawing(tester, 'category_merge');
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      expect(find.text('Gifts'), findsNothing);
      expect(find.text('Gifts merged into Entertainment'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('editing a row in an archived category keeps it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final before = await tester.runAsync(db.loadLedger);
      final dining = before!.categories.firstWhere(
        (c) => c.name == 'Dining out',
      );
      await tester.runAsync(() => db.setArchived(dining.id, true));
      await settle(tester);
      await tester.tap(payeeCell);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(payeeCell);
      await tester.pumpAndSettle();
      // Its own category isn't "new".
      expect(find.text('new category'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, 'POS'), 'Latte');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final after = await tester.runAsync(db.loadLedger);
      expect(after!.knownCategories, hasLength(before.knownCategories.length));
      final row = after
          .registerFor(after.openAccounts.first.id)
          .posted
          .firstWhere((r) => r.payee == 'Sakura Coffee');
      expect(row.memo, 'Latte');
      expect(row.categoryId, dining.id);
      await tidy(tester, db);
    });

    testWidgets('a half-typed name from another field is not a new category', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Nomin',
      );
      final category = find.widgetWithText(TextField, 'Category');
      await tester.enterText(category, 'Gro');
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '6500');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // Said in the popup at the bottom, where the whole sentence fits, and
      // taken down as soon as the row is edited.
      final popup = find.descendant(
        of: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast'),
        matching: find.text(
          '“Gro” isn’t a category · pick Groceries, or + New category',
        ),
      );
      expect(popup, findsOneWidget);
      expect(find.textContaining('“Gro” isn’t a category'), findsOneWidget);
      // An account's name means the transfer.
      await tester.enterText(category, 'Golomt Visa');
      await tester.pump();
      expect(find.textContaining('“Gro” isn’t a category'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, '6,500'), '7000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Did you mean “→ Golomt Visa”?'), findsOneWidget);
      final ledger = await tester.runAsync(db.loadLedger);
      expect(
        ledger!.categories.map((c) => c.name),
        isNot(anyOf(contains('Gro'), contains('Golomt Visa'))),
      );
      await tidy(tester, db);
    });

    testWidgets('a new category is in a currency there is an account in, '
        'and its window offers no other', (tester) async {
      final db = await pumpLedger(tester);
      // The budget began in dollars; the dollar accounts are gone since,
      // and one dollar category is left from then.
      await tester.runAsync(() async {
        await db.setPreference(BudgetKeys.currency, 'USD');
        await db.createCategory('Old dollars', currency: Currency.usd);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-category')));
      await tester.pumpAndSettle();
      // One currency of accounts: nothing to choose.
      expect(find.byKey(const ValueKey('money-currency')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        'Post box',
      );
      final tdb = (await tester.runAsync(db.loadLedger))!.balanceSheetAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await tester.tap(find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('money-account-$tdb')));
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byKey(const ValueKey('edit-name')));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byKey(const ValueKey('edit-name')), findsNothing);
      final made = (await tester.runAsync(
        () async => (await db.loadLedger()).categories.firstWhere(
          (c) => c.name == 'Post box',
        ),
      ))!;
      expect(made.currency, Currency.mnt);
      await tidy(tester, db);
    });

    testWidgets('the New category window sets a bill before the category '
        'is made, and Add another starts the next', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      Future<LedgerData> load() async =>
          (await tester.runAsync(db.loadLedger))!;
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

      Future<void> tap(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await settle(tester);
      }

      String name() => tester
          .widget<TextField>(find.byKey(const ValueKey('edit-name')))
          .controller!
          .text;

      await tap('add-category');
      // A bank account's name can't be a category's too: said as it's
      // typed, and Add waits.
      await type('edit-name', 'tdb checking');
      expect(
        find.text(
          'An account is already called TDB Checking. '
          'Give the category another name.',
        ),
        findsOneWidget,
      );
      await tap('new-category-add');
      expect(find.byKey(const ValueKey('new-category-add')), findsOneWidget);

      // Mobicom, a bill each month, set up before it's made.
      await type('edit-name', 'Mobicom');
      await tap('plan-type-bill');
      await type('plan-amount', '65000');
      await tap('plan-repeat');
      await tap('plan-repeat-1');
      await type('plan-date', '10.15');
      // What's set aside is the amount alone (owner, 2026-10-22).
      expect(find.textContaining('worked out'), findsNothing);
      // Paid from, asked of a new one (#180); it carries to the next.
      final tdb = (await load()).balanceSheetAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await shown(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await shown(tester, find.byKey(const ValueKey('new-category-another')));
      await tap('new-category-another');

      // The window stays, empty for the next, and says what went in. The
      // bill's Yes doesn't carry over.
      expect(find.text('Added: Mobicom'), findsOneWidget);
      expect(name(), '');
      expect(find.byKey(const ValueKey('plan-repeat')), findsNothing);

      // Taxi with nothing set: Enter adds it and closes the window.
      await type('edit-name', 'Taxi');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-category-add')), findsNothing);

      var data = await load();
      final mobicom = data.categories.firstWhere((c) => c.name == 'Mobicom');
      final plan = data.plans[mobicom.id]!;
      expect(plan.kind, PlanKind.byDate);
      expect(plan.amount, parseAmount('65000'));
      expect(plan.everyMonths, 1);
      expect(plan.due, DateTime(2026, 10, 15));
      expect(data.categories.where((c) => c.name == 'Taxi'), hasLength(1));
      expect(data.plans.containsKey(mobicom.id), isTrue);
      expect(data.paidFrom[mobicom.id], tdb);
      expect(plan.paidFrom, tdb);
      final taxi = data.categories.firstWhere((c) => c.name == 'Taxi');
      expect(data.paidFrom[taxi.id], tdb);

      // Each Add is its own undo: one takes back Taxi, the next Mobicom
      // with its plan.
      Future<void> undo() async {
        await tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      await undo();
      data = await load();
      expect(data.categories.where((c) => c.name == 'Taxi'), isEmpty);
      expect(data.categories.where((c) => c.name == 'Mobicom'), hasLength(1));
      await undo();
      data = await load();
      expect(data.categories.where((c) => c.name == 'Mobicom'), isEmpty);
      await tidy(tester, db);
    });

    testWidgets('the New category window opens on four type cards, each '
        'asking only its own questions (#429)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      Future<LedgerData> load() async =>
          (await tester.runAsync(db.loadLedger))!;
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

      Future<void> tap(String key) async {
        await reveal(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await settle(tester);
      }

      final tdb = (await load()).balanceSheetAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;

      await tap('add-category');
      expect(find.text('Choose a budget category type:'), findsOneWidget);
      // The name is as wide as a name needs, not the window, and the emoji
      // has a row that says what it is (owner, 2026-12-24).
      expect(
        tester.getSize(find.byKey(const ValueKey('edit-name'))).width,
        340,
      );
      expect(find.text('Category Icon'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Category Icon')).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('edit-name'))).dy),
      );
      expect(find.text('Category name'), findsOneWidget);
      expect(find.text('Account paid from:'), findsOneWidget);
      // The account says which currency the amount is in, so it's first.
      for (final k in ['bill', 'goal', 'dayToDay']) {
        await tap('plan-type-$k');
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('money-accounts'))).dy,
          lessThan(
            tester.getTopLeft(find.byKey(const ValueKey('plan-amount'))).dy,
          ),
        );
      }
      // The amount can vary, except on a goal.
      const varies =
          'It’s okay if the amount varies. You can update the amount later.';
      expect(find.text(varies), findsOneWidget);
      await tap('plan-type-bill');
      expect(find.text(varies), findsOneWidget);
      await tap('plan-type-goal');
      expect(find.text(varies), findsNothing);
      await tap('plan-type-dayToDay');
      for (final k in ['dayToDay', 'bill', 'goal']) {
        expect(find.byKey(ValueKey('plan-type-$k')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('plan-type-fund')), findsNothing);
      // As needed to begin with; the window asks nothing that Edit keeps for
      // later. One question about what a month leaves, Yes to begin with.
      expect(find.text('Rollover?'), findsOneWidget);
      expect(find.text('This money is'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Tooltip &&
              (w.message ?? '').startsWith('Rollover keeps unspent money'),
        ),
        findsOneWidget,
      );
      expect(find.text('Amount per month'), findsOneWidget);
      expect(find.text('Every month'), findsNothing);
      // A label says what is asked without its dropdown.
      await tap('plan-type-bill');
      expect(find.text('Amount'), findsOneWidget);
      expect(find.text('How often this payment is due'), findsOneWidget);
      await tap('plan-type-goal');
      expect(find.text('Amount'), findsOneWidget);
      expect(find.text('How often you need this money'), findsOneWidget);
      await tap('plan-type-dayToDay');
      expect(find.byKey(const ValueKey('plan-repeat')), findsNothing);
      expect(find.byKey(const ValueKey('category-note')), findsNothing);
      expect(find.byKey(const ValueKey('category-group')), findsNothing);
      expect(find.byKey(const ValueKey('plan-in-month-yes')), findsNothing);
      expect(find.text('Add to the budget'), findsOneWidget);

      // Rollover? stays as answered through another card and back.
      await type('edit-name', 'Car repairs');
      await tap('plan-carry-off');
      await tap('plan-type-bill');
      await tap('plan-type-dayToDay');
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await type('plan-amount', '100000');
      await tap('new-category-another');
      var data = await load();
      final car = data.categories.firstWhere((c) => c.name == 'Car repairs');
      expect(data.plans[car.id]!.rollover, isFalse);
      expect(data.plans[car.id]!.spentEach, isTrue);
      expect(isGoal(data, car.id), isFalse);
      // The next one starts on Yes again.
      await type('edit-name', 'Gas');
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await type('plan-amount', '50000');
      await tap('new-category-another');
      data = await load();
      final gas = data.categories.firstWhere((c) => c.name == 'Gas');
      expect(data.plans[gas.id]!.rollover, isTrue);
      expect(data.plans[gas.id]!.spentEach, isTrue);

      // A goal asks for an amount to have ready, once; a bill's starts
      // every month. Moving between them keeps what's typed.
      await type('edit-name', 'Christmas');
      await tap('plan-type-goal');
      expect(find.text('Amount'), findsOneWidget);
      expect(find.text('Ready by'), findsOneWidget);
      expect(find.text('Once'), findsOneWidget);
      await type('plan-amount', '7000000');
      await tap('plan-type-bill');
      expect(find.text('Amount'), findsOneWidget);
      expect(find.text('Every month'), findsOneWidget);
      await tap('plan-type-goal');
      expect(find.text('Once'), findsOneWidget);
      // A goal can repeat (owner, 2026-11-11).
      await tap('plan-repeat');
      await tap('plan-repeat-12');
      await type('plan-date', '11.01');
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await tap('new-category-add');
      expect(find.byKey(const ValueKey('new-category-add')), findsNothing);
      data = await load();
      final christmas = data.categories.firstWhere(
        (c) => c.name == 'Christmas',
      );
      final plan = data.plans[christmas.id]!;
      expect(plan.kind, PlanKind.byDate);
      expect(plan.amount, parseAmount('7000000'));
      expect(plan.everyMonths, 12);
      expect(isGoal(data, christmas.id), isTrue);

      // A bill's weekend rule isn't How often: a goal picked after it
      // still starts on Once (code review).
      await tap('add-category');
      await type('edit-name', 'Gifts for New Year');
      await tap('plan-type-bill');
      await tap('plan-weekend');
      await tap('plan-weekend-before');
      await tap('plan-type-goal');
      expect(find.text('Once'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      // Its Edit asks the same question.
      await reveal(tester, find.text('Car repairs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Car repairs'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Car repairs'));
      await settle(tester);
      expect(find.byKey(ValueKey('category-editor-${car.id}')), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-carry-off')), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('Every payday is not offered, and a category saved with it '
        'keeps it', (tester) async {
      final db = await pumpLedger(tester);
      late int pay, gifts;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        gifts = data.categories.firstWhere((c) => c.name == 'Gifts').id;
        final today = DateTime(2026, 9, 16);
        pay = (await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.monthly,
          day1: 25,
          today: today,
        )).after.id;
        await db.changeCategoryPlan(
          gifts,
          CategoryPlan(
            categoryId: gifts,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: today,
            payScheduleId: pay,
          ),
          today,
        );
        await db.setPreference(ReadyKeys.goal(gifts), 'yes');
      });
      await settle(tester);
      await openBudget(tester);
      final payday = find.byKey(ValueKey('plan-repeat-pay-$pay'));
      Future<void> tap(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      await tap('add-category');
      for (final type in ['bill', 'goal']) {
        await tap('plan-type-$type');
        await tap('plan-repeat');
        expect(find.text('Every year'), findsOneWidget);
        expect(payday, findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      await editCategory(tester, 'Gifts');
      await tap('plan-repeat');
      expect(payday, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('an open calendar leaves Cancel and Add in reach', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1360, 1000));
      await openBudget(tester);
      await tester.tap(find.byKey(const ValueKey('add-category')));
      await tester.pumpAndSettle();
      for (final type in ['plan-type-bill', 'plan-type-goal']) {
        await tester.tap(find.byKey(ValueKey(type)));
        await tester.pumpAndSettle();
        // August 2027 has six weeks, the tallest a month gets.
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('plan-date')),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          '2027.08.31',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('plan-date')));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byType(Calendar)).bottom,
          lessThan(tester.getRect(find.text('Cancel')).top),
          reason: type,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      await tidy(tester, db);
    });

    testWidgets('on a Mac the form\'s boxes line up with their labels', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final db = await pumpLedger(tester, size: const Size(1360, 1000));
      await openBudget(tester);
      for (final k in ['add-category', 'plan-type-bill', 'plan-ends-date']) {
        await tester.tap(find.byKey(ValueKey(k)));
        await tester.pumpAndSettle();
      }
      for (final (label, field) in [
        ('Category name', 'edit-name'),
        ('Amount', 'plan-amount'),
        ('Due', 'plan-date'),
        ('Ends', 'plan-end-date'),
      ]) {
        // The words in the box, which a Mac drew at the top of its place.
        final words = find.descendant(
          of: find.byKey(ValueKey(field)),
          matching: find.byType(EditableText),
          matchRoot: true,
        );
        expect(
          tester.getCenter(words).dy,
          closeTo(tester.getCenter(find.text(label)).dy, 1.5),
          reason: label,
        );
      }
      await tidy(tester, db);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Paid from names the account when there is only one', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        await db.createAccount(
          name: 'AFCU Checking',
          type: AccountType.asset,
          currency: Currency.usd,
        );
        await db.createCategory('Car insurance', currency: Currency.usd);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      String paidFrom() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('money-accounts')),
              matching: find.byType(Text),
            ),
          )
          .data!;
      // One dollar account: it's named.
      await editCategory(tester, 'Car insurance');
      await shown(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(paidFrom(), 'AFCU Checking');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // Several tugrik accounts: the one it's paid from (#180).
      await editCategory(tester, 'Groceries');
      await shown(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(paidFrom(), 'TDB Checking');
      await tidy(tester, db);
    });
  });
}
