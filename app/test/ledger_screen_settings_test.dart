import 'dart:io';

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/phone.dart'
    show computerMachinePrefix, computerNamePrefix;
import 'package:betterbudget/domain/sync.dart' show MadeHow;
import 'package:betterbudget/ui/appearance.dart';
import 'package:betterbudget/ui/brand.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:betterbudget/ui/window_title_area.dart';
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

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
    }, tags: 'picture');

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
    }, tags: 'picture');

    testWidgets('back up, then restore that copy after a check, and undo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dialogs = FakeDialogs();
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
        Directory('${dir.path}/Backups').listSync().where(
          (f) => f.path.split(RegExp(r'[/\\]')).last.startsWith('incoming-'),
        ),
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
    }, tags: 'picture');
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
        (f) => f.path
            .split(RegExp(r'[/\\]'))
            .last
            .startsWith('before-new-ledger-'),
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
  }, tags: 'picture');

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

  group('appearance', () {
    tearDown(() => Mid.palette = Palette.of(defaultScheme, Brightness.dark));

    testWidgets('savings by day: each step has the day copy of its picture', (
      tester,
    ) async {
      Mid.palette = Palette.light;
      final db = await pumpLedger(tester);
      await openSection(tester, 'savings');
      expect(find.byType(SavingsPicture), findsNWidgets(4));
      await expectLater(
        find.byType(LedgerScreen),
        matchesGoldenFile('goldens/savings_day.png'),
      );
      await tidy(tester, db);
    }, tags: 'picture');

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
    }, tags: 'picture');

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
    }, tags: 'picture');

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
    }, tags: 'picture');
  });

  testWidgets('a failure is the plain popup, its reason behind Show details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = FakeDialogs();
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
    final copied = catchClipboard(tester);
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
  }, tags: 'picture');

  testWidgets('a failure with Details goes in Settings’ Recent problems, '
      'with Copy all', (tester) async {
    final dialogs = FakeDialogs();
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
    final copied = catchClipboard(tester);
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
  }, tags: 'picture');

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
    final browser = FakeBrowser();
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
}
