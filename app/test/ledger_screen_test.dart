import 'dart:io';
import 'dart:math' as math;

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/budget.dart'
    show Budget, BudgetKeys, ShortBy;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/ui/amount_input.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/payee_rules.dart'
    show PayeeMatch, PayeeSpelling;
import 'package:betterbudget/domain/phone.dart'
    show computerMachinePrefix, computerNamePrefix;
import 'package:betterbudget/domain/readiness.dart';
import 'package:betterbudget/domain/spending.dart';
import 'package:betterbudget/domain/sync.dart' show MadeHow, SyncKeys;
import 'package:betterbudget/import/mapping.dart' show ImportRow, importKeys;
import 'package:betterbudget/ui/appearance.dart';
import 'package:betterbudget/ui/brand.dart';
import 'package:betterbudget/ui/entry_row.dart' show startsFirst;
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/headed_section.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/balance_header.dart' show ForecastPanel;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/register.dart' show CategoryChip, SmoothHeight;
import 'package:betterbudget/ui/theme.dart';
import 'package:betterbudget/ui/window_title_area.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/link.dart' show LinkDelegate;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'xls_fixture.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

/// Stands in for the system's open and save dialogs.
class _FakeDialogs extends FileSelectorPlatform {
  String? openPath;
  String? savePath;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => openPath == null ? null : XFile(openPath!);

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => savePath == null ? null : FileSaveLocation(savePath!);
}

