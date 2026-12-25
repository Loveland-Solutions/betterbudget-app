// A program on this computer reading the ledger and asking the open app to
// change it (#801). Run from app/:
//
//   dart run tool/betterbudget.dart <command> [options]
//
// Commands:
//   categories            the open ledger's categories, with their ids and
//                         plans, as JSON
//   accounts              its bank accounts, as JSON
//   sql "<SELECT …>"      any read of the ledger, as JSON rows
//   send <request.json>   the changes in that file, to the open app; waits
//                         for its answer and prints it
//   history <folder>      what the change files in the shared folder hold, by
//                         device, and what keeps the largest one's old changes
//                         from being cleared (#865): counts, sizes and days,
//                         never a row's contents
//
// Options:
//   --key-file <path>     a file holding the recovery key; without it, the
//                         key is asked for and not shown as it's typed
//   --folder <path>       the app's own folder (the one Ledger.betterbudget
//                         is in); the Mac App Store app's by default
//   --wait <seconds>      how long send waits for the answer (30)
//
// Reads open a copy of the ledger, made in a folder of the system's
// temporary files and deleted afterwards, so the app's own file is never
// opened here. The key is held only while this runs: nothing here writes it
// anywhere. What a request holds is in docs/programs.md. The app takes a
// request in only while Settings' "Take in changes from programs on this
// computer" is on.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:betterbudget/data/cipher.dart';
import 'package:betterbudget/data/program_inbox.dart';
import 'package:betterbudget/data/recovery_key.dart';
import 'package:sqlite3/sqlite3.dart';

Future<void> main(List<String> args) async {
  final options = <String, String>{};
  final words = <String>[];
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a.startsWith('--') && i + 1 < args.length) {
      options[a.substring(2)] = args[++i];
    } else {
      words.add(a);
    }
  }
  if (words.isEmpty) {
    _fail(
      'Say what to do: categories, accounts, sql "<SELECT …>", send '
      '<request.json>, or history <shared folder>.',
    );
  }
  if (words case ['history', final shared]) {
    _history(Directory(shared), _dataKey(options['key-file']));
    return;
  }
  final folder = Directory(options['folder'] ?? _macAppFolder());
  if (!File('${folder.path}/Ledger.betterbudget').existsSync()) {
    _fail('No ledger in ${folder.path}: give the app\'s folder with --folder.');
  }
  final key = _dataKey(options['key-file']);
  switch (words.first) {
    case 'categories':
      _print(_read(folder, key, _categoriesSql));
    case 'accounts':
      _print(_read(folder, key, _accountsSql));
    case 'sql' when words.length == 2:
      _print(_read(folder, key, words[1]));
    case 'send' when words.length == 2:
      exit(await _send(folder, key, File(words[1]), options['wait']));
    default:
      _fail('Not a command: ${words.join(' ')}');
  }
}

/// Where the Mac App Store app keeps its files.
String _macAppFolder() =>
    '${Platform.environment['HOME']}/Library/Containers/'
    'com.lovelandsolutions.betterbudget/Data/Library/Application Support/'
    'com.lovelandsolutions.betterbudget';

Uint8List _dataKey(String? keyFile) {
  String typed;
  if (keyFile != null) {
    typed = File(keyFile).readAsStringSync();
  } else {
    if (!stdin.hasTerminal) {
      _fail('Give the recovery key in a file with --key-file.');
    }
    stderr.write('Recovery key: ');
    stdin.echoMode = false;
    try {
      typed = stdin.readLineSync() ?? '';
    } finally {
      stdin.echoMode = true;
      stderr.writeln();
    }
  }
  final key = RecoveryKey.parse(typed);
  if (key == null) {
    _fail(RecoveryKey.problem(typed) ?? 'That isn\'t a recovery key.');
  }
  return deriveDataKey(key);
}

/// [sql]'s rows from a copy of the ledger, opened read-only.
List<Map<String, Object?>> _read(Directory folder, Uint8List key, String sql) {
  String? problem;
  final rows = <Map<String, Object?>>[];
  final scratch = Directory.systemTemp.createTempSync('betterbudget-read-');
  try {
    // Only its owner can open the copy.
    Process.runSync('chmod', ['700', scratch.path]);
    for (final end in ['', '-wal', '-shm']) {
      final f = File('${folder.path}/Ledger.betterbudget$end');
      if (f.existsSync()) f.copySync('${scratch.path}/Ledger.betterbudget$end');
    }
    final db = sqlite3.open('${scratch.path}/Ledger.betterbudget');
    try {
      applyCipherKey(db, key);
      withoutKeyInErrors(() {
        db.execute('PRAGMA query_only = 1');
        rows.addAll([for (final r in db.select(sql)) Map.of(r)]);
      });
    } on CipherException catch (e) {
      problem =
          'The ledger didn\'t open with that key, or the SQL is wrong ($e).';
    } finally {
      db.close();
    }
  } finally {
    // Gone before anything else happens, a wrong key too.
    scratch.deleteSync(recursive: true);
  }
  if (problem != null) _fail(problem);
  return rows;
}

