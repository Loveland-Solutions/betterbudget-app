// Several budgets on the computer's screen (#675, ADR 0004 "Several budgets
// in one ledger"): Settings' Budgets card, the switcher at the top of the
// sidebar once there are two, and an account made going into the budget
// that's open. On the real screen, as the ledger tests pump it.

import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:betterbudget/ui/window_title_area.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

  /// Lets the database's writes land and the next snapshot draw.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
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

  /// Back to the Ledger, where the sidebar lists the accounts (on any other
  /// page they're folded away, so a check of them would pass for nothing).
  Future<void> toLedger(WidgetTester tester) async {
    await tester.tap(find.text('Ledger').first);
    await tester.pumpAndSettle();
  }

  /// Settings' New budget…, a name typed, and Enter; then the Ledger.
  Future<void> makeBudget(WidgetTester tester, String name) async {
    await openSettings(tester);
    final button = find.byKey(const ValueKey('settings-budget-new'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-budget-name')),
      name,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await toLedger(tester);
  }

  testWidgets('with one budget the sidebar has no switcher, and Settings '
      'lists it as Household, open', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.byKey(const ValueKey('budget-switcher')), findsNothing);
    await openSettings(tester);
    final card = find.byKey(const ValueKey('settings-budgets'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Household')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Open now')),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('New budget… makes the budget and opens it: the switcher '
      'shows it, and the sidebar holds only its accounts; Undo takes it '
      'back', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);

    await makeBudget(tester, 'Business');
    var data = await stored(tester, db);
    final business = data.budgets.last;
    expect(business.name, 'Business');
    expect(data.prefs[SyncKeys.openBudget], '${business.id}');
    expect(find.byKey(const ValueKey('budget-switcher')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('budget-open-name')))
          .data,
      'Business',
    );
    // A budget with no accounts yet: none of the household's in the
    // sidebar.
    expect(find.text('TDB Checking'), findsNothing);
    expect(find.text('Khan Savings'), findsNothing);

    await undo(tester);
    data = await stored(tester, db);
    expect(data.budgets, hasLength(1));
    expect(data.prefs[SyncKeys.openBudget], isNull);
    expect(find.byKey(const ValueKey('budget-switcher')), findsNothing);
    expect(find.text('TDB Checking'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets('an account added goes into the budget that is open, and the '
      "switcher goes back to the household's accounts", (tester) async {
    final db = await pumpLedger(tester);
    await makeBudget(tester, 'Business');
    final business = (await stored(tester, db)).budgets.last.id;

    await tester.tap(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-account-name')),
      'Business checking',
    );
    await tester.tap(find.byKey(const ValueKey('new-account-create')));
    await settle(tester);

    final data = await stored(tester, db);
    final made = data.accounts.values.singleWhere(
      (a) => a.name == 'Business checking',
    );
    expect(made.budgetId, business);
    expect(find.text('Business checking'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('budget-switcher')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('budget-pick-first')).last);
    await settle(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('budget-open-name')))
          .data,
      'Household',
    );
    expect(find.text('TDB Checking'), findsWidgets);
    expect(find.text('Business checking'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('the first budget is renamed in Settings, with undo', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openSettings(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('budget-row-first')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'Home');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(
      (await stored(tester, db)).prefs[BudgetListKeys.firstName],
      'Home',
    );

    await undo(tester);
    expect(
      (await stored(tester, db)).prefs[BudgetListKeys.firstName],
      isNull,
    );
    await tidy(tester, db);
  });
}
