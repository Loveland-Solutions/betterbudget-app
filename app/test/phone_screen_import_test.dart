// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.
import 'dart:convert';
import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/incoming_file.dart';
import 'package:betterbudget/domain/ledger.dart'
    show
        AccountInfo,
        LedgerGroups,
        AccountType,
        Cleared,
        CategoryPlan,
        LedgerData,
        PlanKind,
        RegisterRow;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'xls_fixture.dart' show lockedXlsx;
import 'phone_harness.dart';

void main() {
  setUpPhoneTests();

  group('importing a bank file on the phone (#531)', () {
    /// The bank's file, saved where the stand-in picker hands it over.
    String bankFile(String name, String text) {
      final dir = Directory.systemTemp.createTempSync('bb-phone-import');
      addTearDown(() => dir.deleteSync(recursive: true));
      return (File('${dir.path}/$name')..writeAsStringSync(text)).path;
    }

    const statement =
        'Огноо;Орлого;Зарлага;Харьцсан данс;Үлдэгдэл;Гүйлгээний утга\n'
        '2026.10.01;100 000,00;0,00;Ажил олгогч;100 000,00;Цалин\n'
        '2026.10.02;0,00;30 000,00;Номин;70 000,00;Худалдан авалт\n'
        '2026.10.03;0,00;8 000,00;Юнител;62 000,00;Төлбөр\n';

    testWidgets('Import transactions… in a bank account\'s header picks a '
        'file; the page shows the file\'s table with a choice over each '
        'column and the two counts; Import writes the rows with Undo, and '
        'the next file skips the columns', (tester) async {
      late AppDatabase db;
      late LedgerData data;
      late int bank, cash;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        bank = await db.addAccount(name: 'Statement', type: AccountType.asset);
        cash = await db.createAccount(
          name: 'Pocket',
          type: AccountType.asset,
          currency: Currency.mnt,
          cash: true,
        );
        final food = await db.createCategory('Food');
        // Typed before the bank had it: the file's row clears it.
        await db.postTransaction(
          date: DateTime(2026, 10, 3),
          payee: 'Unitel',
          lines: [
            (accountId: bank, amount: -800000, cleared: Cleared.uncleared),
            (accountId: food, amount: 800000, cleared: Cleared.uncleared),
          ],
        );
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final dialogs = FakePicker();
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      store.planImportIn = db.planImport;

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

      List<RegisterRow> rows() => data.registerFor(bank).posted;

      // A cash account has no bank file, so no Import.
      store.registerRequest.value = cash;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('account-import')), findsNothing);
      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      expect(find.text('Import transactions…'), findsOneWidget);
      expect(find.byKey(const ValueKey('account-reconcile')), findsOneWidget);

      // The picker closed with nothing chosen: nothing opens.
      await run(find.byKey(const ValueKey('account-import')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);

      // A file with no dated rows says so, in the computer's words.
      dialogs.openPath = bankFile('notes.txt', 'Shopping list\nMilk\nBread\n');
      await run(find.byKey(const ValueKey('account-import')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(
        find.text('notes.txt has no rows with a date in them.'),
        findsOneWidget,
      );

      dialogs.openPath = bankFile('statement.csv', statement);
      await run(find.byKey(const ValueKey('account-import')));
      expect(find.text('Import into Statement'), findsOneWidget);
      expect(find.text('statement.csv'), findsOneWidget);
      // The first file into the account: its own columns, a choice on each.
      expect(find.byKey(const ValueKey('import-columns')), findsOneWidget);
      expect(find.byKey(const ValueKey('import-role-0')), findsOneWidget);
      expect(find.text('Огноо'), findsOneWidget);
      expect(find.text('3 rows to import'), findsOneWidget);
      expect(
        find.text(
          'After this, the cleared balance matches the bank: ₮62,000.00.',
        ),
        findsOneWidget,
      );
      expect(find.text('Import 2 rows · clear 1'), findsOneWidget);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_import.png'),
      );

      // The date column taken away: it says what is missing, and nothing
      // can be imported until it is back.
      await tester.tap(find.byKey(const ValueKey('import-role-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not used').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-need')), findsOneWidget);
      expect(find.byKey(const ValueKey('import-summary')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('import-role-0')));
      await tester.pumpAndSettle();
      await run(find.text('Date').last);
      expect(find.byKey(const ValueKey('import-need')), findsNothing);
      expect(find.text('3 rows to import'), findsOneWidget);

      await run(find.byKey(const ValueKey('import-do')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(
        find.text(
          'Imported 2 rows · 1 typed row now cleared · 2 in “Not categorized”',
        ),
        findsOneWidget,
      );
      expect(rows(), hasLength(3));
      expect(rows().every((r) => r.cleared == Cleared.cleared), isTrue);

      // One Undo takes the file's rows out and the typed row back to
      // uncleared.
      await run(find.text('Undo'));
      expect(rows(), hasLength(1));
      expect(rows().single.cleared, Cleared.uncleared);

      // The same shape again: read with the columns kept, which Change
      // columns opens.
      await run(find.byKey(const ValueKey('account-import')));
      expect(
        find.text('Read with the columns you set for this account last time.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('import-columns')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('import-change-columns')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-columns')), findsOneWidget);
      // Cancel leaves the ledger as it was.
      await tester.tap(find.byKey(const ValueKey('import-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(rows(), hasLength(1));
    }, tags: 'picture');

    testWidgets('a file that ends before the opening balance\'s day starts '
        'the account where the file does, and the account\'s card says '
        'what\'s still to come in until Stop showing this (#700)', (
      tester,
    ) async {
      late AppDatabase db;
      late LedgerData data;
      late int bank;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        bank = await db.addAccount(name: 'Statement', type: AccountType.asset);
        // Typed for the 20th; the file ends on the 3rd at 62,000.00.
        await db.postOpeningBalance(
          accountId: bank,
          date: DateTime(2026, 10, 20),
          balance: 5000000,
        );
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final dialogs = FakePicker();
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      store.planImportIn = db.planImport;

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

      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stated-apart')), findsNothing);
      dialogs.openPath = bankFile('statement.csv', statement);
      await run(find.byKey(const ValueKey('account-import')));
      expect(find.byKey(const ValueKey('import-ends-early')), findsOneWidget);
      expect(
        find.textContaining(
          'The file ends at ₮62,000.00, so rows worth −₮12,000.00 from '
          'between those days aren’t in it.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Start the account at ₮0.00 on'), findsOne);
      await tester.ensureVisible(find.byKey(const ValueKey('import-do')));
      await run(find.byKey(const ValueKey('import-do')));
      expect(data.balanceOf(bank), 6200000);
      expect(
        find.textContaining(
          'and the rows here come to ₮62,000.00 by then. Rows after',
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('stated-apart-hide')),
      );
      // Tapped outside the real clock, so the bar's animations run on the
      // test's; the write it starts is waited for on the real one.
      Future<void> tapThen(Finder f) async {
        await tester.tap(f);
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      await tapThen(find.byKey(const ValueKey('stated-apart-hide')));
      expect(find.byKey(const ValueKey('stated-apart')), findsNothing);
      await tapThen(find.text('Undo'));
      expect(find.byKey(const ValueKey('stated-apart')), findsOneWidget);
      // The bar's time runs out before the test ends.
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
    });

    testWidgets('Add account\'s "Or import a file from your bank" adds the '
        'account with no balance and opens its file, which says where the '
        'account starts; a file with no balance asks what is in it today '
        '(#531)', (tester) async {
      late AppDatabase db;
      late LedgerData data;
      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        await seedDemoIfEmpty(db, phoneNow);
        data = await db.loadLedger();
      });
      addTearDown(() => tester.runAsync(db.close));
      final dialogs = FakePicker();
      final before = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = before);
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      store.planImportIn = db.planImport;

      Future<void> run(Finder f) async {
        await tester.runAsync(() async {
          await tester.tap(f);
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        for (var i = 0; i < 4; i++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
        }
        await tester.pumpAndSettle();
      }

      AccountInfo? named(String n) => data.accounts.values
          .where((a) => a.name == n && !a.deleted)
          .firstOrNull;

      Future<void> addAccount(String name) async {
        // The import's bar would sit over the way back.
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
            .removeCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('to-budget')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Accounts'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('add-account')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const ValueKey('add-account')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('account-name')),
          name,
        );
        await tester.pumpAndSettle();
      }

      await toBudget(tester);
      await addAccount('Statement');
      // Cash has no file to import.
      await tester.tap(find.byKey(const ValueKey('kind-cash')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-account-import')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('kind-bank')));
      await tester.pumpAndSettle();
      // Offered while no balance is typed: the file answers it instead.
      await tester.enterText(
        find.byKey(const ValueKey('account-balance')),
        '5000',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-account-import')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('account-balance')), '');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('new-account-import')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Or import a file from your bank'), findsOneWidget);

      dialogs.openPath = bankFile('statement.csv', statement);
      await run(find.byKey(const ValueKey('new-account-import')));
      final made = named('Statement')!;
      // The account is added, then the picker opens over its rows.
      for (var i = 0; i < 4; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Import into Statement'), findsOneWidget);
      // Nothing in the account yet: the file says where it starts, from
      // the budget period's first day, and no cleared-balance line.
      expect(find.byKey(const ValueKey('import-from')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('import-start'))).data,
        startsWith('This file starts at ₮0.00 on'),
      );
      expect(find.textContaining('the cleared balance'), findsNothing);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_import_new_account.png'),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('import-start')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await run(find.byKey(const ValueKey('import-do')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(data.registerFor(made.id).posted, hasLength(3));
      expect(data.summaryFor(made.id).working, 6200000);

      // A file with no balance column asks what's in the account today,
      // and works the start back from it through the rows.
      await addAccount('No balance');
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('new-account-import')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      dialogs.openPath = bankFile(
        'plain.csv',
        'Огноо;Орлого;Зарлага;Гүйлгээний утга\n'
            '2026.10.02;0,00;30 000,00;Номин\n'
            '2026.10.03;0,00;8 000,00;Юнител\n',
      );
      await run(find.byKey(const ValueKey('new-account-import')));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
      }
      await tester.pumpAndSettle();
      final plain = named('No balance')!;
      expect(
        find.textContaining('This file doesn’t give a balance.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('import-today')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const ValueKey('import-today')),
        '62000',
      );
      await tester.pumpAndSettle();
      await run(find.byKey(const ValueKey('import-do')));
      expect(data.registerFor(plain.id).posted, hasLength(3));
      expect(data.summaryFor(plain.id).working, 6200000);
      // The opening balance worked back from it is in the import's one
      // Undo: the account is empty again.
      await run(find.text('Undo'));
      expect(data.registerFor(plain.id).posted, isEmpty);
      expect(data.summaryFor(plain.id).working, 0);
      // What Undo says goes away on its own.
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump(const Duration(seconds: 10));
      }
      await tester.pumpAndSettle();
    }, tags: 'picture');

    /// A phone on [db]'s ledger with the import's acts wired to it.
    Future<(PhoneStore, LedgerData Function())> importPhone(
      WidgetTester tester,
      AppDatabase db,
    ) async {
      late LedgerData data;
      await tester.runAsync(() async => data = await db.loadLedger());
      final store = await pumpPhone(
        tester,
        snapshot: snapshotOf(data, today: phoneNow, madeAt: phoneNow),
      );
      final source = ActingSource(db, () => phoneNow, (d) => data = d);
      store.actRowIn = (act) => source.act(act);
      store.planImportIn = db.planImport;
      return (store, () => data);
    }

    Future<void> settleImport(WidgetTester tester, [Finder? tap]) async {
      await tester.runAsync(() async {
        if (tap != null) await tester.tap(tap);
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

    SentFile sentCsv(String name, String text) =>
        (name: name, bytes: Uint8List.fromList(utf8.encode(text)));

    testWidgets('a file sent from another app asks which account it is for, '
        'with nothing picked, then opens the import page; the Ledger shows '
        'that account once its rows are in', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      await tester.runAsync(() => seedDemoIfEmpty(db, phoneNow));
      final (store, data) = await importPhone(tester, db);
      final khan = data().accounts.values.firstWhere(
        (a) => a.name == 'Khan Savings',
      );
      final before = data().registerFor(khan.id).posted.length;

      store.sent.value = sentCsv('statement.csv', statement);
      await tester.pumpAndSettle();
      expect(find.text('Which account is this file for?'), findsOneWidget);
      expect(find.text('statement.csv'), findsOneWidget);
      expect(find.text('Rows from 10.01 to 10.03'), findsOneWidget);
      // Banks and the card, not cash.
      expect(find.text('TDB Checking'), findsOneWidget);
      expect(find.text('Khan Savings'), findsOneWidget);
      expect(find.text('Golomt Visa'), findsOneWidget);
      expect(find.text('Cash wallet'), findsNothing);
      expect(store.sent.value, isNull);
      await expectLater(
        find.byType(PhoneApp),
        matchesGoldenFile('goldens/phone_import_which_account.png'),
      );

      // Back leaves the file and the ledger as they were.
      await tester.tap(find.byKey(const ValueKey('import-which-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-which-account')), findsNothing);
      expect(store.importing.value, isFalse);

      store.sent.value = sentCsv('statement.csv', statement);
      await tester.pumpAndSettle();
      await settleImport(
        tester,
        find.byKey(ValueKey('import-into-${khan.id}')),
      );
      expect(find.text('Import into Khan Savings'), findsOneWidget);
      await settleImport(tester, find.byKey(const ValueKey('import-do')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(data().registerFor(khan.id).posted.length, before + 3);
      // The Ledger is on Khan Savings, its header over its rows.
      expect(find.byKey(const ValueKey('account-import')), findsOneWidget);
      expect(find.text('Khan Savings'), findsWidgets);
    }, tags: 'picture');

    testWidgets('a file sent with one bank account goes straight to its '
        'page; with none, it says to add one; a locked or unreadable file '
        'says so before anything is asked', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      await tester.runAsync(
        () => db.addAccount(
          name: 'Pocket',
          type: AccountType.asset,
          group: LedgerGroups.cash,
        ),
      );
      final (store, _) = await importPhone(tester, db);

      store.sent.value = sentCsv('statement.csv', statement);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'To import statement.csv, first add the bank account or card '
          'it’s from on Accounts.',
        ),
        findsOneWidget,
      );

      store.sent.value = (name: 'statement.xls', bytes: lockedXlsx());
      await tester.pumpAndSettle();
      expect(find.textContaining('statement.xls is locked.'), findsOneWidget);
      store.sent.value = (name: 'statement.xls', bytes: Uint8List(0));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Couldn’t read statement.xls. The file may be damaged; download '
          'it from your bank again.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('import-which-account')), findsNothing);

      await tester.runAsync(
        () => db.addAccount(name: 'Statement', type: AccountType.asset),
      );
      final (again, _) = await importPhone(tester, db);
      again.sent.value = sentCsv('statement.csv', statement);
      await settleImport(tester);
      expect(find.byKey(const ValueKey('import-which-account')), findsNothing);
      expect(find.text('Import into Statement'), findsOneWidget);
    });

    testWidgets('a file sent while a reconcile is open waits until it ends', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      await tester.runAsync(
        () => db.addAccount(name: 'Statement', type: AccountType.asset),
      );
      final (store, _) = await importPhone(tester, db);
      store.reconciling.value = true;
      store.sent.value = sentCsv('statement.csv', statement);
      await settleImport(tester);
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(store.sent.value, isNotNull);
      store.reconciling.value = false;
      await settleImport(tester);
      expect(find.text('Import into Statement'), findsOneWidget);
      expect(store.sent.value, isNull);
    });

    testWidgets('a locked file picked with Import transactions… says so '
        '(#531)', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      late int bank;
      await tester.runAsync(
        () async => bank = await db.addAccount(
          name: 'Statement',
          type: AccountType.asset,
        ),
      );
      final dialogs = FakePicker();
      final was = FileSelectorPlatform.instance;
      FileSelectorPlatform.instance = dialogs;
      addTearDown(() => FileSelectorPlatform.instance = was);
      final (store, _) = await importPhone(tester, db);
      final dir = Directory.systemTemp.createTempSync('bb-locked');
      addTearDown(() => dir.deleteSync(recursive: true));
      dialogs.openPath = (File(
        '${dir.path}${Platform.pathSeparator}locked.xlsx',
      )..writeAsBytesSync(lockedXlsx())).path;
      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      await settleImport(tester, find.byKey(const ValueKey('account-import')));
      expect(find.byKey(const ValueKey('import-page')), findsNothing);
      expect(
        find.text(
          'locked.xlsx is locked. Open it in Excel or Numbers (type its '
          'password if it asks for one), save a copy without a password, and '
          'import that copy.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a new account\'s file starts from the budget period, the '
        'earlier rows left out until The whole file; a card\'s typed balance '
        'is what it owes; a balance that can\'t be read stops Import (from '
        'the review of #596)', (tester) async {
      Future<(AppDatabase, int, PhoneStore, LedgerData Function())> phoneWith(
        AccountType type,
      ) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(() => tester.runAsync(db.close));
        late int id;
        await tester.runAsync(
          () async => id = await db.addAccount(name: 'Statement', type: type),
        );
        final (store, data) = await importPhone(tester, db);
        return (db, id, store, data);
      }

      Future<void> into(Finder f) async {
        await tester.scrollUntilVisible(
          f,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
      }

      // Two September rows and one in October, the budget's period.
      var (_, bank, store, data) = await phoneWith(AccountType.asset);
      store.sent.value = sentCsv(
        'statement.csv',
        'Огноо;Орлого;Зарлага;Харьцсан данс;Үлдэгдэл;Гүйлгээний утга\n'
            '2026.09.20;100 000,00;0,00;Ажил олгогч;100 000,00;Цалин\n'
            '2026.09.25;0,00;30 000,00;Номин;70 000,00;Худалдан авалт\n'
            '2026.10.02;0,00;8 000,00;Юнител;62 000,00;Төлбөр\n',
      );
      await settleImport(tester);
      expect(find.text('Import into Statement'), findsOneWidget);
      await into(find.byKey(const ValueKey('import-earlier')));
      expect(
        find.text('2 earlier rows in this file are left out'),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('import-start'))).data,
        contains('₮70,000.00'),
      );
      await into(find.byKey(const ValueKey('import-whole-file')));
      await settleImport(
        tester,
        find.byKey(const ValueKey('import-whole-file')),
      );
      expect(find.byKey(const ValueKey('import-earlier')), findsNothing);
      await settleImport(tester, find.byKey(const ValueKey('import-do')));
      expect(data().registerFor(bank).posted, hasLength(3));
      expect(data().summaryFor(bank).working, 6200000);

      // A card, with no balance in its file: what is typed is what it owes
      // today, and the start is worked back through the rows.
      const plain =
          'Огноо;Орлого;Зарлага;Гүйлгээний утга\n'
          '2026.10.02;0,00;30 000,00;Номин\n'
          '2026.10.03;0,00;8 000,00;Юнител\n';
      int card;
      (_, card, store, data) = await phoneWith(AccountType.liability);
      store.sent.value = sentCsv('card.csv', plain);
      await settleImport(tester);
      await into(find.byKey(const ValueKey('import-today')));
      await tester.enterText(
        find.byKey(const ValueKey('import-today')),
        '62000',
      );
      await tester.pumpAndSettle();
      await settleImport(tester, find.byKey(const ValueKey('import-do')));
      // The two rows and the opening balance worked back from it.
      expect(data().registerFor(card).posted, hasLength(3));
      expect(data().summaryFor(card).working, -6200000);

      // A balance that isn't an amount: said under the field, and Import
      // writes nothing until it is one.
      (_, bank, store, data) = await phoneWith(AccountType.asset);
      store.sent.value = sentCsv('plain.csv', plain);
      await settleImport(tester);
      await into(find.byKey(const ValueKey('import-today')));
      await tester.enterText(find.byKey(const ValueKey('import-today')), 'abc');
      await tester.pumpAndSettle();
      expect(find.text('“abc” isn’t an amount'), findsOneWidget);
      await settleImport(tester, find.byKey(const ValueKey('import-do')));
      expect(find.byKey(const ValueKey('import-page')), findsOneWidget);
      expect(data().registerFor(bank).posted, isEmpty);
    });

    testWidgets('a row that may have paid a: the bar after the import '
        'has Show, which opens that row where it is, with the question '
        'under it', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      late int bank;
      await tester.runAsync(() async {
        bank = await db.addAccount(name: 'Statement', type: AccountType.asset);
        final phone = await db.createCategory('Phone');
        await db.setCategoryPlan(
          phone,
          CategoryPlan(
            categoryId: phone,
            kind: PlanKind.byDate,
            amount: 3000000,
            start: DateTime(2026, 10, 1),
            due: DateTime(2026, 10, 2),
            everyMonths: 1,
            paidFrom: bank,
          ),
        );
        await db.ensurePlanBills(DateTime(2026, 10, 1), only: phone);
        await db.rememberPayee(
          accountId: bank,
          payee: 'Мобиком',
          categoryId: phone,
        );
      });
      final (store, data) = await importPhone(tester, db);
      store.registerRequest.value = bank;
      await tester.pumpAndSettle();
      // Two thirds of the: asked about, not taken as paid.
      store.sent.value = sentCsv(
        'statement.csv',
        'Огноо;Орлого;Зарлага;Харьцсан данс;Үлдэгдэл;Гүйлгээний утга\n'
            '2026.10.02;0,00;20 000,00;Мобиком;-20 000,00;Төлбөр\n',
      );
      await settleImport(tester);
      await settleImport(tester, find.byKey(const ValueKey('import-do')));
      expect(find.textContaining('1 payment to check'), findsOneWidget);
      final row = data().registerFor(bank).posted.single;
      expect(
        find.byKey(ValueKey('register-open-${row.txnId}-${row.entryId}')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('import-show')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('register-open-${row.txnId}-${row.entryId}')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('paid-yes')), findsOneWidget);
      // The bar and its Undo are still there.
      expect(find.byKey(const ValueKey('import-done')), findsOneWidget);
    });
  });
}
