// The older of this computer's changes, out of the ledger's file (ADR 0005,
// "Writes the size of the change", step 5): each run of them is one packed
// file beside it, written once, encrypted with the ledger's key. The ledger,
// and every copy made of it, then holds only the recent ones.
//
// In their place the ledger's log keeps the note a cut leaves ([cutOfNote]).
// So a build before this, or a ledger whose files are gone, reads a log cut
// there, which is safe: nothing is moved out that the shared folder's whole
// ledger doesn't hold.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqlite3/sqlite3.dart';

import '../domain/sync.dart';
import 'database.dart' show ChangeRow;
import 'encryption.dart';

/// One file's changes, [first] to [last], as its own head says.
class HistoryFile {
  HistoryFile._(this.file, this.first, this.last, this.cut, this.acts);

  final File file;
  final int first, last;

  /// What had been dropped for good before it: 0 when nothing had.
  final int cut;

  /// The erases and restores in it.
  final List<int> acts;
}

class OwnHistory {
  OwnHistory(this.dir, this._key);

  final Directory dir;
  final Uint8List? _key;

  final _heads = <String, HistoryFile>{};
  final _bad = <String>{};

  static const _extension = 'betterbudget-changes';
  static final _name = RegExp('^(\\d+)-(\\d+)\\.$_extension\$');

  /// The files that lead up to change [last] without a gap, oldest first.
  /// One that doesn't open ends it there: what is before it counts as cut.
  List<HistoryFile> upTo(int last) {
    if (last <= 0 || !dir.existsSync()) return const [];
    final byLast = <int, (String, int)>{};
    for (final f in dir.listSync()) {
      final name = f.uri.pathSegments.last;
      final m = _name.firstMatch(name);
      if (m == null || _bad.contains(name)) continue;
      byLast[int.parse(m[2]!)] = (name, int.parse(m[1]!));
    }
    final out = <HistoryFile>[];
    var at = last;
    while (at > 0) {
      final next = byLast[at];
      if (next == null || next.$2 > at) break;
      final head = _head(next.$1);
      if (head == null || head.last != at || head.first != next.$2) break;
      out.insert(0, head);
      at = head.first - 1;
    }
    return out;
  }

  HistoryFile? _head(String name) {
    if (_heads[name] case final head?) return head;
    try {
      return _heads[name] = _open(name, (file, db) {
        final r = db.select('SELECT * FROM head').single;
        return HistoryFile._(
          file,
          r['first'] as int,
          r['last'] as int,
          r['cut'] as int,
          (jsonDecode(r['acts'] as String) as List).cast<int>(),
        );
      });
    } catch (e) {
      debugPrint('A file of older changes couldn’t be read: $e');
      _bad.add(name);
      return null;
    }
  }

  T _open<T>(String name, T Function(File file, Database db) read) {
    final file = File('${dir.path}/$name');
    final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    try {
      if (_key != null) applyCipherKey(db, _key);
      return withoutKeyInErrors(() => read(file, db));
    } finally {
      db.close();
    }
  }

  /// The changes in [file], with the note it may start with.
  List<ChangeRow> rows(HistoryFile file) => _open(
    file.file.uri.pathSegments.last,
    (_, db) => [
      for (final r in jsonDecode(
        utf8.decode(
          gzip.decode(
            db.select('SELECT changes FROM packed').single['changes']
                as Uint8List,
          ),
        ),
      ) as List)
        ChangeRow(
          seq: (r as List)[0] as int,
          tbl: r[1] as String,
          pk: r[2] as String,
          op: r[3] as String,
          before: r[4] as String?,
          after: r[5] as String?,
          atMs: r[6] as int,
          withSchema: r[7] as int,
        ),
    ],
  );

  /// Writes [log], the ledger's log up to a change, and reads it back. Throws
  /// when it isn't there whole: the ledger then keeps it.
  Future<HistoryFile> keep(List<ChangeRow> log) async {
    final cut = cutOfNote(log.first.op, log.first.before);
    final first = cut == null ? log.first.seq : cut + 1;
    final last = log.last.seq;
    final name = '$first-$last.$_extension';
    await dir.create(recursive: true);
    final made = File('${dir.path}/$name.tmp');
    if (made.existsSync()) await made.delete();
    final db = sqlite3.open(made.path);
    try {
      if (_key != null) applyCipherKey(db, _key);
      withoutKeyInErrors(() {
        db.execute('BEGIN');
        db.execute(
          'CREATE TABLE head (first INTEGER NOT NULL, last INTEGER NOT NULL, '
          'cut INTEGER NOT NULL, acts TEXT NOT NULL)',
        );
        db.execute('INSERT INTO head VALUES (?, ?, ?, ?)', [
          first,
          last,
          cut ?? 0,
          jsonEncode([
            for (final r in log)
              if (const {actOp, 'restore', 'erase'}.contains(r.op)) r.seq,
          ]),
        ]);
        db.execute('CREATE TABLE packed (changes BLOB NOT NULL)');
        db.execute('INSERT INTO packed VALUES (?)', [
          Uint8List.fromList(
            gzip.encode(
              utf8.encode(
                jsonEncode([
                  for (final r in log)
                    [
                      r.seq,
                      r.tbl,
                      r.pk,
                      r.op,
                      r.before,
                      r.after,
                      r.atMs,
                      r.withSchema,
                    ],
                ]),
              ),
            ),
          ),
        ]);
        db.execute('COMMIT');
      });
    } finally {
      db.close();
    }
    final file = await made.rename('${dir.path}/$name');
    _heads.remove(name);
    _bad.remove(name);
    final head = _head(name);
    final back = head == null ? const <ChangeRow>[] : rows(head);
    if (back.length != log.length ||
        [for (var i = 0; i < log.length; i++) i]
            .any((i) => back[i] != log[i])) {
      await file.delete();
      _heads.remove(name);
      throw FileSystemException('Older changes weren’t written whole', name);
    }
    return head!;
  }

  /// Deletes every file but [kept].
  Future<void> only(List<HistoryFile> kept) async {
    if (!dir.existsSync()) return;
    final names = {for (final k in kept) k.file.uri.pathSegments.last};
    for (final f in dir.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (names.contains(name) || !name.contains(_extension)) continue;
      try {
        await f.delete();
        _heads.remove(name);
        _bad.remove(name);
      } catch (e) {
        debugPrint('A file of older changes couldn’t be deleted: $e');
      }
    }
  }
}
