// More than one computer on one ledger (ADR 0005, "Never write blind"): the
// ledger in the folder is never written over unless everything in it is
// already in the ledger of the computer writing.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/change_file.dart';
import 'package:betterbudget/data/cloud_folder.dart';
import 'package:betterbudget/domain/combine.dart'
    show LedgerRows, Pick, combine;
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/folder_io.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/ledger_seal.dart';
import 'package:betterbudget/data/sealed_part.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/domain/pay.dart';
import 'package:betterbudget/domain/payee_rules.dart';
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/sync.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;

class _Access extends FolderAccess {
  _Access(this.name, {this.id, this.machine});
  final String name;

  /// The computer's id, fixed for a test that says which is the lower;
  /// random otherwise.
  final String? id;

  /// The Mac it is on, for a test that erases the app there.
  final String? machine;

  @override
  bool get idIsKept => machine == null;

  @override
  Future<String?> derivedComputerId() async => machine ?? id;

  @override
  Future<String?> remember(String path) async => null;

  @override
  Future<String> computerName() async => name;
}

/// A folder with no room for the file called [full], while it is set.
/// A folder with room for everything but a sealed part.
class _NoRoomForParts extends DirectoryFolderIo {
  var refused = 0;

  @override
  Future<void> write(String folder, String name, List<int> bytes) async {
    if (partOfName(name) != null) {
      refused++;
      throw const FileSystemException('No space left on device');
    }
    await super.write(folder, name, bytes);
  }
}

class _FullDrive extends DirectoryFolderIo {
  String? full;
  var refused = 0;
  final wrote = <String>[];

  /// A file the sync service has taken off this computer.
  String? away;

  /// Whether what is refused is left cut short in the folder.
  var cutsShort = false;

  @override
  Future<Uint8List?> read(String folder, String name) async => name == away
      ? throw const FileSystemException('Not on this computer')
      : await super.read(folder, name);

  @override
  Future<void> write(String folder, String name, List<int> bytes) async {
    if (name == full) {
      refused++;
      if (cutsShort) await super.write(folder, name, bytes.sublist(0, 100));
      throw const FileSystemException('No space left on device');
    }
    wrote.add(name);
    await super.write(folder, name, bytes);
  }
}

/// Every byte this process has written so far, as Linux counts them.
int _bytesWritten() => int.parse(
  RegExp(r'wchar: (\d+)')
      .firstMatch(File('/proc/self/io').readAsStringSync())!
      .group(1)!,
);

/// One computer: its own ledger file, backups and folder setting.
/// How old the folder's ledger may get in a test. Most look at what the
/// ledger there holds after each change; the app's own is a day.
var ledgerEvery = Duration.zero;

class _Computer {
  _Computer(this.dir, this.name, {this.id, this.machine})
    : db = AppDatabase(NativeDatabase(File('${dir.path}/Ledger.betterbudget')));

  final String? id;
  final String? machine;

  final Directory dir;
  final String name;
  final AppDatabase db;
  late final backups = Backups(db);
  late final cloud = CloudFolder(
    backups,
    access: _Access(name, id: id, machine: machine),
    ledgerEvery: ledgerEvery,
  );

  Future<int> account(String name) async => (await db.loadLedger())
      .accounts
      .values
      .singleWhere((a) => a.name == name)
      .id;

  Future<void> spend(String payee, DateTime on) async => db.postSimple(
    accountId: await account('TDB Checking'),
    date: on,
    today: on,
    payee: payee,
    counterAccountId: await account('Groceries'),
    amount: -1250000,
  );

  Future<List<String>> payees() async => [
    for (final t in (await db.loadLedger()).txns) ?t.payee,
  ];

  /// Takes the folder's ledger in, as the screen does when it is newer.
  Future<void> open(DateTime now) async {
    final candidate = await backups.inspect(cloud.theirs!.copy.path, now);
    await backups.restore(candidate, now, fromFolder: true);
  }

  Future<void> close() async {
    cloud.dispose();
    await db.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('which way the ledger goes', () {
    FolderMove move({
      bool identical = false,
      bool changedHere = false,
      bool theirsSealed = true,
      Counters mine = const {},
      Counters theirs = const {},
      bool theirsIsMyOldWrite = false,
    }) => decideFolderMove(
      identical: identical,
      changedHere: changedHere,
      theirsSealed: theirsSealed,
      mine: mine,
      theirs: theirs,
      theirsIsMyOldWrite: theirsIsMyOldWrite,
    );

    test('counts are compared computer by computer', () {
      expect(compareCounters({'a': 2}, {'a': 2}), Standing.same);
      expect(compareCounters({'a': 3}, {'a': 2}), Standing.mineAhead);
      expect(compareCounters({'a': 2}, {'a': 2, 'b': 1}), Standing.theirsAhead);
      expect(compareCounters({'a': 3}, {'a': 2, 'b': 1}), Standing.apart);
      expect(compareCounters({}, {}), Standing.same);
    });

    test('the folder holds my last write: my changes are written', () {
      expect(
        move(changedHere: true, mine: {'a': 2}, theirs: {'a': 2}),
        FolderMove.write,
      );
    });

    test('the folder is ahead and nothing changed here: it is taken in', () {
      expect(move(mine: {'a': 2}, theirs: {'a': 2, 'b': 1}), FolderMove.take);
    });

    test(
      'the folder is ahead and this was changed too: nothing is written',
      () {
        expect(
          move(changedHere: true, mine: {'a': 2}, theirs: {'a': 2, 'b': 1}),
          FolderMove.ask,
        );
      },
    );

    test('each has a write the other lacks: nothing is written', () {
      expect(move(mine: {'a': 3}, theirs: {'a': 2, 'b': 1}), FolderMove.ask);
    });

    test('the folder went back to an older one of mine: written again', () {
      expect(move(mine: {'a': 3}, theirs: {'a': 2}), FolderMove.write);
    });

    test('changed by a build that keeps no counts: nothing is written', () {
      expect(
        move(theirsSealed: false, mine: {'a': 2}, theirs: {'a': 2}),
        FolderMove.ask,
      );
      // Unless it is this computer's own file from before it kept counts.
      expect(
        move(theirsSealed: false, changedHere: true, theirsIsMyOldWrite: true),
        FolderMove.write,
      );
    });

    test('the same contents are never asked about', () {
      expect(
        move(identical: true, mine: {'a': 2}, theirs: {'a': 2}),
        FolderMove.nothing,
      );
      // Sealed and ahead: adopted as it is, with nothing written.
      expect(
        move(identical: true, mine: {'a': 2}, theirs: {'a': 2, 'b': 3}),
        FolderMove.nothing,
      );
      // Written once more, to leave the folder's sealed with both counts.
      expect(move(identical: true, theirsSealed: false), FolderMove.write);
      expect(
        move(identical: true, mine: {'a': 1}, theirs: {'b': 1}),
        FolderMove.write,
      );
    });

    test('same counts, unchanged here, yet different: asked, not written', () {
      // Two computers with one id (a cloned disk).
      expect(move(mine: {'a': 2}, theirs: {'a': 2}), FolderMove.ask);
    });
  });

  group('two computers and one folder', () {
    final monday = DateTime(2026, 10, 5, 21, 40);
    final tuesday = DateTime(2026, 10, 6, 8, 15);
    late Directory root;
    late Directory drive;
    late _Computer mac;
    late _Computer laptop;

    File folderLedger() => File('${drive.path}/${CloudFolder.fileName}');

    setUp(() async {
      root = await Directory.systemTemp.createTemp('bb-two');
      drive = await Directory('${root.path}/My Drive/BetterBudget')
          .create(recursive: true);
      mac = _Computer(
        await Directory('${root.path}/mac').create(),
        'The desk Mac',
      );
      await seedDemoIfEmpty(mac.db, monday);
      await mac.cloud.keepIn(drive.path, monday);

      // The laptop gets the ledger the way a second computer does: the
      // folder's file, restored into its own.
      laptop = _Computer(
        await Directory('${root.path}/laptop').create(),
        'The laptop',
      );
      await seedDemoIfEmpty(laptop.db, monday);
      final candidate = await laptop.backups.inspect(
        folderLedger().path,
        monday,
      );
      await laptop.backups.restore(candidate, monday, fromFolder: true);
    });

    tearDown(() async {
      await mac.close();
      await laptop.close();
      await root.delete(recursive: true);
    });

    test('a whole ledger taken in leaves what this device shows of a page as '
        'it was here (#873)', () async {
      await mac.db.setPreference(SyncKeys.projectedShut, '1');
      await laptop.db.setPreference(SyncKeys.balanceShut, '1');
      await mac.spend('Nomin', monday);
      expect(await mac.cloud.check(monday), FolderStanding.ok);
      final candidate = await laptop.backups.inspect(
        folderLedger().path,
        monday,
      );
      await laptop.backups.restore(candidate, monday, fromFolder: true);
      expect(await laptop.db.preference(SyncKeys.balanceShut), '1');
      expect(await laptop.db.preference(SyncKeys.projectedShut), isNull);
    });

    test('a second computer that picks the folder writes nothing', () async {
      final before = await folderLedger().readAsBytes();
      await laptop.cloud.keepIn(drive.path, tuesday);
      expect(laptop.cloud.value.standing, FolderStanding.ok);
      expect(await folderLedger().readAsBytes(), before);
    });

    test('a stale computer with a change of its own doesn’t write over a week '
        'of spending: it brings the week in, and writes both', () async {
      await laptop.cloud.keepIn(drive.path, monday);

      // Monday, on the Mac.
      await mac.spend('Nomin', monday);
      await mac.spend('E-Mart', monday);
      expect(await mac.cloud.check(monday), FolderStanding.ok);
      final mondays = await folderLedger().readAsBytes();

      // Tuesday the laptop, which hasn't looked since, changes something.
      await laptop.db.renameAccount(
        await laptop.account('Cash wallet'),
        'Wallet',
      );
      laptop.cloud.ledgerChanged(() => tuesday);
      await laptop.cloud.flush();

      // Nothing is written, and nothing brought in, until the screen is
      // free to.
      expect(laptop.cloud.value.standing, FolderStanding.combine);
      expect(await folderLedger().readAsBytes(), mondays);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      // And the Mac, looking again, finds the laptop's change in the
      // laptop's file; the folder's ledger is as the Mac wrote it.
      expect(await mac.cloud.check(tuesday), FolderStanding.combine);
      expect(await folderLedger().readAsBytes(), mondays);

      final done = (await laptop.cloud.bringIn(tuesday))!;
      expect(done.transactions, 2);
      expect(done.others, 0);
      expect(done.from.savedByName, 'The desk Mac');
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
      await laptop.account('Wallet');
      // Both go to the folder, and the Mac brings in the new name.
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await folderLedger().readAsBytes(), isNot(mondays));
      final back = (await mac.cloud.bringIn(tuesday))!;
      expect(back.transactions, 0);
      expect(back.others, 1);
      expect(back.from.savedByName, 'The laptop');
      await mac.account('Wallet');
      expect(await mac.payees(), containsAll(['Nomin', 'E-Mart']));
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      // The same rows on both, to the last one.
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a computer that changed nothing finds the folder’s newer, takes it '
        'in, and then writes nothing', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      final mondays = await folderLedger().readAsBytes();

      // The Mac's change is in the Mac's file: brought in, not the whole
      // ledger taken.
      expect(await laptop.cloud.check(tuesday), FolderStanding.combine);
      expect(await folderLedger().readAsBytes(), mondays);
      final theirs = laptop.cloud.theirs!.look;
      expect(theirs.savedByName, 'The desk Mac');
      expect(theirs.savedAt, monday);

      final done = (await laptop.cloud.bringIn(tuesday))!;
      expect(done.transactions, 1);
      expect(done.from.savedByName, 'The desk Mac');
      expect(await laptop.payees(), contains('Nomin'));
      // Nothing of its own: the folder's ledger is left as it is.
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await folderLedger().readAsBytes(), mondays);

      // The laptop's next change is written, and the Mac brings it in.
      await laptop.spend('Shangri-La', tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(tuesday), FolderStanding.combine);
      expect((await mac.cloud.bringIn(tuesday))!.transactions, 1);
      expect(await mac.payees(), containsAll(['Nomin', 'Shangri-La']));
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
    });

    test(
      'a backup restored on one computer is written to the folder',
      () async {
        final saved = File('${root.path}/Earlier.betterbudget');
        await mac.backups.saveTo(saved.path, monday);
        await mac.spend('Nomin', monday);
        await mac.cloud.check(monday);

        final candidate = await mac.backups.inspect(saved.path, tuesday);
        await mac.backups.restore(candidate, tuesday);
        expect(await mac.payees(), isNot(contains('Nomin')));
        expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
        final inFolder = AppDatabase(
          NativeDatabase(
            File(
              (await folderLedger().copy('${root.path}/look.betterbudget'))
                  .path,
            ),
          ),
        );
        addTearDown(inFolder.close);
        expect([
          for (final t in (await inFolder.loadLedger()).txns) t.payee,
        ], isNot(contains('Nomin')));
      },
    );

    test(
      '“Erase everything and start over” is written to the folder',
      () async {
        await mac.db.startNewLedger(tuesday, keepCategories: false);
        expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
        expect((await lookAtLedger(folderLedger(), null)).sealed, isTrue);
      },
    );

    test('a change made by a build that keeps no counts is noticed', () async {
      // An older BetterBudget on a third computer: it opens the folder's
      // file as its own and saves it back with a change.
      final old = File('${root.path}/old.betterbudget');
      await folderLedger().copy(old.path);
      final third = AppDatabase(NativeDatabase(old));
      await third.renameAccount(
        (await third.loadLedger()).accounts.values
            .singleWhere((a) => a.name == 'Cash wallet')
            .id,
        'Wallet',
      );
      final written = File('${root.path}/written.betterbudget');
      await third.copyTo(written.path);
      await third.close();
      await written.copy(folderLedger().path);
      final theirs = await folderLedger().readAsBytes();

      expect(await mac.cloud.check(tuesday), FolderStanding.apart);
      expect(await folderLedger().readAsBytes(), theirs);
    });

    test(
      'a ledger that can’t be read is waited for, not written over',
      () async {
        await folderLedger().writeAsString('half of a ledger, still arriving');
        final theirs = await folderLedger().readAsBytes();
        await mac.spend('Nomin', tuesday);
        expect(
          await mac.cloud.check(tuesday, fresh: true),
          FolderStanding.arriving,
        );
        expect(await folderLedger().readAsBytes(), theirs);
      },
    );

    test('this computer’s own write, cut short, is written again', () async {
      final settings = File('${mac.dir.path}/cloud-folder');
      final saved = jsonDecode(await settings.readAsString()) as Map;
      await settings.writeAsString(jsonEncode({...saved, 'writing': true}));
      await folderLedger().writeAsString('half of a ledger');

      final again = CloudFolder(mac.backups, access: _Access('The desk Mac'));
      await again.load(tuesday);
      expect(again.value.standing, FolderStanding.ok);
      expect((await lookAtLedger(folderLedger(), null)).sealed, isTrue);
      again.dispose();
    });

    test('a ledger saved by a newer BetterBudget is left alone', () async {
      final raw = sqlite3.open(folderLedger().path);
      raw.execute('PRAGMA user_version = ${mac.db.schemaVersion + 1}');
      raw.close();
      final theirs = await folderLedger().readAsBytes();
      await mac.spend('Nomin', tuesday);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.newerApp,
      );
      expect(await folderLedger().readAsBytes(), theirs);
    });

    test('picking a folder with a ledger this key doesn’t open: refused, or '
        'replaced with the old one kept', () async {
      final other = await Directory('${root.path}/Dropbox/Money')
          .create(recursive: true);
      final theirs = File('${other.path}/${CloudFolder.fileName}');
      await theirs.writeAsString('someone else’s ledger');

      await expectLater(
        mac.cloud.keepIn(other.path, tuesday),
        throwsA(isA<FolderLedgerUnreadable>()),
      );
      expect(await theirs.readAsString(), 'someone else’s ledger');
      expect(mac.cloud.value.path, drive.path);

      final kept = await mac.cloud.keepIn(
        other.path,
        tuesday,
        replaceUnreadable: true,
      );
      expect(await kept!.readAsString(), 'someone else’s ledger');
      expect(kept.path, contains('from-folder-'));
      expect((await lookAtLedger(theirs, null)).sealed, isTrue);
    });

    test('picking a folder whose ledger moved on writes over nothing: the '
        'changes are brought in', () async {
      // The laptop made changes of its own before it ever had the folder.
      await laptop.spend('Shangri-La', tuesday);
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      final mondays = await folderLedger().readAsBytes();

      await laptop.cloud.keepIn(drive.path, tuesday);
      expect(laptop.cloud.value.standing, FolderStanding.combine);
      expect(await folderLedger().readAsBytes(), mondays);
    });

