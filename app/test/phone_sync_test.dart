// The phone as a member of the folder (ADR 0005, #526 piece 3): its own ledger
// takes in the computers' changes through their change files and writes its
// own, and never writes the folder's whole ledger.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:betterbudget/domain/budget_amounts.dart' show billSwitches;
import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/change_file.dart';
import 'package:betterbudget/data/cloud_folder.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/encryption.dart';
import 'package:betterbudget/data/folder_io.dart';
import 'package:betterbudget/data/import_figures.dart';
import 'package:betterbudget/data/keys.dart';
import 'package:betterbudget/data/ledger_file.dart';
import 'package:betterbudget/data/ledger_seal.dart' show lookAtLedger;
import 'package:betterbudget/data/phone_inbox.dart';
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/domain/budget.dart'
    show
        BillFit,
        BillPayment,
        BudgetKeys,
        CategoryType,
        billPayments,
        typeOf,
        Importance,
        importanceOf;
import 'package:betterbudget/domain/combine.dart' show Pick;
import 'package:betterbudget/domain/income_ask.dart';
import 'package:betterbudget/domain/ledger.dart'
    show CategoryPlan, Cleared, PlanKind, RegisterRow;
import 'package:betterbudget/domain/ledger.dart'
    show AccountType, LedgerData, dateKey;
import 'package:betterbudget/domain/pay.dart' show PayRule;
import 'package:betterbudget/domain/money.dart' show Currency;
import 'package:betterbudget/domain/sync.dart' show SyncKeys;
import 'package:betterbudget/domain/readiness.dart' show isSafetyNet;
import 'package:betterbudget/domain/setup.dart'
    show SetupKeys, WalkKeys, inSetup;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/import/mapping.dart';
