/// What the phone screen's test files share: the phone pumped with a stand-in
/// ledger, and the small moves their tests make. Split out of one 11,800-line
/// file so the page files run side by side (#767).
library;

// The phone screens (ADR 0005; ADR 0004 "Phone screens"): Ledger, where a
// transaction is typed and its category picked or made, and Budget, what is
// left in each category. Drawn on a 390 × 844 phone.
import 'dart:async';
import 'dart:io';

import 'package:betterbudget/data/backup.dart'
    show
        BackupHealth,
        CopiedElsewhere,
        RestoreCandidate,
        RestoreException,
        RestoreNeedsKeyException,
        RestoreProblem;
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/demo_seed.dart';
import 'package:betterbudget/data/keys.dart';
import 'package:betterbudget/data/ledger_file.dart';
import 'package:betterbudget/data/phone_ledger.dart';
import 'package:betterbudget/data/setup_finish.dart' show HadCorrected;
import 'package:betterbudget/data/phone_sync.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/since_backup.dart';
import 'package:betterbudget/domain/budget.dart';
import 'package:betterbudget/domain/setup.dart' show SetupKeys, WalkKeys;
import 'package:betterbudget/domain/budget_amounts.dart';
import 'package:betterbudget/domain/combine.dart' show Pick;
import 'package:betterbudget/domain/ledger.dart'
    show AccountType, dateKey, BudgetAmount, LedgerData, dateOnly;
import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/pay.dart' show budgetPeriod;
import 'package:betterbudget/domain/payee_rules.dart' show Remembered;
import 'package:betterbudget/domain/phone.dart';
import 'package:betterbudget/domain/readiness.dart' show ReadyKeys;
import 'package:betterbudget/import/mapping.dart' show ImportRow;
import 'package:betterbudget/phone_preview.dart';
import 'package:betterbudget/ui/appearance.dart';
import 'package:betterbudget/ui/date_format.dart';
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/phone/phone_app.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/link.dart' show LinkDelegate;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

final phoneNow = DateTime(2026, 10, 7, 14, 5);

Future<PhoneStore> pumpPhone(
  WidgetTester tester, {
  PhoneSnapshot? snapshot,
  Size size = const Size(390, 844),
  ProblemLog? problems,
  AppearanceController? appearance,
  LanguageController? language,
  DateFormatController? dates,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = PhoneStore(
    snapshot ?? previewSnapshot(DateTime(2026, 10, 7, 8, 10)),
  );
  Widget app = PhoneApp(store: store, now: () => phoneNow, problems: problems);
  // As the app runs on a phone (#534 piece 5): the look and the language
  // chosen in its Settings, the palette put back after.
  if (language != null) app = LanguageScope(controller: language, child: app);
  if (dates != null) app = DateFormatScope(controller: dates, child: app);
  if (appearance != null) {
    app = AppearanceScope(controller: appearance, child: app);
    addTearDown(usePhoneColors);
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  return store;
}

/// The demo ledger with a Safety net holding ₮800,000 put in this month, of
/// a month of expenses typed on the computer's Savings: ₮2,000,000. And the
/// Safety net's id.
Future<(LedgerData, int)> stepLedger(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      await seedDemoIfEmpty(db, phoneNow);
      final net = await db.safetyNetCategory(
        name: 'Safety net',
        currency: Currency.mnt,
      );
      await db.setBudgetAmount(
        net,
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
        80000000,
      );
      await db.setPreference(ReadyKeys.month, '200000000');
      final data = await db.loadLedger();
      await db.close();
      return (data, net);
    }))!;

/// Types a payee on the amount screen: [pick] taps one the history offers,
/// otherwise what was typed is kept.
Future<void> typePayee(
  WidgetTester tester,
  String typed, {
  String? pick,
}) async {
  await tester.tap(find.byKey(const ValueKey('payee-row')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('payee-field')), typed);
  await tester.pump();
  await tester.tap(pick == null ? find.text('Save').last : find.text(pick));
  await tester.pumpAndSettle();
}

Future<void> toBudget(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('to-budget')));
  await tester.pumpAndSettle();
}

/// A category on Budget opens where it is; Add a transaction starts an
/// entry in it (#528).
Future<void> addIn(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add a transaction'));
  await tester.pumpAndSettle();
}

