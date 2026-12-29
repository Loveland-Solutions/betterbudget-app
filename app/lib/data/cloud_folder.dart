// The ledger stored in a folder the user picked (ADR 0005, "All of the data
// lives in the cloud folder"): a complete encrypted copy, written again after
// every change, in a folder Google Drive, OneDrive, Box or Dropbox keeps on the
// disk. This app only writes a file; the sync app does the network. The file
// the app works in stays where it is, so a half-written database is never
// uploaded.
//
// More than one computer may have the same folder (ADR 0005, "Never write
// blind"). So the file there is never written without being looked at first:
// it is written over only when everything in it is already in this
// computer's ledger (`decideFolderMove`). A newer one is handed to the screen
// to take in, and when both were changed neither is touched until the person
// has chosen.
//
// Changed on both ("Combine"): what the other changed since is worked out
// and brought in. A thing both changed two ways is asked in a window before
// anything comes in (ADR 0004 "Two computers: asked before, after all");
// only what can't be put together at all (a ledger put back whole, another
// ledger) is still the question of which to keep.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/crossed.dart';
import '../domain/combine.dart';
import '../domain/fold.dart';
import '../domain/sync.dart';
import 'backup.dart';
import 'change_file.dart';
import 'database.dart'
    show
        ChangeRow,
        CantCombineException,
        ChangedSinceException,
        fileStamp,
        SyncState;
import 'folder_io.dart';
import 'ledger_file.dart';
import 'ledger_seal.dart';
import 'own_history.dart';
import 'sealed_part.dart';

/// Keeps permission to a picked folder across launches. A sandboxed Mac app
/// loses a folder the user picked when it quits unless it holds a bookmark
/// for it (`MainFlutterWindow.swift`); elsewhere the path is enough.
class FolderAccess {
  const FolderAccess();

  static const _channel = MethodChannel('betterbudget/folder');

  /// Something to keep for [path], or null where a path needs nothing more.
  Future<String?> remember(String path) async {
    if (!Platform.isMacOS) return null;
    return _channel.invokeMethod<String>('remember', {'path': path});
  }

  /// Opens what [remember] gave and says where the folder is now (it may
  /// have been moved or renamed), with a newer token to keep when the old
  /// one has gone stale. Null when the folder can't be reached any more.
  Future<({String path, String? token})?> open(String token) async {
    if (!Platform.isMacOS) return null;
    final found = await _channel.invokeMapMethod<String, Object?>('open', {
      'token': token,
    });
    final path = found?['path'] as String?;
    return path == null
        ? null
        : (path: path, token: found?['token'] as String?);
  }

  /// Whether a folder has to be picked by itself before it can be kept. A
  /// sandboxed Mac app is given only the file picked in an open dialog,
  /// never the folder around it.
  bool get folderMustBePicked => Platform.isMacOS;

  /// A name for this Mac that every account on it shares (a hash of its
  /// hardware id), or null where there is none: a row made under another
  /// account of this Mac reads as made here.
  Future<String?> machineId() async {
    if (!Platform.isMacOS) return null;
    try {
      final raw = await _channel.invokeMethod<String>('machineId');
      if (raw == null || raw.isEmpty) return null;
      return sha256
          .convert(utf8.encode('betterbudget|$raw'))
          .toString()
          .substring(0, 16);
    } catch (e) {
      debugPrint('The Mac’s id couldn’t be asked for: $e');
      return null;
    }
  }

  /// Whether [derivedComputerId] is an id the app keeps with its own data
  /// and loses with it (a phone's), rather than one worked out from the
  /// machine, which outlives an erased app (#865).
  bool get idIsKept => false;

  /// This Mac and macOS account: a GUID worked out from the Mac's hardware
  /// id and the account, the same after a reinstall. It says which machine a
  /// ledger file's log was written on ([AppDatabase.logOwner]). Null where
  /// there is no hardware id.
  Future<String?> derivedComputerId() async {
    if (!Platform.isMacOS) return null;
    try {
      final machine = await _channel.invokeMethod<String>('machineId');
      final account = await _channel.invokeMethod<String>('accountId');
      if (machine == null ||
          machine.isEmpty ||
          account == null ||
          account.isEmpty) {
        return null;
      }
      return guidOf(machine, account);
    } catch (e) {
      debugPrint('The computer’s id couldn’t be worked out: $e');
      return null;
    }
  }

  /// A GUID (version 5 layout) that is the same for the same [machine] and
  /// [account], and differs when either does. Public for its test.
  static String guidOf(String machine, String account) {
    final b = sha256
        .convert(utf8.encode('betterbudget|computer|$machine|$account'))
        .bytes
        .sublist(0, 16);
    b[6] = (b[6] & 0x0f) | 0x50;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// What this computer is called, for telling the other one whose changes
  /// it has opened: the name its owner gave it where the system has one.
  Future<String> computerName() async {
    if (Platform.isMacOS) {
      try {
        final name = await _channel.invokeMethod<String>('computerName');
        if (name != null && name.trim().isNotEmpty) return name.trim();
      } catch (e) {
        debugPrint('The computer’s name couldn’t be asked for: $e');
      }
    }
    final host = Platform.localHostname;
    return host.endsWith('.local')
        ? host.substring(0, host.length - '.local'.length)
        : host;
  }
}

/// How this computer's ledger stands to the one in its folder.
enum FolderStanding {
  /// The folder holds this computer's ledger.
  ok,

  /// The last try at reaching or writing the folder threw: it is gone, full
  /// or offline.
  failing,

  /// The folder's ledger can't be read: still arriving, or not this
  /// ledger's. Nothing is written over it.
  arriving,

  /// Another device has read the very same changes and holds something else
  /// (#865). The one of the two that can compare asks ([rows]).
  differs,

  /// The folder's ledger was saved by a newer BetterBudget than this one.
  /// Nothing is written over it.
  newerApp,

  /// The folder's ledger has everything this computer's has and more, and
  /// nothing was changed here: the screen takes it in.
  newer,

  /// Both were changed apart, and what the folder's has that this
  /// computer's lacks can be brought in: the screen does it.
  combine,

  /// A row changed two ways on two computers: asked in the window
  /// ([CloudFolder.asks]) before anything comes in, with two computers as
  /// with more (ADR 0004 "Two computers: asked before, after all"). Nothing
  /// is written until then.
  rows,

  /// Both were changed apart in a way that can't be combined. Nothing is
  /// written until the person chooses.
  apart,
}

@immutable
class CloudFolderState {
  const CloudFolderState({
    this.path,
    this.copiedAt,
    this.standing = FolderStanding.ok,
    this.stuck = false,
    this.awaiting = false,
  });

  /// The folder, or null when the ledger is stored on this computer only.
  final String? path;

  /// When the ledger there was last written by this computer.
  final DateTime? copiedAt;

  final FolderStanding standing;

  /// [FolderStanding.arriving] for some minutes now: it isn't just on its
  /// way.
  final bool stuck;

  /// [FolderStanding.arriving] with the folder's ledger read: only another
  /// device's changes are still on their way.
  final bool awaiting;

  /// The last try at writing it threw: the folder is gone, full or offline.
  bool get failing => standing == FolderStanding.failing;

  /// This computer's changes aren't reaching the folder, and won't until
  /// something is done about it.
  bool get held =>
      standing == FolderStanding.failing ||
      standing == FolderStanding.apart ||
      standing == FolderStanding.rows ||
      standing == FolderStanding.newerApp ||
      (standing == FolderStanding.arriving && stuck);

  @override
  bool operator ==(Object other) =>
      other is CloudFolderState &&
      other.path == path &&
      other.copiedAt == copiedAt &&
      other.standing == standing &&
      other.stuck == stuck &&
      other.awaiting == awaiting;

  @override
  int get hashCode => Object.hash(path, copiedAt, standing, stuck, awaiting);
}

/// The picked folder is the app's own: the ledger can't be moved onto itself.
class OwnFolderException implements Exception {}

/// The picked folder holds a ledger this computer can't read: another
/// ledger's, or one still arriving. It was left as it is.
class FolderLedgerUnreadable implements Exception {}

/// The picked folder holds a ledger saved by a newer BetterBudget. It was
/// left as it is.
class FolderLedgerNewer implements Exception {}

/// The ledger found in the folder at the last look: a copy of it outside
/// the folder, and what it carries.
typedef FolderTheirs = ({File copy, LedgerLook look, DateTime modified});

/// What [CloudFolder.keepMine] replaced and what it wrote, so the one can
/// be put back while the folder still holds the other.
typedef KeptMine = ({
  File? theirs,
  String? theirsDigest,
  String wrote,

  /// Whether it can still be taken back: not on change files, where the
  /// choice went out as this computer's changes the moment it was made.
  bool undoable,
});

/// What [CloudFolder.bringIn] brought in. This computer's ledger as it was
/// before is kept as [before], which Restore from… opens.
typedef CombinedIn = ({
  File before,
  int transactions,
  int others,
  List<({int transaction, int account})> alike,
  LedgerLook from,
  DateTime modified,

  /// Nothing the person would call a change came in: what the two had
  /// made alike was settled (when each wrote a row, a category a phone
  /// made that both took in) and no more. Nothing to say, and no reason to
  /// clear the undo stack.
  bool quiet,

  /// When one transaction came: its payee, for the popup's title.
  String? payee,

  /// What the other computer did, when its changes were an erase, a
  /// restore or the undo of one: said in its own words (#451).
  PersonAct? act,

  /// Accounts and categories deleted here that came back because the other
  /// added to them since, by name (#451).
  List<String> cameBack,

  /// Accounts and categories the other's erase or restore took out that
  /// stay here, holding what was added to them here before it came, by
  /// name (#451).
  List<String> stayed,
});

/// The folder no longer holds what [CloudFolder.keepMine] wrote: another
/// computer has written since, and nothing was put back over it.
class FolderMovedOn implements Exception {}

/// Whether [path] is in iCloud Drive, by where a Mac and Windows keep it.
/// Android has no way to open it as a folder (#369).
bool inICloud(String path) => path
    .split(RegExp(r'[/\\]'))
    .any(
      (part) => const {
        'Mobile Documents',
        'iCloudDrive',
        'iCloud Drive',
      }.contains(part),
    );

class CloudFolder extends ValueNotifier<CloudFolderState> {
  CloudFolder(
    this.backups, {
    this.access = const FolderAccess(),
    this.io = const DirectoryFolderIo(),
    this.wait = const Duration(seconds: 5),
    this.writesLedger = true,
    this.ledgerEvery = const Duration(days: 1),
  }) : super(const CloudFolderState()) {
    // Any write to the ledger, the app's own scheduling included: what was
    // worked out about it no longer holds.
    _changes = backups.db.tableUpdates().listen((_) {
      _changed++;
      _mine = null;
    });
  }

  StreamSubscription<void>? _changes;
  var _changed = 0;

  final Backups backups;
  final FolderAccess access;

  /// How the folder's files are reached: by path on a computer, through the
  /// system's picker on a phone.
  final FolderIo io;

  /// Whether this member writes the folder's whole ledger (`Ledger.betterbudget`).
  /// A phone leaves it to the computers (#526 piece 3), to spare its mobile
  /// data: it writes one only when nobody has for [phoneEvery], as in a
  /// household of phones, whose lists would otherwise never end (#865; owner,
  /// 2026-12-26), or for a day while two devices don't match. It still writes its change file and takes in the others'. The one write a phone on its own makes when
  /// it moves its ledger to a folder (#534 piece 4) is [keepIn]'s
  /// `writeWhole`.
  final bool writesLedger;

  /// How old the folder's whole ledger may get before one that holds more is
  /// written over it (#865). The change files carry every change right away;
  /// the ledger is for a new device, one that was away, and cutting the log,
  /// and none of those needs the last hours in it.
  Duration ledgerEvery;

  /// How long the folder's ledger must have stood before a phone writes it
  /// ([writesLedger]): a computer in use writes it at least once in that time.
  static const phoneEvery = inUse;

  /// How long after the last change the ledger is written: a run of edits
  /// makes one write, not one each.
  final Duration wait;

  /// One name, replaced each time: the sync service keeps the versions. The
  /// phones look for the same name.
  static const fileName = ledgerFileName;

  /// What the file was called for a few hours on 2026-10-07. Once the ledger
  /// is written under [fileName], one left under this name is removed.
  static const earlierFileName = 'BetterBudget ledger.sqlite';

  Timer? _timer;
  DateTime Function()? _due;

  /// Everything that looks at the folder or writes to it, one at a time.
  Future<void> _queue = Future.value();
  String? _token;

  /// This computer's own id, random, made the first time it is wanted. It
  /// is kept beside the ledger and never inside it: a ledger restored on
  /// another computer mustn't bring this one's id along.
  String? _computer;

  /// This computer's id, as its change file is named by. Not before the
  /// saved settings are read: an id made then would be saved over the
  /// folder, its token and everything else the file holds. Waits while [load]
  /// is under way, and throws when it still isn't done after a long wait.
  Future<String> computerId() async {
    if (_loadStarted && !loaded.value) {
      final done = Completer<void>();
      void ready() {
        if (loaded.value && !done.isCompleted) done.complete();
      }

      loaded.addListener(ready);
      try {
        ready();
        await done.future.timeout(const Duration(seconds: 30));
      } finally {
        loaded.removeListener(ready);
      }
    }
    return _computerId();
  }

  String? _name;

  /// A write to the folder was begun and not seen to finish: a file there
  /// that can't be read is this computer's own, cut short.
  bool _writingMark = false;

  /// This computer's ledger as last worked out, until it changes.
  ({String digest, String shared, String? seal, SyncComputers computers})?
  _mine;

  /// The folder's file as last read, until the file changes.
  ({DateTime modified, int size, FolderTheirs theirs})? _seen;

  /// Since when the folder's file couldn't be read.
  DateTime? _arrivingSince;

  /// A ledger in the folder this computer mustn't write over whatever the
  /// counts say, by its digest: the one put back by [undoKeepMine]. Kept
  /// in `cloud-folder`.
  String? _askAbout;

  /// What the folder's ledger has that this computer's lacks, worked out
  /// for the two as they were then.
  _Plan? _plan;

  /// The last catch-up worked out, by what it was worked out from: a look
  /// while its question is open doesn't read both whole ledgers again
  /// (#451).
  ({String key, _Plan plan})? _catchUpCache;

  /// What the other computers call themselves, by id, from their change
  /// files' headers. Kept in `cloud-folder`.
  final _names = <String, String>{};

  /// The other members of this ledger whose change files the last look
  /// read, by id, with what each calls itself (#534 piece 4: the phone
  /// says which have opened the ledger it moved to the folder).
  Map<String, String?> get members => Map.unmodifiable(_members);
  final _members = <String, String?>{};

  /// The last of this computer's own changes that every other computer has
  /// applied, as of the last look; null while none has written a file.
  int? get seenOfMine => _seenOfMine;
  int? _seenOfMine;

  /// The last of this computer's own changes the folder's ledger holds: what
  /// comes after it goes when that ledger takes this one's place. It can be a
  /// day behind what the others have applied (#865).
  /// None of them, when the ledger there is another one: it can still say
  /// how far it had come with the one it took the place of.
  int get heldOfMine => _otherLedger ? 0 : theirs?.look.applied[_computer] ?? 0;
  var _otherLedger = false;

  /// Whether the change file of the computer that wrote the folder's ledger
  /// hasn't come down yet, as of the last look: it is always written first,
  /// and holds what that computer changed since (#865).
  bool get writerAwaited => _writerAwaited;
  var _writerAwaited = false;

