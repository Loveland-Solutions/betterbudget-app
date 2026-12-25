// A computer's change file in the folder (ADR 0005, step 3): written whole
// and in place, read back from a copy, and only the other computers' read.
import 'dart:io';
import 'dart:typed_data';

import 'package:betterbudget/data/change_file.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/folder_io.dart';
import 'package:betterbudget/domain/fold.dart';
import 'package:betterbudget/domain/sync.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late AppDatabase db;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('bb-change-file');
    db = AppDatabase(NativeDatabase.memory());
    await seedDemoIfEmpty(db, DateTime(2026, 10, 12));
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  ChangeFileHeader header(
    String computer, {
    Map<String, int> applied = const {},
  }) => ChangeFileHeader(
    computer: computer,
    name: 'The desk Mac',
    ledger: 'abcd',
    schema: db.schemaVersion,
    applied: applied,
    lastSeq: 0,
    writtenAt: DateTime(2026, 10, 12, 10),
  );

  test('the name says which computer, and isn’t a phone’s or the ledger’s', () {
    final name = changeFileName('a1b2');
    expect(isChangeFileName(name), isTrue);
    expect(computerOfChangeFile(name), 'a1b2');
    expect(isChangeFileName('Ledger.betterbudget'), isFalse);
    expect(isChangeFileName('Phone pixel.betterbudget-phone'), isFalse);
  });

  test('written whole and read back, in order, after a given change', () async {
    final rows = await db.changesSince(0);
    expect(rows.length, greaterThan(3));
    final file = File('${root.path}/${changeFileName('a1b2')}');
    await writeChangeFile(
      const DirectoryFolderIo(),
      root.path,
      file.uri.pathSegments.last,
      null,
      header('a1b2', applied: {'a1b2': rows.last.seq, 'c3d4': 7}),
      rows,
      scratch: Directory('${root.path}/scratch'),
    );
    final read = readChangeFile(file, null);
    expect(read.header.computer, 'a1b2');
    expect(read.header.name, 'The desk Mac');
    expect(read.header.ledger, 'abcd');
    expect(read.header.applied, {'a1b2': rows.last.seq, 'c3d4': 7});
    expect(read.changes.map((c) => c.seq), rows.map((r) => r.seq));
    final first = read.changes.first;
    expect(first.tbl, rows.first.tbl);
    expect(first.pk.keys, isNotEmpty);
    expect(first.after, isNotNull);
    // After a change: only what follows.
    final later = readChangeFile(file, null, afterSeq: rows[2].seq);
    expect(later.changes.first.seq, rows[3].seq);
    // Written again over the same file: one file, the new contents.
    await writeChangeFile(
      const DirectoryFolderIo(),
      root.path,
      file.uri.pathSegments.last,
      null,
      header('a1b2'),
      rows.take(2).toList(),
      scratch: Directory('${root.path}/scratch'),
    );
    expect(readChangeFile(file, null).changes, hasLength(2));
    expect(root.listSync().whereType<File>(), hasLength(1));
  });

  test('every other computer’s file is read from a copy; a torn one is '
      'named and left', () async {
    final rows = await db.changesSince(0);
    final scratch = Directory('${root.path}/scratch');
    for (final c in ['a1b2', 'c3d4', 'e5f6']) {
      await writeChangeFile(
        const DirectoryFolderIo(),
        root.path,
        changeFileName(c),
        null,
        header(c),
        rows,
        scratch: scratch,
      );
    }
    await File('${root.path}/${changeFileName('e5f6')}')
        .writeAsBytes([1, 2, 3]);
    final unreadable = <String>[];
    final read = await readChangeFiles(
      const DirectoryFolderIo(),
      root.path,
      null,
      scratch: scratch,
      butComputer: 'a1b2',
      afterSeq: {'c3d4': rows[1].seq},
      unreadable: unreadable,
    );
    expect(read.map((f) => f.header.computer), ['c3d4']);
    expect(read.single.changes.first.seq, rows[2].seq);
    expect(unreadable, ['e5f6']);
    expect(scratch.listSync(), isEmpty);
  });

  test('a sync service\'s copy of a file ("Computer c3d4 (1)…") is the same '
      'computer\'s: read once, from where its changes are applied up to, the '
      'one further along; a copy of this computer\'s own is never read '
      '(#662)', () async {
    final rows = await db.changesSince(0);
    final scratch = Directory('${root.path}/scratch');
    Future<void> write(String name, String computer, List<ChangeRow> some) =>
        writeChangeFile(
          const DirectoryFolderIo(),
          root.path,
          name,
          null,
          ChangeFileHeader(
            computer: computer,
            name: 'The phone',
            ledger: 'abcd',
            schema: db.schemaVersion,
            applied: const {},
            lastSeq: some.last.seq,
            writtenAt: DateTime(2026, 11, 25, 12, 13),
          ),
          some,
          scratch: scratch,
        );
    // As Google Drive left them: the first, and its copy, further along.
    await write(changeFileName('c3d4'), 'c3d4', rows.take(1).toList());
    await write('Computer c3d4 (1).betterbudget-changes', 'c3d4', rows);
    // A copy of this computer's own.
    await write('Computer a1b2 (1).betterbudget-changes', 'a1b2', rows);
    expect(
      computerOfChangeFile('Computer c3d4 (1).betterbudget-changes'),
      'c3d4',
    );
    final read = await readChangeFiles(
      const DirectoryFolderIo(),
      root.path,
      null,
      scratch: scratch,
      butComputer: 'a1b2',
      afterSeq: {'c3d4': rows[1].seq},
    );
    expect(read.map((f) => f.header.computer), ['c3d4']);
    expect(read.single.header.lastSeq, rows.last.seq);
    // Not from its start: only what follows what's applied.
    expect(read.single.changes.first.seq, rows[2].seq);
    // Everything applied: nothing more to take from either.
    final again = await readChangeFiles(
      const DirectoryFolderIo(),
      root.path,
      null,
      scratch: scratch,
      butComputer: 'a1b2',
      afterSeq: {'c3d4': rows.last.seq},
    );
    expect(again.single.changes, isEmpty);

    // A copy left from another ledger, further along, never wins over
    // this ledger's file (from the review).
    final other = ChangeFileHeader(
      computer: 'c3d4',
      name: 'The phone',
      ledger: 'zzzz',
      schema: db.schemaVersion,
      applied: const {},
      lastSeq: rows.last.seq + 50,
      writtenAt: DateTime(2026, 11, 26),
    );
    await writeChangeFile(
      const DirectoryFolderIo(),
      root.path,
      'Computer c3d4 (2).betterbudget-changes',
      null,
      other,
      rows,
      scratch: scratch,
    );
    // And one cut short: the computer's others still read.
    await File('${root.path}/Computer c3d4 (3).betterbudget-changes')
        .writeAsBytes([1, 2, 3]);
    final unreadable = <String>[];
    final picked = await readChangeFiles(
      const DirectoryFolderIo(),
      root.path,
      null,
      scratch: scratch,
      butComputer: 'a1b2',
      afterSeq: {'c3d4': rows[1].seq},
      unreadable: unreadable,
      ledger: 'abcd',
    );
    expect(picked.single.header.ledger, 'abcd');
    expect(picked.single.header.lastSeq, rows.last.seq);
    expect(unreadable, isEmpty);
  });

  test('a file is copied out of the folder again only once it has changed, '
      'and one that will not open only once its bytes have (#864)', () async {
    final rows = await db.changesSince(0);
    final scratch = Directory('${root.path}/scratch');
    Future<void> write(String computer, List<ChangeRow> some) =>
        writeChangeFile(
          const DirectoryFolderIo(),
          root.path,
          changeFileName(computer),
          null,
          header(computer),
          some,
          scratch: scratch,
        );
    await write('c3d4', rows.take(3).toList());
    final torn = File('${root.path}/${changeFileName('e5f6')}');
    await torn.writeAsBytes([1, 2, 3]);
    final seen = FolderFiles<ChangeFileRead>();
    final unreadable = <String>[];
    Future<List<ChangeFile>> look(int after) {
      unreadable.clear();
      return readChangeFiles(
        const DirectoryFolderIo(),
        root.path,
        null,
        scratch: scratch,
        butComputer: 'a1b2',
        afterSeq: {'c3d4': after},
        unreadable: unreadable,
        seen: seen,
      );
    }

    expect((await look(0)).single.changes, hasLength(3));
    expect(seen.copies, 2);
    // Nothing changed: nothing written, and the torn one is still named.
    for (var i = 0; i < 5; i++) {
      expect((await look(0)).single.changes, hasLength(3));
      expect(unreadable, ['e5f6']);
    }
    expect(seen.copies, 2);
    // What has been applied meanwhile is left out, from the same reading.
    expect((await look(rows[1].seq)).single.changes.single.seq, rows[2].seq);
    expect((await look(rows[2].seq)).single.changes, isEmpty);
    expect(seen.copies, 2);
    // A new version of it is read, though its size and time are the old
    // one's: a phone's folder may give no time at all.
    final file = File('${root.path}/${changeFileName('c3d4')}');
    final was = file.statSync();
    await write('c3d4', rows.take(4).toList());
    await file.setLastModified(was.modified);
    expect(file.statSync().size, was.size);
    expect(file.statSync().modified, was.modified);
    expect((await look(rows[2].seq)).single.changes.single.seq, rows[3].seq);
    expect(seen.copies, 3);
    // An older ledger put back here: the changes before are needed again.
    expect((await look(0)).single.changes, hasLength(4));
    expect(seen.copies, 4);
    // The rest of the torn one comes, under the very time it had.
    final time = torn.lastModifiedSync();
    await write('e5f6', rows);
    await torn.setLastModified(time);
    expect((await look(0)).map((f) => f.header.computer).toSet(), {
      'c3d4',
      'e5f6',
    });
    expect(unreadable, isEmpty);
    expect(seen.copies, 5);
    expect(scratch.listSync(), isEmpty);
  });

  test('two files are the same only with every byte the same', () {
    final a = Uint8List.fromList([for (var i = 0; i < 19; i++) i]);
    expect(sameBytes(a, Uint8List.fromList(a)), isTrue);
    expect(sameBytes(a, Uint8List.sublistView(a, 1)), isFalse);
    for (var i = 0; i < a.length; i++) {
      expect(sameBytes(a, Uint8List.fromList(a)..[i] = 99), isFalse);
    }
  });

  // ---------- compaction (ADR 0005 step 5) ----------

  test('a compacted log keeps a note at the cut: the file starts after it, '
      'and a reader still knows what the writer had seen of it', () async {
    // What the writer had applied of the laptop, then a change after it.
    await db.customStatement(
      'INSERT INTO changes (tbl, pk, op, before, after, at_ms, with_schema) '
      "VALUES ('sync', '{}', 'applied', NULL, ?, 0, 1)",
      ['{"c3d4":7}'],
    );
    final cut = await db.lastChangeSeq();
    final account = (await db.loadLedger()).accounts.values.first;
    await db.renameAccount(account.id, 'Wallet');
    final rows = await db.changesSince(0);
    final last = await db.lastChangeSeq();
    expect(await db.compactChanges(cut), isTrue);
    // Once is enough: nothing more to drop at the same cut.
    expect(await db.compactChanges(cut), isFalse);
    expect(await db.lastChangeSeq(), last);
    final kept = await db.changesSince(0);
    expect(kept.first.seq, cut);
    expect(kept.skip(1).map((r) => r.seq), [
      for (final r in rows)
        if (r.seq > cut) r.seq,
    ]);
    expect(firstSeqOf(kept), cut + 1);

    final file = File('${root.path}/${changeFileName('a1b2')}');
    await writeChangeFile(
      const DirectoryFolderIo(),
      root.path,
      file.uri.pathSegments.last,
      null,
      header('a1b2', applied: {'a1b2': last}),
      kept,
      scratch: Directory('${root.path}/scratch'),
    );
    final read = readChangeFile(file, null, afterSeq: cut);
    expect(read.header.firstSeq, cut + 1);
    expect(read.header.knowsCuts, isTrue);
    expect(read.knewBefore, {'c3d4': 7});
    expect(read.changes.first.seq, cut + 1);
  });

  test('cut no further than the folder’s ledger and every computer seen in '
      'the last six weeks hold', () {
    final now = DateTime(2026, 11, 19);
    ChangeFileHeader seen(String id, int had, {int daysAgo = 1}) =>
        ChangeFileHeader(
          computer: id,
          name: null,
          ledger: 'abcd',
          schema: 1,
          applied: {'me': had},
          lastSeq: 1,
          writtenAt: now.subtract(Duration(days: daysAgo)),
        );
    int cut(List<ChangeFileHeader> files, {int folder = 50}) => compactionCut(
      me: 'me',
      ledger: 'abcd',
      folder: {'me': folder},
      files: files,
      now: now,
    );
    expect(cut([]), 50);
    expect(cut([seen('mac', 70)]), 50);
    expect(cut([seen('mac', 70), seen('laptop', 30)]), 30);
    expect(cut([seen('mac', 70), seen('laptop', 30, daysAgo: 46)]), 50);
    // A file from a build before compaction is never counted away: that
    // build would pass over what was cut.
    final older = seen('laptop', 30, daysAgo: 200);
    expect(
      cut([
        ChangeFileHeader(
          computer: older.computer,
          name: null,
          ledger: older.ledger,
          schema: 1,
          applied: older.applied,
          lastSeq: 1,
          writtenAt: older.writtenAt,
          knowsCuts: false,
        ),
      ]),
      30,
    );
    expect(cut([seen('mac', 70)], folder: 0), 0);
    // Another ledger's file holds nothing back.
    expect(
      compactionCut(
        me: 'me',
        ledger: 'abcd',
        folder: {'me': 50},
        files: [
          ChangeFileHeader(
            computer: 'old',
            name: null,
            ledger: 'ffff',
            schema: 1,
            applied: const {},
            lastSeq: 1,
            writtenAt: now,
          ),
        ],
        now: now,
      ),
      50,
    );
  });

  test('a change is settled once the folder’s ledger has held it for a day; '
      'an older ledger put back over it counts only for what it holds '
      '(#865)', () {
    final start = DateTime(2026, 12, 1, 9);
    DateTime at(int hours) => start.add(Duration(hours: hours));
    var s = const Settled().seen(10, start);
    expect(s.seq, 0);
    // More comes meanwhile: the ten are still what is being timed.
    s = s.seen(14, at(12));
    expect(s.seq, 0);
    s = s.seen(14, at(24));
    expect(s.seq, 10);
    s = s.seen(14, at(48));
    expect(s.seq, 14);
    // Nothing new: the same again, with nothing to write down.
    expect(identical(s.seen(14, at(100)), s), isTrue);
    // A new change after a quiet week is timed from when it is seen.
    s = s.seen(15, at(200));
    expect(s.seq, 14);
    expect(s.seen(15, at(210)).seq, 14);
    // The folder's ledger went back during the day, then forward: only what
    // it held all along.
    expect(s.seen(14, at(210)).seen(15, at(224)).seq, 14);
    // Older than what was settled: that no longer is.
    s = s.seen(3, at(230));
    expect(s.seq, 3);
    // A clock set back starts the day again.
    expect(s.seen(9, at(300)).seen(9, at(10)).seen(9, at(33)).seq, 3);
    // Kept across launches; anything unreadable starts over.
    final again = Settled.fromJson(s.toJson());
    expect((again.seq, again.next, again.since), (s.seq, s.next, s.since));
    expect(Settled.fromJson('?').seq, 0);
    expect(Settled.fromJson(null).since, isNull);
  });

  test('a log cut for its size waits for the computers in use, for a build '
      'that would pass over the cut unseen, and for no one else (#865)', () {
    final now = DateTime(2026, 12, 25);
    ChangeFileHeader file({
      int daysAgo = 9,
      bool knowsCuts = true,
      int schema = 29,
      String ledger = 'abcd',
    }) => ChangeFileHeader(
      computer: 'phone',
      name: null,
      ledger: ledger,
      schema: schema,
      applied: const {'me': 5},
      lastSeq: 1,
      writtenAt: now.subtract(Duration(days: daysAgo)),
      knowsCuts: knowsCuts,
    );
    int cut(ChangeFileHeader f) => settledCut(
      me: 'me',
      ledger: 'abcd',
      settled: 40,
      folderSchema: 29,
      files: [f],
      now: now,
    );
    expect(cut(file()), 40);
    expect(cut(file(daysAgo: 7)), 5);
    // A clock years ahead isn't one in use for years.
    expect(cut(file(daysAgo: -700)), 40);
    // Its tables are older than the folder's ledger's: it stops there until
    // it is updated.
    expect(cut(file(knowsCuts: false, schema: 28)), 40);
    expect(cut(file(knowsCuts: false)), 5);
    expect(cut(file(knowsCuts: false, ledger: 'ffff')), 40);
  });

  group('what the person did, from the act notes (#451)', () {
    const erase = (act: actErase, undone: false, made: null);
    const unerase = (act: actErase, undone: true, made: null);

    test('an act and its undo cancel; a redo is the act again', () {
      expect(netAct([erase]), erase);
      expect(netAct([erase, unerase]), isNull);
      expect(netAct([erase, unerase, erase]), erase);
      expect(netAct([unerase]), unerase);
      expect(netAct(const []), isNull);
    });

    test('a note names no table, so folding passes over it', () {
      final mine = {
        'transactions': [
          {'id': 1, 'memo': 'a'},
        ],
      };
      final out = foldChanges(mine, [
        FoldChange(
          tbl: actTable,
          pk: const {},
          op: actOp,
          before: null,
          after: const {actKey: actErase},
        ),
      ]);
      expect(out.theirs, mine);
      expect(out.base, mine);
    });
  });

  group('taken change by change, as far as what each rests on is here '
      '(#765)', () {
    ChangeRecord row(int seq) => ChangeRecord(
      seq: seq,
      tbl: 'payees',
      pk: {'id': seq},
      op: 'insert',
      before: null,
      after: {'id': seq, 'name': 'P$seq'},
      atMs: seq,
    );
    ChangeRecord note(int seq, Map<String, int> vector) => ChangeRecord(
      seq: seq,
      tbl: appliedMarkerTable,
      pk: const {},
      op: appliedMarkerOp,
      before: null,
      after: vector,
      atMs: seq,
    );
    // The Mac's file: two rows, then it took in the second phone's 5, two
    // rows more, then its 9 and one more row.
    late ChangeFile mac;
    setUp(
      () => mac = ChangeFile(
        header('mac', applied: {'second': 9, 'away': 2}),
        [
          row(11),
          row(12),
          note(13, {'second': 5, 'away': 2}),
          row(14),
          row(15),
          note(16, {'second': 9, 'away': 2}),
          row(17),
        ],
        knewBefore: const {'second': 3, 'away': 2},
      ),
    );

    test('up to the first change resting on something not here', () {
      expect(mac.readyFor('away', {'second': 3}), 2);
      expect(mac.readyFor('away', {'second': 5}), 5);
      expect(mac.readyFor('away', {'second': 9}), 7);
      expect(mac.readyFor('away', const {}), 0);
      // What the reader itself wrote, and the writer's own, never hold it.
      expect(mac.readyFor('away', {'second': 9, 'away': 0}), 7);
    });

    test('a part says what the writer had seen at its end; the rest goes '
        'on from there', () {
      final part = mac.part(5);
      expect(part.partial, isTrue);
      expect(part.changes.map((c) => c.seq), [11, 12, 13, 14, 15]);
      expect(part.seenOf('second'), 5);
      expect(mac.seenOf('second'), 9);
      expect(mac.part(7), same(mac));

      final rest = mac.after(15);
      expect(rest.changes.map((c) => c.seq), [16, 17]);
      expect(rest.knewBefore, {'second': 5, 'away': 2});
      expect(rest.readyFor('away', {'second': 5}), 0);
      expect(rest.readyFor('away', {'second': 9}), 2);
      expect(mac.after(17).changes, isEmpty);
      expect(mac.after(0), same(mac));
    });

    test('a file that doesn\'t say what its first changes rested on is '
        'judged by its header, as before', () {
      final old = ChangeFile(header('mac', applied: {'second': 9}), [
        row(11),
        note(12, {'second': 4}),
        row(13),
      ]);
      expect(old.readyFor('away', {'second': 4}), 0);
      expect(old.readyFor('away', {'second': 9}), 3);
    });
  });
}
