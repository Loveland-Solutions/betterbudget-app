// What a computer writes to the cloud folder for the other computers (ADR
// 0005, "Two computers: the way chosen, 2026-10-12", step 3): what it
// changed, row by row, in one file only that computer writes, as the phones
// do. A database encrypted with the ledger's key, written whole and in
// place, so the sync service sees one file with a new version. Every
// computer reads every other's file and never writes one that isn't its
// own.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqlite3/sqlite3.dart';

import '../domain/sync.dart';
import 'database.dart' show AppDatabase, ChangeRow;
import 'encryption.dart';
import 'folder_io.dart';

/// Not a ledger, so not the ledger's extension; not a phone's either.
const changeFileExtension = 'betterbudget-changes';

/// The name of the file the computer with id [computer] writes.
String changeFileName(String computer) =>
    'Computer $computer.$changeFileExtension';

bool isChangeFileName(String name) =>
    name.startsWith('Computer ') && name.endsWith('.$changeFileExtension');

/// The computer id a change file's name carries. A sync service's copy of
/// a file it saw written from two places at once ("Computer abc (1)…", as
/// Google Drive names one) carries the same computer's: the file's own
/// header says whose it is either way (#662).
String? computerOfChangeFile(String name) => isChangeFileName(name)
    ? name
          .substring(
            'Computer '.length,
            name.length - changeFileExtension.length - 1,
          )
          .replaceFirst(_syncCopySuffix, '')
    : null;

/// " (1)", " (2)": what a sync service adds to a copy's name.
final _syncCopySuffix = RegExp(r' \(\d+\)$');

/// What the writing computer says about itself and what it has applied.
class ChangeFileHeader {
  const ChangeFileHeader({
    required this.computer,
    required this.name,
    required this.ledger,
    required this.schema,
    required this.applied,
    this.firstSeq = 0,
    required this.lastSeq,
    required this.writtenAt,
    this.knowsCuts = true,
    this.digest,
  });

  final String computer;

  /// What the computer calls itself, for the screen.
  final String? name;

  /// Which ledger ([SyncKeys.ledger]) the changes are to, when known.
  final String? ledger;

  /// The tables' version the changes were written under.
  final int schema;

  /// For every computer the writer knows, the last change of that
  /// computer's it had applied when it wrote the file: what its own
  /// changes may rest on.
  final Map<String, int> applied;

  /// The first change the file holds (0 when none): what came before was
  /// dropped by the writer as no longer anyone's to take (a ledger taken
  /// whole from the folder, or compacted away).
  final int firstSeq;

  /// The writer's last change, in the file or compacted away.
  final int lastSeq;

  /// When, by the writer's clock: for the screen, and to tell a computer
  /// put away from one only idle ([awayAfter]; rewritten at least weekly).
  final DateTime writtenAt;

  /// Written by a build that compacts (ADR 0005 step 5) and so knows a cut
  /// when it is behind one. A file without it is from an older build, which
  /// would pass over what was cut: such a computer is never counted away.
  final bool knowsCuts;

  /// The writer's whole ledger as it was with exactly [applied] taken in
  /// (its digest, as a full copy carries). Two devices that have read the
  /// same changes must show the same (#865). Null from a build before it.
  final String? digest;

  /// Whether a member of [ledger] that has taken in [applied], on the same
  /// tables, holds something else than the writer does though the two have
  /// read exactly the same changes. False when it can't be told.
  bool holdsOther({
    required String? ledger,
    required int schema,
    required Map<String, int> applied,
    required String digest,
  }) =>
      this.digest != null &&
      this.digest != digest &&
      this.schema == schema &&
      (this.ledger == null || ledger == null || this.ledger == ledger) &&
      sameApplied(this.applied, applied);
}

/// Whether two members have taken in exactly the same changes: one never
/// heard of is one with nothing taken in.
bool sameApplied(Map<String, int> a, Map<String, int> b) =>
    {...a.keys, ...b.keys}.every((k) => (a[k] ?? 0) == (b[k] ?? 0));

/// One row's change as the file carries it: the key and the whole row
/// before and after, by column name.
class ChangeRecord {
  const ChangeRecord({
    required this.seq,
    required this.tbl,
    required this.pk,
    required this.op,
    required this.before,
    required this.after,
    required this.atMs,
  });