    test(
      '“Use this computer’s” keeps the folder’s first, and undoes',
      () async {
        await laptop.cloud.keepIn(drive.path, monday);
        // A ledger replaced whole on the Mac, as a build before 0.110
        // restored one: rows taken out with the log held, and a `restore`
        // marker. The laptop can't bring that in row by row, and is asked
        // which ledger to keep.
        final gone = (await mac.db.loadLedger()).txns.first.id;
        await mac.db.customStatement(
          'INSERT INTO temp.bb_applying (flag) VALUES (-1)',
        );
        await mac.db.customStatement(
          'DELETE FROM entries WHERE transaction_id = $gone',
        );
        await mac.db.customStatement(
          'DELETE FROM transactions WHERE id = $gone',
        );
        await mac.db.customStatement(
          'DELETE FROM temp.bb_applying WHERE flag = -1',
        );
        await mac.db.customStatement(
          'INSERT INTO changes (tbl, pk, op, at_ms, with_schema) '
          "VALUES ('', '{}', 'restore', 0, ${mac.db.schemaVersion})",
        );
        await mac.cloud.check(monday);
        await laptop.db.renameAccount(
          await laptop.account('Cash wallet'),
          'Wallet',
        );
        expect(
          await laptop.cloud.check(tuesday, fresh: true),
          FolderStanding.apart,
        );
        final mondays = await folderLedger().readAsBytes();

        final kept = await laptop.cloud.keepMine(tuesday);
        expect(laptop.cloud.value.standing, FolderStanding.ok);
        expect(await kept.theirs!.readAsBytes(), mondays);
        // The choice went out as the laptop's changes: the Mac takes it,
        // and isn't asked.
        expect(await mac.cloud.check(tuesday), FolderStanding.combine);
        final took = (await mac.cloud.bringIn(tuesday))!;
        expect(took.quiet, isFalse);
        await mac.account('Wallet');
        expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);

        // Once out, the choice can't be taken back.
        await expectLater(
          laptop.cloud.undoKeepMine(kept, tuesday),
          throwsA(isA<FolderMovedOn>()),
        );
        int total(Counters c) => c.values.fold(0, (a, b) => a + b);
        final before = (await laptop.db.sealState()).computers.counters;
        await laptop.spend('Nomin 2', tuesday);
        await laptop.cloud.keepMine(tuesday);
        final after = (await laptop.db.sealState()).computers.counters;
        expect(total(after), greaterThan(total(before)));
      },
    );

    test('the choice isn’t undone once another computer has written', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      await laptop.spend('Shangri-La', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      final kept = await laptop.cloud.keepMine(tuesday);
      // The Mac takes the laptop's in and goes on.
      await mac.cloud.check(tuesday);
      await mac.open(tuesday);
      await mac.spend('E-Mart', tuesday);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      final macs = await folderLedger().readAsBytes();

      await expectLater(
        laptop.cloud.undoKeepMine(kept, tuesday),
        throwsA(isA<FolderMovedOn>()),
      );
      expect(await folderLedger().readAsBytes(), macs);
    });

    test('the same rows with different counts settle, and nobody goes on '
        'writing', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      // The Mac looks once, so its file is in the folder: a computer with
      // none isn't waited for when the laptop compacts its own (step 5).
      expect(await mac.cloud.check(monday, fresh: true), FolderStanding.ok);
      // The laptop changes a thing and changes it back: two writes, and
      // the same rows the Mac has.
      await laptop.db.setPreference('budget.view', 'pay');
      await laptop.cloud.check(tuesday, fresh: true);
      await laptop.db.setPreference('budget.view', null);
      await laptop.cloud.check(tuesday, fresh: true);

      var writes = 0;
      var last = (await folderLedger().readAsBytes()).toString();
      for (var round = 0; round < 4; round++) {
        for (final c in [mac, laptop]) {
          expect(await c.cloud.check(tuesday, fresh: true), FolderStanding.ok);
          final now = (await folderLedger().readAsBytes()).toString();
          if (now != last) writes++;
          last = now;
        }
      }
      expect(writes, 0);
      // And each knows where the other stands: what it has of the other's
      // is the other's log, up to the change that says what that one has
      // applied in turn (written down after it, step 4).
      final macId = await mac.cloud.computerId();
      final laptopId = await laptop.cloud.computerId();
      for (final (c, other) in [(mac, laptopId), (laptop, macId)]) {
        final had = (await c.db.syncState()).applied[other] ?? 0;
        final theirs = identical(c, mac) ? laptop : mac;
        expect(had, greaterThan(0));
        expect(had, lessThanOrEqualTo(await theirs.db.lastChangeSeq()));
      }
    });

    test('a write nobody announced to the folder code is still seen', () async {
      // As the app's own scheduling at launch: no ledgerChanged, not fresh.
      expect(await mac.cloud.check(tuesday), FolderStanding.ok);
      await mac.spend('Nomin', tuesday);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await mac.cloud.check(tuesday), FolderStanding.ok);
      final look = AppDatabase(
        NativeDatabase(
          File(
            (await folderLedger().copy('${root.path}/look.betterbudget')).path,
          ),
        ),
      );
      addTearDown(look.close);
      expect([
        for (final t in (await look.loadLedger()).txns) t.payee,
      ], contains('Nomin'));
    });

    test('a click while the folder’s is being read stops the take', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      expect(
        await laptop.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final unchanged = laptop.cloud.mineDigest!;
      final candidate = await laptop.backups.inspect(
        laptop.cloud.theirs!.copy.path,
        tuesday,
      );
      await laptop.spend('Shangri-La', tuesday);
      await expectLater(
        laptop.backups.restore(
          candidate,
          tuesday,
          fromFolder: true,
          onlyIfDigest: unchanged,
        ),
        throwsA(isA<ChangedSinceException>()),
      );
      expect(await laptop.payees(), contains('Shangri-La'));
      // Changed on both now: the next look finds what to bring in.
      expect(
        await laptop.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
    });

    test('a folder that was only away is read again when it is back', () async {
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      final whole = await folderLedger().readAsBytes();
      final stat = folderLedger().statSync();
      await folderLedger().writeAsString('half');
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.arriving,
      );
      expect(mac.cloud.value.held, isFalse);
      // Minutes later it still can't be read: that is said out loud.
      await mac.cloud.check(tuesday.add(const Duration(minutes: 5)));
      expect(mac.cloud.value.held, isTrue);
      await folderLedger().writeAsBytes(whole);
      folderLedger().setLastModifiedSync(stat.modified);
      expect(await mac.cloud.check(tuesday), FolderStanding.ok);
      expect(mac.cloud.value.held, isFalse);
    });

    test('moving it back waits for a write under way', () async {
      await mac.spend('Nomin', tuesday);
      final writing = mac.cloud.check(tuesday, fresh: true);
      await mac.cloud.stop();
      expect(await writing, FolderStanding.ok);
      expect(mac.cloud.value.path, isNull);
      final inFolder = await lookAtLedger(folderLedger(), null);
      expect(inFolder.sealed, isTrue);
    });

    test('nothing but the ledger is left in the folder', () async {
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.cloud.keepIn(drive.path, tuesday);
      // The ledger and each computer's change file, and nothing half
      // written.
      final names = drive.listSync().map((f) => f.uri.pathSegments.last);
      expect(names, contains(CloudFolder.fileName));
      expect(names.where(isChangeFileName), hasLength(2));
      expect(names, hasLength(3));
    });

    // ---------- combine (ADR 0005, step 2) ----------

    /// Both hold the Mac's ledger, and each has looked at the folder.
    /// [on] takes in, or brings in, whatever the folder has that it lacks,
    /// as the screen does, until it holds it all.
    Future<void> settle(_Computer on, [DateTime? at]) async {
      for (var i = 0; i < 6; i++) {
        final standing = await on.cloud.check(at ?? monday, fresh: true);
        if (standing == FolderStanding.newer) {
          await on.open(at ?? monday);
        } else if (standing == FolderStanding.combine) {
          await on.cloud.bringIn(at ?? monday);
        } else {
          return;
        }
      }
    }

    Future<void> agree() async {
      expect(await mac.cloud.check(monday, fresh: true), FolderStanding.ok);
      await laptop.cloud.keepIn(drive.path, monday);
      await settle(laptop);
      expect(await laptop.cloud.check(monday, fresh: true), FolderStanding.ok);
    }

    /// [on] finds the other's changes, brings them in and writes both.
    Future<CombinedIn> bringIn(_Computer on) async {
      expect(
        await on.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final done = await on.cloud.bringIn(tuesday);
      expect(await on.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      return done!;
    }

    Future<TxnData> bought(_Computer on, String payee) async =>
        (await on.db.loadLedger()).txns.singleWhere((t) => t.payee == payee);

    test('a sync service\'s copy of a computer\'s change file ("(1)") is '
        'not read again from its start: a row changed since stays, and '
        'nothing is settled over and over (#662)', () async {
      await agree();
      // The laptop (the phone, on the night) adds a row; the Mac takes it.
      await laptop.spend('Nomin', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      expect((await bringIn(mac)).transactions, 1);
      // Google Drive leaves a copy of the laptop's file beside it.
      final theirs = changeFileName(await laptop.cloud.computerId());
      await File('${drive.path}/$theirs').copy(
        '${drive.path}/${theirs.replaceFirst('.betterbudget', ' (1).betterbudget')}',
      );
      // The Mac changes that row (an import matching it, on the night).
      final row = await bought(mac, 'Nomin');
      await mac.db.editTransaction(
        transactionId: row.id,
        accountId: await mac.account('TDB Checking'),
        date: tuesday,
        today: tuesday,
        payee: 'Nomin',
        memo: 'POS Purchase - NOMIN',
      );
      // Look after look: nothing to bring in, nothing settled, the change
      // kept.
      for (var round = 0; round < 3; round++) {
        expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      }
      expect(await mac.db.resolves(), isEmpty);
      expect((await bought(mac, 'Nomin')).memo, 'POS Purchase - NOMIN');
      // And the laptop gets it.
      await settle(laptop, tuesday);
      expect((await bought(laptop, 'Nomin')).memo, 'POS Purchase - NOMIN');
    });

    // ---------- a bank row deleted and brought in again (#664) ----------

    Future<ImportRecord> import(_Computer on, List<ImportRow> rows) async {
      final account = await on.account('TDB Checking');
      final p = await on.db.planImport(
        account,
        rows,
        importKeys(account, rows),
      );
      return on.db.applyImport(
        accountId: account,
        plan: p.rows,
        uncategorizedNames: ['Not categorized'],
      );
    }

    Future<int> live(_Computer on, int amount) async =>
        (await on.db.loadLedger())
            .registerFor(await on.account('TDB Checking'))
            .posted
            .where((r) => r.amount == amount)
            .length;

    Future<Cleared> clearedOf(_Computer on, int txnId) async =>
        (await on.db.loadLedger())
            .registerFor(await on.account('TDB Checking'))
            .posted
            .singleWhere((r) => r.txnId == txnId)
            .cleared;

    test('a bank row deleted on both, brought back on one by an import, '
        'reaches the other as that row; undo and redo too (#664)', () async {
      await agree();
      final rows = [
        ImportRow(
          sourceRow: 0,
          date: DateTime(2026, 10, 5),
          amount: -2500000,
          payee: 'POS NOMIN',
        ),
      ];
      final first = await import(mac, rows);
      final gone = first.added.keys.single;
      await mac.db.softDelete(gone);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await live(laptop, -2500000), 0);
      // The file again on the Mac: the row comes back, and so on the laptop.
      final again = await import(mac, rows);
      expect(again.revived, [gone]);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await live(laptop, -2500000), 1);
      expect(await clearedOf(laptop, gone), Cleared.cleared);
      // Undone on the Mac: gone on both; redone: back on both.
      await mac.db.undoImport(again);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await live(laptop, -2500000), 0);
      await mac.db.redoImport(again, await mac.account('TDB Checking'));
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await live(laptop, -2500000), 1);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a bank row deleted beside a typed row of its amount: an import on '
        'one computer moves its key to the typed row, and the other takes '
        'the move in; undo and redo too (#664)', () async {
      await agree();
      final rows = [
        ImportRow(
          sourceRow: 0,
          date: DateTime(2026, 10, 5),
          amount: -1250000,
          payee: 'POS 5555',
        ),
      ];
      final first = await import(mac, rows);
      await mac.db.softDelete(first.added.keys.single);
      // The same money typed under its own name (as a bill confirmed by
      // hand): uncleared.
      await mac.spend('Tithing', monday);
      final typed = (await bought(mac, 'Tithing')).id;
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await clearedOf(laptop, typed), Cleared.uncleared);
      final again = await import(mac, rows);
      expect(again.matched.single.transactionId, typed);
      expect(again.freed, hasLength(1));
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await clearedOf(laptop, typed), Cleared.cleared);
      expect(await live(laptop, -1250000), 1);
      await mac.db.undoImport(again);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await clearedOf(laptop, typed), Cleared.uncleared);
      await mac.db.redoImport(again, await mac.account('TDB Checking'));
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await clearedOf(laptop, typed), Cleared.cleared);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    // ---------- a restore and an erase, as ordinary changes (step 5) ----------

    test('the one put back after the folder’s was taken in is written, and '
        'reaches the other computer as ordinary changes', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      await laptop.cloud.check(tuesday);
      final candidate = await laptop.backups.inspect(
        laptop.cloud.theirs!.copy.path,
        tuesday,
      );
      final done = await laptop.backups.restore(
        candidate,
        tuesday,
        fromFolder: true,
      );
      expect(await laptop.payees(), contains('Nomin'));
      // Undo, still on the folder: putting the ledger back is this
      // computer's own change (ADR 0005, step 5), written, not taken for an
      // old one.
      await laptop.backups.replaceWith(done.before, tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      // The Mac takes it as it takes any change: nothing asked.
      await bringIn(mac);
      expect(await mac.payees(), isNot(contains('Nomin')));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('an erase here reaches the other computer as ordinary changes: one '
        'ledger, emptied on both, nothing asked; its undo comes back on '
        'both', () async {
      await mac.spend('Nomin', monday);
      await mac.cloud.check(monday);
      await laptop.cloud.keepIn(drive.path, monday);
      if (await laptop.cloud.check(monday, fresh: true) ==
          FolderStanding.combine) {
        await laptop.cloud.bringIn(monday);
      }
      expect(await laptop.cloud.check(monday, fresh: true), FolderStanding.ok);
      final id = (await laptop.db.syncState()).ledger;
      final before = await laptop.backups.saveBeforeNewLedger(tuesday);
      await laptop.db.startNewLedger(tuesday, keepCategories: false);
      // The same ledger, emptied: written to the folder with no question.
      expect((await laptop.db.syncState()).ledger, id);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect((await lookAtLedger(folderLedger(), null)).ledger, id);
      await bringIn(mac);
      final macs = await mac.db.loadLedger();
      expect(macs.txns, isEmpty);
      expect(macs.balanceSheetAccounts, isEmpty);
      expect((await mac.db.syncState()).ledger, id);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );

      // Undo, as the popup does: what was there is put back, on both.
      await laptop.backups.replaceWith(before, tuesday);
      expect(await laptop.payees(), contains('Nomin'));
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      await bringIn(mac);
      expect(await mac.payees(), contains('Nomin'));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a change the other computer made meanwhile comes in on top of an '
        'erase', () async {
      await agree();
      await laptop.db.startNewLedger(tuesday, keepCategories: true);
      await laptop.cloud.check(tuesday, fresh: true);
      // The Mac hasn't seen the erase: a new account and a purchase.
      await mac.db.addAccount(name: 'Khan Savings', type: AccountType.asset);
      await mac.cloud.check(tuesday, fresh: true);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      for (final c in [mac, laptop]) {
        final l = await c.db.loadLedger();
        expect(l.balanceSheetAccounts.map((a) => a.name), ['Khan Savings']);
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    // ---------- where an older build kept the popup that stayed (step 4) ----------

    Future<String?> told(_Computer c) async =>
        (await c.db.loadLedger()).prefs[SyncKeys.told];

    test('what the popup says is kept in the encrypted ledger as this '
        'computer’s own: not in the digest, not a change, not sent', () async {
      await agree();
      final digest = (await mac.db.sealState()).digest;
      final seq = await mac.db.lastChangeSeq();
      await mac.db.setPreference(SyncKeys.told, '{"ledger":"x","asks":[]}');
      expect((await mac.db.sealState()).digest, digest);
      expect(await mac.db.lastChangeSeq(), seq);
      expect(await told(mac), isNotNull);
      // The folder's ledger the Mac writes holds it, and the laptop taking
      // that ledger whole doesn't.
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.cloud.check(tuesday, fresh: true);
      await laptop.open(tuesday);
      expect(await told(laptop), isNull);
    });

    test('a restore, an erase and a ledger taken whole each drop it', () async {
      await agree();
      // Kept in a backup, then put back: not this ledger's any more.
      await laptop.db.setPreference(SyncKeys.told, '{"ledger":"x"}');
      final old = await laptop.backups.keepBefore(monday);
      await laptop.backups.replaceWith(old, tuesday);
      expect(await told(laptop), isNull);
      // Erased: a new ledger, nothing said of the old.
      await laptop.db.setPreference(SyncKeys.told, '{"ledger":"x"}');
      await laptop.db.startNewLedger(tuesday, keepCategories: true);
      expect(await told(laptop), isNull);
      // The folder's ledger taken whole.
      await mac.db.setPreference(SyncKeys.told, '{"ledger":"y"}');
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await mac.cloud.check(tuesday, fresh: true);
      await mac.open(tuesday);
      expect(await told(mac), isNull);
    });

    test('a new row’s id is one no other computer gives', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await laptop.spend('E-Mart', tuesday);
      await laptop.spend('Shangri-La', tuesday);
      final ids = [
        (await bought(mac, 'Nomin')).id,
        (await bought(laptop, 'E-Mart')).id,
        (await bought(laptop, 'Shangri-La')).id,
      ];
      expect(ids.toSet(), hasLength(3));
      expect(ids.every((id) => id > 1 << 50), isTrue);
      // And rows still sort in the order they were made.
      expect(ids[2], greaterThan(ids[1]));
    });

    test('round after round, each brings in only what is new', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.spend('E-Mart', tuesday);
      expect((await bringIn(laptop)).transactions, 1);

      // The Mac goes on before it has seen what the laptop wrote: both
      // open at once.
      await mac.spend('Shangri-La', tuesday);
      expect((await bringIn(mac)).transactions, 1);
      await laptop.db.renameAccount(
        await laptop.account('Cash wallet'),
        'Wallet',
      );
      final third = await bringIn(laptop);
      expect(third.transactions, 1);
      expect(third.others, 0);

      final fourth = await bringIn(mac);
      expect(fourth.transactions, 0);
      expect(fourth.others, 1);
      for (final computer in [mac, laptop]) {
        final payees = await computer.payees();
        for (final payee in ['Nomin', 'E-Mart', 'Shangri-La']) {
          expect(payees.where((p) => p == payee), hasLength(1));
        }
        await computer.account('Wallet');
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a row typed on an account another computer moved to another '
        'budget meanwhile is filed under that budget’s category of the same '
        'name on both, and nobody is asked (#719)', () async {
      final business = await mac.db.createBudget('Business');
      await mac.db.createCategory('Groceries', budget: business);
      await agree();
      final checking = await mac.account('TDB Checking');
      await mac.db.moveAccountToBudget(checking, business, today: tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      // The laptop hasn't heard: the household's Groceries.
      final household = (await laptop.db.loadLedger()).accounts.values
          .singleWhere(
            (a) => a.isCategory && a.name == 'Groceries' && a.budgetId == null,
          );
      await laptop.db.postSimple(
        accountId: checking,
        date: tuesday,
        today: tuesday,
        payee: 'Nomin',
        counterAccountId: household.id,
        amount: -1250000,
      );

      await bringIn(laptop);
      await bringIn(mac);
      for (final c in [mac, laptop]) {
        final data = await c.db.loadLedger();
        final theirs = data
            .inBudget(business)
            .singleWhere((a) => a.isCategory && a.name == 'Groceries');
        expect(
          (await bought(c, 'Nomin')).entries.map((e) => e.accountId),
          unorderedEquals([checking, theirs.id]),
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    /// A budget Business with an account, a category and a row, on both.
    Future<({int budget, int bank, int fuel})> business() async {
      final budget = await mac.db.createBudget('Business');
      final bank = await mac.db.createAccount(
        name: 'Business bank',
        type: AccountType.asset,
        budget: budget,
      );
      final fuel = await mac.db.createCategory('Fuel', budget: budget);
      await mac.db.postSimple(
        accountId: bank,
        date: tuesday,
        today: tuesday,
        payee: 'Petrovis',
        counterAccountId: fuel,
        amount: -3000000,
      );
      await agree();
      return (budget: budget, bank: bank, fuel: fuel);
    }

    Future<void> same() async {
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
      for (final c in [mac, laptop]) {
        final data = await c.db.loadLedger();
        expect(data.budgets, hasLength(1));
        expect(
          data.accounts.values.where((a) => !a.deleted && a.budgetId != null),
          isEmpty,
        );
      }
    }

    test('a budget an older version makes comes across, to be asked about '
        'here (#933)', () async {
      await agree();
      await laptop.db.createBudget('Rental flat');
      await laptop.cloud.check(tuesday, fresh: true);
      await bringIn(mac);
      expect(
        (await mac.db.loadLedger()).budgets.map((b) => b.name),
        contains('Rental flat'),
      );
    });

    test('an extra budget moved on one, while an older version on the other '
        'adds an account, a category and a row to it: all of it is in the '
        'one budget on both (#933)', () async {
      final b = await business();
      await mac.db.deleteBudget(b.budget, keep: true);
      await mac.cloud.check(tuesday, fresh: true);
      // The laptop hasn't heard.
      final till = await laptop.db.createAccount(
        name: 'Till',
        type: AccountType.asset,
        budget: b.budget,
      );
      final tools = await laptop.db.createCategory('Tools', budget: b.budget);
      await laptop.db.postSimple(
        accountId: till,
        date: tuesday,
        today: tuesday,
        payee: 'Hardware shop',
        counterAccountId: tools,
        amount: -700000,
      );
      await bringIn(laptop);
      await bringIn(mac);
      await same();
      for (final c in [mac, laptop]) {
        expect(
          (await bought(c, 'Hardware shop')).entries.map((e) => e.accountId),
          unorderedEquals([till, tools]),
        );
      }
    });

    for (final other in [true, false]) {
      test(
        'an extra budget moved on one and ${other ? 'moved' : 'deleted'} '
        'on the other at the same time: the two end the same (#933)',
        () async {
          final b = await business();
          await mac.db.deleteBudget(b.budget, keep: true);
          await laptop.db.deleteBudget(b.budget, keep: other);
          await mac.cloud.check(tuesday, fresh: true);
          // Answered the same, there may be nothing to bring in.
          for (final c in [laptop, mac, laptop]) {
            if (await c.cloud.check(tuesday, fresh: true) ==
                FolderStanding.combine) {
              await c.cloud.bringIn(tuesday);
            }
            await c.cloud.check(tuesday, fresh: true);
          }
          await same();
          final data = await mac.db.loadLedger();
          expect(data.accounts[b.bank]!.deleted, !other);
        },
      );
    }

    test('a phone’s entries both took in are in once, and nobody is asked, '
        'nor told', () async {
      await agree();
      final inbox = PhoneInbox(
        device: 'pixel',
        categories: const [
          PhoneCategory(id: 'p1', name: 'Coffee', leftMinor: 0),
        ],
        entries: [
          for (final (id, category) in [
            ('e1', 'p1'),
            ('e2', '${await mac.account('Groceries')}'),
          ])
            PhoneEntry(
              id: id,
              categoryId: category,
              accountId: '${await mac.account('TDB Checking')}',
              payee: 'Tom N Toms',
              amountMinor: -850000,
              date: DateTime(2026, 10, 6),
              madeAt: tuesday,
            ),
        ],
      );
      final before = (await mac.db.loadLedger()).txns.length;
      await mac.db.takePhoneEntries([inbox], today: tuesday);
      await laptop.db.takePhoneEntries([inbox], today: tuesday);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      // The two made the same rows under the same ids: the ledgers are
      // one, and the laptop has nothing to write.
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      final data = await laptop.db.loadLedger();
      expect(data.txns, hasLength(before + 2));
      expect(
        data.accounts.values.where((a) => a.name == 'Coffee'),
        hasLength(1),
      );
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
    });

    test('the same payday, phone entry and bank rows get one id on both '
        'computers, and the two are one ledger with nothing to tell', () async {
      // A pay, which agree() carries to the laptop; then the next payday,
      // scheduled on each from it.
      await mac.db.savePaySchedule(
        accountId: await mac.account('TDB Checking'),
        amount: 2500000,
        rule: PayRule.monthly,
        today: monday,
      );
      await agree();
      final mac1 = await mac.db.ensurePaydays(DateTime(2026, 12, 1));
      final laptop1 = await laptop.db.ensurePaydays(DateTime(2026, 12, 1));
      expect(mac1, isNotEmpty);
      expect(mac1, laptop1);
      expect(mac1.every(isSharedRowId), isTrue);
      // A phone's entry, taken in on each.
      final inbox = PhoneInbox(
        device: 'pixel',
        categories: const [],
        entries: [
          PhoneEntry(
            id: 'e9',
            categoryId: '${await mac.account('Groceries')}',
            accountId: '${await mac.account('TDB Checking')}',
            payee: 'Tom N Toms',
            amountMinor: -850000,
            date: DateTime(2026, 10, 6),
            madeAt: tuesday,
          ),
        ],
      );
      final mac2 = (await mac.db.takePhoneEntries([inbox], today: tuesday))!;
      final laptop2 = (await laptop.db.takePhoneEntries([
        inbox,
      ], today: tuesday))!;
      expect(mac2.transactionIds, laptop2.transactionIds);
      expect(mac2.transactionIds.every(isSharedRowId), isTrue);
      // The same bank file, imported on each.
      final checking = await mac.account('TDB Checking');
      final rows = [
        for (final (day, amount, payee) in [
          (3, -1250000, 'НОМИН POS'),
          (4, -500000, 'Emart'),
        ])
          ImportRow(
            sourceRow: day,
            date: DateTime(2026, 10, day),
            amount: amount,
            payee: payee,
          ),
      ];
      Future<List<int>> import(_Computer on) async {
        final plan = await on.db.planImport(
          checking,
          rows,
          importKeys(checking, rows),
        );
        final record = await on.db.applyImport(
          accountId: checking,
          plan: plan.rows,
          uncategorizedNames: ['Not categorized'],
        );
        return record.added.keys.toList()..sort();
      }

      final mac3 = await import(mac);
      final laptop3 = await import(laptop);
      expect(mac3, hasLength(2));
      expect(mac3, laptop3);
      expect(mac3.every(isSharedRowId), isTrue);
      // Their entries too, so the two ledgers hold the same rows.
      Future<Set<int>> entryIds(_Computer on) async => {
        for (final t in (await on.db.loadLedger()).txns)
          if ([...mac1, ...mac2.transactionIds, ...mac3].contains(t.id))
            for (final e in t.entries) e.id,
      };
      expect(await entryIds(mac), await entryIds(laptop));

      // Each changed its ledger, alike: the two are one, nothing is
      // combined, written or said, and each holds one of everything.
      await mac.cloud.check(tuesday, fresh: true);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      final before = (await mac.db.loadLedger()).txns.length;
      expect((await laptop.db.loadLedger()).txns, hasLength(before));
      expect(
        (await laptop.db.loadLedger()).txns.where((t) => t.payee == 'Emart'),
        hasLength(1),
      );
    });

    test('the second computer to upgrade, with changes its log never saw, '
        'joins the first: one ledger id, nothing lost', () async {
      // The laptop as the older build left it: no vector, no id, and a
      // change its log never saw.
      await laptop.db.setPreference(SyncKeys.applied, null);
      await laptop.db.setPreference(SyncKeys.ledger, null);
      await laptop.spend('E-Mart', monday);
      await laptop.db.customStatement('DELETE FROM changes');
      final id = (await lookAtLedger(folderLedger(), null)).ledger;
      expect(id, isNotNull);
      // Its first write: the older look, whole, which carries the folder's
      // id and vector on and marks the file.
      await laptop.cloud.keepIn(drive.path, tuesday);
      expect(laptop.cloud.value.standing, FolderStanding.ok);
      final look = await lookAtLedger(folderLedger(), null);
      expect(look.ledger, id);
      expect(look.applied.keys, hasLength(2));
      expect(look.whole, isNotNull);
      // The Mac takes it whole, as the older look would, once.
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.newer);
      await mac.open(tuesday);
      expect(await mac.payees(), contains('E-Mart'));
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect((await mac.db.syncState()).ledger, id);
      // From here on, change files.
      await laptop.spend('Nomin', tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect((await bringIn(mac)).transactions, 1);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a folder ledger ahead on a computer whose file hasn’t come is '
        'taken whole, once', () async {
      await agree();
      await laptop.spend('E-Mart', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      await bringIn(mac);
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      // The Mac's file hasn't arrived.
      final macFile = File(
        '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
      );
      final aside = File('${root.path}/aside.betterbudget-changes');
      await macFile.rename(aside.path);
      expect(
        await laptop.cloud.check(tuesday, fresh: true),
        FolderStanding.newer,
      );
      await laptop.open(tuesday);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
      // Once: the laptop's own count didn't go down with its log.
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      await aside.rename(macFile.path);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('the same row deleted on both: the two agree to the byte, and '
        'nobody rewrites the folder’s ledger', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final id = (await bought(mac, 'Nomin')).id;
      await mac.db.softDelete(id);
      await mac.cloud.check(tuesday, fresh: true);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await laptop.db.softDelete(id);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
      final bytes = await folderLedger().readAsBytes();
      for (var round = 0; round < 2; round++) {
        expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
        expect(
          await laptop.cloud.check(tuesday, fresh: true),
          FolderStanding.ok,
        );
      }
      expect(await folderLedger().readAsBytes(), bytes);
    });

    test('a change file that starts past what was applied here: the folder’s '
        'ledger, which holds what the file dropped, is taken whole', () async {
      await agree();
      final older = File('${root.path}/older.betterbudget');
      await folderLedger().copy(older.path);
      await laptop.spend('Shangri-La', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      expect((await bringIn(mac)).transactions, 1);
      // Published, but the Mac hasn't looked; then the laptop takes an
      // older copy of the folder's ledger whole (its log is cleared) and
      // spends again.
      await laptop.spend('Emart', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      await laptop.backups.restore(
        await laptop.backups.inspect(older.path, tuesday),
        tuesday,
        fromFolder: true,
      );
      await laptop.spend('Unitel', tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.newer);
      await mac.open(tuesday);
      expect(await mac.payees(), contains('Unitel'));
      expect(await mac.payees(), isNot(contains('Emart')));
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    // ---------- compaction (step 5) ----------

    Future<ChangeFile> fileOf(_Computer c) async => readChangeFile(
      File('${drive.path}/${changeFileName(await c.cloud.computerId())}'),
      c.backups.dataKey,
    );

    test('a computer’s file keeps only what the other computer and the '
        'folder’s ledger don’t hold yet', () async {
      await agree();
      final before = await mac.db.lastChangeSeq();
      await mac.spend('Nomin', tuesday);
      final spent = await mac.db.lastChangeSeq();
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      // The laptop, seen today, hasn't taken it: it stays in the file.
      var file = await fileOf(mac);
      expect(file.header.firstSeq, lessThanOrEqualTo(before + 1));
      expect(file.changes.map((c) => c.seq), contains(spent));

      expect((await bringIn(laptop)).transactions, 1);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      file = await fileOf(mac);
      expect(file.header.firstSeq, greaterThan(spent));
      expect(file.changes.where((c) => !c.isApplied), isEmpty);
      expect(await mac.db.changesSince(0), hasLength(1));
      // The laptop's own file is cut the same way once the Mac has its
      // changes; and changes go on coming both ways.
      await laptop.spend('E-Mart', tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect((await bringIn(mac)).transactions, 1);
      await mac.spend('Shangri-La', tuesday);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect((await bringIn(laptop)).transactions, 1);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      for (final computer in [mac, laptop]) {
        expect(
          await computer.payees(),
          containsAll(['Nomin', 'E-Mart', 'Shangri-La']),
        );
        expect(
          (await computer.db.changesSince(0))
              .where((c) => c.op != appliedMarkerOp),
          isEmpty,
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a computer put away for over six weeks doesn’t hold the other’s file '
        'back, and takes the folder’s ledger whole when it is back', () async {
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      final older = File('${root.path}/older.betterbudget');
      await folderLedger().copy(older.path);
      final had =
          (await fileOf(laptop)).header.applied[await mac.cloud.computerId()] ??
          0;
      await mac.spend('Nomin', later);
      await mac.spend('Shangri-La', later);
      final spent = await mac.db.lastChangeSeq();
      expect(await mac.cloud.check(later, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(later, fresh: true), FolderStanding.ok);
      final file = await fileOf(mac);
      expect(file.header.firstSeq, greaterThan(spent));
      expect(had, lessThan(spent));

      // Back, while the folder's ledger is still an older one (the small
      // file came first): waited for, not taken.
      final current = File('${root.path}/current.betterbudget');
      await folderLedger().copy(current.path);
      await older.copy(folderLedger().path);
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      await current.copy(folderLedger().path);
      // Back: what it missed is only in the folder's ledger.
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.newer,
      );
      await laptop.open(later);
      expect(await laptop.payees(), containsAll(['Nomin', 'Shangri-La']));
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(later, fresh: true), FolderStanding.ok);
      await laptop.spend('E-Mart', later);
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      await settle(mac, later);
      expect(await mac.payees(), contains('E-Mart'));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    // ---------- a log that stays small, whoever is behind (#865) ----------

    /// Changes on [c] that make its log about 600 KB.
    Future<void> fill(_Computer c, String mark) async {
      for (var i = 0; i < 6; i++) {
        await c.db.setPreference('test.$mark$i', mark * (100 * 1024));
      }
    }

    Future<int> logBytes(_Computer c) async => (await c.db.changesSince(0))
        .fold<int>(
          0,
          (n, r) => n + (r.before?.length ?? 0) + (r.after?.length ?? 0),
        );

    /// Once the laptop hasn't been seen for six weeks and more.
    final idle = tuesday.add(const Duration(days: 47));
    final idler = tuesday.add(const Duration(days: 48));

    /// The Mac fills its log and cuts it, the laptop not having looked.
    Future<void> macCuts() async {
      await fill(mac, 'a');
      for (final t in [tuesday, tuesday, idle, idler]) {
        await mac.cloud.check(t, fresh: true);
      }
      expect(await logBytes(mac), lessThan(1000));
    }

    /// The parts in the folder, by whose they are.
    Future<List<({String computer, int first, int last})>> partsOf(
      _Computer c,
    ) async {
      final id = await c.cloud.computerId();
      return [
        for (final f in drive.listSync())
          if (partOfName(f.uri.pathSegments.last) case final p?
              when p.computer == id)
            p,
      ];
    }

    int size(String computer) =>
        File('${drive.path}/${changeFileName(computer)}').lengthSync();

    /// The Mac with 600 KB of changes the laptop hasn't read, sealed.
    Future<DateTime> macSeals({bool olderLedger = false}) async {
      await agree();
      final before = olderLedger ? await folderLedger().readAsBytes() : null;
      await mac.spend('Nomin', tuesday);
      await fill(mac, 'a');
      await mac.cloud.check(tuesday, fresh: true);
      await mac.cloud.check(tuesday, fresh: true);
      final later = tuesday.add(partLead);
      await mac.cloud.check(later, fresh: true);
      if (before != null) await folderLedger().writeAsBytes(before);
      return later;
    }

    test('a large list of changes goes out once, in a part of its own, and '
        'the change file is small after; whoever has yet to read them reads '
        'the part (#865)', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await fill(mac, 'a');
      await mac.cloud.check(tuesday, fresh: true);
      await mac.cloud.check(tuesday, fresh: true);
      final id = await mac.cloud.computerId();
      expect(await partsOf(mac), hasLength(1));
      // The part has the start of it on its way up.
      expect(size(id), greaterThan(500000));
      await mac.cloud.check(
        tuesday.add(const Duration(minutes: 9)),
        fresh: true,
      );
      expect(size(id), greaterThan(500000));
      final later = tuesday.add(partLead);
      await mac.cloud.check(later, fresh: true);
      expect(size(id), lessThan(30000));
      final name = drive
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .singleWhere((n) => partOfName(n) != null);
      // Packed: the filler is one letter over and over.
      final part = File('${drive.path}/$name');
      expect(part.lengthSync(), lessThan(100000));
      final written = await part.readAsBytes();

      // The next change is small, and the part is never touched again.
      await mac.spend('E-Mart', later);
      await mac.cloud.check(later, fresh: true);
      expect(size(id), lessThan(30000));
      expect(await part.readAsBytes(), written);

      await settle(laptop, later);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
      expect(await laptop.db.preference('test.a0'), isNotNull);
      await settle(mac, later);
      // Everyone has read it: it goes.
      expect(await partsOf(mac), isEmpty);
      await settle(laptop, later);
      expect(laptop.cloud.value.standing, FolderStanding.ok);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a log that starts late, with no note of a cut, is sealed once, and '
        'its part is left alone (#865)', () async {
      await agree();
      // As a ledger taken whole from the folder leaves it: the numbers go on.
      await mac.db.customStatement('DELETE FROM changes');
      await mac.spend('Nomin', tuesday);
      await fill(mac, 'a');
      expect(await mac.db.firstChangeSeq(), greaterThan(1));
      expect(await mac.db.logCutAt(), 0);
      await mac.cloud.check(tuesday, fresh: true);
      await mac.cloud.check(tuesday, fresh: true);
      final id = await mac.cloud.computerId();
      final p = (await partsOf(mac)).single;
      final part = File('${drive.path}/${partFileName(id, p.first, p.last)}');
      final old = DateTime(2020);
      part.setLastModifiedSync(old);
      for (final m in [1, 5, 9]) {
        await mac.cloud.check(tuesday.add(Duration(minutes: m)), fresh: true);
        expect(part.lastModifiedSync(), old);
      }
      final later = tuesday.add(partLead);
      await mac.cloud.check(later, fresh: true);
      expect(size(id), lessThan(30000));
      for (var i = 0; i < 3; i++) {
        await mac.spend('E-Mart $i', later);
        await mac.cloud.check(later, fresh: true);
        expect(size(id), lessThan(30000));
        expect(part.lastModifiedSync(), old);
      }
      expect(await mac.db.logSize(), lessThan(30000));

      await settle(laptop, later);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart 2']));
      expect(
        (await mac.db.sealState()).shared,
        (await laptop.db.sealState()).shared,
      );
    });

    test(
      'keep mine uses the folder ledger for a missing part (#958)',
      () async {
        final later = await macSeals();
        // The ledger has the sealed part. A newer transaction is still
        // only in the small file that follows it.
        mac.cloud.ledgerEvery = const Duration(days: 1);
        final snapshot = await folderLedger().readAsBytes();
        await mac.spend('Shangri-La', later);
        await mac.cloud.check(later, fresh: true);
        expect(await folderLedger().readAsBytes(), snapshot);
        final part = drive.listSync().whereType<File>().singleWhere(
          (f) => partOfName(f.uri.pathSegments.last) != null,
        );
        final aside = await part.rename('${root.path}/part');
        await laptop.spend('E-Mart', later);
        final kept = await laptop.cloud.keepMine(later);
        await aside.rename(part.path);
        await settle(laptop, later);
        await settle(mac, later);
        await settle(laptop, later);
        for (final c in [laptop, mac]) {
          expect(await c.payees(), contains('E-Mart'));
          expect(await c.payees(), isNot(contains('Nomin')));
          expect(await c.payees(), isNot(contains('Shangri-La')));
          expect(await c.cloud.check(later, fresh: true), FolderStanding.ok);
          expect(await c.db.preference('test.a0'), isNull);
        }
        expect(
          (await laptop.db.sealState()).shared,
          (await mac.db.sealState()).shared,
        );
        await mac.spend('New purchase', later);
        await settle(mac, later);
        await settle(laptop, later);
        expect(await laptop.payees(), contains('New purchase'));
        final restored = await laptop.backups.inspect(kept.theirs!.path, later);
        await laptop.backups.restore(restored, later);
        expect(await laptop.payees(), containsAll(['Nomin', 'Shangri-La']));
      },
    );

    test(
      'keep mine cannot trust a missing part to an unsealed ledger (#958)',
      () async {
        final later = await macSeals();
        final part = drive.listSync().whereType<File>().singleWhere(
          (f) => partOfName(f.uri.pathSegments.last) != null,
        );
        await part.rename('${root.path}/part');
        final raw = sqlite3.open(folderLedger().path);
        raw.execute(
          "UPDATE accounts SET name = 'Food' WHERE name = 'Groceries'",
        );
        raw.close();
        expect((await lookAtLedger(folderLedger(), null)).sealed, isFalse);
        final original = await folderLedger().readAsBytes();
        final before = await laptop.db.syncState();
        await expectLater(
          laptop.cloud.keepMine(later),
          throwsA(isA<FolderLedgerUnreadable>()),
        );
        expect(await folderLedger().readAsBytes(), original);
        expect((await laptop.db.syncState()).applied, before.applied);
        expect(await laptop.db.lastChangeSeq(), before.lastSeq);
      },
    );

    test(
      'keep mine refuses a missing part absent from the folder ledger (#958)',
      () async {
        final later = await macSeals(olderLedger: true);
        final part = drive.listSync().whereType<File>().singleWhere(
          (f) => partOfName(f.uri.pathSegments.last) != null,
        );
        final aside = await part.rename('${root.path}/part');
        await laptop.spend('E-Mart', later);
        final original = await folderLedger().readAsBytes();
        final before = await laptop.db.syncState();
        await expectLater(
          laptop.cloud.keepMine(later),
          throwsA(isA<FolderLedgerUnreadable>()),
        );
        expect(await folderLedger().readAsBytes(), original);
        expect((await laptop.db.syncState()).applied, before.applied);
        expect(await laptop.db.lastChangeSeq(), before.lastSeq);
        await aside.rename(part.path);
        await laptop.cloud.keepMine(later);
        await settle(mac, later);
        expect(await mac.payees(), isNot(contains('Nomin')));
        expect(await mac.payees(), contains('E-Mart'));
      },
    );

    test('a part that isn’t here yet is waited for, and never said to be up to '
        'date; after a day the folder’s ledger is taken instead', () async {
      final later = await macSeals();
      final part = drive.listSync().whereType<File>().singleWhere(
        (f) => partOfName(f.uri.pathSegments.last) != null,
      );
      final aside = await part.rename('${root.path}/part');
      await laptop.spend('E-Mart', later);
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      // Half of it has come.
      final bytes = await aside.readAsBytes();
      await part.writeAsBytes(bytes.sublist(0, 4096));
      expect(
        await laptop.cloud.check(
          later.add(const Duration(hours: 1)),
          fresh: true,
        ),
        FolderStanding.arriving,
      );
      final day = later.add(const Duration(days: 1, hours: 1));
      await settle(laptop, day);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
      await settle(mac, day);
      await settle(laptop, day);
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a part that never comes is given up on after a day, in an app that '
        'is closed and opened again too, and is copied out once', () async {
      final later = await macSeals();
      final part = drive.listSync().whereType<File>().singleWhere(
        (f) => partOfName(f.uri.pathSegments.last) != null,
      );
      final bytes = await part.readAsBytes();
      await part.writeAsBytes(bytes.sublist(0, bytes.length - 4096));
      await laptop.cloud.check(later, fresh: true);
      // Only Linux exposes /proc/self/io. Exercise restart and recovery
      // on every platform, and measure write volume on Linux as well.
      final from = Platform.isLinux ? _bytesWritten() : null;
      for (var i = 0; i < 10; i++) {
        await laptop.cloud.check(later.add(Duration(seconds: 15 * i)));
      }
      if (from != null) expect(_bytesWritten() - from, lessThan(5000));
      await part.delete();
      FolderStanding? found;
      for (final hours in [6, 12, 18, 25]) {
        final again = CloudFolder(laptop.backups, access: _Access(laptop.name));
        final at = later.add(Duration(hours: hours));
        await again.load(at);
        found = await again.check(at, fresh: true);
        if (hours < 24) {
          expect(found, FolderStanding.arriving);
        } else {
          expect(found, isNot(FolderStanding.arriving));
          expect(
            again.theirs!.look.applied[await mac.cloud.computerId()],
            (await mac.db.syncState()).lastSeq,
          );
        }
        again.dispose();
      }
    });

    test('changes in a part are moved out of the ledger’s own file, and its '
        'copies are small; the log still has them all', () async {
      await agree();
      await fill(mac, 'a');
      await fill(mac, 'b');
      final all = await mac.db.changesSince(0);
      for (final t in [tuesday, tuesday, tuesday.add(partLead)]) {
        await mac.cloud.check(t, fresh: true);
      }
      await mac.cloud.check(tuesday.add(partLead), fresh: true);
      expect(await mac.db.logSize(), lessThan(20000));
      final now = await mac.db.changesSince(0);
      expect(now.where((r) => all.contains(r)), all);
      final copies = Directory('${mac.dir.path}/Backups');
      // As it was, once, before the first move.
      expect(
        copies.listSync().where((f) => f.path.contains(Backups.historyPrefix)),
        hasLength(1),
      );
      final copy = '${mac.dir.path}/copy.betterbudget';
      await mac.db.copyTo(copy);
      // The settings themselves are still 100 KB each.
      expect(File(copy).lengthSync(), lessThan(2200000));
      await settle(laptop, tuesday.add(partLead));
      expect(
        (await mac.db.sealState()).shared,
        (await laptop.db.sealState()).shared,
      );
    });

    test('older changes that can’t be read for one look: their part stays in '
        'the folder', () async {
      final later = await macSeals();
      expect(await partsOf(mac), hasLength(1));
      final older = Directory('${mac.dir.path}/Changes');
      final file = older.listSync().whereType<File>().single;
      final bytes = await file.readAsBytes();
      await file.writeAsBytes(List.filled(9000, 7));
      mac.db.history = null; // Opened again.
      await mac.cloud.check(later, fresh: true);
      await file.writeAsBytes(bytes);
      await mac.cloud.check(later, fresh: true);
      expect(await partsOf(mac), hasLength(1));
      expect(older.listSync(), hasLength(1));
      await laptop.spend('E-Mart', later);
      await settle(laptop, later);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
    });

    test('sharing stopped, and started again in the same folder: the changes '
        'made in between reach the other', () async {
      final later = await macSeals();
      await mac.cloud.stop();
      await mac.spend('E-Mart', later);
      final before = await mac.db.changesSince(0);
      final again = CloudFolder(mac.backups, access: _Access(mac.name));
      await again.load(later);
      again.dispose();
      expect(await mac.db.changesSince(0), before);
      await mac.cloud.keepIn(drive.path, later);
      await settle(mac, later);
      await settle(laptop, later);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
    });

    test('a part taken out of the folder: its changes are back in the change '
        'file within a day, and sealed again', () async {
      final later = await macSeals();
      final part = drive.listSync().whereType<File>().singleWhere(
        (f) => partOfName(f.uri.pathSegments.last) != null,
      );
      await part.delete();
      final day = later.add(const Duration(days: 1));
      await mac.cloud.check(day, fresh: true);
      final id = await mac.cloud.computerId();
      expect((await fileOf(mac)).header.sealedFrom, isNull);
      expect(size(id), greaterThan(500000));
      await settle(laptop, day);
      expect(await laptop.payees(), contains('Nomin'));
      expect(laptop.cloud.value.standing, FolderStanding.ok);
    });

    test(
      'a folder with no room for a part isn’t written to at every look',
      () async {
        await agree();
        await fill(mac, 'a');
        await mac.cloud.check(tuesday, fresh: true);
        final io = _NoRoomForParts();
        final again = CloudFolder(
          mac.backups,
          access: _Access(mac.name),
          io: io,
        );
        addTearDown(again.dispose);
        await again.load(tuesday);
        final day = tuesday.add(const Duration(days: 2));
        await again.check(day, fresh: true);
        await fill(mac, 'b');
        for (var i = 0; i < 240; i++) {
          await again.check(day.add(Duration(seconds: 15 * i)));
        }
        expect(io.refused, inInclusiveRange(1, 8));
        expect(again.value.standing, FolderStanding.ok);
        expect(size(await mac.cloud.computerId()), greaterThan(500000));
      },
    );

    for (final restarts in [false, true]) {
      test(
        'the folder’s ledger taken by a computer with parts out: its file '
        'says no more than the folder holds, and one that was away has it '
        'all at its next look${restarts ? ', opened again each time' : ''}',
        () async {
          await agree();
          final phone = _Computer(
            await Directory('${root.path}/phone').create(),
            'The phone',
            id: 'the-phone',
          );
          addTearDown(phone.close);
          await seedDemoIfEmpty(phone.db, monday);
          await phone.backups.restore(
            await phone.backups.inspect(folderLedger().path, monday),
            monday,
            fromFolder: true,
          );
          final all = [mac, laptop, phone];
          // A log's times are the clock's own.
          final now = DateTime.now().subtract(const Duration(days: 2));
          for (final c in all) {
            c.cloud.ledgerEvery = const Duration(days: 1);
          }
          await phone.cloud.keepIn(drive.path, now);
          for (var i = 0; i < 3; i++) {
            for (final c in all) {
              await settle(c, now);
            }
          }
          // The phone is off from here on.
          await laptop.spend('Nomin', now);
          await fill(laptop, 'a');
          final t = now.add(const Duration(days: 1));
          for (final at in [t, t, t.add(partLead)]) {
            await settle(laptop, at);
          }
          expect(await partsOf(laptop), hasLength(1));
          final t0 = t.add(const Duration(hours: 1));
          await laptop.spend('Shangri-La', t0);
          await settle(laptop, t0);
          await settle(mac, t0);
          final macs = File(
            '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
          );
          final old = await macs.readAsBytes();
          await mac.spend('E-Mart', t0);
          final t1 = t0.add(const Duration(days: 1));
          await settle(mac, t1);
          final fresh = await macs.readAsBytes();
          // The Mac's ledger comes down before its change file.
          await macs.writeAsBytes(old);
          expect(
            await laptop.cloud.check(t1, fresh: true),
            FolderStanding.newer,
          );
          await laptop.open(t1);
          await macs.writeAsBytes(fresh);
          await laptop.cloud.check(t1, fresh: true);
          expect((await fileOf(laptop)).header.sealedFrom, isNull);
          // Nor does it seal what it no longer has.
          final t2 = DateTime.now().add(const Duration(days: 2));
          await laptop.cloud.check(t2, fresh: true);
          await laptop.cloud.check(t2.add(partLead), fresh: true);
          for (final p in await partsOf(laptop)) {
            expect(p.first, greaterThan(100));
          }

          await phone.spend('Own', t1);
          for (var i = 0; i < 3; i++) {
            final cloud = restarts
                ? CloudFolder(
                    phone.backups,
                    access: _Access(phone.name, id: 'the-phone'),
                  )
                : phone.cloud;
            if (restarts) await cloud.load(t2);
            final found = await cloud.check(t2, fresh: true);
            if (found == FolderStanding.combine) await cloud.bringIn(t2);
            if (restarts) cloud.dispose();
          }
          expect(
            await phone.payees(),
            containsAll(['Nomin', 'Shangri-La', 'E-Mart', 'Own']),
          );
        },
      );
    }

    test('the folder picked while another’s changes are on their way: waited '
        'for, never a ledger that can’t be read, to be replaced', () async {
      final later = await macSeals();
      final part = drive.listSync().whereType<File>().singleWhere(
        (f) => partOfName(f.uri.pathSegments.last) != null,
      );
      final aside = await part.rename('${root.path}/part');
      await laptop.spend('E-Mart', later);
      await laptop.cloud.stop();
      await laptop.cloud.keepIn(drive.path, later);
      expect(laptop.cloud.value.path, drive.path);
      expect(laptop.cloud.value.standing, FolderStanding.arriving);
      expect(laptop.cloud.value.awaiting, isTrue);
      await aside.rename(part.path);
      await settle(laptop, later);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
    });

    test('a part comes down after the change file, under the name iCloud '
        'gives a copy: read all the same', () async {
      final later = await macSeals();
      final part = drive.listSync().whereType<File>().singleWhere(
        (f) => partOfName(f.uri.pathSegments.last) != null,
      );
      final aside = await part.rename('${root.path}/part');
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      await aside.rename(
        part.path.replaceFirst('.$partFileExtension', ' 2.$partFileExtension'),
      );
      await settle(laptop, later);
      expect(await laptop.payees(), contains('Nomin'));
      expect(laptop.cloud.value.standing, FolderStanding.ok);
    });

    test('nothing is sealed that a device on a version before parts, in use, '
        'has yet to read', () async {
      await agree();
      // The laptop's file as that version writes it.
      final laptops = File(
        '${drive.path}/${changeFileName(await laptop.cloud.computerId())}',
      );
      final db = sqlite3.open(laptops.path);
      db.execute('ALTER TABLE computer DROP COLUMN sealed_from');
      db.execute('UPDATE computer SET written_at = ?', [
        monday.toIso8601String(),
      ]);
      db.close();
      await fill(mac, 'a');
      for (final d in [0, 0, 1, 6]) {
        await mac.cloud.check(tuesday.add(Duration(days: d)), fresh: true);
      }
      expect(await partsOf(mac), isEmpty);
      // Not for ever: put away, it takes the folder's ledger when it's back.
      await mac.cloud.check(tuesday.add(const Duration(days: 9)), fresh: true);
      expect(await partsOf(mac), hasLength(1));
    });

    test('a small list is sealed once a day at most', () async {
      await agree();
      for (var d = 0; d < 4; d++) {
        final at = tuesday.add(Duration(days: d));
        await mac.spend('Shop $d', at);
        for (var i = 0; i < 3; i++) {
          await mac.cloud.check(at.add(partLead * i), fresh: true);
        }
        expect((await partsOf(mac)).length, lessThanOrEqualTo(d + 1));
      }
      await settle(laptop, tuesday.add(const Duration(days: 4)));
      expect(
        await laptop.payees(),
        containsAll([for (var d = 0; d < 4; d++) 'Shop $d']),
      );
    });

    test('a device gone for 90 days has its files taken out once the folder’s '
        'ledger holds what is in them; back, it catches up and writes them '
        'again', () async {
      await agree();
      await laptop.spend('Nomin', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      final id = await laptop.cloud.computerId();
      final file = File('${drive.path}/${changeFileName(id)}');
      await settle(mac, tuesday.add(const Duration(days: 89)));
      expect(file.existsSync(), isTrue);
      final gone = tuesday.add(const Duration(days: 91));
      await settle(mac, gone);
      await settle(mac, gone);
      // Just switched on, perhaps, with a folder as old as itself.
      expect(file.existsSync(), isTrue);
      await settle(mac, gone.add(goneSeenFor));
      expect(file.existsSync(), isFalse);

      await mac.spend('E-Mart', gone);
      await settle(mac, gone);
      await laptop.spend('Shangri-La', gone);
      for (var i = 0; i < 3; i++) {
        await settle(laptop, gone);
        await settle(mac, gone);
      }
      expect(file.existsSync(), isTrue);
      for (final c in [mac, laptop]) {
        expect(
          await c.payees(),
          containsAll(['Nomin', 'E-Mart', 'Shangri-La']),
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a computer behind the cut, with a purchase of its own nobody has, '
        'ends with everything once, and so does the other', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await macCuts();
      final had =
          (await fileOf(laptop)).header.applied[await mac.cloud.computerId()] ??
          0;
      expect((await fileOf(mac)).header.firstSeq, greaterThan(had + 1));

      await laptop.spend('E-Mart', idler);
      expect(
        await laptop.cloud.check(idler, fresh: true),
        FolderStanding.combine,
      );
      expect(await laptop.cloud.bringIn(idler), isNotNull);
      await settle(laptop, idler);
      await settle(mac, idler);
      await settle(laptop, idler);
      for (final c in [mac, laptop]) {
        final payees = await c.payees();
        expect(payees.where((p) => p == 'Nomin'), hasLength(1));
        expect(payees.where((p) => p == 'E-Mart'), hasLength(1));
        expect(await c.db.preference('test.a0'), isNotNull);
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    /// The laptop's folder on its own disk, with what the shared one held:
    /// the sync service has stopped between them. [join] is it going again,
    /// each file taking its writer's version.
    Future<Future<void> Function()> apart() async {
      final other = await Directory('${root.path}/L/BetterBudget')
          .create(recursive: true);
      for (final f in drive.listSync().whereType<File>()) {
        await f.copy('${other.path}/${f.uri.pathSegments.last}');
      }
      await laptop.cloud.keepIn(other.path, tuesday);
      final macs = changeFileName(await mac.cloud.computerId());
      final laptops = changeFileName(await laptop.cloud.computerId());
      return () async {
        await File('${drive.path}/$macs').copy('${other.path}/$macs');
        await File('${other.path}/$laptops').copy('${drive.path}/$laptops');
        for (final (from, to) in [(drive, other), (other, drive)]) {
          for (final f in from.listSync().whereType<File>()) {
            final name = f.uri.pathSegments.last;
            if (partOfName(name) != null) await f.copy('${to.path}/$name');
          }
        }
      };
    }

    /// Both make a large log and a purchase, looking for [days] days.
    Future<void> bothGoOn(int days) async {
      for (final (c, mark, payee) in [
        (mac, 'a', 'Nomin'),
        (laptop, 'b', 'E-Mart'),
      ]) {
        await fill(c, mark);
        await c.spend(payee, tuesday);
        await c.cloud.check(tuesday, fresh: true);
        for (var d = 0; d <= days; d++) {
          await c.cloud.check(tuesday.add(Duration(days: d)), fresh: true);
        }
      }
    }

    test('two computers in use whose folder stopped syncing for days don’t '
        'cut what the other needs: both end with both purchases', () async {
      await agree();
      final join = await apart();
      await bothGoOn(5);
      expect(await logBytes(mac), greaterThan(500000));
      expect(await logBytes(laptop), greaterThan(500000));
      final later = tuesday.add(const Duration(days: 5));
      await join();
      // The Mac's ledger is the one that stands.
      final theirs = File(
        '${root.path}/L/BetterBudget/${CloudFolder.fileName}',
      );
      await folderLedger().copy(theirs.path);
      await laptop.cloud.keepIn(drive.path, later);
      for (var i = 0; i < 3; i++) {
        await settle(laptop, later);
        await settle(mac, later);
      }
      for (final c in [mac, laptop]) {
        expect(await c.payees(), containsAll(['Nomin', 'E-Mart']));
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('apart so long that each cut past the other, the two never wait on '
        'each other for good: the question is asked', () async {
      await agree();
      final join = await apart();
      await bothGoOn(47);
      expect(await logBytes(mac), lessThan(1000));
      expect(await logBytes(laptop), lessThan(1000));
      await join();
      final theirs = File(
        '${root.path}/L/BetterBudget/${CloudFolder.fileName}',
      );
      await folderLedger().copy(theirs.path);
      final later = tuesday.add(const Duration(days: 47, hours: 1));
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      expect(
        await laptop.cloud.check(
          later.add(const Duration(days: 1)),
          fresh: true,
        ),
        FolderStanding.apart,
      );
      // Nothing of either was touched meanwhile.
      expect(await laptop.payees(), contains('E-Mart'));
      expect(await mac.payees(), contains('Nomin'));
    });

    test('a name changed on both, one behind the other’s cut and the other '
        'shut, is asked about within minutes, not in six weeks', () async {
      await agree();
      final wallet = await mac.account('Cash wallet');
      await mac.db.renameAccount(wallet, 'Purse');
      await macCuts();
      await laptop.db.renameAccount(wallet, 'Wallet');
      expect(
        await laptop.cloud.check(idler, fresh: true),
        FolderStanding.arriving,
      );
      expect(
        await laptop.cloud.check(
          idler.add(const Duration(minutes: 11)),
          fresh: true,
        ),
        FolderStanding.apart,
      );
    });

    test('a third device gets a purchase from one that was behind the cut '
        'and took the folder’s ledger whole', () async {
      await agree();
      final phone = _Computer(
        await Directory('${root.path}/phone').create(),
        'The phone',
      );
      addTearDown(phone.close);
      await seedDemoIfEmpty(phone.db, monday);
      await phone.backups.restore(
        await phone.backups.inspect(folderLedger().path, monday),
        monday,
        fromFolder: true,
      );
      await phone.cloud.keepIn(drive.path, monday);
      await settle(phone);
      await settle(mac);
      await settle(laptop);
      await fill(mac, 'a');
      for (final t in [tuesday, tuesday, idle]) {
        await mac.cloud.check(t, fresh: true);
        await settle(phone, t);
      }
      await mac.cloud.check(idler, fresh: true);
      expect(await logBytes(mac), lessThan(1000));
      await settle(phone, idler);
      // The laptop, behind, sends a purchase and is shut; the Mac takes it.
      await laptop.spend('E-Mart', idler);
      await laptop.cloud.check(idler, fresh: true);
      await settle(mac, idler);
      await settle(laptop, idler);
      await settle(phone, idler);
      expect(await phone.payees(), contains('E-Mart'));
    });

    /// A phone in the same folder, holding what the others hold.
    Future<_Computer> thirdDevice() async {
      final phone = _Computer(
        await Directory('${root.path}/phone').create(),
        'The phone',
      );
      addTearDown(phone.close);
      await seedDemoIfEmpty(phone.db, monday);
      await phone.backups.restore(
        await phone.backups.inspect(folderLedger().path, monday),
        monday,
        fromFolder: true,
      );
      await phone.cloud.keepIn(drive.path, monday);
      await settle(phone);
      return phone;
    }

    test('a computer behind the cut that has a third device’s newer purchase '
        'the folder’s ledger lacks catches up at once, and keeps it', () async {
      await agree();
      final phone = await thirdDevice();
      await settle(mac);
      await settle(laptop);
      // The phone buys twice and is shut; only the laptop has looked since.
      await macCuts();
      final folder = await folderLedger().readAsBytes();
      await phone.spend('Emart', idler);
      await phone.spend('CU', idler);
      final phones = changeFileName(await phone.cloud.computerId());
      await phone.cloud.check(idler, fresh: true);
      // The folder's ledger is the Mac's, without them.
      await folderLedger().writeAsBytes(folder);
      // The laptop took them in before the Mac's cut reached it.
      final macs = File(
        '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
      );
      final cut = await macs.readAsBytes();
      await macs.delete();
      expect(File('${drive.path}/$phones').existsSync(), isTrue);
      expect(
        await laptop.cloud.check(idler, fresh: true),
        FolderStanding.combine,
      );
      await laptop.cloud.bringIn(idler);
      expect(await laptop.payees(), containsAll(['Emart', 'CU']));
      await folderLedger().writeAsBytes(folder);
      await macs.writeAsBytes(cut);

      await laptop.spend('Nomin', idler);
      await settle(laptop, idler);
      expect(await laptop.cloud.check(idler, fresh: true), FolderStanding.ok);
      expect(await laptop.payees(), containsAll(['Emart', 'CU', 'Nomin']));
      expect((await laptop.db.loadLedger()).prefs['test.a0'], isNotNull);
      for (var i = 0; i < 2; i++) {
        for (final c in [mac, phone, laptop]) {
          await settle(c, idler);
        }
      }
      final held = {
        for (final c in [mac, phone, laptop]) (await c.db.sealState()).digest,
      };
      expect(held, hasLength(1));
      expect(await mac.payees(), containsAll(['Emart', 'CU', 'Nomin']));
    });

    test(
      'a computer updated first, behind the cut with a purchase of its '
      'own, catches up with a folder’s ledger an older version wrote',
      () async {
        await agree();
        await macCuts();
        final raw = sqlite3.open(folderLedger().path);
        raw.execute('PRAGMA user_version = ${mac.db.schemaVersion - 1}');
        raw.close();
        await laptop.spend('E-Mart', idler);
        await settle(laptop, idler);
        expect(await laptop.payees(), contains('E-Mart'));
        expect(await laptop.cloud.check(idler, fresh: true), FolderStanding.ok);
        await settle(mac, idler);
        expect(await mac.payees(), contains('E-Mart'));
        expect(
          (await mac.db.sealState()).digest,
          (await laptop.db.sealState()).digest,
        );
      },
    );

    /// The laptop's Mac with the app erased, and set up again from the
    /// folder's ledger as it is there now.
    Future<_Computer> setUpAgain(String machine, String dir) async {
      final again = _Computer(
        await Directory('${root.path}/$dir').create(),
        'The laptop',
        machine: machine,
      );
      addTearDown(again.close);
      await seedDemoIfEmpty(again.db, tuesday);
      await again.backups.restore(
        await again.backups.inspect(folderLedger().path, tuesday),
        tuesday,
        fromFolder: true,
      );
      return again;
    }

    Future<void> allTheSame(List<_Computer> on, List<String> payees) async {
      for (var i = 0; i < 3; i++) {
        for (final c in on) {
          await settle(c, tuesday);
        }
      }
      for (final c in on) {
        expect(
          (await c.payees()).where(payees.contains),
          unorderedEquals(payees),
        );
      }
      expect({
        for (final c in on) (await c.db.sealState()).digest,
      }, hasLength(1));
    }

    for (final late in [false, true]) {
      test('an app erased and set up again on the same Mac: the others get '
          'what it adds, and it gets what the erased one had sent'
          '${late ? ', though their files come later' : ''}', () async {
        expect(await mac.cloud.check(monday, fresh: true), FolderStanding.ok);
        final first = await setUpAgain('the-macs-guid', 'first');
        await first.cloud.keepIn(drive.path, monday);
        await settle(first);
        await settle(mac);
        await first.spend('First', monday);
        await settle(first);
        await settle(mac);
        final old = await folderLedger().readAsBytes();
        // Bought just before it is erased: its small file went up, the
        // ledger didn't, and the Mac took it from the file.
        await first.spend('Last', tuesday);
        await first.cloud.check(tuesday, fresh: true);
        await folderLedger().writeAsBytes(old);
        await settle(mac, tuesday);
        final newer = await folderLedger().readAsBytes();
        await folderLedger().writeAsBytes(old);
        final macs = File(
          '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
        );
        final macFile = await macs.readAsBytes();
        if (late) await macs.delete();

        final again = await setUpAgain('the-macs-guid', 'again');
        // Added before its first look at the folder, and after.
        await again.spend('CU', tuesday);
        await again.cloud.keepIn(drive.path, tuesday);
        await settle(again, tuesday);
        await again.spend('GS25', tuesday);
        await settle(again, tuesday);
        if (late) {
          await macs.writeAsBytes(macFile);
          await folderLedger().writeAsBytes(newer);
        }
        await allTheSame([mac, again], ['First', 'Last', 'CU', 'GS25']);
      });
    }

    test('the ledger set aside and started again with the settings still '
        'there is a new computer to the others; settings lost beside the same '
        'ledger are not', () async {
      expect(await mac.cloud.check(monday, fresh: true), FolderStanding.ok);
      final first = await setUpAgain('the-macs-guid', 'first');
      await first.cloud.keepIn(drive.path, monday);
      await settle(first);
      final id = await first.cloud.computerId();
      final settings = File('${first.dir.path}/cloud-folder');
      final saved = await settings.readAsString();

      await settings.delete();
      final lost = CloudFolder(
        first.backups,
        access: _Access('The laptop', machine: 'the-macs-guid'),
      );
      addTearDown(lost.dispose);
      await lost.load(monday);
      expect(await lost.computerId(), id);

      final again = await setUpAgain('the-macs-guid', 'again');
      await File('${again.dir.path}/cloud-folder').writeAsString(saved);
      await again.cloud.load(tuesday);
      expect(await again.cloud.computerId(), isNot(id));

      // Settings from a build that didn't write the log's owner down.
      final before = await setUpAgain('the-macs-guid', 'before');
      await File('${before.dir.path}/cloud-folder').writeAsString(
        jsonEncode({...jsonDecode(saved) as Map}..remove('owned')),
      );
      await before.cloud.load(tuesday);
      expect(await before.cloud.computerId(), id);
    });

    /// The Mac and the laptop agree on Monday evening, with the folder's
    /// ledger written once a day as the app does. On Tuesday both buy
    /// something: the ledger there is the one from Monday.
    Future<List<int>> dayOldLedger() async {
      await agree();
      mac.cloud.ledgerEvery = laptop.cloud.ledgerEvery = const Duration(
        days: 1,
      );
      final mondays = await folderLedger().readAsBytes();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.spend('E-Mart', tuesday);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      expect(await folderLedger().readAsBytes(), mondays);
      return mondays;
    }

    Future<Map<int, int>> balances(_Computer on) async {
      final ledger = await on.db.loadLedger();
      final sums = <int, int>{};
      for (final t in ledger.txns) {
        for (final e in t.entries) {
          sums[e.accountId] = (sums[e.accountId] ?? 0) + e.amount;
        }
      }
      return sums;
    }

    test('between two daily ledgers a change is on the other computer at its '
        'next look (#865)', () async {
      await dayOldLedger();
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
      expect(await mac.payees(), containsAll(['Nomin', 'E-Mart']));
      expect(await balances(mac), await balances(laptop));
    });

    test('an older ledger that comes to lie over the one a log was cut by is '
        'written over at once, a day old or not (#865)', () async {
      await agree();
      final older = await folderLedger().readAsBytes();
      DateTime after(int hours) => monday.add(Duration(hours: hours));
      await mac.spend('Nomin', monday);
      for (final c in [mac, laptop, mac]) {
        await settle(c, after(1));
      }
      final me = await mac.cloud.computerId();
      final cut = await mac.db.logCutAt();
      await folderLedger().writeAsBytes(older);
      expect(
        (await lookAtLedger(folderLedger(), null)).applied[me] ?? 0,
        lessThan(cut),
      );
      mac.cloud.ledgerEvery = laptop.cloud.ledgerEvery = const Duration(
        days: 1,
      );
      expect(await mac.cloud.check(after(2), fresh: true), FolderStanding.ok);
      expect(
        (await lookAtLedger(folderLedger(), null)).applied[me],
        greaterThanOrEqualTo(cut),
      );
    });

    test(
      'a ledger another left cut short in the folder is written afresh by '
      'whoever has read everything, once it has stood a day (#865)',
      () async {
        await agree();
        await mac.spend('Nomin', monday);
        await settle(mac);
        await settle(laptop);
        final name = changeFileName(await mac.cloud.computerId());
        final macsFile = File('${drive.path}/$name');
        final good = await macsFile.readAsBytes();
        await folderLedger().writeAsBytes(
          (await folderLedger().readAsBytes()).sublist(0, 8192),
        );
        Future<FolderStanding> look(int hours) =>
            laptop.cloud.check(monday.add(Duration(hours: hours)), fresh: true);
        expect(await look(1), FolderStanding.arriving);
        expect(await look(20), FolderStanding.arriving);
        // A file it can't open: that ledger may be under another key.
        await macsFile.writeAsString('another key');
        expect(await look(26), FolderStanding.arriving);
        await macsFile.writeAsBytes(good);
        expect(await look(27), FolderStanding.ok);
        expect((await lookAtLedger(folderLedger(), null)).sealed, isTrue);
        // What was there is kept, and the Mac has nothing to ask.
        expect(await laptop.backups.fromFolder(), hasLength(1));
        await mac.spend('E-Mart', tuesday);
        expect(
          await mac.cloud.check(
            monday.add(const Duration(hours: 28)),
            fresh: true,
          ),
          FolderStanding.ok,
        );
      },
    );

    test('"Keep this computer’s" saves the other ledger with what was changed '
        'since the folder’s was written (#865)', () async {
      final mondays = await dayOldLedger();
      await mac.spend('Shangri-La', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      expect(await folderLedger().readAsBytes(), mondays);
      final kept = await laptop.cloud.keepMine(tuesday);
      final restored = await laptop.backups.inspect(kept.theirs!.path, tuesday);
      await laptop.backups.restore(restored, tuesday);
      expect(await laptop.payees(), containsAll(['Nomin', 'Shangri-La']));
    });

    test('the folder’s ledger is written again after a day, not before, and '
        'not when nothing changed (#865)', () async {
      final mondays = await dayOldLedger();
      final evening = monday.add(const Duration(hours: 23));
      await mac.cloud.check(evening, fresh: true);
      expect(await folderLedger().readAsBytes(), mondays);
      final next = monday.add(const Duration(days: 1, minutes: 1));
      await mac.cloud.check(next, fresh: true);
      final written = await folderLedger().readAsBytes();
      expect(written, isNot(mondays));
      expect(
        (await lookAtLedger(folderLedger(), null)).digest,
        (await mac.db.sealState()).digest,
      );
      // Both take each other's vector in, then days go by with nothing new.
      for (var day = 2; day < 5; day++) {
        for (final c in [laptop, mac]) {
          await settle(c, monday.add(Duration(days: day)));
        }
      }
      final still = await folderLedger().readAsBytes();
      for (var day = 5; day < 9; day++) {
        for (final c in [laptop, mac]) {
          await settle(c, monday.add(Duration(days: day)));
        }
      }
      expect(await folderLedger().readAsBytes(), still);
    });

    test('an idle look writes nothing, though the day-old ledger lacks what '
        'the others changed since (#865)', () async {
      await dayOldLedger();
      await settle(laptop, tuesday);
      int written() => int.parse(
        RegExp(r'wchar: (\d+)')
            .firstMatch(File('/proc/self/io').readAsStringSync())!
            .group(1)!,
      );
      for (final c in [mac, laptop]) {
        await c.cloud.check(tuesday);
        final before = written();
        for (var i = 1; i <= 5; i++) {
          await c.cloud.check(tuesday.add(Duration(seconds: 15 * i)));
        }
        // A line or two of the test's own output at most.
        expect(written() - before, lessThan(2000), reason: c.name);
      }
    }, skip: Platform.isLinux ? false : 'counts the bytes as Linux says them');

    test('a folder that refuses the ledger isn’t tried at every look, and is '
        'written once it takes it (#865)', () async {
      await dayOldLedger();
      final io = _FullDrive();
      final cloud = CloudFolder(
        mac.backups,
        access: _Access('The desk Mac'),
        io: io,
        ledgerEvery: const Duration(days: 1),
      );
      addTearDown(cloud.dispose);
      final late = monday.add(const Duration(days: 2));
      await cloud.load(tuesday);
      io.full = CloudFolder.fileName;
      // Four looks a minute for three hours.
      for (var i = 0; i < 720; i++) {
        expect(
          await cloud.check(late.add(Duration(seconds: 15 * i))),
          FolderStanding.failing,
        );
      }
      expect(io.refused, inInclusiveRange(5, 20));
      io.full = null;
      final after = late.add(const Duration(hours: 5));
      expect(await cloud.check(after), FolderStanding.ok);
      expect(
        (await lookAtLedger(folderLedger(), null)).digest,
        (await mac.db.sealState()).digest,
      );
    });

    test('a computer set up from a day-old ledger has today’s purchases and '
        'the same balances, and is asked nothing (#865)', () async {
      await dayOldLedger();
      final again = await setUpAgain('a-third-machine', 'third');
      again.cloud.ledgerEvery = const Duration(days: 1);
      expect(await again.payees(), isNot(contains('Nomin')));
      await again.cloud.keepIn(drive.path, tuesday);
      await settle(again, tuesday);
      expect(again.cloud.value.standing, FolderStanding.ok);
      expect(await again.payees(), containsAll(['Nomin', 'E-Mart']));
      expect(await balances(again), await balances(mac));
      expect(
        (await again.db.sealState()).digest,
        (await mac.db.sealState()).digest,
      );
    });

    test('an erase, a restore and the undo of an erase write the folder’s '
        'ledger at once (#865)', () async {
      await dayOldLedger();
      Future<void> isTheMacs() async => expect(
        (await lookAtLedger(folderLedger(), null)).digest,
        (await mac.db.sealState()).digest,
      );
      final before = await mac.backups.saveBeforeNewLedger(tuesday);
      final erased = await mac.db.startNewLedger(tuesday, keepCategories: true);
      await mac.cloud.check(tuesday, fresh: true);
      await isTheMacs();
      await mac.db.revertChanges(erased);
      await mac.cloud.check(tuesday, fresh: true);
      await isTheMacs();
      // Not again for the next purchase.
      final whole = await folderLedger().readAsBytes();
      await mac.spend('Shangri-La', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      expect(await folderLedger().readAsBytes(), whole);
      await mac.backups.restore(
        await mac.backups.inspect(before.path, tuesday),
        tuesday,
      );
      await mac.cloud.check(tuesday, fresh: true);
      await isTheMacs();
    });

    test('one set up from a day-old ledger before a list of changes has '
        'arrived catches up when it does (#865)', () async {
      await dayOldLedger();
      final macs = File(
        '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
      );
      final aside = await macs.rename('${root.path}/aside');
      final again = await setUpAgain('a-third-machine', 'third');
      again.cloud.ledgerEvery = const Duration(days: 1);
      await again.cloud.keepIn(drive.path, tuesday);
      await settle(again, tuesday);
      await again.spend('Shangri-La', tuesday);
      await settle(again, tuesday);
      await aside.rename(macs.path);
      await allTheSame([again, mac, laptop], ['Nomin', 'E-Mart', 'Shangri-La']);
      expect(await balances(again), await balances(mac));
    });

    test('one away for ten days, with a ledger there newer than what it '
        'last saw but a day old, is asked nothing (#865)', () async {
      await agree();
      mac.cloud.ledgerEvery = laptop.cloud.ledgerEvery = const Duration(
        days: 1,
      );
      for (var day = 1; day < 10; day++) {
        final at = monday.add(Duration(days: day, hours: day % 3));
        await mac.spend('Nomin $day', at);
        await settle(mac, at);
      }
      final back = monday.add(const Duration(days: 10));
      await laptop.spend('E-Mart', back);
      await settle(laptop, back);
      expect(laptop.cloud.value.standing, FolderStanding.ok);
      await settle(mac, back);
      expect(await balances(laptop), await balances(mac));
      expect(await laptop.payees(), containsAll(['Nomin 9', 'E-Mart']));
    });

    /// All three hold "Shop"; the Mac does [macDoes] to it, cuts its log and
    /// is shut; the phone, which hasn't looked, does [phoneDoes]; the laptop
    /// takes the phone's file before the Mac's reaches it.
    Future<_Computer> crossed(
      Future<void> Function(int id) macDoes,
      Future<void> Function(_Computer phone, int id) phoneDoes,
    ) async {
      await mac.spend('Shop', monday);
      await agree();
      final phone = await thirdDevice();
      await settle(mac);
      await settle(laptop);
      final id = (await bought(mac, 'Shop')).id;
      await macDoes(id);
      await macCuts();
      final folder = await folderLedger().readAsBytes();
      final macs = File(
        '${drive.path}/${changeFileName(await mac.cloud.computerId())}',
      );
      final cut = await macs.readAsBytes();
      await macs.delete();
      await phoneDoes(phone, id);
      await phone.cloud.check(idler, fresh: true);
      await folderLedger().writeAsBytes(folder);
      expect(
        await laptop.cloud.check(idler, fresh: true),
        FolderStanding.combine,
      );
      await laptop.cloud.bringIn(idler);
      await folderLedger().writeAsBytes(folder);
      await macs.writeAsBytes(cut);
      return phone;
    }

    Future<void> edit(
      _Computer on,
      int id, {
      String payee = 'Shop',
      String? memo,
    }) async => on.db.editTransaction(
      transactionId: id,
      accountId: await on.account('TDB Checking'),
      date: monday,
      today: tuesday,
      payee: payee,
      memo: memo,
    );

    for (final own in [false, true]) {
      test('a purchase the Mac and a third device each changed, met by one '
          'behind the Mac’s cut${own ? ' with a purchase of its own' : ''}: '
          'all three end with both changes', () async {
        final phone = await crossed(
          (id) => edit(mac, id, memo: 'from the Mac'),
          (phone, id) => edit(phone, id, payee: 'Shop two'),
        );
        if (own) await laptop.spend('Nomin', idler);
        for (var i = 0; i < 3; i++) {
          for (final c in [laptop, mac, phone]) {
            await settle(c, idler.add(Duration(minutes: 20 * i)));
          }
        }
        for (final c in [laptop, mac, phone]) {
          expect((await bought(c, 'Shop two')).memo, 'from the Mac');
          expect((await c.payees()).contains('Nomin'), own);
        }
        expect({
          for (final c in [laptop, mac, phone]) (await c.db.sealState()).digest,
        }, hasLength(1));
      });
    }

    test('a purchase the Mac deleted and a third device changed is asked '
        'about, not brought back, by one behind the Mac’s cut', () async {
      final phone = await crossed(
        (id) => mac.db.softDelete(id),
        (phone, id) => edit(phone, id, payee: 'Shop two'),
      );
      expect(await laptop.cloud.check(idler, fresh: true), FolderStanding.rows);
      expect(laptop.cloud.asks, hasLength(1));
      await laptop.cloud.bringIn(
        idler,
        picks: {for (final a in laptop.cloud.asks) a.id: Pick.theirs},
      );
      for (var i = 0; i < 3; i++) {
        for (final c in [laptop, mac, phone]) {
          await settle(c, idler.add(Duration(minutes: 20 * i)));
        }
      }
      for (final c in [laptop, mac, phone]) {
        expect(await c.payees(), isNot(contains('Shop two')));
      }
    });

    for (final own in [false, true]) {
      test('two others whose files each rest on the other’s, met for the first '
          'time: the folder’s ledger is taken${own ? ', with a purchase of '
                    'its own made on it' : ''}, not waited beside', () async {
        await agree();
        final phone = await thirdDevice();
        // The two trade purchases, each taking the folder's ledger whole, so
        // each log starts afresh with a note naming the other's.
        for (final (on, payee) in [
          (laptop, 'Emart'),
          (phone, 'CU'),
          (laptop, 'GS25'),
        ]) {
          await on.backups.restore(
            await on.backups.inspect(folderLedger().path, tuesday),
            tuesday,
            fromFolder: true,
          );
          await on.spend(payee, tuesday);
          await on.cloud.check(tuesday, fresh: true);
        }
        await phone.backups.restore(
          await phone.backups.inspect(folderLedger().path, tuesday),
          tuesday,
          fromFolder: true,
        );
        await phone.cloud.check(tuesday, fresh: true);
        if (own) await mac.spend('Nomin', tuesday);
        await settle(mac, tuesday);
        // With a change of its own, once the folder's ledger has stood.
        await settle(mac, tuesday.add(const Duration(minutes: 11)));
        expect(
          await mac.payees(),
          containsAll(['Emart', 'CU', 'GS25', if (own) 'Nomin']),
        );
        expect(
          await mac.cloud.check(
            tuesday.add(const Duration(minutes: 12)),
            fresh: true,
          ),
          FolderStanding.ok,
        );
      });
    }

    /// The laptop's "Nomin" gets the memo "other" that no change tells of, as
    /// two crossed answers once left them. Its id.
    Future<int> heldApart() async {
      await mac.spend('Nomin', monday);
      await agree();
      final id = (await laptop.db.loadLedger()).txns
          .firstWhere((t) => t.payee == 'Nomin')
          .id;
      final last = await laptop.db.lastChangeSeq();
      await laptop.db.editTransaction(
        transactionId: id,
        accountId: await laptop.account('TDB Checking'),
        date: monday,
        today: tuesday,
        payee: 'Nomin',
        memo: 'other',
      );
      await laptop.db.customStatement('DELETE FROM changes WHERE seq > $last');
      return id;
    }

    for (final pick in [Pick.mine, Pick.theirs]) {
      test('a purchase the two already hold differently, with nothing left to '
          'say so, is asked about (${pick.name}), and both end the same '
          '(#865)', () async {
        final id = await heldApart();
        await mac.spend('E-Mart', tuesday);
        for (var i = 0; i < 2; i++) {
          await settle(laptop, tuesday);
          await settle(mac, tuesday);
        }
        final asking = [
          mac,
          laptop,
        ].singleWhere((c) => c.cloud.asks.isNotEmpty);
        final ask = asking.cloud.asks.single;
        expect(ask.mine.memo == 'other', asking == laptop);
        expect(ask.hasBase, isFalse);
        final others = (pick == Pick.mine) == (asking == laptop);
        expect(asking.cloud.asksDiffer, isTrue);
        await asking.cloud.bringIn(tuesday, picks: {ask.id: pick});
        // The one not kept is in Backups here, whichever it was.
        expect(await asking.backups.beforeRestore(), isNotEmpty);
        expect(await asking.backups.fromFolder(), hasLength(1));
        for (var i = 0; i < 2; i++) {
          for (final c in [laptop, mac]) {
            await settle(c, tuesday);
          }
        }
        for (final c in [mac, laptop]) {
          expect(c.cloud.asks, isEmpty);
          expect(c.cloud.value.standing, FolderStanding.ok);
          final t = (await c.db.loadLedger()).txns.firstWhere(
            (t) => t.id == id,
          );
          expect(t.memo, others ? 'other' : isNot('other'));
        }
        expect(
          (await mac.db.sealState()).digest,
          (await laptop.db.sealState()).digest,
        );
      });
    }

    test('two that read the same changes and hold different purchases don’t '
        'wait for the daily ledger: neither says all is well, and the one '
        'who can compare asks (#865)', () async {
      await heldApart();
      mac.cloud.ledgerEvery = laptop.cloud.ledgerEvery = const Duration(
        days: 1,
      );
      await mac.spend('E-Mart', tuesday);
      final seen = <String, Set<FolderStanding>>{};
      // Two looks each until both say they have read all of the other's.
      for (var i = 0; i < 4; i++) {
        for (final c in [mac, laptop]) {
          final at = tuesday.add(Duration(seconds: 15 * i));
          final standing = await c.cloud.check(at, fresh: true);
          if (standing == FolderStanding.combine) {
            await c.cloud.bringIn(at);
          } else if (i > 1) {
            (seen[c.name] ??= {}).add(standing);
          }
        }
      }
      expect(seen[mac.name], isNot(contains(FolderStanding.ok)));
      expect({...seen.values.expand((s) => s)}, contains(FolderStanding.rows));
      final asking = [mac, laptop].singleWhere((c) => c.cloud.asks.isNotEmpty);
      await asking.cloud.bringIn(
        tuesday,
        picks: {asking.cloud.asks.single.id: Pick.mine},
      );
      for (var i = 0; i < 2; i++) {
        await settle(mac, tuesday);
        await settle(laptop, tuesday);
      }
      for (final c in [mac, laptop]) {
        expect(await c.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a setting that only changes a page, kept as each has it, is no '
        'difference: nobody is asked, and neither writes over the other '
        '(#865)', () async {
      await agree();
      await mac.db.setPreference(showSourceKey, '1');
      await laptop.db.setPreference(showSourceKey, '0');
      for (var i = 0; i < 4; i++) {
        await settle(mac, tuesday);
        await settle(laptop, tuesday);
      }
      final before = await folderLedger().readAsBytes();
      for (var i = 0; i < 3; i++) {
        for (final c in [mac, laptop]) {
          expect(await c.cloud.check(tuesday, fresh: true), FolderStanding.ok);
        }
      }
      expect(await folderLedger().readAsBytes(), before);
      expect(await mac.db.preference(showSourceKey), '1');
      expect(await laptop.db.preference(showSourceKey), '0');
    });

    test('a reconciled purchase held another way is never offered in the '
        'window: its lock isn’t a choice (#865)', () async {
      final id = await heldApart();
      Future<LedgerRows> rows(_Computer c, {required bool locked}) async => {
        for (final e in (await c.db.allRows()).entries)
          e.key: [
            for (final r in e.value)
              if (e.key == 'entries' && r['transaction_id'] == id)
                {...r, 'reconciliation_id': locked ? 1 : null}
              else
                r,
          ],
      };
      final here = await rows(mac, locked: true);
      final there = await rows(laptop, locked: false);
      for (final (a, b) in [(here, there), (there, here)]) {
        final found = combine(
          base: a,
          mine: a,
          theirs: b,
          askAbout: {'transaction|$id'},
          logged: true,
        );
        expect(found.conflict, isNotNull);
      }
      final open = await rows(mac, locked: false);
      expect(
        combine(
          base: open,
          mine: open,
          theirs: there,
          askAbout: {'transaction|$id'},
          logged: true,
        ).asking,
        isTrue,
      );
    });

    test('a computer whose settings are lost before its file says whose it is '
        'keeps the id it sent its changes under (#865)', () async {
      await agree();
      final first = await setUpAgain('the-macs-guid', 'first');
      // As a build before this left it: the id worked out from the Mac.
      final settings = File('${first.dir.path}/cloud-folder');
      await settings.writeAsString(jsonEncode({'computer': 'the-macs-guid'}));
      await first.cloud.load(monday);
      await first.cloud.keepIn(drive.path, monday);
      await first.spend('CU', monday);
      await settle(first);
      await settle(mac);
      expect(await first.cloud.computerId(), 'the-macs-guid');

      await settings.delete();
      await first.db.customStatement('DROP VIEW log_owner');
      final lost = CloudFolder(
        first.backups,
        access: _Access('The laptop', machine: 'the-macs-guid'),
      );
      addTearDown(lost.dispose);
      await lost.load(monday);
      expect(await lost.computerId(), 'the-macs-guid');
    });

    /// Looks on both until nothing moves, with nobody asked.
    Future<void> settledUnasked() async {
      for (var i = 0; i < 4; i++) {
        for (final c in [mac, laptop]) {
          await settle(c, tuesday);
          expect(c.cloud.asks, isEmpty);
          expect(c.cloud.value.standing, isNot(FolderStanding.apart));
        }
      }
      for (final c in [mac, laptop]) {
        expect(await c.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    }

    /// [sql] on [c], with no change that tells of it.
    Future<void> unsaid(_Computer c, List<String> sql) async {
      final last = await c.db.lastChangeSeq();
      for (final s in sql) {
        await c.db.customStatement(s);
      }
      await c.db.customStatement('DELETE FROM changes WHERE seq > $last');
    }

    test('what the window can’t ask about is settled the same on both, with '
        'nobody asked: a category’s name, a cleared mark, a payee only one '
        'has (#865)', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final id = (await laptop.db.loadLedger()).txns
          .firstWhere((t) => t.payee == 'Nomin')
          .id;
      await unsaid(laptop, [
        "UPDATE accounts SET name = 'Food' WHERE name = 'Groceries'",
        "UPDATE entries SET cleared = 1 - cleared WHERE transaction_id = $id",
        "INSERT INTO payees (id, name) VALUES (77, 'Only here')",
      ]);
      await mac.spend('E-Mart', tuesday);
      await settledUnasked();
      for (final c in [mac, laptop]) {
        final names = [
          for (final r in (await c.db.allRows())['payees']!) r['name'],
        ];
        expect(names, contains('Only here'));
      }
    });

    for (final here in ['mac', 'laptop']) {
      test('a purchase reconciled on one ($here) and not on the other, with '
          'another amount, stays as reconciled on both (#865)', () async {
        await mac.spend('Nomin', monday);
        await agree();
        final (on, other) = here == 'mac' ? (mac, laptop) : (laptop, mac);
        final id = (await on.db.loadLedger()).txns
            .firstWhere((t) => t.payee == 'Nomin')
            .id;
        final account = await on.account('TDB Checking');
        final columns =
            (await on.db
                    .customSelect(
                      "SELECT name, type, \"notnull\" AS needed FROM pragma_table_info('reconciliations')",
                    )
                    .get())
                .map((r) => r.data)
                .toList();
        String value(Map<String, Object?> c) => switch (c['name']) {
          'id' => '9001',
          'account_id' => '$account',
          _ when c['needed'] == 0 => 'NULL',
          _ => c['type'] == 'INTEGER' ? '0' : "'2026-10-05'",
        };
        await unsaid(on, [
          'INSERT INTO reconciliations VALUES (${columns.map(value).join(', ')})',
          'UPDATE entries SET reconciliation_id = 9001, cleared = 1 '
              'WHERE transaction_id = $id AND account_id = $account',
        ]);
        await unsaid(other, [
          'UPDATE entries SET amount_minor = amount_minor * 2 '
              'WHERE transaction_id = $id',
        ]);
        await mac.spend('E-Mart', tuesday);
        await settledUnasked();
        for (final c in [mac, laptop]) {
          final t = (await c.db.loadLedger()).txns.firstWhere(
            (t) => t.id == id,
          );
          expect(t.entries.map((e) => e.amount), contains(-1250000));
        }
      });
    }

    test('a change file from a version without the fingerprint is read as '
        'before, and raises nothing (#865)', () async {
      await heldApart();
      final names = [
        for (final f in drive.listSync().whereType<File>())
          if (isChangeFileName(f.uri.pathSegments.last)) f,
      ];
      expect(names, isNotEmpty);
      for (final f in names) {
        final raw = sqlite3.open(f.path);
        raw.execute('ALTER TABLE computer DROP COLUMN digest');
        raw.close();
        final read = readChangeFile(f, null);
        expect(read.header.digest, isNull);
        expect(
          read.header.holdsOther(
            ledger: read.header.ledger,
            schema: read.header.schema,
            applied: read.header.applied,
            digest: 'another',
          ),
          isFalse,
        );
      }
    });

    group('nothing is written that isn’t new (#865):', () {
      late _FullDrive io;

      /// The Mac opened again, on a folder whose writes are watched.
      Future<CloudFolder> opened(DateTime at) async {
        final cloud = CloudFolder(
          mac.backups,
          access: _Access('The desk Mac'),
          io: io = _FullDrive(),
          ledgerEvery: ledgerEvery,
        );
        addTearDown(cloud.dispose);
        await cloud.load(at);
        return cloud;
      }

      test('a start with nothing changed writes neither file again', () async {
        await agree();
        await mac.spend('Nomin', monday);
        await settle(mac);
        await settle(laptop);
        await settle(mac);
        final again = await opened(tuesday);
        expect(await again.check(tuesday), FolderStanding.ok);
        expect(io.wrote, isEmpty);
        // The next change goes out as ever.
        await mac.spend('E-Mart', tuesday);
        expect(await again.check(tuesday), FolderStanding.ok);
        expect(io.wrote, hasLength(2));
        expect((await bringIn(laptop)).transactions, 1);
      });

      test('a start writes this computer’s file again when the one there '
          'isn’t the one it wrote', () async {
        await agree();
        await settle(mac);
        final name = changeFileName(await mac.cloud.computerId());
        await File('${drive.path}/$name').writeAsString('half of a file');
        final again = await opened(tuesday);
        expect(await again.check(tuesday), FolderStanding.ok);
        expect(io.wrote, [name]);
        await mac.spend('Nomin', tuesday);
        await again.check(tuesday);
        expect((await bringIn(laptop)).transactions, 1);
      });

      test('a start a week on writes this computer’s file, or the others '
          'would count it away', () async {
        await agree();
        await settle(mac);
        final again = await opened(monday.add(const Duration(days: 8)));
        expect(io.wrote, [changeFileName(await again.computerId())]);
      });

      for (final whole in [true, false]) {
        test('a folder that refuses the ${whole ? 'ledger' : 'change file'} '
            'isn’t tried at every look, and takes it when it can', () async {
          await agree();
          await settle(mac);
          final again = await opened(monday);
          await mac.spend('Nomin', tuesday);
          io.full = whole
              ? CloudFolder.fileName
              : changeFileName(await again.computerId());
          // Four looks a minute for three hours.
          for (var i = 0; i < 720; i++) {
            expect(
              await again.check(tuesday.add(Duration(seconds: 15 * i))),
              FolderStanding.failing,
            );
          }
          expect(io.refused, inInclusiveRange(10, whole ? 20 : 40));
          io.full = null;
          // The person’s own try isn’t made to wait.
          final then = tuesday.add(const Duration(hours: 3));
          expect(await again.check(then, fresh: true), FolderStanding.ok);
          expect((await bringIn(laptop)).transactions, 1);
        });
      }

      test('a change made after a refusal goes out at the quit, or once '
          'things are quiet, without waiting', () async {
        await agree();
        await settle(mac);
        for (final quits in [true, false]) {
          final again = CloudFolder(
            mac.backups,
            access: _Access('The desk Mac'),
            io: io = _FullDrive(),
            wait: Duration(milliseconds: quits ? 60000 : 20),
          );
          addTearDown(again.dispose);
          await again.load(tuesday);
          final name = changeFileName(await again.computerId());
          io.full = name;
          await mac.spend('Nomin', tuesday);
          expect(await again.check(tuesday), FolderStanding.failing);
          io.full = null;
          await mac.spend('E-Mart', tuesday);
          again.ledgerChanged(() => tuesday.add(const Duration(seconds: 20)));
          if (quits) await again.flush();
          for (var i = 0; i < 100 && !io.wrote.contains(name); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          expect(io.wrote, contains(name));
          await again.check(tuesday.add(const Duration(seconds: 40)));
        }
      });

      test('while its own changes are refused, it still takes in the '
          'others’', () async {
        await agree();
        await settle(mac);
        final again = await opened(tuesday);
        io.full = changeFileName(await again.computerId());
        await mac.spend('Nomin', tuesday);
        expect(await again.check(tuesday), FolderStanding.failing);
        // What it wrote before the refusal, if anything, isn't the point.
        io.wrote.clear();
        await laptop.spend('E-Mart', tuesday);
        await laptop.cloud.check(tuesday, fresh: true);
        final soon = tuesday.add(const Duration(seconds: 30));
        expect(await again.check(soon), FolderStanding.combine);
        await again.bringIn(soon);
        expect(await mac.payees(), containsAll(['Nomin', 'E-Mart']));
        // And the ledger there doesn't get ahead of its own change file.
        expect(await again.check(soon), FolderStanding.failing);
        expect(io.wrote, isEmpty);
      });

      test('its own file taken off this computer by the sync service is '
          'written again', () async {
        await agree();
        await settle(mac);
        final name = changeFileName(await mac.cloud.computerId());
        final again = CloudFolder(
          mac.backups,
          access: _Access('The desk Mac'),
          io: io = _FullDrive()..away = name,
        );
        addTearDown(again.dispose);
        await again.load(tuesday);
        expect(again.value.standing, FolderStanding.ok);
        expect(io.wrote, [name]);
      });

      test('its own ledger left cut short in the folder is written again '
          'within a minute of there being room', () async {
        await agree();
        await settle(mac);
        final again = await opened(monday);
        await mac.spend('Nomin', tuesday);
        io
          ..full = CloudFolder.fileName
          ..cutsShort = true;
        for (var i = 0; i < 240; i++) {
          await again.check(tuesday.add(Duration(seconds: 15 * i)));
        }
        io.full = null;
        final room = tuesday.add(const Duration(hours: 1, minutes: 1));
        expect(await again.check(room), FolderStanding.ok);
        expect((await lookAtLedger(folderLedger(), null)).sealed, isTrue);
      });

      test('a change writes a small file and not the ledger, a day’s ledger '
          'holds no list of changes, and idle looks and a start write next to '
          'nothing', () async {
        await agree();
        // As a long history leaves it: about 2 MB of rows, and 6 of changes.
        await mac.db.setPreference('test.filler', 'x' * (2 << 20));
        await mac.db.setPreference('test.filler', 'y' * (2 << 20));
        // The laptop hasn't read them, so they stay.
        await settle(mac);
        mac.cloud.ledgerEvery = laptop.cloud.ledgerEvery = const Duration(
          days: 1,
        );
        final name = changeFileName(await mac.cloud.computerId());
        final changes = File('${drive.path}/$name');
        final whole = folderLedger();
        expect(changes.lengthSync(), greaterThan(4 << 20));
        // Out in a part, written once, and gone from the change file.
        await mac.cloud.check(monday);
        await mac.cloud.check(monday.add(partLead));
        expect(changes.lengthSync(), lessThan(30000));
        expect(whole.lengthSync(), lessThan(3 << 20));
        final there = sqlite3.open(whole.path, mode: OpenMode.readOnly);
        addTearDown(there.close);
        expect(
          there.select('SELECT COUNT(*) FROM $changeLogTable').first.values,
          [0],
        );

        var from = _bytesWritten();
        for (var i = 0; i < 5; i++) {
          await mac.cloud.check(monday);
        }
        expect(_bytesWritten() - from, lessThan(20000));

        final before = await whole.readAsBytes();
        await mac.spend('Nomin', monday);
        from = _bytesWritten();
        await mac.cloud.check(monday);
        await mac.cloud.check(monday);
        expect(_bytesWritten() - from, lessThan(200000));
        expect(await whole.readAsBytes(), before);
        // The day after, the ledger: a copy with the log, one without, the
        // folder's and the one kept.
        final next = monday.add(const Duration(days: 1, minutes: 1));
        await mac.cloud.check(next);
        expect(await whole.readAsBytes(), isNot(before));
        expect(whole.lengthSync(), lessThan(3 << 20));

        // Every device, once each has been opened with these files there:
        // the laptop didn't write the ledger, nor the Mac's changes.
        await settle(laptop);
        await settle(mac);
        for (final c in [mac, laptop]) {
          for (final first in [true, false]) {
            final again = CloudFolder(c.backups, access: _Access(c.name));
            addTearDown(again.dispose);
            from = _bytesWritten();
            await again.load(monday);
            expect(await again.check(monday), FolderStanding.ok);
            if (first) continue;
            expect(_bytesWritten() - from, lessThan(100000), reason: c.name);
          }
        }
      }, skip: Platform.isLinux ? false : 'counts bytes as Linux says them');
    });

    test('a computer back from away with changes of its own takes the '
        'folder’s ledger with them made on it, without waiting for another '
        'computer to come back (#451)', () async {
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      await mac.spend('Nomin', later);
      await mac.spend('Shangri-La', later);
      expect(await mac.cloud.check(later, fresh: true), FolderStanding.ok);
      expect(await mac.cloud.check(later, fresh: true), FolderStanding.ok);
      // The laptop, away all along, spends before it looks; the Mac never
      // looks again.
      await laptop.spend('E-Mart', later);
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.combine,
      );
      final done = await laptop.cloud.bringIn(later);
      expect(done, isNotNull);
      expect(done!.transactions, 2);
      expect(done.before.existsSync(), isTrue);
      expect(
        await laptop.payees(),
        containsAll(['Nomin', 'Shangri-La', 'E-Mart']),
      );
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      // The folder's ledger now holds all three; the Mac, when it does
      // come back, is caught up and has nothing twice.
      await settle(mac, later);
      expect(
        await mac.payees(),
        containsAll(['Nomin', 'Shangri-La', 'E-Mart']),
      );
      expect(
        (await mac.db.loadLedger()).txns.where((t) => t.payee == 'E-Mart'),
        hasLength(1),
      );
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
      // And changes go on both ways after.
      await mac.spend('Emart 2', later);
      await settle(mac, later);
      await settle(laptop, later);
      expect(await laptop.payees(), contains('Emart 2'));
    });

    test('a purchase filed two ways while one was away is asked about at '
        'the catch-up, and the answer is kept on both (#451)', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      final checking = await mac.account('TDB Checking');
      final nomin = await bought(mac, 'Nomin');
      final others = (await mac.db.loadLedger()).accounts.values
          .where((a) => a.type == AccountType.expense && a.name != 'Groceries')
          .toList();
      await mac.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: others[0].id,
      );
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      await laptop.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: others[1].id,
      );
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.rows);
      final asks = laptop.cloud.asks;
      expect(asks, isNotEmpty);
      final done = await laptop.cloud.bringIn(
        later,
        picks: {for (final a in asks) a.id: Pick.theirs},
      );
      expect(done, isNotNull);
      expect(
        (await bought(laptop, 'Nomin')).entries.map((e) => e.accountId),
        contains(others[0].id),
      );
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      await settle(mac, later);
      expect(
        (await bought(mac, 'Nomin')).entries.map((e) => e.accountId),
        contains(others[0].id),
      );
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('with a third member, a computer back from away with a change of '
        'its own still takes the folder’s ledger with it, and all three '
        'end the same (#451)', () async {
      await agree();
      final desk = _Computer(
        await Directory('${root.path}/desk').create(),
        'The desk',
      );
      await seedDemoIfEmpty(desk.db, monday);
      await desk.backups.restore(
        await desk.backups.inspect(folderLedger().path, monday),
        monday,
        fromFolder: true,
      );
      await desk.cloud.keepIn(drive.path, monday);
      await settle(desk);
      await settle(mac);
      await settle(laptop);
      try {
        final later = tuesday.add(const Duration(days: 50));
        // The Mac and the desk go on, each taking the other's; the laptop
        // is away.
        await mac.spend('Nomin', later);
        await settle(mac, later);
        await settle(desk, later);
        await desk.spend('Shangri-La', later);
        await settle(desk, later);
        await settle(mac, later);
        await settle(desk, later);
        await settle(mac, later);
        expect((await fileOf(mac)).changes.where((c) => !c.isApplied), isEmpty);
        // The laptop spends before it looks; neither of the others looks
        // again.
        await laptop.spend('E-Mart', later);
        expect(
          await laptop.cloud.check(later, fresh: true),
          FolderStanding.combine,
        );
        expect(await laptop.cloud.bringIn(later), isNotNull);
        await settle(laptop, later);
        expect(
          await laptop.payees(),
          containsAll(['Nomin', 'Shangri-La', 'E-Mart']),
        );
        await settle(mac, later);
        await settle(desk, later);
        await settle(laptop, later);
        for (final c in [mac, desk]) {
          expect(
            await c.payees(),
            containsAll(['Nomin', 'Shangri-La', 'E-Mart']),
          );
          expect(
            (await c.db.loadLedger()).txns.where((t) => t.payee == 'E-Mart'),
            hasLength(1),
          );
        }
        final digest = (await laptop.db.sealState()).digest;
        expect((await mac.db.sealState()).digest, digest);
        expect((await desk.db.sealState()).digest, digest);
      } finally {
        await desk.close();
      }
    });

    /// Nomin, bought on Monday and agreed on both; then the Mac files it
    /// under one category and goes on alone past the laptop's six weeks,
    /// so its log is cut; the laptop, away all along, files it under
    /// another. Returns the two categories, the Mac's first.
    Future<(int, int)> filedTwoWaysWhileAway(DateTime later) async {
      await mac.spend('Nomin', monday);
      await agree();
      final checking = await mac.account('TDB Checking');
      final nomin = await bought(mac, 'Nomin');
      final others = (await mac.db.loadLedger()).accounts.values
          .where((a) => a.type == AccountType.expense && a.name != 'Groceries')
          .toList();
      await mac.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: others[0].id,
      );
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      await laptop.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: others[1].id,
      );
      return (others[0].id, others[1].id);
    }

    test('at the catch-up, "Keep mine" keeps this computer’s version, and '
        'the other takes it (#451)', () async {
      final later = tuesday.add(const Duration(days: 50));
      final (_, laptops) = await filedTwoWaysWhileAway(later);
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.rows);
      final asks = laptop.cloud.asks;
      expect(asks, hasLength(1));
      final done = await laptop.cloud.bringIn(
        later,
        picks: {for (final a in asks) a.id: Pick.mine},
      );
      expect(done, isNotNull);
      expect(
        (await bought(laptop, 'Nomin')).entries.map((e) => e.accountId),
        contains(laptops),
      );
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      await settle(mac, later);
      expect(
        (await bought(mac, 'Nomin')).entries.map((e) => e.accountId),
        contains(laptops),
      );
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('at the catch-up, a purchase deleted on one and changed on the '
        'other is asked about, and the deletion chosen is kept on both '
        '(#451)', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      final checking = await mac.account('TDB Checking');
      final nomin = await bought(mac, 'Nomin');
      await mac.db.softDelete(nomin.id);
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      final other = (await laptop.db.loadLedger()).accounts.values.firstWhere(
        (a) => a.type == AccountType.expense && a.name != 'Groceries',
      );
      await laptop.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: other.id,
      );
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.rows);
      final asks = laptop.cloud.asks;
      expect(asks, hasLength(1));
      expect(asks.single.theirs.deleted, isTrue);
      expect(asks.single.mine.deleted, isFalse);
      expect(
        await laptop.cloud.bringIn(later, picks: {asks.single.id: Pick.theirs}),
        isNotNull,
      );
      expect(await laptop.payees(), isNot(contains('Nomin')));
      expect(await laptop.cloud.check(later, fresh: true), FolderStanding.ok);
      await settle(mac, later);
      expect(await mac.payees(), isNot(contains('Nomin')));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test(
      'the folder’s side of a question at the catch-up says when it was '
      'changed, where a change file still holds that change (#451)',
      () async {
        await mac.spend('Nomin', monday);
        await agree();
        final later = tuesday.add(const Duration(days: 50));
        // The Mac goes on alone past the laptop's six weeks: its log is cut.
        await mac.spend('Shangri-La', later);
        await mac.cloud.check(later, fresh: true);
        await mac.cloud.check(later, fresh: true);
        // Then it files Nomin and looks once: the change is in its file and
        // in the folder's ledger.
        final checking = await mac.account('TDB Checking');
        final nomin = await bought(mac, 'Nomin');
        final others = (await mac.db.loadLedger()).accounts.values
            .where(
              (a) => a.type == AccountType.expense && a.name != 'Groceries',
            )
            .toList();
        final before = DateTime.now().millisecondsSinceEpoch;
        await mac.db.setCategory(
          transactionId: nomin.id,
          accountId: checking,
          categoryId: others[0].id,
        );
        await mac.cloud.check(later, fresh: true);
        expect(
          (await fileOf(mac)).changes.first.before?[cutKey],
          isA<int>(),
          reason: 'the laptop is behind the Mac’s cut',
        );
        await laptop.db.setCategory(
          transactionId: nomin.id,
          accountId: checking,
          categoryId: others[1].id,
        );
        expect(
          await laptop.cloud.check(later, fresh: true),
          FolderStanding.rows,
        );
        final ask = laptop.cloud.asks.single;
        // A second's slack for the clock's rounding.
        expect(ask.theirs.changedAtMs, greaterThanOrEqualTo(before - 1000));
        expect(ask.mine.changedAtMs, greaterThanOrEqualTo(before - 1000));
        // Asked again on the next look, from what was worked out already.
        expect(
          await laptop.cloud.check(later, fresh: true),
          FolderStanding.rows,
        );
        expect(laptop.cloud.asks.single.id, ask.id);
      },
    );

    test('at the catch-up, a reconciled purchase changed meanwhile waits '
        'while the other computer is about, is the whole-ledger question '
        'once it isn’t, and "Keep this computer’s ledger" holds on both, '
        'what the other did before its cut too (#451)', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      final checking = await mac.account('TDB Checking');
      final nomin = await bought(mac, 'Nomin');
      final others = (await mac.db.loadLedger()).accounts.values
          .where((a) => a.type == AccountType.expense && a.name != 'Groceries')
          .toList();
      // The Mac files it, clears and reconciles it, and goes on alone: its
      // log is cut past what the laptop has.
      await mac.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: others[0].id,
      );
      await mac.db.toggleCleared(
        nomin.entries.firstWhere((e) => e.accountId == checking).id,
      );
      await mac.db.reconcile(
        accountId: checking,
        statementDate: later,
        today: later,
        balance: (await mac.db.loadLedger())
            .clearedThrough(checking, later)
            .balance,
      );
      await mac.spend('Shangri-La', later);
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      // The laptop, away all along, files it elsewhere.
      final other = others[1];
      await laptop.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: other.id,
      );
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      // Weeks on, the Mac hasn't been seen: asked, not waited on for good.
      final muchLater = later.add(const Duration(days: 50));
      expect(
        await laptop.cloud.check(muchLater, fresh: true),
        FolderStanding.apart,
      );
      await laptop.cloud.keepMine(muchLater);
      expect(
        await laptop.cloud.check(muchLater, fresh: true),
        FolderStanding.ok,
      );
      expect(await laptop.payees(), isNot(contains('Shangri-La')));
      // The Mac, back, buys something before it looks: the laptop's choice
      // still holds over what the Mac did before its cut.
      await mac.spend('Emart', muchLater);
      await settle(mac, muchLater);
      await settle(laptop, muchLater);
      await settle(mac, muchLater);
      for (final c in [mac, laptop]) {
        expect(await c.payees(), isNot(contains('Shangri-La')));
        expect(await c.payees(), contains('Emart'));
        expect(
          (await bought(c, 'Nomin')).entries.map((e) => e.accountId),
          contains(other.id),
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('a folder ledger put back older than the other computer’s cut: the '
        'one back writes it afresh and waits for the other, nothing is lost, '
        'and both end the same once it is back (#451)', () async {
      await agree();
      // A round on change files, so the folder's ledger is no longer the
      // one first written whole.
      await mac.spend('Unitel', tuesday);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      final older = File('${root.path}/older.betterbudget');
      await folderLedger().copy(older.path);
      expect((await lookAtLedger(older, null)).whole, isNull);
      // The Mac goes on alone past the laptop's six weeks: its log is cut.
      final later = tuesday.add(const Duration(days: 50));
      await mac.spend('Nomin', later);
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      // The folder's ledger is put back to the older one, and the laptop,
      // back with a purchase of its own, looks: what the Mac did before
      // its cut is only on the Mac, so it waits for the Mac, and its own
      // purchase stays.
      await older.copy(folderLedger().path);
      await laptop.spend('Shangri-La', later);
      final muchLater = later.add(const Duration(days: 50));
      expect(
        await laptop.cloud.check(muchLater, fresh: true),
        FolderStanding.arriving,
      );
      expect(await laptop.payees(), containsAll(['Unitel', 'Shangri-La']));
      // The Mac comes back: both end with everything.
      await settle(mac, muchLater);
      await settle(laptop, muchLater);
      await settle(mac, muchLater);
      for (final c in [mac, laptop]) {
        expect(
          await c.payees(),
          containsAll(['Unitel', 'Nomin', 'Shangri-La']),
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
      expect(
        await laptop.cloud.check(muchLater, fresh: true),
        FolderStanding.ok,
      );
    });

    test('a computer that is only idle writes its file weekly and isn’t '
        'counted away', () async {
      await agree();
      // The laptop is open but nothing changes there for weeks.
      for (var week = 1; week <= 7; week++) {
        await laptop.cloud.check(
          tuesday.add(Duration(days: 7 * week)),
          fresh: true,
        );
      }
      final later = tuesday.add(const Duration(days: 50));
      await mac.spend('Nomin', later);
      final spent = await mac.db.lastChangeSeq();
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      expect((await fileOf(mac)).changes.map((c) => c.seq), contains(spent));
      await settle(laptop, later);
      expect(await laptop.payees(), contains('Nomin'));
    });

    test('what this computer did to a row before its log was cut still '
        'counts against a late change from a computer that was away', () async {
      await agree();
      final later = tuesday.add(const Duration(days: 50));
      final wallet = await mac.account('Cash wallet');
      await mac.db.renameAccount(wallet, 'Mac wallet');
      await mac.cloud.check(later, fresh: true);
      await mac.cloud.check(later, fresh: true);
      expect(
        (await mac.db.changesSince(0)).where((c) => c.op != appliedMarkerOp),
        isEmpty,
      );
      // The laptop, away all along, renames it too, before it looks: an
      // account renamed on both can't be asked row by row, and with the
      // Mac about, the laptop waits for it.
      await laptop.db.renameAccount(wallet, 'Laptop wallet');
      expect(
        await laptop.cloud.check(later, fresh: true),
        FolderStanding.arriving,
      );
      // The Mac changes another part of the same row after the cut.
      await mac.db.setAccountRole(wallet, AccountRole.paidMonthly);
      await settle(mac, later);
      // Renamed on both: this computer's name stays (the rule), never the
      // other's taken as if only it had changed it.
      final macs = (await mac.db.loadLedger()).accounts[wallet]!;
      expect(macs.name, 'Mac wallet');
      expect(macs.role, AccountRole.paidMonthly);
    });

    test('a computer whose file isn’t in the folder yet isn’t waited for: '
        'with a change of its own it takes the folder’s ledger with that '
        'change made on it, and nothing of either is lost', () async {
      await laptop.cloud.keepIn(drive.path, monday);
      await laptop.spend('E-Mart', tuesday);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(
        (await fileOf(laptop)).changes.where((c) => !c.isApplied),
        isEmpty,
      );
      await mac.spend('Nomin', tuesday);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      expect(await mac.cloud.bringIn(tuesday), isNotNull);
      expect(await mac.payees(), containsAll(['Nomin', 'E-Mart']));
      await settle(laptop, tuesday);
      expect(await laptop.payees(), contains('Nomin'));
      await settle(mac, tuesday);
      for (final computer in [mac, laptop]) {
        expect(await computer.payees(), containsAll(['Nomin', 'E-Mart']));
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('cleared on one and filed on the other: the row is both', () async {
      await mac.spend('Nomin', monday);
      await agree();
      final checking = await mac.account('TDB Checking');
      final nomin = await bought(mac, 'Nomin');
      await mac.db.toggleCleared(
        nomin.entries.singleWhere((e) => e.accountId == checking).id,
      );
      await mac.cloud.check(tuesday, fresh: true);
      final other = (await laptop.db.loadLedger()).accounts.values.firstWhere(
        (a) => a.type == AccountType.expense && a.name != 'Groceries',
      );
      await laptop.db.setCategory(
        transactionId: nomin.id,
        accountId: checking,
        categoryId: other.id,
      );
      // A row changed, not one that arrived.
      final done = await bringIn(laptop);
      expect(done.transactions, 0);
      expect(done.others, 1);
      final row = await bought(laptop, 'Nomin');
      expect(row.entries.map((e) => e.accountId), contains(other.id));
      expect(
        row.entries.singleWhere((e) => e.accountId == checking).cleared,
        Cleared.cleared,
      );
    });

    test('this computer’s ledger as it was is kept; putting it back is a '
        'change made here, which reaches the other computer too', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.spend('E-Mart', tuesday);
      final done = await bringIn(laptop);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));

      // As Restore from… does with the file: the person here chose the
      // ledger as it was, and the restore dialog said the other computers
      // get it too (ADR 0005, step 5).
      await laptop.backups.replaceWith(done.before, tuesday);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      expect(await laptop.payees(), contains('E-Mart'));
      expect(await laptop.cloud.check(tuesday, fresh: true), FolderStanding.ok);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      await bringIn(mac);
      expect(await mac.payees(), isNot(contains('Nomin')));
      expect(await mac.payees(), contains('E-Mart'));
    });

    test('a purchase typed here and brought in from there is in twice, and '
        'said to look the same', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await mac.spend('E-Mart', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      // The same money from the same account, typed here under another
      // name three days on.
      await laptop.spend('NOMIN UB', tuesday.add(const Duration(days: 3)));
      final done = await bringIn(laptop);
      expect(done.transactions, 2);
      expect(done.alike, hasLength(1));
      expect(done.alike.single.account, await laptop.account('TDB Checking'));
      expect(await laptop.payees(), containsAll(['Nomin', 'NOMIN UB']));
    });

    test('after a restore here the other’s changes made meanwhile still come '
        'in, and the restore reaches the other computer', () async {
      await agree();
      final old = await laptop.backups.keepBefore(monday);
      await laptop.spend('E-Mart', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      await bringIn(mac);
      expect(await mac.payees(), contains('E-Mart'));
      await laptop.backups.replaceWith(old, tuesday);
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await bringIn(laptop);
      expect(await laptop.payees(), contains('Nomin'));
      expect(await laptop.payees(), isNot(contains('E-Mart')));
      await bringIn(mac);
      expect(await mac.payees(), contains('Nomin'));
      expect(await mac.payees(), isNot(contains('E-Mart')));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    for (final keep in [true, false]) {
      test(
        'a row a restore takes out and the other computer changed '
        'meanwhile is asked about, as any row changed two ways; '
        '${keep ? 'kept, it stays on both, with its payee' : 'gone on both'}',
        () async {
          await agree();
          final old = await laptop.backups.keepBefore(monday);
          await mac.spend('Nomin', tuesday);
          await mac.cloud.check(tuesday, fresh: true);
          await bringIn(laptop);
          // The laptop puts back the ledger from before Nomin; the Mac, not
          // yet having seen that, files Nomin elsewhere.
          await laptop.backups.replaceWith(old, tuesday);
          await laptop.cloud.check(tuesday, fresh: true);
          final nomin = await bought(mac, 'Nomin');
          final checking = await mac.account('TDB Checking');
          final other = (await mac.db.loadLedger()).accounts.values.firstWhere(
            (a) => a.type == AccountType.expense && a.name != 'Groceries',
          );
          await mac.db.setCategory(
            transactionId: nomin.id,
            accountId: checking,
            categoryId: other.id,
          );
          await mac.cloud.check(tuesday, fresh: true);
          expect(
            await mac.cloud.check(tuesday, fresh: true),
            FolderStanding.rows,
          );
          expect(
            await laptop.cloud.check(tuesday, fresh: true),
            FolderStanding.rows,
          );
          // Answered on one, as the other's way: the other is asked no more.
          final (answers, other_) = keep ? (laptop, mac) : (mac, laptop);
          final ask = answers.cloud.asks.single;
          expect(
            await answers.cloud.bringIn(tuesday, picks: {ask.id: Pick.theirs}),
            isNotNull,
          );
          for (var i = 0; i < 2; i++) {
            await settle(answers, tuesday);
            await settle(other_, tuesday);
          }
          for (final c in [mac, laptop]) {
            expect(c.cloud.asks, isEmpty);
            if (keep) {
              expect(
                (await bought(c, 'Nomin')).entries.map((e) => e.accountId),
                contains(other.id),
              );
            } else {
              expect(await c.payees(), isNot(contains('Nomin')));
            }
          }
          expect(
            (await mac.db.sealState()).digest,
            (await laptop.db.sealState()).digest,
          );
        },
      );
    }

    test('a purchase made meanwhile in an account an erase took out keeps '
        'the account, on both', () async {
      await agree();
      await laptop.db.startNewLedger(tuesday, keepCategories: true);
      await laptop.cloud.check(tuesday, fresh: true);
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await settle(mac, tuesday);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      for (final c in [mac, laptop]) {
        final l = await c.db.loadLedger();
        expect(l.txns.map((t) => t.payee), ['Nomin']);
        expect(l.balanceSheetAccounts.map((a) => a.name), ['TDB Checking']);
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('the other computer is told it was an erase, and keeps its copy '
        'from before apart in Backups; an erase undone before it looked is '
        'no erase (#451)', () async {
      await agree();
      await mac.spend('Nomin', monday);
      await settle(mac);
      await settle(laptop);
      final done = await laptop.db.startNewLedger(
        tuesday,
        keepCategories: true,
      );
      await laptop.cloud.check(tuesday, fresh: true);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final came = await mac.cloud.bringIn(tuesday);
      expect(came!.act, (act: actErase, undone: false, made: null));
      expect(
        came.before.uri.pathSegments.last,
        startsWith(Backups.othersErasePrefix),
      );
      expect(await mac.payees(), isEmpty);
      await settle(mac, tuesday);
      // Undone: said as undone, and the copy is an everyday one.
      await laptop.db.revertChanges(done);
      await laptop.cloud.check(tuesday, fresh: true);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final back = await mac.cloud.bringIn(tuesday);
      expect(back!.act?.undone, isTrue);
      expect(back.before.uri.pathSegments.last, startsWith('before-restore-'));
      expect(await mac.payees(), contains('Nomin'));
    });

    test('the other computer is told it was a restore, with the backup’s '
        'day (#451)', () async {
      await agree();
      final old = await laptop.backups.keepBefore(monday);
      await laptop.spend('E-Mart', tuesday);
      await settle(laptop, tuesday);
      await settle(mac, tuesday);
      final candidate = await laptop.backups.inspect(old.path, tuesday);
      await laptop.backups.restore(candidate, tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final came = await mac.cloud.bringIn(tuesday);
      expect(came!.act?.act, actRestore);
      expect(came.act?.undone, isFalse);
      expect(came.act?.made, dateOnly(candidate.madeAt));
      expect(
        came.before.uri.pathSegments.last,
        startsWith(Backups.othersRestorePrefix),
      );
    });

    test('an erase undone, with a purchase after, before the other looked: '
        'no erase is said, only the purchase (#451)', () async {
      await agree();
      await mac.spend('Nomin', monday);
      await settle(mac);
      await settle(laptop);
      final done = await laptop.db.startNewLedger(
        tuesday,
        keepCategories: true,
      );
      await laptop.db.revertChanges(done);
      await laptop.spend('E-Mart', tuesday);
      await laptop.cloud.check(tuesday, fresh: true);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final came = await mac.cloud.bringIn(tuesday);
      expect(came!.act, isNull);
      expect(came.transactions, 1);
      expect(came.before.uri.pathSegments.last, startsWith('before-restore-'));
      expect(await mac.payees(), containsAll(['Nomin', 'E-Mart']));
    });

    test('an account the other computer’s erase took out, which this one '
        'added to before it came, stays, and it is told (#451)', () async {
      await agree();
      await laptop.db.startNewLedger(tuesday, keepCategories: true);
      await laptop.cloud.check(tuesday, fresh: true);
      await mac.spend('Nomin', tuesday);
      expect(
        await mac.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final came = await mac.cloud.bringIn(tuesday);
      expect(came!.act?.act, actErase);
      expect(came.stayed, ['TDB Checking']);
      expect(await mac.payees(), ['Nomin']);
    });

    test('an account an erase took out, which the other computer added to '
        'meanwhile, comes back on the computer that erased, and it is told '
        '(#451)', () async {
      await agree();
      await laptop.db.startNewLedger(tuesday, keepCategories: true);
      await laptop.cloud.check(tuesday, fresh: true);
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      expect(
        await laptop.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      final came = await laptop.cloud.bringIn(tuesday);
      expect(came!.act, isNull);
      expect(came.cameBack, ['TDB Checking']);
      expect(came.quiet, isFalse);
    });

    test('undoing a restore takes back only its own rows: what the other '
        'computer added since stays, on both', () async {
      await agree();
      final old = await laptop.backups.keepBefore(monday);
      await laptop.spend('E-Mart', tuesday);
      final done = await laptop.backups.restore(
        await laptop.backups.inspect(old.path, tuesday),
        tuesday,
      );
      expect(done.changes, isNotNull);
      expect(await laptop.payees(), isNot(contains('E-Mart')));
      await laptop.cloud.check(tuesday, fresh: true);
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await settle(laptop, tuesday);
      expect(await laptop.payees(), contains('Nomin'));
      // Undo: E-Mart is back, and Nomin, which came after, stays.
      final undone = await laptop.db.revertChanges(done.changes!);
      expect(await laptop.payees(), containsAll(['E-Mart', 'Nomin']));
      for (var i = 0; i < 2; i++) {
        await settle(laptop, tuesday);
        await settle(mac, tuesday);
      }
      expect(await mac.payees(), containsAll(['E-Mart', 'Nomin']));
      // Redo takes the undo back: E-Mart goes again, Nomin stays.
      await laptop.db.revertChanges(undone);
      expect(await laptop.payees(), isNot(contains('E-Mart')));
      expect(await laptop.payees(), contains('Nomin'));
      for (var i = 0; i < 2; i++) {
        await settle(laptop, tuesday);
        await settle(mac, tuesday);
      }
      expect(await mac.payees(), isNot(contains('E-Mart')));
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('undoing an erase takes back only its own rows: a purchase the '
        'other computer made since stays, on both', () async {
      await agree();
      final count = (await laptop.db.loadLedger()).txns.length;
      final erased = await laptop.db.startNewLedger(
        tuesday,
        keepCategories: true,
      );
      await laptop.cloud.check(tuesday, fresh: true);
      await settle(mac, tuesday);
      await mac.db.addAccount(name: 'Khan Savings', type: AccountType.asset);
      await mac.cloud.check(tuesday, fresh: true);
      await settle(laptop, tuesday);
      await laptop.db.revertChanges(erased);
      for (var i = 0; i < 2; i++) {
        await settle(laptop, tuesday);
        await settle(mac, tuesday);
      }
      for (final c in [mac, laptop]) {
        final l = await c.db.loadLedger();
        expect(l.txns, hasLength(count));
        expect(
          l.balanceSheetAccounts.map((a) => a.name),
          contains('Khan Savings'),
        );
      }
      expect(
        (await mac.db.sealState()).digest,
        (await laptop.db.sealState()).digest,
      );
    });

    test('undoing “Bring this ledger here” off the folder puts the old '
        'ledger in whole: rejoining later asks, and takes nothing out of '
        'the other computer', () async {
      await agree();
      await laptop.cloud.stop();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      final done = await laptop.backups.restore(
        await laptop.backups.inspect(folderLedger().path, tuesday),
        tuesday,
        fromFolder: true,
      );
      await laptop.cloud.keepIn(drive.path, tuesday);
      await settle(laptop, tuesday);
      // Undo, as the screen does: off the folder, then put back whole.
      await laptop.cloud.stop();
      await laptop.backups.replaceWith(done.before, tuesday, whole: true);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      await laptop.cloud.keepIn(drive.path, tuesday);
      for (var i = 0; i < 3; i++) {
        await settle(laptop, tuesday);
        await settle(mac, tuesday);
      }
      expect(await mac.payees(), contains('Nomin'));
    });

    test('another ledger’s file restored here is still the whole-ledger '
        'question on the other computer', () async {
      await agree();
      final other = _Computer(
        await Directory('${root.path}/other').create(),
        'Another',
      );
      await seedDemoIfEmpty(other.db, monday);
      final file = File('${root.path}/Other.betterbudget');
      await other.db.copyTo(file.path);
      await other.close();
      await laptop.db.replaceAllFrom(file.path);
      await laptop.cloud.check(tuesday, fresh: true);
      expect(await mac.cloud.check(tuesday, fresh: true), FolderStanding.apart);
    });

    test('the ledger both agreed on isn’t needed: the other’s file says what '
        'each row was', () async {
      await agree();
      final agreed = File('${laptop.dir.path}/cloud-folder-agreed');
      if (agreed.existsSync()) await agreed.delete();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.spend('E-Mart', tuesday);
      expect((await bringIn(laptop)).transactions, 1);
      expect(await laptop.payees(), containsAll(['Nomin', 'E-Mart']));
    });

    test('something changed here while it was worked out stops it', () async {
      await agree();
      await mac.spend('Nomin', tuesday);
      await mac.cloud.check(tuesday, fresh: true);
      await laptop.spend('E-Mart', tuesday);
      expect(
        await laptop.cloud.check(tuesday, fresh: true),
        FolderStanding.combine,
      );
      await laptop.spend('Shangri-La', tuesday);
      expect(await laptop.cloud.bringIn(tuesday), isNull);
      expect(await laptop.payees(), isNot(contains('Nomin')));
      // The next look works it out again, with all three.
      await bringIn(laptop);
      expect(
        await laptop.payees(),
        containsAll(['Nomin', 'E-Mart', 'Shangri-La']),
      );
    });
  });

  group('the first run of a build that keeps counts', () {
    final today = DateTime(2026, 10, 9, 10);
    late Directory root;
    late Directory drive;
    late _Computer mac;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('bb-first');
      drive = await Directory('${root.path}/My Drive/BetterBudget')
          .create(recursive: true);
      mac = _Computer(
        await Directory('${root.path}/mac').create(),
        'The desk Mac',
      );
      await seedDemoIfEmpty(mac.db, today);
      // As the build before wrote it: the ledger, with no counts or seal.
      await mac.db.copyTo('${drive.path}/${CloudFolder.fileName}');
    });

    tearDown(() async {
      await mac.close();
      await root.delete(recursive: true);
    });

    Future<void> remembered(DateTime copiedAt) =>
        File('${mac.dir.path}/cloud-folder').writeAsString(
          jsonEncode({
            'path': drive.path,
            'copiedAt': copiedAt.toIso8601String(),
          }),
        );

    test('its own earlier file is sealed where it is', () async {
      await remembered(today);
      await mac.cloud.load(today);
      expect(mac.cloud.value.standing, FolderStanding.ok);
      final look = await lookAtLedger(
        File('${drive.path}/${CloudFolder.fileName}'),
        null,
      );
      expect(look.sealed, isTrue);
      expect(look.computers.counters.values, [1]);
    });

    test('its own earlier file, one change behind, is written over', () async {
      final file = File('${drive.path}/${CloudFolder.fileName}');
      await remembered(file.statSync().modified);
      await mac.spend('Nomin', today);
      await mac.cloud.load(today);
      expect(mac.cloud.value.standing, FolderStanding.ok);
      expect((await lookAtLedger(file, null)).sealed, isTrue);
    });

    test('a file some other computer put there since is asked about', () async {
      final file = File('${drive.path}/${CloudFolder.fileName}');
      await remembered(
        file.statSync().modified.subtract(const Duration(days: 1)),
      );
      await mac.spend('Nomin', today);
      final theirs = await file.readAsBytes();
      await mac.cloud.load(today);
      expect(mac.cloud.value.standing, FolderStanding.apart);
      expect(await file.readAsBytes(), theirs);
    });
  });

  group('a shared id', () {
    test('is the same for the same fact, and in a range of its own', () {
      final a = sharedRowId('payday', '7|2026-10-25');
      expect(a, sharedRowId('payday', '7|2026-10-25'));
      expect(a, isNot(sharedRowId('payday', '7|2026-11-25')));
      expect(a, isNot(sharedRowId('bill', '7|2026-10-25')));
      expect(isSharedRowId(a), isTrue);
      expect(a, greaterThanOrEqualTo(0x4000000000000000));
      expect(a, greaterThan(newRowId()));
      expect(isSharedRowId(newRowId()), isFalse);
      expect(isSharedRowId(carriedRuleId(3, 'unitel')), isFalse);
    });

    test(
      'a row already under the id makes the next one an ordinary id',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await seedDemoIfEmpty(db, DateTime(2026, 10, 9));
        final data = await db.loadLedger();
        int id(String name) =>
            data.accounts.values.singleWhere((a) => a.name == name).id;
        Future<int> post() => db.postTransaction(
          date: DateTime(2026, 10, 25),
          scheduled: true,
          lines: [
            (
              accountId: id('TDB Checking'),
              amount: 100,
              cleared: Cleared.uncleared,
            ),
            (
              accountId: id('Groceries'),
              amount: -100,
              cleared: Cleared.uncleared,
            ),
          ],
          shared: const SharedKey('payday', '1|2026-10-25'),
        );
        final first = await post();
        expect(isSharedRowId(first), isTrue);
        // Skipped (a soft delete keeps the row), then scheduled again.
        await db.softDelete(first);
        final second = await post();
        expect(second, isNot(first));
        expect(isSharedRowId(second), isFalse);
      },
    );
  });

  group('the digest', () {
    late Directory root;
    late AppDatabase db;
    final today = DateTime(2026, 10, 9);

    setUp(() async {
      root = await Directory.systemTemp.createTemp('bb-digest');
      db = AppDatabase(NativeDatabase(File('${root.path}/a.betterbudget')));
      await seedDemoIfEmpty(db, today);
    });
    tearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });

    test(
      'a copy gives the same digest, and the counts aren’t part of it',
      () async {
        final before = (await db.sealState()).digest;
        await db.sealAs('abc', name: 'A Mac', at: today);
        final sealed = await db.sealState();
        expect(sealed.digest, before);
        expect(sealed.seal, before);
        expect(sealed.computers.counters, {'abc': 1});
        final copy = File('${root.path}/copy.betterbudget');
        await db.copyTo(copy.path);
        final look = await lookAtLedger(copy, null);
        expect(look.digest, before);
        expect(look.sealed, isTrue);
        expect(look.savedByName, 'A Mac');
      },
    );

    test(
      'any change gives another, and sealing again is a new count',
      () async {
        await db.sealAs('abc', at: today);
        final sealed = await db.sealState();
        await db.setPreference('budget.view', 'month');
        final changed = await db.sealState();
        expect(changed.digest, isNot(sealed.digest));
        expect(changed.seal, sealed.seal);
        // When a row was written is no part of it: two computers that each
        // made the same payday wrote it at different moments.
        await db.customStatement(
          'UPDATE transactions SET updated_at = updated_at + 1, '
          'created_at = created_at + 1',
        );
        expect((await db.sealState()).digest, changed.digest);
        // Unchanged, sealing again is nothing; changed, it counts.
        await db.sealAs('abc', at: today);
        expect((await db.sealState()).computers.counters, {'abc': 2});
        await db.sealAs('abc', at: today);
        expect((await db.sealState()).computers.counters, {'abc': 2});
        // Over another computer's counts, it comes out ahead of them.
        await db.sealAs('abc', at: today, over: {'xyz': 4});
        expect((await db.sealState()).computers.counters, {'abc': 3, 'xyz': 4});
      },
    );
  });

  // ---------- settled the same on both, under stress (step 4 reviews) ----------
  //
  // From the code review's adversarial tests: what a computer had seen of
  // the other's when it made a change, not equal values, says whether it
  // crossed; an amount assigned on both is one row; the locks stay when a
  // version is picked afterwards; three computers are asked; and a seeded
  // random interleaving of edits, looks and bring-ins always ends with the
  // two ledgers the same, across many seeds.
  for (final macIsLower in [true, false]) {
    group('settled the same on both, under stress, the Mac '
        '${macIsLower ? 'lower' : 'higher'}', () {
      final monday = DateTime(2026, 10, 5, 21, 40);
      final tuesday = DateTime(2026, 10, 6, 8, 15);
      late Directory root;
      late Directory drive;
      late _Computer mac;
      late _Computer laptop;

      File folderLedger() => File('${drive.path}/${CloudFolder.fileName}');

      setUp(() async {
        root = await Directory.systemTemp.createTemp('bb-stress');
        drive = await Directory('${root.path}/My Drive/BetterBudget')
            .create(recursive: true);
        mac = _Computer(
          await Directory('${root.path}/mac').create(),
          'The desk Mac',
          id: macIsLower ? 'aaaaaaaa-mac' : 'zzzzzzzz-mac',
        );
        await seedDemoIfEmpty(mac.db, monday);
        await mac.cloud.keepIn(drive.path, monday);
        laptop = _Computer(
          await Directory('${root.path}/laptop').create(),
          'The laptop',
          id: macIsLower ? 'zzzzzzzz-laptop' : 'aaaaaaaa-laptop',
        );
        await seedDemoIfEmpty(laptop.db, monday);
        await laptop.backups.restore(
          await laptop.backups.inspect(folderLedger().path, monday),
          monday,
          fromFolder: true,
        );
      });

      tearDown(() async {
        await mac.close();
        await laptop.close();
        await root.delete(recursive: true);
      });

      Future<void> settle(_Computer on) async {
        for (var i = 0; i < 6; i++) {
          final s = await on.cloud.check(monday, fresh: true);
          if (s == FolderStanding.newer) {
            await on.open(monday);
          } else if (s == FolderStanding.combine) {
            await on.cloud.bringIn(monday);
          } else {
            return;
          }
        }
      }

      Future<void> agree() async {
        expect(await mac.cloud.check(monday, fresh: true), FolderStanding.ok);
        await laptop.cloud.keepIn(drive.path, monday);
        await settle(laptop);
      }

      Future<FolderStanding> step(_Computer c) async {
        var s = FolderStanding.ok;
        for (var i = 0; i < 6; i++) {
          s = await c.cloud.check(tuesday, fresh: true);
          if (s == FolderStanding.newer) {
            await c.open(tuesday);
            continue;
          }
          if (s != FolderStanding.combine) break;
          final done = await c.cloud.bringIn(tuesday);
          if (done == null) break;
        }
        return s;
      }

      /// Five rounds of both looking; what each round left, to see that the
      /// two stopped moving.
      Future<List<String>> converge([List<_Computer>? order]) async {
        final out = <String>[];
        for (var r = 0; r < 5; r++) {
          for (final c in order ?? [mac, laptop]) {
            await step(c);
          }
          out.add(
            '${(await mac.db.sealState()).digest} '
            '${(await laptop.db.sealState()).digest} '
            '${await mac.db.lastChangeSeq()} ${await laptop.db.lastChangeSeq()}',
          );
        }
        return out;
      }

      Future<void> expectSame() async {
        expect(
          (await mac.db.sealState()).digest,
          (await laptop.db.sealState()).digest,
        );
      }

      Future<TxnData> bought(_Computer on, String payee) async =>
          (await on.db.loadLedger()).txns.singleWhere((t) => t.payee == payee);

      Future<void> edit(
        _Computer c,
        int amount, {
        String? memo,
        String category = 'Groceries',
      }) async => c.db.editTransaction(
        transactionId: (await bought(c, 'Nomin')).id,
        accountId: await c.account('TDB Checking'),
        date: monday,
        today: tuesday,
        payee: 'Nomin',
        memo: memo,
        counterAccountId: await c.account(category),
        amount: amount,
      );

      Future<EntryData> bankLine(_Computer c) async {
        final checking = await c.account('TDB Checking');
        return (await bought(
          c,
          'Nomin',
        )).entries.singleWhere((e) => e.accountId == checking);
      }

      Future<int> bank(_Computer c) async => (await bankLine(c)).amount;

      Future<int> assigned(_Computer c) async {
        final g = await c.account('Groceries');
        return (await c.db.loadLedger()).budgetAmounts
            .where((b) => b.categoryId == g)
            .fold<int>(0, (s, b) => s + b.amount);
      }

      Future<void> assign(_Computer c, int amount) async =>
          c.db.setBudgetAmount(
            await c.account('Groceries'),
            DateTime(2026, 10),
            DateTime(2026, 10, 31),
            amount,
          );

      Future<void> bothAsked() async {
        for (final c in [mac, laptop]) {
          await c.cloud.check(tuesday, fresh: true);
        }
        for (final c in [mac, laptop]) {
          await step(c);
        }
      }

      Future<void> answer(_Computer c, Pick pick) async {
        final ask = c.cloud.asks.single;
        expect(
          await c.cloud.bringIn(tuesday, picks: {ask.id: pick}),
          isNotNull,
        );
      }

      for (final first in ['the Mac', 'the laptop']) {
        test('the same amount assigned on both is one row, and a later change '
            'on one is the amount ($first first)', () async {
          await agree();
          await assign(mac, 3000000);
          await assign(laptop, 3000000);
          await mac.cloud.check(tuesday, fresh: true);
          await laptop.cloud.check(tuesday, fresh: true);
          final order = first == 'the Mac' ? [mac, laptop] : [laptop, mac];
          await converge(order);
          expect(await assigned(mac), 3000000);
          expect(await assigned(laptop), 3000000);
          await assign(mac, 2000000);
          await converge(order);
          expect(await assigned(mac), 2000000);
          expect(await assigned(laptop), 2000000);
          await expectSame();
        });
      }

      for (final (pick, kept) in [
        (Pick.theirs, -700000),
        (Pick.mine, -900000),
      ]) {
        test(
          'a row changed two ways is asked on both and held; answered on one, '
          'the other takes the answer in without being asked ($pick)',
          () async {
            await mac.spend('Nomin', monday);
            await agree();
            await edit(mac, -900000);
            await edit(laptop, -700000);
            for (final c in [mac, laptop]) {
              await c.cloud.check(tuesday, fresh: true);
            }
            final standings = [
              for (final c in [mac, laptop]) await step(c),
            ];
            // Asked, and held: the red line, never a quiet ok on two amounts.
            expect(standings, everyElement(FolderStanding.rows));
            for (final c in [mac, laptop]) {
              expect(c.cloud.value.held, isTrue);
              expect(c.cloud.asks, hasLength(1));
            }
            expect(await bank(mac), -900000);
            expect(await bank(laptop), -700000);
            // The Mac keeps one amount; the laptop is asked no more (#540).
            final ask = mac.cloud.asks.single;
            expect(
              await mac.cloud.bringIn(tuesday, picks: {ask.id: pick}),
              isNotNull,
            );
            await converge();
            for (final c in [mac, laptop]) {
              expect(c.cloud.value.held, isFalse);
              expect(c.cloud.asks, isEmpty);
              expect(await bank(c), kept);
            }
            await expectSame();
          },
        );
      }

      // What each picked, before either saw the other's answer. Picking the
      // other's on both used to swap the two amounts, each saying it was up
      // to date (#865).
      for (final (onMac, onLaptop) in [
        (Pick.mine, Pick.mine),
        (Pick.theirs, Pick.theirs),
        (Pick.mine, Pick.theirs),
        (Pick.theirs, Pick.mine),
      ]) {
        test('answers that crossed (${onMac.name} on the Mac, ${onLaptop.name} '
            "on the laptop) end on the lower computer id's on both, asked no "
            'more', () async {
          await mac.spend('Nomin', monday);
          await agree();
          await edit(mac, -900000);
          await edit(laptop, -700000);
          await bothAsked();
          await answer(mac, onMac);
          await answer(laptop, onLaptop);
          final macs = onMac == Pick.mine ? -900000 : -700000;
          final laptops = onLaptop == Pick.mine ? -700000 : -900000;
          expect(await bank(mac), macs);
          expect(await bank(laptop), laptops);
          await converge();
          for (final c in [mac, laptop]) {
            expect(c.cloud.value.held, isFalse);
            expect(c.cloud.asks, isEmpty);
            expect(await bank(c), macIsLower ? macs : laptops);
          }
          await expectSame();
        });
      }

      for (final again in ['the Mac', 'the laptop']) {
        test('answers that crossed, and the amount changed once more on $again '
            'before the two met: that change is never dropped unasked, and '
            'both end the same (#865)', () async {
          await mac.spend('Nomin', monday);
          await agree();
          await edit(mac, -900000);
          await edit(laptop, -700000);
          await bothAsked();
          await answer(mac, Pick.theirs);
          await answer(laptop, Pick.theirs);
          final c = again == 'the Mac' ? mac : laptop;
          await edit(c, -500000);
          await converge();
          if (c.cloud.asks.isNotEmpty) {
            expect(await bank(c), -500000);
            await answer(c, Pick.mine);
            await converge();
          }
          for (final c in [mac, laptop]) {
            expect(c.cloud.asks, isEmpty);
            expect(await bank(c), -500000);
          }
          await expectSame();
        });
      }

      // The two by their ids: the lower one's answer stands where both
      // answered over the other's very version.
      _Computer lower() => macIsLower ? mac : laptop;
      _Computer higher() => macIsLower ? laptop : mac;

      Future<_Computer> third() async {
        final phone = _Computer(
          await Directory('${root.path}/phone').create(),
          'The phone',
          id: 'mmmmmmmm-phone',
        );
        addTearDown(phone.close);
        await seedDemoIfEmpty(phone.db, monday);
        await phone.backups.restore(
          await phone.backups.inspect(folderLedger().path, monday),
          monday,
          fromFolder: true,
        );
        await phone.cloud.keepIn(drive.path, monday);
        await settle(phone);
        await settle(mac);
        await settle(laptop);
        return phone;
      }

      Future<void> tick(_Computer c) async =>
          c.db.toggleCleared((await bankLine(c)).id);

      Future<String> category(_Computer c) async {
        final ledger = await c.db.loadLedger();
        final checking = await c.account('TDB Checking');
        final other = (await bought(
          c,
          'Nomin',
        )).entries.singleWhere((e) => e.accountId != checking);
        return ledger.accounts[other.accountId]!.name;
      }

      Future<void> bothChanged() async {
        await mac.spend('Nomin', monday);
        await agree();
        await edit(lower(), -900000);
        await edit(higher(), -700000);
        await bothAsked();
      }

      test('kept on both every time, one changed again in between: the two '
          'end the same (#865)', () async {
        await bothChanged();
        final lo = lower(), hi = higher();
        await answer(lo, Pick.mine);
        await edit(hi, -800000);
        await hi.cloud.check(tuesday, fresh: true);
        await lo.cloud.check(tuesday, fresh: true);
        await answer(hi, Pick.mine);
        await answer(lo, Pick.mine);
        await step(hi);
        await converge();
        expect(await bank(lo), -900000);
        await expectSame();
      });

      test('an answer over a version the other has changed since gives way '
          'to the one that saw both (#865)', () async {
        await bothChanged();
        final lo = lower(), hi = higher();
        await edit(hi, -600000);
        await answer(lo, Pick.mine);
        await hi.cloud.check(tuesday, fresh: true);
        await answer(hi, Pick.mine);
        await converge();
        for (final c in [lo, hi]) {
          expect(c.cloud.asks, isEmpty);
          expect(await bank(c), -600000);
        }
        await expectSame();
      });

      test("two answers about a third computer's change, neither shown the "
          "other's: asked, never dropped (#865)", () async {
        await mac.spend('Nomin', monday);
        await agree();
        final phone = await third();
        final lo = lower(), hi = higher();
        await edit(phone, -500000);
        await phone.cloud.check(tuesday, fresh: true);
        await edit(lo, -900000);
        await edit(hi, -700000);
        for (final (c, other) in [(lo, hi), (hi, lo)]) {
          final file = File(
            '${drive.path}/${changeFileName(await other.cloud.computerId())}',
          );
          final aside = file.existsSync() ? file.readAsBytesSync() : null;
          if (aside != null) file.deleteSync();
          await c.cloud.check(tuesday, fresh: true);
          await answer(c, Pick.mine);
          if (aside != null) file.writeAsBytesSync(aside);
        }
        await converge([lo, hi, phone]);
        expect(await bank(lo), -900000);
        expect(await bank(hi), -700000);
        expect(lo.cloud.asks, hasLength(1));
        expect(hi.cloud.asks, hasLength(1));
        await answer(hi, Pick.mine);
        for (final c in [lo, hi, phone]) {
          await converge([lo, hi, phone]);
          if (c.cloud.asks.isNotEmpty) await answer(c, Pick.mine);
        }
        await converge([lo, hi, phone]);
        final amount = await bank(hi);
        for (final c in [lo, hi, phone]) {
          expect(c.cloud.asks, isEmpty);
          expect(await bank(c), amount);
        }
      });

      for (final what in ['the category', 'the tick', 'the memo']) {
        for (final onLower in [true, false]) {
          for (final pick in [Pick.mine, Pick.theirs]) {
            test('answers that crossed (${pick.name} on both), then $what '
                'changed on the ${onLower ? 'lower' : 'higher'}: kept, and '
                'both end the same, asked nothing (#865)', () async {
              await bothChanged();
              await answer(mac, pick);
              await answer(laptop, pick);
              final stands = await bank(lower());
              final c = onLower ? lower() : higher();
              if (what == 'the tick') {
                await tick(c);
              } else {
                await edit(
                  c,
                  await bank(c),
                  memo: what == 'the memo' ? 'later' : null,
                  category: what == 'the category' ? 'Transport' : 'Groceries',
                );
              }
              await converge();
              for (final c in [mac, laptop]) {
                expect(c.cloud.value.standing, FolderStanding.ok);
                expect(c.cloud.asks, isEmpty);
                expect(await bank(c), stands);
                final t = await bought(c, 'Nomin');
                expect(t.memo, what == 'the memo' ? 'later' : null);
                expect(
                  (await bankLine(c)).cleared,
                  what == 'the tick' ? Cleared.cleared : Cleared.uncleared,
                );
                expect(
                  await category(c),
                  what == 'the category' ? 'Transport' : 'Groceries',
                );
              }
              await expectSame();
            });
          }
        }
      }

      for (final locks in ['lower', 'higher']) {
        for (final pick in [Pick.mine, Pick.theirs]) {
          test('answered on one (${pick.name}), and the $locks reconciles its '
              'own version: the reconciled amount is never changed unasked '
              '(#865)', () async {
            await bothChanged();
            final c = locks == 'lower' ? lower() : higher();
            final other = locks == 'lower' ? higher() : lower();
            await answer(other, pick);
            await tick(c);
            await c.db.reconcile(
              accountId: await c.account('TDB Checking'),
              statementDate: monday,
              today: tuesday,
              balance: 0,
              adjust: true,
            );
            final locked = await bank(c);
            await converge();
            expect(await bank(c), locked);
            expect((await bankLine(c)).cleared, Cleared.reconciled);
            // Never ok on two amounts: the same there, or held and said.
            if (await bank(other) != locked) {
              expect(c.cloud.value.standing, isNot(FolderStanding.ok));
            }
          });
        }
      }

      for (final deletes in ['lower', 'higher']) {
        test('answers that crossed, then deleted on the $deletes and changed '
            'on the other: asked, never dropped (#865)', () async {
          await bothChanged();
          final id = (await bought(mac, 'Nomin')).id;
          await answer(mac, Pick.mine);
          await answer(laptop, Pick.mine);
          final c = deletes == 'lower' ? lower() : higher();
          final other = deletes == 'lower' ? higher() : lower();
          await c.db.softDelete(id);
          await edit(other, -550000);
          await converge();
          expect((await c.db.snapshot(id)).header.deletedAt, isNotNull);
          expect(await bank(other), -550000);
          expect([...c.cloud.asks, ...other.cloud.asks], isNotEmpty);
          await answer(other, Pick.mine);
          await converge();
          for (final c in [mac, laptop]) {
            expect(c.cloud.asks, isEmpty);
            expect((await c.db.snapshot(id)).header.deletedAt, isNull);
            expect(await bank(c), -550000);
          }
          await expectSame();
        });
      }

      test('three computers that each keep their own aren’t asked for ever: '
          'the same on all, and no question left (#865)', () async {
        await mac.spend('Nomin', monday);
        await agree();
        final all = [mac, laptop, await third()];
        for (final (i, c) in all.indexed) {
          await edit(c, -100000 * (i + 5));
        }
        for (final c in all) {
          await c.cloud.check(tuesday, fresh: true);
        }
        var asked = 0;
        for (var i = 0; i < 6; i++) {
          for (final c in all) {
            await step(c);
            if (c.cloud.asks.isEmpty) continue;
            asked++;
            await answer(c, Pick.mine);
            await step(c);
          }
        }
        expect(asked, lessThanOrEqualTo(6));
        final amount = await bank(mac);
        for (final c in all) {
          expect(c.cloud.asks, isEmpty);
          expect(c.cloud.value.standing, FolderStanding.ok);
          expect(await bank(c), amount);
        }
      });

      for (final what in ['the tick', 'the category']) {
        test('$what changed on the higher after the lower answered, then '
            'answered there: kept, and both end the same (#865)', () async {
          await bothChanged();
          final lo = lower(), hi = higher();
          await answer(lo, Pick.mine);
          if (what == 'the tick') {
            await tick(hi);
          } else {
            await edit(hi, -700000, category: 'Transport');
          }
          await hi.cloud.check(tuesday, fresh: true);
          await step(lo);
          await answer(hi, Pick.mine);
          await converge();
          for (final c in [lo, hi]) {
            expect(c.cloud.asks, isEmpty);
            expect(await bank(c), -700000);
          }
          if (what == 'the tick') {
            expect((await bankLine(lo)).cleared, Cleared.cleared);
          } else {
            expect(await category(lo), 'Transport');
          }
          await expectSame();
        });
      }

      // Amounts, categories, ticks, assigned amounts and answers in any
      // order on two and three computers. An answer to every question left,
      // and all hold the same.
      for (final three in [false, true]) {
        for (var seed = 0; seed < 6; seed++) {
          test('${three ? 'three' : 'two'} computers end the same whatever '
              'they change and answer in between (seed $seed, #865)', () async {
            await mac.spend('Nomin', monday);
            await assign(mac, 1000);
            await agree();
            final all = [mac, laptop, if (three) await third()];
            final r = Random(seed);
            for (var i = 0; i < 24; i++) {
              final c = all[r.nextInt(all.length)];
              switch (r.nextInt(9)) {
                case 0 || 1:
                  await edit(c, -100000 * (1 + r.nextInt(9)));
                case 2:
                  await edit(
                    c,
                    await bank(c),
                    category: [
                      'Transport',
                      'Household',
                      'Groceries',
                    ][r.nextInt(3)],
                  );
                case 3:
                  await tick(c);
                case 4:
                  await assign(c, 1000 * (1 + r.nextInt(9)));
                default:
                  final s = await c.cloud.check(tuesday, fresh: true);
                  if (s == FolderStanding.combine) {
                    await c.cloud.bringIn(tuesday);
                  }
                  if (c.cloud.asks.isNotEmpty && r.nextInt(3) > 0) {
                    await c.cloud.bringIn(
                      tuesday,
                      picks: {
                        for (final a in c.cloud.asks)
                          a.id: r.nextBool() ? Pick.mine : Pick.theirs,
                      },
                    );
                  }
              }
            }
            for (var i = 0; i < 12; i++) {
              for (final c in all) {
                await step(c);
                if (c.cloud.asks.isEmpty) continue;
                await c.cloud.bringIn(
                  tuesday,
                  picks: {for (final a in c.cloud.asks) a.id: Pick.mine},
                );
              }
            }
            expect({
              for (final c in all) (await c.db.sealState()).digest,
            }, hasLength(1));
            for (final c in all) {
              expect(c.cloud.value.standing, FolderStanding.ok);
            }
          });
        }
      }

      test("a version picked over a third computer's change is the version on "
          'every one of them (#865)', () async {
        await mac.spend('Nomin', monday);
        await agree();
        final phone = await third();
        // The phone and the Mac change the amount; the laptop takes the
        // phone's, and is asked about the Mac's.
        await edit(phone, -700000);
        await phone.cloud.check(tuesday, fresh: true);
        await step(laptop);
        expect(await bank(laptop), -700000);
        await edit(mac, -900000);
        await mac.cloud.check(tuesday, fresh: true);
        await step(laptop);
        await step(mac);
        await answer(laptop, Pick.theirs);
        expect(await bank(laptop), -900000);
        await answer(mac, Pick.theirs);
        expect(await bank(mac), -700000);
        await converge([mac, laptop, phone]);
        for (final c in [mac, laptop, phone]) {
          if (c.cloud.asks.isNotEmpty) await answer(c, Pick.mine);
          await converge([mac, laptop, phone]);
        }
        final digests = {
          for (final c in [mac, laptop, phone]) (await c.db.sealState()).digest,
        };
        expect(digests, hasLength(1));
      });
    });
  }
}
