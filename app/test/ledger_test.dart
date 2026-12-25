import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/phone_sync.dart' show PhoneBillPaid, tieBill;
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/forecast.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart' show Currency;
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:betterbudget/ui/entry_row.dart' show EditInitial, parseRowDate;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 9, 16);
  late AppDatabase db;
  late int checking;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await seedDemoIfEmpty(db, today);
    checking = (await db.loadLedger()).balanceSheetAccounts
        .firstWhere((a) => a.name == 'TDB Checking')
        .id;
  });
  tearDown(() => db.close());

  Future<int> categoryId(String name) async =>
      (await db.loadLedger()).categories.firstWhere((c) => c.name == name).id;

  test('every stored transaction sums to zero', () async {
    final rows = await db
        .customSelect(
          'SELECT transaction_id, SUM(amount_minor) s FROM entries GROUP BY transaction_id HAVING s != 0',
        )
        .get();
    expect(rows, isEmpty);
  });

  test('working, cleared and reconciled are different numbers', () async {
    final s = (await db.loadLedger()).summaryFor(checking);
    expect(s.working, 418245000);
    expect(s.cleared, 429885000);
    expect(s.reconciledOn, DateTime(2026, 9, 10));
  });

  test('register: running balance, transfers and splits', () async {
    final reg = (await db.loadLedger()).registerFor(checking);
    expect(reg.posted.last.balance, 418245000);
    final split = reg.posted.firstWhere((r) => r.kind == RowKind.split);
    expect(split.splitLines.map((l) => l.amount), [-6190000, -2450000]);
    expect(split.splitLines.fold(0, (s, l) => s + l.amount), split.amount);
    final transfer = reg.posted.lastWhere((r) => r.kind == RowKind.transfer);
    expect(transfer.payee, 'Khan Savings');
    expect(reg.scheduled.map((r) => r.date.day), [20, 25, 1, 10]);
  });

  test('unbalanced writes are refused and leave nothing behind', () async {
    final groceries = await categoryId('Groceries');
    await expectLater(
      db.postTransaction(
        date: today,
        payee: 'Broken',
        lines: [
          (accountId: checking, amount: -1000, cleared: Cleared.uncleared),
          (accountId: groceries, amount: 999, cleared: Cleared.uncleared),
        ],
      ),
      throwsA(isA<UnbalancedTransactionException>()),
    );
    final orphans = await db
        .customSelect("SELECT 1 FROM payees WHERE name = 'Broken'")
        .get();
    expect(orphans, isEmpty);
  });

  test(
    'future-dated entry is scheduled and does not move the balance',
    () async {
      final tuition = await categoryId('Tuition');
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 30),
        today: today,
        payee: 'МУИС',
        counterAccountId: tuition,
        amount: -210000000,
      );
      final ledger = await db.loadLedger();
      expect(ledger.summaryFor(checking).working, 418245000);
      expect(ledger.registerFor(checking).scheduled.length, 5);
    },
  );

  test('category edit, cleared toggle, soft delete and restore', () async {
    final ledger = await db.loadLedger();
    final unitel = ledger
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == 'Unitel');
    final utilities = await categoryId('Utilities');

    await db.setCategory(
      transactionId: unitel.txnId,
      accountId: checking,
      categoryId: utilities,
    );
    await db.toggleCleared(unitel.entryId);
    var row = (await db.loadLedger())
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == 'Unitel');
    expect(row.categoryLabel, 'Utilities');
    expect(row.cleared, Cleared.cleared);

    await db.softDelete(unitel.txnId);
    expect(
      (await db.loadLedger()).summaryFor(checking).working,
      418245000 + 3000000,
    );
    await db.restore(unitel.txnId);
    expect((await db.loadLedger()).summaryFor(checking).working, 418245000);
  });

  test('reconciled entries are locked against toggling', () async {
    final reg = (await db.loadLedger()).registerFor(checking);
    final salary = reg.posted.firstWhere((r) => r.payee == 'Altan Gadas LLC');
    await db.toggleCleared(salary.entryId);
    final after = (await db.loadLedger())
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.entryId == salary.entryId);
    expect(after.cleared, Cleared.reconciled);
  });

  test(
    'reconcile locks cleared rows through the date, only if they match',
    () async {
      final data = await db.loadLedger();
      final through = data.clearedThrough(checking, today);
      expect(through.balance, 429885000);

      // A statement that disagrees locks nothing.
      await expectLater(
        db.reconcile(
          accountId: checking,
          statementDate: today,
          today: today,
          balance: through.balance + 100,
        ),
        throwsA(
          isA<ReconcileMismatchException>().having((e) => e.off, 'off', 100),
        ),
      );
      expect(
        (await db.loadLedger()).summaryFor(checking).reconciledOn,
        DateTime(2026, 9, 10),
      );

      final done = await db.reconcile(
        accountId: checking,
        statementDate: today,
        today: today,
        balance: through.balance,
      );
      expect(done.entryIds, hasLength(through.toLock));
      var after = await db.loadLedger();
      expect(after.summaryFor(checking).reconciledOn, today);
      final posted = after.registerFor(checking).posted;
      // Cleared rows are now reconciled; uncleared ones are left alone.
      expect(posted.where((r) => r.cleared == Cleared.cleared), isEmpty);
      expect(
        posted.firstWhere((r) => r.payee == 'Unitel').cleared,
        Cleared.uncleared,
      );
      // Only this account's side of a transfer is locked.
      final savings = after.balanceSheetAccounts
          .firstWhere((a) => a.name == 'Khan Savings')
          .id;
      expect(
        after
            .registerFor(savings)
            .posted
            .lastWhere((r) => r.kind == RowKind.transfer)
            .cleared,
        Cleared.cleared,
      );

      await db.unreconcile(done);
      after = await db.loadLedger();
      expect(after.summaryFor(checking).reconciledOn, DateTime(2026, 9, 10));
      expect(after.clearedThrough(checking, today).toLock, through.toLock);
    },
  );

  test('a transfer reconciled on one side is locked from the other', () async {
    var data = await db.loadLedger();
    await db.reconcile(
      accountId: checking,
      statementDate: today,
      today: today,
      balance: data.clearedThrough(checking, today).balance,
    );
    data = await db.loadLedger();
    final savings = data.balanceSheetAccounts
        .firstWhere((a) => a.name == 'Khan Savings')
        .id;
    final row = data
        .registerFor(savings)
        .posted
        .lastWhere((r) => r.kind == RowKind.transfer);
    expect(row.cleared, Cleared.cleared);
    expect(row.lockedIn, 'TDB Checking');
    expect(row.locked, isTrue);

    await expectLater(
      db.editTransaction(
        transactionId: row.txnId,
        accountId: savings,
        date: row.date,
        today: today,
        amount: row.amount + 100,
      ),
      throwsA(isA<LockedException>()),
    );
    expect(await db.softDeleteMany([row.txnId]), isEmpty);
    // Its own cleared state still changes.
    expect(await db.setClearedMany({row.entryId: Cleared.uncleared}), {
      row.entryId: Cleared.cleared,
    });
  });

  test('reconciles unwind newest first, in any later session', () async {
    // The seed's 09.10 reconcile, as if from an earlier session.
    var data = await db.loadLedger();
    final done = await db.reconcile(
      accountId: checking,
      statementDate: today,
      today: today,
      balance: data.clearedThrough(checking, today).balance,
    );

    final newest = await db.unreconcileLast(checking);
    expect(newest.statements.single.id, done.statements.single.id);
    expect(newest.entryIds, unorderedEquals(done.entryIds));
    data = await db.loadLedger();
    expect(data.summaryFor(checking).reconciledOn, DateTime(2026, 9, 10));
    // Rows from the older reconcile stay locked.
    final salary = data
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == 'Altan Gadas LLC');
    expect(salary.cleared, Cleared.reconciled);
    expect(salary.latestReconcile, isTrue);

    final older = await db.unreconcileLast(checking);
    expect(older.entryIds, hasLength(5));
    data = await db.loadLedger();
    expect(data.summaryFor(checking).reconciledOn, isNull);
    // Nothing stays locked: the seed's other sides were never reconciled.
    expect(
      data
          .registerFor(checking)
          .posted
          .where((r) => r.cleared == Cleared.reconciled),
      isEmpty,
    );

    // A later reconcile that locked nothing goes with it.
    await db.relock(older);
    data = await db.loadLedger();
    final empty = await db.reconcile(
      accountId: checking,
      statementDate: DateTime(2026, 9, 11),
      today: today,
      balance: data.clearedThrough(checking, DateTime(2026, 9, 11)).balance,
    );
    expect(empty.entryIds, isEmpty);
    expect(
      (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.payee == 'Altan Gadas LLC')
          .latestReconcile,
      isTrue,
    );
    final both = await db.unreconcileLast(checking);
    expect(both.statements, hasLength(2));
    expect((await db.loadLedger()).summaryFor(checking).reconciledOn, isNull);
    await db.relock(both);
    data = await db.loadLedger();
    expect(data.summaryFor(checking).reconciledOn, DateTime(2026, 9, 11));
    expect(
      data
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.payee == 'Altan Gadas LLC')
          .reconciledOn,
      DateTime(2026, 9, 10),
    );
  });

  test('a row looks locked exactly when the database refuses it', () async {
    Future<void> check() async {
      final data = await db.loadLedger();
      for (final account in data.balanceSheetAccounts) {
        final reg = data.registerFor(account.id);
        for (final r in [...reg.posted, ...reg.scheduled]) {
          Object? error;
          try {
            await db.transaction(() async {
              // Moving the date is what a lock refuses.
              await db.editTransaction(
                transactionId: r.txnId,
                accountId: account.id,
                date: r.date.subtract(const Duration(days: 1)),
                today: today,
                payee: r.txnPayee,
                memo: r.memo,
              );
              // Only probing: roll the edit back.
              throw const _Rollback();
            });
          } catch (e) {
            error = e;
          }
          expect(
            error is LockedException,
            r.locked,
            reason: '${account.name} · ${r.payee} ${r.date}',
          );
        }
      }
    }

    // Only account sides are reconciled, and each by a statement.
    final stray = await db
        .customSelect(
          'SELECT e.id FROM entries e JOIN accounts a ON a.id = e.account_id '
          'WHERE e.cleared = ${Cleared.reconciled.index} AND '
          "(a.type NOT IN ('asset', 'liability') OR e.reconciliation_id IS NULL)",
        )
        .get();
    expect(stray, isEmpty);
    await check();
    await db.unreconcileLast(checking);
    await check();
    final data = await db.loadLedger();
    for (final a in data.balanceSheetAccounts) {
      expect(data.registerFor(a.id).posted.where((r) => r.locked), isEmpty);
    }
  });

  test('the database refuses statement dates out of order', () async {
    final data = await db.loadLedger();
    await expectLater(
      db.reconcile(
        accountId: checking,
        statementDate: today.add(const Duration(days: 1)),
        today: today,
        balance: data.clearedThrough(checking, today).balance,
      ),
      throwsA(isA<ReconcileDateException>()),
    );
    // The seed's last statement is 09.10.
    await expectLater(
      db.reconcile(
        accountId: checking,
        statementDate: DateTime(2026, 9, 9),
        today: today,
        balance: data.clearedThrough(checking, DateTime(2026, 9, 9)).balance,
      ),
      throwsA(
        isA<ReconcileDateException>().having(
          (e) => e.message,
          'message',
          'Already reconciled through 09.10',
        ),
      ),
    );
  });

  test(
    'restoring a snapshot keeps later clears, and refuses a locked row',
    () async {
      final reg = (await db.loadLedger()).registerFor(checking);
      final unitel = reg.posted.firstWhere((r) => r.payee == 'Unitel');
      final before = await db.snapshot(unitel.txnId);
      await db.editTransaction(
        transactionId: unitel.txnId,
        accountId: checking,
        date: unitel.date,
        today: today,
        payee: 'Mobicom',
        amount: -3500000,
      );
      await db.setClearedMany({unitel.entryId: Cleared.cleared});
      await db.restoreSnapshot(before);
      var row = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == unitel.txnId);
      expect(row.payee, 'Unitel');
      expect(row.amount, -3000000);
      expect(row.cleared, Cleared.cleared);

      await db.editTransaction(
        transactionId: unitel.txnId,
        accountId: checking,
        date: unitel.date,
        today: today,
        payee: 'Mobicom',
        amount: -3500000,
      );
      final edited = await db.snapshot(unitel.txnId);
      await db.restoreSnapshot(before);
      final original = await db.snapshot(unitel.txnId);
      await db.reconcile(
        accountId: checking,
        statementDate: today,
        today: today,
        balance: (await db.loadLedger())
            .clearedThrough(checking, today)
            .balance,
      );
      // Reconciled: an amount can't come back, but a payee can.
      await expectLater(
        db.restoreSnapshot(edited),
        throwsA(isA<LockedException>()),
      );
      await db.editTransaction(
        transactionId: unitel.txnId,
        accountId: checking,
        date: unitel.date,
        today: today,
        payee: 'Unitel LLC',
      );
      await db.restoreSnapshot(original);
      row = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == unitel.txnId);
      expect(row.cleared, Cleared.reconciled);
      expect(row.payee, 'Unitel');
      expect(row.amount, -3000000);
    },
  );

  test('the off-by hint names the one row that explains it', () async {
    var data = await db.loadLedger();
    final unitel = data
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == 'Unitel');
    // The bank is ₮30,000 lower: Unitel cleared there.
    var hint = data.reconcileHint(checking, today, unitel.amount);
    expect(hint?.txnId, unitel.txnId);
    expect(hint?.cause, ReconcileCause.notCleared);
    // Nothing that size: no guess.
    expect(data.reconcileHint(checking, today, 123), isNull);

    // Sakura Coffee cleared here but not at the bank: the bank is higher.
    final coffee = data
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == 'Sakura Coffee');
    hint = data.reconcileHint(checking, today, -coffee.amount);
    expect(hint?.cause, ReconcileCause.clearedEarly);

    // A cleared row dated after the statement date isn't counted.
    final through = coffee.date.subtract(const Duration(days: 1));
    data = await db.loadLedger();
    hint = data.reconcileHint(checking, through, coffee.amount);
    expect(hint?.cause, ReconcileCause.datedAfter);
  });

  test('the cleared balance runs over cleared rows only', () async {
    final data = await db.loadLedger();
    final posted = data.registerFor(checking).posted;
    expect(
      posted.last.clearedBalance,
      data.clearedThrough(checking, today).balance,
    );
    final unitel = posted.firstWhere((r) => r.payee == 'Unitel');
    final i = posted.indexOf(unitel);
    expect(unitel.clearedBalance, posted[i - 1].clearedBalance);
  });

  test('an adjustment makes a reconcile match, and undoes with it', () async {
    var data = await db.loadLedger();
    final cleared = data.clearedThrough(checking, today);
    final done = await db.reconcile(
      accountId: checking,
      statementDate: today,
      today: today,
      balance: cleared.balance - 3000,
      adjust: true,
    );
    expect(done.adjustmentTxnId, isNotNull);
    expect(done.entryIds, hasLength(cleared.toLock + 1));
    data = await db.loadLedger();
    final adjustment = data
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.txnId == done.adjustmentTxnId);
    expect(adjustment.payee, 'Reconcile adjustment');
    expect(adjustment.amount, -3000);
    expect(adjustment.cleared, Cleared.reconciled);
    // Not spending: it sits against an equity account, not a category.
    expect(adjustment.kind, RowKind.opening);
    expect(adjustment.categoryLabel, 'Balance adjustments');
    expect(
      data.categories.map((c) => c.name),
      isNot(contains('Balance adjustments')),
    );
    expect(
      data.clearedThrough(checking, today).balance,
      cleared.balance - 3000,
    );

    await db.unreconcile(done);
    data = await db.loadLedger();
    expect(
      data
          .registerFor(checking)
          .posted
          .where((r) => r.txnId == done.adjustmentTxnId),
      isEmpty,
    );
    expect(data.clearedThrough(checking, today).balance, cleared.balance);

    await db.relock(done);
    data = await db.loadLedger();
    expect(data.summaryFor(checking).reconciledOn, today);
    expect(
      data.clearedThrough(checking, today).balance,
      cleared.balance - 3000,
    );

    // Without adjust, the same statement is still refused.
    await db.unreconcile(done);
    await expectLater(
      db.reconcile(
        accountId: checking,
        statementDate: today,
        today: today,
        balance: cleared.balance - 3000,
      ),
      throwsA(isA<ReconcileMismatchException>()),
    );
  });

  test('a payee nobody remembered starts in no category', () async {
    // Its last row was Dining out; that's not a reason (owner, 2026-10-26).
    expect(await db.suggestedCategory('Sakura Coffee', checking), isNull);
  });

  test('bulk cleared skips reconciled and returns what it changed', () async {
    final reg = (await db.loadLedger()).registerFor(checking).posted;
    final unitel = reg.firstWhere((r) => r.payee == 'Unitel');
    final salary = reg.firstWhere((r) => r.payee == 'Altan Gadas LLC');
    final previous = await db.setClearedMany({
      unitel.entryId: Cleared.cleared,
      salary.entryId: Cleared.uncleared,
    });
    expect(previous, {unitel.entryId: Cleared.uncleared});
    expect((await db.loadLedger()).summaryFor(checking).unclearedCount, 1);
    await db.setClearedMany(previous);
    expect((await db.loadLedger()).summaryFor(checking).unclearedCount, 2);
  });

  test(
    'bulk categorize leaves splits and transfers alone, and undoes',
    () async {
      final reg = (await db.loadLedger()).registerFor(checking).posted;
      final ids = reg
          .where((r) => r.date == today || r.kind == RowKind.transfer)
          .map((r) => r.txnId)
          .toList();
      final gifts = await categoryId('Gifts');
      final previous = await db.setCategoryMany(
        transactionIds: ids,
        accountId: checking,
        categoryId: gifts,
      );
      expect(
        previous.length,
        1,
      ); // Unitel only: the split and transfers are skipped
      var after = (await db.loadLedger()).registerFor(checking).posted;
      expect(
        after.firstWhere((r) => r.payee == 'Unitel').categoryLabel,
        'Gifts',
      );
      expect(after.where((r) => r.kind == RowKind.transfer).length, 2);
      await db.restoreCategories(previous, checking);
      after = (await db.loadLedger()).registerFor(checking).posted;
      expect(
        after.firstWhere((r) => r.payee == 'Unitel').categoryLabel,
        'Phone & internet',
      );
    },
  );

  test('delete skips reconciled transactions', () async {
    final reg = (await db.loadLedger()).registerFor(checking).posted;
    final unitel = reg.firstWhere((r) => r.payee == 'Unitel');
    final salary = reg.firstWhere((r) => r.payee == 'Altan Gadas LLC');
    expect(await db.softDeleteMany([unitel.txnId, salary.txnId]), [
      unitel.txnId,
    ]);
    await expectLater(
      db.softDelete(salary.txnId),
      throwsA(isA<LockedException>()),
    );
    final left = (await db.loadLedger()).registerFor(checking).posted;
    expect(left.map((r) => r.payee), contains('Altan Gadas LLC'));
    expect(left.map((r) => r.payee), isNot(contains('Unitel')));
  });

  test('bulk delete and restore', () async {
    final ids = (await db.loadLedger())
        .registerFor(checking)
        .posted
        .where((r) => r.date == today)
        .map((r) => r.txnId)
        .toList();
    await db.softDeleteMany(ids);
    expect(
      (await db.loadLedger()).summaryFor(checking).working,
      418245000 + 3000000 + 8640000,
    );
    await db.restoreMany(ids);
    expect((await db.loadLedger()).summaryFor(checking).working, 418245000);
  });

  test('a daylight-saving change doesn\'t shorten a count of days', () {
    // 23-hour and 25-hour local days still count as one each.
    expect(daysBefore(DateTime(2026, 3, 8), DateTime(2026, 3, 22)), 14);
    expect(daysBefore(DateTime(2026, 10, 25), DateTime(2026, 11, 8)), 14);
  });

  group('moving to another account', () {
    Future<int> account(String name) async => (await db.loadLedger())
        .balanceSheetAccounts
        .firstWhere((a) => a.name == name)
        .id;
    Future<RegisterRow> row(int account, String payee) async =>
        (await db.loadLedger())
            .registerFor(account)
            .posted
            .firstWhere((r) => r.payee == payee);

    test('moves one side, uncleared there; undo and redo', () async {
      final khan = await account('Khan Savings');
      final sakura = await row(checking, 'Sakura Coffee'); // cleared
      final before = (await db.loadLedger()).summaryFor(khan).working;
      final move = await db.moveToAccount(
        transactionId: sakura.txnId,
        fromAccountId: checking,
        toAccountId: khan,
      );
      var data = await db.loadLedger();
      expect(
        data.registerFor(checking).posted.map((r) => r.payee),
        isNot(contains('Sakura Coffee')),
      );
      final moved = await row(khan, 'Sakura Coffee');
      expect(moved.cleared, Cleared.uncleared);
      expect(moved.categoryLabel, 'Dining out');
      expect(moved.date, sakura.date);
      expect(data.summaryFor(khan).working, before - 800000);

      await db.undoMove(move);
      data = await db.loadLedger();
      expect((await row(checking, 'Sakura Coffee')).cleared, Cleared.cleared);
      expect(data.summaryFor(khan).working, before);

      await db.redoMove(move);
      expect((await row(khan, 'Sakura Coffee')).cleared, Cleared.uncleared);
      // Undo is refused once it's somewhere else than the move left it.
      await db.undoMove(move);
      await expectLater(db.undoMove(move), throwsA(isA<LockedException>()));
    });

    test('a transfer moves its side, but not onto its other side', () async {
      final khan = await account('Khan Savings');
      final cash = await account('Cash wallet');
      final transfer = await row(checking, 'Khan Savings');
      await expectLater(
        db.moveToAccount(
          transactionId: transfer.txnId,
          fromAccountId: checking,
          toAccountId: khan,
        ),
        throwsA(isA<LockedException>()),
      );
      await db.moveToAccount(
        transactionId: transfer.txnId,
        fromAccountId: checking,
        toAccountId: cash,
      );
      final fromCash = (await db.loadLedger())
          .registerFor(khan)
          .posted
          .firstWhere((r) => r.txnId == transfer.txnId);
      expect(fromCash.payee, 'Cash wallet');
      expect(fromCash.amount, 50000000);
    });

    test('refused from the unlocked side of a reconciled transfer, and for '
        'opening balances', () async {
      final khan = await account('Khan Savings');
      final cash = await account('Cash wallet');
      // The card payment is reconciled on TDB Checking's side only.
      final visa = await account('Golomt Visa');
      final payment = (await db.loadLedger())
          .registerFor(visa)
          .posted
          .firstWhere((r) => r.kind == RowKind.transfer);
      expect(payment.lockedIn, 'TDB Checking');
      await expectLater(
        db.moveToAccount(
          transactionId: payment.txnId,
          fromAccountId: visa,
          toAccountId: khan,
        ),
        throwsA(isA<LockedException>()),
      );
      final opening = (await db.loadLedger())
          .registerFor(cash)
          .posted
          .firstWhere((r) => r.kind == RowKind.opening);
      await expectLater(
        db.moveToAccount(
          transactionId: opening.txnId,
          fromAccountId: cash,
          toAccountId: khan,
        ),
        throwsA(isA<LockedException>()),
      );
    });

    test(
      'redo is refused once the row was reconciled after the undo',
      () async {
        final khan = await account('Khan Savings');
        final unitel = await row(checking, 'Unitel');
        final move = await db.moveToAccount(
          transactionId: unitel.txnId,
          fromAccountId: checking,
          toAccountId: khan,
        );
        await db.undoMove(move);
        await db.setClearedMany({unitel.entryId: Cleared.cleared});
        final cleared = (await db.loadLedger()).clearedThrough(checking, today);
        await db.reconcile(
          accountId: checking,
          statementDate: today,
          today: today,
          balance: cleared.balance,
        );
        await expectLater(db.redoMove(move), throwsA(isA<LockedException>()));
      },
    );

    test('refused for reconciled rows and for categories', () async {
      final khan = await account('Khan Savings');
      final salary = await row(checking, 'Altan Gadas LLC');
      await expectLater(
        db.moveToAccount(
          transactionId: salary.txnId,
          fromAccountId: checking,
          toAccountId: khan,
        ),
        throwsA(isA<LockedException>()),
      );
      final unitel = await row(checking, 'Unitel');
      await expectLater(
        db.moveToAccount(
          transactionId: unitel.txnId,
          fromAccountId: checking,
          toAccountId: await categoryId('Groceries'),
        ),
        throwsA(isA<NotFoundException>()),
      );
    });
  });

  test(
    'a card reconciles against what is owed, as a negative balance',
    () async {
      final visa = (await db.loadLedger()).balanceSheetAccounts
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      // The bank says ₮640,200 owed; typed positive, stored as the card's -.
      await expectLater(
        db.reconcile(
          accountId: visa,
          statementDate: today,
          today: today,
          balance: 64020000,
        ),
        throwsA(
          isA<ReconcileMismatchException>().having(
            (e) => e.off,
            'off',
            128040000,
          ),
        ),
      );
      // Owing ₮650,200: ₮10,000 more owed, so the adjustment adds to the debt.
      final done = await db.reconcile(
        accountId: visa,
        statementDate: today,
        today: today,
        balance: -65020000,
        adjust: true,
      );
      final data = await db.loadLedger();
      expect(data.summaryFor(visa).cleared, -65020000);
      final adjustment = data
          .registerFor(visa)
          .posted
          .firstWhere((r) => r.txnId == done.adjustmentTxnId);
      expect(adjustment.amount, -1000000);
      expect(adjustment.cleared, Cleared.reconciled);
      await db.unreconcile(done);
      expect((await db.loadLedger()).summaryFor(visa).cleared, -64020000);
    },
  );

  test('a big register is built once per account, quickly', () {
    // 20,000 rows with a reconcile every 100: every row once looked up the
    // newest reconcile across the whole ledger.
    final accounts = [
      const AccountInfo(id: 1, name: 'Checking', type: AccountType.asset),
      const AccountInfo(id: 2, name: 'Food', type: AccountType.expense),
    ];
    final txns = [
      for (var i = 0; i < 20000; i++)
        TxnData(
          id: i + 1,
          date: DateTime(2020).add(Duration(days: i ~/ 10)),
          payee: 'Shop $i',
          entries: [
            EntryData(
              id: 2 * i + 1,
              accountId: 1,
              amount: -1000,
              cleared: i < 19000 ? Cleared.reconciled : Cleared.cleared,
              reconciliationId: i < 19000 ? i ~/ 100 + 1 : null,
            ),
            EntryData(id: 2 * i + 2, accountId: 2, amount: 1000),
          ],
        ),
    ];
    final data = LedgerData(
      accounts: accounts,
      txns: txns,
      reconciliations: [
        for (var r = 0; r < 190; r++)
          Reconciliation(
            id: r + 1,
            accountId: 1,
            statementDate: DateTime(2020).add(Duration(days: r * 10 + 9)),
            balance: 0,
          ),
      ],
    );
    final clock = Stopwatch()..start();
    final register = data.registerFor(1);
    // Was over 5 s; generous so a slow machine doesn't fail it.
    expect(clock.elapsedMilliseconds, lessThan(2500));
    expect(register.posted, hasLength(20000));
    expect(register.posted.where((r) => r.latestReconcile), hasLength(100));
    // A rebuild (a keystroke in search) gets the same rows back.
    expect(identical(data.registerFor(1), register), isTrue);
  });

  test(
    'confirming with a different amount and date posts what happened',
    () async {
      final rent = (await db.loadLedger())
          .registerFor(checking)
          .scheduled
          .first;
      final before = await db.snapshot(rent.txnId);
      await expectLater(
        db.editTransaction(
          transactionId: rent.txnId,
          accountId: checking,
          date: DateTime(2026, 9, 17),
          today: today,
          amount: -185000000,
          confirm: true,
        ),
        throwsA(isA<LockedException>()),
      );
      await db.editTransaction(
        transactionId: rent.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 15),
        today: today,
        payee: rent.payee,
        memo: rent.memo,
        amount: -185000000,
        confirm: true,
      );
      final ledger = await db.loadLedger();
      final posted = ledger
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == rent.txnId);
      expect(posted.amount, -185000000);
      expect(posted.date, DateTime(2026, 9, 15));
      expect(posted.categoryLabel, 'Housing');
      expect(ledger.registerFor(checking).scheduled, hasLength(3));
      await db.restoreSnapshot(before);
      final back = (await db.loadLedger())
          .registerFor(checking)
          .scheduled
          .first;
      expect(
        (back.txnId, back.amount, back.date),
        (rent.txnId, -180000000, rent.date),
      );
    },
  );

  test(
    'money in confirmed short can keep the rest owed; bills never',
    () async {
      Future<RegisterRow> scheduled(String payee) async =>
          (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .firstWhere((r) => r.payee == payee);
      final salary = await scheduled('Altan Gadas LLC'); // +₮2,500,000, 10.10
      final owedId = await db.editTransaction(
        transactionId: salary.txnId,
        accountId: checking,
        date: today,
        today: today,
        payee: 'Altan Gadas LLC',
        memo: salary.memo,
        amount: 125000000,
        confirm: true,
        keepOwed: true,
      );
      expect(owedId, isNotNull);
      final ledger = await db.loadLedger();
      final owed = ledger
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == owedId);
      expect(owed.amount, 125000000);
      expect(owed.date, DateTime(2026, 10, 10));
      expect(owed.categoryLabel, 'Income');
      expect(owed.payee, 'Altan Gadas LLC');
      expect(owed.memo, salary.memo);
      expect(
        ledger
            .registerFor(checking)
            .posted
            .firstWhere((r) => r.txnId == salary.txnId)
            .amount,
        125000000,
      );
      expect(await db.customSelect(AppDatabase.unbalancedSql).get(), isEmpty);

      // Kept with the payee as corrected while confirming.
      expect(owed.txnPayee, 'Altan Gadas LLC');

      // A transfer moved short is the user's own call: nothing kept.
      final savings = ledger.balanceSheetAccounts
          .firstWhere((a) => a.name == 'Khan Savings')
          .id;
      final moveIn = await db.postTransaction(
        date: DateTime(2026, 9, 20),
        scheduled: true,
        lines: [
          (accountId: checking, amount: 100000000, cleared: Cleared.uncleared),
          (accountId: savings, amount: -100000000, cleared: Cleared.uncleared),
        ],
      );
      expect(
        await db.editTransaction(
          transactionId: moveIn,
          accountId: checking,
          date: today,
          today: today,
          amount: 50000000,
          confirm: true,
          keepOwed: true,
        ),
        isNull,
      );

      // Not short: nothing kept.
      final refund = await db.postTransaction(
        date: DateTime(2026, 9, 18),
        payee: 'Nomin',
        scheduled: true,
        lines: [
          (accountId: checking, amount: 3000000, cleared: Cleared.uncleared),
          (
            accountId: await categoryId('Clothing'),
            amount: -3000000,
            cleared: Cleared.uncleared,
          ),
        ],
      );
      expect(
        await db.editTransaction(
          transactionId: refund,
          accountId: checking,
          date: today,
          today: today,
          payee: 'Nomin',
          amount: 3000000,
          confirm: true,
          keepOwed: true,
        ),
        isNull,
      );

      // A bill that came in lower owes nothing more, even if asked.
      final rent = await scheduled('Zaisan Residence');
      expect(
        await db.editTransaction(
          transactionId: rent.txnId,
          accountId: checking,
          date: today,
          today: today,
          payee: rent.payee,
          amount: -170000000,
          confirm: true,
          keepOwed: true,
        ),
        isNull,
      );
    },
  );

  test(
    'confirm dates late money in today; late bills keep their due date',
    () async {
      final scheduled = (await db.loadLedger()).registerFor(checking).scheduled;
      final rent = scheduled.first; // 09.20
      final salary = scheduled.last; // 10.10
      final later = DateTime(2026, 10, 12);
      expect(EditInitial.fromRow(salary, confirmingOn: later).date, later);
      expect(EditInitial.fromRow(rent, confirmingOn: later).date, rent.date);
      // Not due yet: today, either way.
      expect(EditInitial.fromRow(rent, confirmingOn: today).date, today);
    },
  );

  test('old uncleared and overdue scheduled rows get a note', () {
    RegisterRow row(
      DateTime date, {
      bool scheduled = false,
      Cleared c = Cleared.uncleared,
    }) => RegisterRow(
      txnId: 1,
      entryId: 1,
      date: date,
      payee: 'X',
      memo: '',
      amount: -100,
      cleared: c,
      scheduled: scheduled,
      kind: RowKind.simple,
      categoryLabel: 'Y',
      categoryId: 2,
      splitLines: const [],
    );
    DateTime ago(int d) => DateTime(today.year, today.month, today.day - d);
    // Never reconciled: by age, a card's later than a bank account's.
    const bank = (statement: null, owed: false);
    const card = (statement: null, owed: true);
    expect(unclearedDoubt(row(ago(13)), today, bank), isNull);
    expect(unclearedDoubt(row(ago(14)), today, bank), (
      statement: null,
      days: 14,
    ));
    expect(unclearedDoubt(row(ago(29)), today, card), isNull);
    expect(unclearedDoubt(row(ago(30)), today, card)?.days, 30);
    expect(
      unclearedDoubt(row(ago(40), c: Cleared.cleared), today, bank),
      isNull,
    );
    // Reconciled: what the statement should have had, however old. A row
    // from its last days may be a hold the statement was too early for.
    final statement = (statement: ago(20), owed: false);
    expect(unclearedDoubt(row(ago(23)), today, statement), (
      statement: ago(20),
      days: null,
    ));
    expect(unclearedDoubt(row(ago(22)), today, statement), isNull);
    expect(unclearedDoubt(row(ago(19)), today, statement), isNull);
    // A card's hold sits a month: the statement has to be that much later.
    final cardStatement = (statement: ago(10), owed: true);
    expect(unclearedDoubt(row(ago(39)), today, cardStatement), isNull);
    expect(
      unclearedDoubt(row(ago(40)), today, cardStatement)?.statement,
      ago(10),
    );
    // Reconciled once, long ago: rows since then say their age, late.
    final old = (statement: ago(90), owed: false);
    expect(unclearedDoubt(row(ago(44)), today, old), isNull);
    expect(unclearedDoubt(row(ago(45)), today, old), (
      statement: null,
      days: 45,
    ));
    // Cash: nothing ever clears it.
    expect(unclearedDoubt(row(ago(400)), today, null), isNull);
    expect(overdueNote(row(today, scheduled: true), today), isNull);
    expect(overdueNote(row(ago(1), scheduled: true), today), 'due yesterday');
    expect(overdueNote(row(ago(7), scheduled: true), today), 'due 7 days ago');
    expect(overdueNote(row(ago(7)), today), isNull);
  });

  test('a row is tied to a plan as its bill, and untied', () async {
    final ledger = await db.loadLedger();
    final row = ledger.txns.firstWhere((t) => !t.scheduled);
    final category = ledger.categories.first.id;
    expect(await db.setPlanBill(row.id, category), isNull);
    expect(
      (await db.loadLedger()).txns
          .firstWhere((t) => t.id == row.id)
          .planCategoryId,
      category,
    );
    expect(await db.setPlanBill(row.id, null), category);
    expect(
      (await db.loadLedger()).txns
          .firstWhere((t) => t.id == row.id)
          .planCategoryId,
      isNull,
    );
  });

  test('how a payment fits its bill', () {
    ({BillFit fit, int bills}) fit(int paid) => billFit(-4150000, -paid);
    expect(fit(4150000), (fit: BillFit.paid, bills: 1));
    expect(fit(3800000), (fit: BillFit.paid, bills: 1)); // a little low
    expect(fit(6000000), (fit: BillFit.paid, bills: 1)); // winter
    expect(fit(2500000), (fit: BillFit.part, bills: 1));
    expect(fit(500000), (fit: BillFit.small, bills: 1)); // a top-up
    expect(fit(7000000), (fit: BillFit.more, bills: 1));
    expect(fit(8300000), (fit: BillFit.several, bills: 2));
    expect(fit(12450000), (fit: BillFit.several, bills: 3));
  });

  test('a bill is found by a row in Not categorized of exactly its amount, '
      'in its account, from 3 days before to 10 after; asked, never paid '
      'without asking (#558)', () {
    AccountInfo account(int id, AccountType type, [String? name]) =>
        AccountInfo(id: id, name: name ?? 'A$id', type: type);
    const tithing = 3, none = 4, groceries = 5;
    TxnData txn(
      int id,
      int day, {
      int from = 1,
      int to = none,
      bool scheduled = false,
      int amount = -10000000,
      int? plan,
    }) => TxnData(
      id: id,
      date: DateTime(2026, 11, day),
      payee: scheduled ? null : 'POS Purchase',
      scheduled: scheduled,
      planCategoryId: plan,
      entries: [
        EntryData(id: id * 10, accountId: from, amount: amount),
        EntryData(id: id * 10 + 1, accountId: to, amount: -amount),
      ],
    );
    final plan = CategoryPlan(
      categoryId: tithing,
      kind: PlanKind.byDate,
      amount: 10000000,
      start: DateTime(2026, 10, 1),
      due: DateTime(2026, 10, 16),
      everyMonths: 1,
      paidFrom: 1,
    );
    Map<int, BillPayment> found(List<TxnData> txns) => billPayments(
      LedgerData(
        accounts: [
          account(1, AccountType.asset),
          account(2, AccountType.asset),
          account(tithing, AccountType.expense, 'Tithing'),
          account(none, AccountType.expense, 'Not categorized'),
          account(groceries, AccountType.expense),
        ],
        txns: txns,
        plans: [plan],
      ),
      DateTime(2026, 11, 22),
      uncategorizedId: none,
    );
    Map<int, int> paid(List<TxnData> txns) =>
        found(txns).map((k, v) => MapEntry(k, v.row.txnId));

    final bill = txn(1, 16, to: tithing, scheduled: true, plan: tithing);
    // The owner's: the bank's row four days after the bill.
    final p = found([bill, txn(5, 20)])[1]!;
    expect(p.row.txnId, 5);
    expect(p.fit, BillFit.paid);
    expect(billFoundByAmount(p), isTrue);
    // From 3 days before to 10 after.
    expect(paid([bill, txn(5, 13)]), {1: 5});
    expect(paid([bill, txn(5, 12)]), isEmpty);
    expect(paid([bill, txn(5, 26)]), {1: 5});
    expect(paid([bill, txn(5, 27)]), isEmpty);
    // Only exactly the amount, only in the bill's account, only Not
    // categorized.
    expect(paid([bill, txn(5, 20, amount: -10000100)]), isEmpty);
    expect(paid([bill, txn(5, 20, from: 2)]), isEmpty);
    expect(paid([bill, txn(5, 20, to: groceries)]), isEmpty);
    // A row filed under Tithing goes first, and isn't asked about.
    final filed = found([bill, txn(5, 18), txn(6, 19, to: tithing)])[1]!;
    expect(filed.row.txnId, 6);
    expect(billFoundByAmount(filed), isFalse);
  });

  test(
    'a row in a bill’s category pays the bill of its date, in any '
    'account; the soonest bill first, each row once; No kept as a setting',
    () {
      AccountInfo account(int id, AccountType type) =>
          AccountInfo(id: id, name: 'A$id', type: type);
      const phone = 3, groceries = 4;
      TxnData txn(
        int id,
        int day, {
        int month = 9,
        int from = 1,
        int to = phone,
        bool scheduled = false,
        int amount = -4150000,
        int? plan,
      }) => TxnData(
        id: id,
        date: DateTime(2026, month, day),
        payee: scheduled ? null : 'МОБИКОМ',
        scheduled: scheduled,
        planCategoryId: plan,
        entries: [
          EntryData(id: id * 10, accountId: from, amount: amount),
          EntryData(id: id * 10 + 1, accountId: to, amount: -amount),
        ],
      );
      final plan = CategoryPlan(
        categoryId: phone,
        kind: PlanKind.byDate,
        amount: 4150000,
        start: DateTime(2026, 8, 1),
        due: DateTime(2026, 8, 15),
        everyMonths: 1,
        paidFrom: 1,
      );
      Map<int, (int, BillFit)> paid(
        List<TxnData> txns, {
        Map<String, String> prefs = const {},
        DateTime? today,
      }) => billPayments(
        LedgerData(
          accounts: [
            account(1, AccountType.asset),
            account(2, AccountType.asset),
            account(phone, AccountType.expense),
            account(groceries, AccountType.expense),
          ],
          txns: txns,
          prefs: prefs,
          plans: [plan],
        ),
        today ?? DateTime(2026, 9, 16),
      ).map((k, v) => MapEntry(k, (v.row.txnId, v.fit)));

      final bill = txn(1, 15, scheduled: true, plan: phone);
      // Paid from the other account, two days early, under the bank's name.
      expect(paid([bill, txn(5, 13, from: 2)]), {1: (5, BillFit.paid)});
      // In another category it isn't the bill.
      expect(paid([bill, txn(5, 13, to: groceries)]), isEmpty);
      // The first in the bill's time pays it; a later top-up is spending.
      expect(paid([bill, txn(5, 10), txn(6, 20, amount: -500000)]), {
        1: (5, BillFit.paid),
      });
      // A month off is another month's bill.
      expect(paid([bill, txn(5, 13, month: 8)]), isEmpty);
      // Late, it takes a row after its date, up to the next bill's.
      expect(paid([bill, txn(5, 3, month: 10)], today: DateTime(2026, 10, 5)), {
        1: (5, BillFit.paid),
      });
      // Already a bill's, or said No to, it isn't asked about.
      expect(paid([bill, txn(5, 13, plan: phone)]), isEmpty);
      expect(paid([bill, txn(5, 13)], prefs: {billNotItKey(1): '5'}), isEmpty);
      expect(billNotIt({billNotItKey(1): '5,8'}, 1), {5, 8});
      // Far from the bill's amount: still that row, for the person to say.
      expect(paid([bill, txn(5, 13, amount: -500000)]), {
        1: (5, BillFit.small),
      });
      expect(paid([bill, txn(5, 13, amount: -8300000)]), {
        1: (5, BillFit.several),
      });
      // Money in never pays a bill.
      expect(paid([bill, txn(5, 13, amount: 4150000)]), isEmpty);
    },
  );

  test(
    'a bill that won\u2019t come isn\u2019t the one after: a payment past its '
    'date is still the overdue bill\u2019s (#363)',
    () {
      const phone = 3;
      TxnData txn(int id, int month, int day, {bool scheduled = false}) =>
          TxnData(
            id: id,
            date: DateTime(2026, month, day),
            payee: scheduled
                ? null
                : '\u041c\u041e\u0411\u0418\u041a\u041e\u041c',
            scheduled: scheduled,
            planCategoryId: scheduled ? phone : null,
            entries: [
              EntryData(id: id * 10, accountId: 1, amount: -4150000),
              EntryData(id: id * 10 + 1, accountId: phone, amount: 4150000),
            ],
          );
      final plan = CategoryPlan(
        categoryId: phone,
        kind: PlanKind.byDate,
        amount: 4150000,
        start: DateTime(2026, 8, 1),
        due: DateTime(2026, 8, 15),
        everyMonths: 1,
        paidFrom: 1,
      );
      Iterable<int> paid(Map<String, String> prefs) => billPayments(
        LedgerData(
          accounts: [
            AccountInfo(id: 1, name: 'A1', type: AccountType.asset),
            AccountInfo(id: phone, name: 'A3', type: AccountType.expense),
          ],
          // September's bill is overdue; a payment came on 10.20.
          txns: [txn(1, 9, 15, scheduled: true), txn(5, 10, 20)],
          prefs: prefs,
          plans: [plan],
        ),
        DateTime(2026, 10, 25),
      ).keys;
      // October's bill is due 10.15, before the payment: it's October's.
      expect(paid(const {}), isEmpty);
      // October's skipped: nothing is due between, so it's September's.
      expect(
        paid({
          billSkippedDayKey(phone, DateTime(2026, 10, 15)): billSkippedValue(
            phone,
            DateTime(2026, 10, 15),
          ),
        }),
        [1],
      );
    },
  );

  test('the next bill due passes over one that won\u2019t come (#363)', () {
    final plan = CategoryPlan(
      categoryId: 3,
      kind: PlanKind.byDate,
      amount: 4150000,
      start: DateTime(2026, 8, 1),
      due: DateTime(2026, 8, 15),
      everyMonths: 1,
    );
    final today = DateTime(2026, 10, 10);
    expect(Budget.nextDue(plan, today).date, DateTime(2026, 10, 15));
    expect(
      Budget.nextDue(plan, today, skipped: {DateTime(2026, 10, 15)}).date,
      DateTime(2026, 11, 15),
    );
  });

  test('the card or loan a category\u2019s bill pays is found (#363)', () {
    final data = LedgerData(
      accounts: [AccountInfo(id: 7, name: 'Visa', type: AccountType.liability)],
      txns: const [],
      prefs: {'${BudgetKeys.loanPrefix}7': '3'},
    );
    expect(Budget.loanOfCategory(data, 3), 7);
    expect(Budget.loanOfCategory(data, 4), isNull);
  });

  test('twice a month: once the bill before is settled, a row since pays '
      'the next, however early', () {
    const phone = 3;
    AccountInfo account(int id, AccountType type) =>
        AccountInfo(id: id, name: 'A$id', type: type);
    TxnData txn(int id, int day, {bool scheduled = false, int? plan}) =>
        TxnData(
          id: id,
          date: DateTime(2026, 11, day),
          payee: scheduled ? null : 'МОБИКОМ',
          scheduled: scheduled,
          planCategoryId: plan,
          entries: [
            EntryData(id: id * 10, accountId: 1, amount: -4150000),
            EntryData(id: id * 10 + 1, accountId: phone, amount: 4150000),
          ],
        );
    Iterable<int> paid(List<TxnData> txns) => billPayments(
      LedgerData(
        accounts: [
          account(1, AccountType.asset),
          account(phone, AccountType.expense),
        ],
        txns: txns,
        plans: [
          CategoryPlan(
            categoryId: phone,
            kind: PlanKind.byDate,
            amount: 4150000,
            start: DateTime(2026, 10, 20),
            due: DateTime(2026, 11, 1),
            monthDays: const [1, 15],
            paidFrom: 1,
          ),
        ],
      ),
      DateTime(2026, 11, 6),
    ).keys;

    final fifteenth = txn(2, 15, scheduled: true, plan: phone);
    // The 1st paid, the 15th's on payday, ten days ahead.
    expect(paid([txn(1, 1, plan: phone), fifteenth, txn(5, 5)]), [2]);
    // The 1st still waiting: the row is the 1st's.
    expect(
      paid([txn(1, 1, scheduled: true, plan: phone), fifteenth, txn(5, 5)]),
      [1],
    );
  });

  test('within a day money in comes first, so the balance never dips', () {
    AccountInfo account(int id, AccountType type) =>
        AccountInfo(id: id, name: 'A$id', type: type);
    TxnData txn(int id, int amount) => TxnData(
      id: id,
      date: DateTime(2026, 9, 15),
      entries: [
        EntryData(id: id * 10, accountId: 1, amount: amount),
        EntryData(id: id * 10 + 1, accountId: 2, amount: -amount),
      ],
    );
    final data = LedgerData(
      accounts: [
        account(1, AccountType.asset),
        account(2, AccountType.expense),
      ],
      // A bank file's ids say nothing of order: rent's is smaller.
      txns: [txn(7, -30000000), txn(9, -5000000), txn(8, 50000000)],
    );
    final posted = data.registerFor(1).posted;
    expect(posted.map((r) => r.txnId), [8, 7, 9]);
    expect(posted.map((r) => r.balance), [50000000, 20000000, 15000000]);
  });

  test('a card’s payment bill is paid by a transfer to the card', () {
    AccountInfo account(int id, AccountType type) =>
        AccountInfo(id: id, name: 'A$id', type: type);
    const checking = 1, card = 2, cardPayment = 3, other = 4;
    TxnData txn(int id, int day, {int to = card, bool scheduled = false}) =>
        TxnData(
          id: id,
          date: DateTime(2026, 9, day),
          scheduled: scheduled,
          planCategoryId: scheduled ? cardPayment : null,
          entries: [
            EntryData(id: id * 10, accountId: checking, amount: -64020000),
            EntryData(id: id * 10 + 1, accountId: to, amount: 64020000),
          ],
        );
    Map<int, int> paid(List<TxnData> txns) => billPayments(
      LedgerData(
        accounts: [
          account(checking, AccountType.asset),
          account(card, AccountType.liability),
          account(cardPayment, AccountType.expense),
          account(other, AccountType.asset),
        ],
        txns: txns,
        prefs: {'${BudgetKeys.loanPrefix}$card': '$cardPayment'},
        plans: [
          CategoryPlan(
            categoryId: cardPayment,
            kind: PlanKind.byDate,
            amount: 64020000,
            start: DateTime(2026, 8, 1),
            due: DateTime(2026, 8, 25),
            everyMonths: 1,
            paidFrom: checking,
          ),
        ],
      ),
      DateTime(2026, 9, 26),
    ).map((k, v) => MapEntry(k, v.row.txnId));

    final bill = txn(1, 25, scheduled: true);
    // Paid the day before, to the card.
    expect(paid([bill, txn(5, 24)]), {1: 5});
    // A transfer to another account isn't the card's bill.
    expect(paid([bill, txn(5, 24, to: other)]), isEmpty);
  });

  test('a bill there won’t be: its month asks nothing, and what was put '
      'aside goes to the next', () {
    AccountInfo account(int id, AccountType type) =>
        AccountInfo(id: id, name: 'A$id', type: type);
    const sub = 3;
    final plan = CategoryPlan(
      categoryId: sub,
      kind: PlanKind.byDate,
      amount: 2000000,
      start: DateTime(2026, 9, 1),
      due: DateTime(2026, 9, 20),
      everyMonths: 1,
      paidFrom: 1,
    );
    LedgerData ledger({Map<String, String> skipped = const {}}) => LedgerData(
      accounts: [
        account(1, AccountType.asset),
        account(sub, AccountType.expense),
      ],
      txns: [
        // September's paid.
        TxnData(
          id: 1,
          date: DateTime(2026, 9, 20),
          payee: 'Netflix',
          planCategoryId: sub,
          entries: [
            EntryData(id: 10, accountId: 1, amount: -2000000),
            EntryData(id: 11, accountId: sub, amount: 2000000),
          ],
        ),
      ],
      prefs: {BudgetKeys.began: '2026-09-01', ...skipped},
      plans: [plan],
      budgetAmounts: [
        BudgetAmount(
          id: 1,
          categoryId: sub,
          date: DateTime(2026, 9, 1),
          amount: 2000000,
        ),
        BudgetAmount(
          id: 2,
          categoryId: sub,
          date: DateTime(2026, 10, 1),
          amount: 2000000,
        ),
      ],
    );
    int asked(LedgerData data, int month) => Budget.of(
      data,
      start: DateTime(2026, month, 1),
      end: DateTime(2026, month + 1, 0),
      today: DateTime(2026, month, 5),
    ).lines[sub]!.plan!.planned;
    // October's bill paid as usual: November asks for its own.
    expect(asked(ledger(), 11), 2000000);
    // October's didn't come: its ₮20,000 is for November's, which asks
    // nothing more.
    final skipped = ledger(skipped: {billSkippedKey(99): '$sub;2026-10-20'});
    expect(Budget.skippedBills(skipped, plan), {DateTime(2026, 10, 20)});
    expect(asked(skipped, 11), 0);
    // Another category's, or a bill deleted any other way, isn't one.
    expect(
      Budget.skippedBills(
        ledger(skipped: {billSkippedKey(99): '7;2026-10-20'}),
        plan,
      ),
      isEmpty,
    );
    expect(Budget.skippedBills(ledger(), plan), isEmpty);
    final record = decodeBillPaid(
      encodeBillPaid((
        bill: 4,
        date: DateTime(2026, 10, 5),
        amount: -100,
        skipped: [5, 6],
      )),
    )!;
    expect(
      (record.bill, record.date, record.amount),
      (4, DateTime(2026, 10, 5), -100),
    );
    expect(record.skipped, [5, 6]);
  });

  test('a scheduled bill finds the row already in that it would repeat', () {
    RegisterRow row(
      int id,
      DateTime date, {
      String payee = 'Rent',
      int amount = -900000,
      bool scheduled = false,
      int account = 1,
      int category = 2,
      int? plan,
      RowKind kind = RowKind.simple,
      Currency currency = Currency.mnt,
    }) => RegisterRow(
      txnId: id,
      entryId: id,
      date: date,
      payee: payee,
      memo: '',
      amount: amount,
      cleared: Cleared.uncleared,
      scheduled: scheduled,
      kind: kind,
      categoryLabel: 'Y',
      categoryId: kind == RowKind.split ? null : category,
      splitLines: const [],
      accountId: account,
      planCategoryId: plan,
      currency: currency,
    );
    DateTime day(int d) => DateTime(2026, 9, d);
    final bill = row(1, day(20), scheduled: true);
    int? found(
      List<RegisterRow> posted, {
      RegisterRow? of,
      int on = 20,
      Set<int> notIt = const {},
    }) => alreadyIn(of ?? bill, posted, day(on), notIt: notIt)?.txnId;

    expect(found([row(2, day(14)), row(3, day(26))]), 3); // a tie: the later
    expect(found([row(2, day(13))]), isNull); // a week off: last week's
    expect(found([row(2, day(21), payee: ' rent ')]), 2);
    expect(found([row(2, day(21), payee: 'Water')]), isNull);
    // Paid from another account (a spouse's): still the bill, though one
    // in the bill's own account comes first; never another currency.
    expect(found([row(2, day(21), account: 5)]), 2);
    expect(found([row(2, day(21), account: 5), row(3, day(25))]), 3);
    expect(
      found([row(2, day(21), account: 5, currency: Currency.usd)]),
      isNull,
    );
    // Said not to be it, or already tied to a bill, it isn't looked at.
    expect(found([row(2, day(21)), row(3, day(23))], notIt: {2}), 3);
    expect(found([row(2, day(21), plan: 4)]), isNull);
    // The same payee for another size isn't the: a top-up, or a phone
    // bought where the bill is paid.
    expect(found([row(2, day(21), amount: -50000)]), isNull);
    expect(found([row(2, day(21), amount: -12000000)]), isNull);
    expect(found([row(2, day(21), amount: -450000)]), 2); // half: rent in two
    expect(found([row(2, day(21), amount: 900000)]), isNull); // a refund
    expect(found([row(2, day(21), scheduled: true)]), isNull);
    expect(found([row(2, day(15)), row(3, day(19))]), 3); // the nearest
    // Typed as a split (the rent and a repair on one payment): still the
    // bill, found as an ordinary row with that payee would be.
    expect(found([row(2, day(21), kind: RowKind.split)]), 2);
    expect(
      found([row(2, day(21), kind: RowKind.split, payee: 'Nomin')]),
      isNull,
    );
    expect(
      found([row(2, day(21), kind: RowKind.split, amount: 900000)]),
      isNull,
    );
    expect(found([row(2, day(21), kind: RowKind.transfer)]), isNull);
    // Paid late, it is dated late: a late bill looks as far as today.
    expect(found([row(2, day(29))]), isNull);
    expect(found([row(2, day(29))], on: 30), 2);

    // A category's: a row in that category for about the amount counts,
    // whatever the bank called the payee, though a row with the payee comes
    // first; not the one already tied to the plan (the bill before).
    final planned = row(1, day(20), scheduled: true, plan: 9);
    final bank = row(2, day(20), payee: 'IB TRANSFER', category: 9);
    expect(found([bank], of: planned), 2);
    expect(found([bank, row(3, day(17))], of: planned), 3);
    expect(
      found([
        row(2, day(20), payee: 'Other', category: 9, amount: -400000),
      ], of: planned),
      isNull,
    );
    expect(found([row(2, day(16), plan: 9, category: 9)], of: planned), isNull);
    // The bank's spelling of the same name: Cyrillic for Latin, c for k,
    // a company's full name around the one the bill goes by.
    expect(payeeKey(' МОБИКОМ Корпораци ХХК '), 'mobikomkorporatsihhk');
    expect(payeeKey('Mobicom'), 'mobikom');
    expect(samePayeeName('Mobicom', 'МОБИКОМ КОРПОРАЦИ ХХК'), isTrue);
    expect(samePayeeName('Khan Bank', 'ХААН БАНК'), isFalse); // aa for a
    expect(samePayeeName('Номин', 'NOMIN SUPERMARKET'), isTrue);
    expect(samePayeeName('TDB', 'TDB CHARGE'), isFalse); // too short
    expect(samePayeeName('TDB', 'tdb'), isTrue);
    expect(samePayeeName('', 'Rent'), isFalse);
    final mobicom = row(1, day(20), payee: 'Mobicom', scheduled: true);
    expect(
      found([row(2, day(21), payee: 'МОБИКОМ КОРПОРАЦИ ХХК')], of: mobicom),
      2,
    );
    // As typed comes before another spelling, however near that one is.
    expect(
      found([
        row(2, day(20), payee: 'МОБИКОМ КОРПОРАЦИ ХХК'),
        row(3, day(17), payee: 'mobicom'),
      ], of: mobicom),
      3,
    );
    // An import nobody has categorized, under a name that says nothing:
    // only for exactly the bill's amount.
    int? waiting(int amount) => alreadyIn(
      bill,
      [row(2, day(21), payee: 'IB 0412', category: 7, amount: amount)],
      day(20),
      uncategorizedId: 7,
    )?.txnId;
    expect(waiting(-900000), 2);
    expect(waiting(-900100), isNull);
    expect(found([row(2, day(21), payee: 'IB 0412', category: 7)]), isNull);

    // A payday is never looked for here.
    expect(
      alreadyIn(
        RegisterRow(
          txnId: 1,
          entryId: 1,
          date: day(20),
          payee: 'Rent',
          memo: '',
          amount: 900000,
          cleared: Cleared.uncleared,
          scheduled: true,
          kind: RowKind.simple,
          categoryLabel: 'Y',
          categoryId: 2,
          splitLines: const [],
          accountId: 1,
          payScheduleId: 4,
        ),
        [row(2, day(20), amount: 900000)],
        day(20),
      ),
      isNull,
    );
  });

  test('a date with no year is this year’s, unless far ahead or far back', () {
    final jan3 = DateTime(2027, 1, 3);
    // Last week's receipt, not next December's.
    expect(parseRowDate('12.30', jan3), DateTime(2026, 12, 30));
    expect(parseRowDate('01.02', jan3), DateTime(2027, 1, 2));
    // Next week's rent, typed at the end of December.
    expect(parseRowDate('01.05', DateTime(2026, 12, 28)), DateTime(2027, 1, 5));
    // Mid-year either way is this year.
    expect(parseRowDate('03.15', DateTime(2026, 9, 16)), DateTime(2026, 3, 15));
    expect(
      parseRowDate('12.15', DateTime(2026, 9, 16)),
      DateTime(2026, 12, 15),
    );
    // A year typed is kept, and 02.29 stays in the year that has it.
    expect(parseRowDate('2025.12.30', jan3), DateTime(2025, 12, 30));
    expect(parseRowDate('02.29', DateTime(2028, 9, 1)), DateTime(2028, 2, 29));
    expect(parseRowDate('13.01', jan3), isNull);
  });

  test('a row typed before the opening balance comes out of it, the day the '
      'balance was true for kept; undo puts it back', () async {
    final savings = (await db.loadLedger()).balanceSheetAccounts
        .firstWhere((a) => a.name == 'Khan Savings')
        .id;
    Future<int> balanceToday() async =>
        (await db.loadLedger()).balanceOf(savings);
    final before = await balanceToday();
    final opening = DateTime(2026, 9, 1); // the demo's, day -15
    expect(await db.openingHolding(savings, DateTime(2026, 9, 2)), isNull);
    expect(await db.openingHolding(savings, opening), isNotNull);

    // A withdrawal on 08.30: the balance moves to 08.29, with it back in.
    final first = await db.takeOutOfOpening(
      accountId: savings,
      date: DateTime(2026, 8, 30),
      amount: -5000000,
    );
    expect(first!.move.toDate, DateTime(2026, 8, 29));
    expect(first.move.toAmount, 1210000000 + 5000000);
    // Typed in: today's balance is the bank's again.
    await db.postSimple(
      accountId: savings,
      date: DateTime(2026, 8, 30),
      today: today,
      payee: 'ATM',
      counterAccountId: await categoryId('Household'),
      amount: -5000000,
    );
    expect(await balanceToday(), before);

    // 08.31 is after the balance's new date but before the day it was
    // true for: still in it. The date stays.
    final second = await db.takeOutOfOpening(
      accountId: savings,
      date: DateTime(2026, 8, 31),
      amount: -1000000,
    );
    expect(second!.move.toDate, DateTime(2026, 8, 29));
    expect(second.move.toAmount, 1210000000 + 6000000);
    expect(await db.openingHolding(savings, DateTime(2026, 9, 2)), isNull);

    await db.redoTakeOutOfOpening(savings, second, back: true);
    await db.redoTakeOutOfOpening(savings, first, back: true);
    final back = await db.openingHolding(savings, opening);
    expect(back!.date, opening);
    expect(back.amount, 1210000000);
    expect(await db.preference(openingAsOfKey(savings)), isNull);
  });

  test('a row taken out of the opening balance, deleted, puts its money '
      'back; changed, the balance takes out the new amount', () async {
    final savings = (await db.loadLedger()).balanceSheetAccounts
        .firstWhere((a) => a.name == 'Khan Savings')
        .id;
    final household = await categoryId('Household');
    Future<int> openingAmount() async => (await db.loadLedger())
        .registerFor(savings)
        .posted
        .firstWhere((r) => r.kind == RowKind.opening)
        .amount;
    final id = await db.postSimple(
      accountId: savings,
      date: DateTime(2026, 8, 30),
      today: today,
      payee: 'ATM',
      counterAccountId: household,
      amount: -5000000,
    );
    final took = await db.takeOutOfOpening(
      accountId: savings,
      date: DateTime(2026, 8, 30),
      amount: -5000000,
      rowId: id,
    );
    expect(took!.move.toAmount, 1215000000);
    var data = await db.loadLedger();
    expect(data.openingTook(savings, id)?.taken, -5000000);
    // Another row isn't known as taken out.
    expect(data.openingTook(savings, id + 1), isNull);

    // Its amount changed to ₮40,000, and that popup missed; then to
    // ₮30,000: the balance is as if ₮30,000 had been taken out.
    final changed = await db.putBackInOpening(
      accountId: savings,
      rowId: id,
      now: -3000000,
    );
    expect(changed!.move.toAmount, 1213000000);
    expect((await db.loadLedger()).openingTook(savings, id)?.taken, -3000000);

    // Deleted: all of it goes back, and it's no longer kept.
    final back = await db.putBackInOpening(
      accountId: savings,
      rowId: id,
      now: 0,
    );
    expect(back!.move.toAmount, 1210000000);
    expect(await openingAmount(), 1210000000);
    expect((await db.loadLedger()).openingTook(savings, id), isNull);
    expect(
      await db.putBackInOpening(accountId: savings, rowId: id, now: 0),
      isNull,
    );

    // Undo, newest first, takes it back to where it was.
    await db.redoTakeOutOfOpening(savings, back, back: true);
    await db.redoTakeOutOfOpening(savings, changed, back: true);
    expect(await openingAmount(), 1215000000);
    data = await db.loadLedger();
    expect(data.openingTook(savings, id)?.taken, -5000000);
    await db.redoTakeOutOfOpening(savings, took, back: true);
    expect(await openingAmount(), 1210000000);
    expect(await db.preference(openingTakenKey(savings)), isNull);
  });

  group('editing', () {
    Future<RegisterRow> row(String payee) async => (await db.loadLedger())
        .registerFor(checking)
        .posted
        .firstWhere((r) => r.payee == payee);

    test('changes every field of a simple transaction, and undoes', () async {
      final unitel = await row('Unitel');
      final before = await db.snapshot(unitel.txnId);
      await db.editTransaction(
        transactionId: unitel.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 15),
        today: today,
        payee: 'Mobicom',
        memo: 'Prepaid',
        counterAccountId: await categoryId('Utilities'),
        amount: -3500000,
      );
      final edited = await row('Mobicom');
      expect(edited.date, DateTime(2026, 9, 15));
      expect(edited.memo, 'Prepaid');
      expect(edited.categoryLabel, 'Utilities');
      expect(
        (await db.loadLedger()).summaryFor(checking).working,
        418245000 - 500000,
      );

      await db.restoreSnapshot(before);
      final restored = await row('Unitel');
      expect(restored.amount, -3000000);
      expect(restored.categoryLabel, 'Phone & internet');
    });

    test('a transfer moved to another account starts uncleared there, and '
        'undo puts its cleared mark back', () async {
      final data = await db.loadLedger();
      int id(String name) =>
          data.balanceSheetAccounts.firstWhere((a) => a.name == name).id;
      final savings = id('Khan Savings'), cash = id('Cash wallet');
      final move = data
          .registerFor(savings)
          .posted
          .firstWhere(
            (r) => r.kind == RowKind.transfer && r.memo == 'Monthly savings',
          );
      expect(move.cleared, Cleared.cleared);
      final before = await db.snapshot(move.txnId);
      await db.editTransaction(
        transactionId: move.txnId,
        accountId: checking,
        date: move.date,
        today: today,
        payee: null,
        memo: move.memo,
        counterAccountId: cash,
      );
      Cleared side(LedgerData d, int account) => d
          .registerFor(account)
          .posted
          .firstWhere((r) => r.txnId == move.txnId)
          .cleared;
      expect(side(await db.loadLedger(), cash), Cleared.uncleared);
      await db.restoreSnapshot(before);
      expect(side(await db.loadLedger(), savings), Cleared.cleared);
    });

    test('a cleared row moved past today is scheduled and uncleared; undo '
        'clears it again', () async {
      final coffee = await row('Sakura Coffee');
      expect(coffee.cleared, Cleared.cleared);
      final before = await db.snapshot(coffee.txnId);
      await db.editTransaction(
        transactionId: coffee.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 20),
        today: today,
        payee: 'Sakura Coffee',
        memo: coffee.memo,
      );
      final moved = (await db.loadLedger())
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == coffee.txnId);
      expect(moved.cleared, Cleared.uncleared);
      await db.restoreSnapshot(before);
      expect((await row('Sakura Coffee')).cleared, Cleared.cleared);
    });

    test('a split keeps its lines when only its header changes', () async {
      final split = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.kind == RowKind.split);
      await db.editTransaction(
        transactionId: split.txnId,
        accountId: checking,
        date: split.date,
        today: today,
        payee: 'Nomin',
        memo: 'Weekly shop',
      );
      final after = await row('Nomin');
      expect(after.splitLines.length, 2);
      expect(after.amount, -8640000);
      await expectLater(
        db.editTransaction(
          transactionId: split.txnId,
          accountId: checking,
          date: split.date,
          today: today,
          payee: 'Nomin',
          amount: -1,
        ),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('a new split: one transaction over categories, checked', () async {
      final groceries = await categoryId('Groceries');
      final clothing = await categoryId('Clothing');
      final id = await db.postSplit(
        accountId: checking,
        date: today,
        today: today,
        payee: 'Receipt',
        splits: [
          (categoryId: groceries, amount: -9000000),
          (categoryId: clothing, amount: -2500000),
          // Two lines for one category are one.
          (categoryId: clothing, amount: -1250000),
        ],
      );
      final made = await row('Receipt');
      expect(made.txnId, id);
      expect(made.kind, RowKind.split);
      expect(made.amount, -12750000);
      expect(
        {for (final l in made.splitLines) l.name: l.amount},
        {'Groceries': -9000000, 'Clothing': -3750000},
      );
      expect(made.splitLines.map((l) => l.accountId), [groceries, clothing]);

      final savings = (await db.loadLedger()).balanceSheetAccounts
          .firstWhere((a) => a.name == 'Khan Savings')
          .id;
      // An account isn't a category: that's a transfer.
      await expectLater(
        db.postSplit(
          accountId: checking,
          date: today,
          today: today,
          payee: 'Nope',
          splits: [
            (categoryId: groceries, amount: -1000),
            (categoryId: savings, amount: -1000),
          ],
        ),
        throwsA(isA<NotFoundException>()),
      );
    });

    test(
      'a split\'s lines change, a row becomes a split, and both undo',
      () async {
        final split = (await db.loadLedger())
            .registerFor(checking)
            .posted
            .firstWhere((r) => r.kind == RowKind.split);
        final before = await db.snapshot(split.txnId);
        final groceries = await categoryId('Groceries');
        final clothing = await categoryId('Clothing');
        final gifts = await categoryId('Gifts');
        final working = (await db.loadLedger()).summaryFor(checking).working;

        // Three lines and a new total.
        await db.editTransaction(
          transactionId: split.txnId,
          accountId: checking,
          date: split.date,
          today: today,
          payee: 'Nomin',
          amount: -9000000,
          splits: [
            (categoryId: groceries, amount: -5000000),
            (categoryId: clothing, amount: -3000000),
            (categoryId: gifts, amount: -1000000),
          ],
        );
        var after = await row('Nomin');
        expect(after.amount, -9000000);
        expect(after.splitLines.map((l) => (l.name, l.amount)), [
          ('Groceries', -5000000),
          ('Clothing', -3000000),
          ('Gifts', -1000000),
        ]);
        expect(
          (await db.loadLedger()).summaryFor(checking).working,
          working - 9000000 + 8640000,
        );

        // Lines that don't add up to the total are refused, nothing written.
        await expectLater(
          db.editTransaction(
            transactionId: split.txnId,
            accountId: checking,
            date: split.date,
            today: today,
            payee: 'Nomin',
            amount: -9000000,
            splits: [(categoryId: groceries, amount: -1)],
          ),
          throwsA(isA<LockedException>()),
        );
        after = await row('Nomin');
        expect(after.splitLines.length, 3);

        // Back to two lines: the third goes.
        await db.editTransaction(
          transactionId: split.txnId,
          accountId: checking,
          date: split.date,
          today: today,
          payee: 'Nomin',
          splits: [
            (categoryId: groceries, amount: -6000000),
            (categoryId: clothing, amount: -3000000),
          ],
        );
        expect((await row('Nomin')).splitLines.length, 2);

        await db.restoreSnapshot(before);
        final restored = (await db.loadLedger())
            .registerFor(checking)
            .posted
            .firstWhere((r) => r.txnId == split.txnId);
        expect(restored.amount, split.amount);
        expect(
          restored.splitLines.map((l) => (l.name, l.amount)),
          split.splitLines.map((l) => (l.name, l.amount)),
        );

        // Brought down to one category: an ordinary row again.
        await db.editTransaction(
          transactionId: split.txnId,
          accountId: checking,
          date: split.date,
          today: today,
          payee: 'Nomin',
          splits: [(categoryId: groceries, amount: split.amount)],
        );
        final one = await row('Nomin');
        expect(one.kind, RowKind.simple);
        expect(one.categoryLabel, 'Groceries');
        await db.restoreSnapshot(before);

        // A one-category row shared over two.
        final coffee = await row('Sakura Coffee');
        final coffeeBefore = await db.snapshot(coffee.txnId);
        await db.editTransaction(
          transactionId: coffee.txnId,
          accountId: checking,
          date: coffee.date,
          today: today,
          payee: 'Sakura Coffee',
          splits: [
            (categoryId: groceries, amount: coffee.amount + 100000),
            (categoryId: gifts, amount: -100000),
          ],
        );
        final shared = await row('Sakura Coffee');
        expect(shared.kind, RowKind.split);
        expect(shared.amount, coffee.amount);
        await db.restoreSnapshot(coffeeBefore);
        final back = await row('Sakura Coffee');
        expect(back.kind, RowKind.simple);
        expect(back.categoryLabel, coffee.categoryLabel);
      },
    );

    test('reconciled split: the total stays, its lines can move', () async {
      final split = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.kind == RowKind.split);
      await (db.update(db.entries)..where((e) => e.id.equals(split.entryId)))
          .write(const EntriesCompanion(cleared: Value(Cleared.reconciled)));
      final before = await db.snapshot(split.txnId);
      final groceries = await categoryId('Groceries');
      final gifts = await categoryId('Gifts');

      await expectLater(
        db.editTransaction(
          transactionId: split.txnId,
          accountId: checking,
          date: split.date,
          today: today,
          amount: split.amount - 100,
          splits: [(categoryId: groceries, amount: split.amount - 100)],
        ),
        throwsA(isA<LockedException>()),
      );

      await db.editTransaction(
        transactionId: split.txnId,
        accountId: checking,
        date: split.date,
        today: today,
        splits: [
          (categoryId: groceries, amount: split.amount + 1000000),
          (categoryId: gifts, amount: -500000),
          (categoryId: await categoryId('Clothing'), amount: -500000),
        ],
      );
      final moved = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == split.txnId);
      expect(moved.amount, split.amount);
      expect(moved.splitLines.length, 3);
      expect(moved.cleared, Cleared.reconciled);

      // Undo puts the two lines back: only the bank's side is locked.
      await db.restoreSnapshot(before);
      final restored = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == split.txnId);
      expect(restored.splitLines.length, 2);
    });

    test(
      'reconciled: date, amount and account locked; the rest edits',
      () async {
        final salary = await row('Altan Gadas LLC');
        Future<void> edit({
          DateTime? date,
          int? amount,
          int? counter,
          String payee = 'Altan Gadas',
        }) => db.editTransaction(
          transactionId: salary.txnId,
          accountId: checking,
          date: date ?? salary.date,
          today: today,
          payee: payee,
          memo: 'Цалин 9-р сар',
          amount: amount,
          counterAccountId: counter,
        );
        final savings = (await db.loadLedger()).balanceSheetAccounts
            .firstWhere((a) => a.name == 'Khan Savings')
            .id;
        for (final refused in [
          () => edit(amount: salary.amount + 100),
          () => edit(date: salary.date.subtract(const Duration(days: 1))),
          () => edit(counter: savings), // would become a transfer
        ]) {
          await expectLater(refused(), throwsA(isA<LockedException>()));
        }

        // Payee, memo and category aren't on a statement.
        final gifts = await categoryId('Gifts');
        await edit(amount: salary.amount, counter: gifts);
        final after = await row('Altan Gadas');
        expect(after.memo, 'Цалин 9-р сар');
        expect(after.categoryLabel, 'Gifts');
        expect(after.amount, salary.amount);
        expect(after.cleared, Cleared.reconciled);
      },
    );

    test('moving a posted transaction into the future schedules it', () async {
      final coffee = await row('Sakura Coffee');
      await db.editTransaction(
        transactionId: coffee.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 30),
        today: today,
        payee: 'Sakura Coffee',
      );
      final reg = (await db.loadLedger()).registerFor(checking);
      expect(reg.scheduled.any((r) => r.txnId == coffee.txnId), isTrue);
    });
  });

  group('forecast', () {
    Future<Forecast> forecast() async {
      final ledger = await db.loadLedger();
      return buildForecast(
        working: ledger.summaryFor(checking).working,
        today: today,
        scheduled: ledger.registerFor(checking).scheduled,
        // As the app calls it: paying a card off is money gone, not the
        // household's own money moving, so it stays among the bills.
        owedAccounts: {
          for (final a in ledger.balanceSheetAccounts)
            if (a.isOwed) a.name,
        },
      );
    }

    test('comfortable: names the lowest point before payday', () async {
      final f = await forecast();
      expect(f.isShort, isFalse);
      expect(f.end, DateTime(2026, 10, 10));
      expect(f.billCount, 3);
      expect(f.billTotal, 279020000);
      expect(f.low, 139225000);
      expect(f.lowDate, DateTime(2026, 10, 1));
    });

    test('short: finds the day it runs out and what causes it', () async {
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 30),
        today: today,
        payee: 'МУИС',
        counterAccountId: await categoryId('Tuition'),
        amount: -210000000,
      );
      final f = await forecast();
      expect(f.isShort, isTrue);
      expect(f.firstShort, DateTime(2026, 9, 30));
      expect(f.low, -70775000);
    });

    test('the budget\'s spending comes out a day at a time (#179)', () async {
      final food = await categoryId('Groceries');
      final fun = await categoryId('Entertainment');
      // Groceries: ₮600,000 a month, spent down, paid from checking.
      // Entertainment is money built up for later, so it isn't spent by
      // the day (#404).
      await db.setCategoryPlan(
        food,
        CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: 60000000,
          start: DateTime(2026, 9, 1),
          rollover: false,
        ),
      );
      await db.setCategoryPlan(
        fun,
        CategoryPlan(
          categoryId: fun,
          kind: PlanKind.each,
          amount: 10000000,
          start: DateTime(2026, 9, 1),
          spentEach: false,
        ),
      );
      for (final c in [food, fun]) {
        await db.setCategoryMoney(
          c,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      }
      await db.setBudgetAmount(
        food,
        DateTime(2026, 9, 1),
        DateTime(2026, 9, 30),
        60000000,
      );
      final ledger = await db.loadLedger();
      final left = Budget.of(
        ledger,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: today,
      ).lines[food]!.left;
      expect(left, greaterThan(0));
      final days = projectSpending(
        ledger,
        accountId: checking,
        today: today,
        until: DateTime(2026, 10, 14),
      );
      int sum(DateTime from, DateTime to) => days
          .where((d) => !d.date.isBefore(from) && !d.date.isAfter(to))
          .fold(0, (s, d) => s - d.amount);
      // September at the plan's pace for its 15 days left, ₮300,000,
      // never more than it has left.
      final pace = 60000000 * 15 ~/ 30;
      expect(
        sum(DateTime(2026, 9, 16), DateTime(2026, 9, 30)),
        left < pace ? left : pace,
      );
      expect(days.first.date, DateTime(2026, 9, 16));
      // October's ₮600,000 pro-rated: 14 of its 31 days.
      expect(
        sum(DateTime(2026, 10, 1), DateTime(2026, 10, 14)),
        (60000000 ~/ 31) * 14,
      );
      expect(days.last.date, DateTime(2026, 10, 14));
      // Nothing from another account.
      expect(
        projectSpending(
          ledger,
          accountId: ledger.balanceSheetAccounts
              .firstWhere((a) => a.name == 'Khan Savings')
              .id,
          today: today,
          until: DateTime(2026, 10, 14),
        ),
        isEmpty,
      );

      // In the forecast: the line falls by it, and it isn't a bill.
      final f = buildForecast(
        working: ledger.summaryFor(checking).working,
        today: today,
        scheduled: ledger.registerFor(checking).scheduled,
        spending: days,
        // The same as the helper it is compared against, or the card
        // payment falls on a different side of the bill count.
        owedAccounts: {
          for (final a in ledger.balanceSheetAccounts)
            if (a.isOwed) a.name,
        },
      );
      final without = await forecast();
      expect(f.billCount, without.billCount);
      expect(f.billTotal, without.billTotal);
      expect(f.spendingTotal, greaterThan(0));
      expect(f.rowSteps.length, without.steps.length);
      expect(f.steps.where((s) => s.spending), isNotEmpty);
      expect(f.endBalance, without.endBalance - f.spendingTotal);
      expect(f.low, lessThan(without.low));
    });

    test('the worst case: what is left goes out at once, and the Funds '
        'too (#760)', () async {
      final food = await categoryId('Groceries');
      final fun = await categoryId('Entertainment');
      await db.setCategoryPlan(
        food,
        CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: 60000000,
          start: DateTime(2026, 9, 1),
          rollover: false,
        ),
      );
      await db.setCategoryPlan(
        fun,
        CategoryPlan(
          categoryId: fun,
          kind: PlanKind.each,
          amount: 10000000,
          start: DateTime(2026, 9, 1),
          spentEach: false,
        ),
      );
      for (final c in [food, fun]) {
        await db.setCategoryMoney(
          c,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      }
      await db.setBudgetAmount(
        food,
        DateTime(2026, 9, 1),
        DateTime(2026, 9, 30),
        60000000,
      );
      await db.setBudgetAmount(
        fun,
        DateTime(2026, 9, 1),
        DateTime(2026, 9, 30),
        10000000,
      );
      var ledger = await db.loadLedger();
      int leftOf(int id) => Budget.of(
        ledger,
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 30),
        today: today,
      ).lines[id]!.left;
      final foodLeft = leftOf(food), funLeft = leftOf(fun);
      expect(funLeft, greaterThan(0));
      final until = DateTime(2026, 10, 14);
      List<({DateTime date, int amount})> spend({bool? atOnce}) =>
          projectSpending(
            ledger,
            accountId: checking,
            today: today,
            until: until,
            atOnce: atOnce,
          );

      // Off, as it starts: a day at a time.
      expect(spend().length, greaterThan(2));
      // On: all of what's left today, not the days' share of it, and
      // October's whole amount on its 1st.
      final once = spend(atOnce: true);
      expect(once, [
        (date: dateOnly(today), amount: -foodLeft),
        (date: DateTime(2026, 10, 1), amount: -60000000),
      ]);

      // The ledger's choice is what the forecast reads.
      await db.setPreference(ForecastWorst.atOnceKey, 'yes');
      ledger = await db.loadLedger();
      expect(spend(), once);
      final account = ledger.accounts[checking]!;
      final f = forecastOf(
        ledger,
        account,
        today: today,
        span: ForecastSpan.days30,
      );
      expect(f.spendingAtOnce, isTrue);
      expect(f.fundsTotal, 0);
      // Without the switch, as given, the pace comes back.
      final plain = forecastOf(
        ledger,
        account,
        today: today,
        span: ForecastSpan.days30,
        atOnce: false,
        funds: false,
      );
      expect(plain.spendingAtOnce, isFalse);
      expect(plain.low, greaterThan(f.low));

      // The Funds: what's in them now, spent today, once.
      expect(projectFunds(ledger, accountId: checking, today: today), [
        (date: dateOnly(today), amount: -funLeft),
      ]);
      await db.setPreference(ForecastWorst.fundsKey, 'yes');
      ledger = await db.loadLedger();
      final both = forecastOf(
        ledger,
        ledger.accounts[checking]!,
        today: today,
        span: ForecastSpan.days30,
      );
      expect(both.fundsTotal, funLeft);
      expect(both.spendingTotal, f.spendingTotal);
      expect(both.steps.where(both.isFunds), hasLength(1));
      expect(both.endBalance, f.endBalance - funLeft);

      // A late row of a Fund is counted once: on its own date (today, as
      // the forecast counts it), not again in what the Fund still holds.
      await db.postTransaction(
        date: dateOnly(today).subtract(const Duration(days: 2)),
        scheduled: true,
        lines: [
          (accountId: checking, amount: -3000000, cleared: Cleared.uncleared),
          (accountId: fun, amount: 3000000, cleared: Cleared.uncleared),
        ],
      );
      ledger = await db.loadLedger();
      expect(
        projectFunds(ledger, accountId: checking, today: today).single.amount,
        -(funLeft - 3000000),
      );

      // The words beside the switches, and what the band holds.
      final worst = worstCaseToday(ledger, account, today: today);
      expect(worst.dayToDay, ['Groceries']);
      expect(worst.dayToDayToday, foodLeft);
      expect(worst.byPay, isFalse);
      expect(worst.funds, ['Entertainment']);
      expect(worst.fundsToday, funLeft - 3000000);
      final band = forecastBand(ledger, account, today: today, until: both.end);
      expect(
        band.map((b) => b.name),
        containsAll(['Groceries', 'Entertainment']),
      );
    });

    test(
      'the worst case leaves the Safety net out, takes a wallet\'s Fund '
      'from the bank, and says a shortfall it makes as its own (#760)',
      () async {
        final ledger0 = await db.loadLedger();
        final wallet = ledger0.balanceSheetAccounts
            .firstWhere((a) => a.name == 'Cash wallet')
            .id;
        final september = (DateTime(2026, 9, 1), DateTime(2026, 9, 30));
        Future<int> fund(String name, int paidFrom, int amount) async {
          final id = await db.createCategory(name);
          await db.setCategoryPlan(
            id,
            CategoryPlan(
              categoryId: id,
              kind: PlanKind.each,
              amount: amount,
              start: DateTime(2026, 9, 1),
              spentEach: false,
            ),
          );
          await db.setCategoryMoney(
            id,
            currency: Currency.mnt,
            paidFrom: paidFrom,
          );
          await db.setBudgetAmount(id, september.$1, september.$2, amount);
          return id;
        }

        // The Safety net covers a shortfall; it isn't money to be spent.
        final net = await fund('Safety net', checking, 50000000);
        await db.setAccountRole(net, AccountRole.emergencyFund);
        var ledger = await db.loadLedger();
        expect(
          projectFunds(ledger, accountId: checking, today: today),
          isEmpty,
        );

        // A Fund the wallet pays: with the switch on, the bank fills the
        // wallet for it, as it does for the wallet's day-to-day spending.
        await fund('Tsagaan Sar', wallet, 20000000);
        ledger = await db.loadLedger();
        int fromBank({required bool funds}) =>
            projectFunding(
                  ledger,
                  accountId: checking,
                  today: today,
                  until: DateTime(2026, 10, 14),
                  funds: funds,
                )
                .where((d) => d.date == dateOnly(today))
                .fold(0, (a, d) => a - d.amount);
        final wallet0 = ledger.summaryFor(wallet).working;
        expect(
          fromBank(funds: true) - fromBank(funds: false),
          20000000 - wallet0,
        );

        // A Fund bigger than the account: with the switch off nothing runs
        // out; on, it does, and says it's the switch's.
        await fund('Car repairs', checking, 900000000);
        ledger = await db.loadLedger();
        final account = ledger.accounts[checking]!;
        expect(shortSoon(ledger, account, today: today), isNull);
        await db.setPreference(ForecastWorst.fundsKey, 'yes');
        ledger = await db.loadLedger();
        final s = shortSoon(ledger, account, today: today)!;
        expect(s.ifAllNow, isTrue);
        expect(s.date, dateOnly(today));
      },
    );

    test('a set amount whose leftovers stay here is still spent each '
        'month, and money built up for later is not (#404)', () async {
      // The owner's own case: groceries and transport answer "Stays here"
      // to what's left at month's end, which is the default, and until
      // v25 the forecast skipped them altogether.
      final food = await categoryId('Groceries');
      final fun = await categoryId('Entertainment');
      CategoryPlan plan(int id, {required bool spentEach}) => CategoryPlan(
        categoryId: id,
        kind: PlanKind.each,
        amount: 31000000,
        start: DateTime(2026, 9, 1),
        spentEach: spentEach,
      );
      for (final (id, spent) in [(food, true), (fun, false)]) {
        await db.setCategoryPlan(id, plan(id, spentEach: spent));
        await db.setCategoryMoney(
          id,
          currency: Currency.mnt,
          paidFrom: checking,
        );
      }
      final one = await db.loadLedger();
      expect(one.plans[food]!.rollover, isTrue, reason: 'Stays here');
      expect(one.plans[fun]!.rollover, isTrue);
      int total(LedgerData d) => projectSpending(
        d,
        accountId: checking,
        today: DateTime(2026, 10, 1),
        until: DateTime(2026, 10, 31),
      ).fold(0, (s, x) => s - x.amount);
      // All of groceries' October, and nothing of Entertainment's.
      expect(total(one), 31000000);
      // Answered the other way round, it is Entertainment's October.
      await db.setCategoryPlan(food, plan(food, spentEach: false));
      await db.setCategoryPlan(fun, plan(fun, spentEach: true));
      expect(total(await db.loadLedger()), 31000000);
      // Neither spent each month: the line doesn't move for them at all.
      await db.setCategoryPlan(fun, plan(fun, spentEach: false));
      expect(total(await db.loadLedger()), 0);
    });

    test('the budget\'s spending: the first of a month before assigning, '
        'and a row already scheduled is not counted twice', () async {
      final food = await categoryId('Groceries');
      await db.setCategoryPlan(
        food,
        CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: 31000000,
          start: DateTime(2026, 9, 1),
          rollover: false,
        ),
      );
      await db.setCategoryMoney(
        food,
        currency: Currency.mnt,
        paidFrom: checking,
      );
      int total(LedgerData d, DateTime on) => projectSpending(
        d,
        accountId: checking,
        today: on,
        until: DateTime(2026, 10, 31),
      ).fold(0, (s, x) => s - x.amount);
      // October 1st, nothing assigned yet: October still counts, all of it.
      var d = await db.loadLedger();
      expect(total(d, DateTime(2026, 10, 1)), 31000000);
      // A ₮50,000 row typed for the 25th comes on its date, as a scheduled
      // row; what's spread is less by it.
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 10, 25),
        today: DateTime(2026, 10, 1),
        payee: 'Nomin',
        counterAccountId: food,
        amount: -5000000,
      );
      d = await db.loadLedger();
      expect(total(d, DateTime(2026, 10, 1)), 26000000);
      // A plan that begins in November takes nothing from October.
      await db.setCategoryPlan(
        food,
        CategoryPlan(
          categoryId: food,
          kind: PlanKind.each,
          amount: 31000000,
          start: DateTime(2026, 11, 1),
          rollover: false,
        ),
      );
      d = await db.loadLedger();
      expect(total(d, DateTime(2026, 10, 1)), 0);
    });

    test('a wallet the budget empties is filled from the bank, not short; '
        'a card nothing pays is paid from it too', () async {
      final food = await categoryId('Groceries');
      final fuel = await categoryId('Transport');
      var d = await db.loadLedger();
      int named(String n) =>
          d.balanceSheetAccounts.firstWhere((a) => a.name == n).id;
      final cash = named('Cash wallet'), visa = named('Golomt Visa');
      // Groceries ₮310,000 a month from the ₮86,500 wallet; Transport
      // ₮31,000 a month on the Visa, which no bill pays.
      for (final (c, amount, from) in [
        (food, 31000000, cash),
        (fuel, 3100000, visa),
      ]) {
        await db.setCategoryPlan(
          c,
          CategoryPlan(
            categoryId: c,
            kind: PlanKind.each,
            amount: amount,
            start: DateTime(2026, 10, 1),
            rollover: false,
          ),
        );
        await db.setCategoryMoney(c, currency: Currency.mnt, paidFrom: from);
      }
      d = await db.loadLedger();
      final on = DateTime(2026, 10, 1), until = DateTime(2026, 10, 31);
      // Cash's own forecast: below zero, but a thing to take out, not short.
      final wallet = buildForecast(
        working: d.summaryFor(cash).working,
        today: on,
        scheduled: d.registerFor(cash).scheduled,
        until: until,
        spending: projectSpending(d, accountId: cash, today: on, until: until),
        cash: true,
      );
      expect(wallet.isShort, isFalse);
      expect(wallet.takeOut, 31000000 - d.summaryFor(cash).working);
      expect(wallet.takeOutBy, isNotNull);
      // The bank pays it out: what the wallet lacks, and the card's month.
      final funded = projectFunding(
        d,
        accountId: checking,
        today: on,
        until: until,
      );
      expect(funded.fold(0, (s, x) => s - x.amount), wallet.takeOut + 3100000);
      // Only the account pay goes into does: not Khan Savings.
      expect(
        projectFunding(
          d,
          accountId: named('Khan Savings'),
          today: on,
          until: until,
        ),
        isEmpty,
      );
    });

    test('landing exactly on zero is short too', () {
      final r = RegisterRow(
        txnId: 1,
        entryId: 1,
        date: DateTime(2026, 9, 20),
        payee: 'Rent',
        memo: '',
        amount: -500,
        cleared: Cleared.uncleared,
        scheduled: true,
        kind: RowKind.simple,
        categoryLabel: 'Housing',
        categoryId: 1,
        splitLines: const [],
      );
      final f = buildForecast(working: 500, today: today, scheduled: [r]);
      expect(f.isShort, isTrue);
      expect(f.firstShort, DateTime(2026, 9, 20));
      expect(f.low, 0);
    });

    test('already below zero counts as short from today', () {
      final f = buildForecast(working: -500, today: today, scheduled: const []);
      expect(f.isShort, isTrue);
      expect(f.shortNow, isTrue);
      expect(f.firstShort, DateTime(2026, 9, 16));
      expect(f.low, -500);
    });

    test(
      'a scheduled transfer in lifts the line; only income ends it',
      () async {
        final savings = (await db.loadLedger()).balanceSheetAccounts
            .firstWhere((a) => a.name == 'Khan Savings')
            .id;
        // Money moved in from savings before rent, and a small refund.
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 19),
          today: today,
          payee: '',
          counterAccountId: savings,
          amount: 100000000,
        );
        await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 18),
          today: today,
          payee: 'E-Mart',
          counterAccountId: await categoryId('Groceries'),
          amount: 500000,
        );
        final f = await forecast();
        // The refund isn't payday: the forecast still runs to the salary.
        expect(f.end, DateTime(2026, 10, 10));
        expect(f.payday!.payee, 'Altan Gadas LLC');
        // The ₮1,000,000 from Khan Savings is the household's own money
        // moving, not money earned, so it is counted apart from the refund
        // (owner, 2026-11-09: "Money In / Money Out / Transfer"). Counting
        // it as income made a drawdown read as a small paycheck.
        expect(f.inTotal, 500000);
        expect(f.moveIn, 100000000);
        expect(f.moveInCount, 1);
        expect(f.billCount, 3);
        expect(f.low, 139225000 + 100500000);
        expect(f.steps.map((s) => s.row.amount > 0), [
          true,
          true,
          false,
          false,
          false,
        ]);
      },
    );

    test('a card forecasts what will be owed, never a shortfall', () async {
      final data = await db.loadLedger();
      final visa = data.balanceSheetAccounts
          .firstWhere((a) => a.name == 'Golomt Visa')
          .id;
      final f = buildForecast(
        working: data.summaryFor(visa).working,
        today: today,
        scheduled: data.registerFor(visa).scheduled,
        owed: true,
      );
      expect(f.owed, isTrue);
      expect(f.payday, isNull);
      expect(f.isShort, isFalse);
      expect(f.startBalance, 64020000); // owed, positive
      expect(f.inTotal, 64020000); // the scheduled payment
      expect(f.endBalance, 0);
    });

    test('a late salary is not counted; the forecast runs on past it', () {
      RegisterRow row(
        DateTime date,
        int amount,
        String category, {
        bool income = false,
      }) => RegisterRow(
        txnId: date.day + amount.abs() % 97,
        entryId: 1,
        date: date,
        payee: 'P',
        memo: '',
        amount: amount,
        cleared: Cleared.uncleared,
        scheduled: true,
        kind: RowKind.simple,
        categoryLabel: category,
        categoryId: 1,
        splitLines: const [],
        incomeCategory: income,
      );
      // Today 09.16. Salary was due 09.14; rent 09.20; next salary 10.14.
      final lateSalary = row(
        DateTime(2026, 9, 14),
        250000000,
        'Salary',
        income: true,
      );
      final lateRefund = row(DateTime(2026, 9, 10), 500000, 'Clothing');
      final lateBill = row(DateTime(2026, 9, 12), -3000000, 'Phone');
      final rent = row(DateTime(2026, 9, 20), -180000000, 'Housing');
      final nextSalary = row(
        DateTime(2026, 10, 14),
        250000000,
        'Salary',
        income: true,
      );
      final f = buildForecast(
        working: 38200000,
        today: today,
        scheduled: [lateRefund, lateBill, lateSalary, rent, nextSalary],
      );
      expect(f.late, [lateRefund, lateSalary]);
      expect(f.inTotal, 0); // the late refund doesn't lift the line
      expect(f.payday, same(nextSalary));
      expect(f.end, DateTime(2026, 10, 14));
      // The late bill counts today; rent counts; no late money in.
      expect(f.steps.map((s) => s.row), [lateBill, rent]);
      expect(f.firstShort, DateTime(2026, 9, 20));
      expect(f.low, 38200000 - 3000000 - 180000000);

      // With no later salary: 30 days out, still without the late one.
      final alone = buildForecast(
        working: 38200000,
        today: today,
        scheduled: [lateSalary, rent],
      );
      expect(alone.payday, isNull);
      expect(alone.end, DateTime(2026, 10, 16));
      expect(alone.isShort, isTrue);

      // Salary due today waits too: on payday morning it may still be late,
      // and rent in four days must still show.
      final dueToday = row(today, 250000000, 'Salary', income: true);
      final onPayday = buildForecast(
        working: 38200000,
        today: today,
        scheduled: [dueToday, rent, nextSalary],
      );
      expect(onPayday.late, [dueToday]);
      expect(onPayday.payday, same(nextSalary));
      expect(onPayday.steps.map((s) => s.row), [rent]);

      // A late transfer in from savings is the user's own doing: it counts,
      // as due today, the same as on the savings side.
      final lateTransfer = RegisterRow(
        txnId: 99,
        entryId: 99,
        date: DateTime(2026, 9, 12),
        payee: 'Khan Savings',
        memo: '',
        amount: 100000000,
        cleared: Cleared.uncleared,
        scheduled: true,
        kind: RowKind.transfer,
        categoryLabel: 'Transfer',
        categoryId: null,
        splitLines: const [],
      );
      final moved = buildForecast(
        working: 38200000,
        today: today,
        scheduled: [lateTransfer, rent],
      );
      expect(moved.late, isEmpty);
      expect(moved.steps.first.date, today);
      // A transfer is the household's own money moving, so it lands in
      // moveIn rather than being counted as money earned.
      expect(moved.inTotal, 0);
      expect(moved.moveIn, 100000000);

      // A card doesn't warn, so a late payment to it still counts.
      final card = buildForecast(
        working: -64020000,
        today: today,
        scheduled: [row(DateTime(2026, 9, 14), 64020000, 'Transfer')],
        owed: true,
      );
      expect(card.late, isEmpty);
      expect(card.endBalance, 0);
    });

    test('no scheduled income falls back to a 30 day horizon', () {
      final f = buildForecast(working: 100, today: today, scheduled: const []);
      expect(f.payday, isNull);
      expect(f.end, DateTime(2026, 10, 16));
      expect(f.isShort, isFalse);
    });

    group('through the next pay period (owner, 2026-09-30)', () {
      RegisterRow row(int txn, DateTime date, int amount, {bool pay = false}) =>
          RegisterRow(
            txnId: txn,
            entryId: txn,
            date: date,
            payee: 'P',
            memo: '',
            amount: amount,
            cleared: Cleared.uncleared,
            scheduled: true,
            kind: RowKind.simple,
            categoryLabel: pay ? 'Salary' : 'Rent',
            categoryId: 1,
            splitLines: const [],
            incomeCategory: pay,
            payScheduleId: pay ? 7 : null,
          );
      // Today 09.16, payday tomorrow; the plan's next one is 10.17.
      final salary = row(1, DateTime(2026, 9, 17), 250000000, pay: true);
      ({DateTime date, int amount})? after(RegisterRow r) =>
          (date: DateTime(2026, 10, 17), amount: 250000000);

      test('payday tomorrow shows the month after it, not one day', () {
        final rent = row(2, DateTime(2026, 9, 20), -180000000);
        final phone = row(3, DateTime(2026, 10, 17), -3000000);
        final later = row(4, DateTime(2026, 10, 18), -9000000);
        final f = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, rent, phone, later],
          paydayAfter: after,
        );
        expect(f.throughPeriod, isTrue);
        expect(f.payday, same(salary));
        expect(f.end, DateTime(2026, 10, 17));
        // The paycheck is a step; a bill on the last payday counts.
        expect(f.steps.map((s) => s.row), [salary, rent, phone]);
        expect(f.inTotal, 0); // the paycheck isn't "money in" beside it
        expect(f.billCount, 2);
        expect(f.low, 10000000);
        expect(f.endBalance, 10000000 + 250000000 - 183000000);
      });

      test('all at once, a new period\'s money goes after its payday\'s '
          'pay, and none on the day the forecast stops at (#760)', () {
        final f = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary],
          paydayAfter: after,
          spendingAtOnce: true,
          spending: [
            (date: DateTime(2026, 9, 17), amount: -40000000),
            (date: DateTime(2026, 10, 17), amount: -40000000),
          ],
        );
        // The pay first, then the period it starts: never short on payday.
        expect(f.steps.first.row, same(salary));
        expect(f.isShort, isFalse);
        // The next period's, on the last day, waits with that day's pay,
        // and isn't named as money held back.
        expect(f.spendingTotal, 40000000);
        expect(f.heldBack.every((r) => r.amount > 0), isTrue);
      });

      test('Two paychecks draws both arriving; Next paycheck stops at the '
          'first, its pay drawn (owner, 2026-12-15)', () {
        final rent = row(2, DateTime(2026, 9, 20), -180000000);
        final phone = row(3, DateTime(2026, 10, 17), -3000000);
        final two = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, rent, phone],
          paydayAfter: after,
          endPayCounts: true,
        );
        expect(two.end, DateTime(2026, 10, 17));
        expect(two.heldBack, isEmpty);
        // The last day's bill goes out before its pay lands.
        expect(two.steps.map((s) => s.row.amount), [
          250000000,
          -180000000,
          -3000000,
          250000000,
        ]);
        expect(two.endPay, isNotNull);
        expect(two.inTotal, 0);
        expect(two.low, 10000000);
        expect(two.endBalance, 10000000 + 500000000 - 183000000);
        // Below zero on the last day before the pay is still short.
        final dip = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, rent, row(3, DateTime(2026, 10, 17), -90000000)],
          paydayAfter: after,
          endPayCounts: true,
        );
        expect(dip.firstShort, DateTime(2026, 10, 17));

        final next = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, rent, phone],
          paydayAfter: after,
          endPayCounts: true,
          nextPayOnly: true,
        );
        expect(next.end, DateTime(2026, 9, 17));
        expect(next.throughPeriod, isFalse);
        expect(next.steps.map((s) => s.row), [salary]);
        expect(next.endBalance, 260000000);
        expect(next.heldBack, isEmpty);
      });

      test('bills on payday go out before the paycheck', () {
        final same = row(2, DateTime(2026, 9, 17), -30000000);
        final f = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, same],
          paydayAfter: after,
        );
        expect(f.steps.map((s) => s.row), [same, salary]);
        expect(f.firstShort, DateTime(2026, 9, 17));
      });

      test('money in on the last day waits, like the paycheck there', () {
        // A refund, not pay: no plan, not a payday category.
        final refund = row(2, DateTime(2026, 10, 17), 5000000);
        final earlier = row(3, DateTime(2026, 10, 16), 5000000);
        final f = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, earlier, refund],
          paydayAfter: after,
        );
        expect(f.steps.map((s) => s.row), [salary, earlier]);
        expect(f.inTotal, 5000000);
      });

      test('with no plan it still ends at payday', () {
        final rent = row(2, DateTime(2026, 9, 20), -180000000);
        final f = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [salary, rent],
        );
        expect(f.throughPeriod, isFalse);
        expect(f.end, DateTime(2026, 9, 17));
        expect(f.steps, isEmpty);
      });
    });

    test('a paycheck moved by hand still finds the payday after', () async {
      await db.savePaySchedule(
        accountId: checking,
        amount: 100000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      final plan = (await db.loadLedger()).paySchedules.single;
      // 09.25 moved by hand to 09.23: the next is still 10.23 (a Friday,
      // 10.25 being a Sunday), not 09.25.
      expect(
        plan.nextAfter(plan.plannedFor(DateTime(2026, 9, 23))),
        DateTime(2026, 10, 23),
      );
    });

    group('a bill confirmed on the day it was paid, long after it was due '
        '(#344)', () {
      final october = DateTime(2026, 10, 1);
      final november = DateTime(2026, 11, 1);
      final paidOn = DateTime(2026, 10, 20);
      late int rent, bill;

      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(checking).scheduled)
          if (r.planCategoryId == rent) r.date,
      ];
      Future<void> confirm(DateTime on, {DateTime? today}) =>
          db.editTransaction(
            transactionId: bill,
            accountId: checking,
            date: on,
            today: today ?? on,
            confirm: true,
          );
      Future<EnvelopeLine> line(int month) async => Budget.of(
        await db.loadLedger(),
        start: DateTime(2026, month),
        end: DateTime(2026, month + 1, 0),
        today: paidOn,
      ).lines[rent]!;

      setUp(() async {
        rent = await db.createCategory('Rent for the flat');
        await db.changeCategoryPlan(
          rent,
          CategoryPlan(
            categoryId: rent,
            kind: PlanKind.byDate,
            amount: 50000000,
            start: today,
            due: october,
            everyMonths: 1,
            paidFrom: checking,
          ),
          today,
        );
        await db.setBudgetAmount(
          rent,
          october,
          DateTime(2026, 10, 31),
          50000000,
        );
        bill = (await db.loadLedger())
            .registerFor(checking)
            .scheduled
            .singleWhere((r) => r.planCategoryId == rent)
            .txnId;
      });

      test('the next bill is scheduled, not the one after it', () async {
        await confirm(paidOn);
        await db.ensurePlanBills(paidOn, only: rent);
        expect(await coming(), [november]);
        // And nothing is taken for the next one later on.
        expect(await db.ensurePlanBills(november), isNot(contains(bill)));
        expect(await coming(), contains(november));
      });

      test(
        'it is its own month\'s bill, and the next is still to pay',
        () async {
          await db.ensurePlanBills(paidOn, only: rent);
          expect(await coming(), [october, november]);
          await confirm(paidOn);
          expect(await coming(), [november]);
          expect((await line(10)).paidOn, paidOn);
          expect((await line(11)).paidOn, isNull);
          expect((await line(11)).plan!.due, november);
        },
      );

      test('undone and done again, it is still that bill', () async {
        final before = await db.snapshot(bill);
        await confirm(paidOn);
        final after = await db.snapshot(bill);
        final made = await db.ensurePlanBills(paidOn, only: rent);
        await db.dropPlanBills(made);
        await db.restoreSnapshot(before);
        expect(await coming(), [october]);
        await db.restoreSnapshot(after);
        await db.bringBackPlanBills(made, rent);
        expect(await coming(), [november]);
        expect((await line(10)).paidOn, paidOn);
      });

      test(
        'dated late after it was confirmed, it is still that bill',
        () async {
          await confirm(october);
          await db.ensurePlanBills(october, only: rent);
          await db.editTransaction(
            transactionId: bill,
            accountId: checking,
            date: paidOn,
            today: paidOn,
          );
          expect((await line(10)).paidOn, paidOn);
          expect((await line(11)).paidOn, isNull);
          expect(await coming(), [november]);
        },
      );

      test('confirmed near its date, nothing is kept on the row', () async {
        await confirm(DateTime(2026, 10, 3));
        await db.ensurePlanBills(paidOn, only: rent);
        expect(
          (await db.loadLedger()).prefs,
          isNot(contains(billPaidKey(bill))),
        );
        expect(await coming(), [november]);
      });

      test(
        'the row offers no Not this payment: it was taken as nothing',
        () async {
          await confirm(paidOn);
          final ledger = await db.loadLedger();
          expect(ledger.prefs, contains(billPaidKey(bill)));
          final row = ledger
              .registerFor(checking)
              .posted
              .singleWhere((r) => r.txnId == bill);
          expect(billTies(ledger.prefs, row), isEmpty);
        },
      );

      Future<void> move(DateTime on, DateTime today) => db.editTransaction(
        transactionId: bill,
        accountId: checking,
        date: on,
        today: today,
      );
      Future<int> spend(int into, int amount, DateTime on) =>
          db.postTransaction(
            date: on,
            lines: [
              (
                accountId: checking,
                amount: -amount,
                cleared: Cleared.uncleared,
              ),
              (accountId: into, amount: amount, cleared: Cleared.uncleared),
            ],
          );

      test('confirmed late by an older version, correcting its date gives it '
          'back its own month', () async {
        await confirm(paidOn);
        // As a version before this left it: nothing kept.
        await db.setPreference(billPaidKey(bill), null);
        expect((await line(10)).paidOn, isNull);
        await move(DateTime(2026, 10, 2), paidOn);
        expect((await line(10)).paidOn, DateTime(2026, 10, 2));
        expect((await line(11)).paidOn, isNull);
        // And moved again, further off, it is still October's.
        await move(DateTime(2026, 10, 19), paidOn);
        expect((await line(10)).paidOn, DateTime(2026, 10, 19));
      });

      test('moved to the next date before that one is scheduled, it is that '
          'one, and the one after is next', () async {
        await move(november, DateTime(2026, 9, 28));
        await confirm(november);
        await db.ensurePlanBills(november, only: rent);
        expect(await coming(), [DateTime(2026, 12, 1)]);
        expect((await line(11)).paidOn, november);
      });

      test('moved onto the next date once that one is scheduled, both are to '
          'pay', () async {
        await db.ensurePlanBills(paidOn, only: rent);
        await move(november, paidOn);
        expect(await coming(), [november, november]);
        await confirm(november);
        expect(await coming(), [november]);
        expect((await line(10)).paidOn, november);
        expect((await line(11)).paidOn, isNull);
      });

      test('a row that pays a bill moved to another day pays the bill of its '
          'own date', () async {
        await move(paidOn, october);
        await db.payBill(
          billId: bill,
          billAccountId: checking,
          foundId: await spend(rent, 50000000, paidOn),
          today: paidOn,
          planCategoryId: rent,
        );
        expect((await line(10)).paidOn, paidOn);
        expect(await coming(), [november]);
      });

      test(
        'confirmed early after two were paid at once, it is its own',
        () async {
          await db.payBill(
            billId: bill,
            billAccountId: checking,
            foundId: await spend(rent, 100000000, october),
            today: october,
            planCategoryId: rent,
            bills: 2,
          );
          expect(await coming(), [DateTime(2026, 12, 1)]);
          bill = (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .singleWhere((r) => r.planCategoryId == rent)
              .txnId;
          final early = DateTime(2026, 11, 14);
          await confirm(early);
          expect((await line(12)).paidOn, early);
          expect((await line(11)).paidOn, isNot(early));
        },
      );

      test('a card payment made late by a transfer pays its own month, and is '
          'not taken for the next', () async {
        final card = (await db.loadLedger()).openAccounts.firstWhere(
          (a) => a.type == AccountType.liability && a.currency == Currency.mnt,
        );
        await db.setPreference('${BudgetKeys.loanPrefix}${card.id}', '$rent');
        await spend(card.id, 50000000, paidOn);
        Future<List<BillPayment>> asked() async => [
          for (final p in billPayments(await db.loadLedger(), paidOn).values)
            if (p.bill.planCategoryId == rent) p,
        ];
        final found = (await asked()).single;
        await tieBill(db, PhoneBillPaid(found.bill, found.row), paidOn);
        expect(await coming(), [november]);
        expect(await asked(), isEmpty);
        expect((await line(10)).paidOn, paidOn);
        // One tied to no plan, as a version before this left it, isn't
        // asked about for the next either.
        await db.setPlanBill(found.row.txnId, null);
        expect(await asked(), isEmpty);
      });

      test(
        'a row typed long after pays it, and the next is scheduled',
        () async {
          final typed = await db.postTransaction(
            date: paidOn,
            lines: [
              (
                accountId: checking,
                amount: -50000000,
                cleared: Cleared.uncleared,
              ),
              (accountId: rent, amount: 50000000, cleared: Cleared.uncleared),
            ],
          );
          await db.payBill(
            billId: bill,
            billAccountId: checking,
            foundId: typed,
            today: paidOn,
            planCategoryId: rent,
          );
          expect(await coming(), [november]);
          expect((await line(10)).paidOn, paidOn);
          expect((await line(11)).paidOn, isNull);
        },
      );
    });

    group('a row filed elsewhere after it paid a payment (#824)', () {
      final paidOn = DateTime(2026, 10, 6);
      final fifth = DateTime(2026, 10, 5);
      late int internet, phone, groceries;

      Future<int> monthly(String name, int day, {int amount = 5000000}) async {
        final id = await db.createCategory(name);
        await db.changeCategoryPlan(
          id,
          CategoryPlan(
            categoryId: id,
            kind: PlanKind.byDate,
            amount: amount,
            start: today,
            due: DateTime(2026, 10, day),
            everyMonths: 1,
            paidFrom: checking,
          ),
          today,
        );
        return id;
      }

      Future<List<DateTime>> coming(int category) async => [
        for (final r in (await db.loadLedger()).registerFor(checking).scheduled)
          if (r.planCategoryId == category) r.date,
      ];
      Future<int> spend(int category, DateTime on, {int amount = 5000000}) =>
          db.postSimple(
            accountId: checking,
            date: on,
            today: on,
            payee: 'Shop',
            counterAccountId: category,
            amount: -amount,
          );
      // Whatever rows pay a payment, as the app ties them after a save.
      Future<void> settle(DateTime on, {bool keepRest = false}) async {
        for (final p in billPayments(await db.loadLedger(), on).values) {
          await tieBill(
            db,
            PhoneBillPaid(p.bill, p.row, keepRest: keepRest),
            on,
          );
        }
      }

      Future<BillsOwed> file(
        Iterable<int> rows,
        int category, {
        DateTime? on,
      }) async => (await db.refiling(
        rows,
        () => db.setCategoryMany(
          transactionIds: rows,
          accountId: checking,
          categoryId: category,
        ),
        today: on ?? paidOn,
      )).owed;
      List<(int?, DateTime)> due(BillsOwed owed) => [
        for (final b in owed.bills) (b.category, b.date),
      ];
      // The amount of the payment waiting on a day.
      Future<int> waiting(int category, DateTime on) async =>
          (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .singleWhere((r) => r.planCategoryId == category && r.date == on)
              .amount;
      Future<void> undoFile(
        BillsOwed owed,
        Iterable<int> rows,
        int from,
      ) async {
        await owed.undo();
        await db.restoreCategories({for (final r in rows) r: from}, checking);
      }

      // What the ledger holds about payments, to compare after an undo.
      Future<List<String>> state() async {
        final ledger = await db.loadLedger();
        return [
          for (final t in ledger.txns)
            '${t.id} ${t.date} ${t.scheduled} ${t.planCategoryId}',
          for (final e in ledger.prefs.entries)
            if (e.key.startsWith('bill.')) '$e',
        ]..sort();
      }

      setUp(() async {
        internet = await monthly('Internet', 5);
        phone = await monthly('Phone', 8);
        groceries = await db.createCategory('Groceries at home');
      });

      test('the first payment is to pay again, and the row can pay the '
          'second; undone and done again', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
        final before = await state();

        final owed = await file([row], phone);
        expect(due(owed), [(internet, fifth)]);
        expect(await coming(internet), [fifth, DateTime(2026, 11, 5)]);
        final after = await state();

        await owed.undo();
        await db.restoreCategories({row: internet}, checking);
        expect(await state(), before);
        await db.setCategoryMany(
          transactionIds: [row],
          accountId: checking,
          categoryId: phone,
        );
        await owed.redo();
        expect(await state(), after);

        await settle(paidOn);
        expect(await coming(phone), [DateTime(2026, 11, 8)]);
        // Internet's is still to pay, and another row pays it.
        expect(await coming(internet), contains(fifth));
        await spend(internet, DateTime(2026, 10, 7));
        await settle(DateTime(2026, 10, 7));
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
      });

      test('filed back, it pays the payment again', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        await file([row], groceries);
        expect(await coming(internet), contains(fifth));
        await file([row], internet);
        await settle(paidOn);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
      });

      test('an edit that leaves the category alone leaves the payment '
          'paid', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        final before = await state();
        final (done: _, :owed) = await db.refiling(
          [row],
          () => db.editTransaction(
            transactionId: row,
            accountId: checking,
            date: paidOn,
            today: paidOn,
            payee: 'Unitel',
            memo: 'October',
            counterAccountId: internet,
            amount: -5100000,
          ),
          today: paidOn,
        );
        expect(owed.bills, isEmpty);
        expect(await state(), before);
      });

      test('of many moved at once only the latest is to pay again; one moved '
          'alone always is', () async {
        final rows = <int>[];
        for (final month in [10, 11, 12]) {
          final on = DateTime(2026, month, 6);
          rows.add(await spend(internet, on));
          await settle(on);
        }
        final december = DateTime(2026, 12, 20);
        expect(await coming(internet), [DateTime(2027, 1, 5)]);
        final before = await state();

        final one = await file([rows.first], groceries, on: december);
        expect(due(one), [(internet, fifth)]);
        expect(one.earlierPaid, isFalse);
        expect(await coming(internet), [fifth, DateTime(2027, 1, 5)]);
        await undoFile(one, [rows.first], internet);
        expect(await state(), before);

        final all = await file(rows, groceries, on: december);
        expect(due(all), [(internet, DateTime(2026, 12, 5))]);
        expect(all.earlierPaid, isTrue);
        expect(await coming(internet), [
          DateTime(2026, 12, 5),
          DateTime(2027, 1, 5),
        ]);
        // None of them is Internet's payment any more.
        final after = await state();
        expect(after.where((x) => x.contains('bill.paid.')), isEmpty);
        await undoFile(all, rows, internet);
        expect(await state(), before);
        await db.setCategoryMany(
          transactionIds: rows,
          accountId: checking,
          categoryId: groceries,
        );
        await all.redo();
        expect(await state(), after);
      });

      test('two rows that paid one between them: moved together it is to pay '
          'in full, once', () async {
        final a = await spend(internet, paidOn, amount: 2000000);
        await settle(paidOn, keepRest: true);
        final b = await spend(internet, paidOn, amount: 3000000);
        await settle(paidOn);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
        final before = await state();
        final owed = await file([a, b], groceries);
        expect(due(owed), [(internet, fifth)]);
        expect(owed.earlierPaid, isFalse);
        expect(await waiting(internet, fifth), -5000000);
        await undoFile(owed, [a, b], internet);
        expect(await state(), before);
      });

      test('two rows that paid one between them: moved one after the other, '
          'whichever goes first, it is to pay in full', () async {
        final a = await spend(internet, paidOn, amount: 2000000);
        await settle(paidOn, keepRest: true);
        final b = await spend(internet, paidOn, amount: 3000000);
        await settle(paidOn);
        final before = await state();
        for (final (first, part, second) in [
          (a, -2000000, b),
          (b, -3000000, a),
        ]) {
          final one = await file([first], groceries);
          expect(due(one), [(internet, fifth)]);
          expect(await waiting(internet, fifth), part);
          final two = await file([second], groceries);
          expect(due(two), [(internet, fifth)]);
          expect(await waiting(internet, fifth), -5000000);
          await undoFile(two, [second], internet);
          expect(await waiting(internet, fifth), part);
          await undoFile(one, [first], internet);
          expect(await state(), before);
        }
      });

      test('two parts of one payment, the rest still to pay', () async {
        final rows = <int>[];
        for (final amount in [2500000, 1000000]) {
          rows.add(await spend(internet, paidOn, amount: amount));
          await settle(paidOn, keepRest: true);
        }
        expect(await waiting(internet, fifth), -1500000);
        final one = await file([rows.first], groceries);
        expect(await waiting(internet, fifth), -4000000);
        await undoFile(one, [rows.first], internet);
        expect(await waiting(internet, fifth), -1500000);
        final both = await file(rows, groceries);
        expect(due(both), [(internet, fifth)]);
        expect(await waiting(internet, fifth), -5000000);
      });

      test('one row that paid two months: both are to pay again', () async {
        final row = await spend(internet, paidOn, amount: 10000000);
        final p = billPayments(await db.loadLedger(), paidOn).values.single;
        await tieBill(db, PhoneBillPaid(p.bill, p.row, bills: 2), paidOn);
        expect(await coming(internet), [DateTime(2026, 12, 5)]);
        final before = await state();
        final owed = await file([row], groceries);
        expect(due(owed), [
          (internet, fifth),
          (internet, DateTime(2026, 11, 5)),
        ]);
        expect(await coming(internet), [
          fifth,
          DateTime(2026, 11, 5),
          DateTime(2026, 12, 5),
        ]);
        await undoFile(owed, [row], internet);
        expect(await state(), before);
      });

      test('with the plan on another day since, the old day\'s payment '
          'doesn\'t come back beside the new one\'s', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        final plan = (await db.loadLedger()).plans[internet]!;
        await db.changeCategoryPlan(
          internet,
          CategoryPlan(
            categoryId: internet,
            kind: PlanKind.byDate,
            amount: plan.amount,
            start: plan.start,
            due: DateTime(2026, 10, 20),
            everyMonths: 1,
            paidFrom: checking,
          ),
          paidOn,
        );
        final now = await coming(internet);
        final owed = await file([row], groceries);
        expect(owed.bills, isEmpty);
        expect(await coming(internet), now);
        expect(now, [DateTime(2026, 10, 20)]);
      });

      test('a row filed elsewhere by an older version, which left its payment '
          'tied, can pay another when it is filed again', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        // As 0.194.1 did it.
        await db.setCategoryMany(
          transactionIds: [row],
          accountId: checking,
          categoryId: groceries,
        );
        final owed = await file([row], phone);
        expect(owed.bills, isEmpty);
        await settle(paidOn);
        expect(await coming(phone), [DateTime(2026, 11, 8)]);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
      });

      test('a split whose line leaves the category: that payment is to pay '
          'again, the other stays paid', () async {
        final row = await db.postSplit(
          accountId: checking,
          date: paidOn,
          today: paidOn,
          payee: 'Unitel',
          splits: [
            (categoryId: internet, amount: -5000000),
            (categoryId: phone, amount: -5000000),
          ],
        );
        await settle(paidOn);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
        expect(await coming(phone), [DateTime(2026, 11, 8)]);
        for (final (stays, leaves, day) in [
          (internet, phone, 8),
          (phone, internet, 5),
        ]) {
          final before = await state();
          final was = await db.snapshot(row);
          final (done: _, :owed) = await db.refiling(
            [row],
            () => db.editTransaction(
              transactionId: row,
              accountId: checking,
              date: paidOn,
              today: paidOn,
              payee: 'Unitel',
              splits: [
                (categoryId: stays, amount: -5000000),
                (categoryId: groceries, amount: -5000000),
              ],
            ),
            today: paidOn,
          );
          expect(due(owed), [(leaves, DateTime(2026, 10, day))]);
          expect(await coming(leaves), contains(DateTime(2026, 10, day)));
          expect(await coming(stays), hasLength(1));
          await owed.undo();
          await db.restoreSnapshot(was);
          expect(await state(), before);
        }
      });

      test('one that paid part of it leaves the whole to pay', () async {
        final row = await spend(internet, paidOn, amount: 2000000);
        await settle(paidOn, keepRest: true);
        expect(await waiting(internet, fifth), -3000000);
        final owed = await file([row], groceries);
        expect(due(owed), [(internet, fifth)]);
        expect(await waiting(internet, fifth), -5000000);
        await owed.undo();
        expect(await waiting(internet, fifth), -3000000);
      });

      test('money paid into a card, changed to something bought: the card\'s '
          'payment is to pay again', () async {
        final visa = await db.createAccount(
          name: 'Visa',
          type: AccountType.liability,
        );
        await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$internet');
        final row = await db.postSimple(
          accountId: checking,
          date: paidOn,
          today: paidOn,
          payee: 'Visa',
          counterAccountId: visa,
          amount: -5000000,
        );
        await settle(paidOn);
        expect(await coming(internet), [DateTime(2026, 11, 5)]);
        final (done: _, :owed) = await db.refiling(
          [row],
          () => db.editTransaction(
            transactionId: row,
            accountId: checking,
            date: paidOn,
            today: paidOn,
            counterAccountId: groceries,
          ),
          today: paidOn,
        );
        expect(due(owed), [(internet, fifth)]);
        expect(await coming(internet), contains(fifth));
      });

      group('Not this payment (#826)', () {
        Future<BillsOwed> notIt(int row) =>
            db.notTheBill(rowId: row, planCategoryId: internet, today: paidOn);
        Future<bool> asked(int row) async => billPayments(
          await db.loadLedger(),
          paidOn,
        ).values.any((p) => p.row.txnId == row);

        test('of two rows that paid one between them, each leaves its own '
            'part to pay; undone and done again', () async {
          final a = await spend(internet, paidOn, amount: 2000000);
          await settle(paidOn, keepRest: true);
          final b = await spend(internet, paidOn, amount: 3000000);
          await settle(paidOn);
          final before = await state();
          for (final (first, part, second) in [
            (a, -2000000, b),
            (b, -3000000, a),
          ]) {
            final one = await notIt(first);
            expect(due(one), [(internet, fifth)]);
            expect(await waiting(internet, fifth), part);
            expect(await asked(first), isFalse);
            final after = await state();
            await one.undo();
            expect(await state(), before);
            await one.redo();
            expect(await state(), after);
            final two = await notIt(second);
            expect(due(two), [(internet, fifth)]);
            expect(await waiting(internet, fifth), -5000000);
            await two.undo();
            expect(await waiting(internet, fifth), part);
            await one.undo();
            expect(await state(), before);
          }
        });

        test(
          'of a payment moved to a day nearer the next, which keeps its '
          'own: all of it is to pay, whichever way it is let go of',
          () async {
            final bill = (await db.loadLedger())
                .registerFor(checking)
                .scheduled
                .singleWhere((r) => r.planCategoryId == internet);
            final on = DateTime(2026, 10, 23);
            await db.editTransaction(
              transactionId: bill.txnId,
              accountId: checking,
              date: on,
              today: paidOn,
            );
            expect(
              (await db.loadLedger()).prefs.keys,
              contains(billPaidKey(bill.txnId)),
            );
            final after = DateTime(2026, 10, 24);
            final row = await spend(internet, after);
            final p = billPayments(
              await db.loadLedger(),
              after,
            ).values.singleWhere((p) => p.row.txnId == row);
            expect(p.bill.txnId, bill.txnId);
            await tieBill(db, PhoneBillPaid(p.bill, p.row), after);
            final before = await state();
            final owed = await notIt(row);
            expect(due(owed), [(internet, on)]);
            expect(await waiting(internet, on), -5000000);
            await owed.undo();
            expect(await state(), before);
            final filed = await file([row], groceries, on: after);
            expect(due(filed), [(internet, on)]);
            expect(await waiting(internet, on), -5000000);
          },
        );

        test('with the rest confirmed on its own row, that row keeps its '
            'amount and nothing is due', () async {
          final a = await spend(internet, paidOn, amount: 2000000);
          await settle(paidOn, keepRest: true);
          final rest = (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .singleWhere(
                (r) => r.planCategoryId == internet && r.date == fifth,
              );
          await db.editTransaction(
            transactionId: rest.txnId,
            accountId: checking,
            date: paidOn,
            today: paidOn,
            confirm: true,
          );
          await db.ensurePlanBills(paidOn);
          final before = await state();
          final owed = await notIt(a);
          expect(owed.bills, isEmpty);
          final row = (await db.loadLedger())
              .registerFor(checking)
              .posted
              .singleWhere((r) => r.txnId == rest.txnId);
          expect(row.amount, -3000000);
          expect(await coming(internet), [DateTime(2026, 11, 5)]);
          await owed.undo();
          expect(await state(), before);
        });

        test('with no payment for the rest, nothing is due', () async {
          final a = await spend(internet, paidOn, amount: 2000000);
          await settle(paidOn, keepRest: true);
          final rest = (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .singleWhere(
                (r) => r.planCategoryId == internet && r.date == fifth,
              );
          await db.softDeleteMany([rest.txnId]);
          await db.setPreference(
            billSkippedKey(rest.txnId),
            billSkippedValue(internet, fifth),
          );
          await db.ensurePlanBills(paidOn);
          final now = await coming(internet);
          final owed = await notIt(a);
          expect(owed.bills, isEmpty);
          expect(await coming(internet), now);
        });

        test('of a payment put in by hand', () async {
          final bill = await db.postSimple(
            accountId: checking,
            date: DateTime(2026, 10, 7),
            today: paidOn,
            payee: 'Dentist',
            counterAccountId: groceries,
            amount: -4000000,
          );
          expect(
            (await db.loadLedger()).txns
                .singleWhere((t) => t.id == bill)
                .scheduled,
            isTrue,
          );
          final row = await db.postSimple(
            accountId: checking,
            date: paidOn,
            today: paidOn,
            payee: 'Dentist',
            counterAccountId: groceries,
            amount: -4000000,
          );
          final p = billPayments(await db.loadLedger(), paidOn).values.single;
          expect((p.bill.txnId, p.row.txnId), (bill, row));
          await tieBill(db, PhoneBillPaid(p.bill, p.row), paidOn);
          final before = await state();
          final owed = await db.notTheBill(
            rowId: row,
            planCategoryId: null,
            today: paidOn,
          );
          expect(due(owed), [(null, DateTime(2026, 10, 7))]);
          expect(
            (await db.loadLedger()).txns
                .singleWhere((t) => t.id == bill)
                .scheduled,
            isTrue,
          );
          expect(await asked(row), isFalse);
          final after = await state();
          await owed.undo();
          expect(await state(), before);
          await owed.redo();
          expect(await state(), after);
        });
      });

      test('its category deleted into another: it can pay that one\'s '
          'payment; undone and done again (#826)', () async {
        final on = DateTime(2026, 10, 7);
        final row = await spend(internet, on);
        await settle(on);
        final before = await state();
        final done = await db.deleteCategory(internet, into: phone);
        // Phone's is still to pay, and asks about the row. Nothing was paid
        // without asking.
        final asked = billPayments(await db.loadLedger(), on).values.single;
        expect(asked.row.txnId, row);
        expect(asked.bill.planCategoryId, phone);
        final after = await state();
        expect(after.where((x) => x.contains('bill.paid.')), isEmpty);
        await db.undeleteCategory(done);
        expect(await state(), before);
        await db.deleteCategory(internet, into: phone);
        expect(await state(), after);
        await settle(on);
        expect(await coming(phone), [DateTime(2026, 11, 8)]);
      });

      test('the same for a payment confirmed on its own row, late, and one '
          'still coming (#826)', () async {
        final own = (await db.loadLedger())
            .registerFor(checking)
            .scheduled
            .singleWhere((r) => r.planCategoryId == internet);
        // Internet's of 10.05, paid on 10.21: nearer November's.
        final on = DateTime(2026, 10, 21);
        await db.editTransaction(
          transactionId: own.txnId,
          accountId: checking,
          date: on,
          today: on,
          confirm: true,
        );
        await db.ensurePlanBills(on);
        final before = await state();
        final done = await db.deleteCategory(internet, into: phone);
        final ledger = await db.loadLedger();
        // What Internet had coming is in Phone, still that payment, so the
        // bank's row of it is known. None comes after it.
        final left = ledger
            .registerFor(checking)
            .scheduled
            .singleWhere((r) => r.planCategoryId == internet);
        expect(
          (left.date, left.categoryId, left.payee),
          (DateTime(2026, 11, 5), phone, 'Phone'),
        );
        expect(
          forecastOf(
            ledger,
            ledger.accounts[checking]!,
            today: on,
            span: ForecastSpan.year,
          ).steps.where((s) => s.row.planCategoryId == internet),
          hasLength(1),
        );
        final bank = [
          ImportRow(
            sourceRow: 1,
            date: DateTime(2026, 11, 5),
            amount: -5000000,
            payee: 'POS 1234',
          ),
        ];
        final plan = await db.planImport(
          checking,
          bank,
          importKeys(checking, bank),
        );
        expect(plan.rows.single.match?.transactionId, left.txnId);
        // Phone's of 10.08 is late, and the row is a payment in Phone since.
        final asked = billPayments(ledger, on).values.single;
        expect(
          (asked.row.txnId, asked.bill.planCategoryId),
          (own.txnId, phone),
        );
        await db.undeleteCategory(done);
        expect(await state(), before);
      });

      test('a split that paid both, one deleted into the other, stays the '
          'other\'s payment (#826)', () async {
        final row = await db.postSplit(
          accountId: checking,
          date: paidOn,
          today: paidOn,
          payee: 'Unitel',
          splits: [
            (categoryId: internet, amount: -5000000),
            (categoryId: phone, amount: -5000000),
          ],
        );
        await settle(paidOn);
        for (final (gone, stays) in [(internet, phone), (phone, internet)]) {
          final before = await state();
          final done = await db.deleteCategory(gone, into: stays);
          final ledger = await db.loadLedger();
          final r = ledger
              .registerFor(checking)
              .posted
              .singleWhere((r) => r.txnId == row);
          expect(billTies(ledger.prefs, r).single.category, stays);
          expect(billPayments(ledger, paidOn), isEmpty);
          await db.undeleteCategory(done);
          expect(await state(), before);
        }
      });

      test('a card\'s payments, whose category has no rows of its own: '
          'deleted, they can pay another (#826)', () async {
        final visa = await db.createAccount(
          name: 'Visa',
          type: AccountType.liability,
        );
        await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$internet');
        final row = await db.postSimple(
          accountId: checking,
          date: paidOn,
          today: paidOn,
          payee: 'Visa',
          counterAccountId: visa,
          amount: -5000000,
        );
        await settle(paidOn);
        final before = await state();
        // Its coming payment was made in the category, and goes first.
        await db.changeCategoryPlan(internet, null, paidOn);
        final planless = await state();
        final done = await db.deleteCategory(internet);
        await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$phone');
        final asked = billPayments(await db.loadLedger(), paidOn).values.single;
        expect((asked.row.txnId, asked.bill.planCategoryId), (row, phone));
        await db.setPreference('${BudgetKeys.loanPrefix}$visa', '$internet');
        await db.undeleteCategory(done);
        expect(await state(), planless);
        expect(before, isNot(planless));
      });

      test('with the plan gone since, no payment comes back', () async {
        final row = await spend(internet, paidOn);
        await settle(paidOn);
        await db.changeCategoryPlan(internet, null, paidOn);
        final owed = await file([row], groceries);
        expect(owed.bills, isEmpty);
        expect(await coming(internet), isEmpty);
      });
    });

    group('a bill skipped further ahead (#357)', () {
      final october = DateTime(2026, 10, 1);
      final november = DateTime(2026, 11, 1);
      final december = DateTime(2026, 12, 1);
      late int water;

      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(checking).scheduled)
          if (r.planCategoryId == water) r.date,
      ];
      Future<void> skipAhead(DateTime d) => db.setPreference(
        billSkippedDayKey(water, d),
        billSkippedValue(water, d),
      );
      // As No payment this time does on the bill's own row.
      Future<int> skipRow() async {
        final ledger = await db.loadLedger();
        final row = ledger
            .registerFor(checking)
            .scheduled
            .firstWhere((r) => r.planCategoryId == water);
        await db.softDeleteMany([row.txnId]);
        await db.setPreference(
          billSkippedKey(row.txnId),
          billSkippedValue(water, row.date),
        );
        await db.ensurePlanBills(today, only: water);
        return row.txnId;
      }

      setUp(() async {
        water = await categoryId('Household');
        await db.changeCategoryPlan(
          water,
          CategoryPlan(
            categoryId: water,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: today,
            due: october,
            everyMonths: 1,
            paidFrom: checking,
          ),
          today,
        );
      });

      test('the forecast and the budget leave it out', () async {
        await skipAhead(november);
        final ledger = await db.loadLedger();
        final projected = projectScheduled(
          ledger.registerFor(checking).scheduled,
          until: DateTime(2026, 12, 31),
          payById: ledger.payScheduleById,
          planOf: (id) => ledger.plans[id],
          skipped: (plan) => Budget.skippedBills(ledger, plan),
        );
        expect(
          projected.where((r) => r.planCategoryId == water).map((r) => r.date),
          [december],
        );
        PlanLine line(int month) => Budget.of(
          ledger,
          start: DateTime(2026, month),
          end: DateTime(2026, month + 1, 0),
          today: today,
        ).lines[water]!.plan!;
        expect(line(11).noBills, [november]);
        expect(line(11).due, december);
        expect(line(10).noBills, isEmpty);
        expect(line(10).due, october);
      });

      test('nothing schedules it', () async {
        await skipAhead(november);
        await skipRow();
        expect(await coming(), [december]);
        expect(await db.ensurePlanBills(today), isEmpty);
      });

      test('a date the plan no longer has says nothing', () async {
        await skipAhead(DateTime(2026, 11, 5));
        final ledger = await db.loadLedger();
        final line = Budget.of(
          ledger,
          start: DateTime(2026, 11),
          end: DateTime(2026, 11, 30),
          today: today,
        ).lines[water]!;
        expect(line.plan!.noBills, isEmpty);
      });

      test('Bring it back schedules it when a later bill took its place, '
          'and is undone', () async {
        await skipAhead(november);
        await skipRow();
        final back = await db.bringBackBill(water, november, today);
        expect(await coming(), [november, december]);
        expect(back.settings.keys, [billSkippedDayKey(water, november)]);
        expect(await db.ensurePlanBills(today), isEmpty);
        await db.dropPlanBills(back.made);
        await skipAhead(november);
        expect(await coming(), [december]);
      });

      test(
        'Bring it back leaves a date still ahead to be scheduled in turn',
        () async {
          await skipAhead(november);
          final back = await db.bringBackBill(water, november, today);
          expect(back.made, isEmpty);
          expect(await coming(), [october]);
          expect(await db.ensurePlanBills(today), isEmpty);
          expect(
            (await db.loadLedger()).prefs,
            isNot(contains(billSkippedDayKey(water, november))),
          );
        },
      );

      test('Bring it back schedules the bill a row was skipped for anew, '
          'at the plan as it is now', () async {
        await skipRow();
        expect(await coming(), [november]);
        final plan = (await db.loadLedger()).plans[water]!;
        await db.changeCategoryPlan(
          water,
          CategoryPlan(
            categoryId: water,
            kind: PlanKind.byDate,
            amount: 7000000,
            start: plan.start,
            due: october,
            everyMonths: 1,
            paidFrom: checking,
          ),
          today,
        );
        await db.bringBackBill(water, october, today);
        expect(await coming(), [october, november]);
        expect(
          (await db.loadLedger())
              .registerFor(checking)
              .scheduled
              .where((r) => r.planCategoryId == water)
              .map((r) => r.amount),
          [-7000000, -7000000],
        );
      });

      PlanLine lineIn(LedgerData ledger, int month) => Budget.of(
        ledger,
        start: DateTime(2026, month),
        end: DateTime(2026, month + 1, 0),
        today: today,
      ).lines[water]!.plan!;
      Future<void> assign(int month, int amount) => db.setBudgetAmount(
        water,
        DateTime(2026, month),
        DateTime(2026, month + 1, 0),
        amount,
      );

      test('a skipped month asks nothing, and the next asks its bill, '
          'not short (owner, 2026-11-03)', () async {
        await skipAhead(november);
        final ledger = await db.loadLedger();
        expect(lineIn(ledger, 11).planned, 0);
        expect(lineIn(ledger, 11).dueHere, isFalse);
        expect(lineIn(ledger, 12).planned, 5000000);
        expect(lineIn(ledger, 12).overdue, 0);
        expect(lineIn(ledger, 12).dueHere, isTrue);
      });

      test(
        'skipped, then paid after all: the next is saved for again',
        () async {
          await assign(11, 5000000);
          await skipAhead(november);
          await db.postSimple(
            accountId: checking,
            date: DateTime(2026, 11, 2),
            today: DateTime(2026, 11, 2),
            payee: 'Water',
            counterAccountId: water,
            amount: -5000000,
          );
          final ledger = await db.loadLedger();
          expect(lineIn(ledger, 11).noBills, isEmpty);
          expect(lineIn(ledger, 12).planned, 5000000);
        },
      );

      test(
        'money waiting for a bill not yet paid isn\'t the next one\'s',
        () async {
          await assign(10, 5000000);
          await skipAhead(november);
          expect(lineIn(await db.loadLedger(), 12).planned, 5000000);
        },
      );

      test(
        'a bill confirmed early, across a skipped one, is the later one',
        () async {
          final plan = (await db.loadLedger()).plans[water]!;
          expect(
            Budget.billDate(plan, DateTime(2026, 11, 3), skipped: {november}),
            december,
          );
          expect(Budget.billDate(plan, DateTime(2026, 11, 3)), november);
        },
      );

      test('Bring it back on a date gone by is overdue there', () async {
        await skipAhead(november);
        await db.bringBackBill(water, november, DateTime(2026, 11, 20));
        // Overdue there, with the next one beside it.
        expect(await coming(), [october, november, december]);
      });
    });

    test(
      'a chosen span runs to its date, paydays and bills projected',
      () async {
        // Pay on the 25th into checking: 09.25 is scheduled. Water on the
        // 1st, monthly, paid from checking: 10.01 is scheduled.
        await db.savePaySchedule(
          accountId: checking,
          amount: 100000000,
          rule: PayRule.monthly,
          day1: 25,
          today: today,
        );
        final water = await categoryId('Household');
        await db.changeCategoryPlan(
          water,
          CategoryPlan(
            categoryId: water,
            kind: PlanKind.byDate,
            amount: 5000000,
            start: today,
            due: DateTime(2026, 10, 1),
            everyMonths: 1,
            paidFrom: checking,
          ),
          today,
        );
        final ledger = await db.loadLedger();
        final scheduled = ledger.registerFor(checking).scheduled;
        final until = ForecastSpan.days90.endFrom(today);
        expect(until, DateTime(2026, 12, 15));
        final projected = projectScheduled(
          scheduled,
          until: DateTime(2026, 12, 31),
          payById: ledger.payScheduleById,
          planOf: (id) => ledger.plans[id],
        );
        final f = buildForecast(
          working: ledger.summaryFor(checking).working,
          today: today,
          scheduled: scheduled,
          payIsSetUp: true,
          until: DateTime(2026, 12, 31),
          projected: projected,
        );
        expect(f.fixedEnd, isTrue);
        expect(f.throughPeriod, isFalse);
        expect(f.end, DateTime(2026, 12, 31));
        // The scheduled payday is a step, and the three after it follow the
        // schedule (10.25 is a Sunday: the Friday before).
        expect(f.paydayCounted, isTrue);
        expect(
          f.steps.where((s) => s.row.payScheduleId != null).map((s) => s.date),
          [
            DateTime(2026, 9, 25),
            DateTime(2026, 10, 23),
            DateTime(2026, 11, 25),
            DateTime(2026, 12, 25),
          ],
        );
        // The projected paychecks are money in, beside the demo's own
        // salary typed by hand on 10.10 (with pay set up, money in, not a
        // payday); the scheduled payday is the step.
        expect(f.inTotal, 300000000 + 250000000);
        // The bill comes on the 1st each month through the date, the
        // projected ones as copies of the scheduled row (a click opens it).
        final bills = f.steps.where((s) => s.row.planCategoryId == water);
        expect(bills.map((s) => s.date), [
          DateTime(2026, 10, 1),
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 1),
        ]);
        expect(bills.map((s) => s.row.txnId).toSet().length, 1);
        // Through the pay period (09.25 to 10.23), nothing is projected: the
        // one scheduled bill, as before.
        final pay = ledger.paySchedules.single;
        final byPay = buildForecast(
          working: ledger.summaryFor(checking).working,
          today: today,
          scheduled: scheduled,
          payIsSetUp: true,
          paydayAfter: (row) {
            final next = pay.nextAfter(row.date);
            return (date: next, amount: pay.amountOn(next));
          },
          projected: projected,
        );
        expect(byPay.fixedEnd, isFalse);
        expect(byPay.end, DateTime(2026, 10, 23));
        expect(
          byPay.steps.where((s) => s.row.planCategoryId == water).length,
          1,
        );
      },
    );

    test('a late advance on split pay still ends at the rest', () {
      // Advance on the 10th, the rest on the 25th; the 09.10 advance moved
      // to 09.18 is nearer 09.25 by date, but it's the advance by amount.
      const plan = PaySchedule(
        id: 1,
        categoryId: 1,
        accountId: 1,
        amount: 300,
        amount2: 100,
        rule: PayRule.twiceMonthly,
        day1: 25,
        day2: 10,
      );
      final moved = DateTime(2026, 9, 18);
      expect(
        plan.nextAfter(plan.plannedFor(moved, paid: 100)),
        DateTime(2026, 9, 25),
      );
    });

    test('a day picked for Custom… runs the forecast to it', () {
      final today = DateTime(2026, 9, 16);
      // A length is worked out from today; a picked day is the end itself.
      expect(
        ForecastSpan.custom.endFrom(today, customEnd: DateTime(2027, 2, 16)),
        DateTime(2027, 2, 16),
      );
      // Nothing picked: 30 days, the same fallback a pay period with no
      // payday ahead gets, so the card still draws.
      expect(
        ForecastSpan.custom.endFrom(today),
        ForecastSpan.days30.endFrom(today),
      );
      expect(ForecastSpan.parse('custom'), ForecastSpan.custom);
      // Tomorrow is the first day that can be picked.
      expect(ForecastSpan.firstCustom(today), DateTime(2026, 9, 17));
      expect(
        ForecastSpan.parseCustomEnd('2026-09-17T00:00:00.000', today),
        DateTime(2026, 9, 17),
      );
      // A day picked in the autumn has gone by in the spring: the forecast
      // falls back rather than drawing backwards.
      expect(
        ForecastSpan.parseCustomEnd(
          '2026-09-20T00:00:00.000',
          DateTime(2027, 3, 1),
        ),
        isNull,
      );
      // Past two years the bills a forecast projects run out before the
      // end does, so that is as far as a picked day goes.
      expect(
        ForecastSpan.parseCustomEnd('2040-01-01T00:00:00.000', today),
        DateTime(2028, 9, 16),
      );
      // The day itself still draws, at any hour of it: it is the day the
      // whole choice was made for. Only a day truly past falls back.
      expect(
        ForecastSpan.parseCustomEnd(
          '2026-09-16T00:00:00.000',
          DateTime(2026, 9, 16, 14, 30),
        ),
        DateTime(2026, 9, 16),
      );
      expect(
        ForecastSpan.parseCustomEnd('2026-09-15T00:00:00.000', today),
        isNull,
      );
      expect(ForecastSpan.parseCustomEnd('not a date', today), isNull);
      expect(ForecastSpan.parseCustomEnd(null, today), isNull);
    });

    test(
      'money due on the day picked with Custom… is not counted as arrived',
      () {
        // Owner, 2026-11-09 (#410): a day gets picked because something has
        // to be paid that day, so a salary or a refund due the same day is
        // held back the way a pay period holds back the paycheck that ends
        // it. A fixed length stops wherever it stops, and counts everything.
        final today = DateTime(2026, 9, 16);
        RegisterRow row(
          int txn,
          DateTime date,
          int amount, {
          bool pay = false,
          RowKind kind = RowKind.simple,
        }) => RegisterRow(
          txnId: txn,
          entryId: txn,
          date: date,
          payee: 'P',
          memo: '',
          amount: amount,
          cleared: Cleared.uncleared,
          scheduled: true,
          kind: kind,
          categoryLabel: pay ? 'Salary' : 'Rent',
          categoryId: 1,
          splitLines: const [],
          incomeCategory: pay,
          payScheduleId: pay ? 7 : null,
        );
        // School fees on 10.14, the day the salary lands; the picked day.
        final picked = DateTime(2026, 10, 14);
        final fees = row(1, picked, -90000000);
        final salary = row(2, picked, 250000000, pay: true);
        final refund = row(3, picked, 5000000);
        final earlier = row(4, DateTime(2026, 10, 10), 5000000);

        final f = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [fees, salary, refund, earlier],
          payIsSetUp: true,
          until: picked,
          untilChosen: true,
        );
        // The fees go out; neither the salary nor the refund comes in.
        expect(f.steps.map((s) => s.row), [earlier, fees]);
        expect(f.inTotal, 5000000);
        expect(f.endBalance, 100000000 + 5000000 - 90000000);
        expect(f.firstShort, isNull);
        // The card still names what it held back, past the end, so none of
        // the money disappears from the screen: the refund first, then the
        // paycheck, the order the walk would have taken them.
        expect(f.heldBack, [same(refund), same(salary)]);

        // The same rows to a fixed length ending that day count in full:
        // nobody reads day 28 of a 30 day look as a deadline.
        final fixed = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [fees, salary, refund, earlier],
          payIsSetUp: true,
          until: picked,
        );
        // On the day, bills first, then the refund, then the paycheck: the
        // cautious order the forecast already uses.
        expect(fixed.steps.map((s) => s.row), [earlier, fees, refund, salary]);
        expect(fixed.heldBack, isEmpty);
        expect(fixed.endBalance, 100000000 + 5000000 - 90000000 + 255000000);

        // Extending the picked day by one shows it all arriving (the
        // owner's own test of the rule).
        final nextDay = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [fees, salary, refund, earlier],
          payIsSetUp: true,
          until: DateTime(2026, 10, 15),
          untilChosen: true,
        );
        expect(nextDay.endBalance, fixed.endBalance);
        expect(nextDay.heldBack, isEmpty);

        // A transfer in on the picked day is the household's own doing and
        // counts on both sides, as it does on a pay period's last day.
        final moved = row(5, picked, 20000000, kind: RowKind.transfer);
        final withMove = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [fees, salary, moved],
          payIsSetUp: true,
          until: picked,
          untilChosen: true,
        );
        expect(withMove.steps.map((s) => s.row), [fees, moved]);
        expect(withMove.moveIn, 20000000);

        // Bills on the picked day can leave the account short, which is the
        // cautious answer the owner asked for: the household would have
        // this much if the salary hasn't landed when the fees go out.
        final short = buildForecast(
          working: 10000000,
          today: today,
          scheduled: [fees, salary],
          payIsSetUp: true,
          until: picked,
          untilChosen: true,
        );
        expect(short.firstShort, picked);
        expect(short.endBalance, 10000000 - 90000000);
        // A projected paycheck — the ones after the next, which only this
        // forecast knows about — is held back and named the same way. It
        // was the hole the budget-app review found: the scheduled payday
        // had been counted, so nothing named the one that was dropped.
        final projectedPay = row(6, picked, 250000000, pay: true);
        final later = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [earlier],
          payIsSetUp: true,
          until: picked,
          untilChosen: true,
          projected: [fees, projectedPay],
        );
        expect(later.steps.map((s) => s.row), [earlier, fees]);
        expect(later.heldBack, [same(projectedPay)]);

        // Income typed by hand while pay is set up elsewhere — a shop's
        // takings, an invoice — is held back and named too.
        final invoice = row(7, picked, 70000000);
        final byHand = buildForecast(
          working: 100000000,
          today: today,
          scheduled: [salary, fees, invoice],
          payIsSetUp: true,
          until: picked,
          untilChosen: true,
        );
        expect(byHand.heldBack, [same(invoice), same(salary)]);

        // A card is never held back: owing is not a warning, so a payment
        // that lands late only ever helps, and holding it back would
        // overstate what the household owes.
        final card = buildForecast(
          working: -64020000,
          today: today,
          scheduled: [row(8, picked, 64020000, kind: RowKind.transfer)],
          owed: true,
          until: picked,
          untilChosen: true,
        );
        expect(card.endBalance, 0);
        expect(card.heldBack, isEmpty);
      },
    );

    test('a forecast that ends at payday holds back that day entirely', () {
      // The budget-app review's finding: the rule cited the pay period, but
      // a pay period ending *at* its payday (no later one known) still let
      // a refund dated that day lift the line, while holding the paycheck
      // back. Both are money that may land after the bills.
      final today = DateTime(2026, 9, 16);
      RegisterRow row(int txn, DateTime date, int amount, {bool pay = false}) =>
          RegisterRow(
            txnId: txn,
            entryId: txn,
            date: date,
            payee: 'P',
            memo: '',
            amount: amount,
            cleared: Cleared.uncleared,
            scheduled: true,
            kind: RowKind.simple,
            categoryLabel: pay ? 'Salary' : 'Rent',
            categoryId: 1,
            splitLines: const [],
            incomeCategory: pay,
          );
      final payday = DateTime(2026, 10, 10);
      final salary = row(1, payday, 250000000, pay: true);
      final refund = row(2, payday, 5000000);
      final f = buildForecast(
        working: 10000000,
        today: today,
        scheduled: [salary, refund],
      );
      expect(f.end, payday);
      expect(f.steps, isEmpty);
      expect(f.heldBack, [same(refund), same(salary)]);
      expect(f.endBalance, 10000000);

      // With no payday at all the end is the app's own 30 days, which is
      // nobody's deadline: money in on it counts, as it always has.
      final horizon = buildForecast(
        working: 10000000,
        today: today,
        scheduled: [row(3, DateTime(2026, 10, 16), 5000000)],
      );
      expect(horizon.end, DateTime(2026, 10, 16));
      expect(horizon.heldBack, isEmpty);
      expect(horizon.endBalance, 15000000);
    });
  });

  group('accounts', () {
    Future<int> accountId(String name) async => (await db.loadLedger())
        .balanceSheetAccounts
        .firstWhere((a) => a.name == name)
        .id;

    test('a new account goes last, in its group, and starts cleared', () async {
      final card = await db.createAccount(
        name: ' Khan Visa ',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: card,
        date: today,
        balance: -50000000,
      );
      final data = await db.loadLedger();
      final a = data.accounts[card]!;
      expect(a.name, 'Khan Visa');
      expect(a.group, 'Credit');
      expect(data.openAccounts.last.id, card);
      final s = data.summaryFor(card);
      expect(s.cleared, -50000000);
      expect(s.working, -50000000);
      final row = data.registerFor(card).posted.single;
      expect(row.kind, RowKind.opening);
      expect(row.payee, 'Opening balance');
      // The seed's own equity account, not a second one.
      expect(
        data.accounts.values.where((a) => a.name == 'Opening balances'),
        hasLength(1),
      );
    });

    test('undoing an added account leaves it once it has rows; '
        'nothing posts to a deleted one', () async {
      final id = await db.createAccount(name: 'Spare', type: AccountType.asset);
      await db.postOpeningBalance(accountId: id, date: today, balance: 100000);
      expect(await db.deleteEmptyAccount(id), isFalse);
      expect((await db.loadLedger()).accounts[id]!.deleted, isFalse);

      final empty = await db.createAccount(
        name: 'Mistake',
        type: AccountType.asset,
      );
      expect(await db.deleteEmptyAccount(empty), isTrue);
      await expectLater(
        db.postSimple(
          accountId: checking,
          date: today,
          today: today,
          payee: 'Nowhere',
          counterAccountId: empty,
          amount: -1000,
        ),
        throwsA(isA<NotFoundException>()),
      );
      await db.undeleteAccount(DeletedAccount(empty, const []));
      expect((await db.loadLedger()).openAccounts.last.id, empty);
    });

    test(
      'changing kind flips an opening balance typed the wrong way',
      () async {
        final card = await db.createAccount(
          name: 'Golomt Visa 2',
          type: AccountType.asset,
        );
        await db.postOpeningBalance(
          accountId: card,
          date: today,
          balance: 64020000,
        );
        await db.postSimple(
          accountId: card,
          date: today,
          today: today,
          payee: 'Coffee',
          counterAccountId: await categoryId('Dining out'),
          amount: -800000,
        );
        expect(await db.setAccountType(card, AccountType.liability), isTrue);
        var data = await db.loadLedger();
        // Owed 640,200 plus the coffee, not in credit.
        expect(data.balanceOf(card), -64820000);
        expect(await db.setAccountType(card, AccountType.asset), isTrue);
        data = await db.loadLedger();
        expect(data.balanceOf(card), 63220000);
      },
    );

    test('changing kind moves the group; a reconciled opening stays', () async {
      final savings = await accountId('Khan Savings');
      await db.setAccountType(savings, AccountType.liability);
      final data = await db.loadLedger();
      expect(data.accounts[savings]!.isOwed, isTrue);
      expect(data.accounts[savings]!.group, 'Credit');
      // Checking's opening balance is locked by its statement: never flipped.
      final before = (await db.loadLedger()).summaryFor(checking).cleared;
      await db.customStatement(
        'UPDATE entries SET cleared = ${Cleared.reconciled.index} '
        'WHERE account_id = ? AND transaction_id = ('
        'SELECT MIN(transaction_id) FROM entries WHERE account_id = ?)',
        [checking, checking],
      );
      expect(await db.setAccountType(checking, AccountType.liability), isFalse);
      expect((await db.loadLedger()).summaryFor(checking).cleared, before);
    });

    test('archived: out of the lists, still in net worth', () async {
      final savings = await accountId('Khan Savings');
      await db.setArchived(savings, true);
      final data = await db.loadLedger();
      expect(data.openAccounts.map((a) => a.id), isNot(contains(savings)));
      expect(data.archivedAccounts.single.id, savings);
      expect(data.balanceSheetAccounts.map((a) => a.id), contains(savings));
      await db.setArchived(savings, false);
      expect((await db.loadLedger()).archivedAccounts, isEmpty);
    });

    test('delete: its own rows go, transfers stay on the other account, '
        'and the preview says so', () async {
      final savings = await accountId('Khan Savings');
      final before = await db.loadLedger();
      final preview = before.deletePreview(checking);
      final savingsBefore = before.registerFor(savings);
      final transfers = savingsBefore.posted
          .where((r) => r.kind == RowKind.transfer && r.payee == 'TDB Checking')
          .toList();
      expect(transfers, isNotEmpty);
      expect(
        preview.keptOn.entries
            .singleWhere((e) => e.key.name == 'Khan Savings')
            .value,
        transfers.length,
      );

      // A transfer reconciled on Checking's side locks Savings' side, until
      // Checking is deleted: its statements no longer hold anything.
      await db.customStatement(
        'UPDATE entries SET cleared = ${Cleared.reconciled.index} '
        'WHERE account_id = ? AND transaction_id = ?',
        [checking, transfers.first.txnId],
      );
      expect(
        (await db.loadLedger())
            .registerFor(savings)
            .posted
            .firstWhere((r) => r.txnId == transfers.first.txnId)
            .lockedIn,
        'TDB Checking',
      );

      final done = await db.deleteAccount(checking);
      expect(done.transactionIds, hasLength(preview.rows));
      final after = await db.loadLedger();
      expect(after.accounts[checking]!.deleted, isTrue);
      expect(
        after.balanceSheetAccounts.map((a) => a.id),
        isNot(contains(checking)),
      );
      // Savings is exactly as it was.
      expect(after.balanceOf(savings), before.balanceOf(savings));
      expect(
        after.summaryFor(savings).cleared,
        before.summaryFor(savings).cleared,
      );
      final kept = after
          .registerFor(savings)
          .posted
          .firstWhere((r) => r.txnId == transfers.first.txnId);
      expect(kept.payee, 'TDB Checking (deleted)');
      expect(kept.otherClosed, isTrue);
      expect(kept.lockedIn, isNull);
      await db.softDelete(kept.txnId); // no longer locked

      // Nothing can move onto it.
      final wallet = await accountId('Cash wallet');
      final walletRow = after.registerFor(wallet).posted.first;
      await expectLater(
        db.moveToAccount(
          transactionId: walletRow.txnId,
          fromAccountId: wallet,
          toAccountId: checking,
        ),
        throwsA(isA<NotFoundException>()),
      );

      await db.restoreMany([kept.txnId]);
      await db.undeleteAccount(done);
      final back = await db.loadLedger();
      expect(back.accounts[checking]!.deleted, isFalse);
      expect(
        back.summaryFor(checking).working,
        before.summaryFor(checking).working,
      );
      expect(
        back.registerFor(checking).posted,
        hasLength(before.registerFor(checking).posted.length),
      );
    });
  });

  group('categories', () {
    test('a category whose only rows are deleted is deleted without asking '
        'where they go; one with a row still there is not', () async {
      final dining = await categoryId('Dining out');
      final before = await db.loadLedger();
      final rows = before
          .registerFor(checking)
          .posted
          .where((r) => r.categoryId == dining)
          .toList();
      expect(rows, isNotEmpty);
      expect(await db.categoryEntryCount(dining), rows.length);
      // A row still there: it has to go somewhere.
      await expectLater(
        db.deleteCategory(dining),
        throwsA(isA<LockedException>()),
      );
      // Every row deleted, as when its account is: nothing to move.
      await db.softDeleteMany(rows.map((r) => r.txnId));
      expect(await db.categoryEntryCount(dining), 0);
      final done = await db.deleteCategory(dining);
      expect(done.entryIds, isEmpty);
      var data = await db.loadLedger();
      expect(data.categories.map((c) => c.id), isNot(contains(dining)));

      // Undo runs newest first: the category back, then its rows, in it.
      await db.undeleteCategory(done);
      await db.restoreMany(rows.map((r) => r.txnId));
      data = await db.loadLedger();
      expect(data.categories.map((c) => c.id), contains(dining));
      expect(
        data
            .registerFor(checking)
            .posted
            .where((r) => r.categoryId == dining)
            .map((r) => r.txnId),
        unorderedEquals(rows.map((r) => r.txnId)),
      );
      expect(
        data.summaryFor(checking).working,
        before.summaryFor(checking).working,
      );
    });

    test(
      'delete moves every row, deleted ones too; undo moves them back',
      () async {
        final dining = await categoryId('Dining out');
        final groceries = await categoryId('Groceries');
        final before = await db.loadLedger();
        final sakura = before
            .registerFor(checking)
            .posted
            .firstWhere((r) => r.payee == 'Sakura Coffee');
        await db.softDelete(sakura.txnId);
        final done = await db.deleteCategory(dining, into: groceries);
        expect(done.entryIds, isNotEmpty);
        await db.restore(sakura.txnId); // an old delete undone later
        var data = await db.loadLedger();
        expect(data.categories.map((c) => c.id), isNot(contains(dining)));
        expect(
          data
              .registerFor(checking)
              .posted
              .firstWhere((r) => r.txnId == sakura.txnId)
              .categoryLabel,
          'Groceries',
        );
        expect(
          data.summaryFor(checking).working,
          before.summaryFor(checking).working,
        );

        await db.undeleteCategory(done);
        data = await db.loadLedger();
        expect(
          data
              .registerFor(checking)
              .posted
              .firstWhere((r) => r.txnId == sakura.txnId)
              .categoryLabel,
          'Dining out',
        );
      },
    );

    test('a merge makes a split\'s two lines one; undo and redo', () async {
      final groceries = await categoryId('Groceries');
      final clothing = await categoryId('Clothing');
      final gifts = await categoryId('Gifts');
      final id = await db.postSplit(
        accountId: checking,
        date: today,
        today: today,
        payee: 'Receipt',
        splits: [
          (categoryId: groceries, amount: -9800000),
          (categoryId: clothing, amount: -3750000),
          (categoryId: gifts, amount: -1000000),
        ],
      );
      Future<Map<String, int>> lines() async => {
        for (final l
            in (await db.loadLedger())
                .registerFor(checking)
                .posted
                .singleWhere((r) => r.txnId == id)
                .splitLines)
          l.name: l.amount,
      };
      final working = (await db.loadLedger()).summaryFor(checking).working;
      var done = await db.deleteCategory(clothing, into: groceries);
      // One Groceries line, the amounts added: not Groceries twice.
      expect(await lines(), {'Groceries': -13550000, 'Gifts': -1000000});
      expect((await db.loadLedger()).summaryFor(checking).working, working);
      await db.undeleteCategory(done);
      expect(await lines(), {
        'Groceries': -9800000,
        'Clothing': -3750000,
        'Gifts': -1000000,
      });
      // Redo is the merge again.
      done = await db.deleteCategory(clothing, into: groceries);
      expect(await lines(), {'Groceries': -13550000, 'Gifts': -1000000});
      await db.undeleteCategory(done);

      // A return of what was bought on the same receipt: merged, the two
      // cancel out, and the receipt is the line left.
      final back = await db.postSplit(
        accountId: checking,
        date: today,
        today: today,
        payee: 'Swap',
        splits: [
          (categoryId: groceries, amount: -500000),
          (categoryId: clothing, amount: 500000),
          (categoryId: gifts, amount: -100000),
        ],
      );
      done = await db.deleteCategory(clothing, into: groceries);
      var swap = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == back);
      expect(swap.kind, RowKind.simple);
      expect(swap.categoryLabel, 'Gifts');
      await db.undeleteCategory(done);
      swap = (await db.loadLedger())
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == back);
      expect(
        {for (final l in swap.splitLines) l.name: l.amount},
        {'Groceries': -500000, 'Clothing': 500000, 'Gifts': -100000},
      );
      final unbalanced = await db
          .customSelect(
            'SELECT transaction_id, SUM(amount_minor) s FROM entries '
            'GROUP BY transaction_id HAVING s != 0',
          )
          .get();
      expect(unbalanced, isEmpty);
    });

    test('an even exchange on one receipt is a split of 0', () async {
      final groceries = await categoryId('Groceries');
      final clothing = await categoryId('Clothing');
      final working = (await db.loadLedger()).summaryFor(checking).working;
      // A ₮37,500 shirt returned, ₮37,500 of groceries taken.
      final id = await db.postSplit(
        accountId: checking,
        date: today,
        today: today,
        payee: 'Nomin',
        splits: [
          (categoryId: groceries, amount: -3750000),
          (categoryId: clothing, amount: 3750000),
        ],
      );
      final data = await db.loadLedger();
      final row = data
          .registerFor(checking)
          .posted
          .singleWhere((r) => r.txnId == id);
      expect(row.kind, RowKind.split);
      expect(row.amount, 0);
      expect(
        {for (final l in row.splitLines) l.name: l.amount},
        {'Groceries': -3750000, 'Clothing': 3750000},
      );
      expect(data.summaryFor(checking).working, working);
    });

    test('without a target, only an empty category can go', () async {
      final dining = await categoryId('Dining out');
      await expectLater(
        db.deleteCategory(dining),
        throwsA(isA<LockedException>()),
      );
      final tuition = await categoryId('Tuition');
      await db.deleteCategory(tuition);
      expect(
        (await db.loadLedger()).categories.map((c) => c.name),
        isNot(contains('Tuition')),
      );
    });

    test(
      'archived categories leave the menus, their rows keep the name',
      () async {
        final dining = await categoryId('Dining out');
        await db.setArchived(dining, true);
        final data = await db.loadLedger();
        expect(data.categories.map((c) => c.id), isNot(contains(dining)));
        expect(data.archivedCategories.single.id, dining);
        expect(
          data
              .registerFor(checking)
              .posted
              .firstWhere((r) => r.payee == 'Sakura Coffee')
              .categoryLabel,
          'Dining out',
        );
      },
    );
  });

  group('pay', () {
    test('money that came in is made a pay\'s paycheck: Income, counted for '
        'that pay, its payday no longer expected; undo, redo; and by a payee '
        'rule on import', () async {
      await db.savePaySchedule(
        accountId: checking,
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        name: 'Loveland Solutions',
        today: today,
      );
      final pay = (await db.loadLedger()).paySchedules.single;
      final waiting = await db.createCategory('Not categorized');
      // It arrived a day early, and came in through the bank's file.
      final id = await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 15),
        today: today,
        payee: 'LOVESOL PAY 0915',
        counterAccountId: waiting,
        amount: 205000000,
      );
      Future<List<DateTime>> coming() async => [
        for (final r in (await db.loadLedger()).registerFor(checking).scheduled)
          if (r.payScheduleId == pay.id) r.date,
      ];
      Future<RegisterRow> row() async => (await db.loadLedger())
          .registerFor(checking)
          .posted
          .firstWhere((r) => r.txnId == id);
      expect(await coming(), [DateTime(2026, 9, 25)]);

      final taken = await db.takeAsPay(
        transactionId: id,
        accountId: checking,
        scheduleId: pay.id,
        today: today,
      );
      expect((await row()).categoryLabel, 'Income');
      expect((await row()).payScheduleId, pay.id);
      // 09.25 has come; the next is 10.23 (10.25 is a Sunday).
      expect(await coming(), [DateTime(2026, 10, 23)]);

      await db.undoTakeAsPay(taken);
      expect((await row()).categoryLabel, 'Not categorized');
      expect((await row()).payScheduleId, isNull);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await db.redoTakeAsPay(taken);
      expect((await row()).payScheduleId, pay.id);
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await db.undoTakeAsPay(taken);

      // Filed elsewhere, it lets the pay go; 09.25 is ahead, so it's back.
      final again = await db.takeAsPay(
        transactionId: id,
        accountId: checking,
        scheduleId: pay.id,
        today: today,
      );
      final left = await db.leavePay(
        transactionId: id,
        accountId: checking,
        scheduleId: pay.id,
        today: today,
      );
      expect((await row()).payScheduleId, isNull);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await db.undoLeavePay(left);
      expect((await row()).payScheduleId, pay.id);
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await db.redoLeavePay(left);
      expect((await row()).payScheduleId, isNull);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await db.undoLeavePay(left);

      // Once 09.25 has gone by, it stays gone: only the row lets go.
      final later = await db.leavePay(
        transactionId: id,
        accountId: checking,
        scheduleId: pay.id,
        today: DateTime(2026, 10, 1),
      );
      expect((await row()).payScheduleId, isNull);
      expect(later.removed, isEmpty);
      expect(later.created, isEmpty);
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await db.undoLeavePay(later);
      await db.undoTakeAsPay(again);

      // "Always file LoveSol under Income · Loveland Solutions": the next
      // file's paycheck is the pay's without being asked.
      await db.softDelete(id);
      await db.addPayeeRule(
        name: 'LoveSol',
        anywhere: false,
        categoryId: pay.categoryId,
        payId: pay.id,
        accountIds: {checking},
      );
      final rows = [
        ImportRow(
          sourceRow: 1,
          date: DateTime(2026, 9, 14),
          amount: 206000000,
          payee: 'LoveSol pay 0914',
        ),
        ImportRow(
          sourceRow: 2,
          date: DateTime(2026, 9, 14),
          amount: -4000,
          payee: 'LoveSol canteen',
        ),
      ];
      final record = await db.applyImport(
        accountId: checking,
        plan: (await db.planImport(
          checking,
          rows,
          importKeys(checking, rows),
        )).rows,
        uncategorizedNames: ['Not categorized'],
        today: today,
      );
      expect(record.paid, hasLength(1)); // money out is never a paycheck
      expect(await coming(), [DateTime(2026, 10, 23)]);
      await db.undoImport(record);
      expect(await coming(), [DateTime(2026, 9, 25)]);
      await db.redoImport(record, checking);
      expect(await coming(), [DateTime(2026, 10, 23)]);
    });

    test('a schedule keeps its next payday scheduled; undo and redo', () async {
      final change = await db.savePaySchedule(
        accountId: checking,
        amount: 210000000,
        varies: true,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      expect(change.created, hasLength(1));
      var data = await db.loadLedger();
      final next = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == change.created.single);
      expect(next.date, DateTime(2026, 9, 25));
      expect(next.estimate, 210000000);
      expect(next.isIncome, isTrue);
      // Nothing more while one is waiting.
      expect(await db.ensurePaydays(today), isEmpty);

      // Confirmed (for less): the one after comes from the plan.
      await db.editTransaction(
        transactionId: next.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 25),
        today: DateTime(2026, 9, 25),
        amount: 200000000,
        confirm: true,
      );
      final after = await db.ensurePaydays(DateTime(2026, 9, 25));
      data = await db.loadLedger();
      final following = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == after.single);
      expect(following.date, DateTime(2026, 10, 23)); // 10.25 is a Sunday
      expect(following.amount, 210000000);

      await db.undoPayChange(change);
      data = await db.loadLedger();
      expect(data.paySchedules, isEmpty);
      await db.redoPayChange(change);
      expect((await db.loadLedger()).paySchedules, hasLength(1));
    });

    test('an advance, then the rest: each payday at its own amount', () async {
      final change = await db.savePaySchedule(
        accountId: checking,
        amount: 160000000,
        amount2: 50000000,
        rule: PayRule.twiceMonthly,
        day1: 25,
        day2: 10,
        today: DateTime(2026, 9, 1),
      );
      var data = await db.loadLedger();
      final advance = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == change.created.single);
      expect(advance.date, DateTime(2026, 9, 10));
      expect(advance.amount, 50000000);
      await db.editTransaction(
        transactionId: advance.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 10),
        today: DateTime(2026, 9, 10),
        amount: 50000000,
        confirm: true,
      );
      final rest = await db.ensurePaydays(DateTime(2026, 9, 10));
      data = await db.loadLedger();
      final row = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == rest.single);
      expect(row.date, DateTime(2026, 9, 25));
      expect(row.amount, 160000000);
      // Confirmed a week late, on the 18th: still the advance, so the rest
      // on the 25th stays the next payday.
      await db.editTransaction(
        transactionId: row.txnId,
        accountId: checking,
        date: DateTime(2026, 9, 25),
        today: DateTime(2026, 9, 25),
        amount: 160000000,
        confirm: true,
      );
      final october = await db.ensurePaydays(DateTime(2026, 9, 25));
      data = await db.loadLedger();
      final oct = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == october.single);
      await db.editTransaction(
        transactionId: oct.txnId,
        accountId: checking,
        date: DateTime(2026, 10, 18),
        today: DateTime(2026, 10, 18),
        amount: 50000000,
        confirm: true,
      );
      final late = await db.ensurePaydays(DateTime(2026, 10, 18));
      data = await db.loadLedger();
      final after = data
          .registerFor(checking)
          .scheduled
          .firstWhere((r) => r.txnId == late.single);
      expect(after.date, DateTime(2026, 10, 23)); // 10.25 is a Sunday
      expect(after.amount, 160000000);
      // The same amount twice isn't split, and monthly never is.
      final same = await db.savePaySchedule(
        id: change.after.id,
        accountId: checking,
        amount: 100000000,
        amount2: 100000000,
        rule: PayRule.twiceMonthly,
        today: DateTime(2026, 9, 10),
      );
      expect(same.after.amount2Minor, isNull);
      final monthly = await db.savePaySchedule(
        id: change.after.id,
        accountId: checking,
        amount: 100000000,
        amount2: 50000000,
        rule: PayRule.monthly,
        today: DateTime(2026, 9, 10),
      );
      expect(monthly.after.amount2Minor, isNull);
    });

    Future<PayChange> monthly({bool period = false, int? id}) =>
        db.savePaySchedule(
          id: id,
          accountId: checking,
          amount: 210000000,
          rule: PayRule.monthly,
          day1: 25,
          today: today,
          definesPeriod: period,
        );

    test(
      'Income is the app\'s own: one of it, and it can\'t be deleted',
      () async {
        final income = await db.incomeCategory();
        expect(await db.incomeCategory(), income);
        final data = await db.loadLedger();
        expect(data.accounts.values.where((a) => a.isIncome), hasLength(1));
        expect(data.income!.name, incomeAccountName);
        final other = await db.createCategory('Side jobs');
        expect(
          (await db.loadLedger()).accounts[other]!.type,
          AccountType.expense,
        );
        await expectLater(
          db.deleteCategory(income, into: other),
          throwsA(isA<NotFoundException>()),
        );
        // A category made for income by mistake merges into it.
        await db.deleteCategory(other, into: income);
        expect((await db.loadLedger()).accounts[other]!.deleted, isTrue);
      },
    );

    test('income typed by hand before a set-up payday is money in, not the '
        'payday', () async {
      final income = await db.incomeCategory();
      final pay = await monthly();
      await db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, 18),
        today: today,
        payee: 'Хүүхдийн мөнгө',
        counterAccountId: income,
        amount: 10000000,
      );
      final data = await db.loadLedger();
      final scheduled = data.registerFor(checking).scheduled;
      final allowance = scheduled.firstWhere(
        (r) => r.payee == 'Хүүхдийн мөнгө',
      );
      expect(allowance.isIncome, isTrue);
      final f = buildForecast(
        working: data.summaryFor(checking).working,
        today: today,
        scheduled: scheduled,
      );
      expect(f.payday!.payScheduleId, pay.after.id);

      // With no pay set up anywhere, the income typed by hand ends it.
      final byHand = [
        for (final r in scheduled)
          if (r.payScheduleId == null) r,
      ];
      final alone = buildForecast(
        working: data.summaryFor(checking).working,
        today: today,
        scheduled: byHand,
      );
      expect(alone.payday!.isIncome, isTrue);
      expect(alone.payday!.payScheduleId, isNull);

      // With pay set up but none of it ahead here (payday morning, or
      // another account's pay), it's money in and the forecast runs on
      // past it, bills and all.
      final late = buildForecast(
        working: data.summaryFor(checking).working,
        today: today,
        scheduled: byHand,
        payIsSetUp: true,
      );
      expect(late.payday, isNull);
    });

    test('saving pay takes over the same pay scheduled by hand, and leaves '
        'other income', () async {
      final income = await db.incomeCategory();
      Future<int> byHand(String payee, int day, int amount) => db.postSimple(
        accountId: checking,
        date: DateTime(2026, 9, day),
        today: today,
        payee: payee,
        counterAccountId: income,
        amount: amount,
      );
      final allowance = await byHand('Хүүхдийн мөнгө', 22, 10000000);
      final samePayer = await byHand('Altan Gadas LLC', 24, 200000000);
      final change = await db.savePaySchedule(
        accountId: checking,
        payee: 'Altan Gadas LLC',
        amount: 210000000,
        rule: PayRule.monthly,
        day1: 25,
        today: today,
      );
      expect(change.replaced, contains(samePayer));
      expect(change.replaced, isNot(contains(allowance)));
      await db.undoPayChange(change);
      final ids = (await db.loadLedger()).txns.map((t) => t.id);
      expect(ids, containsAll([allowance, samePayer]));
    });

    group('pay scheduled by hand further out than the first payday (#854)', () {
      late int income;
      Future<List<(DateTime, int)>> expected() async {
        final data = await db.loadLedger();
        final scheduled = data.registerFor(checking).scheduled;
        return [
          for (final r in [
            ...scheduled,
            ...projectScheduled(
              scheduled,
              until: DateTime(2026, 10, 31),
              payById: data.payScheduleById,
              planOf: (id) => data.plans[id],
            ),
          ])
            if (r.amount > 0) (r.date, r.amount),
        ]..sort((a, b) => a.$1.compareTo(b.$1));
      }

      setUp(() async {
        income = await db.incomeCategory();
        // The demo has a pay typed for 10.10 already; these type their own.
        await db.softDeleteMany([
          for (final r
              in (await db.loadLedger()).registerFor(checking).scheduled)
            if (r.amount > 0) r.txnId,
        ]);
        expect(await expected(), isEmpty);
      });
      Future<int> byHand(DateTime date, int amount, {String payee = ''}) =>
          db.postSimple(
            accountId: checking,
            date: date,
            today: today,
            payee: payee,
            counterAccountId: income,
            amount: amount,
          );
      Future<PayChange> twice({int? id, String? payee, String? name}) =>
          db.savePaySchedule(
            id: id,
            accountId: checking,
            payee: payee,
            name: name,
            amount: 250000000,
            rule: PayRule.twiceMonthly,
            day1: 25,
            day2: 10,
            today: today,
          );
      test('is expected once, and undo and redo follow', () async {
        final typed = await byHand(DateTime(2026, 10, 10), 250000000);
        final change = await twice();
        expect(change.replaced, [typed]);
        final once = [
          (DateTime(2026, 9, 25), 250000000),
          (DateTime(2026, 10, 9), 250000000),
          (DateTime(2026, 10, 23), 250000000),
        ];
        expect(await expected(), once);
        await db.undoPayChange(change);
        expect(await expected(), [(DateTime(2026, 10, 10), 250000000)]);
        await db.redoPayChange(change);
        expect(await expected(), once);
      });

      test('every one of them goes, with the payer named on neither, one or '
          'both', () async {
        final a = await byHand(DateTime(2026, 10, 10), 250000000);
        final b = await byHand(
          DateTime(2026, 10, 25),
          240000000,
          payee: 'Altan Gadas LLC',
        );
        final c = await byHand(DateTime(2027, 1, 25), 250000000);
        final change = await twice(payee: 'Altan Gadas LLC');
        expect(change.replaced, unorderedEquals([a, b, c]));
      });

      test('other income stays: another payer, another amount, a bonus '
          'beside the pay, a day no payday is near', () async {
        await byHand(DateTime(2026, 10, 10), 10000000);
        await byHand(
          DateTime(2026, 10, 10),
          250000000,
          payee: 'Хүүхдийн мөнгө',
        );
        await byHand(DateTime(2026, 10, 9), 90000000, payee: 'Altan Gadas LLC');
        final pay = await byHand(
          DateTime(2026, 10, 10),
          250000000,
          payee: 'Altan Gadas LLC',
        );
        expect((await twice(payee: 'Altan Gadas LLC')).replaced, [pay]);

        await byHand(DateTime(2026, 11, 8), 70000000);
        final monthly = await db.savePaySchedule(
          accountId: checking,
          amount: 70000000,
          rule: PayRule.monthly,
          day1: 25,
          today: today,
        );
        expect(monthly.replaced, isEmpty);
      });

      test('changing a pay leaves a bonus typed since, and takes the pay '
          'itself', () async {
        final first = await twice(payee: 'Altan Gadas LLC');
        await byHand(
          DateTime(2026, 12, 24),
          90000000,
          payee: 'Altan Gadas LLC',
        );
        final same = await byHand(
          DateTime(2026, 11, 10),
          250000000,
          payee: 'Altan Gadas LLC',
        );
        final change = await twice(
          id: first.after.id,
          payee: 'Altan Gadas LLC',
          name: 'Jenny',
        );
        expect(change.replaced, [same]);
      });

      test('a raise takes the pay typed at the old amount, and a new name '
          'leaves a bonus near the next payday', () async {
        const payer = 'Altan Gadas LLC';
        final first = await twice(payee: payer);
        await byHand(DateTime(2026, 9, 24), 90000000, payee: payer);
        final old = await byHand(
          DateTime(2026, 10, 10),
          250000000,
          payee: payer,
        );
        final raise = await db.savePaySchedule(
          id: first.after.id,
          accountId: checking,
          payee: payer,
          name: 'Jenny',
          amount: 280000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: today,
        );
        expect(raise.replaced, [old]);
      });

      test('of two near one payday, the payer’s own row goes, and for a pay '
          'that varies the one that is not less than it', () async {
        const payer = 'Altan Gadas LLC';
        await byHand(DateTime(2026, 10, 7), 250000000);
        final pay = await byHand(
          DateTime(2026, 10, 9),
          240000000,
          payee: payer,
        );
        final change = await twice(payee: payer);
        expect(change.replaced, [pay]);
        await db.undoPayChange(change);
        await byHand(DateTime(2026, 10, 9), 190000000, payee: payer);
        final varies = await db.savePaySchedule(
          accountId: checking,
          payee: payer,
          amount: 200000000,
          varies: true,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: today,
        );
        expect(varies.replaced, [pay]);
      });

      test('an advance and the rest are each taken, and nothing after the '
          'pay has ended', () async {
        final rest = await byHand(DateTime(2026, 10, 25), 160000000);
        final advance = await byHand(DateTime(2026, 11, 10), 50000000);
        final split = await db.savePaySchedule(
          accountId: checking,
          amount: 160000000,
          amount2: 50000000,
          rule: PayRule.twiceMonthly,
          day1: 25,
          day2: 10,
          today: today,
        );
        expect(split.replaced, unorderedEquals([rest, advance]));
        await db.undoPayChange(split);
        final ends = await db.savePaySchedule(
          accountId: checking,
          amount: 50000000,
          rule: PayRule.custom,
          anchor: DateTime(2026, 9, 25),
          repeat: PayRepeat(everyMonths: 1, endDate: DateTime(2026, 10, 31)),
          today: today,
        );
        expect(ends.replaced, isEmpty);
      });
    });

    // Code review, #497: an exchange spent from the merged category is
    // spent from the one it merged into, not counted as Exchanged again.
    test(
      'a merge carries an exchange picked under it; undo puts it back',
      () async {
        final trip = await db.createCategory('Trip');
        final holiday = await db.createCategory('Holiday');
        final usd = await db.createAccount(
          name: 'Dollar account',
          type: AccountType.asset,
          currency: Currency.usd,
        );
        final txn = await db.postExchange(
          fromAccountId: checking,
          toAccountId: usd,
          date: today,
          today: today,
          sent: 35000000,
          received: 100000,
        );
        await db.setPreference(spentAsKey(txn), '$trip');
        final d = await db.deleteCategory(trip, into: holiday);
        expect(await db.preference(spentAsKey(txn)), '$holiday');
        final data = await db.loadLedger();
        expect(
          data.exchangeSpends(data.txns.firstWhere((t) => t.id == txn)),
          isTrue,
        );
        expect(data.categoryTotals(holiday)[Currency.mnt], 35000000);
        await db.undeleteCategory(d);
        expect(await db.preference(spentAsKey(txn)), '$trip');
      },
    );

    test('merging a category into Income sends its money back', () async {
      final income = await db.incomeCategory();
      final food = await categoryId('Groceries');
      final sep = (DateTime(2026, 9, 1), DateTime(2026, 9, 30));
      await db.setBudgetAmount(food, sep.$1, sep.$2, 5000000);
      await db.deleteCategory(food, into: income);
      final data = await db.loadLedger();
      expect(data.budgetAmounts.where((b) => b.categoryId == income), isEmpty);
      // Income takes no budget of its own, and isn't renamed or archived.
      await expectLater(
        db.setBudgetAmount(income, sep.$1, sep.$2, 100),
        throwsA(isA<NotFoundException>()),
      );
      await expectLater(
        db.renameAccount(income, 'Wages'),
        throwsA(isA<NotFoundException>()),
      );
      await expectLater(
        db.setArchived(income, true),
        throwsA(isA<NotFoundException>()),
      );
    });

    Future<List<RegisterRow>> paydaysOf(int scheduleId) async =>
        (await db.loadLedger())
            .registerFor(checking)
            .scheduled
            .where((r) => r.payScheduleId == scheduleId)
            .toList();

    test(
      'paid early, the next payday is the one after, not the same one',
      () async {
        final change = await monthly();
        final row = (await paydaysOf(change.after.id)).single;
        await db.editTransaction(
          transactionId: row.txnId,
          accountId: checking,
          date: DateTime(2026, 9, 23),
          today: DateTime(2026, 9, 23),
          confirm: true,
        );
        await db.ensurePaydays(DateTime(2026, 9, 23));
        final next = await paydaysOf(change.after.id);
        expect(next.map((r) => r.date), [DateTime(2026, 10, 23)]);
      },
    );

    test('a payday deleted by the user stays skipped', () async {
      final change = await monthly();
      final row = (await paydaysOf(change.after.id)).single;
      await db.softDelete(row.txnId); // unpaid leave
      await db.ensurePaydays(today);
      final next = await paydaysOf(change.after.id);
      expect(next.map((r) => r.date), [DateTime(2026, 10, 23)]);
    });

    test('an overdue payday gets the next one scheduled behind it', () async {
      final change = await monthly();
      await db.ensurePaydays(DateTime(2026, 9, 28)); // the 25th didn't come
      final rows = await paydaysOf(change.after.id);
      expect(rows.map((r) => r.date), [
        DateTime(2026, 9, 25),
        DateTime(2026, 10, 23),
      ]);
    });

    test(
      'a salary scheduled by hand is taken over, and undo brings it back',
      () async {
        final salary = await db.incomeCategory();
        final manual = await db.postSimple(
          accountId: checking,
          date: DateTime(2026, 9, 25),
          today: today,
          payee: 'Altan Gadas LLC',
          counterAccountId: salary,
          amount: 210000000,
        );
        final change = await monthly();
        expect(change.replaced, [manual]);
        var income = (await db.loadLedger())
            .registerFor(checking)
            .scheduled
            .where((r) => r.date == DateTime(2026, 9, 25) && r.amount > 0);
        expect(income, hasLength(1));
        await db.undoPayChange(change);
        income = (await db.loadLedger())
            .registerFor(checking)
            .scheduled
            .where((r) => r.date == DateTime(2026, 9, 25) && r.amount > 0);
        expect(income.single.txnId, manual);
      },
    );

    test('keep the day: saved, then undone and redone exactly', () async {
      final first = await db.savePaySchedule(
        accountId: checking,
        amount: 100000,
        rule: PayRule.monthly,
        weekend: PayWeekend.after,
        today: today,
      );
      final keep = await db.savePaySchedule(
        id: first.after.id,
        accountId: checking,
        amount: 100000,
        rule: PayRule.monthly,
        weekend: PayWeekend.keep,
        today: today,
      );
      Future<PayWeekend> weekend() async =>
          (await db.loadLedger()).paySchedules.single.weekend;
      expect(await weekend(), PayWeekend.keep);
      await db.undoPayChange(keep);
      expect(await weekend(), PayWeekend.after);
      await db.redoPayChange(keep);
      expect(await weekend(), PayWeekend.keep);
    });

    test('a start date later than today is the first payday', () async {
      final change = await db.savePaySchedule(
        accountId: checking,
        amount: 100000,
        rule: PayRule.everyWeeks,
        anchor: DateTime(2026, 10, 9),
        today: today,
      );
      expect(
        (await paydaysOf(change.after.id)).single.date,
        DateTime(2026, 10, 9),
      );
    });

    test(
      'undo puts the pay period back exactly, after an edit or a stop',
      () async {
        final s1 = await monthly();
        final s2 = await monthly(period: true);
        // Edit S1 to take the period, then undo: S2 has it again, alone.
        final edit = await monthly(id: s1.after.id, period: true);
        expect((await db.loadLedger()).periodSchedule!.id, s1.after.id);
        await db.undoPayChange(edit);
        var data = await db.loadLedger();
        expect(data.paySchedules.where((p) => p.definesPeriod), hasLength(1));
        expect(data.periodSchedule!.id, s2.after.id);

        // Stop S1, undo: nothing else moves.
        final stop = await db.stopPaySchedule(s1.after.id, today);
        await db.undoPayChange(stop);
        data = await db.loadLedger();
        expect(data.periodSchedule!.id, s2.after.id);
      },
    );

    test('a pay keeps the name it was given, trimmed; empty is none', () async {
      final made = await db.savePaySchedule(
        accountId: checking,
        amount: 100000,
        rule: PayRule.monthly,
        name: ' Jenny ',
        today: today,
      );
      expect((await db.loadLedger()).paySchedules.single.name, 'Jenny');
      await db.savePaySchedule(
        id: made.after.id,
        accountId: checking,
        amount: 100000,
        rule: PayRule.monthly,
        name: '',
        today: today,
      );
      expect((await db.loadLedger()).paySchedules.single.name, isNull);
    });

    test('one schedule defines the pay period at a time', () async {
      final a = await db.savePaySchedule(
        accountId: checking,
        amount: 100000,
        rule: PayRule.monthly,
        today: today,
        definesPeriod: true,
      );
      await db.savePaySchedule(
        accountId: checking,
        amount: 100000,
        rule: PayRule.twiceMonthly,
        today: today,
        definesPeriod: true,
      );
      final data = await db.loadLedger();
      expect(data.paySchedules.where((p) => p.definesPeriod), hasLength(1));
      expect(data.periodSchedule!.id, isNot(a.after.id));
    });
  });
}

class _Rollback implements Exception {
  const _Rollback();
}
