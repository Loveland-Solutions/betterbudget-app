// The older changes out of the ledger's file (#865, step 5): every reader of
// the log has them as if they had never moved.
import 'dart:io';
import 'dart:typed_data';

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/cloud_folder.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/encryption.dart';
import 'package:betterbudget/data/own_history.dart';
import 'package:betterbudget/domain/sync.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final today = DateTime(2026, 10, 12);
  final key = Uint8List.fromList(List.generate(32, (i) => i));
  late Directory root;
  late Directory dir;
  late AppDatabase db;

  File ledger() => File('${root.path}/Ledger.betterbudget');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('bb-older');
    dir = Directory('${root.path}/Changes');
    db = AppDatabase(
      NativeDatabase(ledger(), setup: (raw) => applyCipherKey(raw, key)),
    );
    await seedDemoIfEmpty(db, today);
    db.history = OwnHistory(dir, key);
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<void> change(String mark, [int times = 5]) async {
    for (var i = 0; i < times; i++) {
      await db.setPreference('test.$mark$i', '$mark$i' * 20);
    }
  }

  test('the log reads the same once its older changes are in files of their '
      'own, one run after another', () async {
    final start = await db.lastChangeSeq();
    await change('a');
    final a = await db.lastChangeSeq();
    await change('b');
    final b = await db.lastChangeSeq();
    await change('c');
    final before = await db.changesSince(0);
    final first = await db.firstChangeSeq();

    for (final to in [start, a, b]) {
      expect(await db.moveOlderChanges(to), isTrue);
      expect(await db.logCutHere(), to);
    }
    expect(dir.listSync(), hasLength(3));
    expect(await db.changesSince(0), before);
    for (final from in [1, start - 1, start, a, a + 2, b, b + 1]) {
      expect(await db.changesSince(from), [
        for (final r in before)
          if (r.seq > from) r,
      ], reason: 'from $from');
    }
    expect(await db.logCutAt(), 0);
    expect(await db.firstChangeSeq(), first);
    expect(await db.actedSince(0), before.any((r) => r.op == actOp));
    // Nothing more to move.
    expect(await db.moveOlderChanges(b), isFalse);
    // Opened again.
    db.history = OwnHistory(dir, key);
    expect(await db.changesSince(0), before);
  });

  test('cut for good inside the older changes, then past them all', () async {
    final start = await db.lastChangeSeq();
    await change('a');
    final a = await db.lastChangeSeq();
    await change('b');
    final all = await db.changesSince(0);
    await db.moveOlderChanges(start);
    await db.moveOlderChanges(a);

    // Whole files only.
    expect(await db.compactChanges(start - 1), isFalse);
    expect(await db.compactChanges(start + 1), isTrue);
    expect(await db.logCutAt(), start);
    final kept = await db.changesSince(0);
    expect(cutOfNote(kept.first.op, kept.first.before), start);
    expect(kept.skip(1), [
      for (final r in all)
        if (r.seq > start) r,
    ]);

    expect(await db.compactChanges(a + 1), isTrue);
    expect(await db.logCutAt(), a + 1);
    expect(dir.listSync(), isEmpty);
  });

  test('a file that is gone, or doesn’t open: a log cut there', () async {
    await change('a');
    final a = await db.lastChangeSeq();
    await change('b');
    final b = await db.lastChangeSeq();
    await db.moveOlderChanges(a);
    await db.moveOlderChanges(b);
    // The first, with the whole demo ledger in it.
    final files = [
      for (final f in dir.listSync().whereType<File>())
        if (f.uri.pathSegments.last.endsWith('$a.betterbudget-changes')) f,
    ];
    await files.last.writeAsBytes(List.filled(9000, 7));
    db.history = OwnHistory(dir, key);
    final log = await db.changesSince(0);
    expect(cutOfNote(log.first.op, log.first.before), a);
    expect(log.last.seq, b);
    // Not that it was dropped: it may open at the next look.
    expect(await db.logCutAt(), 0);
    await dir.delete(recursive: true);
    db.history = OwnHistory(dir, key);
    expect(await db.logCutAt(), b);
    expect(await db.changesSince(b), isEmpty);
  });

  test('a file whose head opens and whose changes don’t: a log cut there, and '
      'whole again once it does', () async {
    for (var i = 0; i < 300; i++) {
      await db.setPreference('test.a$i', '${i * 7919}');
    }
    final a = await db.lastChangeSeq();
    await change('b');
    final before = await db.changesSince(0);
    await db.moveOlderChanges(a);
    final file = dir.listSync().whereType<File>().single;
    final bytes = await file.readAsBytes();
    expect(bytes.length, greaterThan(12000));
    await file.writeAsBytes([
      ...bytes.take(8192),
      ...List.filled(bytes.length - 8192, 7),
    ]);
    db.history = OwnHistory(dir, key);
    final log = await db.changesSince(0);
    expect(cutOfNote(log.first.op, log.first.before), a);
    expect(await db.firstChangeSeq(), a);
    expect(await db.logCutAt(), 0);
    await file.writeAsBytes(bytes);
    db.history!.retry();
    expect(await db.changesSince(0), before);
  });

  test('files another log left behind are never joined to this one', () async {
    await db.moveOlderChanges(await db.lastChangeSeq());
    expect(dir.listSync(), hasLength(1));
    // Emptied, as taking another ledger from a folder does.
    await db.customStatement('DELETE FROM $changeLogTable');
    await change('b');
    final mine = await db.changesSince(0);
    expect(mine, hasLength(5));
    final last = await db.lastChangeSeq();
    await db.moveOlderChanges(last);
    expect(dir.listSync(), hasLength(1));
    expect(await db.changesSince(0), mine);
    // A move cut short: the file is there, and the changes are still here.
    await change('c');
    await OwnHistory(dir, key).keep(await db.changesSince(last));
    await db.moveOlderChanges(await db.lastChangeSeq());
    expect(await db.changesSince(0), hasLength(10));
  });

  test(
    'the files are encrypted, and the ledger’s gives back the room',
    () async {
      for (var i = 0; i < 30; i++) {
        await db.setPreference('test.big', 'Nomin$i ' * 12000);
      }
      await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
      final before = ledger().lengthSync();
      final rows = await db.changesSince(0);
      await db.moveOlderChanges(await db.lastChangeSeq());
      await db.shrinkIfMostlyEmpty();
      expect(ledger().lengthSync(), lessThan(before ~/ 4));
      expect(await db.changesSince(0), rows);
      final bytes = await dir.listSync().whereType<File>().single.readAsBytes();
      expect(String.fromCharCodes(bytes.take(15)), isNot('SQLite format 3'));
      db.history = OwnHistory(dir, null);
      expect(await db.changesSince(0), hasLength(1));
    },
  );

  test(
    'a ledger never shared keeps no changes once it is opened again',
    () async {
      await change('a');
      final last = await db.lastChangeSeq();
      final digest = (await db.sealState()).digest;
      final cloud = CloudFolder(Backups(db, dataKey: key));
      addTearDown(cloud.dispose);
      await cloud.load(today);
      expect(await db.changesSince(0), hasLength(1));
      expect(await db.lastChangeSeq(), last);
      expect((await db.sealState()).digest, digest);
      expect(dir.existsSync(), isFalse);
    },
  );
}
