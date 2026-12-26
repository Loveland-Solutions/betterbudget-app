// A time on a transaction (#909): what's typed, what two computers make of
// it, and what it says about an opening balance typed the same day.
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/import_figures.dart';
import 'package:betterbudget/domain/combine.dart';
import 'package:betterbudget/domain/fold.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:betterbudget/import/sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 9, 16);

  test('a time is read however it is typed', () {
    for (final (typed, time) in [
      ('14:05', '14:05'),
      ('14.05', '14:05'),
      ('1405', '14:05'),
      ('9:30', '09:30'),
      ('930', '09:30'),
      ('9', '09:00'),
      (' 2:05 pm ', '14:05'),
      ('12:10 AM', '00:10'),
      ('12 p.m.', '12:00'),
      ('24:00', null),
      ('14:60', null),
      ('13 pm', null),
      ('noon', null),
      ('', null),
    ]) {
      expect(parseTime(typed), time, reason: '"$typed"');
    }
  });

  group('the day the opening balance was typed', () {
    late AppDatabase db;
    late int bank, food, opening;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      db.clock = () => DateTime(2026, 9, 16, 9, 30);
      bank = await db.createAccount(name: 'Bank', type: AccountType.asset);
      food = await db.createCategory('Food');
      opening = await db.postOpeningBalance(
        accountId: bank,
        date: today,
        balance: 80000000,
      );
    });

    Future<bool> held(DateTime day, String? time) async {
      final here = (await db.loadLedger()).openingHolding(
        bank,
        day,
        time: time,
      );
      final there = await db.openingHolding(bank, day, time: time);
      expect(here == null, there == null);
      return here != null;
    }

    ImportRow bankRow(DateTime at, int amount, {bool hasTime = true}) =>
        ImportRow(
          sourceRow: 1,
          date: at,
          hasTime: hasTime,
          amount: amount,
          payee: 'Shop $amount',
        );

    test('a purchase timed after it is not in it; one before, at the same '
        'minute or with no time may be', () async {
      expect(await held(today, '09:31'), isFalse);
      expect(await held(today, '14:05'), isFalse);
      expect(await held(today, '09:30'), isTrue);
      expect(await held(today, '08:00'), isTrue);
      expect(await held(today, null), isTrue);
      expect(await held(DateTime(2026, 9, 15), '23:00'), isTrue);
      expect(await held(DateTime(2026, 9, 17), '08:00'), isFalse);
    });

    test('a new amount typed later that day is true from then', () async {
      db.clock = () => DateTime(2026, 9, 16, 15);
      await db.editTransaction(
        transactionId: opening,
        accountId: bank,
        date: today,
        today: today,
        amount: 70000000,
      );
      expect(await held(today, '14:05'), isTrue);
      expect(await held(today, '15:01'), isFalse);
    });

    test('undone, it is true from when it was first typed; changed the next '
        'day, no time is known', () async {
      final before = await db.snapshot(opening);
      db.clock = () => DateTime(2026, 9, 16, 15);
      Future<void> edit(int amount) => db.editTransaction(
        transactionId: opening,
        accountId: bank,
        date: today,
        today: today,
        amount: amount,
      );
      await edit(70000000);
      final after = await db.snapshot(opening);
      await db.restoreSnapshot(before);
      expect(await held(today, '14:05'), isFalse);
      await db.restoreSnapshot(after);
      expect(await held(today, '14:05'), isTrue);
      db.clock = () => DateTime(2026, 9, 17, 8);
      await edit(60000000);
      expect(await held(today, '23:00'), isTrue);
    });

    test('changed that day after a row was taken out of it, it is true from '
        'then too', () async {
      final id = await db.postSimple(
        accountId: bank,
        date: today,
        today: today,
        payee: 'Lunch',
        counterAccountId: food,
        amount: -1500000,
        time: '08:00',
      );
      await db.takeOutOfOpening(
        accountId: bank,
        date: today,
        amount: -1500000,
        rowId: id,
      );
      expect(await held(today, '14:05'), isFalse);
      db.clock = () => DateTime(2026, 9, 16, 15);
      await db.editTransaction(
        transactionId: opening,
        accountId: bank,
        date: DateTime(2026, 9, 15),
        today: today,
        amount: 90000000,
      );
      expect(await held(today, '14:05'), isTrue);
    });

    test('a typed row the bank dates in another month takes the bank\'s time, '
        'and undo gives its own back', () async {
      final id = await db.postSimple(
        accountId: bank,
        date: DateTime(2026, 9, 30),
        today: DateTime(2026, 10, 2),
        payee: 'Shop',
        counterAccountId: food,
        amount: -500000,
        time: '14:05',
      );
      final rows = [bankRow(DateTime(2026, 10, 1, 8, 10), -500000)];
      final plan = await db.planImport(bank, rows, importKeys(bank, rows));
      final done = await db.applyImport(
        accountId: bank,
        plan: plan.rows,
        uncategorizedNames: const ['Not categorized'],
      );
      Future<(String, String?)> when() async {
        final h = (await db.snapshot(id)).header;
        return (h.date, h.time);
      }

      expect(await when(), ('2026-10-01', '08:10'));
      await db.undoImport(done);
      expect(await when(), ('2026-09-30', '14:05'));
    });

    test('typed for a day gone by, no time is known', () async {
      final cash = await db.createAccount(
        name: 'Cash',
        type: AccountType.asset,
      );
      await db.postOpeningBalance(
        accountId: cash,
        date: DateTime(2026, 9, 10),
        balance: 100,
      );
      expect(await db.preference(openingTypedKey(cash)), isNull);
      expect(
        (await db.loadLedger()).openingHolding(
          cash,
          DateTime(2026, 9, 10),
          time: '23:00',
        ),
        isNotNull,
      );
    });

    test('the bank\'s rows from before it move it, and one after it comes in '
        'on top', () async {
      final rows = [
        bankRow(DateTime(2026, 9, 16, 8), -100000),
        bankRow(DateTime(2026, 9, 16, 12), -200000),
      ];
      final plan = await db.planImport(bank, rows, importKeys(bank, rows));
      final held = heldByOpening(plan)!;
      expect(held.rows.map((p) => p.row.amount), [-100000]);
      expect(held.amount, 80000000 + 100000);
      await db.applyImport(
        accountId: bank,
        plan: plan.rows,
        uncategorizedNames: const ['Not categorized'],
        today: today,
        moveOpening: (date: held.date, amount: held.amount),
      );
      final data = await db.loadLedger();
      expect(data.balanceOf(bank), 80000000 - 200000);
      expect({
        for (final t in data.txns) t.payee: t.time,
      }, containsPair('Shop -100000', '08:00'));
      // Moved, it still knows which rows it had counted.
      expect(await stillHolds(db, bank, '09:00'), isTrue);
      expect(await stillHolds(db, bank, '10:00'), isFalse);
    });

    test('of two typed rows of one day and amount, the bank row takes the '
        'one nearest its time; without a time, still one of them', () async {
      Future<int> typed(String payee, String? time) => db.postSimple(
        accountId: bank,
        date: today,
        today: today,
        payee: payee,
        counterAccountId: food,
        amount: -500000,
        time: time,
      );
      await typed('Morning', '10:00');
      await typed('Evening', '18:00');
      Future<String?> takes(ImportRow r) async => (await db.planImport(bank, [
        r,
      ], importKeys(bank, [r]))).rows.single.match?.payee;
      expect(
        await takes(bankRow(DateTime(2026, 9, 16, 18, 20), -500000)),
        'Evening',
      );
      expect(
        await takes(bankRow(DateTime(2026, 9, 16, 9, 50), -500000)),
        'Morning',
      );
      expect(await takes(bankRow(today, -500000, hasTime: false)), isNotNull);
    });
  });

  test('a bank file with one time on every row gives none', () {
    ReadResult read(List<String> times) => readRows(
      Sheet([
        ['Date', 'Amount', 'Payee'],
        for (final (i, t) in times.indexed)
          ['2026-09-${10 + i} $t', '-${100 + i}', 'Shop $i'],
      ]),
      guessMapping(
        Sheet([
          ['Date', 'Amount', 'Payee'],
          for (final (i, t) in times.indexed)
            ['2026-09-${10 + i} $t', '-${100 + i}', 'Shop $i'],
        ]),
      ),
    );
    expect(read(['12:00', '12:00', '12:00']).rows.map((r) => r.time), [
      null,
      null,
      null,
    ]);
    expect(read(['12:00', '08:15', '00:00']).rows.map((r) => r.time), [
      '12:00',
      '08:15',
      null,
    ]);
  });

  test('undo of an edit puts the time back', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final bank = await db.createAccount(name: 'B', type: AccountType.asset);
    final food = await db.createCategory('Food');
    final id = await db.postSimple(
      accountId: bank,
      date: today,
      today: today,
      payee: 'Shop',
      counterAccountId: food,
      amount: -100,
      time: '14:05',
    );
    Future<String?> time() async =>
        (await db.loadLedger()).txns.singleWhere((t) => t.id == id).time;
    final before = await db.snapshot(id);
    Future<void> edit(({String? at})? to) => db.editTransaction(
      transactionId: id,
      accountId: bank,
      date: today,
      today: today,
      payee: 'Shop',
      time: to,
    );
    // An edit that doesn't speak of it leaves it.
    await edit(null);
    expect(await time(), '14:05');
    await edit((at: null));
    expect(await time(), isNull);
    await db.restoreSnapshot(before);
    expect(await time(), '14:05');
  });

  test('one opening balance corrected on two computers: the later time '
      'stands on both, and nothing is asked (#909)', () {
    LedgerRows typed(String at) => {
      'preferences': [
        {'key': openingTypedKey(1), 'value': '7|2026-09-16|$at'},
      ],
    };
    final base = typed('09:30'), a = typed('15:00'), b = typed('16:00');
    final onA = combine(base: base, mine: a, theirs: b);
    expect(onA.conflict, isNull);
    expect(onA.ops.single.row!['value'], '7|2026-09-16|16:00');
    final onB = combine(base: base, mine: b, theirs: a);
    expect(onB.conflict, isNull);
    expect(onB.ops, isEmpty);
  });

  group('two computers, one not updated yet', () {
    // As a build from before v30 writes a row: no `time` at all.
    Row old(String memo, {int at = 1}) => {
      'id': 7,
      'date': '2026-09-16',
      'payee_id': null,
      'memo': memo,
      'scheduled': 0,
      'made_how': 'typed',
      'made_on': 'a',
      'created_at': 1,
      'updated_at': at,
      'deleted_at': null,
    };
    LedgerRows ledger(Row t) => {
      'accounts': [
        for (final (i, type) in ['asset', 'expense'].indexed)
          {'id': i + 1, 'name': type, 'type': type, 'currency': 'MNT'},
      ],
      'transactions': [t],
      'entries': [
        for (final (i, amount) in [-100, 100].indexed)
          {
            'id': 70 + i,
            'transaction_id': 7,
            'account_id': i + 1,
            'amount_minor': amount,
            'currency': 'MNT',
            'rate': null,
            'cleared': 0,
            'import_key': null,
          },
      ],
    };

    test('its edit of the memo leaves the time given here', () {
      final before = old('');
      final mine = ledger({...old('', at: 2), 'time': '14:05'});
      final folded = foldChanges(mine, [
        FoldChange(
          tbl: 'transactions',
          pk: {'id': 7},
          op: 'update',
          before: before,
          after: old('Weekly', at: 3),
        ),
      ], mineSince: const []);
      final done = combine(
        base: folded.base,
        mine: mine,
        theirs: folded.theirs,
      );
      expect(done.conflict, isNull);
      final row = done.ops.where((o) => o.table == 'transactions').single.row;
      expect(row!['time'], '14:05');
      expect(row['memo'], 'Weekly');
    });

    test('one bank row brought in on both keeps the time, the same on '
        'each', () {
      final withTime = ledger({...old('Card'), 'time': '08:15'});
      final without = ledger(old('Card'));
      final none = <String, List<Row>>{
        'accounts': ledger(old(''))['accounts']!,
        'transactions': [],
        'entries': [],
      };
      final there = combine(base: none, mine: without, theirs: withTime);
      expect(there.conflict, isNull);
      expect(there.asks, isEmpty);
      expect(
        there.ops.where((o) => o.table == 'transactions').single.row!['time'],
        '08:15',
      );
      final here = combine(base: none, mine: withTime, theirs: without);
      expect(here.asks, isEmpty);
      expect(here.ops, isEmpty);
    });
  });
}

Future<bool> stillHolds(AppDatabase db, int bank, String time) async =>
    await db.openingHolding(bank, DateTime(2026, 9, 16), time: time) != null;