Future<void> toLedger(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('to-ledger')));
  await tester.pumpAndSettle();
}

/// [name] in the open Category dropdown.
Finder inCategoryMenu(String name) =>
    find.descendant(of: find.byType(MenuItemButton), matching: find.text(name));

/// Picks [name] from the Category dropdown on the entry screen.
Future<void> pickCategory(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const ValueKey('category-row')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(inCategoryMenu(name));
  await tester.tap(inCategoryMenu(name));
  await tester.pumpAndSettle();
}

/// Makes a category called [name] from the dropdown's "+ New category".
Future<void> newCategory(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const ValueKey('category-row')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const ValueKey('new-category')));
  await tester.tap(find.byKey(const ValueKey('new-category')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('new-category-name')), name);
  await openPaidFrom(tester);
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();
}

/// Picks the [n]th account under New category's Paid from (#180): TDB
/// Checking first.
Future<void> openPaidFrom(WidgetTester tester, [int n = 0]) async {
  // Under the four type cards: a scroll away.
  await scrollTo(tester, const ValueKey('money-accounts'));
  await tester.tap(find.byKey(const ValueKey('money-accounts')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('money-account-$n')));
  await tester.pumpAndSettle();
}

/// Picks [type]'s card on New category, then brings its amount into view.
Future<void> pickType(WidgetTester tester, CategoryType type) async {
  final card = find.byKey(ValueKey('plan-type-${type.name}'));
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
  await tester.pumpAndSettle();
  await scrollTo(tester, const ValueKey('plan-amount'));
}