  final int seq;
  final String tbl;
  final Map<String, Object?> pk;

  /// `insert`, `update`, `delete`; `restore` or `erase` marks a whole
  /// ledger put in or cleared, with no row.
  final String op;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;
  final int atMs;

  /// A whole-ledger act, not a row's change.
  bool get isMarker => op == 'restore' || op == 'erase';

  /// An answer to a question about a thing both computers changed: the
  /// row as the other computer had it, and as chosen.
  bool get isResolve => op == 'resolve';

  /// What the writer had applied of the others from here on, not a row's
  /// change ([appliedMarkerOp]).
  bool get isApplied => op == appliedMarkerOp;

  /// What the person did in the changes before it (an erase, a restore,
  /// or the undo of one); null for any other change ([actOp]).
  PersonAct? get act => actOfNote(op, after);

  /// For [isApplied]: the vector.
  Map<String, int> get vector => {
    for (final e in (after ?? const {}).entries)
      if (e.value is int) e.key: e.value as int,
  };

  factory ChangeRecord.fromRow(ChangeRow r) => ChangeRecord(
    seq: r.seq,
    tbl: r.tbl,
    pk: _json(r.pk) ?? const {},
    op: r.op,
    before: _json(r.before),
    after: _json(r.after),
    atMs: r.atMs,
  );

  static Map<String, Object?>? _json(String? text) =>
      text == null ? null : (jsonDecode(text) as Map).cast<String, Object?>();
}

class ChangeFile {
  const ChangeFile(
    this.header,
    this.changes, {
    this.knewBefore,
    this.partial = false,
  });
  final ChangeFileHeader header;

  /// Oldest first.
  final List<ChangeRecord> changes;

  /// Only the first of the writer's changes after what is applied here
  /// ([part]): the rest rest on others' changes this member doesn't have
  /// yet. Its header still speaks for the whole file.
  final bool partial;

  /// What the writer had applied of the others when it made the first of
  /// [changes], from the last [ChangeRecord.isApplied] before them; null
  /// when the file has none there (a build before step 4's reviews).
  final Map<String, int>? knewBefore;

  /// For each of [changes], the last change of [computer]'s the writer had
  /// applied when it made it; null where the file doesn't say.
  List<int?> knewOf(String computer) {
    // Before the first one written down, unknown: equal values are trusted,
    // as a build before this did.
    int? knew = knewBefore == null ? null : (knewBefore![computer] ?? 0);
    return [
      for (final c in changes)
        if (c.isApplied) (knew = c.vector[computer] ?? 0) else knew,
    ];
  }

  /// For each of [changes], everything the writer had applied of the
  /// others when it made it; null where the file doesn't say.
  List<Map<String, int>?> knewAll() {
    var knew = knewBefore;
    return [
      for (final c in changes)
        if (c.isApplied) (knew = c.vector) else knew,
    ];
  }

  /// How many of [changes], from the first, a member [me] that has applied
  /// [applied] can take in: each rests only on other members' changes it
  /// has (#765). Where the file doesn't say what a change rested on, its
  /// header's vector stands in, as before change-by-change notes. Reading
  /// change by change, not by the header, is what keeps three members from
  /// waiting on each other for good: an away member finds the other two
  /// each holding the other's latest, and takes each one's older changes
  /// first.
  int readyFor(String me, Map<String, int> applied) {
    final knew = knewAll();
    final writer = header.computer;
    bool has(Map<String, int> vector) => vector.entries.every(
      (e) => e.key == me || e.key == writer || e.value <= (applied[e.key] ?? 0),
    );
    for (var i = 0; i < changes.length; i++) {
      if (!has(knew[i] ?? header.applied)) return i;
    }
    return changes.length;
  }

  /// The first [count] of [changes], as a file of their own ([partial]),
  /// knowing what the writer had applied before them.
  ChangeFile part(int count) => count >= changes.length
      ? this
      : ChangeFile(
          header,
          changes.sublist(0, count),
          knewBefore: knewBefore,
          partial: true,
        );

