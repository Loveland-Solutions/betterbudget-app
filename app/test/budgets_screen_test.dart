// One budget on the computer's screen (#933, ADR 0004 "One budget"): each
// budget besides the first is asked about when the app opens. And money
// exchanged, spent from the category picked on its row (#497). On the real
// screen, as the ledger tests pump it.

import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/register.dart' show CategoryChip;
import 'package:betterbudget/ui/theme.dart';
import 'package:betterbudget/ui/window_title_area.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'drawings/recorder.dart';

Future<void> _loadFont(String family, String path) async {
  await (FontLoader(
    family,
  )..addFont(File(path).readAsBytes().then(ByteData.sublistView))).load();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // The app's own fonts, as the ledger tests load them: without them the
  // test's fallback font is wider, and the sidebar overflows.
  setUpAll(() async {
    await _loadFont('Onest', 'assets/fonts/Onest-Variable.ttf');
    await _loadFont('Manrope', 'assets/fonts/Manrope-Variable.ttf');
    await _loadFont(
      'BetterBudget Symbols',
      'assets/fonts/BetterBudgetSymbols.ttf',
    );
    final icons =
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await _loadFont('MaterialIcons', icons);
  });

  Future<AppDatabase> pumpLedger(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          builder: (context, child) => FitWindow(child: child!),
          home: WindowTitleArea.page(
            child: LedgerScreen(
              demo: true,
              db: db,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        ),
      );
      for (var waited = 0; waited < 10000; waited += 100) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
        if (waited >= 200 && find.text('TDB Checking').evaluate().isNotEmpty) {
          break;
        }
      }
    });
    await tester.pumpAndSettle();
    return db;
  }

  Future<void> tidy(WidgetTester tester, AppDatabase db) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox());
      await db.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  }

  /// Lets the database's writes land and the next snapshot draw. The first
  /// frame is drawn in real time, so what it starts (the question about an
  /// extra budget, and the write after it) isn't left waiting on the test's
  /// own clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
    }
  }

  Future<void> undo(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  Future<LedgerData> stored(WidgetTester tester, AppDatabase db) async =>
      (await tester.runAsync(db.loadLedger))!;

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
  }

  /// A click whose write and the ledger's answer are both waited for.
  Future<void> press(WidgetTester tester, String key) async {
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey(key)));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  testWidgets('money exchanged into dollars is spent from the category '
      'picked on its row, with undo, and Not from a category puts it back '
      '(#497)', (tester) async {
    final db = await pumpLedger(tester);
    late int trip, txn;
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      final home = data.openAccounts.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final usd = await db.createAccount(
        name: 'Dollar account',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      trip = await db.createCategory('Trip');
      txn = await db.postExchange(
        fromAccountId: home.id,
        toAccountId: usd,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 20),
        sent: 35000000,
        received: 100000,
      );
    });
    await settle(tester);
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    // With none picked it is a transfer, and nothing waits for a category.
    await tester.tap(find.widgetWithText(CategoryChip, 'Transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Not from a category'), findsNothing);
    // Typed into the list's box, and Enter takes the line left.
    await tester.enterText(find.byType(TextField).last, 'Trip');
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await stored(tester, db)).prefs[spentAsKey(txn)], '$trip');
    expect(find.widgetWithText(CategoryChip, 'Trip'), findsOneWidget);

    await undo(tester);
    expect((await stored(tester, db)).prefs[spentAsKey(txn)], isNull);

    await tester.runAsync(() => db.setPreference(spentAsKey(txn), '$trip'));
    await settle(tester);
    await tester.tap(find.widgetWithText(CategoryChip, 'Trip'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Not from a category').last);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await stored(tester, db)).prefs[spentAsKey(txn)], isNull);
    expect(find.text('Counted as Exchanged'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets('money exchanged and filed under a recurring payment pays it, '
      'each with its own undo (#725)', (tester) async {
    final db = await pumpLedger(tester);
    late int abroad;
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      final home = data.openAccounts.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      final usd = await db.createAccount(
        name: 'Dollar account',
        type: AccountType.asset,
        currency: Currency.usd,
      );
      abroad = await db.createCategory('Sent abroad');
      await db.changeCategoryPlan(
        abroad,
        CategoryPlan(
          categoryId: abroad,
          kind: PlanKind.byDate,
          amount: 35000000,
          start: DateTime(2026, 9, 1),
          due: DateTime(2026, 9, 18),
          everyMonths: 1,
          paidFrom: home.id,
        ),
        DateTime(2026, 9, 16),
      );
      await db.postExchange(
        fromAccountId: home.id,
        toAccountId: usd,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        sent: 35000000,
        received: 100000,
      );
    });
    Future<List<DateTime>> coming() async => [
      for (final x in (await stored(tester, db)).txns)
        if (x.planCategoryId == abroad && x.scheduled) x.date,
    ];
    await settle(tester);
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    expect(await coming(), [DateTime(2026, 9, 18)]);
    await tester.tap(find.widgetWithText(CategoryChip, 'Transfer'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Sent abroad');
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    await settle(tester);
    expect(find.text('Sent abroad paid. Next due 10.18.'), findsOneWidget);
    expect(await coming(), [DateTime(2026, 10, 18)]);

    await undo(tester);
    expect(await coming(), [DateTime(2026, 9, 18)]);
    expect(find.widgetWithText(CategoryChip, 'Sent abroad'), findsOneWidget);
    await undo(tester);
    expect(find.widgetWithText(CategoryChip, 'Transfer'), findsOneWidget);
    await tidy(tester, db);
  });

  Finder ask(String name) => find.text('Move $name into Household?');

  /// A budget [name] with one account in it, as an older version makes it.
  Future<(int, int)> extra(
    WidgetTester tester,
    AppDatabase db,
    String name,
  ) async => (await tester.runAsync(() async {
    final id = await db.createBudget(name);
    final bank = await db.createAccount(
      name: '$name bank',
      type: AccountType.asset,
      budget: id,
    );
    await db.postOpeningBalance(
      accountId: bank,
      date: DateTime(2026, 9, 1),
      balance: 50000000,
    );
    return (id, bank);
  }))!;

  testWidgets('one budget is asked nothing, and there is no budget box in '
      'the sidebar nor a Budgets card in Settings (#933)', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.byKey(const ValueKey('extra-budget-ask')), findsNothing);
    expect(find.text('Household'), findsNothing);
    await openSettings(tester);
    expect(find.text('Budgets'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('an extra budget is asked about, Esc does not leave it, and '
      'Move puts its account in the sidebar; Undo asks again (#933)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final (business, bank) = await extra(tester, db, 'Business');
    await settle(tester);
    expect(ask('Business'), findsOneWidget);
    await drawing(tester, 'extra_budget');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(ask('Business'), findsOneWidget);

    await press(tester, 'extra-budget-move');
    expect(ask('Business'), findsNothing);
    var data = await stored(tester, db);
    expect(data.budgets, hasLength(1));
    expect(data.accounts[bank]!.budgetId, isNull);
    expect(data.accounts[bank]!.deleted, isFalse);
    expect(data.balanceOf(bank), 50000000);
    expect(find.text('Business moved into Household'), findsOneWidget);
    expect(find.text('Business bank'), findsWidgets);

    await undo(tester);
    data = await stored(tester, db);
    expect(data.accounts[bank]!.budgetId, business);
    expect(ask('Business'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('deleting it takes its name typed; Cancel and Esc go back to '
      'the question (#933, #788)', (tester) async {
    final db = await pumpLedger(tester);
    final (_, bank) = await extra(tester, db, 'Business');
    await settle(tester);
    Future<void> toDelete() async {
      await tester.tap(find.byKey(const ValueKey('extra-budget-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Delete Business?'), findsOneWidget);
    }

    await toDelete();
    expect(
      find.text('1 account, no categories and 1 transaction are deleted.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('extra-budget-cancel')));
    await tester.pumpAndSettle();
    expect(ask('Business'), findsOneWidget);
    await toDelete();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(ask('Business'), findsOneWidget);

    await toDelete();
    final name = find.byKey(const ValueKey('extra-budget-name'));
    await tester.enterText(name, 'Busines');
    await tester.pumpAndSettle();
    await press(tester, 'extra-budget-delete-go');
    expect((await stored(tester, db)).budgets, hasLength(2));
    await tester.enterText(name, 'Business');
    await tester.pumpAndSettle();
    await drawing(tester, 'extra_budget_delete');
    await press(tester, 'extra-budget-delete-go');
    final data = await stored(tester, db);
    expect(data.budgets, hasLength(1));
    expect(data.accounts[bank]!.deleted, isTrue);
    expect(find.text('Business deleted'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('two extra budgets are asked about one after the other, and '
      'one answered on another device closes by itself (#933)', (tester) async {
    final db = await pumpLedger(tester);
    final (business, _) = await extra(tester, db, 'Business');
    await extra(tester, db, 'Rental flat');
    await settle(tester);
    expect(ask('Business'), findsOneWidget);
    // As another device's answer comes in.
    await tester.runAsync(() => db.deleteBudget(business, keep: true));
    await settle(tester);
    expect(ask('Business'), findsNothing);
    expect(ask('Rental flat'), findsOneWidget);
    await press(tester, 'extra-budget-move');
    expect(find.byKey(const ValueKey('extra-budget-ask')), findsNothing);
    expect((await stored(tester, db)).budgets, hasLength(1));
    await tidy(tester, db);
  });
}
