import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/import/mapping.dart' show ImportRow, importKeys;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/register.dart' show CategoryChip;
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  group('Mac Edit menu', () {
    late TestDefaultBinaryMessenger messenger;
    late Map<String, bool> menu;
    const channel = MethodChannel('betterbudget/history');
    setUp(() {
      messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      menu = {};
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'state');
        menu = Map<String, bool>.from(call.arguments as Map);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });
    Future<void> pick(
      WidgetTester tester,
      String method, {
      bool typing = false,
    }) async {
      await tester.runAsync(() async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, typing)),
          (reply) => channel.codec.decodeEnvelope(reply!),
        );
      });
      await settle(tester);
    }

    testWidgets('follows assignments and keeps typing separate', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      final id = (await tester.runAsync(db.loadLedger))!.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      Future<int> amount() async =>
          (await tester.runAsync(db.loadLedger))!.budgetAmounts
              .where((r) => r.categoryId == id)
              .fold<int>(0, (sum, row) => sum + row.amount);
      expect(menu['undo'], false);
      await assignOnRow(tester, id, '400000');
      await assignOnRow(tester, id, '350000');
      expect(menu, {'undo': true, 'redo': false, 'typing': false});
      await pick(tester, 'undo');
      expect(await amount(), 40000000);
      expect(menu['redo'], true);
      await pick(tester, 'redo');
      expect(await amount(), 35000000);
      expect(menu['redo'], false);

      await tester.tap(find.byKey(ValueKey('assigned-$id')));
      await tester.pumpAndSettle();
      const delay = Duration(milliseconds: 600);
      await tester.pump(delay);
      final field = find.byType(EditableText);
      String draft() => tester.widget<EditableText>(field).controller.text;
      final before = draft();
      await tester.enterText(field, '300000');
      await tester.pump(delay);
      await tester.pump();
      final typed = draft();
      expect(typed, isNot(before));
      expect(menu['typing'], true);
      expect(menu['undo'], true);
      // A command sent just before focus changed cannot undo the ledger.
      await pick(tester, 'undo');
      expect(draft(), typed);
      await pick(tester, 'undo', typing: true);
      expect(draft(), before);
      await pick(tester, 'redo', typing: true);
      expect(draft(), typed);
      expect(await amount(), 35000000);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ, meta: true);
      await settle(tester);
      expect(await amount(), 40000000);
      expect(menu['redo'], true);
      await assignOnRow(tester, id, '310000');
      expect(menu['redo'], false);
      await tidy(tester, db);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('opening correction stays undoable until the next draft', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Khan Savings').first);
      await tester.pumpAndSettle();
      await openEntry(tester);
      final payee = find.widgetWithText(TextField, 'New transaction — payee');
      await tester.enterText(
        find.widgetWithText(TextField, '2026.09.16'),
        '08.30',
      );
      await tester.enterText(payee, 'ATM');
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
      expect(find.text('₮12,600,000.00'), findsWidgets);
      expect(menu, {'undo': true, 'redo': false, 'typing': false});
      await pick(tester, 'undo');
      expect(find.text('₮12,550,000.00'), findsWidgets);
      await pick(tester, 'redo');
      expect(find.text('₮12,600,000.00'), findsWidgets);

      // A late ledger command must leave the next draft and balance alone.
      await tester.enterText(payee, 'Next draft');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(menu['typing'], true);
      await pick(tester, 'undo');
      expect(find.text('Next draft'), findsOneWidget);
      expect(find.text('₮12,600,000.00'), findsWidgets);
      await tidy(tester, db);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('only the untouched row after Add undoes the transaction', (
      tester,
    ) async {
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
      expect(menu, {'undo': true, 'redo': false, 'typing': false});
      await pick(tester, 'undo');
      expect(find.text('Modern Nomads'), findsNothing);
      await pick(tester, 'redo');
      expect(find.text('Modern Nomads'), findsOneWidget);
      const delay = Duration(milliseconds: 600);
      await tester.pump(delay);
      await tester.enterText(payee, 'Draft');
      await tester.pump(delay);
      await tester.enterText(payee, '');
      await tester.pump(delay);
      await tester.pump();
      expect(menu['typing'], true);
      await pick(tester, 'undo', typing: true);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Modern Nomads'), findsOneWidget);
      await tidy(tester, db);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  testWidgets('reconcile: match the statement, then lock', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();

    // Starts empty, with the cursor there: the number comes from the statement.
    expect(find.text('Matches'), findsNothing);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('reconcile-balance')),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    expect(find.text('Not the “available” balance'), findsOneWidget);
    expect(find.text('Lock 5 transactions'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reconcile-lock')));
    await settle(tester);
    expect(
      find.text('Reconcile'),
      findsOneWidget,
    ); // still open, nothing locked
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text('Last reconciled on 09.10'), findsNothing);
    // The register narrows to rows that can still be ticked off.
    expect(find.text('Not reconciled, through 2026.09.16'), findsOneWidget);
    expect(find.text('Altan Gadas LLC'), findsNothing);
    expect(find.text('Unitel'), findsOneWidget);

    // The bank shows ₮30,000 less: Unitel has cleared there.
    final balance = find.byKey(const ValueKey('reconcile-balance'));
    await tester.enterText(balance, '4268850');
    await tester.pumpAndSettle();
    expect(find.text('Matches'), findsNothing);
    expect(find.text('Bank is lower'), findsOneWidget);
    expect(
      find.text('Unitel on 09.16 is ₮30,000 and isn’t cleared'),
      findsOneWidget,
    );
    expect(find.text('Take ₮30,000 off the balance and lock'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/reconcile.png'),
    );

    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Matches'), findsOneWidget);
    expect(find.text('Lock 6 transactions'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('reconcile-lock')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text('TDB Checking reconciled through 09.16 · 6 locked'),
      findsOneWidget,
    );
    expect(find.text('Last reconciled on 09.16'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a difference nobody can find goes in as an adjustment', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();
    // ₮1,000 more at the bank than here, and no row that size.
    await tester.enterText(
      find.byKey(const ValueKey('reconcile-balance')),
      '4299850',
    );
    await tester.pumpAndSettle();
    expect(find.text('Bank is higher'), findsOneWidget);
    // What isn't cleared yet is said right above the button (#908).
    expect(
      find.text(
        '₮116,400 of your transactions aren’t cleared yet. If the bank shows '
        'them, mark them cleared first.',
      ),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Add ₮1,000 to the balance and lock'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text(
        'TDB Checking reconciled through 09.16 · 5 locked · ₮1,000 adjustment added',
      ),
      findsOneWidget,
    );
    expect(find.text('Reconcile adjustment'), findsOneWidget);
    expect(find.text('Balance adjustments'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Reconcile adjustment'), findsNothing);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a card paid past what was owed says the bank owes you, and '
      'has no lock before its first reconciliation (#837)', (tester) async {
    final db = await pumpLedger(tester);
    late int card;
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      card = ledger.balanceSheetAccounts
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 16),
        payee: 'Card payment',
        lines: [
          (accountId: checking, amount: -69020000, cleared: Cleared.uncleared),
          (accountId: card, amount: 69020000, cleared: Cleared.uncleared),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bank owes you ₮50,000.00'), findsOneWidget); // sidebar
    await tester.ensureVisible(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golomt Visa').first);
    await tester.pumpAndSettle();
    expect(find.text('Bank owes you'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('sum-total')))
          .textSpan!
          .toPlainText(),
      '₮50,000.00',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('sum-foot')),
        matching: find.byType(StatusGlyph),
      ),
      findsNothing,
    );
    expect(find.text('Never reconciled'), findsOneWidget);
    String line(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    expect(line('sum-account'), '₮640,200.00');
    expect(line('sum-uncleared'), '₮690,200.00');
    expect(find.text('−'), findsOneWidget);

    // Cleared, the balance is money the bank owes too: no minus above it.
    await tester.runAsync(() async {
      final paid = (await db.loadLedger())
          .registerFor(card)
          .posted
          .firstWhere((r) => r.cleared == Cleared.uncleared);
      await db.setClearedMany({paid.entryId: Cleared.cleared});
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(line('sum-account'), '₮50,000.00');
    expect(line('sum-uncleared'), '₮0.00');
    expect(find.text('Bank owes you'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a click on a row\'s mark lets go of the highlight (#837)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    double faintest() => tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .map((o) => o.opacity)
        .fold(1, (a, b) => a < b ? a : b);
    final mark = find
        .byWidgetPredicate(
          (w) => w is StatusGlyph && w.status == Cleared.uncleared,
        )
        .last; // the header's own comes first
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(mark));
    await tester.pumpAndSettle();
    expect(faintest(), 0.35);
    await tester.runAsync(() async {
      await mouse.down(tester.getCenter(mark));
      await mouse.up();
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(faintest(), 1);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(faintest(), 1);
    await mouse.removePointer();
    await tidy(tester, db);
  });

  testWidgets('a credit card shows what is owed, without warnings', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    expect(find.text('₮640,200.00 owed'), findsOneWidget); // sidebar
    await tester.ensureVisible(find.text('Golomt Visa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Golomt Visa'));
    await tester.pumpAndSettle();
    expect(find.text('Owed'), findsWidgets); // total line and Balance column
    expect(find.text('₮640,200.00', findRichText: true), findsWidgets);
    expect(find.textContaining('Below zero'), findsNothing);
    expect(find.text('₮0 owed after 09.25'), findsOneWidget);
    // A card's header is taller than a bank account's: the sum takes the
    // height, and the strip with Reconcile stays at the foot, no taller.
    final foot = tester.getRect(find.byKey(const ValueKey('sum-foot')));
    final box = tester.getRect(find.byKey(const ValueKey('sum-box')));
    expect(foot.height, 52);
    expect(foot.bottom, box.bottom);
    expect(find.text('1 payment · ₮640,200 through 10.16'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_card.png'),
    );
    await tidy(tester, db);
  }, tags: 'picture');

  testWidgets('a past reconcile can be undone from its rows, then redone', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    Future<void> chord(LogicalKeyboardKey key, {bool shift = false}) =>
        tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          if (shift) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.sendKeyEvent(key);
          if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });

    final salary = find.text('Altan Gadas LLC', skipOffstage: false);
    await reveal(tester, salary);
    await tester.pumpAndSettle();
    await tester.tap(salary);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Reconciled on 09.10 · its category, payee and memo can still change',
      ),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('unreconcile')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text('Reconcile of 09.10 undone · 5 rows back to cleared'),
      findsOneWidget,
    );
    expect(find.textContaining('reconciled'), findsWidgets);

    await chord(LogicalKeyboardKey.keyZ);
    await settle(tester);
    expect(find.text('Undone · Reconcile of 09.10 undone'), findsOneWidget);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);

    await chord(LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    expect(find.text('Redone · Reconcile of 09.10 undone'), findsOneWidget);
    expect(find.textContaining('reconciled'), findsWidgets);

    // Ctrl+Y redoes too, once something has been undone.
    await chord(LogicalKeyboardKey.keyZ);
    await settle(tester);
    await chord(LogicalKeyboardKey.keyY);
    await settle(tester);
    expect(find.textContaining('reconciled'), findsWidgets);
    await chord(LogicalKeyboardKey.keyY);
    await settle(tester);
    expect(find.text('Nothing to redo'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('reconcile: Esc cancels, and a future date is refused', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();
    final date = find.descendant(
      of: find.byKey(const ValueKey('reconcile-date')),
      matching: find.byType(TextField),
    );
    await tester.enterText(date, '09.20');
    await tester.pumpAndSettle();
    expect(find.text('The statement can’t be after today'), findsOneWidget);
    await tester.enterText(date, '09.05');
    await tester.pumpAndSettle();
    expect(find.text('Already reconciled through 09.10'), findsOneWidget);
    await tester.enterText(date, '09.12');
    await tester.pumpAndSettle();
    expect(find.text('Not reconciled, through 2026.09.12'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsNothing);

    // Esc closes the date's calendar first, then cancels.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Statement date'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Statement date'), findsNothing);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsOneWidget);
    await tidy(tester, db);
  });

  group('undo and redo, action by action', () {
    testWidgets('add: undo removes it, redo brings it back', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Modern Nomads',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Dining out',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '42000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Modern Nomads'), findsOneWidget);
      // Leave the row (⌘Z there undoes typing), then undo from the register.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Undone · Modern Nomads added'), findsOneWidget);
      expect(find.text('Modern Nomads'), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('Redone · Modern Nomads added'), findsOneWidget);
      expect(find.text('Modern Nomads'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('an amount typed in thousands is grouped, saved, undone and '
        'redone (#324)', (tester) async {
      final db = await pumpLedger(tester);
      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Nomin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Dining out',
      );
      final amount = find.widgetWithText(TextField, '₮0.00');
      await tester.enterText(amount, '2500000');
      await tester.pump();
      expect(tester.widget<TextField>(amount).controller!.text, '2,500,000');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final saved = await tester.runAsync(() async {
        final data = await db.loadLedger();
        return data.txns.firstWhere((x) => x.payee == 'Nomin');
      });
      expect(saved!.entries.map((e) => e.amount), contains(-250000000));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Nomin'), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('Nomin'), findsOneWidget);
      expect(find.textContaining('2,500,000'), findsWidgets);
      await tidy(tester, db);
    });

    testWidgets('edit: redo puts the change back', (tester) async {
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
      await settle(tester);
      expect(find.text('Changes saved'), findsOneWidget);
      expect(find.text('Unitel LLC'), findsOneWidget);

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Unitel'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('Redone · Unitel LLC edited'), findsOneWidget);
      expect(find.text('Unitel LLC'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets("a row's quick list is its editor's list: Split and the "
        'accounts open the editor with them chosen (#654)', (tester) async {
      final db = await pumpLedger(tester);
      Finder choice(String label) => find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text(label),
      );
      List<String> quick() => [
        for (final e
            in find
                .descendant(
                  of: find.byType(MenuItemButton),
                  matching: find.byType(Text),
                )
                .evaluate())
          (e.widget as Text).data!,
      ];
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final shown = quick();
      expect(shown.take(2), ['New category', 'Split']);
      expect(shown, contains('→ Khan Savings'));
      // Not the account the row is in.
      expect(shown, isNot(contains('→ TDB Checking')));
      // The same lines in the same order as the editor's list.
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final box = find.widgetWithText(TextField, 'Phone & internet');
      await tester.tap(box);
      await tester.pumpAndSettle();
      await tester.enterText(box, '');
      await tester.pumpAndSettle();
      // The lines the editor's list has drawn (it draws as it scrolls).
      final editor = [
        for (final e
            in find
                .descendant(
                  of: find.byKey(const ValueKey('choice-list')),
                  matching: find.byType(Text),
                )
                .evaluate())
          (e.widget as Text).data!,
      ];
      expect(editor, isNotEmpty);
      // Under New category, Split and the box to remember.
      expect(shown.skip(3).take(editor.length).toList(), editor);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // An account: the editor opens with it in Category.
      // Unitel's row, still selected after Cancel.
      Future<void> quickList() async {
        if (find.text('Categorize').evaluate().isEmpty) {
          await tester.tap(find.text('Unitel'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Categorize'));
        await tester.pumpAndSettle();
      }

      await quickList();
      await tester.ensureVisible(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      await tester.tap(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '→ Khan Savings'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Split: the editor opens with its parts.
      await quickList();
      await tester.tap(choice('Split'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is TextField && w.focusNode?.debugLabel == 'split-category',
        ),
        findsNWidgets(2),
      );
      await tidy(tester, db);
    });

    testWidgets("Split or an account from a row's quick list keeps another "
        "row's unsaved typing, and saves with undo and redo (#654)", (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      Finder choice(String label) => find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text(label),
      );
      String unitel() =>
          (find
                      .ancestor(
                        of: find.text('Unitel').first,
                        matching: find.byWidgetPredicate(
                          (w) => '${w.key}'.contains("'row-"),
                        ),
                      )
                      .evaluate()
                      .first
                      .widget
                      .key
                  as ValueKey<String>)
              .value
              .substring(4);
      final id = unitel();
      String unitelId() => id;
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Postpaid'),
        'Postpaid, October',
      );
      await tester.pumpAndSettle();
      // Another row's category: its quick list's Split.
      final memoTop = tester
          .getTopLeft(find.widgetWithText(TextField, 'Postpaid, October'))
          .dy;
      // A chip in sight, on another row.
      final other = find.byType(CategoryChip).evaluate().firstWhere((e) {
        final y = tester.getCenter(find.byWidget(e.widget)).dy;
        return y > 300 && y < 780 && (y - memoTop).abs() > 80;
      });
      await tester.tap(find.byWidget(other.widget));
      await tester.pumpAndSettle();
      await tester.tap(choice('Split'));
      await tester.pumpAndSettle();
      expect(find.text('Save or cancel the open row first'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Postpaid, October'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // An account, saved: Unitel's row becomes a transfer, with undo.
      if (find.text('Categorize').evaluate().isEmpty) {
        await tester.tap(find.text('Unitel'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      await tester.tap(choice('→ Khan Savings'));
      await tester.pumpAndSettle();
      // Enter saves, as Save does.
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // The row now says where the money went; undo puts it back.
      bool shows(String category) => find
          .descendant(
            of: find.byKey(ValueKey('row-${unitelId()}')),
            matching: find.text(category),
          )
          .evaluate()
          .isNotEmpty;
      expect(shows('Phone & internet'), isFalse);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(shows('Phone & internet'), isTrue);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(shows('Phone & internet'), isFalse);
      await tidy(tester, db);
    });

    testWidgets("typing in a row's quick list narrows it, and Enter files "
        'the row under the first line left (#654)', (tester) async {
      final db = await pumpLedger(tester);
      List<String> lines() => [
        for (final e
            in find
                .descendant(
                  of: find.byType(MenuItemButton),
                  matching: find.byType(Text),
                )
                .evaluate())
          (e.widget as Text).data!,
      ];
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final box = find.byKey(const ValueKey('menu-find'));
      expect(box, findsOneWidget);
      // The cursor is already in it.
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: box, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.enterText(box, 'gro');
      await tester.pumpAndSettle();
      final left = lines().skip(3).toList(); // New category, Split, Remember
      expect(left.first, 'Groceries');
      expect(left.every((l) => l.toLowerCase().contains('gro')), isTrue);
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Filed under Groceries'), findsOneWidget);
      // Opened again, the box is empty and the whole list is back.
      if (find.text('Categorize').evaluate().isEmpty) {
        await tester.tap(find.text('Unitel'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(box).controller!.text, isEmpty);
      expect(lines(), contains('→ Khan Savings'));
      await tidy(tester, db);
    });

    testWidgets("the list on a row's category takes typing: the cursor is "
        'in its box when it opens and stays there while the pointer '
        'crosses the lines, a letter typed on a line goes to the box, and '
        'Esc closes it (owner, 2026-12-01)', (tester) async {
      final db = await pumpLedger(tester);
      Finder box() => find.byKey(const ValueKey('menu-find'));
      bool inBox() => tester
          .widget<EditableText>(
            find.descendant(of: box(), matching: find.byType(EditableText)),
          )
          .focusNode
          .hasPrimaryFocus;
      String typed() => tester.widget<TextField>(box()).controller!.text;
      // A row not chosen: its category, clicked with the mouse.
      final chip = find.byType(CategoryChip).evaluate().firstWhere((e) {
        final y = tester.getCenter(find.byWidget(e.widget)).dy;
        return y > 300 && y < 600;
      });
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      final at = tester.getCenter(find.byWidget(chip.widget));
      await mouse.moveTo(at);
      await tester.pumpAndSettle();
      await mouse.down(at);
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(box(), findsOneWidget);
      expect(inBox(), isTrue);
      // The pointer goes down the list, as it does on the way to reading
      // it.
      for (final i in [0, 4, 6]) {
        await mouse.moveTo(tester.getCenter(find.byType(MenuItemButton).at(i)));
        await tester.pumpAndSettle();
        expect(inBox(), isTrue, reason: 'pointer over line $i');
      }
      // ↓ walks the lines; a letter then goes back to the box, and a
      // second one after it, not in its place.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(inBox(), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG, character: 'g');
      await tester.pumpAndSettle();
      expect(inBox(), isTrue);
      expect(typed(), 'g');
      final field = tester.widget<TextField>(box()).controller!;
      expect(field.selection, const TextSelection.collapsed(offset: 1));
      // Esc closes the list and gives the keys back to the ledger.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(box(), findsNothing);
      await mouse.removePointer();
      // Tab still passes over a row's line: its category is no stop.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        find.ancestor(
          of: find.byWidget(
            FocusManager.instance.primaryFocus!.context!.widget,
          ),
          matching: find.byType(CategoryChip),
        ),
        findsNothing,
      );
      await tidy(tester, db);
    });

    testWidgets('a transfer to one of two accounts with one name stays with '
        'it when its row is edited (#656)', (tester) async {
      final db = await pumpLedger(tester);
      late final int second, txn;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.accounts.values
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        second = await db.createAccount(
          name: 'Khan Savings',
          type: AccountType.asset,
        );
        txn = await db.postTransaction(
          date: DateTime(2026, 9, 15),
          payee: 'Saved away',
          memo: 'For a rainy day',
          lines: [
            (accountId: checking, amount: -5000000, cleared: Cleared.uncleared),
            (accountId: second, amount: 5000000, cleared: Cleared.uncleared),
          ],
        );
      });
      await settle(tester);
      Future<Set<int>> accountsOf() async => (await tester.runAsync(
        () async => {
          for (final e in (await db.snapshot(txn)).entries) e.accountId,
        },
      ))!;
      expect(await accountsOf(), contains(second));

      for (var i = 0; i < 2 && find.text('Edit').evaluate().isEmpty; i++) {
        await tester.tap(find.text('For a rainy day').first);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      // Named with its currency's code, as two of one name are (#656).
      expect(
        find.widgetWithText(TextField, '→ Khan Savings · MNT'),
        findsOneWidget,
      );
      // Only the memo changes: Category still names the second one.
      await tester.enterText(
        find.widgetWithText(TextField, 'For a rainy day'),
        'Rainy day',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.byKey(const ValueKey('cancel-edit')), findsNothing);
      expect(await accountsOf(), contains(second));
      await tidy(tester, db);
    });

    testWidgets('a row made a transfer in its editor takes the other '
        "account's own copy as its other side, said in the popup; undo "
        'puts both back (#655)', (tester) async {
      final db = await pumpLedger(tester);
      // Khan Savings' bank file brought Unitel's ₮30,000 in already.
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final savings = data.accounts.values
            .firstWhere((a) => a.name == 'Khan Savings')
            .id;
        final rows = [
          ImportRow(
            sourceRow: 0,
            date: DateTime(2026, 9, 16),
            amount: 3000000,
            payee: 'FROM TDB',
          ),
        ];
        final plan = await db.planImport(
          savings,
          rows,
          importKeys(savings, rows),
        );
        await db.applyImport(
          accountId: savings,
          plan: plan.rows,
          uncategorizedNames: ['Not categorized'],
        );
      });
      await settle(tester);
      // Khan Savings' rows of ₮30,000: (a transfer?, from Unitel's row?).
      late final int unitel;
      Future<List<(bool, bool)>> copies() async =>
          (await tester.runAsync(() async {
            final data = await db.loadLedger();
            return [
              for (final r
                  in data.accounts.values
                      .where((a) => a.name == 'Khan Savings')
                      .map((a) => data.registerFor(a.id).posted)
                      .single)
                if (r.amount == 3000000)
                  (r.kind == RowKind.transfer, r.txnId == unitel),
            ];
          }))!;
      unitel = (await tester.runAsync(() async {
        final data = await db.loadLedger();
        return data.accounts.values
            .where((a) => a.name == 'TDB Checking')
            .map((a) => data.registerFor(a.id).posted)
            .single
            .firstWhere((r) => r.payee == 'Unitel')
            .txnId;
      }))!;
      expect(await copies(), [(false, false)]);

      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('menu-find')), 'khan');
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.widgetWithText(TextField, '→ Khan Savings'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(
        find.textContaining(
          'It’s the other side of the row Khan Savings already had',
        ),
        findsOneWidget,
      );
      // Once there: the row Khan Savings' file brought is this transfer.
      expect(await copies(), [(true, true)]);

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await copies(), [(false, false)]);
      expect(find.text('Phone & internet'), findsWidgets);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(await copies(), [(true, true)]);

      // Back to its category: Khan Savings keeps the row its bank file
      // brought, a row of its own again (#659); undo joins them again.
      for (var i = 0; i < 2 && find.text('Edit').evaluate().isEmpty; i++) {
        await tester.tap(find.text('Unitel').first);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, '→ Khan Savings'),
        'Phone & internet',
      );
      await tester.pump();
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(
        find.textContaining(
          'Khan Savings’s row from its bank file stays there, in Not '
          'categorized',
        ),
        findsOneWidget,
      );
      expect(await copies(), [(false, false)]);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(await copies(), [(true, true)]);
      await tidy(tester, db);
    });

    testWidgets('categorize: undo and redo', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      // The menu item, not E-Mart's Groceries chip in the register.
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
      // The popup: what happened, then which row on its own line, since a
      // bank repeats payees.
      expect(find.text('Filed under Groceries'), findsOneWidget);
      String detail() =>
          tester.widget<Text>(find.byKey(const ValueKey('toast-detail'))).data!;
      expect(detail(), '09.16 · −₮30,000 · Unitel');
      // A card of one width in the page's corner, clear of the sidebar.
      final popup = tester.getRect(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast'),
      );
      expect(popup.width, 440);
      expect(popup.right, 1440 - 40);
      expect(popup.bottom, 900 - 36);
      // Gold with dark text in light mode too.
      expect(Mid.onToast.computeLuminance(), lessThan(0.05));
      Future<String> category() async => (await tester.runAsync(
        () async =>
            checking(await db.loadLedger()).posted
                .firstWhere((r) => r.payee == 'Unitel')
                .categoryLabel,
      ))!;
      expect(await category(), 'Groceries');

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      // An undo still says which row it changed.
      expect(find.text('Undone · Filed under Groceries'), findsOneWidget);
      expect(detail(), '09.16 · −₮30,000 · Unitel');
      expect(await category(), 'Phone & internet');
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('Redone · Filed under Groceries'), findsOneWidget);
      expect(await category(), 'Groceries');
      await tidy(tester, db);
    });

    testWidgets('money in lists each pay and Income first; picking a pay makes '
        'the row its paycheck; money out lists spending first', (tester) async {
      final db = await pumpLedger(tester);
      late int checking, txn;
      await tester.runAsync(() async {
        checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
          name: 'Loveland Solutions',
          today: DateTime(2026, 9, 16),
        );
        final waiting = await db.createCategory('Not categorized');
        txn = await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 15),
          today: DateTime(2026, 9, 16),
          payee: 'LoveSol',
          counterAccountId: waiting,
          amount: 205000000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      List<String> menu() => tester
          .widgetList<MenuItemButton>(find.byType(MenuItemButton))
          .map((b) => (b.child! as Text).data!)
          .toList();

      await tester.tap(find.text('LoveSol'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      expect(menu().take(5), [
        'New category',
        'Split',
        'Remember this category for this payee',
        'Income · Loveland Solutions',
        'Income',
      ]);
      await tapAndWait(tester, find.text('Income · Loveland Solutions'));
      expect(
        find.text('Filed under Income · Loveland Solutions'),
        findsOneWidget,
      );
      expect(find.text('Remember this for next time'), findsOneWidget);
      // The row says whose money it is, and asks whether it's the paycheck.
      expect(find.text('Income · Loveland Solutions'), findsOneWidget);
      await tapAndWrite(tester, find.text('Expected paycheck, 09.25'));
      expect(find.text('This is your 09.25 paycheck'), findsOneWidget);
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(find.text('Income · Loveland Solutions'), findsOneWidget);
      final after = (await tester.runAsync(() => db.loadLedger()))!;
      expect(
        after
            .registerFor(checking)
            .posted
            .firstWhere((r) => r.txnId == txn)
            .payScheduleId,
        after.paySchedules.single.id,
      );
      expect(
        after
            .registerFor(checking)
            .scheduled
            .where((r) => r.payScheduleId != null)
            .map((r) => r.date),
        [DateTime(2026, 10, 23)],
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      final undone = (await tester.runAsync(() => db.loadLedger()))!;
      expect(
        undone
            .registerFor(checking)
            .scheduled
            .where((r) => r.payScheduleId != null)
            .map((r) => r.date),
        [DateTime(2026, 9, 25)],
      );
      expect(find.byKey(const ValueKey('income-ask')), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.byKey(const ValueKey('income-ask')), findsNothing);
      expect(find.text('Income · Loveland Solutions'), findsNothing);

      // Money out: the spending categories come first, Income last of
      // them (then the accounts, as in the editor's list, #654), and no
      // pay is offered.
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      expect(menu()[3], isNot(contains('Income')));
      expect(menu().lastWhere((l) => !l.startsWith('→')), 'Income');
      expect(menu().last, startsWith('→'));
      expect(menu(), isNot(contains('Income · Loveland Solutions')));
      await tidy(tester, db);
    });

    testWidgets('New category is at the top of a row\'s list, by the chip and '
        'by Categorize; the row is filed in what it makes; ⌘Z (#358)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      Future<RegisterRow> unitel() async {
        final d = (await tester.runAsync(() => db.loadLedger()))!;
        return d
            .registerFor(
              d.balanceSheetAccounts
                  .singleWhere((a) => a.name == 'TDB Checking')
                  .id,
            )
            .posted
            .firstWhere((r) => r.payee == 'Unitel');
      }

      final was = (await unitel()).categoryLabel;
      final chip = find.descendant(
        of: find.byKey(ValueKey('row-${(await unitel()).txnId}')),
        matching: find.text(was),
      );
      Future<void> add(String name) async {
        final item = find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('New category'),
        );
        expect(item, findsOneWidget);
        final others = find.byType(MenuItemButton);
        expect(
          tester.getTopLeft(item).dy,
          lessThan(tester.getTopLeft(others.at(1)).dy),
        );
        await tester.tap(item);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('edit-name')), name);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('new-category-add')));
        await settle(tester);
      }

      // The row's own list.
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await add('Phone');
      expect((await unitel()).categoryLabel, 'Phone');
      expect(find.text('Filed under Phone'), findsOneWidget);

      // ⌘Z: the row goes back; the category stays until a second one.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect((await unitel()).categoryLabel, was);
      final d = (await tester.runAsync(() => db.loadLedger()))!;
      expect(d.categories.where((c) => c.name == 'Phone'), hasLength(1));

      // The bar's Categorize; Cancel files nothing.
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('New category'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect((await unitel()).categoryLabel, was);

      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await add('Mobile');
      expect((await unitel()).categoryLabel, 'Mobile');

      // Move to's list isn't a category's: it has none.
      await tester.tap(find.text('Move to'));
      await tester.pumpAndSettle();
      expect(find.text('New category'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tidy(tester, db);
    });

    testWidgets('a paycheck filed elsewhere stops being one, by the Category '
        'list and by Edit, reconciled or not; ⌘Z (#358)', (tester) async {
      final db = await pumpLedger(tester);
      late int checking, txn, pay;
      await tester.runAsync(() async {
        checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
          name: 'Loveland Solutions',
          today: DateTime(2026, 9, 16),
        );
        final data = await db.loadLedger();
        pay = data.paySchedules.single.id;
        txn = await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 15),
          today: DateTime(2026, 9, 16),
          payee: 'LoveSol',
          counterAccountId: data.income!.id,
          amount: 205000000,
        );
        await db.takeAsPay(
          transactionId: txn,
          accountId: checking,
          scheduleId: pay,
          today: DateTime(2026, 9, 16),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      Future<RegisterRow> row() async =>
          (await tester.runAsync(() => db.loadLedger()))!
              .registerFor(checking)
              .posted
              .firstWhere((r) => r.txnId == txn);
      Future<List<DateTime>> coming() async => [
        for (final r in (await tester.runAsync(
          () => db.loadLedger(),
        ))!.registerFor(checking).scheduled)
          if (r.payScheduleId != null) r.date,
      ];
      Future<void> pick(Finder opener, String name) async {
        await tester.tap(opener);
        await tester.pumpAndSettle();
        final item = find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text(name),
        );
        await reveal(tester, item);
        await tester.pumpAndSettle();
        await tapAndWait(tester, item);
      }

      const paycheck = 'Income · Loveland Solutions';
      final chip = find.byKey(ValueKey('row-$txn'));
      final chipLabel = find.descendant(
        of: chip,
        matching: find.text(paycheck),
      );
      expect(chipLabel, findsOneWidget);
      expect(await coming(), [DateTime(2026, 10, 23)]);

      // The row's own Category list.
      await pick(chipLabel, 'Groceries');
      expect(find.text('Filed under Groceries'), findsOneWidget);
      expect(chipLabel, findsNothing);
      expect(
        find.descendant(of: chip, matching: find.text('Groceries')),
        findsOneWidget,
      );
      expect((await row()).payScheduleId, isNull);
      // The 09.25 payday it stood for hasn't come: it's expected again.
      expect(await coming(), [DateTime(2026, 9, 25)]);

      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect((await row()).categoryLabel, 'Income');
      expect((await row()).payScheduleId, pay);
      expect(chipLabel, findsOneWidget);
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect((await row()).categoryLabel, 'Groceries');
      expect((await row()).payScheduleId, isNull);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);

      // Plain Income is a choice too, though the category doesn't change.
      await pick(chipLabel, 'Income');
      expect(find.text('Filed under Income'), findsOneWidget);
      expect((await row()).payScheduleId, isNull);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect((await row()).payScheduleId, pay);

      // Reconciled, by the bar's Categorize: the lock is on date and amount.
      final entry = (await row()).entryId;
      await tester.runAsync(() async {
        await db.toggleCleared(entry);
        await db.reconcile(
          accountId: checking,
          statementDate: DateTime(2026, 9, 15),
          today: DateTime(2026, 9, 16),
          balance: (await db.loadLedger()).summaryFor(checking).cleared,
          adjust: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('LoveSol'));
      await tester.pumpAndSettle();
      await pick(find.text('Categorize'), 'Groceries');
      expect((await row()).cleared, Cleared.reconciled);
      expect((await row()).categoryLabel, 'Groceries');
      expect((await row()).payScheduleId, isNull);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect((await row()).payScheduleId, pay);

      // Edit: only a new category lets the pay go.
      final edit = find.widgetWithText(TextField, 'Category');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(edit, 'Groceries');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect((await row()).categoryLabel, 'Groceries');
      expect((await row()).payScheduleId, isNull);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect((await row()).categoryLabel, 'Income');
      expect((await row()).payScheduleId, pay);
      await tidy(tester, db);
    });

    testWidgets('a new row typed under a pay\'s name is its paycheck; ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      late int checking;
      await tester.runAsync(() async {
        checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
          name: 'Loveland Solutions',
          today: DateTime(2026, 9, 16),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      Future<List<DateTime>> coming() async => [
        for (final r in (await tester.runAsync(
          () => db.loadLedger(),
        ))!.registerFor(checking).scheduled)
          if (r.payScheduleId != null) r.date,
      ];
      expect(await coming(), [DateTime(2026, 9, 25)]);

      await openEntry(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'LoveSol',
      );
      // With + before the amount it's money in: the pay and Income lead.
      await tester.enterText(
        find.widgetWithText(TextField, '₮0.00'),
        '+2050000',
      );
      await tester.tap(find.widgetWithText(TextField, 'Category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Category'), 'inc');
      await tester.pumpAndSettle();
      expect(find.text('Income · Loveland Solutions'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Income · Loveland Solutions',
      );
      // Enter goes to the answer: nothing is saved until one is chosen.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('Add'), findsNothing);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await tapAndWrite(tester, find.text('Expected paycheck, 09.25'));
      await settle(tester);
      final data = (await tester.runAsync(() => db.loadLedger()))!;
      final row = data
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.payee == 'LoveSol');
      expect(row.categoryLabel, 'Income');
      expect(row.amount, 205000000);
      expect(row.payScheduleId, data.paySchedules.single.id);
      expect(await coming(), [DateTime(2026, 10, 23)]);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('LoveSol'), findsNothing);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await tidy(tester, db);
    });

    testWidgets('a category picked from the dropdown offers to always file '
        'that payee there: waiting rows move, the next import follows, ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      late int checking, waiting;
      await tester.runAsync(() async {
        checking = (await db.loadLedger()).balanceSheetAccounts.first.id;
        waiting = await db.createCategory('Not categorized');
        for (final (day, payee) in [
          (14, 'LoveSol'),
          (10, 'LOVESOL PAY 0910'),
          (5, 'LoveSol pay 0905'),
          (12, 'Someone else'),
        ]) {
          await db.postSimple(
            accountId: checking,
            date: DateTime(2026, 9, day),
            today: DateTime(2026, 9, 16),
            payee: payee,
            counterAccountId: waiting,
            amount: 100000,
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      Future<Map<String, String>> filed() async => (await tester.runAsync(
        () async => {
          // By what the bank wrote: a remembered payee has a name now.
          for (final r in (await db.loadLedger()).registerFor(checking).posted)
            r.payeeWritten ?? r.payee: r.categoryLabel,
        },
      ))!;

      await tester.tap(find.text('LoveSol'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      final income = find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Income'),
      );
      await reveal(tester, income);
      await tester.pumpAndSettle();
      await tapAndWait(tester, income);
      expect(find.text('Filed under Income'), findsOneWidget);
      expect(
        find.text('Remember this for next time, and file 2 more rows now'),
        findsOneWidget,
      );
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      expect(
        find.text('Income remembered for next time · 2 more rows filed'),
        findsOneWidget,
      );
      var now = await filed();
      expect(now['LOVESOL PAY 0910'], 'Income');
      expect(now['LoveSol pay 0905'], 'Income');
      expect(now['Someone else'], 'Not categorized');

      // The next file's row from that payer comes in as Income.
      await tester.runAsync(() async {
        final rows = [
          ImportRow(
            sourceRow: 1,
            date: DateTime(2026, 9, 15),
            amount: 123400,
            payee: 'LOVESOL PAY 0915',
          ),
        ];
        await db.applyImport(
          accountId: checking,
          plan: (await db.planImport(
            checking,
            rows,
            importKeys(checking, rows),
          )).rows,
          uncategorizedNames: ['Not categorized'],
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect((await filed())['LOVESOL PAY 0915'], 'Income');

      // ⌘Z: the rows wait again and the payee is no longer remembered.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      now = await filed();
      expect(now['LOVESOL PAY 0910'], 'Not categorized');
      expect(now['LoveSol'], 'Income');
      expect(
        (await tester.runAsync(
          () async =>
              (await db.loadLedger()).prefs[AppDatabase.payeeRulesKey(
                checking,
              )],
        )),
        isNull,
      );
      await tidy(tester, db);
    });

    testWidgets('delete: redo deletes it again', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(find.text('Unitel'), findsNothing);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Unitel'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('Redone · Unitel deleted'), findsOneWidget);
      expect(find.text('Unitel'), findsNothing);
      await tidy(tester, db);
    });

    Future<void> clearSakura(WidgetTester tester) async {
      await tester.tap(payeeCell);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.text('Mark cleared'), findsOneWidget);
    }

    testWidgets(
      'Windows: Ctrl+Z undoes and Ctrl+Y redoes',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
        final db = await pumpLedger(tester);
        await clearSakura(tester);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(find.text('Mark uncleared'), findsOneWidget);
        await chord(tester, LogicalKeyboardKey.keyY);
        await settle(tester);
        expect(
          find.text('Redone · Sakura Coffee marked uncleared'),
          findsOneWidget,
        );
        expect(find.text('Mark cleared'), findsOneWidget);
        await tidy(tester, db);
      },
    );

    testWidgets(
      'Mac: ⌘Z undoes and ⌘⇧Z redoes; Ctrl+Z is left alone',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final db = await pumpLedger(tester);
        await clearSakura(tester);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(find.text('Mark cleared'), findsOneWidget);
        await chord(tester, LogicalKeyboardKey.keyZ, meta: true);
        await settle(tester);
        expect(find.text('Mark uncleared'), findsOneWidget);
        await chord(tester, LogicalKeyboardKey.keyZ, meta: true, shift: true);
        await settle(tester);
        expect(find.text('Mark cleared'), findsOneWidget);
        await tidy(tester, db);
      },
    );
  });

  testWidgets('switching account mid-reconcile ends the reconcile', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reconcile-balance')),
      '4268850',
    );
    await tester.pumpAndSettle();
    expect(find.text('Statement date'), findsOneWidget);

    await tester.tap(find.text('Khan Savings').first); // the sidebar
    await tester.pumpAndSettle();
    expect(find.text('Statement date'), findsNothing);
    expect(find.textContaining('Not reconciled, through'), findsNothing);
    // Nothing was locked, and going back starts fresh.
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsOneWidget);
    await tidy(tester, db);
  });
}