  /// The writer's changes after [seq], knowing what it had applied before
  /// them: what is left to take in once those up to [seq] are applied.
  ChangeFile after(int seq) {
    final i = changes.indexWhere((c) => c.seq > seq);
    if (i == 0) return this;
    final knew = knewAll();
    return ChangeFile(
      header,
      i < 0 ? const [] : changes.sublist(i),
      knewBefore: i < 0 ? knew.lastOrNull : knew[i - 1],
      partial: partial,
    );
  }

  /// What the writer had applied of [computer]'s when it made the last of
  /// [changes]: its header's, unless this is only a [part] of the file
  /// and the file says.
  int seenOf(String computer) {
    final whole = header.applied[computer] ?? 0;
    if (!partial || changes.isEmpty) return whole;
    return knewOf(computer).last ?? whole;
  }
}

/// A computer whose change file hasn't been written for this long is away:
/// it no longer holds the others' change files back from being compacted,
/// and when it comes back it takes the folder's ledger whole, which holds
/// everything it missed (ADR 0005 step 5). A computer that's in use writes
/// its file whenever it takes something in, so six weeks of silence is a
/// computer put away, not one that is only idle; 45 days leaves room for one
/// used once a month for the bills.
const awayAfter = Duration(days: 45);

/// How far computer [me] may cut its log (ADR 0005 step 5): to the last of
/// its changes that the folder's ledger holds ([folder], its vector) and
/// that every other computer of [ledger] seen in the last [awayAfter]
/// ([files], their headers) has applied. A new computer starts from the
/// folder's ledger, and one away longer takes it whole when it is back.
int compactionCut({
  required String me,
  required String? ledger,
  required Map<String, int> folder,
  required List<ChangeFileHeader> files,
  required DateTime now,
}) {
  var cut = folder[me] ?? 0;
  for (final h in files) {
    if (h.computer == me) continue;
    if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
    if (h.knowsCuts && now.difference(h.writtenAt) > awayAfter) continue;
    final had = h.applied[me] ?? 0;
    if (had < cut) cut = had;
  }
  return cut;
}

/// How large a computer's log may grow, in bytes of the rows it holds, before
/// it is cut without asking who has read it (#865), and what is left of it
/// then. Every save writes the whole log, twice.
const logCap = 512 * 1024;
const logKept = 256 * 1024;

/// How long the folder's ledger must have held a change before that ledger
/// alone is trusted with it: another computer's older copy of the ledger may
/// still be on its way up and land over it.
const settleAfter = Duration(days: 1);

/// A computer whose file was written this lately is in use, and a log is not
/// cut past what it has read whatever its size: two in use whose folder isn't
/// syncing would each cut what the other needs. One that is open writes its
/// file at least weekly.
const inUse = Duration(days: 8);

/// How far computer [me] may cut a log over [logCap] (#865): to [settled],
/// and no further than what every computer in use has read. A phone set up
/// again, one lost, or a file nobody can open holds it back for days, not
/// for good, since a computer behind the cut takes the folder's ledger, with
/// its own changes made on it.
///
/// One kind holds it however long it is silent: a computer on a build that would pass over a cut
/// unseen (before 0.109.0), and whose tables are not older than the folder's
/// ledger's ([folderSchema]). One whose tables are older stops at that ledger
/// until it is updated, and then knows a cut.
int settledCut({
  required String me,
  required String? ledger,
  required int settled,
  required int folderSchema,
  required List<ChangeFileHeader> files,
  required DateTime now,
}) {
  var cut = settled;
  for (final h in files) {
    if (h.computer == me) continue;
    // Either way: a clock set far ahead is not one in use for years.
    final lately = now.difference(h.writtenAt).abs() <= inUse;
    final wouldMiss = !h.knowsCuts && h.schema >= folderSchema;
    if (!lately && !wouldMiss) continue;
    if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
    final had = h.applied[me] ?? 0;
    if (had < cut) cut = had;
  }
  return cut;
}

/// The last of a computer's own changes that the folder's ledger has held for
/// [settleAfter] ([seq]), and the one being timed: the folder's ledger has
/// held [next] at every look since [since]. One at a time, so a change made
/// while an earlier one is being timed takes up to two days.
class Settled {
  const Settled({this.seq = 0, this.next = 0, this.since});
  final int seq;
  final int next;
  final DateTime? since;

