// A move between currencies still scheduled becomes two unrelated rows
// (#926), on two devices that each work on the ledger, and around a restore.
import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/setup_finish.dart';
import 'package:betterbudget/domain/combine.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/money.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final today = DateTime(2026, 9, 10);
  final ahead = DateTime(2026, 9, 15);
  late Directory dir;
  late AppDatabase here, older;
  late LedgerRows base;
  late int id, tdb, chase;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('bb-unlink');
    here = AppDatabase(NativeDatabase(File('${dir.path}/here')));
    tdb = await here.createAccount(name: 'TDB', type: AccountType.asset);
    chase = await here.createAccount(
      name: 'Chase',
      type: AccountType.asset,
      currency: Currency.usd,
    );
    id = await here.postExchange(
      fromAccountId: tdb,
      toAccountId: chase,
      date: ahead,
      today: today,
      sent: 35000000,
      received: 10000,
    );
    await here.customStatement("VACUUM INTO '${dir.path}/older'");
    older = AppDatabase(NativeDatabase(File('${dir.path}/older')));
    base = await here.allRows();
  });
  tearDown(() async {
    await here.close();
    await older.close();
    dir.deleteSync(recursive: true);
  });

  Future<Combined> together([Map<String, Pick> picks = const {}]) async =>
      combine(
        base: base,
        mine: await here.allRows(),
        theirs: await older.allRows(),
        picks: picks,
        logged: true,
      );

  /// The older device's version is picked wherever it is asked.
  Future<void> takeTheirs() async {
    final asked = await together();
    final done = await together({
      for (final a in asked.asks) a.id: Pick.theirs,
    });
    await here.applyCombined(
      done.ops,
      onlyIfDigest: (await here.sealState()).digest,
    );
    await here.ensurePaydays(today);
  }

  test(
    'confirmed on a device with an older version: the money is in once',
    () async {
      await here.ensurePaydays(today);
      await older.editTransaction(
        transactionId: id,
        accountId: chase,
        date: today,
        today: today,
        confirm: true,
      );
      await takeTheirs();
      final data = await here.loadLedger();
      expect(data.balanceOf(chase), 10000);
      expect(data.balanceOf(tdb), -35000000);
      expect(data.registerFor(chase).scheduled, isEmpty);
      expect(data.registerFor(tdb).scheduled, isEmpty);
    },
  );

  test(
    'changed on a device with an older version: the change is kept',
    () async {
      await here.ensurePaydays(today);
      await older.editTransaction(
        transactionId: id,
        accountId: chase,
        date: DateTime(2026, 9, 17),
        today: today,
        amount: 12000,
      );
      await takeTheirs();
      final data = await here.loadLedger();
      final inn = data.registerFor(chase).scheduled.single;
      expect(
        (inn.kind, inn.amount, inn.date),
        (RowKind.simple, 12000, DateTime(2026, 9, 17)),
      );
      expect(data.registerFor(tdb).scheduled.single.amount, -35000000);
    },
  );

  test('two devices apart make the same rows: nothing to ask', () async {
    await here.ensurePaydays(today);
    await older.ensurePaydays(today);
    final done = await together();
    expect(done.asks, isEmpty);
    expect(done.conflict, isNull);
    Future<Set<String>> rows(AppDatabase db) async => {
      for (final r
          in await db
              .customSelect(
                'SELECT e.id, transaction_id, account_id, amount_minor '
                'FROM entries e',
              )
              .get())
        '${r.data}',
    };
    expect(await rows(here), await rows(older));
  });

  test('undoing a restore puts back a side confirmed before it', () async {
    await here.ensurePaydays(today);
    await here.editTransaction(
      transactionId: id,
      accountId: tdb,
      date: today,
      today: today,
      payee: 'Chase',
      confirm: true,
    );
    final restored = await here.replaceAllFrom('${dir.path}/older');
    final changes = await unlinkRestored(here, restored);
    await here.ensurePaydays(today);
    var data = await here.loadLedger();
    expect(data.registerFor(tdb).scheduled.single.kind, RowKind.simple);
    await here.revertChanges(changes!);
    data = await here.loadLedger();
    expect(data.balanceOf(tdb), -35000000);
    expect(data.registerFor(tdb).scheduled, isEmpty);
    expect(data.registerFor(chase).scheduled.single.amount, 10000);
  });
}
