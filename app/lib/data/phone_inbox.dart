// What a phone writes to the cloud folder for the computer (ADR 0005, "One
// writer per file"): its entries and the categories it made, in one small
// file only that phone writes. It is a database encrypted with the ledger's
// key, the same way the ledger is, so nothing about the money sits in the
// folder in the clear. The computer reads every phone's file and never
// writes one.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqlite3/sqlite3.dart';

import '../domain/budget.dart' show CategoryType;
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/pay.dart';
import '../domain/phone.dart';
import 'encryption.dart';
import 'folder_io.dart';

/// Not a ledger, so not the ledger's extension.
const phoneInboxExtension = 'betterbudget-phone';

/// The name of the file the phone called [device] writes in the folder.
String phoneInboxName(String device) => 'Phone $device.$phoneInboxExtension';

bool isPhoneInboxName(String name) =>
    name.startsWith('Phone ') && name.endsWith('.$phoneInboxExtension');

/// Writes [inbox] to [file], whole, beside its name and then over it. A
/// null [key] writes it plain (tests).
void writePhoneInbox(File file, Uint8List? key, PhoneInbox inbox) {
  final arriving = File('${file.path}.tmp');
  try {
    _writeInbox(arriving, key, inbox);
    arriving.renameSync(file.path);
  } catch (_) {
    // Half a file is no use, and on a phone with no room left it takes some.
    _dropQuietly(arriving);
    rethrow;
  }
}

