// Screens for the drawings (#831) that no other test has open. Run with the
// drawings only (`tool/figcraft/README.md`); a plain run skips them.
import 'dart:io';

import 'package:betterbudget/data/cloud_folder.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/recovery_key.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/phone/phone_app.dart' show usePhoneColors;
import 'package:betterbudget/ui/recovery_key_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ledger_harness.dart';
import '../phone_harness.dart'
    show ActingSource, pumpPhone, phoneNow, pickType, toBudget;
import 'recorder.dart';

class _Access extends FolderAccess {
  @override
  Future<String?> remember(String path) async => 'token:$path';
  @override
  Future<String> computerName() async => 'Office Mac';
  @override
  bool get idIsKept => true;

  @override
  Future<String?> derivedComputerId() async =>
      'ffffffff-ffff-5fff-bfff-ffffffffffff';
  @override
  Future<({String path, String? token})?> open(String token) async =>
      (path: token.substring('token:'.length), token: null);
}

final _phone = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  setUpLedgerTests();
  final skip = drawingsFolder == null;

  testWidgets('check a key windows', skip: skip, (tester) async {
    final db = await pumpLedger(tester);
    final context = tester.element(find.byType(LedgerScreen));
    showCheckRecoveryKeyDialog(context, (RecoveryKey _) async => true);
    await tester.pumpAndSettle();
    await drawing(tester, 'check_key');
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    showBackupKeyDialog(context, (RecoveryKey _) async => null);
    await tester.pumpAndSettle();
    await drawing(tester, 'backup_key');
    await tidy(tester, db);
  });

  testWidgets('the Payee and Category lists', skip: skip, (tester) async {
    final db = await pumpLedger(tester);
    await openEntry(tester);
    // The payees come once letters are typed; the categories on a click.
    await tester.enterText(
      find.widgetWithText(TextField, 'New transaction — payee'),
      'a',
    );
    await tester.pumpAndSettle();
    await drawing(tester, 'payee_list');
    await tester.tap(find.widgetWithText(TextField, 'Category'));
    await tester.pumpAndSettle();
    await drawing(tester, 'category_list');
    await tidy(tester, db);
  });

  // The list a click on a row's category opens: not the entry row's. Its
  // categories have an emoji, as people give them.
  testWidgets('a row’s own Category list', skip: skip, (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 9, 16, 10);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, now);
      for (final (name, emoji) in [
        ('Bank fees', '🏦'),
        ('Childcare', '🧸'),
        ('Clothing', '👔'),
        ('Dining out', '🍽️'),
        ('Entertainment', '🎬'),
        ('Gifts', '🎁'),
        ('Groceries', '🛒'),
        ('Health', '💊'),
        ('Household', '🧴'),
        ('Housing', '🏠'),
        ('Phone & internet', '📱'),
        ('Transport', '🚌'),
      ]) {
        await db.customStatement(
          'UPDATE accounts SET name = ? WHERE name = ?',
          ['$emoji $name', name],
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(demo: true, db: db, clock: () => now),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('🍽️ Dining out').first);
    await tester.pumpAndSettle();
    if (find.byKey(const ValueKey('menu-find')).evaluate().isEmpty) {
      await tester.tap(find.text('🍽️ Dining out').first);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('menu-find')), findsOneWidget);
    expect(find.text('Remember this category for this payee'), findsOneWidget);
    await drawing(tester, 'row_category_list');
    await tidy(tester, db);
  });

  testWidgets('the recovery key not kept', skip: skip, (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: RecoveryKeySetupScreen(
          recoveryKey: RecoveryKey.generate(),
          onContinue: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await drawing(tester, 'recovery_key_not_kept');
  });

  testWidgets('a category’s right-click menu', skip: skip, (tester) async {
    final db = await pumpLedger(tester);
    await openBudget(tester);
    await tester.tap(find.text('Groceries').first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await drawing(tester, 'category_right_click');
    await tidy(tester, db);
  });

  testWidgets('a folder that has a ledger already', skip: skip, (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('drawings');
    addTearDown(() => dir.deleteSync(recursive: true));
    final before = FileSelectorPlatform.instance;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final folder = Directory('${dir.path}/My Drive')..createSync();
    FileSelectorPlatform.instance = _Folders(folder.path);
    final kept = File('${folder.path}/Ledger.betterbudget');
    final now = DateTime(2026, 9, 16, 10);
    late AppDatabase db;
    await tester.runAsync(() async {
      final other = AppDatabase(NativeDatabase(File('${dir.path}/other')));
      await seedDemoIfEmpty(other, now);
      await other.close();
      File('${dir.path}/other').copySync(kept.path);
      db = AppDatabase(NativeDatabase(File('${dir.path}/mine')));
      await seedDemoIfEmpty(db, now);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => now,
            folderAccess: _Access(),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    Future<void> keep() async {
      final button = find.byKey(const ValueKey('keep-in-folder'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(button);
        await Future<void>.delayed(const Duration(milliseconds: 900));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await keep();
    expect(find.text('This folder already has a ledger'), findsOneWidget);
    await drawing(tester, 'folder_has_ledger');
    await tidy(tester, db);
  });

  testWidgets('a folder whose ledger can’t be opened', skip: skip, (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('drawings');
    addTearDown(() => dir.deleteSync(recursive: true));
    final before = FileSelectorPlatform.instance;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final folder = Directory('${dir.path}/My Drive')..createSync();
    FileSelectorPlatform.instance = _Folders(folder.path);
    File('${folder.path}/Ledger.betterbudget').writeAsStringSync('?' * 9000);
    final now = DateTime(2026, 9, 16, 10);
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase(File('${dir.path}/mine')));
      await seedDemoIfEmpty(db, now);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: LedgerScreen(
            demo: true,
            db: db,
            clock: () => now,
            folderAccess: _Access(),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('keep-in-folder'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(button);
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('The ledger in this folder can’t be opened'),
      findsOneWidget,
    );
    await drawing(tester, 'folder_cant_open');
    await tidy(tester, db);
  });

  testWidgets('the phone’s own windows', skip: skip, variant: _phone, (
    tester,
  ) async {
    usePhoneColors();
    late AppDatabase db;
    late LedgerData data;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      await db.createBudget('Side Work');
      data = await db.loadLedger();
      final old = data.categories.firstWhere((c) => c.name == 'Dining out');
      await db.setArchived(old.id, true);
      data = await db.loadLedger();
    });
    addTearDown(() => tester.runAsync(db.close));
    final store = await pumpPhone(
      tester,
      snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
    );
    final source = ActingSource(db, () => phoneNow, (d) => data = d);
    store.actRowIn = (act) => source.act(act);
    // A row opened in place, its ⋯ menu, and Move to.
    final row = data.registerAll().posted.reversed.firstWhere(
      (r) => r.kind == RowKind.simple && !r.locked && !r.scheduled,
    );
    await tester.tap(find.byKey(const ValueKey('to-ledger')));
    await tester.pumpAndSettle();
    final tile = find.byKey(
      ValueKey('register-row-${row.txnId}-${row.entryId}'),
    );
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('register-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('row-more')));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_row_edit');
    await tester.tap(find.byKey(const ValueKey('row-more')));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_row_menu');
    await tester.tap(find.textContaining('Move to'));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_row_move_to');
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    // An account's ⋯, and what it asks.
    await tester.tap(find.byKey(const ValueKey('register-account')));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_account_pick');
    await tester.tap(find.text('TDB Checking').last);
    await tester.pumpAndSettle();
    Future<void> act(String what, String name) async {
      await tester.tap(find.byKey(const ValueKey('account-menu')));
      await tester.pumpAndSettle();
      if (what == 'move') await drawing(tester, 'phone_account_menu');
      await tester.tap(find.byKey(ValueKey('account-act-$what')));
      await tester.pumpAndSettle();
      await drawing(tester, name);
      await tester.tapAt(const Offset(195, 12));
      await tester.pumpAndSettle();
    }

    await act('move', 'phone_account_move');
    await act('archive', 'phone_account_archive');
    await act('delete', 'phone_account_delete');

    await toBudget(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('budget-archived')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('budget-archived')));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_archived_categories');
  });

  testWidgets('the phone’s Custom… repeat', skip: skip, variant: _phone, (
    tester,
  ) async {
    usePhoneColors();
    await pumpPhone(tester);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('budget-new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-category-name')),
      'Internet',
    );
    await pickType(tester, CategoryType.bill);
    await tester.tap(find.byKey(const ValueKey('plan-repeat')));
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_repeat_list');
    await tester.tap(find.text('Custom…').last);
    await tester.pumpAndSettle();
    await drawing(tester, 'phone_custom_repeat');
  });
}

class _Folders extends FileSelectorPlatform {
  _Folders(this.path);
  final String path;
  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async => path;
  @override
  Future<String?> getDirectoryPathWithOptions(
    FileDialogOptions options,
  ) async => path;
}
