import 'dart:io';

import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/import/mapping.dart' show ImportRow, importKeys;
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'xls_fixture.dart';
import 'ledger_harness.dart';

void main() {
  setUpLedgerTests();

  testWidgets('import: pick a bank file, check its columns, import, undo; '
      'the next file skips the columns', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = FakeDialogs();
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
  }, tags: 'picture');

  testWidgets('import: an OFX download, one line long and named .txt, opens '
      'on its rows; the same file again brings nothing new', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = FakeDialogs();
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
    final dialogs = FakeDialogs();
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

    await tester.ensureVisible(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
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
    await tester.ensureVisible(find.byKey(const ValueKey('add-account')));
    await tester.pumpAndSettle();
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
    await tester.ensureVisible(find.text('TDB Checking').first);
    await tester.pumpAndSettle();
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
  }, tags: 'picture');

  testWidgets('import into a credit card: the preview shows each row as the '
      'register will', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = FakeDialogs();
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
    await tester.ensureVisible(find.text('Golomt Visa'));
    await tester.pumpAndSettle();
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

  testWidgets('import: rows before the opening balance move it, by default', (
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
  }, tags: 'picture');

  testWidgets('import: rows a reconciled opening balance holds are skipped, '
      'with nothing to read about them', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialogs = FakeDialogs();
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
    final dialogs = FakeDialogs();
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
    final dialogs = FakeDialogs();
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
  }, tags: 'picture');

  testWidgets('import: a row on the opening balance\'s own day is counted by '
      'it too (a balance typed in setup today, then the bank\'s last days)', (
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
  }, tags: 'picture');
}
