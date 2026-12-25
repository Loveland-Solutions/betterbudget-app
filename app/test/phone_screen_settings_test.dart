// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.
import 'dart:async';
import 'dart:io';
import 'dart:math' show Random;

import 'package:betterbudget/data/backup.dart' show RestoreProblem;
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/keys.dart';
import 'package:betterbudget/data/phone_ledger.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/since_backup.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/ledger.dart' show LedgerData;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/appearance.dart';
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  testWidgets('Send feedback… sits beside Accounts and opens the form', (
    tester,
  ) async {
    final browser = FakeBrowser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    await pumpPhone(tester);
    await toBudget(tester);
    // In sight without scrolling, on the row Accounts is on.
    final button = find.byKey(const ValueKey('report-problem'));
    expect(button.hitTestable(), findsOneWidget);
    expect(
      tester.getCenter(button).dy,
      closeTo(tester.getCenter(find.text('Accounts')).dy, 2),
    );
    expect(find.byTooltip('Send feedback…'), findsOneWidget);
    await tester.tap(button);
    // Until the browser is asked: the version is read first.
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && browser.opened.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    final link = Uri.parse(browser.opened.single);
    expect('${link.host}${link.path}', 'lls.mn/en/contact/');
    expect(link.queryParameters['from'], 'betterbudget');
  });

  testWidgets('Recent problems is in Settings while there are any, and Copy '
      'all copies them', (tester) async {
    final dir = phoneDir();
    final problems = ProblemLog(
      File('${dir.path}/problems'),
      now: () => phoneNow,
      version: () async => '0.56.0',
    );
    await pumpPhone(tester, problems: problems);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('to-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-problems')), findsNothing);

    await tester.runAsync(
      () => problems.record(
        'Couldn’t save this phone’s entries on the phone. While the app is '
        'open, it tries again every half minute.',
        PlatformException(code: 'full', message: 'No space left'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('recent-problems')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-problems')));
    await tester.pumpAndSettle();
    expect(find.text('Recent problems'), findsOneWidget);
    expect(
      find.text('PlatformException(full, No space left, null, null)'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(PhoneApp),
      matchesGoldenFile('goldens/phone_recent_problems.png'),
    );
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
    await tester.tap(find.byKey(const ValueKey('copy-all-problems')));
    await tester.pump();
    expect(copied.single, startsWith('${copyAllStamp(phoneNow)} · 0.56.0\n'));
    expect(find.text('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    // Send feedback… is beside Copy all, for the form to paste them into.
    expect(
      find.byKey(const ValueKey('problems-send-feedback')),
      findsOneWidget,
    );
  }, tags: 'picture');

  group('another phone or computer (#534 piece 4)', () {
    Future<(PhoneStore, FakeShare)> pumpShare(WidgetTester tester) async {
      final data = (await tester.runAsync(() async {
        final db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        final data = await db.loadLedger();
        await db.close();
        return data;
      }))!;
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(
          data,
          today: phoneNow,
          madeAt: phoneNow,
          onItsOwn: true,
        ),
      );
      final fake = FakeShare();
      store.shareActs = fake.acts();
      await toBudget(tester);
      await tester.tap(find.byKey(const ValueKey('to-accounts')));
      await tester.pumpAndSettle();
      return (store, fake);
    }

    Future<void> open(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('to-share')));
      await tester.tap(find.byKey(const ValueKey('to-share')));
      await tester.pumpAndSettle();
    }

    testWidgets('the row says only this phone has it; the page\'s two steps '
        'move it to a folder with Undo, then wait for the other', (
      tester,
    ) async {
      final (_, fake) = await pumpShare(tester);
      expect(find.text('Use it on another phone or computer'), findsOneWidget);
      expect(find.text('Only this phone has your ledger'), findsOneWidget);
      await open(tester);
      expect(find.text('On this phone'), findsOneWidget);
      expect(find.text('On the other phone or computer'), findsOneWidget);
      expect(
        find.text(
          'Install BetterBudget, tap Open ledger, type your recovery key, '
          'and choose the same folder. On a computer, the folder shows once '
          'Google Drive or iCloud Drive is installed there.',
        ),
        findsOneWidget,
      );
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_share.png'),
      );

      // Nothing picked: nothing moved.
      await tester.tap(find.byKey(const ValueKey('move-to-folder')));
      await tester.pumpAndSettle();
      expect(fake.moves, isEmpty);

      fake.picked = 'content://drive/tree/ours';
      await tester.tap(find.byKey(const ValueKey('move-to-folder')));
      await tester.pumpAndSettle();
      expect(fake.moves, [('content://drive/tree/ours', false)]);
      expect(
        find.text('Your ledger was moved to BetterBudget'),
        findsOneWidget,
      );
      expect(find.text('Stored in BetterBudget'), findsOneWidget);
      expect(
        find.text(
          'Nothing has opened it yet. When one does, it is named here.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('move-to-folder')), findsNothing);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_share_moved.png'),
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(fake.backs, 1);
      expect(find.byKey(const ValueKey('move-to-folder')), findsOneWidget);
    }, tags: 'picture');

    testWidgets('a folder that holds a ledger is asked about: Cancel moves '
        'nothing, Replace it moves over it', (tester) async {
      final (_, fake) = await pumpShare(tester);
      await open(tester);
      fake
        ..picked = 'content://drive/tree/old'
        ..hasLedger = true;
      await tester.tap(find.byKey(const ValueKey('move-to-folder')));
      await tester.pumpAndSettle();
      expect(find.text('This folder already holds a ledger'), findsOneWidget);
      await drawing(tester, 'phone_share_has_ledger');
      await tester.tap(find.byKey(const ValueKey('has-ledger-cancel')));
      await tester.pumpAndSettle();
      expect(fake.where, isNull);
      expect(find.byKey(const ValueKey('move-to-folder')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('move-to-folder')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('has-ledger-replace')));
      await tester.pumpAndSettle();
      expect(fake.moves.last, ('content://drive/tree/old', true));
      expect(find.text('Stored in BetterBudget'), findsOneWidget);
    });

    testWidgets('once another has opened it, it is named on the page and '
        'the row; Move it back says the file stays, with Undo', (tester) async {
      final (store, fake) = await pumpShare(tester);
      fake
        ..where = 'content://drive/tree/ours'
        ..members = ['Tom’s MacBook'];
      store.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text('Also on Tom’s MacBook'), findsOneWidget);
      await open(tester);
      expect(find.text('Opened on Tom’s MacBook'), findsOneWidget);

      // Another uses it: what it loses is said first, Cancel keeps it.
      await tester.tap(find.byKey(const ValueKey('move-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-back-ask')), findsOneWidget);
      await drawing(tester, 'phone_share_move_back');
      expect(
        find.textContaining('Tom’s MacBook will stop getting this phone’s'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('move-back-cancel')));
      await tester.pumpAndSettle();
      expect(fake.backs, 0);
      await tester.tap(find.byKey(const ValueKey('move-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-back-go')));
      await tester.pumpAndSettle();
      expect(fake.backs, 1);
      expect(
        find.text(
          'Your ledger is back on this phone · the file in BetterBudget '
          'stays there',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(fake.moves.last, ('content://drive/tree/ours', false));
      expect(find.text('Stored in BetterBudget'), findsOneWidget);
    });

    testWidgets('an Undo that can\'t move it again says so', (tester) async {
      final (_, fake) = await pumpShare(tester);
      fake.where = 'content://drive/tree/ours';
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('move-back')));
      await tester.pumpAndSettle();
      fake.hasLedger = true;
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t move it to that folder'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-to-folder')), findsOneWidget);
    });
  });

  group('backups on a phone on its own (#534 piece 3)', () {
    /// The demo ledger as a phone on its own shows it, and stand-in acts
    /// for its backups.
    Future<(PhoneStore, FakeBackups)> pumpAlone(
      WidgetTester tester, {
      bool acts = true,
    }) async {
      final data = (await tester.runAsync(() async {
        final db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        final data = await db.loadLedger();
        await db.close();
        return data;
      }))!;
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(
          data,
          today: phoneNow,
          madeAt: phoneNow,
          onItsOwn: true,
        ),
      );
      final fake = FakeBackups(phoneNow);
      if (acts) store.backupActs = fake.acts(store);
      await toBudget(tester);
      await tester.tap(find.byKey(const ValueKey('to-accounts')));
      await tester.pumpAndSettle();
      return (store, fake);
    }

    testWidgets('under Net worth, "No backup yet" with Back up to… beside '
        'it, gone once a backup is saved; cancelled says nothing, failed '
        'says so', (tester) async {
      final (_, fake) = await pumpAlone(tester);
      expect(find.text('No backup yet'), findsOneWidget);
      final button = find.byKey(const ValueKey('net-worth-back-up'));
      expect(button, findsOneWidget);

      fake.saveAnswer = null;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('No backup yet'), findsOneWidget);

      fake.saveError = StateError('no room');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t back up · try again'), findsOneWidget);

      // Saved, but on the phone itself: said, and not counted.
      fake
        ..saveError = null
        ..saveAnswer = SavedTo.thisPhone;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Saved on this phone · it won’t help if the phone is lost. '
          'Back up to Google Drive instead.',
        ),
        findsOneWidget,
      );
      expect(find.text('No backup yet'), findsOneWidget);

      // A second tap while Save to is open opens nothing more.
      fake
        ..saveAnswer = SavedTo.elsewhere
        ..holdSave = Completer<void>();
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      fake.holdSave!.complete();
      await tester.pumpAndSettle();
      expect(fake.saves, 4);
      expect(find.text('Backed up'), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-line')), findsNothing);
    });

    testWidgets('a copy kept on this phone is listed under Restore from…, '
        'and restoring one asks first', (tester) async {
      final (_, fake) = await pumpAlone(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('to-backups')));
      await tester.tap(find.byKey(const ValueKey('to-backups')));
      await tester.pumpAndSettle();
      expect(find.text('Copies on this phone'), findsOneWidget);
      expect(
        find.text('Yesterday 14:05 · saved before a restore'),
        findsOneWidget,
      );
      final today = find.byKey(
        const ValueKey('kept-betterbudget-20261007-081000.betterbudget'),
      );
      await tester.ensureVisible(today);
      await tester.tap(today);
      await tester.pumpAndSettle();
      expect(find.text('Restore this backup?'), findsOneWidget);
      await drawing(tester, 'phone_restore_ask');
      expect(fake.inspected, 1);
      await tester.tap(find.byKey(const ValueKey('restore-cancel')));
      await tester.pumpAndSettle();
      expect(fake.discarded, 1);
    });

    testWidgets('a month after the last backup, Net worth says how long', (
      tester,
    ) async {
      final (store, fake) = await pumpAlone(tester);
      fake.copied = phoneNow.subtract(const Duration(days: 41));
      await store.refreshBackups();
      await tester.pumpAndSettle();
      expect(find.text('Last backup 41 days ago'), findsOneWidget);
    });

    testWidgets('the Backups page says the computer\'s lines in the '
        'phone\'s words; Restore from… asks first, Cancel changes nothing, '
        'Restore puts the backup in with Undo', (tester) async {
      final (_, fake) = await pumpAlone(tester);
      final dialogs = FakePicker();
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);

      await tester.ensureVisible(find.byKey(const ValueKey('to-backups')));
      await tester.tap(find.byKey(const ValueKey('to-backups')));
      await tester.pumpAndSettle();
      expect(find.text('Today 08:10 · on this phone'), findsOneWidget);
      expect(
        find.text('The newest 14, plus the first of each month for a year'),
        findsOneWidget,
      );
      expect(
        find.text('Not yet · Back up to… saves a copy off this phone'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_backups.png'),
      );

      // Nothing picked: nothing asked.
      await tester.tap(find.byKey(const ValueKey('restore-from')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('restore-ask')), findsNothing);
      expect(fake.inspected, 0);

      dialogs.openPath = '/picked/BetterBudget 01.10.2026.betterbudget';
      await tester.tap(find.byKey(const ValueKey('restore-from')));
      await tester.pumpAndSettle();
      expect(find.text('Restore this backup?'), findsOneWidget);
      expect(find.text('12 transactions · 3 accounts'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('restore-cancel')));
      await tester.pumpAndSettle();
      expect(fake.discarded, 1);
      expect(fake.restored, 0);
      // A backup of this ledger says what it takes back, as the computer's
      // does (#451 part 3), in place of what is here now.
      fake.since = const SinceBackup(
        added: [(where: AddedWhere.here, name: null, count: 3)],
        assigned: 2,
      );
      await tester.tap(find.byKey(const ValueKey('restore-from')));
      await tester.pumpAndSettle();
      expect(find.text('Since this backup was made'), findsOneWidget);
      expect(
        find.text('3 transactions added on this phone go away.'),
        findsOneWidget,
      );
      expect(
        find.text('Assigned in 2 categories goes back to how it was.'),
        findsOneWidget,
      );
      expect(find.text('Here now'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('restore-go')));
      await tester.pumpAndSettle();
      expect(fake.restored, 1);
      expect(
        find.text('Restored the copy from 2026.10.01 · what you had is saved'),
        findsOneWidget,
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(fake.undone, 1);
    }, tags: 'picture');

    testWidgets('a backup the phone refuses says why, and nothing is asked', (
      tester,
    ) async {
      final (_, fake) = await pumpAlone(tester);
      final dialogs = FakePicker()..openPath = '/picked/notes.txt';
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      fake.refuse = RestoreProblem.notABackup;
      await tester.ensureVisible(find.byKey(const ValueKey('to-backups')));
      await tester.tap(find.byKey(const ValueKey('to-backups')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-from')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('restore-ask')), findsNothing);
      expect(find.byKey(const ValueKey('restore-refused')), findsOneWidget);
    });

    testWidgets('a phone on a folder has neither the line nor Backups: its '
        'computers keep the copies', (tester) async {
      await pumpAlone(tester, acts: false);
      expect(find.byKey(const ValueKey('backup-line')), findsNothing);
      expect(find.byKey(const ValueKey('to-backups')), findsNothing);
    });
  });

  group('Settings on the phone (#534 piece 5)', () {
    /// The demo ledger on the phone, its acts on a ledger the test holds,
    /// and Settings open from Budget's gear.
    Future<(PhoneStore, AppDatabase, AppearanceController, LanguageController)>
    pumpSettings(
      WidgetTester tester, {
      bool alone = false,
      bool archived = false,
      ProblemLog? problems,
      String? sharedIn,
    }) async {
      late AppDatabase db;
      late LedgerData data;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        if (archived) {
          final first = (await db.loadLedger()).balanceSheetAccounts.first;
          await db.setArchived(first.id, true);
        }
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final appearance = AppearanceController(
        initial: Appearance.dark,
        scheme: blueEclipseScheme,
      );
      final language = LanguageController();
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(
          data,
          today: phoneNow,
          madeAt: phoneNow,
          onItsOwn: alone,
        ),
        appearance: appearance,
        language: language,
        problems: problems,
      );
      final source = ActingSource(db, () => phoneNow, (_) {});
      store.actRowIn = source.act;
      if (alone) store.backupActs = FakeBackups(phoneNow).acts(store);
      if (sharedIn != null) {
        store.shareActs = (FakeShare()..where = sharedIn).acts();
      }
      await toBudget(tester);
      await tester.tap(find.byKey(const ValueKey('to-settings')));
      await tester.pumpAndSettle();
      return (store, db, appearance, language);
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapShown(WidgetTester tester, Finder f) async {
      final list = find.byKey(const ValueKey('settings-list'));
      if (list.evaluate().isNotEmpty && f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find
              .descendant(of: list, matching: find.byType(Scrollable))
              .first,
        );
      }
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
    }

    testWidgets('the gear beside Accounts opens Settings: the computer\'s '
        'cards in its order, Start over only where Backups is', (tester) async {
      await pumpSettings(tester, alone: true, archived: true);
      expect(find.text('Settings'), findsOneWidget);
      double top(String key) =>
          tester.getTopLeft(find.byKey(ValueKey(key), skipOffstage: false)).dy;
      final order = [
        'settings-appearance',
        'settings-language',
        'settings-budgets',
        'settings-budget',
        'settings-this-phone',
        'settings-security',
        'settings-archived',
        'settings-start-over',
      ];
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_settings.png'),
      );
      await tester.drag(
        find.byKey(const ValueKey('settings-list')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_settings_end.png'),
      );
      // Every card built at once, to see their order.
      tester.view.physicalSize = const Size(390, 4000);
      await tester.pumpAndSettle();
      for (var i = 1; i < order.length; i++) {
        expect(top(order[i]), greaterThan(top(order[i - 1])), reason: order[i]);
      }
    }, tags: 'picture');

    testWidgets('a phone on a computer\'s folder has no Start over', (
      tester,
    ) async {
      await pumpSettings(tester);
      await tester.drag(
        find.byKey(const ValueKey('settings-list')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settings-security')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings-start-over')), findsNothing);
    });

    testWidgets('Light turns the phone light; every color is offered and '
        'one picked shows at once', (tester) async {
      final (_, _, appearance, _) = await pumpSettings(tester);
      await tester.tap(find.byKey(const ValueKey('appearance-light')));
      await tester.pumpAndSettle();
      expect(appearance.value, Appearance.light);
      expect(Mid.isLight, isTrue);
      await tapShown(tester, find.byKey(const ValueKey('colors-all')));
      await tester.pumpAndSettle();
      final ours = find.byKey(const ValueKey('scheme-betterbudget'));
      await tapShown(tester, ours);
      await tester.pumpAndSettle();
      expect(appearance.scheme.id, betterBudgetScheme.id);
      await tester.drag(
        find.byKey(const ValueKey('settings-list')),
        const Offset(0, 3000),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_settings_light.png'),
      );
      // Budget behind it, in the same colors.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_budget_light.png'),
      );
    }, tags: 'picture');

    testWidgets('Монгол puts the phone in Mongolian', (tester) async {
      final (_, _, _, language) = await pumpSettings(tester);
      await tester.tap(find.byKey(const ValueKey('language-mongolian')));
      await tester.pumpAndSettle();
      expect(language.value, Language.mongolian);
      expect(find.text('Тохиргоо'), findsOneWidget);
      expect(find.text('Хэл'), findsOneWidget);
    });

    testWidgets('Had before the budget is saved with Undo; this phone\'s '
        'name is saved quietly', (tester) async {
      final (store, db, _, _) = await pumpSettings(tester);
      final field = find.byKey(const ValueKey('had-before-field-MNT'));
      await tapShown(tester, field);
      await tester.enterText(field, '500000');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      Future<String?> pref(String key) async =>
          await tester.runAsync<String?>(() => db.preference(key));
      expect(await pref(BudgetKeys.hadBefore(Currency.mnt)), '50000000');
      expect(find.byKey(const ValueKey('had-before-done')), findsOneWidget);
      // What it made of Left to assign, so a figure mistyped shows at once.
      expect(
        find.textContaining(
          'Had before the budget: ₮500,000.00 · Left to assign is now ',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await pref(BudgetKeys.hadBefore(Currency.mnt)), isNull);

      final name = find.byKey(const ValueKey('phone-name-field'));
      await tapShown(tester, name);
      await tester.enterText(name, ' Pixel ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(await pref('$phoneNamePrefix${store.device}'), 'Pixel');
    });

    testWidgets('a figure or name typed and left with Back is saved', (
      tester,
    ) async {
      final (store, db, _, _) = await pumpSettings(tester);
      final field = find.byKey(const ValueKey('had-before-field-MNT'));
      await tapShown(tester, field);
      await tester.enterText(field, '700000');
      final name = find.byKey(const ValueKey('phone-name-field'));
      await tapShown(tester, name);
      await tester.enterText(name, 'Pixel');
      await tester.pageBack();
      await settle(tester);
      Future<String?> pref(String key) =>
          tester.runAsync<String?>(() => db.preference(key)).then((v) => v);
      expect(await pref(BudgetKeys.hadBefore(Currency.mnt)), '70000000');
      expect(await pref('$phoneNamePrefix${store.device}'), 'Pixel');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an archived account is shown in Accounts again, with Undo', (
      tester,
    ) async {
      final (_, db, _, _) = await pumpSettings(tester, archived: true);
      final id = (await tester.runAsync(db.loadLedger))!
          .archivedAccounts
          .single
          .id;
      await tapShown(tester, find.byKey(ValueKey('unarchive-$id')));
      await settle(tester);
      Future<bool> archived() async =>
          (await tester.runAsync(db.loadLedger))!.accounts[id]!.archived;
      expect(await archived(), isFalse);
      expect(find.byKey(const ValueKey('settings-archived')), findsNothing);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await archived(), isTrue);
    });

    testWidgets('Check my recovery key… says whether a typed key opens '
        'this ledger', (tester) async {
      final good = RecoveryKey.generate(random: Random(7));
      final other = RecoveryKey.generate(random: Random(8));
      final (store, _, _, _) = await pumpSettings(tester);
      store.checkKey = (k) async => k.display == good.display;
      // Asked for again: the button shows once there is a check.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('to-settings')));
      await tester.pumpAndSettle();
      await tapShown(tester, find.byKey(const ValueKey('check-recovery-key')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('check-key-field'));
      await tester.enterText(field, 'ABC');
      await tester.tap(find.byKey(const ValueKey('check-key-go')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('check-key-said')), findsNothing);
      await tester.enterText(field, other.display);
      await tester.tap(find.byKey(const ValueKey('check-key-go')));
      await settle(tester);
      expect(
        find.text('No · this key doesn’t open this ledger'),
        findsOneWidget,
      );
      await drawing(tester, 'phone_check_key');
      await tester.enterText(field, good.display);
      await tester.tap(find.byKey(const ValueKey('check-key-go')));
      await settle(tester);
      expect(find.text('Yes · this key opens this ledger'), findsOneWidget);
    });

    testWidgets('Start over says what goes, Cancel keeps it, Erase '
        'everything erases with Undo', (tester) async {
      final (_, db, _, _) = await pumpSettings(tester, alone: true);
      expect(find.byKey(const ValueKey('erase-shared')), findsNothing);
      Future<int> rows() async =>
          (await tester.runAsync(db.loadLedger))!.txns.length;
      final before = await rows();
      expect(before, greaterThan(0));
      await tapShown(tester, find.byKey(const ValueKey('start-over')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('erase-ask')), findsOneWidget);
      await drawing(tester, 'phone_erase_ask');
      expect(find.text('$before transactions'), findsOneWidget);
      await tapShown(tester, find.byKey(const ValueKey('erase-cancel')));
      await tester.pumpAndSettle();
      expect(await rows(), before);

      await tapShown(tester, find.byKey(const ValueKey('start-over')));
      await tester.pumpAndSettle();
      await tapShown(tester, find.byKey(const ValueKey('erase-go')));
      await settle(tester);
      expect(await rows(), 0);
      expect(find.byKey(const ValueKey('erased')), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await rows(), before);
    });

    testWidgets('Start over on a ledger moved from here to a folder says '
        'the others sharing it are erased too', (tester) async {
      await pumpSettings(tester, alone: true, sharedIn: 'My Drive/BB');
      await tapShown(tester, find.byKey(const ValueKey('start-over')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The other computers and phones that share BetterBudget are erased '
          'too. What they changed and haven’t sent yet comes in afterwards.',
        ),
        findsOneWidget,
      );
    });
  });
}