  /// After a look at [now] that found the folder's ledger holding this
  /// computer's changes up to [held]. This one itself when nothing moved.
  Settled seen(int held, DateTime now) {
    final since = this.since;
    // An older ledger was put back over it: only what that holds counts.
    if (held < seq) return Settled(seq: held, next: held, since: now);
    // Nothing timed yet, or the clock was set back.
    if (since == null || now.isBefore(since)) {
      return Settled(seq: seq, next: held, since: now);
    }
    final all = held < next ? held : next;
    if (now.difference(since) >= settleAfter) {
      // Nothing new to time: the same again, so nothing is written down.
      if (all == seq && held == next) return this;
      return Settled(seq: all, next: held, since: now);
    }
    return all == next ? this : Settled(seq: seq, next: all, since: since);
  }

  Map<String, Object?> toJson() => {
    'seq': seq,
    'next': next,
    'since': ?since?.toIso8601String(),
  };

  static Settled fromJson(Object? saved) => switch (saved) {
    {'seq': final int seq, 'next': final int next, 'since': final String at}
        when DateTime.tryParse(at) != null =>
      Settled(seq: seq, next: next, since: DateTime.parse(at)),
    _ => const Settled(),
  };
}

/// The first change a file of [rows] holds, for its header: the row after
/// the cut when the log was compacted (its first row only says where it
/// was cut, [cutOfNote]); 0 when none.
int firstSeqOf(List<ChangeRow> rows) {
  if (rows.isEmpty) return 0;
  final cut = cutOfNote(rows.first.op, rows.first.before);
  return cut != null ? cut + 1 : rows.first.seq;
}

/// Writes [rows] with [header] to [target], whole: made beside the app's
/// own files in [scratch], then written over [target] in place (or made,
/// the first time), so a sync service sees one file with a new version. A
/// null [key] writes it plain (tests).
/// Gives back the bytes written.
Future<Uint8List> writeChangeFile(
  FolderIo io,
  String folder,
  String name,
  Uint8List? key,
  ChangeFileHeader header,
  List<ChangeRow> rows, {
  required Directory scratch,
}) async {
  await scratch.create(recursive: true);
  final made = File('${scratch.path}/$name.tmp');
  if (made.existsSync()) await made.delete();
  final db = sqlite3.open(made.path);
  try {
    if (key != null) applyCipherKey(db, key);
    withoutKeyInErrors(() {
      db.execute(
        'CREATE TABLE computer (id TEXT NOT NULL, name TEXT, ledger TEXT, '
        'schema INTEGER NOT NULL, applied TEXT NOT NULL, '
        'first_seq INTEGER NOT NULL, last_seq INTEGER NOT NULL, '
        'written_at TEXT NOT NULL, notes_applied INTEGER NOT NULL, '
        'knows_cuts INTEGER NOT NULL, digest TEXT)',
      );
      db.execute(
        'CREATE TABLE changes (seq INTEGER PRIMARY KEY, tbl TEXT NOT NULL, '
        'pk TEXT NOT NULL, op TEXT NOT NULL, before TEXT, after TEXT, '
        'at_ms INTEGER NOT NULL, with_schema INTEGER NOT NULL)',
      );
      db.execute('BEGIN');
      db.execute(
        'INSERT INTO computer VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          header.computer,
          header.name,
          header.ledger,
          header.schema,
          encodeApplied(header.applied),
          firstSeqOf(rows),
          header.lastSeq,
          header.writtenAt.toIso8601String(),
          // Its log writes down what it applied ([appliedMarkerOp]): no note
          // before a change means nothing applied, not "unknown".
          1,
          // It knows a cut (step 5).
          1,
          header.digest,
        ],
      );
      final insert = db.prepare(
        'INSERT INTO changes VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      );
      try {
        for (final r in rows) {
          insert.execute([
            r.seq,
            r.tbl,
            r.pk,
            r.op,
            r.before,
            r.after,
            r.atMs,
            r.withSchema,
          ]);
        }
      } finally {
        insert.close();
      }
      db.execute('COMMIT');
    });
  } finally {
    db.close();
  }
  try {
    final bytes = await made.readAsBytes();
    await io.write(folder, name, bytes);
    return bytes;
  } finally {
    if (made.existsSync()) await made.delete();
  }
}

