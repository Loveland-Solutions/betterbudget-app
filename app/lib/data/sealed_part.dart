// Sealed parts (ADR 0005, "Writes the size of the change", step 4): the older
// changes of a computer's log, each file written to the shared folder once and
// never again. Its change file keeps only what came after. A build before them
// never opens one: to it, the change file looks compacted, and the folder's
// whole ledger holds all that is in the parts.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqlite3/sqlite3.dart';

import '../domain/sync.dart';
import 'change_file.dart';
import 'database.dart' show ChangeRow;
import 'encryption.dart';
import 'folder_io.dart';

const partFileExtension = 'betterbudget-part';

/// A change file over this many bytes has its older changes sealed.
const sealOver = 64 * 1024;

/// So has one whose oldest change is this old.
const sealAfter = Duration(days: 1);

/// How long a part has the start of the change file that no longer holds what
/// is in it, on its way up and down.
const partLead = Duration(minutes: 10);

/// A change file over this many bytes doesn't wait for the day's whole ledger,
/// which nothing is sealed beyond.
const ledgerSoonOver = 1024 * 1024;

/// How long a part that isn't there is waited for before the folder's whole
/// ledger is taken instead.
const partWait = Duration(days: 1);

/// The file holding [computer]'s changes [first] to [last].
String partFileName(String computer, int first, int last) =>
    'Computer $computer $first-$last.$partFileExtension';

/// Whose changes a part's name says it holds, and which; null for any other
/// file. A sync service's copy ("… (1)", or "… 2" as iCloud names one) is
/// the same part.
({String computer, int first, int last})? partOfName(String name) {
  final m = _partName.firstMatch(name);
  if (m == null) return null;
  final first = int.tryParse(m[2]!), last = int.tryParse(m[3]!);
  if (first == null || last == null || last < first) return null;
  return (computer: m[1]!, first: first, last: last);
}

final _partName = RegExp(
  '^Computer (.+) (\\d+)-(\\d+)(?: \\(\\d+\\)| \\d+)?\\.$partFileExtension\$',
);

/// [rows], a computer's log, from after [cut] on: in place of what came before
/// it one note, as in a log compacted there ([cutOfNote]), saying what the
/// computer had applied of the others by then.
List<ChangeRow> rowsAfter(List<ChangeRow> rows, int cut) {
  if (rows.isEmpty || cut < rows.first.seq) return rows;
  ChangeRow? note;
  for (final r in rows) {
    if (r.seq > cut) break;
    if (r.op == appliedMarkerOp) note = r;
  }
  return [
    ChangeRow(
      seq: cut,
      tbl: appliedMarkerTable,
      pk: '{}',
      op: appliedMarkerOp,
      before: jsonEncode({cutKey: cut}),
      after: note?.after ?? '{}',
      atMs: rows.first.atMs,
      withSchema: rows.first.withSchema,
    ),
    for (final r in rows)
      if (r.seq > cut) r,
  ];
}

/// Writes [rows] to [folder] as the part [name], and reads it back: only a
/// part that is there whole may be left out of the change file. Packed, since
/// a change's row before and after are nearly the same text.
Future<void> writeSealedPart(
  FolderIo io,
  String folder,
  String name,
  Uint8List? key,
  ChangeFileHeader header,
  List<ChangeRow> rows, {
  required Directory scratch,
}) async {
  final packed = gzip.encode(
    utf8.encode(
      jsonEncode([
        for (final r in rows)
          {
            'seq': r.seq,
            'tbl': r.tbl,
            'pk': r.pk,
            'op': r.op,
            'before': r.before,
            'after': r.after,
            'at_ms': r.atMs,
          },
      ]),
    ),
  );
  final bytes = await writeFolderFile(io, folder, name, key, scratch: scratch, (
    db,
  ) {
    writeHeader(db, header, firstSeqOf(rows));
    db.execute('CREATE TABLE packed (changes BLOB NOT NULL)');
    db.execute('INSERT INTO packed VALUES (?)', [Uint8List.fromList(packed)]);
  });
  final there = await io.read(folder, name);
  if (there == null || !sameBytes(there, bytes)) {
    throw FileSystemException('The sealed part isn’t there whole', name);
  }
}

/// Reads a part. Throws when [key] doesn't open it or it isn't one.
ChangeFile readSealedPart(File file, Uint8List? key) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    return withoutKeyInErrors(() {
      final (:header, notes: _) = readHeader(db);
      final packed =
          db.select('SELECT changes FROM packed').single['changes']
              as Uint8List;
      final rows = jsonDecode(utf8.decode(gzip.decode(packed))) as List;
      return ChangeFile(header, [
        for (final r in rows)
          ChangeRecord.fromColumns((r as Map).cast<String, Object?>()),
      ], knewBefore: const {});
    });
  } finally {
    db.close();
  }
}

