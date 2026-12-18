// Changes a program on this computer asks the open app to make (#801, the
// owner's pick of 2026-12-18): the program writes one file into the
// Programs folder beside the ledger, and the app takes it in through the
// same code its own buttons use, as one change with Undo. The file is a
// database encrypted with the ledger's key, as a phone's is, so only a
// program that has the recovery key can write one the app will open. The
// app answers with a small plain file beside it, which says whether the
// changes went in and, if not, which one and why: never an amount or a
// name.
//
// Nothing here uses Flutter, so tool/betterbudget.dart writes the same
// files the app reads.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import 'cipher.dart';

/// The folder in the app's own folder that programs write into.
const programsFolderName = 'Programs';

/// A program's request: `<anything>.betterbudget-changes`.
const programRequestExtension = 'betterbudget-changes';

/// The app's answer to `<name>.betterbudget-changes`:
/// `<name>.betterbudget-result`, plain JSON.
const programResultExtension = 'betterbudget-result';

/// A request the app is taking in: renamed so before any change is made,
/// so a program can't take it back halfway and the app, closed halfway,
/// knows at its next start that some of it may be in.
const programTakingExtension = 'betterbudget-taking';

/// What the request's JSON says it is: a newer form than this app reads
/// is answered, not guessed at.
const programRequestVersion = 1;

bool isProgramRequestName(String name) =>
    name.endsWith('.$programRequestExtension') && !name.startsWith('.');

/// The answer's file for [request], whether it's waiting or being taken.
File programResultFor(File request) {
  final path = request.path;
  for (final ext in [programRequestExtension, programTakingExtension]) {
    if (path.endsWith('.$ext')) {
      return File(
        '${path.substring(0, path.length - ext.length)}$programResultExtension',
      );
    }
  }
  return File('$path.$programResultExtension');
}

/// Claims [request] for the app; throws a [FileSystemException] when it's
/// gone (the program took it back).
File claimProgramRequest(File request) => request.renameSync(
  '${request.path.substring(0, request.path.length - programRequestExtension.length)}'
  '$programTakingExtension',
);

/// Requests the app was taking in when it closed.
List<File> leftoverProgramClaims(Directory folder) => !folder.existsSync()
    ? const []
    : [
        for (final e in folder.listSync())
          if (e is File && _name(e).endsWith('.$programTakingExtension')) e,
      ];

/// A request's name nobody else will pick: the time and a random part.
String newProgramRequestName(DateTime now) {
  final r = Random.secure();
  final tail = [for (var i = 0; i < 6; i++) r.nextInt(36).toRadixString(36)]
      .join();
  final stamp = now.toUtc().toIso8601String().replaceAll(RegExp(r'[^0-9]'), '');
  return '${stamp.substring(0, 14)}-$tail.$programRequestExtension';
}

/// Writes [json] to [file], encrypted with [key] (null: plain, for tests),
/// beside its name first and then over it, so the app never reads half.
void writeProgramRequest(File file, Uint8List? key, String json) {
  final arriving = File('${file.parent.path}/.${_name(file)}.tmp');
  if (arriving.existsSync()) arriving.deleteSync();
  final db = sqlite3.open(arriving.path);
  try {
    if (key != null) applyCipherKey(db, key);
    withoutKeyInErrors(() {
      db.execute('CREATE TABLE request (json TEXT NOT NULL)');
      db.execute('INSERT INTO request (json) VALUES (?)', [json]);
    });
  } finally {
    db.close();
  }
  arriving.renameSync(file.path);
}

/// The JSON in [file], opened with [key]. Throws a [CipherException] when
/// the key doesn't open it, or it isn't whole.
String readProgramRequest(File file, Uint8List? key) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    return withoutKeyInErrors(
      () => db.select('SELECT json FROM request').first['json'] as String,
    );
  } finally {
    db.close();
  }
}

/// What the app says about one request.
class ProgramResult {
  const ProgramResult.done({this.request}) : change = null, reason = null;
  const ProgramResult.failed(this.reason, {this.change, this.request});

  /// The request's own `id`, when it gave one.
  final String? request;

  /// Which change didn't go in, counted from 1; null when it's about the
  /// whole file.
  final int? change;

  /// Why, in English, for the program: never an amount or a name.
  final String? reason;

  bool get done => reason == null;

  Map<String, Object?> toJson() => {
    'status': done ? 'done' : 'failed',
    'request': ?request,
    'change': ?change,
    'reason': ?reason,
  };

  static ProgramResult? fromJson(String text) {
    try {
      final j = (jsonDecode(text) as Map).cast<String, Object?>();
      final request = j['request'] as String?;
      return j['status'] == 'done'
          ? ProgramResult.done(request: request)
          : ProgramResult.failed(
              '${j['reason'] ?? 'unknown'}',
              change: j['change'] as int?,
              request: request,
            );
    } catch (_) {
      return null;
    }
  }
}

/// Writes [result] beside [request], whole, and takes the request away.
void answerProgramRequest(File request, ProgramResult result) {
  final answer = programResultFor(request);
  final arriving = File('${answer.parent.path}/.${_name(answer)}.tmp');
  arriving.writeAsStringSync(jsonEncode(result.toJson()));
  arriving.renameSync(answer.path);
  if (request.existsSync()) request.deleteSync();
}

/// The requests waiting in [folder], oldest name first (names start with
/// the time they were made).
List<File> waitingProgramRequests(Directory folder) {
  if (!folder.existsSync()) return const [];
  final found = [
    for (final e in folder.listSync())
      if (e is File && isProgramRequestName(_name(e))) e,
  ]..sort((a, b) => _name(a).compareTo(_name(b)));
  return found;
}

String _name(File f) => f.uri.pathSegments.last;