/// Reads a computer's change file: its header and the changes after
/// [afterSeq]. Throws when [key] doesn't open it or it isn't one
/// (half-arrived, or another ledger's).
ChangeFile readChangeFile(File file, Uint8List? key, {int afterSeq = 0}) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    return withoutKeyInErrors(() {
      final c = db.select('SELECT * FROM computer').single;
      final header = ChangeFileHeader(
        computer: c['id'] as String,
        name: c['name'] as String?,
        ledger: c['ledger'] as String?,
        schema: c['schema'] as int,
        applied: parseApplied(c['applied'] as String?),
        firstSeq: c['first_seq'] as int,
        lastSeq: c['last_seq'] as int,
        writtenAt:
            DateTime.tryParse(c['written_at'] as String) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        knowsCuts: c.containsKey('knows_cuts') && c['knows_cuts'] == 1,
        digest: c.containsKey('digest') ? c['digest'] as String? : null,
      );
      final changes = [
        for (final r in db.select(
          'SELECT * FROM changes WHERE seq > ? ORDER BY seq',
          [afterSeq],
        ))
          ChangeRecord(
            seq: r['seq'] as int,
            tbl: r['tbl'] as String,
            pk: ChangeRecord._json(r['pk'] as String?) ?? const {},
            op: r['op'] as String,
            before: ChangeRecord._json(r['before'] as String?),
            after: ChangeRecord._json(r['after'] as String?),
            atMs: r['at_ms'] as int,
          ),
      ];
      final before = db.select(
        'SELECT after FROM changes WHERE op = ? AND seq <= ? '
        'ORDER BY seq DESC LIMIT 1',
        [appliedMarkerOp, afterSeq],
      );
      Map<String, int>? knewBefore;
      final notes = c.containsKey('notes_applied') && c['notes_applied'] == 1;
      if (before.isNotEmpty) {
        knewBefore = ChangeRecord(
          seq: 0,
          tbl: '',
          pk: const {},
          op: appliedMarkerOp,
          before: null,
          after: ChangeRecord._json(before.single['after'] as String?),
          atMs: 0,
        ).vector;
      } else if (notes) {
        knewBefore = const {};
      }
      return ChangeFile(header, changes, knewBefore: knewBefore);
    });
  } finally {
    db.close();
  }
}

/// A change file as it was read, with the changes after [after] in it.
typedef ChangeFileRead = ({ChangeFile file, int after});

/// Every other computer's change file in [folder] that [key] opens, read
/// from a copy in [scratch] so nothing is opened inside the folder a sync
/// app is watching. [afterSeq] says, by computer, what is already applied.
/// A file that can't be read (still arriving) is named in [unreadable] and
/// left for the next look. [seen] keeps what was read from one look to the
/// next, so a file is copied again only once it has changed.
Future<List<ChangeFile>> readChangeFiles(
  FolderIo io,
  String folder,
  Uint8List? key, {
  required Directory scratch,
  required String butComputer,
  required Map<String, int> afterSeq,
  List<String>? unreadable,
  String? ledger,
  FolderFiles<ChangeFileRead>? seen,
}) async {
  seen ??= FolderFiles<ChangeFileRead>();
  // One file a computer: a sync service's copy of one ("Computer abc (1)…")
  // is the same computer's, never a new one read from its start (#662). Of
  // two, the one of this [ledger], then the one further along, then the one
  // under its own name.
  final found = <String, ChangeFile>{};
  final ownName = <String, bool>{};
  final failed = <String>{};
  final names = [
    for (final n in await io.names(folder))
      if (isChangeFileName(n)) n,
  ]..sort();
  seen.sweep(scratch, names);
  for (final name in names) {
    final computer = computerOfChangeFile(name);
    if (computer == null || computer == butComputer) continue;
    try {
      final read = await seen.read(
        io,
        folder,
        name,
        scratch: scratch,
        decode: (copy) {
          var after = afterSeq[computer] ?? 0;
          var f = readChangeFile(copy, key, afterSeq: after);
          // Whose it is, by its own header: read again from where that
          // computer's changes are applied up to, when the name said
          // otherwise.
          final whose = f.header.computer;
          if (whose != computer && whose != butComputer) {
            after = afterSeq[whose] ?? 0;
            f = readChangeFile(copy, key, afterSeq: after);
          }
          return (file: f, after: after);
        },
        // Read from further along than is wanted now (an older ledger was
        // put back): the changes before that are needed again.
        stillGood: (kept) =>
            kept.file.header.computer == butComputer ||
            kept.after <= (afterSeq[kept.file.header.computer] ?? 0),
      );
      if (read == null) continue;
      final whose = read.file.header.computer;
      if (whose == butComputer) continue;
      final f = read.file.after(afterSeq[whose] ?? 0);
      final mine = name == changeFileName(whose);
      final other = found[whose];
      if (other == null || _before(f, mine, other, ownName[whose]!, ledger)) {
        found[whose] = f;
        ownName[whose] = mine;
      }
    } catch (e) {
      debugPrint('A computer’s change file couldn’t be read: $e');
      failed.add(computer);
    }
  }
  // Unreadable only when no file of that computer's could be read: a copy
  // that never will (cut short) doesn't hold the look up for good.
  unreadable?.addAll(failed.where((c) => !found.containsKey(c)));
  return [...found.values];
}