void _writeInbox(File arriving, Uint8List? key, PhoneInbox inbox) {
  if (arriving.existsSync()) arriving.deleteSync();
  final db = sqlite3.open(arriving.path);
  try {
    if (key != null) applyCipherKey(db, key);
    withoutKeyInErrors(() {
      db.execute('CREATE TABLE phone (device TEXT NOT NULL)');
      db.execute(
        'CREATE TABLE categories (id TEXT PRIMARY KEY, name TEXT NOT NULL, '
        'currency TEXT NOT NULL)',
      );
      db.execute(
        'CREATE TABLE entries (id TEXT PRIMARY KEY, category_id TEXT NOT NULL, '
        'account_id TEXT NOT NULL, payee TEXT NOT NULL, '
        'amount_minor INTEGER NOT NULL, date TEXT NOT NULL, '
        'made_at TEXT NOT NULL)',
      );
      // A split's lines (an entry filed under phoneSplitId). A file from
      // before splits has no such table.
      db.execute(
        'CREATE TABLE entry_lines (entry_id TEXT NOT NULL, '
        'category_id TEXT NOT NULL, amount_minor INTEGER NOT NULL)',
      );
      // What was written under Memo (#386), only where something was. A
      // file from before has no such table, and a build from before reads
      // the entry without it.
      db.execute(
        'CREATE TABLE entry_memos (entry_id TEXT PRIMARY KEY, '
        'memo TEXT NOT NULL)',
      );
      // The entry a corrected one takes the place of (#298), only where
      // there is one. A file from before has no such table.
      db.execute(
        'CREATE TABLE entry_replaces (entry_id TEXT PRIMARY KEY, '
        'old_id TEXT NOT NULL)',
      );
      // A category's plan and the accounts it isn't paid from, as its New
      // category page set them. A computer from before reads neither and
      // makes the category bare.
      db.execute(
        'CREATE TABLE category_plans (category_id TEXT PRIMARY KEY, '
        'plan TEXT NOT NULL)',
      );
      db.execute(
        'CREATE TABLE category_off (category_id TEXT NOT NULL, '
        'account_id TEXT NOT NULL)',
      );
      // The account it's paid from (0.62.0, #180), in place of the
      // accounts it isn't. A computer from before reads the plan's.
      db.execute(
        'CREATE TABLE category_paid_from (category_id TEXT PRIMARY KEY, '
        'account_id TEXT NOT NULL)',
      );
      // The type its page picked (0.89.0, #429): a Goal, or a Fund with no
      // amount, which its plan can't say. A computer from before reads none.
      db.execute(
        'CREATE TABLE category_types (category_id TEXT PRIMARY KEY, '
        'type TEXT NOT NULL)',
      );
      // Cash counted (0.108.0, #119); a computer from before reads none,
      // and they wait for one that does.
      db.execute(
        'CREATE TABLE counts (id TEXT PRIMARY KEY, account_id TEXT NOT NULL, '
        'counted_minor INTEGER NOT NULL, date TEXT NOT NULL, '
        'made_at TEXT NOT NULL, category_id TEXT, '
        'held_minor INTEGER NOT NULL)',
      );
      // What was answered about income: the paycheck of a payday, or extra
      // money and where it's from (0.208.0). A computer from before takes
      // the first as the pay's paycheck and the second as Income.
      db.execute(
        'CREATE TABLE entry_income (entry_id TEXT PRIMARY KEY, '
        'payday TEXT, extra TEXT)',
      );
      // The time of day (#909). A computer from before reads none.
      db.execute(
        'CREATE TABLE entry_times (entry_id TEXT PRIMARY KEY, '
        'time TEXT NOT NULL)',
      );
      db.execute('BEGIN');
      db.execute('INSERT INTO phone VALUES (?)', [inbox.device]);
      for (final c in inbox.counts) {
        db.execute('INSERT INTO counts VALUES (?, ?, ?, ?, ?, ?, ?)', [
          c.id,
          c.accountId,
          c.countedMinor,
          c.date.toIso8601String(),
          c.madeAt.toIso8601String(),
          c.categoryId,
          c.heldMinor,
        ]);
      }
      for (final c in inbox.categories) {
        db.execute('INSERT INTO categories VALUES (?, ?, ?)', [
          c.id,
          c.name,
          c.currency.code,
        ]);
        if (c.plan case final plan?) {
          db.execute('INSERT INTO category_plans VALUES (?, ?)', [
            c.id,
            jsonEncode(planToJson(plan)),
          ]);
        }
        for (final a in c.off) {
          db.execute('INSERT INTO category_off VALUES (?, ?)', [c.id, a]);
        }
        if (c.paidFromId case final a?) {
          db.execute('INSERT INTO category_paid_from VALUES (?, ?)', [c.id, a]);
        }
        if (c.type case final type?) {
          db.execute('INSERT INTO category_types VALUES (?, ?)', [
            c.id,
            type.name,
          ]);
        }
      }
      for (final e in inbox.entries) {
        db.execute('INSERT INTO entries VALUES (?, ?, ?, ?, ?, ?, ?)', [
          e.id,
          e.categoryId,
          e.accountId,
          e.payee,
          e.amountMinor,
          e.date.toIso8601String(),
          e.madeAt.toIso8601String(),
        ]);
        if (e.memo case final memo?) {
          db.execute('INSERT INTO entry_memos VALUES (?, ?)', [e.id, memo]);
        }
        if (e.time case final time?) {
          db.execute('INSERT INTO entry_times VALUES (?, ?)', [e.id, time]);
        }
        if (e.payday != null || e.extra != null) {
          db.execute('INSERT INTO entry_income VALUES (?, ?, ?)', [
            e.id,
            e.payday == null ? null : dateKey(e.payday!),
            e.extra,
          ]);
        }
        if (e.replaces case final old?) {
          db.execute('INSERT INTO entry_replaces VALUES (?, ?)', [e.id, old]);
        }
        for (final l in e.lines) {
          db.execute('INSERT INTO entry_lines VALUES (?, ?, ?)', [
            e.id,
            l.categoryId,
            l.amountMinor,
          ]);
        }
      }
      db.execute('COMMIT');
    });
  } finally {
    db.close();
  }
}

/// Everything [writePhoneInbox] puts in the file, in one string: the phone
/// writes again only when it changes, and a change to a waiting entry or
/// category under the same id is one (#243).
String phoneInboxSaying(PhoneInbox inbox) => jsonEncode([
  for (final c in inbox.categories)
    [
      c.id,
      c.name,
      c.currency.code,
      c.plan == null ? null : planToJson(c.plan!),
      c.off.toList()..sort(),
      c.paidFromId,
      // Only when there is one: a phone's file from before says the same.
      ?c.type?.name,
    ],
  for (final e in inbox.entries)
    [
      e.id,
      e.categoryId,
      e.accountId,
      e.payee,
      e.amountMinor,
      e.date.toIso8601String(),
      e.madeAt.toIso8601String(),
      for (final l in e.lines) [l.categoryId, l.amountMinor],
      // Only when there is one: an entry from before says the same.
      if (e.memo case final memo?) ['memo', memo],
      if (e.time case final time?) ['time', time],
      if (e.payday case final day?) ['payday', dateKey(day)],
      if (e.extra case final from?) ['extra', from],
      if (e.replaces case final old?) ['replaces', old],
    ],
  for (final c in inbox.counts)
    [
      'count',
      c.id,
      c.accountId,
      c.countedMinor,
      c.date.toIso8601String(),
      c.madeAt.toIso8601String(),
      c.categoryId,
      c.heldMinor,
    ],
]);