/// A plan's sentence isn't on a Budget row (#483): it is said when the
/// row's name, its state word or its Assign link is pointed at. Finds the
/// tooltips with [text] as one of their lines.
Finder saidOnPoint(String text) => find.byWidgetPredicate(
  (w) => w is Tooltip && (w.message ?? '').split('\n').contains(text),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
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

  /// TDB Checking's rows: a row's id is whatever it was given, so the
  /// account is found by its name.
  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) checking(
    LedgerData data,
  ) => data.registerFor(
    data.accounts.values.singleWhere((a) => a.name == 'TDB Checking').id,
  );

  Future<AppDatabase> pumpLedger(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    ProblemLog? problems,
    bool titleArea = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          builder: (context, child) => FitWindow(
            child: titleArea
                ? WindowTitleArea(enabled: true, child: child!)
                : child!,
          ),
          home: WindowTitleArea.page(
            child: LedgerScreen(
              demo: true,
              db: db,
              clock: () => DateTime(2026, 9, 16, 10),
              problems: problems,
            ),
          ),
        ),
      );
      // The demo ledger loads in about 300 ms here; a slower machine (GitHub's
      // check) takes longer, so wait until its accounts show.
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

  /// The new-transaction row opens from the Add button.
  Future<void> openEntry(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('add-transaction')));
    await tester.pumpAndSettle();
  }

  /// A focus node by the label its widget gave it: the forecast's own
  /// stops are inside a `FocusableActionDetector`, so `Focus.of` from the
  /// widget's element would find an ancestor instead.
  FocusNode focusNamed(WidgetTester tester, String label) {
    FocusNode? found;
    void walk(FocusNode n) {
      if (n.debugLabel == label) found = n;
      for (final child in n.children) {
        walk(child);
      }
    }

    walk(tester.binding.focusManager.rootScope);
    return found!;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ledger renders balances, forecast and register', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('TDB Checking'), findsWidgets);
    // No headline sentence: the chart carries the figures, and the line
    // under it is the key to its rail.
    expect(find.text('Money out −₮2,790,200'), findsOneWidget);
    expect(find.textContaining('Lowest'), findsNothing);
    // Header sum: cleared + uncleared = working; reconciled shows only when.
    expect(find.text('−₮116,400.00', findRichText: true), findsOneWidget);
    expect(find.text('Last reconciled on 09.10'), findsOneWidget);
    expect(find.text('Номин супермаркет'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger.png'),
    );
    await tidy(tester, db);
  });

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
    });
  }

  testWidgets('savings: the steps, the fund account, answers and undo', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(find.text('Build a safety net'), findsOneWidget);
    expect(find.text('Eliminate debt'), findsOneWidget);
    expect(find.text('Build three to six months of savings'), findsOneWidget);
    expect(find.text('Save for the future'), findsOneWidget);
    expect(find.byType(SavingsPicture), findsNWidgets(4));
    // Which of three to six, whether or not it's the current step.
    expect(find.byKey(const ValueKey('months-3')), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    // Safety net is built in: the ledger has it without being asked.
    var data = (await tester.runAsync(db.loadLedger))!;
    final net = data.accounts.values.where(isSafetyNet).single;
    expect(net.name, 'Safety net');
    await settle(tester);
    await tester.pumpAndSettle();

    // Type a month, so the numbers don't hang on the demo's dates.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '2000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.month], 'MNT:200000000');

    // What isn't assigned in the budget is offered, as much as fills it.
    expect(find.text('Assign ₮2,000,000 to Safety net'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fund-assign-oneMonth')));
    await settle(tester);
    await settle(tester);
    data = (await tester.runAsync(db.loadLedger))!;
    final r = Readiness.of(data, DateTime(2026, 9, 16));
    expect(r.fund, 200000000);
    expect(r.isDone(ReadyStep.oneMonth), isTrue);
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fund-assign-oneMonth')), findsNothing);

    // Retirement is a quiet answer; ⌘Z takes it back.
    await tester.tap(find.byKey(const ValueKey('answer-retirement-yes')));
    await settle(tester);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.retirement],
      'yes',
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/savings.png'),
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.retirement], isNull);
    // Redo puts it back.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.retirement], 'yes');

    // A step can be set aside, and brought back.
    await tester.tap(find.byKey(const ValueKey('step-future-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('step-future-aside')));
    await settle(tester);
    await settle(tester);
    expect(find.text('Skipped for now'), findsOneWidget);
    // ⌘Z brings it back.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Skipped for now'), findsNothing);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.setAside],
      isNull,
    );
    await tidy(tester, db);
  });

  testWidgets(
    'savings: a debt takes its interest rate, there or on Add account',
    (tester) async {
      final db = await pumpLedger(tester);
      Future<Map<String, String>> prefs() async =>
          (await tester.runAsync(db.loadLedger))!.prefs;
      Future<void> undo() async {
        await tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      final visa = (await tester.runAsync(db.loadLedger))!.accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa');
      final key = ReadyKeys.rate(visa.id);
      await tester.tap(find.text('Savings'));
      await tester.pumpAndSettle();
      final rate = find.byKey(ValueKey('debt-${visa.id}-rate'));
      final field = find.byKey(ValueKey('debt-${visa.id}-rate-field'));
      expect(
        find.descendant(of: rate, matching: find.text('Add interest rate')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('debt-${visa.id}-rate-tip')), findsOneWidget);
      expect(find.byKey(ValueKey('debt-${visa.id}-interest')), findsNothing);
      // The course's line under the steps is gone (owner, 2026-10-14).
      expect(find.textContaining('Self-Reliance'), findsNothing);

      // Esc closes it with nothing saved.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '9');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect((await prefs())[key], isNull);

      // A year's rate typed as a month's is warned about, not refused.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '21.6');
      await tester.pump();
      expect(
        find.text(
          '21.6% a month is 259.2% a year. If your bank’s 21.6% is a '
          'year’s rate, pick a year.',
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // A tugrik card's rate starts as a month's.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '2');
      await tester.tap(find.byKey(ValueKey('debt-${visa.id}-rate-save')));
      await settle(tester);
      expect((await prefs())[key], '2 month');
      expect(find.text('2% a month'), findsOneWidget);
      expect(find.byKey(ValueKey('debt-${visa.id}-interest')), findsOneWidget);
      expect(find.textContaining('a month in interest'), findsOneWidget);

      // Switched to a year's, saved with Enter; ⌘Z puts the month's back.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rate-per-year')));
      await tester.enterText(field, '24');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect((await prefs())[key], '24 year');
      expect(find.text('24% a year'), findsOneWidget);
      await undo();
      expect((await prefs())[key], '2 month');

      // Empty takes it off.
      await tester.tap(rate);
      await tester.pumpAndSettle();
      await tester.enterText(field, '');
      await tester.tap(find.byKey(ValueKey('debt-${visa.id}-rate-save')));
      await settle(tester);
      expect((await prefs())[key], isNull);

      // On Add account, only for a card or loan.
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-account-rate')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('new-account-name')),
        'Khan card',
      );
      await tester.tap(find.byKey(const ValueKey('kind-liability')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-account-rate')),
        '1,8',
      );
      await tester.tap(find.byKey(const ValueKey('new-account-create')));
      await settle(tester);
      await settle(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      final card = data.accounts.values.firstWhere(
        (a) => a.name == 'Khan card',
      );
      expect(data.prefs[ReadyKeys.rate(card.id)], '1.8 month');
      await tidy(tester, db);
    },
  );

  testWidgets('budget: a month that is over says what was spent, in the card '
      'beside the sum (#753)', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final groceries = ledger.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 8, 10),
        lines: [
          (accountId: checking, amount: -5000000, cleared: Cleared.cleared),
          (accountId: groceries, amount: 5000000, cleared: Cleared.cleared),
        ],
      );
    });
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    // September has things to offer: the card holds them, and what was
    // spent is the sentence under the sum.
    expect(find.byKey(const ValueKey('budget-next')), findsOneWidget);
    expect(find.byKey(const ValueKey('budget-spent')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    // August is over, with nothing left to offer: the card says what was
    // spent, and the sentence under the sum is gone.
    final card = find.byKey(const ValueKey('budget-spent'));
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('budget-next')), findsNothing);
    expect(
      find.descendant(of: card, matching: find.text('Spent in August')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('spent-figure'))).data,
      '₮50,000',
    );
    // The same figure as the Total row's Spent.
    expect(
      tester
          .widget<Money>(
            find.descendant(
              of: find.byKey(const ValueKey('total-spent-MNT')),
              matching: find.byType(Money),
            ),
          )
          .minor,
      5000000,
    );
    // Beside the sum, not under it.
    final sum = tester.getRect(find.byKey(const ValueKey('budget-sum')));
    final beside = tester.getRect(card);
    expect(beside.left, greaterThan(sum.right));
    expect(beside.top, lessThan(sum.bottom));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_spent_card.png'),
    );
    // Its link opens August's rows.
    await tester.tap(find.byKey(const ValueKey('sum-spent')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
    expect(find.text('August 2026'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('budget: the step band says the step, assigns what is spare '
      'and opens Savings (#487)', (tester) async {
    final db = await pumpLedger(tester);
    final day = DateTime(2026, 9, 16);
    // A month typed on Savings, so the numbers don't hang on the demo's
    // dates.
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    await settle(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '2000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    // The step they're on, by its name and marks, in the card beside the
    // sum.
    final band = find.byKey(const ValueKey('step-band'));
    expect(band, findsOneWidget);
    expect(
      find.descendant(of: band, matching: find.text('Build a safety net')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: band, matching: find.byType(SavingsPicture)),
      findsOneWidget,
    );
    // Nothing is assigned yet, so no plan has spoken for rent: the step
    // and its progress, and no button.
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    var data = (await tester.runAsync(db.loadLedger))!;
    final groceries = data.categories.firstWhere((c) => c.name == 'Groceries');
    await tester.tap(find.byKey(ValueKey('assigned-${groceries.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('assign-field')),
      '300000',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);
    // The first amount asks when the budget starts; one thing is asked at
    // a time, so the band waits under it.
    expect(find.byKey(const ValueKey('start-offer')), findsOneWidget);
    expect(band, findsNothing);
    await tester.tap(find.byKey(const ValueKey('start-keep')));
    await settle(tester);
    expect(band, findsOneWidget);
    // The popup from the month typed on Savings has gone by now.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    var r = Readiness.of(data, day);
    expect(r.current, ReadyStep.oneMonth);
    // What's spare after every plan has its share, no more than fills it:
    // the same figure Savings offers.
    final offer = r.offerFor(ReadyStep.oneMonth);
    expect(offer, greaterThan(0));
    expect(offer, lessThanOrEqualTo(r.notAssigned - r.spokenFor));
    final words =
        'Assign ${formatShort(offer, currency: Currency.mnt)} to Safety net';
    expect(find.descendant(of: band, matching: find.text(words)), findsOne);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_step_band.png'),
    );

    final had = r.fund;
    await tester.tap(find.byKey(const ValueKey('step-band-assign')));
    await settle(tester);
    await settle(tester);
    await settle(tester);
    await settle(tester);
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    r = Readiness.of(data, day);
    expect(r.fund, had + offer);
    // Nothing more is spare, or it's full: the button goes.
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);

    // One ⌘Z takes it back, and the offer with it.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    expect(Readiness.of(data, day).fund, had);
    expect(find.text(words), findsOneWidget);

    // A month that's over only shows what happened: no band.
    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    expect(band, findsNothing);
    // Nothing was spent in it either, so there's no card beside the sum.
    expect(find.byKey(const ValueKey('budget-next')), findsNothing);
    expect(find.byKey(const ValueKey('budget-spent')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('period-today')));
    await tester.pumpAndSettle();
    // The month after: the step and its progress, with nothing to click
    // but its name, since the step counts what the net holds today.
    await tester.tap(find.byKey(const ValueKey('period-next')));
    await tester.pumpAndSettle();
    expect(band, findsOneWidget);
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('period-today')));
    await tester.pumpAndSettle();

    // Its name opens Savings.
    await tester.tap(find.byKey(const ValueKey('step-band-title')));
    await tester.pumpAndSettle();
    expect(find.text('Now'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('budget: on step 2 the band offers the month\'s extra to the '
      'category that pays the debt (#487)', (tester) async {
    final db = await pumpLedger(tester);
    final day = DateTime(2026, 9, 16);
    // A month of ₮1,000,000, so one click on the band fills the net.
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    await settle(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('month-field')),
      '1000000',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    var data = (await tester.runAsync(db.loadLedger))!;
    final groceries = data.categories.firstWhere((c) => c.name == 'Groceries');
    final gifts = data.categories.firstWhere((c) => c.name == 'Gifts');
    await tester.tap(find.byKey(ValueKey('assigned-${groceries.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('assign-field')),
      '300000',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('start-keep')));
    await settle(tester);
    expect(find.text('Assign ₮1,000,000 to Safety net'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('step-band-assign')));
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    // It filled the step: said once, as a fact, and the app notes what the
    // net covered.
    expect(
      find.text('Safety net is full: ₮1,000,000, a month of expenses.'),
      findsOneWidget,
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[ReadyKeys.reached(ReadyStep.oneMonth)], '100000000');
    var r = Readiness.of(data, day);
    expect(r.current, ReadyStep.consumerDebt);

    // The band is on step 2 now: what is owed, and nothing to click but
    // its name while no extra is typed.
    final band = find.byKey(const ValueKey('step-band'));
    expect(
      find.descendant(of: band, matching: find.text('Eliminate debt')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('step-band-assign')), findsNothing);
    expect(find.byKey(const ValueKey('step-band-extra')), findsNothing);

    // ₮100,000 extra a month; the first debt is paid ₮200,000 a month out
    // of Gifts' row.
    final debt = r.debtsInOrder.first;
    await tester.runAsync(() async {
      await db.setPreference(ReadyKeys.extra, 'MNT:10000000');
      await db.setPreference(ReadyKeys.pay(debt.account.id), '20000000');
      await db.setPreference(
        '${BudgetKeys.loanPrefix}${debt.account.id}',
        '${gifts.id}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    data = (await tester.runAsync(db.loadLedger))!;
    r = Readiness.of(data, day);
    final offer = r.extraOffer!;
    expect(offer.category.id, gifts.id);
    expect(
      find.descendant(
        of: band,
        matching: find.text(
          'Assign ${formatShort(offer.offer, currency: Currency.mnt)} to Gifts',
        ),
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_step_band_debt.png'),
    );
    await tester.tap(find.byKey(const ValueKey('step-band-extra')));
    for (var i = 0; i < 4; i++) {
      await settle(tester);
    }
    data = (await tester.runAsync(db.loadLedger))!;
    expect(
      Budget.of(
        data,
        start: DateTime(2026, 9),
        end: DateTime(2026, 9, 30),
        today: day,
      ).lines[gifts.id]!.assigned,
      offer.total,
    );
    await tidy(tester, db);
  });

  testWidgets('savings: an open rate field stays with its debt as lines move', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      // Highest rate first: Visa leads until the loan's rate is raised.
      await db.setPreference(ReadyKeys.method, 'rate');
      await db.setPreference(ReadyKeys.rate(visa), '5 month');
      await db.setPreference(ReadyKeys.rate(loan), '0.1 month');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('debt-line-$id'))).dy;
    expect(top(visa), lessThan(top(loan)));

    // Visa's field is open with 9 typed when the loan's 6% moves it up.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$visa-rate-field')), '9');
    await tester.tap(find.byKey(ValueKey('debt-$loan-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$loan-rate-field')), '6');
    await tester.tap(find.byKey(ValueKey('debt-$loan-rate-save')));
    await settle(tester);
    expect(top(loan), lessThan(top(visa)));
    final field = find.descendant(
      of: find.byKey(ValueKey('debt-line-$visa')),
      matching: find.byKey(ValueKey('debt-$visa-rate-field')),
    );
    expect(field, findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, '9');
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate-save')));
    await settle(tester);
    final prefs = (await tester.runAsync(db.loadLedger))!.prefs;
    expect(prefs[ReadyKeys.rate(visa)], '9 month');
    expect(prefs[ReadyKeys.rate(loan)], '6 month');
    await tidy(tester, db);
  });

  testWidgets('savings: what a debt counts as, and a field it leaves behind', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    double shown(int id) => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byKey(ValueKey('debt-$id-role')),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    // "Debt to pay off" is every line's: said only on the line the pointer
    // is on, and its menu opens from there.
    expect(shown(visa), 0);
    expect(shown(loan), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getTopLeft(find.byKey(ValueKey('debt-line-$loan'))) +
          const Offset(20, 14),
    );
    await tester.pumpAndSettle();
    expect(shown(loan), 1);
    expect(shown(visa), 0);

    // The loan's payment field is open with 7 typed when it's marked paid in
    // full each month: brought back to debt to pay off, the field is closed.
    await tester.tap(find.byKey(ValueKey('debt-$loan-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$loan-field')), '7');
    await tester.tap(find.byKey(ValueKey('debt-$loan-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('debt-$loan-paidMonthly')));
    await settle(tester);
    expect(shown(loan), 1); // not the default: said on its line
    await tester.tap(find.byKey(ValueKey('debt-$loan-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('debt-$loan-consumer')));
    await settle(tester);
    expect(find.byKey(ValueKey('debt-line-$loan')), findsOneWidget);
    expect(find.byKey(ValueKey('pay-$loan-field')), findsNothing);
    expect(
      (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.pay(loan)],
      isNull,
    );
    await mouse.removePointer();
    await tidy(tester, db);
  });

  testWidgets('savings: two ways to pay off debt, side by side', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int visa, loan;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      loan = await db.createAccount(
        name: 'Khan loan',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: loan,
        date: DateTime(2026, 9, 1),
        balance: -500000000,
      );
      // Smallest first is Visa; highest rate first is the loan.
      await db.setPreference(ReadyKeys.rate(visa), '3 month');
      await db.setPreference(ReadyKeys.rate(loan), '4 month');
      await db.setPreference(ReadyKeys.pay(loan), '25000000');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<Map<String, String>> prefs() async =>
        (await tester.runAsync(db.loadLedger))!.prefs;
    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('debt-line-$id'))).dy;

    // No dates while a debt's payment isn't known; it says which.
    expect(
      find.text(
        'To see when it’s all paid off, add what you pay a month on '
        'Golomt Visa.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('method-smallest')), findsNothing);
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '60000');
    await tester.tap(find.byKey(ValueKey('pay-$visa-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.pay(visa)], '6000000');
    expect(find.text('Pays ₮60,000 a month'), findsOneWidget);

    // Extra on top, then both ways side by side, smallest first marked.
    await tester.tap(find.byKey(const ValueKey('extra-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('extra-field')), '100000');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((await prefs())[ReadyKeys.extra], 'MNT:10000000');
    expect(find.byKey(const ValueKey('method-smallest')), findsOneWidget);
    expect(find.byKey(const ValueKey('method-highestRate')), findsOneWidget);
    expect(find.byKey(const ValueKey('payoff-difference')), findsOneWidget);
    expect(top(visa), lessThan(top(loan)));
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/savings_payoff.png'),
    );

    // A click picks highest rate first: the list follows; ⌘Z takes it back.
    await tester.tap(find.byKey(const ValueKey('method-highestRate')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.method], 'rate');
    expect(top(loan), lessThan(top(visa)));
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await prefs())[ReadyKeys.method], isNull);

    // A debt picked by hand: the cards stay, neither marked; a click on one
    // follows it and clears the pick, and one ⌘Z brings both back.
    await tester.runAsync(() async {
      await db.setPreference(ReadyKeys.target, '$loan');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(top(loan), lessThan(top(visa)));
    expect(find.byKey(const ValueKey('method-smallest')), findsOneWidget);
    expect(find.byKey(const ValueKey('payoff-picked')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('method-smallest')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.target], isNull);
    expect(top(visa), lessThan(top(loan)));
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect((await prefs())[ReadyKeys.target], '$loan');

    // Esc closes a payment field without saving.
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '1');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('pay-$visa-field')), findsNothing);
    expect((await prefs())[ReadyKeys.pay(visa)], '6000000');

    // Emptied, a typed payment is taken off.
    await tester.tap(find.byKey(ValueKey('debt-$visa-pay')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('pay-$visa-field')), '');
    await tester.tap(find.byKey(ValueKey('pay-$visa-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.pay(visa)], isNull);
    await tidy(tester, db);
  });

  testWidgets('savings: the fields by mouse alone and by keys', (tester) async {
    final db = await pumpLedger(tester);
    late int visa;
    await tester.runAsync(() async {
      visa = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
    });
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<Map<String, String>> prefs() async =>
        (await tester.runAsync(db.loadLedger))!.prefs;
    final monthField = find.byKey(const ValueKey('month-field'));

    // Cancel closes the month without saving; focus is back on its button.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(monthField, '1500000');
    await tester.tap(find.byKey(const ValueKey('month-cancel')));
    await settle(tester);
    expect(monthField, findsNothing);
    expect((await prefs())[ReadyKeys.month], isNull);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'month-edit');

    // A click away closes it when nothing was typed, and keeps it when
    // something was.
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1200, 40));
    await tester.pumpAndSettle();
    expect(monthField, findsNothing);
    await tester.tap(find.byKey(const ValueKey('month-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(monthField, 'abc');
    await tester.tapAt(const Offset(1200, 40));
    await tester.pumpAndSettle();
    expect(monthField, findsOneWidget);

    // A wrong amount is said in words, and the words go with the next key.
    await tester.tap(find.byKey(const ValueKey('month-save')));
    await tester.pumpAndSettle();
    expect(find.text('Type an amount, like 2,000,000.'), findsOneWidget);
    await tester.enterText(monthField, '1500000');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-wrong')), findsNothing);

    // What's typed is still there after another page.
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(monthField).controller!.text, '1,500,000');
    await tester.tap(find.byKey(const ValueKey('month-save')));
    await settle(tester);
    expect((await prefs())[ReadyKeys.month], 'MNT:150000000');

    // On a rate, a click on "a year" keeps the cursor in the field, so
    // Enter still saves.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('debt-$visa-rate-field')), '24');
    await tester.tap(find.byKey(const ValueKey('rate-per-year')));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect((await prefs())[ReadyKeys.rate(visa)], '24 year');
    // Clicking the link again closes the field once, not twice.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsNothing);

    // Esc closes it after a click on its switch.
    await tester.tap(find.byKey(ValueKey('debt-$visa-rate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rate-per-year')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('debt-$visa-rate-field')), findsNothing);

    // A step's menu works by keys: Enter opens it, Enter picks.
    final menu = find.byKey(const ValueKey('step-future-menu'));
    await reveal(tester, menu);
    await tester.pumpAndSettle();
    Focus.of(
      tester.element(
        find.descendant(of: menu, matching: find.byType(Container)).first,
      ),
    ).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect((await prefs())[ReadyKeys.setAside], 'future');
    await tidy(tester, db);
  });

  testWidgets('savings: a goal added, opened in Edit and undone', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Savings'));
    await settle(tester);
    Future<LedgerData> load() async => (await tester.runAsync(db.loadLedger))!;
    final panel = find.byKey(const ValueKey('goal-panel'));
    final add = find.byKey(const ValueKey('goal-add'));
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('step-oneMonth')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    Future<void> press(Finder f) async {
      await reveal(tester, f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    // Esc closes it, focus back on Add a goal; Cancel does too.
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'goal-name');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'goal-add');
    await tester.tap(add);
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-cancel')));
    expect(panel, findsNothing);

    // What's missing is said under its field, in order.
    await tester.tap(add);
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    expect(find.text('Type a name'), findsOneWidget);
    // An example fills the name only.
    await press(find.byKey(const ValueKey('goal-example-0')));
    expect(find.byKey(const ValueKey('goal-wrong-name')), findsNothing);
    final amount = find.byKey(const ValueKey('goal-amount'));
    expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
    await tester.enterText(amount, '3000000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    // September to December: four months of ₮750,000, as Budget asks.
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('goal-will-ask'))).data,
      contains('₮750,000 a month'),
    );
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    expect(panel, findsNothing);
    var data = await load();
    final wedding = data.accounts.values.firstWhere((a) => a.name == 'Wedding');
    expect(data.prefs[ReadyKeys.goal(wedding.id)], 'yes');
    expect(data.prefs[ReadyKeys.leftOut(wedding.id)], 'yes');
    expect(data.plans[wedding.id]!.due, DateTime(2026, 12, 31));
    final card = find.byKey(ValueKey('goal-${wedding.id}'));
    expect(card, findsOneWidget);
    expect(find.byKey(ValueKey('goal-asks-${wedding.id}')), findsOneWidget);
    // One goal: no total.
    expect(find.byKey(const ValueKey('goals-total-0')), findsNothing);

    // Two: what they ask together, under the heading.
    await press(add);
    await tester.enterText(find.byKey(const ValueKey('goal-name')), 'Car');
    await tester.enterText(amount, '1200000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('goals-total-0'))).data,
      '₮1,050,000 this month to your goals',
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goals-total-0')), findsNothing);

    // Edit opens its Edit on Budget, where it's asked as a goal.
    await press(find.byKey(ValueKey('goal-edit-${wedding.id}')));
    await settle(tester);
    // On the Goal card: its date is the one it's ready by.
    expect(find.text('Ready by'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // ⌘Z takes the goal away, its mark too.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    data = await load();
    expect(data.accounts[wedding.id]?.deleted ?? true, isTrue);
    expect(data.prefs[ReadyKeys.goal(wedding.id)], isNull);

    // A name another category has opens that one's Edit on Budget.
    await tester.tap(find.text('Savings'));
    await settle(tester);
    await tester.scrollUntilVisible(
      add,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('step-oneMonth')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('goal-name')),
      'Groceries',
    );
    await tester.enterText(amount, '3000000');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('goal-date')),
        matching: find.byType(TextField),
      ),
      '2026.12.31',
    );
    await tester.pumpAndSettle();
    await press(find.byKey(const ValueKey('goal-save')));
    await settle(tester);
    // Its Edit is open, on its own card, not Goal's.
    expect(find.byKey(const ValueKey('category-note')), findsOneWidget);
    expect(find.text('Ready by'), findsNothing);
    expect(
      (await load()).accounts.values.where((a) => a.name == 'Groceries'),
      hasLength(1),
    );
    await tidy(tester, db);
  });

  testWidgets('savings: a month of expenses comes from the budget', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final groceries = (await db.loadLedger()).accounts.values.firstWhere(
        (a) => a.name == 'Groceries',
      );
      await db.restoreBudgetAmounts(
        groceries.id,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        [
          BudgetAmount(
            categoryId: groceries.id,
            date: DateTime(2026, 9),
            amount: 240000000,
          ),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsOneWidget,
    );
    // Still theirs to change.
    expect(find.text('Type your own amount'), findsOneWidget);

    // On Budget it sits apart, under Saved, and can't be deleted.
    final data = (await tester.runAsync(db.loadLedger))!;
    final net = data.accounts.values.where(isSafetyNet).single;
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    final heading = find.byKey(const ValueKey('budget-saved'));
    final row = find.byKey(ValueKey('category-${net.id}'));
    await reveal(tester, row);
    await tester.pumpAndSettle();
    expect(heading, findsOneWidget);
    // Saved is named above its row, the two starting level (#489).
    expect(
      tester.getTopLeft(row).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(heading).dy),
    );
    expect(tester.getTopLeft(row).dx, tester.getTopLeft(heading).dx);
    final groceries = find.byKey(
      ValueKey(
        'category-${data.categories.firstWhere((c) => c.name == 'Groceries').id}',
      ),
    );
    expect(groceries, findsOneWidget);
    await tester.tap(row, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-delete')), findsNothing);
    // Its Edit doesn't ask about a month of expenses: it's never in one.
    await tester.tap(find.byKey(const ValueKey('category-edit')));
    await tester.pumpAndSettle();
    expect(find.text('In a month of expenses?'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Another category's Edit does (owner, 2026-10-26): No leaves it out,
    // and ⌘Z puts it back.
    final gid = data.categories.firstWhere((c) => c.name == 'Groceries').id;
    await reveal(tester, find.byKey(ValueKey('category-menu-$gid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('category-menu-$gid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-edit')));
    await tester.pumpAndSettle();
    expect(find.text('In a month of expenses?'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('plan-in-month-no')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan-in-month-no')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('edit-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-save')));
    await settle(tester);
    Future<String?> leftOut() async =>
        (await tester.runAsync(db.loadLedger))!.prefs[ReadyKeys.leftOut(gid)];
    expect(await leftOut(), 'yes');
    await tester.tap(find.text('Savings'));
    await tester.pumpAndSettle();
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsNothing,
    );
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(await leftOut(), isNull);
    expect(
      find.text('A month of expenses: ₮2,400,000, from your budget'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('Safety net is built in: a ledger without one gets it, and a '
      'category already called that becomes it', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final theirs in [false, true]) {
      final db = AppDatabase(NativeDatabase.memory());
      int? made;
      await tester.runAsync(() async {
        await db.createAccount(name: 'Bank', type: AccountType.asset);
        if (theirs) made = await db.createCategory('Safety net');
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            builder: (context, child) => FitWindow(child: child!),
            home: LedgerScreen(db: db, clock: () => DateTime(2026, 9, 16, 10)),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await settle(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      final net = data.accounts.values.where(isSafetyNet).single;
      expect(net.name, 'Safety net');
      expect(
        data.categories.where((c) => c.name == 'Safety net'),
        hasLength(1),
      );
      if (theirs) expect(net.id, made);
      await tidy(tester, db);
    }
  });

  testWidgets('sidebar sections: the one you are in expands', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('Cash wallet'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    expect(find.text('Spending'), findsOneWidget); // the categories
    expect(find.text('Cash wallet'), findsNothing); // Ledger collapsed
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/section_budget.png'),
    );

    await tester.tap(find.text('Ledger'));
    await tester.pumpAndSettle();
    expect(find.text('Cash wallet'), findsOneWidget);
    expect(find.text('Spending'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('the ledger section spills open and closes quicker', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    double savingsTop() => tester.getTopLeft(find.text('Savings')).dy;
    final open = savingsTop();

    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(savingsTop(), inExclusiveRange(0, open)); // still closing
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Cash wallet'), findsNothing); // closed within 200 ms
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
    expect(find.text('Cash wallet'), findsNothing);
    await tester.tap(find.text('Ledger'));
    await tester.pump();
    expect(find.text('Cash wallet'), findsOneWidget);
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
  });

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
  });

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
    await tester.tap(find.byKey(const ValueKey('reconcile')));
    await tester.pumpAndSettle();
    final rent = find.byKey(const ValueKey('forecast-event-2026.09.20'));
    final card = find.byKey(const ValueKey('forecast-bill-card'));
    // The chart still reads: the bill still shows under the pointer.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(rent));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: card, matching: find.text('Zaisan Residence')),
      findsOneWidget,
    );
    // A click there goes nowhere, and nothing is reported: the register
    // hides scheduled rows while reconciling, so there was nothing to
    // offer in the first place (#395).
    await tester.tapAt(tester.getCenter(rent));
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await mouse.removePointer();
    expect(find.text('Edit'), findsNothing);
    expect(find.textContaining('Finish'), findsNothing);
    // The bill list still unfolds, and its lines lead nowhere either.
    await tester.tap(find.byKey(const ValueKey('forecast-bills')));
    await tester.pumpAndSettle();
    expect(find.text('Balance after'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('forecast-bill-line')).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Balance after'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('the forecast chart snaps to the nearest event', (tester) async {
    final db = await pumpLedger(tester);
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
  });

  testWidgets('the bill count lists every bill before payday', (tester) async {
    final db = await pumpLedger(tester);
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
  });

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
    expect(find.text('+₮383,600.00', findRichText: true), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('the header is the key to the row symbols', (tester) async {
    final db = await pumpLedger(tester);
    expect(find.text('Uncleared'), findsWidgets);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Uncleared').first));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_key_hover.png'),
    );
    await mouse.removePointer();
    await tidy(tester, db);
  });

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
  });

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

    // Clicking it again, or Esc, closes them.
    await tester.tap(find.text('Sakura Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tidy(tester, db);
  });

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
    // The payee suggestions also list "Sakura Coffee"; tap the register row.
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is Text && w.data == 'Sakura Coffee' && w.style?.fontSize == 14.5,
      ),
    );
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
    expect(find.textContaining('1 reconcile taken back'), findsOneWidget);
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
        'Saving takes back the reconcile of 09.10. Then reconcile that '
        'statement again.',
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
    expect(find.textContaining('1 reconcile taken back'), findsOneWidget);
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
  });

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
      await enter(tester);
      expect(focused(tester, 'New transaction — payee'), isTrue);
      // And the popup says what's missing, as a person would.
      expect(find.text('Enter a payee'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget); // nothing added yet
      await tidy(tester, db);
    });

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
        matching: _litGlow,
      );
      expect(lit, findsOneWidget);
      // Only that row: the others stay as they were.
      expect(_litGlow, findsOneWidget);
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
      expect(_litGlow, findsNothing);
      expect(find.text('Modern Nomads'), findsOneWidget);
      await tidy(tester, db);
    });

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
        find.ancestor(of: find.text('Unitel LLC'), matching: _litGlow),
        findsOneWidget,
      );
      await settle(tester);
      expect(_litGlow, findsNothing);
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
      expect(_litGlow, findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      expect(find.text('Unitel'), findsOneWidget);
      expect(_litGlow, findsNothing);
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
        matching: _litGlow,
      );
      expect(lit, findsOneWidget);
      // In the window, not under its foot.
      final box = tester.getRect(lit);
      expect(box.top, greaterThan(0));
      expect(box.bottom, lessThanOrEqualTo(760));
      await settle(tester);
      expect(_litGlow, findsNothing);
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
        find.widgetWithText(TextField, 'Search payee, memo, amount'),
        'Altan',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Altan Gadas LLC'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Altan Gadas LLC'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      // Date and amount show as text; payee, memo and category are fields.
      final fields = find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey &&
              '${(w.key as ValueKey).value}'.startsWith('edit-'),
        ),
        matching: find.byType(EditableText),
      );
      expect(fields, findsNWidgets(3));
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
  });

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
    expect(find.text('Clear the rows your bank shows'), findsOneWidget);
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

  testWidgets('a credit card shows what is owed, without warnings', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    expect(find.text('₮640,200.00 owed'), findsOneWidget); // sidebar
    await tester.tap(find.text('Golomt Visa'));
    await tester.pumpAndSettle();
    expect(find.text('Owed'), findsWidgets); // total line and Balance column
    expect(find.text('₮640,200.00', findRichText: true), findsWidgets);
    expect(find.textContaining('Below zero'), findsNothing);
    expect(find.text('₮0 owed after 09.25'), findsOneWidget);
    expect(find.text('1 payment · ₮640,200 through 10.16'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_card.png'),
    );
    await tidy(tester, db);
  });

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

  /// Ctrl (or ⌘ with [meta]) plus [key], outside the fake clock.
  Future<void> chord(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
    bool meta = false,
  }) => tester.runAsync(() async {
    final mod = meta
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(mod);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(mod);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });

  /// A tap whose handler writes to the database. Menu items act a frame
  /// after the tap, so pump before letting the write run.
  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    // A long list scrolls: a choice in it may be under its foot.
    if (find
        .ancestor(of: f, matching: find.byType(MenuItemButton))
        .evaluate()
        .isNotEmpty) {
      await reveal(tester, f);
      await tester.pumpAndSettle();
    }
    await tester.tap(f);
    await tester.pump();
    await tester.pump();
    await settle(tester);
    await settle(tester);
  }

  /// A tap whose action writes several times before its toast shows.
  Future<void> tapAndWrite(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      for (var i = 0; i < 10; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    });
    await settle(tester);
  }

  final payeeCell = find.byWidgetPredicate(
    (w) => w is Text && w.data == 'Sakura Coffee' && w.style?.fontSize == 14.5,
  );

  testWidgets(
    'the search key works again after clicking out of search',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      final db = await pumpLedger(tester);
      final search = find.widgetWithText(
        TextField,
        'Search payee, memo, amount',
      );
      bool searching() => tester.widget<TextField>(search).focusNode!.hasFocus;
      await chord(tester, LogicalKeyboardKey.keyF, meta: true);
      await tester.pumpAndSettle();
      expect(searching(), isTrue);
      // A click on nothing in particular (on a Mac that takes focus out of
      // the field): it must not fall where the screen's keys can't hear it.
      await tester.tapAt(const Offset(700, 80));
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
      await tester.tapAt(const Offset(700, 80));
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
      await tester.tapAt(const Offset(700, 80));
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
      await tester.tapAt(const Offset(700, 80));
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      await tidy(tester, db);
    },
  );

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
      // The row says whose paycheck it is, and the payday it was is gone.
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
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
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
  });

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
  });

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
          .widget<TextField>(find.byType(TextField).at(_amountAt(tester)))
          .controller!
          .text,
      '24',
    );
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
  });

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
    await tester.tap(find.byKey(const ValueKey('split-switch-way')));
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
  });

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
      find.widgetWithText(TextField, 'Search payee, memo, amount'),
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
  });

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
  });

  group('backups', () {
    testWidgets('a month without a copy elsewhere is said under Net worth', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final backups = Backups(db)
        ..elsewhere.value = CopiedElsewhere(
          since: DateTime(2026, 7, 1),
          copied: DateTime(2026, 8, 17, 21),
        );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: LedgerScreen(
              demo: true,
              db: db,
              backups: backups,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // 30 days is not yet worth saying.
      expect(find.byKey(const ValueKey('backup-reminder')), findsNothing);
      backups.elsewhere.value = CopiedElsewhere(
        since: DateTime(2026, 7, 1),
        copied: DateTime(2026, 8, 6, 21),
      );
      await tester.pump();
      expect(find.text('Last backup 41 days ago'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/backup_reminder.png'),
      );
      // Never copied: counted from when this computer first looked.
      backups.elsewhere.value = CopiedElsewhere(since: DateTime(2026, 7, 1));
      await tester.pump();
      expect(find.text('No backup yet'), findsOneWidget);
      // It leads to where a copy is made, which says the same thing.
      await tester.tap(find.byKey(const ValueKey('backup-reminder')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('back-up')), findsOneWidget);
      expect(
        find.text('Not yet · Back up to… saves a copy to another drive'),
        findsOneWidget,
      );
      backups.elsewhere.value = CopiedElsewhere(
        since: DateTime(2026, 7, 1),
        copied: DateTime(2026, 8, 6, 21),
      );
      await tester.pump();
      expect(find.text('2026.08.06 21:00'), findsOneWidget);
      // Copied today: nothing left to say.
      backups.elsewhere.value = CopiedElsewhere(
        since: DateTime(2026, 7, 1),
        copied: DateTime(2026, 9, 16, 9),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('backup-reminder')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('a daily copy that keeps failing shows under Net worth', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final backups = Backups(db)
        ..health.value = BackupHealth(
          newest: DateTime(2026, 9, 12, 8),
          failed: true,
        );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: LedgerScreen(
              demo: true,
              db: db,
              backups: backups,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // The sidebar shows only a dot on the gear; Settings says what's wrong.
      expect(find.byKey(const ValueKey('settings-alert')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('backup-failed')), findsOneWidget);
      expect(
        find.textContaining('the last one is from 2026.09.12 08:00'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/settings_failing.png'),
      );
      // A copy made again clears it.
      backups.health.value = BackupHealth(newest: DateTime(2026, 9, 16, 9));
      await tester.pump();
      expect(find.byKey(const ValueKey('settings-alert')), findsNothing);
      expect(find.text('Today 09:00 · on this computer'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('back up, then restore that copy after a check, and undo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dialogs = _FakeDialogs();
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('bb-restore'),
      ))!;
      final db = AppDatabase(
        NativeDatabase(File('${dir.path}/betterbudget.sqlite')),
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            home: LedgerScreen(
              demo: true,
              db: db,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 800));
      });
      await tester.pumpAndSettle();

      Future<void> run(Finder f) async {
        // File work started under the fake clock never finishes, so the
        // tap happens outside it. Dialogs still need frames between hops.
        await tester.runAsync(() async {
          await tester.tap(f);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        for (var i = 0; i < 3; i++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
        }
        await tester.pumpAndSettle();
      }

      Future<bool> unitel() async => (await tester.runAsync(
        () async =>
            (await db.loadLedger()).txns.any((t) => t.payee == 'Unitel'),
      ))!;

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.text('Backups'), findsOneWidget);

      // Cancelled dialogs do nothing.
      await run(find.byKey(const ValueKey('back-up')));
      await run(find.byKey(const ValueKey('restore')));
      expect(find.byType(Dialog), findsNothing);

      final saved = '${dir.path}/BetterBudget 20260916-093000.sqlite';
      dialogs.savePath = saved;
      await run(find.byKey(const ValueKey('back-up')));
      expect(
        find.text('Backed up · BetterBudget 20260916-093000.sqlite'),
        findsOneWidget,
      );

      // Delete Unitel in the ledger after the backup, then back to Settings.
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(await unitel(), isFalse);
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();

      dialogs.openPath = saved;
      // Cancel first: nothing changes, and the working copy goes.
      await run(find.byKey(const ValueKey('restore')));
      await run(find.byKey(const ValueKey('restore-cancel')));
      expect(find.byType(Dialog), findsNothing);
      expect(await unitel(), isFalse);
      expect(
        Directory('${dir.path}/Backups')
            .listSync()
            .where((f) => f.path.split('/').last.startsWith('incoming-')),
        isEmpty,
      );

      await run(find.byKey(const ValueKey('restore')));
      expect(find.text('Restore this backup?'), findsOneWidget);
      expect(find.text('2026.09.16  09:30'), findsOneWidget);
      expect(find.text('19 transactions · 4 accounts'), findsOneWidget);
      // A backup of this ledger says what it takes back, not what is here
      // now (#451 part 3).
      expect(find.text('18 transactions · 4 accounts'), findsNothing);
      expect(find.text('Since this backup was made'), findsOneWidget);
      expect(
        find.text('1 transaction deleted since comes back.'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/restore_dialog.png'),
      );

      await run(find.byKey(const ValueKey('restore-confirm')));
      expect(find.byType(Dialog), findsNothing);
      expect(
        find.text('Restored the copy from 2026.09.16 · what you had is saved'),
        findsOneWidget,
      );
      expect(await unitel(), isTrue);

      await run(find.text('Undo'));
      expect(
        find.text('Undone · Restored the copy from 2026.09.16'),
        findsOneWidget,
      );
      expect(await unitel(), isFalse);

      // The delete from before the restore can't be undone past it.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(await unitel(), isTrue);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Nothing to undo'), findsOneWidget);

      await tidy(tester, db);
      await tester.runAsync(() => dir.delete(recursive: true));
    });
  });

  testWidgets('a new ledger clears everything, keeps categories, and undoes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-new-ledger'),
    ))!;
    final db = AppDatabase(
      NativeDatabase(File('${dir.path}/betterbudget.sqlite')),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 9, 16, 10),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    Future<LedgerData> ledger() async =>
        (await tester.runAsync(() => db.loadLedger()))!;

    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('new-ledger')));
    await tester.pumpAndSettle();

    // Cancel changes nothing.
    await run(find.byKey(const ValueKey('new-ledger')));
    expect(find.text('Erase everything and start over?'), findsOneWidget);
    // Each account by name with its balance, as the sidebar shows it.
    final goes = find.byKey(const ValueKey('new-ledger-goes'));
    for (final t in [
      'TDB Checking',
      '₮4,182,450.00',
      'Golomt Visa',
      '₮640,200.00 owed',
      '19 transactions',
    ]) {
      expect(find.descendant(of: goes, matching: find.text(t)), findsOneWidget);
    }
    expect(find.text('Your 15 categories'), findsOneWidget);
    expect(
      find.text('Kept with no rows in them, ready for your real accounts.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('new-ledger-drop')));
    await tester.pumpAndSettle();
    expect(
      find.text('You’ll add categories again on the Budget page.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('new-ledger-keep')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ledger_dialog.png'),
    );
    await run(find.byKey(const ValueKey('new-ledger-cancel')));
    expect((await ledger()).txns, hasLength(19));

    await run(find.byKey(const ValueKey('new-ledger')));
    await run(find.byKey(const ValueKey('new-ledger-confirm')));
    expect(
      find.text('Everything erased · what you had is saved in Backups'),
      findsOneWidget,
    );
    var now = await ledger();
    expect(now.txns, isEmpty);
    expect(now.balanceSheetAccounts, isEmpty);
    expect(now.categories, hasLength(16)); // 14, Income and Safety net
    expect(
      Directory('${dir.path}/Backups').listSync().where(
        (f) => f.path.split('/').last.startsWith('before-new-ledger-'),
      ),
      hasLength(1),
    );

    // An emptied ledger isn't given the demo data again.
    await tester.runAsync(() => seedDemoIfEmpty(db, DateTime(2026, 9, 17)));
    expect((await ledger()).txns, isEmpty);

    await run(find.text('Undo'));
    now = await ledger();
    expect(now.txns, hasLength(19));
    expect(now.balanceSheetAccounts, hasLength(4));

    await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    expect((await ledger()).txns, isEmpty);

    await tidy(tester, db);
    await tester.runAsync(() => dir.delete(recursive: true));
  });

  test('a new ledger without categories starts with only Income', () async {
    final db = AppDatabase(NativeDatabase.memory());
    await seedDemoIfEmpty(db, DateTime(2026, 9, 16));
    await db.startNewLedger(DateTime(2026, 9, 16), keepCategories: false);
    final ledger = await db.loadLedger();
    expect(ledger.accounts.values.single, ledger.income);
    expect(ledger.txns, isEmpty);
    expect(await db.startedOwnLedger(), isTrue);
    await seedDemoIfEmpty(db, DateTime(2026, 9, 17));
    expect((await db.loadLedger()).accounts, hasLength(1));
    await db.close();
  });

  testWidgets('a late bill\'s note goes onto a second line in a narrow '
      'window, never cut (#556)', (tester) async {
    final db = await pumpLedger(tester, size: const Size(1000, 800));
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom Corporation monthly plan',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    final note = find.text('due 7 days ago · not in Working yet');
    expect(note, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(note);
    expect(paragraph.didExceedMaxLines, isFalse);
    final name = tester.getRect(find.text('Mobicom Corporation monthly plan'));
    final said = tester.getRect(note);
    // Under the name, not beside it, and all of it before the category.
    expect(said.top, greaterThanOrEqualTo(name.bottom));
    expect(
      said.right,
      lessThanOrEqualTo(
        tester.getRect(find.text('Phone & internet').last).left,
      ),
    );
    await tidy(tester, db);
  });

  testWidgets('old items say why Working may be off', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      // Uncleared for 34 days, and a bill 7 days past due, not confirmed.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 8, 13),
        today: DateTime(2026, 9, 16),
        payee: 'Skytel',
        counterAccountId: phone,
        amount: -2500000,
        memo: 'Prepaid',
      );
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      // What each account holds an uncleared row against: its statement
      // and its age (a card's holds sit longer), and cash nothing.
      UnclearedCheck? check(String name) => ledger.unclearedCheck(
        ledger.balanceSheetAccounts.firstWhere((a) => a.name == name).id,
      );
      expect(check('TDB Checking'), (
        statement: DateTime(2026, 9, 10),
        owed: false,
      ));
      expect(check('Khan Savings'), (statement: null, owed: false));
      expect(check('Golomt Visa'), (statement: null, owed: true));
      expect(check('Cash wallet'), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('due 7 days ago · not in Working yet'), findsOneWidget);
    expect(find.text('Mobicom'), findsOneWidget); // now the next scheduled
    // The only late one: no count.
    expect(find.byKey(const ValueKey('overdue-count')), findsNothing);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/overdue_row.png'),
    );

    // Unitel is from today: no note. Skytel is old enough to question.
    final skytel = find.text('Skytel', skipOffstage: false);
    await tester.scrollUntilVisible(
      find.text('Skytel'),
      120,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await reveal(tester, skytel);
    await tester.pumpAndSettle();
    // The 09.10 reconcile passed over it: that, not its age, is the doubt.
    expect(
      find.textContaining(' · not on the 09.10 statement', findRichText: true),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/stale_rows.png'),
    );

    // Confirming it keeps its due date, when auto-pay really left.
    await tester.drag(find.text('Skytel'), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump();
    expect(find.widgetWithText(TextField, '2026.09.09'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.text('Mobicom confirmed · ₮40,000'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // Confirmed, the list followed the bill down to its date (#546).
    await tester.drag(
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last,
      const Offset(0, 4000),
    );
    await tester.pumpAndSettle();
    expect(find.text('due 7 days ago · not in Working yet'), findsOneWidget);
    await tidy(tester, db);
  });

  Future<void> redo(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  /// A category with a monthly bill paid from TDB Checking, its bills
  /// scheduled as of [scheduledOn].
  Future<({int category, int checking})> billPlan(
    WidgetTester tester,
    AppDatabase db,
    String name,
    int amount,
    DateTime due, {
    DateTime? scheduledOn,
  }) async => (await tester.runAsync(() async {
    final ledger = await db.loadLedger();
    final checking = ledger.balanceSheetAccounts.first.id;
    final id = await db.createCategory(name);
    await db.setCategoryPlan(
      id,
      CategoryPlan(
        categoryId: id,
        kind: PlanKind.byDate,
        amount: amount,
        start: DateTime(due.year, due.month, 1),
        due: due,
        everyMonths: 1,
        paidFrom: checking,
      ),
    );
    await db.ensurePlanBills(scheduledOn ?? DateTime(2026, 9, 10), only: id);
    await db.ensurePlanBills(DateTime(2026, 9, 16), only: id);
    return (category: id, checking: checking);
  }))!;

  testWidgets('a late bill counts the other late ones, and its row asks '
      'about the row already in that may have paid it', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      for (final (payee, day) in [('Mobicom', 9), ('Univision', 12)]) {
        await db.postTransaction(
          date: DateTime(2026, 9, day),
          payee: payee,
          scheduled: true,
          lines: [
            (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
            (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
          ],
        );
      }
      // Typed from the bank app the day after it was due, never confirmed.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4150000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('due 7 days ago · not in Working yet'), findsOneWidget);
    expect(find.text('· 1 more overdue'), findsOneWidget);

    // Asked on the bill's row, without opening it, and under the forecast.
    expect(find.text('Paid on 09.10? Mobicom, −₮41,500.00'), findsOneWidget);
    expect(
      find.text(
        "A payment may already be made. It's counted until you say yes.",
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/looks_paid.png'),
    );
    // Opening it to confirm asks the same.
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Mobicom paid.'), findsOneWidget);
    // Univision is the next, and the only late one left.
    expect(find.text('due 4 days ago · not in Working yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('overdue-count')), findsNothing);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    expect(find.byKey(const ValueKey('forecast-maybe-paid')), findsNothing);

    await tapAndWait(tester, find.text('Undo'));
    expect(find.text('due 7 days ago · not in Working yet'), findsOneWidget);
    expect(find.text('· 1 more overdue'), findsOneWidget);
    await redo(tester);
    expect(find.text('due 4 days ago · not in Working yet'), findsOneWidget);

    // Nothing like it in the account: Confirm opens with no such line.
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('an open Edit scrolled far out of sight keeps what was typed', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final taxi = ledger.categories.firstWhere((c) => c.name == 'Transport');
      for (var i = 0; i < 60; i++) {
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 8, 1),
          today: DateTime(2026, 9, 16),
          payee: 'Taxi $i',
          counterAccountId: taxi.id,
          amount: -500000,
        );
      }
    });
    await settle(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Unitel'),
      'Unitel postpaid plan',
    );
    // The register's list: the open row's fields scroll sideways.
    final list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await tester.scrollUntilVisible(
      find.text('Taxi 59'),
      400,
      scrollable: list,
    );
    // Out of sight, the row isn't built at all; what was typed is kept.
    expect(find.byType(EntryRow, skipOffstage: false), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Unitel postpaid plan'),
      -400,
      scrollable: list,
    );
    expect(
      find.widgetWithText(TextField, 'Unitel postpaid plan'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('the Paid on line scrolls to a row far down the list', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      // Paid six days early: a dozen rows down, past the foot of the window.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 3),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    final row = find.byWidgetPredicate(
      (w) => w is Text && w.data == 'Mobicom' && w.style?.fontSize == 14.5,
    );
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text('Paid on 09.03? Mobicom, −₮40,000.00'), findsOneWidget);
    expect(row.hitTestable(), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('looks-paid-text')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
    await settle(tester);
    expect(row.hitTestable(), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a category’s bill paid by a row in that category: Yes ties '
      'it and schedules the next; Not this payment brings it back', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'СӨХ',
      27000000,
      DateTime(2026, 9, 12),
    );
    final fee = plan.category;
    late int paid;
    await tester.runAsync(() async {
      // The bank's row for it: its own payee, filed under the category.
      paid = await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'IB TRANSFER 0412',
        counterAccountId: fee,
        amount: -27000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // The plan's bills still scheduled, and what the bank's row is tied to.
    Future<void> expectState(List<DateTime> coming, int? tied) async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      expect(
        [
          for (final x in ledger.txns)
            if (x.planCategoryId == fee && x.scheduled) x.date,
        ]..sort(),
        coming,
      );
      expect(ledger.txns.firstWhere((x) => x.id == paid).planCategoryId, tied);
    }

    // Late, so October's is scheduled too.
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    expect(find.text('due 4 days ago · not in Working yet'), findsOneWidget);

    const line = 'Paid on 09.14? IB TRANSFER 0412, −₮270,000.00';
    int outlined() =>
        tester.widgetList<Container>(find.byType(Container)).where((c) {
          final d = c.decoration;
          return d is BoxDecoration &&
              d.border is Border &&
              (d.border! as Border).top.color == Mid.blueEdge;
        }).length;
    expect(find.text(line), findsOneWidget);
    await tapAndWait(tester, find.text('Confirm'));
    expect(find.text(line), findsOneWidget);
    // The line leads to the row it names.
    final before = outlined();
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-text')));
    expect(outlined(), before + 1);
    expect(find.text('IB TRANSFER 0412').hitTestable(), findsOneWidget);
    await tapAndWait(tester, find.text('Cancel'));
    expect(outlined(), before - 1); // the open row's outline went too

    // The Scheduled tab lists no rows already in: it is drawn under the line.
    await tapAndWait(tester, find.text('Scheduled').first);
    expect(find.text(line), findsOneWidget);
    expect(find.byKey(const ValueKey('already-in-row')), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/looks_paid_scheduled.png'),
    );

    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('СӨХ paid. Next due 10.12.'), findsOneWidget);
    // The row is the bill paid, and October's is the one waiting.
    await expectState([DateTime(2026, 10, 12)], fee);

    await tapAndWait(tester, find.text('Undo'));
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    await redo(tester);
    await expectState([DateTime(2026, 10, 12)], fee);

    // It wasn't: the row's own bar says so, and September's comes back.
    await tapAndWait(tester, find.text('All').first);
    await tapAndWait(tester, find.text('IB TRANSFER 0412'));
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(
      find.text("Not the СӨХ payment. It's still due 09.12."),
      findsOneWidget,
    );
    await expectState([DateTime(2026, 9, 12), DateTime(2026, 10, 12)], null);
    // And it doesn't ask about that row again.
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tapAndWait(tester, find.text('Undo'));
    await expectState([DateTime(2026, 10, 12)], fee);
    await tidy(tester, db);
  });

  testWidgets('a split saved over two categories pays both their payments, '
      'with one Undo (#714)', (tester) async {
    final db = await pumpLedger(tester);
    final due = DateTime(2026, 9, 12);
    final fee = await billPlan(tester, db, 'СӨХ', 9000000, due);
    final water = await billPlan(tester, db, 'Water', 1000000, due);
    late int paid;
    await tester.runAsync(() async {
      paid = await db.postSplit(
        accountId: fee.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'IB TRANSFER 0412',
        splits: [
          (categoryId: fee.category, amount: -9000000),
          (categoryId: water.category, amount: -1000000),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // Each bill's row asks, with its own part of the row.
    expect(
      find.text('Paid on 09.16? IB TRANSFER 0412, −₮90,000.00'),
      findsOneWidget,
    );
    expect(
      find.text('Paid on 09.16? IB TRANSFER 0412, −₮10,000.00'),
      findsOneWidget,
    );
    Future<List<(int?, DateTime)>> coming() async => [
      for (final x in (await tester.runAsync(db.loadLedger))!.txns)
        if (x.scheduled &&
            (x.planCategoryId == fee.category ||
                x.planCategoryId == water.category))
          (x.planCategoryId, x.date),
    ];
    final before = (await coming()).toSet();

    // Saved from its editor: both are paid, without asking.
    await tapAndWait(tester, find.text('IB TRANSFER 0412'));
    await tapAndWait(tester, find.text('Edit'));
    await tester.enterText(
      find.widgetWithText(TextField, 'IB TRANSFER 0412'),
      'Church',
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    });
    await settle(tester);
    expect(find.text('СӨХ and Water payments made.'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    expect((await coming()).toSet(), {
      (fee.category, DateTime(2026, 10, 12)),
      (water.category, DateTime(2026, 10, 12)),
    });

    await tapAndWait(tester, find.text('Undo'));
    expect((await coming()).toSet(), before);
    await redo(tester);
    expect(await coming(), hasLength(2));

    // The row's bar, still open on it, names each, and taking one back
    // leaves the other.
    expect(find.text('Not the СӨХ payment'), findsOneWidget);
    expect(find.text('Not the Water payment'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/split_pays_two.png'),
    );
    await tapAndWrite(
      tester,
      find.byKey(ValueKey('not-this-bill-${water.category}')),
    );
    expect((await coming()).toSet(), {
      (fee.category, DateTime(2026, 10, 12)),
      (water.category, due),
      (water.category, DateTime(2026, 10, 12)),
    });
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(
      ledger.txns.singleWhere((x) => x.id == paid).planCategoryId,
      fee.category,
    );
    await tidy(tester, db);
  });

  testWidgets('a payment from another account names that account', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      final golomt = await db.createAccount(
        name: 'Golomt',
        type: AccountType.asset,
      );
      await db.postTransaction(
        date: DateTime(2026, 9, 15),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: golomt,
        date: DateTime(2026, 9, 13),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Paid on 09.13? Mobicom, −₮40,000.00, from Golomt'),
      findsOneWidget,
    );
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Mobicom paid.'), findsOneWidget);
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('No asks no more about that row, with undo', (tester) async {
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'Mobicom',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -4000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 4000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'Mobicom',
        counterAccountId: phone,
        amount: -4000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-no')));
    expect(
      find.text("Not the Mobicom payment. It's still due 09.09."),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    expect(find.text('due 7 days ago · not in Working yet'), findsOneWidget);
    await tapAndWait(tester, find.text('Undo'));
    expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a bill paid in part: the window asks, and the rest stays '
      'scheduled on its date for the second payment', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Интернэт',
      12000000,
      DateTime(2026, 9, 12),
    );
    await tester.runAsync(() async {
      // Half from the flatmate's share.
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 12),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: plan.category,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    Future<List<(DateTime, int)>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == plan.category && x.scheduled)
            (
              x.date,
              x.entries.firstWhere((e) => e.accountId == plan.checking).amount,
            ),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
    }

    expect(find.text('Paid on 09.12? Univision, −₮60,000.00'), findsOneWidget);
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Is ₮60,000 still to pay?'), findsOneWidget);
    expect(
      find.text('You paid ₮60,000 of the ₮120,000 Интернэт payment.'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/bill_question_part.png'),
    );
    await tapAndWrite(tester, find.text('Yes, pay the rest by 09.12'));
    expect(
      find.text('Интернэт: ₮60,000 still to pay, due 09.12.'),
      findsOneWidget,
    );
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -12000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await redo(tester);
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    // Not this payment on the half puts the whole bill back, and undo the rest.
    await tapAndWait(tester, find.text('All').first);
    await tapAndWait(tester, find.text('Univision').first);
    await reveal(tester, find.byKey(const ValueKey('not-this-bill')));
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -12000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [
      (DateTime(2026, 9, 12), -6000000),
      (DateTime(2026, 10, 12), -12000000),
    ]);

    // The second half pays what was still to pay.
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: plan.category,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Paid on 09.15? Univision, −₮60,000.00'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Paid on 09.15? Univision, −₮60,000.00'), findsOneWidget);
    await tapAndWrite(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Интернэт paid. Next due 10.12.'), findsOneWidget);
    expect(await coming(), [(DateTime(2026, 10, 12), -12000000)]);
    await tidy(tester, db);
  });

  testWidgets('one payment for two months pays both bills', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Цахилгаан',
      8750000,
      DateTime(2026, 8, 20),
      scheduledOn: DateTime(2026, 8, 10),
    );
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'УБЦТС',
        counterAccountId: plan.category,
        amount: -17500000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    Future<List<DateTime>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == plan.category && x.scheduled) x.date,
      ]..sort();
    }

    expect(await coming(), [DateTime(2026, 8, 20), DateTime(2026, 9, 20)]);
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    expect(find.text('Did this cover 2 Цахилгаан payments?'), findsOneWidget);
    expect(
      find.text('The payments due 08.20 and 09.20 are ₮87,500 each.'),
      findsOneWidget,
    );
    await tapAndWrite(tester, find.text('Yes, both payments'));
    expect(
      find.text('2 Цахилгаан payments made. Next due 10.20.'),
      findsOneWidget,
    );
    expect(await coming(), [DateTime(2026, 10, 20)]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [DateTime(2026, 8, 20), DateTime(2026, 9, 20)]);
    await redo(tester);
    expect(await coming(), [DateTime(2026, 10, 20)]);
    // Not this payment brings back both months it paid.
    await tapAndWait(tester, find.text('УБЦТС'));
    await tapAndWrite(tester, find.byKey(const ValueKey('not-this-bill')));
    expect(await coming(), [
      DateTime(2026, 8, 20),
      DateTime(2026, 9, 20),
      DateTime(2026, 10, 20),
    ]);
    await tidy(tester, db);
  });

  testWidgets('a bill confirmed as usual has no Not this payment', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 16),
    );
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final bill = ledger.txns.firstWhere(
        (x) =>
            x.planCategoryId == plan.category &&
            x.scheduled &&
            x.date == DateTime(2026, 9, 16),
      );
      await db.editTransaction(
        transactionId: bill.id,
        accountId: plan.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        confirm: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.text('Netflix').first);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.byKey(const ValueKey('not-this-bill')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'No payment this time: the next is scheduled and its money stays',
    (tester) async {
      final db = await pumpLedger(tester);
      final plan = await billPlan(
        tester,
        db,
        'Netflix',
        2000000,
        DateTime(2026, 9, 20),
      );
      Future<List<DateTime>> coming() async {
        final ledger = (await tester.runAsync(db.loadLedger))!;
        return [
          for (final x in ledger.txns)
            if (x.planCategoryId == plan.category && x.scheduled) x.date,
        ]..sort();
      }

      await tester.pumpAndSettle();
      await tapAndWait(tester, find.text('Scheduled').first);
      await tapAndWait(tester, find.text('Netflix').first);
      expect(find.byKey(const ValueKey('no-bill')), findsOneWidget);
      await tapAndWrite(tester, find.byKey(const ValueKey('no-bill')));
      expect(
        find.text('No Netflix payment on 09.20. The next one is due 10.20.'),
        findsOneWidget,
      );
      expect(await coming(), [DateTime(2026, 10, 20)]);
      await tapAndWait(tester, find.text('Undo'));
      expect(await coming(), [DateTime(2026, 9, 20)]);
      await tidy(tester, db);
    },
  );

  // A bill's Edit, opened from its amount: its switch is turned and Save
  // pressed (#365).
  Future<void> flipBill(WidgetTester tester, int id) async {
    final amount = find.byKey(ValueKey('plan-note-$id'));
    await tester.scrollUntilVisible(
      amount,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(amount);
    await tester.pumpAndSettle();
    final flip = find.descendant(
      of: find.byKey(ValueKey('category-editor-$id')),
      matching: find.byType(Switch),
    );
    await reveal(tester, flip);
    await tester.pumpAndSettle();
    await tester.tap(flip);
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('edit-save')));
    await tapAndWrite(tester, find.byKey(const ValueKey('edit-save')));
  }

  testWidgets('a bill is one line, and skipping it is a switch in its Edit, '
      'this month and further ahead, and switching it back on (#357, #365)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    Future<List<DateTime>> coming() async {
      final ledger = (await tester.runAsync(db.loadLedger))!;
      return [
        for (final x in ledger.txns)
          if (x.planCategoryId == id && x.scheduled) x.date,
      ]..sort();
    }

    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    // One line: no sentence under the name, no Skip link on it.
    expect(find.text('Skip this bill'), findsNothing);
    expect(find.byKey(ValueKey('plan-note-$id')), findsOneWidget);

    // This month's has a row: No payment this time. Nothing was set aside, so
    // the popup doesn't say any stays.
    await flipBill(tester, id);
    expect(
      find.text('No Netflix payment on 09.20. The next one is due 10.20.'),
      findsOneWidget,
    );
    expect(await coming(), [DateTime(2026, 10, 20)]);
    await tapAndWait(tester, find.text('Undo'));
    expect(await coming(), [DateTime(2026, 9, 20)]);

    // November's has no row yet.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
    }
    await flipBill(tester, id);
    expect(
      find.text('No Netflix payment on 11.20. The next one is due 12.20.'),
      findsOneWidget,
    );
    await settle(tester);
    // The row says so in its one spot; November asks nothing now.
    expect(find.byKey(ValueKey('plan-state-$id')), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.byKey(ValueKey('plan-assign-$id')), findsNothing);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/budget_bill_skipped.png'),
    );
    expect(await coming(), [DateTime(2026, 9, 20)]);
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(Budget.skippedBills(ledger, ledger.plans[id]!), {
      DateTime(2026, 11, 20),
    });

    Future<Set<DateTime>> skipped() async {
      final l = (await tester.runAsync(db.loadLedger))!;
      return Budget.skippedBills(l, l.plans[id]!);
    }

    Future<void> keys(LogicalKeyboardKey key) async {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    // Undo takes the skip back, redo skips again (#363).
    await keys(LogicalKeyboardKey.keyZ);
    expect(await skipped(), isEmpty);
    await keys(LogicalKeyboardKey.keyY);
    expect(await skipped(), {DateTime(2026, 11, 20)});

    await flipBill(tester, id);
    expect(find.text('The Netflix payment on 11.20 is back.'), findsOneWidget);
    await settle(tester);
    expect(find.text('Skipped'), findsNothing);
    expect(await skipped(), isEmpty);
    // Undo of Bring it back skips it again; redo brings it back.
    await keys(LogicalKeyboardKey.keyZ);
    expect(await skipped(), {DateTime(2026, 11, 20)});
    await keys(LogicalKeyboardKey.keyY);
    expect(await skipped(), isEmpty);
    await tidy(tester, db);
  });

  testWidgets('a bill’s switch turned and Edit cancelled skips nothing, and '
      'its Edit shows the bill as skipped once it is (#365)', (tester) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Netflix',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    final amount = find.byKey(ValueKey('plan-note-$id'));
    await tester.scrollUntilVisible(
      amount,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(amount);
    await tester.pumpAndSettle();
    final flip = find.descendant(
      of: find.byKey(ValueKey('category-editor-$id')),
      matching: find.byType(Switch),
    );
    await reveal(tester, flip);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(flip).value, isTrue);
    await tester.tap(flip);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(flip).value, isFalse);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    final ledger = (await tester.runAsync(db.loadLedger))!;
    expect(Budget.skippedBills(ledger, ledger.plans[id]!), isEmpty);
    expect(find.text('Skipped'), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a card’s payment skipped says the balance is still owed, and '
      'a bill still waiting from a month that is over can be skipped (#363)', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Visa card',
      2000000,
      DateTime(2026, 9, 20),
    );
    final id = plan.category;
    await tester.runAsync(() async {
      final card = await db.addAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      await db.setPreference('${BudgetKeys.loanPrefix}$card', '$id');
    });
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await settle(tester);
    await flipBill(tester, id);
    expect(
      find.text(
        'No Visa card payment on 09.20. The balance is still owed. '
        'The next one is due 10.20.',
      ),
      findsOneWidget,
    );

    // A bill still waiting from August, which is over, can be skipped on
    // August's page.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final late = await db.createCategory('Water');
      await db.setCategoryPlan(
        late,
        CategoryPlan(
          categoryId: late,
          kind: PlanKind.byDate,
          amount: 1000000,
          start: DateTime(2026, 8, 1),
          due: DateTime(2026, 8, 20),
          everyMonths: 1,
          paidFrom: checking,
        ),
      );
      await db.postTransaction(
        date: DateTime(2026, 8, 20),
        scheduled: true,
        planCategoryId: late,
        lines: [
          (accountId: checking, amount: -1000000, cleared: Cleared.uncleared),
          (accountId: late, amount: 1000000, cleared: Cleared.uncleared),
        ],
      );
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('period-prev')));
    await tester.pumpAndSettle();
    final water = find.byKey(
      ValueKey(
        'category-${(await tester.runAsync(db.loadLedger))!.categories.firstWhere((c) => c.name == 'Water').id}',
      ),
    );
    await tester.scrollUntilVisible(
      water,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    // Its Edit holds the switch for August's bill.
    final waterId = (await tester.runAsync(db.loadLedger))!.categories
        .firstWhere((c) => c.name == 'Water')
        .id;
    await tester.tap(find.byKey(ValueKey('plan-note-$waterId')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(ValueKey('category-editor-$waterId')),
        matching: find.byType(Switch),
      ),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  testWidgets('a row filed under a bill’s category pays it, with no question', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final plan = await billPlan(
      tester,
      db,
      'Airtime',
      4150000,
      DateTime(2026, 9, 20),
    );
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final groceries = ledger.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await db.postSimple(
        accountId: plan.checking,
        date: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 16),
        payee: 'MOBICOM CORP',
        counterAccountId: groceries,
        amount: -4150000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.text('MOBICOM CORP'));
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    await tapAndWrite(
      tester,
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Airtime'),
      ),
    );
    expect(find.text('Airtime paid. Next due 10.20.'), findsOneWidget);
    // On the Budget page it sits under Bills with no ring, and its line
    // says the day it was paid (#274, #241).
    await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('section-budget')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('budget-section-bill')), findsOneWidget);
    expect(find.byKey(ValueKey('used-${plan.category}')), findsNothing);
    expect(find.text('paid 09.16'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('a bill typed by hand, paid in part: the rest keeps its payee '
      'and memo, and the row that paid part isn’t asked about again', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    late int bill;
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final phone = ledger.categories
          .firstWhere((c) => c.name == 'Phone & internet')
          .id;
      bill = await db.postTransaction(
        date: DateTime(2026, 9, 14),
        payee: 'Univision',
        memo: 'Flat 4',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -12000000, cleared: Cleared.uncleared),
          (accountId: phone, amount: 12000000, cleared: Cleared.uncleared),
        ],
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'Univision',
        counterAccountId: phone,
        amount: -6000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const ValueKey('looks-paid-yes')));
    await tapAndWrite(tester, find.text('Yes, pay the rest by 09.14'));
    expect(
      find.text('Univision: ₮60,000 still to pay, due 09.14.'),
      findsOneWidget,
    );
    final ledger = (await tester.runAsync(db.loadLedger))!;
    final rest = ledger.txns.firstWhere((x) => x.id == bill);
    expect(
      (rest.payee, rest.memo, rest.scheduled),
      ('Univision', 'Flat 4', true),
    );
    expect(rest.entries.map((e) => e.amount.abs()).toSet(), {6000000});
    expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets(
    'confirming a scheduled transfer still names the one already in',
    (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final ledger = await db.loadLedger();
        final accounts = ledger.balanceSheetAccounts;
        final checking = accounts.first.id;
        final savings = accounts.firstWhere((a) => a.name == 'Khan Savings').id;
        await db.postTransaction(
          date: DateTime(2026, 9, 14),
          payee: '',
          scheduled: true,
          lines: [
            (
              accountId: checking,
              amount: -10000000,
              cleared: Cleared.uncleared,
            ),
            (accountId: savings, amount: 10000000, cleared: Cleared.uncleared),
          ],
        );
        await db.postTransaction(
          date: DateTime(2026, 9, 14),
          payee: '',
          lines: [
            (
              accountId: checking,
              amount: -10000000,
              cleared: Cleared.uncleared,
            ),
            (accountId: savings, amount: 10000000, cleared: Cleared.uncleared),
          ],
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // Not on its row: a transfer is no bill.
      expect(find.byKey(const ValueKey('looks-paid')), findsNothing);
      // The soonest scheduled row, so its Confirm is the first.
      await tapAndWait(tester, find.text('Confirm').first);
      expect(find.byKey(const ValueKey('looks-paid')), findsOneWidget);
      await tidy(tester, db);
    },
  );

  testWidgets('a late salary is named and not counted', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    // The seed's salary is due 10.10; open the app on 10.12, before it's
    // confirmed. Rent (09.20), the card payment and childcare are overdue too.
    await tester.runAsync(() async {
      await seedDemoIfEmpty(db, DateTime(2026, 9, 16));
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 10, 12, 10),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('30 days'), findsOneWidget);
    // The amount and how late, not a name or a date that reads like money.
    expect(find.text('+₮2,500,000 in, 2 days late'), findsOneWidget);
    expect(find.text(' · not counted'), findsOneWidget);
    // Only the header: the register below isn't what this is about.
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_late_income.png'),
    );

    // The bill list says which bills are past due and counted as today.
    await tester.tap(find.byKey(const ValueKey('forecast-bills')));
    await tester.pumpAndSettle();
    expect(
      find.text(' · due 22 days ago'),
      findsOneWidget,
    ); // rent, in the list
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Clicking the note opens the salary, ready to confirm.
    await tester.tap(find.byKey(const ValueKey('forecast-late')));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Sakura Coffee'), findsNothing); // Scheduled tab
    await tidy(tester, db);
  });

  testWidgets('a salary confirmed short keeps the rest owed, undone as one', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Scheduled'));
    await tester.pumpAndSettle();

    // A bill that came in lower asks nothing.
    await tester.tap(find.text('Confirm').first);
    await tester.pump();
    await tester.pump();
    tester.testTextInput.enterText('1700000');
    await tester.pump();
    expect(find.byKey(const ValueKey('owed-line')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // The salary (last scheduled) came in at half.
    await tester.tap(find.text('Confirm').last);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('owed-line')), findsNothing); // as planned
    tester.testTextInput.enterText('1250000');
    await tester.pump();
    expect(find.text('₮1,250,000 less than planned:'), findsOneWidget);
    expect(find.text('Still owed, due 10.10'), findsOneWidget);
    await tester.pump(
      const Duration(milliseconds: 200),
    ); // row finishes growing
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/confirm_short.png'),
    );
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.text(
        'Altan Gadas LLC confirmed early · ₮1,250,000 · ₮1,250,000 still owed, due 10.10 · entered today, 09.16',
      ),
      findsOneWidget,
    );
    Future<List<int>> salaries() async => (await tester.runAsync(
      () async => [
        for (final r in checking(await db.loadLedger()).scheduled)
          if (r.payee == 'Altan Gadas LLC') r.amount,
      ],
    ))!;
    expect(await salaries(), [125000000]);

    await tester.runAsync(() async {
      await tester.tap(find.text('Undo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(await salaries(), [250000000]);
    // Redo brings back both halves.
    await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
    await settle(tester);
    expect(await salaries(), [125000000]);
    await chord(tester, LogicalKeyboardKey.keyZ);
    await settle(tester);
    expect(await salaries(), [250000000]);

    // Paid in full: nothing kept.
    await tester.tap(find.text('Confirm').last);
    await tester.pump();
    await tester.pump();
    tester.testTextInput.enterText('2400000');
    await tester.pump();
    // ₮100,000 short is a small difference: Paid in full is chosen.
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(const ValueKey('owed-full')),
              matching: find.byType(Icon),
            ),
          )
          .icon,
      Icons.radio_button_checked_rounded,
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm').last);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.textContaining('₮2,400,000, planned ₮2,500,000'),
      findsOneWidget,
    );
    expect(await salaries(), isEmpty);
    await tidy(tester, db);
  });

  testWidgets('on payday the warning waits for the salary', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    // The seed's salary is due 10.10; it's 10.10 and a ₮2,000,000 bill is due
    // on 10.15.
    await tester.runAsync(() async {
      await seedDemoIfEmpty(db, DateTime(2026, 9, 16));
      final ledger = await db.loadLedger();
      await db.postSimple(
        accountId: ledger.balanceSheetAccounts.first.id,
        date: DateTime(2026, 10, 15),
        today: DateTime(2026, 10, 10),
        payee: 'МУИС',
        counterAccountId: ledger.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -200000000,
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 10, 10, 9),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Runs out 10.15 unless ₮2,500,000 due today comes'),
      findsOneWidget,
    );
    expect(find.text('+₮2,500,000 in, due today'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('under water the whole time: ₮0 stays on the chart', (
    tester,
  ) async {
    // The chart is framed on the money that moves, so an account whose every
    // balance is negative has no ₮0 inside its own range. Without forcing it
    // in, the zero line, the coral fill and the coral half of the stroke all
    // went, and a drowning account drew exactly like a healthy one.
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'МУИС',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Tuition',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '5000000');
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // Today is already below zero, and every day after it is too.
    expect(find.textContaining('−₮817,550'), findsWidgets);
    await expectLater(
      find.byType(ForecastPanel),
      matchesGoldenFile('goldens/forecast_under_water.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('a future bill turns the forecast into a warning', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    await tester.tap(find.widgetWithText(TextField, 'Date'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Date'), '09.30');
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'МУИС',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      'Tuition',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '₮0.00'),
      '2000000+100000',
    );
    // The write is real SQLite I/O, so let it run outside the fake clock.
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // No headline: the chart says it, going coral under ₮0 with the dip's
    // own figure (ADR 0004, "The forecast's chart does the talking"). The
    // sidebar carries the words, for an account you aren't on: a line
    // under the account's balance (owner, 2026-11-14, #461).
    final short = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('runs-out-'),
    );
    expect(short, findsOneWidget);
    expect(tester.widget<Text>(short).data, 'Runs out on 09.30');
    expect(find.textContaining('Runs out on'), findsOneWidget);
    // Its tooltip names the first dip, what it would take to stay above
    // zero that day; the headline keeps the lowest point.
    expect(
      find.byTooltip('Runs out on 09.30 · ₮357,750 short'),
      findsOneWidget,
    );
    // The entry row stays open with a blinking cursor; hold it steady so the
    // capture doesn't depend on when it's taken.
    EditableText.debugDeterministicCursor = true;
    addTearDown(() => EditableText.debugDeterministicCursor = false);
    // The row refocuses its payee once the save has come back.
    await settle(tester);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_short.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('a late bill bigger than the balance: the sidebar says the '
      'account runs out today (#461)', (tester) async {
    final db = await pumpLedger(tester);
    // A scheduled ₮5,000,000 bill a week late, against ₮4,182,450: the
    // forecast counts a late bill as due today, so today is the day.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      final tuition = ledger.categories
          .firstWhere((c) => c.name == 'Tuition')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 9),
        payee: 'МУИС',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -500000000, cleared: Cleared.uncleared),
          (accountId: tuition, amount: 500000000, cleared: Cleared.uncleared),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    final short = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('runs-out-'),
    );
    expect(short, findsOneWidget);
    // Not "Runs out on 09.16", today's own date.
    expect(tester.widget<Text>(short).data, 'Runs out today');
    expect(find.byTooltip('Runs out today · ₮817,550 short'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('trouble past the view is said above the forecast', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Pay on the 10th into TDB Checking (it takes over the demo's salary
    // typed for 10.10), so the account is looked at a year of paychecks
    // ahead; and a bill on 11.20, past the pay period the forecast shows
    // (to the 11.10 paycheck), bigger than what's there by then.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      await db.savePaySchedule(
        accountId: checking,
        amount: 250000000,
        rule: PayRule.monthly,
        day1: 10,
        today: DateTime(2026, 9, 16),
      );
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 11, 20),
        today: DateTime(2026, 9, 16),
        payee: 'МУИС',
        counterAccountId: ledger.categories
            .firstWhere((c) => c.name == 'Tuition')
            .id,
        amount: -800000000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The headline is calm; the line above the title isn't. It names the
    // first dip: what it would take to stay above zero that day. The
    // sidebar says nothing yet: it looks 60 days ahead, and 11.20 is 65
    // days off (owner, 2026-11-14, #461).
    expect(find.text('To income'), findsOneWidget);
    expect(
      find.text('After 11.10: runs out on 11.20 · ₮1,607,750 short'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('runs-out-'),
      ),
      findsNothing,
    );
    // A click looks that far: 90 days reaches 11.20, 60 don't. The
    // December paycheck is expected, not a row.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-short-ahead')),
    );
    // The 90 days button is the one filled now, and the shortfall is the
    // chart's to say: the line goes coral under ₮0 and the dip carries the
    // figure, so no sentence repeats it.
    expect(find.text('90 days'), findsOneWidget);
    expect(find.textContaining('Runs out'), findsNothing);
    expect(find.byKey(const ValueKey('forecast-short-ahead')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('how far ahead the forecast looks is a row of buttons', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Every length is on the card, in one click, with the one you're on
    // filled: no menu to open first, and no sentence naming the end date,
    // which the chart already carries (ADR 0004, 2026-11-08).
    expect(find.text('To income'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('90 days'), findsOneWidget);
    expect(find.text('1 year'), findsOneWidget);
    expect(find.textContaining('Until your income'), findsNothing);
    // 60 days and 6 months went with the dropdown.
    expect(find.text('60 days'), findsNothing);
    expect(find.text('6 months'), findsNothing);
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-days90')),
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_span_90.png'),
    );
    // One choice for every account, kept in the ledger.
    var data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'days90');
    // And back to the pay period, in one click.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-payPeriod')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'payPeriod');
    await tidy(tester, db);
  });

  testWidgets('Custom… picks the day the forecast runs to', (tester) async {
    final db = await pumpLedger(tester);
    // The row ends with Custom…, after the lengths (#397). It says a word,
    // not a date, until a day is picked.
    expect(find.text('Custom…'), findsOneWidget);
    expect(find.byTooltip('Choose the day the forecast runs to.'), findsOne);
    // It opens the app's own calendar, on the month today is in.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    final calendar = find.byKey(const ValueKey('forecast-span-calendar'));
    expect(calendar, findsOneWidget);
    // Nothing here schedules a transaction, so the row's line about that
    // stays away.
    expect(
      find.textContaining('after today', findRichText: true),
      findsNothing,
    );
    // Esc closes the calendar and hands focus back, without picking
    // anything: the ledger screen's own Esc must not get it first.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(calendar, findsNothing);
    var kept = (await tester.runAsync(db.loadLedger))!;
    expect(kept.prefs['forecast.span'], isNot('custom'));
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    expect(calendar, findsOneWidget);
    // Today is 09.16: a day in the past can't be picked, a later one can.
    await tapAndWait(
      tester,
      find.descendant(of: calendar, matching: find.text('10')),
    );
    var data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], isNot('custom'));
    await tapAndWait(
      tester,
      find.descendant(of: calendar, matching: find.text('20')),
    );
    // The calendar closes, and the day is kept beside the choice: one
    // choice for every account, as the lengths are.
    expect(calendar, findsNothing);
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'custom');
    expect(data.prefs['forecast.customEnd'], startsWith('2026-09-20'));
    // The filled button says the date, so the row still names the range
    // drawn, and the bill list runs to that day.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('forecast-horizon')),
        matching: find.text('2026.09.20'),
      ),
      findsOneWidget,
    );
    expect(find.text('Custom…'), findsNothing);
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 09.20'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/forecast_span_custom.png'),
    );
    // Another length, and the button keeps the day it says: one click goes
    // back to it, as every other button in the row takes one click.
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-days30')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'days30');
    await tapAndWait(
      tester,
      find.byKey(const ValueKey('forecast-span-custom')),
    );
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs['forecast.span'], 'custom');
    await tidy(tester, db);
  });

  testWidgets('money due on the day picked waits, as on a payday', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Today is 09.16, the demo's salary is scheduled 10.10. Picking 10.10 is
    // picking the day something has to be paid, so the salary due that day
    // isn't counted as arrived (owner, 2026-11-09, #410) — the balance the
    // chart names for the day is what the household has if it hasn't landed.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-10-10T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The key under the rail says money out alone: no tick came in.
    expect(find.textContaining('Money in +₮'), findsNothing);
    expect(find.textContaining('Money out −₮'), findsOneWidget);
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 10.10'), findsOneWidget);
    // The paycheck still closes the list, past the end, the way it does
    // when a pay period ends on it: the money is seen coming, the line
    // doesn't lean on it. The list's header names 10.10 too, so a line
    // says why that one has a balance of its own.
    expect(find.text('+₮2,500,000'), findsOneWidget);
    expect(find.byKey(const ValueKey('forecast-not-counted')), findsOneWidget);
    expect(
      find.text('Not counted: it may arrive after the payments go out.'),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    // One day further and it has arrived: the income is a tick of its own.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-10-11T00:00:00.000');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(find.textContaining('Money in +₮2,500,000'), findsOneWidget);
    // Arrived, so nothing is held back and the list says nothing about it.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.byKey(const ValueKey('forecast-not-counted')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('a day that has gone by falls back to 30 days', (tester) async {
    final db = await pumpLedger(tester);
    // A day picked last autumn, opened again in the spring: the forecast
    // can't draw backwards, so it falls back the way a pay period with no
    // payday ahead does — and says so by filling 30 days.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2026-08-01T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    // The word comes back on the last button: there is no day to show.
    expect(find.text('Custom…'), findsOneWidget);
    expect(find.text('2026.08.01'), findsNothing);
    // And the bill list runs 30 days out, not to a day that has passed.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 10.16'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('a day more than a year out draws, and says the year', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    // Picked through the calendar this is a year of clicks, so it's set
    // the way the app stores it. Today is 09.16.2026.
    await tester.runAsync(() async {
      await db.setPreference('forecast.customEnd', '2027-12-20T00:00:00.000');
      await db.setPreference('forecast.span', 'custom');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('forecast-horizon')),
        matching: find.text('2027.12.20'),
      ),
      findsOneWidget,
    );
    // Every monthly bill now falls on two 02.16s, so the chart's dots and
    // the bill list both have to tell the years apart.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-bills')));
    expect(find.text('Through 2027.12.20'), findsOneWidget);
    expect(find.text('2026.10.01'), findsWidgets);
    expect(find.text('10.01'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await tidy(tester, db);
  });

  testWidgets('the ⓘ says what the forecast is', (tester) async {
    final db = await pumpLedger(tester);
    // The one place on the card where language lives.
    await tapAndWait(tester, find.byKey(const ValueKey('forecast-what')));
    // Each sentence is its own message; they sit in one paragraph.
    expect(
      find.text(
        'The forecast shows your financial short-term future if the budget '
        'is followed. It puts scheduled payments and income on a timeline.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'It starts with today’s working balance. You can change how far '
        'ahead it looks with the buttons above.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  group('accounts', () {
    Future<void> menu(WidgetTester tester, String item) async {
      await tester.tap(find.byKey(const ValueKey('account-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(item)));
      await tester.pumpAndSettle();
    }

    testWidgets('add a card, answer what is owed, and it starts there', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-account-name')),
        'Khan Visa',
      );
      await tester.tap(find.byKey(const ValueKey('kind-liability')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/account_new.png'),
      );
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('new-account-create')),
      );

      expect(find.text('What do you owe on it today?'), findsOneWidget);
      expect(
        find.text(
          'What you’ve used, not the available limit · empty starts at ₮0',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('start-balance')),
        '500000',
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/account_start.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('start-account')));
      expect(find.text('₮500,000.00 owed'), findsOneWidget); // sidebar
      // Payee and category both say it, singular (owner, 2026-09-30).
      expect(find.text('Opening balance'), findsNWidgets(2));
      expect(find.text('Opening balances'), findsNothing);
      // Only what hasn't cleared is left to type, so the entry row is open,
      // with no toast: the account was just made (owner, 2026-09-30).
      expect(find.textContaining('Started at'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'New transaction — payee'),
        findsOneWidget,
      );

      // ⌘Z takes the balance back (no toast to click), then the account.
      // Esc closes the entry row and leaves ⌘Z working, no click needed.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('What do you owe on it today?'), findsOneWidget);
      await tester.tap(find.text('What do you owe on it today?'));
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('Khan Visa'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('empty starts at ₮0 with the entry row open', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('add-account')));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.byKey(const ValueKey('new-account-create')),
      );
      expect(find.text('New account'), findsWidgets);
      await tapAndWait(tester, find.byKey(const ValueKey('start-account')));
      expect(find.byKey(const ValueKey('account-start')), findsNothing);
      expect(
        find.widgetWithText(TextField, 'New transaction — payee'),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('click the name to rename it', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('account-name')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-name-field')),
        'TDB Salary',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.text('TDB Salary'), findsNWidgets(2)); // title, sidebar
      await tapAndWait(tester, find.text('Undo'));
      expect(find.text('TDB Salary'), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('right-click an account in the sidebar for its menu', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final savings = find.text('Khan Savings').first;
      await tester.tap(savings, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('menu-archive')), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_right_click.png'),
      );
      // Edit… opens with its name, type, and a Save (owner, 2026-11-21).
      await tester.tap(find.byKey(const ValueKey('menu-edit')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('edit-account-name'));
      expect(tester.widget<TextField>(field).controller!.text, 'Khan Savings');
      await tester.enterText(field, 'Khan Goal');
      await tester.tap(find.byKey(const ValueKey('edit-account-save')));
      await settle(tester);
      expect(find.text('Khan Goal'), findsWidgets); // sidebar, and the toast

      // Archive from the menu, on an account that isn't open.
      await tester.tap(find.text('Cash wallet'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-archive')));
      await tester.pumpAndSettle();
      expect(find.text('Archive Cash wallet?'), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      expect(find.text('Cash wallet'), findsNothing);
      expect(find.text('Khan Goal'), findsNWidgets(2)); // still open
      await tidy(tester, db);
    });

    testWidgets('archive says what it leaves; Settings brings it back', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await menu(tester, 'menu-archive');
      expect(find.textContaining('₮4,182,450 is still in it'), findsOneWidget);
      expect(
        find.textContaining('3 scheduled rows (Zaisan Residence 09.20'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '1 scheduled transfer stays on the other account’s forecast '
          '(Golomt Visa 09.25)',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_archive.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));
      // Gone from the sidebar; the next account opens; net worth unchanged.
      expect(find.text('₮4,182,450'), findsNothing);
      expect(find.text('Khan Savings'), findsNWidgets(2)); // title, sidebar
      expect(find.text('₮16,228,750.00'), findsOneWidget);
      expect(find.text('incl. ₮4,182,450 in archived'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.text('Archived accounts'), findsOneWidget);
      // Below the fold since Settings has its Budgets card (#675).
      await tester.ensureVisible(find.textContaining('Show in sidebar'));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.textContaining('Show in sidebar'));
      expect(find.text('₮4,182,450.00'), findsOneWidget);
      expect(find.text('TDB Checking'), findsNWidgets(2)); // title, sidebar
      await tidy(tester, db);
    });

    testWidgets('delete says what goes and what stays, then does it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await menu(tester, 'menu-delete');
      expect(find.text('Delete TDB Checking?'), findsOneWidget);
      expect(
        find.textContaining(
          'Its transfers stay on the other accounts as “TDB Checking (deleted)”: '
          '2 on Golomt Visa, 1 on Khan Savings.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'This deletes the account and its 13 rows, 4 of them reconciled.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Net worth goes down by ₮4,182,450'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/account_delete.png'),
      );
      // Enter doesn't delete: the dialog is read, then clicked.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Delete TDB Checking?'), findsOneWidget);
      await tapAndWait(tester, find.byKey(const ValueKey('warning-confirm')));

      expect(find.text('TDB Checking deleted'), findsOneWidget);
      // Undo on its toast, as the phone's has (owner, 2026-11-21).
      expect(find.text('Undo'), findsOneWidget);
      await tester.tap(find.text('Khan Savings').first);
      await tester.pumpAndSettle();
      expect(find.text('TDB Checking (deleted)'), findsWidgets);

      // ⌘Z still works, as for everything this session.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      expect(find.text('TDB Checking'), findsWidgets);
      expect(find.text('TDB Checking (deleted)'), findsNothing);

      // Redo deletes it again, with the same rows.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      expect(find.text('TDB Checking (deleted)'), findsWidgets);
      final ledger = await tester.runAsync(db.loadLedger);
      final checking = ledger!.accounts.values.firstWhere(
        (a) => a.name == 'TDB Checking',
      );
      expect(checking.deleted, isTrue);
      await tidy(tester, db);
    });
  });

  group('categories', () {
    Future<void> openBudget(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
    }

    testWidgets('an emoji picked before a row\'s name renames it, with undo '
        'and redo (#486)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      Future<String> nameOf(int id) async =>
          (await tester.runAsync(db.loadLedger))!.accounts[id]!.name;
      final groceries = (await tester.runAsync(db.loadLedger))!.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      final row = find.byKey(ValueKey('category-$groceries'));
      final spot = find.byKey(ValueKey('emoji-$groceries'));
      await reveal(tester, row);
      await tester.pumpAndSettle();
      // With none, the spot is empty until the pointer is on the row.
      final button = find.descendant(
        of: spot,
        matching: find.byKey(const ValueKey('emoji-button')),
      );
      expect(button, findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.text('Groceries')),
      );
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      // Nothing to take off yet.
      expect(find.byKey(const ValueKey('emoji-none')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('emoji-🛒')));
      await settle(tester);
      expect(await nameOf(groceries), '🛒 Groceries');
      // The name keeps its words; the emoji is drawn in the spot.
      expect(
        find.descendant(of: row, matching: find.text('Groceries')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: spot, matching: find.text('🛒')),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Undo'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(await nameOf(groceries), 'Groceries');
      await redo(tester);
      expect(await nameOf(groceries), '🛒 Groceries');

      // Every emoji, found by English or Mongolian words: Enter takes the
      // first.
      await tester.tap(button);
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('emoji-list')),
        matchesGoldenFile('goldens/emoji_list.png'),
      );
      await tester.enterText(find.byKey(const ValueKey('emoji-find')), 'стейк');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('emoji-🥩')), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(await nameOf(groceries), '🥩 Groceries');
      // Esc closes it as it was.
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('emoji-list')), findsNothing);
      expect(await nameOf(groceries), '🥩 Groceries');

      // In Edit it's in the square, and No emoji takes it off.
      await tester.pump(const Duration(seconds: 7)); // the toast goes
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('edit-name')))
            .controller!
            .text,
        'Groceries',
      );
      // While Edit is open the row's spot only shows the emoji: Edit's
      // square picks, so its Save can't undo a pick made on the row.
      expect(button, findsNothing);
      expect(
        find.descendant(of: spot, matching: find.text('🥩')),
        findsOneWidget,
      );
      final square = find.descendant(
        of: find.byKey(const ValueKey('edit-emoji')),
        matching: find.byKey(const ValueKey('emoji-button')),
      );
      await reveal(tester, square);
      await tester.pumpAndSettle();
      await tester.tap(square);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('emoji-none')));
      await tester.pumpAndSettle();
      // An emoji typed at the start of the name goes into the square.
      await tester.enterText(
        find.byKey(const ValueKey('edit-name')),
        '🍎 Groceries',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('edit-name')))
            .controller!
            .text,
        'Groceries',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(await nameOf(groceries), '🍎 Groceries');
      await mouse.removePointer();
      await tidy(tester, db);
    });

    // Budget by month or by a pay's paychecks: in Settings (#474), then
    // back to Budget.
    Future<void> budgetBy(WidgetTester tester, int? pay) async {
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      final choice = find.byKey(
        ValueKey(pay == null ? 'budget-by-month' : 'budget-by-$pay'),
      );
      await reveal(tester, choice);
      await tester.pumpAndSettle();
      await tapAndWait(tester, choice);
      await settle(tester);
      // The sidebar's Budget: Settings has a Budget card of its own.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await settle(tester);
    }

    Future<void> categoryMenu(
      WidgetTester tester,
      String name,
      String item,
    ) async {
      // With Safety net under Saved the list is a row longer than the
      // window, so an Edit lower down can leave this row scrolled away.
      if (find.text(name).hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
        await tester.pumpAndSettle();
      }
      // Under the income card (#234) a lower row can sit below the list's
      // edge.
      if (find.text(name).hitTestable().evaluate().isEmpty) {
        await reveal(tester, find.text(name));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(name), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(item)));
      await tester.pumpAndSettle();
    }

    /// Edit, from a category's menu: everything about it, under its row.
    Future<void> editCategory(WidgetTester tester, String name) =>
        categoryMenu(tester, name, 'category-edit');

    testWidgets('Settings\' Had before the budget takes a minus typed in: '
        'an overdrawn start (#617)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('had-before-field-MNT'));
      await reveal(tester, field);
      await tester.pumpAndSettle();
      await tester.enterText(field, '-500000');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      final data = (await tester.runAsync(db.loadLedger))!;
      expect(data.prefs[BudgetKeys.hadBefore(Currency.mnt)], '-50000000');
      await tidy(tester, db);
    });

    group('by keys alone (#163)', () {
      // Whether focus is on, or inside, the widget keyed [k].
      bool focusIn(Key k) {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key == k) found = true;
          return !found;
        });
        return found;
      }

      bool focusInKeyStarting(String prefix) {
        var found = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key case ValueKey<String>(:final value)
              when value.startsWith(prefix)) {
            found = true;
          }
          return !found;
        });
        return found;
      }

      Future<void> press(WidgetTester tester, LogicalKeyboardKey k) async {
        await tester.runAsync(() async {
          await tester.sendKeyEvent(k);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
      }

      Future<void> tabTo(WidgetTester tester, Key k) async {
        for (var i = 0; i < 120; i++) {
          if (focusIn(k)) return;
          await press(tester, LogicalKeyboardKey.tab);
        }
        fail('Tab never reached $k');
      }

      testWidgets('a category\'s ⋯ opens its menu with the first item '
          'focused; Edit, then Esc, comes back to the ⋯', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final id = (await tester.runAsync(db.loadLedger))!.categories
            .firstWhere((c) => c.name == 'Groceries')
            .id;
        final dots = ValueKey('category-menu-$id');
        await tabTo(tester, dots);
        await press(tester, LogicalKeyboardKey.enter);
        expect(focusIn(const ValueKey('category-edit')), isTrue);
        await press(tester, LogicalKeyboardKey.enter);
        expect(find.byKey(ValueKey('category-editor-$id')), findsOneWidget);
        // Tab goes round Edit, not on to the rows under it.
        for (var i = 0; i < 30; i++) {
          await press(tester, LogicalKeyboardKey.tab);
          expect(
            focusInKeyStarting('category-editor-'),
            isTrue,
            reason: 'Tab $i left Edit',
          );
        }
        await press(tester, LogicalKeyboardKey.escape);
        expect(find.byKey(ValueKey('category-editor-$id')), findsNothing);
        expect(focusIn(dots), isTrue);
        await tidy(tester, db);
      });

      testWidgets('an amount typed in Assigned and Enter: focus is back on '
          'that amount', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final id = (await tester.runAsync(db.loadLedger))!.categories
            .firstWhere((c) => c.name == 'Groceries')
            .id;
        final cell = ValueKey('assigned-$id');
        await tabTo(tester, cell);
        await press(tester, LogicalKeyboardKey.enter);
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          '50000',
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('assign-field')), findsNothing);
        expect(focusIn(cell), isTrue);
        await tidy(tester, db);
      });

      testWidgets('on the Income tab, Tab never reaches the hidden Spending '
          'rows; an open Edit stays open across ‹ ›', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 40; i++) {
          await press(tester, LogicalKeyboardKey.tab);
          expect(focusInKeyStarting('assigned-'), isFalse);
          expect(focusInKeyStarting('category-menu-'), isFalse);
        }
        await tester.tap(find.text('Spending').first);
        await tester.pumpAndSettle();
        await editCategory(tester, 'Groceries');
        expect(find.byKey(const ValueKey('plan-preview')), findsNothing);
        final editor = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('category-editor-'),
        );
        expect(editor, findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('period-next')));
        await tester.pumpAndSettle();
        expect(editor, findsOneWidget);
        await tidy(tester, db);
      });

      testWidgets('Shift+Tab in Assigned keeps the amount and goes to the '
          'row before', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        final data = (await tester.runAsync(db.loadLedger))!;
        final rows = [
          for (final c in data.categories)
            if (find.byKey(ValueKey('assigned-${c.id}')).evaluate().isNotEmpty)
              c,
        ];
        rows.sort(
          (a, b) => tester
              .getTopLeft(find.byKey(ValueKey('assigned-${a.id}')))
              .dy
              .compareTo(
                tester.getTopLeft(find.byKey(ValueKey('assigned-${b.id}'))).dy,
              ),
        );
        final second = rows[1], first = rows[0];
        await tester.tap(find.byKey(ValueKey('assigned-${second.id}')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          '7000',
        );
        await tester.runAsync(() async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await settle(tester);
        final field = find.byKey(const ValueKey('assign-field'));
        expect(field, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('assigned-${first.id}')),
            matching: field,
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(ValueKey('assigned-${second.id}')),
            matching: find.textContaining('7,000'),
          ),
          findsOneWidget,
        );
        await tidy(tester, db);
      });

      testWidgets('an Edit left open with changes is there, as typed, after '
          'the Ledger and back', (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        await editCategory(tester, 'Groceries');
        await tester.enterText(find.byKey(const ValueKey('edit-name')), 'Food');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ledger'));
        await tester.pumpAndSettle();
        await openBudget(tester);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('edit-name')),
            matching: find.text('Food'),
          ),
          findsOneWidget,
        );
        // Cancel drops it, and the next Edit starts from what's saved.
        await press(tester, LogicalKeyboardKey.escape);
        expect(find.byKey(const ValueKey('edit-name')), findsNothing);
        await tester.tap(find.text('Ledger'));
        await tester.pumpAndSettle();
        await openBudget(tester);
        expect(find.byKey(const ValueKey('edit-name')), findsNothing);
        await editCategory(tester, 'Groceries');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('edit-name')),
            matching: find.text('Groceries'),
          ),
          findsOneWidget,
        );
        await tidy(tester, db);
      });
    });

    testWidgets('a month assigned on the month view is kept where each '
        'paycheck is; a paycheck asks its days and says whose month (#468)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      late int jenny;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        int account(String name) =>
            data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
        jenny = (await db.savePaySchedule(
          accountId: account('Khan Savings'),
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        )).after.id;
      });
      await settle(tester);
      await openBudget(tester);
      Future<LedgerData> load() async =>
          (await tester.runAsync(db.loadLedger))!;
      final groceries = (await load()).accounts.values
          .firstWhere((a) => a.name == 'Groceries')
          .id;
      // ₮900,000 a month, assigned on September's page.
      await editCategory(tester, 'Groceries');
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('plan-amount')),
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
        '900000',
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // With the step band over the tabs (#487) the list is two rows
      // shorter, and the row can sit under its section's name.
      await shown(tester, find.byKey(ValueKey('plan-assign-$groceries')));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey('plan-assign-$groceries')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      // Kept by Jenny's paychecks, by days: 09.01–09.10, 09.11–09.24 and
      // 09.25–09.30 (10, 14 and 6 of 30), not all on the 1st.
      expect(
        {
          for (final b in (await load()).budgetAmounts)
            if (b.categoryId == groceries) dateOnly(b.date): b.amount,
        },
        {
          DateTime(2026, 9, 1): 30000000,
          DateTime(2026, 9, 11): 42000000,
          DateTime(2026, 9, 25): 18000000,
        },
      );
      // The month's page still says ₮900,000.
      expect(
        find.descendant(
          of: find.byKey(ValueKey('category-row-$groceries')),
          matching: find.text('₮900,000.00'),
        ),
        findsOneWidget,
      );
      // By Jenny's paycheck: its own ₮420,000, which the line doesn't say
      // again.
      await budgetBy(tester, jenny);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('category-row-$groceries')),
          matching: find.text('₮420,000.00'),
        ),
        findsOneWidget,
      );
      expect(saidOnPoint('₮900,000 a month'), findsWidgets);
      expect(find.byKey(ValueKey('plan-assign-$groceries')), findsNothing);
      // A big shop early in the paycheck, past its ₮420,000 while
      // September still covers it: not red, said under Left, and on the
      // card counted with Assigned, not Overspent (owner, 2026-11-16).
      String? overText() =>
          find.byKey(const ValueKey('sum-overspent')).evaluate().isEmpty
          ? null
          : tester
                .widget<Text>(find.byKey(const ValueKey('sum-overspent')))
                .data;
      final overBefore = overText();
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts.first.id;
        await db.postTransaction(
          date: DateTime(2026, 9, 12),
          payee: 'Nomin',
          lines: [
            (accountId: checking, amount: -50000000, cleared: Cleared.cleared),
            (accountId: groceries, amount: 50000000, cleared: Cleared.cleared),
          ],
        );
      });
      await settle(tester);
      // Said when Left is pointed at, not on a line under it.
      expect(
        tester
            .widget<Tooltip>(find.byKey(ValueKey('left-says-$groceries')))
            .message,
        '₮56,650.50 past this pay period’s part, which September’s money '
        'still covers\n'
        'Click to move money in from another category',
      );
      expect(find.textContaining('past this pay period’s part'), findsNothing);
      expect(
        tester.widget<Money>(find.byKey(ValueKey('left-$groceries'))).color,
        isNot(Mid.coral),
      );
      expect(overText(), overBefore);
      // A paycheck that runs into October: each month's part by its name.
      // September's last 6 days are held already, so only October's first
      // 8 of 31 are said, which Assign offers (budget app review).
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
      expect(
        saidOnPoint(
          '₮900,000 a month · about ₮232,300 of October’s this pay period',
        ),
        findsWidgets,
      );
      // "more": September's part is already in this paycheck's Assigned.
      expect(find.text('Assign ₮232,300 more'), findsOneWidget);
      // The link has the bar's place while the row asks (#483), and says
      // where the money comes from and what Assigned will be.
      expect(find.byKey(ValueKey('used-$groceries')), findsNothing);
      expect(
        saidOnPoint(
          'Assigns ₮232,300 more from not assigned, which makes Assigned '
          '₮412,300.',
        ),
        findsOneWidget,
      );
      // A finished paycheck only shows what happened: no Assign.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const ValueKey('period-prev')));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(ValueKey('plan-assign-$groceries')), findsNothing);
      expect(find.byKey(const ValueKey('assign-planned')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('once, at the first launch with #468, months already '
        'assigned from this one on are kept by paycheck, with a copy kept '
        'first', (tester) async {
      final db = await pumpLedger(tester);
      late int groceries;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        groceries = data.accounts.values
            .firstWhere((a) => a.name == 'Groceries')
            .id;
        await db.savePaySchedule(
          accountId: data.balanceSheetAccounts.first.id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        );
        // As a build before kept it: all of September on its 1st, and
        // August's, finished, too.
        for (final m in [8, 9]) {
          await db.setBudgetAmount(
            groceries,
            DateTime(2026, m, 1),
            DateTime(2026, m + 1, 0),
            90000000,
          );
        }
        await db.setPreference(BudgetKeys.splitOnce, null);
      });
      final backups = _KeptBackups(db);
      Future<void> launch() => tester.runAsync(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(
            theme: appTheme(),
            home: LedgerScreen(
              demo: true,
              db: db,
              backups: backups,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 600));
        await tester.pump();
      });
      Future<Map<DateTime, int>> kept() async => {
        for (final b in (await tester.runAsync(db.loadLedger))!.budgetAmounts)
          if (b.categoryId == groceries) dateOnly(b.date): b.amount,
      };
      await launch();
      await tester.pump();
      expect(backups.kept, 1);
      expect(await kept(), {
        DateTime(2026, 8, 1): 90000000,
        DateTime(2026, 9, 1): 30000000,
        DateTime(2026, 9, 11): 42000000,
        DateTime(2026, 9, 25): 18000000,
      });
      expect(find.textContaining('now kept by paycheck'), findsOneWidget);
      // Only once.
      await launch();
      expect(backups.kept, 1);
      await tidy(tester, db);
    });

    testWidgets('a bill assigned on the month view fills its paychecks in '
        'order, so the one it is due in is full (#468, code review)', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // Netflix ₮20,000 due 09.20.
      final bill = await billPlan(
        tester,
        db,
        'Netflix',
        2000000,
        DateTime(2026, 9, 20),
      );
      late int jenny;
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        jenny = (await db.savePaySchedule(
          accountId: data.balanceSheetAccounts.first.id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: DateTime(2026, 9, 16),
        )).after.id;
      });
      await settle(tester);
      await openBudget(tester);
      final assign = find.byKey(ValueKey('plan-assign-${bill.category}'));
      await reveal(tester, assign);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(assign);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final rows = [
        for (final b in (await tester.runAsync(db.loadLedger))!.budgetAmounts)
          if (b.categoryId == bill.category) (dateOnly(b.date), b.amount),
      ];
      // Each paycheck what it asks: by paycheck a bill is saved for in
      // parts, 09.01–09.10 and 09.11 (the one it's due in) half each.
      expect(rows, [
        (DateTime(2026, 9, 1), 1000000),
        (DateTime(2026, 9, 11), 1000000),
      ]);
      // By Jenny's paycheck it's due in: full, nothing to assign.
      await budgetBy(tester, jenny);
      expect(
        find.byKey(ValueKey('plan-assign-${bill.category}')),
        findsNothing,
      );
      await tidy(tester, db);
    });

    testWidgets(
      'two earners: named pays, the view by one, an amount per the other',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jenny;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: DateTime(2026, 9, 16),
          );
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.everyWeeks,
            weeks: 2,
            anchor: DateTime(2026, 9, 11),
            weekend: PayWeekend.keep,
            today: DateTime(2026, 9, 16),
          )).after.id;
        });
        await settle(tester);
        await openBudget(tester);
        String title() => tester
            .widget<Text>(find.byKey(const ValueKey('period-title')))
            .data!;
        // By month, or by either pay, each by its name: in Settings, not
        // beside the period (owner, 2026-11-16, #474).
        expect(title(), 'September 2026');
        expect(find.byKey(const ValueKey('budget-view')), findsNothing);
        await tester.tap(find.text('Settings').first);
        await tester.pumpAndSettle();
        expect(find.text('By Jeff’s paychecks'), findsOneWidget);
        expect(find.text('By Jenny’s paychecks'), findsOneWidget);
        await budgetBy(tester, jenny);
        expect(title(), 'This pay period · 09.11–09.24');
        // A view, not a change: no toast.
        expect(find.byKey(const ValueKey('toast')), findsNothing);

        // Groceries: a set amount per Jeff's pay, chosen in its Edit (Month
        // is the default), seen here by Jenny's periods as about a share.
        await editCategory(tester, 'Groceries');
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('plan-amount')),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          '600000',
        );
        await tester.pumpAndSettle();
        // Made while viewing by Jenny, it starts per Jenny's pay (a
        // default, not a question); Every month is one click away.
        expect(find.text('Set aside each pay period'), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('plan-each-period')));
        await tester.pumpAndSettle();
        expect(find.text('Every month'), findsWidgets);
        expect(find.text('Every pay period · Jeff'), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsNWidgets(2));
        final jeff = (await tester.runAsync(db.loadLedger))!.paySchedules
            .firstWhere((p) => p.name == 'Jeff')
            .id;
        await tester.tap(find.byKey(ValueKey('plan-each-pay-$jeff')));
        await tester.pumpAndSettle();
        expect(find.text('Set aside each pay period'), findsOneWidget);
        expect(find.text('What’s left at the period’s end'), findsOneWidget);
        final preview = tester
            .widget<Text>(find.byKey(const ValueKey('plan-preview')))
            .data!;
        // Jeff's period (08.25–09.24) ends with Jenny's: her 14 of its 31
        // days, as about. Its first 17, never filled, aren't asked again
        // (owner, 2026-11-15, #468).
        expect(
          preview,
          '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
        );
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        final plan = (await tester.runAsync(db.loadLedger))!.plans.values
            .firstWhere((p) => p.kind == PlanKind.each);
        expect(plan.payScheduleId, jeff);
        // Seen by Jenny's pay, not its own: Assigned is her period's, so
        // the line is the plan as it was, not set against it (#467).
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
          ),
          findsWidgets,
        );
        expect(find.text('Assign ₮270,900'), findsOneWidget);
        // A period later, Jeff's next (09.25–10.22: the 25th is a Sunday,
        // paid the Friday before) is cut by Jenny's (09.25–10.08): 14 of
        // its 28 days, said as about.
        await tester.tap(find.byKey(const ValueKey('period-next')));
        await tester.pumpAndSettle();
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮300,000 this pay period',
          ),
          findsWidgets,
        );
        // Jenny's 11.20–12.03 holds the last 5 days of Jeff's 10.23–11.24
        // and 9 of his next 30: each its days' share, ₮90,900 and
        // ₮180,000. The 28 days before, never filled, aren't asked again
        // (owner, 2026-11-15, #468; it was "₮600,000 still to assign for
        // 10.23–11.24").
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.byKey(const ValueKey('period-next')));
          await tester.pumpAndSettle();
        }
        expect(title(), 'Pay period · 11.20–12.03');
        expect(
          saidOnPoint(
            '₮600,000 each pay period · Jeff · about ₮270,900 this pay period',
          ),
          findsWidgets,
        );
        await tester.tap(find.byKey(const ValueKey('period-today')));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(LedgerScreen),
          matchesGoldenFile('goldens/budget_two_earners.png'),
        );
        // Both pays on the Income tab, by name (the view says Jenny too).
        await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        for (final (id, name) in [(jeff, 'Jeff'), (jenny, 'Jenny')]) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey('pay-row-$id')),
              matching: find.text(name),
            ),
            findsOneWidget,
          );
        }
        // ⌘Z undoes newest first: the plan, then the view; ⇧⌘Z redoes.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(title(), 'September 2026');
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        expect(title(), 'This pay period · 09.11–09.24');
        await tidy(tester, db);
      },
    );

    testWidgets(
      'stopping a pay moves the categories per it, and ⌘Z puts all back',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jeff, jenny, groceries, housing;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          int category(String name) =>
              data.categories.firstWhere((c) => c.name == name).id;
          groceries = category('Groceries');
          housing = category('Housing');
          final today = DateTime(2026, 9, 16);
          jeff = (await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: today,
          )).after.id;
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.everyWeeks,
            weeks: 2,
            anchor: DateTime(2026, 9, 11),
            weekend: PayWeekend.keep,
            today: today,
          )).after.id;
          // A set amount per Jeff's pay, and a bill every payday of it.
          await db.changeCategoryPlan(
            groceries,
            CategoryPlan(
              categoryId: groceries,
              kind: PlanKind.each,
              amount: 60000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
          await db.changeCategoryPlan(
            housing,
            CategoryPlan(
              categoryId: housing,
              kind: PlanKind.byDate,
              amount: 180000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
        });
        await settle(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('edit-pay-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        // Stop: the categories per Jeff are named, and the one other pay is
        // the offered answer; Every month is the other.
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('pay-stop')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(
          find.text(
            '2 categories are set by this income’s pay periods: Groceries, Housing',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('stop-move-month')), findsOneWidget);
        expect(find.byKey(ValueKey('stop-move-$jenny')), findsOneWidget);
        expect(find.text('Every pay period · Jenny'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('stop-pay-confirm')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        expect(
          find.textContaining(RegExp(r'^Jeff stopped\. .* won’t be expected')),
          findsOneWidget,
        );
        expect(
          find.text('2 categories are now Every pay period · Jenny.'),
          findsOneWidget,
        );
        var data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        expect(data.plans[housing]!.payScheduleId, jenny);
        expect(data.plans[housing]!.kind, PlanKind.byDate);
        // One ⌘Z: Jeff's pay back, and both categories per it again.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jeff);
        expect(data.plans[housing]!.payScheduleId, jeff);
        await tidy(tester, db);
      },
    );

    testWidgets(
      'right-clicking a regular income opens Edit… and Delete, with ⌘Z (#339)',
      (tester) async {
        final db = await pumpLedger(tester);
        late int jeff, jenny, groceries;
        await tester.runAsync(() async {
          final data = await db.loadLedger();
          int account(String name) =>
              data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
          groceries = data.categories
              .firstWhere((c) => c.name == 'Groceries')
              .id;
          final today = DateTime(2026, 9, 16);
          jeff = (await db.savePaySchedule(
            accountId: account('TDB Checking'),
            name: 'Jeff',
            amount: 250000000,
            rule: PayRule.monthly,
            day1: 25,
            today: today,
          )).after.id;
          jenny = (await db.savePaySchedule(
            accountId: account('Khan Savings'),
            name: 'Jenny',
            amount: 120000000,
            rule: PayRule.monthly,
            day1: 10,
            // The Budget page runs by Jenny's pay periods.
            definesPeriod: true,
            today: today,
          )).after.id;
          await db.changeCategoryPlan(
            groceries,
            CategoryPlan(
              categoryId: groceries,
              kind: PlanKind.each,
              amount: 60000000,
              start: today,
              payScheduleId: jeff,
            ),
            today,
          );
        });
        await settle(tester);
        await openBudget(tester);
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        Future<void> rightClick(int id) async {
          await tester.tap(
            find.byKey(ValueKey('pay-row-$id')),
            buttons: kSecondaryButton,
          );
          await tester.pumpAndSettle();
        }

        // Edit… opens its form, as the row's Edit does.
        await rightClick(jenny);
        expect(find.text('Edit…'), findsOneWidget);
        // Nothing is budgeted per Jenny: Delete goes ahead with no popup.
        expect(find.text('Delete'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-edit-$jenny')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-stop')), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-stop')), findsNothing);

        await rightClick(jenny);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jenny')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        // The toast names it, and the money no longer expected.
        expect(
          find.textContaining(
            RegExp(
              r'^Jenny stopped\. ₮1,200,000 still to come on .* won’t be expected\. Paydays that came stay\.$',
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('The budget now goes by month.'), findsOneWidget);
        var data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff']);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);

        // Groceries is per Jeff: Delete… asks where it goes first, and
        // Cancel leaves everything as it was.
        await rightClick(jeff);
        expect(find.text('Delete…'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(
          find.text(
            '1 category is set by this income’s pay periods: Groceries',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('stop-pay-cancel')));
        await tester.pumpAndSettle();
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);

        await rightClick(jeff);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey('pay-menu-delete-$jeff')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('stop-pay-confirm')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jeff', 'Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jeff);
        // ⇧⌘Z stops it again, Groceries with it.
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        data = (await tester.runAsync(db.loadLedger))!;
        expect(data.paySchedules.map((p) => p.name), ['Jenny']);
        expect(data.plans[groceries]!.payScheduleId, jenny);
        // Esc closes the menu a right-click opened.
        await rightClick(jenny);
        expect(find.text('Edit…'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Edit…'), findsNothing);
        await tidy(tester, db);
      },
    );

    testWidgets('Left moves money out, or in when short; warns; ⌘Z (#99)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), health = id('Health');
      final dining = id('Dining out');
      // Groceries ₮900,000, Tab, Health ₮100,000, as on payday.
      await tester.tap(find.byKey(ValueKey('assigned-$groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '900000',
      );
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '100000',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      Map<int, int> amounts() => {
        for (final b in data.budgetAmounts) b.categoryId: b.amount,
      };
      Future<void> tapKey(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

      // Pointing anywhere on a row says "Move money" beside its Left
      // (owner, 2026-10-23: "it's a hidden feature").
      expect(find.byKey(ValueKey('move-label-$groceries')), findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getTopLeft(find.byKey(ValueKey('category-$groceries'))) +
            const Offset(60, 20),
      );
      await tester.pumpAndSettle();
      expect(find.text('Move money'), findsOneWidget);
      expect(find.byKey(ValueKey('move-label-$groceries')), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_move_hover.png'),
      );
      await mouse.removePointer();
      await tester.pumpAndSettle();

      // Groceries has money: the box moves it out, To chosen from a list.
      await tapKey('move-left-$groceries');
      expect(find.byKey(const ValueKey('move-box')), findsOneWidget);
      expect(find.text('Choose a category'), findsOneWidget);
      // Move with nothing chosen and no amount: it stays, and says so.
      await tapKey('move-go');
      expect(find.text('Enter an amount'), findsOneWidget);
      // The missing choice is said as the missing amount is (#163).
      expect(find.byKey(const ValueKey('move-choose')), findsOneWidget);
      expect(find.byKey(const ValueKey('move-box')), findsOneWidget);
      // Esc with the list open closes the list, not the box.
      await tapKey('move-pick');
      expect(find.byKey(const ValueKey('move-choice-none')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-choice-none')), findsNothing);
      expect(find.byKey(const ValueKey('move-box')), findsOneWidget);
      await tapKey('move-pick');
      expect(find.byKey(const ValueKey('move-choice-none')), findsOneWidget);
      await tapKey('move-choice-$health');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '200000',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-warning')), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-go')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 70000000, health: 30000000});
      expect(find.byKey(const ValueKey('move-box')), findsNothing);
      expect(
        find.textContaining(
          'Moved ${formatMoney(20000000, currency: Currency.mnt)} '
          'from Groceries to Health',
        ),
        findsOneWidget,
      );

      // One ⌘Z puts both back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 10000000});

      // More than Groceries has: said with the numbers; Esc moves nothing.
      final has = tester
          .widget<Money>(find.byKey(ValueKey('left-$groceries')))
          .minor;
      final typed = has ~/ 100 + 10000;
      await tapKey('move-left-$groceries');
      await tapKey('move-pick');
      await tapKey('move-choice-$health');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '$typed',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('move-warning'))).data,
        'Groceries has ${formatMoney(has, currency: Currency.mnt)} left. '
        'After this, it will be '
        '${formatMoney(typed * 100 - has, currency: Currency.mnt)} overspent.',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-box')), findsNothing);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 10000000});

      // Dining out spent with nothing assigned: the box moves money in,
      // the shortfall filled in; Not assigned is a choice.
      final short = -tester
          .widget<Money>(find.byKey(ValueKey('left-$dining')))
          .minor;
      expect(short, greaterThan(0));
      await tapKey('move-left-$dining');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('move-amount')))
            .controller!
            .text,
        typedAmount(short, Currency.mnt),
      );
      await tapKey('move-pick');
      await expectLater(
        find.byType(MaterialApp), // the box lives in the app's overlay
        matchesGoldenFile('goldens/budget_move.png'),
      );
      // From a category at ₮0: it has nothing left, not "₮0 overspent".
      final childcare = id('Childcare');
      await tapKey('move-choice-$childcare');
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('move-warning'))).data,
        startsWith(
          'Childcare has ${formatMoney(0, currency: Currency.mnt)} left.',
        ),
      );
      await tapKey('move-pick');
      await tapKey('move-choice-none');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-go')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[dining], short);
      expect(
        tester.widget<Money>(find.byKey(ValueKey('left-$dining'))).minor,
        0,
      );
      expect(find.textContaining('more to Dining out'), findsOneWidget);

      // Health's money back to not assigned: only Health changes; ⌘Z.
      await tapKey('move-left-$health');
      await tapKey('move-pick');
      await tapKey('move-choice-none');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '30000',
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-go')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts(), {groceries: 90000000, health: 7000000, dining: short});
      expect(
        find.textContaining('from Health back to not assigned'),
        findsOneWidget,
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[health], 10000000);

      // Swap: Groceries has money, and money can still come in to it.
      await tapKey('move-left-$groceries');
      await tapKey('move-swap');
      await tapKey('move-pick');
      await tapKey('move-choice-$health');
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '10000',
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-go')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(amounts()[groceries], 91000000);
      expect(amounts()[health], 9000000);
      expect(find.textContaining('from Health to Groceries'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets('a move to a category by a pay lands in one of its pays', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final gifts = data.categories.firstWhere((c) => c.name == 'Gifts').id;
      await tester.runAsync(() async {
        final today = DateTime(2026, 9, 16);
        final jenny = (await db.savePaySchedule(
          accountId: data.openAccounts
              .firstWhere((a) => a.name == 'Khan Savings')
              .id,
          name: 'Jenny',
          amount: 120000000,
          rule: PayRule.everyWeeks,
          weeks: 2,
          anchor: DateTime(2026, 9, 11),
          weekend: PayWeekend.keep,
          today: today,
        )).after.id;
        await db.changeCategoryPlan(
          gifts,
          CategoryPlan(
            categoryId: gifts,
            kind: PlanKind.each,
            amount: 10000000,
            start: today,
            payScheduleId: jenny,
          ),
          today,
        );
      });
      await settle(tester);
      await openBudget(tester);
      // The month on screen holds three of Jenny's pays; the move goes in
      // the one today is in (09.11–09.24), not spread over all three.
      await tester.tap(find.byKey(ValueKey('move-left-$gifts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-pick')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-choice-none')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('move-amount')),
        '50000',
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('move-go')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(
        [
          for (final b in data.budgetAmounts)
            if (b.categoryId == gifts) (dateKey(b.date), b.amount),
        ],
        [('2026-09-11', 5000000)],
      );
      await tidy(tester, db);
    });

    testWidgets("a figure of the Budget page's sum can be highlighted with "
        'the mouse and copied; a click elsewhere lets go of it (owner, '
        '2026-12-01)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      final copied = _catchClipboard(tester);
      final figure = find.byKey(const ValueKey('not-assigned'));
      final words = tester.widget<Text>(figure).data!;
      final box = tester.getRect(figure);
      final mouse = await tester.startGesture(
        box.centerLeft + const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await mouse.moveTo(box.center);
      await tester.pump();
      await mouse.moveTo(box.centerRight - const Offset(1, 0));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      await chord(tester, LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(copied, [words]);
      // A click on the page's name lets go: nothing is left to copy, and
      // the page's keys are the screen's again.
      await tester.tapAt(tester.getCenter(find.text('Not assigned')));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'register');
      await chord(tester, LogicalKeyboardKey.keyC);
      await tester.pumpAndSettle();
      expect(copied, [words]);
      await mouse.removePointer();
      await tidy(tester, db);
    });

    testWidgets('envelopes: put in, spent and left; Tab goes on; ⌘Z; periods', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), health = id('Health');
      String notAssigned() =>
          tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data!;
      final before = notAssigned();
      expect(before, startsWith('₮'));
      expect(find.text('Not assigned'), findsOneWidget);
      expect(find.text('September 2026'), findsOneWidget);

      // Type Groceries' amount, Tab to the next category, type, Enter.
      await tester.tap(find.byKey(ValueKey('assigned-$groceries')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '900000',
      );
      await tester.runAsync(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '100000+50000',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(
        {for (final b in data.budgetAmounts) b.categoryId: b.amount},
        {groceries: 90000000, health: 15000000},
      );
      // Groceries spent ₮276,650.50 this month.
      expect(find.text('Left'), findsOneWidget);
      final left = tester.widget<Money>(
        find.byKey(ValueKey('left-$groceries')),
      );
      expect(left.minor, 90000000 - 27665050);
      expect(left.color, Mid.green);
      expect(notAssigned(), isNot(before));
      // Quiet: no toast for an amount.
      expect(find.textContaining('Put ₮'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_envelopes.png'),
      );

      // Not an amount: the field stays, outlined, and nothing is saved.
      await tester.tap(find.byKey(ValueKey('assigned-$health')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('assign-field')), 'abc');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byKey(const ValueKey('assign-field')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('assign-field')), findsNothing);

      // ⌘Z takes back Health's.
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.map((b) => b.categoryId), [groceries]);

      // October: what Groceries didn't spend carries in.
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await tester.pumpAndSettle();
      expect(find.text('October 2026'), findsOneWidget);
      // No line under Left says so, and the row is as tall as one that
      // carried nothing (owner, 2026-11-16: "I want each row to be the
      // same height. Kill the text").
      expect(find.textContaining('from September'), findsNothing);
      expect(find.textContaining('from before'), findsNothing);
      expect(
        tester.getSize(find.byKey(ValueKey('category-row-$groceries'))).height,
        tester.getSize(find.byKey(ValueKey('category-row-$health'))).height,
      );
      expect(
        tester.widget<Money>(find.byKey(ValueKey('left-$groceries'))).minor,
        90000000 - 27665050,
      );
      await tester.tap(find.byKey(const ValueKey('period-today')));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);

      // Started partway through September, with spending in categories
      // nothing was assigned to: the offer to start in October.
      expect(find.byKey(const ValueKey('start-offer')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('start-later')));
      await settle(tester);
      expect(find.text('October 2026'), findsOneWidget);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.single.date, DateTime(2026, 10));
      expect(data.prefs[BudgetKeys.began], '2026-10-01');
      expect(find.byKey(const ValueKey('start-offer')), findsNothing);
      // One ⌘Z puts it back in September.
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.budgetAmounts.single.date, DateTime(2026, 9));
      expect(data.prefs[BudgetKeys.began], '2026-09-01');

      // Typing, then an arrow: what was typed is saved in the period it
      // was typed in.
      await tester.tap(find.byKey(const ValueKey('period-today')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('assigned-$health')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('assign-field')),
        '70000',
      );
      await tester.tap(find.byKey(const ValueKey('period-next')));
      await settle(tester);
      data = (await tester.runAsync(db.loadLedger))!;
      final h = data.budgetAmounts.firstWhere((b) => b.categoryId == health);
      expect((h.amount, h.date), (7000000, DateTime(2026, 9)));
      await tidy(tester, db);
    });

    testWidgets('the Spending tab in sections by type, bills soonest due '
        'first (#469)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 2400));
      late int fund, rent, internet, laptop;
      await tester.runAsync(() async {
        fund = await db.createCategory('Car repairs');
        await db.setCategoryPlan(
          fund,
          CategoryPlan(
            categoryId: fund,
            kind: PlanKind.each,
            amount: 5000000,
            start: DateTime(2026, 9),
            spentEach: false,
          ),
        );
        CategoryPlan bill(int id, DateTime due) => CategoryPlan(
          categoryId: id,
          kind: PlanKind.byDate,
          amount: 10000000,
          start: DateTime(2026, 9),
          due: due,
          everyMonths: 1,
        );
        // Rent typed first, but Internet is due sooner.
        rent = await db.createCategory('Rent');
        await db.setCategoryPlan(rent, bill(rent, DateTime(2026, 9, 28)));
        internet = await db.createCategory('Internet');
        await db.setCategoryPlan(
          internet,
          bill(internet, DateTime(2026, 9, 22)),
        );
        laptop = await db.createCategory('Laptop');
        await db.setCategoryPlan(
          laptop,
          CategoryPlan(
            categoryId: laptop,
            kind: PlanKind.byDate,
            amount: 30000000,
            start: DateTime(2026, 9),
            due: DateTime(2026, 12, 31),
          ),
        );
        await db.setPreference(ReadyKeys.goal(laptop), 'yes');
      });
      await settle(tester);
      await openBudget(tester);
      double top(Key k) => tester.getTopLeft(find.byKey(k)).dy;
      final order = [
        const ValueKey('budget-section-dayToDay'),
        const ValueKey('budget-section-fund'),
        ValueKey('category-row-$fund'),
        const ValueKey('budget-section-bill'),
        ValueKey('category-row-$internet'),
        ValueKey('category-row-$rent'),
        const ValueKey('budget-section-goal'),
        ValueKey('category-row-$laptop'),
        const ValueKey('budget-saved'),
      ];
      // A section's name is above its first row (#489), and they start at
      // the same place across.
      for (var i = 1; i < order.length; i++) {
        expect(
          top(order[i - 1]),
          lessThanOrEqualTo(top(order[i])),
          reason: '$i',
        );
      }
      expect(
        tester.getTopLeft(find.byKey(order[1])).dx,
        tester.getTopLeft(find.byKey(order[2])).dx,
      );
      expect(top(order[1]), lessThan(top(order[2])));
      expect(top(order[2]), lessThan(top(order[3])));
      // No line under a name says what its Left is (#482).
      expect(find.textContaining('Left is what'), findsNothing);
      // A fund has no Group to pick: groups are Day-to-day's.
      await editCategory(tester, 'Car repairs');
      expect(find.byKey(const ValueKey('category-group')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('plans: the four kinds, Assign, the top button, ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), gifts = id('Gifts');
      final tuition = id('Tuition'), clothing = id('Clothing');
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      String preview() =>
          tester.widget<Text>(find.byKey(const ValueKey('plan-preview'))).data!;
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
        // What was typed can add a line: Edit scrolls until Save shows.
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      // A click that writes to the database: in real time, so each write
      // in a chain gets its turn.
      Future<void> click(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(ValueKey(key)));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      Future<void> save() => click('edit-save');

      // A choice that makes Edit taller: it scrolls until Save is in view.
      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      // No plans yet: nothing to assign at the top.
      expect(find.byKey(const ValueKey('assign-planned')), findsNothing);

      // Groceries, spent through the month: Edit in its menu opens it
      // under the row, with no plan to begin with; the line says what a
      // plan comes to; Enter saves.
      await editCategory(tester, 'Groceries');
      expect(
        find.byKey(ValueKey('category-editor-$groceries')),
        findsOneWidget,
      );
      // No due date, and an amount each month.
      await type('plan-amount', '900000');
      expect(preview(), '₮900,000 a month');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('category-editor-$groceries')), findsNothing);
      await reload();
      expect(data.plans[groceries]!.kind, PlanKind.each);
      expect(data.plans[groceries]!.amount, 90000000);
      // Nothing assigned yet, so the line is named as the plan, apart
      // from the Assigned beside it (#467).
      expect(saidOnPoint('Planned ₮900,000 a month'), findsWidgets);

      // Its own Assign fills just that line, quietly. Then Assigned says
      // what the line said, so the line goes (#467).
      await click('plan-assign-$groceries');
      await reload();
      expect(data.budgetAmounts.single.amount, 90000000);
      expect(find.byKey(ValueKey('plan-assign-$groceries')), findsNothing);
      expect(find.byKey(ValueKey('plan-note-$groceries')), findsNothing);
      expect(find.textContaining('₮900,000 a month'), findsNothing);

      // Tuition, a bill due on a date. September to January is five parts.
      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '2000000');
      // The date is still missing: Save outlines it and stays.
      await save();
      expect(find.byKey(ValueKey('category-editor-$tuition')), findsOneWidget);
      await type('plan-date', '2027.01.15');
      expect(preview(), '₮2,000,000 by 2027.01.15 · ₮400,000 a month');
      await tester.tap(find.byKey(const ValueKey('plan-repeat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-repeat-12')));
      await tester.pumpAndSettle();
      expect(find.text('Every year'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_open.png'),
      );
      await save();
      await reload();
      expect(data.plans[tuition]!.due, DateTime(2027, 1, 15));
      expect(data.plans[tuition]!.everyMonths, 12);
      expect(data.plans[tuition]!.start, DateTime(2026, 9, 16));

      // Gifts, a set amount that builds.
      await editCategory(tester, 'Gifts');
      await type('plan-amount', '50000');
      await save();
      expect(saidOnPoint('Planned ₮50,000 a month'), findsWidgets);

      // Clothing, an amount by a date, once: September to December is
      // four parts.
      await editCategory(tester, 'Clothing');
      await pick('plan-type-bill');
      await type('plan-amount', '600000');
      await type('plan-date', '2026.12.31');
      expect(preview(), '₮600,000 by 12.31 · ₮150,000 a month');
      await save();

      // The top button names what it will do, then does it, in one undo.
      expect(
        find.text('Assign what’s planned · ₮600,000 in 3 categories'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('assign-planned-over')), findsNothing);
      // Back to the top of the list: opening Tuition's plan scrolled it.
      await tester.drag(
        find.byKey(ValueKey('category-row-$groceries')),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      // The top is one sum standing on end, a line per term (#461, #753):
      // September's income, less what was assigned and what categories
      // overspent, is Not assigned. No bank figure is in it: ₮16,868,950
      // sits in the accounts, and it isn't on this page.
      String figure(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key))).data!;
      // One line has cents, so every line shows them: the column adds
      // up by eye.
      expect(figure('sum-income'), '₮2,500,000.00');
      expect(figure('sum-assigned'), '₮900,000.00');
      expect(figure('sum-overspent'), '₮295,090.50');
      expect(find.text('Assigned'), findsWidgets);
      expect(find.text('Overspent'), findsOneWidget);
      // Each line under the one before, the result under them all.
      double lineTop(String key) =>
          tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      expect(lineTop('sum-assigned'), greaterThan(lineTop('sum-income')));
      expect(lineTop('sum-overspent'), greaterThan(lineTop('sum-assigned')));
      expect(lineTop('not-assigned'), greaterThan(lineTop('sum-overspent')));
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('not-assigned'))).data,
        '₮1,304,909.50',
      );
      expect(find.text('Income'), findsWidgets);
      expect(find.byKey(const ValueKey('sum-from')), findsNothing);
      expect(find.byKey(const ValueKey('you-have')), findsNothing);
      expect(find.text('Cash & bank'), findsNothing);
      expect(find.text('In categories'), findsNothing);
      expect(find.textContaining('16,868,950'), findsNothing);
      // Beside the sum, in the card: Assign what's planned (#753).
      final assignAll = tester.getRect(
        find.byKey(const ValueKey('assign-planned')),
      );
      final sum = tester.getRect(find.byKey(const ValueKey('budget-sum')));
      expect(assignAll.left, greaterThan(sum.right));
      expect(assignAll.top, lessThan(sum.bottom));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('budget-next')),
          matching: find.byKey(const ValueKey('assign-planned')),
        ),
        findsOneWidget,
      );
      // What the month's recurring payments still ask, beside their
      // heading (owner, 2026-12-02).
      expect(
        find.text('₮550,000 still to set aside in September'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plans.png'),
      );
      await click('assign-planned');
      await reload();
      expect(
        {for (final b in data.budgetAmounts) b.categoryId: b.amount},
        {
          groceries: 90000000,
          tuition: 40000000,
          gifts: 5000000,
          clothing: 15000000,
        },
      );
      expect(find.text('Assigned ₮600,000 to 3 categories'), findsOneWidget);
      expect(find.byKey(const ValueKey('assign-planned')), findsNothing);
      // A bill on track says nothing: one line, a word only when it matters
      // (#365).
      expect(find.byKey(ValueKey('plan-state-$tuition')), findsNothing);
      expect(find.textContaining('on track'), findsNothing);
      // The bar after a name (#460, where the ring was, #241): Groceries
      // has used ₮276,650.50 of its ₮900,000; Childcare, with nothing in
      // it and nothing spent, has none; Tuition and Clothing save for a
      // date, so they sit under Bills, after the everyday categories, with
      // no bar (#274).
      expect(find.byKey(ValueKey('used-$groceries')), findsOneWidget);
      expect(find.byType(UsedRing), findsNothing);
      // Every bar is the same length and shows its own money (#465):
      // ₮623,349.50 of Groceries' ₮900,000 is left, gold since some is
      // spent. Transport spent ₮120,000 with nothing assigned: no bar, as
      // it had nothing to picture.
      dynamic bar(int category) => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(ValueKey('used-$category')),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;
      String words(int category) => tester
          .widget<Tooltip>(
            find.descendant(
              of: find.byKey(ValueKey('used-$category')),
              matching: find.byType(Tooltip),
            ),
          )
          .message!;
      expect(bar(groceries).share, closeTo(62334950 / 90000000, 1e-9));
      expect(bar(groceries).fill, Mid.gold);
      expect(words(groceries), '₮276,650.50 of ₮900,000 spent');
      expect(
        tester.getSize(find.byKey(ValueKey('used-$groceries'))).width,
        180,
      );
      expect(find.byKey(ValueKey('used-${id('Transport')}')), findsNothing);
      expect(find.byKey(ValueKey('used-${id('Childcare')}')), findsNothing);
      expect(find.byKey(ValueKey('used-$tuition')), findsNothing);
      expect(find.byKey(ValueKey('used-$clothing')), findsNothing);
      // Nor the safety net under Saved: it fills rather than empties.
      expect(find.byKey(ValueKey('used-${id('Safety net')}')), findsNothing);
      // The list at its top, where no section's name is stuck over rows.
      await shown(tester, find.byKey(ValueKey('category-row-$groceries')));
      double top(Key k) => tester.getTopLeft(find.byKey(k)).dy;
      // In sections by type (#469): Day-to-day, then Recurring payments,
      // grouped by how often (owner, 2026-12-02): Tuition, every year,
      // before Clothing, once, which comes last. No funds or goals: no
      // heading.
      const bills = ValueKey('budget-section-bill');
      expect(
        top(const ValueKey('budget-section-dayToDay')),
        lessThanOrEqualTo(top(ValueKey('category-row-$groceries'))),
      );
      // What a bill's Left is, is said when it's pointed at, not on a line
      // under the heading (#482).
      expect(find.textContaining('Left is what'), findsNothing);
      expect(find.byKey(const ValueKey('budget-section-fund')), findsNothing);
      expect(find.byKey(const ValueKey('budget-section-goal')), findsNothing);
      expect(top(ValueKey('category-row-$groceries')), lessThan(top(bills)));
      expect(
        top(bills),
        lessThanOrEqualTo(top(ValueKey('category-row-$tuition'))),
      );
      expect(
        top(ValueKey('category-row-$tuition')),
        lessThan(top(ValueKey('category-row-$clothing'))),
      );
      expect(find.text('EVERY YEAR'), findsOneWidget);
      expect(find.text('ONCE'), findsOneWidget);
      expect(find.byKey(ValueKey('due-$tuition')), findsOneWidget);

      expect(
        top(ValueKey('category-row-$clothing')),
        lessThan(top(const ValueKey('budget-saved'))),
      );
      // Under them, the month's totals (#273): what was assigned, and what
      // every category spent.
      expect(
        tester
            .widget<Money>(find.byKey(const ValueKey('total-assigned-MNT')))
            .minor,
        150000000,
      );
      final sept = Budget.of(
        data,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: DateTime(2026, 9, 16),
      );
      expect(
        tester
            .widget<Money>(
              find.descendant(
                of: find.byKey(const ValueKey('total-spent-MNT')),
                matching: find.byType(Money),
              ),
            )
            .minor,
        sept.lines.values.fold(0, (s, l) => s + l.spent),
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plans_assigned.png'),
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.budgetAmounts.map((b) => b.categoryId), [groceries]);
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      await reload();
      expect(data.budgetAmounts, hasLength(4));

      // Edit, from the menu (the line under the name is gone now that
      // Assigned says it, #467); saving No plan says so, and ⌘Z
      // brings it back. The toast goes first: it sits over the rows.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await editCategory(tester, 'Gifts');
      // An empty amount is no plan.
      await type('plan-amount', '');
      await save();
      await reload();
      expect(data.plans[gifts], isNull);
      expect(find.text('Remove the plan for Gifts'), findsOneWidget);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[gifts]!.kind, PlanKind.each);

      // This money is, on its own, is a change worth saving: nothing else
      // about the plan moves with it, so a Save that only noticed the
      // other answers wrote nothing at all and the row snapped back
      // (#404, code review).
      await editCategory(tester, 'Groceries');
      expect(data.plans[groceries]!.spentEach, isTrue);
      await reveal(tester, find.byKey(const ValueKey('plan-type-fund')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-type-fund')));
      await tester.pumpAndSettle();
      await save();
      await reload();
      expect(data.plans[groceries]!.spentEach, isFalse);
      expect(data.plans[groceries]!.amount, 90000000);
      // And back again, which is the way the Safety net has to come after
      // the v25 upgrade decided for it.
      await editCategory(tester, 'Groceries');
      await reveal(tester, find.byKey(const ValueKey('plan-type-dayToDay')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-type-dayToDay')));
      await tester.pumpAndSettle();
      await save();
      await reload();
      expect(data.plans[groceries]!.spentEach, isTrue);

      // Groceries no longer carries over; Esc on another leaves it alone.
      await editCategory(tester, 'Groceries');
      await reveal(tester, find.byKey(const ValueKey('plan-carry-off')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-carry-off')));
      await tester.pumpAndSettle();
      await save();
      await reload();
      expect(data.plans[groceries]!.rollover, isFalse);
      // Assigned already says ₮900,000: only what the plan adds (#467).
      expect(
        saidOnPoint('what’s left goes back to not assigned'),
        findsWidgets,
      );
      // Clothing saves for a date, so it sits under Bills, lower down.
      await reveal(tester, find.byKey(ValueKey('plan-note-$clothing')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('plan-note-$clothing')));
      await tester.pumpAndSettle();
      await type('plan-amount', '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byKey(ValueKey('category-editor-$clothing')), findsNothing);
      await reload();
      expect(data.plans[clothing]!.amount, 60000000);
      await tidy(tester, db);
    });

    testWidgets('Custom…: the second Tuesday of the month, three times', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final clothing = data.categories
          .firstWhere((c) => c.name == 'Clothing')
          .id;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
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

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      await editCategory(tester, 'Clothing');
      await pick('plan-type-bill');
      await type('plan-amount', '300000');
      await type('plan-date', '2026.10.15');
      // Custom… opens the block: every 1 month, on a weekday, ends after
      // 3 times.
      await pick('plan-repeat');
      await pick('plan-repeat-custom');
      expect(find.byKey(const ValueKey('plan-every-n')), findsOneWidget);
      expect(find.text('Day of the month'), findsOneWidget);
      // Picking A weekday starts from the date: 10.15 is the third
      // Thursday.
      await pick('plan-nth-on');
      expect(find.text('third'), findsOneWidget);
      expect(find.text('Thursday'), findsOneWidget);
      await pick('plan-nth');
      await pick('plan-nth-2');
      await pick('plan-nth-weekday');
      await pick('plan-nth-weekday-2');
      await pick('plan-ends-count');
      await type('plan-end-count', '3');
      // The whole panel in the picture, from its heading.
      await reveal(tester, find.byKey(const ValueKey('edit-name')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_custom.png'),
      );
      await reveal(tester, find.byKey(const ValueKey('edit-save')));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await reload();
      final plan = data.plans[clothing]!;
      expect((plan.everyMonths, plan.nth, plan.nthWeekday), (1, 2, 2));
      expect(plan.endCount, 3);
      // October's second Tuesday (10.13) is before 10.15: the bills are
      // November's, December's and January's, then no more.
      expect(Budget.dueAfter(plan, 0), DateTime(2026, 11, 10));
      expect(Budget.lastDue(plan), DateTime(2027, 1, 12));
      // Opened again, the block shows what was saved.
      await editCategory(tester, 'Clothing');
      expect(find.text('second'), findsOneWidget);
      expect(find.text('Tuesday'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-end-count')), findsOneWidget);
      // Every 2 weeks on Monday and Thursday instead.
      await pick('plan-every-unit');
      await pick('plan-every-unit-weeks');
      await type('plan-every-n', '2');
      await pick('plan-weekday-1');
      await pick('plan-weekday-4');
      await pick('plan-ends-never');
      await reveal(tester, find.byKey(const ValueKey('edit-save')));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('edit-save')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await reload();
      final weekly = data.plans[clothing]!;
      expect(weekly.everyDays, 14);
      expect(weekly.weekdays, [1, 4]);
      expect(weekly.endCount, isNull);
      expect(Budget.dueAfter(weekly, 0), DateTime(2026, 10, 15));
      expect(Budget.dueAfter(weekly, 1), DateTime(2026, 10, 26));
      await tidy(tester, db);
    });

    testWidgets('a bill twice a month: both days asked for, and shown again', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      final tuition = data.categories.firstWhere((c) => c.name == 'Tuition').id;
      final checking = data.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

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

      Future<void> save() async {
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '500000');
      await pick('money-accounts');
      await pick('money-account-$checking');
      await pick('plan-repeat');
      await pick('plan-repeat-twice');
      // The days replace the date, and there's nothing in them to begin
      // with.
      expect(find.byKey(const ValueKey('plan-date')), findsNothing);
      expect(find.text('Twice a month'), findsOneWidget);
      // When it starts may be left empty: this month (#356).
      expect(find.byKey(const ValueKey('plan-start')), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);
      await save();
      // Without them Save doesn't save.
      expect(find.byKey(const ValueKey('edit-save')), findsOneWidget);
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.plans[tuition], isNull);
      await type('plan-day1', '1');
      await type('plan-day2', '15');
      // The window keeps up as they're typed.
      expect(find.text('Enter the amount and the date'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_plan_twice.png'),
      );
      await save();
      data = (await tester.runAsync(db.loadLedger))!;
      final plan = data.plans[tuition]!;
      expect(plan.monthDays, [1, 15]);
      expect(plan.everyMonths, isNull);
      expect(plan.due!.day, 1);
      expect(plan.paidFrom, checking);
      // Open again: the same days, under the same choice.
      await editCategory(tester, 'Tuition');
      expect(find.text('Twice a month'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-day2')))
            .controller!
            .text,
        '15',
      );
      // Starts later: its first bill is the first of its days from then.
      final y = plan.due!.year + 1;
      await type('plan-start', '$y.03.05');
      await save();
      data = (await tester.runAsync(db.loadLedger))!;
      expect(data.plans[tuition]!.due, DateTime(y, 3, 15));
      expect(data.plans[tuition]!.monthDays, [1, 15]);
      await tidy(tester, db);
    });

    testWidgets('a plan paid from an account schedules its bill; a cap; ⌘Z', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final tuition = id('Tuition'), gifts = id('Gifts');
      final checking = data.openAccounts
          .firstWhere((a) => a.name == 'TDB Checking')
          .id;
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      Future<void> type(String key, String text) async {
        // With the step band over the tabs (#487) the list is two rows
        // shorter: a field low in Edit may not be built until it's
        // scrolled to.
        if (find.byKey(ValueKey(key)).evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -200));
          await tester.pumpAndSettle();
        }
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

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        // The panel can reach past the window's edge (the goal question
        // makes it taller).
        await reveal(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        // The panel can have grown past the window's edge (Custom…).
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      Iterable<TxnData> bills() =>
          data.txns.where((x) => x.planCategoryId == tuition && x.scheduled);

      // Tuition on 01.15, paid from TDB Checking: a scheduled row there,
      // named by its category.
      await editCategory(tester, 'Tuition');
      await pick('plan-type-bill');
      await type('plan-amount', '2000000');
      await type('plan-date', '2027.01.15');
      // Opened low in the list, the panel's lower rows can sit under the
      // window's edge until it scrolls.
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      // One control for the account (#180): TDB Checking, its Paid
      // from, is where the bill is scheduled.
      await pick('money-accounts');
      await pick('money-account-$checking');
      expect(
        find.textContaining('The payment shows in TDB Checking'),
        findsOneWidget,
      );
      // Every six months, typed under "Every…" (a gap the presets don't
      // offer).
      await pick('plan-repeat');
      await pick('plan-repeat-custom');
      await type('plan-every-n', '6');
      await pick('plan-every-unit');
      await pick('plan-every-unit-months');
      expect(find.text('Custom'), findsOneWidget);
      await save();
      await reload();
      expect(data.plans[tuition]!.everyMonths, 6);
      final bill = bills().single;
      expect(bill.date, DateTime(2027, 1, 15));
      expect(
        bill.entries.singleWhere((e) => e.accountId == checking).amount,
        -200000000,
      );
      expect(
        data.registerFor(checking).scheduled.map((r) => r.payee),
        contains('Tuition'),
      );
      // ⌘Z takes the plan and its bill away together.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[tuition], isNull);
      expect(bills(), isEmpty);

      // Gifts, a fund: a set amount up to what it holds at most.
      await editCategory(tester, 'Gifts');
      // With the step band over the tabs (#487) the list is two rows
      // shorter, and the card can sit under the section's name.
      await shown(tester, find.byKey(const ValueKey('plan-type-fund')));
      await tester.tap(find.byKey(const ValueKey('plan-type-fund')));
      await tester.pumpAndSettle();
      await type('plan-amount', '50000');
      await type('plan-up-to', '200000');
      await save();
      await reload();
      expect(data.plans[gifts]!.upTo, 20000000);
      expect(saidOnPoint('₮50,000 a month · up to ₮200,000'), findsWidgets);
      await tidy(tester, db);
    });

    testWidgets('a budget line: a group, a note, one month of its own, and '
        'clearing a month, each undone with ⌘Z (#100)', (tester) async {
      final db = await pumpLedger(tester);
      await openBudget(tester);
      var data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final gifts = id('Gifts'), clothing = id('Clothing');
      final sep = DateTime(2026, 9);
      Future<void> reload() async =>
          data = (await tester.runAsync(db.loadLedger))!;
      Future<void> type(String key, String text) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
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

      Future<void> pick(String key) async {
        await shown(tester, find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        await reveal(tester, find.byKey(const ValueKey('edit-save')));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('edit-save')));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
      }

      // Gifts: ₮50,000 a month, ₮80,000 just for September, in a new
      // group, with a note.
      await editCategory(tester, 'Gifts');
      // Asked only once there's a set amount.
      expect(find.byKey(const ValueKey('plan-once')), findsNothing);
      await type('plan-amount', '50000');
      expect(find.text('Just for September'), findsOneWidget);
      await type('plan-once', '80000');
      expect(find.text('Back to ₮50,000 in October.'), findsOneWidget);
      await pick('category-group');
      await pick('category-group-new');
      await type('category-new-group', 'Family');
      await type('category-note', 'Birthdays and Tsagaan Sar');
      await reveal(tester, find.byKey(const ValueKey('edit-name')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_line_edit.png'),
      );
      await save();
      await reload();
      expect(data.plans[gifts]!.amount, 5000000);
      expect(data.plans[gifts]!.once, {sep: 8000000});
      expect(data.accounts[gifts]!.budgetGroup, 'Family');
      expect(data.accounts[gifts]!.note, 'Birthdays and Tsagaan Sar');
      expect(
        saidOnPoint('₮80,000 in September only, then ₮50,000 a month'),
        findsWidgets,
      );
      expect(find.byKey(const ValueKey('budget-group-Family')), findsOneWidget);
      // The note is a mark after the name, whole when pointed at, and the
      // row is as tall as one with nothing to say (#483).
      expect(find.byKey(ValueKey('category-note-$gifts')), findsOneWidget);
      expect(find.text('Birthdays and Tsagaan Sar'), findsNothing);
      expect(find.byTooltip('Birthdays and Tsagaan Sar'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(ValueKey('category-$gifts'))).height,
        tester.getSize(find.byKey(ValueKey('category-$clothing'))).height,
      );
      expect(
        tester.getSize(find.byKey(ValueKey('category-$gifts'))).height,
        40,
      );
      // Clothing joins the group from the list: one heading over both.
      await editCategory(tester, 'Clothing');
      await pick('category-group');
      await pick('category-group-Family');
      await save();
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, 'Family');
      expect(find.byKey(const ValueKey('budget-group-Family')), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_line_group.png'),
      );
      // Under it, after the categories in no group.
      final heading = tester.getTopLeft(
        find.byKey(const ValueKey('budget-group-Family')),
      );
      expect(tester.getTopLeft(find.text('Gifts')).dy, greaterThan(heading.dy));
      expect(
        tester.getTopLeft(find.text('Groceries')).dy,
        lessThan(heading.dy),
      );
      // ⌘Z takes Clothing out of it again.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, isNull);
      // ⌘⇧Z puts it back in.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await settle(tester);
      await reload();
      expect(data.accounts[clothing]!.budgetGroup, 'Family');

      // Skip September instead: nothing asked, the line says what comes
      // after.
      await editCategory(tester, 'Gifts');
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-once')))
            .controller!
            .text,
        '80,000',
      );
      await pick('plan-once-skip');
      expect(
        find.text(
          'Nothing set aside in September. Back to ₮50,000 in October.',
        ),
        findsOneWidget,
      );
      // Use ₮50,000 goes back to the plan's by the mouse alone.
      expect(find.byKey(const ValueKey('plan-once-usual')), findsOneWidget);
      await save();
      await reload();
      expect(data.plans[gifts]!.once, {sep: 0});
      expect(
        saidOnPoint('Skipped in September, then ₮50,000 a month'),
        findsWidgets,
      );
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      await reload();
      expect(data.plans[gifts]!.once, {sep: 8000000});

      await tidy(tester, db);
    });

    testWidgets(
      'clearing a month from the Total row, undone with ⌘Z (#100, #762)',
      (tester) async {
        final db = await pumpLedger(tester);
        await openBudget(tester);
        var data = (await tester.runAsync(db.loadLedger))!;
        int id(String name) =>
            data.categories.firstWhere((c) => c.name == name).id;
        final gifts = id('Gifts'), clothing = id('Clothing');
        final sep = DateTime(2026, 9);
        Future<void> reload() async =>
            data = (await tester.runAsync(db.loadLedger))!;
        // Clear September's Assigned: the window says how much and which
        // end short; Cancel leaves it, Clear takes it, ⌘Z puts it back.
        await tester.runAsync(() async {
          await db.setBudgetAmount(gifts, sep, DateTime(2026, 9, 30), 3000000);
          await db.setBudgetAmount(
            clothing,
            sep,
            DateTime(2026, 9, 30),
            2000000,
          );
          // As the first amount typed on the page records it.
          await db.setPreference(BudgetKeys.began, '2026-09-01');
          // Groceries spent more than this: cleared, it ends September short.
          await db.setBudgetAmount(
            id('Groceries'),
            sep,
            DateTime(2026, 9, 30),
            10000000,
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        await reload();
        int assigned() => data.budgetAmounts
            .where((b) => !b.date.isBefore(sep) && b.date.month == 9)
            .fold(0, (sum, b) => sum + b.amount);
        final before = assigned();
        expect(before, greaterThan(0));
        // On the Total row, beside the Assigned total it empties (#762).
        final clear = find.byKey(const ValueKey('clear-assigned'));
        expect(clear, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('budget-total-MNT')),
            matching: clear,
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: clear, matching: find.byType(Text)),
              )
              .data,
          'Clear September’s Assigned…',
        );
        await tester.ensureVisible(clear);
        await tester.pumpAndSettle();
        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(find.text('Clear September’s Assigned?'), findsOneWidget);
        // Groceries had spent more than its ₮100,000: that much was
        // covering its spending, and only ₮50,000 comes back (budget
        // review).
        expect(
          find.text('₮150,000.00 comes out of 3 categories.'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Not assigned goes up ₮50,000.00; ₮100,000.00 was covering what '
            'was already spent.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('176,650.50 → '), findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/budget_clear_window.png'),
        );
        await tester.tap(find.byKey(const ValueKey('clear-assigned-cancel')));
        await tester.pumpAndSettle();
        await reload();
        expect(assigned(), before);
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('clear-assigned-confirm')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        await reload();
        expect(assigned(), 0);
        expect(clear, findsNothing);
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await reload();
        expect(assigned(), before);
        await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
        await settle(tester);
        await reload();
        expect(assigned(), 0);
        await tidy(tester, db);
      },
    );

    testWidgets('Assign what’s planned says inside the button when the plans '
        'are more than is not assigned', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      // ₮20,000,000 a month for Groceries, with September's ₮2,500,000 of
      // income to give out (what the accounts hold is no part of it).
      await tester.runAsync(
        () => db.setCategoryPlan(
          groceries,
          CategoryPlan(
            categoryId: groceries,
            kind: PlanKind.each,
            amount: 2000000000,
            start: DateTime(2026, 9, 1),
          ),
        ),
      );
      await openBudget(tester);
      await settle(tester);
      final button = find.byKey(const ValueKey('assign-planned'));
      final warning = find.byKey(const ValueKey('assign-planned-over'));
      // The warning names the figure the card shows as Not assigned, and
      // sits inside the button's own outline, under its words (owner,
      // 2026-11-14: "How would the user know what that text is referring
      // to?").
      // And what the click does to it (#468).
      expect(
        tester.widget<Text>(warning).data,
        'Only ₮2,500,000.00 is not assigned, so this makes ₮17,500,000.00 '
        'assigned too much',
      );
      expect(find.descendant(of: button, matching: warning), findsOneWidget);
      final box = tester.getRect(button), line = tester.getRect(warning);
      expect(box.contains(line.topLeft), isTrue);
      expect(box.contains(line.bottomRight), isTrue);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_assign_over.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('a row adds up: what it brought in from the month before '
        'has a column before Assigned (owner, 2026-11-26)', (tester) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      final groceries = data.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      // September's Groceries spent ₮276,650.50 and is given ₮276,000:
      // October starts ₮650.50 short.
      await tester.runAsync(
        () => db.setBudgetAmount(
          groceries,
          DateTime(2026, 9, 1),
          DateTime(2026, 9, 30),
          27600000,
        ),
      );
      await openBudget(tester);
      await settle(tester);
      // The month the budget began brought nothing in: no column.
      expect(find.byKey(const ValueKey('budget-head-from')), findsNothing);
      expect(find.byKey(ValueKey('from-$groceries')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('period-next')));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('budget-head-from')))
            .data,
        'From September',
      );
      final from = find.byKey(ValueKey('from-$groceries'));
      final money = tester.widget<Money>(from);
      expect(money.minor, -65050);
      expect(money.color, Mid.coral);
      // It stands before Assigned, in the row's own line.
      final cell = tester.getRect(from);
      final assigned = tester.getRect(
        find.byKey(ValueKey('assigned-$groceries')),
      );
      expect(cell.right, lessThan(assigned.left + 1));
      expect((cell.center.dy - assigned.center.dy).abs(), lessThan(2));
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_from_column.png'),
      );
      // A category that brought nothing in leaves its cell blank.
      final now = (await tester.runAsync(db.loadLedger))!;
      final october = Budget.of(
        now,
        start: DateTime(2026, 10, 1),
        end: DateTime(2026, 10, 31),
        today: DateTime(2026, 9, 16),
      );
      final blank = [
        for (final MapEntry(:key, :value) in october.lines.entries)
          if (value.fromBefore == 0) key,
      ];
      expect(blank, isNotEmpty);
      for (final id in blank) {
        expect(find.byKey(ValueKey('from-$id')), findsNothing);
      }
      await tidy(tester, db);
    });

    testWidgets('a bar: a little over is whole and coral, untouched is '
        'whole and green; the sum over its income (#460, #465)', (
      tester,
    ) async {
      final db = await pumpLedger(tester, size: const Size(1440, 960));
      final data = (await tester.runAsync(db.loadLedger))!;
      int id(String name) =>
          data.categories.firstWhere((c) => c.name == name).id;
      final groceries = id('Groceries'), gifts = id('Gifts');
      final sep = DateTime(2026, 9, 1), end = DateTime(2026, 9, 30);
      // Groceries spent ₮276,650.50: with ₮276,000 assigned it is ₮650.50
      // over, and the whole bar is coral however little that is.
      await tester.runAsync(
        () => db.setBudgetAmount(groceries, sep, end, 27600000),
      );
      await openBudget(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);
      dynamic bar(int category) => tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(ValueKey('used-$category')),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;
      String words(int category) => tester
          .widget<Tooltip>(
            find.descendant(
              of: find.byKey(ValueKey('used-$category')),
              matching: find.byType(Tooltip),
            ),
          )
          .message!;
      expect(bar(groceries).share, 1);
      expect(bar(groceries).fill, Mid.coral);
      expect(
        words(groceries),
        'Overspent by ₮650.50: ₮276,650.50 spent of ₮276,000',
      );
      // Gifts is given more than the month's income and nothing is spent
      // from it: whole and green, and no longer than Groceries' bar.
      await tester.runAsync(
        () => db.setBudgetAmount(gifts, sep, end, 500000000),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(bar(gifts).share, 1);
      expect(bar(gifts).fill, Mid.green);
      expect(words(gifts), 'Nothing spent of ₮5,000,000 yet');
      expect(
        tester.getSize(find.byKey(ValueKey('used-$gifts'))).width,
        tester.getSize(find.byKey(ValueKey('used-$groceries'))).width,
      );
      // ₮5,276,000 given out against September's ₮2,500,000, and
      // categories overspent besides: the result takes Not assigned's
      // place in the sum (#461): Short (#470). No line of its parts under
      // it: the lines above it are the parts (#753).
      Future<ShortBy> short() async {
        final now = (await tester.runAsync(db.loadLedger))!;
        return Budget.of(
          now,
          start: sep,
          end: end,
          today: DateTime(2026, 9, 16),
        ).pools.first.shortBy();
      }

      String tg(int v) => formatShort(v, currency: Currency.mnt);
      final both = await short();
      expect(both.assigned, greaterThan(0));
      expect(both.spent, greaterThan(65050));
      expect(both.carried, 0);
      expect(find.text('Short'), findsOneWidget);
      expect(find.text('Not assigned'), findsNothing);
      expect(find.byKey(const ValueKey('assigned-over')), findsOneWidget);
      expect(find.textContaining('assigned too much'), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('sum-overspent'))).data,
        tg(both.spent),
      );
      // Gifts given ₮10 less than there is: what was assigned fits, and
      // the overspending is what's short. It isn't named assigning (the
      // first-time reader: "The problem is spending, not assigning").
      await tester.runAsync(
        () => db.setBudgetAmount(
          gifts,
          sep,
          end,
          500000000 - both.assigned - 1000,
        ),
      );
      await settle(tester);
      final rest = both.spent + both.loose - 1000;
      final loose = rest < both.loose ? rest : both.loose;
      expect(await short(), ShortBy(spent: rest - loose, loose: loose));
      expect(loose, 0, reason: 'the demo has nothing uncategorized');
      expect(find.text('Over budget'), findsOneWidget);
      expect(find.text('Assigned too much'), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('assigned-over'))).data,
        tg(rest),
      );
      await tidy(tester, db);
    });

    testWidgets(
      'a category’s currency and accounts: two pools, the checklist',
      (tester) async {
        final db = await pumpLedger(tester);
        // A dollar account, and $2,500 of income paid into it in
        // September: what there is to assign in dollars is the dollars
        // that came in, never what an account holds (#461).
        await tester.runAsync(() async {
          final afcu = await db.createAccount(
            name: 'AFCU Checking',
            type: AccountType.asset,
            currency: Currency.usd,
          );
          await db.postOpeningBalance(
            accountId: afcu,
            date: DateTime(2026, 9, 1),
            balance: 900000,
          );
          await db.postSimple(
            accountId: afcu,
            date: DateTime(2026, 9, 5),
            today: DateTime(2026, 9, 16),
            payee: 'Consulting',
            counterAccountId: await db.incomeCategory(),
            amount: 250000,
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        await openBudget(tester);
        var data = (await tester.runAsync(db.loadLedger))!;
        Future<void> reload() async =>
            data = (await tester.runAsync(db.loadLedger))!;
        int id(String name) =>
            data.categories.firstWhere((c) => c.name == name).id;
        int account(String name) =>
            data.openAccounts.firstWhere((a) => a.name == name).id;
        Future<void> click(String key) async {
          await shown(tester, find.byKey(ValueKey(key)));
          await tester.runAsync(() async {
            await tester.tap(find.byKey(ValueKey(key)));
            await Future<void>.delayed(const Duration(milliseconds: 300));
          });
          await tester.pumpAndSettle();
        }

        String text(String key) =>
            tester.widget<Text>(find.byKey(ValueKey(key))).data!;

        // Each currency has its own sum in the top card.
        expect(text('not-assigned'), startsWith('₮'));
        expect(text('not-assigned-USD'), r'$2,500');

        // A new category in dollars.
        await tester.tap(find.byKey(const ValueKey('add-category')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('edit-name')),
          'Car insurance',
        );
        // The currency is picked from a dropdown.
        await tester.tap(find.byKey(const ValueKey('money-currency')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('money-currency-USD')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('new-category-add')));
        await settle(tester);
        await tester.pump(const Duration(seconds: 7)); // the toast goes
        await tester.pumpAndSettle();
        await reload();
        final insurance = id('Car insurance');
        expect(
          find.byKey(ValueKey('category-editor-$insurance')),
          findsNothing,
        );
        expect(data.accounts[insurance]!.currency, Currency.usd);

        // Assigned in dollars, out of the dollar pool only.
        await tester.tap(find.byKey(ValueKey('assigned-$insurance')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('assign-field')),
          '120',
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pumpAndSettle();
        expect(text('not-assigned-USD'), r'$2,380');
        // The tugrik line is its own: no dollars in it.
        expect(text('not-assigned'), startsWith('₮'));

        // More assigned than came in: never a minus beside Not assigned;
        // Assigned too much takes its place, in that currency's sum only.
        Future<void> assign(String amount) async {
          await tester.tap(find.byKey(ValueKey('assigned-$insurance')));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('assign-field')),
            amount,
          );
          await tester.runAsync(() async {
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await Future<void>.delayed(const Duration(milliseconds: 300));
          });
          await tester.pumpAndSettle();
        }

        expect(find.text('Assigned too much'), findsNothing);
        await assign('3000');
        // Dollars are over: no Not assigned for them, since Assigned too
        // much says it (owner, 2026-11-14).
        expect(find.byKey(const ValueKey('not-assigned-USD')), findsNothing);
        expect(text('assigned-over-USD'), r'$500');
        expect(find.text('Assigned too much'), findsOneWidget);
        expect(find.text('Not assigned'), findsOneWidget);
        expect(find.byKey(const ValueKey('assigned-over')), findsNothing);
        expect(text('not-assigned'), startsWith('₮'));
        // Money still to give out is green, and what was assigned too
        // much is coral (#327).
        Color? inkOf(String key) =>
            tester.widget<Text>(find.byKey(ValueKey(key))).style!.color;
        expect(inkOf('not-assigned'), Mid.green);
        expect(inkOf('assigned-over-USD'), Mid.coral);
        await assign('120');
        expect(find.text('Assigned too much'), findsNothing);
        expect(text('not-assigned-USD'), r'$2,380');
        expect(inkOf('not-assigned-USD'), Mid.green);

        // Its accounts: the one dollar account, checked. Groceries lists
        // the tugrik ones; unchecking all but Khan Savings says so on the
        // line.
        final groceries = id('Groceries');
        await editCategory(tester, 'Car insurance');
        expect(
          find.byKey(ValueKey('category-editor-$insurance')),
          findsOneWidget,
        );
        // Paid from is a dropdown of the accounts in its currency (#180):
        // with one dollar account it's that one.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('money-accounts')),
            matching: find.text('AFCU Checking'),
          ),
          findsOneWidget,
        );
        expect(find.text('All accounts'), findsNothing);
        await reveal(tester, find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('money-account-${account('AFCU Checking')}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('money-account-${account('TDB Checking')}')),
          findsNothing,
        );
        // Esc closes the dropdown first, then Edit.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('money-account-${account('AFCU Checking')}')),
          findsNothing,
        );
        expect(
          find.byKey(ValueKey('category-editor-$insurance')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('edit-cancel')));
        await tester.pumpAndSettle();
        await editCategory(tester, 'Groceries');
        await reveal(tester, find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        // Cards are accounts too: the Visa is in the list.
        expect(
          find.byKey(ValueKey('money-account-${account('Golomt Visa')}')),
          findsOneWidget,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/budget_accounts_open.png'),
        );
        final was = data.paidFrom[groceries];
        // Picking one closes it, and the button names it.
        await tester.tap(
          find.byKey(ValueKey('money-account-${account('Khan Savings')}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('money-accounts')),
            matching: find.text('Khan Savings'),
          ),
          findsOneWidget,
        );
        // Only dollars were assigned so far: the tugrik budget begins with
        // September, so its spending counts (each currency has its own
        // start, #163).
        await tester.runAsync(
          () => db.setPreference(BudgetKeys.began, '2026-09-01'),
        );
        await click('edit-save');
        await reload();
        expect(data.paidFrom[groceries], account('Khan Savings'));
        // September's groceries were paid from other accounts: that's
        // allowed, and nothing is said about it.
        expect(
          find.textContaining('which this category doesn’t use'),
          findsNothing,
        );
        await tester.drag(
          find.byKey(ValueKey('category-row-$groceries')),
          const Offset(0, 400),
        );
        await tester.pumpAndSettle();
        // Two currencies are two columns of one sum (#753): the dollars'
        // Income on the tugriks' line, to its right, and every name on
        // one line.
        final mnt = tester.getRect(find.byKey(const ValueKey('sum-income')));
        final usd = tester.getRect(
          find.byKey(const ValueKey('sum-income-USD')),
        );
        expect(usd.left, greaterThan(mnt.right));
        expect((usd.center.dy - mnt.center.dy).abs(), lessThan(1));
        for (final name in ['Income', 'Assigned', 'Overspent']) {
          expect(
            tester
                .getSize(
                  find.descendant(
                    of: find.byKey(const ValueKey('budget-sum')),
                    matching: find.text(name),
                  ),
                )
                .height,
            lessThan(24),
            reason: name,
          );
        }
        await expectLater(
          find.byType(LedgerScreen),
          matchesGoldenFile('goldens/budget_currencies.png'),
        );
        // ⌘Z puts its Paid from back.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await reload();
        expect(data.paidFrom[groceries], was);

        // Changing Car insurance to tugrik says what it takes back first.
        await editCategory(tester, 'Car insurance');
        // An amount typed in dollars is emptied for the new currency.
        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('plan-amount')),
            matching: find.byType(EditableText),
            matchRoot: true,
          ),
          '120',
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('plan-amount')))
              .controller!
              .text,
          '120',
        );
        // Edit is taller than the window now: its heading row is above.
        await reveal(tester, find.byKey(const ValueKey('money-currency')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('money-currency')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('money-currency-MNT')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('plan-amount')))
              .controller!
              .text,
          isEmpty,
        );
        expect(
          text('money-change'),
          r'Changing the currency sends the $120.00 assigned to it back to '
          'not assigned',
        );
        // In tugrik it's paid from a tugrik account, asked for again.
        await reveal(tester, find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        expect(find.text('Choose an account'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('money-accounts')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('money-account-${account('TDB Checking')}')),
        );
        await tester.pumpAndSettle();
        await click('edit-save');
        await reload();
        expect(data.accounts[insurance]!.currency, Currency.mnt);
        expect(data.budgetAmounts, isEmpty);
        // It counts from this period on in its new currency.
        expect(data.prefs['budget.from.$insurance'], '2026-09-01');
        expect(text('not-assigned-USD'), r'$2,500');
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        await reload();
        expect(data.accounts[insurance]!.currency, Currency.usd);
        expect(data.budgetAmounts.single.amount, 12000);
        expect(data.prefs['budget.from.$insurance'], isNull);
        await tidy(tester, db);
      },
    );

    testWidgets('money in still in Not categorized is said under Income, and '
        'shows its rows (#182)', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 15),
          today: DateTime(2026, 9, 16),
          payee: 'LoveSol',
          counterAccountId: await db.createCategory('Not categorized'),
          amount: 250000000,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await openBudget(tester);
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '₮2,500,000.00 more came in and is still in Not categorized: '
          'file it under Income to count it here.',
        ),
        findsOneWidget,
      );
      // The amount that came in is green; the word before it isn't (#327).
      final line = tester
          .widget<RichText>(
            find.descendant(
              of: find.byKey(const ValueKey('income-line')),
              matching: find.byType(RichText),
            ),
          )
          .text;
      final green = <String>[], plain = <String>[];
      line.visitChildren((span) {
        if (span is TextSpan && span.text != null) {
          (span.style?.color == Mid.green ? green : plain).add(span.text!);
        }
        return true;
      });
      expect(green, hasLength(1));
      expect(green.single, startsWith('₮'));
      expect(plain.join(), 'Income: ');
      await tester.tap(find.byKey(const ValueKey('income-waiting')));
      await settle(tester);
      expect(find.text('LoveSol'), findsWidgets);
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

      // Its menu, from a right-click or ⋯, is Edit and Delete.
      await reveal(tester, find.text('Coffee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(2));
      expect(find.text('Edit'), findsOneWidget);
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
    });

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
    });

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
    });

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
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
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
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      await tap('money-accounts');
      await tap('money-account-$tdb');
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
      expect(find.text('How will this money be spent?'), findsOneWidget);
      for (final k in ['dayToDay', 'fund', 'bill', 'goal']) {
        expect(find.byKey(ValueKey('plan-type-$k')), findsOneWidget);
      }
      // Day-to-day to begin with; the window asks nothing that Edit keeps
      // for later.
      expect(find.text('Set aside each month'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-repeat')), findsNothing);
      expect(find.byKey(const ValueKey('category-note')), findsNothing);
      expect(find.byKey(const ValueKey('category-group')), findsNothing);
      expect(find.byKey(const ValueKey('plan-in-month-yes')), findsNothing);
      expect(find.text('Add to the budget'), findsOneWidget);

      // A fund asks what it holds at most, not what's left at month's end.
      await type('edit-name', 'Car repairs');
      await tap('plan-type-fund');
      await tap('money-accounts');
      await tap('money-account-$tdb');
      await type('plan-amount', '100000');
      expect(find.text('Most it holds'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-carry-off')), findsNothing);
      // With no amount it's still a fund (warn, don't block): its mark
      // says so, since there's no plan to.
      await type('plan-amount', '');
      await tap('new-category-another');
      var data = await load();
      final car = data.categories.firstWhere((c) => c.name == 'Car repairs');
      expect(data.plans[car.id], isNull);
      expect(data.prefs[BudgetKeys.fund(car.id)], 'yes');
      expect(isGoal(data, car.id), isFalse);

      // A goal asks for an amount to have ready, once; a bill's starts
      // every month. Moving between them keeps what's typed.
      await type('edit-name', 'Christmas');
      await tap('plan-type-goal');
      expect(find.text('Amount to have ready'), findsOneWidget);
      expect(find.text('Ready by'), findsOneWidget);
      expect(find.text('Once'), findsOneWidget);
      await type('plan-amount', '7000000');
      await tap('plan-type-bill');
      expect(find.text('Amount due'), findsOneWidget);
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

      // Car repairs opens on Fund: its Edit asks what it holds at most
      // once there's an amount, and nothing about month's end.
      await reveal(tester, find.text('Car repairs'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Car repairs'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Car repairs'));
      await settle(tester);
      expect(find.byKey(ValueKey('category-editor-${car.id}')), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-carry-off')), findsNothing);
      await tidy(tester, db);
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
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(paidFrom(), 'AFCU Checking');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // Several tugrik accounts: the one it's paid from (#180).
      await editCategory(tester, 'Groceries');
      await reveal(tester, find.byKey(const ValueKey('money-accounts')));
      await tester.pumpAndSettle();
      expect(paidFrom(), 'TDB Checking');
      await tidy(tester, db);
    });
  });

  group('all accounts', () {
    testWidgets('every account in one register, each row naming its account', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      expect(find.text('All accounts'), findsWidgets);
      expect(find.text('Account'), findsOneWidget); // the last column
      // A transfer shows once, from the account the money leaves.
      final ledger = await tester.runAsync(db.loadLedger);
      final savings = ledger!.registerAll().posted.firstWhere(
        (r) => r.payee == 'Khan Savings',
      );
      expect(ledger.accounts[savings.accountId]!.name, 'TDB Checking');
      expect(savings.amount, isNegative);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('a new row goes in the account picked in the row', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      await openEntry(tester);
      // It starts on the account that was open.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('entry-account')),
          matching: find.text('TDB Checking'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('entry-account')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final wallet = ledger!.openAccounts.firstWhere(
        (a) => a.name == 'Cash wallet',
      );
      await tester.tap(find.byKey(ValueKey('pick-account-${wallet.id}')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'New transaction — payee'),
        'Хүнсний дэлгүүр',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Category'),
        'Groceries',
      );
      await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '12000');
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts_entry.png'),
      );
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      final after = await tester.runAsync(db.loadLedger);
      final row = after!
          .registerFor(wallet.id)
          .posted
          .where((r) => r.payee == 'Хүнсний дэлгүүр');
      expect(row, hasLength(1));
      await tidy(tester, db);
    });

    testWidgets('a category’s Spent opens its rows, with a total', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final groceries = ledger!.categories.firstWhere(
        (c) => c.name == 'Groceries',
      );
      await tester.tap(find.byKey(ValueKey('spent-${groceries.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Category: Groceries'), findsOneWidget);
      // The budget's period: this month, which the chip names.
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('2 rows · ₮276,650.50 spent'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsNothing); // Dining out
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/all_accounts_category.png'),
      );
      // Esc takes the filter off.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('filter-chip')), findsNothing);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // The usage, at the bottom of Edit (here from ⋯), opens every row,
      // all time.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await reveal(
        tester,
        find.byKey(ValueKey('category-menu-${groceries.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('category-menu-${groceries.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-edit')));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 rows · last'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-rows')));
      await tester.pumpAndSettle();
      expect(find.text('Category: Groceries'), findsOneWidget);
      expect(find.byKey(const ValueKey('period-chip')), findsNothing);

      // The totals row's Spent opens the period's rows, every category's
      // (#273).
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('total-spent-MNT')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('total-spent-MNT')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
      expect(find.byKey(const ValueKey('filter-chip')), findsNothing);
      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget);

      // The line under the sum says the same Spent as the Total row, in a
      // sentence, and opens the same rows.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      final line = find.byKey(const ValueKey('sum-spent'));
      expect(line, findsOneWidget);
      final total = tester.widget<Money>(
        find.descendant(
          of: find.byKey(const ValueKey('total-spent-MNT')),
          matching: find.byType(Money),
        ),
      );
      final words = tester
          .widget<Text>(find.descendant(of: line, matching: find.byType(Text)))
          .data!;
      // Nothing waits in Not categorized and Saved spent nothing here, so
      // it is the Total row's figure, alone (#668).
      expect(find.byKey(const ValueKey('sum-loose')), findsNothing);
      expect(
        words,
        'Spent in September: '
        '${formatShort(total.minor, currency: Currency.mnt)}',
      );
      await tester.tap(line);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('period-chip')), findsOneWidget);
      expect(find.text('Sakura Coffee'), findsOneWidget);
      await tidy(tester, db);
    });

    testWidgets(
      'a batch stays on the picked account; hovering its list keeps the row',
      (tester) async {
        final db = await pumpLedger(tester);
        await tester.tap(find.byKey(const ValueKey('all-accounts')));
        await tester.pumpAndSettle();
        await openEntry(tester);
        final ledger = await tester.runAsync(db.loadLedger);
        final wallet = ledger!.openAccounts.firstWhere(
          (a) => a.name == 'Cash wallet',
        );
        // Open the list and move a real mouse over it, before typing.
        await tester.tap(find.byKey(const ValueKey('entry-account')));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(
          tester.getCenter(find.byKey(ValueKey('pick-account-${wallet.id}'))),
        );
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(ValueKey('pick-account-${wallet.id}')));
        await tester.pumpAndSettle();
        await mouse.removePointer();

        Future<void> add(String payee) async {
          await tester.enterText(
            find.widgetWithText(TextField, 'New transaction — payee'),
            payee,
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Category'),
            'Groceries',
          );
          await tester.enterText(
            find.widgetWithText(TextField, '₮0.00'),
            '5000',
          );
          await tester.runAsync(() async {
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await Future<void>.delayed(const Duration(milliseconds: 300));
          });
          await settle(tester);
        }

        await add('Market one');
        await add('Market two');
        final after = await tester.runAsync(db.loadLedger);
        final inWallet = after!
            .registerFor(wallet.id)
            .posted
            .map((r) => r.payee)
            .toSet();
        expect(inWallet, containsAll(['Market one', 'Market two']));
        await tidy(tester, db);
      },
    );

    testWidgets('Edit… from the sidebar opens with that account\'s name', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.tap(find.byKey(const ValueKey('all-accounts')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('Khan Savings').first,
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-edit')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('edit-account-name'));
      expect(tester.widget<TextField>(field).controller!.text, 'Khan Savings');
      await tidy(tester, db);
    });

    testWidgets('a card payment not yet on the card reads uncleared', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      final ids = {for (final a in ledger!.openAccounts) a.name: a.id};
      late int txn;
      await tester.runAsync(() async {
        txn = await db.postSimple(
          accountId: ids['TDB Checking']!,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          payee: 'Card payment',
          counterAccountId: ids['Golomt Visa']!,
          amount: -10000000,
        );
        final bank = (await db.loadLedger())
            .registerFor(ids['TDB Checking']!)
            .posted
            .firstWhere((r) => r.txnId == txn);
        await db.toggleCleared(bank.entryId); // left the bank
      });
      final after = await tester.runAsync(db.loadLedger);
      final row = after!.registerAll().posted.firstWhere((r) => r.txnId == txn);
      expect(row.cleared, Cleared.uncleared);
      expect(row.clearedIn, 'Golomt Visa');
      await tidy(tester, db);
    });
  });

  group('pay', () {
    testWidgets('no payday ahead: the forecast asks for pay, and it’s saved', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      // Cash wallet has no payday to run to.
      await tester.tap(find.text('Cash wallet').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-pay')), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('Add your regular income'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pay-varies')));
      await tester.pumpAndSettle();
      expect(find.text('Expect at least'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount')),
        '2100000',
      );
      await howOften(tester, 'plan-repeat-d14');
      await tester.enterText(
        find.byKey(const ValueKey('plan-date')),
        '2026.09.11',
      );
      await tester.pumpAndSettle();
      // Clicking elsewhere closes the calendar.
      await tester.tap(find.text('Add your regular income'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-26')), findsOneWidget);
      expect(
        find.text(
          'Next payday 2026.09.25 · ₮2,100,000 or more · '
          'about ₮4,550,000 a month',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/pay_setup.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
      expect(
        find.text('Regular income saved · next payday 2026.09.25'),
        findsOneWidget,
      );
      // The forecast runs through the period that paycheck starts, to the
      // one after it (every 2 weeks: 10.09).
      expect(find.byKey(const ValueKey('add-pay')), findsNothing);
      // Pay but no bills: in words, not a flat chart (owner, 2026-09-30).
      expect(find.text('Forecast'), findsOneWidget);
      expect(find.byKey(const ValueKey('forecast-known')), findsOneWidget);
      expect(find.text('Today’s balance'), findsOneWidget);
      // Both paydays, each with what the plan expects.
      expect(find.text('Expected income'), findsNWidgets(2));
      expect(find.text('+₮2,100,000'), findsNWidgets(2));
      expect(find.text('10.09'), findsOneWidget);
      expect(
        find.text('Fill in your budget and the forecast appears here.'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_pay_period.png'),
      );
      // With an amount assigned, that would be wrong; the line above
      // already says there are no bills (#129).
      final withCategories = await tester.runAsync(db.loadLedger);
      final food = withCategories!.categories.first.id;
      final today = DateTime.now();
      final month = (
        start: DateTime(today.year, today.month),
        end: DateTime(today.year, today.month + 1, 0),
      );
      await tester.runAsync(
        () => db.setBudgetAmount(food, month.start, month.end, 50000000),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('forecast-known')), findsOneWidget);
      expect(find.textContaining('Fill in your budget'), findsNothing);
      await tester.runAsync(
        () => db.setBudgetAmount(food, month.start, month.end, 0),
      );
      await settle(tester);
      expect(find.textContaining('Fill in your budget'), findsOneWidget);

      // The pay is listed on the Budget page's Income tab, with its next
      // payday; Settings keeps only Budget by.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(find.text('Income'), findsWidgets);
      expect(
        find.text(
          '₮2,100,000 or more · every 2 weeks · into Cash wallet · next 09.25',
        ),
        findsOneWidget,
      );
      // The line adds up the way the sum at the top does: 09.11 went by
      // with nothing into Cash wallet, so only 09.25 is still to come
      // (#461).
      expect(
        find.text('₮2,500,000 received · ₮2,100,000 still to come'),
        findsOneWidget,
      );
      expect(find.textContaining('₮2,100,000 still to come'), findsNWidgets(2));
      // At the top it is a quiet note under Income's name, on one line,
      // inside the sum (#753).
      final note = find.descendant(
        of: find.byKey(const ValueKey('budget-sum')),
        matching: find.text('₮2,100,000 still to come'),
      );
      expect(note, findsOneWidget);
      expect(tester.getSize(note).height, lessThan(22));
      expect(
        tester.getTopLeft(note).dy,
        greaterThan(
          tester
              .getTopLeft(
                find.descendant(
                  of: find.byKey(const ValueKey('budget-sum')),
                  matching: find.text('Income'),
                ),
              )
              .dy,
        ),
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_income_pay.png'),
      );
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-add-pay')), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/settings_budget.png'),
      );
      // Undo takes it all back.
      await chord(tester, LogicalKeyboardKey.keyZ);
      await settle(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      expect(ledger!.paySchedules, isEmpty);
      await tidy(tester, db);
    });

    testWidgets('what the budget plans to spend is a band on the chart '
        'and its own part of the key line', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: DateTime(2026, 9, 16),
        );
        // Groceries the way most categories are set: a set amount each
        // month, left over stays here, paid from checking (#404).
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      });
      await settle(tester);
      // Its own whole part of the line under the chart, beside the bills
      // and the income: the card's arithmetic ties again (#398).
      expect(find.textContaining('Day-to-day −'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_budgeted.png'),
      );
      // The bill list carries it as lines of its own between the bills, so
      // no balance falls by more than the line above it says (#398).
      await tester.tap(find.byKey(const ValueKey('forecast-bills')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('forecast-spending-line')),
        findsWidgets,
      );
      await tidy(tester, db);
    });

    testWidgets('on a card, the band is drawn the way the card runs', (
      tester,
    ) async {
      // A card's steps are what's owed, so budgeted spending takes the
      // line up and the dated-rows-only line runs below it. The band is
      // what the two don't share, either way round (code review, #398).
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final card = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'Golomt Visa')
            .id;
        final food = data.categories.firstWhere((c) => c.name == 'Groceries');
        await db.setCategoryPlan(
          food.id,
          CategoryPlan(
            categoryId: food.id,
            kind: PlanKind.each,
            amount: 120000000,
            start: DateTime(2026, 9, 1),
          ),
        );
        await db.setCategoryMoney(
          food.id,
          currency: Currency.mnt,
          paidFrom: card,
        );
      });
      await settle(tester);
      await tester.tap(find.text('Golomt Visa').first); // the sidebar
      await settle(tester);
      // A card's own line is a sentence, not the key to a rail, so the
      // figure is carried by the label inside the band itself.
      expect(find.textContaining('to spend'), findsNothing);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_budgeted_card.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('with bills, the chart names its amounts', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        final checking = data.balanceSheetAccounts
            .firstWhere((a) => a.name == 'TDB Checking')
            .id;
        await db.savePaySchedule(
          accountId: checking,
          amount: 250000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: DateTime(2026, 9, 16),
        );
      });
      await settle(tester);
      expect(find.text('To income'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/forecast_labeled.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('twice a month: an advance, then the rest', (tester) async {
      final db = await pumpLedger(tester);
      // Pay is set up from the Budget page's Income tab.
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-category')), findsOneWidget);
      // Add category is on the tabs' row, at its right end, as wide as its
      // words (owner, 2026-11-14).
      final add = tester.getRect(find.byKey(const ValueKey('add-category')));
      final spendingTab = tester.getRect(
        find.byKey(const ValueKey('budget-tab-spending')),
      );
      expect(add.top, spendingTab.top);
      expect(add.left, greaterThan(spendingTab.right + 400));
      expect(add.width, lessThan(200));
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      // Add category belongs to Spending; Add regular income sits under the
      // incomes, below the tabs, not in the page's top row (#435, #436).
      expect(find.byKey(const ValueKey('add-category')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('income-add-pay'))).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('budget-tab-income')))
              .dy,
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('income-add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      await howOften(tester, 'plan-repeat-twice');
      await tester.enterText(find.byKey(const ValueKey('plan-day1')), '10');
      await tester.enterText(find.byKey(const ValueKey('plan-day2')), '25');
      await tester.pumpAndSettle();
      // The same both days until asked otherwise.
      expect(find.byKey(const ValueKey('pay-amount2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pay-amount-split')));
      await tester.pumpAndSettle();
      expect(find.text('On the 10th'), findsOneWidget);
      expect(find.text('On the 25th'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount')),
        '500000',
      );
      await tester.pumpAndSettle();
      expect(find.text('Type how much comes in on the 25th'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('pay-amount2')),
        '1600000',
      );
      await tester.pumpAndSettle();
      // Today is 09.16: the rest on the 25th comes next.
      expect(
        find.text(
          'Next payday 2026.09.25 · ₮1,600,000 · about ₮2,100,000 a month',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/pay_setup_split.png'),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
      expect(
        find.textContaining(
          '₮500,000 on the 10th and ₮1,600,000 on the 25th · '
          'into TDB Checking',
        ),
        findsOneWidget,
      );
      // Editing it back to one amount keeps the larger, not the advance.
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(
            ValueKey(
              'edit-pay-${(await db.loadLedger()).paySchedules.single.id}',
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('On the 10th'), findsOneWidget);
      await howOften(tester, 'plan-repeat-1');
      expect(find.text('Each payday'), findsOneWidget);
      expect(find.text('1,600,000'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pay-cancel')));
      await tester.pumpAndSettle();
      final ledger = await tester.runAsync(db.loadLedger);
      final pay = ledger!.paySchedules.single;
      expect(pay.byDay, [
        (day: 10, amount: 50000000),
        (day: 25, amount: 160000000),
      ]);
      await tidy(tester, db);
    });

    testWidgets(
      '“I don’t have regular pay” stops the asking; Settings undoes it',
      (tester) async {
        final db = await pumpLedger(tester);
        await tester.tap(find.text('Cash wallet').first);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('add-pay')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        await tapAndWait(tester, find.byKey(const ValueKey('pay-none')));
        expect(
          find.text(
            'No regular income · the app won’t ask for it · the Budget page’s Income tab changes this',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('add-pay')), findsNothing);
        await tester.ensureVisible(
          find.byKey(const ValueKey('section-budget')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('section-budget')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('income-no-pay')), findsOneWidget);
        await tapAndWait(tester, find.byKey(const ValueKey('income-ask-pay')));
        expect(find.byKey(const ValueKey('income-no-pay')), findsNothing);
        expect(find.byKey(const ValueKey('income-not-set-up')), findsOneWidget);
        // ⌘Z puts "no regular pay" back.
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(find.byKey(const ValueKey('income-no-pay')), findsOneWidget);
        // Adding pay anyway: the saying goes with it, and comes back on undo.
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('income-add-pay')));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pay-none')), findsNothing);
        await tester.enterText(find.byKey(const ValueKey('pay-name')), 'Tom');
        await tester.enterText(
          find.byKey(const ValueKey('pay-amount')),
          '2000000',
        );
        await tester.pumpAndSettle();
        await tapAndWait(tester, find.byKey(const ValueKey('pay-save')));
        expect(
          (await tester.runAsync(db.loadLedger))!.prefs[noRegularPayKey],
          isNull,
        );
        await chord(tester, LogicalKeyboardKey.keyZ);
        await settle(tester);
        expect(
          (await tester.runAsync(db.loadLedger))!.prefs[noRegularPayKey],
          '1',
        );
        await tidy(tester, db);
      },
    );

    testWidgets('the Budget screen says the income and what pay is set up', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-budget')));
      await tester.pumpAndSettle();
      // The Income tab carries a blue dot while pay isn't set up; on it,
      // the demo's salary this month, and that pay isn't set up.
      await tester.tap(find.byKey(const ValueKey('budget-tab-income')));
      await tester.pumpAndSettle();
      expect(find.text('Income: ₮2,500,000.00'), findsOneWidget);
      expect(find.text('Regular income not set up'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/budget_income.png'),
      );
      // Add your pay opens the pay setup, which doesn't ask for a category.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('income-add-pay')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-amount')), findsOneWidget);
      expect(find.byKey(const ValueKey('pay-category')), findsNothing);
      await tidy(tester, db);
    });

    testWidgets('pay that varies, confirmed under the estimate', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      final ledger = await tester.runAsync(db.loadLedger);
      final checking = ledger!.openAccounts.first.id;
      await tester.runAsync(
        () => db.savePaySchedule(
          accountId: checking,
          amount: 210000000,
          varies: true,
          rule: PayRule.monthly,
          day1: 17,
          today: DateTime(2026, 9, 16),
        ),
      );
      await settle(tester);
      final payday = find.text('Income').first;
      expect(payday, findsWidgets);
      final row = (await tester.runAsync(db.loadLedger))!
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.estimate != null);
      await tester.runAsync(
        () => db.editTransaction(
          transactionId: row.txnId,
          accountId: checking,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          amount: 200000000,
          confirm: true,
        ),
      );
      final next = await tester.runAsync(
        () => db.ensurePaydays(DateTime(2026, 9, 16)),
      );
      expect(next, hasLength(1));
      // Paid a day early for the 17th: the next is October's (the 17th is a
      // Saturday, so Friday the 16th), not the 17th again.
      final after = await tester.runAsync(db.loadLedger);
      expect(
        after!.txns.firstWhere((t) => t.id == next!.single).date,
        DateTime(2026, 10, 16),
      );
      await tidy(tester, db);
    });
  });

  group('appearance', () {
    tearDown(() => Mid.palette = Palette.of(defaultScheme, Brightness.dark));

    testWidgets('savings by day: each step has the day copy of its picture', (
      tester,
    ) async {
      Mid.palette = Palette.light;
      final db = await pumpLedger(tester);
      await tester.tap(find.text('Savings'));
      await tester.pumpAndSettle();
      expect(find.byType(SavingsPicture), findsNWidgets(4));
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/savings_day.png'),
      );
      await tidy(tester, db);
    });

    testWidgets('follows the Mac, and Settings picks light or dark', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const window = MethodChannel('betterbudget/window');
      final looks = <Map<Object?, Object?>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(window, (
        call,
      ) async {
        looks.add(call.arguments as Map<Object?, Object?>);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          window,
          null,
        ),
      );
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final db = AppDatabase(NativeDatabase.memory());
      final appearance = AppearanceController();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          AppearanceScope(
            controller: appearance,
            // A Builder, as the app's startup is: the theme is made again
            // when the appearance changes.
            child: Builder(
              builder: (_) => MaterialApp(
                debugShowCheckedModeBanner: false,
                themeAnimationDuration: Duration.zero,
                theme: appTheme(),
                home: LedgerScreen(
                  demo: true,
                  db: db,
                  clock: () => DateTime(2026, 9, 16, 10),
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // Same as this Mac, which is light.
      expect(Mid.isLight, isTrue);
      expect(
        Theme.of(tester.element(find.byType(LedgerScreen))).brightness,
        Brightness.light,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/ledger_light.png'),
      );

      // The Mac turns dark; the app follows.
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(Mid.isLight, isFalse);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(Mid.isLight, isTrue);

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.text('Same as this Mac'), findsOneWidget);
      expect(
        find.text('Showing light now · changes when the Mac does'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/settings_appearance_light.png'),
      );

      await tester.tap(find.byKey(const ValueKey('appearance-dark')));
      await tester.pumpAndSettle();
      expect(appearance.value, Appearance.dark);
      expect(Mid.isLight, isFalse);
      expect(find.textContaining('Showing'), findsNothing);
      // The title bar is told each time.
      expect(looks.last, {
        'dark': true,
        'ground': Palette.of(defaultScheme, Brightness.dark).ground.toARGB32(),
      });

      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(appearance.value, Appearance.system);
      expect(Mid.isLight, isTrue);
      await settle(tester);
      expect(find.text('Undone · Appearance: Dark'), findsOneWidget);
      expect(looks.last['dark'], false);

      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(appearance.value, Appearance.dark);
      expect(Mid.isLight, isFalse);
      await tidy(tester, db);
      // Checked before tear-downs run; the tear-down covers a failed expect.
      debugDefaultTargetPlatformOverride = null;
    });

    test('the choice is kept in a file on this computer', () async {
      final dir = await Directory.systemTemp.createTemp('appearance');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/appearance');
      expect((await AppearanceController.load(file)).value, Appearance.system);
      await (await AppearanceController.load(file)).set(Appearance.light);
      expect((await AppearanceController.load(file)).value, Appearance.light);
      await file.writeAsString('purple');
      expect((await AppearanceController.load(file)).value, Appearance.system);

      // The scheme goes on a second line; a file from before has none.
      await file.writeAsString('dark');
      final c = await AppearanceController.load(file);
      expect(c.value, Appearance.dark);
      expect(c.scheme, defaultScheme);
      await c.setScheme(schemeById('harbor-haze'));
      final again = await AppearanceController.load(file);
      expect(again.value, Appearance.dark);
      expect(again.scheme.id, 'harbor-haze');
      // Changing light or dark keeps the scheme.
      await again.set(Appearance.light);
      final third = await AppearanceController.load(file);
      expect(third.value, Appearance.light);
      expect(third.scheme.id, 'harbor-haze');
      expect(File('${file.path}.part').existsSync(), isFalse);
      await file.writeAsString('light\nno-such-scheme\n');
      expect((await AppearanceController.load(file)).scheme, defaultScheme);
    });

    testWidgets('Settings picks a color scheme; the logo keeps its colors; '
        '⌘Z goes back', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final appearance = AppearanceController(initial: Appearance.dark);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          AppearanceScope(
            controller: appearance,
            child: Builder(
              builder: (_) => MaterialApp(
                debugShowCheckedModeBanner: false,
                themeAnimationDuration: Duration.zero,
                theme: appTheme(),
                home: LedgerScreen(
                  demo: true,
                  db: db,
                  clock: () => DateTime(2026, 9, 16, 10),
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      // The app's own colors until someone picks, with the dark-mode logo.
      expect(Mid.palette, same(Palette.of(defaultScheme, Brightness.dark)));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('logo')),
          matching: find.byType(Wordmark),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      expect(find.text('Colors'), findsOneWidget);
      // Folded: only the scheme showing, so the cards below stay in view.
      expect(find.text('Monochromatic'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('colors-all')));
      await tester.pumpAndSettle();
      expect(find.text('Hide the colors'), findsOneWidget);
      expect(find.text('Monochromatic'), findsOneWidget);
      expect(find.text('Seasonal'), findsOneWidget);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/settings_colors.png'),
      );

      final stormy = schemeById('stormy-morning');
      await tester.tap(find.byKey(const ValueKey('scheme-stormy-morning')));
      await tester.pumpAndSettle();
      expect(appearance.scheme, stormy);
      expect(Mid.palette, same(Palette.of(stormy, Brightness.dark)));

      // Light and dark still apply to the scheme.
      await tester.tap(find.byKey(const ValueKey('appearance-light')));
      await tester.pumpAndSettle();
      expect(Mid.palette, same(Palette.of(stormy, Brightness.light)));
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/ledger_stormy_light.png'),
      );
      await tester.tap(find.byKey(const ValueKey('settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('appearance-dark')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/ledger_stormy_dark.png'),
      );

      Future<void> key({bool shift = false}) => tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      // Back through dark → light → the scheme, to the app's own colors.
      await key();
      await tester.pumpAndSettle();
      await key();
      await tester.pumpAndSettle();
      expect(appearance.scheme, stormy);
      expect(appearance.value, Appearance.dark);
      await key();
      await tester.pumpAndSettle();
      expect(appearance.scheme, defaultScheme);
      expect(Mid.palette, same(Palette.of(defaultScheme, Brightness.dark)));
      await settle(tester);
      expect(find.text('Undone · Colors: Stormy morning'), findsOneWidget);
      await key(shift: true);
      await tester.pumpAndSettle();
      expect(appearance.scheme, stormy);
      await tidy(tester, db);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets("the app's own colors are the logo's: a navy sidebar, green "
        'buttons, and blue for the row you choose', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      final appearance = AppearanceController(
        initial: Appearance.light,
        scheme: betterBudgetScheme,
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          AppearanceScope(
            controller: appearance,
            child: Builder(
              builder: (_) => MaterialApp(
                debugShowCheckedModeBanner: false,
                themeAnimationDuration: Duration.zero,
                theme: appTheme(),
                home: LedgerScreen(
                  demo: true,
                  db: db,
                  clock: () => DateTime(2026, 9, 16, 10),
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(Mid.palette, same(Palette.light));
      // The Add button is the logo's green (owner, 2026-10-08), which is not
      // the color of what you click, nor of money in.
      Color? add() => tester
          .widget<Material>(
            find
                .ancestor(
                  of: find.text('Manually add a transaction'),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color;
      expect(add(), Palette.light.fill);
      expect(Palette.light.fill, isNot(Palette.light.blue));
      expect(Palette.light.fill, isNot(Palette.light.green));
      // A row you choose is tinted blue: a spending row never turns the green
      // of pay.
      await tester.tapAt(const Offset(700, 716));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/ledger_own_light.png'),
      );

      await tester.runAsync(() => appearance.set(Appearance.dark));
      await tester.pumpAndSettle();
      expect(Mid.palette, same(Palette.dark));
      expect(add(), Palette.dark.fill);
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/ledger_own_dark.png'),
      );
      await tidy(tester, db);
    });
  });

  testWidgets('a failure is the plain popup, its reason behind Show details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-failure'),
    ))!;
    // Starts as a spreadsheet does and breaks off: reading it fails.
    final file = '${dir.path}/ST_BROKEN.xlsx';
    await tester.runAsync(
      () => File(file).writeAsBytes([0x50, 0x4B, 0x03, 0x04, 1, 2, 3, 4, 5]),
    );
    dialogs.openPath = file;
    final db = await pumpLedger(tester);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('import')));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);

    expect(
      find.text(
        'Couldn’t read ST_BROKEN.xlsx. The file may be damaged; download it from your bank again.',
      ),
      findsOneWidget,
    );
    // Not the gold of a saved change.
    final box = tester.widget<Container>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('toast-message')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((box.decoration as BoxDecoration).color, Mid.raised);
    // The technical reason is put away until asked for.
    expect(find.byKey(const ValueKey('toast-why-text')), findsNothing);
    await tester.tap(find.text('Show details'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('toast-why-text')), findsOneWidget);
    expect(find.text('Hide details'), findsOneWidget);
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/failure_popup.png'),
    );
    // Copy puts the line and the reason on the clipboard, for the form.
    final copied = _catchClipboard(tester);
    await tester.tap(find.byKey(const ValueKey('copy-details')));
    await tester.pump();
    expect(
      copied.single,
      startsWith(
        'Couldn’t read ST_BROKEN.xlsx. The file may be damaged; download it '
        'from your bank again.\n\n',
      ),
    );
    expect(
      copied.single.length,
      greaterThan('Couldn’t read ST_BROKEN.xlsx.'.length + 60),
    );
    expect(find.text('Copied'), findsOneWidget);
    // Open, it stays to be read, however long that takes.
    await tester.pump(const Duration(seconds: 30));
    expect(find.byKey(const ValueKey('toast-why-text')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('toast-message')), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a failure with Details goes in Settings’ Recent problems, '
      'with Copy all', (tester) async {
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-problems'),
    ))!;
    final file = '${dir.path}/ST_BROKEN.xlsx';
    await tester.runAsync(
      () => File(file).writeAsBytes([0x50, 0x4B, 0x03, 0x04, 1, 2, 3, 4, 5]),
    );
    dialogs.openPath = file;
    final problems = ProblemLog(
      File('${dir.path}/problems'),
      now: () => DateTime(2026, 9, 16, 9, 40),
      version: () async => '0.56.0',
    );
    final db = await pumpLedger(tester, problems: problems);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('import')));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settle(tester);
    expect(find.byKey(const ValueKey('toast-why')), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(problems.recent.single.reason, 'UnreadableFileException');

    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('recent-problems'));
    await reveal(tester, card);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: card,
        matching: find.text(
          'Couldn’t read ST_BROKEN.xlsx. The file may be damaged; download it '
          'from your bank again.',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Today 09:40 · 0.56.0')),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/settings_recent_problems.png'),
    );
    final copied = _catchClipboard(tester);
    await tester.tap(find.byKey(const ValueKey('copy-all-problems')));
    await tester.pump();
    expect(copied, [
      '2026-09-16 09:40 · 0.56.0\n'
          'Couldn’t read ST_BROKEN.xlsx. The file may be damaged; download it '
          'from your bank again.\n'
          'UnreadableFileException',
    ]);
    expect(find.text('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tidy(tester, db);
  });

  testWidgets('an undo that fails keeps no payee in Recent problems', (
    tester,
  ) async {
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-problems'),
    ))!;
    final problems = ProblemLog(
      File('${dir.path}/problems'),
      now: () => DateTime(2026, 9, 16, 9, 40),
      version: () async => '0.56.0',
    );
    final db = await pumpLedger(tester, problems: problems);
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
    // The ledger goes away underneath: undoing it fails.
    await tester.runAsync(db.close);
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    // The popup names it; the record doesn't.
    expect(find.textContaining('Sakura Coffee marked'), findsWidgets);
    expect(problems.recent.single.message, 'Couldn’t undo a change');
    final file = await tester.runAsync(
      () => File('${dir.path}/problems').readAsString(),
    );
    expect(file, isNot(contains('Sakura')));
    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  });

  testWidgets('Settings has no Recent problems while there are none', (
    tester,
  ) async {
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-problems'),
    ))!;
    final problems = ProblemLog(
      File('${dir.path}/problems'),
      now: () => DateTime(2026, 9, 16, 9, 40),
      version: () async => '0.56.0',
    );
    final db = await pumpLedger(tester, problems: problems);
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-problems')), findsNothing);
    // One arrives while Settings is open: the card comes with it.
    await tester.runAsync(
      () => problems.record('Couldn’t save the row', 'Reason'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-problems')), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('import: pick a bank file, check its columns, import, undo; '
      'the next file skips the columns', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import'),
    ))!;
    // Made-up rows in TDB's plain layout: no header row, a totals footer.
    final file = '${dir.path}/ST_TEST.XLS';
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (0, 0): 'Данс: 0000000000 MNT',
          (1, 0): DateTime(2026, 9, 14, 9, 5),
          (1, 2): 0.0,
          (1, 3): 12500.0,
          (1, 5): '5000000001 Номин ХХК',
          (1, 6): 987500.0,
          (1, 7): 'POS 10000001: НОМИН',
          (2, 0): DateTime(2026, 9, 15, 13, 30),
          (2, 2): 250000.0,
          (2, 3): 0.0,
          (2, 6): 1237500.0,
          (2, 7): 'Буцаалт',
          (3, 0): DateTime(2026, 9, 15, 18, 0),
          (3, 2): 0.0,
          (3, 3): 7000.0,
          (3, 6): 1230500.0,
          (3, 7): 'QPay Туршилтын кофе',
          (4, 0): 'Нийт:',
        }),
      ),
    );
    final db = await pumpLedger(tester);

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    Future<int> imported() async => (await tester.runAsync(
      () async => (await db.loadLedger()).txns
          .where((t) => t.payee == 'QPay Туршилтын кофе')
          .length,
    ))!;

    // A bill the file's 09.15 row of ₮12,500 looks to have paid.
    await tester.runAsync(() async {
      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      final groceries = ledger.categories
          .firstWhere((c) => c.name == 'Groceries')
          .id;
      await db.postTransaction(
        date: DateTime(2026, 9, 15),
        payee: 'Internet',
        scheduled: true,
        lines: [
          (accountId: checking, amount: -1250000, cleared: Cleared.uncleared),
          (accountId: groceries, amount: 1250000, cleared: Cleared.uncleared),
        ],
      );
    });

    // Cancelled: nothing opens.
    await run(find.byKey(const ValueKey('import')));
    expect(find.byType(Dialog), findsNothing);

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(find.text('Import into TDB Checking'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-role-3')), findsOneWidget);
    expect(find.textContaining('3 rows to import'), findsOneWidget);
    expect(
      find.textContaining('The bank’s running balance adds up on every row'),
      findsNothing,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/import_columns.png'),
    );

    await run(find.byKey(const ValueKey('import-do')));
    expect(find.byType(Dialog), findsNothing);
    expect(find.textContaining('Imported 3 rows'), findsOneWidget);
    // A bill typed by hand isn't paid by itself: its row asks.
    expect(find.text('Paid on 09.14? Номин ХХК, −₮12,500.00'), findsOneWidget);
    expect(await imported(), 1);
    await tester.scrollUntilVisible(
      find.text('Номин ХХК'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Номин ХХК'), findsOneWidget);

    // ⌘Z takes the whole import back.
    await tester.runAsync(() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Undone · Imported 3 rows'), findsOneWidget);
    expect(await imported(), 0);

    // The same layout again: straight to the rows, with the saved columns.
    await run(find.byKey(const ValueKey('import')));
    expect(
      find.text('Read with the columns you set for this account last time.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('import-role-3')), findsNothing);
    expect(find.textContaining('3 rows to import'), findsOneWidget);
    await run(find.byKey(const ValueKey('import-cancel')));
    expect(find.byType(Dialog), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('import: an OFX download, one line long and named .txt, opens '
      'on its rows; the same file again brings nothing new', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-ofx'),
    ))!;
    // Made-up rows, written the way a bank does: no line breaks at all.
    final file = '${dir.path}/History.ofx.txt';
    await tester.runAsync(
      () => File(file).writeAsString(
        'OFXHEADER:100 DATA:OFXSGML VERSION:102 <OFX><BANKMSGSRSV1>'
        '<STMTTRNRS><STMTRS><BANKTRANLIST>'
        '<STMTTRN><TRNTYPE>DEBIT</TRNTYPE>'
        '<DTPOSTED>20260914120000.000[0:GMT]</DTPOSTED>'
        '<TRNAMT>-12500.00</TRNAMT><FITID>70001</FITID>'
        '<NAME>Test Corner Shop</NAME><MEMO>FOOD</MEMO></STMTTRN>'
        '<STMTTRN><TRNTYPE>CREDIT</TRNTYPE>'
        '<DTPOSTED>20260915120000.000[0:GMT]</DTPOSTED>'
        '<TRNAMT>250000.00</TRNAMT><FITID>70002</FITID>'
        '<NAME>Test Refund</NAME></STMTTRN>'
        '</BANKTRANLIST><LEDGERBAL><BALAMT>123.00</BALAMT>'
        '<DTASOF>20260915120000.000[0:GMT]</DTASOF></LEDGERBAL>'
        '</STMTRS></STMTTRNRS></BANKMSGSRSV1></OFX>',
      ),
    );
    // The same two rows as the bank's table would have them.
    final table = '${dir.path}/History.csv';
    await tester.runAsync(
      () => File(table).writeAsString(
        'Date,Description,Amount\n'
        '2026-09-14,Test Corner Shop on Main Street,-12500.00\n'
        '2026-09-15,Test Refund,250000.00\n',
      ),
    );
    final db = await pumpLedger(tester);

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(find.text('Import into TDB Checking'), findsOneWidget);
    expect(find.textContaining('2 rows to import'), findsOneWidget);
    // The file's one balance, with its day, against the cleared balance.
    expect(find.textContaining('the bank’s was ₮123.00 on '), findsOneWidget);
    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('Imported 2 rows'), findsOneWidget);
    expect(find.text('Test Corner Shop'), findsOneWidget);
    final txns = (await tester.runAsync(
      () async => (await db.loadLedger()).txns
          .where((t) => (t.payee ?? '').startsWith('Test '))
          .toList(),
    ))!;
    expect(txns.map((t) => t.date).toSet(), {
      DateTime(2026, 9, 14),
      DateTime(2026, 9, 15),
    });

    // The bank's ids say both rows are already in.
    await run(find.byKey(const ValueKey('import')));
    expect(find.text('0 rows to import · 2 skipped'), findsOneWidget);
    await run(find.byKey(const ValueKey('import-cancel')));
    expect(find.byType(Dialog), findsNothing);

    // The table has no ids, but the days and amounts say the same.
    dialogs.openPath = table;
    await run(find.byKey(const ValueKey('import')));
    expect(find.text('0 rows to import · 2 skipped'), findsOneWidget);
    await run(find.byKey(const ValueKey('import-cancel')));
    expect(find.byType(Dialog), findsNothing);
    await tidy(tester, db);
  });

  testWidgets('a new account answered by its bank file: the balance before '
      'the first row, the rows, one ⌘Z; a file with no balance asks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-start'),
    ))!;
    // Made-up rows. A table with a balance on each row, newest first.
    final table = '${dir.path}/History.csv';
    final plain = '${dir.path}/Plain.csv';
    final ofx = '${dir.path}/History.qfx';
    // One that reaches back before this month (the test's today is 09.16).
    final long = '${dir.path}/Long.csv';
    await tester.runAsync(() async {
      await File(long).writeAsString(
        'Post Date,Description,Debit,Credit,Balance\n'
        '9/10/2026,Test Kiosk,40.00,,2160.00\n'
        '9/5/2026,Test Rent,500.00,,2200.00\n'
        '8/25/2026,Test Pay,,1000.00,2700.00\n'
        '8/20/2026,Test Bus,300.00,,1700.00\n',
      );
      await File(table).writeAsString(
        'Post Date,Description,Debit,Credit,Balance\n'
        '9/24/2026,Test Kiosk,40.00,,1460.00\n'
        '9/23/2026,Test Rent,500.00,,1500.00\n'
        '9/22/2026,Test Pay,,1000.00,2000.00\n',
      );
      await File(plain).writeAsString(
        'Date,Description,Amount\n'
        '2026-09-22,Test Pay,1000.00\n'
        '2026-09-23,Test Rent,-500.00\n',
      );
      await File(ofx).writeAsString(
        'OFXHEADER:100\n<OFX><STMTRS><BANKTRANLIST>'
        '<STMTTRN><DTPOSTED>20260922<TRNAMT>1000.00<FITID>1'
        '<NAME>Test Pay</STMTTRN>'
        '<STMTTRN><DTPOSTED>20260923<TRNAMT>-500.00<FITID>2'
        '<NAME>Test Rent</STMTTRN></BANKTRANLIST>'
        '<LEDGERBAL><BALAMT>1500.00<DTASOF>20260923</LEDGERBAL>'
        '</STMTRS></OFX>',
      );
    });
    final db = await pumpLedger(tester);

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    Future<void> undo() async {
      await tester.runAsync(() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
    }

    Future<int> held(String name) async => (await tester.runAsync(() async {
      final data = await db.loadLedger();
      final id = data.accounts.values.firstWhere((a) => a.name == name).id;
      return data.txns
          .expand((t) => t.entries)
          .where((e) => e.accountId == id)
          .fold<int>(0, (s, e) => s + e.amount);
    }))!;

    await tester.tap(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-account-name')),
      'Union',
    );
    await tapAndWait(tester, find.byKey(const ValueKey('new-account-create')));
    expect(find.text('Or import a file from your bank'), findsOneWidget);

    // The table says what the account held before its first row.
    dialogs.openPath = table;
    await run(find.byKey(const ValueKey('start-import')));
    expect(find.text('Import into Union'), findsOneWidget);
    expect(
      find.textContaining('This file starts at ₮1,000.00 on '),
      findsOneWidget,
    );
    expect(find.textContaining('and ends at ₮1,460.00 on '), findsOneWidget);
    expect(find.byKey(const ValueKey('import-today')), findsNothing);
    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('Imported 3 rows'), findsOneWidget);
    expect(await held('Union'), 146000);
    expect(find.byKey(const ValueKey('account-start')), findsNothing);
    expect(find.text('Opening balance'), findsWidgets);

    // One ⌘Z takes the rows and the balance, and the question is back.
    await undo();
    expect(await held('Union'), 0);
    expect(find.byKey(const ValueKey('account-start')), findsOneWidget);

    // A file that reaches back before this month starts from the month:
    // the earlier rows stay out and the balance is the one for that day.
    dialogs.openPath = long;
    await run(find.byKey(const ValueKey('start-import')));
    expect(find.textContaining('2 rows to import'), findsOneWidget);
    expect(
      find.text('2 earlier rows in this file are left out'),
      findsOneWidget,
    );
    expect(
      find.textContaining(' at ₮2,700.00. The file ends at ₮2,160.00 on '),
      findsOneWidget,
    );
    expect(find.text('Test Bus'), findsNothing);
    // The whole file, with one click.
    await run(find.byKey(const ValueKey('import-whole-file')));
    expect(find.textContaining('4 rows to import'), findsOneWidget);
    expect(
      find.textContaining('This file starts at ₮2,000.00 on '),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('import-earlier')), findsNothing);
    // And back to a day typed in.
    await tester.enterText(
      find.byKey(const ValueKey('import-from')),
      '2026.09.01',
    );
    await run(find.byKey(const ValueKey('import-from')));
    expect(find.textContaining('2 rows to import'), findsOneWidget);
    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('Imported 2 rows'), findsOneWidget);
    expect(await held('Union'), 216000);
    await undo();
    expect(await held('Union'), 0);

    // An OFX file's one balance, worked back through its rows.
    dialogs.openPath = ofx;
    await run(find.byKey(const ValueKey('start-import')));
    expect(
      find.textContaining('This file starts at ₮1,000.00 on '),
      findsOneWidget,
    );
    expect(find.textContaining('and ends at ₮1,500.00 on '), findsOneWidget);
    await run(find.byKey(const ValueKey('import-cancel')));

    // A file with no balance asks for today's, and works back from it.
    dialogs.openPath = plain;
    await run(find.byKey(const ValueKey('start-import')));
    expect(
      find.text(
        'This file doesn’t give a balance. What’s in this account today?',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('import-today')), '2100');
    await tester.pumpAndSettle();
    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('Imported 2 rows'), findsOneWidget);
    expect(await held('Union'), 210000);
    await tidy(tester, db);
  });

  testWidgets('a dollar account: made in dollars, shown in dollars, and a '
      'transfer to it from tugrik takes both amounts', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-account-name')),
      'Chase',
    );
    // Currency is a dropdown of every currency, with a search.
    expect(find.text('₮ Mongolian Tugrik'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('currency')));
    await tester.pumpAndSettle();
    // Tugrik and dollars first, then by name.
    final names = tester
        .widgetList<MenuItemButton>(find.byType(MenuItemButton))
        .map((b) => (b.child! as Text).data!)
        .toList();
    expect(names.take(3), ['Mongolian Tugrik', 'US Dollar', 'Afghan Afghani']);
    final rest = names.sublist(2).map((n) => n.toLowerCase()).toList();
    expect(rest, [...rest]..sort());
    await tester.enterText(
      find.byKey(const ValueKey('currency-search')),
      'dollar',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('currency-CAD')), findsOneWidget);
    expect(find.byKey(const ValueKey('currency-JPY')), findsNothing);
    // Every row ends with its code, whether it has a symbol or not.
    // The Canadian dollar's symbol is the dollar sign, as Canadians
    // write it.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('currency-CAD')),
        matching: find.text(r'$'),
      ),
      findsOneWidget,
    );
    for (final code in ['USD', 'CAD', 'BSD']) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('currency-$code')),
          matching: find.text(code),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('Bahamian Dollar'), findsOneWidget);
    // Every currency has a symbol, drawn: the baht's sign isn't in the
    // app's two text fonts.
    await tester.enterText(find.byKey(const ValueKey('currency-search')), 'a');
    await tester.pumpAndSettle();
    for (final b in tester.widgetList<MenuItemButton>(
      find.byType(MenuItemButton),
    )) {
      expect(((b.leadingIcon! as SizedBox).child! as Text).data, isNotEmpty);
    }
    await tester.enterText(find.byKey(const ValueKey('currency-search')), 'ia');
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/account_currency_signs.png'),
    );
    await tester.enterText(
      find.byKey(const ValueKey('currency-search')),
      'dollar',
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/account_currency_list.png'),
    );
    await tester.tap(find.byKey(const ValueKey('currency-USD')));
    await tester.pumpAndSettle();
    expect(find.text(r'$ US Dollar'), findsOneWidget);
    await tapAndWait(tester, find.byKey(const ValueKey('new-account-create')));
    expect(
      find.text(
        'From the bank app, a statement or what you count, not the '
        '“available” balance · empty starts at \$0',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const ValueKey('start-balance')), '250');
    await tapAndWait(tester, find.byKey(const ValueKey('start-account')));
    expect(find.text(r'$250.00'), findsWidgets); // sidebar, net worth, the page
    // Net worth: each currency on its own line.
    expect(find.byKey(const ValueKey('net-worth-MNT')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('net-worth-USD'))).data,
      r'$250.00',
    );

    // From TDB Checking, a transfer to Chase asks what arrived there.
    await tester.tap(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
    await openEntry(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      '→ Chase',
    );
    await tester.enterText(find.widgetWithText(TextField, '₮0.00'), '3450000');
    await tester.pump();
    expect(find.text('Arrives in Chase:'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('exchange-amount')),
        matching: find.byType(TextField),
      ),
      '1000',
    );
    await tester.pump();
    expect(find.text(r'₮3,450.00 per $1'), findsOneWidget);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/entry_exchange.png'),
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await settle(tester);
    final data = (await tester.runAsync(db.loadLedger))!;
    final chase = data.balanceSheetAccounts.firstWhere(
      (a) => a.name == 'Chase',
    );
    expect(data.balanceOf(chase.id), 125000);
    expect(
      find.text(r'$1,250.00'),
      findsWidgets,
    ); // sidebar, net worth, the page
    expect(
      find.textContaining(r'Chase: $1,000.00 · ₮3,450.00 per $1'),
      findsOneWidget,
    );
    // The row stays open for the next one, with no second amount left over.
    await tester.enterText(
      find.widgetWithText(TextField, 'Category'),
      '→ Chase',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('exchange-amount')),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      '',
    );
    await tidy(tester, db);
  });

  testWidgets('the popup in light mode: gold with dark text, the payee on '
      'its own line, the offer a button', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final db = AppDatabase(NativeDatabase.memory());
    final appearance = AppearanceController();
    await tester.runAsync(() async {
      await tester.pumpWidget(
        AppearanceScope(
          controller: appearance,
          child: Builder(
            builder: (_) => MaterialApp(
              debugShowCheckedModeBanner: false,
              themeAnimationDuration: Duration.zero,
              theme: appTheme(),
              home: LedgerScreen(
                demo: true,
                db: db,
                clock: () => DateTime(2026, 9, 16, 10),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      // A bank's long payee, with another row of it still waiting.
      final data = await db.loadLedger();
      final checking = data.balanceSheetAccounts.first.id;
      final waiting = await db.createCategory('Not categorized');
      for (final day in [14, 15]) {
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, day),
          today: DateTime(2026, 9, 16),
          payee: 'IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4',
          counterAccountId: waiting,
          amount: -20000,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(Mid.isLight, isTrue);
    await tester.tap(
      find.text('IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    final fees = find.descendant(
      of: find.byType(MenuItemButton),
      matching: find.text('Bank fees'),
    );
    await reveal(tester, fees);
    await tester.pumpAndSettle();
    await tapAndWait(tester, fees);
    expect(find.text('Filed under Bank fees'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('toast-detail'))).data,
      '09.15 · −₮200 · IB-INTERBANK TRANSFER CHARGE 1.2.3, 1.2.4',
    );
    expect(
      find.text('Remember this for next time, and file 1 more row now'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/popup_offer_light.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('the popup stays while the pointer is on it', (tester) async {
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Unitel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categorize'));
    await tester.pumpAndSettle();
    await tapAndWait(
      tester,
      find.descendant(
        of: find.byType(MenuItemButton),
        matching: find.text('Groceries'),
      ),
    );
    final popup = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast');
    expect(popup, findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(popup));
    await tester.pump();
    // Well past when it would have gone.
    await tester.pump(const Duration(seconds: 30));
    expect(popup, findsOneWidget);
    // Off it: a few seconds more, then gone.
    await mouse.moveTo(const Offset(600, 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(popup, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(popup, findsNothing);
    await tidy(tester, db);
  });

  group('the popup and the pointer', () {
    final popup = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Toast');

    Future<void> file(WidgetTester tester) async {
      await tester.tap(find.text('Unitel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
    }

    Future<TestGesture> pointer(WidgetTester tester, Offset at) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: at);
      addTearDown(mouse.removePointer);
      return mouse;
    }

    testWidgets('crossing an offer on the way elsewhere keeps its time', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await file(tester);
      expect(find.byKey(const ValueKey('toast-more')), findsOneWidget);
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(tester.getCenter(popup));
      await tester.pump();
      await mouse.moveTo(const Offset(600, 200));
      await tester.pump();
      // Five of its twelve seconds: it used to be gone by now.
      await tester.pump(const Duration(seconds: 5));
      expect(popup, findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('one that takes the place of a popup the pointer is on '
        'stays under it', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(tester.getCenter(popup));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(find.text('Undone · Filed under Groceries'), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      expect(popup, findsOneWidget);
      // Off it, it leaves as any popup does.
      await mouse.moveTo(const Offset(600, 200));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    testWidgets('after its offer is clicked, the popup that answers stays '
        'under the pointer', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final at = tester.getCenter(find.byKey(const ValueKey('toast-more')));
      final mouse = await pointer(tester, Offset.zero);
      await mouse.moveTo(at);
      await tester.pump();
      await mouse.down(at);
      await mouse.up();
      await tester.pump();
      await settle(tester);
      await settle(tester);
      expect(
        find.textContaining('Groceries remembered for next time'),
        findsOneWidget,
      );
      expect(tester.getRect(popup).contains(at), isTrue);
      await tester.pump(const Duration(seconds: 30));
      expect(popup, findsOneWidget);
      // Taken back, the popup doesn't go on saying rows were filed.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(
        find.text('Undone · Groceries remembered for next time'),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('the mouse wheel over it scrolls the list under it', (
      tester,
    ) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final list = tester.state<ScrollableState>(find.byType(Scrollable).last);
      expect(list.position.maxScrollExtent, greaterThan(0));
      expect(list.position.pixels, 0);
      final at = tester.getCenter(popup);
      await pointer(tester, at);
      await tester.pump();
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: at,
          kind: PointerDeviceKind.mouse,
          scrollDelta: const Offset(0, 120),
        ),
      );
      await tester.pumpAndSettle();
      expect(list.position.pixels, greaterThan(0));
      await tidy(tester, db);
    });

    testWidgets('remembering another category for a payee says what it was '
        'before', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      await settle(tester);
      expect(
        find.textContaining('Groceries remembered for next time'),
        findsOneWidget,
      );
      // Still chosen: its Categorize again.
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Dining out'),
        ),
      );
      await tapAndWait(tester, find.byKey(const ValueKey('toast-more')));
      await settle(tester);
      expect(
        find.text(
          'Dining out remembered for next time · it was Groceries before',
        ),
        findsOneWidget,
      );
      await tidy(tester, db);
    });

    testWidgets('one that appears under a pointer left in the corner leaves '
        'in its own time', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      final where = tester.getCenter(popup);
      await tester.tap(
        find.descendant(of: popup, matching: find.byIcon(Icons.close_rounded)),
      );
      await tester.pump();
      expect(popup, findsNothing);
      await pointer(tester, where);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(popup, findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      expect(popup, findsNothing);
      await tidy(tester, db);
    });

    // On a Mac a click outside a text field takes the cursor out of it.
    testWidgets(
      'a click on the popup is not a click away from a new row',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final db = await pumpLedger(tester);
        await file(tester);
        await openEntry(tester);
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: popup,
            matching: find.byIcon(Icons.close_rounded),
          ),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(popup, findsNothing);
        expect(
          find.widgetWithText(TextField, 'New transaction — payee'),
          findsOneWidget,
        );
        await tidy(tester, db);
      },
    );

    testWidgets('opening a row to edit puts the popup away', (tester) async {
      final db = await pumpLedger(tester);
      await file(tester);
      expect(popup, findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      // ⌘Z still takes back what it said, once the Edit is closed.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      expect(find.text('Undone · Filed under Groceries'), findsOneWidget);
      await tidy(tester, db);
    });

    // A Mac draws buttons smaller than the tests' own platform does, and
    // Undo sat higher than the sentence beside it (owner's screenshot,
    // 2026-10-07).
    testWidgets(
      'on a Mac, Undo is level with the sentence and the offer keeps its '
      'height',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final db = await pumpLedger(tester);
        await file(tester);
        final said = tester.getCenter(
          find.byKey(const ValueKey('toast-message')),
        );
        final undo = tester.getCenter(
          find.descendant(of: popup, matching: find.text('Undo')),
        );
        final close = tester.getCenter(
          find.descendant(
            of: popup,
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        expect(undo.dy, moreOrLessEquals(said.dy, epsilon: 1));
        expect(close.dy, moreOrLessEquals(said.dy, epsilon: 1));
        expect(
          tester.getSize(find.byKey(const ValueKey('toast-more'))).height,
          greaterThanOrEqualTo(34),
        );
        await tidy(tester, db);
      },
    );

    testWidgets('a row with no payee has no place for one', (tester) async {
      final db = await pumpLedger(tester);
      await tester.runAsync(() async {
        final data = await db.loadLedger();
        await db.postSimple(
          accountId: data.balanceSheetAccounts.first.id,
          date: DateTime(2026, 9, 16),
          today: DateTime(2026, 9, 16),
          payee: '',
          counterAccountId: await db.createCategory('Odds'),
          amount: -12345,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('−₮123.45', findRichText: true).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Categorize'));
      await tester.pumpAndSettle();
      await tapAndWait(
        tester,
        find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Groceries'),
        ),
      );
      // Which row it was still says, without an empty place for the payee.
      expect(find.text('Filed under Groceries'), findsOneWidget);
      expect(find.text('09.16 · −₮123.45'), findsOneWidget);
      await tidy(tester, db);
    });
  });

  testWidgets('import into a credit card: the preview shows each row as the '
      'register will', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-card'),
    ))!;
    // Made-up rows: an OFX download has a purchase below zero.
    final file = '${dir.path}/Card.ofx';
    await tester.runAsync(
      () => File(file).writeAsString(
        'OFXHEADER:100 DATA:OFXSGML VERSION:102 <OFX><CREDITCARDMSGSRSV1>'
        '<CCSTMTTRNRS><CCSTMTRS><BANKTRANLIST>'
        '<STMTTRN><TRNTYPE>DEBIT</TRNTYPE>'
        '<DTPOSTED>20260914120000.000[0:GMT]</DTPOSTED>'
        '<TRNAMT>-12500.00</TRNAMT><FITID>80001</FITID>'
        '<NAME>Test Corner Shop</NAME></STMTTRN>'
        '<STMTTRN><TRNTYPE>CREDIT</TRNTYPE>'
        '<DTPOSTED>20260915120000.000[0:GMT]</DTPOSTED>'
        '<TRNAMT>250000.00</TRNAMT><FITID>80002</FITID>'
        '<NAME>Test Card Payment</NAME></STMTTRN>'
        '</BANKTRANLIST></CCSTMTRS></CCSTMTTRNRS></CREDITCARDMSGSRSV1></OFX>',
      ),
    );
    final db = await pumpLedger(tester);
    await tester.tap(find.text('Golomt Visa'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    Money rowOf(String payee) => tester.widget<Money>(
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

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(find.text('Import into Golomt Visa'), findsOneWidget);

    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('Imported 2 rows'), findsOneWidget);
    // A purchase is money out here as anywhere: plain, with a minus.
    expect(rowOf('Test Corner Shop').minor, -1250000);
    expect(rowOf('Test Corner Shop').color, Mid.ink);
    expect(rowOf('Test Card Payment').minor, 25000000);
    expect(rowOf('Test Card Payment').color, Mid.green);
    await tidy(tester, db);
  });

  testWidgets('search finds an amount typed with the minus its row shows', (
    tester,
  ) async {
    final db = await pumpLedger(tester);
    final search = find.widgetWithText(TextField, 'Search payee, memo, amount');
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

  testWidgets('import: rows before the opening balance move it, by default', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-open'),
    ))!;
    final file = '${dir.path}/ST_TEST.XLS';
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (1, 0): DateTime(2026, 9, 10, 9, 5),
          (1, 2): 0.0,
          (1, 3): 20000.0,
          (1, 6): 980000.0,
          (1, 7): 'Кофе',
          (2, 0): DateTime(2026, 9, 12, 13, 30),
          (2, 2): 50000.0,
          (2, 3): 0.0,
          (2, 6): 1030000.0,
          (2, 7): 'Буцаалт',
          (3, 0): DateTime(2026, 9, 13, 18, 0),
          (3, 2): 0.0,
          (3, 3): 7000.0,
          (3, 6): 1023000.0,
          (3, 7): 'Такси',
        }),
      ),
    );
    final db = await pumpLedger(tester);
    final id = (await tester.runAsync(() async {
      final id = await db.createAccount(
        name: 'State Bank',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: id,
        date: DateTime(2026, 9, 16),
        balance: 102300000,
      );
      return id;
    }))!;
    await settle(tester);
    await tester.tap(find.text('State Bank'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(
      find.textContaining(
        '3 rows are dated on or before this account’s opening balance',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Move the opening balance to 2026.09.09 at ₮1,000,000.00'),
      findsOneWidget,
    );
    // The bank's balance before its first row agrees: nothing counted twice.
    expect(
      find.textContaining(
        'the cleared balance matches the bank: ₮1,023,000.00',
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/import_before_opening.png'),
    );
    await run(find.byKey(const ValueKey('import-do')));
    expect(find.textContaining('opening balance now'), findsOneWidget);
    final data = (await tester.runAsync(db.loadLedger))!;
    expect(data.balanceOf(id), 102300000);
    await tidy(tester, db);
  });

  testWidgets('import: rows a reconciled opening balance holds are skipped, '
      'with nothing to read about them', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-held'),
    ))!;
    final file = '${dir.path}/ST_TEST.XLS';
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (1, 0): DateTime(2026, 9, 10, 9, 5),
          (1, 2): 0.0,
          (1, 3): 20000.0,
          (1, 6): 980000.0,
          (1, 7): 'Кофе',
          (2, 0): DateTime(2026, 9, 12, 13, 30),
          (2, 2): 50000.0,
          (2, 3): 0.0,
          (2, 6): 1030000.0,
          (2, 7): 'Буцаалт',
          (3, 0): DateTime(2026, 9, 20, 18, 0),
          (3, 2): 0.0,
          (3, 3): 7000.0,
          (3, 6): 1023000.0,
          (3, 7): 'Такси',
        }),
      ),
    );
    final db = await pumpLedger(tester);
    final id = (await tester.runAsync(() async {
      final id = await db.createAccount(
        name: 'State Bank',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: id,
        date: DateTime(2026, 9, 16),
        balance: 103000000,
      );
      await db.reconcile(
        accountId: id,
        statementDate: DateTime(2026, 9, 16),
        today: DateTime(2026, 9, 30),
        balance: 103000000,
      );
      return id;
    }))!;
    await settle(tester);
    await tester.tap(find.text('State Bank'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('import-summary'))).data,
      '1 row to import · 2 skipped',
    );
    expect(find.textContaining('opening balance'), findsNothing);
    expect(find.text('Leave the new rows out'), findsNothing);
    expect(
      find.textContaining(
        'the cleared balance matches the bank: ₮1,023,000.00',
      ),
      findsOneWidget,
    );
    await run(find.byKey(const ValueKey('import-do')));
    final data = (await tester.runAsync(db.loadLedger))!;
    expect(data.balanceOf(id), 102300000);

    // Apart from the bank, what's skipped is said, since it may be why.
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (1, 0): DateTime(2026, 9, 14, 9, 5),
          (1, 2): 0.0,
          (1, 3): 5000.0,
          (1, 6): 1018000.0,
          (1, 7): 'Дэлгүүр',
          (2, 0): DateTime(2026, 9, 21, 9, 5),
          (2, 2): 0.0,
          (2, 3): 1000.0,
          (2, 6): 1017000.0,
          (2, 7): 'Автобус',
        }),
      ),
    );
    await run(find.byKey(const ValueKey('import')));
    expect(
      find.textContaining(
        'The 1 row the opening balance already counts comes to −₮5,000.00.',
      ),
      findsOneWidget,
    );
    await run(find.byKey(const ValueKey('import-cancel')));
    await tidy(tester, db);
  });

  testWidgets('import: a file that ends before the opening balance\'s day '
      'starts the account where the file does, and the page says what\'s '
      'still to come in (#700)', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-early'),
    ))!;
    final file = '${dir.path}/ST_TEST.XLS';
    // From nothing to 1,200,000.00 by the 12th; the balance typed is for
    // the 30th, and 200,000.00 went out since.
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (0, 0): 'Date',
          (0, 2): 'Credit',
          (0, 3): 'Debit',
          (0, 6): 'Balance',
          (0, 7): 'Description',
          (1, 0): DateTime(2026, 9, 10, 9, 5),
          (1, 2): 1500000.0,
          (1, 3): 0.0,
          (1, 6): 1500000.0,
          (1, 7): 'Цалин',
          (2, 0): DateTime(2026, 9, 12, 13, 30),
          (2, 2): 0.0,
          (2, 3): 300000.0,
          (2, 6): 1200000.0,
          (2, 7): 'Түрээс',
        }),
      ),
    );
    final db = await pumpLedger(tester);
    final id = (await tester.runAsync(() async {
      final id = await db.createAccount(
        name: 'State Bank',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: id,
        date: DateTime(2026, 9, 30),
        balance: 100000000,
      );
      return id;
    }))!;
    await settle(tester);
    await tester.tap(find.text('State Bank'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(find.byKey(const ValueKey('import-ends-early')), findsOneWidget);
    expect(
      find.textContaining(
        'The file ends at ₮1,200,000.00, so rows worth −₮200,000.00 from '
        'between those days aren’t in it.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Start the account at ₮0.00 on'), findsOne);
    expect(
      find.textContaining('the account would start at −₮200,000.00'),
      findsOne,
    );
    // Not the note that blames rows before the file.
    expect(find.textContaining('Rows from before this file'), findsNothing);
    expect(find.byKey(const ValueKey('import-move-opening')), findsNothing);
    await run(find.byKey(const ValueKey('import-do')));
    var data = (await tester.runAsync(db.loadLedger))!;
    expect(data.balanceOf(id), 120000000);
    expect(
      find.textContaining(
        'and the rows here come to ₮1,200,000.00 by then. Rows after',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('stated-apart-import')), findsOne);

    await run(find.byKey(const ValueKey('stated-apart-hide')));
    expect(find.byKey(const ValueKey('stated-apart')), findsNothing);
    data = (await tester.runAsync(db.loadLedger))!;
    expect(data.prefs[statedBalanceKey(id)], isNull);
    await tidy(tester, db);
  });

  testWidgets('import: a typed row at another amount is offered as the same '
      'purchase; taken, it gets the bank\'s amount', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-same'),
    ))!;
    final file = '${dir.path}/ST_TEST.XLS';
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (1, 0): DateTime(2026, 9, 13, 18, 0),
          (1, 2): 0.0,
          (1, 3): 7000.0,
          (1, 6): 993000.0,
          (1, 7): 'Такси',
        }),
      ),
    );
    final db = await pumpLedger(tester);
    final (id, typed) = (await tester.runAsync(() async {
      final id = await db.createAccount(
        name: 'State Bank',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: id,
        date: DateTime(2026, 9, 1),
        balance: 100000000,
      );
      final data = await db.loadLedger();
      final typed = await db.postSimple(
        accountId: id,
        date: DateTime(2026, 9, 12),
        today: DateTime(2026, 9, 16),
        payee: 'Такси',
        counterAccountId: data.categories
            .firstWhere((c) => c.name == 'Transport')
            .id,
        amount: -750000,
      );
      return (id, typed);
    }))!;
    await settle(tester);
    await tester.tap(find.text('State Bank'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(
      find.text(
        'You typed Такси ₮7,500.00 on 09.12. The bank has ₮7,000.00 on 09.13.',
      ),
      findsOneWidget,
    );
    await expectLater(
      find.byType(Dialog),
      matchesGoldenFile('goldens/import_same_purchase.png'),
    );
    await run(find.byKey(const ValueKey('import-same-0')));
    expect(find.byKey(const ValueKey('import-same-0')), findsNothing);
    await run(find.byKey(const ValueKey('import-do')));
    final row = (await tester.runAsync(() => db.snapshot(typed)))!.entries
        .singleWhere((e) => e.accountId == id);
    expect(row.amountMinor, -700000);
    expect(row.cleared, Cleared.cleared);
    await tidy(tester, db);
  });

  testWidgets('import: a row on the opening balance\'s own day is counted by '
      'it too (a balance typed in setup today, then the bank\'s last days)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = _FakeDialogs();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = dialogs;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bb-import-same-day'),
    ))!;
    final file = '${dir.path}/ST_TEST.XLS';
    await tester.runAsync(
      () => File(file).writeAsBytes(
        buildXls({
          (1, 0): DateTime(2026, 9, 10, 9, 5),
          (1, 2): 0.0,
          (1, 3): 20000.0,
          (1, 6): 980000.0,
          (1, 7): 'Кофе',
          (2, 0): DateTime(2026, 9, 13, 13, 30),
          (2, 2): 50000.0,
          (2, 3): 0.0,
          (2, 6): 1030000.0,
          (2, 7): 'Буцаалт',
          (3, 0): DateTime(2026, 9, 13, 18, 0),
          (3, 2): 0.0,
          (3, 3): 7000.0,
          (3, 6): 1023000.0,
          (3, 7): 'Такси',
        }),
      ),
    );
    final db = await pumpLedger(tester);
    // What the bank showed on the 13th, after that day's rows.
    final id = (await tester.runAsync(() async {
      final id = await db.createAccount(
        name: 'State Bank',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: id,
        date: DateTime(2026, 9, 13),
        balance: 102300000,
      );
      return id;
    }))!;
    await settle(tester);
    await tester.tap(find.text('State Bank'));
    await tester.pumpAndSettle();

    Future<void> run(Finder f) async {
      await tester.runAsync(() async {
        await tester.tap(f);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
    }

    dialogs.openPath = file;
    await run(find.byKey(const ValueKey('import')));
    expect(
      find.textContaining(
        '3 rows are dated on or before this account’s opening balance',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Move the opening balance to 2026.09.09 at ₮1,000,000.00'),
      findsOneWidget,
    );
    await run(find.byKey(const ValueKey('import-do')));
    final data = (await tester.runAsync(db.loadLedger))!;
    expect(data.balanceOf(id), 102300000);
    await tidy(tester, db);
  });

  testWidgets("a row a bank's file has shows the small bank before its "
      'cleared mark, saying so when pointed at (#557)', (tester) async {
    // A test before this one leaves the palette light.
    Mid.palette = Palette.of(defaultScheme, Brightness.dark);
    final db = await pumpLedger(tester);
    final data = await tester.runAsync(db.loadLedger);
    final account = data!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    final category = data.accounts.values
        .firstWhere((a) => a.type == AccountType.expense)
        .id;
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: account,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 16),
        payee: 'Zzz typed',
        counterAccountId: category,
        amount: -43210,
      );
      final rows = [
        ImportRow(
          sourceRow: 0,
          date: DateTime(2026, 9, 15),
          amount: -43210,
          payee: 'ZZZ POS',
        ),
      ];
      final plan = await db.planImport(
        account,
        rows,
        importKeys(account, rows),
      );
      await db.applyImport(
        accountId: account,
        plan: plan.rows,
        uncategorizedNames: ['Not categorized'],
      );
    });
    await settle(tester);
    final tip = find.byWidgetPredicate(
      (w) =>
          w is Tooltip &&
          w.message == "The bank's file has this row, dated 09.15.",
    );
    expect(tip, findsOneWidget);
    expect(
      find.descendant(of: tip, matching: find.byType(BankGlyph)),
      findsOneWidget,
    );
    await expectLater(
      find.byType(LedgerScreen),
      matchesGoldenFile('goldens/ledger_bank_mark.png'),
    );
    await tidy(tester, db);
  });

  testWidgets('Source: on until Settings turns it off; each row says '
      'where it came from, and a computer or phone renamed shows on every '
      'row', (tester) async {
    final db = await pumpLedger(tester);
    final data = await tester.runAsync(db.loadLedger);
    final account = data!.accounts.values
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
    final category = data.accounts.values
        .firstWhere((a) => a.type == AccountType.expense)
        .id;
    await tester.runAsync(() async {
      Future<void> post(String payee, int amount, {String? how, String? on}) =>
          db.postSimple(
            accountId: account,
            date: DateTime(2026, 9, 15),
            today: DateTime(2026, 9, 16),
            payee: payee,
            counterAccountId: category,
            amount: amount,
            how: how ?? MadeHow.typed,
            on: on,
          );
      // Made here, on another computer, and on a phone.
      await post('Zzz shop', -4000);
      await post('Zzz desk', -3000, on: 'bbbb2222');
      await post('Zzz cab', -2000, how: MadeHow.phone, on: '7b8abfb7');
      await db.setPreference('${computerNamePrefix}bbbb2222', 'Mac mini');
    });
    await settle(tester);
    expect(find.text('Source'), findsOneWidget);
    expect(find.text('Entered locally'), findsWidgets);

    // Off in Settings, and back on.
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('show-source')));
    await settle(tester);
    await tester.tap(find.text('Ledger'));
    await tester.pumpAndSettle();
    expect(find.text('Source'), findsNothing);
    expect(find.text('Entered locally'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('show-source')));
    await settle(tester);
    Future<void> name(String key, String to) async {
      await tester.enterText(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        ),
        to,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
    }

    await name('phone-7b8abfb7', 'Pixel');
    await tester.tap(find.text('Ledger'));
    await tester.pumpAndSettle();
    expect(find.text('Source'), findsOneWidget);
    // The demo's own rows were made here too.
    expect(find.text('Entered locally'), findsWidgets);
    expect(find.text('Entered on Mac mini'), findsOneWidget);
    expect(find.text('From Pixel'), findsOneWidget);

    // Another account of this Mac is this computer too.
    await tester.runAsync(() async {
      await db.postSimple(
        accountId: account,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 16),
        payee: 'Zzz other account',
        counterAccountId: category,
        amount: -1000,
        on: 'cccc3333',
      );
    });
    await settle(tester);
    expect(find.text('Entered on another computer'), findsOneWidget);
    await tester.runAsync(() async {
      await db.setPreference('${computerMachinePrefix}cccc3333', 'one-mac');
      await db.setPreference(
        '$computerMachinePrefix${db.thisComputer}',
        'one-mac',
      );
    });
    await settle(tester);
    expect(find.text('Entered on another computer'), findsNothing);

    // Renamed: the row keeps the id, so it reads the new name.
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await name('computer-bbbb2222', 'Mac Studio');
    await tester.tap(find.text('Ledger'));
    await tester.pumpAndSettle();
    expect(find.text('Entered on Mac mini'), findsNothing);
    expect(find.text('Entered on Mac Studio'), findsOneWidget);
    await tidy(tester, db);
  });

  testWidgets('Send feedback… opens the form, or says where it is', (
    tester,
  ) async {
    final browser = _FakeBrowser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    final db = await pumpLedger(tester);

    Future<void> report() async {
      final asked = browser.asked;
      await tester.tap(find.byKey(const ValueKey('report-problem')));
      // Until the browser is asked: the version is read first.
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && browser.asked == asked; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    await report();
    final link = Uri.parse(browser.opened.single);
    expect(link.host, 'lls.mn');
    expect(link.path, '/en/contact/');
    expect(link.queryParameters['from'], 'betterbudget');
    expect(link.queryParameters['platform'], Platform.operatingSystem);
    // Only these: nothing from the ledger goes in the link.
    expect(link.queryParameters.keys.toSet(), {
      'from',
      'version',
      'platform',
      'os',
    });
    expect(
      find.text('The browser didn’t open. The form is at lls.mn/en/contact.'),
      findsNothing,
    );

    browser.opens = false;
    await report();
    expect(
      find.text('The browser didn’t open. The form is at lls.mn/en/contact.'),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

  // #428: on a Mac the page's top row stands in for the title bar.
  testWidgets('the top row answers a double-click and a drag as the title '
      'bar does, except where something there is clickable', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      WindowTitleArea.channel,
      (call) async {
        calls.add(call.method);
        return call.method == 'doubleClickInterval' ? 0.5 : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        WindowTitleArea.channel,
        null,
      ),
    );
    final db = await pumpLedger(tester, titleArea: true);
    var clock = Duration.zero, id = 900;
    Future<void> doubleClick(Offset at) async {
      for (var i = 0; i < 2; i++) {
        final mouse = TestPointer(++id, PointerDeviceKind.mouse);
        clock += const Duration(milliseconds: 120);
        await tester.sendEventToBinding(mouse.down(at, timeStamp: clock));
        await tester.sendEventToBinding(mouse.up(timeStamp: clock));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    final name = find.byKey(const ValueKey('account-name'));
    final menu = find.byKey(const ValueKey('account-menu'));
    final logo = find.byKey(const ValueKey('logo'));
    expect(tester.getRect(name).top, lessThan(WindowTitleArea.height));
    expect(tester.getRect(logo).top, lessThan(WindowTitleArea.height));
    calls.clear();

    // Beside the account's name, where nothing is.
    await doubleClick(Offset(tester.getRect(menu).right + 300, 30));
    expect(calls, ['titleDoubleClick']);
    // Over the logo.
    calls.clear();
    await doubleClick(tester.getRect(logo).topCenter + const Offset(0, 12));
    expect(calls, ['titleDoubleClick']);

    // The name and its menu keep their clicks.
    calls.clear();
    await doubleClick(tester.getCenter(menu));
    expect(calls, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await doubleClick(tester.getCenter(name));
    expect(calls, isEmpty);
    expect(find.byKey(const ValueKey('account-name-field')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // A drag beside the name moves the window.
    calls.clear();
    final drag = await tester.startGesture(
      Offset(tester.getRect(menu).right + 300, 30),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(60, 40));
    await drag.up();
    expect(calls, ['startDrag']);
    await tidy(tester, db);
  });

  // Last in the file: the mock version can't be unset, and every test above
  // relies on the line being hidden when there's no bundle to read.
  testWidgets('Settings shows the version and build number', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'BetterBudget',
      packageName: 'com.lovelandsolutions.betterbudget',
      version: '0.1.0',
      buildNumber: '134',
      buildSignature: '',
    );
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => DateTime(2026, 9, 30, 10),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('app-version')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Version 0.1.0 (134)'), findsOneWidget);
    expect(
      find.text(
        'The Budget page was laid out with help from Cynthia G. Loveland.',
      ),
      findsOneWidget,
    );
    await tidy(tester, db);
  });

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

    /// Unitel remembered under Groceries, by the popup's offer, and the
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
          matching: find.text('Groceries'),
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
      expect(find.text('Groceries remembered for next time'), findsNothing);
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
      expect(find.text('Groceries'), findsOneWidget);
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
    });

    testWidgets('Delete stops it; rows already filed stay; undo and redo', (
      tester,
    ) async {
      final db = await withRule(tester);
      await tapAndWait(tester, find.byKey(const ValueKey('payee-delete')));
      expect(
        find.text('Deleted · Groceries no longer remembered for next time'),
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
      expect(unitel.first.categoryLabel, 'Groceries');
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
        find.text('1 row so far is written this way · 1 already in Groceries'),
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
          'stays there · 1 already in Groceries',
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
          '1 more in Not categorized stays there · 1 already in Groceries',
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
      // The Unitel row in Groceries is said, and never moved.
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
        'Groceries',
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
              .firstWhere((c) => c.name == 'Groceries')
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
      expect(shown.single.categoryLabel, 'Groceries');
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
    });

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
      expect(data.accounts[rules.single.categoryId]!.name, 'Groceries');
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
      // on to Cancel. Enter on a button presses it: Cancel throws the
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
          matching: find.text('Groceries'),
        ),
      );
      expect(
        find.textContaining('Groceries remembered for next time'),
        findsOneWidget,
      );
      expect(find.text('Filed under Groceries'), findsNothing);
      final rules = (await tester.runAsync(db.allPayeeRules))!;
      expect(rules.single.words, 'unitel');
      final groceries = (await tester.runAsync(db.loadLedger))!.accounts.values
          .singleWhere((a) => a.name == 'Groceries')
          .id;
      expect(rules.single.categoryId, groceries);
      final unitel = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(unitel.every((r) => r.categoryId == groceries), isTrue);

      // One ⌘Z: the payee forgotten and the row back where it was.
      await closePopup(tester);
      await chord(tester, LogicalKeyboardKey.keyZ);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), isEmpty);
      final back = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(back.any((r) => r.categoryId == groceries), isFalse);
      // And redo puts both back.
      await chord(tester, LogicalKeyboardKey.keyZ, shift: true);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(db.allPayeeRules), hasLength(1));
      final again = await rowsOf(tester, db, (r) => r.txnPayee == 'Unitel');
      expect(again.every((r) => r.categoryId == groceries), isTrue);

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
  });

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
    });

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
    });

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
    });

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

