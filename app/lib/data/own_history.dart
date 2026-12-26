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

  /// The files, by name, that lead up to change [last] without a gap, oldest
  /// first, whether they open or not.
  List<({String name, int first, int last})> named(int last) {
    if (last <= 0) return const [];
    final byLast = {for (final f in _all()) f.last: f};
    final out = <({String name, int first, int last})>[];
    for (var at = last; at > 0; at = out.first.first - 1) {
      final next = byLast[at];
      if (next == null || next.first > at) break;
      out.insert(0, next);
    }
    return out;
  }

  /// Those of [named] that can be read: one that can't ends it there, and
  /// what is before it counts as cut.
  List<HistoryFile> upTo(int last) {
    final out = <HistoryFile>[];
    for (final f in named(last).reversed) {
      final head = _bad.contains(f.name) ? null : _head(f.name);
      if (head == null || head.last != f.last || head.first != f.first) break;
      out.insert(0, head);
    }
    return out;
  }

  List<({String name, int first, int last})> _all() => [
    if (dir.existsSync())
      for (final f in dir.listSync())
        if (_name.firstMatch(f.uri.pathSegments.last) case final m?)
          (name: m[0]!, first: int.parse(m[1]!), last: int.parse(m[2]!)),
  ];

  /// One that couldn't be read may have been held by another program: tried
  /// again.
  void retry() => _bad.clear();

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

  /// The changes in [file], with the note it may start with. Null when they
  /// can't be read: [upTo] then ends after it.
  List<ChangeRow>? rows(HistoryFile file) {
    final name = file.file.uri.pathSegments.last;
    try {
      return _open(
        name,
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
    } catch (e) {
      debugPrint('Older changes couldn’t be read: $e');
      _bad.add(name);
      return null;
    }
  }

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
    final back = head == null ? null : rows(head);
    if (back == null ||
        back.length != log.length ||
        [for (var i = 0; i < log.length; i++) i]
            .any((i) => back[i] != log[i])) {
      await file.delete();
      _heads.remove(name);
      throw FileSystemException('Older changes weren’t written whole', name);
    }
    return head!;
  }

  /// Deletes the files of changes up to [cut]: nobody needs them.
  Future<void> dropUpTo(int cut) => _drop((f) => f.last <= cut);

  /// Deletes the files that go past [cut], where the ledger's log starts: they
  /// are another log's, or the ledger still has what is in them.
  Future<void> dropPast(int cut) => _drop((f) => f.last > cut);

  Future<void> _drop(
    bool Function(({String name, int first, int last}) file) which,
  ) async {
    for (final f in _all()) {
      if (!which(f)) continue;
      try {
        await File('${dir.path}/${f.name}').delete();
        _heads.remove(f.name);
        _bad.remove(f.name);
      } catch (e) {
        debugPrint('A file of older changes couldn’t be deleted: $e');
      }
    }
  }
}