/// Reads a phone's file. Throws when [key] doesn't open it or it isn't one
/// (half-arrived, or from another ledger).
PhoneInbox readPhoneInbox(File file, Uint8List? key) {
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    if (key != null) applyCipherKey(db, key);
    return withoutKeyInErrors(() {
      final lines = <String, List<PhoneSplitLine>>{};
      final hasLines = db
          .select(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'entry_lines'",
          )
          .isNotEmpty;
      bool has(String table) => db.select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
      ).isNotEmpty;
      final memos = <String, String>{
        if (has('entry_memos'))
          for (final r in db.select('SELECT * FROM entry_memos'))
            r['entry_id'] as String: r['memo'] as String,
      };
      final times = <String, String>{
        if (has('entry_times'))
          for (final r in db.select('SELECT * FROM entry_times'))
            r['entry_id'] as String: r['time'] as String,
      };
      final income = <String, ({DateTime? payday, String? extra})>{
        if (has('entry_income'))
          for (final r in db.select('SELECT * FROM entry_income'))
            r['entry_id'] as String: (
              payday: switch (r['payday'] as String?) {
                final day? => parseDateKey(day),
                null => null,
              },
              extra: r['extra'] as String?,
            ),
      };
      final replaces = <String, String>{
        if (has('entry_replaces'))
          for (final r in db.select('SELECT * FROM entry_replaces'))
            r['entry_id'] as String: r['old_id'] as String,
      };
      final plans = <String, CategoryPlan>{};
      if (has('category_plans')) {
        for (final r in db.select('SELECT * FROM category_plans')) {
          // One this computer can't read (a newer phone's) is left out:
          // the category still comes in.
          final plan = planFromJson(r['plan'] as String);
          if (plan != null) plans[r['category_id'] as String] = plan;
        }
      }
      final off = <String, Set<String>>{};
      if (has('category_off')) {
        for (final r in db.select('SELECT * FROM category_off')) {
          off
              .putIfAbsent(r['category_id'] as String, () => {})
              .add(r['account_id'] as String);
        }
      }
      final paidFrom = <String, String>{};
      if (has('category_paid_from')) {
        for (final r in db.select('SELECT * FROM category_paid_from')) {
          paidFrom[r['category_id'] as String] = r['account_id'] as String;
        }
      }
      // A type this computer doesn't know (a newer phone's) is left out.
      final types = <String, CategoryType>{};
      if (has('category_types')) {
        for (final r in db.select('SELECT * FROM category_types')) {
          if (CategoryType.values.asNameMap()[r['type']] case final type?) {
            types[r['category_id'] as String] = type;
          }
        }
      }
      if (hasLines) {
        for (final r in db.select('SELECT * FROM entry_lines ORDER BY rowid')) {
          lines.putIfAbsent(r['entry_id'] as String, () => []).add((
            categoryId: r['category_id'] as String,
            amountMinor: r['amount_minor'] as int,
          ));
        }
      }
      return PhoneInbox(
        device:
            db.select('SELECT device FROM phone').single['device'] as String,
        categories: [
          for (final r in db.select('SELECT * FROM categories ORDER BY rowid'))
            PhoneCategory(
              id: r['id'] as String,
              name: r['name'] as String,
              leftMinor: 0,
              currency: Currency.fromCode(r['currency'] as String),
              madeHere: true,
              plan: plans[r['id']],
              // A bill shows with the bills, by its date, as when it was made.
              due: plans[r['id']]?.kind == PlanKind.byDate
                  ? plans[r['id']]?.due
                  : null,
              off: off[r['id']] ?? const {},
              paidFromId: paidFrom[r['id']],
              type: types[r['id']],
            ),
        ],
        entries: [
          for (final r in db.select('SELECT * FROM entries ORDER BY rowid'))
            PhoneEntry(
              id: r['id'] as String,
              categoryId: r['category_id'] as String,
              accountId: r['account_id'] as String,
              payee: r['payee'] as String,
              amountMinor: r['amount_minor'] as int,
              date: DateTime.parse(r['date'] as String),
              madeAt: DateTime.parse(r['made_at'] as String),
              lines: lines[r['id']] ?? const [],
              memo: memos[r['id']],
              time: times[r['id']],
              payday: income[r['id']]?.payday,
              extra: income[r['id']]?.extra,
              replaces: replaces[r['id']],
            ),
        ],
        counts: [
          if (has('counts'))
            for (final r in db.select('SELECT * FROM counts ORDER BY rowid'))
              PhoneCount(
                id: r['id'] as String,
                accountId: r['account_id'] as String,
                countedMinor: r['counted_minor'] as int,
                date: DateTime.parse(r['date'] as String),
                madeAt: DateTime.parse(r['made_at'] as String),
                categoryId: r['category_id'] as String?,
                heldMinor: r['held_minor'] as int,
              ),
        ],
      );
    });
  } finally {
    db.close();
  }
}

