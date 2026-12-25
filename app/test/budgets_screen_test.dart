// Several budgets on the computer's screen (#675, ADR 0004 "Several budgets
// in one ledger"): Settings' Budgets card, the switcher at the top of the
// sidebar once there are two, and an account made going into the budget
// that's open. On the real screen, as the ledger tests pump it.

import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show noRegularPayKey;
import 'package:betterbudget/domain/setup.dart' show SetupKeys;
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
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

  /// Settings' New budget…, a name typed, and Enter: the budget opens on
  /// its own setup.
  Future<void> makeBudget(WidgetTester tester, String name) async {
    await openSettings(tester);
    final button = find.byKey(const ValueKey('settings-budget-new'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('new-budget-name')), name);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
  }

  /// One of setup's Add buttons, a name and an amount, and Add.
  Future<void> addInSetup(
    WidgetTester tester,
    String button,
    String name,
    String amount,
  ) async {
    await tester.tap(find.byKey(ValueKey(button)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('setup-name')), name);
    await tester.enterText(find.byKey(const ValueKey('setup-amount')), amount);
    await tester.tap(find.byKey(const ValueKey('setup-add')));
    await settle(tester);
  }

  /// A click whose write and the ledger's answer are both waited for.
  Future<void> press(WidgetTester tester, String key) async {
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey(key)));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  Future<void> pick(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(const ValueKey('budget-switcher')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)).last);
    await settle(tester);
  }

  String openName(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('budget-open-name'))).data!;

  testWidgets('with one budget the sidebar has the switcher too, New '
      'budget… in it, and Settings lists it as Household, open', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Owner, 2026-12-01: New budget… was looked for here.
    expect(find.byKey(const ValueKey('budget-switcher')), findsOneWidget);
    expect(openName(tester), 'Household');
    await tester.tap(find.byKey(const ValueKey('budget-switcher')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('budget-new')), findsOneWidget);
    await drawing(tester, 'budget_switcher_open');
    // Clicked, it opens the New budget window (it did nothing, owner
    // 2026-12-01); Cancel closes it with no budget made.
    await tester.tap(find.byKey(const ValueKey('budget-new')));
    await tester.pumpAndSettle();
    expect(find.text('New budget'), findsOneWidget);
    await drawing(tester, 'budget_new_window');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('New budget'), findsNothing);
    expect(openName(tester), 'Household');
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

  testWidgets('New budget… makes the budget and opens it on its own setup, '
      'the switcher above it and none of the household\'s accounts; Undo '
      'takes it back', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);

    await makeBudget(tester, 'Business');
    var data = await stored(tester, db);
    final business = data.budgets.last;
    expect(business.name, 'Business');
    expect(data.prefs[SyncKeys.openBudget], '${business.id}');
    // Its setup (piece 3), with the way back to the household above it.
    expect(find.text('Your accounts'), findsOneWidget);
    expect(find.byKey(const ValueKey('budget-switcher')), findsOneWidget);
    expect(openName(tester), 'Business');
    expect(find.text('TDB Checking'), findsNothing);
    expect(find.text('Khan Savings'), findsNothing);
    // Its setup's day is its own; the household's setup is untouched.
    data = await stored(tester, db);
    expect(data.prefs['budgets.${business.id}.setup.date'], '2026-09-16');
    expect(data.prefs[SetupKeys.date], isNull);

    await undo(tester);
    data = await stored(tester, db);
    expect(data.budgets, hasLength(1));
    expect(data.prefs[SyncKeys.openBudget], isNull);
    expect(openName(tester), 'Household');
    await toLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);
    await tidy(tester, db);
  });

  testWidgets("an account added in a new budget's setup goes into it, and "
      "the switcher goes back to the household's accounts", (tester) async {
    final db = await pumpLedger(tester);
    await makeBudget(tester, 'Business');
    final business = (await stored(tester, db)).budgets.last.id;

    await addInSetup(tester, 'setup-add-bank', 'Business checking', '500,000');
    final data = await stored(tester, db);
    final made = data.accounts.values.singleWhere(
      (a) => a.name == 'Business checking',
    );
    expect(made.budgetId, business);
    expect(data.balanceOf(made.id), 50000000);
    expect(find.text('Business checking'), findsWidgets);

    await pick(tester, 'budget-pick-first');
    expect(openName(tester), 'Household');
    await toLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);
    expect(find.text('Business checking'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets("a new budget's setup asks nothing of the Safety net, and "
      'finishing it opens its own Budget page, with no Savings; the '
      "household's Budget is as it was", (tester) async {
    final db = await pumpLedger(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    final today = DateTime(2026, 9, 16);
    Budget september(LedgerData d) => Budget.of(
      d,
      start: DateTime(2026, 9),
      end: DateTime(2026, 9, 30),
      today: today,
    );
    final before = await stored(tester, db);
    final household = before.prefs;
    final homeBefore = september(before);
    // With one budget the page's heading is just Budget (#692).
    String heading() =>
        tester.widget<Text>(find.byKey(const ValueKey('budget-title'))).data!;
    expect(heading(), 'Budget');
    await makeBudget(tester, 'Business');
    final business = (await stored(tester, db)).budgets.last.id!;

    await addInSetup(tester, 'setup-add-bank', 'Business checking', '500,000');
    await press(tester, 'setup-continue');
    await press(tester, 'pay-none');
    await press(tester, 'setup-continue');
    // Money you have: no choice of how much, and no question about emergencies, which
    // are Savings', the household's.
    expect(find.byKey(const ValueKey('setup-money-accounts')), findsOneWidget);
    expect(find.byKey(const ValueKey('setup-emergency')), findsNothing);
    await press(tester, 'setup-done');

    var data = await stored(tester, db);
    String? own(String key) => data.prefs['budgets.$business.$key'];
    expect(own(SetupKeys.done), '1');
    // All of it follows its accounts (#881).
    expect(own(BudgetKeys.hadBefore(Currency.mnt)), isNull);
    expect(own(BudgetKeys.hadFrom(Currency.mnt)), isNotNull);
    expect(own(BudgetKeys.began), isNotNull);
    expect(own(noRegularPayKey), '1');
    // Nothing of the household's moved.
    for (final key in [
      BudgetKeys.began,
      BudgetKeys.currency,
      SetupKeys.done,
      noRegularPayKey,
      BudgetKeys.hadBefore(Currency.mnt),
      BudgetKeys.hadFrom(Currency.mnt),
    ]) {
      expect(data.prefs[key], household[key], reason: key);
    }
    // No Safety net made in it.
    expect(data.inBudget(business).where((a) => a.isCategory), isEmpty);

    // Its Budget page counts only what it has: the 500,000 it had.
    expect(find.byKey(const ValueKey('budget-switcher')), findsOneWidget);
    expect(find.text('Savings'), findsNothing);
    // With two, it names the one open (#692).
    expect(heading(), 'Budget: Business');
    final b = september(data..viewing = (id: business));
    expect(b.notAssigned, 50000000);
    expect(b.lines, isEmpty);

    // The household's sum is what it was before there was a second budget.
    await pick(tester, 'budget-pick-first');
    expect(find.text('Savings'), findsWidgets);
    expect(heading(), 'Budget: Household');
    data = await stored(tester, db);
    final home = september(data..viewing = (id: null));
    expect(home.notAssigned, homeBefore.notAssigned);
    expect(home.pools.first.income, homeBefore.pools.first.income);
    expect(home.lines.keys.toSet(), homeBefore.lines.keys.toSet());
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
    expect((await stored(tester, db)).prefs[BudgetListKeys.firstName], 'Home');

    await undo(tester);
    expect((await stored(tester, db)).prefs[BudgetListKeys.firstName], isNull);
    await tidy(tester, db);
  });

  testWidgets("Move to budget… is in an account's ⋯ once there are two "
      'budgets, says what goes with it first, and moves its rows, with '
      'undo', (tester) async {
    final db = await pumpLedger(tester);
    Future<void> openMenu() async {
      await tester.tap(find.text('TDB Checking').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-menu')));
      await tester.pumpAndSettle();
    }

    // With one budget there's nowhere to move it.
    await openMenu();
    expect(find.byKey(const ValueKey('menu-move-budget')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('account-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-edit')), findsNothing);

    await makeBudget(tester, 'Business');
    await pick(tester, 'budget-pick-first');
    await toLedger(tester);
    var data = await stored(tester, db);
    final business = data.budgets.last.id!;
    final checking = data.openAccounts
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    final rows = (await stored(tester, db)).txns
        .where(
          (t) => !t.scheduled && t.entries.any((e) => e.accountId == checking),
        )
        .length;
    await openMenu();
    await tester.tap(find.byKey(const ValueKey('menu-move-budget')));
    await tester.pumpAndSettle();
    expect(find.text('Move TDB Checking to Business?'), findsOneWidget);
    await drawing(tester, 'account_move_budget');
    expect(find.textContaining('Its $rows rows go with it'), findsOneWidget);
    expect(find.textContaining('Business gets new categories'), findsOneWidget);
    await press(tester, 'warning-confirm');

    data = await stored(tester, db);
    expect(data.accounts[checking]!.budgetId, business);
    for (final t in data.txns) {
      if (!t.entries.any((e) => e.accountId == checking)) continue;
      for (final e in t.entries) {
        final c = data.accounts[e.accountId]!;
        if (c.type == AccountType.expense) expect(c.budgetId, business);
      }
    }
    expect(find.text('TDB Checking moved to Business'), findsOneWidget);

    await undo(tester);
    data = await stored(tester, db);
    expect(data.accounts[checking]!.budgetId, isNull);
    await tidy(tester, db);
  });

  testWidgets("money moved from the business's account into the household's "
      'is spent in the business under the category picked on its row, with '
      "undo, and is Income on the household's row", (tester) async {
    final db = await pumpLedger(tester);
    late int business, work, pay;
    await tester.runAsync(() async {
      final data = await db.loadLedger();
      final home = data.openAccounts.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      business = await db.createBudget('Business');
      work = await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
      pay = await db.createCategory("Owner's pay", budget: business);
      await db.postTransaction(
        date: DateTime(2026, 9, 15),
        lines: [
          (accountId: work, amount: -20000000, cleared: Cleared.uncleared),
          (accountId: home.id, amount: 20000000, cleared: Cleared.uncleared),
        ],
      );
    });
    await settle(tester);
    // The household's side: Income.
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    expect(find.text('Income'), findsWidgets);

    await pick(tester, 'budget-pick-$business');
    await tester.tap(find.text('Business bank').first);
    await tester.pumpAndSettle();
    // Money gone to another budget waits for a category too, and the count
    // beside Ledger has it (#852).
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('waiting-count')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    // The row's chip, not the tab of rows waiting, which it now counts.
    expect(find.byKey(const ValueKey('tab-uncategorized')), findsWidgets);
    await tester.tap(find.widgetWithText(CategoryChip, 'Not categorized'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text("Owner's pay").last);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    final txn = (await stored(
      tester,
      db,
    )).txns.singleWhere((t) => t.entries.any((e) => e.accountId == work));
    expect((await stored(tester, db)).prefs[spentAsKey(txn.id)], '$pay');
    expect(find.text("Owner's pay"), findsWidgets);

    await undo(tester);
    expect((await stored(tester, db)).prefs[spentAsKey(txn.id)], isNull);
    await tidy(tester, db);
  });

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

  testWidgets("Delete… on a budget's row says what it holds and moves its "
      'accounts into Household by default; Undo brings it back', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int business, work;
    await tester.runAsync(() async {
      business = await db.createBudget('Business');
      work = await db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: business,
      );
    });
    await settle(tester);
    await openSettings(tester);
    final delete = find.descendant(
      of: find.byKey(ValueKey('budget-row-$business')),
      matching: find.byKey(const ValueKey('budget-delete')),
    );
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    // The first budget has none: Savings is its.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('budget-row-first')),
        matching: find.byKey(const ValueKey('budget-delete')),
      ),
      findsNothing,
    );
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Delete Business?'), findsOneWidget);
    expect(find.textContaining('Business bank'), findsWidgets);
    // Its Delete works only once the name is typed (#788).
    await tester.tap(find.byKey(const ValueKey('budget-delete-go')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Business?'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('budget-delete-name')),
      'Busines',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('budget-delete-go')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Business?'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('budget-delete-name')),
      'Business',
    );
    await tester.pumpAndSettle();
    await press(tester, 'budget-delete-go');
    var data = await stored(tester, db);
    expect(data.budgets.length, 1);
    expect(data.accounts[work]!.budgetId, isNull);
    expect(data.accounts[work]!.deleted, isFalse);

    await undo(tester);
    data = await stored(tester, db);
    expect(data.budgets.length, 2);
    expect(data.accounts[work]!.budgetId, business);
    await tidy(tester, db);
  });

  testWidgets("The budget menu's trash icon opens Delete for that budget; "
      'typing its name and Enter deletes it (#788)', (tester) async {
    final db = await pumpLedger(tester);
    late int business;
    await tester.runAsync(() async {
      business = await db.createBudget('Business');
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('budget-switcher')));
    await tester.pumpAndSettle();
    // Household holds Savings, so it has no trash icon.
    expect(find.byKey(const ValueKey('budget-trash-null')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('budget-pick-first')),
        matching: find.byIcon(Icons.delete_outline_rounded),
      ),
      findsNothing,
    );
    await tester.tap(find.byKey(ValueKey('budget-trash-$business')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Business?'), findsOneWidget);
    await drawing(tester, 'budget_delete_window');
    expect(
      find.text('To confirm, type “Business” in the box below.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('budget-delete-name')),
      'Business',
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Delete Business?'), findsNothing);
    expect((await stored(tester, db)).budgets.length, 1);
    await tidy(tester, db);
  });
}