Future<int> _send(
  Directory folder,
  Uint8List key,
  File request,
  String? wait,
) async {
  final text = request.readAsStringSync();
  try {
    jsonDecode(text);
  } catch (e) {
    _fail('${request.path} isn\'t JSON: $e');
  }
  // The key opens the ledger, or the app would only say so on its screen.
  _read(folder, key, 'SELECT 1');
  final inbox = Directory('${folder.path}/$programsFolderName');
  if (!inbox.existsSync()) {
    _fail(
      'There\'s no Programs folder yet: in BetterBudget\'s Settings, turn '
      'on "Take in changes from programs on this computer".',
    );
  }
  final file = File('${inbox.path}/${newProgramRequestName(DateTime.now())}');
  writeProgramRequest(file, key, text);
  final answer = programResultFor(file);
  final until = DateTime.now().add(
    Duration(seconds: int.tryParse(wait ?? '') ?? 30),
  );
  var claimed = false;
  while (true) {
    if (answer.existsSync()) {
      final result = ProgramResult.fromJson(answer.readAsStringSync());
      answer.deleteSync();
      _print(result?.toJson() ?? {'status': 'unreadable answer'});
      return result?.done ?? false ? 0 : 1;
    }
    if (!claimed && DateTime.now().isAfter(until)) {
      // Taken back, unless the app has it already: then its answer comes.
      try {
        file.renameSync(
          '${file.parent.path}/.withdrawn-${file.uri.pathSegments.last}',
        );
        File('${file.parent.path}/.withdrawn-${file.uri.pathSegments.last}')
            .deleteSync();
        stderr.writeln(
          'No answer: is BetterBudget open, with "Take in changes from '
          'programs on this computer" on in Settings? The request was taken '
          'back, so nothing changed.',
        );
        return 2;
      } on FileSystemException {
        claimed = true;
        stderr.writeln(
          'BetterBudget is taking the request in; waiting for '
          'its answer.',
        );
      }
    }
    if (claimed &&
        DateTime.now().isAfter(until.add(const Duration(minutes: 10)))) {
      stderr.writeln(
        'BetterBudget took the request in but hasn\'t answered: some of it '
        'may be in. Read the ledger before sending it again.',
      );
      return 2;
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

/// Reads every change file in [shared] from a copy, and prints who wrote each,
/// how far it has read the others, and what the largest holds. Nothing in
/// [shared] is written, and no row's contents are read out.
void _history(Directory shared, Uint8List key) {
  if (!shared.existsSync()) _fail('No folder ${shared.path}.');
  final files = [
    for (final f in shared.listSync().whereType<File>())
      if (f.path.endsWith('.betterbudget-changes')) f,
  ]..sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
  if (files.isEmpty) _fail('No change files in ${shared.path}.');
  final scratch = Directory.systemTemp.createTempSync('betterbudget-read-');
  final devices = <Map<String, Object?>>[];
  final kept = <Map<String, Object?>>[];
  try {
    Process.runSync('chmod', ['700', scratch.path]);
    for (final f in files) {
      final about = <String, Object?>{
        'file': f.uri.pathSegments.last,
        'bytes': f.lengthSync(),
        'modified': f.lastModifiedSync().toIso8601String(),
      };
      devices.add(about);
      final copy = f.copySync('${scratch.path}/changes');
      final db = sqlite3.open(copy.path);
      try {
        applyCipherKey(db, key);
        withoutKeyInErrors(() {
          db.execute('PRAGMA query_only = 1');
          final c = db.select('SELECT * FROM computer').single;
          for (final k in const [
            'id',
            'name',
            'ledger',
            'schema',
            'applied',
            'first_seq',
            'last_seq',
            'written_at',
            'knows_cuts',
          ]) {
            about[k] = c.containsKey(k) ? c[k] : null;
          }
          if (kept.isNotEmpty) return;
          about['holds what follows'] = true;
          kept.addAll([
            for (final r in db.select('''
SELECT date(at_ms / 1000, 'unixepoch') AS day, tbl, op, COUNT(*) AS changes,
       SUM(LENGTH(COALESCE(before, '')) + LENGTH(COALESCE(after, ''))) AS bytes,
       MIN(seq) AS first, MAX(seq) AS last
FROM changes GROUP BY day, tbl, op ORDER BY day, bytes DESC'''))
              Map.of(r),
          ]);
        });
      } on CipherException catch (e) {
        about['unreadable'] = '$e';
      } finally {
        db.close();
        copy.deleteSync();
      }
    }
  } finally {
    scratch.deleteSync(recursive: true);
  }
  _print({'devices': devices, 'kept': kept});
}

void _print(Object? json) =>
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(json));

Never _fail(String message) {
  stderr.writeln(message);
  exit(64);
}

const _categoriesSql = '''
SELECT a.id, a.name, a.currency, a.budget_id, a.archived_at, a.budget_group,
       a.note, p.account_id AS paid_from, cp.*
FROM accounts a
LEFT JOIN category_paid_from p ON p.category_id = a.id
LEFT JOIN category_plans cp ON cp.category_id = a.id
WHERE a.type = 'expense' AND a.deleted_at IS NULL
ORDER BY a.budget_id, a.name''';

const _accountsSql = '''
SELECT id, name, type, currency, budget_id, archived_at, sidebar_group
FROM accounts
WHERE type NOT IN ('expense', 'income', 'equity') AND deleted_at IS NULL
ORDER BY budget_id, name''';