/// [plan] as the phone's file keeps it: by name, so a field added later
/// leaves an older reader with the rest.
Map<String, Object?> planToJson(CategoryPlan plan) {
  String? day(DateTime? d) => d == null ? null : dateKey(d);
  return {
    'kind': plan.kind.name,
    'amount': plan.amount,
    'start': day(plan.start),
    'due': day(plan.due),
    'everyMonths': plan.everyMonths,
    'everyDays': plan.everyDays,
    'onDates': plan.onDates == null
        ? null
        : [
            for (final (m, d) in plan.onDates!) [m, d],
          ],
    'monthDays': ?plan.monthDays,
    'payScheduleId': plan.payScheduleId,
    'daysAfterPay': plan.daysAfterPay,
    'weekend': plan.weekend.name,
    'weekdays': plan.weekdays,
    'nth': plan.nth,
    'nthWeekday': plan.nthWeekday,
    'endDate': day(plan.endDate),
    'endCount': plan.endCount,
    'rollover': plan.rollover,
    'spentEach': plan.spentEach,
    'upTo': plan.upTo,
    'paidFrom': plan.paidFrom,
  };
}

/// [days] are as the form saves them: none, or two days of a month in order.
bool _twoDays(List<int>? days) =>
    days == null ||
    (days.length == 2 && days[0] >= 1 && days[0] < days[1] && days[1] <= 31);

/// The plan [text] holds, for no category yet (0); null when it can't be
/// read as one.
CategoryPlan? planFromJson(String text) {
  try {
    final j = jsonDecode(text) as Map<String, Object?>;
    DateTime? day(Object? v) => v == null ? null : parseDateKey(v as String);
    final kind = PlanKind.values.byName(j['kind'] as String);
    final weekend = PayWeekend.values.byName(
      j['weekend'] as String? ?? PayWeekend.keep.name,
    );
    final plan = CategoryPlan(
      categoryId: 0,
      kind: kind,
      amount: j['amount'] as int,
      start: day(j['start'])!,
      due: day(j['due']),
      everyMonths: j['everyMonths'] as int?,
      everyDays: j['everyDays'] as int?,
      onDates: switch (j['onDates']) {
        final List<Object?> l => [
          for (final x in l) ((x as List<Object?>)[0] as int, x[1] as int),
        ],
        _ => null,
      },
      monthDays: (j['monthDays'] as List<Object?>?)?.cast<int>(),
      payScheduleId: j['payScheduleId'] as int?,
      daysAfterPay: j['daysAfterPay'] as int? ?? 0,
      weekend: weekend,
      weekdays: (j['weekdays'] as List<Object?>?)?.cast<int>(),
      nth: j['nth'] as int?,
      nthWeekday: j['nthWeekday'] as int?,
      endDate: day(j['endDate']),
      endCount: j['endCount'] as int?,
      rollover: j['rollover'] as bool? ?? true,
      // A phone before 0.82.0 doesn't say: spent each period, the answer
      // most categories have, which the phone can't change (#404).
      spentEach: j['spentEach'] as bool? ?? true,
      upTo: j['upTo'] as int?,
      paidFrom: j['paidFrom'] as int?,
    );
    // Only a plan the computer could have made: an amount, counts above
    // nothing, and a dated one with a date or a pay to come by.
    bool above(int? n) => n == null || n > 0;
    if (plan.amount <= 0 ||
        !above(plan.everyDays) ||
        !above(plan.everyMonths) ||
        !above(plan.endCount) ||
        !above(plan.upTo) ||
        !_twoDays(plan.monthDays) ||
        (plan.kind == PlanKind.byDate &&
            plan.due == null &&
            plan.payScheduleId == null)) {
      throw FormatException('not a plan: $text');
    }
    return plan;
  } catch (e) {
    debugPrint('A phone’s category plan couldn’t be read: $e');
    return null;
  }
}

