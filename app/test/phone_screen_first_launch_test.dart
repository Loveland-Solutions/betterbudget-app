// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.
import 'dart:async';
import 'dart:io';
import 'dart:math' show Random;

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/keys.dart';
import 'package:betterbudget/data/ledger_file.dart';
import 'package:betterbudget/data/phone_inbox.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/readiness.dart' show isSafetyNet;
import 'package:betterbudget/domain/setup.dart' show SetupKeys;
import 'package:betterbudget/domain/ledger.dart' show dateKey, LedgerData;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/phone/phone_start.dart';
import 'package:betterbudget/ui/recovery_key_screen.dart'
    show RecoveryKeyDisplay;
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'drawings/recorder.dart';
import 'phone_harness.dart';

/// A cloud folder with no signal: a write is never answered.
class _SilentFolder extends FakeFolder {
  bool silent = false;

  @override
  Future<void> write(String folder, String name, Uint8List bytes) {
    silent = true;
    return Completer<void>().future;
  }
}

void main() {
  setUpPhoneTests();

  group('first launch', () {
    Future<
      ({
        FakeKeys keys,
        FakeFolder folder,
        List<Uint8List> read,
        List<DateTime> looks,
      })
    >
    start(
      WidgetTester tester, {
      FakeKeys? keys,
      FakeFolder? folder,
      Uint8List? opens,
      Directory? dir,
      Map<String, PhoneTaken> Function()? taken,
      ProblemLog? problems,
      bool Function()? fails,
      Object? failure,
      Random? random,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final k = keys ?? FakeKeys();
      final f = folder ?? FakeFolder();
      final read = <Uint8List>[];
      final looks = <DateTime>[];
      await tester.pumpWidget(
        PhoneFrame(
          child: PhoneStart(
            keys: k,
            folder: f,
            dir: dir ?? phoneDir(),
            now: () => phoneNow,
            problems: problems,
            random: random,
            open:
                ({
                  required dir,
                  required key,
                  required device,
                  required folder,
                }) => FakeSource(
                  dir: dir,
                  key: key,
                  folder: f,
                  opens: opens,
                  taken: taken,
                  fails: fails,
                  failure: failure,
                  joins: read,
                  looks: looks,
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (keys: k, folder: f, read: read, looks: looks);
    }

    testWidgets('the demo key opens made-up figures, reads and keeps nothing '
        '(Play review)', (tester) async {
      final s = await start(tester);
      // Play's reviewer opens Open ledger and types it (Sign in details).
      await openWay(tester, 'start-open', 'demo demo demo demo demo');
      expect(
        find.text('Made-up figures for a look around. Nothing here is saved.'),
        findsOneWidget,
      );
      expect(find.text('Where is your ledger?'), findsNothing);
      // No key kept, no ledger read, no folder asked about.
      expect(s.keys.kept, isNull);
      expect(s.read, isEmpty);
      expect(s.folder.asked, isEmpty);
      await tester.tap(find.byKey(const ValueKey('to-budget')));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsOneWidget);
      await expectLater(
        find.byType(PhoneFrame),
        matchesGoldenFile('goldens/phone_demo.png'),
      );
    }, tags: 'picture');

    testWidgets('a phone with no ledger asks how to start, as the computer '
        'does; Open ledger takes the key, then the folder, then Ledger', (
      tester,
    ) async {
      final key = RecoveryKey.generate();
      final s = await start(tester);
      expect(find.text('How do you want to start?'), findsOneWidget);
      expect(find.text('Start fresh'), findsOneWidget);
      expect(find.text('Restore from backup'), findsOneWidget);
      expect(find.text('Open ledger'), findsOneWidget);
      // Nothing is asked of the folder before a way is picked.
      expect(s.folder.asked, isEmpty);
      await expectLater(
        find.byType(PhoneFrame),
        matchesGoldenFile('goldens/phone_start.png'),
      );

      // Open ledger opens where it is, with the box for the key; a tap on
      // its name closes it again.
      await tester.tap(find.byKey(const ValueKey('start-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('start-open-open')), findsOneWidget);
      await expectLater(
        find.byType(PhoneFrame),
        matchesGoldenFile('goldens/phone_start_open.png'),
      );
      await tester.tap(find.byKey(const ValueKey('start-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('start-open-open')), findsNothing);

      // A mistyped key is caught before the folder is asked for.
      await openWay(tester, 'start-open', 'ABCDE');
      expect(find.byKey(const ValueKey('start-open-open')), findsOneWidget);
      expect(s.folder.picked, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('phone-key')),
        key.display,
      );
      await tester.tap(find.byKey(const ValueKey('start-open-choose')));
      await tester.pumpAndSettle();
      expect(s.folder.picked, 'drive:BetterBudget');
      // It opens on Ledger; the figures are on Budget.
      expect(find.text('Save'), findsOneWidget);
      await toBudget(tester);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('From your computer today 13:30'), findsOneWidget);
      expect(find.text('₮148,000'), findsOneWidget);
      expect(sameBytes(s.keys.kept!, deriveDataKey(key)), isTrue);
    }, tags: 'picture');

    testWidgets('the next launch goes straight to Ledger', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      await start(tester, keys: keys, folder: folder);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
    });

    testWidgets('Start fresh shows a new key once, warns while it isn’t '
        'copied, and opens a ledger kept on the phone, with no folder', (
      tester,
    ) async {
      final dir = phoneDir();
      final keys = FakeKeys();
      final folder = FakeFolder()..willPick = null;
      await start(
        tester,
        keys: keys,
        folder: folder,
        dir: dir,
        random: Random(534),
      );
      await tester.tap(find.byKey(const ValueKey('start-fresh')));
      await tester.pumpAndSettle();
      expect(find.text('Your recovery key'), findsOneWidget);
      expect(
        find.textContaining('If you continue without copying it'),
        findsOneWidget,
      );
      await expectLater(
        find.byType(PhoneFrame),
        matchesGoldenFile('goldens/phone_new_key.png'),
      );

      // Cancel keeps nothing.
      await tester.tap(find.byKey(const ValueKey('recovery-key-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('How do you want to start?'), findsOneWidget);
      expect(keys.kept, isNull);
      expect(File('${dir.path}/started-here').existsSync(), isFalse);

      await tester.tap(find.byKey(const ValueKey('start-fresh')));
      await tester.pumpAndSettle();
      // The system's clipboard, for Copy.
      String? clipped;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipped = (call.arguments as Map)['text'] as String?;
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
      final shown = tester
          .widget<RecoveryKeyDisplay>(find.byType(RecoveryKeyDisplay))
          .display;
      await tester.tap(find.byKey(const ValueKey('copy-recovery-key')));
      await tester.pumpAndSettle();
      expect(clipped, shown);
      expect(
        find.textContaining('paste it somewhere off this phone'),
        findsOneWidget,
      );
      await tapReal(
        tester,
        find.byKey(const ValueKey('recovery-key-continue')),
      );
      // The ledger is on the phone: no folder was asked about or picked.
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(
        sameBytes(keys.kept!, deriveDataKey(RecoveryKey.parse(shown)!)),
        isTrue,
      );
      expect(folder.picked, isNull);
      expect(folder.asked, isEmpty);
      // Copied, as the computer keeps it for Check my recovery key.
      expect(keys.saved, isTrue);
      await toBudget(tester);
      // No computer's copy to say the age of.
      expect(find.byKey(const ValueKey('from-mac')), findsNothing);

      // The next launch opens it straight away, still with no folder.
      await tester.pumpWidget(const SizedBox());
      await start(tester, keys: keys, folder: folder, dir: dir);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(folder.asked, isEmpty);
      // The copied key is cleared from the clipboard a minute later.
      await tester.pump(const Duration(minutes: 1));
    }, tags: 'picture');

    testWidgets('Restore from backup takes the key, then the file, and opens '
        'it on the phone; a backup the key doesn’t open says so in the row', (
      tester,
    ) async {
      final dialogs = FakePicker()..openPath = '/picked/Ledger.betterbudget';
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      final rightKey = RecoveryKey.generate();
      final dir = phoneDir();
      final keys = FakeKeys();
      final folder = FakeFolder()..willPick = null;
      await start(
        tester,
        keys: keys,
        folder: folder,
        dir: dir,
        opens: deriveDataKey(rightKey),
      );
      await openWay(tester, 'start-restore', RecoveryKey.generate().display);
      expect(
        find.text(
          'That key doesn’t open this backup · it may be from another '
          'ledger, or damaged',
        ),
        findsOneWidget,
      );
      await drawing(tester, 'phone_restore_problem');
      expect(keys.kept, isNull);
      expect(File('${dir.path}/started-here').existsSync(), isFalse);

      // Nothing picked: nothing happens.
      dialogs.openPath = null;
      await tester.enterText(
        find.byKey(const ValueKey('phone-key')),
        rightKey.display,
      );
      await tapReal(tester, find.byKey(const ValueKey('start-restore-choose')));
      expect(find.text('How do you want to start?'), findsOneWidget);
      expect(keys.kept, isNull);

      dialogs.openPath = '/picked/Ledger.betterbudget';
      await tapReal(tester, find.byKey(const ValueKey('start-restore-choose')));
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(sameBytes(keys.kept!, deriveDataKey(rightKey)), isTrue);
      expect(folder.asked, isEmpty);
    });

    testWidgets('Safety net account on phone after assignment (#930)', (
      tester,
    ) async {
      late AppDatabase db;
      late LedgerData data;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(
          data,
          today: phoneNow,
          madeAt: phoneNow,
          onItsOwn: true,
        ),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = source.act;
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      Finder key(String k) => find.byKey(ValueKey(k));
      for (final name in ['Checking', 'Savings bank']) {
        await tester.tap(key('setup-add-bank'));
        await tester.pumpAndSettle();
        await tester.enterText(key('account-name'), name);
        await tester.enterText(key('account-balance'), '1000000');
        await tester.tap(key('new-account-create'));
        await settle();
      }
      await tester.tap(key('setup-continue'));
      await tester.pumpAndSettle();
      await tester.tap(key('setup-no-pay'));
      await settle();
      await tester.tap(key('setup-done'));
      await settle();
      await tester.enterText(key('walk-emergency'), '300000');
      await tester.pumpAndSettle();
      await tester.tap(key('walk-emergency-assign'));
      await settle();
      await tester.tap(key('choose-net-account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Savings bank').last);
      await settle();
      final net = data.accounts.values.singleWhere(isSafetyNet).id;
      expect(
        data.paidFrom[net],
        data.openAccounts.singleWhere((a) => a.name == 'Savings bank').id,
      );
      expect(key('choose-net-account'), findsNothing);
      await tester.tap(find.text('Undo'));
      await settle();
      expect(data.paidFrom[net], isNull);
      expect(key('choose-net-account'), findsOneWidget);
    });

    testWidgets('a ledger just started on the phone opens on setup: an '
        'account, no regular income, Money you have, then Budget; Undo '
        'brings setup back (#534)', (tester) async {
      late AppDatabase db;
      late LedgerData data;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        // Balances as of a day before today, as someone might pick.
        await db.setPreference(SetupKeys.date, dateKey(DateTime(2026, 10, 1)));
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(
          data,
          today: phoneNow,
          madeAt: phoneNow,
          onItsOwn: true,
        ),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      // Setup, not the tabs.
      expect(find.text('Your accounts'), findsOneWidget);
      expect(find.byKey(const ValueKey('to-budget')), findsNothing);
      // Nothing to go on to until there's an account.
      expect(find.byKey(const ValueKey('setup-continue')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('setup-add-bank')));
      await tester.pumpAndSettle();
      // The day is setup's, asked once on its page, and said here while it
      // isn't today, so today's figure isn't typed as that day's.
      expect(find.byKey(const ValueKey('account-date')), findsNothing);
      expect(find.byKey(const ValueKey('account-setup-day')), findsOneWidget);
      expect(find.byKey(const ValueKey('new-account-import')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('account-name')),
        'Khan Checking',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-balance')),
        '1200000',
      );
      await tester.tap(find.byKey(const ValueKey('new-account-create')));
      await settle();
      final khan = data.accounts.values.singleWhere(
        (a) => a.name == 'Khan Checking',
      );
      expect(data.balanceOf(khan.id), 120000000);
      expect(find.byKey(ValueKey('setup-balance-${khan.id}')), findsOneWidget);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_setup_accounts.png'),
      );

      await tester.tap(find.byKey(const ValueKey('setup-continue')));
      await tester.pumpAndSettle();
      expect(find.text('Your regular income'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-no-pay')));
      await settle();
      expect(find.byKey(const ValueKey('setup-no-pay-line')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-done')));
      await settle();
      expect(data.prefs[SetupKeys.done], '1');
      expect(data.prefs[BudgetKeys.hadBefore(Currency.mnt)], isNull);
      expect(data.prefs[BudgetKeys.hadFrom(Currency.mnt)], '2026-10-01');
      // Budget, where the first steps are.
      expect(find.text('Your accounts'), findsNothing);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(find.byKey(const ValueKey('sum-line')), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle();
      expect(data.prefs[SetupKeys.done], isNull);
      expect(find.text('Your regular income'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-done')));
      await settle();

      // The first of them: the money kept for emergencies, put in the
      // Safety net setup made.
      int inNet() {
        final net = data.accounts.values.singleWhere(isSafetyNet);
        return data.budgetAmounts
            .where((b) => b.categoryId == net.id)
            .fold(0, (sum, b) => sum + b.amount);
      }

      expect(
        find.text('Is any of this money kept for emergencies?'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('walk-emergency-assign')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('walk-emergency')),
        '300000',
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_walk_emergency.png'),
      );
      await tester.tap(find.text('Assign ₮300,000 to Safety net'));
      await settle();
      expect(inNet(), 30000000);
      expect(find.text('Assigned ₮300,000 to Safety net'), findsOneWidget);
      expect(find.byKey(const ValueKey('walk-emergency')), findsNothing);
      expect(find.byKey(const ValueKey('walk-add-bill')), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle();
      expect(inNet(), 0);
      expect(find.byKey(const ValueKey('walk-emergency')), findsOneWidget);
    }, tags: 'picture');

    group('a way that is left part way (from the review of #534)', () {
      File mark(Directory dir) =>
          File('${dir.path}/started-here')..createSync(recursive: true);

      Future<String> freshKey(WidgetTester tester) async {
        await tester.tap(find.byKey(const ValueKey('start-fresh')));
        await tester.pumpAndSettle();
        return tester
            .widget<RecoveryKeyDisplay>(find.byType(RecoveryKeyDisplay))
            .display;
      }

      testWidgets('a key typed under Open ledger, its folder picker '
          'cancelled, is not the key Start fresh’s ledger is made under', (
        tester,
      ) async {
        final keys = FakeKeys();
        final folder = FakeFolder()..willPick = null;
        final s = await start(tester, keys: keys, folder: folder);
        await openWay(tester, 'start-open', RecoveryKey.generate().display);
        expect(find.text('How do you want to start?'), findsOneWidget);
        final shown = await freshKey(tester);
        await tapReal(
          tester,
          find.byKey(const ValueKey('recovery-key-continue')),
        );
        final made = deriveDataKey(RecoveryKey.parse(shown)!);
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(sameBytes(s.read.single, made), isTrue);
        expect(sameBytes(keys.kept!, made), isTrue);
      });

      testWidgets('a folder picked on an earlier try doesn’t stop Start '
          'fresh, and is forgotten', (tester) async {
        final keys = FakeKeys();
        final folder = FakeFolder()
          ..picked = 'drive:Photos'
          ..ledger = null;
        final s = await start(tester, keys: keys, folder: folder);
        expect(find.text('How do you want to start?'), findsOneWidget);
        await freshKey(tester);
        await tapReal(
          tester,
          find.byKey(const ValueKey('recovery-key-continue')),
        );
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(s.read, hasLength(1));
        expect(folder.forgotten, ['drive:Photos']);
        expect(folder.asked, isEmpty);
      });

      testWidgets('Open ledger after a Start fresh cut short takes the mark '
          'away, so a folder lost later is asked for', (tester) async {
        final dir = phoneDir();
        mark(dir);
        final keys = FakeKeys();
        final folder = FakeFolder();
        await start(tester, keys: keys, folder: folder, dir: dir);
        expect(find.text('How do you want to start?'), findsOneWidget);
        await openWay(tester, 'start-open', RecoveryKey.generate().display);
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(File('${dir.path}/started-here').existsSync(), isFalse);

        folder.picked = null;
        await tester.pumpWidget(const SizedBox());
        await start(tester, keys: keys, folder: folder, dir: dir);
        expect(find.text('Where is your ledger?'), findsOneWidget);
        await drawing(tester, 'phone_where_ledger');
        // A key is kept: no way back to the first screen.
        expect(find.byKey(const ValueKey('other-ways')), findsNothing);
      });

      testWidgets('a launch cut short after the key was kept still makes the '
          'ledger, under that key', (tester) async {
        final dir = phoneDir();
        mark(dir);
        final key = deriveDataKey(RecoveryKey.generate());
        final keys = FakeKeys()..kept = key;
        final folder = FakeFolder();
        final s = await start(tester, keys: keys, folder: folder, dir: dir);
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(sameBytes(s.read.single, key), isTrue);
        expect(folder.asked, isEmpty);
      });

      testWidgets('a launch cut short before the key was kept opens the '
          'first screen', (tester) async {
        final dir = phoneDir();
        mark(dir);
        await start(tester, dir: dir);
        expect(find.text('How do you want to start?'), findsOneWidget);
      });

      testWidgets('a key the phone can’t keep: the mark goes, and Try again '
          'keeps the same key', (tester) async {
        final dir = phoneDir();
        final keys = FakeKeys()..failWrites = true;
        await start(tester, keys: keys, dir: dir);
        final shown = await freshKey(tester);
        await tapReal(
          tester,
          find.byKey(const ValueKey('recovery-key-continue')),
        );
        expect(
          find.text('Couldn’t make a ledger on this phone'),
          findsOneWidget,
        );
        expect(File('${dir.path}/started-here').existsSync(), isFalse);
        expect(keys.kept, isNull);

        keys.failWrites = false;
        await tapReal(tester, find.text('Try again'));
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(
          sameBytes(keys.kept!, deriveDataKey(RecoveryKey.parse(shown)!)),
          isTrue,
        );
      });

      testWidgets('a phone on its own whose ledger won’t open says so, with no '
          'folder to choose', (tester) async {
        final dir = phoneDir();
        mark(dir);
        File('${dir.path}/fake-joined').writeAsStringSync('1');
        final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
        await start(tester, keys: keys, dir: dir, fails: () => true);
        expect(
          find.text('The ledger on this phone couldn’t be opened'),
          findsOneWidget,
        );
        await drawing(tester, 'phone_own_wont_open');
        expect(find.text('Choose another folder'), findsNothing);
        expect(find.byKey(const ValueKey('report-problem')), findsOneWidget);
      });

      testWidgets('a phone on its own whose ledger a newer BetterBudget saved '
          'says so, with nothing to try again (#749)', (tester) async {
        final dir = phoneDir();
        mark(dir);
        File('${dir.path}/fake-joined').writeAsStringSync('1');
        final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
        await start(
          tester,
          keys: keys,
          dir: dir,
          fails: () => true,
          failure: NewerLedgerException(30),
          problems: ProblemLog(
            File('${dir.path}/problems'),
            now: () => phoneNow,
            version: () async => '0.56.0',
          ),
        );
        expect(
          find.text('This ledger was saved by a newer BetterBudget'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Nothing in it was changed. Update BetterBudget on this phone to '
            'open it.',
          ),
          findsOneWidget,
        );
        expect(find.text('Try again'), findsNothing);
        expect(find.text('Choose another folder'), findsNothing);
        expect(find.byKey(const ValueKey('report-problem')), findsOneWidget);
        final kept = ProblemLog(
          File('${dir.path}/problems'),
          now: () => phoneNow,
        ).recent.single;
        expect(kept.message, 'This ledger was saved by a newer BetterBudget');
        expect(kept.reason, 'NewerLedgerException: saved as version 30');
      });

      testWidgets('a problem under Open ledger has the way back to the first '
          'screen, and forgets the folder picked', (tester) async {
        final folder = FakeFolder()..ledger = null;
        await start(tester, folder: folder);
        await openWay(tester, 'start-open', RecoveryKey.generate().display);
        expect(find.text('There is no ledger in that folder'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('other-ways')));
        await tester.pumpAndSettle();
        expect(find.text('How do you want to start?'), findsOneWidget);
        expect(folder.forgotten, ['drive:BetterBudget']);
      });

      testWidgets('the demo key works in Restore from backup’s box too', (
        tester,
      ) async {
        final s = await start(tester);
        await openWay(tester, 'start-restore', 'DEMO-DEMO-DEMO-DEMO-DEMO');
        expect(
          find.text(
            'Made-up figures for a look around. Nothing here is saved.',
          ),
          findsOneWidget,
        );
        expect(s.keys.kept, isNull);
      });
    });

    testWidgets('a key that is not this ledger’s is not kept', (tester) async {
      final right = deriveDataKey(RecoveryKey.generate());
      final s = await start(tester, opens: right);
      await openWay(tester, 'start-open', RecoveryKey.generate().display);
      expect(
        find.text('That recovery key doesn’t open the ledger in this folder'),
        findsOneWidget,
      );
      await drawing(tester, 'phone_wrong_key');
      expect(s.keys.kept, isNull);
      expect(find.byKey(const ValueKey('report-problem')), findsOneWidget);
      await tester.tap(find.text('Enter the key again'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your recovery key'), findsOneWidget);
      await drawing(tester, 'phone_enter_key');
      // Typing the key is no problem yet.
      expect(find.byKey(const ValueKey('report-problem')), findsNothing);
    });

    testWidgets('a wrong key and then the right one: what is written is under '
        'the right key and is there after a relaunch', (tester) async {
      final rightKey = RecoveryKey.generate();
      final right = deriveDataKey(rightKey);
      final dir = phoneDir();
      final keys = FakeKeys();
      final folder = FakeFolder();
      await start(tester, keys: keys, folder: folder, dir: dir, opens: right);
      await openWay(tester, 'start-open', RecoveryKey.generate().display);
      expect(
        find.text('That recovery key doesn’t open the ledger in this folder'),
        findsOneWidget,
      );
      // Nothing kept under the key that didn't fit.
      expect(Directory('${dir.path}/waiting').existsSync(), isFalse);

      await tester.tap(find.text('Enter the key again'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('phone-key')),
        rightKey.display,
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
      await tester.pumpWidget(const SizedBox());
      await start(tester, keys: keys, folder: folder, dir: dir, opens: right);
      expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);
    });

    testWidgets('a ledger the kept key no longer opens goes in the record', (
      tester,
    ) async {
      final dir = phoneDir();
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      await start(
        tester,
        keys: keys,
        folder: folder,
        dir: dir,
        opens: deriveDataKey(RecoveryKey.generate()),
        problems: ProblemLog(
          File('${dir.path}/problems'),
          now: () => phoneNow,
          version: () async => '0.56.0',
        ),
      );
      expect(find.byKey(const ValueKey('report-problem')), findsOneWidget);
      // Read back from the file, as the next launch would.
      final kept = ProblemLog(
        File('${dir.path}/problems'),
        now: () => phoneNow,
      ).recent.single;
      expect(kept.reason, 'WrongKeyException');
      expect(kept.version, '0.56.0');
    });

    testWidgets('a folder whose ledger a newer BetterBudget saved says so, '
        'and another folder can be picked (#749)', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      var newer = true;
      await start(
        tester,
        keys: keys,
        folder: folder,
        fails: () => newer,
        failure: NewerLedgerException(30),
      );
      expect(
        find.text('This ledger was saved by a newer BetterBudget'),
        findsOneWidget,
      );
      await drawing(tester, 'phone_newer');
      expect(find.text('Try again'), findsNothing);
      newer = false;
      folder.willPick = 'drive:Other';
      await tester.tap(find.text('Choose another folder'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
    });

    testWidgets('a folder with no ledger says so, and another can be picked', (
      tester,
    ) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()
        ..picked = 'drive:Photos'
        ..ledger = null;
      await start(tester, keys: keys, folder: folder);
      expect(find.text('There is no ledger in that folder'), findsOneWidget);
      await drawing(tester, 'phone_no_ledger');
      expect(find.textContaining('Ledger.betterbudget'), findsOneWidget);

      folder
        ..willPick = 'drive:BetterBudget'
        ..ledger = Uint8List.fromList([1]);
      await tester.tap(find.text('Choose another folder'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(folder.forgotten, ['drive:Photos']);
    });

    testWidgets('the copies an earlier version kept apart are removed once the '
        'phone’s own ledger is up', (tester) async {
      final dir = phoneDir();
      for (final old in ['phone', 'phone-last']) {
        File('${dir.path}/$old/$ledgerFileName')
          ..createSync(recursive: true)
          ..writeAsBytesSync([1, 2, 3]);
      }
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      await start(tester, keys: keys, folder: folder, dir: dir);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(Directory('${dir.path}/phone').existsSync(), isFalse);
      expect(Directory('${dir.path}/phone-last').existsSync(), isFalse);
    });

    testWidgets('a problem screen ends with Send feedback…', (tester) async {
      final browser = FakeBrowser();
      final before = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = browser;
      addTearDown(() => UrlLauncherPlatform.instance = before);
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()
        ..picked = 'drive:Photos'
        ..ledger = null;
      await start(tester, keys: keys, folder: folder);
      expect(find.text('There is no ledger in that folder'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('report-problem')));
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

    testWidgets('a file that won’t open later leaves the figures up', (
      tester,
    ) async {
      final right = deriveDataKey(RecoveryKey.generate());
      final keys = FakeKeys()..kept = right;
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      var broken = false;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        PhoneFrame(
          child: PhoneStart(
            keys: keys,
            folder: folder,
            dir: phoneDir(),
            now: () => phoneNow,
            open:
                ({
                  required dir,
                  required key,
                  required device,
                  required folder,
                }) => FakeSource(
                  dir: dir,
                  key: key,
                  folder: folder as FakeFolder,
                  fails: () => broken,
                  joins: [],
                  looks: [],
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      broken = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(find.textContaining('doesn’t open'), findsNothing);
      expect(sameBytes(keys.kept!, right), isTrue);
    });

    testWidgets('a kept folder that no longer opens leaves the figures up, '
        'and asks for the folder only before there are any', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final dir = phoneDir();
      await start(tester, keys: keys, folder: folder, dir: dir);
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);

      folder.keptFails = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
      expect(find.text('Where is your ledger?'), findsNothing);

      // Opened again: nothing up yet, so the folder is asked for.
      await tester.pumpWidget(const SizedBox());
      await start(tester, keys: keys, folder: folder, dir: dir);
      expect(find.text('Where is your ledger?'), findsOneWidget);
    });

    group('opened with no signal', () {
      // Each test's first launch reads the folder's ledger, changed at
      // 13:30; the next can't reach the folder.
      Future<void> expectLastRead(WidgetTester tester) async {
        expect(find.byKey(const ValueKey('to-budget')), findsOneWidget);
        expect(
          find.text('The ledger in this folder couldn’t be read'),
          findsNothing,
        );
        await toBudget(tester);
        // The ledger last read, with its own time.
        expect(find.text('From your computer today 13:30'), findsOneWidget);
      }

      testWidgets('a folder that fails opens the ledger last read', (
        tester,
      ) async {
        final dir = phoneDir();
        final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
        final folder = FakeFolder()..picked = 'drive:BetterBudget';
        await start(tester, keys: keys, folder: folder, dir: dir);
        await tester.pumpWidget(const SizedBox());
        folder.readFails = true;
        await start(tester, keys: keys, folder: folder, dir: dir);
        await expectLastRead(tester);

        // An entry can still be made, and is written for the computer.
        await toLedger(tester);
        await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
        expect(isPhoneInboxName(folder.written.keys.single), isTrue);
      });

      testWidgets('a folder that never answers opens it after a wait', (
        tester,
      ) async {
        final dir = phoneDir();
        final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
        final folder = FakeFolder()..picked = 'drive:BetterBudget';
        await start(tester, keys: keys, folder: folder, dir: dir);
        await tester.pumpWidget(const SizedBox());
        folder.readHangs = true;
        await start(tester, keys: keys, folder: folder, dir: dir);
        expect(find.byKey(const ValueKey('to-budget')), findsNothing);
        await tester.pump(phoneFolderPatience + const Duration(seconds: 1));
        await tester.pumpAndSettle();
        await expectLastRead(tester);
      });

      testWidgets('with nothing read before, it says the ledger couldn’t be '
          'read', (tester) async {
        final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
        final folder = FakeFolder()
          ..picked = 'drive:BetterBudget'
          ..readFails = true;
        await start(tester, keys: keys, folder: folder);
        expect(
          find.text('The ledger in this folder couldn’t be read'),
          findsOneWidget,
        );
        await drawing(tester, 'phone_cant_read_folder');
      });
    });

    testWidgets('an entry is written to the folder, is still there after '
        'the app is closed, and goes once the computer has it', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final dir = phoneDir();
      var taken = <String, PhoneTaken>{};
      await start(tester, keys: keys, folder: folder, dir: dir);
      // Nothing to say yet, so no file.
      expect(folder.written, isEmpty);
      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
      final name = folder.written.keys.single;
      expect(isPhoneInboxName(name), isTrue);
      final file = File('${dir.path}/check')
        ..writeAsBytesSync(folder.written[name]!);
      final sent = readPhoneInbox(file, keys.kept);
      expect(sent.entries.single.payee, 'UB Cab');
      expect(sent.entries.single.amountMinor, -800000);

      // Closed and opened again.
      await tester.pumpWidget(const SizedBox());
      await start(
        tester,
        keys: keys,
        folder: folder,
        dir: dir,
        taken: () => taken,
      );
      expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);

      // The computer's next ledger says it is in.
      taken = {
        sent.device: PhoneTaken(entries: {sent.entries.single.id}),
      };
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('waiting-link')), findsNothing);
      file.writeAsBytesSync(folder.written[name]!);
      expect(readPhoneInbox(file, keys.kept).entries, isEmpty);
    });

    testWidgets('a waiting category changed on the phone is written to '
        'the folder again (#243)', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final dir = phoneDir();
      await start(tester, keys: keys, folder: folder, dir: dir);
      await toBudget(tester);
      await tester.tap(find.byKey(const ValueKey('budget-new-category')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-category-name')),
        'Taxi',
      );
      await tester.enterText(
        find.byKey(const ValueKey('plan-amount')),
        '500000',
      );
      await openPaidFrom(tester);
      await tester.tap(find.byKey(const ValueKey('new-category-add')));
      await tester.pumpAndSettle();
      final name = folder.written.keys.single;
      final file = File('${dir.path}/check');
      PhoneCategory sent() {
        file.writeAsBytesSync(folder.written[name]!);
        return readPhoneInbox(file, keys.kept).categories.single;
      }

      expect(sent().plan!.amount, 50000000);
      final id = sent().id;
      await toLedger(tester);
      await tester.tap(find.byKey(const ValueKey('waiting-link')));
      await tester.pumpAndSettle();
      expect(find.text('new category · ₮500,000'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('waiting-category-$id')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('plan-amount')),
        '50000',
      );
      await tester.tap(find.byKey(const ValueKey('new-category-add')));
      await tester.pumpAndSettle();
      expect(find.text('new category · ₮50,000'), findsOneWidget);
      expect(sent().id, id);
      expect(sent().plan!.amount, 5000000);
    });

    testWidgets('an entry the phone can’t save stays on the screen, which '
        'says so, and goes in the record once (#298)', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final dir = phoneDir();
      final problems = ProblemLog(
        File('${dir.path}/problems'),
        now: () => phoneNow,
        version: () async => '0.56.0',
      );
      await start(
        tester,
        keys: keys,
        folder: folder,
        dir: dir,
        problems: problems,
      );
      // A folder where the phone's file goes: saving it fails.
      final inTheWay = Directory(
        '${dir.path}/waiting/waiting.$phoneInboxExtension',
      )..createSync(recursive: true);
      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
      const says =
          'This transaction wasn’t saved because the phone couldn’t store '
          'it. Try again.';
      expect(find.text(says), findsOneWidget);
      expect(find.textContaining('Saved'), findsNothing);
      // Nothing waits: it would be gone once the app closed.
      expect(find.byKey(const ValueKey('waiting-link')), findsNothing);
      expect(find.text('−₮8,000'), findsOneWidget);
      expect(find.text('UB Cab'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text(says), findsOneWidget);
      expect(folder.written, isEmpty);
      expect(problems.recent.single.message, says);
      // Half a file isn't left behind to take up room.
      expect(File('${inTheWay.path}.tmp').existsSync(), isFalse);

      // Once there is room, the same Save puts it in, once.
      inTheWay.deleteSync();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text(says), findsNothing);
      expect(find.text('Saved · UB Cab −₮8,000.00'), findsOneWidget);
      expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);
      expect(
        PhoneOutbox(
          Directory('${dir.path}/waiting'),
          keys.kept!,
        ).load().entries.single.amountMinor,
        -800000,
      );
    });

    testWidgets('a folder that never answers doesn’t hold up a change to what '
        'the phone has (#298)', (tester) async {
      final folder = _SilentFolder()..picked = 'drive:BetterBudget';
      await start(
        tester,
        keys: FakeKeys()..kept = deriveDataKey(RecoveryKey.generate()),
        folder: folder,
      );
      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
      expect(folder.silent, isTrue);
      final store = tester.widget<PhoneHome>(find.byType(PhoneHome)).store;
      var settled = false;
      unawaited(store.settle!().then((_) => settled = true));
      await tester.pump();
      expect(settled, isTrue);
    });

    testWidgets('the folder is looked at every half minute while the app is '
        'open, with nothing waiting too: the phone is another computer on '
        'the ledger (#526)', (tester) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final s = await start(tester, keys: keys, folder: folder);
      expect(s.looks, hasLength(1));
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(s.looks, hasLength(2));

      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(s.looks, hasLength(3));
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(s.looks, hasLength(4));
    });

    testWidgets('an entry waiting on the phone survives a fresh read', (
      tester,
    ) async {
      final keys = FakeKeys()..kept = deriveDataKey(RecoveryKey.generate());
      final folder = FakeFolder()..picked = 'drive:BetterBudget';
      final s = await start(tester, keys: keys, folder: folder);
      await spendEntry(tester, 'Transport', '8000', 'ub', pick: 'UB Cab');

      // Back from another app: the folder is read again.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(s.looks.length, 2);
      expect(find.text('1 entry isn’t on your computer yet'), findsOneWidget);
      await toBudget(tester);
      expect(find.text('₮53,500'), findsOneWidget);
    });
  });
}