/// The others' sealed parts, read when a change file starts after what is
/// applied here, and only then.
class SealedParts {
  final _read = <String, ChangeFile>{};
  final _used = <String>{};

  /// Those that didn't open, by what was in them: not copied out again until
  /// they change.
  final _broken = <String, String>{};

  /// Since when a computer's parts weren't all there. Kept from one run to the
  /// next by [CloudFolder]: a phone's app is seldom open for a day.
  final missing = <String, DateTime>{};
  DateTime? _now;

  /// A look starts: what the last one had no use for is forgotten.
  void look(DateTime now) {
    _now = now;
    _read.removeWhere((name, _) => !_used.contains(name));
    _broken.removeWhere((name, _) => !_used.contains(name));
    _used.clear();
  }

  /// Whether a file with [header] leaves out changes after [had] that its
  /// writer's parts hold.
  static bool needed(ChangeFileHeader header, int had) {
    final from = header.sealedFrom;
    return from != null && had + 1 >= from && had + 1 < header.firstSeq;
  }

  /// Whether [computer]'s parts have been waited for long enough.
  bool gaveUp(String computer) {
    final since = missing[computer], now = _now;
    return since != null &&
        now != null &&
        now.difference(since).abs() >= partWait;
  }

  /// Nothing more is needed of [computer]'s parts.
  void settled(String computer) => missing.remove(computer);

  /// [file] with the changes after [had] that it leaves out, from the parts
  /// among [names]; null while one of them isn't there or doesn't open.
  Future<ChangeFile?> fill(
    FolderIo io,
    String folder,
    List<String> names,
    Uint8List? key,
    ChangeFile file,
    int had,
    Directory scratch,
  ) async {
    final header = file.header;
    final parts = [
      for (final n in names)
        if (partOfName(n) case final p? when p.computer == header.computer)
          (name: n, first: p.first, last: p.last),
    ]..sort((a, b) => b.last.compareTo(a.last));
    final joined = <ChangeRecord>[];
    var first = 0;
    var at = had;
    while (at + 1 < header.firstSeq) {
      ChangeFile? found;
      var last = at;
      for (final p in parts) {
        if (p.first > at + 1 || p.last <= at) continue;
        found = await _open(io, folder, p.name, key, scratch);
        // Its name could say more than it holds.
        if (found == null ||
            found.header.computer != header.computer ||
            found.header.ledger != header.ledger ||
            found.header.lastSeq != p.last ||
            found.header.firstSeq != p.first ||
            !_holdsAll(found)) {
          found = null;
          continue;
        }
        last = p.last;
        break;
      }
      if (found == null) {
        if (_now case final now?) missing[header.computer] ??= now;
        return null;
      }
      if (joined.isEmpty) first = found.header.firstSeq;
      // What the writer had applied before it is known from the one before.
      joined.addAll(
        found.changes
            .where((c) => joined.isEmpty || (c.seq > at && !c.isCut))
            .toList(),
      );
      at = last;
    }
    settled(header.computer);
    joined.addAll(file.changes.where((c) => c.seq > at && !c.isCut));
    return ChangeFile(
      header.startingAt(first),
      joined,
      knewBefore: const {},
    ).after(had);
  }

  /// Whether the changes a part says it holds are in it, first to last.
  static bool _holdsAll(ChangeFile part) {
    final own = [
      for (final c in part.changes)
        if (!c.isCut) c.seq,
    ];
    return own.isNotEmpty &&
        own.first == part.header.firstSeq &&
        own.last == part.header.lastSeq;
  }

  Future<ChangeFile?> _open(
    FolderIo io,
    String folder,
    String name,
    Uint8List? key,
    Directory scratch,
  ) async {
    _used.add(name);
    if (_read[name] case final read?) return read;
    final copy = File('${scratch.path}/$name.tmp');
    String? hash;
    try {
      final bytes = await io.read(folder, name);
      if (bytes == null) return null;
      hash = '${sha256.convert(bytes)}';
      if (_broken[name] == hash) return null;
      await scratch.create(recursive: true);
      await copy.writeAsBytes(bytes, flush: true);
      return _read[name] = readSealedPart(copy, key);
    } catch (e) {
      debugPrint('A sealed part couldn’t be read: $e');
      if (hash != null) _broken[name] = hash;
      return null;
    } finally {
      if (copy.existsSync()) await copy.delete();
    }
  }
}
