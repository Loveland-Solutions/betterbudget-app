import 'dart:io';

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/phone.dart' show phoneNamePrefix;
import 'package:betterbudget/domain/since_backup.dart';
import 'package:betterbudget/domain/sync.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The copies are opened as second databases to read them back.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final today = DateTime(2026, 9, 16, 9, 30);
  late Directory dir;
  late AppDatabase db;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bb-backup');
    db = AppDatabase(NativeDatabase(File('${dir.path}/betterbudget.sqlite')));
    await seedDemoIfEmpty(db, today);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<int> transactionsIn(File file) async {
    final copy = AppDatabase(NativeDatabase(file));
    try {
      return (await copy.loadLedger()).txns.length;
    } finally {
      await copy.close();
    }
  }

  // What an older version left (#933): a second budget, the one open, with
  // settings of its own. The file's form is the same, so nothing upgrades it.
  test('a ledger file with a second budget opens as it was; the copy made '
      'before the answer has both, and moving it keeps every row', () async {
    final path = '${dir.path}/betterbudget.sqlite';
    final business = await db.createBudget('Business');
    final bank = await db.createAccount(
      name: 'Business bank',
      type: AccountType.asset,
      budget: business,
    );
    final fuel = await db.createCategory('Fuel', budget: business);
    await db.postTransaction(
      date: DateTime(2026, 9, 10),
      payee: 'Petrovis',
      lines: [
        (accountId: bank, amount: -4000000, cleared: Cleared.cleared),
        (accountId: fuel, amount: 4000000, cleared: Cleared.uncleared),
      ],
    );
    await db.setPreference(SyncKeys.openBudget, '$business');
    List<String> rows(LedgerData d) => [
      for (final t in d.txns)
        '${t.id} ${t.date} ${t.payee} '
            '${[for (final e in t.entries) '${e.accountId}:${e.amount}:${e.cleared}']}',
    ]..sort();
    final was = await db.loadLedger();
    await db.close();

    db = AppDatabase(NativeDatabase(File(path)));
    final opened = await db.loadLedger();
    expect(opened.budgets.map((b) => b.id), [null, business]);
    expect(opened.accounts[bank]!.budgetId, business);
    expect(rows(opened), rows(was));

    final backups = Backups(db);
    final copy = await backups.keepBeforeOneBudget(today);
    await db.deleteBudget(business, keep: true);
    final one = await db.loadLedger();
    expect(one.budgets, hasLength(1));
    expect(rows(one), rows(was));
    for (final a in was.accounts.values) {
      expect(one.accounts[a.id]!.deleted, a.deleted, reason: a.name);
      expect(one.balanceOf(a.id), was.balanceOf(a.id), reason: a.name);
    }

    // By name: Windows writes the same path with either slash.
    String name(File f) => f.path.split(RegExp(r'[/\\]')).last;
    expect((await backups.beforeOneBudget()).map(name), [name(copy)]);
    final before = AppDatabase(NativeDatabase(copy));
    addTearDown(before.close);
    final kept = await before.loadLedger();
    expect(kept.budgets, hasLength(2));
    expect(rows(kept), rows(was));
    // The daily clearing leaves it.
    for (var i = 1; i <= 40; i++) {
      await backups.runDaily(today.add(Duration(days: i)));
    }
    expect(copy.existsSync(), isTrue);
  });

  test('the last copy elsewhere is remembered on this computer', () async {
    final backups = Backups(db);
    final record = File('${dir.path}/copied-elsewhere');
    // First seen today: nothing to remind of for a month.
    await backups.loadElsewhere(today);
    expect(backups.elsewhere.value!.since, today);
    expect(backups.elsewhere.value!.copied, isNull);
    expect(record.existsSync(), isTrue);
    DateTime later(int days) => today.add(Duration(days: days));
    expect(backups.elsewhere.value!.dueAt(later(30)), isFalse);
    expect(backups.elsewhere.value!.dueAt(later(31)), isTrue);

    // Back up to… on day 40 starts the count again, and a new launch reads it.
    await backups.copiedElsewhere(later(40));
    final again = Backups(db);
    await again.loadElsewhere(later(41));
    expect(again.elsewhere.value!.since, today);
    expect(again.elsewhere.value!.copied, later(40));
    expect(again.elsewhere.value!.dueAt(later(70)), isFalse);
    expect(again.elsewhere.value!.daysAt(later(81)), 41);
    expect(again.elsewhere.value!.dueAt(later(81)), isTrue);

    // A record that can't be read, or dated ahead of today (a clock that
    // was wrong), starts again from today instead of staying silent.
    await record.writeAsString('not json');
    final broken = Backups(db);
    await broken.loadElsewhere(later(90));
    expect(broken.elsewhere.value!.since, later(90));
    expect(broken.elsewhere.value!.copied, isNull);
    await Backups(db).copiedElsewhere(later(400));
    final ahead = Backups(db);
    await ahead.loadElsewhere(later(100));
    expect(ahead.elsewhere.value!.since, later(100));
    expect(ahead.elsewhere.value!.copied, isNull);
    expect(File('${record.path}.tmp').existsSync(), isFalse);

    // The daily run reads it at launch.
    final launched = Backups(db);
    await launched.runDaily(later(101));
    expect(launched.elsewhere.value!.since, later(100));
  });

  test('a daily copy from before the new name still counts', () async {
    // Made by a build that named them .sqlite: today's is not made twice,
    // and old ones are cleared away with the rest.
    final backups = Backups(db, keep: 2);
    final folder = (await backups.folder())!;
    await folder.create(recursive: true);
    final old = File('${folder.path}/betterbudget-20260916-070000.sqlite');
    await db.copyTo(old.path);
    expect(await backups.automaticIfDue(today), isNull);
    expect((await backups.automatic()).single.uri, old.uri);

    for (var d = 1; d <= 2; d++) {
      final made = await backups.automaticIfDue(today.add(Duration(days: d)));
      expect(made!.path, endsWith('.betterbudget'));
    }
    // The newest two, and the first of the month, which is the old one.
    expect(
      (await backups.automatic()).map(
        (f) => f.path.split(RegExp(r'[/\\]')).last,
      ),
      [
        'betterbudget-20260918-093000.betterbudget',
        'betterbudget-20260917-093000.betterbudget',
        'betterbudget-20260916-070000.sqlite',
      ],
    );
  });

  test('one automatic copy a day, the newest kept', () async {
    final backups = Backups(db, keep: 3);
    final first = await backups.automaticIfDue(today);
    expect(first, isNotNull);
    expect(
      first!.path,
      endsWith('Backups/betterbudget-20260916-093000.betterbudget'),
    );
    expect(await transactionsIn(first), (await db.loadLedger()).txns.length);

    // Opened again the same day: nothing new.
    expect(
      await backups.automaticIfDue(today.add(const Duration(hours: 5))),
      isNull,
    );

    for (var d = 1; d <= 4; d++) {
      expect(
        await backups.automaticIfDue(today.add(Duration(days: d))),
        isNotNull,
      );
    }
    final kept = await backups.automatic();
    // The newest 3, and the first of the month.
    expect(kept.map((f) => f.path.split(RegExp(r'[/\\]')).last), [
      'betterbudget-20260920-093000.betterbudget',
      'betterbudget-20260919-093000.betterbudget',
      'betterbudget-20260918-093000.betterbudget',
      'betterbudget-20260916-093000.betterbudget',
    ]);
  });

  test('back up to a chosen file, replacing one already there', () async {
    final target = File('${dir.path}/elsewhere/BetterBudget 2026.09.16.sqlite');
    await target.parent.create();
    await target.writeAsString('an older file');
    await Backups(db).saveTo(target.path, today);
    expect(await transactionsIn(target), (await db.loadLedger()).txns.length);
    // Nothing left behind in the app's folder but the (empty) Backups folder.
    expect(Directory('${dir.path}/Backups').listSync(), isEmpty);
  });

  test('a copy cut short is cleaned up and does not count', () async {
    final backups = Backups(db, keep: 3);
    final folder = (await backups.folder())!..createSync();
    File('${folder.path}/betterbudget-20260916-080000.sqlite.tmp')
        .writeAsStringSync('half a copy');
    expect(await backups.automaticIfDue(today), isNotNull);
    expect(folder.listSync().map((f) => f.path.split(RegExp(r'[/\\]')).last), [
      'betterbudget-20260916-093000.betterbudget',
    ]);
  });

  test('keeps 14 daily copies and the first of each of 12 months', () {
    // A copy every day for 400 days, newest first.
    final start = DateTime(2025, 8, 1, 9);
    final names = [
      for (var d = 399; d >= 0; d--)
        'betterbudget-${fileStamp(start.add(Duration(days: d)))}.sqlite',
    ];
    final gone = Backups.expired(names, keep: 14, months: 12).toSet();
    final kept = names.where((n) => !gone.contains(n)).toList();
    // The newest 14 days: 2026-08-22 … 2026-09-04.
    expect(kept.take(14), names.take(14));
    expect(kept.skip(14), [
      for (final m in [
        '20260801', '20260701', '20260601', '20260501', '20260401', //
        '20260301', '20260201', '20260101', '20251201', '20251101',
        '20251001',
      ])
        'betterbudget-$m-090000.sqlite',
    ]);
    // September's first copy is already among the newest 14.
    expect(kept, hasLength(25));
  });

  test(
    'a failing daily copy says so once the newest is two days old',
    () async {
      final backups = Backups(db);
      await backups.runDaily(today);
      expect(backups.health.value.failed, isFalse);
      expect(backups.health.value.newest, DateTime(2026, 9, 16, 9, 30));

      // Something where the folder should be: every copy now fails.
      final folder = (await backups.folder())!;
      await folder.delete(recursive: true);
      await File(folder.path).writeAsString('in the way');
      await backups.runDaily(today.add(const Duration(days: 1)));
      final health = backups.health.value;
      expect(health.failed, isTrue);
      expect(health.newest, isNull);
      expect(health.alarmingAt(today.add(const Duration(days: 1))), isTrue);
      // A failure with a recent copy isn't worth a warning yet.
      expect(
        BackupHealth(
          newest: today,
          failed: true,
        ).alarmingAt(today.add(const Duration(days: 1))),
        isFalse,
      );
    },
  );

  group('restore', () {
    Future<int> count() async => (await db.loadLedger()).txns.length;

    test('puts a backup back, and the data from before can return', () async {
      final backups = Backups(db);
      final saved = File('${dir.path}/saved.sqlite');
      await backups.saveTo(saved.path, today);
      final inBackup = await count();

      final ledger = await db.loadLedger();
      final checking = ledger.balanceSheetAccounts.first.id;
      await db.postSimple(
        accountId: checking,
        date: today,
        today: today,
        payee: 'After the backup',
        counterAccountId: ledger.categories.first.id,
        amount: -500000,
      );
      expect(await count(), inBackup + 1);

      final candidate = await backups.inspect(
        saved.path,
        today.add(const Duration(minutes: 5)),
      );
      expect(candidate.transactions, inBackup);
      expect(candidate.accounts, 4);
      final done = await backups.restore(
        candidate,
        today.add(const Duration(minutes: 5)),
      );
      expect(await count(), inBackup);
      expect(
        (await db.loadLedger()).txns.where(
          (t) => t.payee == 'After the backup',
        ),
        isEmpty,
      );
      // The picked file is untouched and nothing is left half-done.
      expect(await transactionsIn(saved), inBackup);
      expect(
        (await backups.folder())!
            .listSync()
            .map((f) => f.path.split(RegExp(r'[/\\]')).last)
            .where((n) => n.startsWith('incoming-')),
        isEmpty,
      );

      await db.replaceAllFrom(done.before.path); // undo
      expect(await count(), inBackup + 1);
      await db.replaceAllFrom(done.restored.path); // redo
      expect(await count(), inBackup);
      // Every stored transaction still sums to zero.
      final unbalanced = await db
          .customSelect(
            'SELECT transaction_id FROM entries GROUP BY transaction_id '
            'HAVING SUM(amount_minor) != 0',
          )
          .get();
      expect(unbalanced, isEmpty);
    });

    test(
      'refuses a damaged backup, and a failed replace changes nothing',
      () async {
        final backups = Backups(db);
        Future<File> tampered(String name, String sql) async {
          final f = File('${dir.path}/$name.sqlite');
          await backups.saveTo(f.path, today);
          final other = AppDatabase(NativeDatabase(f));
          await other.customStatement('PRAGMA foreign_keys = OFF');
          await other.customStatement(sql);
          await other.close();
          return f;
        }

        final unbalanced = await tampered(
          'unbalanced',
          'UPDATE entries SET amount_minor = amount_minor + 777 '
              'WHERE id = (SELECT MIN(id) FROM entries)',
        );
        final orphan = await tampered(
          'orphan',
          'UPDATE entries SET account_id = 9999 '
              'WHERE id = (SELECT MIN(id) FROM entries)',
        );
        for (final f in [unbalanced, orphan]) {
          await expectLater(
            backups.inspect(f.path, today),
            throwsA(
              isA<RestoreException>().having(
                (e) => e.message,
                'message',
                'That backup is damaged',
              ),
            ),
          );
        }

        // Past the check (a file changed after it), the replace still refuses
        // and rolls back whole.
        final before = await count();
        await expectLater(
          db.replaceAllFrom(unbalanced.path),
          throwsA(isA<UnbalancedTransactionException>()),
        );
        await expectLater(db.replaceAllFrom(orphan.path), throwsA(anything));
        expect(await count(), before);
        expect(await db.customSelect(AppDatabase.unbalancedSql).get(), isEmpty);
        // Still writable, and detached.
        await db.customStatement('UPDATE accounts SET sort_order = sort_order');
      },
    );

    test('a backup of this ledger says what restoring it takes back', () async {
      // #451 part 3: the Restore dialog says it device by device.
      db.thisComputer = 'mac-here';
      final ledger = await db.loadLedger();
      final account = ledger.balanceSheetAccounts.first;
      final other = ledger.balanceSheetAccounts[1];
      final category = ledger.categories.first.id;
      final later = today.add(const Duration(days: 1));
      // Two rows the backup holds, one to change and one to delete.
      Future<int> before(String payee) => db.postSimple(
        accountId: other.id,
        date: today,
        today: today,
        payee: payee,
        counterAccountId: category,
        amount: -50000,
      );
      final changed = await before('To change');
      final gone = await before('To delete');
      // A bill the app scheduled, confirmed after the backup.
      final bill = await db.postTransaction(
        date: today,
        payee: 'Internet bill',
        scheduled: true,
        how: MadeHow.scheduled,
        lines: [
          (accountId: other.id, amount: -30000, cleared: Cleared.uncleared),
          (accountId: category, amount: 30000, cleared: Cleared.uncleared),
        ],
      );
      // An account deleted after the backup.
      final wallet = await db.addAccount(
        name: 'Old wallet',
        type: AccountType.asset,
      );
      final backups = Backups(db);
      final saved = File('${dir.path}/saved.sqlite');
      await backups.saveTo(saved.path, today);
      Future<int> post(
        String payee, {
        String how = MadeHow.typed,
        String? on,
      }) => db.postSimple(
        accountId: account.id,
        date: today,
        today: later,
        payee: payee,
        counterAccountId: category,
        amount: -100000,
        how: how,
        on: on,
      );
      await post('Here one');
      await post('Here two');
      for (var i = 0; i < 3; i++) {
        await post('From the phone', how: MadeHow.phone, on: 'p1');
      }
      await db.setPreference('${phoneNamePrefix}p1', 'Pixel');
      await post('Another computer', on: 'mac-mini');
      // A scheduled bill the app made is not said.
      await db.postTransaction(
        date: later.add(const Duration(days: 10)),
        payee: 'A bill',
        scheduled: true,
        how: MadeHow.scheduled,
        lines: [
          (accountId: account.id, amount: -1000, cleared: Cleared.uncleared),
          (accountId: category, amount: 1000, cleared: Cleared.uncleared),
        ],
      );
      // One of the backup's rows changed, one deleted.
      await db.editTransaction(
        transactionId: changed,
        accountId: other.id,
        date: today,
        today: later,
        payee: 'Changed since',
      );
      await db.softDelete(gone);
      await db.addAccount(name: 'Holiday fund', type: AccountType.asset);
      expect(await db.deleteEmptyAccount(wallet), isTrue);
      await db.editTransaction(
        transactionId: bill,
        accountId: other.id,
        date: today,
        today: later,
        confirm: true,
      );
      // Next month's rent, typed ahead: the person's, though scheduled.
      await db.postTransaction(
        date: later.add(const Duration(days: 20)),
        payee: 'Rent ahead',
        scheduled: true,
        lines: [
          (accountId: account.id, amount: -400000, cleared: Cleared.uncleared),
          (accountId: category, amount: 400000, cleared: Cleared.uncleared),
        ],
      );
      // Assigned in one category.
      await db.setBudgetAmount(
        category,
        DateTime(2026, 9),
        DateTime(2026, 9, 30),
        123400,
      );
      // A reconcile of the first account, locking what was cleared there.
      final cleared = ledger.txns
          .where(
            (t) => t.entries.any(
              (e) => e.accountId == account.id && e.cleared == Cleared.cleared,
            ),
          )
          .length;
      expect(cleared, greaterThan(0));
      await db.reconcile(
        accountId: account.id,
        statementDate: today,
        today: later,
        balance: 0,
        adjust: true,
      );

      final candidate = await backups.inspect(saved.path, later, compare: true);
      final since = candidate.since!;
      expect(since.added, [
        (where: AddedWhere.here, name: null, count: 3),
        (where: AddedWhere.phone, name: 'Pixel', count: 3),
        (where: AddedWhere.computer, name: null, count: 1),
      ]);
      expect(since.changed, 1);
      expect(since.confirmed, 1);
      expect(since.deleted, 1);
      expect(since.assigned, 1);
      expect(since.accountsAdded, ['Holiday fund']);
      expect(since.accountsBack, ['Old wallet']);
      // Nothing else was changed: the phone's name and the app's records
      // of the devices aren't settings.
      expect(since.settings, isFalse);
      final r = since.reconciles.single;
      expect(r.accountId, account.id);
      expect(r.account, account.name);
      expect(r.date, dateOnly(today));
      // The cleared rows it locked, said once: not again as changed.
      expect(r.unlocks, cleared);
      expect(r.difference, greaterThan(0));
      await backups.discard(candidate);

      // A setting changed since is said too.
      await db.setPreference('register.source', '0');
      final again = await backups.inspect(saved.path, later, compare: true);
      expect(again.since!.settings, isTrue);
      await backups.discard(again);

      // Read without asking, or another ledger's file: nothing is worked out.
      final quiet = await backups.inspect(saved.path, later);
      expect(quiet.since, isNull);
      await backups.discard(quiet);
      await db.setPreference(SyncKeys.ledger, 'another-ledger');
      final foreign = await backups.inspect(saved.path, later, compare: true);
      expect(foreign.since, isNull);
      await backups.discard(foreign);
    });

    test(
      'imports, cash counts, rows brought back, payees renamed, and '
      'accounts apart from categories are each said on their own (#451)',
      () async {
        db.thisComputer = 'mac-here';
        final ledger = await db.loadLedger();
        final account = ledger.balanceSheetAccounts.first.id;
        final category = ledger.categories.first.id;
        final later = today.add(const Duration(days: 1));
        Future<int> post(String payee, {String how = MadeHow.typed}) =>
            db.postSimple(
              accountId: account,
              date: today,
              today: later,
              payee: payee,
              counterAccountId: category,
              amount: -20000,
              how: how,
              on: 'mac-here',
            );
        // Before the backup: two rows of one shop, and one deleted.
        final shop = [await post('KIDS SHOP 01'), await post('KIDS SHOP 01')];
        final gone = await post('Deleted before');
        await db.softDelete(gone);
        final backups = Backups(db);
        final saved = File('${dir.path}/saved.sqlite');
        await backups.saveTo(saved.path, today);

        // Since: one typed, two from a bank file, a cash count, the deleted
        // row brought back, the shop's name given to its rows, and two
        // accounts and two categories.
        await post('Typed');
        await post('From the bank', how: MadeHow.imported);
        await post('From the bank too', how: MadeHow.imported);
        await db.postCount(
          accountId: account,
          date: later,
          counted: 100,
          categoryId: category,
        );
        await db.restore(gone);
        await db.renamePayeeMany(transactionIds: shop, name: 'Little Steps');
        await db.addAccount(name: 'Savings A', type: AccountType.asset);
        await db.addAccount(name: 'Savings B', type: AccountType.asset);
        await db.addAccount(name: 'Gifts', type: AccountType.expense);
        await db.addAccount(name: 'Pets', type: AccountType.expense);

        final candidate = await backups.inspect(
          saved.path,
          later,
          compare: true,
        );
        final since = candidate.since!;
        expect(since.added, [(where: AddedWhere.here, name: null, count: 1)]);
        expect(since.imported, 2);
        expect(since.counts, 1);
        expect(since.broughtBack, 1);
        expect(since.renamed, [(payee: 'Little Steps', count: 2)]);
        expect(since.changed, 0);
        expect(
          since.accountsAdded,
          unorderedEquals(['Savings A', 'Savings B']),
        );
        expect(since.categoriesAdded, unorderedEquals(['Gifts', 'Pets']));

        // While the dialog is open, a change here is in the card.
        final next = candidate.watchSince!().first;
        await post('Typed while open');
        expect((await next).added.single.count, 2);
        await backups.discard(candidate);
      },
    );

    test('a backup with nothing changed since says so', () async {
      final backups = Backups(db);
      final saved = File('${dir.path}/saved.sqlite');
      await backups.saveTo(saved.path, today);
      final candidate = await backups.inspect(saved.path, today, compare: true);
      expect(candidate.since!.isEmpty, isTrue);
      await backups.discard(candidate);
    });

    test('undoing a restore saves what is there first', () async {
      final backups = Backups(db);
      final saved = File('${dir.path}/saved.sqlite');
      await backups.saveTo(saved.path, today);
      final done = await backups.restore(
        await backups.inspect(saved.path, today),
        today,
      );
      await backups.replaceWith(done.before, today);
      final saves =
          (await backups.folder())!
              .listSync()
              .map((f) => f.path.split(RegExp(r'[/\\]')).last)
              .where((n) => n.startsWith('before-restore-'))
              .toList()
            ..sort();
      // The same second twice: the second name moves on a second.
      expect(saves, [
        'before-restore-20260916-093000.betterbudget',
        'before-restore-20260916-093001.betterbudget',
      ]);
    });

    test('refuses what it can’t restore, and cleans up', () async {
      final backups = Backups(db);
      final text = File('${dir.path}/notes.sqlite')
        ..writeAsStringSync('not a database, just long enough ' * 5);
      await expectLater(
        backups.inspect(text.path, today),
        throwsA(
          isA<RestoreException>().having(
            (e) => e.message,
            'message',
            'That file isn’t a BetterBudget backup',
          ),
        ),
      );

      final newer = File('${dir.path}/newer.sqlite');
      await backups.saveTo(newer.path, today);
      final other = AppDatabase(NativeDatabase(newer));
      await other.customStatement('PRAGMA user_version = 99');
      await other.close();
      await expectLater(
        backups.inspect(newer.path, today),
        throwsA(isA<RestoreException>()),
      );

      final fine = File('${dir.path}/fine.sqlite');
      await backups.saveTo(fine.path, today);
      await backups.discard(await backups.inspect(fine.path, today));
      expect(
        (await backups.folder())!.listSync().where(
          (f) => f.path.split(RegExp(r'[/\\]')).last.startsWith('incoming-'),
        ),
        isEmpty,
      );
    });
  });

  test('an in-memory database has nothing to back up', () async {
    final memory = AppDatabase(NativeDatabase.memory());
    addTearDown(memory.close);
    expect(await Backups(memory).automaticIfDue(today), isNull);
  });
}