/// Every phone's file in [folder] that [key] opens, read from a copy in
/// [scratch] so nothing is opened inside the folder a sync app is watching.
/// One that can't be read (still arriving) is left for the next look. [seen]
/// keeps what was read from one look to the next, so a file is copied again
/// only once it has changed.
Future<List<PhoneInbox>> readPhoneInboxes(
  Directory folder,
  Uint8List? key, {
  required Directory scratch,
  FolderFiles<PhoneInbox>? seen,
}) async {
  seen ??= FolderFiles<PhoneInbox>();
  final found = <PhoneInbox>[];
  if (!folder.existsSync()) return found;
  await for (final f in folder.list()) {
    final name = f.uri.pathSegments.last;
    if (f is! File || !isPhoneInboxName(name)) continue;
    try {
      final inbox = await seen.read(
        const DirectoryFolderIo(),
        folder.path,
        name,
        scratch: scratch,
        decode: (copy) => readPhoneInbox(copy, key),
      );
      if (inbox != null) found.add(inbox);
    } catch (e) {
      debugPrint('A phone’s file couldn’t be read: $e');
    }
  }
  return found;
}

void _dropQuietly(File file) {
  try {
    if (file.existsSync()) file.deleteSync();
  } on FileSystemException catch (e) {
    debugPrint('Half a file couldn’t be removed: $e');
  }
}

/// What the person was doing when the phone couldn't write it down (#298).
enum PhoneSaving { transaction, count, category, undo, removal }

/// The phone couldn't write down what was just typed, so nothing of it was
/// saved: the screen it was typed on says so and keeps it there (#298).
class PhoneNotKeptException implements Exception {
  PhoneNotKeptException(this.saving, this.cause);
  final PhoneSaving saving;
  final Object cause;

  /// There is no room left on the phone, which the person can do something
  /// about.
  bool get storageFull => isStorageFull(cause);

  @override
  String toString() => 'Not kept on the phone: $cause';
}

/// Whether [error] says there is no room left to write: SQLite's own word
/// for it, or the system's (ENOSPC, or a quota used up).
bool isStorageFull(Object error) => switch (error) {
  CipherException(:final code?) => code & 0xff == 13,
  SqliteException(:final resultCode) => resultCode == 13,
  FileSystemException(:final osError?) =>
    (Platform.isWindows
            ? const {39, 112}
            : Platform.isIOS || Platform.isMacOS
            ? const {28, 69}
            : const {28, 122})
        .contains(osError.errorCode),
  _ => false,
};

/// The phone's own copy of what it has waiting, kept across launches in
/// [dir]: the same file it sends to the folder.
class PhoneOutbox {
  PhoneOutbox(this.dir, this.key);
  final Directory dir;
  final Uint8List key;

  File get _file => File('${dir.path}/waiting.$phoneInboxExtension');

  /// Whether this phone has ever had anything to keep.
  bool get exists => _file.existsSync();

  /// What was waiting when the app last closed. The first time, nothing,
  /// under a new name for this phone.
  PhoneInbox load() {
    if (_file.existsSync()) {
      try {
        return readPhoneInbox(_file, key);
      } catch (e) {
        debugPrint('The phone’s waiting entries couldn’t be read: $e');
        setAside();
      }
    }
    return PhoneInbox(device: newPhoneDevice());
  }

  /// What was waiting, or null when nothing was or [key] can't read it:
  /// nothing is set aside, for a key not yet known to be the right one
  /// (#534's Restore from backup).
  PhoneInbox? peek() {
    if (!_file.existsSync()) return null;
    try {
      return readPhoneInbox(_file, key);
    } catch (_) {
      return null;
    }
  }

  /// What the file is known to hold, as [phoneInboxSaying] says it, so the
  /// same isn't written twice; null before the first write.
  String? _holds;

  /// Sets the file aside, not written over: what was waiting may be got
  /// back.
  void setAside() {
    _holds = null;
    if (_file.existsSync()) _file.renameSync('${_file.path}.unreadable');
  }

  /// Keeps [inbox] on the phone. Throws when it can't be written, and the
  /// file is then what it was before.
  void keep(PhoneInbox inbox) {
    final saying = phoneInboxSaying(inbox);
    if (saying == _holds) return;
    dir.createSync(recursive: true);
    writePhoneInbox(_file, key, inbox);
    _holds = saying;
  }

  /// The bytes for the folder of what was just kept: [send] when only part
  /// of it goes now (#119), else the kept file's own.
  Uint8List bytesToSend({PhoneInbox? send}) {
    if (send == null) return _file.readAsBytesSync();
    final sending = File('${dir.path}/sending.$phoneInboxExtension');
    writePhoneInbox(sending, key, send);
    try {
      return sending.readAsBytesSync();
    } finally {
      sending.deleteSync();
    }
  }
}

/// A new name for a phone: four random bytes in hex.
String newPhoneDevice() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 4; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
