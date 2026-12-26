// Import: reading bank files, guessing their columns, and writing the rows
// (ADR 0002). All data here is made up.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/import_figures.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/payee_rules.dart';
import 'package:betterbudget/import/csv.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:betterbudget/import/sheet.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'xls_fixture.dart';

/// A plain TDB-style export: a metadata row, then date, teller, in, out,
/// rate, counterparty, balance, description; a totals footer.
Map<(int, int), Object> tdbLike() {
  final cells = <(int, int), Object>{
    (0, 0): 'Харилцагч: Туршилт',
    (0, 1): 'Данс: 1234567890 MNT',
    (0, 2): 'Хугацаа: 2026.09.01-2026.09.05',
  };
  var balance = 100000.0;
  final rows = [
    (
      DateTime(2026, 9, 1, 9, 15),
      0.0,
      12500.0,
      '5000123456 Номин',
      'POS 12345678: НОМИН',
    ),
    (DateTime(2026, 9, 1, 9, 15), 0.0, 250.0, ' ', 'CHARGE: 250.00'),
    (
      DateTime(2026, 9, 2, 14, 2),
      850000.0,
      0.0,
      '5000999888 Ажил ХХК',
      'Цалин 9-р сар',
    ),
    (DateTime(2026, 9, 4, 18, 40), 0.0, 4200.5, ' ', 'QPay кофе'),
  ];
  for (final (i, (date, credit, debit, who, what)) in rows.indexed) {
    final r = i + 1;
    balance += credit - debit;
    cells[(r, 0)] = date;
    cells[(r, 1)] = '100 - 10';
    cells[(r, 2)] = credit;
    cells[(r, 3)] = debit;
    cells[(r, 4)] = 1.0;
    if (who.trim().isNotEmpty) cells[(r, 5)] = who;
    cells[(r, 6)] = balance;
    cells[(r, 7)] = what;
  }
  cells[(5, 0)] = 'Нийт:';
  cells[(5, 2)] = 850000.0;
  cells[(5, 3)] = 16950.5;
  return cells;
}