  /// This computer's own sealed parts in the folder, oldest first, each with
  /// when it was written, and the last change its change file leaves to them
  /// (`sealed_part.dart`, #865). Kept in `cloud-folder`.
  var _sealed = <({int first, int last, DateTime at})>[];
  var _sealedTo = 0;

  /// Whether the last look read the folder's ledger and went on to the change
  /// files.
  var _readLedger = false;

  /// When this run last looked whether its own parts are all there, and no
  /// others of its own.
  DateTime? _partsSeen;

  /// The devices gone for [goneAfter], and since when this computer has known.
  final _silent = <String, ({int seq, DateTime since})>{};

  /// The others' parts, read when they are needed.
  final _parts = SealedParts();

  /// The other computers' change files as last read.
  final _changeFiles = FolderFiles<ChangeFileRead>(keeps: true);

  /// What this computer's own change file last carried: its last change and
  /// its vector, so the file is written again only when either moved.
  int _publishedSeq = -1;
  int _publishedFirst = -1;

  /// When this computer's file was last written: rewritten at
  /// least weekly, so another computer doesn't count this one as away
  /// ([awayAfter]) while it is only idle.
  DateTime? _publishedAt;
  String? _publishedVector;

  /// The tables it was written with, and its bytes' hash: a start that finds
  /// the same file there doesn't write it again (#865).
  int? _publishedSchema;
  String? _publishedSays;
  String? _publishedHash;

  /// Whether this run knows the file in the folder is the one it wrote.
  var _publishedThere = false;

  /// The folder can refuse a file for days (a drive that is full), and each
  /// try makes the file afresh on this computer first: the looks every few
  /// seconds don't each try (#865).
  final _ledgerTries = _Tries(const Duration(minutes: 15));
  final _changesTries = _Tries(const Duration(minutes: 5));
  final _partTries = _Tries(const Duration(hours: 6));
  final _moveTries = _Tries(const Duration(hours: 6));
  var _shrinkTried = false;

  /// This look came too soon after a refusal to write this computer's change
  /// file again. It still takes in what the others sent.
  var _publishHeld = false;

  /// The last change in this run's last write of the whole ledger.
  var _putSeq = -1;

  /// Two ledgers that couldn't be combined after all, by their digests:
  /// asked about, not tried again.
  String? _cantCombine;

  /// The folder's ledger whose changes were last brought in, by its digest.
  String? _broughtIn;

  /// What the person chose for the things asked about with three or more
  /// computers ([FolderStanding.rows]), by the plan they were asked for.
  final _picks = <String, Map<String, Pick>>{};

  /// What is asked about a row changed two ways, while it is: none once
  /// the folder stands otherwise (answered here, or the other's answer
  /// came in).
  ///
  /// [asksDiffer]: about what the two hold differently though neither has a
  /// change the other lacks, not about a thing changed on both.
  bool get asksDiffer => asks.isNotEmpty && (_plan?.differs ?? false);
  List<Ask> get asks {
    final plan = _plan;
    if (plan == null ||
        !plan.found.asking ||
        value.standing != FolderStanding.rows) {
      return const [];
    }
    return plan.found.asks;
  }

  /// The digest of the file kept by [_keepAgreed].
  String? _agreed;

  /// The ledger both computers last agreed on: the one this computer last
  /// wrote to the folder or took from it, whole. What each changed since is
  /// found by comparing with it.
  Future<File> _agreedFile() async =>
      File('${(await backups.folder())!.parent.path}/cloud-folder-agreed');

  /// Keeps [file], whose contents give [digest], as the ledger both agreed
  /// on. Whole or not at all. [made] is this computer's own copy, moved
  /// there rather than written a second time.
  Future<void> _keepAgreed(
    File file,
    String digest, {
    bool made = false,
  }) async {
    final kept = await _agreedFile();
    if (!made && _agreed == digest && kept.existsSync()) return;
    try {
      var moved = false;
      if (made) {
        try {
          await file.rename(kept.path);
          moved = true;
        } on FileSystemException catch (e) {
          // On another drive, or open elsewhere.
          debugPrint('Moving the agreed ledger failed: $e');
        }
      }
      if (!moved) {
        final temp = await file.copy('${kept.path}.tmp');
        await temp.rename(kept.path);
      }
      _agreed = digest;
      await _save();
    } catch (e) {
      debugPrint('The agreed ledger couldn’t be kept: $e');
    }
  }

  /// This computer's ledger as the last look found it, for the screen to
  /// hand back when it takes the folder's in: null once it has changed.
  String? get mineDigest => _mine?.digest;

  /// The ledger found in the folder at the last look, when one could be
  /// read: what the screen takes in or asks about.
  FolderTheirs? get theirs => _seen?.theirs;

  Future<T> _queued<T>(Future<T> Function() work) {
    final done = _queue.then((_) => work());
    _queue = done.then<void>((_) {}, onError: (_) {});
    return done;
  }

  /// Which folder, kept in a small file beside the ledger: it is this
  /// computer's own setting, so it doesn't travel inside the ledger.
  Future<File?> _settings() async {
    final dir = await backups.folder();
    if (dir != null) ledgerDir = dir.parent.path;
    return dir == null ? null : File('${dir.parent.path}/cloud-folder');
  }

  /// The folder the ledger is in on this computer, once [load] has looked:
  /// for small files of the screen's own kept beside it.
  String? ledgerDir;

  /// Where the folder's ledger is copied to be read, so nothing is opened
  /// inside a folder a sync app is watching.
  Future<Directory> _scratch() async =>
      Directory('${(await backups.folder())!.parent.path}/folder-look');

  /// Where the others' change files are copied to be read, each kept until
  /// the one in the folder changes.
  Future<Directory> _changesLook() async =>
      Directory('${(await backups.folder())!.parent.path}/folder-changes');

  /// Whether [load] has finished: until then nobody knows whether the
  /// ledger is in a folder, and nothing should be said as though it isn't.
  final loaded = ValueNotifier(false);
  bool _loadStarted = false;

  /// Reads the setting at launch and looks at the folder: the ledger is
  /// written there afresh, or the one there is found to be newer. Never
  /// throws.
  Future<void> load(DateTime now) async {
    _loadStarted = true;
    try {
      await _attachHistory();
      await _load(now);
      await _clearUnshared();
    } finally {
      loaded.value = true;
    }
  }

  /// Where the older of this computer's changes are, beside the ledger.
  Future<void> _attachHistory() async {
    final db = backups.db;
    if (db.history != null) return;
    final path = await db.filePath();
    if (path == null) return;
    db.history = OwnHistory(
      Directory('${File(path).parent.path}/Changes'),
      backups.dataKey,
    );
  }

  /// A ledger that was never shared has nobody to tell its changes to: whoever
  /// joins later starts from the whole of it (#865).
  Future<void> _clearUnshared() async {
    final db = backups.db;
    try {
      if (value.path != null || (await db.syncState()).applied.isNotEmpty) {
        return;
      }
      if (await db.compactChanges(await db.lastChangeSeq())) {
        await db.shrinkIfMostlyEmpty();
      }
    } catch (e) {
      debugPrint('The changes of a ledger not shared couldn’t be cleared: $e');
    }
  }

  Future<void> _load(DateTime now) async {
    try {
      final file = await _settings();
      if (file == null || !file.existsSync()) return;
      final saved = jsonDecode(await file.readAsString()) as Map;
      _computer = saved['computer'] as String?;
      _savedOwned = saved['owned'] == true;
      _writingMark = saved['writing'] == true;
      _askAbout = saved['askAbout'] as String?;
      if (saved['names'] case final Map names) {
        _names.addAll({
          for (final e in names.entries) '${e.key}': '${e.value}',
        });
      }
      _left = saved['left'] == true;
      if (saved['turns'] case final Map turns) {
        _turns.addAll({
          for (final e in turns.entries)
            if (e.value case final int n) '${e.key}': n,
        });
      }
      if (saved['published'] case {
        'seq': final int seq,
        'vector': final String v,
      }) {
        _publishedSeq = seq;
        _publishedVector = v;
        if (saved['published']['first'] case final int first) {
          _publishedFirst = first;
        }
        if (saved['published'] case {
          'at': final String at,
          'schema': final int schema,
          'hash': final String hash,
          'says': final String says,
        }) {
          _publishedSays = says;
          _publishedAt = DateTime.tryParse(at);
          _publishedSchema = schema;
          _publishedHash = hash;
        }
      }
      _agreed = saved['agreed'] as String?;
      if (saved['sealed'] case {
        'to': final int to,
        'parts': final List parts,
      }) {
        _sealed = [
          for (final p in parts)
            if (p case [final int first, final int last, final String at])
              (first: first, last: last, at: DateTime.tryParse(at) ?? now),
        ];
        _sealedTo = to;
      }
      if (saved['awaited'] case final Map awaited) {
        for (final e in awaited.entries) {
          if (DateTime.tryParse('${e.value}') case final at?) {
            _parts.missing['${e.key}'] = at;
          }
        }
      }
      if (saved['silent'] case final Map silent) {
        for (final e in silent.entries) {
          if (e.value case [final int seq, final String at]) {
            if (DateTime.tryParse(at) case final since?) {
              _silent['${e.key}'] = (seq: seq, since: since);
            }
          }
        }
      }
      _token = saved['token'] as String?;
      var path = saved['path'] as String?;
      if (_token != null) {
        // A folder that can't be opened still shows where it was, failing,
        // rather than the ledger quietly going back to this computer.
        try {
          final opened = await access.open(_token!);
          path = opened?.path ?? path;
          _token = opened?.token ?? _token;
        } catch (e) {
          debugPrint('The folder couldn’t be opened: $e');
        }
      }
      if (path == null) return;
      final at = saved['copiedAt'] as String?;
      value = CloudFolderState(
        path: path,
        copiedAt: at == null ? null : DateTime.tryParse(at),
      );
      await check(now);
    } catch (e) {
      debugPrint('Cloud folder setting unreadable: $e');
    }
  }

