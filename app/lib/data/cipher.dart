// The data key put to a SQLite3 Multiple Ciphers connection (ADR 0001),
// with nothing from Flutter, so a plain Dart program can open the app's
// files too (tool/betterbudget.dart, #801). encryption.dart exports this.
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import 'recovery_key.dart';

/// A SQLite error with its statement and arguments left out: those can
/// carry the key (`PRAGMA key`, `ATTACH … KEY ?`), and errors get logged.
class CipherException implements Exception {
  CipherException(this.message, {this.uncheckedCopyOf, this.code});

  /// Technical, in English: shown only after a plain-language lead-in.
  final String message;

  /// Set when the encrypted copy of this file (its name) failed the check
  /// after converting, so the UI can say so in the user's language.
  final String? uncheckedCopyOf;

  /// SQLite's own (extended) result code, when it was SQLite that failed.
  final int? code;

  /// The file itself is at fault, not the moment: cut short, not a database,
  /// or under another key. The same bytes fail the same way again.
  bool get notADatabase => switch (code) {
    final code? => const {11, 26}.contains(code & 0xff),
    null => false,
  };
  @override
  String toString() => message;
}

/// Runs [body], turning a SQLite error into a [CipherException] that names
/// only the error, never the statement.
T withoutKeyInErrors<T>(T Function() body) {
  try {
    return body();
  } on SqliteException catch (e) {
    throw CipherException(
      'SQLite error ${e.extendedResultCode}: ${e.message}',
      code: e.extendedResultCode,
    );
  }
}

/// Sets the pragmas that make a connection read and write SQLCipher v4,
/// with the raw 256-bit key (no passphrase stretching on open). The raw-key
/// literal must be wrapped in a quoted string for `PRAGMA key` — SQLite's
/// pragma grammar takes a name, number or string, never a bare blob
/// literal, so `PRAGMA key = x'...'` is a syntax error; `PRAGMA key =
/// "x'...'"` is how SQLCipher recognizes a raw (unstretched) key (verified
/// against the linked SQLite3 Multiple Ciphers build).
void applyCipherKey(CommonDatabase db, Uint8List key) => withoutKeyInErrors(() {
  db.execute("PRAGMA cipher = 'sqlcipher'");
  db.execute('PRAGMA legacy = 4');
  db.execute('PRAGMA key = "${rawKeyLiteral(key)}"');
});