import 'package:betterbudget/ui/phone/phone_app.dart' show PhoneStore;
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _MacAccess extends FolderAccess {
  const _MacAccess();
  @override
  bool get idIsKept => true;

  @override
  Future<String?> derivedComputerId() async => 'aaaa';
  @override
  Future<String?> remember(String path) async => null;
  @override
  Future<String> computerName() async => 'The desk Mac';
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final key = deriveDataKey(RecoveryKey.generate());
  final monday = DateTime(2026, 10, 5, 21, 40);
  final tuesday = DateTime(2026, 10, 6, 8, 15);
  late Directory root;
  late Directory drive;
  late AppDatabase macDb;
  late CloudFolder mac;
  late PhoneSync phone;

  File folderLedger() => File('${drive.path}/$ledgerFileName');

  Future<void> spend(String payee, {int amount = -1250000}) async {
    final ledger = await macDb.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    await macDb.postSimple(
      accountId: id('TDB Checking'),
      date: monday,
      today: monday,
      payee: payee,
      counterAccountId: id('Groceries'),
      amount: amount,
    );
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('bb-phone-sync');
    drive = await Directory('${root.path}/My Drive/BetterBudget')
        .create(recursive: true);
    final file = File('${root.path}/mac/$ledgerFileName')
      ..createSync(recursive: true);
    macDb = AppDatabase(
      NativeDatabase(file, setup: (raw) => applyCipherKey(raw, key)),
    );
    macDb.thisComputer = 'aaaa';
    await seedDemoIfEmpty(macDb, monday);
    mac = CloudFolder(Backups(macDb, dataKey: key), access: const _MacAccess());
    await mac.keepIn(drive.path, monday);
    phone = PhoneSync(
      dir: await Directory('${root.path}/phone').create(),
      dataKey: key,
      device: 'bbbb',
      io: const DirectoryFolderIo(),
    );
    await phone.join(await folderLedger().readAsBytes());
  });

  tearDown(() async {
    await phone.close();
    mac.dispose();
    await macDb.close();
    await root.delete(recursive: true);
  });

  Future<List<String?>> payees() async => [
    for (final t in (await phone.db!.loadLedger()).txns) t.payee,
  ];

  group('a phone on its own moves its ledger to a folder (#534 piece 4)', () {
    late Directory shared;
    late PhoneSync alone;

    setUp(() async {
      shared = await Directory('${root.path}/My Drive/Ours')
          .create(recursive: true);
      alone = PhoneSync(
        dir: await Directory('${root.path}/alone').create(),
        dataKey: key,
        device: 'dddd',
        io: const DirectoryFolderIo(),
        wait: Duration.zero,
      )..onItsOwn = true;
      await alone.startNew();
    });

    tearDown(() async {
      try {
        await alone.close();
      } catch (_) {}
    });

    Future<(int, int)> accounts(AppDatabase db) async {
      final khan = await db.addAccount(
        name: 'Khan Checking',
        type: AccountType.asset,
      );
      final food = await db.addAccount(
        name: 'Groceries',
        type: AccountType.expense,
      );
      return (khan, food);
    }

    Future<List<String?>> payeesOf(PhoneSync p) async => [
      for (final t in (await p.db!.loadLedger()).txns) t.payee,
    ];

    test('a saved paycheck fixed as extra money: its payday is expected '
        'again; what it was is kept for Undo (#877)', () async {
      final db = alone.db!;
      final (khan, _) = await accounts(db);
      final pay = (await db.savePaySchedule(
        accountId: khan,
        payee: 'Altan Gadas',
        amount: 200000000,
        rule: PayRule.monthly,
        day1: 25,
        today: monday,
      )).after;
      Future<DateTime> next() async => (await db.loadLedger())
          .registerFor(khan)
          .scheduled
          .firstWhere((r) => r.payScheduleId == pay.id)
          .date;
      final payday = await next();
      final took = await alone.take(
        PhoneInbox(
          device: 'dddd',
          entries: [
            PhoneEntry(
              id: 'e1',
              categoryId: phonePayId(pay.id),
              accountId: '$khan',
              payee: 'Altan Gadas',
              amountMinor: 200000000,
              date: monday,
              madeAt: monday,
              payday: payday,
            ),
          ],
        ),
        monday,
      );
      expect(await next(), isNot(payday));
      final id = took!.take!.transactionIds.single;
      expect(
        ownEntriesOf(await db.loadLedger(), {id}, 'dddd').single.payday,
        payday,
      );
      // The app was closed since: only the row is known.
      await alone.undoTake(
        PhoneTake(
          [id],
          const [],
          const [],
          const [],
          const {},
          const [],
          const [],
          const [],
          const [],
          const [],
          const [],
          true,
        ),
        monday,
      );
      expect(await next(), payday);

      // Corrected in one step, the app closed halfway (#298): the same.
      PhoneEntry entry(String id, {DateTime? payday, String? extra}) =>
          PhoneEntry(
            id: id,
            categoryId: payday == null ? phoneIncomeId : phonePayId(pay.id),
            accountId: '$khan',
            payee: 'Altan Gadas',
            amountMinor: 200000000,
            date: monday,
            madeAt: monday,
            payday: payday,
            extra: extra,
          );
      await alone.take(
        PhoneInbox(
          device: 'dddd',
          entries: [entry('e2', payday: payday)],
        ),
        monday,
      );
      expect(await next(), isNot(payday));
      final fixed = entry('e3', extra: '${pay.id}').inPlaceOf('e2');
      expect(fixed.extra, '${pay.id}');
      expect(entry('e4', payday: payday).inPlaceOf('e2').payday, payday);
      await alone.take(PhoneInbox(device: 'dddd', entries: [fixed]), monday);
      expect(await next(), payday);
      final rows = (await db.loadLedger()).registerFor(khan).posted;
      expect(rows.where((r) => r.payee == 'Altan Gadas'), hasLength(1));
    });

    test('a second phone opens it there, and what the first makes after '
        'reaches it', () async {
      final (khan, food) = await accounts(alone.db!);
      await alone.db!.postSimple(
        accountId: khan,
        date: monday,
        today: monday,
        payee: 'Nomin',
        counterAccountId: food,
        amount: -1250000,
      );
      expect(await alone.moveToFolder(shared.path, monday), LedgerMove.moved);
      expect(alone.onItsOwn, isFalse);
      expect(File('${shared.path}/$ledgerFileName').existsSync(), isTrue);
      // Nothing else has opened it: the phone still speaks as on its own.
      expect((await alone.look(shared.path, monday)).onItsOwn, isTrue);
      // And the folder's copy counts as a backup off the phone.
      expect((await alone.backups(monday))!.elsewhere?.copied, isNotNull);

      final second = PhoneSync(
        dir: await Directory('${root.path}/second').create(),
        dataKey: key,
        device: 'eeee',
        io: const DirectoryFolderIo(),
        wait: Duration.zero,
      );
      addTearDown(second.close);
      await second.join(
        await File('${shared.path}/$ledgerFileName').readAsBytes(),
      );
      await second.look(shared.path, monday);
      expect(await payeesOf(second), ['Nomin']);

      // Made on the first after the move: it travels in its change file.
      await alone.db!.postSimple(
        accountId: khan,
        date: tuesday,
        today: tuesday,
        payee: 'Emart',
        counterAccountId: food,
        amount: -800000,
      );
      await alone.look(shared.path, tuesday);
      await second.look(shared.path, tuesday);
      expect(await payeesOf(second), containsAll(['Nomin', 'Emart']));
      // And the first knows the second has opened it.
      final shown = await alone.look(shared.path, tuesday);
      expect(alone.members, hasLength(1));
      expect(shown.onItsOwn, isFalse);

      // Moved back and to the folder again (the toast's Undo): the same
      // ledger, nothing asked, and the second phone still gets what the
      // first makes.
      final id = (await alone.db!.loadLedger()).prefs[SyncKeys.ledger];
      await alone.moveBack(tuesday);
      expect(await alone.moveToFolder(shared.path, tuesday), LedgerMove.moved);
      expect((await alone.db!.loadLedger()).prefs[SyncKeys.ledger], id);
      await alone.db!.postSimple(
        accountId: khan,
        date: tuesday,
        today: tuesday,
        payee: 'Sansar',
        counterAccountId: food,
        amount: -300000,
      );
      await alone.look(shared.path, tuesday);
      await second.look(shared.path, tuesday);
      expect(await payeesOf(second), contains('Sansar'));
      expect(second.asking, isNull);

      // A second launch with no signal still knows the second phone.
      await alone.close();
      final again = PhoneSync(
        dir: Directory('${root.path}/alone'),
        dataKey: key,
        device: 'dddd',
        io: const DirectoryFolderIo(),
        wait: Duration.zero,
      )..movedHere = true;
      addTearDown(again.close);
      expect(again.members, hasLength(1));
      expect((await again.asItStands(tuesday)).onItsOwn, isFalse);
    });

    test('a folder that already holds a ledger is asked about, and Replace '
        'saves that one on the phone first', () async {
      await accounts(alone.db!);
      final before = await folderLedger().readAsBytes();
      expect(
        await alone.moveToFolder(drive.path, monday),
        LedgerMove.folderHasLedger,
      );
      expect(await folderLedger().readAsBytes(), before);
      expect(alone.onItsOwn, isTrue);

      expect(
        await alone.moveToFolder(drive.path, monday, replace: true),
        LedgerMove.moved,
      );
      expect(await folderLedger().readAsBytes(), isNot(before));
      final kept = await alone.keptCopies();
      expect(kept.where((c) => c.fromFolder), hasLength(1));
    });

    test('a ledger restored from another household’s backup gets an id of '
        'its own; a move undone and done again keeps it', () async {
      final household = (await macDb.loadLedger()).prefs[SyncKeys.ledger];
      expect(household, isNotNull);
      final restored = PhoneSync(
        dir: await Directory('${root.path}/restored').create(),
        dataKey: key,
        device: 'ffff',
        io: const DirectoryFolderIo(),
        wait: Duration.zero,
      )..onItsOwn = true;
      addTearDown(restored.close);
      final macBackups = Backups(macDb, dataKey: key);
      await macBackups.runDaily(monday);
      final copies = await macBackups.automatic();
      await restored.restoreFrom(copies.first.path, monday);
      expect(
        (await restored.db!.loadLedger()).prefs[SyncKeys.ledger],
        household,
      );

      await restored.moveToFolder(shared.path, monday);
      final own = (await restored.db!.loadLedger()).prefs[SyncKeys.ledger];
      expect(own, isNot(household));
      await restored.moveBack(monday);
      expect(restored.onItsOwn, isTrue);
      expect(File('${shared.path}/$ledgerFileName').existsSync(), isTrue);
      // Again, onto its own file in the folder: the same ledger, with
      // nothing to ask.
      expect(
        await restored.moveToFolder(shared.path, tuesday),
        LedgerMove.moved,
      );
      expect((await restored.keptCopies()).where((c) => c.fromFolder), isEmpty);
      expect((await restored.db!.loadLedger()).prefs[SyncKeys.ledger], own);
    });
  });

  test('a phone on its own makes its copy a day beside its ledger, '
      'once a day, readable as a backup (#534 piece 3)', () async {
    final alone = PhoneSync(
      dir: await Directory('${root.path}/alone').create(),
      dataKey: key,
      device: 'dddd',
      io: const DirectoryFolderIo(),
    )..onItsOwn = true;
    addTearDown(alone.close);
    // No ledger yet: nothing to copy.
    expect(await alone.dailyCopy(monday), isNull);
    await alone.startNew();
    await alone.db!.addAccount(name: 'Khan Checking', type: AccountType.asset);
    await alone.asItStands(monday);
    final copies = Directory('${root.path}/alone/own/Backups');
    List<File> made() => copies.existsSync()
        ? copies
              .listSync()
              .whereType<File>()
              .where((f) => f.uri.pathSegments.last.startsWith('betterbudget-'))
              .toList()
        : const [];

    final health = await alone.dailyCopy(monday);
    expect(health?.failed, isFalse);
    expect(made(), hasLength(1));
    expect(health?.newest, isNotNull);
    // Within the hour nothing is looked at again: with today's copy gone,
    // none is made. An hour on, it is made again.
    made().single.deleteSync();
    await alone.dailyCopy(monday.add(const Duration(minutes: 5)));
    expect(made(), isEmpty);
    await alone.dailyCopy(monday.add(const Duration(hours: 1, minutes: 5)));
    expect(made(), hasLength(1));
    // The next day, a second.
    await alone.dailyCopy(tuesday);
    expect(made(), hasLength(2));

    // A copy is a backup this key restores.
    final candidate = await Backups(
      alone.db!,
      dataKey: key,
    ).inspect(made().first.path, tuesday);
    expect(candidate.accounts, 1);
    await Backups(alone.db!, dataKey: key).discard(candidate);
  });

  test('a phone on its own saves a copy before an extra budget is moved, '
      'and lists it with the others (#933)', () async {
    final alone = PhoneSync(
      dir: await Directory('${root.path}/alone').create(),
      dataKey: key,
      device: 'dddd',
      io: const DirectoryFolderIo(),
    )..onItsOwn = true;
    addTearDown(alone.close);
    await alone.startNew();
    final business = await alone.db!.createBudget('Business');
    await alone.db!.createAccount(
      name: 'Business bank',
      type: AccountType.asset,
      budget: business,
    );
    await alone.asItStands(monday);
    await alone.actOnRow(PhoneDeleteBudget(business, keep: true), monday);
    expect((await alone.db!.loadLedger()).budgets, hasLength(1));
    final copy = (await alone.keptCopies()).singleWhere(
      (c) => c.path.contains(Backups.oneBudgetPrefix),
    );
    final backups = Backups(alone.db!, dataKey: key);
    final candidate = await backups.inspect(copy.path, tuesday);
    await backups.discard(candidate);
  });

  test('a phone on its own schedules the next payday when it opens past '
      'one, as a computer does at launch (#624)', () async {
    final alone = PhoneSync(
      dir: await Directory('${root.path}/alone').create(),
      dataKey: key,
      device: 'dddd',
      io: const DirectoryFolderIo(),
    )..onItsOwn = true;
    addTearDown(alone.close);
    await alone.startNew();
    final db = alone.db!;
    final khan = await db.addAccount(
      name: 'Khan Checking',
      type: AccountType.asset,
    );
    await db.savePaySchedule(
      accountId: khan,
      amount: 210000000,
      rule: PayRule.monthly,
      day1: 25,
      today: DateTime(2026, 10, 6),
    );
    Future<List<String>> waiting() async => [
      for (final t in (await db.loadLedger()).txns)
        if (t.scheduled) dateKey(t.date),
    ]..sort();
    expect(await waiting(), ['2026-10-23']);

    // Opened again in December, the October payday not confirmed: the
    // next one after it is scheduled, once within the hour.
    final december = DateTime(2026, 12, 3, 9);
    await alone.keepScheduled(december);
    expect(await waiting(), ['2026-10-23', '2026-12-25']);
    await alone.keepScheduled(december.add(const Duration(minutes: 5)));
    expect(await waiting(), ['2026-10-23', '2026-12-25']);
  });

  test('a phone on its own gets the Safety net its setup did not make, once '
      'setup is done, and only one (#881)', () async {
    final alone = PhoneSync(
      dir: await Directory('${root.path}/alone').create(),
      dataKey: key,
      device: 'dddd',
      io: const DirectoryFolderIo(),
    )..onItsOwn = true;
    addTearDown(alone.close);
    await alone.startNew();
    final db = alone.db!;
    await db.addAccount(name: 'Khan Checking', type: AccountType.asset);
    await db.setPreference(SetupKeys.date, dateKey(monday));
    Future<int> nets() async =>
        (await db.loadLedger()).accounts.values.where(isSafetyNet).length;
    await alone.keepScheduled(monday, safetyNetName: 'Safety net');
    expect(await nets(), 0);
    await db.setPreference(SetupKeys.done, '1');
    for (final h in [2, 4]) {
      await alone.keepScheduled(
        monday.add(Duration(hours: h)),
        safetyNetName: 'Safety net',
      );
      expect(await nets(), 1);
    }
  });

  test('a phone on its own: Back up to…\'s copy is a backup, is recorded '
      'once saved, and Restore from… puts it back with Undo and Redo '
      '(#534 piece 3)', () async {
    final alone = PhoneSync(
      dir: await Directory('${root.path}/alone').create(),
      dataKey: key,
      device: 'dddd',
      io: const DirectoryFolderIo(),
    )..onItsOwn = true;
    addTearDown(alone.close);
    expect(await alone.backups(monday), isNull);
    await alone.startNew();
    final db = alone.db!;
    await db.addAccount(name: 'Khan Checking', type: AccountType.asset);
    await alone.asItStands(monday);

    // No Back up to… yet: counted from today.
    var state = (await alone.backups(monday))!;
    expect(state.health.newest, isNotNull);
    expect(state.elsewhere?.copied, isNull);
    expect(state.elsewhere?.since, monday);

    // The copy handed to the phone's Save to, kept here as a backup file.
    final copy = await alone.copyForBackup(monday);
    final saved = File('${root.path}/Drive copy.betterbudget');
    await copy.copy(saved.path);
    await copy.delete();
    await alone.backedUp(monday);
    state = (await alone.backups(tuesday))!;
    expect(state.elsewhere?.copied, monday);

    // An account added after the backup goes with the restore, and Undo
    // brings it back.
    await db.addAccount(name: 'Wallet', type: AccountType.asset);
    Future<List<String>> names() async => [
      for (final a in (await db.loadLedger()).balanceSheetAccounts) a.name,
    ];
    expect(await names(), ['Khan Checking', 'Wallet']);
    final candidate = await alone.inspectBackup(saved.path, tuesday);
    expect(candidate.accounts, 1);
    final done = await alone.restoreBackup(candidate, tuesday);
    expect(await names(), ['Khan Checking']);
    expect(
      done.snapshot.accounts.map((a) => a.name),
      isNot(contains('Wallet')),
    );
    await done.undo();
    expect(await names(), ['Khan Checking', 'Wallet']);
    await done.redo();
    expect(await names(), ['Khan Checking']);
    // Restore from… lists the copies kept here, the one saved before the
    // restore among them.
    final kept = await alone.keptCopies();
    expect(kept.where((c) => c.beforeRestore), isNotEmpty);
    expect(kept.where((c) => !c.beforeRestore), isNotEmpty);
    // Back up to…'s copy isn't named as the daily copy sweeps away.
    expect(copy.path.split(RegExp(r'[/\\]')).last, startsWith('outgoing-'));
    expect(copy.path, isNot(endsWith('.tmp')));
    // What was here was saved first, beside the ledger.
    expect(
      Directory('${root.path}/alone/own/Backups')
          .listSync()
          .map((f) => f.path.split(RegExp(r'[/\\]')).last),
      contains(startsWith('before-restore-')),
    );

    // Settings' Start over (#534 piece 5): a copy saved first, listed for
    // Restore from… once the toast's Undo is gone, and Undo brings it all
    // back.
    final wednesday = tuesday.add(const Duration(days: 1));
    final erased = await alone.actOnRow(
      const PhoneStartOver(keepCategories: true),
      wednesday,
    );
    expect(await names(), isEmpty);
    expect(
      (await alone.keptCopies()).where((c) => c.beforeStartOver),
      hasLength(1),
    );
    await erased.undo();
    expect(await names(), ['Khan Checking']);
  });

  test(
    'a phone with a ledger of its own is joined, and one without is not',
    () {
      expect(phone.joined, isTrue);
      expect(
        PhoneSync(
          dir: Directory('${root.path}/other'),
          dataKey: key,
          device: 'cccc',
        ).joined,
        isFalse,
      );
    },
  );

  test('a payee changed on a row on the Mac reaches the phone, which had the '
      'row already', () async {
    await spend('Nomin Market');
    expect(await mac.check(monday), FolderStanding.ok);
    await phone.look(drive.path, monday);
    expect(await payees(), contains('Nomin Market'));
    // The phone has written its own file by now; then the Mac edits the row.
    final ledger = await macDb.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    final row = ledger.txns.singleWhere((t) => t.payee == 'Nomin Market');
    await macDb.editTransaction(
      transactionId: row.id,
      accountId: id('TDB Checking'),
      date: monday,
      today: monday,
      payee: 'Nomin Market 2',
      counterAccountId: id('Groceries'),
      amount: -1250000,
    );
    expect(await mac.check(tuesday), FolderStanding.ok);
    await phone.look(drive.path, tuesday);
    expect(await payees(), contains('Nomin Market 2'));
    expect(await payees(), isNot(contains('Nomin Market')));
  });

  test('rows renamed to a payee on the Mac (the offer after Save) reach the '
      'phone, which had them already', () async {
    await spend('Nomin Market');
    expect(await mac.check(monday), FolderStanding.ok);
    await phone.look(drive.path, monday);
    final ledger = await macDb.loadLedger();
    final row = ledger.txns.singleWhere((t) => t.payee == 'Nomin Market');
    await macDb.renamePayeeMany(
      transactionIds: [row.id],
      name: 'Nomin Market 2',
    );
    expect(await mac.check(tuesday), FolderStanding.ok);
    await phone.look(drive.path, tuesday);
    expect(await payees(), contains('Nomin Market 2'));
  });

  test('a look brings in what a computer did, and writes the phone’s own '
      'change file, never the folder’s ledger', () async {
    await spend('Nomin');
    await spend('E-Mart');
    expect(await mac.check(monday), FolderStanding.ok);
    final macsLedger = await folderLedger().readAsBytes();
    expect(await payees(), isNot(contains('Nomin')));

    final snapshot = await phone.look(drive.path, tuesday);
    expect(await payees(), containsAll(['Nomin', 'E-Mart']));
    // The figures are the ledger's: a look that went through is as new as now.
    expect(snapshot.madeAt, tuesday);
    // The phone's own file is there, and the folder's ledger isn't touched.
    expect(
      File('${drive.path}/${changeFileName('bbbb')}').existsSync(),
      isTrue,
    );
    expect(await folderLedger().readAsBytes(), macsLedger);
    // And no copy of a ledger is kept for restoring from.
    final backups = Directory('${root.path}/phone/own/Backups');
    expect(
      backups.existsSync() ? backups.listSync() : const <FileSystemEntity>[],
      isEmpty,
    );

    // The Mac, looking, finds the phone's file and has nothing to take.
    expect(await mac.check(tuesday), FolderStanding.ok);
  });

  /// A phone set up on Tuesday (or [on]) from the folder's ledger as it was,
  /// written the evening before, the Mac having bought "Nomin" since (#865).
  Future<PhoneSync> newPhone([DateTime? on]) async {
    mac.ledgerEvery = const Duration(days: 1);
    final mondays = await folderLedger().readAsBytes();
    await spend('Nomin');
    await mac.check(on ?? tuesday);
    // Once a day: the folder's ledger isn't written again.
    expect(await folderLedger().readAsBytes(), mondays);
    final other = PhoneSync(
      dir: await Directory('${root.path}/new-phone').create(),
      dataKey: key,
      device: 'cccc',
      io: const DirectoryFolderIo(),
    );
    addTearDown(other.close);
    await other.join(await folderLedger().readAsBytes());
    return other;
  }

  test('a phone writes the folder’s ledger once nobody has for eight days, '
      'and then not again for as long (#865)', () async {
    await phone.look(drive.path, tuesday);
    Future<void> buy(String payee, DateTime at) async {
      final ledger = await phone.db!.loadLedger();
      int id(String name) =>
          ledger.accounts.values.singleWhere((a) => a.name == name).id;
      await phone.take(
        PhoneInbox(
          device: 'bbbb',
          entries: [
            PhoneEntry(
              id: payee,
              categoryId: '${id('Groceries')}',
              accountId: '${id('TDB Checking')}',
              payee: payee,
              amountMinor: -1250000,
              date: tuesday,
              madeAt: tuesday,
            ),
          ],
        ),
        at,
      );
      await phone.look(drive.path, at);
    }

    final macs = await folderLedger().readAsBytes();
    await buy('Nomin', tuesday);
    await buy('E-Mart', tuesday.add(const Duration(days: 6)));
    expect(await folderLedger().readAsBytes(), macs);

    final ninth = tuesday.add(const Duration(days: 8));
    await phone.look(drive.path, ninth);
    final phones = await folderLedger().readAsBytes();
    expect(phones, isNot(macs));
    final look = await lookAtLedger(folderLedger(), key);
    expect(look.savedBy, 'bbbb');
    expect(look.sealed, isTrue);
    await buy('Shangri-La', ninth.add(const Duration(days: 7)));
    expect(await folderLedger().readAsBytes(), phones);

    // The Mac, back, has it all and nothing to ask.
    final back = ninth.add(const Duration(days: 7));
    for (var i = 0; i < 4; i++) {
      final plan = await mac.check(back, fresh: true);
      if (plan == FolderStanding.combine) await mac.bringIn(back);
      if (plan == FolderStanding.newer) {
        final backups = Backups(macDb, dataKey: key);
        await backups.restore(
          await backups.inspect(mac.theirs!.copy.path, back),
          back,
          fromFolder: true,
        );
      }
    }
    expect(await mac.check(back, fresh: true), FolderStanding.ok);
    expect([
      for (final t in (await macDb.loadLedger()).txns) t.payee,
    ], containsAll(['Nomin', 'E-Mart', 'Shangri-La']));
  });

  Future<Map<int, int>> balances(AppDatabase db) async {
    final sums = <int, int>{};
    for (final t in (await db.loadLedger()).txns) {
      for (final e in t.entries) {
        sums[e.accountId] = (sums[e.accountId] ?? 0) + e.amount;
      }
    }
    return sums;
  }

  test('a phone set up from a day-old ledger has today’s changes and the '
      'computer’s balances after its first look (#865)', () async {
    final other = await newPhone();
    // Until then the figures are as old as the ledger, and say so.
    final before = await other.asItStands(tuesday);
    expect(before.madeAt, monday);
    expect(before.catchingUp, isTrue);
    expect(await balances(other.db!), isNot(await balances(macDb)));

    final after = await other.look(drive.path, tuesday);
    expect(after.catchingUp, isFalse);
    expect(after.madeAt, tuesday);
    expect(await balances(other.db!), await balances(macDb));
    expect(other.asking, isNull);
  });

  test('set up before the computer’s list of changes has come down, it says '
      'it is catching up until it has (#865)', () async {
    // The ledger there holds a change of the Mac's own.
    final wednesday = tuesday.add(const Duration(days: 1));
    final later = wednesday.add(const Duration(hours: 3));
    await spend('E-Mart');
    await mac.check(wednesday);
    final other = await newPhone(later);
    final macs = File('${drive.path}/${changeFileName('aaaa')}');
    final aside = await macs.rename('${root.path}/aside');
    expect((await other.look(drive.path, later)).catchingUp, isTrue);
    await aside.rename(macs.path);
    expect((await other.look(drive.path, later)).catchingUp, isFalse);
    expect(await balances(other.db!), await balances(macDb));
    // Once it has caught up, a file that goes missing says nothing new.
    await macs.delete();
    expect((await other.look(drive.path, later)).catchingUp, isFalse);
  });

  test('keeping the folder’s ledger counts what that ledger lacks, though a '
      'computer has it (#865)', () async {
    await phone.look(drive.path, monday);
    final mondays = await folderLedger().readAsBytes();
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    await phone.take(
      PhoneInbox(
        device: 'bbbb',
        entries: [
          PhoneEntry(
            id: 'e1',
            categoryId: '${id('Groceries')}',
            accountId: '${id('TDB Checking')}',
            payee: 'Nomin',
            amountMinor: -1250000,
            date: tuesday,
            madeAt: tuesday,
          ),
        ],
      ),
      tuesday,
    );
    await phone.look(drive.path, tuesday);
    expect(await mac.check(tuesday), FolderStanding.combine);
    await mac.bringIn(tuesday);
    // Then a whole ledger is put in on the Mac, as a build before 0.110
    // did, and the folder's is still Monday's.
    await macDb.customStatement(
      'INSERT INTO changes (tbl, pk, op, at_ms, with_schema) '
      "VALUES ('', '{}', 'restore', 0, ${macDb.schemaVersion})",
    );
    await mac.check(tuesday);
    await folderLedger().writeAsBytes(mondays);

    await phone.look(drive.path, tuesday);
    expect(phone.asking?.apart, isTrue);
    expect(phone.asking!.notOnComputer, 1);
  });

  test('a look with nothing new changes nothing, and again later brings in '
      'the next', () async {
    await phone.look(drive.path, monday);
    final before = await payees();
    await phone.look(drive.path, monday);
    expect(await payees(), before);

    await spend('Nomin');
    await mac.check(tuesday);
    await phone.look(drive.path, tuesday);
    expect(await payees(), contains('Nomin'));
  });

  test('a folder that can’t be reached leaves the figures up, as old as the '
      'last look that went through', () async {
    await phone.look(drive.path, monday);
    await spend('Nomin');
    await mac.check(monday);
    // The folder goes away: no signal.
    await drive.rename('${root.path}/My Drive/gone');
    final snapshot = await phone.look(drive.path, tuesday);
    expect(snapshot.madeAt, monday);
    expect(await payees(), isNot(contains('Nomin')));
    await Directory('${root.path}/My Drive/gone').rename(drive.path);
    final again = await phone.look(drive.path, tuesday);
    expect(again.madeAt, tuesday);
    expect(await payees(), contains('Nomin'));
  });

  test('the phone is the same member on the next launch: its ledger, its '
      'id and what it applied are kept', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    await phone.close();

    phone = PhoneSync(
      dir: Directory('${root.path}/phone'),
      dataKey: key,
      device: 'bbbb',
      io: const DirectoryFolderIo(),
    );
    expect(phone.joined, isTrue);
    await spend('E-Mart');
    await mac.check(tuesday);
    await phone.look(drive.path, tuesday);
    expect(await payees(), containsAll(['Nomin', 'E-Mart']));
    // Nothing was taken twice.
    expect((await payees()).where((p) => p == 'Nomin'), hasLength(1));
  });

  test('a folder whose ledger is still arriving is not a look that went '
      'through: the figures keep their age', () async {
    await phone.look(drive.path, monday);
    // A phone that hasn't been on the folder yet (a new launch) finds half a
    // file there.
    await phone.close();
    await folderLedger().writeAsBytes([1, 2, 3]);
    phone = PhoneSync(
      dir: Directory('${root.path}/phone'),
      dataKey: key,
      device: 'bbbb',
      io: const DirectoryFolderIo(),
    );
    final snapshot = await phone.look(drive.path, tuesday);
    expect(snapshot.madeAt, monday);
  });

  test('an entry made on the phone is taken into its own ledger, and a '
      'computer gets it through the phone’s change file', () async {
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    final entry = PhoneEntry(
      id: 'e1',
      categoryId: '${id('Groceries')}',
      accountId: '${id('TDB Checking')}',
      payee: 'Nomin',
      amountMinor: -1250000,
      date: tuesday,
      madeAt: tuesday,
    );
    final after = await phone.take(
      PhoneInbox(device: 'bbbb', entries: [entry]),
      tuesday,
    );
    // The ledger lists it as taken, which is how the store lets go of it.
    expect(after!.snapshot.taken['bbbb']!.entries, contains('e1'));
    expect(after.take, isNotNull);
    expect(await payees(), contains('Nomin'));
    // Taking the same inbox again adds nothing.
    await phone.take(PhoneInbox(device: 'bbbb', entries: [entry]), tuesday);
    expect((await payees()).where((p) => p == 'Nomin'), hasLength(1));

    await phone.look(drive.path, tuesday);
    expect(await mac.check(tuesday), FolderStanding.combine);
    await mac.bringIn(tuesday);
    final macPayees = [
      for (final t in (await macDb.loadLedger()).txns) t.payee,
    ];
    expect(macPayees.where((p) => p == 'Nomin'), hasLength(1));
  });

  test('a phone on its own (#534) lists nothing as waiting for a computer, '
      'and Start fresh makes an empty ledger it opens', () async {
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    await phone.take(
      PhoneInbox(
        device: 'bbbb',
        entries: [
          PhoneEntry(
            id: 'e1',
            categoryId: '${id('Groceries')}',
            accountId: '${id('TDB Checking')}',
            payee: 'Nomin',
            amountMinor: -1250000,
            date: tuesday,
            madeAt: tuesday,
          ),
        ],
      ),
      tuesday,
    );
    // On a folder, no computer has it yet.
    var shown = await phone.asItStands(tuesday);
    expect(shown.mine, isNotEmpty);
    expect(shown.onItsOwn, isFalse);
    phone.onItsOwn = true;
    shown = await phone.asItStands(tuesday);
    expect(shown.mine, isEmpty);
    expect(shown.onItsOwn, isTrue);

    final fresh = PhoneSync(
      dir: Directory('${root.path}/fresh'),
      dataKey: key,
      device: 'cccc',
    )..onItsOwn = true;
    addTearDown(fresh.close);
    expect(fresh.joined, isFalse);
    await fresh.startNew();
    expect(fresh.joined, isTrue);
    final empty = await fresh.asItStands(tuesday);
    expect(empty.accounts, isEmpty);
    expect(empty.onItsOwn, isTrue);
  });

  test('setup on the phone (#534): the balances\' day moves the opening '
      'balances, and finishing setup keeps Had before and the Safety net\'s '
      'money, each with an undo', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    Future<PhoneSnapshot> again() async =>
        snapshotOf(await db.loadLedger(), today: tuesday, madeAt: tuesday);
    await db.setPreference(SetupKeys.date, dateKey(DateTime(2026, 10, 6)));
    final khan = await db.createAccount(
      name: 'Khan Checking',
      type: AccountType.asset,
    );
    await db.postOpeningBalance(
      accountId: khan,
      date: DateTime(2026, 10, 6),
      balance: 120000000,
    );
    Future<DateTime> opened() async => (await db.loadLedger()).txns.single.date;

    // The same day writes nothing.
    final before = await db.lastChangeSeq();
    final same = await actOnSetup(
      db,
      PhoneSetupDate(DateTime(2026, 10, 6)),
      tuesday,
      again,
    );
    expect(await db.lastChangeSeq(), before);
    await same.undo();
    expect(await opened(), DateTime(2026, 10, 6));

    final moved = await actOnSetup(
      db,
      PhoneSetupDate(DateTime(2026, 10, 1)),
      tuesday,
      again,
    );
    expect(await opened(), DateTime(2026, 10, 1));
    expect(await db.preference(SetupKeys.date), dateKey(DateTime(2026, 10, 1)));
    await moved.undo();
    expect(await opened(), DateTime(2026, 10, 6));
    await moved.redo();
    expect(await opened(), DateTime(2026, 10, 1));

    final done = await actOnSetup(
      db,
      const PhoneFinishSetup(safetyNetName: 'Safety net'),
      tuesday,
      again,
    );
    var data = await db.loadLedger();
    final net = data.accounts.values.singleWhere((a) => a.name == 'Safety net');
    int netAssigned(LedgerData d) => d.budgetAmounts
        .where((b) => b.categoryId == net.id)
        .fold(0, (sum, b) => sum + b.amount);
    void finished(LedgerData d) {
      expect(d.prefs[SetupKeys.done], '1');
      expect(d.prefs[BudgetKeys.hadFrom(Currency.mnt)], isNotNull);
      expect(d.prefs[BudgetKeys.keptStart], '1');
      expect(d.prefs[WalkKeys.started], isNotNull);
      expect(d.prefs[BudgetKeys.began], isNotNull);
      expect(inSetup(d), isFalse);
    }

    finished(data);
    await done.undo();
    data = await db.loadLedger();
    expect(data.prefs[SetupKeys.done], isNull);
    expect(data.prefs[BudgetKeys.hadFrom(Currency.mnt)], isNull);
    expect(data.prefs[BudgetKeys.began], isNull);
    expect(inSetup(data), isTrue);
    await done.redo();
    finished(await db.loadLedger());
    expect(netAssigned(await db.loadLedger()), 0);

    // Budget by paycheck, and back by Undo.
    final pay = await db.savePaySchedule(
      accountId: khan,
      amount: 210000000,
      rule: PayRule.monthly,
      day1: 25,
      today: tuesday,
    );
    final by = await actOnSetup(
      db,
      PhoneBudgetBy(pay.after.id),
      tuesday,
      again,
    );
    expect((await db.loadLedger()).periodSchedule?.id, pay.after.id);
    await by.undo();
    expect((await db.loadLedger()).periodSchedule, isNull);
    await by.redo();
    expect((await db.loadLedger()).periodSchedule?.id, pay.after.id);
  });

  test('a look says what it brought in, once, and a look with nothing new '
      'says nothing', () async {
    await phone.look(drive.path, monday);
    expect(phone.takeNews(), isEmpty);
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, tuesday);
    final news = phone.takeNews();
    expect(news.single.transactions, 1);
    expect(news.single.payee, 'Nomin');
    expect(phone.takeNews(), isEmpty);
    await phone.look(drive.path, tuesday);
    expect(phone.takeNews(), isEmpty);
  });

  test('taking an entry back out of the phone’s ledger goes to the computer '
      'as a change, and a second take of it doesn’t bring it back', () async {
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    final inbox = PhoneInbox(
      device: 'bbbb',
      entries: [
        PhoneEntry(
          id: 'e1',
          categoryId: '${id('Groceries')}',
          accountId: '${id('TDB Checking')}',
          payee: 'Nomin',
          amountMinor: -1250000,
          date: tuesday,
          madeAt: tuesday,
        ),
      ],
    );
    final took = await phone.take(inbox, tuesday);
    expect(await payees(), contains('Nomin'));
    final after = await phone.undoTake(took!.take!, tuesday);
    expect(await payees(), isNot(contains('Nomin')));
    // Still listed as taken: the next look of a computer doesn't redo it.
    expect(after.taken['bbbb']!.entries, contains('e1'));
    // The computer never sees the row, or sees it gone.
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect([
      for (final t in (await macDb.loadLedger()).txns) t.payee,
    ], isNot(contains('Nomin')));
  });

  test(
    'an entry made on the phone is listed as not on the computer yet, '
    'until a computer has applied it, and can be taken back by its row',
    () async {
      await phone.look(drive.path, monday);
      final ledger = await phone.db!.loadLedger();
      int id(String name) =>
          ledger.accounts.values.singleWhere((a) => a.name == name).id;
      final inbox = PhoneInbox(
        device: 'bbbb',
        entries: [
          PhoneEntry(
            id: 'e1',
            categoryId: '${id('Groceries')}',
            accountId: '${id('TDB Checking')}',
            payee: 'Nomin',
            amountMinor: -1250000,
            date: tuesday,
            madeAt: tuesday,
          ),
        ],
      );
      final took = await phone.take(inbox, tuesday);
      final mine = took!.snapshot.mine.single;
      expect(phoneRowOf(mine.id), isNotNull);
      expect(mine.payee, 'Nomin');
      expect(mine.amountMinor, -1250000);
      expect(mine.categoryId, '${id('Groceries')}');
      expect(mine.accountId, '${id('TDB Checking')}');

      // The Mac has not seen it: still listed after a look.
      await phone.look(drive.path, tuesday);
      expect((await phone.asItStands(tuesday)).mine, hasLength(1));
      // The Mac applies it and writes its file saying so; the phone's next look
      // reads that and lets go of it.
      await mac.check(tuesday);
      await mac.bringIn(tuesday);
      await mac.check(tuesday);
      await phone.look(drive.path, tuesday);
      expect((await phone.asItStands(tuesday)).mine, isEmpty);
    },
  );

  test('a row edited on the phone goes to the computer as a change, and '
      'Undo puts it back (#527)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final row = ledger.registerAll().posted.firstWhere(
      (r) => r.payee == 'Nomin',
    );
    final done = await phone.editRow((
      txn: row.txnId,
      account: row.accountId,
      date: row.date,
      payee: 'Nomin Super',
      memo: 'Weekly',
      time: null,
      counter: null,
      amount: null,
      splits: null,
      remember: null,
    ), tuesday);
    expect(await payees(), contains('Nomin Super'));
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect([
      for (final t in (await macDb.loadLedger()).txns) t.payee,
    ], contains('Nomin Super'));
    // Undo is another change, which the computer takes too.
    await phone.restoreRow(done.before, tuesday);
    expect(await payees(), contains('Nomin'));
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect([
      for (final t in (await macDb.loadLedger()).txns) t.payee,
    ], isNot(contains('Nomin Super')));
  });

  test('a row marked as Income on the phone is asked about, and either answer '
      'reaches the computer (owner, 2026-12-26)', () async {
    await macDb.incomeCategory();
    var ledger = await macDb.loadLedger();
    final checking = ledger.accounts.values
        .singleWhere((a) => a.name == 'TDB Checking')
        .id;
    final pay = (await macDb.savePaySchedule(
      accountId: checking,
      payee: 'Altan Gadas',
      amount: 200000000,
      rule: PayRule.monthly,
      day1: 25,
      today: monday,
    )).after.id;
    await spend('Altan Gadas', amount: 200000000);
    await mac.check(monday);
    await phone.look(drive.path, monday);
    RegisterRow row() =>
        ledger.registerAll().posted.firstWhere((r) => r.payee == 'Altan Gadas');
    ledger = await phone.db!.loadLedger();
    expect(incomeAsked(ledger, row(), today: tuesday), isEmpty);
    await phone.editRow((
      txn: row().txnId,
      account: checking,
      date: row().date,
      payee: 'Altan Gadas',
      memo: null,
      time: null,
      counter: await phone.db!.incomeCategory(),
      amount: null,
      splits: null,
      remember: null,
    ), tuesday);
    ledger = await phone.db!.loadLedger();
    final asked = incomeAsked(ledger, row(), today: tuesday).single;
    expect(asked.pay.id, pay);

    // Expected, undone, then extra money.
    final said = await phone.actOnRow(
      PhoneExpectedPaycheck(row().txnId, checking, pay, asked.payday),
      tuesday,
    );
    ledger = await phone.db!.loadLedger();
    expect(row().payScheduleId, pay);
    expect(incomeAsked(ledger, row(), today: tuesday), isEmpty);

    // Picked again, it is asked again (#900). Its payday has gone by, so
    // nothing waits on it.
    List<DateTime> coming() => [
      for (final r in ledger.registerFor(checking).scheduled)
        if (r.payScheduleId == pay) r.date,
    ];
    final after = coming();
    final again = await phone.actOnRow(
      PhoneAskIncome(row().txnId, checking),
      tuesday,
    );
    ledger = await phone.db!.loadLedger();
    expect(row().payScheduleId, isNull);
    expect(incomeFrom(ledger, row()), pay);
    expect(
      incomeAsked(ledger, row(), today: tuesday).single.payday,
      asked.payday,
    );
    expect(coming(), after);
    await again.undo();
    ledger = await phone.db!.loadLedger();
    expect(row().payScheduleId, pay);
    expect(coming(), after);
    await again.redo();
    ledger = await phone.db!.loadLedger();
    expect(row().payScheduleId, isNull);
    await again.undo();

    await said.undo();
    ledger = await phone.db!.loadLedger();
    expect(row().payScheduleId, isNull);
    expect(incomeAsked(ledger, row(), today: tuesday), hasLength(1));
    await phone.actOnRow(
      PhoneSetPrefs({
        incomeExtraKey(row().txnId): '$pay',
        incomeAskKey(row().txnId): null,
      }),
      tuesday,
    );
    // Extra money can be asked about again too.
    final extra = await phone.actOnRow(
      PhoneAskIncome(row().txnId, checking),
      tuesday,
    );
    ledger = await phone.db!.loadLedger();
    expect(incomeAsked(ledger, row(), today: tuesday), hasLength(1));
    await extra.undo();
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    ledger = await macDb.loadLedger();
    expect(incomeAsked(ledger, row(), today: tuesday), isEmpty);
    expect(incomeFrom(ledger, row()), pay);
    expect(row().payScheduleId, isNull);
  });

  test('Mark cleared and Delete on the phone reach the computer, and Undo '
      'takes them back (#527)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final row = ledger.registerAll().posted.firstWhere(
      (r) => r.payee == 'Nomin',
    );
    final marked = await phone.actOnRow(
      PhoneMarkCleared(row.entryId, Cleared.cleared),
      tuesday,
    );
    Future<RegisterRow?> there(AppDatabase db) async => (await db.loadLedger())
        .registerAll()
        .posted
        .where((r) => r.txnId == row.txnId)
        .firstOrNull;
    expect((await there(phone.db!))!.cleared, Cleared.cleared);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect((await there(macDb))!.cleared, Cleared.cleared);
    await marked.undo();
    expect((await there(phone.db!))!.cleared, Cleared.uncleared);

    final deleted = await phone.actOnRow(PhoneDeleteRow(row.txnId), tuesday);
    expect(await there(phone.db!), isNull);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(await there(macDb), isNull);
    await deleted.undo();
    expect(await there(phone.db!), isNotNull);
  });

  test('a reconcile on the phone locks its rows on the computer too, and '
      'Undo this reconcile there takes the locks off both (#530)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final row = ledger.registerAll().posted.firstWhere(
      (r) => r.payee == 'Nomin',
    );
    await phone.actOnRow(
      PhoneMarkCleared(row.entryId, Cleared.cleared),
      tuesday,
    );
    final cleared = (await phone.db!.loadLedger()).clearedThrough(
      row.accountId,
      tuesday,
    );
    Future<RegisterRow> there(AppDatabase db) async => (await db.loadLedger())
        .registerAll()
        .posted
        .firstWhere((r) => r.txnId == row.txnId);
    // The demo's account already has a statement.
    Future<int> statements(AppDatabase db) async => (await db.loadLedger())
        .reconciliations
        .where((r) => r.accountId == row.accountId)
        .length;
    final before = await statements(macDb);
    // A statement that doesn't match is refused, as on the computer.
    await expectLater(
      phone.actOnRow(
        PhoneReconcile(
          row.accountId,
          date: tuesday,
          balance: cleared.balance + 100,
        ),
        tuesday,
      ),
      throwsA(isA<ReconcileMismatchException>()),
    );
    // An adjustment is only ever the difference the person was shown: the
    // rows cleared since, and nothing is posted or locked.
    await expectLater(
      phone.actOnRow(
        PhoneReconcile(
          row.accountId,
          date: tuesday,
          balance: cleared.balance + 100,
          adjustBy: 300,
        ),
        tuesday,
      ),
      throwsA(isA<ReconcileMismatchException>()),
    );
    expect((await there(phone.db!)).cleared, Cleared.cleared);
    final act = PhoneReconcile(
      row.accountId,
      date: tuesday,
      balance: cleared.balance,
    );
    await phone.actOnRow(act, tuesday);
    expect(act.done!.entryIds, contains(row.entryId));
    expect((await there(phone.db!)).cleared, Cleared.reconciled);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect((await there(macDb)).cleared, Cleared.reconciled);
    expect(await statements(macDb), before + 1);

    // Taken back on the phone, whenever: the computer's rows are cleared
    // again and it has no statement.
    final back = PhoneUndoReconcile(row.accountId);
    final undone = await phone.actOnRow(back, tuesday);
    expect(back.done!.entryIds, contains(row.entryId));
    expect((await there(phone.db!)).cleared, Cleared.cleared);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect((await there(macDb)).cleared, Cleared.cleared);
    expect(await statements(macDb), before);
    // And its Undo locks them again.
    await undone.undo();
    expect((await there(phone.db!)).cleared, Cleared.reconciled);
  });

  test('a bank file imported on the phone brings its rows to the computer '
      'under the same ids, and the phone\'s Undo takes them out there too '
      '(#531)', () async {
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final bank = ledger.balanceSheetAccounts.first.id;
    final opened = openBankFile(
      Uint8List.fromList(
        utf8.encode(
          'Огноо;Орлого;Зарлага;Харьцсан данс;Гүйлгээний утга\n'
          '2026.10.05;0,00;41 000,00;Туршилтын дэлгүүр;Худалдан авалт\n'
          '2026.10.06;0,00;7 000,00;Туршилтын кофе;Худалдан авалт\n',
        ),
      ),
      'statement.csv',
      null,
    );
    final read = readRows(opened.sheet, opened.mapping);
    final plan = await phone.planImport(
      bank,
      read.rows,
      importKeys(bank, read.rows),
    );
    final act = PhoneImport(
      bank,
      plan: plan.rows,
      uncategorized: 'Not categorized',
    );
    final done = await phone.actOnRow(act, tuesday);
    final ids = act.done!.record.added.keys.toSet();
    expect(ids, hasLength(2));
    Future<Set<int>> there(AppDatabase db) async => {
      for (final r in (await db.loadLedger()).registerFor(bank).posted)
        if (ids.contains(r.txnId)) r.txnId,
    };
    expect(await there(macDb), isEmpty);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(await there(macDb), ids);
    // The same file on the computer now has nothing new in it.
    final again = await macDb.planImport(
      bank,
      read.rows,
      importKeys(bank, read.rows),
    );
    expect(again.rows.every((p) => p.fate == ImportFate.already), isTrue);

    await done.undo();
    expect(await there(phone.db!), isEmpty);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(await there(macDb), isEmpty);
  });

  test('one bank file imported on the computer and on the phone before they '
      'meet, the phone matching a receipt typed there: one row on both, the '
      'receipt with the bank\'s key, nothing asked (#594)', () async {
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    final bank = id('TDB Checking');
    final opened = openBankFile(
      Uint8List.fromList(
        utf8.encode(
          'Огноо;Орлого;Зарлага;Харьцсан данс;Гүйлгээний утга\n'
          '2026.10.06;0,00;41 700,00;Туршилтын дэлгүүр;Худалдан авалт\n',
        ),
      ),
      'statement.csv',
      null,
    );
    final read = readRows(opened.sheet, opened.mapping);
    final keys = importKeys(bank, read.rows);

    // The computer reads the file: the row comes in as its own.
    await macDb.applyImport(
      accountId: bank,
      plan: (await macDb.planImport(bank, read.rows, keys)).rows,
      uncategorizedNames: ['Not categorized'],
      today: tuesday,
    );
    await mac.check(tuesday);

    // The phone, not having looked, has the receipt typed, and the same
    // file finds it.
    await phone.take(
      PhoneInbox(
        device: 'bbbb',
        entries: [
          PhoneEntry(
            id: 'e1',
            categoryId: '${id('Groceries')}',
            accountId: '$bank',
            payee: 'Nomin',
            amountMinor: -4170000,
            date: tuesday,
            madeAt: tuesday,
          ),
        ],
      ),
      tuesday,
    );
    final plan = await phone.planImport(bank, read.rows, keys);
    expect(plan.rows.single.fate, ImportFate.match);
    await phone.actOnRow(
      PhoneImport(bank, plan: plan.rows, uncategorized: 'Not categorized'),
      tuesday,
    );

    Future<List<String?>> rows(AppDatabase db) async => [
      for (final r in (await db.loadLedger()).registerFor(bank).posted)
        if (r.amount == -4170000) r.payee,
    ];
    await phone.look(drive.path, tuesday);
    expect(phone.asking, isNull);
    expect(await rows(phone.db!), ['Nomin']);
    expect(await mac.check(tuesday), FolderStanding.combine);
    await mac.bringIn(tuesday);
    expect(await rows(macDb), ['Nomin']);
    // The file on either now has nothing new in it.
    for (final db in [macDb, phone.db!]) {
      final again = await db.planImport(bank, read.rows, keys);
      expect(again.rows.single.fate, ImportFate.already);
    }
  });

  test('a category edited on the phone gets its name, plan and type as the '
      'computer\'s Edit writes them, reaches the computer, and Undo takes it '
      'back (#528)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final food = ledger.accounts.values.firstWhere((a) => a.isCategory);
    final plan = CategoryPlan(
      categoryId: -1,
      kind: PlanKind.byDate,
      amount: 5000000,
      start: tuesday,
      due: DateTime(2026, 12, 20),
    );
    final edited = await phone.actOnRow(
      PhoneEditCategory(
        food.id,
        name: 'Trips',
        plan: plan,
        type: CategoryType.goal,
      ),
      tuesday,
    );
    var data = await phone.db!.loadLedger();
    expect(data.accounts[food.id]!.name, 'Trips');
    expect(data.plans[food.id]?.kind, PlanKind.byDate);
    expect(data.plans[food.id]?.amount, 5000000);
    expect(typeOf(data, food.id), CategoryType.goal);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect((await macDb.loadLedger()).accounts[food.id]!.name, 'Trips');
    await edited.undo();
    data = await phone.db!.loadLedger();
    expect(data.accounts[food.id]!.name, food.name);
    expect(data.plans[food.id], ledger.plans[food.id]);
    expect(typeOf(data, food.id), typeOf(ledger, food.id));
    await edited.redo();
    data = await phone.db!.loadLedger();
    expect(data.accounts[food.id]!.name, 'Trips');
    expect(typeOf(data, food.id), CategoryType.goal);
  });

  test('how important a category is, changed on the phone, reaches the '
      'computer, with Undo and Redo (#901)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final food = ledger.accounts.values.lastWhere((a) => a.isCategory);
    Future<Importance> now(AppDatabase db) async =>
        importanceOf(await db.loadLedger(), food.id);
    expect(await now(phone.db!), Importance.mustHave);
    final edited = await phone.actOnRow(
      PhoneEditCategory(
        food.id,
        name: food.name,
        plan: ledger.plans[food.id],
        type: typeOf(ledger, food.id),
        group: food.budgetGroup,
        note: food.note,
        importance: Importance.canWait,
      ),
      tuesday,
    );
    expect(await now(phone.db!), Importance.canWait);
    await edited.undo();
    expect(await now(phone.db!), Importance.mustHave);
    await edited.redo();
    expect(await now(phone.db!), Importance.canWait);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(await now(macDb), Importance.canWait);
  });

  test(
    'a category\'s group and note, its archive and its delete on the phone '
    'are changes with Undo and Redo, and reach the computer (#528)',
    () async {
      await spend('Nomin');
      await mac.check(monday);
      await phone.look(drive.path, monday);
      final ledger = await phone.db!.loadLedger();
      final food = ledger.accounts.values.lastWhere((a) => a.isCategory);
      final edited = await phone.actOnRow(
        PhoneEditCategory(
          food.id,
          name: food.name,
          plan: ledger.plans[food.id],
          type: typeOf(ledger, food.id),
          group: ' Home ',
          note: 'Weekly shop',
        ),
        tuesday,
      );
      var data = await phone.db!.loadLedger();
      expect(data.accounts[food.id]!.budgetGroup, 'Home');
      expect(data.accounts[food.id]!.note, 'Weekly shop');
      await edited.undo();
      data = await phone.db!.loadLedger();
      expect(data.accounts[food.id]!.budgetGroup, food.budgetGroup);
      expect(data.accounts[food.id]!.note, food.note);
      await edited.redo();
      data = await phone.db!.loadLedger();
      expect(data.accounts[food.id]!.budgetGroup, 'Home');

      final archived = await phone.actOnRow(
        PhoneArchiveCategory(food.id, true),
        tuesday,
      );
      data = await phone.db!.loadLedger();
      expect(data.accounts[food.id]!.archived, isTrue);
      await archived.undo();
      data = await phone.db!.loadLedger();
      expect(data.accounts[food.id]!.archived, isFalse);

      final other = ledger.categories.firstWhere((a) => a.id != food.id);
      final rows = data.categoryUsage[food.id]?.rows ?? 0;
      final deleted = await phone.actOnRow(
        PhoneDeleteCategory(food.id, other.id),
        tuesday,
      );
      data = await phone.db!.loadLedger();
      expect(data.categories.any((a) => a.id == food.id), isFalse);
      expect(
        data.categoryUsage[other.id]?.rows ?? 0,
        greaterThanOrEqualTo(rows),
      );
      await deleted.undo();
      data = await phone.db!.loadLedger();
      expect(data.categories.any((a) => a.id == food.id), isTrue);
      expect(data.categoryUsage[food.id]?.rows ?? 0, rows);
      await deleted.redo();
      data = await phone.db!.loadLedger();
      expect(data.categories.any((a) => a.id == food.id), isFalse);
      // The computer sees it: the category gone, its rows in the other.
      await phone.look(drive.path, tuesday);
      await mac.check(tuesday);
      await mac.bringIn(tuesday);
      final there = await macDb.loadLedger();
      expect(there.categories.any((a) => a.id == food.id), isFalse);
      expect(
        there.categoryUsage[other.id]?.rows ?? 0,
        greaterThanOrEqualTo(rows),
      );
    },
  );

  test(
    'a bill skipped in a category\'s Edit on the phone stops being '
    'expected, and brought back it is again; Undo and Redo hold (#365)',
    () async {
      await spend('Nomin');
      await mac.check(monday);
      await phone.look(drive.path, monday);
      final ledger = await phone.db!.loadLedger();
      final food = ledger.accounts.values.lastWhere((a) => a.isCategory);
      final due = DateTime(tuesday.year, tuesday.month, tuesday.day + 5);
      final plan = CategoryPlan(
        categoryId: -1,
        kind: PlanKind.byDate,
        amount: 5000000,
        start: tuesday,
        due: due,
        everyMonths: 1,
      );
      await phone.actOnRow(
        PhoneEditCategory(
          food.id,
          name: food.name,
          plan: plan,
          type: CategoryType.bill,
        ),
        tuesday,
      );
      var data = await phone.db!.loadLedger();
      var switches = billSwitches(data, food.id, tuesday);
      expect(switches.map((b) => b.skipped), [false]);
      final day = switches.single.date;
      final skipped = await phone.actOnRow(
        PhoneEditCategory(
          food.id,
          name: food.name,
          plan: plan,
          type: CategoryType.bill,
          skip: [day],
        ),
        tuesday,
      );
      data = await phone.db!.loadLedger();
      expect(
        billSwitches(
          data,
          food.id,
          tuesday,
        ).where((b) => b.skipped).map((b) => b.date),
        [day],
      );
      await skipped.undo();
      data = await phone.db!.loadLedger();
      expect(billSwitches(data, food.id, tuesday).map((b) => b.skipped), [
        false,
      ]);
      await skipped.redo();
      data = await phone.db!.loadLedger();
      expect(
        billSwitches(data, food.id, tuesday).any((b) => b.skipped),
        isTrue,
      );
      await phone.actOnRow(
        PhoneEditCategory(
          food.id,
          name: food.name,
          plan: plan,
          type: CategoryType.bill,
          back: [day],
        ),
        tuesday,
      );
      data = await phone.db!.loadLedger();
      expect(
        billSwitches(data, food.id, tuesday).any((b) => b.skipped),
        isFalse,
      );
    },
  );

  test(
    'Assigned set on the phone reaches the computer, fixes the day the '
    'budget began as the computer does, and Undo takes it back (#528)',
    () async {
      await spend('Nomin');
      await mac.check(monday);
      await phone.look(drive.path, monday);
      final ledger = await phone.db!.loadLedger();
      final food = ledger.accounts.values.firstWhere((a) => a.isCategory).id;
      Future<int> assignedIn(AppDatabase db) async {
        final d = await db.loadLedger();
        return d.budgetAmounts
            .where((b) => b.categoryId == food)
            .fold<int>(0, (sum, b) => sum + b.amount);
      }

      final assigned = await phone.actOnRow(
        PhoneAssign(food, 25000000),
        tuesday,
      );
      expect(await assignedIn(phone.db!), 25000000);
      // The first amount ever fixes the day the budget began, as it does there.
      expect((await phone.db!.loadLedger()).prefs[BudgetKeys.began], isNotNull);
      await phone.look(drive.path, tuesday);
      await mac.check(tuesday);
      await mac.bringIn(tuesday);
      expect(await assignedIn(macDb), 25000000);
      // Clear is the same act with nothing.
      final cleared = await phone.actOnRow(PhoneAssign(food, 0), tuesday);
      expect(await assignedIn(phone.db!), 0);
      await cleared.undo();
      expect(await assignedIn(phone.db!), 25000000);
      await assigned.undo();
      expect(await assignedIn(phone.db!), 0);
      expect((await phone.db!.loadLedger()).prefs[BudgetKeys.began], isNull);
      await assigned.redo();
      expect(await assignedIn(phone.db!), 25000000);
    },
  );

  test(
    'Move money on the phone moves Assigned between two categories and '
    'to Not assigned, reaches the computer, and Undo takes it back (#528)',
    () async {
      await spend('Nomin');
      await mac.check(monday);
      await phone.look(drive.path, monday);
      final cats = (await phone.db!.loadLedger()).accounts.values
          .where((a) => a.isCategory && !a.isIncome)
          .toList();
      final a = cats[0].id, b = cats[1].id;
      Future<int> assignedIn(AppDatabase db, int id) async =>
          (await db.loadLedger()).budgetAmounts
              .where((x) => x.categoryId == id)
              .fold<int>(0, (sum, x) => sum + x.amount);

      await phone.actOnRow(PhoneAssign(a, 25000000), tuesday);
      final moved = await phone.actOnRow(PhoneMove(a, b, 10000000), tuesday);
      expect(await assignedIn(phone.db!, a), 15000000);
      expect(await assignedIn(phone.db!, b), 10000000);
      await phone.look(drive.path, tuesday);
      await mac.check(tuesday);
      await mac.bringIn(tuesday);
      expect(await assignedIn(macDb, b), 10000000);
      await moved.undo();
      expect(await assignedIn(phone.db!, a), 25000000);
      expect(await assignedIn(phone.db!, b), 0);
      await moved.redo();
      // Back to Not assigned: only the one side changes.
      await phone.actOnRow(PhoneMove(b, null, 4000000), tuesday);
      expect(await assignedIn(phone.db!, b), 6000000);
    },
  );

  /// A rent bill due on the 6th each month, scheduled on the computer.
  Future<int> rentBill() async {
    final ledger = await macDb.loadLedger();
    final bank = ledger.accounts.values
        .singleWhere((a) => a.name == 'TDB Checking')
        .id;
    final rent = await macDb.createCategory('Rent');
    await macDb.setCategoryPlan(
      rent,
      CategoryPlan(
        categoryId: rent,
        kind: PlanKind.byDate,
        amount: 80000000,
        start: monday,
        due: DateTime(2026, 10, 6),
        everyMonths: 1,
        paidFrom: bank,
      ),
    );
    await macDb.ensurePlanBills(monday);
    return rent;
  }

  Future<List<RegisterRow>> billsOn(AppDatabase db, int rent) async => [
    for (final r in (await db.loadLedger()).registerAll().scheduled)
      if (r.planCategoryId == rent) r,
  ];

  test('Confirm on a scheduled bill makes it real and schedules the next, '
      'and Undo takes both back (#527)', () async {
    final rent = await rentBill();
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final bill = (await billsOn(phone.db!, rent)).single;
    final done = await phone.confirmRow((
      edit: (
        txn: bill.txnId,
        account: bill.accountId,
        date: DateTime(2026, 10, 6),
        payee: null,
        memo: '',
        time: null,
        counter: null,
        amount: -79000000,
        splits: null,
        remember: null,
      ),
      paySchedule: null,
      planCategory: rent,
      keepOwed: false,
    ), tuesday);
    var ledger = await phone.db!.loadLedger();
    final posted = ledger.registerAll().posted.singleWhere(
      (r) => r.txnId == bill.txnId,
    );
    expect(posted.amount, -79000000);
    final next = await billsOn(phone.db!, rent);
    expect(next.single.date, DateTime(2026, 11, 6));
    // The computer takes both.
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(
      (await macDb.loadLedger()).registerAll().posted.any(
        (r) => r.txnId == bill.txnId,
      ),
      isTrue,
    );
    await done.undo();
    ledger = await phone.db!.loadLedger();
    final back = await billsOn(phone.db!, rent);
    expect(back.single.txnId, bill.txnId);
    expect(back.single.amount, bill.amount);
    await done.redo();
    expect((await billsOn(phone.db!, rent)).single.date, DateTime(2026, 11, 6));
  });

  test('a bill can’t be confirmed for a date after today (#527)', () async {
    final rent = await rentBill();
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final bill = (await billsOn(phone.db!, rent)).single;
    expect(
      () => phone.confirmRow((
        edit: (
          txn: bill.txnId,
          account: bill.accountId,
          date: DateTime(2026, 10, 9),
          payee: null,
          memo: '',
          time: null,
          counter: null,
          amount: null,
          splits: null,
          remember: null,
        ),
        paySchedule: null,
        planCategory: rent,
        keepOwed: false,
      ), tuesday),
      throwsA(isA<LockedException>()),
    );
  });

  test('No payment this time skips a bill, keeps the next, and Undo brings it '
      'back (#527)', () async {
    final rent = await rentBill();
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final bill = (await billsOn(phone.db!, rent)).single;
    final done = await phone.actOnRow(
      PhoneNoBill(bill.txnId, rent, bill.date),
      tuesday,
    );
    final after = await billsOn(phone.db!, rent);
    expect(after.map((r) => r.txnId), isNot(contains(bill.txnId)));
    expect(after.single.date, DateTime(2026, 11, 6));
    await done.undo();
    expect((await billsOn(phone.db!, rent)).single.txnId, bill.txnId);
  });

  /// The rent bill, and a payment for it saved on the phone on the 6th.
  Future<({int rent, BillPayment p})> paidRent() async {
    final rent = await rentBill();
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final bank = ledger.accounts.values
        .singleWhere((a) => a.name == 'TDB Checking')
        .id;
    await phone.db!.postSimple(
      accountId: bank,
      date: tuesday,
      today: tuesday,
      payee: 'Landlord',
      counterAccountId: rent,
      amount: -79000000,
    );
    final p = billPayments(await phone.db!.loadLedger(), tuesday).values.single;
    expect(p.fit, BillFit.paid);
    return (rent: rent, p: p);
  }

  test('a payment in a bill’s category is asked about, Yes pays the bill and '
      'schedules the next, and Undo takes it back (#527)', () async {
    final (:rent, :p) = await paidRent();
    final done = await phone.actOnRow(PhoneBillPaid(p.bill, p.row), tuesday);
    var bills = await billsOn(phone.db!, rent);
    expect(bills.map((r) => r.txnId), isNot(contains(p.bill.txnId)));
    expect(bills.single.date, DateTime(2026, 11, 6));
    // Taken as the bill paid, so it can be said not to be.
    expect(
      (await phone.db!.loadLedger()).prefs.keys.any(
        (k) => k.startsWith('bill.paid.'),
      ),
      isTrue,
    );
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(
      (await billsOn(macDb, rent)).map((r) => r.txnId),
      isNot(contains(p.bill.txnId)),
    );
    await done.undo();
    bills = await billsOn(phone.db!, rent);
    expect(bills.single.txnId, p.bill.txnId);
    await done.redo();
    expect((await billsOn(phone.db!, rent)).single.date, DateTime(2026, 11, 6));
  });

  test(
    'Not this payment puts the bill back, and Undo ties it again (#527)',
    () async {
      final (:rent, :p) = await paidRent();
      await phone.actOnRow(PhoneBillPaid(p.bill, p.row), tuesday);
      final ledger = await phone.db!.loadLedger();
      final row = ledger.registerAll().posted.singleWhere(
        (r) => r.txnId == p.row.txnId,
      );
      final done = await phone.actOnRow(PhoneNotTheBill(row), tuesday);
      var bills = await billsOn(phone.db!, rent);
      expect(bills.map((r) => r.txnId), contains(p.bill.txnId));
      // It doesn't ask about that row again.
      expect(billPayments(await phone.db!.loadLedger(), tuesday), isEmpty);
      await done.undo();
      bills = await billsOn(phone.db!, rent);
      expect(bills.map((r) => r.txnId), isNot(contains(p.bill.txnId)));
    },
  );

  test('a row filed elsewhere in its edit leaves the payment it had made to '
      'pay, and Undo makes it paid again (#824)', () async {
    final (:rent, :p) = await paidRent();
    await phone.actOnRow(PhoneBillPaid(p.bill, p.row), tuesday);
    final groceries = (await phone.db!.loadLedger()).categories
        .firstWhere((c) => c.name == 'Groceries')
        .id;
    final done = await phone.editRow((
      txn: p.row.txnId,
      account: p.row.accountId,
      date: p.row.date,
      payee: 'Landlord',
      memo: '',
      time: null,
      counter: groceries,
      amount: null,
      splits: null,
      remember: null,
    ), tuesday);
    expect(done.owed!.bills, [
      (bill: p.bill.txnId, category: rent, date: p.bill.date),
    ]);
    expect(
      (await billsOn(phone.db!, rent)).map((r) => r.txnId),
      contains(p.bill.txnId),
    );
    // The computer sees it to pay again too.
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect(
      (await billsOn(macDb, rent)).map((r) => r.txnId),
      contains(p.bill.txnId),
    );
    await phone.restoreRow(done.before, tuesday, owed: done.owed);
    expect(
      (await billsOn(phone.db!, rent)).map((r) => r.txnId),
      isNot(contains(p.bill.txnId)),
    );
    final row = (await phone.db!.loadLedger()).registerAll().posted.singleWhere(
      (r) => r.txnId == p.row.txnId,
    );
    expect(row.categoryId, rent);
    expect(row.planCategoryId, rent);
  });

  test('No on a bill’s question keeps the bill and stops asking, with Undo '
      '(#527)', () async {
    final (:rent, :p) = await paidRent();
    final done = await phone.actOnRow(
      PhoneNotIt(p.bill.txnId, p.row.txnId),
      tuesday,
    );
    expect(billPayments(await phone.db!.loadLedger(), tuesday), isEmpty);
    expect((await billsOn(phone.db!, rent)).single.txnId, p.bill.txnId);
    await done.undo();
    expect(billPayments(await phone.db!.loadLedger(), tuesday), isNotEmpty);
  });

  Future<List<String>> remembered() async => [
    for (final r in await phone.db!.allPayeeRules())
      '${r.shownAs}:${r.categoryId}',
  ];

  test('the box under a row remembers its category for the payee, in the '
      'same Undo as the edit (#403)', () async {
    await spend('Nomin');
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    final row = ledger.registerAll().posted.firstWhere(
      (r) => r.payee == 'Nomin',
    );
    final done = await phone.editRow((
      txn: row.txnId,
      account: row.accountId,
      date: row.date,
      payee: 'Nomin',
      memo: '',
      time: null,
      counter: null,
      amount: null,
      splits: null,
      remember: row.categoryId,
    ), tuesday);
    expect(await remembered(), ['Nomin:${row.categoryId}']);
    expect(done.remembered, isNotNull);
    // Undo takes the row's edit and the rule back together.
    await phone.restoreRow(done.before, tuesday, remembered: done.remembered);
    expect(await remembered(), isEmpty);
    // It reaches the computer as a change.
    await phone.editRow((
      txn: row.txnId,
      account: row.accountId,
      date: row.date,
      payee: 'Nomin',
      memo: '',
      time: null,
      counter: null,
      amount: null,
      splits: null,
      remember: row.categoryId,
    ), tuesday);
    await phone.look(drive.path, tuesday);
    await mac.check(tuesday);
    await mac.bringIn(tuesday);
    expect([
      for (final r in await macDb.allPayeeRules()) r.shownAs,
    ], contains('Nomin'));
  });

  test('an entry saved on the phone with the box ticked remembers its '
      'category, and taking it back forgets it (#403)', () async {
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    PhoneEntry entry(String id0, {required bool remember}) => PhoneEntry(
      id: id0,
      categoryId: '${id('Groceries')}',
      accountId: '${id('TDB Checking')}',
      payee: 'Nomin',
      amountMinor: -1250000,
      date: tuesday,
      madeAt: tuesday,
      remember: remember,
    );
    // Unticked: nothing is remembered.
    await phone.take(
      PhoneInbox(device: 'bbbb', entries: [entry('e0', remember: false)]),
      tuesday,
    );
    expect(await remembered(), isEmpty);
    final took = await phone.take(
      PhoneInbox(device: 'bbbb', entries: [entry('e1', remember: true)]),
      tuesday,
    );
    expect(await remembered(), ['Nomin:${id('Groceries')}']);
    await phone.undoTake(took!.take!, tuesday);
    expect(await remembered(), isEmpty);
  });

  test('a payday confirmed for less keeps the rest owed, and Undo takes it '
      'back (#527)', () async {
    final ledger = await macDb.loadLedger();
    final bank = ledger.accounts.values
        .singleWhere((a) => a.name == 'TDB Checking')
        .id;
    final income = ledger.accounts.values
        .firstWhere((a) => a.type == AccountType.income)
        .id;
    // Money in that is expected, not yet in: scheduled for the 9th.
    await macDb.postSimple(
      accountId: bank,
      date: DateTime(2026, 10, 9),
      today: monday,
      payee: 'Employer',
      counterAccountId: income,
      amount: 100000000,
    );
    await mac.check(monday);
    await phone.look(drive.path, monday);
    final planned = (await phone.db!.loadLedger())
        .registerAll()
        .scheduled
        .firstWhere((r) => r.payee == 'Employer');
    final done = await phone.confirmRow((
      edit: (
        txn: planned.txnId,
        account: planned.accountId,
        date: tuesday,
        payee: 'Employer',
        memo: '',
        time: null,
        counter: null,
        amount: 60000000,
        splits: null,
        remember: null,
      ),
      paySchedule: null,
      planCategory: null,
      keepOwed: true,
    ), tuesday);
    List<RegisterRow> owed(PhoneSnapshot a) => [
      for (final r in a.data!.registerAll().scheduled)
        if (r.payee == 'Employer') r,
    ];
    expect(owed(done.snapshot).single.amount, 40000000);
    await done.undo();
    final back = owed(await phone.asItStands(tuesday)).single;
    expect(back.amount, 100000000);
    expect(back.txnId, planned.txnId);
  });

  test('a row of the phone’s own is taken back from its id alone, as after '
      'the app was closed', () async {
    await phone.look(drive.path, monday);
    final ledger = await phone.db!.loadLedger();
    int id(String name) =>
        ledger.accounts.values.singleWhere((a) => a.name == name).id;
    final took = await phone.take(
      PhoneInbox(
        device: 'bbbb',
        entries: [
          PhoneEntry(
            id: 'e1',
            categoryId: '${id('Groceries')}',
            accountId: '${id('TDB Checking')}',
            payee: 'Nomin',
            amountMinor: -1250000,
            date: tuesday,
            madeAt: tuesday,
          ),
        ],
      ),
      tuesday,
    );
    final row = phoneRowOf(took!.snapshot.mine.single.id)!;
    final after = await phone.undoTake(PhoneTake([row], const []), tuesday);
    expect(after.mine, isEmpty);
    expect(await payees(), isNot(contains('Nomin')));
  });

  group('the app closes while an entry the ledger has is corrected (#298)', () {
    late PhoneOutbox outbox;

    setUp(() => outbox = PhoneOutbox(Directory('${root.path}/waiting'), key));

    Future<PhoneEntry> entry(String id0, int amount) async {
      final ledger = await phone.db!.loadLedger();
      int id(String name) =>
          ledger.accounts.values.singleWhere((a) => a.name == name).id;
      return PhoneEntry(
        id: id0,
        categoryId: '${id('Groceries')}',
        accountId: '${id('TDB Checking')}',
        payee: 'Nomin',
        amountMinor: amount,
        date: tuesday,
        madeAt: tuesday,
      );
    }

    Future<List<int>> kept() async => [
      for (final t in (await phone.db!.loadLedger()).txns)
        if (t.payee == 'Nomin')
          t.entries.map((e) => e.amount).reduce((a, b) => a < b ? a : b),
    ];

    /// Corrects [old] to [fix], and the app closes once [fix] is written
    /// on the phone, before the ledger lets go of [old]. Then it opens.
    Future<void> closedHalfway(
      PhoneSnapshot snapshot,
      String old,
      PhoneEntry fix, {
      PhoneTake? took,
    }) async {
      final store = PhoneStore(snapshot, device: 'bbbb')..tookInto([old], took);
      store.undoTake = (_) => throw StateError('closed');
      var writes = 0;
      store.keepIn = (inbox) {
        if (++writes > 1) throw StateError('closed');
        outbox.keep(inbox);
      };
      expect(await store.swap(old, fix), isFalse);
      final waiting = PhoneOutbox(outbox.dir, key).load();
      expect(waiting.entries.single.id, fix.id);
      await phone.take(waiting, tuesday);
    }

    test('only the corrected one is kept, by its row', () async {
      await phone.look(drive.path, monday);
      final took = await phone.take(
        PhoneInbox(device: 'bbbb', entries: [await entry('e1', -800000)]),
        tuesday,
      );
      expect(await kept(), [-800000]);
      await closedHalfway(
        took!.snapshot,
        took.snapshot.mine.single.id,
        await entry('e2', -900000),
      );
      expect(await kept(), [-900000]);
      // And the computer gets that one alone.
      await phone.look(drive.path, tuesday);
      await mac.check(tuesday);
      await mac.bringIn(tuesday);
      expect(
        [
          for (final t in (await macDb.loadLedger()).txns)
            if (t.payee == 'Nomin') t.entries.map((e) => e.amount.abs()).first,
        ],
        [900000],
      );
    });

    test('a reconciled one stays, and the fix isn’t saved', () async {
      await phone.look(drive.path, monday);
      final took = await phone.take(
        PhoneInbox(device: 'bbbb', entries: [await entry('e1', -800000)]),
        tuesday,
      );
      final old = took!.snapshot.mine.single;
      final db = phone.db!;
      await (db.update(db.entries)
            ..where((e) => e.transactionId.equals(phoneRowOf(old.id)!)))
          .write(const EntriesCompanion(cleared: Value(Cleared.reconciled)));
      final store = PhoneStore(await phone.asItStands(tuesday), device: 'bbbb')
        ..keepIn = outbox.keep
        ..takeLocked = phone.takeLocked
        ..undoTake = (t) => phone.undoTake(t, tuesday);
      await expectLater(
        store.swap(old.id, await entry('e2', -900000)),
        throwsA(isA<LockedException>()),
      );
      expect(store.waiting, isEmpty);
      expect(outbox.exists, isFalse);
      await phone.take(store.inbox, tuesday);
      expect(await kept(), [-800000]);
    });

    test('and by its own id, as Undo names it, leaving what was taken '
        'with it', () async {
      await phone.look(drive.path, monday);
      final took = await phone.take(
        PhoneInbox(
          device: 'bbbb',
          entries: [await entry('e1', -800000), await entry('e0', -300000)],
        ),
        tuesday,
      );
      await closedHalfway(
        took!.snapshot,
        'e1',
        await entry('e2', -900000),
        took: took.take,
      );
      expect(await kept(), unorderedEquals([-300000, -900000]));
    });

    test('a computer reading the phone’s file removes nothing', () async {
      await phone.look(drive.path, monday);
      final first = PhoneInbox(
        device: 'bbbb',
        entries: [await entry('e1', -800000)],
      );
      await macDb.takePhoneEntries([first], today: tuesday);
      final fix = (await entry('e2', -900000)).inPlaceOf('e1');
      await macDb.takePhoneEntries([
        PhoneInbox(device: 'bbbb', entries: [fix]),
      ], today: tuesday);
      expect(
        (await macDb.loadLedger()).txns.where((t) => t.payee == 'Nomin'),
        hasLength(2),
      );
    });

    test('a fix corrected again before it is taken still takes the first '
        'one’s place', () async {
      final fix = (await entry('e2', -900000)).inPlaceOf('row:7');
      final store = PhoneStore(
        await phone.asItStands(tuesday),
        device: 'bbbb',
        waiting: [fix],
      );
      store.replace(await entry('e2', -950000));
      expect(store.waiting.single.amountMinor, -950000);
      expect(store.waiting.single.replaces, 'row:7');
      expect(fix.withCategory('a', 'b').replaces, 'row:7');
    });
  });

  group('three members: one away while the other two take in each other’s '
      'latest (#765)', () {
    late PhoneSync second;

    setUp(() async {
      second = PhoneSync(
        dir: await Directory('${root.path}/second').create(),
        dataKey: key,
        device: 'cccc',
        io: const DirectoryFolderIo(),
      );
      await second.join(await folderLedger().readAsBytes());
    });

    tearDown(() => second.close());

    Future<void> enter(PhoneSync on, String device, String payee) async {
      final ledger = await on.db!.loadLedger();
      int id(String name) =>
          ledger.accounts.values.singleWhere((a) => a.name == name).id;
      await on.take(
        PhoneInbox(
          device: device,
          entries: [
            PhoneEntry(
              id: payee,
              categoryId: '${id('Groceries')}',
              accountId: '${id('TDB Checking')}',
              payee: payee,
              amountMinor: -1250000,
              date: tuesday,
              madeAt: tuesday,
            ),
          ],
        ),
        tuesday,
      );
    }

    Future<List<String?>> payeesOf(AppDatabase db) async => [
      for (final t in (await db.loadLedger()).txns) t.payee,
    ];

    /// The Mac takes in whatever has come, as the running app does.
    Future<void> macLooks(DateTime at) async {
      for (var i = 0; i < 6; i++) {
        final s = await mac.check(at);
        if (s != FolderStanding.combine) return;
        await mac.bringIn(at);
      }
    }

    test('the away phone takes in both, each one’s older changes first, '
        'and doesn’t wait on them for good', () async {
      await phone.look(drive.path, monday);
      await second.look(drive.path, monday);
      // The first phone is put away. The second enters a row, the Mac
      // takes it in and spends; the second takes that in and enters again,
      // which the Mac takes in too. Now the Mac's file holds rows resting
      // on the second phone's latest, and the second phone's on the Mac's.
      await enter(second, 'cccc', 'Nomin');
      await second.look(drive.path, tuesday);
      await macLooks(tuesday);
      await spend('E-Mart');
      await macLooks(tuesday);
      await second.look(drive.path, tuesday);
      expect(await payeesOf(second.db!), contains('E-Mart'));
      await enter(second, 'cccc', 'Sansar');
      await second.look(drive.path, tuesday);
      await macLooks(tuesday);
      await spend('Max');
      await macLooks(tuesday);
      expect(
        await payeesOf(macDb),
        containsAll(['Nomin', 'E-Mart', 'Sansar', 'Max']),
      );

      // The first phone comes back: it brings in all four.
      await phone.look(drive.path, tuesday);
      final mine = await payeesOf(phone.db!);
      for (final p in ['Nomin', 'E-Mart', 'Sansar', 'Max']) {
        expect(mine.where((m) => m == p), hasLength(1), reason: p);
      }
      // And it stands where the Mac does.
      expect(
        (await phone.db!.syncState()).applied['aaaa'],
        (await macDb.syncState()).lastSeq,
      );
    });

    test('a file is taken only as far as what it rests on is here', () async {
      await phone.look(drive.path, monday);
      await second.look(drive.path, monday);
      await enter(second, 'cccc', 'Nomin');
      await second.look(drive.path, tuesday);
      await macLooks(tuesday);
      await spend('E-Mart');
      await macLooks(tuesday);
      await second.look(drive.path, tuesday);
      await enter(second, 'cccc', 'Sansar');
      await second.look(drive.path, tuesday);

      // Of the second phone's file, read on its own, the first phone can
      // take Nomin (made before the Mac's E-Mart) but not Sansar, made
      // after it, while E-Mart isn't here.
      final state = await phone.db!.syncState();
      final files = await readChangeFiles(
        const DirectoryFolderIo(),
        drive.path,
        key,
        scratch: await Directory('${root.path}/scratch').create(),
        butComputer: 'bbbb',
        afterSeq: state.applied,
      );
      final cccc = files.singleWhere((f) => f.header.computer == 'cccc');
      final ready = cccc.readyFor('bbbb', state.applied);
      expect(ready, greaterThan(0));
      expect(ready, lessThan(cccc.changes.length));
      final part = cccc.part(ready);
      expect(part.partial, isTrue);
      expect(part.seenOf('aaaa'), lessThan(cccc.header.applied['aaaa']!));
      // Once the Mac's are applied, all of it is ready.
      final all = {...state.applied, 'aaaa': cccc.header.applied['aaaa']!};
      expect(cccc.readyFor('bbbb', all), cccc.changes.length);
    });
  });

  test('giving the ledger up leaves nothing, and nothing reopens it', () async {
    await phone.look(drive.path, monday);
    await phone.leave();
    expect(Directory('${root.path}/phone/own').existsSync(), isFalse);
    await expectLater(phone.look(drive.path, tuesday), throwsStateError);
    expect(Directory('${root.path}/phone/own').existsSync(), isFalse);
  });

  group('a thing changed on the phone and on a computer both', () {
    Future<void> assign(AppDatabase db, int amount) async {
      final ledger = await db.loadLedger();
      final groceries = ledger.accounts.values
          .singleWhere((a) => a.name == 'Groceries')
          .id;
      await db.setBudgetAmount(
        groceries,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        amount,
      );
    }

    Future<int> assigned() async {
      final ledger = await phone.db!.loadLedger();
      final groceries = ledger.accounts.values
          .singleWhere((a) => a.name == 'Groceries')
          .id;
      return ledger.budgetAmounts
          .where((b) => b.categoryId == groceries)
          .fold<int>(0, (s, b) => s + b.amount);
    }

    Future<void> cross() async {
      await phone.look(drive.path, monday);
      await assign(macDb, 3000000);
      await assign(phone.db!, 2000000);
      await mac.check(tuesday);
    }

    test('is asked about, and nothing comes in until it is answered', () async {
      await cross();
      await phone.look(drive.path, tuesday);
      final asking = phone.asking!;
      expect(asking.apart, isFalse);
      expect(asking.asks, hasLength(1));
      // Each version says when it was changed.
      expect(asking.asks.single.mine.changedAtMs, isNotNull);
      expect(asking.asks.single.theirs.changedAtMs, isNotNull);
      expect(asking.from, 'The desk Mac');
      // The phone's amount stands as it was.
      expect(await assigned(), 2000000);
      // A look with nothing answered is asked again, and still holds.
      await phone.look(drive.path, tuesday);
      expect(phone.asking!.asks, hasLength(1));
      expect(await assigned(), 2000000);
    });

    test('the phone’s own is kept, and the Mac’s is saved', () async {
      await cross();
      await phone.look(drive.path, tuesday);
      final ask = phone.asking!.asks.single;
      expect((await phone.answer({ask.id: Pick.mine}, tuesday)).done, isTrue);
      expect(phone.asking, isNull);
      expect(await assigned(), 2000000);
      await phone.look(drive.path, tuesday);
      expect(phone.asking, isNull);
    });

    test('the computer’s is chosen', () async {
      await cross();
      await phone.look(drive.path, tuesday);
      final ask = phone.asking!.asks.single;
      expect((await phone.answer({ask.id: Pick.theirs}, tuesday)).done, isTrue);
      expect(phone.asking, isNull);
      expect(await assigned(), 3000000);
      await phone.look(drive.path, tuesday);
      expect(phone.asking, isNull);
      expect(await assigned(), 3000000);
    });
    test('an answer to what has changed since the look is not made, and the '
        'what the phone changed since stands', () async {
      await cross();
      await phone.look(drive.path, tuesday);
      final ask = phone.asking!.asks.single;
      // Something is changed on the phone before the answer is made.
      await assign(phone.db!, 2500000);
      final answered = await phone.answer({ask.id: Pick.theirs}, tuesday);
      expect(answered.done, isFalse);
      expect(await assigned(), 2500000);
      await phone.look(drive.path, tuesday);
      // What the phone changed since stands, and the choices not made are
      // not made later without asking.
      expect(await assigned(), 2500000);
    });
  });
}