  Future<void> _save() async {
    final file = await _settings();
    if (file == null) return;
    final path = value.path;
    if (path == null && _computer == null && _agreed == null) {
      if (file.existsSync()) await file.delete();
      return;
    }
    // Whole or not at all: a write cut short mustn't lose the folder.
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'computer': ?_computer,
        if (_savedOwned) 'owned': true,
        'agreed': ?_agreed,
        'path': ?path,
        if (path != null) 'token': ?_token,
        if (path != null) 'copiedAt': ?value.copiedAt?.toIso8601String(),
        if (path != null && _writingMark) 'writing': true,
        if (path != null) 'askAbout': ?_askAbout,
        if (_names.isNotEmpty) 'names': _names,
        if (_turns.isNotEmpty) 'turns': _turns,
        if (_left) 'left': true,
        if (path != null && _publishedVector != null)
          'published': {
            'seq': _publishedSeq,
            'first': _publishedFirst,
            'at': ?_publishedAt?.toIso8601String(),
            'schema': ?_publishedSchema,
            'hash': ?_publishedHash,
            'says': ?_publishedSays,
            'vector': _publishedVector,
          },
        if (path != null && _sealed.isNotEmpty)
          'sealed': {
            'to': _sealedTo,
            'parts': [
              for (final p in _sealed)
                [p.first, p.last, p.at.toIso8601String()],
            ],
          },
        if (path != null && _parts.missing.isNotEmpty)
          'awaited': {
            for (final e in _parts.missing.entries)
              e.key: e.value.toIso8601String(),
          },
        if (path != null && _silent.isNotEmpty)
          'silent': {
            for (final e in _silent.entries)
              e.key: [e.value.seq, e.value.since.toIso8601String()],
          },
      }),
      flush: true,
    );
    await temp.rename(file.path);
  }

  Future<String> _computerId() async => _computer != null && _owned
      ? _computer!
      : await (_working ??= _workOutId().whenComplete(() => _working = null));

  Future<String>? _working;

  /// The ledger file says its log is this computer's ([AppDatabase.logOwner]),
  /// as far as this run has seen.
  var _owned = false;

  /// The id goes with the log it numbers (#865). A ledger file that says whose
  /// its log is, on this machine, keeps that id, with the settings lost or
  /// not. One that says nothing keeps the saved id only from a build that
  /// didn't write it down; otherwise it is a new file (the app was erased, or
  /// the ledger set aside), whose numbers start again: under the old id the
  /// others would pass over what it adds as changes they have, so it is a new
  /// computer to them, and the old one's file is read like any other's.
  Future<String> _workOutId() async {
    final derived = await access.derivedComputerId();
    if (access.idIsKept && derived != null) {
      _computer ??= derived;
      _owned = true;
      await _save();
      return _computer!;
    }
    final owner = await backups.db.logOwner();
    final saved = _computer;
    final String id;
    if (owner != null &&
        (owner.id == saved || (derived != null && owner.machine == derived))) {
      id = owner.id;
    } else if (saved != null && !_savedOwned) {
      id = saved;
    } else if (owner == null && derived != null && await _wroteAs(derived)) {
      id = derived;
    } else {
      final random = Random.secure();
      id = [
        for (var i = 0; i < 8; i++)
          random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join();
      // What was published and timed was the old log's.
      _publishedSeq = -1;
      _publishedFirst = -1;
      _publishedVector = null;
      _publishedAt = null;
      _sealed = [];
      _sealedTo = 0;
    }
    if (owner?.id != id || owner?.machine != derived) {
      await backups.db.setLogOwner(id, derived);
    }
    _computer = id;
    _owned = true;
    _savedOwned = true;
    await _save();
    return id;
  }

  /// Whether this file's log goes on from what [id] sent before the file said
  /// whose it is, with the settings lost: the ledger counts changes of [id]'s,
  /// and the log has come at least as far. An app set up again starts from
  /// nothing.
  Future<bool> _wroteAs(String id) async {
    final sent = (await backups.db.syncState()).applied[id] ?? 0;
    return sent > 0 && await backups.db.lastChangeSeq() >= sent;
  }

  /// The settings were saved by a build that writes the log's owner down.
  var _savedOwned = false;

  /// Moves the ledger to [path]. A folder with no ledger in it gets this
  /// computer's. One that already holds a ledger is looked at as at any
  /// other time: afterwards [value] may say the one there is newer, or that
  /// both were changed, and nothing of it has been written over.
  ///
  /// Throws when the folder can't be written, [OwnFolderException] for the
  /// folder the app works in, [FolderLedgerNewer], and
  /// [FolderLedgerUnreadable] unless [replaceUnreadable], which keeps the
  /// file that was there in the app's backups first and gives it back.
  /// Whatever is thrown, everything is left as it was.
  ///
  /// The ledger in a folder it leaves stays there: a phone may be reading it.
  Future<File?> keepIn(
    String path,
    DateTime now, {
    bool replaceUnreadable = false,
    bool writeWhole = false,
  }) async {
    final live = await backups.db.filePath();
    if (live != null && _same(File(live).parent.path, path)) {
      throw OwnFolderException();
    }
    _cancel();
    // After any write under way to the folder it is leaving.
    return _queued(() async {
      _ledgerTries.clear();
      _changesTries.clear();
      final before = value;
      final tokenBefore = _token;
      final seenBefore = _seen;
      final askBefore = _askAbout;
      final sealedBefore = (_sealed, _sealedTo);
      _token = await access.remember(path);
      value = CloudFolderState(path: path);
      _seen = null;
      _askAbout = null;
      _publishedThere = false;
      // Another folder has none of them.
      _partsSeen = null;
      _sealed = [];
      _sealedTo = 0;
      try {
        final found = writeWhole
            ? await _writeWhole(path, now)
            : await _sync(now, replaceUnreadable: replaceUnreadable);
        // One that was read, with another's changes still on their way, is
        // waited for here as at any look: nothing about it is to be replaced.
        if (found.standing == FolderStanding.arriving && !_readLedger) {
          throw FolderLedgerUnreadable();
        }
        if (found.standing == FolderStanding.newerApp) {
          throw FolderLedgerNewer();
        }
        value = CloudFolderState(
          path: path,
          copiedAt: value.copiedAt,
          standing: found.standing,
          awaiting: found.standing == FolderStanding.arriving,
        );
        await _save();
        return found.replaced;
      } catch (_) {
        _token = tokenBefore;
        value = before;
        _seen = seenBefore;
        _askAbout = askBefore;
        _sealed = sealedBefore.$1;
        _sealedTo = sealedBefore.$2;
        _publishedThere = false;
        rethrow;
      }
    });
  }

  /// Writes this ledger whole over whatever the folder holds, in one write
  /// in place (a phone moving its ledger there, #534 piece 4; what was there
  /// was saved first by the caller), or as the first file there.
  Future<({FolderStanding standing, File? replaced})> _writeWhole(
    String path,
    DateTime now,
  ) async {
    final stat = await io.stat(path, fileName);
    await _put(path, now, over: const {}, expected: stat, whole: true);
    return (standing: FolderStanding.ok, replaced: null);
  }

  /// The folder [file] is in, when [file] is a ledger as one is stored in a
  /// folder ([fileName]) and the folder isn't the app's own: restored from
  /// there, this computer can be kept on that folder's ledger. Null for any
  /// other file.
  Future<String?> folderOfLedger(String file) async {
    final parts = file.split(RegExp(r'[/\\]'));
    if (parts.length < 2 || parts.last != fileName) return null;
    final live = await backups.db.filePath();
    if (live == null) return null;
    final folder = File(file).parent.path;
    return _same(File(live).parent.path, folder) ? null : folder;
  }

  /// A folder as it's named on screen: its last two parts, which for a Drive
  /// folder reads "My Drive/BetterBudget".
  static String nameOf(String path) {
    final parts = path.split(RegExp(r'[/\\]')).where((p) => p.isNotEmpty);
    return parts.skip(parts.length > 2 ? parts.length - 2 : 0).join('/');
  }

  /// The folder that holds the ledger when [picked] was pointed to: [picked]
  /// itself, or the one folder directly inside it that does (My Drive
  /// picked, for My Drive/BetterBudget). Null when none does, or more than
  /// one.
  static String? folderWithLedger(String picked) {
    try {
      if (File('$picked/$fileName').existsSync()) return picked;
      final inside = [
        for (final d in Directory(picked).listSync().whereType<Directory>())
          if (File('${d.path}/$fileName').existsSync()) d.path,
      ];
      return inside.length == 1 ? inside.single : null;
    } on FileSystemException {
      return null;
    }
  }

  /// Whether [a] and [b] are one folder, however each was reached.
  static bool sameFolder(String a, String b) => _same(a, b);

  static bool _same(String a, String b) {
    String real(String p) {
      try {
        return Directory(p).resolveSymbolicLinksSync();
      } on FileSystemException {
        return p;
      }
    }

    return real(a) == real(b);
  }

  /// Moves the ledger back to this computer: nothing more is written to the
  /// folder, once a write under way has finished. The file already there is
  /// left alone.
  Future<void> stop() {
    _cancel();
    return _queued(() async {
      _token = null;
      _seen = null;
      _askAbout = null;
      _sealed = [];
      _sealedTo = 0;
      value = const CloudFolderState();
      await _save();
      // The others' files are no use here any more.
      _changeFiles.sweep(await _changesLook(), const []);
    });
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
    _due = null;
  }

  /// The ledger changed: look and write once things have been quiet for
  /// [wait].
  void ledgerChanged(DateTime Function() clock) {
    _mine = null;
    // Something new to send: tried now, whatever was refused before.
    _ledgerTries.clear();
    _changesTries.clear();
    if (value.path == null) return;
    _timer?.cancel();
    _due = clock;
    _timer = Timer(wait, () {
      _due = null;
      check(clock());
    });
  }

  /// Writes a change still waiting out [wait], as the app quits.
  Future<void> flush() async {
    final clock = _due;
    if (clock == null) return;
    _cancel();
    _ledgerTries.clear();
    _changesTries.clear();
    await check(clock());
  }

  /// Looks at the folder and writes this computer's ledger there if it may.
  /// Never throws: what was found is in [value], and given back. [fresh]
  /// works everything out again, trusting nothing remembered from the last
  /// look: asked for before the folder's ledger is taken in.
  Future<FolderStanding> check(DateTime now, {bool fresh = false}) =>
      _queued(() async {
        final path = value.path;
        if (path == null) return FolderStanding.ok;
        FolderStanding standing;
        try {
          if (fresh) {
            _mine = null;
            _seen = null;
            _ledgerTries.clear();
            _changesTries.clear();
          }
          standing = (await _sync(now)).standing;
        } catch (e) {
          debugPrint('Writing the ledger to its folder failed: $e');
          standing = FolderStanding.failing;
        }
        if (standing == FolderStanding.arriving) {
          _arrivingSince ??= now;
        } else {
          _arrivingSince = null;
        }
        if (value.path == path) {
          value = CloudFolderState(
            path: path,
            copiedAt: value.copiedAt,
            standing: standing,
            stuck:
                _arrivingSince != null &&
                now.difference(_arrivingSince!).abs() >
                    const Duration(minutes: 3),
            awaiting: standing == FolderStanding.arriving && _readLedger,
          );
        }
        return standing;
      });

  /// As [check]; the name the daily use had before there was a look.
  Future<void> copyNow(DateTime now) => check(now);

  /// Writes this computer's ledger over the folder's whatever that holds:
  /// the person chose this computer's. The file that was there is kept in
  /// the app's backups first. Throws when it can't be written.
  Future<KeptMine> keepMine(DateTime now) => _queued(() async {
    final path = value.path!;
    _ledgerTries.clear();
    _changesTries.clear();
    final expected = await io.stat(path, fileName);
    // What the choice replaces is the folder's ledger with everything the
    // others changed since it was written, which can be a day's (#865).
    final snapshot = await _read(path);
    final File? kept;
    // On change files, "keep this computer's" is a choice over everything
    // the others changed that isn't here: each of their rows is written
    // down as changed from their version to this computer's, so they take
    // the choice rather than asking the same question, and their changes
    // count as applied without coming in.
    var state = await backups.db.syncState();
    if (state.applied.isNotEmpty) {
      final db = backups.db;
      final me = await _computerId();
      final choice = await _readForKeepMine(
        path,
        me,
        state,
        snapshot,
        expected,
        now,
      );
      kept = choice.kept;
      final fromLedger = choice.fromLedger;
      if (fromLedger.isNotEmpty) {
        final mine = await db.sealState();
        final rows = await db.allRows();
        final there = await _rowsAsHere(snapshot!, now);
        await db.applyCombined(
          const [],
          onlyIfDigest: mine.digest,
          vector: fromLedger,
          resolutions: [
            for (final d in _differentRows(rows, there))
              Resolution(d.table, d.key, d.theirs, d.mine),
          ],
        );
      }
      for (final file in choice.files) {
        final f = file.after(state.applied[file.header.computer] ?? 0);
        if (f.changes.isEmpty) continue;
        // Not a file from a newer build, nor another ledger's.
        if (f.header.schema > db.schemaVersion ||
            (f.header.ledger != null &&
                state.ledger != null &&
                f.header.ledger != state.ledger)) {
          continue;
        }
        final mine = await db.sealState();
        final rows = await db.allRows();
        final folded = foldChanges(
          rows,
          [for (final c in f.changes) _fold(c)],
          mineSince: [
            for (final c in await db.changesSince(f.header.applied[me] ?? 0))
              if (c.op != 'restore' && c.op != 'erase')
                _fold(ChangeRecord.fromRow(c)),
          ],
        );
        final resolutions = <Resolution>[];
        for (final c in f.changes) {
          final keys = combineKeys[c.tbl];
          if (keys == null || c.isMarker) continue;
          final key = {for (final k in keys) k: c.pk[k]};
          Row? find(LedgerRows of) => (of[c.tbl] ?? const <Row>[])
              .where((r) => keys.every((k) => r[k] == c.pk[k]))
              .firstOrNull;
          final theirRow = find(folded.theirs), mineRow = find(rows);
          if (resolutions.any(
            (r) => r.table == c.tbl && keys.every((k) => r.key[k] == key[k]),
          )) {
            continue;
          }
          resolutions.add(Resolution(c.tbl, key, theirRow, mineRow));
        }
        await db.applyCombined(
          const [],
          onlyIfDigest: mine.digest,
          resolutions: resolutions,
          applied: (computer: f.header.computer, seq: f.header.lastSeq),
        );
      }
      // And what the folder's ledger holds another way with nothing in the
      // change files about it, or the others would be asked again.
      state = await db.syncState();
      final mine = await db.sealState();
      final found = await _read(path);
      final differs = found == null || fromLedger.isNotEmpty
          ? null
          : await _heldApart(found, me, state, mine.digest, now);
      if (differs != null && differs.apart.isNotEmpty) {
        await db.applyCombined(
          const [],
          onlyIfDigest: mine.digest,
          resolutions: [
            for (final d in differs.apart)
              Resolution(d.table, d.key, d.theirs, d.mine),
          ],
        );
      }
      _plan = null;
      state = await db.syncState();
      await _publish(path, me, state, (await db.sealState()).shared, now);
    } else {
      kept = await _keepWhatIsThere(path, now, snapshot);
    }
    // A member that doesn't write the folder's ledger has no such choice.
    assert(writesLedger, 'keepMine writes the folder’s whole ledger');
    final there = await _read(path);
    final theirsDigest = there?.look.digest;
    final over = there?.look.computers.counters ?? const <String, int>{};
    _askAbout = null;
    // Whole only on the older look: on change files the choice went out as
    // this computer's changes, and the others apply those.
    final wrote = await _put(
      path,
      now,
      over: over,
      expected: expected,
      theirs: there?.look,
      whole: state.applied.isEmpty,
    );
    value = CloudFolderState(path: path, copiedAt: now);
    await _save();
    return (
      theirs: kept,
      theirsDigest: theirsDigest,
      wrote: wrote,
      undoable: state.applied.isEmpty,
    );
  });

  Future<({List<ChangeFile> files, Map<String, int> fromLedger, File? kept})>
  _readForKeepMine(
    String path,
    String me,
    SyncState state,
    FolderTheirs? snapshot,
    FolderStat? expected,
    DateTime now,
  ) async {
    final db = backups.db;
    // A normal look can wait for a sealed part, then give up on it.
    // This choice must account for it before overwriting anything (#958).
    final awaited = <ChangeFileHeader>[];
    final parts = SealedParts();
    final same =
        snapshot != null &&
        state.ledger != null &&
        snapshot.look.ledger == state.ledger;
    final held = same ? snapshot.look.applied : const <String, int>{};
    // One set of change files for the backup and the answers. Read
    // from the earlier of the two ledgers, then trim each separately.
    final after = {
      for (final e in state.applied.entries)
        e.key: same ? min(e.value, held[e.key] ?? 0) : e.value,
    };
    Future<List<ChangeFile>> readAfter() async {
      final unreadable = <String>[];
      awaited.clear();
      final files = await readChangeFiles(
        io,
        path,
        backups.dataKey,
        scratch: await _changesLook(),
        butComputer: me,
        afterSeq: after,
        ledger: state.ledger,
        seen: _changeFiles,
        parts: parts,
        awaited: awaited,
        unreadable: unreadable,
      );
      if (unreadable.any((id) => !awaited.any((h) => h.computer == id))) {
        throw FolderLedgerUnreadable();
      }
      awaited.removeWhere((h) => h.ledger != null && h.ledger != state.ledger);
      return files;
    }

    var files = await readAfter();
    final missing = [
      ...awaited,
      // A cut before a sealed part can leave us too far behind for
      // SealedParts.needed to even ask for it.
      for (final f in files)
        if (f.header.ledger == state.ledger &&
            f.header.sealedFrom != null &&
            f.header.firstSeq > (after[f.header.computer] ?? 0) + 1)
          f.header,
    ];
    final fromLedger = <String, int>{};
    if (missing.isNotEmpty) {
      if (!same ||
          !snapshot.look.sealed ||
          snapshot.look.schemaVersion > db.schemaVersion) {
        throw FolderLedgerUnreadable();
      }
      for (final h in missing) {
        final through = held[h.computer] ?? 0;
        if (h.ledger != state.ledger ||
            h.schema > db.schemaVersion ||
            through <= (after[h.computer] ?? 0)) {
          throw FolderLedgerUnreadable();
        }
        after[h.computer] = through;
        fromLedger[h.computer] = through;
      }
      files = await readAfter();
      if (awaited.isNotEmpty) throw FolderLedgerUnreadable();
      for (final h in missing) {
        final next = files
            .where((f) => f.header.computer == h.computer)
            .firstOrNull
            ?.header;
        if (next == null ||
            next.ledger != state.ledger ||
            next.schema > db.schemaVersion ||
            next.lastSeq < h.lastSeq ||
            next.firstSeq > fromLedger[h.computer]! + 1) {
          throw FolderLedgerUnreadable();
        }
      }
    }
    final kept = await _keepWhatIsThere(
      path,
      now,
      snapshot,
      changes: same ? files : null,
    );
    if (await io.stat(path, fileName) != expected) throw FolderMovedOn();
    return (files: files, fromLedger: fromLedger, kept: kept);
  }

  /// Keeps the folder's ledger in the app's backups, as it would read with
  /// the changes in the others' files made on it: what [keepMine] is about to
  /// replace. Null when there is none.
  Future<File?> _keepWhatIsThere(
    String path,
    DateTime now,
    FolderTheirs? found, {
    List<ChangeFile>? changes,
  }) async {
    if (await io.stat(path, fileName) == null) return null;
    if (found == null || found.look.applied.isEmpty) {
      return backups.keepFromFolder(found?.copy ?? await _copyOut(path), now);
    }
    final files = [
      for (final f
          in changes ??
              await readChangeFiles(
                io,
                path,
                backups.dataKey,
                scratch: await _changesLook(),
                butComputer: await _computerId(),
                afterSeq: found.look.applied,
                ledger: found.look.ledger,
                seen: _changeFiles,
                parts: _parts,
              ))
        if (f.header.ledger == found.look.ledger &&
            f.header.schema <= backups.db.schemaVersion)
          f.after(found.look.applied[f.header.computer] ?? 0),
    ];
    if (!files.any(
      (f) => f.changes.any((c) => !c.isApplied && !c.isMarker && c.act == null),
    )) {
      return backups.keepFromFolder(found.copy, now);
    }
    final caughtUp = File('${(await _agreedFile()).path}-since.tmp');
    try {
      await found.copy.copy(caughtUp.path);
      makeChangesOn(caughtUp, backups.dataKey, files);
      return await backups.keepFromFolder(caughtUp, now);
    } catch (e) {
      if (changes != null) rethrow;
      // A different ledger can still be saved as it stands.
      debugPrint('The others’ changes couldn’t be put in the copy: $e');
      return backups.keepFromFolder(found.copy, now);
    } finally {
      if (caughtUp.existsSync()) await caughtUp.delete();
    }
  }

  /// Takes [keepMine] back: the file it replaced is in the folder again,
  /// and the two are asked about again, whatever the counts say (this
  /// computer's own count never goes down). Throws [FolderMovedOn], with
  /// nothing done, unless the folder still holds exactly what [keepMine]
  /// wrote.
  Future<void> undoKeepMine(KeptMine kept, DateTime now) async {
    await _queued(() async {
      final path = value.path;
      final theirs = kept.theirs;
      if (path == null || theirs == null) throw FolderMovedOn();
      // On change files the choice went out as changes of this computer's
      // the moment it was made; the other computer may have taken it.
      if ((await backups.db.syncState()).applied.isNotEmpty) {
        throw FolderMovedOn();
      }
      _seen = null;
      _ledgerTries.clear();
      final there = await io.stat(path, fileName) == null
          ? null
          : await _read(path);
      if (there == null || there.look.digest != kept.wrote) {
        throw FolderMovedOn();
      }
      _askAbout = kept.theirsDigest;
      await _save();
      await io.write(path, fileName, await theirs.readAsBytes());
      _seen = null;
    });
    await check(now);
  }

  /// One look. The folder's file is read from a copy; what to do about it
  /// is [decideFolderMove]'s. Throws when the folder can't be reached or
  /// written.
  Future<({FolderStanding standing, File? replaced})> _sync(
    DateTime now, {
    bool replaceUnreadable = false,
  }) async {
    final path = value.path!;
    await _attachHistory();
    backups.db.history?.retry();
    _readLedger = false;
    // Twice at most: the second time when the file changed between being
    // read and being written over.
    for (var tries = 0; ; tries++) {
      final stat = await io.stat(path, fileName);
      if (stat == null) {
        if (!writesLedger) {
          return (standing: FolderStanding.arriving, replaced: null);
        }
        await _put(path, now, over: const {}, whole: true);
        return (standing: FolderStanding.ok, replaced: null);
      }
      final found = await _read(path);
      try {
        if (found == null) {
          // Unreadable. This computer's own write cut short is written
          // again; anything else is waited for.
          final mend =
              !_writingMark &&
              !replaceUnreadable &&
              await _mayMend(path, stat, now);
          if (!_writingMark && !replaceUnreadable && !mend) {
            return (standing: FolderStanding.arriving, replaced: null);
          }
          final kept = _writingMark
              ? null
              : await backups.keepFromFolder(await _copyOut(path), now);
          await _put(
            path,
            now,
            over: const {},
            expected: stat,
            // On change files the others' changes since come in as ever.
            whole:
                !mend && (await backups.db.syncState()).applied.isEmpty ||
                replaceUnreadable,
          );
          return (standing: FolderStanding.ok, replaced: mend ? null : kept);
        }
        // A whole file is there: no write of this computer's was cut short.
        if (_writingMark) {
          _writingMark = false;
          await _save();
        }
        final theirs = found.look;
        if (theirs.schemaVersion > backups.db.schemaVersion) {
          return (standing: FolderStanding.newerApp, replaced: null);
        }
        final at = _changed;
        final mine = _mine ?? await backups.db.sealState();
        // Remembered only if nothing was written while it was worked out.
        if (at == _changed) _mine = mine;
        // Both the folder's ledger and this one say where they stand on
        // change files: the computers talk through those (step 3). Until
        // both do, the older way, whose write stamps the file so the next
        // look is on change files.
        final state = await backups.db.syncState();
        if (theirs.applied.isNotEmpty && state.applied.isNotEmpty) {
          _readLedger = true;
          return await _syncLogs(now, path, found, mine, state, stat);
        }
        // The older way writes the folder's ledger whole, which a member
        // that doesn't can't do: it waits for a computer's.
        if (!writesLedger) {
          return (standing: FolderStanding.arriving, replaced: null);
        }
        if (_askAbout != null && theirs.digest != _askAbout) {
          _askAbout = null;
          await _save();
        }
        if (theirs.digest == _askAbout && mine.digest != theirs.digest) {
          return (standing: FolderStanding.apart, replaced: null);
        }
        // The folder holds exactly what this computer last wrote or took:
        // the ledger both agree on, kept for comparing later.
        if (theirs.digest == mine.seal) {
          await _keepAgreed(found.copy, theirs.digest);
        }
        final copied = value.copiedAt;
        final move = decideFolderMove(
          identical: mine.digest == theirs.digest,
          changedHere: mine.seal != mine.digest,
          theirsSealed: theirs.sealed,
          mine: mine.computers.counters,
          theirs: theirs.computers.counters,
          // The first run of a build that keeps counts: the folder's file
          // is the one this computer wrote, by the time on it.
          theirsIsMyOldWrite:
              theirs.seal == null &&
              theirs.computers.counters.isEmpty &&
              mine.computers.counters.isEmpty &&
              copied != null &&
              found.modified.difference(copied).abs() <
                  const Duration(minutes: 2),
        );
        switch (move) {
          case FolderMove.nothing:
            await backups.db.adoptSeal(
              theirs.computers,
              theirs.digest,
              applied: theirs.applied,
              ledger: theirs.ledger,
            );
            return (standing: FolderStanding.ok, replaced: null);
          case FolderMove.take:
            return (standing: FolderStanding.newer, replaced: null);
          case FolderMove.ask:
            final plan = await _combinable(mine, found);
            if (plan == null) {
              return (standing: FolderStanding.apart, replaced: null);
            }
            if (plan.ops.isNotEmpty) {
              // Brought in once already and still not all here: never
              // again by itself.
              return (
                standing: theirs.digest == _broughtIn
                    ? FolderStanding.apart
                    : FolderStanding.combine,
                replaced: null,
              );
            }
            // Everything the folder's has is here already, and more.
            await _put(
              path,
              now,
              over: theirs.computers.counters,
              expected: stat,
              theirs: theirs,
              whole: true,
            );
            return (standing: FolderStanding.ok, replaced: null);
          case FolderMove.write:
            await _put(
              path,
              now,
              over: theirs.computers.counters,
              expected: stat,
              theirs: theirs,
              whole: true,
            );
            return (standing: FolderStanding.ok, replaced: null);
        }
      } on _FolderFileMoved {
        if (tries > 0) rethrow;
        _seen = null;
      }
    }
  }

  /// Whether the folder's ledger, which can't be read, may be written afresh
  /// by this member: another's write of it was cut short (an app closed on a
  /// phone halfway) and that one hasn't come back to it. Only once it has
  /// stood a day, and only when every change file there opens with this key
  /// and is of this ledger (a ledger under another key would come with files
  /// under it) and nothing this member hasn't read was cut from one.
  Future<bool> _mayMend(String path, FolderStat stat, DateTime now) async {
    final db = backups.db;
    final state = await db.syncState();
    if (!_stoodAt(stat.modified, now, _aDay)) return false;
    if (state.applied.isEmpty) return false;
    final unreadable = <String>[];
    final files = await readChangeFiles(
      io,
      path,
      backups.dataKey,
      scratch: await _changesLook(),
      butComputer: await _computerId(),
      afterSeq: state.applied,
      unreadable: unreadable,
      ledger: state.ledger,
      seen: _changeFiles,
      parts: _parts,
    );
    return unreadable.isEmpty &&
        files.isNotEmpty &&
        files.every(
          (f) =>
              f.header.ledger == state.ledger &&
              f.header.schema <= db.schemaVersion &&
              f.header.firstSeq <= (state.applied[f.header.computer] ?? 0) + 1,
        );
  }

  /// What the folder's ledger has that this computer's lacks, when the two
  /// were changed apart and can be combined: null when they can't, and the
  /// person is asked. They can't without the ledger both last agreed on
  /// (after a restore, or before this computer ever wrote one), when the
  /// folder's was written by a build that keeps no seal, or was saved by
  /// another version of the tables.
  Future<Combined?> _combinable(
    ({String digest, String shared, String? seal, SyncComputers computers})
    mine,
    FolderTheirs found, {
    bool again = false,
  }) async {
    final theirs = found.look;
    final pair = '${mine.digest}|${theirs.digest}';
    if (pair == _cantCombine && !again) return null;
    final cached = _plan;
    if (!again &&
        cached != null &&
        cached.catchUp == null &&
        cached.mine == mine.digest &&
        cached.theirs == theirs.digest) {
      return cached.found.conflict == null && !cached.found.asking
          ? cached.found
          : null;
    }
    _plan = null;
    final db = backups.db;
    if (mine.seal == null ||
        !theirs.sealed ||
        theirs.schemaVersion != db.schemaVersion) {
      return null;
    }
    try {
      final agreed = await _agreedFile();
      if (!agreed.existsSync()) return null;
      final was = await lookAtLedger(agreed, backups.dataKey);
      if (was.digest != mine.seal || was.schemaVersion != db.schemaVersion) {
        return null;
      }
      final at = _changed;
      final rows = await db.allRows();
      // Changed while it was read: the next look works it out.
      if (at != _changed) return null;
      final combined = combine(
        base: await readLedgerRows(agreed, backups.dataKey),
        mine: rows,
        theirs: await readLedgerRows(found.copy, backups.dataKey),
      );
      if (combined.conflict case final why?) {
        debugPrint('The two ledgers can’t be combined: $why');
      }
      _plan = _Plan(mine: mine.digest, theirs: theirs.digest, found: combined);
      // A row changed two ways can't be asked about from a whole file (a
      // build before change files): the person chooses a ledger.
      return combined.conflict == null && !combined.asking ? combined : null;
    } catch (e) {
      debugPrint('The two ledgers couldn’t be compared: $e');
      return null;
    }
  }

  /// Brings into this computer's ledger what the last look found the
  /// folder's to have ([FolderStanding.combine]), and writes the two
  /// together to the folder. This computer's ledger as it was is kept
  /// first. Null, with nothing changed, when the two are no longer the ones
  /// that were compared (something was changed here meanwhile: the next
  /// look works it out again) or can't be combined after all (then the
  /// person is asked).
  ///
  /// What both changed two ways is asked first ([FolderStanding.rows]);
  /// with [picks], the person's choice for each of [asks], it is worked out
  /// again with them and made with the rest.
  Future<CombinedIn?> bringIn(
    DateTime now, {
    Map<String, Pick>? picks,
  }) => _queued(() async {
    final path = value.path;
    var plan = _plan;
    final seen = _seen;
    if (path == null ||
        plan == null ||
        seen == null ||
        (plan.file == null && plan.theirs != seen.theirs.look.digest)) {
      return null;
    }
    if (picks != null) {
      final file = plan.file;
      if ((file == null && plan.catchUp == null) ||
          plan.found.asks.any((a) => !picks.containsKey(a.id))) {
        return null;
      }
      _picks[plan.theirs] = {...picks};
      final again = file != null
          ? await _planFor(file, plan.mine)
          : plan.differs
          ? await _differPlan(
              seen.theirs,
              await _computerId(),
              await backups.db.syncState(),
              plan.mine,
              now,
            )
          : await _catchUpPlan(
              seen.theirs,
              await _computerId(),
              await backups.db.syncState(),
              plan.mine,
              now,
            );
      if (again == null || again.found.asking || again.found.conflict != null) {
        _picks.remove(plan.theirs);
        return null;
      }
      plan = again;
      _plan = plan;
    }
    if (plan.found.conflict != null ||
        plan.found.asking ||
        (plan.found.ops.isEmpty &&
            plan.found.resolutions.isEmpty &&
            plan.taken.isEmpty &&
            plan.file == null &&
            plan.catchUp == null)) {
      return null;
    }
    final dir = (await backups.folder())!;
    await dir.create(recursive: true);
    final act = netAct([
      for (final c in plan.file?.changes ?? const <ChangeRecord>[]) ?c.act,
    ]);
    final before = await backups.keepBefore(
      now,
      act: act == null || act.undone ? null : act.act,
    );
    // The window says the version not kept is in Backups: the other's too,
    // which a phone keeps no copy of.
    if (plan.differs && picks != null) {
      await backups.keepFromFolder(seen.theirs.copy, now);
    }
    try {
      if (plan.found.ops.isNotEmpty ||
          plan.found.resolutions.isNotEmpty ||
          plan.file != null ||
          plan.catchUp != null) {
        await backups.db.applyCombined(
          plan.found.ops,
          onlyIfDigest: plan.mine,
          resolutions: [...plan.found.resolutions, ...plan.taken],
          applied: plan.file == null
              ? null
              : (computer: plan.computer!, seq: plan.upTo!),
          vector: plan.catchUp ?? const {},
          rowsCame: plan.file?.changes.any((c) => !c.isApplied) ?? true,
        );
      }
    } on ChangedSinceException {
      if (before.existsSync()) await before.delete();
      // The choices were for a ledger that is no longer this one: not
      // kept to be made by the next look without asking.
      if (picks != null) _picks.remove(plan.theirs);
      return null;
    } on CantCombineException {
      if (before.existsSync()) await before.delete();
      _cantCombine = '${plan.mine}|${plan.theirs}';
      _plan = null;
      value = CloudFolderState(
        path: path,
        copiedAt: value.copiedAt,
        standing: FolderStanding.apart,
      );
      return null;
    }
    _mine = null;
    _plan = null;
    if (plan.left) _ledgerNow = _left = true;
    if (plan.differs) _left = false;
    if (plan.told.isNotEmpty ||
        plan.left ||
        plan.differs ||
        (picks?.keys.any(_turns.containsKey) ?? false)) {
      for (final unit in plan.told) {
        _turns[unit] = (_turns[unit] ?? 0) + 1;
      }
      picks?.keys.forEach(_turns.remove);
      await _save();
    }
    if (plan.file == null && plan.catchUp == null) {
      _broughtIn = plan.theirs;
    }
    if (plan.catchUp != null) _picks.remove(plan.theirs);
    final header = plan.file?.header;
    return (
      before: before,
      transactions: plan.found.transactions,
      others: plan.found.others,
      alike: plan.found.alike,
      from: header == null
          ? seen.theirs.look
          : LedgerLook(
              schemaVersion: header.schema,
              digest: '',
              shared: '',
              seal: null,
              computers: SyncComputers(const {}, {
                header.computer: ?header.name,
              }),
              savedBy: header.computer,
              savedAt: header.writtenAt,
            ),
      modified: header?.writtenAt ?? seen.theirs.modified,
      quiet:
          plan.found.transactions == 0 &&
          plan.found.others == 0 &&
          plan.found.alike.isEmpty &&
          plan.found.cameBack.isEmpty &&
          act == null,
      payee: plan.found.payee,
      act: act,
      cameBack: plan.found.cameBack,
      stayed: act == null || act.undone ? const <String>[] : plan.found.stayed,
    );
  });

  // ---------- change files (step 3) ----------

  /// One look, on change files: this computer's own file is written when
  /// its log has grown; every other computer's file is read, and the first
  /// with changes not yet here is folded into what [combine] compares and
  /// left for the screen to bring in ([FolderStanding.combine]), or what
  /// both changed two ways asked first ([FolderStanding.rows]); with nothing
  /// pending, the folder's ledger is written afresh when this one holds
  /// everything it holds and more. Nothing is ever written over another
  /// computer's file.
  Future<({FolderStanding standing, File? replaced})> _syncLogs(
    DateTime now,
    String path,
    FolderTheirs found,
    ({String digest, String shared, String? seal, SyncComputers computers})
    mineAtFirst,
    SyncState state,
    FolderStat stat,
  ) async {
    var mine = mineAtFirst;
    final db = backups.db;
    final me = await _computerId();
    final theirs = found.look;
    if (theirs.shared == mine.shared) _left = false;
    // The folder's ledger isn't what its seal says: written blind by a
    // build before change files, or changed by hand. Nothing is written
    // over it, and the person is asked, as before.
    if (!theirs.sealed) {
      return (standing: FolderStanding.apart, replaced: null);
    }
    // Which ledger. One that has never said takes the folder's; two that
    // say differently are two ledgers, and nothing of either is folded into
    // the other (step 5 tells an erase apart and asks in its own words).
    var ledger = state.ledger;
    _otherLedger =
        ledger != null && theirs.ledger != null && theirs.ledger != ledger;
    if (ledger == null && theirs.ledger != null) {
      ledger = theirs.ledger;
      await db.setPreference(SyncKeys.ledger, ledger);
    } else if (_otherLedger) {
      return (standing: FolderStanding.apart, replaced: null);
    }
    // Written whole there by the older look (a computer's first write after
    // upgrading, whose log never saw the changes it made before; "keep this
    // computer's ledger"): taken whole, as the older look would, when it
    // holds every change of this computer's; otherwise asked about, as a
    // ledger changed on two computers.
    if (theirs.whole != null &&
        theirs.whole != state.whole &&
        !theirs.whole!.startsWith('$me|')) {
      return (
        standing: (theirs.applied[me] ?? 0) >= state.lastSeq
            ? FolderStanding.newer
            : FolderStanding.apart,
        replaced: null,
      );
    }
    _parts.look(now);
    final missedBefore = {..._parts.missing};
    _publishHeld = false;
    await _publish(path, me, state, mine.shared, now);
    final unreadable = <String>[];
    final awaited = <ChangeFileHeader>[];
    final files = await readChangeFiles(
      io,
      path,
      backups.dataKey,
      scratch: await _changesLook(),
      awaited: awaited,
      butComputer: me,
      afterSeq: state.applied,
      unreadable: unreadable,
      ledger: ledger,
      seen: _changeFiles,
      parts: _parts,
    );
    if (!mapEquals(missedBefore, _parts.missing)) await _save();
    // How far of this computer's own changes every other computer of this
    // ledger (seen lately) has applied, for a phone to say what the others
    // don't have yet; null while no other computer has written a file.
    int? seenOfMine;
    for (final h in [for (final f in files) f.header, ...awaited]) {
      if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
      if (h.knowsCuts && now.difference(h.writtenAt) > awayAfter) continue;
      final had = h.applied[me] ?? 0;
      if (seenOfMine == null || had < seenOfMine) seenOfMine = had;
    }
    _seenOfMine = seenOfMine;
    final writer = theirs.savedBy;
    final wrote = theirs.applied[writer] ?? 0;
    // Not for ever: the file may have been taken out of the folder. One in use
    // has written the ledger again by then.
    _writerAwaited =
        now.difference(theirs.savedAt ?? found.modified) <= inUse &&
        writer != null &&
        writer != me &&
        wrote > 0 &&
        !files.any(
          (f) => f.header.computer == writer && f.header.lastSeq >= wrote,
        );
    var held = false;
    // The folder's ledger doesn't hold another's changes up to its cut: the
    // one kind of [held] the catch-up below can't go past.
    var cutHeld = false;
    var takeWhole = false;
    var names = false;
    // Another member of this ledger wrote its file lately: one that may yet
    // bring this computer's changes in.
    var othersLately = false;
    // The catch-up (step 5), looked for before any file is held or settled:
    // with three members or more, the others' files rest on each other's
    // changes this computer missed, and are held for ever if looked at
    // first (#451). What they hold is in the folder's ledger, taken whole
    // below; their changes since come in on the next look, on top of it.
    for (final f in files) {
      final h = f.header;
      if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
      if (now.difference(h.writtenAt) <= awayAfter) othersLately = true;
      if (f.changes.isEmpty) continue;
      // Compacted past what is here: the writer cut its log once the
      // folder's ledger and every computer seen lately held it, and this
      // one was away. Known by the note at the cut, which a reader gets only
      // when it is behind it. A folder's ledger that doesn't hold up to the
      // cut yet hasn't finished arriving (the small file came first):
      // waited for.
      if (f.changes.first case final c
          when c.isApplied && c.before?[cutKey] is int) {
        if ((theirs.applied[h.computer] ?? 0) < (c.before![cutKey] as int)) {
          held = true;
          cutHeld = true;
        } else {
          takeWhole = true;
        }
        continue;
      }
      // What came before the file's first change was dropped by its writer
      // (a ledger taken whole from the folder), and the folder's ledger
      // holds it: this computer is behind it.
      final have = state.applied[h.computer] ?? 0;
      if (have > 0 &&
          have + 1 < h.firstSeq &&
          (theirs.applied[h.computer] ?? 0) >= h.firstSeq - 1) {
        takeWhole = true;
      }
    }
    // What is applied, kept up as the look goes.
    final applied = {...state.applied};
    // Round the files until a round takes nothing more in: a file waiting
    // on another member's changes may be able to go on once another file
    // has brought them (#765). Each round reads each file from what is
    // applied of its writer so far, and only as far as it rests on what is
    // here.
    final heldBefore = held;
    _Plan? askLater;
    for (var moved = true; moved;) {
      moved = false;
      held = heldBefore;
      askLater = null;
      for (final whole in files) {
        final h = whole.header;
        final f = whole.after(applied[h.computer] ?? 0);
        if (h.name != null && _names[h.computer] != h.name) {
          _names[h.computer] = h.name!;
          names = true;
        }
        if (h.schema > db.schemaVersion) {
          return (standing: FolderStanding.newerApp, replaced: null);
        }
        // Another ledger's file: nothing of it is this ledger's to take. The
        // question is the other computer's, whose folder ledger differs.
        if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
        _members[h.computer] = h.name;
        // Taken whole below: nothing of the others' is settled first.
        if (takeWhole) continue;
        if (f.changes.isEmpty) {
          // Nothing to take, but its numbers may have moved on (a log cleared
          // when it took the folder's ledger whole): this ledger holds all of
          // it, up to there.
          if ((applied[h.computer] ?? 0) < h.lastSeq) {
            await db.markApplied(h.computer, h.lastSeq);
            applied[h.computer] = h.lastSeq;
            moved = true;
          }
          continue;
        }
        // Compacted past what is here, and the folder's ledger doesn't hold
        // up to the cut yet (looked for above): waited for.
        if (f.changes.first case final c
            when c.isApplied && c.before?[cutKey] is int) {
          held = true;
          cutHeld = true;
          continue;
        }
        // Its changes may rest on another computer's that aren't here yet:
        // only those that don't are taken, so a change never names a row that
        // hasn't come; the rest wait. Worked out before anything is passed
        // over (code review): a file held here may be waiting for the
        // folder's ledger that holds what its writer dropped, and passing
        // those over now would lose them.
        final ready = f.readyFor(me, applied);
        if (ready == 0) {
          held = true;
          continue;
        }
        // What came before the file's first change was dropped by its writer
        // (a ledger taken whole from the folder). When the folder's ledger
        // doesn't hold those changes either, nobody does, and they are passed
        // over; when it does, this computer is behind it and takes it whole
        // below.
        final have = applied[h.computer] ?? 0;
        if (have > 0 && have + 1 < h.firstSeq) {
          if ((theirs.applied[h.computer] ?? 0) < h.firstSeq - 1) {
            await db.markApplied(h.computer, h.firstSeq - 1);
            applied[h.computer] = h.firstSeq - 1;
            moved = true;
          } else {
            takeWhole = true;
            continue;
          }
        }
        if (ready < f.changes.length) held = true;
        final part = f.part(ready);
        // A whole ledger put in there by a build before 0.110, or another
        // ledger's file restored (step 5 makes a restore of this ledger and
        // an erase ordinary changes): the whole-ledger question.
        if (part.changes.any((c) => c.isMarker)) {
          return (standing: FolderStanding.apart, replaced: null);
        }
        // Null: this ledger changed while it was read; once more, then the
        // next look.
        final plan =
            await _planFor(part, mine.digest) ??
            await _planFor(part, mine.digest);
        if (plan == null) return (standing: FolderStanding.ok, replaced: null);
        if (plan.found.conflict != null) {
          return (standing: FolderStanding.apart, replaced: null);
        }
        if (plan.found.asking) {
          // Only a part of the file, and it would ask: the rest of it may
          // hold the writer's own answer, once what it rests on comes from
          // another file (code review). Asked only when a round moves
          // nothing else.
          if (part.partial) {
            askLater = plan;
            held = true;
            continue;
          }
          _plan = plan;
          return (standing: FolderStanding.rows, replaced: null);
        }
        final found = plan.found;
        if (found.transactions == 0 &&
            found.others == 0 &&
            found.alike.isEmpty &&
            found.resolutions.isEmpty &&
            plan.taken.isEmpty) {
          // Nothing the person would call a change: everything it changed is
          // here already, or the two made the same rows and only when each
          // wrote them differs. Settled here, with nothing to say.
          try {
            await db.applyCombined(
              found.ops,
              onlyIfDigest: mine.digest,
              applied: (computer: h.computer, seq: plan.upTo!),
              rowsCame: part.changes.any((c) => !c.isApplied),
            );
          } on ChangedSinceException {
            return (standing: FolderStanding.ok, replaced: null);
          } on CantCombineException {
            _cantCombine = '${mine.digest}|${plan.theirs}';
            return (standing: FolderStanding.apart, replaced: null);
          }
          if (plan.left) {
            _ledgerNow = _left = true;
            await _save();
          }
          applied[h.computer] = plan.upTo!;
          mine = await db.sealState();
          _mine = mine;
          moved = true;
          continue;
        }
        _plan = plan;
        return (standing: FolderStanding.combine, replaced: null);
      }
    }
    // Nothing else moved: the part's question is asked after all.
    if (askLater != null) {
      if (names) await _save();
      _plan = askLater;
      return (standing: FolderStanding.rows, replaced: null);
    }
    if (names) await _save();
    if (unreadable.isEmpty) {
      await db.compactChanges(
        compactionCut(
          me: me,
          ledger: ledger,
          folder: theirs.applied,
          files: [for (final f in files) f.header],
          now: now,
        ),
      );
    }
    // The folder's ledger is behind this one: written afresh. Ahead on a
    // computer whose file didn't come: waited for, unless it holds every
    // change of this computer's, when it is taken in whole.
    // What was applied meanwhile is written down in the log (step 4): the
    // file says so before the folder's ledger does.
    final latest = await db.syncState();
    await _publish(path, me, latest, mine.shared, now);
    final vector = {...applied, me: latest.lastSeq};
    final covered = (theirs.applied[me] ?? 0) >= latest.lastSeq;
    // Nothing more can be taken from the files: they rest on each other's
    // changes this computer never read, and each may have dropped those once
    // the folder's ledger held them, so waiting would be for good (#865). That
    // ledger, further on than this one, is taken instead: at once when
    // nothing here would be lost, and with this computer's changes made on it
    // once it has stood, since the missing file may only be on its way.
    if (held &&
        !takeWhole &&
        !cutHeld &&
        theirs.applied.entries.any((e) => e.value > (vector[e.key] ?? 0))) {
      final holdsAll =
          covered &&
          applied.entries.every(
            (e) => e.key == me || (theirs.applied[e.key] ?? 0) >= e.value,
          );
      takeWhole = holdsAll || _folderStood(found, now, _aWhile);
    }
    if (takeWhole) {
      if (covered) return (standing: _whole, replaced: null);
      // Not for ever either way: a file nobody can open may never be
      // replaced, and the member about may be waiting on this one (#865).
      if ((unreadable.isNotEmpty || (cutHeld && othersLately)) &&
          !_folderStood(found, now, _aDay)) {
        return (standing: FolderStanding.arriving, replaced: null);
      }
      // The folder's ledger doesn't hold up to another's cut, and no
      // member has written lately to put a newer one there: once it has
      // stood unchanged a while (it isn't still coming down), it was put
      // back older. Waited for, it would be for good (#451): the
      // whole-ledger question.
      if (cutHeld) {
        return (
          standing: _folderStood(found, now, _aWhile)
              ? FolderStanding.apart
              : FolderStanding.arriving,
          replaced: null,
        );
      }
      // Back with changes of its own the folder's ledger lacks: that ledger
      // is taken with them made on it, here, rather than waiting for
      // another computer to bring them in, which may never come back (#451).
      // When the folder's version of a row was changed is known where a
      // change file still holds that change and the folder's ledger holds
      // it too; one from before its writer's cut is in no file, and its
      // question says no time (#451).
      final theirsAt = <String, int>{};
      for (final f in files) {
        final h = f.header;
        if (h.ledger != null && ledger != null && h.ledger != ledger) continue;
        final inFolder = theirs.applied[h.computer] ?? 0;
        for (final c in f.changes) {
          if (c.isMarker || c.isApplied || c.seq > inFolder) continue;
          final k = _rowKey(c);
          if (c.atMs > (theirsAt[k] ?? 0)) theirsAt[k] = c.atMs;
        }
      }
      final plan = await _catchUpPlan(
        found,
        me,
        latest,
        mine.digest,
        now,
        theirsAt: theirsAt,
        files: [
          for (final f in files)
            '${f.header.computer}:${f.header.lastSeq}:'
                '${f.header.writtenAt.microsecondsSinceEpoch}',
        ].join(','),
      );
      if (plan == null) {
        return (standing: FolderStanding.arriving, replaced: null);
      }
      if (plan.found.conflict != null) {
        // Something both changed that can't be asked row by row, or a
        // folder's ledger that lacks something. While another member is
        // about, it may yet bring this computer's changes in or write that
        // ledger afresh: waited for, but not for ever, since it may be shut,
        // or waiting on this one the same way (#865).
        final wait = switch ((plan.folderBehind, othersLately)) {
          (true, true) => _aDay,
          (true, false) || (false, true) => _aWhile,
          (false, false) => Duration.zero,
        };
        return (
          standing: wait == Duration.zero || _folderStood(found, now, wait)
              ? FolderStanding.apart
              : FolderStanding.arriving,
          replaced: null,
        );
      }
      _plan = plan;
      return (
        standing: plan.found.asking
            ? FolderStanding.rows
            : FolderStanding.combine,
        replaced: null,
      );
    }
    final behind = theirs.applied.entries.where(
      (e) => e.value > (vector[e.key] ?? 0),
    );
    if (behind.isEmpty) {
      final differs = await _differPlan(found, me, latest, mine.digest, now);
      if (differs != null) {
        _plan = differs;
        return (
          standing: differs.found.conflict != null
              ? FolderStanding.apart
              : differs.found.asking
              ? FolderStanding.rows
              : FolderStanding.combine,
          replaced: null,
        );
      }
      // Another that has read the very same changes says it holds something
      // else. The folder's ledger is written now if it isn't this one's: the
      // other compares its own with it, and asks ([_differPlan]).
      final apart = files.any(
        (f) => f.header.holdsOther(
          ledger: ledger,
          schema: db.schemaVersion,
          applied: vector,
          digest: mine.shared,
        ),
      );
      // Written afresh when it lacks something this one holds, but not for
      // every change (the change files carry each): one that stands a day is
      // new enough.
      final stood = now.difference(theirs.savedAt ?? found.modified).abs();
      final old = stood >= ledgerEvery;
      // Not for a setting each keeps its own of, or two computers that hold
      // another would write over each other's at every look.
      final rowsDiffer =
          theirs.digest != mine.digest &&
          !(theirs.shared == mine.shared &&
              sameApplied(theirs.applied, vector));
      // An older one came to lie over the one this log was cut by (two
      // written at once, a version put back): what was cut is in no file
      // there, and this member may be the only one who knows. Whoever would
      // join now couldn't.
      final cutBelow =
          (theirs.applied[me] ?? 0) < max(await db.logCutAt(), _sealedTo);
      // A lot at once (an import), with nothing in the ledger there yet to
      // seal: every change after it would write all of that again.
      final sealedLast = max(
        await db.logCutAt(),
        _sealed.lastOrNull?.last ?? 0,
      );
      final muchNew =
          (_sealed.lastOrNull?.last ?? 0) <= _sealedTo &&
          (theirs.applied[me] ?? 0) <= sealedLast &&
          ((await io.stat(path, changeFileName(me)))?.size ?? 0) >
              ledgerSoonOver;
      // Not before the change file is out, which says so first.
      // Two phones that don't match have no computer to write it, and it is
      // what the question between them is read from.
      if ((writesLedger || stood >= phoneEvery || apart && old || cutBelow) &&
          !_publishHeld &&
          (apart && !sameApplied(theirs.applied, vector) ||
              rowsDiffer &&
                  (old ||
                      cutBelow ||
                      muchNew ||
                      _ledgerNow ||
                      apart ||
                      // Whoever sets up from the folder now would start from
                      // the ledger as it was before.
                      await db.actedSince(theirs.applied[me] ?? 0) ||
                      theirs.schemaVersion < db.schemaVersion))) {
        await _put(
          path,
          now,
          over: theirs.computers.counters,
          expected: stat,
          theirs: theirs,
        );
      }
      if (!held && unreadable.isEmpty && !_publishHeld) {
        await _seal(path, me, theirs, files, mine.shared, now);
        await _clearGone(path, vector, theirs, files, now);
      }
      return (
        standing: held || unreadable.isNotEmpty
            ? FolderStanding.arriving
            : apart
            ? FolderStanding.differs
            : _publishHeld
            ? FolderStanding.failing
            : FolderStanding.ok,
        replaced: null,
      );
    }
    if (held || unreadable.isNotEmpty) {
      return (standing: FolderStanding.arriving, replaced: null);
    }
    if (covered) return (standing: _whole, replaced: null);
    return (standing: FolderStanding.arriving, replaced: null);
  }

  /// Writes this computer's change file when its log has grown or its
  /// vector moved since the file was last written.
  Future<void> _publish(
    String path,
    String me,
    SyncState state,
    String digest,
    DateTime now,
  ) async {
    final vector = encodeApplied({...state.applied, me: state.lastSeq});
    final name = changeFileName(me);
    final db = backups.db;
    // Cut past a part, or a log begun again: the parts say nothing of it.
    final cut = await db.logCutAt();
    final begins = await db.firstChangeSeq();
    if (_sealedTo > state.lastSeq ||
        // Taking the folder's ledger empties the log: changes after the last
        // part may be in neither, and the file mustn't say they are.
        _sealed.isNotEmpty &&
            cut == 0 &&
            (begins == 0
                ? state.lastSeq > _sealedTo
                // Before the change file leaves anything to a part, the log
                // must still begin where the first one does. That needn't be
                // at change 1: a ledger taken whole from the folder goes on
                // from its number, with no note of a cut.
                : begins >
                      (_sealedTo > 0 ? _sealedTo + 1 : _sealed.first.first))) {
      _sealed = [];
      _sealedTo = 0;
      _partsSeen = null;
    }
    final sealed = _sealedTo > cut;
    final first = sealed ? _sealedTo + 1 : begins;
    final sealedFrom = sealed
        ? _sealed.where((p) => p.last > cut).firstOrNull?.first
        : null;
    _name ??= await access.computerName();
    // What else the file says, and its form.
    final says = '3|${state.ledger}|$_name|$sealedFrom|$digest';
    if (_publishedSays == says &&
        _publishedSeq == state.lastSeq &&
        _publishedFirst == first &&
        _publishedVector == vector &&
        _publishedAt != null &&
        _publishedSchema == db.schemaVersion &&
        now.difference(_publishedAt!).abs() < const Duration(days: 7) &&
        await _isPublished(path, name)) {
      return;
    }
    try {
      _changesTries.start(now);
    } on _TooSoon {
      _publishHeld = true;
      return;
    }
    _publishedThere = false;
    final bytes = await writeChangeFile(
      io,
      path,
      name,
      backups.dataKey,
      ChangeFileHeader(
        computer: me,
        name: _name,
        ledger: state.ledger,
        schema: db.schemaVersion,
        applied: {...state.applied, me: state.lastSeq},
        lastSeq: state.lastSeq,
        writtenAt: now,
        digest: digest,
        sealedFrom: sealedFrom,
      ),
      sealed ? await db.changesFrom(_sealedTo) : await db.changesSince(0),
      scratch: await _scratch(),
    );
    _changesTries.clear();
    final told = max(_publishedSeq, _putSeq);
    final more = told >= 0 && state.lastSeq > told;
    _publishedSeq = state.lastSeq;
    _publishedFirst = first;
    _publishedAt = now;
    _publishedVector = vector;
    _publishedSays = says;
    _publishedSchema = db.schemaVersion;
    _publishedHash = '${sha256.convert(bytes)}';
    _publishedThere = true;
    // Every change is in the folder now, whatever its whole ledger holds.
    if (more && value.path == path) {
      value = CloudFolderState(
        path: path,
        copiedAt: now,
        standing: value.standing,
        stuck: value.stuck,
        awaiting: value.awaiting,
      );
    }
    await _save();
  }

  /// Moves the older of this computer's changes out of its change file into
  /// a sealed part, written once (#865), and takes out the parts nobody needs
  /// any more. At the end of a look with nothing waiting.
  ///
  /// Nothing is sealed that the folder's ledger ([theirs], as read at this
  /// look) doesn't hold, or that a build before parts, in use, hasn't read: to
  /// that one the change file then looks compacted, and it takes the ledger.
  Future<void> _seal(
    String path,
    String me,
    LedgerLook theirs,
    List<ChangeFile> files,
    String digest,
    DateTime now,
  ) async {
    final db = backups.db;
    try {
      final cut = await db.logCutAt();
      final done = _sealed.where((p) => p.last <= cut).toList();
      if (done.isNotEmpty) {
        // The change file says so first.
        await _publish(path, me, await db.syncState(), digest, now);
        if (_publishHeld) return;
        for (final p in done) {
          await _deletePart(path, partFileName(me, p.first, p.last));
        }
        _sealed = [
          for (final p in _sealed)
            if (p.last > cut) p,
        ];
        await _save();
      }
      if (_partsSeen == null ||
          now.difference(_partsSeen!).abs() >= const Duration(days: 1)) {
        final mine = [
          for (final name in await io.names(path))
            if (partOfName(name) case final p? when p.computer == me)
              (name: name, first: p.first, last: p.last),
        ];
        // One taken out by someone, or by the sync service: this log still
        // holds what was in it, and the change file does again.
        final gone = _sealed.indexWhere(
          (p) => !mine.any((m) => m.first == p.first && m.last == p.last),
        );
        if (gone >= 0) {
          _sealed = _sealed.sublist(0, gone);
          _sealedTo = min(_sealedTo, _sealed.lastOrNull?.last ?? 0);
          await _save();
          await _publish(path, me, await db.syncState(), digest, now);
          if (_publishHeld) return;
        }
        // Left by settings that were lost, or by a sync service that brought
        // one back: the change file and the parts known here hold it all.
        for (final m in mine) {
          if (!_sealed.any((p) => p.first == m.first && p.last == m.last)) {
            await _deletePart(path, m.name);
          }
        }
        _partsSeen = now;
      }
      await _moveOlder(now);
      final last = _sealed.lastOrNull;
      // One at a time, and only once it has had the start of the change file.
      if (last != null && last.last > _sealedTo) {
        if (now.difference(last.at).abs() < partLead) return;
        final name = partFileName(me, last.first, last.last);
        if (await io.stat(path, name) == null) {
          _sealed.removeLast();
          await _save();
          return;
        }
        _sealedTo = last.last;
        await _save();
        await _publish(path, me, await db.syncState(), digest, now);
        await _moveOlder(now);
        return;
      }
      // Nor what this log no longer has.
      final from = max(max(cut, _sealedTo), await db.firstChangeSeq() - 1);
      var to = min(theirs.applied[me] ?? 0, await db.lastChangeSeq());
      for (final f in files) {
        final h = f.header;
        if (h.knowsParts) continue;
        // One before 0.109 passes over a cut unseen, however long it is
        // silent, unless its tables are too old for the folder's ledger.
        final wouldMiss = !h.knowsCuts && h.schema >= theirs.schemaVersion;
        if (now.difference(h.writtenAt).abs() > inUse && !wouldMiss) continue;
        if (h.ledger != null &&
            theirs.ledger != null &&
            h.ledger != theirs.ledger) {
          continue;
        }
        to = min(to, h.applied[me] ?? 0);
      }
      if (to <= from) return;
      final size = (await io.stat(path, changeFileName(me)))?.size ?? 0;
      final log = await db.changesSince(from);
      final oldest = DateTime.fromMillisecondsSinceEpoch(log.first.atMs);
      if (size <= sealOver && now.difference(oldest) < sealAfter) return;
      final rows = [
        for (final r in await db.changesFrom(from))
          if (r.seq <= to) r,
      ];
      if (rows.lastOrNull?.seq != to) return;
      final first = firstSeqOf(rows);
      final state = await db.syncState();
      final name = partFileName(me, first, to);
      // A folder that won't take it isn't written to at every look.
      _partTries.start(now);
      try {
        await writeSealedPart(
          io,
          path,
          name,
          backups.dataKey,
          ChangeFileHeader(
            computer: me,
            name: _name,
            ledger: state.ledger,
            schema: db.schemaVersion,
            applied: {...state.applied, me: to},
            lastSeq: to,
            writtenAt: now,
          ),
          rows,
          scratch: await _scratch(),
        );
      } catch (_) {
        await io.delete(path, name);
        rethrow;
      }
      _partTries.clear();
      _sealed.add((first: first, last: to, at: now));
      await _save();
    } on _TooSoon {
      return;
    } catch (e) {
      // Not sealed, so the change file still holds it all: tried again.
      debugPrint('This computer’s changes couldn’t be sealed: $e');
    }
  }

  /// Moves this computer's changes that are in its parts out of the ledger's
  /// file, which is copied whole at every backup (#865).
  Future<void> _moveOlder(DateTime now) async {
    final db = backups.db;
    if (_sealedTo <= await db.logCutHere()) {
      // The room, when the app was closed or the disk full before it was
      // given back.
      if (_shrinkTried) return;
      _shrinkTried = true;
      try {
        await db.shrinkIfMostlyEmpty();
      } catch (e) {
        debugPrint('The ledger’s file couldn’t be made smaller: $e');
      }
      return;
    }
    try {
      _moveTries.start(now);
      final size = await db.logSize();
      // A phone has no list to open such a copy from, and little room.
      if (writesLedger && size > ledgerSoonOver) {
        await backups.keepHistoryOnce(now);
      }
      await db.moveOlderChanges(_sealedTo);
      await db.shrinkIfMostlyEmpty();
      _moveTries.clear();
    } on _TooSoon {
      return;
    } catch (e) {
      debugPrint('Older changes couldn’t be moved out of the ledger: $e');
    }
  }

  /// One that can't be deleted now is tried again another day.
  Future<void> _deletePart(String path, String name) async {
    try {
      await io.delete(path, name);
    } catch (e) {
      debugPrint('A sealed part couldn’t be deleted: $e');
    }
  }

  /// Takes the files of a device gone for [goneAfter] out of the folder, once
  /// the ledger there, this computer and every other in use hold all that is
  /// in them (owner, 2026-12-26). A computer's to do, as writing that ledger
  /// is. Not at the first look that finds one: on a computer long shut, every
  /// file is old until the sync service has caught up.
  Future<void> _clearGone(
    String path,
    Map<String, int> vector,
    LedgerLook theirs,
    List<ChangeFile> files,
    DateTime now,
  ) async {
    if (!writesLedger) return;
    final silentBefore = {..._silent};
    _silent.clear();
    for (final f in files) {
      final gone = f.header;
      if (now.difference(gone.writtenAt) < goneAfter) continue;
      if (gone.ledger == null || gone.ledger != theirs.ledger) continue;
      bool holds(Map<String, int> applied) =>
          (applied[gone.computer] ?? 0) >= gone.lastSeq;
      if (!holds(theirs.applied) || !holds(vector)) continue;
      if (files.any(
        (o) =>
            o.header.computer != gone.computer &&
            now.difference(o.header.writtenAt) <= awayAfter &&
            !holds(o.header.applied),
      )) {
        continue;
      }
      final before = silentBefore[gone.computer];
      final since = before?.seq == gone.lastSeq ? before!.since : now;
      if (now.difference(since) < goneSeenFor) {
        _silent[gone.computer] = (seq: gone.lastSeq, since: since);
        continue;
      }
      try {
        final names = await io.names(path);
        // One further on than its change file: that one is still to come.
        if (names.any((n) {
          final p = partOfName(n);
          return p?.computer == gone.computer && p!.last > gone.lastSeq;
        })) {
          continue;
        }
        for (final name in names) {
          if (computerOfChangeFile(name) == gone.computer ||
              partOfName(name)?.computer == gone.computer) {
            await io.delete(path, name);
          }
        }
      } catch (e) {
        debugPrint('A gone device’s files couldn’t be taken out: $e');
      }
    }
    if (!mapEquals(silentBefore, _silent)) await _save();
  }

  /// Whether the change file in the folder is the one this computer last
  /// wrote. Read once in a run; after that it only has to be there.
  Future<bool> _isPublished(String path, String name) async {
    if (_publishedThere) return await io.stat(path, name) != null;
    final Uint8List? bytes;
    try {
      bytes = await io.read(path, name);
    } catch (e) {
      // Taken off this computer by the sync service, and no way to get it
      // now: written again, as if it weren't there.
      debugPrint('This computer’s change file couldn’t be read: $e');
      return false;
    }
    return _publishedThere =
        bytes != null && '${sha256.convert(bytes)}' == _publishedHash;
  }

  /// Another computer's changes, folded into what [combine] compares with
  /// this ledger's rows, and compared.
  /// Null when this ledger changed while it was read (the next look works
  /// it out again).
  Future<_Plan?> _planFor(ChangeFile f, String mineDigest) async {
    final key = '${f.header.computer}|${f.changes.last.seq}';
    if ('$mineDigest|$key' == _cantCombine) {
      return _Plan(
        mine: mineDigest,
        theirs: key,
        found: const Combined.conflict('refused by the ledger'),
        file: f,
      );
    }
    final at = _changed;
    final rows = await backups.db.allRows();
    // This computer's own changes since the other last saw its ledger,
    // which the other can't have.
    final me = await _computerId();
    final since = [
      for (final c in await backups.db.changesSince(f.seenOf(me)))
        ChangeRecord.fromRow(c),
    ];
    if (at != _changed) return null;
    const keyOf = _rowKey;
    // When each row was last changed, for what a question says.
    Map<String, int> lastChanged(List<ChangeRecord> changes) {
      final out = <String, int>{};
      for (final c in changes) {
        final k = keyOf(c);
        if (c.atMs > (out[k] ?? 0)) out[k] = c.atMs;
      }
      return out;
    }

    // What the other had of this computer's when it made each change, and
    // this one of the other's.
    final knew = f.knewOf(me), knewAll = f.knewAll();
    final theirs = [
      for (final (i, c) in f.changes.indexed)
        if (!c.isMarker) _fold(c, knew: knew[i], knewAll: knewAll[i]),
    ];
    final log = await backups.db.changesSince(0);
    final all = [for (final c in log) ChangeRecord.fromRow(c)];
    final mine = <FoldChange>[];
    final cut = log.isEmpty
        ? 0
        : cutOfNote(log.first.op, log.first.before) ?? 0;
    // What it had when the log was cut isn't in it.
    var had = cut == 0 ? const <String, int>{} : null;
    for (final c in all) {
      if (c.isApplied) had = c.vector;
      if (c.isMarker) continue;
      mine.add(
        _fold(
          c,
          knew: had == null ? null : had[f.header.computer] ?? 0,
          knewAll: had,
        ),
      );
    }
    Row? rowIn(LedgerRows of, String table, Row key) =>
        (of[table] ?? const <Row>[])
            .where((r) => combineKeys[table]!.every((k) => r[k] == key[k]))
            .firstOrNull;
    // Both answered the same question before either saw the other's answer:
    // settled the same way on both ([crossedAnswers]).
    final crossed = crossedAnswers(
      mine,
      theirs,
      me: me,
      them: f.header.computer,
      turns: _turns,
      here: (table, key) => rowIn(rows, table, key),
    );
    if (crossed.units.isNotEmpty) {
      debugPrint(
        '${crossed.units.length} answers crossed with ${f.header.computer}',
      );
    }
    final agreed = agreedUpTo(mine, theirs);
    final theirChanges = [
      for (final c in theirs)
        if (!combineKeys.containsKey(c.tbl) ||
            !crossed.units.contains(unitOf(c)) &&
                c.seq > (agreed[unitOf(c)] ?? 0))
          c,
    ];
    final folded = foldChanges(
      rows,
      theirChanges,
      mineSince: [
        for (final c in since)
          if (!c.isMarker) _fold(c),
      ],
      // Which of this computer's changes made a row as it is here.
      mineAll: [
        for (final c in all)
          if (c.op != 'restore' && c.op != 'erase') _fold(c),
      ],
      cut: cut,
    );
    // Written down as this computer's answer, from its version to what it
    // is now, so the other computers take it.
    final taken = <Resolution>[];
    void put(LedgerRows of, CrossedRow r, Row? row) {
      final list = of[r.table] ??= [];
      list.removeWhere(
        (x) => combineKeys[r.table]!.every((k) => x[k] == r.key[k]),
      );
      if (row != null) list.add({...row});
    }

    for (final r in crossed.asked) {
      final same = sameRow(r.here, r.after);
      put(folded.base, r, same ? r.here : neither(r.here, r.after));
      put(folded.theirs, r, r.after);
      if (!same) folded.madeUp.add('${r.table}|${r.key.values.join('|')}');
    }
    for (final r in crossed.rows) {
      put(folded.base, r, r.here);
      put(folded.theirs, r, r.after);
    }
    for (final r in crossed.told) {
      final key = {for (final k in combineKeys[r.table]!) k: r.key[k]};
      // As an answer that gives this computer's version up is written.
      if (!sameRow(r.here, r.after)) {
        taken.add(Resolution(r.table, key, r.here, r.after));
      }
      taken.add(Resolution(r.table, key, r.there, r.after));
    }
    final madeHere = <Object?>{
      for (final c in since)
        if (c.tbl == 'transactions' && c.op == 'insert') c.pk['id'],
    };
    final found = combine(
      base: folded.base,
      mine: rows,
      theirs: folded.theirs,
      madeHere: madeHere,
      madeUp: folded.madeUp,
      picks: _picks[key] ?? const {},
      logged: true,
      mineAt: lastChanged(since),
      theirsAt: lastChanged(f.changes),
    );
    if (found.conflict case final why?) {
      debugPrint('${f.header.computer}’s changes can’t be brought in: $why');
    }
    return _Plan(
      mine: mineDigest,
      theirs: key,
      found: found,
      file: f,
      taken: taken,
      crossedLeft: crossed.left.isNotEmpty,
      told: crossed.toldOf,
    );
  }

  /// The rows of the folder's ledger in the tables this build has: one an
  /// older build wrote is upgraded first, in a copy of its own. Without that
  /// the first computer updated would wait for another to be.
  Future<LedgerRows> _rowsAsHere(FolderTheirs found, DateTime now) async {
    if (found.look.schemaVersion == backups.db.schemaVersion) {
      return readLedgerRows(found.copy, backups.dataKey);
    }
    final upgraded = await backups.inspect(found.copy.path, now);
    try {
      return await readLedgerRows(upgraded.file, backups.dataKey);
    } finally {
      await backups.discard(upgraded);
    }
  }

  /// The other computers' changes this ledger holds and the folder's,
  /// [theirs], doesn't, each after what it rests on. Null when their files
  /// don't hold all of them any more.
  Future<List<({String computer, FoldChange change})>?> _lackedInFolder(
    String me,
    SyncState state,
    LedgerLook theirs,
  ) async {
    final behind = {
      for (final e in state.applied.entries)
        if (e.key != me && (theirs.applied[e.key] ?? 0) < e.value)
          e.key: e.value,
    };
    if (behind.isEmpty) return const [];
    final has = {...theirs.applied};
    final files = {
      for (final f in await readChangeFiles(
        io,
        value.path!,
        backups.dataKey,
        scratch: await _changesLook(),
        butComputer: me,
        afterSeq: has,
        ledger: state.ledger,
        // Read again only when a file changed: this runs at each look.
        seen: _changeFiles,
        parts: _parts,
      ))
        f.header.computer: f,
    };
    for (final e in behind.entries) {
      final f = files[e.key];
      final h = f?.header;
      if (f == null ||
          (h!.ledger != null && h.ledger != state.ledger) ||
          h.lastSeq < e.value ||
          h.firstSeq > (has[e.key] ?? 0) + 1 ||
          f.changes.any((c) => c.isMarker && c.seq <= e.value)) {
        return null;
      }
    }
    final out = <({String computer, FoldChange change})>[];
    for (var moved = true; moved && behind.isNotEmpty;) {
      moved = false;
      for (final e in [...behind.entries]) {
        final left = files[e.key]!.after(has[e.key] ?? 0);
        final ready = left
            .part(left.readyFor(me, has))
            .changes
            .where((c) => c.seq <= e.value)
            .toList();
        if (ready.isEmpty) continue;
        moved = true;
        out.addAll([
          for (final c in ready)
            if (!c.isApplied) (computer: e.key, change: _fold(c)),
        ]);
        has[e.key] = ready.last.seq;
        if (ready.last.seq == e.value) behind.remove(e.key);
      }
    }
    return behind.isEmpty ? out : null;
  }

  /// Whether [lacked] can be taken back from under this computer's own
  /// changes after [had] in its log, [all]: no row two others changed, whose
  /// order isn't known, and none this computer changed before it had them.
  static bool _madeOver(
    List<ChangeRow> all,
    int had,
    List<({String computer, FoldChange change})> lacked,
  ) {
    String keyOf(String tbl, Map<String, Object?> pk) =>
        '$tbl|${[for (final k in combineKeys[tbl] ?? const <String>[]) pk[k]].join('|')}';
    final by = <String, ({String computer, int seq})>{};
    for (final l in lacked) {
      final k = keyOf(l.change.tbl, l.change.pk);
      if (by[k] case final was? when was.computer != l.computer) return false;
      by[k] = (computer: l.computer, seq: l.change.seq);
    }
    if (by.isEmpty) return true;
    var knew = const <String, int>{};
    for (final r in all) {
      final c = ChangeRecord.fromRow(r);
      if (c.isApplied) {
        knew = c.vector;
      } else if (!c.isMarker && c.seq > had) {
        if (by[keyOf(c.tbl, c.pk)] case final theirs?
            when (knew[theirs.computer] ?? 0) < theirs.seq) {
          return false;
        }
      }
    }
    return true;
  }

  /// The catch-up with changes of its own (step 5, #451): this computer was
  /// away past another's cut, so what it missed is only in the folder's
  /// whole ledger, which lacks this computer's changes since. The three
  /// [combine] compares: this ledger with those changes taken back (the
  /// ground both stood on), this ledger, and the folder's. A row only the
  /// folder's changed is taken, one only this computer changed stays, and
  /// one both changed is asked about. Null while it can't be worked out
  /// yet: this ledger changed while it was read; the next look tries again.
  ///
  /// The folder's ledger may lack something this one has of another
  /// computer's, or of this one's from before its own cut: one still
  /// arriving, or one put back older than that. Then the plan is the
  /// whole-ledger question, which the look waits on while another member
  /// is about (it writes the folder's ledger afresh) and asks when none is,
  /// rather than waiting for good (#451).
  ///
  /// [theirsAt] says when the folder's version of each row was changed,
  /// where that is known, for the question's "Changed …".
  Future<_Plan?> _catchUpPlan(
    FolderTheirs found,
    String me,
    SyncState state,
    String mineDigest,
    DateTime now, {
    Map<String, int> theirsAt = const {},
    String files = '',
  }) async {
    final db = backups.db;
    final theirs = found.look;
    if (theirs.schemaVersion > db.schemaVersion) return null;
    _Plan whole(String why, {bool folderBehind = false}) => _Plan(
      mine: mineDigest,
      theirs: theirs.digest,
      found: Combined.conflict(why),
      catchUp: const {},
      folderBehind: folderBehind,
    );
    final had = theirs.applied[me] ?? 0;
    final at = _changed;
    final all = await db.changesSince(0);
    if (all.isNotEmpty &&
        (cutOfNote(all.first.op, all.first.before) ?? 0) > had) {
      return whole(
        'the folder’s ledger is older than this computer’s cut',
        folderBehind: true,
      );
    }
    final since = [
      for (final c in await db.changesSince(had)) ChangeRecord.fromRow(c),
    ];
    if ('$mineDigest|${theirs.digest}' == _cantCombine ||
        since.any((c) => c.isMarker)) {
      // Tried and refused by the ledger, or a whole ledger put in here:
      // the whole-ledger question, not tried again.
      return whole('refused by the ledger');
    }
    final picks = _picks[theirs.digest] ?? const {};
    // Worked out already from the very same two, with no choices made
    // since: not read again.
    final cacheKey = [
      mineDigest,
      theirs.digest,
      found.modified.microsecondsSinceEpoch,
      for (final e
          in state.applied.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key)))
        '${e.key}=${e.value}',
      files,
    ].join('|');
    final cached = _catchUpCache;
    if (picks.isEmpty && cached != null && cached.key == cacheKey) {
      return cached.plan;
    }
    final rows = await db.allRows();
    // What this ledger holds of the others' that the folder's lacks (a third
    // computer's, taken in before this one fell behind the cut) is no change
    // of the folder's: taken back from the ground both stood on, as this
    // computer's own changes are, so [combine] compares it with what the
    // folder's changed.
    final lacked = await _lackedInFolder(me, state, theirs);
    final mineSince = [
      for (final c in since)
        if (!c.isMarker && !c.isApplied) _fold(c),
    ];
    final base = lacked == null || !_madeOver(all, had, lacked)
        ? null
        : takeBack(foldChanges(rows, const [], mineSince: mineSince).base, [
            for (final l in lacked) l.change,
          ]);
    if (base == null) {
      final plan = whole(
        'the folder’s ledger lacks another computer’s changes',
        folderBehind: true,
      );
      _catchUpCache = picks.isEmpty ? (key: cacheKey, plan: plan) : null;
      return plan;
    }
    final LedgerRows there;
    try {
      there = await _rowsAsHere(found, now);
    } on RestoreException catch (e) {
      debugPrint('The folder’s ledger couldn’t be upgraded: ${e.problem}');
      return whole('the folder’s ledger couldn’t be upgraded');
    }
    if (at != _changed) return null;
    final lastChanged = <String, int>{};
    for (final c in since) {
      if (c.isMarker || c.isApplied) continue;
      final k = _rowKey(c);
      if (c.atMs > (lastChanged[k] ?? 0)) lastChanged[k] = c.atMs;
    }
    final combined = combine(
      base: base,
      mine: rows,
      theirs: there,
      madeHere: {
        for (final c in since)
          if (c.tbl == 'transactions' && c.op == 'insert') c.pk['id'],
      },
      picks: picks,
      logged: true,
      mineAt: lastChanged,
      theirsAt: theirsAt,
    );
    if (combined.conflict case final why?) {
      debugPrint('The folder’s ledger can’t be caught up with: $why');
    }
    final plan = _Plan(
      mine: mineDigest,
      theirs: theirs.digest,
      found: combined,
      catchUp: {
        for (final e in theirs.applied.entries)
          if (e.key != me) e.key: e.value,
      },
    );
    _catchUpCache = picks.isEmpty ? (key: cacheKey, plan: plan) : null;
    return plan;
  }

  /// What this ledger and the folder's hold differently, though this one has
  /// taken in every change that one holds (#865): two answers or two edits
  /// that once ended apart, with nothing left to bring them together. Every
  /// device that didn't write the folder's ledger looks at each new one, so
  /// no two end apart for good without someone being asked. A thing changed
  /// since on either side is left to the change files, and looked at in the
  /// next ledger. Null when nothing differs, or it can't be told.
  Future<_Plan?> _differPlan(
    FolderTheirs found,
    String me,
    SyncState state,
    String mineDigest,
    DateTime now,
  ) async {
    // Only when the two have read exactly the same: what one has yet to read
    // may be all the difference.
    if (!sameApplied(found.look.applied, {
      ...state.applied,
      me: state.lastSeq,
    })) {
      return null;
    }
    final differs = await _heldApart(found, me, state, mineDigest, now);
    if (differs == null) return null;
    final (:apart, :here, :there) = differs;
    if (apart.isEmpty) {
      _foundSame = '${found.look.digest}|${encodeApplied(found.look.applied)}';
      _left = false;
      return null;
    }
    final theirs = found.look;
    _Plan plan(Combined found) => _Plan(
      mine: mineDigest,
      theirs: theirs.digest,
      found: found,
      catchUp: const {},
      differs: true,
    );
    const asked = {'transactions', 'entries', 'budget_amounts'};
    // What the window couldn't ask about in words the person can answer is
    // settled the same on every device: as the folder's ledger has it, but a
    // reconciled purchase stays as it was reconciled, whichever has it, and
    // what only one has stays.
    final quiet = <Resolution>[], ops = <RowOp>[];
    final came = <String>{};
    for (final d in apart) {
      if (asked.contains(d.table)) {
        final unit = d.about.first;
        if (!unit.startsWith('transaction|')) continue;
        final id = int.parse(unit.split('|')[1]);
        final (mine, theirs) = (
          _transactionIn(here, id),
          _transactionIn(there, id),
        );
        final (lockedHere, lockedThere) = (_locked(mine), _locked(theirs));
        if (lockedHere && lockedThere) {
          return plan(Combined.conflict('$unit is reconciled two ways'));
        }
        if (!lockedHere &&
            !lockedThere &&
            !describeTransaction(
              mine,
              here,
            ).readsAs(describeTransaction(theirs, there))) {
          continue;
        }
        if (lockedHere) {
          quiet.add(Resolution(d.table, d.key, d.theirs, d.mine));
          continue;
        }
      } else if (d.theirs == null) {
        // One has it and the other doesn't: it stays, and the other gets it.
        quiet.add(Resolution(d.table, d.key, null, d.mine));
        continue;
      }
      quiet.add(Resolution(d.table, d.key, d.mine, d.theirs));
      ops.add(switch ((d.mine, d.theirs)) {
        (_, null) => RowOp.delete(d.table, d.key),
        (null, final row?) => RowOp.insert(d.table, row),
        (_, final row?) => RowOp.update(d.table, d.key, row),
      });
      came.addAll(d.about);
    }
    if (quiet.isNotEmpty) {
      return plan(Combined(ops, resolutions: quiet, others: came.length));
    }
    final things = {for (final d in apart) ...d.about};
    // Everything else as it is here: only these are asked about.
    final alike = {
      for (final e in here.entries) e.key: [...e.value],
    };
    final without = {
      for (final e in here.entries) e.key: [...e.value],
    };
    for (final table in asked) {
      bool about(Row r) => things.contains(_thingOf(table, r));
      without[table]?.removeWhere(about);
      alike[table] = [
        ...?without[table],
        for (final r in there[table] ?? const <Row>[])
          if (about(r)) r,
      ];
    }
    return plan(
      combine(
        base: without,
        mine: here,
        theirs: alike,
        picks: _picks[theirs.digest] ?? const {},
        askAbout: things,
        logged: true,
      ),
    );
  }

  /// The rows this ledger and the folder's hold differently though neither
  /// side changed them since ([_differPlan]), each with the thing it is part
  /// of. Null
  /// when it can't be told at all, or this ledger changed meanwhile.
  Future<
    ({
      List<({String table, Row key, Row? mine, Row? theirs, Set<String> about})>
      apart,
      LedgerRows here,
      LedgerRows there,
    })?
  >
  _heldApart(
    FolderTheirs found,
    String me,
    SyncState state,
    String mineDigest,
    DateTime now,
  ) async {
    final theirs = found.look;
    if (theirs.savedBy == null ||
        theirs.savedBy == me ||
        theirs.digest == mineDigest ||
        theirs.schemaVersion > backups.db.schemaVersion ||
        _foundSame == '${theirs.digest}|${encodeApplied(theirs.applied)}') {
      return null;
    }
    final had = theirs.applied[me] ?? 0;
    final at = _changed;
    final db = backups.db;
    final all = await db.changesSince(0);
    if (all.isNotEmpty &&
        (cutOfNote(all.first.op, all.first.before) ?? 0) > had) {
      return null;
    }
    final lacked = await _lackedInFolder(me, state, theirs);
    if (lacked == null) return null;
    final since = {
      for (final c in await db.changesSince(had))
        if (ChangeRecord.fromRow(c) case final r
            when !r.isApplied && !r.isMarker) ...[
          unitOf(_fold(r)),
        ],
      for (final l in lacked) unitOf(l.change),
    };
    final rows = await db.allRows();
    final LedgerRows there;
    try {
      there = await _rowsAsHere(found, now);
    } on RestoreException {
      return null;
    }
    if (at != _changed) return null;
    final apart = [
      for (final d in _differentRows(rows, there))
        if (!d.about.any(since.contains)) d,
    ];
    return (apart: apart, here: rows, there: there);
  }

  Iterable<({String table, Row key, Row? mine, Row? theirs, Set<String> about})>
  _differentRows(LedgerRows rows, LedgerRows there) sync* {
    for (final table in combineKeys.keys) {
      String key(Row r) => combineKeys[table]!.map((k) => r[k]).join('|');
      final here = {for (final r in rows[table] ?? const <Row>[]) key(r): r};
      final its = {for (final r in there[table] ?? const <Row>[]) key(r): r};
      for (final k in {...here.keys, ...its.keys}) {
        if (table == 'preferences' &&
            (k.startsWith(SyncKeys.prefix) || viewOnlySettings.contains(k))) {
          continue;
        }
        if (_sameHeld(here[k], its[k])) continue;
        final about = {
          for (final r in [here[k], its[k]])
            if (r != null) _thingOf(table, r),
        };
        final row = here[k] ?? its[k]!;
        yield (
          table: table,
          key: {for (final c in combineKeys[table]!) c: row[c]},
          mine: here[k],
          theirs: its[k],
          about: about,
        );
      }
    }
  }

  /// Transaction [id]'s rows in [of], by table.
  static Map<String, List<Row>> _transactionIn(LedgerRows of, int id) => {
    'transactions': [
      for (final r in of['transactions'] ?? const <Row>[])
        if (r['id'] == id) r,
    ],
    'entries': [
      for (final r in of['entries'] ?? const <Row>[])
        if (r['transaction_id'] == id) r,
    ],
  };

  static bool _locked(Map<String, List<Row>> transaction) =>
      transaction['entries']!.any((e) => e['reconciliation_id'] != null);

  /// The thing a row is part of, by [unitOf].
  static String _thingOf(String table, Row row) => unitOf(
    FoldChange(
      tbl: table,
      pk: {for (final k in combineKeys[table]!) k: row[k]},
      op: 'update',
      after: row,
    ),
  );

  /// How often this computer settled a thing by itself since a person last
  /// chose here ([crossedAnswers]). Kept in `cloud-folder`: three devices can
  /// go round for days.
  final _turns = <String, int>{};

  /// Something was left as it is here ([Combined.left]): the folder's ledger
  /// is written now, for the others to compare theirs with.
  var _ledgerNow = false;

  /// Something here is still as it was left, with the other's changes counted
  /// as taken in: the vectors alone would say the folder's ledger holds all of
  /// this one, and taking it whole would drop this one's version unasked.
  /// Kept in `cloud-folder` until the two are found the same, or a person
  /// chose.
  var _left = false;

  /// The folder's ledger holds everything here and more: taken whole.
  FolderStanding get _whole =>
      _left ? FolderStanding.apart : FolderStanding.newer;

  /// The folder's ledger last found to hold what this one does.
  String? _foundSame;

  /// As the digest sees it.
  static bool _sameHeld(Row? a, Row? b) {
    Row? held(Row? r) => r == null
        ? null
        : {
            for (final e in r.entries)
              if (e.key != 'made_how' && e.key != 'made_on') e.key: e.value,
          };
    return sameRow(held(a), held(b));
  }

  /// The folder's ledger, as written then, has stood unchanged for ten
  /// minutes of looks: one still coming down after a long time away has
  /// stopped changing by then, so one that lacks what this computer has
  /// was put back older (#451).
  bool _folderStood(FolderTheirs found, DateTime now, Duration wait) =>
      _stoodAt(found.modified, now, wait);

  bool _stoodAt(DateTime modified, DateTime now, Duration wait) {
    final stood = _folderSince;
    if (stood == null || stood.modified != modified) {
      _folderSince = (modified: modified, since: now);
      return false;
    }
    return now.difference(stood.since).abs() >= wait;
  }

  static const _aWhile = Duration(minutes: 10);
  static const _aDay = Duration(days: 1);

  ({DateTime modified, DateTime since})? _folderSince;

  /// A changed row's key as [combine] writes it: its table, then its key
  /// columns.
  static String _rowKey(ChangeRecord c) =>
      '${c.tbl}|${(combineKeys[c.tbl] ?? const <String>[]).map((k) => c.pk[k]).join('|')}';

  static FoldChange _fold(
    ChangeRecord c, {
    int? knew,
    Map<String, int>? knewAll,
  }) => FoldChange(
    knewAll: knewAll,
    tbl: c.tbl,
    pk: c.pk,
    op: c.op,
    before: c.before,
    after: c.after,
    seq: c.seq,
    knew: knew,
  );

  /// The folder's file, copied out and read; null when it can't be read.
  /// Read again only when the file has changed.
  Future<FolderTheirs?> _read(String path) async {
    final stat = await io.stat(path, fileName);
    if (stat == null) return null;
    if (_seen case final seen?
        when seen.modified == stat.modified && seen.size == stat.size) {
      return seen.theirs;
    }
    _seen = null;
    FolderTheirs? theirs;
    try {
      final copy = await _copyOut(path);
      theirs = (
        copy: copy,
        look: await lookAtLedger(copy, backups.dataKey),
        modified: stat.modified,
      );
    } catch (e) {
      debugPrint('The ledger in the folder couldn’t be read: $e');
    }
    // One that couldn't be read is never remembered: it is tried again at
    // the next look, since the folder may only have been away. Nor is one
    // that changed while it was being copied.
    final after = await io.stat(path, fileName);
    if (theirs != null &&
        after != null &&
        after.modified == stat.modified &&
        after.size == stat.size) {
      _seen = (modified: stat.modified, size: stat.size, theirs: theirs);
    }
    return theirs;
  }

  /// The folder's ledger, byte for byte, as a file of this computer's own
  /// in the scratch folder (the old copy there is cleared), so nothing is
  /// opened inside the folder a sync app is watching.
  Future<File> _copyOut(String path) async {
    final bytes = await io.read(path, fileName);
    if (bytes == null) {
      throw FileSystemException('No ledger in the folder', path);
    }
    // Already on this computer, as the one it wrote itself or as last copied
    // here: read there, not written out again.
    final scratch = await _scratch();
    for (final here in [
      await _agreedFile(),
      File('${scratch.path}/$fileName'),
    ]) {
      if (here.existsSync() &&
          here.lengthSync() == bytes.length &&
          sameBytes(await here.readAsBytes(), bytes)) {
        return here;
      }
    }
    if (scratch.existsSync()) await scratch.delete(recursive: true);
    await scratch.create(recursive: true);
    return File('${scratch.path}/$fileName').writeAsBytes(bytes, flush: true);
  }

  /// Writes this computer's ledger to the folder, sealed and ahead of the
  /// counts [over]. The file is made whole outside the folder, checked, and
  /// then written over the one there in place, so the sync service sees the
  /// same file with a new version and never a second one. [expected] is the
  /// file as it was when it was read: changed since, nothing is written.
  /// Gives back the digest of what was written.
  ///
  /// [theirs] is the folder's ledger as last read, whose vector and id the
  /// written file carries on; [whole] marks the file as written whole by
  /// the older look, which readers on change files take whole.
  Future<String> _put(
    String path,
    DateTime now, {
    required Counters over,
    FolderStat? expected,
    LedgerLook? theirs,
    bool whole = false,
  }) async {
    final db = backups.db;
    final dir = await backups.folder();
    if (dir == null) throw StateError('No database file to copy');
    // Its own cut short is in the folder, where nobody can open it: sooner.
    _ledgerTries.start(
      now,
      most: _writingMark ? const Duration(minutes: 1) : null,
    );
    await dir.create(recursive: true);
    final computer = await _computerId();
    _name ??= await access.computerName();
    final ours = (await db.syncState()).ledger;
    final token = whole ? '$computer|${fileStamp(now)}|${newLedgerId()}' : null;
    final made = File(
      '${dir.path}/for-folder-${fileStamp(now)}.$ledgerExtension.tmp',
    );
    try {
      String? wrote;
      var sealed = false;
      // A change made between the seal and the copy leaves a file that
      // isn't what its seal says; sealed again, it is.
      for (var tries = 0; tries < 3 && !sealed; tries++) {
        if (made.existsSync()) await made.delete();
        await db.sealAs(
          computer,
          name: _name,
          at: now,
          over: over,
          // Another ledger's (this one is put in its place) say nothing of
          // what this one holds.
          applied: theirs == null || theirs.ledger != ours && ours != null
              ? const {}
              : theirs.applied,
          ledger: theirs?.ledger,
          wholeToken: token,
        );
        _mine = null;
        await db.copyTo(made.path);
        // The log goes to the others in the change file, and nothing reads
        // the one in here: a device that takes this ledger starts its own
        // (#865).
        await dropChangeLog(made, backups.dataKey);
        final look = await lookAtLedger(made, backups.dataKey);
        sealed = look.sealed;
        wrote = look.digest;
      }
      if (!sealed) {
        // Not the folder's doing.
        _ledgerTries.clear();
        throw StateError('The ledger changed while it was copied');
      }
      if (expected != null) {
        final stat = await io.stat(path, fileName);
        if (stat == null ||
            stat.modified != expected.modified ||
            stat.size != expected.size) {
          _ledgerTries.clear();
          throw _FolderFileMoved();
        }
      }
      final bytes = await made.readAsBytes();
      final untouched = await io.stat(path, fileName);
      _writingMark = true;
      await _save();
      try {
        await io.write(path, fileName, bytes);
      } catch (_) {
        // Not a byte went in: there is no write of this computer's cut
        // short there.
        final now = await io.stat(path, fileName);
        if (now?.modified == untouched?.modified &&
            now?.size == untouched?.size) {
          _writingMark = false;
          await _save();
        }
        rethrow;
      }
      _writingMark = false;
      _ledgerTries.clear();
      _ledgerNow = false;
      _putSeq = (await db.syncState()).lastSeq;
      _seen = null;
      await _keepAgreed(made, wrote!, made: true);
      await io.delete(path, earlierFileName);
      if (value.path == path) {
        value = CloudFolderState(path: path, copiedAt: now);
      }
      await _save();
      return wrote;
    } finally {
      if (made.existsSync()) await made.delete();
    }
  }

  @override
  void dispose() {
    _cancel();
    _changes?.cancel();
    loaded.dispose();
    super.dispose();
  }
}

