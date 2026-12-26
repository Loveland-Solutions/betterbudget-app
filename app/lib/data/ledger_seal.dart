// A digest of everything a ledger holds, and a look at a ledger file that
// isn't the one the app works in (ADR 0005, "Never write blind"). The digest
// says whether two ledgers hold the same thing, and whether one was changed
// since it was sealed, without a clock.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import '../domain/combine.dart' show LedgerRows, viewOnlySettings;
import '../domain/sync.dart';
import 'encryption.dart';

/// Every row of every table in what [select] reads, but for the `sync.*`
/// preferences, the change log, and when each row was written
/// (`created_at`, `updated_at`), as one digest. Two computers that each
/// made the same row from the same fact (a payday, a phone's entry: one id,
/// [sharedRowId]) wrote it at different moments, and are still holding the
/// same ledger; a person's change always changes something else too. Rows and columns are put in a fixed order
/// first, so two files holding the same rows give the same digest however
/// each was made (an upgraded file's columns are in another order than a new
/// one's).
///
/// `shared` is the same without the settings each device keeps its own of
/// ([viewOnlySettings]): what two devices that have read the same changes must
/// agree on (#865).
Future<({String digest, String shared})> ledgerDigests(
  Future<List<Map<String, Object?>>> Function(String sql) select,
) async {
  final tables = await ledgerTables(select);
  final out = _Collected(), outShared = _Collected();
  final input = sha256.startChunkedConversion(out);
  final shared = sha256.startChunkedConversion(outShared);
  for (final table in tables) {
    final rows = await select(
      table == 'preferences'
          ? "SELECT * FROM preferences WHERE key NOT LIKE '${SyncKeys.prefix}%'"
          : 'SELECT * FROM "$table"',
    );
    final lines = [
      for (final row in rows)
        jsonEncode([
          for (final column in row.keys.toList()..sort())
            if (!_whenWritten.contains(column)) ...[
              column,
              switch (row[column]) {
                final Uint8List bytes => {'blob': base64Encode(bytes)},
                final value => value,
              },
            ],
        ]),
    ]..sort();
    input.add(utf8.encode('$table ${lines.length}\n'));
    for (final line in lines) {
      final bytes = utf8.encode('$line\n');
      input.add(bytes);
      if (table != 'preferences') shared.add(bytes);
    }
    if (table != 'preferences') continue;
    for (final line in lines) {
      final columns = jsonDecode(line) as List;
      final key = columns[columns.indexOf('key') + 1];
      if (!viewOnlySettings.contains(key)) shared.add(utf8.encode('$line\n'));
    }
  }
  input.close();
  shared.close();
  return (digest: '${out.value}', shared: '${outShared.value}');
}

/// The columns that say when a row was written here, or by whom (`made_how`,
/// `made_on`: one bank row imported on two computers is one row, said to
/// be made on each), no part of what a ledger holds.
const _whenWritten = {'created_at', 'updated_at', 'made_how', 'made_on'};

/// Every row of every table in what [select] reads, as [combine] compares
/// them (ADR 0005, "Combine").
Future<LedgerRows> ledgerRows(
  Future<List<Map<String, Object?>>> Function(String sql) select,
) async => {
  for (final t in await ledgerTables(select))
    t: await select('SELECT * FROM "$t"'),
};

/// The tables that are the ledger, by name: every table in the file but
/// SQLite's own and this computer's change log ([changeLogTable]), which is
/// its own and would make two ledgers holding the same rows read as two.
Future<List<String>> ledgerTables(
  Future<List<Map<String, Object?>>> Function(String sql) select,
) async => [
  for (final r in await select(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' AND name <> '$changeLogTable' ORDER BY name",
  ))
    r['name'] as String,
];