/// Stands in for the browser: keeps each link it was asked to open.
class _FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  /// Whether the system opens it; false is a browser that wouldn't.
  bool opens = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  /// How many times it was asked, whether or not it opened.
  int get asked => opened.length;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return opens;
  }
}

/// The clipboard, caught: what Copy put there. Only the clipboard's calls
/// are answered, and only until the test ends.
List<String> _catchClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

/// Picks one of How often's choices on the income form.
Future<void> howOften(WidgetTester tester, String item) async {
  await tester.tap(find.byKey(const ValueKey('plan-repeat')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(item)));
  await tester.pumpAndSettle();
}

/// Backups that only count the copy kept before the one-time split (#468):
/// an in-memory ledger has no file to copy.
class _KeptBackups extends Backups {
  _KeptBackups(super.db);
  int kept = 0;

  @override
  Future<File> keepBeforeSplit(DateTime now) async {
    kept++;
    return File('kept');
  }
}

/// Scrolls [f] into view as `tester.ensureVisible` does, to the top of
/// the lists it's in; inside a Budget section, a little further, so it
/// sits under the section's name staying at the top (#489) rather than
/// behind it.
Future<void> reveal(WidgetTester tester, Finder f) async {
  final element = tester.element(f);
  await Scrollable.ensureVisible(element);
  final section = element.findAncestorRenderObjectOfType<RenderHeadedSection>();
  if (section == null) return;
  final position = Scrollable.of(element).position;
  final name = section.firstChild!.size.height;
  position.jumpTo(math.max(position.minScrollExtent, position.pixels - name));
}

/// What a person does before clicking [f]: scrolls only if it can't be
/// clicked where it is, then waits for the scroll.
Future<void> shown(WidgetTester tester, Finder f) async {
  final box = tester.renderObject(f.first) as RenderBox;
  if (box.attached && box.hasSize) {
    final at = box.localToGlobal(box.size.center(Offset.zero));
    final hit = HitTestResult();
    tester.binding.hitTestInView(hit, at, tester.view.viewId);
    if (hit.path.any((e) => identical(e.target, box))) return;
  }
  await reveal(tester, f);
  await tester.pumpAndSettle();
}

/// A row lit in gold just now (#546); every row has a [SavedGlow], unlit.
final _litGlow = find.byWidgetPredicate(
  (w) => w is SavedGlow && w.glow != null,
);

/// Which of the screen's text fields is the entry row's Amount: the one
/// whose box groups an amount.
int _amountAt(WidgetTester tester) => tester
    .widgetList<TextField>(find.byType(TextField))
    .toList()
    .indexWhere(
      (f) => f.inputFormatters?.any((x) => x is GroupedAmount) ?? false,
    );