/// Spaces out the tries of a write that keeps failing: a minute after the
/// first, then twice as long each time, up to [most].
class _Tries {
  _Tries(this.most);
  final Duration most;
  DateTime? _last;
  var _failed = 0;

  /// Throws [_TooSoon] when the last try failed a moment ago. Counted as
  /// failed until [clear].
  void start(DateTime now, {Duration? most}) {
    most ??= this.most;
    if (_last case final last?) {
      final wait = Duration(minutes: 1 << min(_failed - 1, 10));
      if (now.difference(last).abs() < (wait < most ? wait : most)) {
        throw _TooSoon();
      }
    }
    _last = now;
    _failed++;
  }

  void clear() {
    _last = null;
    _failed = 0;
  }
}

class _TooSoon implements Exception {
  @override
  String toString() => 'tried a moment ago';
}

/// The folder's file changed between being read and being written over.
class _FolderFileMoved implements Exception {}

/// What the last look worked out for the screen to bring in: what the two
/// ledgers were when it was worked out, and what to change. [file] is the
/// other computer's change file it brings in; null when it is the folder's
/// whole ledger (the older way).
class _Plan {
  _Plan({
    required this.mine,
    required this.theirs,
    required this.found,
    this.file,
    this.taken = const [],
    this.catchUp,
    this.folderBehind = false,
    this.differs = false,
    this.crossedLeft = false,
    this.told = const {},
  });
  final String mine;

  /// A catch-up that can't be worked out because the folder's ledger lacks
  /// what this one has: one still coming down, or one put back older.
  final bool folderBehind;

  final bool crossedLeft;

  /// The things [taken] answers for this computer.
  final Set<String> told;

  /// Something is left as it is here, for the two whole ledgers to be
  /// compared ([Combined.left], [Crossed.left]).
  bool get left => crossedLeft || found.left.isNotEmpty;

  /// What the two hold differently though neither has a change the other
  /// lacks ([CloudFolder._differPlan]).
  final bool differs;

  /// The folder's whole ledger taken with this computer's own changes made
  /// on it (the catch-up, step 5): what it holds of each other computer's,
  /// applied with it. Null otherwise.
  final Map<String, int>? catchUp;

  /// The other's answers this computer took where the two had crossed,
  /// written down as its own changes with the rest.
  final List<Resolution> taken;

  /// The folder's ledger's digest, or the change file's computer and last
  /// change: what a remembered choice is held to.
  final String theirs;
  final Combined found;
  final ChangeFile? file;

  String? get computer => file?.header.computer;
  int? get upTo => file?.changes.last.seq;
}