/// Scrolls New category until the row keyed [key] can be tapped.
Future<void> scrollTo(WidgetTester tester, Key key) async {
  // Typing the name first scrolls its cursor into view: let that finish.
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(key),
    100,
    scrollable: find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

/// Closes the open dropdown.
Future<void> closeMenu(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

/// Picks [name] under Paid from on the entry screen.
Future<void> pickPaidFrom(WidgetTester tester, String name) async {
  // On the shortest phones tested (360 × 640) the entry scrolls, and the
  // row can be below the fold.
  await tester.ensureVisible(find.byKey(const ValueKey('account-row')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('account-row')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

/// A whole entry: category, amount, payee, Paid from, Save.
Future<void> spendEntry(
  WidgetTester tester,
  String category,
  String amount,
  String payee, {
  String? pick,
  String from = 'TDB Checking',
}) async {
  await pickCategory(tester, category);
  await pickPaidFrom(tester, from);
  await typeOnPad(tester, amount);
  await typePayee(tester, payee, pick: pick);
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

Future<void> typeOnPad(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tester.tap(find.byKey(ValueKey('pad-$k')));
  }
  await tester.pump();
}

/// Stands in for the phone's key storage.
class FakeKeys extends KeyStore {
  Uint8List? kept;
  bool? saved;

  /// The phone's key store refuses to keep a key.
  bool failWrites = false;

  @override
  Future<Uint8List?> readDataKey() async => kept;

  @override
  Future<void> writeDataKey(Uint8List key) async {
    if (failWrites) throw PlatformException(code: 'no-keychain');
    kept = key;
  }

  @override
  Future<void> writeKeySaved(bool saved) async => this.saved = saved;
}

/// Stands in for the system folder picker and the folder behind it.
class FakeFolder extends PhoneFolder {
  String? picked;
  String? willPick = 'drive:BetterBudget';
  Uint8List? ledger = Uint8List.fromList([1, 2, 3]);
  DateTime? changedAt = DateTime(2026, 10, 7, 13, 30);
  final forgotten = <String>[];
  final asked = <String>[];

  /// The kept folder's bookmark no longer opens.
  bool keptFails = false;

  /// No signal: the folder's provider answers with an error, or never.
  bool readFails = false;
  bool readHangs = false;

  @override
  Future<String?> pick() async => picked = willPick ?? picked;

  @override
  Future<String?> kept() async {
    if (keptFails) {
      throw PlatformException(code: 'NSCocoaErrorDomain');
    }
    return picked;
  }

  @override
  Future<({Uint8List bytes, DateTime? changed})?> read(
    String folder,
    String name,
  ) async {
    asked.add(name);
    if (readHangs) return Completer<Never>().future;
    if (readFails) throw PlatformException(code: 'NSURLErrorDomain');
    final bytes = ledger;
    return bytes == null ? null : (bytes: bytes, changed: changedAt);
  }

  @override
  Future<void> forget(String folder) async => forgotten.add(folder);

  @override
  Future<DateTime?> changed(String folder, String name) async =>
      ledger == null ? null : changedAt;

  /// The files this phone has written to the folder, by name.
  final written = <String, Uint8List>{};

  @override
  Future<void> write(String folder, String name, Uint8List bytes) async =>
      written[name] = bytes;
}

/// A place for one test's phone to keep its files.
/// The phone's storage is full from now on: nothing typed can be kept
/// (#298), until [PhoneStore.keepIn] is null again.
void fillStorage(PhoneStore store) => store.keepIn = (_) =>
    throw FileSystemException(
      'writeFrom failed',
      'waiting',
      OSError('No space left on device', Platform.isWindows ? 112 : 28),
    );

Directory phoneDir() {
  final dir = Directory.systemTemp.createTempSync('bb-phone');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

/// Stands in for the phone's own ledger and its cycle with the folder
/// (`PhoneSync`, tested on real ledgers in `phone_sync_test.dart`): joined once
/// (kept between launches by a file in the phone's folder), then a look asks
/// the folder as the real one would and shows the figures as of the last
/// look that went through.
/// What `PhoneSync.actOnRow` does, on a ledger the test holds.
class ActingSource {
  ActingSource(this.db, this.now, this.onLedger);
  final AppDatabase db;
  final DateTime Function() now;
  final void Function(LedgerData) onLedger;

  Future<PhoneSnapshot> _after() async {
    final data = await db.loadLedger();
    onLedger(data);
    return snapshotOf(data, today: now(), madeAt: now());
  }

  Future<PhoneActed> act(PhoneRowAct act) async {
    switch (act) {
      case PhoneMarkCleared(:final entry, :final to):
        final before = await db.setClearedMany({entry: to});
        return (
          snapshot: await _after(),
          undo: () async {
            await db.setClearedMany(before);
            return _after();
          },
          redo: () async => _after(),
        );
      case PhoneAssign(:final category, :final amount):
        final data = await db.loadLedger();
        final c = data.accounts[category]!;
        final today = dateOnly(now());
        final period = budgetPeriod(today, data.periodSchedule);
        final rows = budgetRows(
          data,
          Budget.of(data, start: period.start, end: period.end, today: today),
          c,
          period,
          amount,
          today: today,
        );
        var before = await db.setBudgetAmount(
          category,
          period.start,
          period.end,
          amount,
          rows: rows,
        );
        return (
          snapshot: await _after(),
          undo: () async {
            await db.restoreBudgetAmounts(
              category,
              period.start,
              period.end,
              before,
            );
            return _after();
          },
          redo: () async {
            before = await db.setBudgetAmount(
              category,
              period.start,
              period.end,
              amount,
              rows: rows,
            );
            return _after();
          },
        );
      case PhoneMove(:final from, :final to, :final amount):
        final data = await db.loadLedger();
        final today = dateOnly(now());
        final period = budgetPeriod(today, data.periodSchedule);
        final byId = moveRows(
          data,
          Budget.of(data, start: period.start, end: period.end, today: today),
          period,
          from: from == null ? null : data.accounts[from],
          to: to == null ? null : data.accounts[to],
          amount: amount,
          today: today,
        );
        late Map<int, List<BudgetAmount>> before;
        before = await db.setBudgetAmounts(byId, period.start, period.end);
        return (
          snapshot: await _after(),
          undo: () async {
            await db.restoreBudgetAmountsOf(before, period.start, period.end);
            return _after();
          },
          redo: () async {
            before = await db.setBudgetAmounts(byId, period.start, period.end);
            return _after();
          },
        );
      case PhoneEditCategory(
        :final category,
        :final name,
        :final group,
        :final note,
      ):
        // The name, group and note: the plan and Paid from are PhoneSync's,
        // tested in phone_sync_test.dart.
        final was = (await db.loadLedger()).accounts[category]!;
        await db.renameAccount(category, name);
        await db.setCategoryDetails(category, group: group, note: note);
        return (
          snapshot: await _after(),
          undo: () async {
            await db.renameAccount(category, was.name);
            await db.setCategoryDetails(
              category,
              group: was.budgetGroup,
              note: was.note,
            );
            return _after();
          },
          redo: () async {
            await db.renameAccount(category, name);
            await db.setCategoryDetails(category, group: group, note: note);
            return _after();
          },
        );
      case PhoneArchiveCategory(:final category, :final archived):
        await db.setArchived(category, archived);
        return (
          snapshot: await _after(),
          undo: () async {
            await db.setArchived(category, !archived);
            return _after();
          },
          redo: () async {
            await db.setArchived(category, archived);
            return _after();
          },
        );
      case PhoneDeleteCategory(:final category, :final into):
        var done = await db.deleteCategory(category, into: into);
        return (
          snapshot: await _after(),
          undo: () async {
            await db.undeleteCategory(done);
            return _after();
          },
          redo: () async {
            done = await db.deleteCategory(category, into: into);
            return _after();
          },
        );
      case PhoneDeleteRow(:final txn):
        final ids = await db.softDeleteMany([txn]);
        return (
          snapshot: await _after(),
          undo: () async {
            await db.restoreMany(ids);
            return _after();
          },
          redo: () async => _after(),
        );
      case PhoneSavePay() || PhoneStopPay() || PhoneNoPay():
        return actOnPay(db, act, now(), _after);
      case PhoneExpectedPaycheck(
        :final txn,
        :final account,
        :final pay,
        :final payday,
      ):
        final taken = await db.takeAsPay(
          transactionId: txn,
          accountId: account,
          scheduleId: pay,
          today: now(),
          payday: payday,
        );
        return (
          snapshot: await _after(),
          undo: () async {
            await db.undoTakeAsPay(taken);
            return _after();
          },
          redo: () async {
            await db.redoTakeAsPay(taken);
            return _after();
          },
        );
      case PhoneAskIncome():
        return actOnAskIncome(db, act, now(), _after);
      case PhoneSetSpan():
        return actOnSpan(db, act, _after);
      case PhoneSetPrefs():
        return actOnPrefs(db, act, now(), _after);
      case PhoneOpenBudget():
        return actOnOpenBudget(db, act, _after);
      case PhoneNewBudget() || PhoneRenameBudget() || PhoneDeleteBudget():
        return actOnBudgets(db, act, _after);
      case PhoneMoveAccountToBudget():
        return actOnAccount(db, act, now(), _after);
      case PhoneStartOver():
        // The copy before is `PhoneSync`'s, tested in `phone_sync_test.dart`.
        return actOnStartOver(db, (_) async {}, act, now(), _after);
      case PhoneSetupDate() || PhoneBudgetBy() || PhoneFinishSetup():
        return actOnSetup(db, act, now(), _after);
      case PhoneSavingsAnswer():
        return actOnSavings(db, act, now(), _after);
      case PhoneAddAccount() ||
          PhoneEditAccount() ||
          PhoneArchiveAccount() ||
          PhoneDeleteAccount():
        return actOnAccount(db, act, now(), _after);
      case PhoneSavePayee() ||
          PhoneDeletePayee() ||
          PhoneFilePayees() ||
          PhoneShowPayeeNames():
        return actOnPayee(db, act, now(), _after);
      case PhoneReconcile() || PhoneUndoReconcile():
        return actOnReconcile(db, act, now(), _after);
      case PhoneImport():
        return actOnImport(db, act, now(), _after);
      case PhoneMoveRow() ||
          PhoneNoBill() ||
          PhoneBillPaid() ||
          PhoneNotIt() ||
          PhoneNotTheBill():
        throw UnimplementedError();
    }
  }
}

/// Stand-in acts for the page "Another phone or computer".
class FakeShare {
  String? picked;
  bool hasLedger = false;
  String? where;
  List<String?> members = const [];
  final moves = <(String, bool)>[];
  var backs = 0;

  PhoneShareActs acts() => PhoneShareActs(
    pick: () async => picked,
    move: (folder, {replace = false}) async {
      if (hasLedger && !replace) return LedgerMove.folderHasLedger;
      moves.add((folder, replace));
      where = folder;
      return LedgerMove.moved;
    },
    back: () async {
      backs++;
      where = null;
    },
    folder: () =>
        where == null ? null : (address: where!, name: 'BetterBudget'),
    members: () => members,
  );
}

class FakeSource implements PhoneLedgerSource {
  /// No ledger file here to copy.
  @override
  Future<BackupHealth?> dailyCopy(DateTime now) async => null;

  /// Where [moveToFolder] moved the ledger, and whether the folder already
  /// held one.
  String? movedTo;
  bool folderHasLedger = false;

  @override
  bool movedHere = false;
  final List<String?> opened = [];

  @override
  Future<LedgerMove> moveToFolder(
    String folder,
    DateTime now, {
    bool replace = false,
  }) async {
    if (folderHasLedger && !replace) return LedgerMove.folderHasLedger;
    movedTo = folder;
    return LedgerMove.moved;
  }

  @override
  Future<void> moveBack(DateTime now) async => movedTo = null;

  @override
  List<String?> get members => opened;

  @override
  Future<void> keepScheduled(DateTime now, {String? safetyNetName}) async {}

  @override
  Future<void> keepRight(DateTime now, {String? safetyNetName}) async {}

  /// What the app put right as the ledger opened (#881).
  List<HadCorrected> corrected = [];

  @override
  List<HadCorrected> takeCorrected() {
    final out = corrected;
    corrected = [];
    return out;
  }

  @override
  Future<PhoneBackups?> backups(DateTime now) async => null;

  @override
  Future<File> copyForBackup(DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  Future<void> backedUp(DateTime now) async {}

  @override
  Future<List<PhoneKeptCopy>> keptCopies() async => const [];

  @override
  Future<RestoreCandidate> inspectBackup(
    String path,
    DateTime now, {
    Uint8List? backupKey,
  }) => throw UnsupportedError('no ledger');

  @override
  Future<void> discardBackup(RestoreCandidate candidate) async {}

  @override
  Future<PhoneActed> restoreBackup(RestoreCandidate candidate, DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  Future<int> categoryRows(int id) => throw UnsupportedError('no ledger');

  @override
  Future<ImportPlan> planImport(
    int account,
    List<ImportRow> rows,
    List<String> keys,
  ) => throw UnsupportedError('no ledger');

  /// This stand-in has no ledger to take entries into: they wait for the
  /// computer in the folder, as before the phone's own ledger.
  @override
  Future<PhoneTook?> take(PhoneInbox inbox, DateTime now) async => null;

  @override
  Future<bool> takeLocked(PhoneTake take) async => false;

  @override
  Future<PhoneSnapshot> undoTake(PhoneTake take, DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  Future<PhoneEdited> editRow(PhoneRowEdit edit, DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  Future<PhoneSnapshot> restoreRow(
    TxnSnapshot row,
    DateTime now, {
    Remembered? remembered,
    BillsOwed? owed,
  }) => throw UnsupportedError('no ledger');

  @override
  Future<PhoneActed> actOnRow(PhoneRowAct act, DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  Future<PhoneActed> confirmRow(PhoneRowConfirm confirm, DateTime now) =>
      throw UnsupportedError('no ledger');

  @override
  List<PhoneNews> takeNews() => const [];

  @override
  PhoneAsking? get asking => null;

  @override
  Future<PhoneAnswered> answer(Map<String, Pick> picks, DateTime now) =>
      throw UnsupportedError('asks nothing');

  @override
  Future<PhoneAnswered> takeFoldersLedger(DateTime now) =>
      throw UnsupportedError('asks nothing');

  FakeSource({
    required this.dir,
    required this.key,
    required this.folder,
    this.opens,
    this.taken,
    this.fails,
    this.failure,
    required this.joins,
    required this.looks,
  });

  final Directory dir;
  final Uint8List key;
  final FakeFolder folder;
  final Uint8List? opens;
  final Map<String, PhoneTaken> Function()? taken;
  final bool Function()? fails;

  /// What a failure throws, when not the plain one.
  final Object? failure;
  final List<Uint8List> joins;
  final List<DateTime> looks;

  File get _marker => File('${dir.path}/fake-joined');
  File get _looked => File('${dir.path}/fake-looked');

  @override
  bool get joined => _marker.existsSync();

  @override
  bool onItsOwn = false;

  /// Start fresh (#534): an empty ledger, here only a mark that there is
  /// one; the key it was made under goes in [joins].
  @override
  Future<void> startNew() async {
    joins.add(key);
    _marker.writeAsStringSync('1');
  }

  /// Refuses a backup the key doesn't open, as `Backups.inspect` does.
  @override
  Future<void> restoreFrom(String path, DateTime now) async {
    if (opens != null && !sameBytes(key, opens!)) {
      throw RestoreNeedsKeyException();
    }
    _marker.writeAsStringSync('1');
  }

  @override
  Future<void> join(Uint8List folderLedger) async {
    joins.add(key);
    if (opens != null && !sameBytes(key, opens!)) throw WrongKeyException();
    _marker.writeAsStringSync('1');
  }

  PhoneSnapshot _snapshot(DateTime madeAt) {
    final snapshot = previewSnapshot(madeAt);
    final kept = taken?.call();
    return kept == null && !onItsOwn
        ? snapshot
        : PhoneSnapshot(
            madeAt: snapshot.madeAt,
            categories: snapshot.categories,
            accounts: snapshot.accounts,
            payees: snapshot.payees,
            taken: kept ?? const {},
            onItsOwn: onItsOwn,
          );
  }

  @override
  Future<PhoneSnapshot> asItStands(DateTime now) async {
    // A phone on its own whose ledger can't be opened.
    if (onItsOwn && (fails?.call() ?? false)) {
      throw failure ?? StateError('cannot open');
    }
    return _asItStands(now);
  }

  PhoneSnapshot _asItStands(DateTime now) => _snapshot(
    _looked.existsSync()
        ? DateTime.fromMillisecondsSinceEpoch(
            int.parse(_looked.readAsStringSync()),
          )
        : now,
  );

  @override
  Future<PhoneSnapshot> look(String at, DateTime now) async {
    looks.add(now);
    // Half-arrived, or another ledger's: what the phone has can't be opened.
    if (fails?.call() ?? false) throw failure ?? StateError('cannot open');
    try {
      final found = await folder.read(at, ledgerFileName);
      if (found != null) {
        _looked.writeAsStringSync(
          '${(found.changed ?? now).millisecondsSinceEpoch}',
        );
      }
    } on PlatformException {
      // No signal: the figures are as old as the last look that went through.
    }
    return asItStands(now);
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> leave() async {
    if (_marker.existsSync()) _marker.deleteSync();
  }
}

/// What every phone screen test file runs first: the phone's colors, the
/// fonts the goldens are drawn in, and drift's warning off.
void setUpPhoneTests() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    usePhoneColors();
    await _loadFont('Onest', 'assets/fonts/Onest-Variable.ttf');
    await _loadFont('Manrope', 'assets/fonts/Manrope-Variable.ttf');
    await _loadFont(
      'BetterBudget Symbols',
      'assets/fonts/BetterBudgetSymbols.ttf',
    );
    final icons =
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await _loadFont('MaterialIcons', icons);
  });
}

// Common phones, in points, with their status bar and the bar at the
// foot (Android's three buttons, the iPhone's home line): Save and the
// pad stay above Ledger and Budget on every one, with the text at its
// ordinary size and turned up. Only the smallest scroll the rows above.
const phones = <(String, Size, double, double, {bool scrolls})>[
  ('iPhone SE', Size(375, 667), 20, 0, scrolls: false),
  ('iPhone mini', Size(375, 812), 50, 34, scrolls: false),
  ('iPhone 15', Size(393, 852), 59, 34, scrolls: false),
  ('iPhone Pro Max', Size(440, 956), 62, 34, scrolls: false),
  // A Galaxy at its larger screen zoom: 1080 × 2340 at 3 to a point.
  ('Galaxy S zoomed', Size(360, 780), 43, 49, scrolls: false),
  ('Galaxy A', Size(360, 800), 24, 48, scrolls: false),
  ('Pixel', Size(412, 915), 24, 48, scrolls: false),
  ('small Android', Size(360, 720), 24, 48, scrolls: false),
  ('old Android', Size(360, 640), 24, 48, scrolls: true),
];

// The first steps after setup (#475), on the phone: a ledger set up on
// the computer since the walk was built, with money in the bank and a
// credit card owing.
Future<(AppDatabase, LedgerData, int)> walkLedger(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      final bank = await db.createAccount(
        name: 'TDB Checking',
        type: AccountType.asset,
      );
      final card = await db.createAccount(
        name: 'Golomt Visa',
        type: AccountType.liability,
      );
      await db.postOpeningBalance(
        accountId: bank,
        date: phoneNow,
        balance: 100000000,
      );
      await db.postOpeningBalance(
        accountId: card,
        date: phoneNow,
        balance: -30000000,
      );
      await db.setPreference(SetupKeys.done, '1');
      await db.setPreference(WalkKeys.started, dateKey(phoneNow));
      return (db, await db.loadLedger(), card);
    }))!;

bool sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Stands in for the phone's browser: keeps each link it was asked to open.
class FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

/// A time as Copy all writes it.
String copyAllStamp(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${at.year}-${two(at.month)}-${two(at.day)} '
      '${two(at.hour)}:${two(at.minute)}';
}

/// Opens [way] on the first screen (#534), types [key] and taps its button.
Future<void> openWay(WidgetTester tester, String way, String key) async {
  if (find.byKey(ValueKey('$way-open')).evaluate().isEmpty) {
    await tester.tap(find.byKey(ValueKey(way)));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const ValueKey('phone-key')), key);
  await tapReal(tester, find.byKey(ValueKey('$way-choose')));
}

/// Taps [target] and lets what it starts on the phone's own files finish:
/// real file work doesn't move on the test's clock.
Future<void> tapReal(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

/// Stands in for the phone's own file picker.
class FakePicker extends FileSelectorPlatform {
  String? openPath;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => openPath == null ? null : XFile(openPath!);
}

/// Stands in for the phone's backups: says how they stand, and counts what
/// was asked of it.
class FakeBackups {
  FakeBackups(this.now);
  final DateTime now;
  DateTime? copied;
  SavedTo? saveAnswer = SavedTo.elsewhere;
  Object? saveError;

  /// Held open until completed, for a second tap while Save to is open.
  Completer<void>? holdSave;
  RestoreProblem? refuse;

  /// What the backup read takes back, for one of this ledger.
  SinceBackup? since;
  var saves = 0, inspected = 0, discarded = 0, restored = 0, undone = 0;

  PhoneBackups get _state => (
    health: BackupHealth(newest: DateTime(now.year, now.month, now.day, 8, 10)),
    elsewhere: CopiedElsewhere(
      since: now.subtract(const Duration(days: 60)),
      copied: copied,
    ),
  );

  PhoneBackupActs acts(PhoneStore store) => PhoneBackupActs(
    state: () async => _state,
    backUp: () async {
      saves++;
      await holdSave?.future;
      if (saveError case final e?) throw e;
      if (saveAnswer == SavedTo.elsewhere) copied = now;
      return saveAnswer;
    },
    kept: () async => [
      (
        path: '/own/Backups/betterbudget-20261007-081000.betterbudget',
        madeAt: DateTime(2026, 10, 7, 8, 10),
        beforeRestore: false,
        beforeStartOver: false,
        fromFolder: false,
      ),
      (
        path: '/own/Backups/before-restore-20261006-140500.betterbudget',
        madeAt: DateTime(2026, 10, 6, 14, 5),
        beforeRestore: true,
        beforeStartOver: false,
        fromFolder: false,
      ),
    ],
    inspect: (path) async {
      inspected++;
      if (refuse case final p?) throw RestoreException(p);
      return RestoreCandidate(
        file: File(path),
        madeAt: DateTime(2026, 10, 1, 21, 30),
        transactions: 12,
        accounts: 3,
        sourceKeyBind: null,
        since: since,
      );
    },
    discard: (_) async => discarded++,
    restore: (_) async {
      restored++;
      final snapshot = store.snapshot;
      return (
        snapshot: snapshot,
        undo: () async {
          undone++;
          return snapshot;
        },
        redo: () async => snapshot,
      );
    },
  );
}

/// A row lit in gold just now (#546); every row has a [SavedGlow], unlit.
final litGlowFinder = find.byWidgetPredicate(
  (w) => w is SavedGlow && w.glow != null,
);