void main() {
  group('xls reader', () {
    test('reads text, numbers, dates, RK numbers and split shared strings', () {
      final bytes = buildXls(tdbLike(), rk: true, splitSst: true);
      final sheet = readSheet(bytes, 'statement.xls');
      expect(sheet.rows.length, 6);
      expect(sheet.cell(1, 0), DateTime(2026, 9, 1, 9, 15));
      expect(sheet.cell(1, 3), 12500.0);
      expect(sheet.cell(4, 3), 4200.5);
      expect(sheet.cell(1, 5), '5000123456 Номин');
      expect(sheet.cell(3, 7), 'Цалин 9-р сар');
      expect(sheet.cell(0, 0), 'Харилцагч: Туршилт');
    });

    test('a cut-short or looping file says so instead of hanging', () {
      final good = buildXls(tdbLike());
      expect(
        () => readSheet(Uint8List.sublistView(good, 0, 700), 'x.xls'),
        throwsA(isA<UnreadableFileException>()),
      );
      // The FAT's first entry pointing at itself: a chain that loops.
      final looped = Uint8List.fromList(good);
      looped.buffer.asByteData().setUint32(512 + 8, 2, Endian.little);
      expect(
        () => readSheet(looped, 'x.xls'),
        throwsA(isA<UnreadableFileException>()),
      );
    });

    test('a file locked with a password says so, as .xls and as .xlsx', () {
      expect(
        () => readSheet(buildXls(tdbLike(), locked: true), 'x.xls'),
        throwsA(isA<LockedFileException>()),
      );
      expect(fileKindOf(lockedXlsx(), 'x.xlsx'), FileKind.xls);
      expect(
        () => readSheet(lockedXlsx(), 'x.xlsx'),
        throwsA(isA<LockedFileException>()),
      );
      // One that isn't locked isn't taken for one.
      expect(readSheet(buildXls(tdbLike()), 'x.xls').rows, isNotEmpty);
    });

    test('a file that is not an xls says so', () {
      expect(
        () => readSheet(Uint8List.fromList([0, 1, 2, 3, 0]), 'x.xls'),
        throwsA(isA<UnreadableFileException>()),
      );
    });
  });

  group('csv reader', () {
    test('quotes, semicolons and a byte-order mark', () {
      final s = readCsv(
        Uint8List.fromList([
          0xEF, 0xBB, 0xBF, //
          ...utf8Bytes(
            'Огноо;Утга;Дүн\n2026.09.01;"Номин; дэлгүүр";-12 500,00\n',
          ),
        ]),
      );
      expect(s.rows[1], ['2026.09.01', 'Номин; дэлгүүр', '-12 500,00']);
    });

    test('Windows-1251 Cyrillic', () {
      // "Дүн" can't be written in 1251; "Сумма" can.
      final s = readCsv(
        Uint8List.fromList([0xD1, 0xF3, 0xEC, 0xEC, 0xE0, 0x2C, 0x31]),
      );
      expect(s.rows.first, ['Сумма', '1']);
    });

    test('UTF-16 with a byte-order mark', () {
      final units = 'a,b\n1,2'.codeUnits;
      final s = readCsv(
        Uint8List.fromList([
          0xFF,
          0xFE,
          for (final u in units) ...[u, 0],
        ]),
      );
      expect(s.rows, [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });
  });

  test('xlsx reader: shared strings, numbers and a dated cell', () {
    final a = Archive()
      ..addFile(
        _f(
          'xl/workbook.xml',
          '<workbook><sheets><sheet name="S" sheetId="1" r:id="rId1" xmlns:r="r"/></sheets></workbook>',
        ),
      )
      ..addFile(
        _f(
          'xl/_rels/workbook.xml.rels',
          '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>',
        ),
      )
      ..addFile(_f('xl/sharedStrings.xml', '<sst><si><t>Кофе</t></si></sst>'))
      ..addFile(
        _f(
          'xl/styles.xml',
          '<styleSheet><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/></cellXfs></styleSheet>',
        ),
      )
      ..addFile(
        _f(
          'xl/worksheets/sheet1.xml',
          '<worksheet><sheetData><row r="1"><c r="A1" s="1"><v>46266</v></c>'
              '<c r="B1" t="s"><v>0</v></c><c r="C1"><v>-4200.5</v></c></row></sheetData></worksheet>',
        ),
      );
    final bytes = Uint8List.fromList(ZipEncoder().encode(a)!);
    final s = readSheet(bytes, 'x.xlsx');
    expect(s.rows.first, [DateTime(2026, 9, 1), 'Кофе', -4200.5]);
  });

  group('ofx reader', () {
    // The older form as a bank writes it: one line, values never closed.
    const oneLine =
        'OFXHEADER:100 DATA:OFXSGML VERSION:102 ENCODING:USASCII '
        '<OFX><BANKMSGSRSV1><STMTTRNRS><STMTRS><CURDEF>USD<BANKTRANLIST>'
        '<STMTTRN><TRNTYPE>DEBIT<DTPOSTED>20260901120000.000[0:GMT]'
        '<TRNAMT>-12.50<FITID>900001<NAME>Corner Shop<MEMO>FOOD</STMTTRN>'
        '<STMTTRN><TRNTYPE>CREDIT<DTPOSTED>20260902120000.000[0:GMT]'
        '<TRNAMT>1000.00<FITID>900002<NAME>Tom &amp; Sons Pay</STMTTRN>'
        '<STMTTRN><TRNTYPE>DEBIT<DTPOSTED>20260903<TRNAMT>-40.00'
        '<FITID>900003<MEMO>CHECK<MEMO /></STMTTRN>'
        '</BANKTRANLIST><LEDGERBAL><BALAMT>947.50</LEDGERBAL>'
        '</STMTRS></STMTTRNRS></BANKMSGSRSV1></OFX>';

    test('one line of unclosed tags, whatever the file is called', () {
      for (final name in ['bank.ofx', 'bank.qfx', 'bank.ofx.txt', 'bank']) {
        expect(fileKindOf(utf8Bytes(oneLine), name), FileKind.ofx);
      }
      final sheet = readSheet(utf8Bytes(oneLine), 'bank.ofx.txt');
      final m = guessMapping(sheet);
      expect(m.headerRow, 0);
      expect(m.roleOf(0), ColumnRole.date);
      expect(m.roleOf(1), ColumnRole.amount);
      expect(m.roleOf(2), ColumnRole.payee);
      expect(m.roleOf(3), ColumnRole.memo);
      final read = readRows(sheet, m);
      expect(read.skipped, isEmpty);
      expect(read.rows.map((r) => r.date), [
        DateTime(2026, 9, 1),
        DateTime(2026, 9, 2),
        DateTime(2026, 9, 3),
      ]);
      expect(read.rows.every((r) => !r.hasTime), isTrue);
      expect(read.rows.map((r) => r.amount), [-1250, 100000, -4000]);
      // A row without a name is called by its memo.
      expect(read.rows.map((r) => r.payee), [
        'Corner Shop',
        'Tom & Sons Pay',
        'CHECK',
      ]);
      expect(read.rows.map((r) => r.memo), ['FOOD', null, null]);
      expect(read.check, isNull);
    });

    test('the XML form, on lines', () {
      final sheet = readSheet(
        utf8Bytes(
          '<?xml version="1.0"?>\n<?OFX OFXHEADER="200" VERSION="211"?>\n'
          '<OFX>\n<CREDITCARDMSGSRSV1><CCSTMTRS><BANKTRANLIST>\n'
          '<STMTTRN>\n  <TRNTYPE>DEBIT</TRNTYPE>\n'
          '  <DTPOSTED>20260915</DTPOSTED>\n  <TRNAMT>-7,25</TRNAMT>\n'
          '  <FITID>A-1</FITID>\n  <NAME>Kiosk</NAME>\n</STMTTRN>\n'
          '</BANKTRANLIST></CCSTMTRS></CREDITCARDMSGSRSV1>\n</OFX>\n',
        ),
        'card.qfx',
      );
      final read = readRows(sheet, guessMapping(sheet));
      expect(read.rows.single.date, DateTime(2026, 9, 15));
      expect(read.rows.single.amount, -725);
      expect(read.rows.single.payee, 'Kiosk');
      expect(read.rows.single.bankId, 'A-1');
    });

    test("the bank's id is the key, so a reworded name still matches", () {
      final first = readSheet(utf8Bytes(oneLine), 'a.ofx');
      final later = readSheet(
        utf8Bytes(oneLine.replaceAll('Corner Shop', 'CORNER SHOP #12 KS')),
        'b.ofx',
      );
      final a = importKeys(7, readRows(first, guessMapping(first)).rows);
      final b = importKeys(7, readRows(later, guessMapping(later)).rows);
      expect(a, ['a7|id|900001', 'a7|id|900002', 'a7|id|900003']);
      expect(b, a);
    });

    test('amounts, a CDATA name, a second account, a table naming OFX', () {
      const two =
          'OFXHEADER:100\n<OFX><BANKMSGSRSV1>'
          '<STMTTRNRS><STMTRS><BANKACCTFROM><ACCTID>1</BANKACCTFROM>'
          '<BANKTRANLIST><STMTTRN><DTPOSTED>20260901<TRNAMT>-1.500'
          '<FITID>1<NAME><![CDATA[Shop & Co]]></STMTTRN></BANKTRANLIST>'
          '</STMTRS></STMTTRNRS>'
          '<STMTTRNRS><STMTRS><BANKACCTFROM><ACCTID>2</BANKACCTFROM>'
          '<BANKTRANLIST><STMTTRN><DTPOSTED>20260902<TRNAMT>-9.00'
          '<FITID>1<NAME>Other account</STMTTRN></BANKTRANLIST>'
          '</STMTRS></STMTTRNRS></BANKMSGSRSV1></OFX>';
      final sheet = readSheet(utf8Bytes(two), 'two.ofx');
      final row = readRows(sheet, guessMapping(sheet)).rows.single;
      expect(row.amount, -150); // not 1,500: OFX has no thousands dots
      expect(row.payee, 'Shop & Co');
      expect(
        fileKindOf(utf8Bytes('Date,Memo\n2026-09-01,"an <OFX> file"\n'), 'a'),
        isNot(FileKind.ofx),
      );
    });

    String statement(
      List<(String name, String memo)> rows, {
      String end = '',
    }) =>
        'OFXHEADER:100\n<OFX><STMTRS><BANKTRANLIST>'
        '${[for (final (i, r) in rows.indexed) '<STMTTRN><DTPOSTED>202609${10 + i}<TRNAMT>-${i + 1}.00<FITID>$i${r.$1.isEmpty ? '' : '<NAME>${r.$1}'}${r.$2.isEmpty ? '' : '<MEMO>${r.$2}'}</STMTTRN>'].join()}'
        '</BANKTRANLIST>$end</STMTRS></OFX>';

    test("a memo that is the bank's own category is left out", () {
      const shops = ['Kiosk', 'Corner Shop', 'Bus', 'Kiosk', 'Bakery', 'Bus'];
      const kinds = [
        'FOOD',
        'FOOD',
        'Getting Around',
        'FOOD',
        '',
        'TRAVEL_BUS',
      ];
      final sheet = readSheet(
        utf8Bytes(
          statement([for (var i = 0; i < 6; i++) (shops[i], kinds[i])]),
        ),
        'a.qfx',
      );
      final m = guessMapping(sheet);
      expect(m.roleOf(2), ColumnRole.payee);
      expect(m.roleOf(3), ColumnRole.ignore);
      expect(readRows(sheet, m).rows.every((r) => r.memo == null), isTrue);

      // Notes with figures in them, or a row with nothing but its memo:
      // the memo stays.
      final notes = readSheet(
        utf8Bytes(
          statement([
            for (var i = 0; i < 6; i++) (shops[i], 'CARD 09/1$i REF 55$i'),
          ]),
        ),
        'b.qfx',
      );
      expect(guessMapping(notes).roleOf(3), ColumnRole.memo);
      final nameless = readSheet(
        utf8Bytes(
          statement([
            for (var i = 0; i < 6; i++) (i == 2 ? '' : shops[i], 'FOOD'),
          ]),
        ),
        'c.qfx',
      );
      expect(guessMapping(nameless).roleOf(3), ColumnRole.memo);
    });

    test("the one balance in the file is the bank's, with its day", () {
      final sheet = readSheet(
        utf8Bytes(
          statement(
            [('Kiosk', ''), ('Bus', '')],
            end:
                '<LEDGERBAL><BALAMT>1,234.50<DTASOF>20260930214808.851[-6]'
                '</LEDGERBAL><AVAILBAL><BALAMT>900.00<DTASOF>20261001'
                '</AVAILBAL>',
          ),
        ),
        'a.ofx',
      );
      final read = readRows(sheet, guessMapping(sheet));
      expect(read.check, isNull);
      // Never the available balance, which counts holds.
      expect(read.closing, 123450);
      expect(read.closingDay, DateTime(2026, 9, 30));
    });

    test('a column choice saved before the guess changed is guessed again', () {
      final sheet = readSheet(utf8Bytes(oneLine), 'a.ofx');
      final m = guessMapping(sheet);
      final now = SavedMapping(
        shape: fileShape(sheet, m),
        kind: FileKind.ofx,
        mapping: m,
      );
      expect(SavedMapping.decode(now.encode())!.current, isTrue);
      final old = (jsonDecode(now.encode()) as Map)..remove('guess');
      expect(SavedMapping.decode(jsonEncode(old))!.current, isFalse);
    });

    test('a file with no transactions has no rows, and says so', () {
      final sheet = readSheet(
        utf8Bytes('OFXHEADER:100 <OFX><BANKTRANLIST></BANKTRANLIST></OFX>'),
        'empty.ofx',
      );
      expect(guessMapping(sheet).hasDate, isFalse);
    });
  });

  group('amounts and dates', () {
    test('amount text in either style', () {
      expect(readAmount('1,234.56'), 123456);
      expect(readAmount('1 234,56'), 123456);
      expect(readAmount('1.234.567'), 123456700);
      expect(readAmount('-12,5'), -1250);
      expect(readAmount('(300.00)'), -30000);
      expect(readAmount('₮4,200'), 420000);
      expect(readAmount('4,200'), 420000);
      expect(readAmount('500-'), -50000);
      expect(readAmount('1.500'), 150000); // dots as thousands, like commas
      expect(readAmount('.37'), 37); // cents alone, as a credit union writes
      expect(readAmount('-.5'), -50);
      expect(readAmount('.375'), isNull); // not thousands, not cents
      expect(readAmount('.'), isNull);
      expect(readAmount('15.000'), 1500000);
      expect(readAmount('1.2345'), null); // fractions of a mönggö
      expect(readAmount('12.50000'), 1250);
      expect(readAmount('12345678901234567890'), null); // a reference number
      expect(readAmount(double.nan), null);
      expect(readAmount(double.infinity), null);
      expect(readAmount('abc'), null);
      expect(readAmount(4200.5), 420050);
    });

    test('text dates, with and without time', () {
      expect(
        parseDateText('2026.9.1 2:49:04PM', DateOrder.ymd),
        DateTime(2026, 9, 1, 14, 49, 4),
      );
      expect(parseDateText('03/04/2026', DateOrder.mdy), DateTime(2026, 3, 4));
      expect(parseDateText('03/04/2026', DateOrder.dmy), DateTime(2026, 4, 3));
      expect(parseDateText('31.04.2026', DateOrder.dmy), null);
      expect(fittingOrders(['03/04/2026', '13/04/2026']), {DateOrder.dmy});
    });
  });

  group('guessing the columns', () {
    test('TDB-style: in, out and balance proved by the running balance', () {
      final sheet = readSheet(buildXls(tdbLike()), 's.xls');
      final m = guessMapping(sheet);
      expect(m.roles, {
        0: ColumnRole.date,
        2: ColumnRole.moneyIn,
        3: ColumnRole.moneyOut,
        5: ColumnRole.payee,
        6: ColumnRole.balance,
        7: ColumnRole.memo,
      });
      expect(m.headerRow, isNull); // the metadata row has figures in it
      final read = readRows(sheet, m);
      expect(read.rows.map((r) => r.amount), [
        -1250000,
        -25000,
        85000000,
        -420050,
      ]);
      expect(read.rows.first.payee, 'Номин'); // account number dropped
      expect(read.rows.first.memo, 'POS 12345678: НОМИН');
      expect(read.rows[1].payee, 'CHARGE: 250.00'); // no counterparty
      expect(read.rows[1].memo, isNull);
      expect(read.skipped.map((s) => s.sourceRow), [0, 5]);
      expect(read.check!.ok, isTrue);
      expect(read.check!.opening, 10000000);
    });

    test('a header row names the columns; newest first is turned around', () {
      final csv = utf8Bytes(
        'Date,Description,Amount,Balance\n'
        '09/05/2026,Coffee,-4.50,95.50\n'
        '09/03/2026,Refund,10.00,100.00\n'
        '09/01/2026,Groceries,-20.00,90.00\n',
      );
      final sheet = readSheet(csv, 'bank.csv');
      final m = guessMapping(sheet);
      expect(m.headerRow, 0);
      expect(m.roleOf(0), ColumnRole.date);
      expect(m.roleOf(2), ColumnRole.amount);
      expect(m.roleOf(3), ColumnRole.balance);
      expect(m.roleOf(1), ColumnRole.payee);
      final read = readRows(sheet, m);
      expect(read.newestFirst, isTrue);
      expect(read.rows.map((r) => r.payee), ['Groceries', 'Refund', 'Coffee']);
      expect(read.check!.ok, isTrue);
    });

    test('a balance that does not add up is reported, not refused', () {
      final csv = utf8Bytes(
        'Date,Payee,Amount,Balance\n'
        '2026-09-01,A,-10.00,90.00\n'
        '2026-09-02,B,-10.00,75.00\n'
        '2026-09-03,C,-5.00,70.00\n',
      );
      final sheet = readSheet(csv, 'b.csv');
      final read = readRows(sheet, guessMapping(sheet));
      expect(read.rows.length, 3);
      expect(read.check!.ok, isFalse);
      expect(read.check!.mismatches, 1);
      expect(read.check!.firstMismatchRow, 2);
      expect(read.check!.expected, 8000);
      expect(read.check!.found, 7500);
    });

    test('a card file showing what is owed as positive still adds up', () {
      final csv = utf8Bytes(
        'Date,Payee,Amount,Balance\n'
        '2026-09-01,Shop,-100.00,600.00\n'
        '2026-09-02,Payment,300.00,300.00\n',
      );
      final sheet = readSheet(csv, 'card.csv');
      final m = const ImportMapping(
        roles: {
          0: ColumnRole.date,
          1: ColumnRole.payee,
          2: ColumnRole.amount,
          3: ColumnRole.balance,
        },
        headerRow: 0,
      );
      final read = readRows(sheet, m);
      expect(read.check!.ok, isTrue);
      expect(read.rows.map((r) => r.balance), [-60000, -30000]);
    });

    test('a print-layout header sits beside its figures', () {
      final cells = <(int, int), Object>{
        (0, 1): 'Огноо',
        (0, 3): 'Орлого',
        (0, 6): 'Зарлага',
        (0, 9): 'Харьцсан данс',
        (0, 13): 'Үлдэгдэл',
        (0, 15): 'Гүйлгээний утга',
      };
      var bal = 1000.0;
      for (var i = 0; i < 3; i++) {
        final r = 2 + i * 2; // blank spacer rows between
        bal -= 100;
        cells[(r, 0)] = DateTime(2026, 9, 1 + i);
        cells[(r, 2)] = 0.0;
        cells[(r, 5)] = 100.0;
        cells[(r, 8)] = '5000111222';
        cells[(r, 10)] = 'Нэр $i';
        cells[(r, 12)] = bal;
        cells[(r, 14)] = 'Утга $i';
      }
      final sheet = readSheet(buildXls(cells), 'f.xls');
      final m = guessMapping(sheet);
      expect(m.headerRow, 0);
      expect(m.roleOf(2), ColumnRole.moneyIn);
      expect(m.roleOf(5), ColumnRole.moneyOut);
      expect(m.roleOf(10), ColumnRole.payee);
      expect(m.roleOf(12), ColumnRole.balance);
      expect(m.roleOf(14), ColumnRole.memo);
      final read = readRows(sheet, m);
      expect(read.rows.map((r) => r.payee), ['Нэр 0', 'Нэр 1', 'Нэр 2']);
      expect(read.check!.ok, isTrue);
    });

    // A US credit union's table: the description is who was paid, the
    // classification is the bank's own category, every row says "Posted".
    const creditUnion =
        'Account Number,Post Date,Check,Description,Debit,Credit,Status,'
        'Balance,Classification\n'
        '"*0042",9/24/2026,,"Corner Shop",12.50,,Posted,1027.87,"FOOD"\n'
        '"*0042",9/23/2026,,"Interest",,.37,Posted,1040.37,\n'
        '"*0042",9/22/2026,,"Tom & Sons Pay",,1000.00,Posted,1040.00,"PAY"\n'
        '"*0042",9/21/2026,,"CARD 09/01 KIOSK 12 KS",60.00,,Posted,40.00,""\n';

    test('a description is the payee; the bank\'s category is left out', () {
      final sheet = readSheet(utf8Bytes(creditUnion), 'history.csv');
      final m = guessMapping(sheet);
      expect(m.headerRow, 0);
      expect(m.dateOrder, DateOrder.mdy);
      expect(m.roles, {
        1: ColumnRole.date,
        3: ColumnRole.payee,
        4: ColumnRole.moneyOut,
        5: ColumnRole.moneyIn,
        7: ColumnRole.balance,
      });
      final read = readRows(sheet, m);
      expect(read.skipped, isEmpty);
      expect(read.newestFirst, isTrue);
      expect(read.rows.map((r) => r.amount), [-6000, 100000, 37, -1250]);
      expect(read.rows.map((r) => r.payee), [
        'CARD 09/01 KIOSK 12 KS',
        'Tom & Sons Pay',
        'Interest',
        'Corner Shop',
      ]);
      expect(read.rows.every((r) => r.memo == null), isTrue);
      expect(read.check!.ok, isTrue);
    });

    test('names a column to the left of their figures still find them', () {
      final sheet = readSheet(
        utf8Bytes(
          'Date,Credit,Debit,Balance,Description,\n'
          ',2026-09-21,2000.00,,2000.00,Pay\n'
          ',2026-09-22,,500.00,1500.00,Rent\n'
          ',2026-09-23,,40.00,1460.00,Kiosk\n',
        ),
        'staggered.csv',
      );
      final read = readRows(sheet, guessMapping(sheet));
      expect(read.rows.map((r) => r.amount), [200000, -50000, -4000]);
    });

    test('the only words in a file are the payee, even all the same', () {
      final sheet = readSheet(
        utf8Bytes(
          '2026-09-21,-500.00,Rent\n2026-09-22,-500.00,Rent\n'
          '2026-09-23,-500.00,Rent\n',
        ),
        'rent.csv',
      );
      final read = readRows(sheet, guessMapping(sheet));
      expect(read.rows.map((r) => r.payee), ['Rent', 'Rent', 'Rent']);
    });

    test('a status that differs by row is still not the payee', () {
      final sheet = readSheet(
        utf8Bytes(creditUnion.replaceFirst('Posted', 'Pending')),
        'history.csv',
      );
      final m = guessMapping(sheet);
      expect(m.roleOf(3), ColumnRole.payee);
      expect(m.roleOf(6), ColumnRole.ignore);
    });

    test('one role per column; amount and in/out exclude each other', () {
      var m = const ImportMapping(roles: {0: ColumnRole.date});
      m = m.withRole(1, ColumnRole.moneyIn).withRole(2, ColumnRole.moneyOut);
      m = m.withRole(3, ColumnRole.amount);
      expect(m.roles, {0: ColumnRole.date, 3: ColumnRole.amount});
      m = m.withRole(3, ColumnRole.date);
      expect(m.roles, {3: ColumnRole.date});
    });
  });

  group('saved mapping and keys', () {
    test('a file of the same shape fits; another does not', () {
      final sheet = readSheet(buildXls(tdbLike()), 's.xls');
      final m = guessMapping(sheet);
      final saved = SavedMapping.decode(
        SavedMapping(
          shape: fileShape(sheet, m),
          kind: FileKind.xls,
          mapping: m,
        ).encode(),
      )!;
      expect(saved.mapping, m);
      expect(mappingFits(sheet, saved), isTrue);
      final other = readSheet(
        utf8Bytes('Date,Amount\n2026-09-01,5\n'),
        'o.csv',
      );
      expect(mappingFits(other, saved), isFalse);
    });

    test('keys are stable and rows alike in one file get #2', () {
      final rows = [
        for (var i = 0; i < 2; i++)
          ImportRow(
            sourceRow: i,
            date: DateTime(2026, 9, 1),
            amount: -500,
            payee: 'Кофе',
          ),
      ];
      expect(importKeys(7, rows), [
        'a7|2026-09-01|-500|Кофе|',
        'a7|2026-09-01|-500|Кофе|#2',
      ]);
    });

    test("a key's day is the bank's date; a bank's own id has none", () {
      expect(importKeyDay('a7|2026-09-01|-500|Кофе|#2'), DateTime(2026, 9, 1));
      expect(
        importKeyDay('a7|2026-09-01T14:30:00.000|-500|9000'),
        DateTime(2026, 9, 1),
      );
      expect(importKeyDay('a7|id|20260901-0042'), isNull);
      expect(importKeyDay('not a key'), isNull);
      final parts = importKeyParts('a7|2026-09-01|-500|9000');
      expect(parts.account, 7);
      expect(parts.amount, -500);
      expect(importKeyParts('a7|id|x').account, 7);
      expect(importKeyParts('a7|id|x').amount, isNull);
    });
  });

  group('writing an import', () {
    late AppDatabase db;
    late int bank;
    late int groceries;
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      bank = await db.createAccount(name: 'Checking', type: AccountType.asset);
      groceries = await db.createCategory('Groceries');
    });
    tearDown(() => db.close());

    ImportRow row(int day, int amount, String payee, {int? balance}) =>
        ImportRow(
          sourceRow: day,
          date: DateTime(2026, 9, day),
          amount: amount,
          payee: payee,
          balance: balance,
        );

    Future<List<ImportPlanRow>> plan(List<ImportRow> rows, {int? into}) async =>
        (await db.planImport(
          into ?? bank,
          rows,
          importKeys(into ?? bank, rows),
        )).rows;

    test('new rows come in cleared; a typed row matches; a second import '
        'skips what the first brought', () async {
      // Typed by hand on the 2nd, the bank posts it on the 3rd.
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        payee: 'Nomin',
        counterAccountId: groceries,
        amount: -1250000,
      );
      // An earlier row for this payee sets the category new ones get.
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 8, 20),
        today: DateTime(2026, 9, 30),
        payee: 'Emart',
        counterAccountId: groceries,
        amount: -300000,
      );
      final rows = [
        row(3, -1250000, 'НОМИН POS'),
        row(4, -500000, 'Emart'),
        row(5, -25000, 'Fee'),
      ];
      final p = await plan(rows);
      expect(p.map((x) => x.fate), [
        ImportFate.match,
        ImportFate.add,
        ImportFate.add,
      ]);
      expect(p.first.match!.transactionId, typed);

      final record = await db.applyImport(
        accountId: bank,
        plan: p,
        uncategorizedNames: ['Not categorized'],
      );
      expect(record.added.length, 2);
      expect(record.madeCategory, isNotNull);
      // Emart isn't remembered: where it went last is no reason.
      expect(record.uncategorizedCount, 2);

      var data = await db.loadLedger();
      final bankRows = data.txns
          .where((t) => t.entries.any((e) => e.accountId == bank))
          .toList();
      expect(bankRows.length, 4);
      final emart = bankRows.firstWhere(
        (t) => t.payee == 'Emart' && t.date.day == 4,
      );
      expect(
        data
            .accounts[emart.entries
                .firstWhere((e) => e.accountId != bank)
                .accountId]!
            .name,
        'Not categorized',
      );
      final fee = bankRows.firstWhere((t) => t.payee == 'Fee');
      expect(
        data
            .accounts[fee.entries
                .firstWhere((e) => e.accountId != bank)
                .accountId]!
            .name,
        'Not categorized',
      );
      final typedRow = bankRows.firstWhere((t) => t.id == typed);
      expect(
        typedRow.entries.firstWhere((e) => e.accountId == bank).cleared,
        Cleared.cleared,
      );
      expect(typedRow.payee, 'Nomin'); // the user's words stay
      expect(typedRow.memo, 'НОМИН POS'); // and the bank's, as the memo

      // The same file again: everything is already in.
      final again = await plan(rows);
      expect(again.every((x) => x.fate == ImportFate.already), isTrue);

      // Undo takes it all back, so the file can come in again.
      await db.undoImport(record);
      data = await db.loadLedger();
      expect(
        data.txns
            .where((t) => t.entries.any((e) => e.accountId == bank))
            .length,
        2,
      );
      expect(
        data.txns
            .firstWhere((t) => t.id == typed)
            .entries
            .firstWhere((e) => e.accountId == bank)
            .cleared,
        Cleared.uncleared,
      );
      expect(data.accounts[record.madeCategory]!.deleted, isTrue);
      expect((await plan(rows)).map((x) => x.fate), [
        ImportFate.match,
        ImportFate.add,
        ImportFate.add,
      ]);

      // Redo brings it back as it was.
      await db.redoImport(record, bank);
      expect(
        (await plan(rows)).every((x) => x.fate == ImportFate.already),
        isTrue,
      );
      data = await db.loadLedger();
      expect(data.accounts[record.madeCategory]!.deleted, isFalse);
    });

    test("a row a bank's file has says so on the register; moved, it "
        "doesn't (#557)", () async {
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        payee: 'Nomin',
        counterAccountId: groceries,
        amount: -1250000,
      );
      final byHand = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 3),
        today: DateTime(2026, 9, 30),
        payee: 'Unitel',
        counterAccountId: groceries,
        amount: -30000,
      );
      final rows = [row(3, -1250000, 'НОМИН POS'), row(5, -25000, 'Fee')];
      await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      RegisterRow rowOf(LedgerData d, bool Function(RegisterRow) f) =>
          d.registerFor(bank).posted.firstWhere(f);

      var data = await db.loadLedger();
      final matched = rowOf(data, (r) => r.txnId == typed);
      expect(matched.inBankFile, isTrue);
      // The bank's day, not the typed one.
      expect(matched.bankDay, DateTime(2026, 9, 3));
      final fee = rowOf(data, (r) => r.payee == 'Fee');
      expect(fee.inBankFile, isTrue);
      expect(fee.madeHow, 'imported');
      expect(rowOf(data, (r) => r.txnId == byHand).inBankFile, isFalse);
      expect(
        data
            .registerAll()
            .posted
            .firstWhere((r) => r.txnId == typed)
            .inBankFile,
        isTrue,
      );

      // An amount changed after the match keeps the bank's.
      await db.editTransaction(
        transactionId: typed,
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        counterAccountId: groceries,
        amount: -1300000,
      );
      data = await db.loadLedger();
      expect(rowOf(data, (r) => r.txnId == typed).bankAmount, -1250000);

      // Moved to an account whose bank never had it: no mark there.
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      await db.moveToAccount(
        transactionId: typed,
        fromAccountId: bank,
        toAccountId: card,
      );
      data = await db.loadLedger();
      expect(data.registerFor(card).posted.single.inBankFile, isFalse);
    });

    test('All accounts keeps the bank on a transfer one side of which a '
        "bank's file has (#557)", () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      final moved = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        payee: '',
        counterAccountId: card,
        amount: -500000,
      );
      await db.applyImport(
        accountId: bank,
        plan: await plan([row(2, -500000, 'CARD PAYMENT')]),
        uncategorizedNames: ['Not categorized'],
      );
      final all = (await db.loadLedger()).registerAll().posted.firstWhere(
        (r) => r.txnId == moved,
      );
      // Shown from the card's side, still uncleared, with the bank's mark.
      expect(all.cleared, Cleared.uncleared);
      expect(all.inBankFile, isTrue);
    });

    test('undo of an import takes the mark off (#557)', () async {
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        payee: 'Nomin',
        counterAccountId: groceries,
        amount: -1250000,
      );
      final record = await db.applyImport(
        accountId: bank,
        plan: await plan([row(3, -1250000, 'НОМИН POS')]),
        uncategorizedNames: ['Not categorized'],
      );
      bool marked(LedgerData d) => d
          .registerFor(bank)
          .posted
          .firstWhere((r) => r.txnId == typed)
          .inBankFile;
      expect(marked(await db.loadLedger()), isTrue);
      await db.undoImport(record);
      expect(marked(await db.loadLedger()), isFalse);
    });

    group('a bill waiting for Confirm (#597)', () {
      late int giving;
      final today = DateTime(2026, 9, 10);

      /// Giving's monthly bill on the 16th, paid from Checking.
      Future<int> billOn16th() async {
        giving = await db.createCategory('Giving');
        await db.setCategoryPlan(
          giving,
          CategoryPlan(
            categoryId: giving,
            kind: PlanKind.byDate,
            amount: 50000000,
            start: DateTime(2026, 9, 1),
            due: DateTime(2026, 9, 16),
            everyMonths: 1,
            paidFrom: bank,
          ),
        );
        await db.ensurePlanBills(today);
        return (await db.loadLedger()).txns
            .singleWhere(
              (x) =>
                  x.planCategoryId == giving &&
                  x.scheduled &&
                  x.date == DateTime(2026, 9, 16),
            )
            .id;
      }

      Set<int> waiting(LedgerData d) => {
        for (final x in d.txns)
          if (x.scheduled && x.planCategoryId == giving) x.id,
      };

      test(
        'the bank\'s row of exactly its amount pays it: confirmed on the '
        'bank\'s day, cleared, no second row; Undo puts it back waiting',
        () async {
          final bill = await billOn16th();
          final before = waiting(await db.loadLedger());
          final rows = [row(20, -50000000, 'POS Purchase')];
          final p = await plan(rows);
          expect(p.single.fate, ImportFate.match);
          expect(p.single.match!.bill, isTrue);
          expect(p.single.match!.transactionId, bill);
          // Named by its category, as the window says it.
          expect(p.single.match!.payee, 'Giving');

          final record = await db.applyImport(
            accountId: bank,
            plan: p,
            uncategorizedNames: ['Not categorized'],
            today: DateTime(2026, 9, 21),
          );
          expect(record.added, isEmpty);
          expect(record.matched.single.confirmed, isTrue);
          var data = await db.loadLedger();
          final paid = data.txns.singleWhere((x) => x.id == bill);
          expect(paid.scheduled, isFalse);
          expect(paid.date, DateTime(2026, 9, 20));
          expect(
            paid.entries.firstWhere((e) => e.accountId == bank).cleared,
            Cleared.cleared,
          );
          expect(
            data.txns.where((x) => x.entries.any((e) => e.accountId == bank)),
            hasLength(waiting(data).length + 1),
          );
          // The same file again is already in.
          expect((await plan(rows)).single.fate, ImportFate.already);

          await db.undoImport(record);
          data = await db.loadLedger();
          final back = data.txns.singleWhere((x) => x.id == bill);
          expect(back.scheduled, isTrue);
          expect(back.date, DateTime(2026, 9, 16));
          expect(
            back.entries.firstWhere((e) => e.accountId == bank).cleared,
            Cleared.uncleared,
          );
          expect(waiting(data), before);
          expect((await plan(rows)).single.match!.bill, isTrue);

          await db.redoImport(record, bank);
          data = await db.loadLedger();
          expect(data.txns.singleWhere((x) => x.id == bill).scheduled, isFalse);
          expect((await plan(rows)).single.fate, ImportFate.already);
        },
      );

      test('a weekly bill the bank took five days late is its own week\'s, '
          'and the next week\'s is scheduled (#344)', () async {
        giving = await db.createCategory('Cleaning');
        await db.setCategoryPlan(
          giving,
          CategoryPlan(
            categoryId: giving,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: DateTime(2026, 9, 1),
            due: DateTime(2026, 9, 14),
            everyDays: 7,
            paidFrom: bank,
          ),
        );
        await db.ensurePlanBills(today);
        final record = await db.applyImport(
          accountId: bank,
          plan: await plan([row(19, -5000000, 'POS Purchase')]),
          uncategorizedNames: ['Not categorized'],
          today: DateTime(2026, 9, 19),
        );
        expect(record.matched.single.confirmed, isTrue);
        Future<List<DateTime>> coming() async => [
          for (final x in (await db.loadLedger()).txns)
            if (x.scheduled && x.planCategoryId == giving) x.date,
        ];
        expect(await coming(), [DateTime(2026, 9, 21)]);
        await db.undoImport(record);
        expect(await coming(), [DateTime(2026, 9, 14)]);
      });

      test('left waiting: a bill scheduled by hand, one whose payment was '
          'typed at another amount, and one when the bank row\'s payee is '
          'remembered for something else', () async {
        final bill = await billOn16th();
        // By hand: its row asks instead, as before.
        final cash = await db.createAccount(
          name: 'Cash',
          type: AccountType.asset,
          cash: true,
        );
        await db.postTransaction(
          date: DateTime(2026, 9, 18),
          payee: 'Internet',
          scheduled: true,
          lines: [
            (accountId: bank, amount: -1250000, cleared: Cleared.uncleared),
            (accountId: groceries, amount: 1250000, cleared: Cleared.uncleared),
          ],
        );
        expect(
          (await plan([row(19, -1250000, 'Номин ХХК')])).single.fate,
          ImportFate.add,
        );

        // An ATM withdrawal remembered as money moved to Cash.
        await db.rememberPayee(accountId: bank, payee: 'ATM', categoryId: cash);
        expect(
          (await plan([row(20, -50000000, 'ATM')])).single.fate,
          ImportFate.add,
        );
        expect(
          (await plan([row(20, -50000000, 'POS Purchase')]))
              .single
              .match!
              .transactionId,
          bill,
        );

        // Its payment typed, a little less: not paid twice.
        await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 17),
          today: DateTime(2026, 9, 17),
          payee: 'Church',
          counterAccountId: giving,
          amount: -49800000,
        );
        expect(
          (await plan([row(20, -50000000, 'POS Purchase')])).single.fate,
          ImportFate.add,
        );
      });

      test(
        'the oldest bill already due is paid before the next one ahead',
        () async {
          giving = await db.createCategory('Giving');
          await db.setCategoryPlan(
            giving,
            CategoryPlan(
              categoryId: giving,
              kind: PlanKind.byDate,
              amount: 5000000,
              start: DateTime(2026, 9, 1),
              due: DateTime(2026, 9, 9),
              everyDays: 7,
              paidFrom: bank,
            ),
          );
          await db.ensurePlanBills(DateTime(2026, 9, 1));
          await db.ensurePlanBills(DateTime(2026, 9, 14));
          final due = (await db.loadLedger()).txns
              .where((x) => x.planCategoryId == giving && x.scheduled)
              .map((x) => x.date)
              .toList();
          expect(
            due,
            containsAll([DateTime(2026, 9, 9), DateTime(2026, 9, 16)]),
          );
          // The 14th: five days after the 9th's, two before the 16th's.
          final p = await plan([row(14, -5000000, 'POS Purchase')]);
          expect(p.single.match!.date, DateTime(2026, 9, 9));
        },
      );

      test('a typed row of the amount wins; another amount, or a bank row '
          'too long after, leaves the bill waiting', () async {
        final bill = await billOn16th();
        final typed = await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 17),
          today: DateTime(2026, 9, 17),
          payee: 'Church',
          counterAccountId: giving,
          amount: -50000000,
        );
        final p = await plan([row(20, -50000000, 'POS Purchase')]);
        expect(p.single.match!.transactionId, typed);
        expect(p.single.match!.bill, isFalse);

        final other = await plan([row(20, -50000100, 'POS Purchase')]);
        expect(other.single.fate, ImportFate.add);
        // Eleven days after its date: not this bill.
        final late = await plan([row(27, -50000000, 'POS Purchase')]);
        expect(
          late.single.fate == ImportFate.match &&
              late.single.match!.transactionId == bill,
          isFalse,
        );
      });
    });

    test('each side of a transfer matches its own bank file', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 30),
        payee: 'To savings',
        counterAccountId: savings,
        amount: -50000000,
      );
      final out = [row(10, -50000000, 'Өөрийн нэр')];
      final pOut = await plan(out);
      expect(pOut.single.fate, ImportFate.match);
      await db.applyImport(
        accountId: bank,
        plan: pOut,
        uncategorizedNames: ['Not categorized'],
      );
      final inn = [row(10, 50000000, 'Өөрийн нэр')];
      final pIn = await plan(inn, into: savings);
      expect(pIn.single.fate, ImportFate.match);
      final r = await db.applyImport(
        accountId: savings,
        plan: pIn,
        uncategorizedNames: ['Not categorized'],
      );
      expect(r.added, isEmpty);
      expect((await plan(out)).single.fate, ImportFate.already);
      expect((await plan(inn, into: savings)).single.fate, ImportFate.already);
    });

    test('payee memory never sends a row to another account', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      // The owner's own name last went to the card, as a transfer.
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 8, 1),
        today: DateTime(2026, 9, 30),
        payee: 'Own name',
        counterAccountId: card,
        amount: -100000,
      );
      final rows = [row(20, -700000, 'Own name')];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      expect(r.uncategorizedCount, 1);
      final data = await db.loadLedger();
      final t = data.txns.firstWhere((t) => t.id == r.added.keys.single);
      expect(
        data
            .accounts[t.entries
                .firstWhere((e) => e.accountId != bank)
                .accountId]!
            .name,
        'Not categorized',
      );
    });

    test('an opening balance is never matched to a bank row', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 1),
        balance: 250000,
      );
      final p = await plan([row(2, 250000, 'Deposit')]);
      expect(p.single.fate, ImportFate.add);
    });

    test(
      'left-out rows and matches turned into rows are written as chosen',
      () async {
        await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 2),
          today: DateTime(2026, 9, 30),
          payee: 'Taxi',
          counterAccountId: groceries,
          amount: -1000000,
        );
        final rows = [row(3, -1000000, 'QPay'), row(4, -2000, 'Fee')];
        final p = await plan(rows);
        expect(p.first.fate, ImportFate.match);
        final r = await db.applyImport(
          accountId: bank,
          plan: [
            p[0].withFate(ImportFate.add),
            p[1].withFate(ImportFate.leftOut),
          ],
          uncategorizedNames: ['Not categorized'],
        );
        expect(r.added.length, 1);
        expect(r.matched, isEmpty);
        final again = await plan(rows);
        expect(again[0].fate, ImportFate.already);
        expect(again[1].fate, ImportFate.add);
      },
    );

    test('the plan names typed rows the file lacks, and earlier imports '
        'in the same days', () async {
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 5),
        today: DateTime(2026, 9, 30),
        payee: 'Nomin',
        counterAccountId: groceries,
        amount: -1200000,
      );
      final first = [row(3, -1000, 'A'), row(8, -2000, 'B')];
      await db.applyImport(
        accountId: bank,
        plan: await plan(first),
        uncategorizedNames: ['Not categorized'],
      );
      // The same days again in another form (different keys), and two rows
      // the first file didn't have.
      final second = [
        row(2, -500, 'C'),
        row(3, -1000, 'A POS'),
        row(8, -2000, 'B POS'),
        row(9, -700, 'D'),
      ];
      final p = await db.planImport(bank, second, importKeys(bank, second));
      expect(p.rows.map((x) => x.fate), [
        ImportFate.add,
        ImportFate.leftOut,
        ImportFate.leftOut,
        ImportFate.add,
      ]);
      expect(p.rows.map((x) => x.repeat), [false, true, true, false]);
      expect(p.importedBefore, 2);
      expect(p.unmatched.single.payee, 'Nomin');
      expect(p.unmatched.single.amount, -1200000);
    });

    test(
      'importing the same file again is not another file\'s overlap',
      () async {
        final first = [row(3, -1000, 'A'), row(8, -2000, 'B')];
        await db.applyImport(
          accountId: bank,
          plan: await plan(first),
          uncategorizedNames: ['Not categorized'],
        );
        final again = [...first, row(5, -700, 'C')];
        final p = await db.planImport(bank, again, importKeys(bank, again));
        expect(p.rows.where((x) => x.fate == ImportFate.add), hasLength(1));
        expect(p.importedBefore, 0);
      },
    );

    test('rows a reconciled opening balance holds are skipped', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 5),
        balance: 500000,
      );
      await db.reconcile(
        accountId: bank,
        statementDate: DateTime(2026, 9, 5),
        today: DateTime(2026, 9, 30),
        balance: 500000,
      );
      final rows = [
        row(4, -1000, 'Before'),
        row(5, -2000, 'Its day'),
        row(6, -3000, 'After'),
      ];
      final p = await db.planImport(bank, rows, importKeys(bank, rows));
      expect(p.opening!.locked, isTrue);
      expect(p.rows.map((x) => x.fate), [
        ImportFate.leftOut,
        ImportFate.leftOut,
        ImportFate.add,
      ]);
      expect(p.rows.map((x) => x.held), [true, true, false]);
      // Only the row after it is in the file's dates to look at.
      expect(p.firstDay, DateTime(2026, 9, 6));
      expect(p.lastDay, DateTime(2026, 9, 6));
      final r = await db.applyImport(
        accountId: bank,
        plan: p.rows,
        uncategorizedNames: ['Not categorized'],
      );
      expect(r.added.length, 1);
    });

    test('an opening balance moved earlier still holds rows up to the day it '
        'was true for', () async {
      final opening = await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 3),
        balance: 500000,
      );
      await db.setPreference(
        openingAsOfKey(bank),
        openingAsOfValue(opening, DateTime(2026, 9, 7)),
      );
      await db.reconcile(
        accountId: bank,
        statementDate: DateTime(2026, 9, 3),
        today: DateTime(2026, 9, 30),
        balance: 500000,
      );
      final rows = [row(5, -1000, 'Held'), row(8, -2000, 'After')];
      final p = await db.planImport(bank, rows, importKeys(bank, rows));
      expect(p.rows.map((x) => x.held), [true, false]);
    });

    test('a repeat is one imported row for one bank row, and can be brought '
        'in; one deleted here comes in again (#664)', () async {
      final first = [row(3, -1000, 'Coffee'), row(4, -2500, 'Lunch')];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(first),
        uncategorizedNames: ['Not categorized'],
      );
      await db.softDelete(r.added.keys.last);
      // Another kind of file: two coffees that day now, and the lunch the
      // user deleted.
      final second = [
        row(3, -1000, 'COFFEE 1'),
        row(3, -1000, 'COFFEE 2'),
        row(4, -2500, 'LUNCH'),
      ];
      final p = await plan(second);
      // The lunch deleted here isn't a repeat: it comes in again.
      expect(p.map((x) => x.repeat), [true, false, false]);
      expect(p[2].fate, ImportFate.add);
      expect(p[1].fate, ImportFate.add);
      // Two things at one price on one day, one of them in already: the
      // one of the same name is the repeat, wherever it sits in the file.
      final named = await plan([
        row(3, -1000, 'Tea'),
        row(3, -1000, 'Coffee Co'),
      ]);
      expect(named.map((x) => x.repeat), [false, true]);
      // The same file as before is known by its keys, never as a repeat;
      // the lunch deleted here comes in again (#664).
      expect((await plan(first)).map((x) => x.fate), [
        ImportFate.already,
        ImportFate.add,
      ]);
      final back = p[0].withFate(ImportFate.add);
      expect(back.repeat, isTrue);
      final again = await db.applyImport(
        accountId: bank,
        plan: [back, p[1], p[2]],
        uncategorizedNames: ['Not categorized'],
      );
      expect(again.added.length, 3);
    });

    test('a new account started from its file: the opening balance and the '
        'rows are one write, one undo, one redo', () async {
      final fresh = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      final rows = [row(3, -1000, 'Kiosk'), row(8, 25000, 'Pay')];
      final r = await db.applyImport(
        accountId: fresh,
        plan: await plan(rows, into: fresh),
        uncategorizedNames: ['Not categorized'],
        start: (date: DateTime(2026, 9, 2), amount: 50000, asOf: null),
      );
      Future<int> balance() async => (await db.loadLedger()).txns
          .expand((t) => t.entries)
          .where((e) => e.accountId == fresh)
          .fold<int>(0, (s, e) => s + e.amount);
      expect(r.openingId, isNotNull);
      expect(await balance(), 74000);
      final opening = await db.snapshot(r.openingId!);
      expect(opening.header.date, '2026-09-02');
      await db.undoImport(r);
      expect(await balance(), 0);
      await db.redoImport(r, fresh);
      expect(await balance(), 74000);
      // The same file again: nothing new, and no second opening balance.
      expect(
        (await plan(rows, into: fresh)).map((p) => p.fate),
        everyElement(ImportFate.already),
      );
    });

    test('a new account started from a balance typed today, from a file that '
        'ends before today: a later file’s row from between the two days is '
        'in that balance, never counted twice (#751)', () async {
      final fresh = await db.createAccount(
        name: 'Checking',
        type: AccountType.asset,
      );
      Future<int> balance() async => (await db.loadLedger()).txns
          .expand((t) => t.entries)
          .where((e) => e.accountId == fresh)
          .fold<int>(0, (s, e) => s + e.amount);
      final today = DateTime(2026, 9, 12);
      // The bank shows 1,000.00 today, after a charge on the 10th that the
      // first file, downloaded earlier, doesn't hold.
      final first = [row(3, -1000, 'Kiosk'), row(8, 25000, 'Pay')];
      final plan1 = await db.planImport(fresh, first, importKeys(fresh, first));
      final start = importStart(
        read: ReadResult(rows: first, skipped: const []),
        plan: plan1,
        cut: null,
        owed: false,
        typed: 100000,
        today: today,
      )!;
      expect(start.date, DateTime(2026, 9, 2));
      expect(start.asOf, today);
      final r1 = await db.applyImport(
        accountId: fresh,
        plan: plan1.rows,
        uncategorizedNames: ['Not categorized'],
        start: (date: start.date, amount: start.amount, asOf: start.asOf),
        today: today,
      );
      expect(await balance(), 100000);

      // The next file holds the charge: it's one the balance typed counted.
      final second = [...first, row(10, -2000, 'Shop')];
      final plan2 = await db.planImport(
        fresh,
        second,
        importKeys(fresh, second),
      );
      expect(plan2.rows.map((p) => p.fate), [
        ImportFate.already,
        ImportFate.already,
        ImportFate.add,
      ]);
      expect(plan2.opening!.asOf, today);
      expect(plan2.opening!.given, 100000);
      final held = heldByOpening(plan2)!;
      expect(held.rows.single.row.payee, 'Shop');
      final r2 = await db.applyImport(
        accountId: fresh,
        plan: plan2.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: (date: held.date, amount: held.amount),
        today: today,
      );
      expect(await balance(), 100000);

      // Undone, each import takes back what it kept; redone, puts it back.
      await db.undoImport(r2);
      expect(await balance(), 100000);
      await db.undoImport(r1);
      expect(await balance(), 0);
      expect(await db.preference(openingAsOfKey(fresh)), isNull);
      await db.redoImport(r1, fresh);
      expect(await balance(), 100000);
      expect(
        await db.preference(openingAsOfKey(fresh)),
        openingAsOfValue(r1.openingId!, today),
      );
    });

    test('a typed start keeps today as its day, and keeps none with no day '
        'or nothing typed (#751)', () async {
      final rows = [row(3, -1000, 'Kiosk')];
      final read = ReadResult(rows: rows, skipped: const []);
      final fresh = await db.createAccount(
        name: 'Checking',
        type: AccountType.asset,
      );
      final plan = await db.planImport(fresh, rows, importKeys(fresh, rows));
      ImportStart? at(DateTime? today) => importStart(
        read: read,
        plan: plan,
        cut: null,
        owed: false,
        typed: 5000,
        today: today,
      );
      // Today is after the day before the first row: kept.
      expect(at(DateTime(2026, 9, 3))!.asOf, DateTime(2026, 9, 3));
      // No day given, or nothing typed: nothing kept.
      expect(at(null)!.asOf, isNull);
      expect(
        importStart(
          read: read,
          plan: plan,
          cut: null,
          owed: false,
          today: DateTime(2026, 9, 12),
        )!.asOf,
        isNull,
      );
    });

    test('a typed start that works back to zero still keeps its day, so a '
        'later file’s row from between counts once (#751)', () async {
      final fresh = await db.createAccount(
        name: 'Checking',
        type: AccountType.asset,
      );
      Future<int> balance() async => (await db.loadLedger()).txns
          .expand((t) => t.entries)
          .where((e) => e.accountId == fresh)
          .fold<int>(0, (s, e) => s + e.amount);
      final today = DateTime(2026, 9, 12);
      // 20.00 before the file, a deposit of 30.00 in it, and a charge of
      // 20.00 after it that the bank's 30.00 today already counts.
      final first = [row(3, 3000, 'Pay')];
      final plan1 = await db.planImport(fresh, first, importKeys(fresh, first));
      final start = importStart(
        read: ReadResult(rows: first, skipped: const []),
        plan: plan1,
        cut: null,
        owed: false,
        typed: 3000,
        today: today,
      )!;
      expect(start.amount, 0);
      final r1 = await db.applyImport(
        accountId: fresh,
        plan: plan1.rows,
        uncategorizedNames: ['Not categorized'],
        start: (date: start.date, amount: start.amount, asOf: start.asOf),
        today: today,
      );
      expect(r1.openingId, isNotNull);
      final second = [...first, row(10, -2000, 'Shop')];
      final plan2 = await db.planImport(
        fresh,
        second,
        importKeys(fresh, second),
      );
      final held = heldByOpening(plan2)!;
      await db.applyImport(
        accountId: fresh,
        plan: plan2.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: (date: held.date, amount: held.amount),
        today: today,
      );
      expect(await balance(), 3000);
    });

    /// What each row an import added was filed under, by payee.
    Future<Map<String, int>> filed(ImportRecord r, int account) async => {
      for (final t in (await db.loadLedger()).txns)
        if (r.added.containsKey(t.id))
          t.payee ?? '': t.entries
              .firstWhere((e) => e.accountId != account)
              .accountId,
    };

    Future<ImportRecord> bring(List<ImportRow> rows, {int? into}) async =>
        db.applyImport(
          accountId: into ?? bank,
          plan: await plan(rows, into: into),
          uncategorizedNames: ['Not categorized'],
        );

    test('a remembered payee goes where the person said, whatever the bank '
        'adds after the name; the longest words win, then the later', () async {
      final dining = await db.createCategory('Dining out');
      // Filed under Groceries last time; the rule says Dining out.
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 1),
        today: DateTime(2026, 9, 30),
        payee: 'Corner Cafe 0901',
        counterAccountId: groceries,
        amount: -500,
      );
      await db.addPayeeRule(
        name: 'Corner',
        anywhere: false,
        categoryId: groceries,
        accountIds: {bank},
      );
      await db.addPayeeRule(
        name: 'Corner Cafe',
        anywhere: false,
        categoryId: dining,
        accountIds: {bank},
      );
      var by = await filed(
        await bring([
          row(15, -700, 'CORNER CAFE 0915'),
          row(16, -900, 'Bus'),
          row(17, -200, 'Corner shop'),
        ]),
        bank,
      );
      expect(by['CORNER CAFE 0915'], dining);
      expect(by['Corner shop'], groceries);
      expect(by['Bus'], isNot(dining));
      // Two with the same words: the later decision counts.
      for (final (id, category, at) in [(1, groceries, 10), (2, dining, 20)]) {
        await db.putPayeeRule(
          PayeeRuleInfo(
            id: id,
            spellings: const [PayeeSpelling(PayeeMatch.starts, 'Bus')],
            categoryId: category,
            accountIds: {bank},
            createdAt: at,
          ),
        );
      }
      by = await filed(await bring([row(18, -900, 'Bus 18')]), bank);
      expect(by['Bus 18'], dining);
      // The setting an older build kept still reads, for the upgrade.
      final kept = PayeeRule.decode(
        PayeeRule.encode([
          const PayeeRule('corner', 1, name: 'Corner'),
          const PayeeRule('nomin', 2, payId: 7),
        ]),
      );
      expect(kept.map((r) => r.name), ['Corner', null]);
      expect(kept.last.payId, 7);
    });

    test('words anywhere catch a payee in the middle of the bank’s text, '
        'and in its description', () async {
      final rule = await db.addPayeeRule(
        name: 'Номин',
        anywhere: true,
        categoryId: groceries,
        accountIds: {bank},
      );
      var by = await filed(
        await bring([
          row(3, -1000, 'POS 12345678: НОМИН'),
          ImportRow(
            sourceRow: 4,
            date: DateTime(2026, 9, 4),
            amount: -2000,
            payee: 'QPay',
            memo: 'QPAY*Номин 0412',
          ),
          row(5, -300, 'Nomin'),
        ]),
        bank,
      );
      expect(by['POS 12345678: НОМИН'], groceries);
      expect(by['QPay'], groceries);
      // Another spelling is another payee.
      expect(by['Nomin'], isNot(groceries));
      // At the start of the payee, the description isn't looked at.
      await db.putPayeeRule(
        rule.copyWith(spellings: [PayeeSpelling(PayeeMatch.starts, rule.name)]),
      );
      by = await filed(
        await bring([
          ImportRow(
            sourceRow: 6,
            date: DateTime(2026, 9, 6),
            amount: -2000,
            payee: 'Kiosk',
            memo: 'QPAY*Номин 0413',
          ),
          row(7, -400, 'номин маркет'),
        ]),
        bank,
      );
      expect(by['Kiosk'], isNot(groceries));
      expect(by['номин маркет'], groceries);
    });

    test(
      'a payee that is money moved to another account brings its rows '
      'in as transfers, and that account\'s file then matches them (#117)',
      () async {
        final savings = await db.createAccount(
          name: 'Savings',
          type: AccountType.asset,
        );
        await db.addPayeeRule(
          name: 'TO SAVINGS',
          anywhere: true,
          categoryId: savings,
          accountIds: {bank},
        );
        await bring([row(3, -500000, 'TO SAVINGS 0042')]);
        var data = await db.loadLedger();
        final out = data.registerFor(bank).posted.single;
        expect(out.kind, RowKind.transfer);
        expect(out.cleared, Cleared.cleared);
        // The row names the account; the bank's words stay in the memo.
        expect(out.memo, contains('TO SAVINGS 0042'));
        final inSavings = data.registerFor(savings).posted.single;
        expect(inSavings.amount, 500000);
        expect(inSavings.cleared, Cleared.uncleared);
        // Savings' own file a day later: the same money, matched, not added.
        final p = await plan([row(4, 500000, 'FROM CHECKING')], into: savings);
        expect(p.single.fate, ImportFate.match);
        await db.applyImport(
          accountId: savings,
          plan: p,
          uncategorizedNames: ['Not categorized'],
        );
        data = await db.loadLedger();
        expect(
          data.registerFor(savings).posted.single.cleared,
          Cleared.cleared,
        );
      },
    );

    test(
      'a transfer payee joins the other account\'s row already in Not '
      'categorized, instead of a second copy; undo and redo (#117)',
      () async {
        final savings = await db.createAccount(
          name: 'Savings',
          type: AccountType.asset,
        );
        // Savings' file first: nothing says what it is.
        await bring([row(10, 200000, 'FROM CHECKING')], into: savings);
        var data = await db.loadLedger();
        final holding = data.accounts.values
            .firstWhere((a) => a.name == 'Not categorized')
            .id;
        expect(data.registerFor(savings).posted.single.categoryId, holding);
        await db.addPayeeRule(
          name: 'TO SAVINGS',
          anywhere: true,
          categoryId: savings,
          accountIds: {bank},
        );
        final rows = [
          row(11, -200000, 'TO SAVINGS 0042'),
          row(12, -900, 'Fee'),
        ];
        final record = await bring(rows);
        expect(record.joined, hasLength(1));
        expect(record.added, hasLength(1));
        data = await db.loadLedger();
        final there = data.registerFor(savings).posted.single;
        expect(there.kind, RowKind.transfer);
        final here = data
            .registerFor(bank)
            .posted
            .where((r) => r.kind == RowKind.transfer)
            .single;
        expect(here.txnId, there.txnId);
        expect(here.amount, -200000);
        expect(here.cleared, Cleared.cleared);
        // The same file again: both rows are already in.
        expect((await plan(rows)).map((x) => x.fate), [
          ImportFate.already,
          ImportFate.already,
        ]);

        await db.undoImport(record);
        data = await db.loadLedger();
        expect(data.registerFor(bank).posted, isEmpty);
        final back = data.registerFor(savings).posted.single;
        expect(back.categoryId, holding);
        expect(back.amount, 200000);

        await db.redoImport(record, bank);
        data = await db.loadLedger();
        expect(data.registerFor(savings).posted.single.kind, RowKind.transfer);
        expect(data.registerFor(bank).posted, hasLength(2));
      },
    );

    test(
      'filing a transfer payee\'s waiting rows joins the other '
      'account\'s own row, not a second copy; undo puts both back (#117)',
      () async {
        final savings = await db.createAccount(
          name: 'Savings',
          type: AccountType.asset,
        );
        // Both files in before the payee: each side waits in Not categorized.
        await bring([row(10, 200000, 'FROM CHECKING')], into: savings);
        final mine = await bring([
          row(11, -200000, 'TO SAVINGS'),
          row(12, -300, 'TO SAVINGS'),
        ]);
        var data = await db.loadLedger();
        final holding = data.accounts.values
            .firstWhere((a) => a.name == 'Not categorized')
            .id;
        final f = await db.fileAsTransfers(
          transactionIds: mine.added.keys.toList(),
          accountId: bank,
          toAccountId: savings,
          holdingId: holding,
        );
        expect(f.joined, hasLength(1));
        expect(f.moved, hasLength(1));
        data = await db.loadLedger();
        final there = data.registerFor(savings).posted;
        // 200,000 once, cleared by its bank; 300 waits for Savings' file.
        expect(there.map((r) => (r.amount, r.kind, r.cleared)), {
          (200000, RowKind.transfer, Cleared.cleared),
          (300, RowKind.transfer, Cleared.uncleared),
        });
        final joined = there.firstWhere((r) => r.amount == 200000);
        expect(joined.memo, contains('FROM CHECKING'));
        // Savings' file again: its row is in, not brought a second time.
        expect(
          (await plan([
            row(10, 200000, 'FROM CHECKING'),
          ], into: savings)).single.fate,
          ImportFate.already,
        );

        await db.unfileTransfers(f, bank);
        data = await db.loadLedger();
        expect(
          data.registerFor(savings).posted.map((r) => (r.amount, r.categoryId)),
          [(200000, holding)],
        );
        expect(data.registerFor(bank).posted.map((r) => r.categoryId).toSet(), {
          holding,
        });
        expect(
          (await plan([
            row(10, 200000, 'FROM CHECKING'),
          ], into: savings)).single.fate,
          ImportFate.already,
        );
      },
    );

    test('a row made a transfer in its editor joins the other account\'s '
        'own row in Not categorized, not a second copy; undo and redo '
        '(#655)', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      // The card's file first: the payment waits in Not categorized.
      await bring([row(10, 200000, 'PAYMENT RECEIVED')], into: card);
      final mine = await bring([row(11, -200000, 'CARD PAYMENT')]);
      var data = await db.loadLedger();
      final holding = data.accounts.values
          .firstWhere((a) => a.name == 'Not categorized')
          .id;
      final id = mine.added.keys.single;
      final before = await db.snapshot(id);
      // As the editor saves it: the edit, then the join, in one write.
      final join = await db.transaction(() async {
        await db.editTransaction(
          transactionId: id,
          accountId: bank,
          date: DateTime(2026, 9, 11),
          today: DateTime(2026, 9, 16),
          counterAccountId: card,
        );
        return db.joinTransferSide(
          transactionId: id,
          toAccountId: card,
          holdingIds: {holding},
        );
      });
      expect(join, isNotNull);
      final after = await db.snapshot(id);
      data = await db.loadLedger();
      // 200,000 once on the card, cleared by its bank, the bank's words kept.
      final there = data.registerFor(card).posted.single;
      expect(
        (there.txnId, there.kind, there.cleared),
        (id, RowKind.transfer, Cleared.cleared),
      );
      expect(there.memo, contains('PAYMENT RECEIVED'));
      // The card's file again: its row is in, not brought a second time.
      expect(
        (await plan([
          row(10, 200000, 'PAYMENT RECEIVED'),
        ], into: card)).single.fate,
        ImportFate.already,
      );

      // Undo, as the screen does: the join, then the edit.
      await db.transaction(() async {
        await db.undoTransferJoin(join!);
        await db.restoreSnapshot(before);
      });
      data = await db.loadLedger();
      expect(
        data.registerFor(card).posted.map((r) => (r.amount, r.categoryId)),
        [(200000, holding)],
      );
      expect(data.registerFor(bank).posted.single.categoryId, holding);
      expect(
        (await plan([
          row(10, 200000, 'PAYMENT RECEIVED'),
        ], into: card)).single.fate,
        ImportFate.already,
      );
      expect(
        (await plan([row(11, -200000, 'CARD PAYMENT')])).single.fate,
        ImportFate.already,
      );

      // Redo: the edit, then the join.
      await db.transaction(() async {
        await db.restoreSnapshot(after);
        await db.redoTransferJoin(join!);
      });
      data = await db.loadLedger();
      expect(data.registerFor(card).posted.map((r) => (r.txnId, r.cleared)), [
        (id, Cleared.cleared),
      ]);

      // Undone, then the card's row changed (its key gone): redo leaves it.
      await db.transaction(() async {
        await db.undoTransferJoin(join!);
        await db.restoreSnapshot(before);
      });
      await db.customStatement(
        'UPDATE entries SET import_key = NULL WHERE id = ${join!.bankEntryId}',
      );
      await expectLater(
        db.transaction(() async {
          await db.restoreSnapshot(after);
          await db.redoTransferJoin(join);
        }),
        throwsA(isA<LockedException>()),
      );
      expect(
        (await db.loadLedger())
            .registerFor(card)
            .posted
            .map((r) => r.categoryId),
        [holding],
      );
    });

    test('a joined transfer edited back to a category leaves the other '
        "account's bank row there, its own row in Not categorized; undo and "
        'redo (#659)', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      await bring([row(10, 200000, 'PAYMENT RECEIVED')], into: card);
      final mine = await bring([row(11, -200000, 'CARD PAYMENT')]);
      var data = await db.loadLedger();
      final holding = data.accounts.values
          .firstWhere((a) => a.name == 'Not categorized')
          .id;
      final groceries = await db.createCategory('Groceries');
      final id = mine.added.keys.single;
      await db.transaction(() async {
        await db.editTransaction(
          transactionId: id,
          accountId: bank,
          date: DateTime(2026, 9, 11),
          today: DateTime(2026, 9, 16),
          counterAccountId: card,
        );
        await db.joinTransferSide(
          transactionId: id,
          toAccountId: card,
          holdingIds: {holding},
        );
      });
      expect((await db.loadLedger()).registerFor(card).posted.single.txnId, id);

      // As the editor saves it: the bank's side kept, then the edit.
      final before = await db.snapshot(id);
      final kept = await db.transaction(() async {
        final k = await db.keepBankSide(
          transactionId: id,
          accountId: bank,
          counterAccountId: groceries,
        );
        await db.editTransaction(
          transactionId: id,
          accountId: bank,
          date: DateTime(2026, 9, 11),
          today: DateTime(2026, 9, 16),
          counterAccountId: groceries,
        );
        return k;
      });
      expect(kept, isNotNull);
      expect(kept!.madeCategory, isNull);
      final after = await db.snapshot(id);
      data = await db.loadLedger();
      // The card still has its ₮2,000, cleared, a row of its own.
      final there = data.registerFor(card).posted.single;
      expect(
        (there.txnId, there.amount, there.cleared, there.categoryId),
        (kept.transactionId, 200000, Cleared.cleared, holding),
      );
      expect(there.inBankFile, isTrue);
      // The row the card's file brought, back as it was: its own words.
      expect(there.payee, 'PAYMENT RECEIVED');
      expect(data.registerFor(bank).posted.single.categoryId, groceries);
      expect(
        (await plan([
          row(10, 200000, 'PAYMENT RECEIVED'),
        ], into: card)).single.fate,
        ImportFate.already,
      );

      // Undo, as the screen does: the kept row, then the edit.
      await db.transaction(() async {
        await db.undoKeepBankSide(kept);
        await db.restoreSnapshot(before);
      });
      data = await db.loadLedger();
      expect(data.registerFor(card).posted.map((r) => (r.txnId, r.cleared)), [
        (id, Cleared.cleared),
      ]);
      expect(data.registerFor(card).posted.single.inBankFile, isTrue);

      // Redo: the edit, then the kept row.
      await db.transaction(() async {
        await db.restoreSnapshot(after);
        await db.redoKeepBankSide(kept);
      });
      data = await db.loadLedger();
      expect(
        data.registerFor(card).posted.map((r) => (r.txnId, r.inBankFile)),
        [(kept.transactionId, true)],
      );
      expect(data.registerFor(bank).posted.single.categoryId, groceries);

      // A statement holds the card's row since: undo leaves it, and the
      // card still has the money once.
      await (db.update(db.entries)..where((e) => e.id.equals(kept.entryId)))
          .write(const EntriesCompanion(cleared: Value(Cleared.reconciled)));
      await expectLater(
        db.transaction(() async {
          await db.undoKeepBankSide(kept);
          await db.restoreSnapshot(before);
        }),
        throwsA(isA<LockedException>()),
      );
      expect(
        (await db.loadLedger()).registerFor(card).posted.map((r) => r.txnId),
        [kept.transactionId],
      );
    });

    test('a joined transfer whose bank row is not found is kept as a new '
        "row in that budget's Not categorized, made if there is none; undo "
        'takes both away (#659)', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      final mine = await bring([row(11, -200000, 'CARD PAYMENT')]);
      final id = mine.added.keys.single;
      final groceries = await db.createCategory('Groceries');
      // A transfer whose card side holds a bank key with no row behind it
      // (a typed row the bank matched).
      await db.editTransaction(
        transactionId: id,
        accountId: bank,
        date: DateTime(2026, 9, 11),
        today: DateTime(2026, 9, 16),
        counterAccountId: card,
      );
      final side = (await db.snapshot(id)).entries
          .firstWhere((e) => e.accountId == card);
      await (db.update(db.entries)..where((e) => e.id.equals(side.id))).write(
        const EntriesCompanion(
          importKey: Value('typed-and-matched'),
          cleared: Value(Cleared.cleared),
        ),
      );
      // No Not categorized at all.
      for (final a in (await db.loadLedger()).accounts.values) {
        if (a.name == 'Not categorized') await db.deleteEmptyAccount(a.id);
      }
      final before = await db.snapshot(id);
      final kept = (await db.transaction(() async {
        final k = await db.keepBankSide(
          transactionId: id,
          accountId: bank,
          counterAccountId: groceries,
        );
        await db.editTransaction(
          transactionId: id,
          accountId: bank,
          date: DateTime(2026, 9, 11),
          today: DateTime(2026, 9, 16),
          counterAccountId: groceries,
        );
        return k;
      }))!;
      expect(kept.madeCategory, isNotNull);
      var data = await db.loadLedger();
      final there = data.registerFor(card).posted.single;
      expect(
        (there.amount, there.cleared, there.categoryId, there.inBankFile),
        (200000, Cleared.cleared, kept.madeCategory, true),
      );
      await db.transaction(() async {
        await db.undoKeepBankSide(kept);
        await db.restoreSnapshot(before);
        expect(await db.deleteEmptyAccount(kept.madeCategory!), isTrue);
      });
      data = await db.loadLedger();
      expect(data.registerFor(card).posted.map((r) => (r.txnId, r.cleared)), [
        (id, Cleared.cleared),
      ]);
      expect(
        data.accounts.values.where(
          (a) => a.name == 'Not categorized' && !a.deleted,
        ),
        isEmpty,
      );
    });

    test('a transfer whose other side no bank file brought is edited as '
        'before: nothing kept (#659)', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      final mine = await bring([row(11, -200000, 'CARD PAYMENT')]);
      final id = mine.added.keys.single;
      await db.editTransaction(
        transactionId: id,
        accountId: bank,
        date: DateTime(2026, 9, 11),
        today: DateTime(2026, 9, 16),
        counterAccountId: card,
      );
      final groceries = await db.createCategory('Groceries');
      expect(
        await db.keepBankSide(
          transactionId: id,
          accountId: bank,
          counterAccountId: groceries,
        ),
        isNull,
      );
    });

    test('a row made a transfer in its editor with no copy waiting on the '
        'other account stays a plain transfer (#655)', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      // Two of one amount there: not guessed between.
      await bring([
        row(9, 200000, 'PAYMENT RECEIVED'),
        row(12, 200000, 'REFUND'),
      ], into: card);
      final mine = await bring([row(11, -200000, 'CARD PAYMENT')]);
      final data = await db.loadLedger();
      final holding = data.accounts.values
          .firstWhere((a) => a.name == 'Not categorized')
          .id;
      final id = mine.added.keys.single;
      await db.editTransaction(
        transactionId: id,
        accountId: bank,
        date: DateTime(2026, 9, 11),
        today: DateTime(2026, 9, 16),
        counterAccountId: card,
      );
      expect(
        await db.joinTransferSide(
          transactionId: id,
          toAccountId: card,
          holdingIds: {holding},
        ),
        isNull,
      );
      expect((await db.loadLedger()).registerFor(card).posted, hasLength(3));
    });

    test('two rows of one amount in the other account are not guessed '
        'between: the transfer is made apart (#117)', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      await bring([
        row(9, 500000, 'FROM CHECKING'),
        row(12, 500000, 'FROM AUNT'),
      ], into: savings);
      await db.addPayeeRule(
        name: 'TO SAVINGS',
        anywhere: true,
        categoryId: savings,
        accountIds: {bank},
      );
      final record = await bring([row(10, -500000, 'TO SAVINGS')]);
      expect(record.joined, isEmpty);
      expect(record.added, hasLength(1));
    });

    test('undo leaves a transfer side its bank has matched since; a '
        'reconciled row is never filed as a transfer (#117)', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      final record = await bring([row(3, -700, 'TO SAVINGS')]);
      final id = record.added.keys.single;
      final previous = await db.setCategoryMany(
        transactionIds: [id],
        accountId: bank,
        categoryId: savings,
      );
      // Savings' file matches the side the filing made.
      final p = await plan([row(4, 700, 'FROM CHECKING')], into: savings);
      expect(p.single.fate, ImportFate.match);
      await db.applyImport(
        accountId: savings,
        plan: p,
        uncategorizedNames: ['Not categorized'],
      );
      expect(await db.restoreCategories(previous, bank), isEmpty);
      var data = await db.loadLedger();
      expect(data.registerFor(savings).posted.single.cleared, Cleared.cleared);

      // A reconciled row in Not categorized stays where it is.
      final other = await bring([row(20, -900, 'TO SAVINGS')]);
      final otherId = other.added.keys.single;
      data = await db.loadLedger();
      final e = data
          .registerFor(bank)
          .posted
          .firstWhere((r) => r.txnId == otherId)
          .entryId;
      await db.customStatement(
        'UPDATE entries SET cleared = ${Cleared.reconciled.index} '
        'WHERE id = $e',
      );
      expect(
        await db.setCategoryMany(
          transactionIds: [otherId],
          accountId: bank,
          categoryId: savings,
        ),
        isEmpty,
      );
    });

    test('the other account\'s row already filed under a category is left, '
        'and said as maybe the same money (#516)', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      final record0 = await bring([
        row(9, 500000, 'FROM CHECKING'),
      ], into: savings);
      await db.setCategoryMany(
        transactionIds: record0.added.keys,
        accountId: savings,
        categoryId: groceries,
      );
      await db.addPayeeRule(
        name: 'TO SAVINGS',
        anywhere: true,
        categoryId: savings,
        accountIds: {bank},
      );
      final record = await bring([row(10, -500000, 'TO SAVINGS')]);
      expect(record.joined, isEmpty);
      expect(record.added, hasLength(1));
      final doubt = record.doubts.single;
      expect(doubt.accountId, savings);
      expect(doubt.transactionId, record0.added.keys.single);
      expect(doubt.category, 'Groceries');
      expect(doubt.amount, 500000);
      // Still where the person filed it.
      final data = await db.loadLedger();
      expect(
        data
            .registerFor(savings)
            .posted
            .where((r) => r.categoryId == groceries),
        hasLength(1),
      );
    });

    test('rows filed as a transfer, and back (#117)', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      final record = await bring([row(3, -700, 'TO SAVINGS')]);
      final id = record.added.keys.single;
      final previous = await db.setCategoryMany(
        transactionIds: [id],
        accountId: bank,
        categoryId: savings,
      );
      var data = await db.loadLedger();
      expect(data.registerFor(bank).posted.single.kind, RowKind.transfer);
      expect(data.registerFor(savings).posted.single.amount, 700);
      expect(
        data.registerFor(savings).posted.single.cleared,
        Cleared.uncleared,
      );
      await db.restoreCategories(previous, bank);
      data = await db.loadLedger();
      expect(data.registerFor(bank).posted.single.kind, RowKind.simple);
      expect(data.registerFor(savings).posted, isEmpty);
      // Never a transfer to its own account.
      await expectLater(
        db.setCategoryMany(
          transactionIds: [id],
          accountId: bank,
          categoryId: bank,
        ),
        throwsA(isA<LockedException>()),
      );
    });

    test('only a remembered payee is filed; where it went last is no '
        'reason (owner, 2026-10-26)', () async {
      final phone = await db.createCategory('Phone');
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 1),
        today: DateTime(2026, 9, 30),
        payee: 'Unitel',
        counterAccountId: groceries,
        amount: -30000,
      );
      Future<int> holding() async => (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Not categorized')
          .id;
      // Its last row is in Groceries: the next waits in Not categorized.
      var by = await filed(await bring([row(10, -31000, 'Unitel')]), bank);
      expect(by['Unitel'], await holding());
      expect(await db.suggestedCategory('Unitel', bank), isNull);
      // Remembered: filed, and a typed row starts there.
      final rule = await db.addPayeeRule(
        name: 'Unitel',
        anywhere: false,
        categoryId: phone,
        accountIds: {bank},
      );
      by = await filed(await bring([row(12, -33000, 'Unitel')]), bank);
      expect(by['Unitel'], phone);
      expect(await db.suggestedCategory('Unitel', bank), phone);
      // Deleted: waits again.
      await db.putPayeeRule(rule.copyWith(deleted: true));
      by = await filed(await bring([row(14, -35000, 'Unitel')]), bank);
      expect(by['Unitel'], await holding());
      expect(await db.suggestedCategory('Unitel', bank), isNull);
    });

    test('a typed row\'s fill reads its memo for a "contains" spelling, '
        'as the Payees page says (#284)', () async {
      final phone = await db.createCategory('Phone');
      await db.addPayeeRule(
        name: 'Unitel',
        anywhere: true,
        categoryId: phone,
        accountIds: {bank},
      );
      await db.addPayeeRule(
        name: 'Mobicom',
        anywhere: false,
        categoryId: phone,
        accountIds: {bank},
      );
      expect(
        await db.suggestedCategory('QPay', bank, memo: 'Unitel postpaid'),
        phone,
      );
      // "Starts with" looks at the payee only.
      expect(await db.suggestedCategory('QPay', bank, memo: 'Mobicom'), isNull);
      expect(await db.suggestedCategory('QPay', bank), isNull);
    });

    test('a pay\'s line is for money in only', () {
      const pay = PayeeRuleInfo(
        id: 1,
        spellings: [PayeeSpelling(PayeeMatch.starts, 'Unitel LLC')],
        categoryId: 2,
        payId: 3,
        accountIds: {4},
      );
      const rules = [pay];
      expect(
        PayeeRuleInfo.pick(rules, 4, 'Unitel LLC', null, amount: 500000),
        pay,
      );
      // A Unitel bill isn't Unitel's paycheck.
      expect(
        PayeeRuleInfo.pick(rules, 4, 'Unitel LLC', null, amount: -45000),
        isNull,
      );
      // On a typed row, whether money comes in isn't known yet.
      expect(PayeeRuleInfo.pick(rules, 4, 'Unitel LLC', null), isNull);
    });

    test('a spelling is looked for as it says: contains, starts with, is '
        'exactly; the longest that fits wins', () {
      const p = 'pos 12345678: номин', none = '';
      const contains = PayeeSpelling(PayeeMatch.contains, 'Номин');
      const starts = PayeeSpelling(PayeeMatch.starts, 'Номин');
      const exactly = PayeeSpelling(PayeeMatch.exactly, 'Номин');
      expect(contains.fitsWords(p, none), isTrue);
      // In the memo too, where a named row keeps the bank's words.
      expect(contains.fitsWords('nomin supermarket', p), isTrue);
      expect(starts.fitsWords(p, none), isFalse);
      expect(starts.fitsWords('номин зайсан', none), isTrue);
      // The start is the payee's: a memo that starts so isn't it.
      expect(starts.fitsWords('pos', 'номин'), isFalse);
      expect(exactly.fitsWords('номин', none), isTrue);
      expect(exactly.fitsWords('номин зайсан', none), isFalse);
      // Nothing typed finds nothing.
      expect(
        const PayeeSpelling(PayeeMatch.contains, '  ').fitsWords(p, none),
        isFalse,
      );

      const shop = PayeeRuleInfo(
        id: 1,
        spellings: [
          PayeeSpelling(PayeeMatch.contains, 'Nomin'),
          PayeeSpelling(PayeeMatch.contains, 'Номин'),
        ],
        shownAs: 'Nomin Supermarket',
        categoryId: 2,
        accountIds: {4},
      );
      const hall = PayeeRuleInfo(
        id: 2,
        spellings: [PayeeSpelling(PayeeMatch.starts, 'Nomin Hall')],
        categoryId: 3,
        accountIds: {4},
        createdAt: -1,
      );
      expect(shop.fits('NOMIN HOS 0123', null), isTrue);
      expect(shop.fits('POS 12345678: НОМИН', null), isTrue);
      // By its name, on a row that shows it.
      expect(shop.fits('Nomin Supermarket', null), isTrue);
      expect(shop.fits('Sakura', null), isFalse);
      // The longer words win, though that line was made earlier.
      expect(PayeeRuleInfo.pick([shop, hall], 4, 'Nomin Hall 2', null), hall);
      expect(PayeeRuleInfo.pick([shop, hall], 4, 'Nomin HOS', null), shop);
      // Two payees can't go by one set of words on one account.
      expect(shop.sharedWith(hall), isNull);
      const again = PayeeRuleInfo(
        id: 3,
        spellings: [PayeeSpelling(PayeeMatch.exactly, 'NOMIN')],
        categoryId: 3,
        accountIds: {4, 5},
      );
      expect(shop.sharedWith(again)?.text, 'Nomin');
      expect(
        shop.copyWith(accountIds: {6}).sharedWith(again),
        isNull,
        reason: 'on another account',
      );
      // What the column holds reads back; what isn't a list reads as none.
      expect(
        PayeeSpelling.decode(PayeeSpelling.encode(shop.spellings)),
        shop.spellings,
      );
      expect(PayeeSpelling.decode('not json'), isEmpty);
      expect(PayeeSpelling.decode(null), isEmpty);
    });

    test(
      'the bank\'s words are kept in the memo of a row that takes a name',
      () {
        expect(memoKeeping('NOMIN HOS 0123', null), 'NOMIN HOS 0123');
        expect(memoKeeping('NOMIN HOS 0123', '  '), 'NOMIN HOS 0123');
        expect(memoKeeping('NOMIN HOS 0123', 'card'), 'NOMIN HOS 0123 · card');
        // Already there: not written twice.
        expect(
          memoKeeping('NOMIN HOS 0123', 'POS nomin hos 0123 UB'),
          'POS nomin hos 0123 UB',
        );
        expect(memoKeeping(null, 'card'), 'card');
        expect(memoKeeping('', ''), isNull);
      },
    );

    test(
      'a payee with a name: a row brought in shows it and keeps the '
      'bank\'s words; rows already in take it only when asked, with undo',
      () async {
        // Already in, under the bank's words.
        final old = await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 1),
          today: DateTime(2026, 9, 30),
          payee: 'NOMIN HOS 0123 UB',
          counterAccountId: groceries,
          amount: -500,
        );
        final oldMemo = await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 2),
          today: DateTime(2026, 9, 30),
          payee: 'POS 12345678: НОМИН',
          memo: 'card',
          counterAccountId: groceries,
          amount: -600,
        );
        final rule = await db.addPayeeRule(
          spellings: const [
            PayeeSpelling(PayeeMatch.contains, 'NOMIN HOS'),
            PayeeSpelling(PayeeMatch.contains, 'Номин'),
            PayeeSpelling(PayeeMatch.exactly, 'Nomin'),
          ],
          shownAs: 'Nomin Supermarket',
          categoryId: groceries,
          accountIds: {bank},
        );
        expect((await db.allPayeeRules()).single, rule);

        final r = await bring([
          row(15, -700, 'NOMIN HOS 0915 UB'),
          row(16, -900, 'POS 87654321: НОМИН'),
          row(17, -200, 'Nomin'),
          row(18, -300, 'Nomin Plaza'),
        ]);
        Future<Map<int, ({String? payee, String? memo, int category})>>
        rows() async => {
          for (final t in (await db.loadLedger()).txns)
            t.id: (
              payee: t.payee,
              memo: t.memo,
              category: t.entries
                  .firstWhere((e) => e.accountId != bank)
                  .accountId,
            ),
        };
        var now = await rows();
        final added = [for (final id in r.added.keys) now[id]!];
        expect(
          added.where((x) => x.payee == 'Nomin Supermarket').map((x) => x.memo),
          unorderedEquals([
            'NOMIN HOS 0915 UB',
            'POS 87654321: НОМИН',
            'Nomin',
          ]),
        );
        expect(
          added
              .where((x) => x.payee == 'Nomin Supermarket')
              .every((x) => x.category == groceries),
          isTrue,
        );
        // "is exactly Nomin" isn't Nomin Plaza: its own words, no category.
        final plaza = added.singleWhere((x) => x.payee == 'Nomin Plaza');
        expect(plaza.memo, isNull);
        expect(plaza.category, isNot(groceries));
        // Rows already in are as they were.
        expect(now[old]!.payee, 'NOMIN HOS 0123 UB');
        expect(now[oldMemo]!.payee, 'POS 12345678: НОМИН');

        // Asked: they take the name, and keep the bank's words first in the
        // memo. One that has the name already is left alone.
        final named = r.added.keys.firstWhere(
          (id) => now[id]!.payee == 'Nomin Supermarket',
        );
        final previous = await db.renamePayeeMany(
          transactionIds: [old, oldMemo, named],
          name: 'Nomin Supermarket',
        );
        expect(previous.keys, unorderedEquals([old, oldMemo]));
        final renamed = await rows();
        expect(renamed[old], (
          payee: 'Nomin Supermarket',
          memo: 'NOMIN HOS 0123 UB',
          category: groceries,
        ));
        expect(renamed[oldMemo], (
          payee: 'Nomin Supermarket',
          memo: 'POS 12345678: НОМИН · card',
          category: groceries,
        ));
        // Still this payee's, by its name and by the words in the memo.
        expect(rule.fits(renamed[old]!.payee, renamed[old]!.memo), isTrue);
        // Undo: each as it was.
        await db.restorePayees(previous);
        expect(await rows(), now);
        // The same file again brings nothing new.
        expect(
          (await plan([
            row(15, -700, 'NOMIN HOS 0915 UB'),
            row(17, -200, 'Nomin'),
          ])).map((p) => p.fate),
          everyElement(ImportFate.already),
        );

        // Another category remembered from a row that shows the name: that
        // payee is the one changed, spellings and all, not a second line
        // for the name alone, so the next row from the bank follows.
        final dining = await db.createCategory('Dining out');
        final remembered = await db.rememberPayee(
          accountId: bank,
          payee: 'Nomin Supermarket',
          categoryId: dining,
        );
        expect(remembered.was, rule);
        expect(remembered.left, isNull);
        final after = (await db.allPayeeRules()).single;
        expect(after.id, rule.id);
        expect(after.categoryId, dining);
        expect(after.spellings, rule.spellings);
        expect(after.shownAs, 'Nomin Supermarket');
        final next = await bring([row(20, -400, 'NOMIN HOS 0920 UB')]);
        expect((await filed(next, bank))['Nomin Supermarket'], dining);

        // The name changed: the row that shows the old one is still this
        // payee's, by what the bank wrote, and takes the new one; its memo
        // doesn't collect the old name. "starts with" finds it too, though
        // the row's payee no longer starts so.
        final starts = after.copyWith(
          shownAs: 'Nomin',
          spellings: const [PayeeSpelling(PayeeMatch.starts, 'NOMIN HOS')],
        );
        await db.putPayeeRule(starts);
        final id = next.added.keys.single;
        Future<TxnData> shownRow() async =>
            (await db.loadLedger()).txns.firstWhere((t) => t.id == id);
        var t = await shownRow();
        expect(t.payee, 'Nomin Supermarket');
        expect(t.bankPayee, 'NOMIN HOS 0920 UB');
        expect(starts.fits(t.bankPayee, t.memo), isTrue);
        final again = await db.renamePayeeMany(
          transactionIds: [id],
          name: 'Nomin',
        );
        expect(again.keys, [id]);
        t = await shownRow();
        expect(t.payee, 'Nomin');
        expect(t.memo, 'NOMIN HOS 0920 UB');
        expect(t.bankPayee, 'NOMIN HOS 0920 UB');
        // Undo puts back the name it had; not once the row was renamed by
        // hand since.
        await db.restorePayees(again);
        expect((await shownRow()).payee, 'Nomin Supermarket');
        final once = await db.renamePayeeMany(
          transactionIds: [id],
          name: 'Nomin',
        );
        await db.renamePayeeMany(transactionIds: [id], name: 'By hand');
        await db.restorePayees(once);
        expect((await shownRow()).payee, 'By hand');

        // Remembered from a row written as one of several spellings (not
        // one looked for anywhere): that payee is changed and keeps every
        // spelling; no second line for the one.
        final both = starts.copyWith(
          spellings: const [
            PayeeSpelling(PayeeMatch.starts, 'NOMIN HOS'),
            PayeeSpelling(PayeeMatch.exactly, 'Nomin Plaza'),
          ],
        );
        await db.putPayeeRule(both);
        final forPlaza = await db.rememberPayee(
          accountId: bank,
          payee: 'Nomin Plaza',
          categoryId: groceries,
        );
        expect(forPlaza.was, both);
        final kept = (await db.allPayeeRules()).single;
        expect(kept.spellings, both.spellings);
        expect(kept.categoryId, groceries);

        // A second file with the same purchase under another key is left
        // out as its repeat, not the taxi beside it: compared by what the
        // bank wrote, not by the name the row shows (code review).
        final second = [row(20, -400, 'TAXI'), row(20, -400, 'NOMIN HOS 0920')];
        final planned = await db.planImport(bank, second, [
          'other-file|1',
          'other-file|2',
        ]);
        expect(planned.rows.map((p) => p.fate), [
          ImportFate.add,
          ImportFate.leftOut,
        ]);
      },
    );

    test('a remembered category in another currency isn\'t used', () async {
      final dollars = await db.createAccount(
        name: 'Dollar card',
        type: AccountType.liability,
        currency: Currency.usd,
      );
      await db.addPayeeRule(
        name: 'Amazon',
        anywhere: false,
        categoryId: groceries,
        accountIds: {dollars},
      );
      final by = await filed(
        await bring([row(10, -1000, 'Amazon')], into: dollars),
        dollars,
      );
      final holding = (await db.loadLedger()).accounts.values
          .firstWhere((a) => a.name == 'Not categorized')
          .id;
      expect(by['Amazon'], holding);
    });

    test('remembering on one account takes it off a shared line', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      final household = await db.createCategory('Household');
      final shared = await db.addPayeeRule(
        name: 'Nomin',
        anywhere: false,
        categoryId: groceries,
        accountIds: {bank, card},
      );
      final r = await db.rememberPayee(
        accountId: card,
        payee: 'Nomin',
        categoryId: household,
      );
      expect(r.was, isNull);
      expect(r.left!.now.accountIds, {bank});
      final rules = await db.allPayeeRules();
      expect(rules.firstWhere((x) => x.id == shared.id).categoryId, groceries);
      expect(r.now.accountIds, {card});
      expect(r.now.categoryId, household);
      // Remembered the same on another computer: one line, by one id.
      final again = await db.rememberPayee(
        accountId: card,
        payee: 'Nomin',
        categoryId: household,
      );
      expect(again.now.id, r.now.id);
      expect(
        (await db.allPayeeRules()).where((x) => x.words == 'nomin'),
        hasLength(2),
      );
    });

    test('a payee on two accounts holds on both and on no other', () async {
      final card = await db.createAccount(
        name: 'Card',
        type: AccountType.liability,
      );
      final other = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      await db.addPayeeRule(
        name: 'Nomin',
        anywhere: false,
        categoryId: groceries,
        accountIds: {bank, card},
      );
      for (final (account, expected) in [
        (bank, groceries),
        (card, groceries),
        (other, null),
      ]) {
        final by = await filed(
          await bring([row(3, -1000, 'NOMIN 0412')], into: account),
          account,
        );
        if (expected == null) {
          expect(by['NOMIN 0412'], isNot(groceries));
        } else {
          expect(by['NOMIN 0412'], expected);
        }
      }
    });

    test('a reconciled row matches but keeps its memo and its lock', () async {
      final id = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 2),
        today: DateTime(2026, 9, 30),
        payee: 'Rent',
        counterAccountId: groceries,
        amount: -100000,
      );
      final snap = await db.snapshot(id);
      final entry = snap.entries.firstWhere((e) => e.accountId == bank).id;
      await db.customStatement('UPDATE entries SET cleared = ? WHERE id = ?', [
        Cleared.reconciled.index,
        entry,
      ]);
      final p = await plan([row(3, -100000, 'Landlord')]);
      expect(p.single.fate, ImportFate.match);
      final r = await db.applyImport(
        accountId: bank,
        plan: p,
        uncategorizedNames: ['Not categorized'],
      );
      var t = await db.snapshot(id);
      expect(t.header.memo, isNull);
      expect(
        t.entries.firstWhere((e) => e.id == entry).cleared,
        Cleared.reconciled,
      );
      await db.undoImport(r);
      t = await db.snapshot(id);
      expect(
        t.entries.firstWhere((e) => e.id == entry).cleared,
        Cleared.reconciled,
      );
      expect(
        (await plan([row(3, -100000, 'Landlord')])).single.fate,
        ImportFate.match,
      );
    });

    test('rows before the opening balance: it moves before them, and undo '
        'puts it back', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        balance: 100000000,
      );
      final rows = [row(5, -2000000, 'A'), row(10, 5000000, 'B')];
      final p = await db.planImport(bank, rows, importKeys(bank, rows));
      expect(p.opening!.date, DateTime(2026, 9, 30));
      expect(p.opening!.amount, 100000000);
      final r = await db.applyImport(
        accountId: bank,
        plan: p.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: (date: DateTime(2026, 9, 4), amount: 97000000),
      );
      var data = await db.loadLedger();
      // Today's balance is what it was: the opening balance holds the rest.
      expect(data.balanceOf(bank), 100000000);
      expect(
        (await db.snapshot(r.openingMove!.transactionId)).header.date,
        '2026-09-04',
      );
      // The rows it took in are kept with it, each with its amount.
      final opening = r.openingMove!.transactionId;
      final taken = openingTaken(
        await db.preference(openingTakenKey(bank)),
        opening,
      );
      expect(taken.values.toSet(), {-2000000, 5000000});
      await db.undoImport(r);
      data = await db.loadLedger();
      expect(data.balanceOf(bank), 100000000);
      expect(
        (await db.snapshot(r.openingMove!.transactionId)).header.date,
        '2026-09-30',
      );
      expect(await db.preference(openingTakenKey(bank)), isNull);
      expect(await db.preference(openingAsOfKey(bank)), isNull);
      await db.redoImport(r, bank);
      expect((await db.loadLedger()).balanceOf(bank), 100000000);
      expect(
        openingTaken(await db.preference(openingTakenKey(bank)), opening),
        taken,
      );
    });

    test('a file that ends before the opening balance\'s day: the account '
        'starts where the file does, and its page says what\'s still to '
        'come in (#700)', () async {
      // Typed for the 30th; the file starts at nothing and ends on the
      // 10th at 3,000,000.00, so 500,000.00 went out since and isn't in it.
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        balance: 250000000,
      );
      // A cleared row after that day, already here: the file alone says
      // where the account starts, so it changes nothing.
      await db.postTransaction(
        date: DateTime(2026, 10, 5),
        payee: 'Shop',
        lines: [
          (accountId: bank, amount: -1000000, cleared: Cleared.cleared),
          (accountId: groceries, amount: 1000000, cleared: Cleared.cleared),
        ],
      );
      final rows = [row(5, 500000000, 'Pay'), row(10, -200000000, 'Rent')];
      final p = await db.planImport(bank, rows, importKeys(bank, rows));
      final read = ReadResult(
        rows: rows,
        skipped: const [],
        closing: 300000000,
      );
      final early = fileEndsEarly(read: read, plan: p, owed: false)!;
      expect(early.fileEnd, DateTime(2026, 9, 10));
      expect(early.bankEnd, 300000000);
      expect(early.missing, -50000000);
      expect(early.start, (date: DateTime(2026, 9, 4), amount: 0));
      expect(early.keep, (date: DateTime(2026, 9, 4), amount: -50000000));
      // A file that reaches the balance's day isn't one that ended early.
      final through = [...rows, row(30, -50000000, 'Shop')];
      expect(
        fileEndsEarly(
          read: ReadResult(
            rows: through,
            skipped: const [],
            closing: 250000000,
          ),
          plan: await db.planImport(bank, through, importKeys(bank, through)),
          owed: false,
        ),
        isNull,
      );

      final r = await db.applyImport(
        accountId: bank,
        plan: p.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: early.start,
        keepStated: true,
      );
      var data = await db.loadLedger();
      expect(data.balanceOf(bank), 299000000);
      expect(data.statedApart(bank), (
        day: DateTime(2026, 9, 30),
        given: 250000000,
        here: 300000000,
        lastBankDay: DateTime(2026, 9, 10),
      ));
      await db.undoImport(r);
      data = await db.loadLedger();
      expect(data.balanceOf(bank), 249000000);
      expect(data.statedApart(bank), isNull);
      expect(await db.preference(statedBalanceKey(bank)), isNull);
      await db.redoImport(r, bank);
      expect((await db.loadLedger()).statedApart(bank)?.here, 300000000);

      // The balance holds nothing after its own day now, so the rest of
      // the month's file isn't taken as rows it already counts.
      expect(await db.preference(openingAsOfKey(bank)), isNull);
      expect(await db.preference(openingTakenKey(bank)), isNull);
      final rest = [row(20, -50000000, 'Shop')];
      final p2 = await db.planImport(bank, rest, importKeys(bank, rest));
      expect(heldByOpening(p2), isNull);
      // Typed but not cleared, the rows are here all the same: no line.
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 20),
        today: DateTime(2026, 9, 30),
        payee: 'Shop',
        counterAccountId: groceries,
        amount: -50000000,
      );
      expect((await db.loadLedger()).statedApart(bank), isNull);
      await db.softDelete(typed);
      expect((await db.loadLedger()).statedApart(bank), isNotNull);
      // The bank's row comes in: they agree, and the line is gone.
      final r2 = await db.applyImport(
        accountId: bank,
        plan: p2.rows,
        uncategorizedNames: ['Not categorized'],
      );
      data = await db.loadLedger();
      expect(data.balanceOf(bank), 249000000);
      expect(data.statedApart(bank), isNull);
      await db.undoImport(r2);
      expect((await db.loadLedger()).statedApart(bank)?.here, 300000000);
      // A reconcile through the day has the last word.
      await db.reconcile(
        accountId: bank,
        statementDate: DateTime(2026, 9, 30),
        today: DateTime(2026, 10, 1),
        balance: 300000000,
      );
      expect((await db.loadLedger()).statedApart(bank), isNull);
    });

    test('a newer file, then an older one: the older one isn\'t taken as '
        'ending early, as the rows after it are already here (code review, '
        '#700)', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        balance: 100000000,
      );
      // The 20th to the 25th, from 1,300,000.00 down to 1,000,000.00: it
      // comes to the balance, so the usual move.
      final late = [row(20, -10000000, 'A'), row(25, -20000000, 'B')];
      final pl = await db.planImport(bank, late, importKeys(bank, late));
      final none = fileEndsEarly(
        read: ReadResult(rows: late, skipped: const [], closing: 100000000),
        plan: pl,
        owed: false,
      );
      expect(none, isNull);
      final held = heldByOpening(pl)!;
      await db.applyImport(
        accountId: bank,
        plan: pl.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: (date: held.date, amount: held.amount),
      );
      // The 5th to the 10th, ending at 1,300,000.00, where the newer began.
      final early = [row(5, 5000000, 'C'), row(10, -15000000, 'D')];
      final pe = await db.planImport(bank, early, importKeys(bank, early));
      expect(pe.opening!.given, 100000000);
      expect(pe.afterFile, -30000000);
      expect(
        fileEndsEarly(
          read: ReadResult(rows: early, skipped: const [], closing: 130000000),
          plan: pe,
          owed: false,
        ),
        isNull,
      );
    });

    test('a card\'s file that ends early: what it owes, either sign the bank '
        'writes it with, and where it starts (#700)', () async {
      final card = await db.createAccount(
        name: 'Visa',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: card,
        date: DateTime(2026, 9, 30),
        balance: -30000000,
      );
      final rows = [row(5, -20000000, 'Shop')];
      final p = await db.planImport(card, rows, importKeys(card, rows));
      expect(p.opening!.given, -30000000);
      // Owing 200,000.00, written as a positive figure.
      final early = fileEndsEarly(
        read: ReadResult(rows: rows, skipped: const [], closing: 20000000),
        plan: p,
        owed: true,
      )!;
      expect(early.bankEnd, -20000000);
      expect(early.missing, -10000000);
      expect(early.start, (date: DateTime(2026, 9, 4), amount: 0));
    });

    test('a balance a row was taken out of: the balance given is said and '
        'kept, not what it holds now (code review, #700)', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        balance: 100000000,
      );
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 15),
        today: DateTime(2026, 9, 30),
        payee: 'Shop',
        counterAccountId: groceries,
        amount: -10000000,
      );
      await db.takeOutOfOpening(
        accountId: bank,
        date: DateTime(2026, 9, 15),
        amount: -10000000,
        rowId: typed,
      );
      final rows = [row(5, 50000000, 'Pay')];
      final p = await db.planImport(bank, rows, importKeys(bank, rows));
      expect(p.opening!.amount, 110000000);
      expect(p.opening!.given, 100000000);
      final early = fileEndsEarly(
        read: ReadResult(rows: rows, skipped: const [], closing: 50000000),
        plan: p,
        owed: false,
      )!;
      // 1,000,000.00 given, the file ends at 500,000.00, and the typed
      // −100,000.00 is already here between: the rows not here come to
      // 600,000.00.
      expect(early.missing, 60000000);
      await db.applyImport(
        accountId: bank,
        plan: p.rows,
        uncategorizedNames: ['Not categorized'],
        moveOpening: early.start,
        keepStated: true,
      );
      final kept = statedBalance(await db.preference(statedBalanceKey(bank)));
      expect(kept, (day: DateTime(2026, 9, 30), amount: 100000000));
    });

    test('same purchase on a row taken out of the opening balance: the '
        'balance takes out the bank\'s amount instead, with undo', () async {
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        balance: 100000000,
      );
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 30),
        payee: 'Номин',
        counterAccountId: groceries,
        amount: -8640000,
      );
      await db.takeOutOfOpening(
        accountId: bank,
        date: DateTime(2026, 9, 14),
        amount: -8640000,
        rowId: typed,
      );
      Future<int> openingNow() async => (await db.loadLedger())
          .registerFor(bank)
          .posted
          .firstWhere((x) => x.kind == RowKind.opening)
          .amount;
      expect(await openingNow(), 108640000);
      final p = await plan([row(15, -8460000, 'НОМИН СУПЕРМАРКЕТ')]);
      final r = await db.applyImport(
        accountId: bank,
        plan: [p.single.samePurchase()],
        uncategorizedNames: ['Not categorized'],
      );
      expect(r.openingFixes, hasLength(1));
      // As if the bank's amount had been taken out: today is the bank's.
      expect(await openingNow(), 108460000);
      expect((await db.loadLedger()).balanceOf(bank), 100000000);
      await db.undoImport(r);
      expect(await openingNow(), 108640000);
      expect((await db.loadLedger()).balanceOf(bank), 100000000);
      await db.redoImport(r, bank);
      expect(await openingNow(), 108460000);
    });

    test(
      'a match keeps the typed date unless the bank\'s is another month',
      () async {
        Future<int> typed(int day, int month) => db.postSimple(
          accountId: bank,
          date: DateTime(2026, month, day),
          today: DateTime(2026, 10, 30),
          payee: 'X',
          counterAccountId: groceries,
          amount: -100000 * day,
        );
        final same = await typed(3, 9);
        final across = await typed(29, 9);
        final rows = [
          ImportRow(
            sourceRow: 0,
            date: DateTime(2026, 9, 5),
            amount: -300000,
            payee: 'X',
          ),
          ImportRow(
            sourceRow: 1,
            date: DateTime(2026, 10, 2),
            amount: -2900000,
            payee: 'X',
          ),
        ];
        final p = await plan(rows);
        expect(p.every((x) => x.fate == ImportFate.match), isTrue);
        final r = await db.applyImport(
          accountId: bank,
          plan: p,
          uncategorizedNames: ['Not categorized'],
        );
        expect((await db.snapshot(same)).header.date, '2026-09-03');
        expect((await db.snapshot(across)).header.date, '2026-10-02');
        await db.undoImport(r);
        expect((await db.snapshot(across)).header.date, '2026-09-29');
      },
    );

    test(
      'a match keeps the date of a transfer reconciled in the other account',
      () async {
        final savings = await db.createAccount(
          name: 'Savings',
          type: AccountType.asset,
        );
        final t = await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 30),
          today: DateTime(2026, 10, 3),
          payee: 'To savings',
          counterAccountId: savings,
          amount: -500000,
        );
        final there = (await db.snapshot(t)).entries
            .singleWhere((e) => e.accountId == savings);
        await db.toggleCleared(there.id);
        await db.reconcile(
          accountId: savings,
          statementDate: DateTime(2026, 9, 30),
          today: DateTime(2026, 10, 3),
          balance: 500000,
        );
        // Checking's bank shows it on 10.02: the month differs, but the
        // savings statement holds the date.
        final p = await plan([
          ImportRow(
            sourceRow: 0,
            date: DateTime(2026, 10, 2),
            amount: -500000,
            payee: 'To savings',
          ),
        ]);
        expect(p.single.fate, ImportFate.match);
        await db.applyImport(
          accountId: bank,
          plan: p,
          uncategorizedNames: ['Not categorized'],
        );
        expect((await db.snapshot(t)).header.date, '2026-09-30');
      },
    );

    test('a typed row at another amount is offered as the same purchase, '
        'never assumed; taken, it gets the bank\'s amount, and undo puts '
        'the typed one back', () async {
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 30),
        payee: 'Номин',
        counterAccountId: groceries,
        amount: -8640000,
      );
      // Far in amount and another name: not offered.
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 30),
        payee: 'Shunkhlai',
        counterAccountId: groceries,
        amount: -12000000,
      );
      final rows = [row(15, -8460000, 'POS 12345678: НОМИН СУПЕРМАРКЕТ')];
      final p = await plan(rows);
      expect(p.single.fate, ImportFate.add);
      expect(p.single.near?.transactionId, typed);
      expect(p.single.near?.amount, -8640000);

      final r = await db.applyImport(
        accountId: bank,
        plan: [p.single.samePurchase()],
        uncategorizedNames: ['Not categorized'],
      );
      expect(r.added, isEmpty);
      final after = await db.snapshot(typed);
      final mine = after.entries.singleWhere((e) => e.accountId == bank);
      expect(mine.amountMinor, -8460000);
      expect(mine.cleared, Cleared.cleared);
      expect(
        after.entries.singleWhere((e) => e.accountId == groceries).amountMinor,
        8460000,
      );

      await db.undoImport(r);
      final back = (await db.snapshot(typed)).entries
          .singleWhere((e) => e.accountId == bank);
      expect(back.amountMinor, -8640000);
      expect(back.cleared, Cleared.uncleared);
    });

    test('a cleared typed row, or one within a tenth by amount alone under '
        'another name, is handled as it should be', () async {
      // Cleared already: the bank had it; never offered.
      final cleared = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 14),
        today: DateTime(2026, 9, 30),
        payee: 'Номин',
        counterAccountId: groceries,
        amount: -8640000,
      );
      final e = (await db.snapshot(cleared)).entries
          .singleWhere((x) => x.accountId == bank);
      await db.toggleCleared(e.id);
      expect((await plan([row(15, -8460000, 'НОМИН')])).single.near, isNull);
      // Another name, the amount within a tenth: offered.
      final other = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 20),
        today: DateTime(2026, 9, 30),
        payee: 'Taxi',
        counterAccountId: groceries,
        amount: -1000000,
      );
      expect(
        (await plan([row(21, -950000, 'UBCAB')])).single.near?.transactionId,
        other,
      );
      // A week later under another name: two purchases, not offered.
      expect((await plan([row(27, -950000, 'UBCAB')])).single.near, isNull);
    });

    test('same purchase: never a transfer, and the nearest amount wins over '
        'the nearest day', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      // A transfer of about the bank's amount, a day off: not offered.
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 12),
        today: DateTime(2026, 9, 30),
        payee: 'To savings',
        counterAccountId: savings,
        amount: -720000,
      );
      expect((await plan([row(13, -700000, 'POS 1234')])).single.near, isNull);
      // Taxi ₮7,500 on 09.12, coffee ₮7,200 on 09.13; the bank's ₮7,000 on
      // 09.13 is the coffee by amount, and by day.
      final taxi = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 12),
        today: DateTime(2026, 9, 30),
        payee: 'Taxi',
        counterAccountId: groceries,
        amount: -750000,
      );
      final coffee = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 13),
        today: DateTime(2026, 9, 30),
        payee: 'Coffee',
        counterAccountId: groceries,
        amount: -720000,
      );
      expect(
        (await plan([row(13, -700000, 'POS 1234')])).single.near?.transactionId,
        coffee,
      );
      // ₮7,450 on 09.13 is nearer the taxi's amount though a day further.
      expect(
        (await plan([row(13, -745000, 'POS 1234')])).single.near?.transactionId,
        taxi,
      );
    });

    test('same purchase under two spellings: one name in Latin and Cyrillic, '
        'or two ways one payee is written (#488)', () async {
      // Typed "Nomin", the bank's "НОМИН", ten days apart and a fifth off:
      // offered only because the names are one.
      final latin = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 4),
        today: DateTime(2026, 9, 30),
        payee: 'Nomin',
        counterAccountId: groceries,
        amount: -1000000,
      );
      expect(
        (await plan([row(14, -800000, 'НОМИН ХОС')]))
            .single
            .near
            ?.transactionId,
        latin,
      );
      // "Sweet" typed, "CAFE AMTAT 0412" from the bank: no letters shared,
      // but one payee holds both ways it is written.
      final cafe = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 20),
        today: DateTime(2026, 9, 30),
        payee: 'Sweet',
        counterAccountId: groceries,
        amount: -500000,
      );
      Future<int?> near() async =>
          (await plan([row(27, -400000, 'CAFE AMTAT 0412')]))
              .single
              .near
              ?.transactionId;
      expect(await near(), isNull);
      await db.putPayeeRule(
        PayeeRuleInfo(
          id: 9,
          spellings: const [
            PayeeSpelling(PayeeMatch.starts, 'CAFE AMTAT'),
            PayeeSpelling(PayeeMatch.exactly, 'Sweet'),
          ],
          shownAs: 'Amtat cafe',
          categoryId: groceries,
          accountIds: {bank},
        ),
      );
      expect(await near(), cafe);
    });

    test(
      'same purchase under two spellings is never another category\'s, '
      'twice the amount, a deleted payee\'s or another account\'s (#488)',
      () async {
        final insurance = await db.createCategory('Insurance');
        final other = await db.createAccount(
          name: 'Khan',
          type: AccountType.asset,
        );
        await db.postSimple(
          accountId: bank,
          date: DateTime(2026, 9, 4),
          today: DateTime(2026, 9, 30),
          payee: 'Nomin',
          counterAccountId: groceries,
          amount: -280000,
        );
        Future<bool> offered(String bankPayee, int amount) async =>
            (await plan([row(14, amount, bankPayee)])).single.near != null;
        // More than twice the typed amount: two purchases.
        expect(await offered('НОМИН ХОС', -600000), isFalse);
        // The bank's words kept as Insurance: not the groceries typed.
        await db.putPayeeRule(
          PayeeRuleInfo(
            id: 11,
            spellings: const [
              PayeeSpelling(PayeeMatch.starts, 'НОМИН ДААТГАЛ'),
            ],
            categoryId: insurance,
            accountIds: {bank},
          ),
        );
        expect(await offered('НОМИН ДААТГАЛ', -300000), isFalse);
        // A payee holding both, deleted, or on another account: no match.
        for (final (deleted, account) in [(true, bank), (false, other)]) {
          await db.putPayeeRule(
            PayeeRuleInfo(
              id: 12,
              spellings: const [
                PayeeSpelling(PayeeMatch.starts, 'SHOP 24'),
                PayeeSpelling(PayeeMatch.exactly, 'Corner'),
              ],
              categoryId: groceries,
              accountIds: {account},
              deleted: deleted,
            ),
          );
          await db.postSimple(
            accountId: bank,
            date: DateTime(2026, 9, 20),
            today: DateTime(2026, 9, 30),
            payee: 'Corner',
            counterAccountId: groceries,
            amount: -100000,
          );
          expect(
            (await plan([row(27, -80000, 'SHOP 24 0412')])).single.near,
            isNull,
          );
        }
      },
    );

    test('a typed row goes to the bank row of its own day, whatever the names '
        'and the order of the file (#927)', () async {
      Future<int> typed(int day, String payee) => db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, day),
        today: DateTime(2026, 9, 30),
        payee: payee,
        counterAccountId: groceries,
        amount: -20000,
      );
      final shop = await typed(21, 'Shop');
      final earlier = row(19, -20000, 'Shop');
      final same = row(21, -20000, 'Fuel station');
      for (final rows in [
        [earlier, same],
        [same, earlier],
      ]) {
        final p = await plan(rows);
        final on = p.singleWhere((x) => x.row.date.day == 21);
        expect((on.fate, on.match?.transactionId), (ImportFate.match, shop));
        final off = p.singleWhere((x) => x.row.date.day == 19);
        expect(off.fate, ImportFate.add);
      }
      // No bank row on its day: the one a few days off still takes it.
      final alone = (await plan([earlier])).single;
      expect(
        (alone.fate, alone.match?.transactionId),
        (ImportFate.match, shop),
      );
      // Two typed on the day and one bank row there: one each.
      final cafe = await typed(21, 'Cafe');
      final both = await plan([earlier, same]);
      expect({for (final x in both) x.match?.transactionId}, {shop, cafe});
    });

    test('a typed row too far from the bank date is not matched', () async {
      await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 1),
        today: DateTime(2026, 9, 30),
        payee: 'Rent',
        counterAccountId: groceries,
        amount: -100000,
      );
      final p = await plan([row(20, -100000, 'Rent')]);
      expect(p.single.fate, ImportFate.add);
    });

    test(
      'a bank row deleted here comes in again on the next import: the '
      'deleted row itself, as it was; undo deletes it again (#664)',
      () async {
        final rows = [row(3, -1000, 'X')];
        final r = await db.applyImport(
          accountId: bank,
          plan: await plan(rows),
          uncategorizedNames: ['Not categorized'],
        );
        final gone = r.added.keys.single;
        // Marked uncleared, then deleted: back, it is cleared, as the bank
        // has it; undo makes it uncleared again.
        final entry = (await db.loadLedger())
            .registerFor(bank)
            .posted
            .single
            .entryId;
        await db.toggleCleared(entry);
        await db.softDelete(gone);
        final p = await plan(rows);
        expect(p.single.fate, ImportFate.add);
        final again = await db.applyImport(
          accountId: bank,
          plan: p,
          uncategorizedNames: ['Not categorized'],
        );
        // Back under its own id, key and all: one row on every computer.
        expect(again.added, isEmpty);
        expect(again.revived, [gone]);
        var here = (await db.loadLedger()).registerFor(bank).posted.single;
        expect((here.txnId, here.cleared), (gone, Cleared.cleared));
        // In: the file a third time brings nothing.
        expect((await plan(rows)).single.fate, ImportFate.already);
        expect(again.revivedCleared, [entry]);
        await db.undoImport(again);
        expect((await db.loadLedger()).registerFor(bank).posted, isEmpty);
        final undone = await db.snapshot(gone);
        expect(
          undone.entries.singleWhere((e) => e.id == entry).cleared,
          Cleared.uncleared,
        );
        // Deleted again with its key: and it still comes in again.
        expect((await plan(rows)).single.fate, ImportFate.add);
        await db.redoImport(again, bank);
        here = (await db.loadLedger()).registerFor(bank).posted.single;
        expect((here.txnId, here.cleared), (gone, Cleared.cleared));
        expect((await plan(rows)).single.fate, ImportFate.already);
      },
    );

    test('a bank row deleted here beside a typed row of its amount matches '
        'that row, which is cleared and takes the key (#664)', () async {
      final rows = [row(10, -75000, 'POS 5555')];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      // Typed the same money under its own name, then the bank's row deleted
      // as the copy.
      final typed = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 16),
        payee: 'Tithing',
        counterAccountId: groceries,
        amount: -75000,
      );
      await db.softDelete(r.added.keys.single);
      final p = await plan(rows);
      expect(p.single.fate, ImportFate.match);
      expect(p.single.match!.transactionId, typed);
      await db.applyImport(
        accountId: bank,
        plan: p,
        uncategorizedNames: ['Not categorized'],
      );
      final here = (await db.loadLedger()).registerFor(bank).posted.single;
      expect((here.txnId, here.cleared), (typed, Cleared.cleared));
      expect((await plan(rows)).single.fate, ImportFate.already);
    });

    test('a deleted bank row that can\'t simply come back stays out: made a '
        'transfer, moved to another account, its category deleted, another '
        'amount (code review, #664)', () async {
      final savings = await db.createAccount(
        name: 'Savings',
        type: AccountType.asset,
      );
      final coffee = await db.createCategory('Coffee');
      final rows = [
        row(3, -1000, 'A'),
        row(4, -2000, 'B'),
        row(5, -3000, 'C'),
        row(6, -4000, 'D'),
      ];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      final ids = {
        for (final t in (await db.loadLedger()).registerFor(bank).posted)
          t.amount: t.txnId,
      };
      expect(ids, hasLength(r.added.length));
      Future<void> edit(int id, int day, {int? to, int? amount}) =>
          db.editTransaction(
            transactionId: id,
            accountId: bank,
            date: DateTime(2026, 9, day),
            today: DateTime(2026, 9, 16),
            counterAccountId: to,
            amount: amount,
          );
      await edit(ids[-1000]!, 3, to: savings);
      await db.moveToAccount(
        transactionId: ids[-2000]!,
        fromAccountId: bank,
        toAccountId: savings,
      );
      await edit(ids[-3000]!, 5, to: coffee);
      await edit(ids[-4000]!, 6, amount: -4500);
      for (final id in ids.values) {
        await db.softDelete(id);
      }
      await db.deleteCategory(coffee);
      expect(
        (await plan(rows)).map((x) => x.fate),
        everyElement(ImportFate.already),
      );
    });

    test('a deleted bank row stays out when a reconcile covers the bank\'s '
        'day, though the row was dated after it (code review, #664)', () async {
      final rows = [row(3, -1000, 'X')];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      final id = r.added.keys.single;
      await db.editTransaction(
        transactionId: id,
        accountId: bank,
        date: DateTime(2026, 9, 6),
        today: DateTime(2026, 9, 16),
      );
      await db.softDelete(id);
      await db.reconcile(
        accountId: bank,
        statementDate: DateTime(2026, 9, 4),
        today: DateTime(2026, 9, 16),
        balance: 0,
      );
      expect((await plan(rows)).single.fate, ImportFate.already);
    });

    test('a deleted bank row the starting balance covers stays out (code '
        'review, #664)', () async {
      final rows = [row(3, -1000, 'X')];
      final r = await db.applyImport(
        accountId: bank,
        plan: await plan(rows),
        uncategorizedNames: ['Not categorized'],
      );
      await db.softDelete(r.added.keys.single);
      await db.postOpeningBalance(
        accountId: bank,
        date: DateTime(2026, 9, 10),
        balance: 0,
      );
      expect((await plan(rows)).single.fate, ImportFate.already);
    });

    test(
      'a bank row deleted here whose day a reconcile covers stays out '
      '(owner: "if it\'s reconciled, don\'t import over those", #664)',
      () async {
        final rows = [row(3, -1000, 'X'), row(12, -2000, 'Y')];
        final r = await db.applyImport(
          accountId: bank,
          plan: await plan(rows),
          uncategorizedNames: ['Not categorized'],
        );
        for (final id in r.added.keys) {
          await db.softDelete(id);
        }
        await db.reconcile(
          accountId: bank,
          statementDate: DateTime(2026, 9, 5),
          today: DateTime(2026, 9, 16),
          balance: 0,
        );
        expect((await plan(rows)).map((x) => x.fate), [
          ImportFate.already,
          ImportFate.add,
        ]);
      },
    );
  });
}

ArchiveFile _f(String name, String xml) {
  final bytes = utf8Bytes(xml);
  return ArchiveFile(name, bytes.length, bytes);
}