/// Takes the change log out of [file], a copy of the ledger made for a shared
/// folder, and the room it took. Its rows, and so its digest and seal, stay.
/// The numbers of the log's changes go on from where they were.
Future<void> dropChangeLog(File file, Uint8List? key) async {
  final less = File('${file.path}.less.tmp');
  if (less.existsSync()) await less.delete();
  try {
    final db = sqlite3.open(file.path);
    try {
      if (key != null) applyCipherKey(db, key);
      withoutKeyInErrors(() {
        // A copy nobody else has yet: cut short, it is made again. So nothing
        // is written to be able to go back, and what's left is written once.
        db.execute('PRAGMA journal_mode = OFF');
        db.execute('DELETE FROM $changeLogTable');
        db.execute('VACUUM INTO ?', [less.path]);
      });
    } finally {
      db.close();
    }
    await file.delete();
    await less.rename(file.path);
  } finally {
    if (less.existsSync()) await less.delete();
  }
}

/// The rows of [file], a whole ledger that isn't the one the app works in,
/// read without changing it. A null [key] reads it plain (tests).
Future<LedgerRows> readLedgerRows(File file, Uint8List? key) async {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    return await ledgerRows(
      (sql) async => withoutKeyInErrors(
        () => [for (final row in db.select(sql)) Map.of(row)],
      ),
    );
  } finally {
    db.close();
  }
}

class _Collected implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// What a ledger file other than the app's own was found to hold.
class LedgerLook {
  const LedgerLook({
    required this.schemaVersion,
    required this.digest,
    required this.shared,
    required this.seal,
    required this.computers,
    required this.savedBy,
    required this.savedAt,
    this.applied = const {},
    this.ledger,
    this.whole,
  });

  /// [SyncKeys.whole], when the file was written whole by the older look.
  final String? whole;

  /// For every computer, the last of its changes this ledger holds
  /// ([SyncKeys.applied]); empty for a ledger written by a build before
  /// change files.
  final Map<String, int> applied;

  /// Which ledger it is ([SyncKeys.ledger]), when it says.
  final String? ledger;

  /// The version of the app's tables it was saved with.
  final int schemaVersion;

  /// [ledgerDigests] of what it holds now.
  final String digest;
  final String shared;

  /// The digest it was sealed with, if a build that seals wrote it.
  final String? seal;
  final SyncComputers computers;

  /// The computer that wrote it last, by id, and when by that computer's
  /// clock: for saying so on screen only.
  final String? savedBy;
  final DateTime? savedAt;

  /// It holds exactly what the computer that sealed it wrote.
  bool get sealed => seal == digest;

  /// What the computer that wrote it last calls itself.
  String? get savedByName => savedBy == null ? null : computers.names[savedBy];
}

/// Reads [file], a whole ledger, without changing it. A null [key] reads it
/// plain (tests). Throws when [key] doesn't open it or it isn't a ledger:
/// still arriving, or another ledger's.
Future<LedgerLook> lookAtLedger(File file, Uint8List? key) async {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    final version = withoutKeyInErrors(
      () => db.select('PRAGMA user_version').first.values.first as int,
    );
    final (:digest, :shared) = await ledgerDigests(
      (sql) async => withoutKeyInErrors(
        () => [for (final row in db.select(sql)) Map.of(row)],
      ),
    );
    final prefs = withoutKeyInErrors(
      () => {
        for (final row in db.select(
          "SELECT key, value FROM preferences "
          "WHERE key LIKE '${SyncKeys.prefix}%'",
        ))
          row['key'] as String: row['value'] as String,
      },
    );
    final saved = parseSaved(prefs[SyncKeys.saved]);
    return LedgerLook(
      schemaVersion: version,
      digest: digest,
      shared: shared,
      seal: prefs[SyncKeys.seal],
      computers: SyncComputers.parse(prefs[SyncKeys.computers]),
      savedBy: saved.by,
      savedAt: saved.at,
      applied: parseApplied(prefs[SyncKeys.applied]),
      ledger: prefs[SyncKeys.ledger],
      whole: prefs[SyncKeys.whole],
    );
  } finally {
    db.close();
  }
}