/// Whether [a] (under its computer's own name: [aOwn]) is read rather
/// than [b]: of this [ledger] first, then further along, then written
/// later, then the one under the computer's own name.
bool _before(ChangeFile a, bool aOwn, ChangeFile b, bool bOwn, String? ledger) {
  if (ledger != null) {
    final aHere = a.header.ledger == null || a.header.ledger == ledger;
    final bHere = b.header.ledger == null || b.header.ledger == ledger;
    if (aHere != bHere) return aHere;
  }
  if (a.header.lastSeq != b.header.lastSeq) {
    return a.header.lastSeq > b.header.lastSeq;
  }
  if (a.header.writtenAt != b.header.writtenAt) {
    return a.header.writtenAt.isAfter(b.header.writtenAt);
  }
  return aOwn && !bOwn;
}

/// Makes the changes in [files] on [ledger], a copy of a whole ledger, one
/// after another as they were made: a copy to restore from, not one to go on
/// with, so a row changed two ways is as the later one left it.
void makeChangesOn(File ledger, Uint8List? key, List<ChangeFile> files) {
  final changes = [for (final f in files) ...f.changes]
    ..sort((a, b) {
      final at = a.atMs.compareTo(b.atMs);
      return at != 0 ? at : a.seq.compareTo(b.seq);
    });
  final db = sqlite3.open(ledger.path);
  try {
    if (key != null) applyCipherKey(db, key);
    withoutKeyInErrors(() {
      db.execute('PRAGMA journal_mode = DELETE');
      db.execute('PRAGMA foreign_keys = OFF');
      db.execute('BEGIN');
      final tables = {
        for (final r in db.select(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ))
          r['name'] as String,
      };
      final columnsOf = <String, Set<String>>{};
      for (final c in changes) {
        if (c.isMarker || c.isApplied || c.act != null) continue;
        if (!tables.contains(c.tbl) || c.pk.isEmpty) continue;
        final columns = columnsOf[c.tbl] ??= {
          for (final r in db.select('PRAGMA table_info("${c.tbl}")'))
            r['name'] as String,
        };
        if (!c.pk.keys.every(columns.contains)) continue;
        db.execute(
          'DELETE FROM "${c.tbl}" WHERE '
          '${[for (final k in c.pk.keys) '"$k" IS ?'].join(' AND ')}',
          [...c.pk.values],
        );
        final row = {
          for (final e in (c.after ?? const <String, Object?>{}).entries)
            if (columns.contains(e.key)) e.key: e.value,
        };
        if (row.isEmpty) continue;
        db.execute(
          'INSERT OR REPLACE INTO "${c.tbl}" '
          '(${[for (final k in row.keys) '"$k"'].join(', ')}) '
          'VALUES (${List.filled(row.length, '?').join(', ')})',
          [...row.values],
        );
      }
      // Restore from… refuses a copy whose rows don't go together.
      if (db.select('PRAGMA foreign_key_check').isNotEmpty ||
          db.select(AppDatabase.unbalancedSql).isNotEmpty) {
        throw StateError('The changes don’t go together on that ledger');
      }
      db.execute('COMMIT');
    });
  } finally {
    db.close();
  }
}
